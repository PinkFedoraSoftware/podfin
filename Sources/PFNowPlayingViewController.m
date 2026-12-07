#import "PFNowPlayingViewController.h"
#import "PFPlayer.h"
#import "PFIcons.h"
#import "PFImageLoader.h"
#import "PFJellyfinClient.h"
#import "PFTheme.h"
#import <MediaPlayer/MediaPlayer.h>

static NSString *PFFormatTime(NSTimeInterval seconds) {
	if (isnan(seconds) || seconds < 0) seconds = 0;
	long total = (long)seconds;
	return [NSString stringWithFormat:@"%ld:%02ld", total / 60, total % 60];
}

@interface PFNowPlayingViewController ()
@property (nonatomic, strong) UIButton *closeButton;
@property (nonatomic, strong) UIImageView *artworkView;
@property (nonatomic, strong) UISlider *scrubber;
@property (nonatomic, strong) UILabel *elapsedLabel;
@property (nonatomic, strong) UILabel *remainingLabel;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UILabel *artistLabel;
@property (nonatomic, strong) UIButton *previousButton;
@property (nonatomic, strong) UIButton *playButton;
@property (nonatomic, strong) UIButton *nextButton;
@property (nonatomic, strong) MPVolumeView *volumeView;
@property (nonatomic, strong) UIButton *repeatButton;
@property (nonatomic, strong) UIButton *shuffleButton;
@property (nonatomic, strong) NSTimer *timer;
@property (nonatomic) BOOL scrubbing;
@property (nonatomic, strong) NSDictionary *shownItem;
@end

@implementation PFNowPlayingViewController

- (void)viewDidLoad {
	[super viewDidLoad];
	self.view.backgroundColor = [PFTheme backgroundColor];
	self.view.tintColor = PFTintColor;

	self.closeButton = [UIButton buttonWithType:UIButtonTypeSystem];
	[self.closeButton setImage:[self chevronImage] forState:UIControlStateNormal];
	self.closeButton.tintColor = [PFTheme isDark] ? [UIColor colorWithWhite:0.4 alpha:1] : [UIColor colorWithWhite:0.75 alpha:1];
	[self.closeButton addTarget:self action:@selector(close) forControlEvents:UIControlEventTouchUpInside];
	[self.view addSubview:self.closeButton];

	self.artworkView = [[UIImageView alloc] init];
	self.artworkView.contentMode = UIViewContentModeScaleAspectFill;
	self.artworkView.clipsToBounds = YES;
	self.artworkView.layer.cornerRadius = 3;
	[self.view addSubview:self.artworkView];

	self.scrubber = [[UISlider alloc] init];
	[self.scrubber setThumbImage:[self thumbImage] forState:UIControlStateNormal];
	self.scrubber.minimumTrackTintColor = PFTintColor;
	self.scrubber.maximumTrackTintColor = [PFTheme isDark] ? [UIColor colorWithWhite:0.3 alpha:1] : [UIColor colorWithWhite:0.85 alpha:1];
	[self.scrubber addTarget:self action:@selector(scrubStarted) forControlEvents:UIControlEventTouchDown];
	[self.scrubber addTarget:self action:@selector(scrubMoved) forControlEvents:UIControlEventValueChanged];
	[self.scrubber addTarget:self action:@selector(scrubEnded) forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventTouchCancel];
	[self.view addSubview:self.scrubber];

	self.elapsedLabel = [self smallLabelAligned:NSTextAlignmentLeft];
	self.remainingLabel = [self smallLabelAligned:NSTextAlignmentRight];

	self.titleLabel = [[UILabel alloc] init];
	self.titleLabel.font = [UIFont systemFontOfSize:19 weight:UIFontWeightSemibold];
	self.titleLabel.textAlignment = NSTextAlignmentCenter;
	self.titleLabel.textColor = [PFTheme primaryTextColor];
	[self.view addSubview:self.titleLabel];
	self.artistLabel = [[UILabel alloc] init];
	self.artistLabel.font = [UIFont systemFontOfSize:17];
	self.artistLabel.textColor = PFTintColor;
	self.artistLabel.textAlignment = NSTextAlignmentCenter;
	[self.view addSubview:self.artistLabel];

	self.previousButton = [self transportButton:[PFIcons previousIconOfSize:22] action:@selector(previous)];
	self.playButton = [self transportButton:[PFIcons playIconOfSize:30] action:@selector(togglePlayPause)];
	self.nextButton = [self transportButton:[PFIcons nextIconOfSize:22] action:@selector(next)];
	for (UIButton *button in @[self.previousButton, self.playButton, self.nextButton]) button.tintColor = [PFTheme primaryTextColor];

	self.volumeView = [[MPVolumeView alloc] init];
	self.volumeView.showsRouteButton = NO;
	self.volumeView.tintColor = [PFTheme primaryTextColor];
	[self.view addSubview:self.volumeView];

	self.repeatButton = [self toggleButton:@"Repeat" action:@selector(cycleRepeat)];
	self.shuffleButton = [self toggleButton:@"Shuffle" action:@selector(toggleShuffle)];

	[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(refresh) name:PFPlayerStateDidChangeNotification object:nil];
	[self refresh];
}

- (void)dealloc {
	[[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)viewWillAppear:(BOOL)animated {
	[super viewWillAppear:animated];
	self.timer = [NSTimer scheduledTimerWithTimeInterval:0.5 target:self selector:@selector(updateTime) userInfo:nil repeats:YES];
	[self updateTime];
}

- (void)viewWillDisappear:(BOOL)animated {
	[super viewWillDisappear:animated];
	[self.timer invalidate];
	self.timer = nil;
}

- (UIStatusBarStyle)preferredStatusBarStyle {
	return [PFTheme isDark] ? UIStatusBarStyleLightContent : UIStatusBarStyleDefault;
}

#pragma mark - Building

- (UILabel *)smallLabelAligned:(NSTextAlignment)alignment {
	UILabel *label = [[UILabel alloc] init];
	label.font = [UIFont monospacedDigitSystemFontOfSize:11 weight:UIFontWeightRegular];
	label.textColor = PFSecondaryTextColor;
	label.textAlignment = alignment;
	[self.view addSubview:label];
	return label;
}

- (UIButton *)transportButton:(UIImage *)image action:(SEL)action {
	UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
	[button setImage:image forState:UIControlStateNormal];
	[button addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
	[self.view addSubview:button];
	return button;
}

- (UIButton *)toggleButton:(NSString *)title action:(SEL)action {
	UIButton *button = [UIButton buttonWithType:UIButtonTypeCustom];
	[button setTitle:title forState:UIControlStateNormal];
	button.titleLabel.font = [UIFont systemFontOfSize:15];
	button.layer.cornerRadius = 4;
	[button addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
	[self.view addSubview:button];
	return button;
}

- (void)styleToggle:(UIButton *)button on:(BOOL)on title:(NSString *)title {
	[button setTitle:title forState:UIControlStateNormal];
	// The iOS 9 Music app fills an active toggle with the tint color.
	button.backgroundColor = on ? PFTintColor : [UIColor clearColor];
	[button setTitleColor:(on ? [UIColor whiteColor] : PFTintColor) forState:UIControlStateNormal];
}

- (UIImage *)chevronImage {
	UIGraphicsBeginImageContextWithOptions(CGSizeMake(36, 14), NO, 0);
	UIBezierPath *path = [UIBezierPath bezierPath];
	[path moveToPoint:CGPointMake(2, 3)];
	[path addLineToPoint:CGPointMake(18, 11)];
	[path addLineToPoint:CGPointMake(34, 3)];
	path.lineWidth = 4;
	path.lineCapStyle = kCGLineCapRound;
	path.lineJoinStyle = kCGLineJoinRound;
	[[UIColor blackColor] setStroke];
	[path stroke];
	UIImage *image = UIGraphicsGetImageFromCurrentImageContext();
	UIGraphicsEndImageContext();
	return [image imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
}

- (UIImage *)thumbImage {
	UIGraphicsBeginImageContextWithOptions(CGSizeMake(3, 14), NO, 0);
	[PFTintColor setFill];
	UIRectFill(CGRectMake(0, 0, 3, 14));
	UIImage *image = UIGraphicsGetImageFromCurrentImageContext();
	UIGraphicsEndImageContext();
	return image;
}

- (void)viewDidLayoutSubviews {
	[super viewDidLayoutSubviews];
	CGFloat w = self.view.bounds.size.width, h = self.view.bounds.size.height;
	CGFloat margin = 30;
	self.closeButton.frame = CGRectMake((w - 60) / 2, 22, 60, 30);
	// Square artwork sized so everything fits on a 4-inch screen (320x568).
	CGFloat art = MIN(w - margin * 2, h * 0.46);
	self.artworkView.frame = CGRectMake((w - art) / 2, 56, art, art);
	CGFloat y = CGRectGetMaxY(self.artworkView.frame) + 14;
	self.scrubber.frame = CGRectMake(margin, y, w - margin * 2, 20);
	self.elapsedLabel.frame = CGRectMake(margin, y + 18, 60, 14);
	self.remainingLabel.frame = CGRectMake(w - margin - 60, y + 18, 60, 14);
	CGFloat bottom = h - 12;
	self.repeatButton.frame = CGRectMake(margin, bottom - 30, 104, 30);
	self.shuffleButton.frame = CGRectMake(w - margin - 80, bottom - 30, 80, 30);
	self.volumeView.frame = CGRectMake(margin, bottom - 30 - 40, w - margin * 2, 30);
	// Spread title and transport evenly between the time labels and the volume slider.
	CGFloat top = y + 36, gap = CGRectGetMinY(self.volumeView.frame) - top;
	self.titleLabel.frame = CGRectMake(margin, top + gap * 0.08, w - margin * 2, 24);
	self.artistLabel.frame = CGRectMake(margin, CGRectGetMaxY(self.titleLabel.frame) + 2, w - margin * 2, 22);
	CGFloat transportY = top + gap * 0.62;
	self.playButton.frame = CGRectMake((w - 64) / 2, transportY - 32, 64, 64);
	self.previousButton.frame = CGRectMake(w * 0.22 - 32, transportY - 32, 64, 64);
	self.nextButton.frame = CGRectMake(w * 0.78 - 32, transportY - 32, 64, 64);
}

#pragma mark - Updates

- (void)refresh {
	PFPlayer *player = [PFPlayer sharedPlayer];
	NSDictionary *item = player.currentItem;
	if (!item) {
		[self close];
		return;
	}
	self.titleLabel.text = item[@"Name"];
	NSString *album = item[@"Album"];
	NSString *artist = [PFJellyfinClient artistNameForItem:item];
	self.artistLabel.text = album.length ? [NSString stringWithFormat:@"%@ — %@", artist, album] : artist;
	[self.playButton setImage:(player.isPlaying ? [PFIcons pauseIconOfSize:30] : [PFIcons playIconOfSize:30]) forState:UIControlStateNormal];

	NSString *repeatTitle = @[@"Repeat", @"Repeat All", @"Repeat One"][player.repeatMode];
	[self styleToggle:self.repeatButton on:player.repeatMode != PFRepeatModeOff title:repeatTitle];
	[self styleToggle:self.shuffleButton on:player.shuffle title:@"Shuffle"];

	if (item != self.shownItem) {
		self.shownItem = item;
		NSURL *url = [[PFJellyfinClient sharedClient] imageURLForItem:item maxWidth:320];
		UIImage *cached = [[PFImageLoader sharedLoader] cachedImageForURL:url];
		self.artworkView.image = cached ?: [PFIcons placeholderArtworkOfSize:260];
		if (!cached && url) {
			[[PFImageLoader sharedLoader] loadImageAtURL:url completion:^(UIImage *image) {
				if (image && self.shownItem == item) self.artworkView.image = image;
			}];
		}
	}
	[self updateTime];
}

- (void)updateTime {
	if (self.scrubbing) return;
	PFPlayer *player = [PFPlayer sharedPlayer];
	NSTimeInterval duration = player.duration, current = MIN(player.currentTime, duration > 0 ? duration : player.currentTime);
	self.scrubber.maximumValue = (float)MAX(duration, 1);
	self.scrubber.value = (float)current;
	[self updateTimeLabelsForTime:current duration:duration];
}

- (void)updateTimeLabelsForTime:(NSTimeInterval)time duration:(NSTimeInterval)duration {
	self.elapsedLabel.text = PFFormatTime(time);
	self.remainingLabel.text = [@"-" stringByAppendingString:PFFormatTime(duration - time)];
}

#pragma mark - Actions

- (void)close {
	[self.presentingViewController dismissViewControllerAnimated:YES completion:nil];
}

- (void)togglePlayPause { [[PFPlayer sharedPlayer] togglePlayPause]; }
- (void)next { [[PFPlayer sharedPlayer] next]; }
- (void)previous { [[PFPlayer sharedPlayer] previous]; }

- (void)cycleRepeat {
	PFPlayer *player = [PFPlayer sharedPlayer];
	player.repeatMode = (player.repeatMode + 1) % 3;
}

- (void)toggleShuffle {
	PFPlayer *player = [PFPlayer sharedPlayer];
	[player setShuffle:!player.shuffle];
}

- (void)scrubStarted { self.scrubbing = YES; }

- (void)scrubMoved {
	[self updateTimeLabelsForTime:self.scrubber.value duration:[PFPlayer sharedPlayer].duration];
}

- (void)scrubEnded {
	[[PFPlayer sharedPlayer] seekToTime:self.scrubber.value];
	self.scrubbing = NO;
}

@end
