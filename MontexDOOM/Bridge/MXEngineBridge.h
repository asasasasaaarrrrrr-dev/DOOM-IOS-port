// Montex DOOM — Objective-C++ bridge between SwiftUI and the C engine.
#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, MXState) {
    MXStateIdle = 0,
    MXStateStarting = 1,
    MXStateRunning = 2,
    MXStatePaused = 3,
    MXStateStopped = 4,
    MXStateError = 5,
};

typedef NS_ENUM(uint8_t, MXKey) {
    MXKeyFire = 0xa3,
    MXKeyUse = 0xa2,
    MXKeyEnter = 13,
    MXKeyEscape = 27,
    MXKeyMap = 9,
    MXKeyNextWeapon = 0x80 + 0x52,
    MXKeyYes = 'y',
    MXKeyNo = 'n',
};

@interface MXEngineBridge : NSObject

@property (class, readonly, strong) MXEngineBridge *shared;

/// Receives every engine/bridge log line on the main thread.
@property (nonatomic, copy, nullable) void (^logHandler)(NSString *line);

@property (nonatomic, readonly) MXState state;
@property (nonatomic, readonly) NSString *lastError;
@property (nonatomic, readonly) BOOL menuActive;
@property (nonatomic, readonly) BOOL hasStarted;

- (BOOL)startWithWADPath:(NSString *)path
                modPath:(nullable NSString *)modPath
                episode:(NSInteger)episode
              mapNumber:(NSInteger)mapNumber
               dataPath:(NSString *)dataPath
                  error:(NSError **)error;
- (void)pause;
- (void)resume;

- (void)setMoveX:(float)x y:(float)y;
- (void)setLookX:(float)x;
- (void)sendKey:(MXKey)key pressed:(BOOL)pressed;

- (void)log:(NSString *)message;

@end

/// UIView that shows the engine framebuffer.
@interface MXRenderView : UIView

/// FPS calculated from newly received engine frames.
@property (nonatomic, copy, nullable) void (^fpsHandler)(NSInteger fps);

@end

NS_ASSUME_NONNULL_END