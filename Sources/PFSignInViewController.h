#import <UIKit/UIKit.h>

// Server, username and password form. Starts blank; calls onSignedIn after success.
@interface PFSignInViewController : UITableViewController
@property (nonatomic, copy) void (^onSignedIn)(void);
@end
