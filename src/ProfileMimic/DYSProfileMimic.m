#import "DYSProfileMimic.h"
#import "DYSProfileMimicEditorVC.h"
#import "../Core/DYSModuleRegistry.h"
#import "../Core/DYSSettings.h"
#import "../Core/DYSSwizzle.h"
#import "../Core/DYSUtils.h"
#import <objc/runtime.h>
#import <objc/message.h>

// 原生方法 IMP 保存
static IMP gOrigNickname;
static IMP gOrigUniqueID;
static IMP gOrigShortID;
static IMP gOrigSignature;
static IMP gOrigIPLocation;
static IMP gOrigFollowerCount;
static IMP gOrigFollowingCount;
static IMP gOrigTotalFavorited;
static IMP gOrigAwemeCount;
static IMP gOrigCustomVerify;
static IMP gOrigVerificationType;
static IMP gOrigAvatarThumb;
static IMP gOrigAvatarMedium;
static IMP gOrigAvatarLarger;
static IMP gOrigVCViewDidAppear;
static IMP gOrigPullRefreshEnd;

// 缓存配置，避免在高频 getter 中重复解析 JSON
static NSString *gCachedJSON;
static NSDictionary *gCachedData;
static BOOL gCachedEnabled;
static NSString *gCachedSelfUID;
static NSString *gCachedAvatarPath;

static void DYSRefreshMimicCache(void) {
    gCachedEnabled = [DYSSettings boolForKey:DYSKeyProfileMimicEnabled default:NO];
    NSString *json = [DYSSettings stringForKey:DYSKeyProfileMimicDataJSON];
    if (![json isEqualToString:gCachedJSON]) {
        gCachedJSON = [json copy];
        gCachedData = [DYSSettings dictionaryForJSONKey:DYSKeyProfileMimicDataJSON];
    }
    gCachedAvatarPath = [DYSSettings stringForKey:DYSKeyProfileMimicAvatarPath];
}

// 获取当前登录账号的 UID（多版本候选类兼容）
static NSString *DYSCurrentLoginUID(void) {
    if (gCachedSelfUID.length) return gCachedSelfUID;
    NSArray<NSString *> *mgrClasses = @[
        @"AWEUserContextManager",
        @"AWEAccountManager",
        @"AWEUserService",
        @"AWEUserCenter",
        @"IESLiveAccountService"
    ];
    for (NSString *clsName in mgrClasses) {
        Class cls = DYSClass(clsName);
        if (!cls) continue;
        id mgr = nil;
        for (NSString *selName in @[@"sharedInstance", @"sharedManager", @"defaultManager"]) {
            SEL sel = NSSelectorFromString(selName);
            if ([cls respondsToSelector:sel]) {
                mgr = ((id (*)(id, SEL))objc_msgSend)(cls, sel);
                if (mgr) break;
            }
        }
        if (!mgr) continue;
        id user = DYSSafeValue(mgr, @[@"currentUser", @"user", @"loginUser", @"currentLoginUser"]);
        NSString *uid = [DYSSafeValue(user, @[@"userID", @"uid", @"userId"]) description];
        if (uid.length > 2) {
            gCachedSelfUID = uid;
            return uid;
        }
    }
    return nil;
}

// 判断一个 AWEUserModel 是否为当前登录用户本人
static BOOL DYSIsSelfUserModel(id userObj) {
    if (!userObj) return NO;
    // 防重入保护
    static const void *kCheckingKey = &kCheckingKey;
    if (objc_getAssociatedObject(userObj, kCheckingKey)) return NO;
    objc_setAssociatedObject(userObj, kCheckingKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    BOOL match = NO;
    @try {
        // 优先走原生 isMe / isCurrentUser 属性（如存在）
        for (NSString *selName in @[@"isMe", @"isCurrentUser"]) {
            SEL sel = NSSelectorFromString(selName);
            if ([userObj respondsToSelector:sel]) {
                BOOL r = ((BOOL (*)(id, SEL))objc_msgSend)(userObj, sel);
                if (r) { match = YES; break; }
            }
        }
        if (!match) {
            NSString *selfUID = DYSCurrentLoginUID();
            if (selfUID.length) {
                NSString *objUID = [DYSSafeValue(userObj, @[@"userID", @"uid", @"userId"]) description];
                if (objUID.length && [objUID isEqualToString:selfUID]) {
                    match = YES;
                }
            }
        }
    } @catch (__unused NSException *e) {
        match = NO;
    }
    objc_setAssociatedObject(userObj, kCheckingKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return match;
}

static BOOL DYSShouldApplyToUser(id userObj) {
    if (!gCachedEnabled || !gCachedData.count) return NO;
    return DYSIsSelfUserModel(userObj);
}

// ---- AWEUserModel 属性 Swizzle IMP ----

static id DYSHookNickname(id self, SEL _cmd) {
    id orig = gOrigNickname ? ((id (*)(id, SEL))gOrigNickname)(self, _cmd) : nil;
    if (DYSShouldApplyToUser(self)) {
        NSString *v = gCachedData[@"nickname"];
        if ([v isKindOfClass:[NSString class]] && v.length) return v;
    }
    return orig;
}

static id DYSHookUniqueID(id self, SEL _cmd) {
    id orig = gOrigUniqueID ? ((id (*)(id, SEL))gOrigUniqueID)(self, _cmd) : nil;
    if (DYSShouldApplyToUser(self)) {
        NSString *v = gCachedData[@"uniqueId"];
        if ([v isKindOfClass:[NSString class]] && v.length) return v;
    }
    return orig;
}

static id DYSHookShortID(id self, SEL _cmd) {
    id orig = gOrigShortID ? ((id (*)(id, SEL))gOrigShortID)(self, _cmd) : nil;
    if (DYSShouldApplyToUser(self)) {
        NSString *v = gCachedData[@"uniqueId"];
        if ([v isKindOfClass:[NSString class]] && v.length) return v;
    }
    return orig;
}

static id DYSHookSignature(id self, SEL _cmd) {
    id orig = gOrigSignature ? ((id (*)(id, SEL))gOrigSignature)(self, _cmd) : nil;
    if (DYSShouldApplyToUser(self)) {
        NSString *v = gCachedData[@"signature"];
        if ([v isKindOfClass:[NSString class]] && v.length) return v;
    }
    return orig;
}

static id DYSHookIPLocation(id self, SEL _cmd) {
    id orig = gOrigIPLocation ? ((id (*)(id, SEL))gOrigIPLocation)(self, _cmd) : nil;
    if (DYSShouldApplyToUser(self)) {
        NSString *v = gCachedData[@"ipLocation"];
        if ([v isKindOfClass:[NSString class]] && v.length) return v;
    }
    return orig;
}

static id DYSHookNumberField(id self, SEL _cmd, IMP origImp, NSString *key) {
    id orig = origImp ? ((id (*)(id, SEL))origImp)(self, _cmd) : nil;
    if (DYSShouldApplyToUser(self)) {
        id raw = gCachedData[key];
        if (raw && [raw description].length) {
            long long val = [[raw description] longLongValue];
            if (val >= 0) return @(val);
        }
    }
    return orig;
}

static id DYSHookFollowerCount(id self, SEL _cmd) {
    return DYSHookNumberField(self, _cmd, gOrigFollowerCount, @"followerCount");
}
static id DYSHookFollowingCount(id self, SEL _cmd) {
    return DYSHookNumberField(self, _cmd, gOrigFollowingCount, @"followingCount");
}
static id DYSHookTotalFavorited(id self, SEL _cmd) {
    return DYSHookNumberField(self, _cmd, gOrigTotalFavorited, @"totalFavorited");
}
static id DYSHookAwemeCount(id self, SEL _cmd) {
    return DYSHookNumberField(self, _cmd, gOrigAwemeCount, @"awemeCount");
}

static id DYSHookCustomVerify(id self, SEL _cmd) {
    id orig = gOrigCustomVerify ? ((id (*)(id, SEL))gOrigCustomVerify)(self, _cmd) : nil;
    if (DYSShouldApplyToUser(self)) {
        NSString *v = gCachedData[@"customVerify"];
        if ([v isKindOfClass:[NSString class]] && v.length) return v;
    }
    return orig;
}

static NSInteger DYSHookVerificationType(id self, SEL _cmd) {
    NSInteger orig = gOrigVerificationType ? ((NSInteger (*)(id, SEL))gOrigVerificationType)(self, _cmd) : 0;
    if (DYSShouldApplyToUser(self)) {
        id raw = gCachedData[@"verificationType"];
        if (raw && [raw description].length) {
            return [raw integerValue];
        }
    }
    return orig;
}

// 构造替换头像的 AWEURLModel（优先使用本地相册图片 file:// URL，其次使用克隆的头像 URL）
static id DYSBuildAvatarURLModel(id origModel) {
    NSString *urlStr = nil;
    if (gCachedAvatarPath.length && [[NSFileManager defaultManager] fileExistsAtPath:gCachedAvatarPath]) {
        urlStr = [NSURL fileURLWithPath:gCachedAvatarPath].absoluteString;
    } else {
        NSString *remote = gCachedData[@"avatarURL"];
        if ([remote isKindOfClass:[NSString class]] && remote.length) {
            urlStr = remote;
        }
    }
    if (!urlStr.length) return origModel;

    Class urlModelCls = origModel ? [origModel class] : DYSClass(@"AWEURLModel");
    if (!urlModelCls) return origModel;
    id fake = [[urlModelCls alloc] init];
    NSArray *list = @[urlStr];
    DYSSafeSetValue(fake, list, @"originURLList");
    DYSSafeSetValue(fake, list, @"URLList");
    DYSSafeSetValue(fake, list, @"urlList");
    DYSSafeSetValue(fake, urlStr, @"URI");
    return fake;
}

static id DYSHookAvatarThumb(id self, SEL _cmd) {
    id orig = gOrigAvatarThumb ? ((id (*)(id, SEL))gOrigAvatarThumb)(self, _cmd) : nil;
    return DYSShouldApplyToUser(self) ? DYSBuildAvatarURLModel(orig) : orig;
}
static id DYSHookAvatarMedium(id self, SEL _cmd) {
    id orig = gOrigAvatarMedium ? ((id (*)(id, SEL))gOrigAvatarMedium)(self, _cmd) : nil;
    return DYSShouldApplyToUser(self) ? DYSBuildAvatarURLModel(orig) : orig;
}
static id DYSHookAvatarLarger(id self, SEL _cmd) {
    id orig = gOrigAvatarLarger ? ((id (*)(id, SEL))gOrigAvatarLarger)(self, _cmd) : nil;
    return DYSShouldApplyToUser(self) ? DYSBuildAvatarURLModel(orig) : orig;
}

// ---- 他人主页「模仿主页」快捷克隆按钮 + 「我」主页下拉恢复检测 ----

static const NSInteger kDYSCloneBtnTag = 0x44595343;

static id DYSExtractUserFromVC(UIViewController *vc) {
    id user = DYSSafeValue(vc, @[@"user", @"userModel", @"author", @"profileModel", @"model"]);
    id inner = DYSSafeValue(user, @[@"user", @"userModel", @"author"]);
    return inner ?: user;
}

static NSString *DYSFirstURLFromModel(id urlModel) {
    if ([urlModel isKindOfClass:[NSString class]]) return urlModel;
    id list = DYSSafeValue(urlModel, @[@"originURLList", @"URLList", @"urlList", @"url_list"]);
    if ([list isKindOfClass:[NSArray class]]) {
        for (id s in list) {
            if ([s isKindOfClass:[NSString class]] && [s length]) return s;
        }
    }
    return nil;
}

static void DYSCaptureAndConfirmFromVC(UIViewController *vc) {
    id user = DYSExtractUserFromVC(vc);
    NSString *nick = [DYSSafeValue(user, @[@"nickname", @"nickName", @"name"]) description] ?: @"";
    if (!nick.length) {
        DYSShowToast(@"未能读取该主页资料，请稍等页面加载完成后重试");
        return;
    }
    NSString *uniqueId = [DYSSafeValue(user, @[@"uniqueID", @"uniqueId", @"shortID", @"shortId"]) description] ?: @"";
    NSString *sig = [DYSSafeValue(user, @[@"signature", @"bio"]) description] ?: @"";
    NSString *ip = [DYSSafeValue(user, @[@"ipLocation", @"ip_location"]) description] ?: @"";
    NSString *likes = [DYSSafeValue(user, @[@"totalFavorited", @"favoritingCount"]) description] ?: @"0";
    NSString *following = [DYSSafeValue(user, @[@"followingCount"]) description] ?: @"0";
    NSString *followers = [DYSSafeValue(user, @[@"followerCount", @"fansCount"]) description] ?: @"0";
    NSString *works = [DYSSafeValue(user, @[@"awemeCount", @"worksCount"]) description] ?: @"0";
    NSString *verify = [DYSSafeValue(user, @[@"customVerify", @"enterpriseVerifyReason"]) description] ?: @"";
    NSInteger verifyType = [DYSSafeValue(user, @[@"verificationType"]) integerValue];
    NSString *avatar = DYSFirstURLFromModel(DYSSafeValue(user, @[@"avatarLarger", @"avatarMedium", @"avatarThumb"]));

    NSMutableDictionary *dict = [NSMutableDictionary dictionary];
    dict[@"nickname"] = nick;
    dict[@"uniqueId"] = uniqueId;
    dict[@"signature"] = sig;
    dict[@"ipLocation"] = ip;
    dict[@"totalFavorited"] = likes;
    dict[@"followingCount"] = following;
    dict[@"followerCount"] = followers;
    dict[@"awemeCount"] = works;
    dict[@"customVerify"] = verify;
    dict[@"verificationType"] = @(verifyType);
    if (avatar.length) dict[@"avatarURL"] = avatar;

    NSString *msg = [NSString stringWithFormat:
        @"昵称：%@\n抖音号：%@\n获赞 %@ · 关注 %@ · 粉丝 %@ · 作品 %@\n"
        @"IP 属地：%@\n\n仅在本机替换「我」主页的展示信息，不修改服务器真实数据。\n"
        @"可在「我」主页下拉刷新或插件设置中一键恢复。",
        nick, uniqueId.length ? uniqueId : @"—",
        DYSFormatCount(likes.longLongValue),
        DYSFormatCount(following.longLongValue),
        DYSFormatCount(followers.longLongValue),
        works, ip.length ? ip : @"—"];

    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"一键克隆主页资料"
                                                                   message:msg
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"确认并开启模仿" style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a) {
        [DYSProfileMimic clearCustomAvatarImage];
        [DYSProfileMimic saveMimicData:dict];
        [DYSSettings setBool:YES forKey:DYSKeyProfileMimicEnabled];
        DYSShowToast([NSString stringWithFormat:@"已克隆「%@」，切换到「我」主页生效", nick]);
    }]];
    [alert addAction:[UIAlertAction actionWithTitle:@"导入并微调" style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a) {
        [DYSProfileMimic clearCustomAvatarImage];
        [DYSProfileMimic saveMimicData:dict];
        [DYSSettings setBool:YES forKey:DYSKeyProfileMimicEnabled];
        [DYSProfileMimic presentEditorFrom:vc];
    }]];
    [vc presentViewController:alert animated:YES completion:nil];
}

static BOOL DYSIsOtherProfileVC(UIViewController *vc) {
    NSString *cls = NSStringFromClass([vc class]);
    if (!([cls containsString:@"UserProfile"] || [cls containsString:@"UserDetail"] || [cls containsString:@"OtherProfile"])) {
        return NO;
    }
    id user = DYSExtractUserFromVC(vc);
    if (!user) return NO;
    return !DYSIsSelfUserModel(user);
}

static BOOL DYSIsSelfProfileVC(UIViewController *vc) {
    NSString *cls = NSStringFromClass([vc class]);
    return [cls containsString:@"UserHome"] || [cls containsString:@"MineViewController"] || [cls containsString:@"ProfileMe"];
}

static void DYSHookProfileViewDidAppear(id self, SEL _cmd, BOOL animated) {
    if (gOrigVCViewDidAppear) {
        ((void (*)(id, SEL, BOOL))gOrigVCViewDidAppear)(self, _cmd, animated);
    }
    if (![self isKindOfClass:[UIViewController class]]) return;
    UIViewController *vc = (UIViewController *)self;

    // 顺手缓存当前登录用户 UID
    if (DYSIsSelfProfileVC(vc)) {
        id user = DYSExtractUserFromVC(vc);
        NSString *uid = [DYSSafeValue(user, @[@"userID", @"uid", @"userId"]) description];
        if (uid.length > 2) gCachedSelfUID = uid;
        return;
    }

    // 他人主页挂载「模仿」胶囊按钮
    BOOL showClone = [DYSSettings boolForKey:DYSKeyProfileMimicShowClone default:YES];
    UIView *oldBtn = [vc.view viewWithTag:kDYSCloneBtnTag];
    if (!showClone || !DYSIsOtherProfileVC(vc)) {
        oldBtn.hidden = YES;
        return;
    }
    if (!oldBtn) {
        UIButton *btn = [UIButton buttonWithType:UIButtonTypeSystem];
        btn.tag = kDYSCloneBtnTag;
        [btn setTitle:@" 模仿主页 " forState:UIControlStateNormal];
        [btn setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
        btn.titleLabel.font = [UIFont systemFontOfSize:12.5 weight:UIFontWeightSemibold];
        btn.backgroundColor = [UIColor.blackColor colorWithAlphaComponent:0.55];
        btn.layer.cornerRadius = 15;
        btn.layer.borderWidth = 0.5;
        btn.layer.borderColor = [UIColor.whiteColor colorWithAlphaComponent:0.25].CGColor;
        CGFloat topY = vc.view.safeAreaInsets.top + 54;
        btn.frame = CGRectMake(vc.view.bounds.size.width - 96, topY, 82, 30);
        btn.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleBottomMargin;
        __weak UIViewController *weakVC = vc;
        [btn addAction:[UIAction actionWithHandler:^(__unused __kindof UIAction *action) {
            if (weakVC) DYSCaptureAndConfirmFromVC(weakVC);
        }] forControlEvents:UIControlEventTouchUpInside];
        [vc.view addSubview:btn];
        oldBtn = btn;
    }
    oldBtn.hidden = NO;
    [vc.view bringSubviewToFront:oldBtn];
}

// 下拉刷新检测：仅在「主页模仿」生效且开启「下拉恢复」时检查当前窗口 ScrollView
static NSTimer *gPullCheckTimer;
static void DYSScanPullDown(UIView *v, BOOL *pulled) {
    if (*pulled) return;
    if ([v isKindOfClass:[UIScrollView class]]) {
        UIScrollView *sv = (UIScrollView *)v;
        if (sv.isDragging && sv.contentOffset.y < -115) {
            *pulled = YES;
            return;
        }
    }
    for (UIView *sub in v.subviews) DYSScanPullDown(sub, pulled);
}

static void DYSHookPullRefreshEnd(id self, SEL _cmd) {
    if (gOrigPullRefreshEnd) {
        ((void (*)(id, SEL))gOrigPullRefreshEnd)(self, _cmd);
    }
    if (gCachedEnabled && gCachedData.count > 0 &&
        [DYSSettings boolForKey:DYSKeyProfileMimicPullReset default:YES]) {
        UIViewController *top = DYSTopViewController();
        if (top && DYSIsSelfProfileVC(top)) {
            [DYSProfileMimic restoreOriginalProfile];
            DYSShowToast(@"已下拉刷新恢复真实主页");
        }
    }
}

static void DYSUpdatePullTimer(void) {
    BOOL need = gCachedEnabled && gCachedData.count > 0 &&
                [DYSSettings boolForKey:DYSKeyProfileMimicPullReset default:YES];
    if (need && !gPullCheckTimer) {
        gPullCheckTimer = [NSTimer scheduledTimerWithTimeInterval:0.6 repeats:YES block:^(__unused NSTimer *t) {
            UIViewController *top = DYSTopViewController();
            if (!top || !DYSIsSelfProfileVC(top)) return;
            BOOL pulled = NO;
            DYSScanPullDown(top.view, &pulled);
            if (pulled) {
                [DYSProfileMimic restoreOriginalProfile];
                DYSShowToast(@"已下拉恢复真实主页");
            }
        }];
    } else if (!need && gPullCheckTimer) {
        [gPullCheckTimer invalidate];
        gPullCheckTimer = nil;
    }
}

@implementation DYSProfileMimic

+ (void)install {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        DYSRefreshMimicCache();
        [[NSNotificationCenter defaultCenter] addObserverForName:DYSSettingsChangedNotification
                                                          object:nil
                                                           queue:[NSOperationQueue mainQueue]
                                                      usingBlock:^(__unused NSNotification *note) {
            DYSRefreshMimicCache();
            DYSUpdatePullTimer();
        }];

        Class userCls = DYSClass(@"AWEUserModel");
        if (userCls) {
            DYSSwizzle(userCls, NSSelectorFromString(@"nickname"), (IMP)DYSHookNickname, &gOrigNickname);
            DYSSwizzle(userCls, NSSelectorFromString(@"uniqueID"), (IMP)DYSHookUniqueID, &gOrigUniqueID);
            DYSSwizzle(userCls, NSSelectorFromString(@"shortID"), (IMP)DYSHookShortID, &gOrigShortID);
            DYSSwizzle(userCls, NSSelectorFromString(@"signature"), (IMP)DYSHookSignature, &gOrigSignature);
            DYSSwizzle(userCls, NSSelectorFromString(@"ipLocation"), (IMP)DYSHookIPLocation, &gOrigIPLocation);
            DYSSwizzle(userCls, NSSelectorFromString(@"followerCount"), (IMP)DYSHookFollowerCount, &gOrigFollowerCount);
            DYSSwizzle(userCls, NSSelectorFromString(@"followingCount"), (IMP)DYSHookFollowingCount, &gOrigFollowingCount);
            DYSSwizzle(userCls, NSSelectorFromString(@"totalFavorited"), (IMP)DYSHookTotalFavorited, &gOrigTotalFavorited);
            DYSSwizzle(userCls, NSSelectorFromString(@"awemeCount"), (IMP)DYSHookAwemeCount, &gOrigAwemeCount);
            DYSSwizzle(userCls, NSSelectorFromString(@"customVerify"), (IMP)DYSHookCustomVerify, &gOrigCustomVerify);
            DYSSwizzle(userCls, NSSelectorFromString(@"verificationType"), (IMP)DYSHookVerificationType, &gOrigVerificationType);
            DYSSwizzle(userCls, NSSelectorFromString(@"avatarThumb"), (IMP)DYSHookAvatarThumb, &gOrigAvatarThumb);
            DYSSwizzle(userCls, NSSelectorFromString(@"avatarMedium"), (IMP)DYSHookAvatarMedium, &gOrigAvatarMedium);
            DYSSwizzle(userCls, NSSelectorFromString(@"avatarLarger"), (IMP)DYSHookAvatarLarger, &gOrigAvatarLarger);
        }

        DYSSwizzle([UIViewController class], @selector(viewDidAppear:),
                   (IMP)DYSHookProfileViewDidAppear, &gOrigVCViewDidAppear);
        DYSSwizzle(DYSClass(@"AWEProfilePullRefreshComponent"),
                   NSSelectorFromString(@"endRefreshAnimation"),
                   (IMP)DYSHookPullRefreshEnd, &gOrigPullRefreshEnd);
        DYSUpdatePullTimer();
    });
}

+ (BOOL)isActive {
    return [DYSSettings boolForKey:DYSKeyProfileMimicEnabled default:NO] &&
           [DYSSettings dictionaryForJSONKey:DYSKeyProfileMimicDataJSON].count > 0;
}

+ (NSMutableDictionary *)currentMimicData {
    NSDictionary *d = [DYSSettings dictionaryForJSONKey:DYSKeyProfileMimicDataJSON];
    return d ? [d mutableCopy] : [NSMutableDictionary dictionary];
}

+ (void)saveMimicData:(NSDictionary *)data {
    [DYSSettings setDictionary:data forJSONKey:DYSKeyProfileMimicDataJSON];
    DYSRefreshMimicCache();
    DYSUpdatePullTimer();
}

+ (void)restoreOriginalProfile {
    [DYSSettings setBool:NO forKey:DYSKeyProfileMimicEnabled];
    DYSRefreshMimicCache();
    DYSUpdatePullTimer();
}

+ (NSString *)saveCustomAvatarImage:(UIImage *)image {
    if (!image) return nil;
    NSData *jpeg = UIImageJPEGRepresentation(image, 0.9);
    if (!jpeg) return nil;
    NSString *path = [DYSStorageDirectory() stringByAppendingPathComponent:@"mimic_avatar.jpg"];
    if ([jpeg writeToFile:path atomically:YES]) {
        [DYSSettings setString:path forKey:DYSKeyProfileMimicAvatarPath];
        DYSRefreshMimicCache();
        return path;
    }
    return nil;
}

+ (UIImage *)loadCustomAvatarImage {
    NSString *path = [DYSSettings stringForKey:DYSKeyProfileMimicAvatarPath];
    if (path.length && [[NSFileManager defaultManager] fileExistsAtPath:path]) {
        return [UIImage imageWithContentsOfFile:path];
    }
    return nil;
}

+ (void)clearCustomAvatarImage {
    NSString *path = [DYSSettings stringForKey:DYSKeyProfileMimicAvatarPath];
    if (path.length) {
        [[NSFileManager defaultManager] removeItemAtPath:path error:nil];
    }
    [DYSSettings setString:@"" forKey:DYSKeyProfileMimicAvatarPath];
    DYSRefreshMimicCache();
}

+ (void)presentEditorFrom:(UIViewController *)host {
    UIViewController *target = host ?: DYSTopViewController();
    if (!target) return;
    DYSProfileMimicEditorVC *vc = [[DYSProfileMimicEditorVC alloc] initWithStyle:UITableViewStyleInsetGrouped];
    if (target.navigationController) {
        [target.navigationController pushViewController:vc animated:YES];
    } else {
        UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:vc];
        [target presentViewController:nav animated:YES completion:nil];
    }
}

@end

__attribute__((constructor))
static void DYSRegisterProfileMimic(void) {
    [DYSModuleRegistry registerModule:@"ProfileMimic" stage:1 installer:^{
        [DYSProfileMimic install];
    }];
}
