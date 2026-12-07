#import "PFJellyfinClient.h"
#import <UIKit/UIKit.h>

static NSString *const PFClientName = @"Podfin";
static NSString *const PFClientVersion = @"0.0.1";

@interface PFJellyfinClient ()
@property (nonatomic, copy, readwrite) NSString *serverURL;
@property (nonatomic, copy, readwrite) NSString *accessToken;
@property (nonatomic, copy, readwrite) NSString *userId;
@property (nonatomic, strong) NSURLSession *session;
@end

@implementation PFJellyfinClient

- (instancetype)initWithServerURL:(NSString *)serverURL {
	if ((self = [super init])) {
		while ([serverURL hasSuffix:@"/"]) serverURL = [serverURL substringToIndex:serverURL.length - 1];
		_serverURL = [serverURL copy];
		_session = [NSURLSession sessionWithConfiguration:[NSURLSessionConfiguration defaultSessionConfiguration]];
	}
	return self;
}

- (BOOL)isSignedIn {
	return self.accessToken.length > 0;
}

- (NSString *)deviceId {
	return [UIDevice currentDevice].identifierForVendor.UUIDString ?: @"podfin-unknown-device";
}

- (NSString *)authorizationHeader {
	NSString *device = [UIDevice currentDevice].model ?: @"iPod touch";
	NSMutableString *header = [NSMutableString stringWithFormat:@"MediaBrowser Client=\"%@\", Device=\"%@\", DeviceId=\"%@\", Version=\"%@\"",
		PFClientName, device, [self deviceId], PFClientVersion];
	if (self.accessToken) [header appendFormat:@", Token=\"%@\"", self.accessToken];
	return header;
}

- (NSString *)escape:(NSString *)value {
	return [value stringByAddingPercentEncodingWithAllowedCharacters:[NSCharacterSet URLQueryAllowedCharacterSet]];
}

- (void)sendRequest:(NSMutableURLRequest *)request completion:(PFCompletion)completion {
	[request setValue:[self authorizationHeader] forHTTPHeaderField:@"Authorization"];
	[request setValue:@"application/json" forHTTPHeaderField:@"Accept"];
	NSURLSessionDataTask *task = [self.session dataTaskWithRequest:request completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
		id json = nil;
		if (!error) {
			NSInteger status = [(NSHTTPURLResponse *)response statusCode];
			if (status < 200 || status >= 300) {
				error = [NSError errorWithDomain:@"PodfinHTTP" code:status userInfo:@{NSLocalizedDescriptionKey: [NSString stringWithFormat:@"Server returned HTTP %ld", (long)status]}];
			} else if (data.length) {
				json = [NSJSONSerialization JSONObjectWithData:data options:0 error:&error];
			}
		}
		dispatch_async(dispatch_get_main_queue(), ^{
			completion(json, error);
		});
	}];
	[task resume];
}

- (void)signInWithUsername:(NSString *)username password:(NSString *)password completion:(PFCompletion)completion {
	NSURL *url = [NSURL URLWithString:[self.serverURL stringByAppendingString:@"/Users/AuthenticateByName"]];
	NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url];
	request.HTTPMethod = @"POST";
	[request setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
	request.HTTPBody = [NSJSONSerialization dataWithJSONObject:@{@"Username": username ?: @"", @"Pw": password ?: @""} options:0 error:nil];
	[self sendRequest:request completion:^(id result, NSError *error) {
		if (!error && [result isKindOfClass:[NSDictionary class]]) {
			self.accessToken = result[@"AccessToken"];
			self.userId = result[@"User"][@"Id"];
		}
		if (!error && !self.isSignedIn) {
			error = [NSError errorWithDomain:@"Podfin" code:1 userInfo:@{NSLocalizedDescriptionKey: @"Sign-in response had no access token"}];
		}
		completion(result, error);
	}];
}

- (void)fetchRandomSongsWithLimit:(NSUInteger)limit completion:(PFCompletion)completion {
	NSString *path = [NSString stringWithFormat:@"%@/Items?userId=%@&IncludeItemTypes=Audio&Recursive=true&SortBy=Random&Limit=%lu&Fields=MediaSources",
		self.serverURL, [self escape:self.userId], (unsigned long)limit];
	NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:path]];
	[self sendRequest:request completion:^(id result, NSError *error) {
		NSArray *items = [result isKindOfClass:[NSDictionary class]] ? result[@"Items"] : nil;
		completion(items ?: @[], error);
	}];
}

- (NSURL *)streamURLForItemId:(NSString *)itemId {
	// container lists what iOS 9 AVPlayer plays natively; everything else is transcoded to MP3 over HTTP.
	// The token goes in the query string because AVPlayer can't set request headers.
	NSString *path = [NSString stringWithFormat:@"%@/Audio/%@/universal?userId=%@&deviceId=%@&api_key=%@"
		@"&container=%@&transcodingContainer=mp3&audioCodec=mp3&transcodingProtocol=http&maxStreamingBitrate=320000",
		self.serverURL, [self escape:itemId], [self escape:self.userId], [self escape:[self deviceId]], [self escape:self.accessToken],
		[self escape:@"mp3,aac,m4a|aac,m4a|alac"]];
	return [NSURL URLWithString:path];
}

- (NSURL *)imageURLForItemId:(NSString *)itemId maxWidth:(NSUInteger)maxWidth {
	NSString *path = [NSString stringWithFormat:@"%@/Items/%@/Images/Primary?maxWidth=%lu&quality=80",
		self.serverURL, [self escape:itemId], (unsigned long)maxWidth];
	return [NSURL URLWithString:path];
}

@end
