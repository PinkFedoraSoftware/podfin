#import "PFAppDelegate.h"
#import "PFRootViewController.h"
#import <AVFoundation/AVFoundation.h>

@implementation PFAppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
	NSError *error = nil;
	[[AVAudioSession sharedInstance] setCategory:AVAudioSessionCategoryPlayback error:&error];
	if (error) NSLog(@"[Podfin] audio session category failed: %@", error);
	[[AVAudioSession sharedInstance] setActive:YES error:nil];

	self.window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
	PFRootViewController *root = [[PFRootViewController alloc] initWithStyle:UITableViewStylePlain];
	self.window.rootViewController = [[UINavigationController alloc] initWithRootViewController:root];
	[self.window makeKeyAndVisible];
	return YES;
}

@end
