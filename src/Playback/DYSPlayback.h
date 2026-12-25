#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

// 模块 5：视频播放增强（自动连播、默认/长按倍速、打开评论区暂停、发布时间与属地、点赞/关注防误触、进度条常驻）
@interface DYSPlayback : NSObject
+ (void)install;
+ (void)presentFrom:(UIViewController *)host;
@end

NS_ASSUME_NONNULL_END
