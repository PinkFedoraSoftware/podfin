#import "PFPlayer.h"
#import "PFJellyfinClient.h"
#import "PFImageLoader.h"
#import <AVFoundation/AVFoundation.h>
#import <MediaPlayer/MediaPlayer.h>
#import <UIKit/UIKit.h>

NSString *const PFPlayerStateDidChangeNotification = @"PFPlayerStateDidChangeNotification";
NSString *const PFPlayerPlaybackFailedNotification = @"PFPlayerPlaybackFailedNotification";

static void *PFItemStatusContext = &PFItemStatusContext;
static void *PFRateContext = &PFRateContext;
static const double PFTicksPerSecond = 10000000.0;

@interface PFPlayer ()
@property (nonatomic, copy, readwrite) NSArray *queue;
@property (nonatomic, copy) NSArray *originalQueue;      // queue order before shuffling
@property (nonatomic, readwrite) NSInteger currentIndex;
@property (nonatomic, readwrite) BOOL shuffle;
@property (nonatomic, strong) AVPlayer *player;
@property (nonatomic, strong) AVPlayerItem *observedItem;
@property (nonatomic, strong) id timeObserver;
// Transcoded streams can't seek, so a seek restarts the stream at an offset.
@property (nonatomic) NSTimeInterval streamOffset;
@property (nonatomic) NSTimeInterval lastProgressReport;
@property (nonatomic, strong) UIImage *currentArtwork;
@property (nonatomic, strong) NSDictionary *loadedItem;   // the item AVPlayer is playing; used for reporting
@end

@implementation PFPlayer

+ (instancetype)sharedPlayer {
	static PFPlayer *player;
	static dispatch_once_t once;
	dispatch_once(&once, ^{ player = [[self alloc] init]; });
	return player;
}

- (instancetype)init {
	if ((self = [super init])) {
		_queue = @[];
		_originalQueue = @[];
		_currentIndex = -1;
		_player = [[AVPlayer alloc] init];
		[_player addObserver:self forKeyPath:@"rate" options:0 context:PFRateContext];
		__weak typeof(self) weakSelf = self;
		_timeObserver = [_player addPeriodicTimeObserverForInterval:CMTimeMakeWithSeconds(1, 10) queue:dispatch_get_main_queue() usingBlock:^(CMTime time) {
			[weakSelf periodicTick];
		}];
		NSNotificationCenter *center = [NSNotificationCenter defaultCenter];
		[center addObserver:self selector:@selector(itemDidFinish:) name:AVPlayerItemDidPlayToEndTimeNotification object:nil];
		[center addObserver:self selector:@selector(audioInterrupted:) name:AVAudioSessionInterruptionNotification object:nil];
		[center addObserver:self selector:@selector(routeChanged:) name:AVAudioSessionRouteChangeNotification object:nil];
		[center addObserver:self selector:@selector(signedOut) name:PFClientDidSignOutNotification object:nil];
		[self setUpRemoteCommands];
	}
	return self;
}

#pragma mark - State

- (NSDictionary *)currentItem {
	return (self.currentIndex >= 0 && self.currentIndex < (NSInteger)self.queue.count) ? self.queue[self.currentIndex] : nil;
}

- (BOOL)isPlaying {
	return self.player.rate > 0;
}

- (NSTimeInterval)currentTime {
	NSTimeInterval t = CMTimeGetSeconds(self.player.currentTime);
	return (isnan(t) ? 0 : t) + self.streamOffset;
}

- (NSTimeInterval)duration {
	NSTimeInterval fromServer = [PFJellyfinClient durationForItem:self.currentItem];
	if (fromServer > 0) return fromServer;
	NSTimeInterval fromStream = CMTimeGetSeconds(self.player.currentItem.duration);
	return isnan(fromStream) ? 0 : fromStream + self.streamOffset;
}

- (void)postStateChange {
	[[NSNotificationCenter defaultCenter] postNotificationName:PFPlayerStateDidChangeNotification object:self];
	[self updateNowPlayingInfo];
}

#pragma mark - Queue

- (void)playItems:(NSArray *)items startingAtIndex:(NSInteger)index {
	if (!items.count) return;
	index = MAX(0, MIN(index, (NSInteger)items.count - 1));
	self.originalQueue = items;
	if (self.shuffle) {
		NSMutableArray *rest = [items mutableCopy];
		id first = rest[index];
		[rest removeObjectAtIndex:index];
		[self shuffleArray:rest];
		[rest insertObject:first atIndex:0];
		self.queue = rest;
		[self loadIndex:0 startAt:0 autoplay:YES];
	} else {
		self.queue = items;
		[self loadIndex:index startAt:0 autoplay:YES];
	}
}

- (void)playItemsShuffled:(NSArray *)items {
	if (!items.count) return;
	self.shuffle = YES;
	[self playItems:items startingAtIndex:arc4random_uniform((uint32_t)items.count)];
}

- (void)shuffleArray:(NSMutableArray *)array {
	for (NSUInteger i = array.count; i > 1; i--) {
		[array exchangeObjectAtIndex:i - 1 withObjectAtIndex:arc4random_uniform((uint32_t)i)];
	}
}

- (void)setShuffle:(BOOL)shuffle {
	if (_shuffle == shuffle) return;
	_shuffle = shuffle;
	NSDictionary *current = self.currentItem;
	if (!current) { [self postStateChange]; return; }
	if (shuffle) {
		NSMutableArray *rest = [self.originalQueue mutableCopy];
		[rest removeObjectIdenticalTo:current];
		[self shuffleArray:rest];
		[rest insertObject:current atIndex:0];
		self.queue = rest;
		_currentIndex = 0;
	} else {
		self.queue = self.originalQueue;
		NSUInteger index = [self.queue indexOfObjectIdenticalTo:current];
		_currentIndex = index == NSNotFound ? 0 : (NSInteger)index;
	}
	[self postStateChange];
}

- (void)setRepeatMode:(PFRepeatMode)repeatMode {
	_repeatMode = repeatMode;
	[self postStateChange];
}

#pragma mark - Loading

- (void)loadIndex:(NSInteger)index startAt:(NSTimeInterval)start autoplay:(BOOL)autoplay {
	if (index < 0 || index >= (NSInteger)self.queue.count) return;
	NSDictionary *item = self.queue[index];
	BOOL changingTrack = item != self.loadedItem;
	if (changingTrack) [self reportStopped];
	self.currentIndex = index;
	self.loadedItem = item;
	PFJellyfinClient *client = [PFJellyfinClient sharedClient];

	BOOL direct = [PFJellyfinClient isDirectPlayable:item];
	self.streamOffset = direct ? 0 : start;
	long long startTicks = direct ? 0 : (long long)(start * PFTicksPerSecond);
	AVPlayerItem *playerItem = [AVPlayerItem playerItemWithURL:[client streamURLForItemId:item[@"Id"] startTicks:startTicks]];
	[self observeItem:playerItem];
	[self.player replaceCurrentItemWithPlayerItem:playerItem];
	if (direct && start > 0) [self.player seekToTime:CMTimeMakeWithSeconds(start, 1000)];
	if (autoplay) {
		[[AVAudioSession sharedInstance] setActive:YES error:NULL];
		[self.player play];
	}

	if (changingTrack) {
		self.currentArtwork = nil;
		[self reportStart];
		[self loadArtworkForItem:item];
	}
	[self postStateChange];
}

- (void)observeItem:(AVPlayerItem *)item {
	if (self.observedItem) [self.observedItem removeObserver:self forKeyPath:@"status" context:PFItemStatusContext];
	self.observedItem = item;
	if (item) [item addObserver:self forKeyPath:@"status" options:0 context:PFItemStatusContext];
}

- (void)observeValueForKeyPath:(NSString *)keyPath ofObject:(id)object change:(NSDictionary *)change context:(void *)context {
	if (context == PFItemStatusContext) {
		dispatch_async(dispatch_get_main_queue(), ^{
			AVPlayerItem *item = object;
			if (item != self.observedItem) return;
			if (item.status == AVPlayerItemStatusFailed) {
				// A TLS trust failure shows up here as NSURLErrorDomain -1202.
				NSError *error = item.error ?: [NSError errorWithDomain:@"Podfin" code:3 userInfo:@{NSLocalizedDescriptionKey: @"This song couldn't be played."}];
				[[NSNotificationCenter defaultCenter] postNotificationName:PFPlayerPlaybackFailedNotification object:self userInfo:@{@"error": error}];
			}
			[self postStateChange];
		});
	} else if (context == PFRateContext) {
		dispatch_async(dispatch_get_main_queue(), ^{ [self postStateChange]; });
	} else {
		[super observeValueForKeyPath:keyPath ofObject:object change:change context:context];
	}
}

- (void)loadArtworkForItem:(NSDictionary *)item {
	NSURL *url = [[PFJellyfinClient sharedClient] imageURLForItem:item maxWidth:320];
	[[PFImageLoader sharedLoader] loadImageAtURL:url completion:^(UIImage *image) {
		if (item != self.currentItem) return;
		self.currentArtwork = image;
		[self postStateChange];
	}];
}

#pragma mark - Transport

- (void)play {
	if (!self.currentItem) return;
	if (self.player.currentItem.status == AVPlayerItemStatusFailed) {
		[self loadIndex:self.currentIndex startAt:self.currentTime autoplay:YES];
		return;
	}
	[[AVAudioSession sharedInstance] setActive:YES error:NULL];
	[self.player play];
	[self reportProgressForce:YES];
}

- (void)pause {
	[self.player pause];
	[self reportProgressForce:YES];
}

- (void)togglePlayPause {
	if (self.isPlaying) [self pause]; else [self play];
}

- (void)next {
	if (!self.queue.count) return;
	NSInteger index = self.currentIndex + 1;
	if (index >= (NSInteger)self.queue.count) {
		if (self.repeatMode == PFRepeatModeOff) {
			[self loadIndex:0 startAt:0 autoplay:NO];
			[self.player pause];
			return;
		}
		index = 0;
	}
	[self loadIndex:index startAt:0 autoplay:YES];
}

- (void)previous {
	if (!self.queue.count) return;
	// Like the Music app: restart the song unless we're near its start.
	if (self.currentTime > 3 || self.currentIndex == 0) {
		[self seekToTime:0];
		return;
	}
	[self loadIndex:self.currentIndex - 1 startAt:0 autoplay:YES];
}

- (void)seekToTime:(NSTimeInterval)time {
	if (!self.currentItem) return;
	time = MAX(0, time);
	if ([PFJellyfinClient isDirectPlayable:self.currentItem]) {
		[self.player seekToTime:CMTimeMakeWithSeconds(time, 1000)];
		[self postStateChange];
	} else {
		[self loadIndex:self.currentIndex startAt:time autoplay:self.isPlaying];
	}
}

- (void)itemDidFinish:(NSNotification *)note {
	if (note.object != self.player.currentItem) return;
	if (self.repeatMode == PFRepeatModeOne) {
		[self reportStopped];
		[self loadIndex:self.currentIndex startAt:0 autoplay:YES];
		[self reportStart];  // same item, so loadIndex didn't report it
	} else {
		[self next];
	}
}

- (void)stop {
	[self reportStopped];
	self.loadedItem = nil;
	[self.player pause];
	[self observeItem:nil];
	[self.player replaceCurrentItemWithPlayerItem:nil];
	self.queue = @[];
	self.originalQueue = @[];
	self.currentIndex = -1;
	self.currentArtwork = nil;
	[MPNowPlayingInfoCenter defaultCenter].nowPlayingInfo = nil;
	[[NSNotificationCenter defaultCenter] postNotificationName:PFPlayerStateDidChangeNotification object:self];
}

- (void)signedOut {
	[self stop];
}

#pragma mark - Audio session events

- (void)audioInterrupted:(NSNotification *)note {
	AVAudioSessionInterruptionType type = [note.userInfo[AVAudioSessionInterruptionTypeKey] unsignedIntegerValue];
	if (type == AVAudioSessionInterruptionTypeEnded) {
		AVAudioSessionInterruptionOptions options = [note.userInfo[AVAudioSessionInterruptionOptionKey] unsignedIntegerValue];
		if (options & AVAudioSessionInterruptionOptionShouldResume) dispatch_async(dispatch_get_main_queue(), ^{ [self play]; });
	}
}

- (void)routeChanged:(NSNotification *)note {
	// Pause when headphones are unplugged, like the Music app.
	if ([note.userInfo[AVAudioSessionRouteChangeReasonKey] unsignedIntegerValue] == AVAudioSessionRouteChangeReasonOldDeviceUnavailable) {
		dispatch_async(dispatch_get_main_queue(), ^{ [self pause]; });
	}
}

#pragma mark - Lock screen

- (void)setUpRemoteCommands {
	MPRemoteCommandCenter *center = [MPRemoteCommandCenter sharedCommandCenter];
	__weak typeof(self) weakSelf = self;
	[center.playCommand addTargetWithHandler:^MPRemoteCommandHandlerStatus(MPRemoteCommandEvent *event) {
		[weakSelf play];
		return MPRemoteCommandHandlerStatusSuccess;
	}];
	[center.pauseCommand addTargetWithHandler:^MPRemoteCommandHandlerStatus(MPRemoteCommandEvent *event) {
		[weakSelf pause];
		return MPRemoteCommandHandlerStatusSuccess;
	}];
	[center.togglePlayPauseCommand addTargetWithHandler:^MPRemoteCommandHandlerStatus(MPRemoteCommandEvent *event) {
		[weakSelf togglePlayPause];
		return MPRemoteCommandHandlerStatusSuccess;
	}];
	[center.nextTrackCommand addTargetWithHandler:^MPRemoteCommandHandlerStatus(MPRemoteCommandEvent *event) {
		[weakSelf next];
		return MPRemoteCommandHandlerStatusSuccess;
	}];
	[center.previousTrackCommand addTargetWithHandler:^MPRemoteCommandHandlerStatus(MPRemoteCommandEvent *event) {
		[weakSelf previous];
		return MPRemoteCommandHandlerStatusSuccess;
	}];
}

- (void)updateNowPlayingInfo {
	NSDictionary *item = self.currentItem;
	if (!item) {
		[MPNowPlayingInfoCenter defaultCenter].nowPlayingInfo = nil;
		return;
	}
	NSMutableDictionary *info = [NSMutableDictionary dictionary];
	info[MPMediaItemPropertyTitle] = item[@"Name"] ?: @"";
	info[MPMediaItemPropertyArtist] = [PFJellyfinClient artistNameForItem:item];
	info[MPMediaItemPropertyAlbumTitle] = item[@"Album"] ?: @"";
	info[MPMediaItemPropertyPlaybackDuration] = @(self.duration);
	info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = @(self.currentTime);
	info[MPNowPlayingInfoPropertyPlaybackRate] = @(self.isPlaying ? 1.0 : 0.0);
	info[MPNowPlayingInfoPropertyPlaybackQueueIndex] = @(self.currentIndex);
	info[MPNowPlayingInfoPropertyPlaybackQueueCount] = @(self.queue.count);
	if (self.currentArtwork) info[MPMediaItemPropertyArtwork] = [[MPMediaItemArtwork alloc] initWithImage:self.currentArtwork];
	[MPNowPlayingInfoCenter defaultCenter].nowPlayingInfo = info;
}

#pragma mark - Playback reporting

- (NSDictionary *)reportInfo {
	NSDictionary *item = self.loadedItem;
	BOOL direct = [PFJellyfinClient isDirectPlayable:item];
	return @{
		@"ItemId": item[@"Id"] ?: @"",
		@"PositionTicks": @((long long)(self.currentTime * PFTicksPerSecond)),
		@"IsPaused": @(!self.isPlaying),
		@"CanSeek": @YES,
		@"PlayMethod": direct ? @"DirectStream" : @"Transcode",
		@"QueueableMediaTypes": @[@"Audio"],
	};
}

- (void)reportStart {
	if (!self.loadedItem) return;
	self.lastProgressReport = [NSDate timeIntervalSinceReferenceDate];
	[[PFJellyfinClient sharedClient] reportPlaybackStart:[self reportInfo]];
}

- (void)reportProgressForce:(BOOL)force {
	if (!self.loadedItem) return;
	NSTimeInterval now = [NSDate timeIntervalSinceReferenceDate];
	if (!force && now - self.lastProgressReport < 10) return;
	self.lastProgressReport = now;
	[[PFJellyfinClient sharedClient] reportPlaybackProgress:[self reportInfo]];
}

- (void)reportStopped {
	if (!self.loadedItem) return;
	[[PFJellyfinClient sharedClient] reportPlaybackStopped:[self reportInfo]];
}

- (void)periodicTick {
	if (self.isPlaying) [self reportProgressForce:NO];
}

@end
