#import "DYSLocalGift.h"
#import "../Core/DYSSettings.h"
#import "../Core/DYSSwizzle.h"
#import "../Core/DYSModuleRegistry.h"
#import <objc/message.h>

// F061 直播间本地刷礼物 + F069 神豪/神秘人横幅.
// 一比一还原原插件流程(见 clone/local_gift_original_flow.md):
// 设置页「直播间本地刷礼物」3 section 8/4/2 行 + 表头卡片;
// 首次开启弹免责确认(无倒计时/无输入);原生礼物面板点礼物 ->
// 拦截 Store 最长签名 sendGift -> 扣虚拟余额(默认 9,999,999,
// 扣完停 0 不提示不弹充值) -> 本地构造假 HTSLiveGiftMessage
// 注入捕获的 giftAnimationRouter,由官方管线播全屏特效/连击托盘;
// 左上角送礼横幅队列 + 神豪进房横幅;榜一同步;稀有礼物捕获库
// (他人送出 >999 钻,或 >499 且有特效,或有横幅,上限 60);
// 解锁锁定礼物;防关栏;防充值弹窗。零扣真钻:不发真实送礼请求。
// 关闭总开关后各 IMP 门禁转假,全部放行原 IMP,真实送礼恢复。


@interface UIView (DYSLocalGiftAnim)
+ (void)animateWithDuration:(NSTimeInterval)d
    animations:(void (^)(void))a completion:(void (^)(BOOL))c;
+ (void)animateWithDuration:(NSTimeInterval)d delay:(NSTimeInterval)delay
    usingSpringWithDamping:(CGFloat)damp
    initialSpringVelocity:(CGFloat)vel
    options:(UIViewAnimationOptions)o
    animations:(void (^)(void))a completion:(void (^)(BOOL))c;
+ (void)animateWithDuration:(NSTimeInterval)d
    options:(UIViewAnimationOptions)o
    animations:(void (^)(void))a completion:(void (^)(BOOL))c;
@end
@interface UIFont (DYSLocalGiftWeight)
+ (UIFont *)systemFontOfSize:(CGFloat)s weight:(CGFloat)w;
+ (UIFont *)monospacedDigitSystemFontOfSize:(CGFloat)s weight:(CGFloat)w;
@end


@interface UISwitch (DYSLocalGiftTint)
@property (nonatomic, strong) UIColor *onTintColor;
@end
@interface UILabel (DYSLocalGiftFit)
@property (nonatomic) BOOL adjustsFontSizeToFitWidth;
@end
@interface UITableView (DYSLocalGiftHeader)
@property (nonatomic, strong) UIView *tableHeaderView;
@end

@interface NSString (DYSLocalGiftNum)
- (long long)longLongValue;
@end
@interface UINavigationItem (DYSLocalGiftLeft)
@property (nonatomic, strong) UIBarButtonItem *leftBarButtonItem;
@end
@interface UIView (DYSLocalGiftTint)
@property (nonatomic, strong) UIColor *tintColor;
@end
@interface NSURLSession (DYSLocalGiftTask)
- (id)dataTaskWithURL:(NSURL *)url
    completionHandler:(void (^)(NSData *, NSURLResponse *,
        NSError *))handler;
@end
@interface UITableViewCell (DYSLocalGiftImage)
@property (nonatomic, readonly) UIImageView *imageView;
@end
@interface UIImage (DYSLocalGiftSymbol)
+ (UIImage *)systemImageNamed:(NSString *)name;
+ (UIImage *)systemImageNamed:(NSString *)name
    withConfiguration:(id)config;
@end

@interface DYSLocalGiftSettingsVC : UITableViewController
@end
@interface DYSLocalGiftRareVC : UITableViewController
@end
@interface DYSLocalGiftCaptureVC : UITableViewController
@end
static UIImage *SymbolImage(NSString *name, CGFloat size, NSInteger w) {
    Class cfgCls = NSClassFromString(@"UIImageSymbolConfiguration");
    id cfg = ((id (*)(id, SEL, CGFloat, NSInteger))objc_msgSend)(
        cfgCls, @selector(configurationWithPointSize:weight:), size, w);
    return [UIImage systemImageNamed:name withConfiguration:cfg];
}
static BOOL B(NSString *k, BOOL d) {
    return [DYSSettings boolForKey:k default:d];
}
static double D(NSString *k, double d) {
    return [DYSSettings doubleForKey:k default:d];
}
static BOOL Gate(void) { // 总门禁 = 总开关 && 免责已确认
    return B(@"dys.localGift.enabled", NO) &&
           B(@"dys.localGift.disclaimer", NO);
}
static BOOL WealthGate(void) {
    return Gate() && B(@"dys.localGift.wealthOn", NO);
}
static long long Balance(void) {
    long long v = (long long)D(@"dys.localGift.balance", 9999999);
    return MAX(0, v);
}
static long long BalanceInit(void) {
    long long v = (long long)D(@"dys.localGift.balanceInit", 9999999);
    return MAX(0, v);
}
static void SetBalance(long long v) {
    [DYSSettings setDouble:MAX(0, MIN(999999999LL, v))
                    forKey:@"dys.localGift.balance"];
}
static NSInteger WealthLevel(void) {
    NSInteger lv = (NSInteger)D(@"dys.localGift.wealthLevel", 75);
    return MAX(1, MIN(75, lv));
}
static NSString *FmtNum(long long v) {
    NSNumberFormatter *f = [NSNumberFormatter new];
    f.numberStyle = NSNumberFormatterDecimalStyle;
    return [f stringFromNumber:@(v)] ?: [NSString stringWithFormat:@"%lld", v];
}
static NSArray *JSONArr(NSString *k) {
    NSString *s = [DYSSettings stringForKey:k];
    if (!s.length) return @[];
    id p = [NSJSONSerialization JSONObjectWithData:
        [s dataUsingEncoding:NSUTF8StringEncoding] options:0 error:nil];
    return [p isKindOfClass:[NSArray class]] ? p : @[];
}
static void SaveArr(NSString *k, NSArray *a) {
    NSData *d = [NSJSONSerialization dataWithJSONObject:a options:0 error:nil];
    if (d) [DYSSettings setString:
        [[NSString alloc] initWithData:d encoding:NSUTF8StringEncoding]
        forKey:k];
}
static UIViewController *TopVC(void) {
    UIViewController *vc = UIApplication.sharedApplication
        .windows.firstObject.rootViewController;
    while (vc.presentedViewController) vc = vc.presentedViewController;
    if ([vc isKindOfClass:[UINavigationController class]])
        vc = [(UINavigationController *)vc topViewController];
    if ([vc isKindOfClass:[UITabBarController class]])
        vc = [(UITabBarController *)vc selectedViewController];
    return vc;
}
static BOOL InLiveRoom(void) {
    return [NSStringFromClass([TopVC() class]) containsString:@"Live"];
}
static NSString *SenderName(void) {
    if (B(@"dys.localGift.mysteryOn", NO)) {
        NSString *m = [DYSSettings stringForKey:@"dys.localGift.mysteryName"];
        return m.length ? m : @"神秘人";
    }
    NSString *n = [DYSSettings stringForKey:@"dys.localGift.nickname"];
    return n.length ? n : @"我";
}
static id KVC(id o, NSArray *keys) {
    if (!o) return nil;
    for (NSString *k in keys) {
        @try { id v = [o valueForKey:k]; if (v) return v; }
        @catch (NSException *e) {}
    }
    return nil;
}
static void KVCSet(id o, NSString *k, id v) {
    if (!o || !v) return;
    @try { [o setValue:v forKey:k]; } @catch (NSException *e) {}
}
// 温暖琥珀炭黑主题近似色(原版 RGB 常量未还原,待真机校准)
static UIColor *Accent(void) {
    return [UIColor colorWithRed:0.92 green:0.66 blue:0.25 alpha:1];
}
static UIColor *CardBG(void) {
    return [UIColor colorWithRed:0.13 green:0.11 blue:0.09 alpha:1];
}
static void Toast(NSString *msg) {
    UIWindow *w = UIApplication.sharedApplication.windows.firstObject;
    if (!w || !msg.length) return;
    UILabel *l = [UILabel new];
    l.text = msg;
    l.font = [UIFont systemFontOfSize:13];
    l.textColor = UIColor.whiteColor;
    l.textAlignment = NSTextAlignmentCenter;
    l.numberOfLines = 2;
    CGFloat tw = MIN(w.bounds.size.width - 24,
        [msg sizeWithAttributes:@{NSFontAttributeName: l.font}].width + 24);
    CGFloat th = tw >= w.bounds.size.width - 24 ? 58 : 34;
    l.frame = CGRectMake((w.bounds.size.width - tw) / 2,
        w.bounds.size.height - w.safeAreaInsets.bottom - th - 60, tw, th);
    l.backgroundColor = [UIColor.blackColor colorWithAlphaComponent:0.82];
    l.layer.cornerRadius = 13;
    l.layer.borderWidth = 1;
    l.layer.borderColor = [Accent() colorWithAlphaComponent:0.75].CGColor;
    l.clipsToBounds = YES;
    l.alpha = 0;
    [w addSubview:l];
    [UIView animateWithDuration:0.25 animations:^{ l.alpha = 1; }];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,
        (long long)(2.2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [UIView animateWithDuration:0.3 animations:^{ l.alpha = 0; }];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,
            (long long)(0.35 * NSEC_PER_SEC)),
            dispatch_get_main_queue(), ^{ [l removeFromSuperview]; });
    });
}

@interface DYSLocalGift (Engine)
+ (void)startEngine;
+ (void)localSendGift:(id)gift count:(long long)count toUser:(id)toUser;
+ (void)showEnterBannerPreview:(BOOL)preview;
+ (void)showGiftBannerWho:(NSString *)who gift:(NSString *)gift
    anchor:(NSString *)anchor iconURL:(NSString *)iconURL preview:(BOOL)preview;
+ (void)captureGift:(id)gift fromMessage:(BOOL)fromMessage;
+ (NSString *)statusText;
@end


// 横向三色渐变(紫金);stub 无 QuartzCore,经运行时类 + msgSend 设置
static void AddGradient(UIView *view, NSArray *colors) {
    id grad = [NSClassFromString(@"CAGradientLayer") layer];
    if (!grad) return;
    ((void (*)(id, SEL, CGRect))objc_msgSend)(grad,
        @selector(setFrame:), view.bounds);
    ((void (*)(id, SEL, CGPoint))objc_msgSend)(grad,
        @selector(setStartPoint:), CGPointMake(0, 0.5));
    ((void (*)(id, SEL, CGPoint))objc_msgSend)(grad,
        @selector(setEndPoint:), CGPointMake(1, 0.5));
    [grad setValue:colors forKey:@"colors"];
    ((void (*)(id, SEL, id, unsigned))objc_msgSend)(view.layer,
        @selector(insertSublayer:atIndex:), grad, 0);
}

// ---- 运行时捕获的原生对象与本场状态 ----
static __weak id gRouter;        // giftAnimationRouter
static __weak id gAnimStore;     // dispatchGiftMessage: 接收者
static __weak id gPanel;         // giftModels 所在面板对象
static id gSelectedGift;         // 触摸捕获的当前选中礼物
static NSTimeInterval gSelectedAt;
static NSTimeInterval gLastLocalSendAt;
static long long gSessionContribution;
static long long gSessionCount;
static NSString *gAnchorName;
static NSString *gRoomKey;
static UIView *gEnterBanner;
static NSMutableArray *gGiftBannerQueue;
static BOOL gGiftBannerPlaying;
static NSMutableDictionary *gIconCache;
static NSString *gComboGiftKey;
static long long gComboCount;
static long long gComboGroupId;
static BOOL gEngineStarted;
static NSTimeInterval gLastComboAt;
static NSTimer *gRoomTimer;

static NSDictionary *GiftInfo(id gift) {
    id g = gift;
    for (int i = 0; i < 3; i++) {
        id inner = KVC(g, @[@"giftStruct", @"giftModel", @"gift",
            @"realGift", @"originGift", @"model", @"data"]);
        if (!inner || inner == g ||
            [inner isKindOfClass:[NSString class]] ||
            [inner isKindOfClass:[NSNumber class]]) break;
        g = inner;
    }
    if ([g isKindOfClass:[NSDictionary class]]) {
        NSDictionary *d = g;
        return @{@"giftId": d[@"giftId"] ?: d[@"id"] ?: @0,
            @"name": d[@"name"] ?: @"礼物",
            @"diamondCount": d[@"diamondCount"] ?: d[@"price"] ?: @0,
            @"effectId": d[@"effectId"] ?: @0,
            @"icon": d[@"icon"] ?: @"", @"struct": d};
    }
    id gid = KVC(g, @[@"id_p", @"giftId", @"giftID", @"gift_id", @"id"]);
    id name = KVC(g, @[@"name", @"giftName", @"title"]);
    id price = KVC(g, @[@"diamondCount", @"price", @"diamond",
        @"priceInDiamond", @"unitPrice"]);
    id effect = KVC(g, @[@"primaryEffectId", @"effectId", @"effect_id"]);
    id icon = KVC(g, @[@"image", @"icon", @"iconUrl", @"imageUrl"]);
    NSString *iconStr = @"";
    if ([icon isKindOfClass:[NSString class]]) iconStr = icon;
    else if (icon) {
        id u = KVC(icon, @[@"urlList", @"url", @"uri"]);
        if ([u isKindOfClass:[NSArray class]] && [u count])
            iconStr = [u[0] description];
        else if ([u isKindOfClass:[NSString class]]) iconStr = u;
    }
    return @{@"giftId": @([gid longLongValue]),
        @"name": [name isKindOfClass:[NSString class]] && [name length]
            ? name : @"礼物",
        @"diamondCount": @([price longLongValue]),
        @"effectId": @([effect longLongValue]),
        @"icon": iconStr, @"struct": g ?: [NSNull null]};
}

// ---- 假消息字段构造(2026-12-24 第四批日志 176 秒实证顺序) ----
// 原版顺序:primaryEffectId -> addFakeMessage:/HTSLiveGiftMessage ->
// common(setMsgId/setMethod/setIsShowMsg/setCreateTime/setDescribe) ->
// HTSLiveText(setDefaultPattern/setKey/setDisplayText/setCommon) ->
// HTSLiveUser(id/nickname/level/avatar/badge) -> setUser/setGift/
// setGiftId/setGroupId/setComboCount/setGroupCount/setRepeatCount/
// setRepeatEnd/setTotalCount/setSendType/setClientGiftSource/
// setForceDisplayEffects/setBannedDisplayEffects/setDisplayForSelf/
// setFanTicketCount/setRoomFanTicketCount/setTrayDisplayText/
// setGiftIcon/setTrayIcon/setCanMirror -> TextPiece(User/Gift)+
// TextFormat(color/bold/useRemoteColor)+setPiecesArray ->
// HTSLiveChatMessage(setContent/setVisibleToSender) 同路注入;
// trayInfo 上 setEffectId/setTrayLevel。值日志不可见,取防御式近似。
static id NewObj(NSString *cls) {
    Class c = NSClassFromString(cls);
    if (!c) return nil;
    @try { return [c new]; } @catch (NSException *e) { return nil; }
}
static id TryCurrentUser(void) {
    // 原版构造 user 前读 avatarThumb/urls,应为复制当前登录用户
    for (NSString *cn in @[@"AWEUserService", @"AWEAccountManager",
            @"AWEUserCenter", @"AWELoginService"]) {
        Class c = NSClassFromString(cn);
        if (!c) continue;
        for (NSString *sn in @[@"sharedService", @"sharedManager",
                @"sharedCenter", @"defaultService"]) {
            SEL s = NSSelectorFromString(sn);
            if (![c respondsToSelector:s]) continue;
            id svc = nil;
            @try { svc = ((id (*)(id, SEL))objc_msgSend)(c, s); }
            @catch (NSException *e) {}
            if (!svc) continue;
            id u = KVC(svc, @[@"currentLoginUser", @"currentUser",
                @"user", @"loginUser"]);
            if (u) return u;
        }
    }
    return nil;
}
static NSString *AvatarURL(id u) {
    id av = KVC(u, @[@"avatarThumb", @"avatarMedium", @"avatarLarge",
        @"avatar", @"avatarURL", @"avatarUrl"]);
    if ([av isKindOfClass:[NSString class]]) return av;
    id urls = KVC(av, @[@"urlList", @"urls", @"urlsArray",
        @"originURLList", @"url"]);
    if ([urls isKindOfClass:[NSArray class]] && [urls count])
        return [urls[0] description];
    if ([urls isKindOfClass:[NSString class]]) return urls;
    return nil;
}
static id MakeImage(NSString *url) {
    id img = NewObj(@"HTSLiveImage");
    if (!img) return nil;
    NSArray *list = url.length ? @[url] : @[];
    KVCSet(img, @"urlListArray", list);
    KVCSet(img, @"URLListArray", list);
    if (url.length) KVCSet(img, @"uri", url);
    return img;
}
static id MakeUser(void) {
    id user = NewObj(@"HTSLiveUser");
    if (!user) return nil;
    BOOL mystery = B(@"dys.localGift.mysteryOn", NO);
    id cur = mystery ? nil : TryCurrentUser();
    NSString *nick = SenderName();
    if (cur && ![DYSSettings stringForKey:@"dys.localGift.nickname"]
            .length) {
        id n = KVC(cur, @[@"nickname", @"nickName", @"name"]);
        if ([n isKindOfClass:[NSString class]] && [n length]) nick = n;
    }
    long long uid = mystery ? 0 :
        [KVC(cur, @[@"uid", @"userID", @"userId", @"id_p", @"id"])
            longLongValue];
    id sec = mystery ? nil :
        KVC(cur, @[@"secUid", @"secUID", @"secUserID"]);
    KVCSet(user, @"id_p", @(uid));
    KVCSet(user, @"userID", @(uid));
    KVCSet(user, @"shortId", @(uid));
    KVCSet(user, @"nickname", nick);
    KVCSet(user, @"nickName", nick);
    KVCSet(user, @"displayId", uid ? [NSString stringWithFormat:
        @"%lld", uid] : @"");
    if ([sec isKindOfClass:[NSString class]]) {
        KVCSet(user, @"secUid", sec);
        KVCSet(user, @"secUserID", sec);
    }
    KVCSet(user, @"level", @(WealthLevel()));
    id avatar = MakeImage(mystery ? nil : AvatarURL(cur));
    if (avatar) {
        KVCSet(user, @"avatarThumb", avatar);
        KVCSet(user, @"avatarMedium", avatar);
        KVCSet(user, @"avatarLarge", avatar);
    }
    KVCSet(user, @"badgeImageListArray", @[]);
    KVCSet(user, @"badgeImageListV2Array", @[]);
    return user;
}
static id MakeFormat(void) {
    id fmt = NewObj(@"HTSLiveTextFormat");
    if (!fmt) return nil;
    KVCSet(fmt, @"color", @"#FFFFFF");
    KVCSet(fmt, @"bold", @YES);
    KVCSet(fmt, @"useRemoteColor", @NO);
    return fmt;
}
static id MakeText(NSString *pattern, NSArray *pieces) {
    id text = NewObj(@"HTSLiveText");
    if (!text) return nil;
    KVCSet(text, @"defaultPattern", pattern ?: @"");
    KVCSet(text, @"key", @"gift");
    id fmt = MakeFormat();
    if (fmt) KVCSet(text, @"defaultFormat", fmt);
    if (pieces) KVCSet(text, @"piecesArray", pieces);
    return text;
}
static NSArray *MakePieces(id user, NSString *nick, id giftStruct,
    NSString *giftName) {
    NSMutableArray *pieces = [NSMutableArray array];
    id fmt = MakeFormat();
    id up = NewObj(@"HTSLiveTextPieceUser") ?: NewObj(@"HTSLiveTextPiece");
    if (up) {
        KVCSet(up, @"type", @1);
        KVCSet(up, @"withColon", @NO);
        if (user) KVCSet(up, @"userValue", user);
        KVCSet(up, @"stringValue", nick ?: @"我");
        if (fmt) KVCSet(up, @"format", fmt);
        [pieces addObject:up];
    }
    id mid = NewObj(@"HTSLiveTextPiece");
    if (mid) {
        KVCSet(mid, @"type", @0);
        KVCSet(mid, @"stringValue", @" 送出了 ");
        if (fmt) KVCSet(mid, @"format", fmt);
        [pieces addObject:mid];
    }
    id gp = NewObj(@"HTSLiveTextPieceGift") ?: NewObj(@"HTSLiveTextPiece");
    if (gp) {
        KVCSet(gp, @"type", @2);
        if (giftStruct && giftStruct != [NSNull null] &&
            ![giftStruct isKindOfClass:[NSDictionary class]])
            KVCSet(gp, @"giftValue", giftStruct);
        KVCSet(gp, @"stringValue", giftName ?: @"礼物");
        if (fmt) KVCSet(gp, @"format", fmt);
        [pieces addObject:gp];
    }
    return pieces;
}

@implementation DYSLocalGift
// ---- 核心:本地送礼(构造假消息注入官方管线) ----
+ (void)localSendGift:(id)gift count:(long long)count toUser:(id)toUser {
    if (!Gate()) return;
    if (count < 1) count = 1;
    NSDictionary *info = GiftInfo(gift);
    long long price = [info[@"diamondCount"] longLongValue];
    // 虚拟扣减:扣完停 0,不提示、不弹充值(原版行为)
    SetBalance(MAX(0, Balance() - price * count));
    gSessionContribution += price * count;
    gSessionCount += count;
    gLastLocalSendAt = [NSDate date].timeIntervalSince1970;
    // 连击组:同礼物 4 秒内连点计数递增(窗口待真机校准)
    NSString *key = [NSString stringWithFormat:@"%@-%@",
        info[@"giftId"], info[@"name"]];
    if ([gComboGiftKey isEqualToString:key] &&
        gLastLocalSendAt - gLastComboAt < 4)
        gComboCount += count;
    else {
        gComboGiftKey = key;
        gComboCount = count;
        gComboGroupId = (long long)(gLastLocalSendAt * 1000);
    }
    gLastComboAt = gLastLocalSendAt;
    [self dispatchFakeGift:info count:count toUser:toUser];
    if (B(@"dys.localGift.bannerGift", YES))
        [self showGiftBannerWho:SenderName() gift:info[@"name"]
            anchor:gAnchorName ?: @"主播" iconURL:info[@"icon"]
            preview:NO];
}
+ (void)dispatchFakeGift:(NSDictionary *)info count:(long long)count
    toUser:(id)toUser {
    Class msgCls = NSClassFromString(@"HTSLiveGiftMessage") ?:
        NSClassFromString(@"WebcastGiftMessage");
    id target = gRouter ?: gAnimStore;
    // 原版注入路径 addFakeMessage:(日志 10 次=5 送 x 礼物+聊天各1);
    // 接收者类日志未暴露,目标响应则用之,否则回退 dispatchGiftMessage:
    SEL fakeSel = NSSelectorFromString(@"addFakeMessage:");
    BOOL useFake = target && [target respondsToSelector:fakeSel];
    if (!msgCls || !target || (!useFake &&
        ![target respondsToSelector:@selector(dispatchGiftMessage:)])) {
        [self showComboFallback:info[@"name"] count:gComboCount];
        return;
    }
    @try {
        id msg = [msgCls new];
        long long nowMs = (long long)
            ([NSDate date].timeIntervalSince1970 * 1000);
        long long price = [info[@"diamondCount"] longLongValue];
        id giftStruct = (![info[@"struct"]
            isKindOfClass:[NSDictionary class]] &&
            info[@"struct"] != [NSNull null]) ? info[@"struct"] : nil;
        id user = MakeUser();
        NSString *nick = KVC(user, @[@"nickname"]) ?: SenderName();
        NSString *pattern = [NSString stringWithFormat:
            @"{0:user} 送出了 {1:gift}"];
        NSArray *pieces = MakePieces(user, nick, giftStruct,
            info[@"name"]);
        // common:msgId/method/isShowMsg/createTime/describe/displayText
        id common = KVC(msg, @[@"common"]) ?: NewObj(@"HTSLiveCommon");
        if (common) {
            KVCSet(common, @"msgId", @(nowMs));
            KVCSet(common, @"method", @"WebcastGiftMessage");
            KVCSet(common, @"isShowMsg", @YES);
            KVCSet(common, @"createTime", @(nowMs));
            KVCSet(common, @"describe", [NSString stringWithFormat:
                @"%@ 送出 %@ x%lld", nick, info[@"name"], count]);
            id dt = MakeText(pattern, pieces);
            if (dt) KVCSet(common, @"displayText", dt);
            KVCSet(msg, @"common", common);
        }
        KVCSet(msg, @"msgId", @(nowMs));
        // user/gift 与计数/特效字段(日志顺序)
        if (user) KVCSet(msg, @"user", user);
        if (giftStruct) KVCSet(msg, @"gift", giftStruct);
        KVCSet(msg, @"giftId", info[@"giftId"]);
        KVCSet(msg, @"groupId", @(gComboGroupId));
        KVCSet(msg, @"comboCount", @(gComboCount));
        KVCSet(msg, @"groupCount", @(gComboCount));
        KVCSet(msg, @"repeatCount", @(gComboCount));
        KVCSet(msg, @"repeatEnd", @0);
        KVCSet(msg, @"totalCount", @(gComboCount));
        KVCSet(msg, @"count", @(count));
        KVCSet(msg, @"sendType", @0);
        KVCSet(msg, @"clientGiftSource", @0);
        KVCSet(msg, @"forceDisplayEffects", @1);
        KVCSet(msg, @"bannedDisplayEffects", @0);
        KVCSet(msg, @"displayForSelf", @YES);
        KVCSet(msg, @"fanTicketCount", @(price * count));
        KVCSet(msg, @"roomFanTicketCount", @(price * count));
        KVCSet(msg, @"sendTime", @(nowMs));
        // tray:trayDisplayText/giftIcon/trayIcon/canMirror/trayLevel
        id trayText = MakeText(pattern, pieces);
        if (trayText) KVCSet(msg, @"trayDisplayText", trayText);
        id iconObj = KVC(giftStruct, @[@"image", @"icon"]);
        if (!iconObj) iconObj = MakeImage(info[@"icon"]);
        if (iconObj) {
            KVCSet(iconObj, @"canMirror", @YES);
            KVCSet(msg, @"giftIcon", iconObj);
            KVCSet(msg, @"trayIcon", iconObj);
        }
        id trayInfo = KVC(msg, @[@"trayInfo"]) ?:
            NewObj(@"HTSLiveGiftTrayInfo");
        if (trayInfo) {
            if ([info[@"effectId"] longLongValue])
                KVCSet(trayInfo, @"effectId", info[@"effectId"]);
            // trayLevel 分档值日志不可见,按价格近似,待真机校准
            KVCSet(trayInfo, @"trayLevel",
                @(price >= 30000 ? 3 : price >= 1000 ? 2 : 1));
            KVCSet(msg, @"trayInfo", trayInfo);
        }
        KVCSet(msg, @"isFakedNormalGift", @YES);
        if (price >= 1000) KVCSet(msg, @"isFakedBigGift", @YES);
        if (toUser) KVCSet(msg, @"toUser", toUser);
        if (useFake)
            ((void (*)(id, SEL, id))objc_msgSend)(target, fakeSel, msg);
        else
            ((void (*)(id, SEL, id))objc_msgSend)(target,
                @selector(dispatchGiftMessage:), msg);
        // 附带假聊天消息(原版 176692 秒 HTSLiveChatMessage)
        if (useFake) {
            id chat = NewObj(@"HTSLiveChatMessage");
            if (chat) {
                if (common) KVCSet(chat, @"common", common);
                if (user) KVCSet(chat, @"user", user);
                KVCSet(chat, @"content", [NSString stringWithFormat:
                    @"送出 %@ x%lld", info[@"name"], count]);
                KVCSet(chat, @"visibleToSender", @YES);
                ((void (*)(id, SEL, id))objc_msgSend)(target,
                    fakeSel, chat);
            }
        }
    } @catch (NSException *e) {
        [self showComboFallback:info[@"name"] count:gComboCount];
    }
}
+ (void)showComboFallback:(NSString *)name count:(NSInteger)count {
    // 官方管线未捕获到时(未进过直播间/类名变化)的兜底连击条
    UIWindow *w = UIApplication.sharedApplication.windows.firstObject;
    if (!w) return;
    UIView *bar = [[UIView alloc] initWithFrame:CGRectMake(
        12, w.bounds.size.height - 210, 210, 44)];
    bar.backgroundColor = [UIColor.blackColor colorWithAlphaComponent:0.6];
    bar.layer.cornerRadius = 12;
    bar.userInteractionEnabled = NO;
    UILabel *l = [[UILabel alloc] initWithFrame:CGRectMake(12, 8, 190, 28)];
    l.textColor = UIColor.whiteColor;
    l.font = [UIFont boldSystemFontOfSize:15];
    l.text = [NSString stringWithFormat:@"%@ ×%ld 连击",
        name, (long)count];
    [bar addSubview:l];
    [w addSubview:bar];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,
        (long long)(3.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            [UIView animateWithDuration:0.3
                animations:^{ bar.alpha = 0; }];
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW,
                (long long)(0.35 * NSEC_PER_SEC)),
                dispatch_get_main_queue(), ^{ [bar removeFromSuperview]; });
        });
}
// ---- 稀有捕获:>999,或 >499 且有特效,或有横幅;上限 60 ----
+ (void)captureGift:(id)gift fromMessage:(BOOL)fromMessage {
    if (!B(@"dys.localGift.captureOn", YES)) return;
    NSDictionary *info = GiftInfo(gift);
    long long price = [info[@"diamondCount"] longLongValue];
    long long effect = [info[@"effectId"] longLongValue];
    BOOL hasBanner = KVC(gift, @[@"giftBanner", @"trayInfo"]) != nil;
    if (!(price > 999 || (price > 499 && effect > 0) || hasBanner))
        return;
    if ([info[@"giftId"] longLongValue] == 0) return;
    NSMutableArray *rare = [JSONArr(@"dys.localGift.rare") mutableCopy];
    for (NSDictionary *r in rare)
        if ([r[@"giftId"] longLongValue] ==
            [info[@"giftId"] longLongValue]) return;
    NSDateFormatter *df = [NSDateFormatter new];
    df.dateFormat = @"MM-dd HH:mm";
    [rare insertObject:@{@"giftId": info[@"giftId"],
        @"name": info[@"name"], @"price": info[@"diamondCount"],
        @"effectId": info[@"effectId"],
        @"time": [df stringFromDate:[NSDate date]]} atIndex:0];
    while (rare.count > 60) [rare removeLastObject];
    SaveArr(@"dys.localGift.rare", rare);
    [DYSSettings setDouble:rare.count
        forKey:@"dys.localGift.captureEffectCount"];
}
+ (NSString *)statusText {
    return [NSString stringWithFormat:
        @"DYStudio 本地刷礼\n开关状态：%@\n自定义等级：%@\n"
        @"直播间状态：%@\n本场累计贡献：%lld 钻 · 本地送出 %lld 次\n"
        @"捕获稀有礼物：%lu 款\n• 自动捕捉：%@\n• 伪装成神秘人：%@\n"
        @"• 评论区等级徽章更改：%@（目标 Lv.%ld）\n"
        @"• 原生横幅与特效补全：%@",
        Gate() ? @"已开启（零扣真钻保护中）" : @"未开启",
        B(@"dys.localGift.wealthOn", NO)
            ? [NSString stringWithFormat:@"已开启 Lv.%ld",
                  (long)WealthLevel()] : @"未开启",
        InLiveRoom() ? @"已连接当前直播间" : @"尚未进入直播间",
        gSessionContribution, gSessionCount,
        (unsigned long)JSONArr(@"dys.localGift.rare").count,
        B(@"dys.localGift.captureOn", YES) ? @"开" : @"关",
        B(@"dys.localGift.mysteryOn", NO) ? @"开" : @"关",
        B(@"dys.localGift.badgeOn", NO) ? @"开" : @"关",
        (long)WealthLevel(),
        B(@"dys.localGift.nativeBannerOn", YES) ? @"开" : @"关"];
}

// ---- Hook 安装(只装一次,开关靠 IMP 内门禁) ----
static NSMutableDictionary *gOrigIMPs;
static IMP OrigIMP(id self, SEL _cmd) {
    NSString *k = [NSString stringWithFormat:@"%@/%@",
        NSStringFromClass([self class]), NSStringFromSelector(_cmd)];
    return (IMP)[gOrigIMPs[k] pointerValue];
}
static void Hook(Class cls, SEL sel, IMP imp) {
    if (!cls) return;
    Method m = class_getInstanceMethod(cls, sel);
    if (!m) return;
    if (!gOrigIMPs) gOrigIMPs = [NSMutableDictionary dictionary];
    NSString *k = [NSString stringWithFormat:@"%@/%@",
        NSStringFromClass(cls), NSStringFromSelector(sel)];
    if (gOrigIMPs[k]) return;
    gOrigIMPs[k] = [NSValue valueWithPointer:
        method_getImplementation(m)];
    if (!class_addMethod(cls, sel, imp, method_getTypeEncoding(m)))
        method_setImplementation(m, imp);
}
// 主拦截:Store 最长签名(原版同 selector)
static void IMP_SendGift(id self, SEL _cmd, id gift, long long count,
    id toUser, id params, id extra, id success, id error) {
    if (Gate()) {
        [DYSLocalGift localSendGift:gift count:count toUser:toUser];
        return; // 不调原 IMP、不发请求、回调丢弃(原版行为)
    }
    IMP o = OrigIMP(self, _cmd);
    if (o) ((void (*)(id, SEL, id, long long, id, id, id, id, id))o)(
        self, _cmd, gift, count, toUser, params, extra, success, error);
}
static id IMP_Router(id self, SEL _cmd) {
    IMP o = OrigIMP(self, _cmd);
    id r = o ? ((id (*)(id, SEL))o)(self, _cmd) : nil;
    if (r) gRouter = r;
    return r;
}
static void IMP_DispatchGift(id self, SEL _cmd, id msg) {
    gAnimStore = self;
    // 他人送礼消息 -> 稀有捕获 + 神秘人/横幅计数
    @try {
        id g = KVC(msg, @[@"gift", @"giftStruct"]);
        if (g) [DYSLocalGift captureGift:g fromMessage:YES];
        if (KVC(msg, @[@"trayInfo"]))
            [DYSSettings setDouble:
                D(@"dys.localGift.captureBannerCount", 0) + 1
                forKey:@"dys.localGift.captureBannerCount"];
        id user = KVC(msg, @[@"user"]);
        if (KVC(user, @[@"mysteryDetailInfo"]) ||
            [KVC(user, @[@"isAnonymous"]) boolValue]) {
            [DYSSettings setDouble:
                D(@"dys.localGift.captureMysteryCount", 0) + 1
                forKey:@"dys.localGift.captureMysteryCount"];
            id nick = KVC(user, @[@"nickname", @"nickName"]);
            if ([nick isKindOfClass:[NSString class]] && [nick length])
                [DYSSettings setString:nick
                    forKey:@"dys.localGift.mysteryName"];
        }
    } @catch (NSException *e) {}
    IMP o = OrigIMP(self, _cmd);
    if (o) ((void (*)(id, SEL, id))o)(self, _cmd, msg);
}
static id IMP_GiftModels(id self, SEL _cmd) {
    IMP o = OrigIMP(self, _cmd);
    id models = o ? ((id (*)(id, SEL))o)(self, _cmd) : nil;
    gPanel = self;
    static int scans;
    if (Gate() && scans < 5 && [models isKindOfClass:[NSArray class]]) {
        scans++;
        for (id g in models) [DYSLocalGift captureGift:g fromMessage:NO];
    }
    return models;
}
static double IMP_Wallet(id self, SEL _cmd) {
    if (Gate()) return Balance();
    IMP o = OrigIMP(self, _cmd);
    return o ? ((double (*)(id, SEL))o)(self, _cmd) : 0;
}
static void IMP_WalletSet(id self, SEL _cmd, double v) {
    if (Gate()) return; // 防远程回写覆盖虚拟余额
    IMP o = OrigIMP(self, _cmd);
    if (o) ((void (*)(id, SEL, double))o)(self, _cmd, v);
}
static BOOL IMP_Locked(id self, SEL _cmd) {
    if (Gate() && B(@"dys.localGift.unlock", YES)) return NO;
    IMP o = OrigIMP(self, _cmd);
    return o ? ((BOOL (*)(id, SEL))o)(self, _cmd) : NO;
}
static BOOL IMP_Unlocked(id self, SEL _cmd) {
    if (Gate() && B(@"dys.localGift.unlock", YES)) return YES;
    IMP o = OrigIMP(self, _cmd);
    return o ? ((BOOL (*)(id, SEL))o)(self, _cmd) : YES;
}
static void IMP_HidePanel(id self, SEL _cmd) {
    // 防送礼关栏:本地送礼后 0.8 秒内吞掉(原版常量未定,待校准)
    if (Gate() && [NSDate date].timeIntervalSince1970 -
        gLastLocalSendAt < 0.8) return;
    IMP o = OrigIMP(self, _cmd);
    if (o) ((void (*)(id, SEL))o)(self, _cmd);
}
static void IMP_Charge(id self, SEL _cmd) {
    // 防充值弹窗:2.5 秒内触摸过礼物则吞掉/转本地送 1 个
    NSTimeInterval now = [NSDate date].timeIntervalSince1970;
    if (Gate() && B(@"dys.localGift.unlock", YES) && InLiveRoom() &&
        now - gSelectedAt < 2.5) {
        if (gSelectedGift && now - gLastLocalSendAt >= 0.8)
            [DYSLocalGift localSendGift:gSelectedGift count:1 toUser:nil];
        return;
    }
    IMP o = OrigIMP(self, _cmd);
    if (o) ((void (*)(id, SEL))o)(self, _cmd);
}
static id IMP_Audiences(id self, SEL _cmd) {
    IMP o = OrigIMP(self, _cmd);
    id list = o ? ((id (*)(id, SEL))o)(self, _cmd) : nil;
    if (!Gate() || !B(@"dys.localGift.rankSync", YES) ||
        gSessionContribution <= 0 ||
        ![list isKindOfClass:[NSArray class]] || ![list count])
        return list;
    @try {
        NSMutableArray *out = [list mutableCopy];
        id first = [out[0] copy];
        if (!first || first == out[0]) return list;
        KVCSet(first, @"score", @(gSessionContribution));
        KVCSet(first, @"rank", @1);
        KVCSet(first, @"gapDescription",
            [NSString stringWithFormat:@"%lld 钻", gSessionContribution]);
        id user = KVC(first, @[@"user"]);
        id userCopy = [user copy];
        if (userCopy && userCopy != user) {
            KVCSet(userCopy, @"nickname", SenderName());
            KVCSet(first, @"user", userCopy);
        }
        [out insertObject:first atIndex:0];
        return out;
    } @catch (NSException *e) { return list; }
}
static id IMP_PayGrade(id self, SEL _cmd) {
    IMP o = OrigIMP(self, _cmd);
    id grade = o ? ((id (*)(id, SEL))o)(self, _cmd) : nil;
    if (WealthGate() && grade)
        KVCSet(grade, @"level", @(WealthLevel()));
    return grade;
}
static void IMP_SendEvent(id self, SEL _cmd, UIEvent *event) {
    IMP o = OrigIMP(self, _cmd);
    if (o) ((void (*)(id, SEL, UIEvent *))o)(self, _cmd, event);
    if (!Gate()) return;
    @try {
        for (id t in [event performSelector:@selector(allTouches)]) {
            UIView *v = [t valueForKey:@"view"];
            for (int i = 0; i < 8 && v; i++, v = v.superview) {
                if (![NSStringFromClass([v class])
                        containsString:@"Gift"]) continue;
                id g = KVC(v, @[@"giftModel", @"giftStruct", @"gift",
                    @"rawGift", @"originGift", @"giftInfo",
                    @"selectedGift", @"currentGift", @"item",
                    @"giftItem", @"model", @"data"]);
                if (g) {
                    gSelectedGift = g;
                    gSelectedAt = [NSDate date].timeIntervalSince1970;
                }
                break;
            }
        }
    } @catch (NSException *e) {}
}
+ (void)startEngine {
    if (gEngineStarted || !Gate()) return;
    gEngineStarted = YES;
    Class store = DYSClass(@"IESLiveGiveGiftStore");
    Class frag = DYSClass(@"IESLiveGiveGiftFragment");
    SEL sendSel = @selector(sendGift:count:toUser:params:extraTrack:
        successCallback:errorCallback:);
    if (store && class_getInstanceMethod(store, sendSel))
        Hook(store, sendSel, (IMP)IMP_SendGift);
    else
        Hook(frag, sendSel, (IMP)IMP_SendGift);
    Hook(DYSClass(@"IESLiveBigGiftComboView"),
        @selector(giftAnimationRouter), (IMP)IMP_Router);
    Hook(DYSClass(@"IESLiveDynamicGiftStore"),
        @selector(giftAnimationRouter), (IMP)IMP_Router);
    Hook(DYSClass(@"IESLiveRebornGiftAnimationStore"),
        @selector(dispatchGiftMessage:), (IMP)IMP_DispatchGift);
    Hook(DYSClass(@"IESLiveRebornGiftAnimationFragment"),
        @selector(dispatchGiftMessage:), (IMP)IMP_DispatchGift);
    Hook(DYSClass(@"HTSLiveGiftStore"), @selector(giftModels),
        (IMP)IMP_GiftModels);
    Hook(DYSClass(@"IESLiveWalletManager"),
        @selector(currentDiamondNum), (IMP)IMP_Wallet);
    Hook(DYSClass(@"IESLiveWalletManager"),
        @selector(setCurrentDiamondNum:), (IMP)IMP_WalletSet);
    Class giftStruct = DYSClass(@"HTSLiveGiftStruct");
    for (NSString *n in @[@"isLocked", @"locked", @"isLock", @"isGray",
            @"forDisplayOnly", @"needUnlock", @"isSkinLocked"])
        Hook(giftStruct, NSSelectorFromString(n), (IMP)IMP_Locked);
    for (NSString *n in @[@"isUnlocked", @"unlocked", @"isOwned",
            @"canSend", @"canUse", @"isAvailable", @"isSkinUnlocked"])
        Hook(giftStruct, NSSelectorFromString(n), (IMP)IMP_Unlocked);
    for (NSString *n in @[@"hidePanel", @"hideGiftPanel",
            @"dismissGiftPanel", @"closeGiftPanel", @"hideGiftView",
            @"dismissPanel"])
        Hook(frag, NSSelectorFromString(n), (IMP)IMP_HidePanel);
    for (NSString *n in @[@"showCharge", @"lackOfBalance",
            @"showRecharge"]) {
        Hook(frag, NSSelectorFromString(n), (IMP)IMP_Charge);
        Hook(store, NSSelectorFromString(n), (IMP)IMP_Charge);
    }
    Hook(DYSClass(@"IESLiveAudienceListModel"), @selector(audiences),
        (IMP)IMP_Audiences);
    Hook(DYSClass(@"IESLiveAudienceListModel"), @selector(bestAudiences),
        (IMP)IMP_Audiences);
    Hook(DYSClass(@"HTSLiveUser"), @selector(payGrade),
        (IMP)IMP_PayGrade);
    Hook([UIWindow class], @selector(sendEvent:), (IMP)IMP_SendEvent);
}
+ (void)install {
    // 进房检测:轮询顶层 VC,换房清本场 + 神豪进房横幅
    dispatch_async(dispatch_get_main_queue(), ^{
        if (Gate()) [self startEngine];
        gRoomTimer = [NSTimer scheduledTimerWithTimeInterval:1.0
            repeats:YES block:^(NSTimer *t) {
                if (!Gate()) { gRoomKey = nil; return; }
                [self startEngine];
                if (!InLiveRoom()) { gRoomKey = nil; return; }
                UIViewController *top = TopVC();
                NSString *key = [NSString stringWithFormat:@"%p", top];
                id anchor = KVC(top, @[@"anchorName", @"anchorNickname",
                    @"ownerName", @"nickname"]);
                if ([anchor isKindOfClass:[NSString class]] &&
                    [anchor length]) gAnchorName = anchor;
                if (![key isEqualToString:gRoomKey]) {
                    gRoomKey = key;
                    gSessionContribution = 0;
                    gSessionCount = 0;
                    gComboGiftKey = nil;
                    gComboCount = 0;
                    if (B(@"dys.localGift.bannerEntry", YES))
                        [self showEnterBannerPreview:NO];
                }
            }];
    });
}

// ---- 神豪进房横幅:高38 圆角19 居中 y=安全区+104 ----
+ (void)showEnterBannerPreview:(BOOL)preview {
    if (!preview && !(Gate() && B(@"dys.localGift.bannerEntry", YES)))
        return;
    UIWindow *w = UIApplication.sharedApplication.windows.firstObject;
    if (!w) return;
    [gEnterBanner removeFromSuperview];
    CGFloat bw = MIN(w.bounds.size.width - 32, 360);
    CGFloat y = (w.safeAreaInsets.top >= 44 ? w.safeAreaInsets.top : 44)
        + 104;
    UIView *banner = [[UIView alloc] initWithFrame:
        CGRectMake(w.bounds.size.width + 20, y, bw, 38)];
    banner.layer.cornerRadius = 19;
    banner.layer.borderWidth = 1;
    banner.layer.borderColor =
        [Accent() colorWithAlphaComponent:0.6].CGColor;
    banner.clipsToBounds = YES;
    banner.userInteractionEnabled = NO;
    AddGradient(banner, @[
        (id)[UIColor colorWithRed:0.30 green:0.16 blue:0.52 alpha:0.95].CGColor,
        (id)[UIColor colorWithRed:0.55 green:0.30 blue:0.72 alpha:0.95].CGColor,
        (id)[UIColor colorWithRed:0.92 green:0.66 blue:0.25 alpha:0.25].CGColor]);
    UILabel *badge = [[UILabel alloc] initWithFrame:
        CGRectMake(8, 8, 52, 22)];
    badge.layer.cornerRadius = 11;
    badge.clipsToBounds = YES;
    badge.backgroundColor = Accent();
    badge.textColor = UIColor.whiteColor;
    badge.textAlignment = NSTextAlignmentCenter;
    badge.font = [UIFont monospacedDigitSystemFontOfSize:11.5
        weight:0.4];
    badge.text = B(@"dys.localGift.mysteryOn", NO) ? @"神秘"
        : (B(@"dys.localGift.wealthOn", NO)
            ? [NSString stringWithFormat:@"Lv.%ld", (long)WealthLevel()]
            : @"尊贵");
    [banner addSubview:badge];
    UILabel *l = [[UILabel alloc] initWithFrame:
        CGRectMake(66, 0, bw - 74, 38)];
    l.textColor = UIColor.whiteColor;
    l.font = [UIFont boldSystemFontOfSize:13];
    [l setValue:@4 forKey:@"lineBreakMode"];
    l.text = [NSString stringWithFormat:@"%@ 进入了直播间", SenderName()];
    [banner addSubview:l];
    [w addSubview:banner];
    gEnterBanner = banner;
    [UIView animateWithDuration:0.55 delay:0
        usingSpringWithDamping:0.82 initialSpringVelocity:0.6
        options:UIViewAnimationOptionBeginFromCurrentState
        animations:^{
            CGRect f = banner.frame;
            f.origin.x = (w.bounds.size.width - bw) / 2;
            banner.frame = f;
        } completion:nil];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,
        (long long)(3.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [UIView animateWithDuration:0.45 animations:^{
            CGRect f = banner.frame;
            f.origin.x = -20 - bw;
            banner.frame = f;
            banner.alpha = 0;
        } completion:^(BOOL fin) { [banner removeFromSuperview]; }];
    });
}
// ---- 左上角送礼横幅:队列上限12,外高34 内高24 圆角12,图标34 ----
+ (void)showGiftBannerWho:(NSString *)who gift:(NSString *)gift
    anchor:(NSString *)anchor iconURL:(NSString *)iconURL
    preview:(BOOL)preview {
    if (!preview && !Gate()) return;
    if (!gGiftBannerQueue) gGiftBannerQueue = [NSMutableArray array];
    NSString *text = [NSString stringWithFormat:
        @"%@ 在 %@ 的直播间送出 %@", who, anchor, gift];
    for (NSDictionary *q in gGiftBannerQueue)
        if ([q[@"text"] isEqualToString:text]) return; // 同人同礼去重
    if (gGiftBannerQueue.count >= 12) return;
    [gGiftBannerQueue addObject:@{@"text": text,
        @"icon": iconURL ?: @""}];
    [self playNextGiftBanner];
}
+ (void)playNextGiftBanner {
    if (gGiftBannerPlaying || !gGiftBannerQueue.count) return;
    UIWindow *w = UIApplication.sharedApplication.windows.firstObject;
    if (!w) { [gGiftBannerQueue removeAllObjects]; return; }
    gGiftBannerPlaying = YES;
    NSDictionary *item = gGiftBannerQueue[0];
    [gGiftBannerQueue removeObjectAtIndex:0];
    NSString *text = item[@"text"];
    UIFont *font = [UIFont systemFontOfSize:12.5 weight:0.23];
    CGFloat textW = [text sizeWithAttributes:
        @{NSFontAttributeName: font}].width;
    CGFloat bw = MIN(textW + 46, w.bounds.size.width - 28);
    CGFloat y = MAX(w.safeAreaInsets.top, 44) + 64;
    UIView *outer = [[UIView alloc] initWithFrame:
        CGRectMake(w.bounds.size.width + 16, y, bw + 10, 34)];
    outer.userInteractionEnabled = NO;
    UIView *inner = [[UIView alloc] initWithFrame:
        CGRectMake(10, 5, bw, 24)];
    inner.layer.cornerRadius = 12;
    inner.clipsToBounds = YES;
    AddGradient(inner, @[
        (id)[UIColor colorWithRed:0.35 green:0.18 blue:0.55 alpha:0.92].CGColor,
        (id)[UIColor colorWithRed:0.65 green:0.35 blue:0.75 alpha:0.92].CGColor,
        (id)[UIColor colorWithRed:0.92 green:0.66 blue:0.25 alpha:0.85].CGColor]);
    [outer addSubview:inner];
    UILabel *l = [[UILabel alloc] initWithFrame:
        CGRectMake(26, 0, bw - 44, 24)];
    l.text = text;
    l.font = font;
    l.textColor = UIColor.whiteColor;
    [l setValue:@5 forKey:@"lineBreakMode"];
    [inner addSubview:l];
    UIImageView *chev = [[UIImageView alloc] initWithFrame:
        CGRectMake(bw - 15, 7, 8, 10)];
    chev.image = SymbolImage(@"chevron.right", 9.5, 6);
    chev.tintColor = [UIColor.whiteColor colorWithAlphaComponent:0.8];
    [inner addSubview:chev];
    UIImageView *icon = [[UIImageView alloc] initWithFrame:
        CGRectMake(0, 0, 34, 34)];
    icon.contentMode = UIViewContentModeScaleAspectFit;
    icon.image = SymbolImage(@"gift.fill", 16, 7);
    icon.tintColor = Accent();
    [outer addSubview:icon];
    NSString *url = item[@"icon"];
    if (url.length) {
        if (!gIconCache) gIconCache = [NSMutableDictionary dictionary];
        UIImage *cached = gIconCache[url];
        if (cached) icon.image = cached;
        else [[NSURLSession.sharedSession dataTaskWithURL:
            [NSURL URLWithString:url]
            completionHandler:^(NSData *d, NSURLResponse *r, NSError *e) {
                UIImage *img = d ? [UIImage imageWithData:d] : nil;
                if (img) dispatch_async(dispatch_get_main_queue(), ^{
                    gIconCache[url] = img;
                    icon.image = img;
                });
            }] resume];
    }
    [w addSubview:outer];
    [UIView animateWithDuration:0.4
        options:UIViewAnimationOptionBeginFromCurrentState
        animations:^{
            CGRect f = outer.frame; f.origin.x = 12; outer.frame = f;
        } completion:^(BOOL fin) {
            [UIView animateWithDuration:0.3 delay:2.2
                options:UIViewAnimationOptionCurveEaseInOut
                animations:^{
                    CGRect f = outer.frame;
                    f.origin.x = MIN(6, w.bounds.size.width - bw - 12);
                    outer.frame = f;
                    outer.alpha = 0;
                } completion:^(BOOL fin2) {
                    [outer removeFromSuperview];
                    gGiftBannerPlaying = NO;
                    [DYSLocalGift playNextGiftBanner];
                }];
        }];
}
+ (void)presentLocalGiftFrom:(UIViewController *)host {
    if (!host) return;
    DYSLocalGiftSettingsVC *vc = [DYSLocalGiftSettingsVC new];
    if (host.navigationController) {
        [host.navigationController pushViewController:vc animated:YES];
    } else {
        UINavigationController *nav =
            [[UINavigationController alloc] initWithRootViewController:vc];
        vc.navigationItem.leftBarButtonItem =
            [[UIBarButtonItem alloc] initWithTitle:@"完成"
                style:UIBarButtonItemStyleDone target:vc
                action:@selector(dismissSelf)];
        [host presentViewController:nav animated:YES completion:nil];
    }
}
+ (void)presentBannerFrom:(UIViewController *)host {
    if (!host) return;
    DYSLocalGiftCaptureVC *vc = [DYSLocalGiftCaptureVC new];
    if (host.navigationController) {
        [host.navigationController pushViewController:vc animated:YES];
    } else {
        UINavigationController *nav =
            [[UINavigationController alloc] initWithRootViewController:vc];
        vc.navigationItem.leftBarButtonItem =
            [[UIBarButtonItem alloc] initWithTitle:@"完成"
                style:UIBarButtonItemStyleDone target:vc
                action:@selector(dismissSelf)];
        [host presentViewController:nav animated:YES completion:nil];
    }
}
@end

// ================= 设置页 UI(原版 3 section 8/4/2) =================

static UITableViewCell *Cell(UITableView *tv, NSString *reuse,
    UITableViewCellStyle style, NSString *title, NSString *sub,
    NSString *icon) {
    UITableViewCell *c = [tv dequeueReusableCellWithIdentifier:reuse];
    if (!c) c = [[UITableViewCell alloc] initWithStyle:style
        reuseIdentifier:reuse];
    c.textLabel.text = title;
    c.detailTextLabel.text = sub;
    c.accessoryView = nil;
    c.accessoryType = UITableViewCellAccessoryNone;
    c.selectionStyle = UITableViewCellSelectionStyleDefault;
    if (icon) {
        c.imageView.image = [UIImage systemImageNamed:icon];
        c.imageView.tintColor = Accent();
    } else c.imageView.image = nil;
    return c;
}
static UISwitch *SwitchFor(BOOL on, void (^handler)(BOOL)) {
    UISwitch *sw = [UISwitch new];
    sw.on = on;
    sw.onTintColor = Accent();
    [sw addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) {
        handler(sw.on);
    }] forControlEvents:UIControlEventValueChanged];
    return sw;
}

@implementation DYSLocalGiftSettingsVC
- (instancetype)init {
    return [super initWithStyle:UITableViewStyleInsetGrouped];
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"直播间本地刷礼物";
    if (Gate()) [DYSLocalGift startEngine];
}
- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self buildHeader];
    [self.tableView reloadData];
}
- (void)buildHeader {
    CGFloat w = MAX(self.view.bounds.size.width, 320);
    UIView *outer = [[UIView alloc] initWithFrame:
        CGRectMake(0, 0, w, 168)];
    UIView *card = [[UIView alloc] initWithFrame:
        CGRectMake(16, 10, w - 32, 148)];
    card.backgroundColor = CardBG();
    card.layer.cornerRadius = 18;
    card.layer.borderWidth = 1;
    card.layer.borderColor =
        [Accent() colorWithAlphaComponent:0.45].CGColor;
    card.clipsToBounds = YES;
    [outer addSubview:card];
    NSArray *capsules = @[
        Gate() ? @"  ● 已开启 · 零扣钻  " : @"  ○ 未开启  ",
        B(@"dys.localGift.wealthOn", NO)
            ? [NSString stringWithFormat:@"  Lv.%ld 全域显示  ",
                  (long)WealthLevel()] : @"  等级关闭  ",
        B(@"dys.localGift.rankSync", YES) ? @"  榜一同步  " : @"  榜一关闭  "];
    CGFloat x = 16;
    for (NSString *t in capsules) {
        UILabel *l = [UILabel new];
        l.text = t;
        l.font = [UIFont systemFontOfSize:11 weight:0.3];
        l.textColor = Accent();
        l.backgroundColor =
            [UIColor.whiteColor colorWithAlphaComponent:0.10];
        l.layer.cornerRadius = 10;
        l.clipsToBounds = YES;
        CGFloat tw = [t sizeWithAttributes:
            @{NSFontAttributeName: l.font}].width + 6;
        l.frame = CGRectMake(x, 14, tw, 22);
        [card addSubview:l];
        x += tw + 8;
    }
    UILabel *bt = [[UILabel alloc] initWithFrame:
        CGRectMake(16, 44, w - 64, 18)];
    bt.text = @"本地虚拟钻石余额（仅本机显示 · 零扣真钻）";
    bt.font = [UIFont systemFontOfSize:11.5 weight:0.23];
    bt.textColor = UIColor.secondaryLabelColor;
    [card addSubview:bt];
    UILabel *bv = [[UILabel alloc] initWithFrame:
        CGRectMake(16, 64, w - 64, 38)];
    bv.text = [NSString stringWithFormat:@"%@ 钻", FmtNum(Balance())];
    bv.font = [UIFont monospacedDigitSystemFontOfSize:28
        weight:0.4];
    bv.textColor = Accent();
    bv.adjustsFontSizeToFitWidth = YES;
    [card addSubview:bv];
    NSArray *presets = @[@"+100万钻", @"设为 999万", @"Lv.68", @"Lv.75"];
    CGFloat bw = (w - 32 - 32 - 24) / 4;
    for (NSUInteger i = 0; i < presets.count; i++) {
        UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
        b.frame = CGRectMake(16 + i * (bw + 8), 108, bw, 30);
        b.tag = 100 + i;
        b.backgroundColor =
            [UIColor.whiteColor colorWithAlphaComponent:0.10];
        b.layer.cornerRadius = 9;
        b.layer.borderWidth = 1;
        b.layer.borderColor =
            [Accent() colorWithAlphaComponent:0.4].CGColor;
        b.titleLabel.font = [UIFont systemFontOfSize:11.5
            weight:0.3];
        [b setTitle:presets[i] forState:UIControlStateNormal];
        [b setTitleColor:Accent() forState:UIControlStateNormal];
        [b addTarget:self action:@selector(quickPresetTapped:)
            forControlEvents:UIControlEventTouchUpInside];
        [card addSubview:b];
    }
    self.tableView.tableHeaderView = outer;
}
- (void)quickPresetTapped:(UIButton *)b {
    switch (b.tag) {
        case 100: {
            long long v = MIN(999999999LL, Balance() + 1000000);
            SetBalance(v);
            if (BalanceInit() < v)
                [DYSSettings setDouble:v
                    forKey:@"dys.localGift.balanceInit"];
            break;
        }
        case 101:
            SetBalance(9999999);
            [DYSSettings setDouble:9999999
                forKey:@"dys.localGift.balanceInit"];
            break;
        case 102: case 103:
            [DYSSettings setDouble:(b.tag == 102 ? 68 : 75)
                forKey:@"dys.localGift.wealthLevel"];
            [DYSSettings setBool:YES forKey:@"dys.localGift.wealthOn"];
            break;
    }
    [self buildHeader];
    [self.tableView reloadData];
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)tv { return 3; }
- (NSInteger)tableView:(UITableView *)tv
    numberOfRowsInSection:(NSInteger)s {
    return s == 0 ? 8 : (s == 1 ? 4 : 2);
}
- (NSString *)tableView:(UITableView *)tv
    titleForHeaderInSection:(NSInteger)s {
    return @[@"神豪体验配置", @"本场状态",
             @"状态与直播数据捕捉"][s];
}
- (NSString *)tableView:(UITableView *)tv
    titleForFooterInSection:(NSInteger)s {
    if (s == 0) return @"开启「本地刷礼物」可在原生礼物面板零扣真钻播放"
        @"官方特效与连击条，并联动神豪进房横幅与左上角送礼横幅；"
        @"自定义财富等级支持礼物栏、特权入口与公屏评论区同步显示 "
        @"Lv.XX 且不影响正常发言；虚拟钻石扣完后将停留在 0，"
        @"不会自动恢复。";
    if (s == 1) return @"可一键预览进房与送礼横幅效果；点击重置将清空"
        @"当前直播间累计贡献并恢复虚拟钻石余额。";
    return nil;
}
- (UITableViewCell *)tableView:(UITableView *)tv
    cellForRowAtIndexPath:(NSIndexPath *)ip {
    __weak typeof(self) weak = self;
    if (ip.section == 0) {
        switch (ip.row) {
            case 0: {
                UITableViewCell *c = Cell(tv, @"sw",
                    UITableViewCellStyleSubtitle, @"开启本地刷礼物",
                    @"原生面板直接送礼，零扣真实钻石", @"gift.fill");
                c.selectionStyle = UITableViewCellSelectionStyleNone;
                c.accessoryView = SwitchFor(Gate(), ^(BOOL on) {
                    [weak toggleEnable:on];
                });
                return c;
            }
            case 1: {
                UITableViewCell *c = Cell(tv, @"val",
                    (UITableViewCellStyle)1, @"自定义本地钻石数",
                    [NSString stringWithFormat:@"%@ 钻",
                        FmtNum(Balance())], nil);
                c.accessoryType =
                    UITableViewCellAccessoryDisclosureIndicator;
                return c;
            }
            case 2: {
                UITableViewCell *c = Cell(tv, @"sw",
                    UITableViewCellStyleSubtitle, @"自定义财富等级开关",
                    @"礼物栏、特权入口与公屏评论区同步显示 Lv.XX",
                    @"crown.fill");
                c.selectionStyle = UITableViewCellSelectionStyleNone;
                c.accessoryView = SwitchFor(
                    B(@"dys.localGift.wealthOn", NO), ^(BOOL on) {
                        [DYSSettings setBool:on
                            forKey:@"dys.localGift.wealthOn"];
                        Toast(on ? @"自定义财富等级已开启（礼物栏与评论区同步生效）"
                                 : @"已关闭自定义财富等级");
                        [weak buildHeader];
                    });
                return c;
            }
            case 3: {
                UITableViewCell *c = Cell(tv, @"val",
                    (UITableViewCellStyle)1, @"设置财富等级数值",
                    [NSString stringWithFormat:@"Lv.%ld",
                        (long)WealthLevel()],
                    @"slider.horizontal.3");
                c.accessoryType =
                    UITableViewCellAccessoryDisclosureIndicator;
                return c;
            }
            case 4: case 5: case 6: case 7: {
                NSArray *rows = @[
                    @[@"神豪进房横幅", @"进入直播间自动滑入紫金 Lv.XX 进场横幅",
                      @"sparkles.rectangle.stack.fill",
                      @"dys.localGift.bannerEntry"],
                    @[@"左上角送礼横幅", @"刷礼同步弹出左上角广播横幅（含真实礼物图标）",
                      @"megaphone.fill", @"dys.localGift.bannerGift"],
                    @[@"解锁锁定礼物与防充值弹窗", @"解锁灰色/限定/皮肤礼物，余额归零不弹充值页",
                      @"lock.open.fill", @"dys.localGift.unlock"],
                    @[@"同步上「在线观众榜」", @"刷礼后同步更新右上角榜一与贡献值",
                      @"trophy.fill", @"dys.localGift.rankSync"]];
                NSArray *r = rows[ip.row - 4];
                UITableViewCell *c = Cell(tv, @"sw",
                    UITableViewCellStyleSubtitle, r[0], r[1], r[2]);
                c.selectionStyle = UITableViewCellSelectionStyleNone;
                NSString *key = r[3];
                c.accessoryView = SwitchFor(B(key, YES), ^(BOOL on) {
                    [DYSSettings setBool:on forKey:key];
                    [weak buildHeader];
                });
                return c;
            }
        }
    }
    if (ip.section == 1) {
        NSArray *rows = @[
            @[@"稀有礼物捕获库",
              [NSString stringWithFormat:@"%lu 款",
                  (unsigned long)JSONArr(@"dys.localGift.rare").count],
              @"sparkles"],
            @[@"预览神豪进房横幅", @"预览", @"play.circle.fill"],
            @[@"预览左上角送礼横幅", @"预览", @"play.rectangle.fill"],
            @[@"重置本场贡献与余额", @"重置",
              @"arrow.counterclockwise.circle.fill"]];
        NSArray *r = rows[ip.row];
        UITableViewCell *c = Cell(tv, @"val", (UITableViewCellStyle)1,
            r[0], r[1], r[2]);
        c.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        return c;
    }
    if (ip.row == 0) {
        UITableViewCell *c = Cell(tv, @"val", (UITableViewCellStyle)1,
            @"查看本地刷礼运行状态", nil, @"checkmark.seal.fill");
        c.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        return c;
    }
    UITableViewCell *c = Cell(tv, @"sub", UITableViewCellStyleSubtitle,
        @"捕捉直播数据",
        [NSString stringWithFormat:@"神秘人:%@ · 横幅:%lu · 徽章:%lu · 特效:%lu",
            B(@"dys.localGift.mysteryOn", NO) ? @"开" : @"关",
            (unsigned long)D(@"dys.localGift.captureBannerCount", 0),
            (unsigned long)D(@"dys.localGift.captureBadgeCount", 0),
            (unsigned long)D(@"dys.localGift.captureEffectCount", 0)],
        @"antenna.radiowaves.left.and.right");
    c.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    return c;
}
- (void)toggleEnable:(BOOL)on {
    if (on && !B(@"dys.localGift.disclaimer", NO)) {
        [self.tableView reloadData]; // 开关弹回
        UIAlertController *a = [UIAlertController
            alertControllerWithTitle:@"本地刷礼物 · 免责确认"
            message:@"本功能仅在本机直播间界面本地渲染礼物特效、连击条、"
                @"礼物栏等级与观众榜，绝不扣真实钻石、不向服务器发送"
                @"真实送礼请求。\n\n严禁利用截图或录屏冒充消费、欺骗主播"
                @"或他人；一切使用后果由使用者本人承担。"
            preferredStyle:UIAlertControllerStyleAlert];
        [a addAction:[UIAlertAction actionWithTitle:@"取消"
            style:UIAlertActionStyleCancel handler:nil]];
        __weak typeof(self) weak = self;
        [a addAction:[UIAlertAction actionWithTitle:@"我已知晓并开启"
            style:UIAlertActionStyleDefault handler:^(UIAlertAction *act) {
                [DYSSettings setBool:YES
                    forKey:@"dys.localGift.disclaimer"];
                [DYSSettings setBool:YES forKey:@"dys.localGift.enabled"];
                [DYSLocalGift startEngine];
                [weak buildHeader];
                [weak.tableView reloadData];
            }]];
        [self presentViewController:a animated:YES completion:nil];
        return;
    }
    [DYSSettings setBool:on forKey:@"dys.localGift.enabled"];
    if (on) [DYSLocalGift startEngine];
    [self buildHeader];
    [self.tableView reloadData];
}
- (void)inputAlertTitle:(NSString *)title message:(NSString *)msg
    initial:(NSString *)initial handler:(void (^)(long long))handler {
    UIAlertController *a = [UIAlertController
        alertControllerWithTitle:title message:msg
        preferredStyle:UIAlertControllerStyleAlert];
    [a addTextFieldWithConfigurationHandler:^(UITextField *tf) {
        tf.keyboardType = UIKeyboardTypeNumberPad;
        tf.text = initial;
    }];
    [a addAction:[UIAlertAction actionWithTitle:@"取消"
        style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"确定"
        style:UIAlertActionStyleDefault handler:^(UIAlertAction *act) {
            handler([a.textFields.firstObject.text longLongValue]);
        }]];
    [self presentViewController:a animated:YES completion:nil];
}
- (void)tableView:(UITableView *)tv
    didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [tv deselectRowAtIndexPath:ip animated:YES];
    __weak typeof(self) weak = self;
    if (ip.section == 0 && ip.row == 1) {
        [self inputAlertTitle:@"自定义本地钻石数"
            message:@"仅本机显示，零扣真钻（0 ~ 999,999,999）"
            initial:[NSString stringWithFormat:@"%lld", Balance()]
            handler:^(long long v) {
                v = MAX(0, MIN(999999999LL, v));
                SetBalance(v);
                [DYSSettings setDouble:v
                    forKey:@"dys.localGift.balanceInit"];
                [weak buildHeader];
                [weak.tableView reloadData];
            }];
    } else if (ip.section == 0 && ip.row == 3) {
        [self inputAlertTitle:@"设置财富等级数值"
            message:@"输入礼物栏钻石旁显示的财富等级（1 ~ 75）"
            initial:[NSString stringWithFormat:@"%ld", (long)WealthLevel()]
            handler:^(long long v) {
                [DYSSettings setDouble:MAX(1, MIN(75, v))
                    forKey:@"dys.localGift.wealthLevel"];
                [weak buildHeader];
                [weak.tableView reloadData];
            }];
    } else if (ip.section == 1 && ip.row == 0) {
        [self.navigationController pushViewController:
            [DYSLocalGiftRareVC new] animated:YES];
    } else if (ip.section == 1 && ip.row == 1) {
        [DYSLocalGift showEnterBannerPreview:YES];
    } else if (ip.section == 1 && ip.row == 2) {
        [DYSLocalGift showGiftBannerWho:SenderName() gift:@"嘉年华"
            anchor:gAnchorName ?: @"主播" iconURL:nil preview:YES];
    } else if (ip.section == 1 && ip.row == 3) {
        gSessionContribution = 0;
        gSessionCount = 0;
        SetBalance(BalanceInit());
        Toast(@"已重置本场贡献与虚拟钻石余额");
        [self buildHeader];
        [self.tableView reloadData];
    } else if (ip.section == 2 && ip.row == 0) {
        UIAlertController *a = [UIAlertController
            alertControllerWithTitle:@"本地刷礼运行状态"
            message:[DYSLocalGift statusText]
            preferredStyle:UIAlertControllerStyleAlert];
        [a addAction:[UIAlertAction actionWithTitle:@"知道了"
            style:UIAlertActionStyleDefault handler:nil]];
        [self presentViewController:a animated:YES completion:nil];
    } else if (ip.section == 2 && ip.row == 1) {
        [self.navigationController pushViewController:
            [DYSLocalGiftCaptureVC new] animated:YES];
    }
}
@end

@implementation DYSLocalGiftRareVC
- (instancetype)init {
    return [super initWithStyle:UITableViewStyleInsetGrouped];
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"稀有礼物捕获库";
    self.navigationItem.rightBarButtonItem =
        [[UIBarButtonItem alloc] initWithTitle:@"清空"
            style:UIBarButtonItemStylePlain target:self
            action:@selector(clearAll)];
}
- (void)clearAll {
    SaveArr(@"dys.localGift.rare", @[]);
    [self.tableView reloadData];
}
- (NSInteger)tableView:(UITableView *)tv
    numberOfRowsInSection:(NSInteger)s {
    return MAX(1, (NSInteger)JSONArr(@"dys.localGift.rare").count);
}
- (NSString *)tableView:(UITableView *)tv
    titleForFooterInSection:(NSInteger)s {
    return @"在直播间内看到他人送出的高价值/御龙/神秘/皮肤大礼时会自动"
        @"收录于此。点按任意已收录礼物可在当前直播间免费重放特效"
        @"（零扣真钻）。";
}
- (UITableViewCell *)tableView:(UITableView *)tv
    cellForRowAtIndexPath:(NSIndexPath *)ip {
    NSArray *rare = JSONArr(@"dys.localGift.rare");
    if (!rare.count)
        return Cell(tv, @"sub", UITableViewCellStyleSubtitle,
            @"暂未捕获到稀有大礼",
            @"开启本地刷礼物后进入直播间，看到他人送出 ≥1000 钻或稀有特效礼物将自动收藏",
            @"sparkles");
    NSDictionary *r = rare[ip.row];
    return Cell(tv, @"sub", UITableViewCellStyleSubtitle,
        [NSString stringWithFormat:@"%@（%@ 钻）", r[@"name"], r[@"price"]],
        [NSString stringWithFormat:@"ID: %@ · 捕获于 %@ · 点按免费重放",
            r[@"giftId"], r[@"time"]], @"sparkles");
}
- (void)tableView:(UITableView *)tv
    didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [tv deselectRowAtIndexPath:ip animated:YES];
    NSArray *rare = JSONArr(@"dys.localGift.rare");
    if (!rare.count) return;
    if (!Gate()) {
        Toast(@"请先开启「开启本地刷礼物」开关");
        return;
    }
    NSDictionary *r = rare[ip.row];
    // 免费重放:不扣虚拟余额,直接构造假消息
    long long saved = Balance();
    [DYSLocalGift localSendGift:@{@"giftId": r[@"giftId"] ?: @0,
        @"name": r[@"name"] ?: @"稀有礼物",
        @"diamondCount": r[@"price"] ?: @0,
        @"effectId": r[@"effectId"] ?: @0} count:1 toUser:nil];
    SetBalance(saved);
}
@end

@implementation DYSLocalGiftCaptureVC
- (instancetype)init {
    return [super initWithStyle:UITableViewStyleInsetGrouped];
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"捕捉直播数据";
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)tv { return 3; }
- (NSInteger)tableView:(UITableView *)tv
    numberOfRowsInSection:(NSInteger)s {
    return s == 2 ? 2 : 4;
}
- (NSString *)tableView:(UITableView *)tv
    titleForHeaderInSection:(NSInteger)s {
    return @[@"捕捉与原生元素开关", @"实时捕捉成果", @"数据管理"][s];
}
- (NSString *)tableView:(UITableView *)tv
    titleForFooterInSection:(NSInteger)s {
    if (s == 0) return @"在任意热门直播间停留片刻，插件将自动捕捉神秘人"
        @"原生元素、左上角高价值送礼横幅、评论区高阶财富等级徽章以及"
        @"未收录礼物的特效数据，并在本地刷礼与公屏发言时原生复刻。";
    return nil;
}
- (UITableViewCell *)tableView:(UITableView *)tv
    cellForRowAtIndexPath:(NSIndexPath *)ip {
    if (ip.section == 0) {
        NSArray *rows = @[
            @[@"开启直播数据自动捕捉",
              @"静默采集神秘人、高价值横幅、评论等级徽章与缺失礼物特效",
              @"antenna.radiowaves.left.and.right",
              @"dys.localGift.captureOn", @YES],
            @[@"伪装成神秘人",
              @"开启后使用捕捉到的神秘人头像、匿名标识与专属横幅",
              @"theatermasks.fill", @"dys.localGift.mysteryOn", @NO],
            @[@"评论区等级徽章更改",
              [NSString stringWithFormat:
                  @"用捕捉到的原生高阶徽章渲染自己评论（目标 Lv.%ld）",
                  (long)WealthLevel()],
              @"rosette", @"dys.localGift.badgeOn", @NO],
            @[@"原生高价值送礼横幅 & 缺特效补全",
              @"刷礼时自动挂载捕捉到的左上角豪华横幅与完整特效 ID",
              @"sparkles", @"dys.localGift.nativeBannerOn", @YES]];
        NSArray *r = rows[ip.row];
        UITableViewCell *c = Cell(tv, @"sw", UITableViewCellStyleSubtitle,
            r[0], r[1], r[2]);
        c.selectionStyle = UITableViewCellSelectionStyleNone;
        NSString *key = r[3];
        BOOL def = [r[4] boolValue];
        c.accessoryView = SwitchFor(B(key, def), ^(BOOL on) {
            [DYSSettings setBool:on forKey:key];
        });
        return c;
    }
    if (ip.section == 1) {
        NSUInteger mystery =
            (NSUInteger)D(@"dys.localGift.captureMysteryCount", 0);
        NSArray *rows = @[
            @[@"神秘人原生元素",
              mystery ? [NSString stringWithFormat:@"已捕捉 (%lu次)",
                            (unsigned long)mystery] : @"待捕捉",
              @"person.fill.questionmark"],
            @[@"左上角高价值送礼横幅",
              [NSString stringWithFormat:@"%lu 套",
                  (unsigned long)D(@"dys.localGift.captureBannerCount", 0)],
              @"rectangle.topthird.inset.filled"],
            @[@"评论区等级徽章库",
              [NSString stringWithFormat:@"%lu 个等级",
                  (unsigned long)D(@"dys.localGift.captureBadgeCount", 0)],
              @"medal.fill"],
            @[@"缺失/限定礼物特效库",
              [NSString stringWithFormat:@"%lu 款礼物",
                  (unsigned long)D(@"dys.localGift.captureEffectCount", 0)],
              @"wand.and.stars"]];
        NSArray *r = rows[ip.row];
        return Cell(tv, @"val", (UITableViewCellStyle)1,
            r[0], r[1], r[2]);
    }
    NSArray *rows = @[
        @[@"查看 / 复制直播捕捉详情报告", @"doc.text.magnifyingglass"],
        @[@"清空已捕捉的直播数据缓存", @"trash.fill"]];
    NSArray *r = rows[ip.row];
    UITableViewCell *c = Cell(tv, @"val", (UITableViewCellStyle)1,
        r[0], nil, r[1]);
    c.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    return c;
}
- (void)tableView:(UITableView *)tv
    didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [tv deselectRowAtIndexPath:ip animated:YES];
    if (ip.section != 2) return;
    if (ip.row == 0) {
        NSMutableString *report = [NSMutableString stringWithFormat:
            @"1) 神秘人原生元素：%@（昵称=%@，捕获次数=%lu）\n"
            @"2) 左上角送礼横幅：%lu 套\n3) 评论区等级徽章：%lu 个\n"
            @"4) 已捕捉礼物特效与横幅：%lu 款\n",
            D(@"dys.localGift.captureMysteryCount", 0) > 0
                ? @"已捕捉" : @"待捕捉",
            [DYSSettings stringForKey:@"dys.localGift.mysteryName"]
                ?: @"-",
            (unsigned long)D(@"dys.localGift.captureMysteryCount", 0),
            (unsigned long)D(@"dys.localGift.captureBannerCount", 0),
            (unsigned long)D(@"dys.localGift.captureBadgeCount", 0),
            (unsigned long)JSONArr(@"dys.localGift.rare").count];
        for (NSDictionary *r in JSONArr(@"dys.localGift.rare"))
            [report appendFormat:@"   - %@ (ID:%@ · %@钻 · 特效:%@)\n",
                r[@"name"], r[@"giftId"], r[@"price"], r[@"effectId"]];
        UIAlertController *a = [UIAlertController
            alertControllerWithTitle:@"捕捉直播数据详情" message:report
            preferredStyle:UIAlertControllerStyleAlert];
        [a addAction:[UIAlertAction actionWithTitle:@"复制报告"
            style:UIAlertActionStyleDefault handler:^(UIAlertAction *act) {
                UIPasteboard.generalPasteboard.string = report;
            }]];
        [a addAction:[UIAlertAction actionWithTitle:@"知道了"
            style:UIAlertActionStyleCancel handler:nil]];
        [self presentViewController:a animated:YES completion:nil];
    } else {
        SaveArr(@"dys.localGift.rare", @[]);
        for (NSString *k in @[@"captureMysteryCount",
                @"captureBannerCount", @"captureBadgeCount",
                @"captureEffectCount"])
            [DYSSettings setDouble:0
                forKey:[@"dys.localGift." stringByAppendingString:k]];
        [DYSSettings setString:@"" forKey:@"dys.localGift.mysteryName"];
        Toast(@"已清空所有捕捉的直播数据缓存");
        [self.tableView reloadData];
    }
}
@end



@interface UIViewController (DYSLocalGiftDismiss)
- (void)dismissSelf;
@end
@implementation UIViewController (DYSLocalGiftDismiss)
- (void)dismissSelf {
    [self dismissViewControllerAnimated:YES completion:nil];
}
@end

__attribute__((constructor))
static void DYSRegisterLocalGift(void) {
    [DYSModuleRegistry registerModule:@"LocalGift" stage:1 installer:^{
        [DYSLocalGift install];
    }];
}