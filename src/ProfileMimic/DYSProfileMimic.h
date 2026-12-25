#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

// 双模式主页模仿：
// 1. 一键克隆他人主页：在他人主页自动出现「模仿」胶囊按钮，点击抓取对方资料
// 2. 手动自定义编辑：独立编辑页修改头像/昵称/抖音号/简介/IP/粉丝/获赞/关注/作品/认证
// 仅作用于本机展示层（当前登录用户自己的 AWEUserModel），绝不修改服务器数据与 uid/secUid。
@interface DYSProfileMimic : NSObject

+ (void)install;

/// 当前是否处于生效的模仿状态（总开关开启 && 存在模仿配置）
+ (BOOL)isActive;

/// 读取当前模仿资料字典（可变副本）
+ (NSMutableDictionary *)currentMimicData;

/// 保存模仿资料并刷新通知
+ (void)saveMimicData:(NSDictionary *)data;

/// 清除模仿资料并关闭开关，恢复真实主页
+ (void)restoreOriginalProfile;

/// 保存从相册选取的本地头像图片，返回沙盒路径
+ (nullable NSString *)saveCustomAvatarImage:(UIImage *)image;

/// 读取已保存的本地自定义头像
+ (nullable UIImage *)loadCustomAvatarImage;

/// 清除本地自定义头像
+ (void)clearCustomAvatarImage;

/// 打开主页模仿管理与手动编辑页面
+ (void)presentEditorFrom:(UIViewController *)host;

@end

NS_ASSUME_NONNULL_END
