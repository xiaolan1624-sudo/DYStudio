#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

// 无水印视频 / 图集 / 原声 / 头像保存工具：
// 注入分享面板「存无水印」按钮，支持多画质档位选择、图集单张/多张勾选保存。
@interface DYSMediaSaver : NSObject
+ (void)install;
@end

NS_ASSUME_NONNULL_END
