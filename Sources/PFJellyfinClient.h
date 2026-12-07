#import <Foundation/Foundation.h>

typedef void (^PFCompletion)(id result, NSError *error);
// items: array of Jellyfin BaseItemDto dictionaries; total: TotalRecordCount for paging.
typedef void (^PFItemsCompletion)(NSArray *items, NSUInteger total, NSError *error);

extern NSString *const PFClientDidSignOutNotification;

// Jellyfin API client. One shared instance holds the signed-in session,
// which is kept in the Keychain between launches.
@interface PFJellyfinClient : NSObject
@property (nonatomic, copy, readonly) NSString *serverURL;
@property (nonatomic, copy, readonly) NSString *username;
@property (nonatomic, copy, readonly) NSString *serverName;
@property (nonatomic, copy, readonly) NSString *accessToken;
@property (nonatomic, copy, readonly) NSString *userId;
@property (nonatomic, readonly) BOOL isSignedIn;

+ (instancetype)sharedClient;

- (void)signInToServer:(NSString *)serverURL username:(NSString *)username password:(NSString *)password completion:(PFCompletion)completion;
- (void)signOut;

// GET a path (starting with /) with query parameters; calls back with the parsed "Items" list.
- (void)fetchItemsAtPath:(NSString *)path parameters:(NSDictionary *)parameters completion:(PFItemsCompletion)completion;

- (NSURL *)streamURLForItemId:(NSString *)itemId startTicks:(long long)startTicks;
// Returns nil when the item has no primary image, so callers can skip the request.
- (NSURL *)imageURLForItem:(NSDictionary *)item maxWidth:(NSUInteger)maxWidth;

- (void)reportPlaybackStart:(NSDictionary *)info;
- (void)reportPlaybackProgress:(NSDictionary *)info;
- (void)reportPlaybackStopped:(NSDictionary *)info;

// Display helpers for BaseItemDto dictionaries.
+ (NSString *)artistNameForItem:(NSDictionary *)item;
+ (NSTimeInterval)durationForItem:(NSDictionary *)item;
// YES when iOS 9 can play the file as stored, so the stream supports seeking.
+ (BOOL)isDirectPlayable:(NSDictionary *)item;
@end
