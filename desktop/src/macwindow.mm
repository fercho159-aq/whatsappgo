#include "macwindow.h"

#include <QGuiApplication>
#include <QString>
#include <QWindow>

#import <AppKit/AppKit.h>
#import <Quartz/Quartz.h>

@interface WhatsAppGoPreview : NSObject <QLPreviewPanelDataSource, QLPreviewItem>
@property (nonatomic, strong) NSURL *previewItemURL;
@property (nonatomic, copy) NSString *previewItemTitle;
@end

@implementation WhatsAppGoPreview
- (NSInteger)numberOfPreviewItemsInPreviewPanel:(QLPreviewPanel *)panel { return 1; }
- (id<QLPreviewItem>)previewPanel:(QLPreviewPanel *)panel previewItemAtIndex:(NSInteger)index { return self; }
@end

void hideMacWindowTitle(QWindow *window)
{
    // Only this platform's window id is an NSView; the tests run offscreen.
    if (QGuiApplication::platformName() != QLatin1String("cocoa"))
        return;
    auto *view = (__bridge NSView *)reinterpret_cast<void *>(window->winId());
    view.window.titleVisibility = NSWindowTitleHidden;
}

void previewMacFile(const QString &path, const QString &title)
{
    if (QGuiApplication::platformName() != QLatin1String("cocoa"))
        return;
    // The panel does not retain its data source.
    static WhatsAppGoPreview *preview = [WhatsAppGoPreview new];
    preview.previewItemURL = [NSURL fileURLWithPath:path.toNSString()];
    preview.previewItemTitle = title.toNSString();
    QLPreviewPanel *panel = [QLPreviewPanel sharedPreviewPanel];
    panel.dataSource = preview;
    [panel reloadData];
    [panel makeKeyAndOrderFront:nil];
}
