#include "window_chrome.h"

#include <QtCore/QLoggingCategory>
#include <QtCore/QPointer>
#include <QtGui/QWindow>

#import <AppKit/AppKit.h>

// AppKit objects here are owned under ARC only (build.rs sets -fobjc-arc).
#if !__has_feature(objc_arc)
#error "build with -fobjc-arc"
#endif

Q_LOGGING_CATEGORY(windowChromeLog, "hyperbox.window_chrome", QtInfoMsg)

static QPointer<QWindow> mainWindow;
// AppKit can lay out the title bar after Qt has placed the controls. Watch only the
// native views that belong to this window.
static NSMapTable<NSButton *, NSValue *> *originalButtonOrigins;
static NSMapTable<NSButton *, NSValue *> *placedButtonOrigins;
static NSHashTable<NSView *> *buttonContainers;
static double buttonsCenter = -1;
static bool applying = false;
static bool placementQueued = false;

static void watchTitleBarPlacement()
{
    static id observer = [NSNotificationCenter.defaultCenter
        addObserverForName:NSViewFrameDidChangeNotification object:nil queue:nil
        usingBlock:^(NSNotification *notice) {
            if (applying || placementQueued || buttonsCenter < 0)
                return;
            NSView *changed = notice.object;
            if (![originalButtonOrigins objectForKey:(NSButton *)changed] &&
                ![buttonContainers containsObject:changed])
                return;
            placementQueued = true;
            dispatch_async(dispatch_get_main_queue(), ^{
                placementQueued = false;
                hyperbox_app_place_title_bar_buttons(buttonsCenter);
            });
        }];
    (void)observer;
}

void hyperbox_app_follow_title_bar(QQmlApplicationEngine &engine)
{
    mainWindow = qobject_cast<QWindow *>(engine.rootObjects().value(0));
    hyperbox_app_apply_title_bar();
    hyperbox_app_place_title_bar_buttons(buttonsCenter);
}

void hyperbox_app_apply_title_bar()
{
    if (!mainWindow)
        return;
    // The title stays the window's name for Mission Control, the Window menu and VoiceOver; only
    // the title bar stops drawing it over the app.
    NSView *view = (__bridge NSView *)reinterpret_cast<void *>(mainWindow->winId());
    view.window.titleVisibility = mainWindow->flags().testFlag(Qt::ExpandedClientAreaHint)
        ? NSWindowTitleHidden
        : NSWindowTitleVisible;
}

void hyperbox_app_place_title_bar_buttons(double center)
{
    buttonsCenter = center;
    if (!mainWindow || !mainWindow->handle())
        return;
    NSView *view = (__bridge NSView *)reinterpret_cast<void *>(mainWindow->winId());
    NSWindow *window = view.window;
    const bool inShell = center >= 0 && mainWindow->flags().testFlag(Qt::ExpandedClientAreaHint)
        && !(window.styleMask & NSWindowStyleMaskFullScreen);
    if (!originalButtonOrigins) {
        originalButtonOrigins = [NSMapTable weakToStrongObjectsMapTable];
        placedButtonOrigins = [NSMapTable weakToStrongObjectsMapTable];
        buttonContainers = [NSHashTable weakObjectsHashTable];
        watchTitleBarPlacement();
    }
    applying = true;
    if (inShell && window.titleVisibility != NSWindowTitleHidden)
        window.titleVisibility = NSWindowTitleHidden;

    const NSWindowButton kinds[] = { NSWindowCloseButton, NSWindowMiniaturizeButton, NSWindowZoomButton };
    for (const auto kind : kinds) {
        NSButton *button = [window standardWindowButton:kind];
        NSView *container = button.superview;
        if (!container)
            continue;
        const NSRect frame = button.frame;
        NSValue *placed = [placedButtonOrigins objectForKey:button];
        const bool placedX = placed && frame.origin.x == placed.pointValue.x;
        const bool placedY = placed && frame.origin.y == placed.pointValue.y;
        const NSPoint previousNative = [originalButtonOrigins objectForKey:button].pointValue;
        const NSPoint native = NSMakePoint(placedX ? previousNative.x : frame.origin.x,
                                           placedY ? previousNative.y : frame.origin.y);
        if (!inShell) {
            if (placed && !NSEqualPoints(frame.origin, native))
                [button setFrameOrigin:native];
            [originalButtonOrigins removeObjectForKey:button];
            [placedButtonOrigins removeObjectForKey:button];
            continue;
        }
        // Save the system position each time AppKit recomputes it, so the normal title bar can
        // return to its own layout. Keep the native buttons and their relative spacing.
        [originalButtonOrigins setObject:[NSValue valueWithPoint:native] forKey:button];
        [buttonContainers addObject:container];
        container.postsFrameChangedNotifications = YES;
        button.postsFrameChangedNotifications = YES;
        const NSRect bounds = view.bounds;
        const CGFloat y = view.isFlipped ? NSMinY(bounds) + center : NSMaxY(bounds) - center;
        const NSPoint point = [container convertPoint:NSMakePoint(0, y) fromView:view];
        const NSPoint origin = NSMakePoint(native.x + 4, point.y - NSHeight(frame) / 2);
        if (!NSEqualPoints(frame.origin, origin))
            [button setFrameOrigin:origin];
        [placedButtonOrigins setObject:[NSValue valueWithPoint:button.frame.origin] forKey:button];
        const NSPoint actual = [view convertPoint:NSMakePoint(NSMidX(button.frame), NSMidY(button.frame))
                                        fromView:container];
        qCDebug(windowChromeLog) << "Traffic light" << kind << "at" << actual.x
            << (view.isFlipped ? actual.y - NSMinY(bounds) : NSMaxY(bounds) - actual.y)
            << "target row" << center;
    }
    applying = false;
}

int hyperbox_app_title_bar_double_click()
{
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    NSString *action = [defaults stringForKey:@"AppleActionOnDoubleClick"];
    if ([action isEqualToString:@"None"])
        return 0;
    if ([action isEqualToString:@"Minimize"])
        return 2;
    // Before macOS 10.11 the setting was a switch for minimize; zoom is the default.
    if (!action && [defaults boolForKey:@"AppleMiniaturizeOnDoubleClick"])
        return 2;
    return 1;
}
