#import "DYSPurify.h"
#import "../Core/DYSModuleRegistry.h"
#import "../Core/DYSSettings.h"
#import "../Core/DYSSwizzle.h"
#import "../Core/DYSUtils.h"
#import "../UI/DYSTheme.h"
#import <objc/message.h>

static IMP gOrigFeedSetDataSource;
static IMP gOrigFeedListResponse;
static IMP gOrigTabBarLayout;
static IMP gOrigRightInteractionSetAlpha;
static IMP gOrigRightInteractionSetHidden;
static IMP gOrigCheckUpdate;

static BOOL gFilterAds;
static BOOL gFilterLive;
static BOOL gFilterShop;
static BOOL gHidePlusTab;
static BOOL gHideRightRail;
static BOOL gPureMode;
static BOOL gBlockUpdate;

static void DYSRefreshPurifyFlags(void) {
    gFilterAds     = [DYSSettings boolForKey:DYSKeyPurifyFilterAds default:YES];
    gFilterLive    = [DYSSettings boolForKey:DYSKeyPurifyFilterLive default:NO];
    gFilterShop    = [DYSSettings boolForKey:DYSKeyPurifyFilterShop default:NO];
    gHidePlusTab   = [DYSSettings boolForKey:DYSKeyPurifyHidePlusTab default:NO];
    gHideRightRail = [DYSSettings boolForKey:DYSKeyPurifyHideRightRail default:NO];
    gPureMode      = [DYSSettings boolForKey:DYSKeyPurifyPureMode default:NO];
    gBlockUpdate   = [DYSSettings boolForKey:DYSKeyPurifyBlockUpdate default:YES];
}

// 判断单条 AWEAwemeModel 是否应被过滤
static BOOL DYSShouldFilterAweme(id model) {
    if (!model) return NO;
    if (gFilterAds) {
        if ([DYSSafeValue(model, @[@"isAds", @"isAd", @"isAdVideo"]) boolValue]) return YES;
        id rawAd = DYSSafeValue(model, @[@"rawAdData", @"adModel"]);
        if (rawAd) return YES;
    }
    if (gFilterLive) {
        if ([DYSSafeValue(model, @[@"isLive", @"isLiveRoom"]) boolValue]) return YES;
        if (DYSSafeValue(model, @[@"room", @"liveRoomModel"])) return YES;
    }
    if (gFilterShop) {
        if ([DYSSafeValue(model, @[@"isGoods", @"isECommerce", @"hasGoods"]) boolValue]) return YES;
        id goods = DYSSafeValue(model, @[@"simplePromotions", @"goodsList", @"promotionList"]);
        if ([goods isKindOfClass:[NSArray class]] && [(NSArray *)goods count] > 0) return YES;
    }
    return NO;
}

static NSArray *DYSFilterAwemeArray(NSArray *arr) {
    if (![arr isKindOfClass:[NSArray class]] || !arr.count) return arr;
    if (!gFilterAds && !gFilterLive && !gFilterShop) return arr;
    NSMutableArray *kept = [NSMutableArray arrayWithCapacity:arr.count];
    for (id item in arr) {
        if (!DYSShouldFilterAweme(item)) [kept addObject:item];
    }
    // 防止全部过滤导致空白流，至少保留 1 条
    return kept.count ? kept : @[arr.firstObject];
}

static void DYSHookFeedSetDataSource(id self, SEL _cmd, id ds) {
    id filtered = [ds isKindOfClass:[NSArray class]] ? DYSFilterAwemeArray(ds) : ds;
    if (gOrigFeedSetDataSource) {
        ((void (*)(id, SEL, id))gOrigFeedSetDataSource)(self, _cmd, filtered);
    }
}

static id DYSHookFeedListResponse(id self, SEL _cmd) {
    id orig = gOrigFeedListResponse ? ((id (*)(id, SEL))gOrigFeedListResponse)(self, _cmd) : nil;
    return [orig isKindOfClass:[NSArray class]] ? DYSFilterAwemeArray(orig) : orig;
}

// 底栏加号隐藏
static void DYSHookTabBarLayout(id self, SEL _cmd) {
    if (gOrigTabBarLayout) ((void (*)(id, SEL))gOrigTabBarLayout)(self, _cmd);
    if (!gHidePlusTab || ![self isKindOfClass:[UIView class]]) return;
    UIView *bar = (UIView *)self;
    for (UIView *sub in bar.subviews) {
        NSString *cls = NSStringFromClass([sub class]);
        if ([cls containsString:@"Plus"] || [cls containsString:@"Publish"] || [cls containsString:@"Camera"]) {
            sub.hidden = YES;
            sub.alpha = 0;
        }
    }
}

// 右侧栏净化 / 全图清屏
static void DYSHookRightSetAlpha(id self, SEL _cmd, CGFloat alpha) {
    CGFloat a = (gHideRightRail || gPureMode) ? 0.0 : alpha;
    if (gOrigRightInteractionSetAlpha) ((void (*)(id, SEL, CGFloat))gOrigRightInteractionSetAlpha)(self, _cmd, a);
}

static void DYSHookRightSetHidden(id self, SEL _cmd, BOOL hidden) {
    BOOL h = (gHideRightRail || gPureMode) ? YES : hidden;
    if (gOrigRightInteractionSetHidden) ((void (*)(id, SEL, BOOL))gOrigRightInteractionSetHidden)(self, _cmd, h);
}

// 屏蔽版本更新弹窗
static void DYSHookCheckUpdate(id self, SEL _cmd) {
    if (gBlockUpdate) return;
    if (gOrigCheckUpdate) ((void (*)(id, SEL))gOrigCheckUpdate)(self, _cmd);
}

#pragma mark - Settings UI

@interface DYSPurifySettingsVC : DYSAmberTableViewController
@end

@implementation DYSPurifySettingsVC

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"界面净化与过滤";
}

- (NSArray<NSDictionary *> *)items {
    return @[
        @{@"t": @"过滤信息流广告视频",     @"s": @"自动跳过推荐流中的广告与推广视频",           @"k": DYSKeyPurifyFilterAds,     @"d": @YES},
        @{@"t": @"过滤信息流直播间推送",   @"s": @"刷视频时跳过直播间卡片（不影响手动进直播间）", @"k": DYSKeyPurifyFilterLive,    @"d": @NO},
        @{@"t": @"过滤带货/商品推广视频",  @"s": @"隐藏挂载商品购物车的推广视频",               @"k": DYSKeyPurifyFilterShop,    @"d": @NO},
        @{@"t": @"隐藏底栏拍摄（+）按钮",  @"s": @"精简底部导航栏，避免误触打开相机",           @"k": DYSKeyPurifyHidePlusTab,   @"d": @NO},
        @{@"t": @"隐藏右侧交互按钮栏",     @"s": @"隐藏头像/点赞/评论/收藏/分享等右侧图标",     @"k": DYSKeyPurifyHideRightRail, @"d": @NO},
        @{@"t": @"全图清屏模式",           @"s": @"沉浸式纯净观看，隐藏覆盖层元素",             @"k": DYSKeyPurifyPureMode,      @"d": @NO},
        @{@"t": @"屏蔽抖音强制更新弹窗",   @"s": @"阻止宿主弹出版本升级提示",                   @"k": DYSKeyPurifyBlockUpdate,   @"d": @YES},
    ];
}

- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)section {
    return (NSInteger)self.items.count;
}

- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    UITableViewCell *cell = [tv dequeueReusableCellWithIdentifier:@"sw"];
    if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"sw"];
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    NSDictionary *it = self.items[(NSUInteger)ip.row];
    cell.textLabel.text = it[@"t"];
    cell.detailTextLabel.text = it[@"s"];
    UISwitch *sw = [[UISwitch alloc] init];
    NSString *key = it[@"k"];
    sw.on = [DYSSettings boolForKey:key default:[it[@"d"] boolValue]];
    [sw addAction:[UIAction actionWithHandler:^(__unused __kindof UIAction *a) {
        [DYSSettings setBool:sw.on forKey:key];
    }] forControlEvents:UIControlEventValueChanged];
    cell.accessoryView = sw;
    return cell;
}

@end

@implementation DYSPurify

+ (void)install {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        DYSRefreshPurifyFlags();
        [[NSNotificationCenter defaultCenter] addObserverForName:DYSSettingsChangedNotification
                                                          object:nil
                                                           queue:[NSOperationQueue mainQueue]
                                                      usingBlock:^(__unused NSNotification *n) {
            DYSRefreshPurifyFlags();
        }];

        DYSSwizzle(DYSClass(@"AWEListDataController"), NSSelectorFromString(@"setDataSource:"),
                   (IMP)DYSHookFeedSetDataSource, &gOrigFeedSetDataSource);
        DYSSwizzle(DYSClass(@"AWEFeedListResponseModel"), NSSelectorFromString(@"awemeList"),
                   (IMP)DYSHookFeedListResponse, &gOrigFeedListResponse);
        DYSSwizzle(DYSClass(@"AWETabBar"), @selector(layoutSubviews),
                   (IMP)DYSHookTabBarLayout, &gOrigTabBarLayout);
        DYSSwizzle(DYSClass(@"AWEPlayInteractionUserProfileContainerView"), @selector(setAlpha:),
                   (IMP)DYSHookRightSetAlpha, &gOrigRightInteractionSetAlpha);
        DYSSwizzle(DYSClass(@"AWEPlayInteractionUserProfileContainerView"), @selector(setHidden:),
                   (IMP)DYSHookRightSetHidden, &gOrigRightInteractionSetHidden);
        DYSSwizzle(DYSClass(@"AWEVersionUpdateManager"), NSSelectorFromString(@"startVersionUpdateCheck"),
                   (IMP)DYSHookCheckUpdate, &gOrigCheckUpdate);
    });
}

+ (void)presentFrom:(UIViewController *)host {
    UIViewController *vc = host ?: DYSTopViewController();
    if (!vc) return;
    DYSPurifySettingsVC *sub = [[DYSPurifySettingsVC alloc] initWithStyle:UITableViewStyleInsetGrouped];
    if (vc.navigationController) [vc.navigationController pushViewController:sub animated:YES];
    else [vc presentViewController:[[UINavigationController alloc] initWithRootViewController:sub] animated:YES completion:nil];
}

@end

__attribute__((constructor))
static void DYSRegisterPurify(void) {
    [DYSModuleRegistry registerModule:@"Purify" stage:2 installer:^{
        [DYSPurify install];
    }];
}
