#import "DYSDiagnostics.h"
#import "DYSModuleRegistry.h"
#import "DYSSwizzle.h"
#import "DYSUtils.h"
#import <objc/runtime.h>

@implementation DYSDiagnostics

+ (NSString *)buildReport {
    NSBundle *main = NSBundle.mainBundle;
    NSString *bid = main.bundleIdentifier ?: @"unknown";
    NSString *ver = main.infoDictionary[@"CFBundleShortVersionString"] ?: @"unknown";
    NSString *build = main.infoDictionary[@"CFBundleVersion"] ?: @"";

    NSMutableString *out = [NSMutableString stringWithFormat:
        @"DYStudio v2.0.0 运行时自检报告\n"
        @"宿主：%@ (%@ / %@)\n"
        @"已注册模块：%@\n\n"
        @"--- 关键类与方法探测 ---\n",
        bid, ver, build,
        [[DYSModuleRegistry registeredModuleNames] componentsJoinedByString:@", "]];

    NSArray<NSArray<NSString *> *> *probes = @[
        @[@"AWEUserModel", @"nickname"],
        @[@"AWEUserModel", @"uniqueID"],
        @[@"AWEUserModel", @"followerCount"],
        @[@"AWEUserModel", @"totalFavorited"],
        @[@"AWEUserModel", @"avatarLarger"],
        @[@"AWEUserModel", @"ipLocation"],
        @[@"AWEUserHomeViewControllerV2", @"viewDidAppear:"],
        @[@"AWEUserDetailViewControllerV2", @"viewDidAppear:"],
        @[@"AWEProfilePullRefreshComponent", @"endRefreshAnimation"],
        @[@"AWEUserContextManager", @"sharedInstance"],
        @[@"AWEAccountManager", @"sharedInstance"],
        @[@"AWESharePanelController", @"p_setupUI"],
        @[@"AWESettingsViewModel", @"sectionDataArray"],
        @[@"AWELiveModuleService", @"sendGiftWithParams:diamondCount:completion:"],
        @[@"HTSLiveGiftMessage", @"giftID"],
        @[@"IESLiveGiftPanelDataSharing", @"room"],
        @[@"IESLiveGiftAnimationRouter", @"dispatchGiftMessage:"],
        @[@"AWEListDataController", @"setDataSource:"],
        @[@"AWETabBar", @"layoutSubviews"],
        @[@"AWEAwemePlayVideoViewController", @"setPlaybackRate:"],
        @[@"AWEPlayInteractionProgressController", @"isNeedHiddenProgressSliderUnderView"],
        @[@"AWEIMMessageListViewController", @"handleRecallMessage:"]
    ];

    NSInteger hit = 0;
    for (NSArray<NSString *> *p in probes) {
        Class cls = DYSClass(p[0]);
        SEL sel = NSSelectorFromString(p[1]);
        BOOL clsOK = (cls != Nil);
        BOOL selOK = clsOK && (class_getInstanceMethod(cls, sel) != NULL ||
                               class_getClassMethod(cls, sel) != NULL);
        if (selOK) hit++;
        [out appendFormat:@"%@ %@ :: %@\n",
            selOK ? @"✓" : (clsOK ? @"△(类在/方法异)" : @"✗(未找到类)"),
            p[0], p[1]];
    }
    [out appendFormat:@"\n总命中：%ld / %lu\n", (long)hit, (unsigned long)probes.count];
    return out;
}

+ (void)presentFrom:(UIViewController *)host {
    UIViewController *vc = host ?: DYSTopViewController();
    if (!vc) return;
    NSString *report = [self buildReport];
    UIAlertController *al = [UIAlertController alertControllerWithTitle:@"41.6 运行时自检"
                                                                message:report
                                                         preferredStyle:UIAlertControllerStyleAlert];
    [al addAction:[UIAlertAction actionWithTitle:@"复制报告" style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a) {
        UIPasteboard.generalPasteboard.string = report;
        DYSShowToast(@"已复制自检报告");
    }]];
    [al addAction:[UIAlertAction actionWithTitle:@"关闭" style:UIAlertActionStyleCancel handler:nil]];
    [vc presentViewController:al animated:YES completion:nil];
}

@end
