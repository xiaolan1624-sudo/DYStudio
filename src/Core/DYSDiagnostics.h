#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

// 抖音 41.6.0 运行时自检：检测宿主版本、核心类与关键 Selector 命中情况，支持一键复制报告。
@interface DYSDiagnostics : NSObject
+ (NSString *)buildReport;
+ (void)presentFrom:(UIViewController *)host;
@end

NS_ASSUME_NONNULL_END
