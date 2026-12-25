#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

// DYStudio 主设置面板与三大入口：
// 1. 抖音「设置」页面右上角注入「DYStudio」入口按钮
// 2. 全局三指轻点手势呼出设置面板（默认开启，可关闭）
// 3. 可选悬浮球（默认关闭，支持拖动贴边与位置持久化）
@interface DYSSettingsPanel : NSObject
+ (void)installEntry;
+ (void)presentFrom:(nullable UIViewController *)host;
+ (void)refreshFloatingBall;
+ (void)refreshThreeFingerGesture;
@end

NS_ASSUME_NONNULL_END
