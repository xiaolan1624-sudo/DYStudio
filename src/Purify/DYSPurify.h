#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

// 模块 4：界面净化与信息流过滤（去广告/直播/电商、底栏加号隐藏、右侧栏净化、全图清屏、屏蔽更新）
@interface DYSPurify : NSObject
+ (void)install;
+ (void)presentFrom:(UIViewController *)host;
@end

NS_ASSUME_NONNULL_END
