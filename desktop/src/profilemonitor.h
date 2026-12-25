#pragma once

#include <QByteArray>
#include <QHash>
#include <QJsonObject>
#include <QJsonValue>
#include <QLocalSocket>
#include <QObject>
#include <QTimer>
#include <QVariantList>

#include <functional>

// A lightweight second RPC connection keeps an account's unread total live
// even while another account is selected in the main window. It also carries
// what has to outlive that selection: the account's part of the unified inbox,
// and requests for an account that is not the open one.
class ProfileMonitor final : public QObject
{
    Q_OBJECT

public:
    explicit ProfileMonitor(const QString &profile, const QString &socketPath, QObject *parent = nullptr);
    int count() const { return m_count; }
    using Callback = std::function<void(const QJsonValue &, const QJsonObject &)>;
    bool connected() const { return m_socket.state() == QLocalSocket::ConnectedState; }
    // The callback is always answered, with an error when the connection is
    // down or goes down, except when the monitor itself is being destroyed.
    void request(const QString &method, const QJsonObject &params, Callback callback = {});
    // The conversation list is only kept while somebody is looking at it.
    void watchChats(bool watch);
    void loadMoreChats();
    const QVariantList &chats() const { return m_chats; }
    // Stops every source of work before the monitor is destroyed. deleteLater
    // keeps the object alive until the event loop returns, and the socket and
    // timers below keep reporting on an account that no longer exists.
    void shutdown();
    // Destruction has to be as quiet as an explicit shutdown: a monitor left
    // connected tears its socket down inside ~QLocalSocket, and the handlers
    // above would run against half-destroyed members.
    ~ProfileMonitor() override;

signals:
    void countChanged(const QString &profile, int count);
    void chatsChanged(const QString &profile);
    void backendUnavailable(const QString &profile);
    void notificationReceived(const QString &profile, const QJsonObject &notification);

private:
    void connectSocket();
    void refresh();
    void presentNotifications();
    void refreshChats();
    void fetchChats(QVariantList loaded, int wanted);
    void processLine(const QByteArray &line);

    QString m_profile;
    QString m_socketPath;
    QLocalSocket m_socket;
    QTimer m_reconnectTimer;
    QTimer m_refreshTimer;
    QByteArray m_buffer;
    quint64 m_requestId = 0;
    QString m_pendingId;
    bool m_refreshAgain = false;
    int m_count = -1;
    QHash<QString, Callback> m_pending;
    static constexpr int chatPageSize = 200;
    // The most the daemon will return in one answer.
    static constexpr int chatListCeiling = 500;
    QVariantList m_chats;
    int m_chatsWanted = chatPageSize;
    bool m_watchingChats = false;
    bool m_chatsInFlight = false;
    bool m_chatsAgain = false;
    bool m_moreChats = false;
};
