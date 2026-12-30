#import "TBHDeviceSizing.h"
#import <sys/sysctl.h>

const CGFloat TBHA1990ScreenPixelWidth = 2880.0;
const CGFloat TBHA1990TouchBarPixelWidth = 2170.0;

CGFloat TBHA1990TouchBarWidthFraction(void) {
    return TBHA1990TouchBarPixelWidth / TBHA1990ScreenPixelWidth;
}

NSString *TBHHardwareModelIdentifier(void) {
    static NSString *identifier;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        char model[128] = {0};
        size_t size = sizeof(model);
        if (sysctlbyname("hw.model", model, &size, NULL, 0) == 0 && size > 1 && size <= sizeof(model)) {
            model[sizeof(model) - 1] = '\0';
            identifier = [[NSString alloc] initWithUTF8String:model];
        }
    });
    return identifier;
}
