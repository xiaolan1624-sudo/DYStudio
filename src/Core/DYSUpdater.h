#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

// 自建服务器版本更新检测（纯 GET 静态 version.json，不上报任何设备或账号信息）。
@interface DYSUpdater : NSObject

+ (NSString *)currentVersion;
+ (void)install;

/// 手动或自动检查更新；silent=YES 时仅在发现新版本时弹窗，无更新或网络失败静默忽略。
+ (void)checkForUpdatesSilent:(BOOL)silent from:(nullable UIViewController *)host;

/// 打开更新设置与手动检查页面
+ (void)presentFrom:(UIViewController *)host;

@end

NS_ASSUME_NONNULL_END
