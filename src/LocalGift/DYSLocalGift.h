#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

// 直播间本地刷礼物 & 神豪/神秘人横幅模拟（零扣真钻，仅本机展示层特效）：
// - 拦截原生礼物面板发送链路，扣虚拟余额（默认 9,999,999）
// - 构造本地 HTSLiveGiftMessage 注入原生 giftAnimationRouter 播放全屏特效与连击托盘
// - 支持左上角送礼横幅、神豪进房横幅、稀有礼物捕获库、解锁锁定礼物、防充值弹窗
@interface DYSLocalGift : NSObject

+ (void)install;
+ (void)presentLocalGiftFrom:(UIViewController *)host;
+ (void)presentBannerFrom:(UIViewController *)host;

@end

NS_ASSUME_NONNULL_END
