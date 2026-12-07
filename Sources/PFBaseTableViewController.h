#import <UIKit/UIKit.h>

// Shared base for the library screens: shows the mini player bar in the
// navigation toolbar whenever something is queued, and presents Now Playing.
@interface PFBaseTableViewController : UITableViewController
- (void)showNowPlaying;
// Called on every player state change. Subclasses calling super can refresh their rows.
- (void)playerChanged;
- (void)showError:(NSError *)error title:(NSString *)title;
@end
