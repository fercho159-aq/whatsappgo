#include "quickreplies.h"

#include <QFile>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkReply>
#include <QPointer>

namespace {
constexpr qint64 maxListBytes = 2 << 20;
constexpr qint64 maxFileBytes = 100 << 20;

// Only HTTPS, except on this computer, which is where the tests serve from.
QUrl baseUrl(const QString &source)
{
    const QUrl url(source.trimmed());
    const bool local = url.scheme() == QStringLiteral("http") && url.host() == QStringLiteral("127.0.0.1");
    if (!url.isValid() || url.host().isEmpty() || !url.userInfo().isEmpty()
        || (url.scheme() != QStringLiteral("https") && !local))
        return {};
    return url.adjusted(QUrl::RemovePath | QUrl::RemoveQuery | QUrl::RemoveFragment);
}

// The name comes from the network and becomes a path here.
bool safeName(const QString &name)
{
    return !name.isEmpty() && !name.startsWith(QLatin1Char('.')) && !name.contains(QLatin1Char('/'))
        && !name.contains(QLatin1Char('\\')) && !name.contains(QLatin1Char(':'));
}

QNetworkReply *get(QNetworkAccessManager &network, const QUrl &url, qint64 limit)
{
    QNetworkRequest request(url);
    // Counts silence, not the whole download.
    request.setTransferTimeout(30000);
    auto *reply = network.get(request);
    QObject::connect(reply, &QNetworkReply::downloadProgress, reply, [reply, limit](qint64 received, qint64 total) {
        if (received > limit || total > limit)
            reply->abort();
    });
    return reply;
}
} // namespace

void QuickReplies::setSource(const QString &source)
{
    if (source == m_source)
        return;
    m_source = source;
    m_base = baseUrl(source);
    ++m_generation;
    m_templates.clear();
    m_loading = false;
    m_error.clear();
    emit sourceChanged();
    emit changed();
}

void QuickReplies::refresh()
{
    if (!available() || m_loading)
        return;
    m_loading = true;
    m_error.clear();
    emit changed();
    auto *reply = get(m_network, m_base.resolved(QUrl(QStringLiteral("/api/wa/quick-reply/templates"))), maxListBytes);
    connect(reply, &QNetworkReply::finished, this, [this, reply, generation = m_generation] {
        reply->deleteLater();
        if (generation != m_generation)
            return;
        m_loading = false;
        const auto document = QJsonDocument::fromJson(reply->readAll());
        if (reply->error() != QNetworkReply::NoError || !document.isArray()) {
            m_error = tr("Could not read the quick replies from the CRM.");
            emit changed();
            return;
        }
        m_templates.clear();
        for (const auto &value : document.array()) {
            const auto item = value.toObject();
            // A template with an account belongs to another business.
            if (item.value(QStringLiteral("active")).toBool() && item.value(QStringLiteral("account")).toString().isEmpty())
                m_templates.append(item.toVariantMap());
        }
        emit changed();
    });
}

void QuickReplies::send(RpcClient *client, const QString &id, bool english)
{
    if (client == nullptr || !m_sendingId.isEmpty())
        return;
    const auto chatJid = client->selectedChat().value(QStringLiteral("jid")).toString();
    QJsonObject item;
    for (const auto &candidate : std::as_const(m_templates)) {
        const auto map = candidate.toMap();
        if (map.value(QStringLiteral("templateId")).toString() == id)
            item = QJsonObject::fromVariantMap(map);
    }
    if (chatJid.isEmpty() || item.isEmpty())
        return;
    const auto field = [&item, english](const QString &name) {
        return item.value(english ? name + QStringLiteral("En") : name);
    };
    QJsonArray files;
    for (const auto &value : field(QStringLiteral("files")).toArray()) {
        // The CRM's videos are recorded in Spanish.
        if (!english || value.toObject().value(QStringLiteral("kind")).toString() != QStringLiteral("video"))
            files.append(value);
    }
    QStringList texts;
    for (const auto &name : {QStringLiteral("text"), QStringLiteral("cta")}) {
        const auto text = field(name).toString();
        if (!text.trimmed().isEmpty())
            texts.append(text);
    }
    if (files.isEmpty() && texts.isEmpty())
        return;
    m_sendingId = id;
    m_error.clear();
    emit changed();
    downloadNext(client, client->profile(), chatJid, files, {}, texts, std::make_shared<QTemporaryDir>());
}

// Everything is here before anything goes out: a file the CRM lost must not
// leave somebody with half an answer.
void QuickReplies::downloadNext(RpcClient *client, const QString &profile, const QString &chatJid, QJsonArray files,
                                QVariantList ready, const QStringList &texts, std::shared_ptr<QTemporaryDir> folder)
{
    if (files.isEmpty()) {
        // folder is held until the last part has gone, then deleted.
        client->sendQuickReply(profile, chatJid, ready, texts, [self = QPointer(this), folder](const QString &error) {
            if (self)
                self->finish(error);
        });
        return;
    }
    const auto file = files.takeAt(0).toObject();
    const auto name = file.value(QStringLiteral("name")).toString();
    if (!safeName(name) || !folder->isValid()) {
        finish(tr("Nothing was sent: could not download %1 from the CRM.").arg(name));
        return;
    }
    auto url = m_base;
    url.setPath(QStringLiteral("/ventas/") + name, QUrl::DecodedMode);
    auto *reply = get(m_network, url, maxFileBytes);
    connect(reply, &QNetworkReply::finished, this,
            [this, reply, client = QPointer(client), profile, chatJid, files, ready, texts, folder, file, name]() mutable {
        reply->deleteLater();
        const auto path = folder->filePath(name);
        const auto bytes = reply->readAll();
        QFile out(path);
        // A page where a file should be is a site's way of saying "not found".
        const bool page = reply->header(QNetworkRequest::ContentTypeHeader).toString().startsWith(QStringLiteral("text/html"));
        if (client == nullptr || reply->error() != QNetworkReply::NoError || page || bytes.isEmpty()
            || !out.open(QIODevice::WriteOnly) || out.write(bytes) != bytes.size() || !out.flush()) {
            finish(tr("Nothing was sent: could not download %1 from the CRM.").arg(name));
            return;
        }
        out.close();
        ready.append(QVariantMap{{QStringLiteral("path"), path},
                                 {QStringLiteral("document"), file.value(QStringLiteral("kind")).toString() == QStringLiteral("document")}});
        downloadNext(client, profile, chatJid, files, ready, texts, folder);
    });
}

void QuickReplies::finish(const QString &error)
{
    m_sendingId.clear();
    m_error = error;
    emit changed();
    emit finished(error.isEmpty());
}
