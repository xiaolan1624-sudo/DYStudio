#import "DYSAccessGate.h"
#import "DYSSettings.h"
#import "DYSUtils.h"
#import <CommonCrypto/CommonDigest.h>

static NSString *const kDYSAccessUnlockedKey = @"dys.access.unlocked.v1";

// 修改这里的本地授权口令与盐值，然后重新编译即可更换专属口令。
// 注意：此处仅用于本机防盗用访问控制，不含任何网络上报或平台账号绑定。
static NSString *const kDYSDefaultPassphrase = @"DYStudio2026";
static NSString *const kDYSPassphraseSalt    = @"DYS_LOCAL_GATE_SALT_V1";

static NSString *DYSSHA256(NSString *input) {
    NSData *data = [input dataUsingEncoding:NSUTF8StringEncoding];
    unsigned char hash[CC_SHA256_DIGEST_LENGTH];
    CC_SHA256(data.bytes, (CC_LONG)data.length, hash);
    NSMutableString *hex = [NSMutableString stringWithCapacity:CC_SHA256_DIGEST_LENGTH * 2];
    for (int i = 0; i < CC_SHA256_DIGEST_LENGTH; i++) {
        [hex appendFormat:@"%02x", hash[i]];
    }
    return hex;
}

static BOOL DYSVerifyPassphrase(NSString *input) {
    NSString *trimmed = [input stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] ?: @"";
    if (!trimmed.length) return NO;
    NSString *expected = DYSSHA256([kDYSDefaultPassphrase stringByAppendingString:kDYSPassphraseSalt]);
    NSString *actual   = DYSSHA256([trimmed stringByAppendingString:kDYSPassphraseSalt]);
    return [actual isEqualToString:expected];
}

@implementation DYSAccessGate

+ (BOOL)isUnlocked {
    return [DYSSettings boolForKey:kDYSAccessUnlockedKey default:NO];
}

+ (void)lock {
    [DYSSettings setBool:NO forKey:kDYSAccessUnlockedKey];
}

+ (void)ensureUnlockedFrom:(UIViewController *)host onUnlocked:(void (^)(void))onUnlocked {
    if ([self isUnlocked]) {
        if (onUnlocked) onUnlocked();
        return;
    }
    UIViewController *vc = host ?: DYSTopViewController();
    if (!vc) return;

    UIAlertController *al = [UIAlertController
        alertControllerWithTitle:@"DYStudio 本地授权验证"
                         message:@"请输入插件授权口令以解锁全部功能（仅本机验证一次，通过后自动记住）。"
                  preferredStyle:UIAlertControllerStyleAlert];
    [al addTextFieldWithConfigurationHandler:^(UITextField *tf) {
        tf.placeholder = @"请输入授权口令";
        tf.secureTextEntry = YES;
        tf.clearButtonMode = UITextFieldViewModeWhileEditing;
    }];
    [al addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [al addAction:[UIAlertAction actionWithTitle:@"验证解锁" style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a) {
        NSString *text = al.textFields.firstObject.text ?: @"";
        if (DYSVerifyPassphrase(text)) {
            [DYSSettings setBool:YES forKey:kDYSAccessUnlockedKey];
            DYSShowToast(@"口令验证通过，已解锁 DYStudio");
            if (onUnlocked) onUnlocked();
        } else {
            DYSShowToast(@"口令错误，请重试");
        }
    }]];
    [vc presentViewController:al animated:YES completion:nil];
}

@end
