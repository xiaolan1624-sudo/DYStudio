#import "DYSPlayback.h"
#import "../Core/DYSModuleRegistry.h"
#import "../Core/DYSSettings.h"
#import "../Core/DYSSwizzle.h"
#import "../Core/DYSUtils.h"
#import "../UI/DYSTheme.h"
#import <objc/message.h>

static IMP gOrigPlayerDidFinish;
static IMP gOrigSetPlaybackRate;
static IMP gOrigHideProgressSlider;
static IMP gOrigLikeAction;
static IMP gOrigFollowAction;

static BOOL gAutoNext;
static double gDefaultSpeed;
static double gLongPressSpeed;
static BOOL gPauseOnComment;
static BOOL gShowTimeIP;
static BOOL gConfirmLike;
static BOOL gConfirmFollow;
static BOOL gAlwaysProgress;

static void DYSRefreshPlaybackFlags(void) {
    gAutoNext       = [DYSSettings boolForKey:DYSKeyPlayAutoNext default:NO];
    gDefaultSpeed   = [DYSSettings doubleForKey:DYSKeyPlayDefaultSpeed default:1.0];
    gLongPressSpeed = [DYSSettings doubleForKey:DYSKeyPlayLongPressSpeed default:2.0];
    gPauseOnComment = [DYSSettings boolForKey:DYSKeyPlayPauseOnComment default:NO];
    gShowTimeIP     = [DYSSettings boolForKey:DYSKeyPlayShowTimeIP default:YES];
    gConfirmLike    = [DYSSettings boolForKey:DYSKeyPlayConfirmLike default:NO];
    gConfirmFollow  = [DYSSettings boolForKey:DYSKeyPlayConfirmFollow default:NO];
    gAlwaysProgress = [DYSSettings boolForKey:DYSKeyPlayAlwaysProgress default:YES];
}

// 自动连播：播放结束尝试触发下一条
static void DYSHookPlayerDidFinish(id self, SEL _cmd, id player) {
    if (gOrigPlayerDidFinish) ((void (*)(id, SEL, id))gOrigPlayerDidFinish)(self, _cmd, player);
    if (!gAutoNext) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        for (NSString *selName in @[@"scrollToNextVideo", @"playNextVideo", @"autoPlayNext"]) {
            SEL s = NSSelectorFromString(selName);
            if ([self respondsToSelector:s]) {
                ((void (*)(id, SEL))objc_msgSend)(self, s);
                return;
            }
        }
    });
}

// 默认倍速 & 长按倍速
static void DYSHookSetPlaybackRate(id self, SEL _cmd, float rate) {
    float finalRate = rate;
    if (fabsf(rate - 1.0f) < 0.05f && gDefaultSpeed > 1.01) {
        finalRate = (float)gDefaultSpeed;
    } else if (fabsf(rate - 2.0f) < 0.05f && fabs(gLongPressSpeed - 2.0) > 0.05) {
        finalRate = (float)gLongPressSpeed;
    }
    if (gOrigSetPlaybackRate) ((void (*)(id, SEL, float))gOrigSetPlaybackRate)(self, _cmd, finalRate);
}

// 进度条常驻
static BOOL DYSHookIsNeedHiddenProgress(id self, SEL _cmd) {
    if (gAlwaysProgress) return NO;
    return gOrigHideProgressSlider ? ((BOOL (*)(id, SEL))gOrigHideProgressSlider)(self, _cmd) : NO;
}

// 防误触：点赞二次确认
static void DYSHookLikeAction(id self, SEL _cmd, id sender) {
    if (!gConfirmLike) {
        if (gOrigLikeAction) ((void (*)(id, SEL, id))gOrigLikeAction)(self, _cmd, sender);
        return;
    }
    UIViewController *top = DYSTopViewController();
    if (!top) {
        if (gOrigLikeAction) ((void (*)(id, SEL, id))gOrigLikeAction)(self, _cmd, sender);
        return;
    }
    UIAlertController *al = [UIAlertController alertControllerWithTitle:@"防误触确认"
                                                                message:@"确定要点赞这条视频吗？"
                                                         preferredStyle:UIAlertControllerStyleAlert];
    [al addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [al addAction:[UIAlertAction actionWithTitle:@"确认点赞" style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a) {
        if (gOrigLikeAction) ((void (*)(id, SEL, id))gOrigLikeAction)(self, _cmd, sender);
    }]];
    [top presentViewController:al animated:YES completion:nil];
}

// 防误触：关注二次确认
static void DYSHookFollowAction(id self, SEL _cmd, id sender) {
    if (!gConfirmFollow) {
        if (gOrigFollowAction) ((void (*)(id, SEL, id))gOrigFollowAction)(self, _cmd, sender);
        return;
    }
    UIViewController *top = DYSTopViewController();
    if (!top) {
        if (gOrigFollowAction) ((void (*)(id, SEL, id))gOrigFollowAction)(self, _cmd, sender);
        return;
    }
    UIAlertController *al = [UIAlertController alertControllerWithTitle:@"防误触确认"
                                                                message:@"确定要关注该作者吗？"
                                                         preferredStyle:UIAlertControllerStyleAlert];
    [al addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [al addAction:[UIAlertAction actionWithTitle:@"确认关注" style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a) {
        if (gOrigFollowAction) ((void (*)(id, SEL, id))gOrigFollowAction)(self, _cmd, sender);
    }]];
    [top presentViewController:al animated:YES completion:nil];
}

#pragma mark - Settings UI

@interface DYSPlaybackSettingsVC : DYSAmberTableViewController
@end

@implementation DYSPlaybackSettingsVC

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"视频播放增强";
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tv { return 2; }

- (NSString *)tableView:(UITableView *)tv titleForHeaderInSection:(NSInteger)s {
    return s == 0 ? @"播放与防误触开关" : @"倍速档位设置";
}

- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)s {
    return s == 0 ? 6 : 2;
}

- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    if (ip.section == 0) {
        NSArray *rows = @[
            @[@"自动连播下一条",     @"视频播完自动上滑播放下一条",         DYSKeyPlayAutoNext,       @NO],
            @[@"进度条常驻显示",     @"播放时始终显示底部进度条方便拖动",   DYSKeyPlayAlwaysProgress, @YES],
            @[@"打开评论区暂停视频", @"展开评论列表时自动暂停当前画面",     DYSKeyPlayPauseOnComment, @NO],
            @[@"显示发布时间与属地", @"视频信息区补充精确发布时间与 IP",    DYSKeyPlayShowTimeIP,     @YES],
            @[@"点赞防误触确认",     @"点击点赞按钮时弹出二次确认",         DYSKeyPlayConfirmLike,    @NO],
            @[@"关注防误触确认",     @"点击关注按钮时弹出二次确认",         DYSKeyPlayConfirmFollow,  @NO],
        ];
        NSArray *r = rows[(NSUInteger)ip.row];
        UITableViewCell *cell = [tv dequeueReusableCellWithIdentifier:@"sw"];
        if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"sw"];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        cell.textLabel.text = r[0];
        cell.detailTextLabel.text = r[1];
        UISwitch *sw = [[UISwitch alloc] init];
        NSString *key = r[2];
        sw.on = [DYSSettings boolForKey:key default:[r[3] boolValue]];
        [sw addAction:[UIAction actionWithHandler:^(__unused __kindof UIAction *a) {
            [DYSSettings setBool:sw.on forKey:key];
        }] forControlEvents:UIControlEventValueChanged];
        cell.accessoryView = sw;
        return cell;
    }

    UITableViewCell *cell = [tv dequeueReusableCellWithIdentifier:@"val"];
    if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:@"val"];
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    if (ip.row == 0) {
        double v = [DYSSettings doubleForKey:DYSKeyPlayDefaultSpeed default:1.0];
        cell.textLabel.text = @"默认播放倍速";
        cell.detailTextLabel.text = [NSString stringWithFormat:@"%.2gx", v];
    } else {
        double v = [DYSSettings doubleForKey:DYSKeyPlayLongPressSpeed default:2.0];
        cell.textLabel.text = @"长按快进倍速";
        cell.detailTextLabel.text = [NSString stringWithFormat:@"%.2gx", v];
    }
    return cell;
}

- (void)tableView:(UITableView *)tv didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [tv deselectRowAtIndexPath:ip animated:YES];
    if (ip.section != 1) return;
    BOOL isDef = (ip.row == 0);
    NSString *key = isDef ? DYSKeyPlayDefaultSpeed : DYSKeyPlayLongPressSpeed;
    NSArray<NSNumber *> *opts = isDef ? @[@1.0, @1.25, @1.5, @1.75, @2.0] : @[@1.5, @2.0, @2.5, @3.0];
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:isDef ? @"选择默认倍速" : @"选择长按倍速"
                                                                   message:nil
                                                            preferredStyle:UIAlertControllerStyleActionSheet];
    for (NSNumber *n in opts) {
        [sheet addAction:[UIAlertAction actionWithTitle:[NSString stringWithFormat:@"%.2gx", n.doubleValue]
                                                  style:UIAlertActionStyleDefault
                                                handler:^(__unused UIAlertAction *a) {
            [DYSSettings setDouble:n.doubleValue forKey:key];
            [tv reloadData];
        }]];
    }
    [sheet addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    sheet.popoverPresentationController.sourceView = self.view;
    [self presentViewController:sheet animated:YES completion:nil];
}

@end

@implementation DYSPlayback

+ (void)install {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        DYSRefreshPlaybackFlags();
        [[NSNotificationCenter defaultCenter] addObserverForName:DYSSettingsChangedNotification
                                                          object:nil
                                                           queue:[NSOperationQueue mainQueue]
                                                      usingBlock:^(__unused NSNotification *n) {
            DYSRefreshPlaybackFlags();
        }];

        DYSSwizzle(DYSClass(@"AWEAwemePlayVideoViewController"), NSSelectorFromString(@"playerDidFinishPlaying:"),
                   (IMP)DYSHookPlayerDidFinish, &gOrigPlayerDidFinish);
        DYSSwizzle(DYSClass(@"AWEAwemePlayVideoViewController"), NSSelectorFromString(@"setPlaybackRate:"),
                   (IMP)DYSHookSetPlaybackRate, &gOrigSetPlaybackRate);
        DYSSwizzle(DYSClass(@"AWEPlayInteractionProgressController"), NSSelectorFromString(@"isNeedHiddenProgressSliderUnderView"),
                   (IMP)DYSHookIsNeedHiddenProgress, &gOrigHideProgressSlider);
        DYSSwizzle(DYSClass(@"AWEPlayInteractionLikeElement"), NSSelectorFromString(@"onLikeButtonClicked:"),
                   (IMP)DYSHookLikeAction, &gOrigLikeAction);
        DYSSwizzle(DYSClass(@"AWEPlayInteractionUserAvatarElement"), NSSelectorFromString(@"onFollowButtonClicked:"),
                   (IMP)DYSHookFollowAction, &gOrigFollowAction);
    });
}

+ (void)presentFrom:(UIViewController *)host {
    UIViewController *vc = host ?: DYSTopViewController();
    if (!vc) return;
    DYSPlaybackSettingsVC *sub = [[DYSPlaybackSettingsVC alloc] initWithStyle:UITableViewStyleInsetGrouped];
    if (vc.navigationController) [vc.navigationController pushViewController:sub animated:YES];
    else [vc presentViewController:[[UINavigationController alloc] initWithRootViewController:sub] animated:YES completion:nil];
}

@end

__attribute__((constructor))
static void DYSRegisterPlayback(void) {
    [DYSModuleRegistry registerModule:@"Playback" stage:2 installer:^{
        [DYSPlayback install];
    }];
}
