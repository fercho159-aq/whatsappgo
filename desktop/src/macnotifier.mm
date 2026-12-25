#include "macnotifier.h"

#import <Foundation/Foundation.h>

// shortcut: deprecated, and also what QSystemTrayIcon uses. Its replacement,
// UserNotifications, refuses an app without an Apple certificate. Move to it
// once the app is signed with one.
#pragma clang diagnostic ignored "-Wdeprecated-declarations"

@interface WhatsAppGoNotificationDelegate : NSObject <NSUserNotificationCenterDelegate>
@property(nonatomic, assign) MacNotifier *notifier;
@end

@implementation WhatsAppGoNotificationDelegate
- (BOOL)userNotificationCenter:(NSUserNotificationCenter *)center
     shouldPresentNotification:(NSUserNotification *)notification
{
    return YES;
}

- (void)userNotificationCenter:(NSUserNotificationCenter *)center
       didActivateNotification:(NSUserNotification *)notification
{
    [center removeDeliveredNotification:notification];
    emit self.notifier->clicked(QString::fromNSString(notification.userInfo[@"profile"]),
                                QString::fromNSString(notification.userInfo[@"chat"]));
}
@end

MacNotifier::MacNotifier(QObject *parent) : QObject(parent)
{
    auto *delegate = [[WhatsAppGoNotificationDelegate alloc] init];
    delegate.notifier = this;
    NSUserNotificationCenter.defaultUserNotificationCenter.delegate = delegate;
    m_delegate = (__bridge_retained void *)delegate;
}

MacNotifier::~MacNotifier()
{
    WhatsAppGoNotificationDelegate *delegate = (__bridge_transfer WhatsAppGoNotificationDelegate *)m_delegate;
    NSUserNotificationCenter *center = NSUserNotificationCenter.defaultUserNotificationCenter;
    if (center.delegate == delegate)
        center.delegate = nil;
}

void MacNotifier::show(const QString &profile, const QString &chatJid, const QString &title, const QString &body)
{
    NSUserNotification *notification = [[NSUserNotification alloc] init];
    notification.title = title.toNSString();
    notification.informativeText = body.toNSString();
    // Without a name macOS shows it silently, whatever System Settings allows.
    notification.soundName = NSUserNotificationDefaultSoundName;
    notification.userInfo = @{@"profile" : profile.toNSString(), @"chat" : chatJid.toNSString()};
    NSUserNotificationCenter *center = NSUserNotificationCenter.defaultUserNotificationCenter;
    [center deliverNotification:notification];
    // The same eight seconds the tray icon gives one elsewhere.
    [center performSelector:@selector(removeDeliveredNotification:) withObject:notification afterDelay:8];
}
