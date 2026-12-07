#import "PFTheme.h"

NSString *const PFThemeDidChangeNotification = @"PFThemeDidChangeNotification";
static NSString *const PFDarkModeKey = @"PFDarkMode";

@implementation PFTheme

+ (BOOL)isDark {
	return [[NSUserDefaults standardUserDefaults] boolForKey:PFDarkModeKey];
}

+ (void)setDark:(BOOL)dark {
	if (dark == [self isDark]) return;
	[[NSUserDefaults standardUserDefaults] setBool:dark forKey:PFDarkModeKey];
	[self applyAppearance];
	[[NSNotificationCenter defaultCenter] postNotificationName:PFThemeDidChangeNotification object:nil];
}

static UIColor *PFGray(CGFloat white) { return [UIColor colorWithWhite:white alpha:1]; }

+ (UIColor *)backgroundColor { return [self isDark] ? PFGray(0.0) : PFGray(1.0); }
+ (UIColor *)groupedBackgroundColor { return [self isDark] ? PFGray(0.0) : [UIColor colorWithRed:0.937 green:0.937 blue:0.957 alpha:1]; }
+ (UIColor *)cellBackgroundColor { return [self isDark] ? PFGray(0.0) : PFGray(1.0); }
+ (UIColor *)groupedCellBackgroundColor { return [self isDark] ? PFGray(0.11) : PFGray(1.0); }
+ (UIColor *)primaryTextColor { return [self isDark] ? PFGray(1.0) : PFGray(0.0); }
+ (UIColor *)separatorColor { return [self isDark] ? PFGray(0.22) : PFGray(0.8); }
+ (UIColor *)placeholderBackgroundColor { return [self isDark] ? PFGray(0.17) : PFGray(0.93); }
+ (UIColor *)placeholderForegroundColor { return [self isDark] ? PFGray(0.4) : PFGray(0.72); }

+ (void)applyAppearance {
	BOOL dark = [self isDark];
	UIBarStyle style = dark ? UIBarStyleBlack : UIBarStyleDefault;
	[UINavigationBar appearance].barStyle = style;
	[UITabBar appearance].barStyle = style;
	[UIToolbar appearance].barStyle = style;
	[UITextField appearance].keyboardAppearance = dark ? UIKeyboardAppearanceDark : UIKeyboardAppearanceDefault;
}

+ (void)styleTableView:(UITableView *)tableView {
	BOOL grouped = tableView.style == UITableViewStyleGrouped;
	tableView.backgroundColor = grouped ? [self groupedBackgroundColor] : [self backgroundColor];
	tableView.separatorColor = [self separatorColor];
	tableView.indicatorStyle = [self isDark] ? UIScrollViewIndicatorStyleWhite : UIScrollViewIndicatorStyleDefault;
}

+ (void)styleCell:(UITableViewCell *)cell grouped:(BOOL)grouped {
	cell.backgroundColor = grouped ? [self groupedCellBackgroundColor] : [self cellBackgroundColor];
	cell.textLabel.textColor = [self primaryTextColor];
	if ([self isDark]) {
		UIView *selected = [[UIView alloc] init];
		selected.backgroundColor = PFGray(0.2);
		cell.selectedBackgroundView = selected;
	} else {
		cell.selectedBackgroundView = nil;
	}
}

@end
