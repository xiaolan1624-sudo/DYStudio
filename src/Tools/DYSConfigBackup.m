#import "DYSConfigBackup.h"
#import "../Core/DYSSettings.h"
#import "../Core/DYSUtils.h"

static BOOL DYSIsCredentialKey(NSString *k) {
    NSString *low = k.lowercaseString;
    for (NSString *m in @[@"apikey", @"token", @"secret", @"password", @"passwd", @"credential"]) {
        if ([low containsString:m]) return YES;
    }
    return NO;
}

static NSDictionary *DYSExportDict(void) {
    NSDictionary *all = [[NSUserDefaults standardUserDefaults] dictionaryRepresentation];
    NSMutableDictionary *out = [NSMutableDictionary dictionary];
    for (NSString *k in all) {
        if ([k hasPrefix:@"dys."] &&
            ![k isEqualToString:@"dys.configUndo"] &&
            ![k isEqualToString:DYSKeyProfileMimicAvatarPath] &&
            !DYSIsCredentialKey(k)) {
            out[k] = all[k];
        }
    }
    return out;
}

static NSString *DYSExportJSON(void) {
    NSData *d = [NSJSONSerialization dataWithJSONObject:DYSExportDict() options:0 error:NULL];
    return d ? [[NSString alloc] initWithData:d encoding:NSUTF8StringEncoding] : nil;
}

static void DYSClearAllDYSKeys(void) {
    NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
    for (NSString *k in [DYSExportDict() allKeys]) {
        [ud removeObjectForKey:k];
    }
    [ud synchronize];
    [[NSNotificationCenter defaultCenter] postNotificationName:DYSSettingsChangedNotification object:nil];
}

static void DYSApplyDict(NSDictionary *dict) {
    NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
    for (NSString *k in dict) {
        if ([k hasPrefix:@"dys."] &&
            ![k isEqualToString:@"dys.configUndo"] &&
            ![k isEqualToString:DYSKeyProfileMimicAvatarPath] &&
            !DYSIsCredentialKey(k)) {
            [ud setObject:dict[k] forKey:k];
        }
    }
    [ud synchronize];
    [[NSNotificationCenter defaultCenter] postNotificationName:DYSSettingsChangedNotification object:nil];
}

@implementation DYSConfigBackup

+ (void)presentFrom:(UIViewController *)host {
    UIViewController *vc = host ?: DYSTopViewController();
    if (!vc) return;

    UIAlertController *sheet = [UIAlertController
        alertControllerWithTitle:@"配置备份与恢复"
                         message:@"仅备份和还原 DYStudio 自身配置（主页模仿、本地礼物、工具与入口开关），不影响抖音账号与草稿。"
                  preferredStyle:UIAlertControllerStyleActionSheet];

    [sheet addAction:[UIAlertAction actionWithTitle:@"一键备份（复制配置到剪贴板）"
                                              style:UIAlertActionStyleDefault
                                            handler:^(__unused UIAlertAction *a) {
        NSString *json = DYSExportJSON();
        if (!json.length) {
            DYSShowToast(@"配置备份失败");
            return;
        }
        [UIPasteboard generalPasteboard].string = [NSString stringWithFormat:
            @"【DYStudio 配置备份】\n复制整段内容 → DYStudio 设置 → 导入配置\n%@", json];
        DYSShowToast(@"已复制配置到剪贴板");
    }]];

    [sheet addAction:[UIAlertAction actionWithTitle:@"导入配置（从剪贴板读取）"
                                              style:UIAlertActionStyleDefault
                                            handler:^(__unused UIAlertAction *a) {
        NSString *text = [UIPasteboard generalPasteboard].string ?: @"";
        NSRange brace = [text rangeOfString:@"{"];
        NSString *json = (brace.location == NSNotFound) ? text : [text substringFromIndex:brace.location];
        NSData *d = [json dataUsingEncoding:NSUTF8StringEncoding];
        id obj = d ? [NSJSONSerialization JSONObjectWithData:d options:0 error:NULL] : nil;
        if (![obj isKindOfClass:[NSDictionary class]]) {
            DYSShowToast(@"剪贴板中没有可识别的配置内容");
            return;
        }
        NSString *undo = DYSExportJSON();
        if (undo.length) {
            [[NSUserDefaults standardUserDefaults] setObject:undo forKey:@"dys.configUndo"];
        }
        DYSClearAllDYSKeys();
        DYSApplyDict((NSDictionary *)obj);
        DYSShowToast(@"配置导入成功并已立即生效");
    }]];

    [sheet addAction:[UIAlertAction actionWithTitle:@"撤销上次导入"
                                              style:UIAlertActionStyleDefault
                                            handler:^(__unused UIAlertAction *a) {
        NSString *undo = [[NSUserDefaults standardUserDefaults] stringForKey:@"dys.configUndo"];
        NSData *d = [undo dataUsingEncoding:NSUTF8StringEncoding];
        id obj = d ? [NSJSONSerialization JSONObjectWithData:d options:0 error:NULL] : nil;
        if (![obj isKindOfClass:[NSDictionary class]]) {
            DYSShowToast(@"没有可撤销的导入记录");
            return;
        }
        DYSClearAllDYSKeys();
        DYSApplyDict((NSDictionary *)obj);
        DYSShowToast(@"已撤销上次导入");
    }]];

    [sheet addAction:[UIAlertAction actionWithTitle:@"一键恢复默认设置"
                                              style:UIAlertActionStyleDestructive
                                            handler:^(__unused UIAlertAction *a) {
        UIAlertController *confirm = [UIAlertController
            alertControllerWithTitle:@"确认恢复默认？"
                             message:@"将重置主页模仿、本地礼物、入口与无水印设置，立即生效。"
                      preferredStyle:UIAlertControllerStyleAlert];
        [confirm addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
        [confirm addAction:[UIAlertAction actionWithTitle:@"确认重置" style:UIAlertActionStyleDestructive handler:^(__unused UIAlertAction *act) {
            DYSClearAllDYSKeys();
            DYSShowToast(@"已恢复全部默认设置");
        }]];
        [vc presentViewController:confirm animated:YES completion:nil];
    }]];

    [sheet addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    sheet.popoverPresentationController.sourceView = vc.view;
    [vc presentViewController:sheet animated:YES completion:nil];
}

@end
