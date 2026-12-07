#import "PFSettingsViewController.h"
#import "PFJellyfinClient.h"
#import "PFPlayer.h"

@implementation PFSettingsViewController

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
	return 3;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
	return section == 0 ? 3 : 1;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
	return section == 0 ? @"Jellyfin" : nil;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
	PFJellyfinClient *client = [PFJellyfinClient sharedClient];
	UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:nil];
	cell.selectionStyle = UITableViewCellSelectionStyleNone;
	if (indexPath.section == 0) {
		cell.textLabel.text = @[@"Server", @"Address", @"User"][indexPath.row];
		cell.detailTextLabel.text = @[client.serverName ?: @"", [NSURL URLWithString:client.serverURL].host ?: @"", client.username ?: @""][indexPath.row];
	} else if (indexPath.section == 1) {
		cell.textLabel.text = @"Sign Out";
		cell.textLabel.textColor = [UIColor colorWithRed:1 green:0.23 blue:0.19 alpha:1];
		cell.textLabel.textAlignment = NSTextAlignmentCenter;
		cell.selectionStyle = UITableViewCellSelectionStyleDefault;
	} else {
		cell.textLabel.text = @"Version";
		cell.detailTextLabel.text = [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleShortVersionString"];
	}
	return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
	[tableView deselectRowAtIndexPath:indexPath animated:YES];
	if (indexPath.section != 1) return;
	UIAlertController *sheet = [UIAlertController alertControllerWithTitle:nil message:@"Music will stop and you'll need to sign in again." preferredStyle:UIAlertControllerStyleActionSheet];
	[sheet addAction:[UIAlertAction actionWithTitle:@"Sign Out" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
		[[PFJellyfinClient sharedClient] signOut];
	}]];
	[sheet addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
	[self presentViewController:sheet animated:YES completion:nil];
}

@end
