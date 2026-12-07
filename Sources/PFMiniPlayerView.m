#import "PFMiniPlayerView.h"
#import "PFPlayer.h"
#import "PFIcons.h"
#import "PFImageLoader.h"
#import "PFJellyfinClient.h"
#import "PFTheme.h"

@interface PFMiniPlayerView ()
@property (nonatomic, strong) UIImageView *artworkView;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UILabel *artistLabel;
@property (nonatomic, strong) UIButton *playButton;
@property (nonatomic, strong) UIButton *nextButton;
@end

@implementation PFMiniPlayerView

- (instancetype)initWithFrame:(CGRect)frame {
	if ((self = [super initWithFrame:frame])) {
		self.autoresizingMask = UIViewAutoresizingFlexibleWidth;
		_artworkView = [[UIImageView alloc] init];
		_artworkView.contentMode = UIViewContentModeScaleAspectFill;
		_artworkView.clipsToBounds = YES;
		_artworkView.layer.cornerRadius = 2;
		[self addSubview:_artworkView];

		_titleLabel = [[UILabel alloc] init];
		_titleLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightMedium];
		_titleLabel.textColor = [PFTheme primaryTextColor];
		[self addSubview:_titleLabel];
		_artistLabel = [[UILabel alloc] init];
		_artistLabel.font = [UIFont systemFontOfSize:12];
		_artistLabel.textColor = PFSecondaryTextColor;
		[self addSubview:_artistLabel];

		_playButton = [UIButton buttonWithType:UIButtonTypeSystem];
		[_playButton addTarget:[PFPlayer sharedPlayer] action:@selector(togglePlayPause) forControlEvents:UIControlEventTouchUpInside];
		[self addSubview:_playButton];
		_nextButton = [UIButton buttonWithType:UIButtonTypeSystem];
		[_nextButton setImage:[PFIcons nextIconOfSize:14] forState:UIControlStateNormal];
		[_nextButton addTarget:[PFPlayer sharedPlayer] action:@selector(next) forControlEvents:UIControlEventTouchUpInside];
		[self addSubview:_nextButton];

		[self addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(tapped)]];
		[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(refresh) name:PFPlayerStateDidChangeNotification object:nil];
		[self refresh];
	}
	return self;
}

- (void)dealloc {
	[[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)layoutSubviews {
	[super layoutSubviews];
	CGFloat h = self.bounds.size.height, w = self.bounds.size.width;
	self.artworkView.frame = CGRectMake(0, (h - 34) / 2, 34, 34);
	self.nextButton.frame = CGRectMake(w - 40, 0, 40, h);
	self.playButton.frame = CGRectMake(w - 84, 0, 44, h);
	CGFloat textX = 44, textW = w - 84 - textX - 4;
	self.titleLabel.frame = CGRectMake(textX, h / 2 - 17, textW, 18);
	self.artistLabel.frame = CGRectMake(textX, h / 2 + 1, textW, 16);
}

- (void)refresh {
	PFPlayer *player = [PFPlayer sharedPlayer];
	NSDictionary *item = player.currentItem;
	self.titleLabel.text = item[@"Name"];
	self.artistLabel.text = item ? [PFJellyfinClient artistNameForItem:item] : nil;
	[self.playButton setImage:(player.isPlaying ? [PFIcons pauseIconOfSize:18] : [PFIcons playIconOfSize:18]) forState:UIControlStateNormal];
	NSURL *url = [[PFJellyfinClient sharedClient] imageURLForItem:item maxWidth:34];
	UIImage *cached = [[PFImageLoader sharedLoader] cachedImageForURL:url];
	self.artworkView.image = cached ?: [PFIcons placeholderArtworkOfSize:34];
	if (!cached && url) {
		[[PFImageLoader sharedLoader] loadImageAtURL:url completion:^(UIImage *image) {
			if (image && [PFPlayer sharedPlayer].currentItem == item) self.artworkView.image = image;
		}];
	}
}

- (void)tapped {
	if (self.onTap) self.onTap();
}

@end
