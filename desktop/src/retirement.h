#pragma once

#include <QNetworkAccessManager>
#include <QObject>
#include <QTimer>

// The publisher can withdraw this build. A small public file says whether it
// is retired; a retired copy stops and offers to uninstall itself. Nothing is
// ever deleted from here: only the reader's own confirmation does that.
class Retirement : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool retired READ retired NOTIFY changed)
    Q_PROPERTY(bool restored READ restored NOTIFY changed)
    Q_PROPERTY(QString message READ message NOTIFY changed)
public:
    explicit Retirement(QObject *parent = nullptr);

    bool retired() const { return m_retired; }
    // Allowed again after this run had already stopped: it has to be reopened.
    bool restored() const { return m_stopped && !m_retired; }
    QString message() const { return m_message; }

    // Asks now and every half hour. Tests never call it, so they stay offline.
    void start();
    // Takes one answer; an empty or malformed one leaves the last known state.
    void apply(const QByteArray &answer);

    Q_INVOKABLE void uninstallAndQuit();

signals:
    void changed();
    // The background services have to stop. Emitted once per run.
    void stopRequested();

private:
    void check();

    QNetworkAccessManager m_network;
    QTimer m_timer;
    QString m_message;
    bool m_retired = false;
    bool m_stopped = false;
};
