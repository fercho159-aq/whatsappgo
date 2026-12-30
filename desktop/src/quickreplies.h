#pragma once

// Whole, not forward declared: moc needs it for send().
#include "rpcclient.h"

#include <QJsonArray>
#include <QNetworkAccessManager>
#include <QObject>
#include <QTemporaryDir>
#include <QUrl>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>
#include <memory>

// Ready-made answers written in the CRM: files, a text and a closing line,
// sent in that order with one click. The CRM is the only place they are
// edited; this reads its list and downloads its files.
class QuickReplies : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    // The CRM's address, such as https://example.com. Empty turns this off.
    Q_PROPERTY(QString source READ source WRITE setSource NOTIFY sourceChanged)
    Q_PROPERTY(bool available READ available NOTIFY sourceChanged)
    Q_PROPERTY(QVariantList templates READ templates NOTIFY changed)
    Q_PROPERTY(bool loading READ loading NOTIFY changed)
    Q_PROPERTY(QString error READ error NOTIFY changed)
    // The template on its way out; empty when nothing is being sent.
    Q_PROPERTY(QString sendingId READ sendingId NOTIFY changed)
public:
    explicit QuickReplies(QObject *parent = nullptr) : QObject(parent) {}
    QString source() const { return m_source; }
    void setSource(const QString &source);
    bool available() const { return m_base.isValid(); }
    QVariantList templates() const { return m_templates; }
    bool loading() const { return m_loading; }
    QString error() const { return m_error; }
    QString sendingId() const { return m_sendingId; }
    Q_INVOKABLE void refresh();
    // Sends to the conversation open in client when this is called.
    Q_INVOKABLE void send(RpcClient *client, const QString &id, bool english);
signals:
    void sourceChanged();
    void changed();
    void finished(bool success);
private:
    void downloadNext(RpcClient *client, const QString &profile, const QString &chatJid, QJsonArray files,
                      QVariantList ready, const QStringList &texts, std::shared_ptr<QTemporaryDir> folder);
    void finish(const QString &error);
    QString m_source;
    QUrl m_base;
    QVariantList m_templates;
    bool m_loading = false;
    quint64 m_generation = 0;
    QString m_error;
    QString m_sendingId;
    QNetworkAccessManager m_network;
};
