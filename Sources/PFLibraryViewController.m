#import "PFLibraryViewController.h"
#import "PFArtworkCell.h"
#import "PFTrackListViewController.h"
#import "PFJellyfinClient.h"
#import "PFPlayer.h"
#import "PFTheme.h"

static const NSUInteger PFPageSize = 100;

@interface PFLibraryViewController ()
@property (nonatomic) PFLibraryKind kind;
@property (nonatomic, copy) NSDictionary *artist;
@property (nonatomic, strong) NSMutableArray *items;
@property (nonatomic) NSUInteger total;
@property (nonatomic) BOOL loading;
@property (nonatomic) BOOL loadedOnce;
@property (nonatomic) NSUInteger generation;   // ignores responses from before a refresh
@end

@implementation PFLibraryViewController

- (instancetype)initWithKind:(PFLibraryKind)kind {
	if ((self = [super initWithStyle:UITableViewStylePlain])) {
		_kind = kind;
		_items = [NSMutableArray array];
		self.title = @[@"Playlists", @"Artists", @"Albums", @"Songs"][kind];
	}
	return self;
}

- (instancetype)initWithAlbumsForArtist:(NSDictionary *)artist {
	if ((self = [self initWithKind:PFLibraryKindAlbums])) {
		_artist = [artist copy];
		self.title = artist[@"Name"];
	}
	return self;
}

- (void)viewDidLoad {
	[super viewDidLoad];
	self.tableView.rowHeight = [self rowHeight];
	self.refreshControl = [[UIRefreshControl alloc] init];
	[self.refreshControl addTarget:self action:@selector(refresh) forControlEvents:UIControlEventValueChanged];
	[self loadMore];
}

- (CGFloat)rowHeight {
	switch (self.kind) {
		case PFLibraryKindSongs: return 56;
		case PFLibraryKindArtists: return 64;
		default: return 72;
	}
}

- (CGFloat)artworkSize {
	return self.rowHeight - 12;
}

#pragma mark - Loading

- (NSString *)path {
	return self.kind == PFLibraryKindArtists ? @"/Artists/AlbumArtists" : @"/Items";
}

- (NSDictionary *)parameters {
	NSMutableDictionary *p = [@{@"Recursive": @"true", @"SortBy": @"SortName", @"SortOrder": @"Ascending", @"ImageTypeLimit": @"1"} mutableCopy];
	switch (self.kind) {
		case PFLibraryKindPlaylists:
			p[@"IncludeItemTypes"] = @"Playlist";
			p[@"MediaTypes"] = @"Audio";
			break;
		case PFLibraryKindArtists:
			break;
		case PFLibraryKindAlbums:
			p[@"IncludeItemTypes"] = @"MusicAlbum";
			if (self.artist) {
				p[@"AlbumArtistIds"] = self.artist[@"Id"];
				p[@"SortBy"] = @"ProductionYear,SortName";
				p[@"SortOrder"] = @"Descending,Ascending";
			}
			break;
		case PFLibraryKindSongs:
			p[@"IncludeItemTypes"] = @"Audio";
			p[@"Fields"] = @"MediaSources";
			break;
	}
	return p;
}

- (void)refresh {
	self.generation++;
	self.loading = NO;
	[self.items removeAllObjects];
	self.total = 0;
	self.loadedOnce = NO;
	[self.tableView reloadData];
	[self loadMore];
}

- (BOOL)hasMore {
	return !self.loadedOnce || self.items.count < self.total;
}

- (void)loadMore {
	if (self.loading || ![self hasMore]) return;
	self.loading = YES;
	NSUInteger generation = self.generation;
	NSMutableDictionary *p = [[self parameters] mutableCopy];
	p[@"StartIndex"] = @(self.items.count);
	p[@"Limit"] = @(PFPageSize);
	[[PFJellyfinClient sharedClient] fetchItemsAtPath:[self path] parameters:p completion:^(NSArray *items, NSUInteger total, NSError *error) {
		if (generation != self.generation) return;
		self.loading = NO;
		[self.refreshControl endRefreshing];
		if (error) {
			[self showError:error title:[NSString stringWithFormat:@"Couldn't load %@", self.title.lowercaseString]];
			return;
		}
		self.loadedOnce = YES;
		self.total = total;
		[self.items addObjectsFromArray:items];
		if (items.count < PFPageSize) self.total = self.items.count;
		[self.tableView reloadData];
		[self updateEmptyState];
	}];
}

- (void)updateEmptyState {
	if (self.items.count) {
		self.tableView.backgroundView = nil;
		return;
	}
	UILabel *label = [[UILabel alloc] init];
	label.text = [NSString stringWithFormat:@"No %@", self.kind == PFLibraryKindAlbums ? @"Albums" : self.title];
	label.textColor = PFSecondaryTextColor;
	label.textAlignment = NSTextAlignmentCenter;
	label.font = [UIFont systemFontOfSize:20];
	self.tableView.backgroundView = label;
}

#pragma mark - Table

- (BOOL)showsShuffleRow {
	return self.kind == PFLibraryKindSongs && self.items.count > 0;
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
	return 2;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
	if (section == 0) return [self showsShuffleRow] ? 1 : 0;
	return self.items.count;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
	return indexPath.section == 0 ? 50 : self.rowHeight;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
	if (indexPath.section == 0) {
		UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"Shuffle"] ?: [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"Shuffle"];
		[PFTheme styleCell:cell grouped:NO];
		cell.textLabel.text = @"Shuffle All";
		cell.textLabel.textColor = PFTintColor;
		return cell;
	}
	PFArtworkCell *cell = [tableView dequeueReusableCellWithIdentifier:@"Item"];
	if (!cell) cell = [[PFArtworkCell alloc] initWithReuseIdentifier:@"Item" artworkSize:[self artworkSize]];
	NSDictionary *item = self.items[indexPath.row];
	cell.textLabel.text = item[@"Name"];
	cell.roundArtwork = self.kind == PFLibraryKindArtists;
	cell.accessoryType = self.kind == PFLibraryKindSongs ? UITableViewCellAccessoryNone : UITableViewCellAccessoryDisclosureIndicator;
	switch (self.kind) {
		case PFLibraryKindSongs: {
			NSString *album = item[@"Album"];
			NSString *artist = [PFJellyfinClient artistNameForItem:item];
			cell.detailTextLabel.text = album.length ? [NSString stringWithFormat:@"%@ — %@", artist, album] : artist;
			break;
		}
		case PFLibraryKindAlbums:
			cell.detailTextLabel.text = self.artist ? [item[@"ProductionYear"] description] : [PFJellyfinClient artistNameForItem:item];
			break;
		case PFLibraryKindPlaylists: {
			NSInteger count = [item[@"ChildCount"] integerValue];
			cell.detailTextLabel.text = count ? [NSString stringWithFormat:@"%ld song%@", (long)count, count == 1 ? @"" : @"s"] : nil;
			break;
		}
		case PFLibraryKindArtists:
			cell.detailTextLabel.text = nil;
			break;
	}
	[cell loadArtworkForItem:item];
	if (indexPath.row >= (NSInteger)self.items.count - 20) [self loadMore];
	return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
	[tableView deselectRowAtIndexPath:indexPath animated:YES];
	if (indexPath.section == 0) {
		[self shuffleAllSongs];
		return;
	}
	NSDictionary *item = self.items[indexPath.row];
	UIViewController *next = nil;
	switch (self.kind) {
		case PFLibraryKindSongs:
			[[PFPlayer sharedPlayer] playItems:self.items startingAtIndex:indexPath.row];
			return;
		case PFLibraryKindArtists:
			next = [[PFLibraryViewController alloc] initWithAlbumsForArtist:item];
			break;
		case PFLibraryKindAlbums:
			next = [[PFTrackListViewController alloc] initWithAlbum:item];
			break;
		case PFLibraryKindPlaylists:
			next = [[PFTrackListViewController alloc] initWithPlaylist:item];
			break;
	}
	[self.navigationController pushViewController:next animated:YES];
}

- (void)shuffleAllSongs {
	NSDictionary *p = @{@"Recursive": @"true", @"IncludeItemTypes": @"Audio", @"SortBy": @"Random", @"Limit": @"200", @"Fields": @"MediaSources"};
	[[PFJellyfinClient sharedClient] fetchItemsAtPath:@"/Items" parameters:p completion:^(NSArray *items, NSUInteger total, NSError *error) {
		if (error) {
			[self showError:error title:@"Couldn't shuffle"];
			return;
		}
		[[PFPlayer sharedPlayer] playItemsShuffled:items];
		[self showNowPlaying];
	}];
}

@end
