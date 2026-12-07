#import "PFBaseTableViewController.h"

typedef NS_ENUM(NSInteger, PFLibraryKind) {
	PFLibraryKindPlaylists,
	PFLibraryKindArtists,
	PFLibraryKindAlbums,       // all albums, or one artist's albums when `artist` is set
	PFLibraryKindSongs,
};

// A paged list of library items of one kind.
@interface PFLibraryViewController : PFBaseTableViewController
- (instancetype)initWithKind:(PFLibraryKind)kind;
- (instancetype)initWithAlbumsForArtist:(NSDictionary *)artist;
@end
