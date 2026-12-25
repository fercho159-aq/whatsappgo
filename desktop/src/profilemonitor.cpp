#include "profilemonitor.h"

#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QSet>

#include <utility>

namespace {
QJsonObject disconnectedError()
{
    return {{QStringLiteral("code"), QStringLiteral("disconnected")},
            {QStringLiteral("message"), ProfileMonitor::tr("The background service disconnected.")}};
}
}

ProfileMonitor::ProfileMonitor(const QString &profile, const QString &socketPath, QObject *parent)
    : QObject(parent)
    , m_profile(profile)
    , m_socketPath(socketPath)
{
    m_reconnectTimer.setInterval(1500);
    m_reconnectTimer.setSingleShot(true);
    m_refreshTimer.setInterval(40);
    m_refreshTimer.setSingleShot(true);

    connect(&m_reconnectTimer, &QTimer::timeout, this, &ProfileMonitor::connectSocket);
    connect(&m_refreshTimer, &QTimer::timeout, this, [this] {
        refresh();
        refreshChats();
    });
    connect(&m_socket, &QLocalSocket::connected, this, [this] {
        presentNotifications();
        refresh();
        refreshChats();
    });
    connect(&m_socket, &QLocalSocket::disconnected, this, [this] {
        m_pendingId.clear();
        m_refreshAgain = false;
        m_buffer.clear();
        const auto abandoned = std::exchange(m_pending, {});
        for (const auto &callback : abandoned)
            callback(QJsonValue(), disconnectedError());
        if (!m_reconnectTimer.isActive())
            m_reconnectTimer.start();
    });
    connect(&m_socket, &QLocalSocket::errorOccurred, this, [this](QLocalSocket::LocalSocketError error) {
        if (error == QLocalSocket::ServerNotFoundError || error == QLocalSocket::ConnectionRefusedError)
            emit backendUnavailable(m_profile);
        if (!m_reconnectTimer.isActive())
            m_reconnectTimer.start();
    });
    connect(&m_socket, &QLocalSocket::readyRead, this, [this] {
        m_buffer += m_socket.readAll();
        while (true) {
            const auto newline = m_buffer.indexOf('\n');
            if (newline < 0)
                break;
            const auto line = m_buffer.left(newline);
            m_buffer.remove(0, newline + 1);
            if (!line.trimmed().isEmpty())
                processLine(line);
        }
    });
    // Defer the first attempt until the owner has connected backendUnavailable;
    // QLocalSocket may report a missing server synchronously.
    QTimer::singleShot(0, this, &ProfileMonitor::connectSocket);
}

ProfileMonitor::~ProfileMonitor()
{
    shutdown();
}

void ProfileMonitor::shutdown()
{
    m_reconnectTimer.stop();
    m_refreshTimer.stop();
    // Drop the socket's own signals first: aborting a connected socket emits
    // disconnected and errorOccurred, and those handlers would start the
    // reconnect timer again on an object that is about to go.
    m_socket.disconnect();
    m_socket.abort();
    m_pendingId.clear();
    m_refreshAgain = false;
    // Dropped rather than answered: the owner may already be half destroyed.
    m_pending.clear();
}

void ProfileMonitor::connectSocket()
{
    if (m_socket.state() == QLocalSocket::UnconnectedState)
        m_socket.connectToServer(m_socketPath, QIODevice::ReadWrite);
}

void ProfileMonitor::refresh()
{
    if (m_socket.state() != QLocalSocket::ConnectedState)
        return;
    if (!m_pendingId.isEmpty()) {
        m_refreshAgain = true;
        return;
    }
    m_pendingId = QStringLiteral("unread-%1").arg(++m_requestId);
    const QJsonObject request{{QStringLiteral("version"), 1},
                              {QStringLiteral("id"), m_pendingId},
                              {QStringLiteral("method"), QStringLiteral("chats.unread_count")},
                              {QStringLiteral("params"), QJsonObject{}}};
    m_socket.write(QJsonDocument(request).toJson(QJsonDocument::Compact) + '\n');
}

// The window watches every other profile through this connection, and a
// daemon it starts for one of them presents notifications. One it finds
// already running may have been started without them - by the MCP server, or
// as a service - so this asks it to present them for as long as the window
// keeps the connection open. The answer carries an id no refresh waits for and
// is dropped, as is the error from a daemon too old to know the request.
void ProfileMonitor::presentNotifications()
{
    const QJsonObject request{{QStringLiteral("version"), 1},
                              {QStringLiteral("id"), QStringLiteral("present-%1").arg(++m_requestId)},
                              {QStringLiteral("method"), QStringLiteral("notifications.present")},
                              {QStringLiteral("params"), QJsonObject{}}};
    m_socket.write(QJsonDocument(request).toJson(QJsonDocument::Compact) + '\n');
}

void ProfileMonitor::request(const QString &method, const QJsonObject &params, Callback callback)
{
    if (!connected()) {
        if (callback)
            callback(QJsonValue(), disconnectedError());
        return;
    }
    const auto id = QStringLiteral("request-%1").arg(++m_requestId);
    if (callback)
        m_pending.insert(id, std::move(callback));
    const QJsonObject request{{QStringLiteral("version"), 1},
                              {QStringLiteral("id"), id},
                              {QStringLiteral("method"), method},
                              {QStringLiteral("params"), params}};
    m_socket.write(QJsonDocument(request).toJson(QJsonDocument::Compact) + '\n');
}

void ProfileMonitor::watchChats(bool watch)
{
    if (m_watchingChats == watch)
        return;
    m_watchingChats = watch;
    refreshChats();
}

void ProfileMonitor::loadMoreChats()
{
    if (!m_watchingChats || !m_moreChats || m_chatsInFlight)
        return;
    m_chatsWanted += chatPageSize;
    refreshChats();
}

void ProfileMonitor::refreshChats()
{
    if (!m_watchingChats || !connected())
        return;
    if (m_chatsInFlight) {
        m_chatsAgain = true;
        return;
    }
    m_chatsInFlight = true;
    m_chatsAgain = false;
    fetchChats({}, m_chatsWanted);
}

void ProfileMonitor::fetchChats(QVariantList loaded, int wanted)
{
    const int offset = static_cast<int>(loaded.size());
    const int limit = qMin(wanted - offset, chatListCeiling);
    request(QStringLiteral("chats.list"),
            {{QStringLiteral("limit"), limit}, {QStringLiteral("offset"), offset},
             {QStringLiteral("query"), QString()}},
            [this, loaded, wanted, limit](const QJsonValue &result, const QJsonObject &error) mutable {
                if (error.isEmpty()) {
                    const auto page = result.toArray().toVariantList();
                    loaded.append(page);
                    if (page.size() >= limit && loaded.size() < wanted) {
                        fetchChats(std::move(loaded), wanted);
                        return;
                    }
                    m_moreChats = loaded.size() >= wanted;
                    // A chat that moved up between two pieces is in both.
                    QSet<QString> listed;
                    m_chats.clear();
                    for (const auto &entry : std::as_const(loaded)) {
                        const auto jid = entry.toMap().value(QStringLiteral("jid")).toString();
                        if (listed.contains(jid))
                            continue;
                        listed.insert(jid);
                        m_chats.append(entry);
                    }
                }
                m_chatsInFlight = false;
                if (error.isEmpty())
                    emit chatsChanged(m_profile);
                if (m_chatsAgain)
                    refreshChats();
            });
}

void ProfileMonitor::processLine(const QByteArray &line)
{
    const auto document = QJsonDocument::fromJson(line);
    if (!document.isObject())
        return;
    const auto object = document.object();
    if (object.contains(QStringLiteral("event"))) {
        const auto event = object.value(QStringLiteral("event")).toString();
        // A receipt is how this account learns that it read something on
        // another device: the daemon recalculates the conversation's unread
        // count and reports the receipt, and without it the tab kept its badge.
        if (event == QStringLiteral("message.upsert") || event == QStringLiteral("chat.updated")
            || event == QStringLiteral("message.receipt") || event == QStringLiteral("chat.deleted")
            || event == QStringLiteral("schedule.updated")
            || event == QStringLiteral("history.synced") || event == QStringLiteral("directory.synced")) {
            // Restarting a running timer would hold the badge and the
            // unified inbox back for as long as messages keep arriving.
            if (!m_pendingId.isEmpty())
                m_refreshAgain = true;
            else if (!m_refreshTimer.isActive())
                m_refreshTimer.start();
        } else if (event == QStringLiteral("notification.received")) {
            emit notificationReceived(m_profile, object.value(QStringLiteral("data")).toObject());
        }
        return;
    }
    const auto id = object.value(QStringLiteral("id")).toString();
    if (const auto callback = m_pending.take(id)) {
        callback(object.value(QStringLiteral("result")), object.value(QStringLiteral("error")).toObject());
        return;
    }
    if (id != m_pendingId)
        return;
    m_pendingId.clear();
    if (m_refreshAgain) {
        m_refreshAgain = false;
        m_refreshTimer.start();
    }
    if (!object.value(QStringLiteral("error")).toObject().isEmpty())
        return;
    const auto next = object.value(QStringLiteral("result")).toObject().value(QStringLiteral("count")).toInt();
    if (next != m_count) {
        m_count = next;
        emit countChanged(m_profile, m_count);
    }
}
