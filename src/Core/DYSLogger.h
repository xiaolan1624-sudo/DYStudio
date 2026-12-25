#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

// 真机测试日志中心（纯本机内存 + 沙盒落盘，绝不联网上报）：
// - 自动记录每一个 Swizzle Hook 的成功 / 缺类 / 缺方法状态
// - 记录分阶段启动、入口注入、主页模仿、本地礼物、无水印保存等运行时事件
// - 提供内置日志查看器，支持一键复制排错报告或导出 .log 文件
@interface DYSLogger : NSObject

+ (void)log:(NSString *)tag format:(NSString *)fmt, ... NS_FORMAT_FUNCTION(2, 3);

/// 由 DYSSwizzle 自动调用，记录每个 Hook 点的命中结果
+ (void)recordHookClass:(nullable NSString *)clsName
               selector:(nullable NSString *)selName
                 status:(NSString *)status; // @"OK" | @"MISS_CLASS" | @"MISS_SEL"

/// 汇总生成完整的一键排错报告（宿主版本 + Hook 命中汇总 + 失败列表 + 最近日志）
+ (NSString *)buildFullDiagnosticBundle;

/// 返回落盘日志文件路径（Documents/DYStudio/dystudio_debug.log）
+ (NSString *)logFilePath;

/// 清空内存与磁盘日志
+ (void)clearLogs;

/// 打开可视化真机测试日志中心
+ (void)presentViewerFrom:(nullable UIViewController *)host;

@end

#define DYSLog(tag, fmt, ...) [DYSLogger log:(tag) format:(fmt), ##__VA_ARGS__]

NS_ASSUME_NONNULL_END
