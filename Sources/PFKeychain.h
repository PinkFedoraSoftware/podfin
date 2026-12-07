#import <Foundation/Foundation.h>

// Stores one property-list dictionary per account in the Keychain.
@interface PFKeychain : NSObject
+ (NSDictionary *)dictionaryForAccount:(NSString *)account;
+ (BOOL)setDictionary:(NSDictionary *)dictionary forAccount:(NSString *)account;
+ (void)removeAccount:(NSString *)account;
@end
