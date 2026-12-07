#import "PFBaseTableViewController.h"

// Songs in an album (numbered, with an album header) or a playlist (with artwork).
@interface PFTrackListViewController : PFBaseTableViewController
- (instancetype)initWithAlbum:(NSDictionary *)album;
- (instancetype)initWithPlaylist:(NSDictionary *)playlist;
@end
