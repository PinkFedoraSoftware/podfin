#import "PFImageLoader.h"

@interface PFImageLoader ()
@property (nonatomic, strong) NSCache *cache;
@property (nonatomic, strong) NSURLSession *session;
@end

@implementation PFImageLoader

+ (instancetype)sharedLoader {
	static PFImageLoader *loader;
	static dispatch_once_t once;
	dispatch_once(&once, ^{ loader = [[self alloc] init]; });
	return loader;
}

- (instancetype)init {
	if ((self = [super init])) {
		_cache = [[NSCache alloc] init];
		_cache.totalCostLimit = 24 * 1024 * 1024; // The iPod has 512 MB of RAM; keep artwork modest.
		NSURLSessionConfiguration *config = [NSURLSessionConfiguration defaultSessionConfiguration];
		config.URLCache = [[NSURLCache alloc] initWithMemoryCapacity:4 * 1024 * 1024 diskCapacity:64 * 1024 * 1024 diskPath:@"artwork"];
		config.requestCachePolicy = NSURLRequestReturnCacheDataElseLoad;
		_session = [NSURLSession sessionWithConfiguration:config];
		[[NSNotificationCenter defaultCenter] addObserver:_cache selector:@selector(removeAllObjects) name:UIApplicationDidReceiveMemoryWarningNotification object:nil];
	}
	return self;
}

- (UIImage *)cachedImageForURL:(NSURL *)url {
	return url ? [self.cache objectForKey:url.absoluteString] : nil;
}

- (void)loadImageAtURL:(NSURL *)url completion:(void (^)(UIImage *image))completion {
	if (!url) { completion(nil); return; }
	UIImage *cached = [self cachedImageForURL:url];
	if (cached) { completion(cached); return; }
	[[self.session dataTaskWithURL:url completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
		UIImage *image = data.length ? [UIImage imageWithData:data scale:[UIScreen mainScreen].scale] : nil;
		if (image) {
			// Decode off the main thread so scrolling stays smooth on the A5.
			UIGraphicsBeginImageContextWithOptions(image.size, YES, image.scale);
			[image drawAtPoint:CGPointZero];
			UIImage *decoded = UIGraphicsGetImageFromCurrentImageContext() ?: image;
			UIGraphicsEndImageContext();
			image = decoded;
			[self.cache setObject:image forKey:url.absoluteString cost:(NSUInteger)(image.size.width * image.size.height * image.scale * image.scale * 4)];
		}
		dispatch_async(dispatch_get_main_queue(), ^{ completion(image); });
	}] resume];
}

@end
