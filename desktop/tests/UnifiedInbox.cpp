#include "rpcclient.h"

#include "TestSupport.h"
#include <QCoreApplication>
#include <QDir>
#include <QElapsedTimer>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLocalServer>
#include <QLocalSocket>
#include <QPointer>
#include <QSettings>
#include <QTemporaryDir>

#include <functional>

namespace {
int failures = 0;

void check(bool condition, const char *what)
{
    if (!condition) {
        qWarning("FAILED: %s", what);
        ++failures;
    }
}

bool waitFor(const std::function<bool()> &done)
{
    QElapsedTimer waited;
    waited.start();
    while (!done() && waited.elapsed() < 5000)
        QCoreApplication::processEvents(QEventLoop::AllEvents, 20);
    return done();
}

void settle()
{
    QElapsedTimer waited;
    waited.start();
    while (waited.elapsed() < 250)
        QCoreApplication::processEvents(QEventLoop::AllEvents, 20);
}

QJsonObject chat(const QString &jid, const QString &title, qint64 at, int unread = 0, bool pinned = false)
{
    return {{QStringLiteral("jid"), jid}, {QStringLiteral("title"), title},
            {QStringLiteral("last_message_at"), at}, {QStringLiteral("unread_count"), unread},
            {QStringLiteral("pinned"), pinned}};
}

// One account's daemon, reduced to what the inbox asks of it.
class Daemon
{
public:
    Daemon(const QString &profile, const QJsonArray &chats)
        : m_chats(chats)
    {
        listening = m_server.listen(RpcClient::socketPathForProfile(profile));
        QObject::connect(&m_server, &QLocalServer::newConnection, &m_server, [this] {
            auto *socket = m_server.nextPendingConnection();
            QObject::connect(socket, &QLocalSocket::readyRead, socket, [this, socket] {
                while (socket->canReadLine())
                    answer(socket, QJsonDocument::fromJson(socket->readLine()).object());
            });
        });
    }

    void finishSend()
    {
        if (m_sender)
            reply(m_sender, m_sendId, QJsonObject{{QStringLiteral("id"), QStringLiteral("sent")}});
    }
    bool senderConnected() const { return m_sender && m_sender->state() == QLocalSocket::ConnectedState; }
    void announce()
    {
        announce(QStringLiteral("chat.updated"), {});
    }
    void announce(const QString &event, const QJsonObject &data)
    {
        for (auto *socket : m_server.findChildren<QLocalSocket *>()) {
            socket->write(QJsonDocument(QJsonObject{{QStringLiteral("version"), 1},
                                                    {QStringLiteral("event"), event},
                                                    {QStringLiteral("data"), data}})
                              .toJson(QJsonDocument::Compact) + '\n');
        }
    }
    QStringList asked;
    int lists = 0;
    QJsonArray &chats() { return m_chats; }
    bool listening = false;

private:
    static void reply(QLocalSocket *socket, const QJsonValue &id, const QJsonValue &result)
    {
        socket->write(QJsonDocument(QJsonObject{{QStringLiteral("version"), 1}, {QStringLiteral("id"), id},
                                                {QStringLiteral("result"), result}})
                          .toJson(QJsonDocument::Compact) + '\n');
    }

    void answer(QLocalSocket *socket, const QJsonObject &request)
    {
        const auto method = request.value(QStringLiteral("method")).toString();
        const auto params = request.value(QStringLiteral("params")).toObject();
        QJsonValue result = QJsonObject{};
        if (method == QStringLiteral("status.get")) {
            result = QJsonObject{{QStringLiteral("state"), QStringLiteral("connected")},
                                 {QStringLiteral("connected"), true}, {QStringLiteral("logged_in"), true}};
        } else if (method == QStringLiteral("chats.list")) {
            const int offset = params.value(QStringLiteral("offset")).toInt();
            const int limit = params.value(QStringLiteral("limit")).toInt();
            QJsonArray page;
            if (!params.value(QStringLiteral("archived")).toBool()) {
                ++lists;
                for (int row = offset; row < m_chats.size() && page.size() < limit; ++row)
                    page.append(m_chats.at(row));
            }
            result = page;
        } else if (method == QStringLiteral("chats.search")) {
            QJsonArray hits;
            for (const auto &entry : std::as_const(m_chats)) {
                if (entry.toObject().value(QStringLiteral("title")).toString()
                        .contains(params.value(QStringLiteral("query")).toString(), Qt::CaseInsensitive))
                    hits.append(entry);
            }
            result = hits;
        } else if (method == QStringLiteral("message.send")) {
            m_sender = socket;
            m_sendId = request.value(QStringLiteral("id"));
            asked.append(method);
            return; // Answered by finishSend().
        } else if (method == QStringLiteral("chat.pin")) {
            asked.append(method + QLatin1Char(' ') + params.value(QStringLiteral("chat_jid")).toString());
        }
        reply(socket, request.value(QStringLiteral("id")), result);
    }

    QLocalServer m_server;
    QJsonArray m_chats;
    QPointer<QLocalSocket> m_sender;
    QJsonValue m_sendId;
};

QStringList rows(ChatListModel *model)
{
    QStringList found;
    for (int row = 0; row < model->count(); ++row) {
        const auto entry = model->at(row);
        found.append(entry.value(QStringLiteral("account_profile")).toString() + QLatin1Char(':')
                     + entry.value(QStringLiteral("title")).toString());
    }
    return found;
}
}

int main(int argc, char **argv)
{
    QCoreApplication app(argc, argv);
    QCoreApplication::setOrganizationName(QStringLiteral("WhatsAppGo"));
    QCoreApplication::setApplicationName(QStringLiteral("UnifiedInboxTest"));
    QTemporaryDir runtime(shortTempTemplate(QStringLiteral("wag-unified")));
    if (!runtime.isValid())
        return testFatal("could not create a temporary runtime directory");
    qputenv("XDG_RUNTIME_DIR", runtime.path().toUtf8());
    qputenv("WHATSAPPGO_BACKEND", "/bin/false");
    qunsetenv("WHATSAPPGO_DISABLE_PROFILE_MONITORS");
    QSettings::setDefaultFormat(QSettings::IniFormat);
    QSettings::setPath(QSettings::IniFormat, QSettings::UserScope, runtime.path());
    if (!QDir(runtime.path()).mkpath(QStringLiteral("whatsappgo")))
        return testFatal("could not create the socket directory");

    // Maria writes to two of the accounts: two conversations, not one.
    const auto maria = QStringLiteral("maria@s.whatsapp.net");
    QJsonArray many;
    for (int row = 0; row < 450; ++row)
        many.append(chat(QStringLiteral("c%1@s.whatsapp.net").arg(row), QStringLiteral("C%1").arg(row), 1000 - row));
    Daemon home(QStringLiteral("default"), {chat(maria, QStringLiteral("Maria"), 5000, 2),
                                            chat(QStringLiteral("ana@s.whatsapp.net"), QStringLiteral("Ana"), 3000)});
    Daemon work(QStringLiteral("work"), {chat(QStringLiteral("boss@s.whatsapp.net"), QStringLiteral("Boss"), 2000, 0, true),
                                         chat(maria, QStringLiteral("Maria"), 4000)});
    Daemon shop(QStringLiteral("shop"), many);
    if (!home.listening || !work.listening || !shop.listening)
        return testFatal("could not listen on the sockets");
    QSettings().setValue(QStringLiteral("accounts/profiles"),
                         QStringList{QStringLiteral("default"), QStringLiteral("work"), QStringLiteral("shop")});

    {
        RpcClient client(QString{}, QString{});
        auto *model = qobject_cast<ChatListModel *>(client.unifiedChatListModel());
        QStringList errors;
        QObject::connect(&client, &RpcClient::errorOccurred, &app, [&](const QString &message) { errors.append(message); });

        check(waitFor([&] { return client.loggedIn(); }), "the open account connects");
        settle();
        check(!client.unifiedInbox() && model->count() == 0 && shop.lists == 0,
              "the other accounts' chats are not read until the unified inbox is opened");

        client.setUnifiedInbox(true);
        check(waitFor([&] { return model->count() == 204; }), "three accounts share one list, a page of each");
        check(rows(model).mid(0, 5) == QStringList({QStringLiteral("work:Boss"), QStringLiteral("default:Maria"),
                                                    QStringLiteral("work:Maria"), QStringLiteral("default:Ana"),
                                                    QStringLiteral("shop:C0")}),
              "pinned chats lead, the rest follow by time, and a contact of two accounts has two rows");

        client.loadMoreUnifiedChats();
        check(waitFor([&] { return model->count() == 404; }), "scrolling loads another page");
        client.loadMoreUnifiedChats();
        check(waitFor([&] { return model->count() == 454; }), "a list longer than one answer is read in pieces");

        client.setChatListFilter(QStringLiteral("unread"));
        check(rows(model) == QStringList{QStringLiteral("default:Maria")}, "the filter applies to every account");
        client.setChatListFilter(QStringLiteral("all"));

        client.setProfileUnified(QStringLiteral("shop"), false);
        check(model->count() == 4 && client.unifiedProfiles().size() == 2, "an account can be left out");

        client.setChatPinned(maria, true, QStringLiteral("work"));
        check(waitFor([&] { return work.asked.contains(QStringLiteral("chat.pin ") + maria); })
                  && home.asked.isEmpty() && client.profile() == QStringLiteral("default"),
              "an action on a row reaches the account it belongs to without opening it");

        work.chats().append(chat(QStringLiteral("new@s.whatsapp.net"), QStringLiteral("New"), 9000));
        work.announce();
        check(waitFor([&] { return rows(model).value(1) == QStringLiteral("work:New"); }),
              "a chat that changes in another account moves in the list");

        client.searchChats(QStringLiteral("maria"));
        check(waitFor([&] { return client.chatSearchHits().size() == 2; }), "a search covers every included account");
        check(client.chatSearchHits().value(1).toMap().value(QStringLiteral("account_profile")).toString()
                  == QStringLiteral("work"), "a hit says which account it was found in");
        client.searchChats(QString());

        // The answer to a send comes after another account was opened.
        QString finishedIn;
        bool sent = false;
        QObject::connect(&client, &RpcClient::textSendFinished, &app,
                         [&](const QString &profile, const QString &, const QString &, const QString &, bool success) {
                             finishedIn = profile;
                             sent = success;
                         });
        client.openChatIn(QStringLiteral("default"), maria, QStringLiteral("Maria"));
        client.sendMessage(QStringLiteral("hello"));
        check(waitFor([&] { return home.asked.contains(QStringLiteral("message.send")); }), "the message is sent");
        client.openChatIn(QStringLiteral("work"), maria, QStringLiteral("Maria"));
        check(waitFor([&] { return client.loggedIn()
                                && client.selectedChat().value(QStringLiteral("jid")).toString() == maria; })
                  && client.profile() == QStringLiteral("work") && client.unifiedInbox()
                  && client.selectedChat().value(QStringLiteral("title")).toString() == QStringLiteral("Maria"),
              "a row opens its chat in its own account and stays in the unified inbox");
        settle();
        check(finishedIn.isEmpty() && home.senderConnected() && !client.busy(),
              "the send keeps its connection, and the new chat's composer is free");
        home.finishSend();
        check(waitFor([&] { return !finishedIn.isEmpty(); }) && sent && finishedIn == QStringLiteral("default"),
              "a send answered after the switch is reported as sent");
        check(errors.isEmpty(), "none of it is reported as an error");
        for (const auto &error : std::as_const(errors))
            qWarning("  reported: %s", qPrintable(error));

        // The open account's notification reaches both of its connections, and
        // the other account has only one.
        QStringList notified;
        QObject::connect(&client, &RpcClient::notificationRequested, &app,
                         [&notified](const QString &profile, const QString &jid, const QString &title, const QString &body) {
                             notified << QStringList{profile, jid, title, body}.join(QLatin1Char('|'));
                         });
        const auto notification = [&maria](const QString &handled) {
            return QJsonObject{{QStringLiteral("chat_jid"), maria}, {QStringLiteral("title"), QStringLiteral("Maria")},
                               {QStringLiteral("body"), QStringLiteral("Hi")}, {QStringLiteral("handled"), handled}};
        };
        home.announce(QStringLiteral("notification.received"), notification(QStringLiteral("0")));
        check(waitFor([&] { return !notified.isEmpty(); })
                  && notified.value(0) == QStringLiteral("default|%1|Maria — Main account|Hi").arg(maria),
              "an account that is not open notifies too, and says which it is");
        work.announce(QStringLiteral("notification.received"), notification(QStringLiteral("0")));
        work.announce(QStringLiteral("notification.received"), notification(QStringLiteral("1")));
        settle();
        check(notified.size() == 2 && notified.value(1).startsWith(QStringLiteral("work|")),
              "the open account notifies once, and never what its service already showed");

        client.setProfileUnified(QStringLiteral("default"), false);
        client.setProfileUnified(QStringLiteral("work"), false);
        check(client.unifiedProfiles() == QStringList{QStringLiteral("work")}, "the last account cannot be left out");
    }
    {
        RpcClient client(QString{}, QString{});
        check(client.unifiedInbox() && client.unifiedProfiles().size() == 1, "the inbox and its accounts are remembered");
        client.addProfile(QStringLiteral("Fourth"));
        check(client.profiles().size() == 4 && !client.unifiedInbox() && client.profile() == QStringLiteral("fourth")
                  && client.unifiedProfiles().contains(QStringLiteral("fourth")),
              "a new account opens on its own screen to be linked, and joins the inbox");
    }
    return failures == 0 ? EXIT_SUCCESS : EXIT_FAILURE;
}
