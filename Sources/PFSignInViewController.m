#import "PFSignInViewController.h"
#import "PFJellyfinClient.h"
#import "PFTheme.h"

@interface PFSignInViewController () <UITextFieldDelegate>
@property (nonatomic, strong) UITextField *serverField;
@property (nonatomic, strong) UITextField *usernameField;
@property (nonatomic, strong) UITextField *passwordField;
@property (nonatomic) BOOL busy;
@end

@implementation PFSignInViewController

- (instancetype)init {
	return [super initWithStyle:UITableViewStyleGrouped];
}

- (void)viewDidLoad {
	[super viewDidLoad];
	self.title = @"Jellyfin";
	[PFTheme styleTableView:self.tableView];
	self.serverField = [self fieldWithPlaceholder:@"https://jellyfin.example.com"];
	self.serverField.keyboardType = UIKeyboardTypeURL;
	self.serverField.returnKeyType = UIReturnKeyNext;
	self.usernameField = [self fieldWithPlaceholder:@"Username"];
	self.usernameField.returnKeyType = UIReturnKeyNext;
	self.passwordField = [self fieldWithPlaceholder:@"Password"];
	self.passwordField.secureTextEntry = YES;
	self.passwordField.returnKeyType = UIReturnKeyGo;
	self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"Sign In" style:UIBarButtonItemStyleDone target:self action:@selector(signIn)];
	[self updateButton];
}

- (void)viewDidAppear:(BOOL)animated {
	[super viewDidAppear:animated];
	[self.serverField becomeFirstResponder];
}

- (UITextField *)fieldWithPlaceholder:(NSString *)placeholder {
	UITextField *field = [[UITextField alloc] init];
	field.placeholder = placeholder;
	field.autocapitalizationType = UITextAutocapitalizationTypeNone;
	field.autocorrectionType = UITextAutocorrectionTypeNo;
	field.clearButtonMode = UITextFieldViewModeWhileEditing;
	field.delegate = self;
	field.font = [UIFont systemFontOfSize:17];
	field.textColor = [PFTheme primaryTextColor];
	if ([PFTheme isDark]) field.attributedPlaceholder = [[NSAttributedString alloc] initWithString:placeholder attributes:@{NSForegroundColorAttributeName: [UIColor colorWithWhite:0.4 alpha:1]}];
	[field addTarget:self action:@selector(updateButton) forControlEvents:UIControlEventEditingChanged];
	return field;
}

- (void)updateButton {
	self.navigationItem.rightBarButtonItem.enabled = !self.busy && self.serverField.text.length && self.usernameField.text.length;
}

#pragma mark - Table

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
	return 2;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
	return section == 0 ? 1 : 2;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
	return section == 0 ? @"Server" : @"Account";
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
	if (section == 0) return nil;
	return @"If sign-in fails with a certificate error, install the Let's Encrypt root certificate on this iPod first. See the Podfin README.";
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
	UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
	cell.selectionStyle = UITableViewCellSelectionStyleNone;
	[PFTheme styleCell:cell grouped:YES];
	UITextField *field = indexPath.section == 0 ? self.serverField : (indexPath.row == 0 ? self.usernameField : self.passwordField);
	field.frame = CGRectInset(cell.contentView.bounds, 15, 0);
	field.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
	[cell.contentView addSubview:field];
	return cell;
}

#pragma mark - Actions

- (BOOL)textFieldShouldReturn:(UITextField *)textField {
	if (textField == self.serverField) [self.usernameField becomeFirstResponder];
	else if (textField == self.usernameField) [self.passwordField becomeFirstResponder];
	else [self signIn];
	return NO;
}

- (void)setBusy:(BOOL)busy {
	_busy = busy;
	for (UITextField *field in @[self.serverField, self.usernameField, self.passwordField]) field.enabled = !busy;
	if (busy) {
		UIActivityIndicatorView *spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleGray];
		[spinner startAnimating];
		self.navigationItem.titleView = spinner;
	} else {
		self.navigationItem.titleView = nil;
	}
	[self updateButton];
}

- (void)signIn {
	if (self.busy || !self.serverField.text.length || !self.usernameField.text.length) return;
	[self.view endEditing:YES];
	self.busy = YES;
	[[PFJellyfinClient sharedClient] signInToServer:self.serverField.text username:self.usernameField.text password:self.passwordField.text completion:^(id result, NSError *error) {
		self.busy = NO;
		if (error) {
			NSString *message = error.localizedDescription;
			if ([error.domain isEqualToString:NSURLErrorDomain] && error.code <= NSURLErrorSecureConnectionFailed && error.code >= NSURLErrorClientCertificateRequired) {
				message = @"This iPod doesn't trust the server's certificate. Install the Let's Encrypt root certificate (see the README) and try again.";
			}
			UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Couldn't Sign In" message:[NSString stringWithFormat:@"%@\n(%@ %ld)", message, error.domain, (long)error.code] preferredStyle:UIAlertControllerStyleAlert];
			[alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]];
			[self presentViewController:alert animated:YES completion:nil];
			return;
		}
		self.passwordField.text = nil;
		if (self.onSignedIn) self.onSignedIn();
	}];
}

@end
