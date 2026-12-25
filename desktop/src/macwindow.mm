#include "macwindow.h"

#include <QGuiApplication>
#include <QWindow>

#import <AppKit/AppKit.h>

void hideMacWindowTitle(QWindow *window)
{
    // Only this platform's window id is an NSView; the tests run offscreen.
    if (QGuiApplication::platformName() != QLatin1String("cocoa"))
        return;
    auto *view = (__bridge NSView *)reinterpret_cast<void *>(window->winId());
    view.window.titleVisibility = NSWindowTitleHidden;
}
