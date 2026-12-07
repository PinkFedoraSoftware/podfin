#import <UIKit/UIKit.h>

// Subtitle cell with fixed-size artwork on the left, like the iOS 9 Music lists.
@interface PFArtworkCell : UITableViewCell
@property (nonatomic) CGFloat artworkSize;
@property (nonatomic) BOOL roundArtwork;
@property (nonatomic, copy) NSString *artworkKey; // guards against reused cells getting stale images
- (instancetype)initWithReuseIdentifier:(NSString *)reuseIdentifier artworkSize:(CGFloat)size;
// Shows a placeholder, then the item's art once loaded.
- (void)loadArtworkForItem:(NSDictionary *)item;
@end
