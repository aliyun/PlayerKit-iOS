//
//  AliPlayerController.m
//  AliPlayerKit
//
//  Created by keria on 2024/10/27.
//  Copyright © 2024 Alibaba Cloud. All rights reserved.
//

#import "AliPlayerController.h"
#import "AliPlayerController+Private.h"
#import "AliPlayerModel.h"
#import "AliPlayerKit.h"
#import "AliPlayerView.h"
#import "DefaultLifecycleStrategy.h"
#import "FullscreenTransition.h"
#import "PlayerLifecycleStrategy.h"
#import "GlobalManager.h"
#import "PlayerNotificationDispatcher.h"
#import "PlayerStateStore.h"
#import "PlayerStateStore+Private.h"
#import "PlayerViewState.h"
#import "TrackQuality.h"
#import "StrategyManager.h"
#import "StrategyRegistry.h"
#import "VideoSource.h"
#import "Log.h"

@interface AliPlayerController ()

@property (nonatomic, strong, readwrite, nullable) AliPlayerModel *playerModel;
@property (nonatomic, strong, readwrite) id<PlayerLifecycleStrategy> lifecycleStrategy;
@property (nonatomic, strong, nullable) id<MediaPlayer> mediaPlayer;
@property (nonatomic, copy, nullable) NSString *currentUniqueId;
@property (nonatomic, assign) BOOL wasPlayingBeforePause;
@property (nonatomic, strong) PlayerNotificationDispatcher *notificationDispatcher;
@property (nonatomic, strong, readwrite) StrategyManager *strategyManager;
@property (nonatomic, weak, nullable) AliPlayerView *playerView;
@property (nonatomic, assign) BOOL lifecycleObserversRegistered;
@property (nonatomic, assign) NSUInteger fullscreenRequestGeneration;

@end

@implementation AliPlayerController

@synthesize playerView = _playerView;

#pragma mark - Lifecycle

- (instancetype)init {
    return [self initWithLifecycleStrategy:[[DefaultLifecycleStrategy alloc] init]];
}

- (instancetype)initWithLifecycleStrategy:(id<PlayerLifecycleStrategy>)strategy {
    self = [super init];
    if (self) {
        // 防护：确保 SDK 全局初始化已执行，即使客户未调用 AliPlayerKit.setup
        [GlobalManager setup];

        _lifecycleStrategy = strategy;
        [_lifecycleStrategy setupWithFactory:[AliPlayerKit playerFactory]];

        _wasPlayingBeforePause = NO;
        _autoLifecycleManagement = YES;
        _lifecycleObserversRegistered = NO;
        _notificationDispatcher = [[PlayerNotificationDispatcher alloc] init];
        _strategyManager = [[StrategyManager alloc] init];
        [[StrategyRegistry sharedRegistry] applyToManager:_strategyManager];

        SLOGI(@"[LC][init] ~~~ <%@: %p>", NSStringFromClass([self class]), self);
    }
    return self;
}

- (void)dealloc {
    [self destroy];

    SLOGI(@"[LC][dealloc] ~~~ <%@: %p>", NSStringFromClass([self class]), self);
}

#pragma mark - Public Methods

// 将 currentPosition 委托给底层媒体播放器
- (NSInteger)currentPosition {
    return self.mediaPlayer ? self.mediaPlayer.currentPosition : 0;
}

- (PlayerState)playerState {
    return self.stateStore.playState;
}

// 将 duration 委托给底层媒体播放器
- (NSInteger)duration {
    return self.mediaPlayer ? self.mediaPlayer.duration : 0;
}

// 将 stateStore 转发给底层媒体播放器
- (PlayerStateStore *)stateStore {
    return self.mediaPlayer.stateStore;
}

- (void)configure:(AliPlayerModel *)model {
    // 判断是否为重新配置（切换视频源）
    BOOL isReconfigure = (self.mediaPlayer != nil);

    // 回收已有播放器（非强制，由策略决定销毁或复用）
    if (self.mediaPlayer) {
        self.mediaPlayer.notificationDispatcher = nil;
        id<PlayerLifecycleStrategy> strategy = self.lifecycleStrategy;
        if (self.currentUniqueId && strategy && [strategy respondsToSelector:@selector(recyclePlayer:uniqueId:force:)]) {
            [strategy recyclePlayer:self.mediaPlayer uniqueId:self.currentUniqueId force:NO];
        } else if (strategy) {
            [strategy recyclePlayer:self.mediaPlayer force:NO];
        }
        self.mediaPlayer = nil;
    }

    self.playerModel = model;

    // 章节数据统一收敛到 controller（model.chapters 仅作为配置入口）：
    // 重新配置时即使内容相同也会广播，确保已挂载的 UI 随数据源切换刷新
    self.chapters = model.chapters;

    // 通过生命周期策略获取播放器（可能是新建或复用的实例）
    id<PlayerLifecycleStrategy> strategy = self.lifecycleStrategy;
    NSString *uniqueId = model.videoSource.uniqueId;
    if (uniqueId && strategy && [strategy respondsToSelector:@selector(acquirePlayerWithUniqueId:)]) {
        self.mediaPlayer = [strategy acquirePlayerWithUniqueId:uniqueId];
    } else if (strategy) {
        self.mediaPlayer = [strategy acquirePlayer];
    }
    self.currentUniqueId = uniqueId;

    // 设置事件分发器，确保在 prepare 之前不会错过早期事件
    self.notificationDispatcher.playerId = self.mediaPlayer.playerId;
    self.mediaPlayer.notificationDispatcher = self.notificationDispatcher;

    // 设置数据源
    [self.mediaPlayer setDataSource:model];

    // 在 prepare 前触发实例级自定义配置回调
    if (model.onPlayerConfigBlock) {
        model.onPlayerConfigBlock(self.mediaPlayer);
    }

    // 策略系统生命周期（必须在 prepare 之前启动，否则会错过 PlayerStatePreparing 事件）
    if (isReconfigure) {
        [self.strategyManager resetWithPlayerModel:model];
    } else {
        [self.strategyManager startWithController:self playerModel:model];
    }

    [self.mediaPlayer prepare];

    [self registerLifecycleObserversIfNeeded];
}

- (void)bindRenderView:(UIView *)renderView {
    if (self.mediaPlayer) {
        self.mediaPlayer.playerView = renderView;
    }
}

- (void)play {
    if (!self.mediaPlayer) return;
    [self.mediaPlayer start];
}

- (void)pause {
    if (!self.mediaPlayer) return;
    [self.mediaPlayer pause];
}

- (void)seekTo:(NSInteger)position {
    // 场景门卫：直播/受限播放场景禁止 Seek，直接拦截，不透传至底层播放器。
    if ([self isSeekDisabledScene]) {
        SLOGW(@"[LC][seekTo] Seek is disabled in current scene (type=%ld), "
              "ignored, position=%ldms",
              (long)self.playerModel.sceneType, (long)position);
        return;
    }

    if (!self.mediaPlayer) return;
    [self.mediaPlayer seekTo:position];
}

// 禁止 Seek 的场景：直播（无固定时长）与受限播放（只读防拖动）。
- (BOOL)isSeekDisabledScene {
    SceneType sceneType = self.playerModel.sceneType;
    return sceneType == SceneTypeLive || sceneType == SceneTypeRestricted;
}

- (void)setRate:(float)rate {
    if (!self.mediaPlayer) return;
    [self.mediaPlayer setSpeed:rate];
}

- (void)setLoop:(BOOL)loop {
    if (!self.mediaPlayer) return;
    [self.mediaPlayer setLoop:loop];
}

- (void)setMuted:(BOOL)muted {
    if (!self.mediaPlayer) return;
    [self.mediaPlayer setMuted:muted];
}

- (void)setMirrorMode:(MirrorMode)mirrorMode {
    if (!self.mediaPlayer) return;
    [self.mediaPlayer setMirrorMode:mirrorMode];
}

- (void)setScaleMode:(ScaleMode)scaleMode {
    if (!self.mediaPlayer) return;
    [self.mediaPlayer setScaleMode:scaleMode];
}

- (void)setRotateMode:(RotateMode)rotateMode {
    if (!self.mediaPlayer) return;
    [self.mediaPlayer setRotateMode:rotateMode];
}

- (void)setControlsVisible:(BOOL)visible {
    if (!visible && self.controlsVisibilityLocked) {
        return;
    }
    if (self.playerView.viewState.controlsVisible == visible) {
        return;
    }
    [self.playerView.viewState updateControlsVisible:visible];
    [self.notificationDispatcher notifyObservers:^(id<PlayerNotificationDelegate> observer) {
        if (observer && [observer respondsToSelector:@selector(playerDidChangeControlsVisible:)]) {
            [observer playerDidChangeControlsVisible:visible];
        }
    }];
}

#pragma mark - Chapters

// 章节数据唯一存储点：仅落值并广播，不做加锁。
// 章节数据的加载时机由业务方管理，同步 / 异步写入均可；多线程写入的线程安全由调用方保证。
- (void)setChapters:(nullable NSArray<ChapterInfo *> *)chapters {
    _chapters = [chapters copy];

    [self.notificationDispatcher dispatchDidUpdateChapters];
}

#pragma mark - Fullscreen

- (void)setPlayerView:(nullable AliPlayerView *)playerView {
    if (_playerView == playerView) return;
    _playerView = playerView;
    // 绑定变化使旧全屏回调失效，包括同一视图解绑后重新挂载。
    self.fullscreenRequestGeneration++;
}

- (void)setFullscreen:(BOOL)fullscreen {
    [self setFullscreen:fullscreen animated:YES];
}

- (void)setFullscreen:(BOOL)fullscreen animated:(BOOL)animated {
    // 状态相同则直接返回，避免重复过渡
    if (self.playerView.viewState.isFullscreen == fullscreen) {
        return;
    }

    NSUInteger requestGeneration = ++self.fullscreenRequestGeneration;
    // 状态先更新，保证 UI 层及记录者可立即读取最新全屏状态
    [self.playerView.viewState updateFullscreen:fullscreen];

    AliPlayerView *playerView = self.playerView;
    id<FullscreenTransition> transition = playerView.fullscreenTransition;

    // 未关联 view 或过渡实现不可用时，仅更新状态并分发通知
    if (!playerView || !transition) {
        [self.notificationDispatcher dispatchFullscreenChanged:fullscreen];
        return;
    }

    // 过渡可拒绝请求；仅由仍匹配视图与过渡实例的当前请求同步实际状态。
    __weak typeof(self) weakSelf = self;
    __weak AliPlayerView *weakPlayerView = playerView;
    __weak id<FullscreenTransition> weakTransition = transition;
    void (^completion)(void) = ^{
        __strong typeof(weakSelf) strongSelf = weakSelf;
        AliPlayerView *requestedView = weakPlayerView;
        id<FullscreenTransition> completedTransition = weakTransition;
        if (!strongSelf || !requestedView || !completedTransition ||
            strongSelf.fullscreenRequestGeneration != requestGeneration ||
            strongSelf.playerView != requestedView ||
            requestedView.fullscreenTransition != completedTransition) {
            return;
        }
        BOOL actualFullscreen = completedTransition.isInFullscreen;
        [requestedView.viewState updateFullscreen:actualFullscreen];
        [strongSelf.notificationDispatcher dispatchFullscreenChanged:actualFullscreen];
    };

    if (fullscreen) {
        [transition enterFullscreenWithPlayerView:playerView
                                         animated:animated
                                       completion:completion];
    } else if (transition.isInFullscreen) {
        [transition exitFullscreenWithPlayerView:playerView
                                        animated:animated
                                      completion:completion];
    } else {
        // 旋转全屏模式（未走窗口迁移）：请求转回竖屏，布局状态由视图随旋转同步回落
        [self requestPortraitOrientationForView:playerView];
        [self.notificationDispatcher dispatchFullscreenChanged:NO];
    }
}

- (void)dispatchFullscreenChanged:(BOOL)isFullscreen {
    [self.notificationDispatcher dispatchFullscreenChanged:isFullscreen];
}

// 旋转全屏退出时把界面转回竖屏，方向控制权交还宿主
- (void)requestPortraitOrientationForView:(UIView *)view {
#if __IPHONE_OS_VERSION_MAX_ALLOWED >= 160000
    if (@available(iOS 16.0, *)) {
        UIWindowScene *scene = view.window.windowScene;
        if (scene) {
            UIWindowSceneGeometryPreferencesIOS *prefs = [[UIWindowSceneGeometryPreferencesIOS alloc]
                initWithInterfaceOrientations:UIInterfaceOrientationMaskPortrait];
            [scene requestGeometryUpdateWithPreferences:prefs errorHandler:nil];
            return;
        }
    }
#endif
    [[UIDevice currentDevice] setValue:@(UIInterfaceOrientationPortrait) forKey:@"orientation"];
    [UIViewController attemptRotationToDeviceOrientation];
}

- (void)selectTrack:(TrackQuality *)quality {
    if (!self.mediaPlayer) return;
    [self.mediaPlayer selectTrack:quality];
}

- (void)snapshot {
    if (!self.mediaPlayer) return;
    [self.mediaPlayer snapshot];
}

- (void)setThumbnailUrl:(NSString *)url {
    if (!self.mediaPlayer) return;
    [self.mediaPlayer setThumbnailUrl:url];
}

- (void)requestThumbnailAtPosition:(int64_t)positionMs {
    if (!self.mediaPlayer) return;
    [self.mediaPlayer requestThumbnailAtPosition:positionMs];
}

- (void)toggle {
    if (!self.mediaPlayer) return;
    [self.mediaPlayer toggle];
}

- (void)replay {
    if (!self.mediaPlayer) return;
    [self.mediaPlayer replay];
}

- (void)stop {
    if (!self.mediaPlayer) return;
    [self.mediaPlayer stop];
}

- (void)onResume {
    if (self.wasPlayingBeforePause) {
        [self play];
    }
    self.wasPlayingBeforePause = NO;
}

- (void)onPause {
    if (self.mediaPlayer && self.mediaPlayer.state == PlayerStatePlaying) {
        self.wasPlayingBeforePause = YES;
        [self pause];
    } else {
        self.wasPlayingBeforePause = NO;
    }
}

- (void)destroy {
    // 根据 playerView 生命周期自动解绑，确保 slot 插槽系统正确清理。
    // 即使外部未主动调用 detach，内部也会回收渲染视图等相关资源。
    [self.playerView detach];

    [self unregisterLifecycleObservers];
    [self.strategyManager destroy];

    if (self.mediaPlayer) {
        // 与 configure: 中回收旧 player 前的处理保持一致：先解绑 dispatcher，避免被回收/复用的 player 仍持有当前 controller 的 dispatcher
        self.mediaPlayer.notificationDispatcher = nil;
        id<PlayerLifecycleStrategy> strategy = self.lifecycleStrategy;
        if (self.currentUniqueId && strategy && [strategy respondsToSelector:@selector(recyclePlayer:uniqueId:force:)]) {
            [strategy recyclePlayer:self.mediaPlayer uniqueId:self.currentUniqueId force:YES];
        } else if (strategy) {
            [strategy recyclePlayer:self.mediaPlayer force:YES];
        }
        self.mediaPlayer = nil;
        self.currentUniqueId = nil;
    }
    self.playerModel = nil;
    self.wasPlayingBeforePause = NO;
    // 章节数据随控制器销毁清空：此处不补发广播（异步派发会丢失），
    // 章节 UI 由各 slot 在 onDetach 时主动清理
    _chapters = nil;
    [self.notificationDispatcher removeAllObservers];
}

#pragma mark - Auto Lifecycle Management

- (void)setAutoLifecycleManagement:(BOOL)autoLifecycleManagement {
    if (_autoLifecycleManagement == autoLifecycleManagement) return;
    _autoLifecycleManagement = autoLifecycleManagement;

    if (autoLifecycleManagement) {
        [self registerLifecycleObserversIfNeeded];
    } else {
        [self unregisterLifecycleObservers];
    }
}

- (void)registerLifecycleObserversIfNeeded {
    if (!self.autoLifecycleManagement || self.lifecycleObserversRegistered) return;

    NSNotificationCenter *center = [NSNotificationCenter defaultCenter];
    [center addObserver:self
               selector:@selector(applicationWillResignActive:)
                   name:UIApplicationWillResignActiveNotification
                 object:nil];
    [center addObserver:self
               selector:@selector(applicationDidBecomeActive:)
                   name:UIApplicationDidBecomeActiveNotification
                 object:nil];
    self.lifecycleObserversRegistered = YES;
}

- (void)unregisterLifecycleObservers {
    if (!self.lifecycleObserversRegistered) return;

    NSNotificationCenter *center = [NSNotificationCenter defaultCenter];
    [center removeObserver:self
                      name:UIApplicationWillResignActiveNotification
                    object:nil];
    [center removeObserver:self
                      name:UIApplicationDidBecomeActiveNotification
                    object:nil];
    self.lifecycleObserversRegistered = NO;
}

- (void)applicationWillResignActive:(NSNotification *)notification {
    [self onPause];
}

- (void)applicationDidBecomeActive:(NSNotification *)notification {
    [self onResume];
}

#pragma mark - Notification

- (void)addNotificationDelegate:(id<PlayerNotificationDelegate>)delegate {
    [self.notificationDispatcher addObserver:delegate];
}

- (void)removeNotificationDelegate:(id<PlayerNotificationDelegate>)delegate {
    [self.notificationDispatcher removeObserver:delegate];
}

@end
