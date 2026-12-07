#import "PFRootViewController.h"
#import "PFJellyfinClient.h"
#import <AVFoundation/AVFoundation.h>
#import <MediaPlayer/MediaPlayer.h>

static NSString *const PFDefaultServer = @"https://jellyfin.jeremedia.net";
static NSString *const PFServerKey = @"PodfinServerURL";
static NSString *const PFUsernameKey = @"PodfinUsername";
static void *PFItemStatusContext = &PFItemStatusContext;

@interface PFRootViewController ()
@property (nonatomic, strong) PFJellyfinClient *client;
@property (nonatomic, copy) NSArray *songs;
@property (nonatomic, assign) NSInteger currentIndex;
@property (nonatomic, strong) AVPlayer *player;
@property (nonatomic, strong) AVPlayerItem *observedItem;
@end

@implementation PFRootViewController

- (void)viewDidLoad {
	[super viewDidLoad];
	self.title = @"Podfin";
	self.songs = @[];
	self.currentIndex = -1;
	self.player = [[AVPlayer alloc] init];
	self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"Sign In" style:UIBarButtonItemStylePlain target:self action:@selector(showSignIn)];
	self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemPlay target:self action:@selector(togglePlayPause)];
	self.refreshControl = [[UIRefreshControl alloc] init];
	[self.refreshControl addTarget:self action:@selector(loadSongs) forControlEvents:UIControlEventValueChanged];

	[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(itemDidFinish:) name:AVPlayerItemDidPlayToEndTimeNotification object:nil];
	[self setUpRemoteCommands];
}

- (void)viewDidAppear:(BOOL)animated {
	[super viewDidAppear:animated];
	if (!self.client.isSignedIn) [self showSignIn];
}

- (void)dealloc {
	[[NSNotificationCenter defaultCenter] removeObserver:self];
	[self observeItem:nil];
}

#pragma mark - Sign in

- (void)showSignIn {
	NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
	UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Sign in to Jellyfin" message:nil preferredStyle:UIAlertControllerStyleAlert];
	[alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
		field.placeholder = @"Server URL";
		field.text = [defaults stringForKey:PFServerKey] ?: PFDefaultServer;
		field.keyboardType = UIKeyboardTypeURL;
		field.autocapitalizationType = UITextAutocapitalizationTypeNone;
		field.autocorrectionType = UITextAutocorrectionTypeNo;
	}];
	[alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
		field.placeholder = @"Username";
		field.text = [defaults stringForKey:PFUsernameKey];
		field.autocapitalizationType = UITextAutocapitalizationTypeNone;
		field.autocorrectionType = UITextAutocorrectionTypeNo;
	}];
	[alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
		field.placeholder = @"Password";
		field.secureTextEntry = YES;
	}];
	[alert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
	__weak UIAlertController *weakAlert = alert;
	[alert addAction:[UIAlertAction actionWithTitle:@"Sign In" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
		NSArray *fields = weakAlert.textFields;
		[self signInToServer:[fields[0] text] username:[fields[1] text] password:[fields[2] text]];
	}]];
	[self presentViewController:alert animated:YES completion:nil];
}

- (void)signInToServer:(NSString *)server username:(NSString *)username password:(NSString *)password {
	NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
	[defaults setObject:server forKey:PFServerKey];
	[defaults setObject:username forKey:PFUsernameKey];
	self.client = [[PFJellyfinClient alloc] initWithServerURL:server];
	self.title = @"Signing in…";
	[self.client signInWithUsername:username password:password completion:^(id result, NSError *error) {
		if (error) {
			self.title = @"Podfin";
			[self showError:error title:@"Sign-in failed"];
			return;
		}
		[self loadSongs];
	}];
}

#pragma mark - Songs

- (void)loadSongs {
	if (!self.client.isSignedIn) {
		[self.refreshControl endRefreshing];
		return;
	}
	self.title = @"Loading…";
	[self.client fetchRandomSongsWithLimit:50 completion:^(NSArray *items, NSError *error) {
		[self.refreshControl endRefreshing];
		self.title = @"Random songs";
		if (error) {
			[self showError:error title:@"Couldn't load songs"];
			return;
		}
		self.songs = items;
		self.currentIndex = -1;
		[self.tableView reloadData];
	}];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
	return self.songs.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
	static NSString *const identifier = @"Song";
	UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:identifier];
	if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:identifier];
	NSDictionary *song = self.songs[indexPath.row];
	cell.textLabel.text = song[@"Name"];
	cell.detailTextLabel.text = [self subtitleForSong:song];
	cell.accessoryType = indexPath.row == self.currentIndex ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
	return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
	[tableView deselectRowAtIndexPath:indexPath animated:YES];
	[self playSongAtIndex:indexPath.row];
}

- (NSString *)subtitleForSong:(NSDictionary *)song {
	NSString *artist = song[@"AlbumArtist"] ?: [song[@"Artists"] firstObject] ?: @"Unknown artist";
	NSString *album = song[@"Album"];
	return album.length ? [NSString stringWithFormat:@"%@ — %@", artist, album] : artist;
}

#pragma mark - Playback

- (void)playSongAtIndex:(NSInteger)index {
	if (index < 0 || index >= (NSInteger)self.songs.count) return;
	self.currentIndex = index;
	NSDictionary *song = self.songs[index];
	NSURL *url = [self.client streamURLForItemId:song[@"Id"]];
	AVPlayerItem *item = [AVPlayerItem playerItemWithURL:url];
	[self observeItem:item];
	[self.player replaceCurrentItemWithPlayerItem:item];
	[self.player play];
	[self updatePlayButton];
	[self updateNowPlayingInfo];
	[self loadArtworkForSong:song];
	[self.tableView reloadData];
}

- (void)observeItem:(AVPlayerItem *)item {
	if (self.observedItem) [self.observedItem removeObserver:self forKeyPath:@"status" context:PFItemStatusContext];
	self.observedItem = item;
	if (item) [item addObserver:self forKeyPath:@"status" options:NSKeyValueObservingOptionNew context:PFItemStatusContext];
}

- (void)observeValueForKeyPath:(NSString *)keyPath ofObject:(id)object change:(NSDictionary *)change context:(void *)context {
	if (context != PFItemStatusContext) {
		[super observeValueForKeyPath:keyPath ofObject:object change:change context:context];
		return;
	}
	dispatch_async(dispatch_get_main_queue(), ^{
		AVPlayerItem *item = object;
		if (item.status == AVPlayerItemStatusFailed) {
			// A TLS trust failure shows up here as an NSURLErrorDomain error (e.g. -1202).
			[self showError:item.error title:@"Playback failed"];
		} else if (item.status == AVPlayerItemStatusReadyToPlay) {
			[self updateNowPlayingInfo];
		}
	});
}

- (void)itemDidFinish:(NSNotification *)note {
	if (note.object != self.player.currentItem) return;
	[self playSongAtIndex:self.currentIndex + 1];
}

- (void)togglePlayPause {
	if (self.currentIndex < 0) {
		[self playSongAtIndex:0];
		return;
	}
	if (self.player.rate > 0) [self.player pause];
	else [self.player play];
	[self updatePlayButton];
	[self updateNowPlayingInfo];
}

- (void)updatePlayButton {
	UIBarButtonSystemItem system = self.player.rate > 0 ? UIBarButtonSystemItemPause : UIBarButtonSystemItemPlay;
	self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:system target:self action:@selector(togglePlayPause)];
}

#pragma mark - Lock screen

- (void)setUpRemoteCommands {
	MPRemoteCommandCenter *center = [MPRemoteCommandCenter sharedCommandCenter];
	__weak typeof(self) weakSelf = self;
	[center.playCommand addTargetWithHandler:^MPRemoteCommandHandlerStatus(MPRemoteCommandEvent *event) {
		[weakSelf.player play];
		[weakSelf updatePlayButton];
		[weakSelf updateNowPlayingInfo];
		return MPRemoteCommandHandlerStatusSuccess;
	}];
	[center.pauseCommand addTargetWithHandler:^MPRemoteCommandHandlerStatus(MPRemoteCommandEvent *event) {
		[weakSelf.player pause];
		[weakSelf updatePlayButton];
		[weakSelf updateNowPlayingInfo];
		return MPRemoteCommandHandlerStatusSuccess;
	}];
	[center.togglePlayPauseCommand addTargetWithHandler:^MPRemoteCommandHandlerStatus(MPRemoteCommandEvent *event) {
		[weakSelf togglePlayPause];
		return MPRemoteCommandHandlerStatusSuccess;
	}];
	[center.nextTrackCommand addTargetWithHandler:^MPRemoteCommandHandlerStatus(MPRemoteCommandEvent *event) {
		[weakSelf playSongAtIndex:weakSelf.currentIndex + 1];
		return MPRemoteCommandHandlerStatusSuccess;
	}];
	[center.previousTrackCommand addTargetWithHandler:^MPRemoteCommandHandlerStatus(MPRemoteCommandEvent *event) {
		[weakSelf playSongAtIndex:MAX(weakSelf.currentIndex - 1, 0)];
		return MPRemoteCommandHandlerStatusSuccess;
	}];
}

- (void)updateNowPlayingInfo {
	if (self.currentIndex < 0) return;
	NSDictionary *song = self.songs[self.currentIndex];
	NSMutableDictionary *info = [[MPNowPlayingInfoCenter defaultCenter].nowPlayingInfo mutableCopy] ?: [NSMutableDictionary dictionary];
	if (![info[MPMediaItemPropertyTitle] isEqual:song[@"Name"]]) [info removeObjectForKey:MPMediaItemPropertyArtwork];
	info[MPMediaItemPropertyTitle] = song[@"Name"] ?: @"";
	info[MPMediaItemPropertyArtist] = song[@"AlbumArtist"] ?: @"";
	info[MPMediaItemPropertyAlbumTitle] = song[@"Album"] ?: @"";
	// RunTimeTicks are 100 ns units.
	info[MPMediaItemPropertyPlaybackDuration] = @([song[@"RunTimeTicks"] doubleValue] / 10000000.0);
	info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = @(CMTimeGetSeconds(self.player.currentTime));
	info[MPNowPlayingInfoPropertyPlaybackRate] = @(self.player.rate);
	[MPNowPlayingInfoCenter defaultCenter].nowPlayingInfo = info;
}

- (void)loadArtworkForSong:(NSDictionary *)song {
	NSString *imageId = song[@"AlbumId"] ?: song[@"Id"];
	NSURL *url = [self.client imageURLForItemId:imageId maxWidth:300];
	[[[NSURLSession sharedSession] dataTaskWithURL:url completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
		UIImage *image = data ? [UIImage imageWithData:data] : nil;
		if (!image) return;
		dispatch_async(dispatch_get_main_queue(), ^{
			if (self.currentIndex < 0 || self.songs[self.currentIndex] != song) return;
			NSMutableDictionary *info = [[MPNowPlayingInfoCenter defaultCenter].nowPlayingInfo mutableCopy];
			info[MPMediaItemPropertyArtwork] = [[MPMediaItemArtwork alloc] initWithImage:image];
			[MPNowPlayingInfoCenter defaultCenter].nowPlayingInfo = info;
		});
	}] resume];
}

#pragma mark - Errors

- (void)showError:(NSError *)error title:(NSString *)title {
	NSString *message = [NSString stringWithFormat:@"%@\n(%@ %ld)", error.localizedDescription ?: @"Unknown error", error.domain, (long)error.code];
	UIAlertController *alert = [UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
	[alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
	[self presentViewController:alert animated:YES completion:nil];
}

@end
