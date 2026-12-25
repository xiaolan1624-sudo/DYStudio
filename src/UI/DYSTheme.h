#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

// DYStudio · 温暖活力琥珀风视觉系统（模仿 HJJHelper 琥珀炭黑卡片质感，统一全插件 UIKit 界面）
@interface DYSTheme : NSObject

+ (UIColor *)canvasBg;          // 深炭底 #111217
+ (UIColor *)cardBg;            // 暖炭卡片 #1C1E26
+ (UIColor *)cardHighlightBg;   // 按下态 #272A36
+ (UIColor *)cardBorder;        // 细微亮边
+ (UIColor *)amberAccent;       // 强调色（跟随主题色设置，默认琥珀橙 #F59E0B）
+ (UIColor *)amberSoftBg;       // 强调色微光底色
+ (UIColor *)amberLightText;    // 浅金文字 #FCD34D
+ (UIColor *)primaryText;       // 主文字 #F8FAFC
+ (UIColor *)secondaryText;     // 次文字 #94A3B8
+ (UIColor *)emeraldAccent;     // 状态绿 #10B981
+ (UIColor *)coralDanger;       // 警示红 #F43F5E

+ (void)applyAmberStyleToViewController:(UIViewController *)vc;
+ (void)applyAmberStyleToTableView:(UITableView *)tableView;
+ (void)styleCell:(UITableViewCell *)cell;
+ (UISwitch *)amberSwitchOn:(BOOL)isOn onChange:(void (^)(BOOL on))handler;
+ (nullable UIImage *)symbol:(NSString *)symbolName tint:(nullable UIColor *)tint;
+ (UIView *)buildHubHeroHeaderWithWidth:(CGFloat)width
                            versionText:(NSString *)versionText
                            statusPills:(NSArray<NSString *> *)pills;

@end

// 所有设置页统一继承此基类，自动获得深炭底、暖炭卡片、浅金分组头与琥珀开关样式
@interface DYSAmberTableViewController : UITableViewController
@end

NS_ASSUME_NONNULL_END
