#import "PFKeychain.h"
#import <Security/Security.h>

static NSString *const PFKeychainService = @"net.jeremedia.podfin";

@implementation PFKeychain

+ (NSMutableDictionary *)queryForAccount:(NSString *)account {
	return [@{
		(__bridge id)kSecClass: (__bridge id)kSecClassGenericPassword,
		(__bridge id)kSecAttrService: PFKeychainService,
		(__bridge id)kSecAttrAccount: account,
	} mutableCopy];
}

// If the Keychain refuses (a fakesigned build without entitlements gets -34018),
// fall back to user defaults so sign-in still survives a relaunch.
+ (NSString *)fallbackKeyForAccount:(NSString *)account {
	return [@"PFKeychainFallback." stringByAppendingString:account];
}

+ (NSDictionary *)dictionaryForAccount:(NSString *)account {
	NSDictionary *fallback = [[NSUserDefaults standardUserDefaults] dictionaryForKey:[self fallbackKeyForAccount:account]];
	if (fallback) return fallback;
	NSMutableDictionary *query = [self queryForAccount:account];
	query[(__bridge id)kSecReturnData] = @YES;
	query[(__bridge id)kSecMatchLimit] = (__bridge id)kSecMatchLimitOne;
	CFTypeRef result = NULL;
	if (SecItemCopyMatching((__bridge CFDictionaryRef)query, &result) != errSecSuccess || !result) return nil;
	NSData *data = (__bridge_transfer NSData *)result;
	id plist = [NSPropertyListSerialization propertyListWithData:data options:NSPropertyListImmutable format:NULL error:NULL];
	return [plist isKindOfClass:[NSDictionary class]] ? plist : nil;
}

+ (BOOL)setDictionary:(NSDictionary *)dictionary forAccount:(NSString *)account {
	NSData *data = [NSPropertyListSerialization dataWithPropertyList:dictionary format:NSPropertyListBinaryFormat_v1_0 options:0 error:NULL];
	if (!data) return NO;
	[self removeAccount:account];
	NSMutableDictionary *item = [self queryForAccount:account];
	item[(__bridge id)kSecValueData] = data;
	item[(__bridge id)kSecAttrAccessible] = (__bridge id)kSecAttrAccessibleAfterFirstUnlock;
	OSStatus status = SecItemAdd((__bridge CFDictionaryRef)item, NULL);
	if (status != errSecSuccess) {
		NSLog(@"[Podfin] Keychain save failed (%d); using user defaults", (int)status);
		[[NSUserDefaults standardUserDefaults] setObject:dictionary forKey:[self fallbackKeyForAccount:account]];
		return NO;
	}
	return YES;
}

+ (void)removeAccount:(NSString *)account {
	[[NSUserDefaults standardUserDefaults] removeObjectForKey:[self fallbackKeyForAccount:account]];
	SecItemDelete((__bridge CFDictionaryRef)[self queryForAccount:account]);
}

@end
