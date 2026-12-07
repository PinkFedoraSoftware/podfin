#import <UIKit/UIKit.h>

// The "now playing" bar that sits above the tab bar. Tap it to open Now Playing.
@interface PFMiniPlayerView : UIView
@property (nonatomic, copy) void (^onTap)(void);
@end
