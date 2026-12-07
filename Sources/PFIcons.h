#import <UIKit/UIKit.h>

// Line icons drawn in code, so the app ships no image assets. All are template images.
@interface PFIcons : NSObject
+ (UIImage *)playlistsIcon;
+ (UIImage *)artistsIcon;
+ (UIImage *)albumsIcon;
+ (UIImage *)songsIcon;
+ (UIImage *)settingsIcon;
+ (UIImage *)playIconOfSize:(CGFloat)size;
+ (UIImage *)pauseIconOfSize:(CGFloat)size;
+ (UIImage *)nextIconOfSize:(CGFloat)size;
+ (UIImage *)previousIconOfSize:(CGFloat)size;
+ (UIImage *)placeholderArtworkOfSize:(CGFloat)size;
@end
