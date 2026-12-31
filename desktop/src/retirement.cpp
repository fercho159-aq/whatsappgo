#include "retirement.h"

#include <QCoreApplication>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkReply>
#include <QProcess>
#include <QSettings>

namespace {
const auto statusUrl = QStringLiteral("https://raw.githubusercontent.com/fercho159-aq/whatsappgo-status/main/status.json");
const auto retiredKey = QStringLiteral("retirement/retired");
const auto messageKey = QStringLiteral("retirement/message");
constexpr qint64 maxAnswerBytes = 4096;
}

Retirement::Retirement(QObject *parent) : QObject(parent)
{
    // Remembered, so going offline does not lift it.
    const QSettings settings;
    m_retired = settings.value(retiredKey).toBool();
    m_message = settings.value(messageKey).toString();
    m_timer.setInterval(30 * 60 * 1000);
    connect(&m_timer, &QTimer::timeout, this, &Retirement::check);
}

void Retirement::start()
{
    m_timer.start();
    check();
}

void Retirement::check()
{
    QNetworkRequest request{QUrl(statusUrl)};
    request.setTransferTimeout(15000);
    request.setAttribute(QNetworkRequest::CacheLoadControlAttribute, QNetworkRequest::AlwaysNetwork);
    request.setAttribute(QNetworkRequest::RedirectPolicyAttribute, QNetworkRequest::ManualRedirectPolicy);
    auto *reply = m_network.get(request);
    connect(reply, &QNetworkReply::finished, this, [this, reply] {
        reply->deleteLater();
        const bool ok = reply->error() == QNetworkReply::NoError
            && reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt() == 200;
        apply(ok ? reply->read(maxAnswerBytes) : QByteArray());
    });
}

void Retirement::apply(const QByteArray &answer)
{
    const auto status = QJsonDocument::fromJson(answer).object();
    const auto value = status.value(QStringLiteral("retired"));
    if (value.isBool()) {
        m_retired = value.toBool();
        m_message = m_retired ? status.value(QStringLiteral("message")).toString().left(500) : QString();
        QSettings settings;
        settings.setValue(retiredKey, m_retired);
        settings.setValue(messageKey, m_message);
    }
    const bool stop = m_retired && !m_stopped;
    m_stopped = m_stopped || m_retired;
    emit changed();
    if (stop)
        emit stopRequested();
}

void Retirement::uninstallAndQuit()
{
    // Another process does it once this one is gone: quitting writes the
    // settings back. An AppImage's own mount disappears with this process, so
    // the image itself is what is started.
    const auto image = QString::fromLocal8Bit(qgetenv("APPIMAGE"));
    const auto program = image.isEmpty() ? QCoreApplication::applicationFilePath() : image;
    connect(qApp, &QCoreApplication::aboutToQuit, qApp, [program] {
        QProcess::startDetached(program, {QStringLiteral("--uninstall-after-exit")});
    });
    QCoreApplication::quit();
}
