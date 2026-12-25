#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

// 关于作者展示页：展示插件信息与自愿跳转作者主页按钮（不强制锁定任何功能）。
@interface DYSAbout : NSObject
+ (void)presentFrom:(UIViewController *)host;
@end

NS_ASSUME_NONNULL_END
