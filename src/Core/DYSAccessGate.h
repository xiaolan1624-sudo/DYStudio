#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

// 本地授权口令门禁（防未授权盗用，纯本地 SHA-256 校验，不关联任何平台账号/关注）。
// 默认口令可在 DYSAccessGate.m 中自定义修改。
@interface DYSAccessGate : NSObject

/// 本机是否已通过口令验证
+ (BOOL)isUnlocked;

/// 若未解锁，在 host 上弹出本地口令验证框；通过后回调 onUnlocked
+ (void)ensureUnlockedFrom:(UIViewController *)host onUnlocked:(void (^)(void))onUnlocked;

/// 重新锁定（用于测试或移交设备）
+ (void)lock;

@end

NS_ASSUME_NONNULL_END
