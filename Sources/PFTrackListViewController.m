#import "PFTrackListViewController.h"
#import "PFArtworkCell.h"
#import "PFIcons.h"
#import "PFImageLoader.h"
#import "PFJellyfinClient.h"
#import "PFPlayer.h"
#import "PFTheme.h"

@interface PFTrackListViewController ()
@property (nonatomic, copy) NSDictionary *container;
@property (nonatomic) BOOL isAlbum;
@property (nonatomic, copy) NSArray *tracks;
@property (nonatomic, strong) UIImageView *headerArtwork;
@property (nonatomic, strong) UILabel *headerDetail;
@end

static NSString *PFFormatDuration(NSTimeInterval seconds) {
	long total = (long)round(seconds);
	if (total >= 3600) return [NSString stringWithFormat:@"%ld:%02ld:%02ld", total / 3600, (total / 60) % 60, total % 60];
	return [NSString stringWithFormat:@"%ld:%02ld", total / 60, total % 60];
}

@implementation PFTrackListViewController

- (instancetype)initWithAlbum:(NSDictionary *)album {
	if ((self = [super initWithStyle:UITableViewStylePlain])) {
		_container = [album copy];
		_isAlbum = YES;
		_tracks = @[];
		self.title = album[@"Name"];
	}
	return self;
}

- (instancetype)initWithPlaylist:(NSDictionary *)playlist {
	if ((self = [super initWithStyle:UITableViewStylePlain])) {
		_container = [playlist copy];
		_tracks = @[];
		self.title = playlist[@"Name"];
	}
	return self;
}

- (void)viewDidLoad {
	[super viewDidLoad];
	self.tableView.rowHeight = self.isAlbum ? 44 : 56;
	self.tableView.tableHeaderView = [self makeHeader];
	[self load];
}

- (void)playerChanged {
	[super playerChanged];
	[self.tableView reloadData];  // moves the now-playing highlight
}

- (void)load {
	PFJellyfinClient *client = [PFJellyfinClient sharedClient];
	NSString *path;
	NSMutableDictionary *p = [@{@"Fields": @"MediaSources", @"ImageTypeLimit": @"1"} mutableCopy];
	if (self.isAlbum) {
		path = @"/Items";
		p[@"ParentId"] = self.container[@"Id"];
		p[@"IncludeItemTypes"] = @"Audio";
		p[@"SortBy"] = @"ParentIndexNumber,IndexNumber,SortName";
	} else {
		path = [NSString stringWithFormat:@"/Playlists/%@/Items", self.container[@"Id"]];
	}
	[client fetchItemsAtPath:path parameters:p completion:^(NSArray *items, NSUInteger total, NSError *error) {
		if (error) {
			[self showError:error title:@"Couldn't load songs"];
			return;
		}
		self.tracks = items;
		[self updateHeaderDetail];
		[self.tableView reloadData];
	}];
}

#pragma mark - Header

- (UIView *)makeHeader {
	CGFloat width = self.view.bounds.size.width;
	CGFloat art = 112;
	UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, width, art + 30)];

	self.headerArtwork = [[UIImageView alloc] initWithFrame:CGRectMake(15, 15, art, art)];
	self.headerArtwork.contentMode = UIViewContentModeScaleAspectFill;
	self.headerArtwork.clipsToBounds = YES;
	self.headerArtwork.layer.cornerRadius = 3;
	self.headerArtwork.image = [PFIcons placeholderArtworkOfSize:art];
	[header addSubview:self.headerArtwork];
	NSURL *url = [[PFJellyfinClient sharedClient] imageURLForItem:self.container maxWidth:(NSUInteger)art];
	[[PFImageLoader sharedLoader] loadImageAtURL:url completion:^(UIImage *image) {
		if (image) self.headerArtwork.image = image;
	}];

	CGFloat x = 15 + art + 14, textWidth = width - x - 15;
	UILabel *title = [[UILabel alloc] initWithFrame:CGRectMake(x, 15, textWidth, 44)];
	title.text = self.container[@"Name"];
	title.font = [UIFont systemFontOfSize:17 weight:UIFontWeightSemibold];
	title.numberOfLines = 2;
	title.textColor = [PFTheme primaryTextColor];
	[title sizeToFit];
	title.frame = CGRectMake(x, 15, textWidth, MIN(title.frame.size.height, 44));
	[header addSubview:title];

	UILabel *subtitle = [[UILabel alloc] initWithFrame:CGRectMake(x, CGRectGetMaxY(title.frame) + 2, textWidth, 20)];
	subtitle.text = self.isAlbum ? [PFJellyfinClient artistNameForItem:self.container] : @"Playlist";
	subtitle.textColor = PFTintColor;
	subtitle.font = [UIFont systemFontOfSize:15];
	[header addSubview:subtitle];

	self.headerDetail = [[UILabel alloc] initWithFrame:CGRectMake(x, CGRectGetMaxY(subtitle.frame) + 2, textWidth, 16)];
	self.headerDetail.textColor = PFSecondaryTextColor;
	self.headerDetail.font = [UIFont systemFontOfSize:12];
	[header addSubview:self.headerDetail];
	[self updateHeaderDetail];

	UIButton *shuffle = [UIButton buttonWithType:UIButtonTypeSystem];
	[shuffle setTitle:@"Shuffle" forState:UIControlStateNormal];
	shuffle.titleLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightMedium];
	shuffle.layer.borderColor = PFTintColor.CGColor;
	shuffle.layer.borderWidth = 1;
	shuffle.layer.cornerRadius = 4;
	shuffle.frame = CGRectMake(x, 15 + art - 28, 96, 28);
	[shuffle addTarget:self action:@selector(shuffleTapped) forControlEvents:UIControlEventTouchUpInside];
	[header addSubview:shuffle];

	UIView *line = [[UIView alloc] initWithFrame:CGRectMake(15, header.bounds.size.height - 0.5, width - 15, 0.5)];
	line.backgroundColor = [PFTheme separatorColor];
	line.autoresizingMask = UIViewAutoresizingFlexibleWidth;
	[header addSubview:line];
	return header;
}

- (void)updateHeaderDetail {
	if (!self.tracks.count) {
		self.headerDetail.text = [self.container[@"ProductionYear"] description];
		return;
	}
	NSTimeInterval total = 0;
	for (NSDictionary *track in self.tracks) total += [PFJellyfinClient durationForItem:track];
	NSString *songs = [NSString stringWithFormat:@"%lu song%@, %ld min", (unsigned long)self.tracks.count, self.tracks.count == 1 ? @"" : @"s", (long)round(total / 60)];
	id year = self.container[@"ProductionYear"];
	self.headerDetail.text = (self.isAlbum && year) ? [NSString stringWithFormat:@"%@ · %@", year, songs] : songs;
}

- (void)shuffleTapped {
	if (!self.tracks.count) return;
	[[PFPlayer sharedPlayer] playItemsShuffled:self.tracks];
}

#pragma mark - Table

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
	return self.tracks.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
	NSDictionary *track = self.tracks[indexPath.row];
	BOOL playing = [[PFPlayer sharedPlayer].currentItem[@"Id"] isEqual:track[@"Id"]];
	if (self.isAlbum) {
		UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"Track"];
		if (!cell) {
			cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:@"Track"];
			UILabel *number = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, 30, 44)];
			number.tag = 1;
			number.textAlignment = NSTextAlignmentCenter;
			number.font = [UIFont systemFontOfSize:15];
			number.textColor = PFSecondaryTextColor;
			[cell.contentView addSubview:number];
			cell.indentationLevel = 1;
			cell.indentationWidth = 30;
			[PFTheme styleCell:cell grouped:NO];
			cell.detailTextLabel.font = [UIFont systemFontOfSize:14];
			cell.detailTextLabel.textColor = PFSecondaryTextColor;
		}
		UILabel *number = [cell.contentView viewWithTag:1];
		id index = track[@"IndexNumber"];
		number.text = playing ? @"▶︎" : (index ? [index description] : @"");
		number.textColor = playing ? PFTintColor : PFSecondaryTextColor;
		cell.textLabel.text = track[@"Name"];
		cell.textLabel.textColor = playing ? PFTintColor : [PFTheme primaryTextColor];
		cell.detailTextLabel.text = PFFormatDuration([PFJellyfinClient durationForItem:track]);
		return cell;
	}
	PFArtworkCell *cell = [tableView dequeueReusableCellWithIdentifier:@"PlaylistTrack"];
	if (!cell) cell = [[PFArtworkCell alloc] initWithReuseIdentifier:@"PlaylistTrack" artworkSize:44];
	cell.textLabel.text = track[@"Name"];
	cell.textLabel.textColor = playing ? PFTintColor : [PFTheme primaryTextColor];
	cell.detailTextLabel.text = [PFJellyfinClient artistNameForItem:track];
	[cell loadArtworkForItem:track];
	return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
	[tableView deselectRowAtIndexPath:indexPath animated:YES];
	[[PFPlayer sharedPlayer] playItems:self.tracks startingAtIndex:indexPath.row];
}

@end
