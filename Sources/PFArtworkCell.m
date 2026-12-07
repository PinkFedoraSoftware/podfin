#import "PFArtworkCell.h"
#import "PFIcons.h"
#import "PFImageLoader.h"
#import "PFJellyfinClient.h"
#import "PFTheme.h"

@implementation PFArtworkCell

- (instancetype)initWithReuseIdentifier:(NSString *)reuseIdentifier artworkSize:(CGFloat)size {
	if ((self = [super initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:reuseIdentifier])) {
		_artworkSize = size;
		self.imageView.contentMode = UIViewContentModeScaleAspectFill;
		self.imageView.clipsToBounds = YES;
		self.textLabel.font = [UIFont systemFontOfSize:17];
		self.detailTextLabel.font = [UIFont systemFontOfSize:13];
		[PFTheme styleCell:self grouped:NO];
		self.detailTextLabel.textColor = PFSecondaryTextColor;
		self.separatorInset = UIEdgeInsetsMake(0, 15 + size + 12, 0, 0);
	}
	return self;
}

- (void)layoutSubviews {
	[super layoutSubviews];
	CGFloat size = self.artworkSize;
	CGFloat height = self.contentView.bounds.size.height;
	self.imageView.frame = CGRectMake(15, (height - size) / 2, size, size);
	self.imageView.layer.cornerRadius = self.roundArtwork ? size / 2 : 3;
	CGFloat x = 15 + size + 12;
	CGFloat right = self.contentView.bounds.size.width - 8;
	for (UILabel *label in @[self.textLabel, self.detailTextLabel]) {
		CGRect frame = label.frame;
		frame.origin.x = x;
		frame.size.width = MAX(0, right - x);
		label.frame = frame;
	}
}

- (void)loadArtworkForItem:(NSDictionary *)item {
	NSURL *url = [[PFJellyfinClient sharedClient] imageURLForItem:item maxWidth:(NSUInteger)self.artworkSize];
	self.artworkKey = url.absoluteString;
	UIImage *cached = [[PFImageLoader sharedLoader] cachedImageForURL:url];
	self.imageView.image = cached ?: [PFIcons placeholderArtworkOfSize:self.artworkSize];
	if (cached || !url) return;
	NSString *key = self.artworkKey;
	[[PFImageLoader sharedLoader] loadImageAtURL:url completion:^(UIImage *image) {
		if (image && [self.artworkKey isEqualToString:key]) {
			self.imageView.image = image;
			[self setNeedsLayout];
		}
	}];
}

@end
