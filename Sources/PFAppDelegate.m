#import "PFAppDelegate.h"
#import "PFIcons.h"
#import "PFJellyfinClient.h"
#import "PFLibraryViewController.h"
#import "PFPlayer.h"
#import "PFSettingsViewController.h"
#import "PFSignInViewController.h"
#import "PFTheme.h"
#import <AVFoundation/AVFoundation.h>

@implementation PFAppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
	NSError *error = nil;
	if (![[AVAudioSession sharedInstance] setCategory:AVAudioSessionCategoryPlayback error:&error]) {
		NSLog(@"[Podfin] audio session category failed: %@", error);
	}
	[PFPlayer sharedPlayer]; // registers lock-screen commands early

	self.window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
	self.window.tintColor = PFTintColor;
	[PFTheme applyAppearance];
	self.window.backgroundColor = [PFTheme backgroundColor];
	[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(showSignIn) name:PFClientDidSignOutNotification object:nil];
	[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(playbackFailed:) name:PFPlayerPlaybackFailedNotification object:nil];
	[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(themeChanged) name:PFThemeDidChangeNotification object:nil];

	if ([PFJellyfinClient sharedClient].isSignedIn) [self showLibraryOnTab:[self startTab]];
	else [self showSignIn];
	[self.window makeKeyAndVisible];
	return YES;
}

- (NSUInteger)startTab {
	[PFSettingsViewController class]; // registers the default start tab
	NSInteger index = [[NSUserDefaults standardUserDefaults] integerForKey:PFStartTabKey];
	return (NSUInteger)MAX(0, MIN(index, 3));
}

- (void)themeChanged {
	self.window.backgroundColor = [PFTheme backgroundColor];
	if ([PFJellyfinClient sharedClient].isSignedIn) [self showLibraryOnTab:4]; // stay on Settings
	else [self showSignIn];
}

- (void)showLibraryOnTab:(NSUInteger)selectedTab {
	UINavigationController *(^tab)(UIViewController *, UIImage *) = ^(UIViewController *controller, UIImage *icon) {
		UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:controller];
		nav.tabBarItem = [[UITabBarItem alloc] initWithTitle:controller.title image:icon tag:0];
		return nav;
	};
	UITabBarController *tabs = [[UITabBarController alloc] init];
	tabs.viewControllers = @[
		tab([[PFLibraryViewController alloc] initWithKind:PFLibraryKindPlaylists], [PFIcons playlistsIcon]),
		tab([[PFLibraryViewController alloc] initWithKind:PFLibraryKindArtists], [PFIcons artistsIcon]),
		tab([[PFLibraryViewController alloc] initWithKind:PFLibraryKindAlbums], [PFIcons albumsIcon]),
		tab([[PFLibraryViewController alloc] initWithKind:PFLibraryKindSongs], [PFIcons songsIcon]),
		tab([[PFSettingsViewController alloc] init], [PFIcons settingsIcon]),
	];
	tabs.selectedIndex = selectedTab;
	self.window.rootViewController = tabs;
}

- (void)showSignIn {
	PFSignInViewController *signIn = [[PFSignInViewController alloc] init];
	__weak typeof(self) weakSelf = self;
	signIn.onSignedIn = ^{ [weakSelf showLibraryOnTab:[weakSelf startTab]]; };
	self.window.rootViewController = [[UINavigationController alloc] initWithRootViewController:signIn];
}

- (void)playbackFailed:(NSNotification *)note {
	NSError *error = note.userInfo[@"error"];
	NSString *message = error.localizedDescription ?: @"This song couldn't be played.";
	if ([error.domain isEqualToString:NSURLErrorDomain] && error.code <= NSURLErrorSecureConnectionFailed && error.code >= NSURLErrorClientCertificateRequired) {
		message = @"This iPod doesn't trust the server's certificate. Install the Let's Encrypt root certificate (see the README).";
	}
	UIViewController *top = self.window.rootViewController;
	while (top.presentedViewController) top = top.presentedViewController;
	if ([top isKindOfClass:[UIAlertController class]]) return;
	UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Can't Play Song" message:[NSString stringWithFormat:@"%@\n(%@ %ld)", message, error.domain, (long)error.code] preferredStyle:UIAlertControllerStyleAlert];
	[alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]];
	[top presentViewController:alert animated:YES completion:nil];
}

@end
