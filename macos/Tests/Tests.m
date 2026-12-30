#import <Cocoa/Cocoa.h>
#import <IOSurface/IOSurface.h>
#import <QuartzCore/QuartzCore.h>
#import "TBHAppDelegate.h"
#import "TBHDeviceSizing.h"
#import "TBHGeometry.h"
#import "TBHSurfaceView.h"
#import "TBHTouchBarController.h"
#import <math.h>
#import <stdio.h>
#import <string.h>

static unsigned checks;
#define CHECK(condition) do { checks++; if (!(condition)) { fprintf(stderr, "FAIL line %d: %s\n", __LINE__, #condition); exit(1); } } while (0)

@interface TBHTouchBarController (Testing)
- (void)consumeSurface:(IOSurfaceRef)surface;
@end
@interface TBHAppDelegate (Testing)
- (void)createPanel;
- (void)createStatusItem;
- (void)positionPanel;
- (void)makeNarrower1:(id)sender;
- (void)makeWider5:(id)sender;
- (void)resetAlignment:(id)sender;
- (NSUserDefaults *)preferences;
- (void)toggleHUD;
- (void)receivedFrame;
- (void)hideImmediately;
- (void)refreshAccessibilityPermissionWithPrompt:(BOOL)prompt;
- (NSScreen *)builtInScreen;
- (void)updateConnection;
- (void)workspaceSuspended:(NSNotification *)notification;
- (void)workspaceResumed:(NSNotification *)notification;
@end

@interface TBHTestDelegate : TBHAppDelegate
@property(nonatomic) BOOL screenUnavailable;
@property(nonatomic, strong) NSUserDefaults *testPreferences;
@end
@implementation TBHTestDelegate
- (NSScreen *)builtInScreen { return self.screenUnavailable ? nil : NSScreen.mainScreen; }
- (NSUserDefaults *)preferences { return self.testPreferences ?: [super preferences]; }
- (void)refreshAccessibilityPermissionWithPrompt:(BOOL)prompt { (void)prompt; }
@end

static void RunLoopFor(NSTimeInterval seconds) {
    NSDate *until = [NSDate dateWithTimeIntervalSinceNow:seconds];
    while (until.timeIntervalSinceNow > 0) {
        [NSRunLoop.mainRunLoop runMode:NSDefaultRunLoopMode beforeDate:until];
    }
}

static IOSurfaceRef CreateSurface(void) {
    return IOSurfaceCreate((__bridge CFDictionaryRef)@{
        (__bridge NSString *)kIOSurfaceWidth: @100,
        (__bridge NSString *)kIOSurfaceHeight: @10,
        (__bridge NSString *)kIOSurfaceBytesPerElement: @4});
}

static void TestGeometry(void) {
    CHECK(TBHClampedValue(NAN, 3, 1, 8) == 3);
    CHECK(TBHClampedValue(INFINITY, 1, 0.35, 1) == 1);
    CHECK(TBHClampedValue(-1, 3, 1, 8) == 1);
    NSPoint point = TBHTouchPoint(NSMakePoint(50, 15), NSMakeSize(100, 30), CGSizeMake(2170, 60));
    CHECK(point.x == 1085 && point.y == 30);
    point = TBHTouchPoint(NSMakePoint(-20, 99), NSMakeSize(100, 30), CGSizeMake(2170, 60));
    CHECK(point.x == 0 && point.y == 60);
    CHECK(NSEqualPoints(TBHTouchPoint(NSZeroPoint, NSZeroSize, CGSizeMake(2170, 60)), NSZeroPoint));
}

static void TestA1990Geometry(void) {
    CHECK(TBHA1990ScreenPixelWidth == 2880.0);
    CHECK(TBHA1990TouchBarPixelWidth == 2170.0);
    const CGFloat fraction = TBHA1990TouchBarWidthFraction();
    CHECK(fabs(fraction - 2170.0 / 2880.0) < 1e-12);
    CGSize logical = CGSizeMake(1085, 30), pixels = CGSizeMake(2170, 60);
    for (NSNumber *widthValue in @[@640, @1280, @1440, @1680, @1920]) {
        CGFloat width = widthValue.doubleValue;
        NSRect screen = NSMakeRect(-1280, 100, width, 900);
        NSRect visible = NSMakeRect(-1280, 150, width, 820);
        NSRect frame = TBHPanelFrame(screen, visible, logical, fraction, 0, 0);
        CHECK(NSContainsRect(screen, frame));
        CHECK(NSMinY(frame) >= NSMinY(visible));
        // The calibrated content has a 6 pt bezel at the top and sides only.
        CHECK(fabs(frame.size.width - round(width * fraction + 12.0)) < 0.001);
        CHECK(fabs((frame.size.width - 12.0) - width * fraction) <= 0.5);
        CHECK(fabs(frame.size.height - round(width * fraction * 30.0 / 1085.0 + 6.0)) < 0.001);
        NSRect pixelFrame = TBHPanelFrame(screen, visible, pixels, fraction, 0, 0);
        CHECK(NSEqualRects(frame, pixelFrame));
    }
    // Golden A1990 values in the 1440-point built-in resolution.
    NSRect screen = NSMakeRect(0, 0, 1440, 900);
    NSRect legacy = TBHPanelFrame(screen, screen, logical, fraction, 0, 0);
    CHECK(legacy.size.width == 1097 && legacy.size.height == 36);
    CHECK(legacy.origin.x == 172); // Rounded horizontal centering.
    // Manual corrections are applied without changing the source aspect ratio.
    NSRect narrower = TBHPanelFrame(screen, screen, logical, fraction, -1, 0);
    CHECK(narrower.size.width == 1096 && narrower.size.height == 36);
    NSRect wider = TBHPanelFrame(screen, screen, logical, fraction, 5, 0);
    CHECK(wider.size.width == 1102 && wider.size.height == 36);
    for (NSNumber *offset in @[@(-4000), @0, @4000]) {
        NSRect frame = TBHPanelFrame(screen, NSMakeRect(0, 50, 1440, 800), logical, fraction, 2000, offset.doubleValue);
        CHECK(NSContainsRect(screen, frame));
        CHECK(NSMinY(frame) == 50); // No gap above the bottom edge of the usable display.
        CHECK(frame.size.width <= screen.size.width - 12);
    }
    // Percentages used by the UI: 2170 / 2880 = 75.347%.
    CHECK(fabs(fraction * 100.0 - 75.3472222222) < 1e-6);
}

static void TestFrameLifecycle(void) {
    IOSurfaceRef first = CreateSurface(), last = CreateSurface();
    CHECK(first && last);
    int32_t firstCount = IOSurfaceGetUseCount(first), lastCount = IOSurfaceGetUseCount(last);
    TBHTouchBarController *controller = [[TBHTouchBarController alloc] init];
    __block NSUInteger deliveries = 0;
    controller.frameHandler = ^{ deliveries++; };
    [controller consumeSurface:first];
    CHECK(controller.isReady && deliveries == 1);
    CHECK(IOSurfaceGetUseCount(first) == firstCount + 1);
    for (NSUInteger i = 0; i < 1000; i++) { [controller consumeSurface:last]; }
    CHECK(deliveries == 1); // A burst cannot enqueue an unbounded series of UI updates.
    CHECK(IOSurfaceGetUseCount(first) == firstCount);
    CHECK(IOSurfaceGetUseCount(last) == lastCount + 1);
    RunLoopFor(0.08);
    CHECK(deliveries == 2 && controller.latestSurface == last); // Final frame must not be lost.
    [controller consumeSurface:first];
    [controller consumeSurface:last];
    [controller stop];
    NSUInteger stoppedDeliveries = deliveries;
    RunLoopFor(0.08);
    CHECK(deliveries == stoppedDeliveries && !controller.isReady && !controller.latestSurface);
    CHECK(IOSurfaceGetUseCount(first) == firstCount && IOSurfaceGetUseCount(last) == lastCount);
    CFRelease(first);
    CFRelease(last);
}

static void TestInput(void) {
    TBHSurfaceView *view = [[TBHSurfaceView alloc] initWithFrame:NSMakeRect(0, 0, 100, 10)];
    view.inputSize = CGSizeMake(100, 10);
    __block NSMutableArray<NSNumber *> *events = [NSMutableArray array];
    view.eventHandler = ^BOOL(NSEventType type, NSPoint point) {
        (void)point;
        [events addObject:@(type)];
        return YES;
    };
    NSEvent *down = [NSEvent mouseEventWithType:NSEventTypeLeftMouseDown location:NSMakePoint(50, 5)
        modifierFlags:0 timestamp:1 windowNumber:0 context:nil eventNumber:1 clickCount:1 pressure:1];
    [view mouseDown:down];
    CHECK(events.count == 0); // No forwarding without permission.
    view.inputEnabled = YES;
    [view mouseDown:down];
    [view cancelInteraction];
    [view cancelInteraction];
    CHECK(events.count == 2 && events[0].unsignedIntegerValue == NSEventTypeLeftMouseDown &&
          events[1].unsignedIntegerValue == NSEventTypeLeftMouseUp);
}

static void TestVisibilityAndPersistence(void) {
    TBHTestDelegate *delegate = [[TBHTestDelegate alloc] init];
    TBHTouchBarController *controller = [[TBHTouchBarController alloc] init];
    [delegate setValue:controller forKey:@"touchBar"];
    [delegate setValue:@1.0 forKey:@"hudOpacity"];
    [delegate createPanel];
    NSPanel *panel = [delegate valueForKey:@"panel"];
    CHECK(panel != nil);
    CHECK(panel.level >= NSScreenSaverWindowLevel);
    CHECK((panel.collectionBehavior & NSWindowCollectionBehaviorCanJoinAllSpaces) != 0);
    CHECK((panel.collectionBehavior & NSWindowCollectionBehaviorFullScreenAuxiliary) != 0);
    CHECK((panel.collectionBehavior & NSWindowCollectionBehaviorStationary) != 0);
    CHECK((panel.collectionBehavior & NSWindowCollectionBehaviorIgnoresCycle) != 0);
    CHECK(!panel.canHide);
    CHECK(!panel.hidesOnDeactivate);
    NSScreen *screen = NSScreen.mainScreen;
    CHECK(screen != nil);
    CHECK(fabs(panel.frame.size.width -
        round(screen.frame.size.width * TBHA1990TouchBarWidthFraction() + 12.0)) < 0.001);
    CHECK(fabs(panel.frame.size.height -
        round(screen.frame.size.width * TBHA1990TouchBarWidthFraction() * 30.0 / 1085.0 + 6.0)) < 0.001);
    CHECK(panel.frame.origin.y == screen.visibleFrame.origin.y);
    CHECK(panel.contentView.bounds.size.width == panel.frame.size.width);
    TBHSurfaceView *surfaceView = [delegate valueForKey:@"surfaceView"];
    CHECK(surfaceView.frame.origin.x == 6 && surfaceView.frame.origin.y == 0);
    CHECK(surfaceView.frame.size.width == panel.contentView.bounds.size.width - 12);
    CHECK(surfaceView.frame.size.height == panel.contentView.bounds.size.height - 6);
    CHECK(!panel.isOpaque);
    CHECK(!panel.hasShadow);
    CHECK(panel.contentView.layer.cornerRadius == 9.0);
    CHECK(panel.contentView.layer.masksToBounds);
    CHECK(panel.contentView.layer.maskedCorners ==
          (kCALayerMinXMaxYCorner | kCALayerMaxXMaxYCorner));

    // Mark the connection as established but leave the stream without a frame.
    [delegate setValue:@YES forKey:@"connectionStarted"];
    [delegate setValue:@NO forKey:@"manuallyHidden"];
    [delegate receivedFrame];
    CHECK(!panel.isVisible); // No stream content yet; show it when the stream starts.

    IOSurfaceRef surface = CreateSurface();
    [controller consumeSurface:surface];
    [delegate receivedFrame];
    CHECK(panel.isVisible); // First mirror frame appears without waiting for user activity.

    // A blank/stopped stream must not close the always-visible target.
    [controller stop];
    [delegate receivedFrame];
    CHECK(panel.isVisible);

    // There is no auto-hide timer. The old upstream delay was 3 seconds.
    RunLoopFor(3.3);
    CHECK(panel.isVisible);

    // Manual hide/show remains available, and stream activity cannot undo a manual hide.
    [delegate toggleHUD];
    CHECK(!panel.isVisible);
    [controller consumeSurface:surface];
    [delegate receivedFrame];
    CHECK(!panel.isVisible);
    [delegate toggleHUD];
    CHECK(panel.isVisible);

    NSDictionary *snapshot = [delegate diagnosticSnapshot];
    CHECK([snapshot[@"auto_hide"] boolValue] == NO);
    CHECK([snapshot[@"full_screen_auxiliary"] boolValue]);
    CHECK([snapshot[@"can_join_all_spaces"] boolValue]);
    CHECK([snapshot[@"a1990_width_fraction"] doubleValue] > 0.75347 &&
          [snapshot[@"a1990_width_fraction"] doubleValue] < 0.75348);

    [delegate hideImmediately];
    [controller stop];
    [CATransaction flush];
    RunLoopFor(0.1);
    CFRelease(surface);
}

static void TestMenuAndAlignment(void) {
    NSString *suiteName = [@"io.github.pradeep-mfrom.touchbarhud.tests." stringByAppendingString:NSUUID.UUID.UUIDString];
    NSUserDefaults *defaults = [[NSUserDefaults alloc] initWithSuiteName:suiteName];
    TBHTestDelegate *delegate = [[TBHTestDelegate alloc] init];
    delegate.testPreferences = defaults;
    TBHTouchBarController *controller = [[TBHTouchBarController alloc] init];
    [delegate setValue:controller forKey:@"touchBar"];
    [delegate setValue:@1.0 forKey:@"hudOpacity"];
    [delegate createPanel];
    [delegate createStatusItem];
    NSPanel *panel = [delegate valueForKey:@"panel"];
    NSStatusItem *statusItem = [delegate valueForKey:@"statusItem"];
    NSMenu *menu = statusItem.menu;
    NSMutableArray<NSString *> *titles = [NSMutableArray array];
    NSMenuItem *alignmentRoot = nil;
    for (NSMenuItem *item in menu.itemArray) {
        [titles addObject:item.title];
        if ([item.title isEqualToString:@"Physical alignment"]) { alignmentRoot = item; }
    }
    CHECK([titles containsObject:@"Show Touch Bar"] || [titles containsObject:@"Hide Touch Bar"]);
    CHECK(![titles containsObject:@"Hide after"]);
    CHECK(![titles containsObject:@"Keep visible"]);
    CHECK(![titles containsObject:@"Reveal on Touch Bar activity"]);
    CHECK(![titles containsObject:@"Laptop model"]);
    CHECK(alignmentRoot.submenu != nil);
    NSMutableArray<NSString *> *alignmentTitles = [NSMutableArray array];
    for (NSMenuItem *item in alignmentRoot.submenu.itemArray) { [alignmentTitles addObject:item.title]; }
    CHECK([alignmentTitles containsObject:@"Make 1 pt narrower"]);
    CHECK([alignmentTitles containsObject:@"Make 1 pt wider"]);
    CHECK([alignmentTitles containsObject:@"Move left 1 pt"]);
    CHECK([alignmentTitles containsObject:@"Reset to A1990 physical width"]);
    CHECK([alignmentTitles containsObject:@"A1990 width: 2170 / 2880 px (75.35% of display)"]);

    [delegate setValue:@0.0 forKey:@"widthAdjustment"];
    [delegate setValue:@0.0 forKey:@"horizontalOffset"];
    [delegate positionPanel];
    NSSize original = panel.frame.size;
    [delegate makeNarrower1:nil];
    CHECK(panel.frame.size.width == original.width - 1);
    CHECK([[delegate valueForKey:@"widthAdjustment"] doubleValue] == -1);
    [delegate makeWider5:nil];
    CHECK([[delegate valueForKey:@"widthAdjustment"] doubleValue] == 4);
    CHECK(panel.frame.size.width == original.width + 4);
    [delegate resetAlignment:nil];
    CHECK([[delegate valueForKey:@"widthAdjustment"] doubleValue] == 0);
    CHECK([[delegate valueForKey:@"horizontalOffset"] doubleValue] == 0);
    CHECK(NSEqualSizes(panel.frame.size, original));
    CHECK([defaults doubleForKey:@"widthAdjustment"] == 0);

    [delegate hideImmediately];
    [NSStatusBar.systemStatusBar removeStatusItem:statusItem];
    [defaults removePersistentDomainForName:suiteName];
}

@interface TBHLifecycleController : TBHTouchBarController
@property(nonatomic) NSUInteger startCount;
@property(nonatomic) NSUInteger stopCount;
@end
@implementation TBHLifecycleController
- (BOOL)start { self.startCount++; return NO; }
- (void)stop { self.stopCount++; [super stop]; }
@end

static void TestWorkspaceLifecycle(void) {
    TBHTestDelegate *delegate = [[TBHTestDelegate alloc] init];
    TBHLifecycleController *controller = [[TBHLifecycleController alloc] init];
    [delegate setValue:controller forKey:@"touchBar"];
    [delegate updateConnection];
    CHECK(controller.startCount == 1);
    for (NSUInteger i = 0; i < 100; i++) { [delegate updateConnection]; }
    CHECK(controller.startCount == 1); // Failed startup cannot create a retry loop.
    [delegate workspaceSuspended:[NSNotification notificationWithName:NSWorkspaceWillSleepNotification object:nil]];
    CHECK([[delegate valueForKey:@"suspended"] boolValue]);
    [delegate workspaceSuspended:[NSNotification notificationWithName:NSWorkspaceSessionDidResignActiveNotification object:nil]];
    [delegate workspaceResumed:[NSNotification notificationWithName:NSWorkspaceDidWakeNotification object:nil]];
    [delegate updateConnection];
    CHECK(controller.startCount == 1); // Waking must not reconnect an inactive user session.
    [delegate workspaceResumed:[NSNotification notificationWithName:NSWorkspaceSessionDidBecomeActiveNotification object:nil]];
    [delegate updateConnection];
    CHECK(controller.startCount == 2 && ![[delegate valueForKey:@"suspended"] boolValue]);
    delegate.screenUnavailable = YES;
    [delegate updateConnection];
    CHECK([[delegate valueForKey:@"suspended"] boolValue]);
    delegate.screenUnavailable = NO;
    [delegate updateConnection];
    CHECK(controller.startCount == 3);
    [NSObject cancelPreviousPerformRequestsWithTarget:delegate];
}

int main(int argc, const char *argv[]) {
    if (argc > 2 || (argc == 2 && strcmp(argv[1], "--headless") != 0)) { return 64; }
    @autoreleasepool {
        [NSApplication sharedApplication];
        TestGeometry();
        TestA1990Geometry();
        TestFrameLifecycle();
        TestInput();
        if (argc == 2 && strcmp(argv[1], "--headless") == 0) {
            puts("Skipping graphical full-screen/visibility checks (headless mode).");
        } else {
            TestVisibilityAndPersistence();
            TestMenuAndAlignment();
            TestWorkspaceLifecycle();
        }
        printf("Passed %u checks.\n", checks);
    }
    return 0;
}
