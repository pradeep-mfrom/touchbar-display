#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>

NS_ASSUME_NONNULL_BEGIN
/// Native pixel dimensions used by the A1990 (MacBookPro15,1) calibration.
FOUNDATION_EXPORT const CGFloat TBHA1990ScreenPixelWidth;
FOUNDATION_EXPORT const CGFloat TBHA1990TouchBarPixelWidth;
/// 2170 / 2880. The Touch Bar image occupies this fraction of the built-in display width.
FOUNDATION_EXPORT CGFloat TBHA1990TouchBarWidthFraction(void);
/// Cached local hw.model lookup. Returns nil if the system cannot supply it.
FOUNDATION_EXPORT NSString * _Nullable TBHHardwareModelIdentifier(void);
NS_ASSUME_NONNULL_END
