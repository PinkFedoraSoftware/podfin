#import "PFSettingsViewController.h"
#import "PFJellyfinClient.h"
#import "PFTheme.h"

NSString *const PFStartTabKey = @"PFStartTab";

typedef NS_ENUM(NSInteger, PFSettingsSection) {
	PFSettingsSectionAppearance,
	PFSettingsSectionLibrary,
	PFSettingsSectionAccount,
	PFSettingsSectionSignOut,
	PFSettingsSectionAbout,
	PFSettingsSectionCount,
};

static NSArray *PFLibraryTabNames(void) {
	return @[@"Playlists", @"Artists", @"Albums", @"Songs"];
}

#pragma mark - Start tab picker

@interface PFStartTabViewController : PFBaseTableViewController
@end

@implementation PFStartTabViewController

- (instancetype)init {
	if ((self = [super initWithStyle:UITableViewStyleGrouped])) self.title = @"Start On";
	return self;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
	return PFLibraryTabNames().count;
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
	return @"The tab Podfin opens to. Switch between them any time with the tab bar.";
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
	UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
	[PFTheme styleCell:cell grouped:YES];
	cell.textLabel.text = PFLibraryTabNames()[indexPath.row];
	NSInteger selected = [[NSUserDefaults standardUserDefaults] integerForKey:PFStartTabKey];
	cell.accessoryType = indexPath.row == selected ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
	return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
	[[NSUserDefaults standardUserDefaults] setInteger:indexPath.row forKey:PFStartTabKey];
	[tableView reloadData];
	[self.navigationController popViewControllerAnimated:YES];
}

@end

#pragma mark - Settings

@implementation PFSettingsViewController

+ (void)initialize {
	if (self == [PFSettingsViewController class]) {
		[[NSUserDefaults standardUserDefaults] registerDefaults:@{PFStartTabKey: @1}];
	}
}

- (instancetype)init {
	if ((self = [super initWithStyle:UITableViewStyleGrouped])) {
		self.title = @"Settings";
	}
	return self;
}

- (void)viewWillAppear:(BOOL)animated {
	[super viewWillAppear:animated];
	[self.tableView reloadData];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
	return PFSettingsSectionCount;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
	return section == PFSettingsSectionAccount ? 3 : 1;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
	switch (section) {
		case PFSettingsSectionAppearance: return @"Appearance";
		case PFSettingsSectionLibrary: return @"Library";
		case PFSettingsSectionAccount: return @"Jellyfin";
		default: return nil;
	}
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
	PFJellyfinClient *client = [PFJellyfinClient sharedClient];
	UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:nil];
	[PFTheme styleCell:cell grouped:YES];
	cell.detailTextLabel.textColor = PFSecondaryTextColor;
	cell.selectionStyle = UITableViewCellSelectionStyleNone;
	switch (indexPath.section) {
		case PFSettingsSectionAppearance: {
			cell.textLabel.text = @"Dark Mode";
			UISwitch *toggle = [[UISwitch alloc] init];
			toggle.on = [PFTheme isDark];
			toggle.onTintColor = PFTintColor;
			[toggle addTarget:self action:@selector(darkModeChanged:) forControlEvents:UIControlEventValueChanged];
			cell.accessoryView = toggle;
			break;
		}
		case PFSettingsSectionLibrary: {
			cell.textLabel.text = @"Start On";
			NSInteger index = [[NSUserDefaults standardUserDefaults] integerForKey:PFStartTabKey];
			cell.detailTextLabel.text = PFLibraryTabNames()[MAX(0, MIN(index, 3))];
			cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
			cell.selectionStyle = UITableViewCellSelectionStyleDefault;
			break;
		}
		case PFSettingsSectionAccount:
			cell.textLabel.text = @[@"Server", @"Address", @"User"][indexPath.row];
			cell.detailTextLabel.text = @[client.serverName ?: @"", [NSURL URLWithString:client.serverURL].host ?: @"", client.username ?: @""][indexPath.row];
			break;
		case PFSettingsSectionSignOut:
			cell.textLabel.text = @"Sign Out";
			cell.textLabel.textColor = [UIColor colorWithRed:1 green:0.23 blue:0.19 alpha:1];
			cell.textLabel.textAlignment = NSTextAlignmentCenter;
			cell.selectionStyle = UITableViewCellSelectionStyleDefault;
			break;
		case PFSettingsSectionAbout:
			cell.textLabel.text = @"Version";
			cell.detailTextLabel.text = [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleShortVersionString"];
			break;
	}
	return cell;
}

- (void)darkModeChanged:(UISwitch *)toggle {
	// The app rebuilds its screens on this change, so let the switch finish animating first.
	dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
		[PFTheme setDark:toggle.on];
	});
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
	[tableView deselectRowAtIndexPath:indexPath animated:YES];
	if (indexPath.section == PFSettingsSectionLibrary) {
		[self.navigationController pushViewController:[[PFStartTabViewController alloc] init] animated:YES];
		return;
	}
	if (indexPath.section != PFSettingsSectionSignOut) return;
	UIAlertController *sheet = [UIAlertController alertControllerWithTitle:nil message:@"Music will stop and you'll need to sign in again." preferredStyle:UIAlertControllerStyleActionSheet];
	[sheet addAction:[UIAlertAction actionWithTitle:@"Sign Out" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
		[[PFJellyfinClient sharedClient] signOut];
	}]];
	[sheet addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
	[self presentViewController:sheet animated:YES completion:nil];
}

@end
