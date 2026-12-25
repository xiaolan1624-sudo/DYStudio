#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

// 配置备份、剪贴板导入、一键撤销与恢复默认（仅操作 dys.* 命名空间，绝不碰抖音自身配置）。
@interface DYSConfigBackup : NSObject
+ (void)presentFrom:(UIViewController *)host;
@end

NS_ASSUME_NONNULL_END
