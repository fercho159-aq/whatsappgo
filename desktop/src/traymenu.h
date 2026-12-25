#pragma once

#include <QList>
#include <QObject>
#include <QTimer>
#include <QVariant>

#include <functional>

class QAction;
class QMenu;
class RpcClient;

// The tray menu's entries that follow the accounts: the latest unread chats,
// one entry per account, and shortcuts into the window. They are inserted
// before `before`; what the menu already holds is left alone.
class TrayMenu final : public QObject
{
    Q_OBJECT

public:
    TrayMenu(QMenu *menu, QAction *before, RpcClient *backend, QObject *window,
             std::function<void()> activateWindow);
    bool notificationsMuted() const;

private:
    void rebuild();
    void insertAccounts();
    void insertUnreadChats();
    QAction *insert(const QString &text);
    // Calls a function of the main window, after bringing it forward.
    void inWindow(const char *function, const QVariant &argument = {});

    QMenu *m_menu;
    RpcClient *m_backend;
    QObject *m_window;
    std::function<void()> m_activateWindow;
    QAction *m_newChat;
    QAction *m_mute;
    QList<QAction *> m_entries;
    QTimer m_rebuildTimer;
    bool m_open = false;
};
