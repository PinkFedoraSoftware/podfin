#import <Foundation/Foundation.h>

typedef void (^PFCompletion)(id result, NSError *error);

// Minimal Jellyfin API client for the toolchain spike.
@interface PFJellyfinClient : NSObject
@property (nonatomic, copy, readonly) NSString *serverURL;
@property (nonatomic, copy, readonly) NSString *accessToken;
@property (nonatomic, copy, readonly) NSString *userId;
@property (nonatomic, readonly) BOOL isSignedIn;

- (instancetype)initWithServerURL:(NSString *)serverURL;
- (void)signInWithUsername:(NSString *)username password:(NSString *)password completion:(PFCompletion)completion;
// Calls back with an NSArray of item dictionaries (Name, Id, AlbumArtist, Album, RunTimeTicks).
- (void)fetchRandomSongsWithLimit:(NSUInteger)limit completion:(PFCompletion)completion;
// Stream URL that asks the server to direct-play MP3/AAC/ALAC and transcode the rest to MP3.
- (NSURL *)streamURLForItemId:(NSString *)itemId;
- (NSURL *)imageURLForItemId:(NSString *)itemId maxWidth:(NSUInteger)maxWidth;
@end
