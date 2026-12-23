// Montex DOOM — Objective-C++ bridge.
#import "MXEngineBridge.h"
#import <AVFoundation/AVFoundation.h>
#import <QuartzCore/QuartzCore.h>
#include <unistd.h>
#include <vector>
#include "montex_engine.h"

@interface MXEngineBridge ()
@property (nonatomic, strong) AVAudioEngine *audioEngine;
@property (nonatomic, strong) AVAudioSourceNode *sourceNode;
@property (nonatomic, strong) NSFileHandle *logReader;
@property (nonatomic, strong) NSMutableData *logBuffer;
@property (nonatomic, assign) int originalStderr;
@property (nonatomic, assign) BOOL hasStarted;
@end

@implementation MXEngineBridge

+ (MXEngineBridge *)shared
{
    static MXEngineBridge *instance;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ instance = [[MXEngineBridge alloc] init]; });
    return instance;
}

- (instancetype)init
{
    if ((self = [super init])) {
        _logBuffer = [NSMutableData data];
        _originalStderr = -1;

        [self captureStandardStreams];

        [[NSNotificationCenter defaultCenter] addObserver:self
                                                 selector:@selector(audioInterrupted:)
                                                     name:AVAudioSessionInterruptionNotification
                                                   object:nil];
    }
    return self;
}

// MARK: - Logs

- (void)captureStandardStreams
{
    int fds[2];
    if (pipe(fds) != 0) return;

    self.originalStderr = dup(STDERR_FILENO);

    setvbuf(stdout, NULL, _IOLBF, 0);
    setvbuf(stderr, NULL, _IONBF, 0);

    dup2(fds[1], STDOUT_FILENO);
    dup2(fds[1], STDERR_FILENO);
    close(fds[1]);

    self.logReader = [[NSFileHandle alloc] initWithFileDescriptor:fds[0]
                                                   closeOnDealloc:YES];

    __weak MXEngineBridge *weakSelf = self;

    self.logReader.readabilityHandler = ^(NSFileHandle *handle) {
        NSData *data = handle.availableData;

        MXEngineBridge *strongSelf = weakSelf;

        if (!strongSelf || data.length == 0) return;

        if (strongSelf.originalStderr >= 0) {
            write(strongSelf.originalStderr, data.bytes, data.length);
        }

        [strongSelf consumeLogData:data];
    };
}

- (void)consumeLogData:(NSData *)data
{
    NSMutableArray<NSString *> *lines = [NSMutableArray array];

    @synchronized (self.logBuffer) {
        [self.logBuffer appendData:data];

        const char *bytes = (const char *)self.logBuffer.bytes;
        NSUInteger start = 0;

        for (NSUInteger i = 0; i < self.logBuffer.length; i++) {
            if (bytes[i] == '\n') {
                NSString *line =
                    [[NSString alloc] initWithBytes:bytes + start
                                             length:i - start
                                           encoding:NSUTF8StringEncoding]
                    ?: [[NSString alloc] initWithBytes:bytes + start
                                                length:i - start
                                              encoding:NSISOLatin1StringEncoding];

                NSString *trimmed =
                    [line stringByTrimmingCharactersInSet:
                     NSCharacterSet.whitespaceCharacterSet];

                if (trimmed.length > 0) {
                    [lines addObject:trimmed];
                }

                start = i + 1;
            }
        }

        [self.logBuffer replaceBytesInRange:NSMakeRange(0, start)
                                  withBytes:NULL
                                     length:0];
    }

    if (lines.count == 0) return;

    dispatch_async(dispatch_get_main_queue(), ^{
        for (NSString *line in lines) {
            if (self.logHandler) {
                self.logHandler(line);
            }
        }
    });
}

- (void)log:(NSString *)message
{
    printf("Montex: %s\n", message.UTF8String);
}

// MARK: - Engine

- (MXState)state
{
    return (MXState)MX_GetState();
}

- (NSString *)lastError
{
    return [NSString stringWithUTF8String:MX_LastError()] ?: @"";
}

- (BOOL)menuActive
{
    return MX_MenuActive() != 0;
}

- (BOOL)startWithWADPath:(NSString *)path
                modPath:(NSString *)modPath
                episode:(NSInteger)episode
              mapNumber:(NSInteger)mapNumber
               dataPath:(NSString *)dataPath
                  error:(NSError **)error
{
    if (self.hasStarted) {
        if (error) {
            *error = [NSError errorWithDomain:@"MontexDOOM"
                                         code:1
                                     userInfo:@{
                NSLocalizedDescriptionKey:
                    @"Движок уже запущен в этом процессе."
            }];
        }

        return NO;
    }


    NSError *audioError = nil;

    if (![self startAudio:&audioError]) {
        [self log:[NSString stringWithFormat:
                   @"audio unavailable: %@",
                   audioError.localizedDescription]];
    }

    if (!MX_Start(
        path.fileSystemRepresentation,
        dataPath.fileSystemRepresentation,
        modPath ? modPath.fileSystemRepresentation : NULL,
        (int)episode,
        (int)mapNumber
    )) {
        if (error) {
            *error = [NSError errorWithDomain:@"MontexDOOM"
                                         code:2
                                     userInfo:@{
                NSLocalizedDescriptionKey: self.lastError
            }];
        }

        return NO;
    }

    self.hasStarted = YES;
    return YES;
}

- (void)pause
{
    if (!self.hasStarted) return;

    MX_SetMove(0, 0);
    MX_SetLook(0);
    MX_SetPaused(1);

    [self.audioEngine pause];
    [self log:@"paused"];
}

- (void)resume
{
    if (!self.hasStarted) return;

    NSError *audioError = nil;

    if (![self startAudio:&audioError]) {
        [self log:[NSString stringWithFormat:
                   @"audio resume failed: %@",
                   audioError.localizedDescription]];
    }

    MX_SetPaused(0);
    [self log:@"resumed"];
}

- (void)setMoveX:(float)x y:(float)y
{
    MX_SetMove(x, y);
}

- (void)setLookX:(float)x
{
    MX_SetLook(x);
}

- (void)sendKey:(MXKey)key pressed:(BOOL)pressed
{
    MX_Key(key, pressed ? 1 : 0);
}

// MARK: - Audio

- (BOOL)startAudio:(NSError **)error
{
    AVAudioSession *session = AVAudioSession.sharedInstance;

    if (![session setCategory:AVAudioSessionCategoryPlayback error:error]) {
        return NO;
    }

    if (![session setActive:YES error:error]) {
        return NO;
    }

    if (!self.audioEngine) {
        AVAudioEngine *engine = [[AVAudioEngine alloc] init];

        double rate =
            [engine.outputNode outputFormatForBus:0].sampleRate;

        if (rate <= 0) rate = 44100;

        AVAudioFormat *format =
            [[AVAudioFormat alloc] initStandardFormatWithSampleRate:rate
                                                           channels:2];

        AVAudioSourceNode *node =
            [[AVAudioSourceNode alloc] initWithFormat:format
                                          renderBlock:
             ^OSStatus(
                BOOL *isSilence,
                const AudioTimeStamp *timestamp,
                AVAudioFrameCount frameCount,
                AudioBufferList *out
             ) {
                if (out->mNumberBuffers < 2) {
                    *isSilence = YES;
                    return noErr;
                }

                MX_AudioRender(
                    (float *)out->mBuffers[0].mData,
                    (float *)out->mBuffers[1].mData,
                    (int)frameCount,
                    rate
                );

                return noErr;
            }];

        [engine attachNode:node];
        [engine connect:node to:engine.mainMixerNode format:format];

        self.audioEngine = engine;
        self.sourceNode = node;

        [self log:[NSString stringWithFormat:
                   @"audio output %.0f Hz stereo",
                   rate]];
    }

    if (!self.audioEngine.isRunning) {
        [self.audioEngine prepare];

        if (![self.audioEngine startAndReturnError:error]) {
            return NO;
        }
    }

    return YES;
}

- (void)audioInterrupted:(NSNotification *)note
{
    NSUInteger type =
        [note.userInfo[AVAudioSessionInterruptionTypeKey]
         unsignedIntegerValue];

    if (type == AVAudioSessionInterruptionTypeEnded &&
        self.hasStarted &&
        self.state == MXStateRunning) {
        [self startAudio:nil];
    }
}

@end

// MARK: - Render view

@implementation MXRenderView {
    CADisplayLink *_link;
    std::vector<uint32_t> _pixels;
    uint32_t _seq;
    CGColorSpaceRef _colorSpace;

    CFTimeInterval _fpsWindowStart;
    NSUInteger _fpsFrameCount;
}

- (instancetype)initWithFrame:(CGRect)frame
{
    if ((self = [super initWithFrame:frame])) {
        self.backgroundColor = UIColor.blackColor;
        self.layer.magnificationFilter = kCAFilterNearest;
        self.layer.contentsGravity = kCAGravityResize;
        self.userInteractionEnabled = NO;

        _pixels.resize(
            (size_t)MX_FrameWidth() * MX_FrameHeight()
        );

        _colorSpace = CGColorSpaceCreateDeviceRGB();

        _seq = 0;
        _fpsWindowStart = 0;
        _fpsFrameCount = 0;
    }

    return self;
}

- (void)dealloc
{
    [_link invalidate];

    if (_colorSpace) {
        CGColorSpaceRelease(_colorSpace);
    }
}

- (void)didMoveToWindow
{
    [super didMoveToWindow];

    [_link invalidate];
    _link = nil;

    _fpsWindowStart = 0;
    _fpsFrameCount = 0;

    if (self.window) {
        _link =
            [CADisplayLink displayLinkWithTarget:self
                                         selector:@selector(tick)];

        if (@available(iOS 15.0, *)) {
            _link.preferredFrameRateRange =
                CAFrameRateRangeMake(30, 60, 60);
        }

        [_link addToRunLoop:NSRunLoop.mainRunLoop
                    forMode:NSRunLoopCommonModes];
    }
}

- (void)tick
{
    BOOL hasNewFrame = MX_CopyFrame(_pixels.data(), &_seq);

    CFTimeInterval now = CACurrentMediaTime();

    if (_fpsWindowStart <= 0) {
        _fpsWindowStart = now;
    }

    if (hasNewFrame) {
        _fpsFrameCount++;
    }

    CFTimeInterval elapsed = now - _fpsWindowStart;

    if (elapsed >= 0.5) {
        NSInteger fps =
            (NSInteger)((double)_fpsFrameCount / elapsed + 0.5);

        _fpsFrameCount = 0;
        _fpsWindowStart = now;

        if (self.fpsHandler) {
            self.fpsHandler(fps);
        }
    }

    if (!hasNewFrame) return;

    const int w = MX_FrameWidth();
    const int h = MX_FrameHeight();

    CFDataRef data =
        CFDataCreate(
            NULL,
            (const UInt8 *)_pixels.data(),
            (CFIndex)_pixels.size() * 4
        );

    CGDataProviderRef provider =
        CGDataProviderCreateWithCFData(data);

    // 0x00RRGGBB words in little-endian memory = BGRX bytes.
    CGImageRef image =
        CGImageCreate(
            w,
            h,
            8,
            32,
            w * 4,
            _colorSpace,
            kCGBitmapByteOrder32Little | kCGImageAlphaNoneSkipFirst,
            provider,
            NULL,
            false,
            kCGRenderingIntentDefault
        );

    [CATransaction begin];
    [CATransaction setDisableActions:YES];

    self.layer.contents = (__bridge id)image;

    [CATransaction commit];

    CGImageRelease(image);
    CGDataProviderRelease(provider);
    CFRelease(data);
}

@end