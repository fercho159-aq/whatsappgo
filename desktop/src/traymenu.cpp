#include "traymenu.h"

#include "rpcclient.h"

#include <QAction>
#include <QMenu>

namespace {

constexpr int unreadChatsShown = 5;
constexpr int titleLength = 32;

QString withCount(const QString &text, int count)
{
    return count > 0 ? QStringLiteral("%1 (%2)").arg(text).arg(count) : text;
}

// A menu reads "&" as the mark of a shortcut letter.
QString menuText(QString text)
{
    text = text.simplified();
    if (text.size() > titleLength)
        text = text.left(titleLength - 1).trimmed() + QChar(0x2026);
    return text.replace(QLatin1Char('&'), QStringLiteral("&&"));
}

} // namespace

TrayMenu::TrayMenu(QMenu *menu, QAction *before, RpcClient *backend, QObject *window,
                   std::function<void()> activateWindow)
    : QObject(menu), m_menu(menu), m_backend(backend), m_window(window),
      m_activateWindow(std::move(activateWindow))
{
    m_newChat = new QAction(tr("New chat"), this);
    connect(m_newChat, &QAction::triggered, this, [this] { inWindow("openNewChat"); });
    m_mute = new QAction(tr("Mute notifications until I quit"), this);
    m_mute->setCheckable(true);
#ifdef Q_OS_LINUX
    // The background service presents them there, not this window.
    m_mute->setVisible(false);
#endif
    auto *settings = new QAction(tr("Settings"), this);
    connect(settings, &QAction::triggered, this, [this] { inWindow("openAppSettings"); });
    menu->insertActions(before, {m_newChat, m_mute, settings});
    menu->insertSeparator(before);

    // Never while the menu is open: a row that moves under the pointer opens
    // the wrong chat. The delay after it closes also lets a click arrive
    // before the entry it was made on is replaced.
    m_rebuildTimer.setSingleShot(true);
    m_rebuildTimer.setInterval(300);
    connect(&m_rebuildTimer, &QTimer::timeout, this, [this] {
        if (!m_open)
            rebuild();
    });
    connect(menu, &QMenu::aboutToShow, this, [this] { m_open = true; });
    connect(menu, &QMenu::aboutToHide, this, [this] {
        m_open = false;
        m_rebuildTimer.start();
    });
    const auto later = [this] {
        if (!m_rebuildTimer.isActive())
            m_rebuildTimer.start();
    };
    connect(backend, &RpcClient::unreadChatsChanged, this, later);
    connect(backend, &RpcClient::profileUnreadCountsChanged, this, later);
    connect(backend, &RpcClient::profilesChanged, this, later);
    connect(backend, &RpcClient::profileDisplayNamesChanged, this, later);
    connect(backend, &RpcClient::profileChanged, this, later);
    connect(backend, &RpcClient::unifiedInboxChanged, this, later);
    connect(backend, &RpcClient::unifiedProfilesChanged, this, later);
    connect(backend, &RpcClient::statusChanged, this, later);
    backend->watchUnreadChats();
    rebuild();
}

bool TrayMenu::notificationsMuted() const
{
    return m_mute->isChecked();
}

void TrayMenu::rebuild()
{
    for (auto *entry : std::as_const(m_entries)) {
        m_menu->removeAction(entry);
        entry->deleteLater();
    }
    m_entries.clear();
    m_newChat->setEnabled(m_backend->loggedIn() || m_backend->unifiedInbox());
    insertUnreadChats();
    insertAccounts();
}

void TrayMenu::insertUnreadChats()
{
    const auto chats = m_backend->unreadChats(unreadChatsShown);
    if (chats.isEmpty())
        return;
    insert(tr("Unread"))->setEnabled(false);
    const auto names = m_backend->profileDisplayNames();
    for (const auto &entry : chats) {
        const auto chat = entry.toMap();
        const auto jid = chat.value(QStringLiteral("jid")).toString();
        const auto profile = chat.value(QStringLiteral("account_profile")).toString();
        QVariant shown = chat.value(QStringLiteral("title"));
        if (m_window != nullptr) {
            QMetaObject::invokeMethod(m_window, "friendlyTitle", Q_RETURN_ARG(QVariant, shown),
                                      Q_ARG(QVariant, shown), Q_ARG(QVariant, jid));
        }
        const auto title = shown.toString();
        auto text = menuText(title);
        if (m_backend->profiles().size() > 1)
            text += QStringLiteral(" — ") + menuText(names.value(profile, profile).toString());
        connect(insert(withCount(text, chat.value(QStringLiteral("unread_count")).toInt())),
                &QAction::triggered, this, [this, profile, jid, title] {
            inWindow("showSection", QStringLiteral("chats"));
            m_backend->openChatIn(profile, jid, title);
        });
    }
    insert({})->setSeparator(true);
}

void TrayMenu::insertAccounts()
{
    const auto profiles = m_backend->profiles();
    if (profiles.size() < 2)
        return;
    const auto names = m_backend->profileDisplayNames();
    const auto counts = m_backend->profileUnreadCounts();
    int unified = 0;
    for (const auto &profile : m_backend->unifiedProfiles())
        unified += counts.value(profile).toInt();
    auto *all = insert(withCount(tr("All accounts"), unified));
    all->setCheckable(true);
    all->setChecked(m_backend->unifiedInbox());
    connect(all, &QAction::triggered, this, [this] { inWindow("showUnifiedInbox"); });
    for (const auto &profile : profiles) {
        auto *account = insert(withCount(menuText(names.value(profile, profile).toString()),
                                         counts.value(profile).toInt()));
        account->setCheckable(true);
        account->setChecked(!m_backend->unifiedInbox() && profile == m_backend->profile());
        connect(account, &QAction::triggered, this, [this, profile] {
            inWindow("showSection", QStringLiteral("chats"));
            inWindow("switchProfile", profile);
        });
    }
    insert({})->setSeparator(true);
}

QAction *TrayMenu::insert(const QString &text)
{
    auto *entry = new QAction(text, this);
    m_menu->insertAction(m_newChat, entry);
    m_entries.append(entry);
    return entry;
}

void TrayMenu::inWindow(const char *function, const QVariant &argument)
{
    if (m_window == nullptr)
        return;
    m_activateWindow();
    if (argument.isValid())
        QMetaObject::invokeMethod(m_window, function, Q_ARG(QVariant, argument));
    else
        QMetaObject::invokeMethod(m_window, function);
}
