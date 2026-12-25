#import <Foundation/Foundation.h>

// 插件版本号（Makefile 通过 -DDYS_VERSION 注入，缺省回退）
#ifndef DYS_VERSION
#define DYS_VERSION "2.0.0"
#endif

// 配置变更通知，object 为发生变化的 key（批量变更时为 nil）
static NSString *const DYSSettingsChangedNotification = @"DYSSettingsChangedNotification";

// ---- 主页模仿 ----
static NSString *const DYSKeyProfileMimicEnabled    = @"dys.profileMimic.enabled";
static NSString *const DYSKeyProfileMimicShowClone  = @"dys.profileMimic.showCloneButton";
static NSString *const DYSKeyProfileMimicPullReset  = @"dys.profileMimic.pullToRestore";
static NSString *const DYSKeyProfileMimicDataJSON   = @"dys.profileMimic.dataJSON";
static NSString *const DYSKeyProfileMimicAvatarPath = @"dys.profileMimic.avatarPath";

// ---- 本地礼物 ----
static NSString *const DYSKeyLocalGiftEnabled       = @"dys.localGift.enabled";
static NSString *const DYSKeyLocalGiftDisclaimer    = @"dys.localGift.disclaimer";
static NSString *const DYSKeyLocalGiftBalance       = @"dys.localGift.balance";
static NSString *const DYSKeyLocalGiftBalanceInit   = @"dys.localGift.balanceInit";
static NSString *const DYSKeyLocalGiftWealthOn      = @"dys.localGift.wealthOn";
static NSString *const DYSKeyLocalGiftWealthLevel   = @"dys.localGift.wealthLevel";

// ---- 基础工具 ----
static NSString *const DYSKeyMediaNoWatermark       = @"dys.media.noWatermark";
static NSString *const DYSKeyMediaOneTapVideo       = @"dys.media.oneTapVideo";

// ---- 4. 界面净化 (Purify) ----
static NSString *const DYSKeyPurifyFilterAds        = @"dys.purify.filterAds";
static NSString *const DYSKeyPurifyFilterLive       = @"dys.purify.filterLive";
static NSString *const DYSKeyPurifyFilterShop       = @"dys.purify.filterShop";
static NSString *const DYSKeyPurifyHidePlusTab      = @"dys.purify.hidePlusTab";
static NSString *const DYSKeyPurifyHideRightRail    = @"dys.purify.hideRightRail";
static NSString *const DYSKeyPurifyPureMode         = @"dys.purify.pureMode";
static NSString *const DYSKeyPurifyBlockUpdate      = @"dys.purify.blockUpdate";

// ---- 5. 视频播放 (Playback) ----
static NSString *const DYSKeyPlayAutoNext           = @"dys.playback.autoNext";
static NSString *const DYSKeyPlayDefaultSpeed       = @"dys.playback.defaultSpeed";
static NSString *const DYSKeyPlayLongPressSpeed     = @"dys.playback.longPressSpeed";
static NSString *const DYSKeyPlayPauseOnComment     = @"dys.playback.pauseOnComment";
static NSString *const DYSKeyPlayShowTimeIP         = @"dys.playback.showTimeIP";
static NSString *const DYSKeyPlayConfirmLike        = @"dys.playback.confirmLike";
static NSString *const DYSKeyPlayConfirmFollow      = @"dys.playback.confirmFollow";
static NSString *const DYSKeyPlayAlwaysProgress     = @"dys.playback.alwaysProgress";

// ---- 6. 外观视觉 (Appearance) ----
static NSString *const DYSKeyAppearGlassTabBar      = @"dys.appear.glassTabBar";
static NSString *const DYSKeyAppearGlassPreset      = @"dys.appear.glassPreset";
static NSString *const DYSKeyAppearGlassClarity     = @"dys.appear.glassClarity";
static NSString *const DYSKeyAppearTopBarAlpha      = @"dys.appear.topBarAlpha";
static NSString *const DYSKeyAppearThemeAccent      = @"dys.appear.themeAccent";
static NSString *const DYSKeyAppearBgImagePath      = @"dys.appear.bgImagePath";
static NSString *const DYSKeyAppearBgAlpha          = @"dys.appear.bgAlpha";
static NSString *const DYSKeySystemPowerSave        = @"dys.system.powerSave";

// ---- 7. 消息社交 (Social) ----
static NSString *const DYSKeySocialAntiRecall       = @"dys.social.antiRecall";
static NSString *const DYSKeySocialCommentImgSave   = @"dys.social.commentImgSave";
static NSString *const DYSKeySocialHideTyping       = @"dys.social.hideTyping";
static NSString *const DYSKeySocialBlockReadReceipt = @"dys.social.blockReadReceipt";

// ---- 界面与入口 ----
static NSString *const DYSKeyShowFloatingBall       = @"dys.ui.showFloatingBall";
static NSString *const DYSKeyThreeFingerTap         = @"dys.ui.threeFingerTap";
static NSString *const DYSKeyBallX                  = @"dys.ui.ballX";
static NSString *const DYSKeyBallY                  = @"dys.ui.ballY";

// ---- 自建服务器更新检测 ----
static NSString *const DYSKeyUpdaterAutoCheck       = @"dys.updater.autoCheck";
static NSString *const DYSKeyUpdaterEndpointURL     = @"dys.updater.endpointURL";

@interface DYSSettings : NSObject
+ (BOOL)boolForKey:(NSString *)key default:(BOOL)def;
+ (double)doubleForKey:(NSString *)key default:(double)def;
+ (NSString *)stringForKey:(NSString *)key;
+ (NSDictionary *)dictionaryForJSONKey:(NSString *)key;

+ (void)setBool:(BOOL)v forKey:(NSString *)key;
+ (void)setDouble:(double)v forKey:(NSString *)key;
+ (void)setString:(NSString *)v forKey:(NSString *)key;
+ (void)setDictionary:(NSDictionary *)dict forJSONKey:(NSString *)key;
@end
