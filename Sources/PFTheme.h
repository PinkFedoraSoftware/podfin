#import <UIKit/UIKit.h>

// The iOS 9 Music app's pink-red tint; reads well on light and dark backgrounds.
#define PFTintColor [UIColor colorWithRed:1.0 green:45.0/255.0 blue:85.0/255.0 alpha:1.0]
#define PFSecondaryTextColor [UIColor colorWithWhite:0.56 alpha:1.0]

extern NSString *const PFThemeDidChangeNotification;

// Light and dark color sets. iOS 9 has no system dark mode, so every screen
// asks this class for its colors and the app rebuilds its UI when it changes.
@interface PFTheme : NSObject
+ (BOOL)isDark;
+ (void)setDark:(BOOL)dark;

+ (UIColor *)backgroundColor;          // plain lists and Now Playing
+ (UIColor *)groupedBackgroundColor;   // Settings and Sign In
+ (UIColor *)cellBackgroundColor;
+ (UIColor *)groupedCellBackgroundColor;
+ (UIColor *)primaryTextColor;
+ (UIColor *)separatorColor;
+ (UIColor *)placeholderBackgroundColor;
+ (UIColor *)placeholderForegroundColor;

// Bars, keyboards and status bar. Call before building view controllers.
+ (void)applyAppearance;
+ (void)styleTableView:(UITableView *)tableView;
+ (void)styleCell:(UITableViewCell *)cell grouped:(BOOL)grouped;
@end
