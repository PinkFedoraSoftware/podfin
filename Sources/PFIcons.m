#import "PFIcons.h"
#import "PFTheme.h"

@implementation PFIcons

+ (UIImage *)iconOfSize:(CGSize)size drawing:(void (^)(CGRect bounds))drawing {
	UIGraphicsBeginImageContextWithOptions(size, NO, 0);
	[[UIColor blackColor] set];
	drawing(CGRectMake(0, 0, size.width, size.height));
	UIImage *image = UIGraphicsGetImageFromCurrentImageContext();
	UIGraphicsEndImageContext();
	return [image imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
}

+ (UIImage *)tabIcon:(void (^)(void))drawing {
	return [self iconOfSize:CGSizeMake(28, 28) drawing:^(CGRect bounds) { drawing(); }];
}

+ (UIImage *)playlistsIcon {
	return [self tabIcon:^{
		for (int i = 0; i < 4; i++) {
			UIBezierPath *line = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(4, 6 + i * 5.5, i == 3 ? 12 : 20, 1.5) cornerRadius:0.75];
			[line fill];
		}
		UIBezierPath *play = [UIBezierPath bezierPath];
		[play moveToPoint:CGPointMake(18, 20)];
		[play addLineToPoint:CGPointMake(25, 23.5)];
		[play addLineToPoint:CGPointMake(18, 27)];
		[play closePath];
		[play fill];
	}];
}

+ (UIImage *)artistsIcon {
	return [self tabIcon:^{
		UIBezierPath *head = [UIBezierPath bezierPathWithOvalInRect:CGRectMake(9, 3.5, 10, 10)];
		head.lineWidth = 1.5;
		[head stroke];
		UIBezierPath *body = [UIBezierPath bezierPath];
		[body moveToPoint:CGPointMake(4, 25)];
		[body addCurveToPoint:CGPointMake(24, 25) controlPoint1:CGPointMake(4, 14) controlPoint2:CGPointMake(24, 14)];
		body.lineWidth = 1.5;
		[body stroke];
	}];
}

+ (UIImage *)albumsIcon {
	return [self tabIcon:^{
		UIBezierPath *sleeve = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(3.5, 3.5, 21, 21) cornerRadius:2];
		sleeve.lineWidth = 1.5;
		[sleeve stroke];
		UIBezierPath *disc = [UIBezierPath bezierPathWithOvalInRect:CGRectMake(8, 8, 12, 12)];
		disc.lineWidth = 1.5;
		[disc stroke];
		[[UIBezierPath bezierPathWithOvalInRect:CGRectMake(12.5, 12.5, 3, 3)] fill];
	}];
}

+ (UIImage *)songsIcon {
	return [self tabIcon:^{
		[[UIBezierPath bezierPathWithOvalInRect:CGRectMake(5, 18, 8, 6.5)] fill];
		[[UIBezierPath bezierPathWithRect:CGRectMake(11.5, 4, 1.75, 17)] fill];
		UIBezierPath *flag = [UIBezierPath bezierPath];
		[flag moveToPoint:CGPointMake(12.5, 4)];
		[flag addCurveToPoint:CGPointMake(22, 13) controlPoint1:CGPointMake(14, 9) controlPoint2:CGPointMake(22, 8)];
		[flag addCurveToPoint:CGPointMake(13, 10) controlPoint1:CGPointMake(19, 10) controlPoint2:CGPointMake(15, 11)];
		[flag closePath];
		[flag fill];
	}];
}

+ (UIImage *)settingsIcon {
	return [self tabIcon:^{
		CGPoint c = CGPointMake(14, 14);
		UIBezierPath *gear = [UIBezierPath bezierPath];
		int teeth = 8;
		for (int i = 0; i < teeth * 4; i++) {
			CGFloat angle = (CGFloat)(i * M_PI * 2 / (teeth * 4));
			CGFloat r = (i % 4 == 0 || i % 4 == 1) ? 11 : 8.5;
			CGPoint p = CGPointMake(c.x + r * cos(angle), c.y + r * sin(angle));
			if (i == 0) [gear moveToPoint:p]; else [gear addLineToPoint:p];
		}
		[gear closePath];
		gear.lineWidth = 1.5;
		gear.lineJoinStyle = kCGLineJoinRound;
		[gear stroke];
		UIBezierPath *hole = [UIBezierPath bezierPathWithOvalInRect:CGRectMake(10, 10, 8, 8)];
		hole.lineWidth = 1.5;
		[hole stroke];
	}];
}

+ (UIImage *)playIconOfSize:(CGFloat)size {
	return [self iconOfSize:CGSizeMake(size, size) drawing:^(CGRect b) {
		UIBezierPath *path = [UIBezierPath bezierPath];
		[path moveToPoint:CGPointMake(b.size.width * 0.18, 0)];
		[path addLineToPoint:CGPointMake(b.size.width * 0.95, b.size.height / 2)];
		[path addLineToPoint:CGPointMake(b.size.width * 0.18, b.size.height)];
		[path closePath];
		[path fill];
	}];
}

+ (UIImage *)pauseIconOfSize:(CGFloat)size {
	return [self iconOfSize:CGSizeMake(size, size) drawing:^(CGRect b) {
		CGFloat w = b.size.width * 0.28;
		[[UIBezierPath bezierPathWithRect:CGRectMake(b.size.width * 0.14, 0, w, b.size.height)] fill];
		[[UIBezierPath bezierPathWithRect:CGRectMake(b.size.width * 0.86 - w, 0, w, b.size.height)] fill];
	}];
}

+ (UIImage *)skipIconOfSize:(CGFloat)size forward:(BOOL)forward {
	return [self iconOfSize:CGSizeMake(size * 1.5, size) drawing:^(CGRect b) {
		CGFloat h = b.size.height, half = b.size.width / 2;
		for (int i = 0; i < 2; i++) {
			CGFloat x0 = i * half;
			UIBezierPath *path = [UIBezierPath bezierPath];
			if (forward) {
				[path moveToPoint:CGPointMake(x0, h * 0.1)];
				[path addLineToPoint:CGPointMake(x0 + half, h / 2)];
				[path addLineToPoint:CGPointMake(x0, h * 0.9)];
			} else {
				[path moveToPoint:CGPointMake(x0 + half, h * 0.1)];
				[path addLineToPoint:CGPointMake(x0, h / 2)];
				[path addLineToPoint:CGPointMake(x0 + half, h * 0.9)];
			}
			[path closePath];
			[path fill];
		}
	}];
}

+ (UIImage *)nextIconOfSize:(CGFloat)size { return [self skipIconOfSize:size forward:YES]; }
+ (UIImage *)previousIconOfSize:(CGFloat)size { return [self skipIconOfSize:size forward:NO]; }

+ (UIImage *)placeholderArtworkOfSize:(CGFloat)size {
	UIGraphicsBeginImageContextWithOptions(CGSizeMake(size, size), YES, 0);
	[[PFTheme placeholderBackgroundColor] set];
	UIRectFill(CGRectMake(0, 0, size, size));
	UIImage *note = [self songsIcon];
	CGFloat noteSize = size * 0.45;
	CGRect rect = CGRectMake((size - noteSize) / 2, (size - noteSize) / 2, noteSize, noteSize);
	CGContextRef ctx = UIGraphicsGetCurrentContext();
	CGContextSaveGState(ctx);
	// CGImage masks draw flipped relative to UIKit, so flip around the note's rect.
	CGContextTranslateCTM(ctx, 0, size);
	CGContextScaleCTM(ctx, 1, -1);
	CGContextClipToMask(ctx, rect, note.CGImage);
	CGContextSetFillColorWithColor(ctx, [PFTheme placeholderForegroundColor].CGColor);
	CGContextFillRect(ctx, rect);
	CGContextRestoreGState(ctx);
	UIImage *image = UIGraphicsGetImageFromCurrentImageContext();
	UIGraphicsEndImageContext();
	return image;
}

@end
