#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

// 模块 6：外观视觉定制（底栏液态玻璃质感、顶栏透明度、主题强调色、自定义背景图）
@interface DYSAppearance : NSObject
+ (void)install;
+ (UIColor *)accentColor;
+ (void)presentFrom:(UIViewController *)host;
@end

NS_ASSUME_NONNULL_END
