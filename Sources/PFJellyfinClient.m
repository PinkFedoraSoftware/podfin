#import "PFJellyfinClient.h"
#import "PFKeychain.h"
#import <UIKit/UIKit.h>

NSString *const PFClientDidSignOutNotification = @"PFClientDidSignOutNotification";

static NSString *const PFClientName = @"Podfin";
static NSString *const PFClientVersion = @"0.2.0";
static NSString *const PFSessionAccount = @"session";
static const double PFTicksPerSecond = 10000000.0;

@interface PFJellyfinClient ()
@property (nonatomic, copy, readwrite) NSString *serverURL;
@property (nonatomic, copy, readwrite) NSString *username;
@property (nonatomic, copy, readwrite) NSString *serverName;
@property (nonatomic, copy, readwrite) NSString *accessToken;
@property (nonatomic, copy, readwrite) NSString *userId;
@property (nonatomic, strong) NSURLSession *session;
@end

@implementation PFJellyfinClient

+ (instancetype)sharedClient {
	static PFJellyfinClient *client;
	static dispatch_once_t once;
	dispatch_once(&once, ^{ client = [[self alloc] init]; });
	return client;
}

- (instancetype)init {
	if ((self = [super init])) {
		NSURLSessionConfiguration *config = [NSURLSessionConfiguration defaultSessionConfiguration];
		config.timeoutIntervalForRequest = 30;
		_session = [NSURLSession sessionWithConfiguration:config];
		NSDictionary *saved = [PFKeychain dictionaryForAccount:PFSessionAccount];
		_serverURL = saved[@"server"];
		_username = saved[@"username"];
		_serverName = saved[@"serverName"];
		_accessToken = saved[@"token"];
		_userId = saved[@"userId"];
	}
	return self;
}

- (BOOL)isSignedIn {
	return self.accessToken.length > 0 && self.userId.length > 0 && self.serverURL.length > 0;
}

#pragma mark - Requests

- (NSString *)deviceId {
	return [UIDevice currentDevice].identifierForVendor.UUIDString ?: @"podfin-unknown-device";
}

- (NSString *)authorizationHeader {
	NSMutableString *header = [NSMutableString stringWithFormat:@"MediaBrowser Client=\"%@\", Device=\"%@\", DeviceId=\"%@\", Version=\"%@\"",
		PFClientName, [UIDevice currentDevice].model ?: @"iPod touch", [self deviceId], PFClientVersion];
	if (self.accessToken) [header appendFormat:@", Token=\"%@\"", self.accessToken];
	return header;
}

static NSString *PFEscape(NSString *value) {
	NSMutableCharacterSet *allowed = [[NSCharacterSet URLQueryAllowedCharacterSet] mutableCopy];
	[allowed removeCharactersInString:@"&=+?#"];
	return [[value description] stringByAddingPercentEncodingWithAllowedCharacters:allowed] ?: @"";
}

- (NSURL *)URLForPath:(NSString *)path parameters:(NSDictionary *)parameters {
	NSMutableArray *pairs = [NSMutableArray array];
	for (NSString *key in [parameters.allKeys sortedArrayUsingSelector:@selector(compare:)]) {
		[pairs addObject:[NSString stringWithFormat:@"%@=%@", key, PFEscape(parameters[key])]];
	}
	NSString *string = [self.serverURL stringByAppendingString:path];
	if (pairs.count) string = [string stringByAppendingFormat:@"?%@", [pairs componentsJoinedByString:@"&"]];
	return [NSURL URLWithString:string];
}

- (void)sendRequest:(NSMutableURLRequest *)request completion:(PFCompletion)completion {
	[request setValue:[self authorizationHeader] forHTTPHeaderField:@"Authorization"];
	[request setValue:@"application/json" forHTTPHeaderField:@"Accept"];
	[[self.session dataTaskWithRequest:request completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
		id json = nil;
		NSInteger status = [response isKindOfClass:[NSHTTPURLResponse class]] ? [(NSHTTPURLResponse *)response statusCode] : 0;
		if (!error && (status < 200 || status >= 300)) {
			NSString *message = status == 401 ? @"Wrong username or password, or your session expired." : [NSString stringWithFormat:@"The server returned HTTP %ld.", (long)status];
			error = [NSError errorWithDomain:@"PodfinHTTP" code:status userInfo:@{NSLocalizedDescriptionKey: message}];
		} else if (!error && data.length) {
			json = [NSJSONSerialization JSONObjectWithData:data options:0 error:&error];
		}
		dispatch_async(dispatch_get_main_queue(), ^{
			if (status == 401 && self.isSignedIn && ![request.URL.path hasSuffix:@"AuthenticateByName"]) [self signOut];
			if (completion) completion(json, error);
		});
	}] resume];
}

- (void)postJSON:(NSDictionary *)body toPath:(NSString *)path completion:(PFCompletion)completion {
	NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:[self URLForPath:path parameters:nil]];
	request.HTTPMethod = @"POST";
	[request setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
	request.HTTPBody = [NSJSONSerialization dataWithJSONObject:body options:0 error:NULL];
	[self sendRequest:request completion:completion];
}

#pragma mark - Session

- (void)signInToServer:(NSString *)serverURL username:(NSString *)username password:(NSString *)password completion:(PFCompletion)completion {
	serverURL = [serverURL stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
	if (serverURL.length && [serverURL rangeOfString:@"://"].location == NSNotFound) serverURL = [@"https://" stringByAppendingString:serverURL];
	while ([serverURL hasSuffix:@"/"]) serverURL = [serverURL substringToIndex:serverURL.length - 1];
	if (![NSURL URLWithString:serverURL].host) {
		completion(nil, [NSError errorWithDomain:@"Podfin" code:2 userInfo:@{NSLocalizedDescriptionKey: @"That server address doesn't look right."}]);
		return;
	}
	self.serverURL = serverURL;
	self.accessToken = nil;
	self.userId = nil;
	[self postJSON:@{@"Username": username ?: @"", @"Pw": password ?: @""} toPath:@"/Users/AuthenticateByName" completion:^(id result, NSError *error) {
		if (!error && [result isKindOfClass:[NSDictionary class]]) {
			self.accessToken = result[@"AccessToken"];
			self.userId = result[@"User"][@"Id"];
			self.username = result[@"User"][@"Name"] ?: username;
			self.serverName = result[@"User"][@"ServerName"] ?: [NSURL URLWithString:serverURL].host;
		}
		if (!error && !self.isSignedIn) {
			error = [NSError errorWithDomain:@"Podfin" code:1 userInfo:@{NSLocalizedDescriptionKey: @"The server didn't return a session."}];
		}
		if (!error) {
			[PFKeychain setDictionary:@{@"server": self.serverURL, @"username": self.username ?: @"", @"serverName": self.serverName ?: @"",
				@"token": self.accessToken, @"userId": self.userId} forAccount:PFSessionAccount];
		}
		completion(result, error);
	}];
}

- (void)signOut {
	if (self.isSignedIn) {
		NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:[self URLForPath:@"/Sessions/Logout" parameters:nil]];
		request.HTTPMethod = @"POST";
		[request setValue:[self authorizationHeader] forHTTPHeaderField:@"Authorization"];
		[[self.session dataTaskWithRequest:request] resume];
	}
	self.accessToken = nil;
	self.userId = nil;
	[PFKeychain removeAccount:PFSessionAccount];
	[[NSNotificationCenter defaultCenter] postNotificationName:PFClientDidSignOutNotification object:self];
}

#pragma mark - Library

- (void)fetchItemsAtPath:(NSString *)path parameters:(NSDictionary *)parameters completion:(PFItemsCompletion)completion {
	NSMutableDictionary *query = [parameters mutableCopy] ?: [NSMutableDictionary dictionary];
	if (!query[@"userId"] && !query[@"UserId"]) query[@"userId"] = self.userId ?: @"";
	query[@"EnableTotalRecordCount"] = @"true";
	NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:[self URLForPath:path parameters:query]];
	[self sendRequest:request completion:^(id result, NSError *error) {
		NSArray *items = [result isKindOfClass:[NSDictionary class]] ? result[@"Items"] : nil;
		if (![items isKindOfClass:[NSArray class]]) items = @[];
		NSUInteger total = [result isKindOfClass:[NSDictionary class]] ? [result[@"TotalRecordCount"] unsignedIntegerValue] : 0;
		completion(items, MAX(total, items.count), error);
	}];
}

- (NSURL *)streamURLForItemId:(NSString *)itemId startTicks:(long long)startTicks {
	// container lists what iOS 9 plays natively; anything else is transcoded to MP3 over plain HTTP.
	// The token goes in the query because AVPlayer can't send request headers.
	NSMutableDictionary *parameters = [@{
		@"userId": self.userId ?: @"",
		@"deviceId": [self deviceId],
		@"api_key": self.accessToken ?: @"",
		@"container": @"mp3,aac,m4a|aac,m4a|alac",
		@"transcodingContainer": @"mp3",
		@"audioCodec": @"mp3",
		@"transcodingProtocol": @"http",
		@"maxStreamingBitrate": @"320000",
	} mutableCopy];
	if (startTicks > 0) parameters[@"startTimeTicks"] = @(startTicks);
	return [self URLForPath:[NSString stringWithFormat:@"/Audio/%@/universal", PFEscape(itemId)] parameters:parameters];
}

- (NSURL *)imageURLForItem:(NSDictionary *)item maxWidth:(NSUInteger)maxWidth {
	NSString *itemId = nil, *tag = nil;
	NSDictionary *tags = item[@"ImageTags"];
	if ([tags isKindOfClass:[NSDictionary class]] && tags[@"Primary"]) {
		itemId = item[@"Id"];
		tag = tags[@"Primary"];
	} else if (item[@"AlbumPrimaryImageTag"] && item[@"AlbumId"]) {
		itemId = item[@"AlbumId"];
		tag = item[@"AlbumPrimaryImageTag"];
	}
	if (!itemId) return nil;
	NSUInteger pixels = (NSUInteger)(maxWidth * [UIScreen mainScreen].scale);
	return [self URLForPath:[NSString stringWithFormat:@"/Items/%@/Images/Primary", PFEscape(itemId)]
		parameters:@{@"maxWidth": @(pixels), @"quality": @80, @"tag": tag ?: @""}];
}

#pragma mark - Playback reporting

- (void)reportPlaybackStart:(NSDictionary *)info { [self postJSON:info toPath:@"/Sessions/Playing" completion:nil]; }
- (void)reportPlaybackProgress:(NSDictionary *)info { [self postJSON:info toPath:@"/Sessions/Playing/Progress" completion:nil]; }
- (void)reportPlaybackStopped:(NSDictionary *)info { [self postJSON:info toPath:@"/Sessions/Playing/Stopped" completion:nil]; }

#pragma mark - Helpers

+ (NSString *)artistNameForItem:(NSDictionary *)item {
	NSString *artist = item[@"AlbumArtist"];
	if (![artist isKindOfClass:[NSString class]] || !artist.length) {
		NSArray *artists = item[@"Artists"];
		artist = [artists isKindOfClass:[NSArray class]] ? artists.firstObject : nil;
	}
	return artist.length ? artist : @"Unknown Artist";
}

+ (NSTimeInterval)durationForItem:(NSDictionary *)item {
	return [item[@"RunTimeTicks"] doubleValue] / PFTicksPerSecond;
}

+ (BOOL)isDirectPlayable:(NSDictionary *)item {
	NSString *container = item[@"Container"];
	NSArray *sources = item[@"MediaSources"];
	if (![container isKindOfClass:[NSString class]] && [sources isKindOfClass:[NSArray class]] && sources.count) {
		container = [sources.firstObject objectForKey:@"Container"];
	}
	container = [container isKindOfClass:[NSString class]] ? container.lowercaseString : nil;
	return [@[@"mp3", @"m4a", @"aac"] containsObject:container ?: @""];
}

@end
