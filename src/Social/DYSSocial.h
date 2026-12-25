#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

// 模块 7：消息社交与隐私（私信防撤回 + 撤回存档、评论区图片保存、隐藏正在输入、拦截已读回执）
@interface DYSSocial : NSObject
+ (void)install;
+ (void)presentFrom:(UIViewController *)host;
@end

NS_ASSUME_NONNULL_END
