#import <UIKit/UIKit.h>

// Loads artwork with an in-memory cache. NSURLCache covers the disk side.
@interface PFImageLoader : NSObject
+ (instancetype)sharedLoader;
- (UIImage *)cachedImageForURL:(NSURL *)url;
- (void)loadImageAtURL:(NSURL *)url completion:(void (^)(UIImage *image))completion;
@end
