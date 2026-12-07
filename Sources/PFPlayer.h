#import <Foundation/Foundation.h>
#import <CoreMedia/CoreMedia.h>

extern NSString *const PFPlayerStateDidChangeNotification;   // play/pause, track change, queue change
extern NSString *const PFPlayerPlaybackFailedNotification;   // userInfo[@"error"] is the NSError

typedef NS_ENUM(NSInteger, PFRepeatMode) {
	PFRepeatModeOff,
	PFRepeatModeAll,
	PFRepeatModeOne,
};

// Owns the play queue and AVPlayer. Keeps the lock screen and Jellyfin's
// playback reporting in sync.
@interface PFPlayer : NSObject
@property (nonatomic, copy, readonly) NSArray *queue;          // items in play order
@property (nonatomic, readonly) NSInteger currentIndex;        // -1 when nothing is loaded
@property (nonatomic, readonly) NSDictionary *currentItem;
@property (nonatomic, readonly) BOOL isPlaying;
@property (nonatomic, readonly) NSTimeInterval currentTime;
@property (nonatomic, readonly) NSTimeInterval duration;
@property (nonatomic, readonly) BOOL shuffle;
@property (nonatomic) PFRepeatMode repeatMode;

+ (instancetype)sharedPlayer;

- (void)playItems:(NSArray *)items startingAtIndex:(NSInteger)index;
- (void)playItemsShuffled:(NSArray *)items;
- (void)togglePlayPause;
- (void)play;
- (void)pause;
- (void)next;
- (void)previous;
- (void)seekToTime:(NSTimeInterval)time;
- (void)setShuffle:(BOOL)shuffle;
- (void)stop;
@end
