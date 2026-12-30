#include "quickreplies.h"
#include "rpcclient.h"

#include "TestSupport.h"
#include <QElapsedTimer>
#include <QFile>
#include <QGuiApplication>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLocalServer>
#include <QLocalSocket>
#include <QTcpServer>
#include <QTcpSocket>
#include <QTemporaryDir>

// A quick reply goes to a customer in one click, so what this checks is what
// leaves: the parts in order, and nothing at all when a file is missing.
namespace {
int failures = 0;

void check(bool condition, const char *what)
{
    if (!condition) {
        qWarning("FAILED: %s", what);
        ++failures;
    }
}

template<typename Condition>
bool waitFor(Condition condition)
{
    QElapsedTimer clock;
    clock.start();
    while (!condition() && clock.elapsed() < 5000)
        QCoreApplication::processEvents(QEventLoop::AllEvents, 20);
    return condition();
}

const QByteArray templates = R"([
 {"templateId":"about","label":"Nosotros","icon":"A","active":true,"account":null,"text":"hola","cta":"cierre",
  "files":[{"name":"about.pdf","kind":"document"},{"name":"photo.png","kind":"image"}],
  "labelEn":"About","textEn":"hello","ctaEn":"","filesEn":[{"name":"clip.mp4","kind":"video"}]},
 {"templateId":"lost","label":"Lost","icon":"L","active":true,"account":null,"text":"no","cta":"",
  "files":[{"name":"about.pdf","kind":"document"},{"name":"gone.pdf","kind":"document"}]},
 {"templateId":"evil","label":"Evil","icon":"E","active":true,"account":null,"text":"no","cta":"",
  "files":[{"name":"../about.pdf","kind":"document"}]},
 {"templateId":"off","label":"Off","icon":"O","active":false,"account":null,"text":"no","cta":"","files":[]},
 {"templateId":"other","label":"Other","icon":"O","active":true,"account":"ingles","text":"no","cta":"","files":[]}
])";
} // namespace

int main(int argc, char **argv)
{
    QTemporaryDir runtime(shortTempTemplate(QStringLiteral("wag-quick")));
    if (!runtime.isValid())
        return testFatal("could not create a temporary runtime directory");
    qputenv("HOME", runtime.path().toUtf8());
    qputenv("XDG_RUNTIME_DIR", runtime.path().toUtf8());
    qputenv("XDG_CONFIG_HOME", QDir(runtime.path()).filePath(QStringLiteral("config")).toUtf8());
    qputenv("WHATSAPPGO_DISABLE_PROFILE_MONITORS", "1");
    QGuiApplication app(argc, argv);
    if (!QDir().mkpath(QDir(runtime.path()).filePath(QStringLiteral("whatsappgo"))))
        return testFatal("could not create the socket directory");

    QTcpServer web;
    QObject::connect(&web, &QTcpServer::newConnection, &web, [&web] {
        auto *socket = web.nextPendingConnection();
        QObject::connect(socket, &QTcpSocket::readyRead, socket, [socket] {
            const auto path = socket->readAll().split(' ').value(1);
            const bool list = path == "/api/wa/quick-reply/templates";
            const bool found = list || path == "/ventas/about.pdf" || path == "/ventas/photo.png";
            const QByteArray body = list ? templates : found ? path : QByteArray("missing");
            socket->write(QByteArray(found ? "HTTP/1.1 200 OK" : "HTTP/1.1 404 Not Found") + "\r\nContent-Length: "
                          + QByteArray::number(body.size()) + "\r\nConnection: close\r\n\r\n" + body);
            socket->disconnectFromHost();
        });
    });
    if (!web.listen(QHostAddress::LocalHost))
        return testFatal("could not serve the CRM", web.errorString());

    const auto profile = QStringLiteral("quick");
    QLocalServer daemon;
    if (!daemon.listen(RpcClient::socketPathForProfile(profile)))
        return testFatal("could not listen on the socket", daemon.errorString());
    QStringList sent;
    QString refuse;
    QObject::connect(&daemon, &QLocalServer::newConnection, &daemon, [&] {
        auto *socket = daemon.nextPendingConnection();
        QObject::connect(socket, &QLocalSocket::readyRead, socket, [&, socket] {
            while (socket->canReadLine()) {
                const auto request = QJsonDocument::fromJson(socket->readLine()).object();
                const auto method = request.value(QStringLiteral("method")).toString();
                const auto params = request.value(QStringLiteral("params")).toObject();
                QJsonObject answer{{QStringLiteral("version"), 1}, {QStringLiteral("id"), request.value(QStringLiteral("id"))}};
                QJsonValue result = QJsonObject{};
                if (method == QStringLiteral("status.get"))
                    result = QJsonObject{{QStringLiteral("connected"), true}, {QStringLiteral("logged_in"), true}};
                else if (method == QStringLiteral("chats.list"))
                    result = QJsonArray{};
                else if (method == QStringLiteral("messages.list"))
                    result = QJsonObject{{QStringLiteral("messages"), QJsonArray{}}};
                QString part;
                if (method == QStringLiteral("message.send"))
                    part = params.value(QStringLiteral("text")).toString();
                if (method == QStringLiteral("message.send_media")) {
                    QFile file(params.value(QStringLiteral("path")).toString());
                    part = file.open(QIODevice::ReadOnly) ? QString::fromUtf8(file.readAll()) : QStringLiteral("unreadable");
                    if (params.value(QStringLiteral("document")).toBool())
                        part += QStringLiteral(" as document");
                }
                if (!part.isEmpty())
                    sent.append(params.value(QStringLiteral("chat_jid")).toString() + QLatin1Char(' ') + part);
                if (!part.isEmpty() && part == refuse)
                    answer.insert(QStringLiteral("error"), QJsonObject{{QStringLiteral("message"), QStringLiteral("refused")}});
                else
                    answer.insert(QStringLiteral("result"), result);
                socket->write(QJsonDocument(answer).toJson(QJsonDocument::Compact) + '\n');
            }
        });
    });

    RpcClient client(profile, QStringLiteral("alice@lid"));
    if (!waitFor([&] { return client.selectedChat().value(QStringLiteral("jid")).toString() == QStringLiteral("alice@lid"); }))
        return testFatal("the conversation did not open");

    QuickReplies replies;
    replies.setSource(QStringLiteral("http://example.com"));
    check(!replies.available(), "an address without HTTPS is refused");
    replies.setSource(QStringLiteral("http://127.0.0.1:%1/equipo").arg(web.serverPort()));
    replies.refresh();
    check(waitFor([&] { return !replies.loading(); }) && replies.templates().size() == 3,
          "inactive replies and other businesses' are left out");

    const auto send = [&](const QString &id, bool english) {
        sent.clear();
        replies.send(&client, id, english);
        check(waitFor([&] { return replies.sendingId().isEmpty(); }), "the send ends");
        return sent;
    };
    check(send(QStringLiteral("about"), false)
              == QStringList{QStringLiteral("alice@lid /ventas/about.pdf as document"), QStringLiteral("alice@lid /ventas/photo.png"),
                             QStringLiteral("alice@lid hola"), QStringLiteral("alice@lid cierre")}
              && replies.error().isEmpty(),
          "files, text and closing line go in order");
    check(send(QStringLiteral("about"), true) == QStringList{QStringLiteral("alice@lid hello")}, "English goes without videos");
    check(send(QStringLiteral("lost"), false).isEmpty() && replies.error().contains(QStringLiteral("gone.pdf")),
          "a missing file stops everything and is named");
    check(send(QStringLiteral("evil"), false).isEmpty() && !replies.error().isEmpty(), "a name that is a path is refused");
    refuse = QStringLiteral("hola");
    check(send(QStringLiteral("about"), false).size() == 3 && replies.error().contains(QStringLiteral("refused")),
          "a refused part stops the rest and is reported");

    return failures == 0 ? EXIT_SUCCESS : EXIT_FAILURE;
}
