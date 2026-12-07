#import "PFBaseTableViewController.h"
#import "PFMiniPlayerView.h"
#import "PFNowPlayingViewController.h"
#import "PFPlayer.h"
#import "PFTheme.h"

@implementation PFBaseTableViewController

- (void)viewDidLoad {
	[super viewDidLoad];
	[PFTheme styleTableView:self.tableView];
	CGFloat width = [UIScreen mainScreen].bounds.size.width - 32;
	PFMiniPlayerView *mini = [[PFMiniPlayerView alloc] initWithFrame:CGRectMake(0, 0, width, 44)];
	__weak typeof(self) weakSelf = self;
	mini.onTap = ^{ [weakSelf showNowPlaying]; };
	self.toolbarItems = @[[[UIBarButtonItem alloc] initWithCustomView:mini]];
	[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(playerChanged) name:PFPlayerStateDidChangeNotification object:nil];
}

- (void)dealloc {
	[[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)viewWillAppear:(BOOL)animated {
	[super viewWillAppear:animated];
	[self.navigationController setToolbarHidden:([PFPlayer sharedPlayer].currentItem == nil) animated:NO];
}

- (void)playerChanged {
	if (self.navigationController.topViewController != self) return;
	BOOL hidden = [PFPlayer sharedPlayer].currentItem == nil;
	if (self.navigationController.toolbarHidden != hidden) [self.navigationController setToolbarHidden:hidden animated:YES];
}

- (void)showNowPlaying {
	PFNowPlayingViewController *nowPlaying = [[PFNowPlayingViewController alloc] init];
	[self presentViewController:nowPlaying animated:YES completion:nil];
}

- (void)showError:(NSError *)error title:(NSString *)title {
	if (!error || self.presentedViewController) return;
	NSString *message = [NSString stringWithFormat:@"%@\n(%@ %ld)", error.localizedDescription ?: @"Something went wrong.", error.domain, (long)error.code];
	UIAlertController *alert = [UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
	[alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]];
	[self presentViewController:alert animated:YES completion:nil];
}

@end
