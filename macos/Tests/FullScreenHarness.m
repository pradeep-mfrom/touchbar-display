#import <Cocoa/Cocoa.h>
#import <stdio.h>

// Temporary integration-test helper: opens a normal full-screen window in a
// separate process so the HUD's full-screen overlay can be observed on the M1.
@interface FullScreenHarnessDelegate : NSObject <NSApplicationDelegate, NSWindowDelegate>
@property(nonatomic, strong) NSWindow *window;
@end

@implementation FullScreenHarnessDelegate

- (void)log:(NSString *)message {
    fprintf(stdout, "%s\n", message.UTF8String);
    fflush(stdout);
}

- (void)applicationDidFinishLaunching:(NSNotification *)notification {
    (void)notification;
    [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
    NSMenu *mainMenu = [[NSMenu alloc] init];
    NSMenuItem *applicationItem = [[NSMenuItem alloc] init];
    [mainMenu addItem:applicationItem];
    NSMenu *applicationMenu = [[NSMenu alloc] initWithTitle:@"Full-screen test"];
    [applicationMenu addItemWithTitle:@"Quit" action:@selector(terminate:) keyEquivalent:@"q"];
    applicationItem.submenu = applicationMenu;
    NSApp.mainMenu = mainMenu;

    self.window = [[NSWindow alloc] initWithContentRect:NSMakeRect(120, 120, 1000, 700)
        styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable |
                  NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable
        backing:NSBackingStoreBuffered defer:NO];
    self.window.title = @"TouchBar HUD A1990 full-screen overlay test";
    self.window.backgroundColor = [NSColor colorWithCalibratedRed:0.12 green:0.17 blue:0.28 alpha:1.0];
    self.window.collectionBehavior = NSWindowCollectionBehaviorFullScreenPrimary;
    self.window.delegate = self;
    [self.window center];
    [self.window makeKeyAndOrderFront:nil];
    [NSApp activateIgnoringOtherApps:YES];

    __weak typeof(self) weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        FullScreenHarnessDelegate *strongSelf = weakSelf;
        [strongSelf log:@"requesting full screen"];
        [strongSelf.window toggleFullScreen:nil];
    });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(4.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        FullScreenHarnessDelegate *strongSelf = weakSelf;
        BOOL fullScreen = (strongSelf.window.styleMask & NSWindowStyleMaskFullScreen) != 0;
        [strongSelf log:fullScreen ? @"FULLSCREEN_ACTIVE" : @"NOT_FULLSCREEN"];
    });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(18.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        FullScreenHarnessDelegate *strongSelf = weakSelf;
        [strongSelf log:@"finishing"];
        [NSApp terminate:nil];
    });
}

- (void)windowDidEnterFullScreen:(NSNotification *)notification {
    (void)notification;
    [self log:@"WINDOW_DID_ENTER_FULLSCREEN"];
}

- (void)windowDidExitFullScreen:(NSNotification *)notification {
    (void)notification;
    [self log:@"WINDOW_DID_EXIT_FULLSCREEN"];
}

@end

int main(int argc, const char *argv[]) {
    (void)argc;
    (void)argv;
    @autoreleasepool {
        NSApplication *application = NSApplication.sharedApplication;
        __attribute__((objc_precise_lifetime)) FullScreenHarnessDelegate *delegate =
            [[FullScreenHarnessDelegate alloc] init];
        application.delegate = delegate;
        [application run];
    }
    return 0;
}
