#import "TBHAppDelegate.h"
#import "TBHDeviceSizing.h"
#import "TBHGeometry.h"
#import "TBHSurfaceView.h"
#import "TBHTouchBarController.h"
#import <ApplicationServices/ApplicationServices.h>
#import <Carbon/Carbon.h>
#import <QuartzCore/QuartzCore.h>
#import <ServiceManagement/ServiceManagement.h>

static NSString *const TBHOpacityKey = @"hudOpacity";
static NSString *const TBHWidthAdjustmentKey = @"widthAdjustment";
static NSString *const TBHHorizontalOffsetKey = @"horizontalOffset";

static OSStatus TBHHotKeyHandler(EventHandlerCallRef nextHandler, EventRef event, void *userData);

@interface TBHHUDPanel : NSPanel
@end

@implementation TBHHUDPanel
- (BOOL)canBecomeKeyWindow { return NO; }
- (BOOL)canBecomeMainWindow { return NO; }
@end

@interface TBHAppDelegate ()
@property(nonatomic, strong) NSStatusItem *statusItem;
@property(nonatomic, strong) TBHHUDPanel *panel;
@property(nonatomic, strong) TBHSurfaceView *surfaceView;
@property(nonatomic, strong) TBHTouchBarController *touchBar;
@property(nonatomic) EventHotKeyRef hotKeyRef;
@property(nonatomic) EventHandlerRef hotKeyHandlerRef;
@property(nonatomic) OSStatus shortcutStatus;
@property(nonatomic) BOOL accessibilityTrusted;
@property(nonatomic) BOOL suspended;
@property(nonatomic) BOOL sleeping;
@property(nonatomic) BOOL sessionInactive;
@property(nonatomic) BOOL shuttingDown;
@property(nonatomic) CGFloat hudOpacity;
@property(nonatomic) CGFloat widthAdjustment;
@property(nonatomic) CGFloat horizontalOffset;
@property(nonatomic, copy) NSString *hardwareModelIdentifier;
@property(nonatomic) BOOL manuallyHidden;
@property(nonatomic) BOOL connectionStarted;
@property(nonatomic) BOOL mouseControlAlertShown;
@property(nonatomic, strong) NSMenuItem *visibilityMenuItem;
@property(nonatomic, strong) NSMenuItem *accessibilityMenuItem;
@property(nonatomic, strong) NSMenuItem *loginMenuItem;
- (void)toggleHUD;
@end

@implementation TBHAppDelegate

- (NSUserDefaults *)preferences {
    return NSUserDefaults.standardUserDefaults;
}

- (void)applicationDidFinishLaunching:(NSNotification *)notification {
    (void)notification;
    NSUserDefaults *defaults = [self preferences];
    [defaults registerDefaults:@{TBHOpacityKey: @1.0,
        TBHWidthAdjustmentKey: @0.0, TBHHorizontalOffsetKey: @0.0}];
    self.hudOpacity = TBHClampedValue([defaults doubleForKey:TBHOpacityKey], 1, 0.35, 1);
    self.widthAdjustment = TBHClampedValue([defaults doubleForKey:TBHWidthAdjustmentKey], 0, -2000, 2000);
    self.horizontalOffset = TBHClampedValue([defaults doubleForKey:TBHHorizontalOffsetKey], 0, -4000, 4000);
    self.hardwareModelIdentifier = TBHHardwareModelIdentifier();
    [NSApp setActivationPolicy:NSApplicationActivationPolicyAccessory];
    self.touchBar = [[TBHTouchBarController alloc] init];
    [self createPanel];
    [self createStatusItem];
    // A login launch must not interrupt the user with a permission prompt.
    [self refreshAccessibilityPermissionWithPrompt:NO];
    [self registerGlobalShortcut];
    __weak typeof(self) weakSelf = self;
    self.touchBar.frameHandler = ^{ [weakSelf receivedFrame]; };
    self.touchBar.stateHandler = ^{ [weakSelf updateStreamStatus]; };
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(screenParametersChanged:)
        name:NSApplicationDidChangeScreenParametersNotification object:nil];
    NSNotificationCenter *workspace = NSWorkspace.sharedWorkspace.notificationCenter;
    [workspace addObserver:self selector:@selector(workspaceSuspended:) name:NSWorkspaceWillSleepNotification object:nil];
    [workspace addObserver:self selector:@selector(workspaceResumed:) name:NSWorkspaceDidWakeNotification object:nil];
    [workspace addObserver:self selector:@selector(workspaceSuspended:) name:NSWorkspaceSessionDidResignActiveNotification object:nil];
    [workspace addObserver:self selector:@selector(workspaceResumed:) name:NSWorkspaceSessionDidBecomeActiveNotification object:nil];
    // A full-screen app lives in its own Space. Re-assert the overlay after that transition.
    [workspace addObserver:self selector:@selector(activeSpaceChanged:) name:NSWorkspaceActiveSpaceDidChangeNotification object:nil];
    [self updateConnection];
}

- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication *)sender {
    (void)sender;
    return NO;
}

- (void)applicationWillTerminate:(NSNotification *)notification {
    (void)notification;
    self.shuttingDown = YES;
    [NSObject cancelPreviousPerformRequestsWithTarget:self];
    [NSNotificationCenter.defaultCenter removeObserver:self];
    [NSWorkspace.sharedWorkspace.notificationCenter removeObserver:self];
    [self hideImmediately];
    self.touchBar.frameHandler = nil;
    self.touchBar.stateHandler = nil;
    [self.touchBar stop];
    if (self.hotKeyRef) { UnregisterEventHotKey(self.hotKeyRef); }
    if (self.hotKeyHandlerRef) { RemoveEventHandler(self.hotKeyHandlerRef); }
    [NSStatusBar.systemStatusBar removeStatusItem:self.statusItem];
}

- (NSScreen *)builtInScreen {
    for (NSScreen *screen in NSScreen.screens) {
        NSNumber *number = screen.deviceDescription[@"NSScreenNumber"];
        if (number && CGDisplayIsBuiltin(number.unsignedIntValue)) { return screen; }
    }
    return nil;
}

- (void)createPanel {
    self.panel = [[TBHHUDPanel alloc] initWithContentRect:NSMakeRect(0, 0, 1097, 36)
        styleMask:NSWindowStyleMaskBorderless | NSWindowStyleMaskNonactivatingPanel
        backing:NSBackingStoreBuffered defer:NO];
    // The mirrored Touch Bar content has 6 pt of black bezel at the top and sides
    // but no bottom bezel, so its lower edge blends into the display bezel.
    self.panel.opaque = NO;
    self.panel.backgroundColor = NSColor.clearColor;
    self.panel.hasShadow = NO;
    self.panel.hidesOnDeactivate = NO;
    self.panel.canHide = NO;
    self.panel.worksWhenModal = YES;
    self.panel.becomesKeyOnlyIfNeeded = YES;
    // Screen-saver level plus the auxiliary/all-Spaces flags keeps the strip over
    // normal and full-screen app windows without taking key-window focus.
    self.panel.level = NSScreenSaverWindowLevel;
    self.panel.collectionBehavior = NSWindowCollectionBehaviorCanJoinAllSpaces |
        NSWindowCollectionBehaviorFullScreenAuxiliary |
        NSWindowCollectionBehaviorStationary |
        NSWindowCollectionBehaviorIgnoresCycle;
    NSView *container = [[NSView alloc] initWithFrame:self.panel.contentView.bounds];
    container.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    container.wantsLayer = YES;
    container.layer.backgroundColor = NSColor.blackColor.CGColor;
    container.layer.cornerRadius = 9.0;
    container.layer.cornerCurve = kCACornerCurveContinuous;
    // Round only the top corners. The bottom edge stays square and touches the
    // built-in display's bottom bezel.
    container.layer.maskedCorners = kCALayerMinXMaxYCorner | kCALayerMaxXMaxYCorner;
    container.layer.masksToBounds = YES;
    self.surfaceView = [[TBHSurfaceView alloc] initWithFrame:
        NSMakeRect(6, 0, container.bounds.size.width - 12, container.bounds.size.height - 6)];
    self.surfaceView.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    self.surfaceView.wantsLayer = YES;
    self.surfaceView.layer.backgroundColor = NSColor.blackColor.CGColor;
    // The computed frame already has the source aspect ratio. Fill it exactly so
    // mouse coordinates map one-to-one to Touch Bar input coordinates.
    self.surfaceView.layer.contentsGravity = kCAGravityResize;
    self.surfaceView.layer.magnificationFilter = kCAFilterLinear;
    self.surfaceView.layer.minificationFilter = kCAFilterLinear;
    self.surfaceView.inputSize = self.touchBar.sourceSize;
    self.surfaceView.accessibilityLabel = @"Touch Bar mirror";
    self.surfaceView.accessibilityHelp = @"Mirrors the physical Touch Bar. Use its physical controls, or click the mirror with mouse control enabled.";
    __weak typeof(self) weakSelf = self;
    self.surfaceView.eventHandler = ^BOOL(NSEventType type, NSPoint point) {
        TBHAppDelegate *strongSelf = weakSelf;
        if (!strongSelf) { return NO; }
        if (type == NSEventTypeLeftMouseDown) {
            // Permission may have been granted in System Settings after the last
            // gesture. Check it on every press instead of relying on stale state.
            [strongSelf refreshAccessibilityPermissionWithPrompt:NO];
            if (!strongSelf.accessibilityTrusted) {
                [strongSelf showMouseControlPermissionAlert];
                return NO;
            }
        }
        return [strongSelf.touchBar postMouseEvent:type point:point];
    };
    [container addSubview:self.surfaceView];
    self.panel.contentView = container;
    [self positionPanel];
}

- (void)positionPanel {
    NSScreen *screen = [self builtInScreen];
    if (!screen) { return; }
    NSRect frame = TBHPanelFrame(screen.frame, screen.visibleFrame, self.touchBar.sourceSize,
        TBHA1990TouchBarWidthFraction(), self.widthAdjustment, self.horizontalOffset);
    if (!NSEqualRects(frame, self.panel.frame)) { [self.panel setFrame:frame display:YES]; }
}

- (NSImage *)statusImage {
    NSImage *image = [NSImage imageNamed:@"StatusIcon"];
    if (image) {
        image.size = NSMakeSize(22, 18);
        image.template = YES;
        return image;
    }
    return [NSImage imageWithSystemSymbolName:@"rectangle.bottomthird.inset.filled"
        accessibilityDescription:@"TouchBar HUD A1990"];
}

- (void)addAlignmentItemWithTitle:(NSString *)title action:(NSString *)action toMenu:(NSMenu *)menu {
    NSMenuItem *item = [[NSMenuItem alloc] initWithTitle:title
                                                  action:NSSelectorFromString(action)
                                           keyEquivalent:@""];
    item.target = self;
    [menu addItem:item];
}

- (void)createStatusItem {
    self.statusItem = [[NSStatusBar systemStatusBar] statusItemWithLength:NSVariableStatusItemLength];
    self.statusItem.button.image = [self statusImage];
    self.statusItem.button.accessibilityLabel = @"TouchBar HUD A1990";
    self.statusItem.button.toolTip = @"TouchBar HUD A1990";

    NSMenu *menu = [[NSMenu alloc] initWithTitle:@"TouchBar HUD A1990"];
    menu.delegate = self;
    menu.autoenablesItems = NO;
    self.visibilityMenuItem = [[NSMenuItem alloc] initWithTitle:@"Show Touch Bar"
                                                         action:@selector(toggleFromMenu:)
                                                  keyEquivalent:@"t"];
    self.visibilityMenuItem.keyEquivalentModifierMask = NSEventModifierFlagCommand | NSEventModifierFlagOption;
    self.visibilityMenuItem.target = self;
    [menu addItem:self.visibilityMenuItem];

    self.accessibilityMenuItem = [[NSMenuItem alloc] initWithTitle:@"Enable mouse control…"
                                                            action:@selector(requestAccessibilityPermission:)
                                                     keyEquivalent:@""];
    self.accessibilityMenuItem.target = self;
    [menu addItem:self.accessibilityMenuItem];

    NSMenu *opacityMenu = [[NSMenu alloc] initWithTitle:@"Opacity"];
    for (NSNumber *percent in @[@35, @50, @65, @80, @90, @100]) {
        NSMenuItem *item = [[NSMenuItem alloc]
            initWithTitle:[NSString stringWithFormat:@"%@%%", percent]
                   action:@selector(selectOpacity:)
            keyEquivalent:@""];
        item.target = self;
        item.representedObject = percent;
        CGFloat opacity = percent.doubleValue / 100.0;
        item.state = fabs(opacity - self.hudOpacity) < 0.001
            ? NSControlStateValueOn
            : NSControlStateValueOff;
        [opacityMenu addItem:item];
    }
    NSMenuItem *opacityRoot = [[NSMenuItem alloc] initWithTitle:@"Opacity" action:nil keyEquivalent:@""];
    opacityRoot.submenu = opacityMenu;
    [menu addItem:opacityRoot];

    [menu addItem:NSMenuItem.separatorItem];
    NSMenuItem *reposition = [[NSMenuItem alloc] initWithTitle:@"Move to bottom of built-in display"
                                                        action:@selector(reposition:)
                                                 keyEquivalent:@""];
    reposition.target = self;
    [menu addItem:reposition];

    NSMenu *alignmentMenu = [[NSMenu alloc] initWithTitle:@"Physical Alignment"];
    NSMenuItem *lengthInfo = [[NSMenuItem alloc]
        initWithTitle:@"A1990 width: 2170 / 2880 px (75.35% of display)"
               action:nil keyEquivalent:@""];
    lengthInfo.enabled = NO;
    [alignmentMenu addItem:lengthInfo];
    [alignmentMenu addItem:NSMenuItem.separatorItem];
    NSArray<NSDictionary<NSString *, NSString *> *> *alignmentActions = @[
        @{@"title": @"Move left 1 pt", @"action": @"moveLeft1:"},
        @{@"title": @"Move right 1 pt", @"action": @"moveRight1:"},
        @{@"title": @"Move left 5 pt", @"action": @"moveLeft5:"},
        @{@"title": @"Move right 5 pt", @"action": @"moveRight5:"},
        @{@"title": @"Make 1 pt narrower", @"action": @"makeNarrower1:"},
        @{@"title": @"Make 1 pt wider", @"action": @"makeWider1:"},
        @{@"title": @"Make 5 pt narrower", @"action": @"makeNarrower5:"},
        @{@"title": @"Make 5 pt wider", @"action": @"makeWider5:"},
        @{@"title": @"Reset to A1990 physical width", @"action": @"resetAlignment:"}
    ];
    for (NSDictionary<NSString *, NSString *> *definition in alignmentActions) {
        [self addAlignmentItemWithTitle:definition[@"title"] action:definition[@"action"] toMenu:alignmentMenu];
    }
    NSMenuItem *alignmentRoot = [[NSMenuItem alloc] initWithTitle:@"Physical alignment"
                                                           action:nil
                                                    keyEquivalent:@""];
    alignmentRoot.submenu = alignmentMenu;
    [menu addItem:alignmentRoot];

    NSMenuItem *diagnostics = [[NSMenuItem alloc] initWithTitle:@"Diagnostics…"
                                                         action:@selector(showDiagnostics:)
                                                  keyEquivalent:@""];
    diagnostics.target = self;
    [menu addItem:diagnostics];

    self.loginMenuItem = [[NSMenuItem alloc] initWithTitle:@"Start at login" action:@selector(toggleLoginItem:) keyEquivalent:@""];
    self.loginMenuItem.target = self;
    [menu addItem:self.loginMenuItem];
    NSMenuItem *retry = [[NSMenuItem alloc] initWithTitle:@"Retry Touch Bar connection" action:@selector(retryConnection:) keyEquivalent:@""];
    retry.target = self;
    [menu addItem:retry];
    [menu addItem:NSMenuItem.separatorItem];
    NSMenuItem *about = [[NSMenuItem alloc] initWithTitle:@"About TouchBar HUD A1990…"
        action:@selector(showAbout:) keyEquivalent:@""];
    about.target = self;
    [menu addItem:about];
    NSMenuItem *quit = [[NSMenuItem alloc] initWithTitle:@"Quit TouchBar HUD A1990"
                                                  action:@selector(terminate:)
                                           keyEquivalent:@"q"];
    quit.target = NSApp;
    [menu addItem:quit];
    self.statusItem.menu = menu;
}

- (void)registerGlobalShortcut {
    EventTypeSpec type = {kEventClassKeyboard, kEventHotKeyPressed};
    self.shortcutStatus = InstallApplicationEventHandler(&TBHHotKeyHandler, 1, &type,
        (__bridge void *)self, &_hotKeyHandlerRef);
    if (self.shortcutStatus == noErr) {
        EventHotKeyID identifier = {'TBHA', 1};
        self.shortcutStatus = RegisterEventHotKey(kVK_ANSI_T, cmdKey | optionKey, identifier,
            GetApplicationEventTarget(), 0, &_hotKeyRef);
    }
}

- (void)screenParametersChanged:(NSNotification *)notification {
    (void)notification;
    [self positionPanel];
    [self updateConnection];
}

- (void)workspaceSuspended:(NSNotification *)notification {
    if ([notification.name isEqualToString:NSWorkspaceWillSleepNotification]) { self.sleeping = YES; }
    else { self.sessionInactive = YES; }
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(updateConnection) object:nil];
    [self updateConnection];
}

- (void)workspaceResumed:(NSNotification *)notification {
    if ([notification.name isEqualToString:NSWorkspaceDidWakeNotification]) { self.sleeping = NO; }
    else { self.sessionInactive = NO; }
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(updateConnection) object:nil];
    // One bounded retry lets WindowServer restore the built-in display after wake.
    [self performSelector:@selector(updateConnection) withObject:nil afterDelay:1.0];
}

- (void)activeSpaceChanged:(NSNotification *)notification {
    (void)notification;
    if (self.shuttingDown) { return; }
    [self positionPanel];
    // Full-screen transitions animate. Check again after WindowServer has settled.
    __weak typeof(self) weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        TBHAppDelegate *strongSelf = weakSelf;
        if (!strongSelf || strongSelf.shuttingDown) { return; }
        if (strongSelf.panel.isVisible) {
            [strongSelf.panel orderFrontRegardless];
        } else if (!strongSelf.manuallyHidden) {
            [strongSelf revealHUDIfNeeded];
        }
    });
}

- (void)updateConnection {
    if (self.shuttingDown) { return; }
    BOOL shouldSuspend = self.sleeping || self.sessionInactive || ![self builtInScreen];
    if (shouldSuspend) {
        [self hideImmediately];
        [self.touchBar stop];
        self.suspended = YES;
        self.connectionStarted = NO;
        [self updateStreamStatus];
        return;
    }
    self.suspended = NO;
    if (!self.connectionStarted) {
        self.connectionStarted = YES;
        BOOL started = [self.touchBar start];
        self.surfaceView.inputSize = self.touchBar.sourceSize;
        [self positionPanel];
        [self updateStreamStatus];
        if (started && !self.manuallyHidden) { [self revealHUDIfNeeded]; }
    }
}

- (void)retryConnection:(id)sender {
    (void)sender;
    // Do not order out here: retrying a live mirror should not make it blink away.
    [self.touchBar stop];
    [self.surfaceView displaySurface:NULL];
    self.connectionStarted = NO;
    [self updateConnection];
}

- (void)updateStreamStatus {
    NSString *reason = self.suspended ? @"Waiting for the active session and built-in display."
        : self.touchBar.failureReason;
    self.statusItem.button.image = reason ? nil : [self statusImage];
    self.statusItem.button.title = reason ? @"TB!" : @"";
    self.statusItem.button.toolTip = reason ?: @"TouchBar HUD A1990";
    self.visibilityMenuItem.enabled = self.panel.isVisible ||
        (self.connectionStarted && !self.touchBar.failureReason && !self.suspended);
    // A failure may clear the image, but it never closes the mirror window.
    if (!self.touchBar.isReady) { [self.surfaceView displaySurface:NULL]; }
    [self refreshAccessibilityPermissionWithPrompt:NO];
}

- (void)receivedFrame {
    if (self.shuttingDown || self.suspended) { return; }
    if (!self.touchBar.latestSurface) {
        if (self.panel.isVisible) { [self.surfaceView displaySurface:NULL]; }
        return;
    }
    if (!self.manuallyHidden && !self.panel.isVisible) { [self revealHUDIfNeeded]; }
    if (self.panel.isVisible) { [self.surfaceView displaySurface:self.touchBar.latestSurface]; }
}

- (void)refreshAccessibilityPermissionWithPrompt:(BOOL)prompt {
    NSDictionary *options = @{(__bridge NSString *)kAXTrustedCheckOptionPrompt: @(prompt)};
    self.accessibilityTrusted = AXIsProcessTrustedWithOptions((__bridge CFDictionaryRef)options);
    // Let the view deliver a press to the event handler even without permission;
    // the handler re-checks Accessibility and gives the user an actionable prompt.
    // The handler still refuses to forward input until permission is actually granted.
    BOOL backendEnabled = self.touchBar.supportsMouseInput && self.touchBar.isReady;
    if (!backendEnabled) { [self.surfaceView cancelInteraction]; }
    self.surfaceView.inputEnabled = backendEnabled;
    self.accessibilityMenuItem.title = !self.touchBar.supportsMouseInput ? @"Mouse control: unavailable"
        : self.accessibilityTrusted ? @"Mouse control permission: enabled" : @"Enable mouse control (Accessibility)…";
    self.accessibilityMenuItem.enabled = self.touchBar.supportsMouseInput && !self.accessibilityTrusted;
}

- (void)showMouseControlPermissionAlert {
    if (self.mouseControlAlertShown) { return; }
    self.mouseControlAlertShown = YES;
    NSAlert *alert = [[NSAlert alloc] init];
    alert.messageText = @"Mouse clicks need Accessibility permission";
    alert.informativeText = @"The physical Touch Bar still works without this permission. "
        "To click the on-screen mirror with the mouse:\n\n"
        "1. Open System Settings → Privacy & Security → Accessibility.\n"
        "2. Turn on TouchBar HUD A1990.\n"
        "3. After an app update, if it is already on, turn it off and back on.\n\n"
        "You can also reopen this from the menu-bar icon → Enable mouse control (Accessibility)….";
    [alert addButtonWithTitle:@"Open System Settings"];
    [alert addButtonWithTitle:@"Not Now"];
    if (@available(macOS 14.0, *)) { [NSApp activate]; }
    else { [NSApp activateIgnoringOtherApps:YES]; }
    if ([alert runModal] == NSAlertFirstButtonReturn) {
        [self requestAccessibilityPermission:nil];
    }
}

- (void)requestAccessibilityPermission:(id)sender {
    (void)sender;
    [self refreshAccessibilityPermissionWithPrompt:YES];
    [NSWorkspace.sharedWorkspace openURL:[NSURL URLWithString:@"x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"]];
}

- (void)menuWillOpen:(NSMenu *)menu {
    (void)menu;
    [self refreshAccessibilityPermissionWithPrompt:NO];
    SMAppServiceStatus status = SMAppService.mainAppService.status;
    self.loginMenuItem.state = status == SMAppServiceStatusEnabled ? NSControlStateValueOn
        : status == SMAppServiceStatusRequiresApproval ? NSControlStateValueMixed : NSControlStateValueOff;
    self.loginMenuItem.title = status == SMAppServiceStatusRequiresApproval
        ? @"Start at login (approval required)…" : @"Start at login";
}

- (void)toggleLoginItem:(id)sender {
    (void)sender;
    SMAppService *service = SMAppService.mainAppService;
    if (service.status == SMAppServiceStatusRequiresApproval) {
        [SMAppService openSystemSettingsLoginItems];
        return;
    }
    NSError *error = nil;
    BOOL success = service.status == SMAppServiceStatusEnabled
        ? [service unregisterAndReturnError:&error] : [service registerAndReturnError:&error];
    if (!success) {
        NSAlert *alert = [[NSAlert alloc] init];
        alert.messageText = @"Could not change Start at login";
        alert.informativeText = error.localizedDescription ?: @"Move the app to Applications and try again.";
        [alert runModal];
    }
    [self menuWillOpen:self.statusItem.menu];
}

- (void)hideImmediately {
    [self.surfaceView cancelInteraction];
    [self.panel orderOut:nil];
    [self.surfaceView displaySurface:NULL];
    self.visibilityMenuItem.title = @"Show Touch Bar";
}

- (void)revealHUDIfNeeded {
    if (self.manuallyHidden || self.suspended || !self.connectionStarted ||
        self.touchBar.failureReason || ![self builtInScreen]) { return; }
    if (!self.panel.isVisible) {
        [self refreshAccessibilityPermissionWithPrompt:NO];
        [self.surfaceView displaySurface:self.touchBar.latestSurface];
        self.panel.alphaValue = self.hudOpacity;
        [self.panel orderFrontRegardless];
    }
    self.visibilityMenuItem.title = @"Hide Touch Bar";
}

- (void)toggleHUD {
    if (self.panel.isVisible) {
        self.manuallyHidden = YES;
        [self hideImmediately];
    } else {
        self.manuallyHidden = NO;
        [self revealHUDIfNeeded];
    }
}

- (void)toggleFromMenu:(id)sender {
    (void)sender;
    [self toggleHUD];
}

- (void)selectOpacity:(NSMenuItem *)sender {
    self.hudOpacity = [sender.representedObject doubleValue] / 100.0;
    [[self preferences] setDouble:self.hudOpacity forKey:TBHOpacityKey];
    for (NSMenuItem *item in sender.menu.itemArray) {
        item.state = (item == sender) ? NSControlStateValueOn : NSControlStateValueOff;
    }
    if (self.panel.isVisible) {
        self.panel.alphaValue = self.hudOpacity;
    }
}

- (void)reposition:(id)sender {
    (void)sender;
    [self positionPanel];
    if (!self.manuallyHidden) { [self revealHUDIfNeeded]; }
}

- (void)saveAlignmentAndReposition {
    [[self preferences] setDouble:self.widthAdjustment forKey:TBHWidthAdjustmentKey];
    [[self preferences] setDouble:self.horizontalOffset forKey:TBHHorizontalOffsetKey];
    [self positionPanel];
    if (!self.manuallyHidden) { [self revealHUDIfNeeded]; }
}

- (void)adjustHorizontalBy:(CGFloat)delta {
    self.horizontalOffset = TBHClampedValue(self.horizontalOffset + delta, self.horizontalOffset, -4000, 4000);
    [self saveAlignmentAndReposition];
}

- (void)adjustWidthBy:(CGFloat)delta {
    self.widthAdjustment = TBHClampedValue(self.widthAdjustment + delta, self.widthAdjustment, -2000, 2000);
    [self saveAlignmentAndReposition];
}

- (void)moveLeft1:(id)sender { (void)sender; [self adjustHorizontalBy:-1.0]; }
- (void)moveRight1:(id)sender { (void)sender; [self adjustHorizontalBy:1.0]; }
- (void)moveLeft5:(id)sender { (void)sender; [self adjustHorizontalBy:-5.0]; }
- (void)moveRight5:(id)sender { (void)sender; [self adjustHorizontalBy:5.0]; }
- (void)makeNarrower1:(id)sender { (void)sender; [self adjustWidthBy:-1.0]; }
- (void)makeWider1:(id)sender { (void)sender; [self adjustWidthBy:1.0]; }
- (void)makeNarrower5:(id)sender { (void)sender; [self adjustWidthBy:-5.0]; }
- (void)makeWider5:(id)sender { (void)sender; [self adjustWidthBy:5.0]; }

- (void)resetAlignment:(id)sender {
    (void)sender;
    self.widthAdjustment = 0.0;
    self.horizontalOffset = 0.0;
    [self saveAlignmentAndReposition];
}

- (NSDictionary<NSString *, id> *)diagnosticSnapshot {
    NSScreen *screen = [self builtInScreen];
    return @{ @"stream_ready": @(self.touchBar.isReady),
        @"failure_reason": self.touchBar.failureReason ?: @"",
        @"source_width": @(self.touchBar.sourceSize.width), @"source_height": @(self.touchBar.sourceSize.height),
        @"built_in_display": @(screen != nil), @"suspended": @(self.suspended),
        @"mouse_input_enabled": @(self.surfaceView.inputEnabled && self.accessibilityTrusted),
        @"mouse_input_backend_ready": @(self.surfaceView.inputEnabled),
        @"accessibility_trusted": @(self.accessibilityTrusted),
        @"shortcut_status": @(self.shortcutStatus),
        @"received_frames": @(self.touchBar.receivedFrameCount), @"delivered_frames": @(self.touchBar.deliveredFrameCount),
        @"hud_visible": @(self.panel.isVisible), @"hidden_by_user": @(self.manuallyHidden),
        @"auto_hide": @NO,
        @"on_active_space": @(self.panel.isOnActiveSpace),
        @"occlusion_visible": @((self.panel.occlusionState & NSWindowOcclusionStateVisible) != 0),
        @"hardware_model": self.hardwareModelIdentifier ?: @"unknown",
        @"a1990_width_fraction": @(TBHA1990TouchBarWidthFraction()),
        @"width_adjustment": @(self.widthAdjustment),
        @"horizontal_offset": @(self.horizontalOffset),
        @"panel_level": @(self.panel.level),
        @"full_screen_auxiliary": @((self.panel.collectionBehavior & NSWindowCollectionBehaviorFullScreenAuxiliary) != 0),
        @"can_join_all_spaces": @((self.panel.collectionBehavior & NSWindowCollectionBehaviorCanJoinAllSpaces) != 0),
        @"panel_width": @(self.panel.frame.size.width),
        @"panel_height": @(self.panel.frame.size.height),
        @"panel_bottom": @(self.panel.frame.origin.y),
        @"screen_width": @(screen ? screen.frame.size.width : 0),
        @"screen_visible_bottom": @(screen ? screen.visibleFrame.origin.y : 0) };
}

- (void)showAbout:(id)sender {
    (void)sender;
    NSMutableParagraphStyle *paragraph = [[NSMutableParagraphStyle alloc] init];
    paragraph.alignment = NSTextAlignmentCenter;
    NSAttributedString *description = [[NSAttributedString alloc]
        initWithString:@"Always-on Touch Bar mirror for the A1990.\nSized to the physical Touch Bar width."
        attributes:@{NSParagraphStyleAttributeName: paragraph,
            NSFontAttributeName: [NSFont systemFontOfSize:12],
            NSForegroundColorAttributeName: NSColor.secondaryLabelColor}];
    // AppKit reads the icon, version, build, and copyright directly from the bundle.
    [NSApp orderFrontStandardAboutPanelWithOptions:@{NSAboutPanelOptionCredits: description}];
    if (@available(macOS 14.0, *)) { [NSApp activate]; }
    else { [NSApp activateIgnoringOtherApps:YES]; }
}

- (void)showDiagnostics:(id)sender {
    (void)sender;
    [self refreshAccessibilityPermissionWithPrompt:NO];
    NSScreen *screen = [self builtInScreen];
    CGFloat physicalWidth = screen ? screen.frame.size.width * TBHA1990TouchBarWidthFraction() : 0;
    NSString *details = [NSString stringWithFormat:
        @"Touch Bar stream: %@\n%@\nMouse control: %@\nBuilt-in display: %@\n"
        "Shortcut ⌥⌘T: %@\nAuto-hide: disabled\nOpacity: %.0f%%\n"
        "Laptop model: %@\n"
        "Sizing: A1990 fixed width, 2170 / 2880 of the display\n"
        "Calibrated mirror width on this display: %.1f pt\n"
        "Alignment: width %+.0f pt, horizontal %+.0f pt\n"
        "Window bottom: %.0f pt (visible-frame bottom: %.0f pt)\n"
        "Window level: %.0f\nFull-screen auxiliary: %@\nAll Spaces: %@\n"
        "On active Space: %@\nWindow occlusion visible: %@\n"
        "Frames received / delivered: %lu / %lu\n\n"
        "This is a mirror. If macOS renders nothing for the Touch Bar, the window stays "
        "visible but its content is blank. Private macOS APIs can change after an OS update.",
        self.touchBar.isReady ? @"active" : @"unavailable",
        self.suspended ? @"Waiting for the active session and built-in display." : self.touchBar.failureReason ?: @"",
        self.accessibilityTrusted ? @"enabled"
            : self.surfaceView.inputEnabled ? @"needs Accessibility permission" : @"unavailable",
        screen ? @"available" : @"unavailable",
        self.shortcutStatus == noErr ? @"registered" : [NSString stringWithFormat:@"unavailable (error %d)", (int)self.shortcutStatus],
        self.hudOpacity * 100,
        self.hardwareModelIdentifier ?: @"unknown",
        physicalWidth, self.widthAdjustment, self.horizontalOffset,
        (double)self.panel.frame.origin.y, (double)(screen ? screen.visibleFrame.origin.y : 0),
        (double)self.panel.level,
        (self.panel.collectionBehavior & NSWindowCollectionBehaviorFullScreenAuxiliary) ? @"yes" : @"no",
        (self.panel.collectionBehavior & NSWindowCollectionBehaviorCanJoinAllSpaces) ? @"yes" : @"no",
        self.panel.isOnActiveSpace ? @"yes" : @"no",
        (self.panel.occlusionState & NSWindowOcclusionStateVisible) ? @"yes" : @"no",
        (unsigned long)self.touchBar.receivedFrameCount, (unsigned long)self.touchBar.deliveredFrameCount];
    NSAlert *alert = [[NSAlert alloc] init];
    alert.messageText = @"TouchBar HUD A1990 Diagnostics";
    alert.informativeText = details;
    [alert runModal];
}
@end

static OSStatus TBHHotKeyHandler(EventHandlerCallRef nextHandler, EventRef event, void *userData) {
    (void)nextHandler;
    EventHotKeyID identifier = {0};
    OSStatus status = GetEventParameter(event, kEventParamDirectObject, typeEventHotKeyID, NULL,
        sizeof(identifier), NULL, &identifier);
    if (status != noErr || identifier.signature != 'TBHA' || identifier.id != 1) { return eventNotHandledErr; }
    [(__bridge TBHAppDelegate *)userData toggleHUD];
    return noErr;
}
