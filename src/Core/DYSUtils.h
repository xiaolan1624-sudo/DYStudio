#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

// 安全获取当前活跃 KeyWindow（兼容 iOS 14+ 多 Scene）
UIWindow * _Nullable DYSKeyWindow(void);

// 获取当前最顶层可展示弹窗的 ViewController
UIViewController * _Nullable DYSTopViewController(void);

// 安全 KVC 读取，按候选 key 列表依次尝试，吞掉异常
id _Nullable DYSSafeValue(id _Nullable obj, NSArray<NSString *> *keys);

// 安全 KVC 写入
BOOL DYSSafeSetValue(id _Nullable obj, id _Nullable value, NSString *key);

// 轻量全局 Toast 提示（主线程安全）
void DYSShowToast(NSString *text);

// 格式化粉丝/获赞等大数字（如 123456 -> 12.3万）
NSString *DYSFormatCount(long long count);

// 沙盒内插件持久化目录（用于保存自定义头像等）
NSString *DYSStorageDirectory(void);

NS_ASSUME_NONNULL_END
