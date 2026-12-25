#pragma once

#include <QObject>
#include <QString>

// Shows notifications on macOS. QSystemTrayIcon does too, but it only reports
// that one was clicked, not which: with two on screen, either opened the chat
// of the newer one.
class MacNotifier final : public QObject
{
    Q_OBJECT

public:
    explicit MacNotifier(QObject *parent = nullptr);
    ~MacNotifier() override;
    void show(const QString &profile, const QString &chatJid, const QString &title, const QString &body);

signals:
    void clicked(const QString &profile, const QString &chatJid);

private:
    void *m_delegate;
};
