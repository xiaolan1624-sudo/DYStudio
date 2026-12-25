#import "DYSUpdater.h"
#import "DYSModuleRegistry.h"
#import "DYSSettings.h"
#import "DYSUtils.h"
#import "../UI/DYSTheme.h"

static NSString *const kDYSCurrentVersion = @"2.0.0";
// 替换为你自己国内服务器的静态 JSON 地址（也可在插件设置页里直接修改生效）
static NSString *const kDYSDefaultUpdateURL = @"https://YOUR_SERVER_DOMAIN/dystudio/version.json";

static NSString *DYSEffectiveUpdateURL(void) {
    NSString *custom = [DYSSettings stringForKey:DYSKeyUpdaterEndpointURL];
    if (custom.length > 8) return custom;
    return kDYSDefaultUpdateURL;
}

static BOOL DYSIsNewerVersion(NSString *remote, NSString *local) {
    if (!remote.length || !local.length) return NO;
    return [remote compare:local options:NSNumericSearch] == NSOrderedDescending;
}

@interface DYSUpdaterSettingsVC : DYSAmberTableViewController
@end

@implementation DYSUpdaterSettingsVC

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"版本检测与更新";
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tv { return 2; }

- (NSString *)tableView:(UITableView *)tv titleForHeaderInSection:(NSInteger)s {
    return s == 0 ? @"更新配置（自建服务器）" : @"检测操作";
}

- (NSString *)tableView:(UITableView *)tv titleForFooterInSection:(NSInteger)s {
    if (s == 0) {
        return @"仅向你填写的静态 JSON 地址发起只读 GET 请求，用于比对版本号与展示更新日志，不上报任何隐私数据。";
    }
    return nil;
}

- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)s {
    return s == 0 ? 2 : 2;
}

- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    if (ip.section == 0 && ip.row == 0) {
        UITableViewCell *cell = [tv dequeueReusableCellWithIdentifier:@"sw"];
        if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"sw"];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        cell.textLabel.text = @"启动时自动检查更新";
        cell.detailTextLabel.text = @"冷启动 6 秒后静默检查一次，仅发现新版本时弹窗";
        UISwitch *sw = [[UISwitch alloc] init];
        sw.on = [DYSSettings boolForKey:DYSKeyUpdaterAutoCheck default:NO];
        [sw addAction:[UIAction actionWithHandler:^(__unused __kindof UIAction *a) {
            [DYSSettings setBool:sw.on forKey:DYSKeyUpdaterAutoCheck];
        }] forControlEvents:UIControlEventValueChanged];
        cell.accessoryView = sw;
        return cell;
    }

    UITableViewCell *cell = [tv dequeueReusableCellWithIdentifier:@"val"];
    if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"val"];
    cell.accessoryView = nil;
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;

    if (ip.section == 0 && ip.row == 1) {
        cell.textLabel.text = @"更新接口地址（version.json）";
        cell.detailTextLabel.text = DYSEffectiveUpdateURL();
    } else if (ip.section == 1 && ip.row == 0) {
        cell.textLabel.text = @"立即检查更新";
        cell.detailTextLabel.text = [NSString stringWithFormat:@"当前版本：v%@", [DYSUpdater currentVersion]];
    } else {
        cell.textLabel.text = @"复制服务端 version.json 模板";
        cell.detailTextLabel.text = @"上传到你的国内服务器静态目录即可生效";
    }
    return cell;
}

- (void)tableView:(UITableView *)tv didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [tv deselectRowAtIndexPath:ip animated:YES];
    if (ip.section == 0 && ip.row == 1) {
        UIAlertController *al = [UIAlertController alertControllerWithTitle:@"配置更新接口 URL"
                                                                    message:@"填写你国内服务器上的 version.json 地址（支持 HTTP/HTTPS）"
                                                             preferredStyle:UIAlertControllerStyleAlert];
        [al addTextFieldWithConfigurationHandler:^(UITextField *tf) {
            tf.text = DYSEffectiveUpdateURL();
            tf.placeholder = @"https://example.com/dystudio/version.json";
            tf.keyboardType = UIKeyboardTypeURL;
            tf.clearButtonMode = UITextFieldViewModeWhileEditing;
        }];
        [al addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
        [al addAction:[UIAlertAction actionWithTitle:@"保存" style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a) {
            NSString *url = [al.textFields.firstObject.text stringByTrimmingCharactersInSet:
                             [NSCharacterSet whitespaceAndNewlineCharacterSet]] ?: @"";
            [DYSSettings setString:url forKey:DYSKeyUpdaterEndpointURL];
            [tv reloadData];
            DYSShowToast(@"更新地址已保存");
        }]];
        [self presentViewController:al animated:YES completion:nil];
    } else if (ip.section == 1 && ip.row == 0) {
        [DYSUpdater checkForUpdatesSilent:NO from:self];
    } else if (ip.section == 1 && ip.row == 1) {
        NSString *tpl = @"{\n  \"version\": \"2.0.1\",\n  \"changelog\": \"1. 优化 41.6.0 主页模仿兼容性\\n2. 新增本地礼物特效缓存\",\n  \"downloadUrl\": \"https://YOUR_SERVER_DOMAIN/dystudio/DYStudio_2.0.1.dylib\"\n}";
        UIPasteboard.generalPasteboard.string = tpl;
        DYSShowToast(@"已复制 version.json 模板到剪贴板");
    }
}

@end

@implementation DYSUpdater

+ (NSString *)currentVersion {
    return kDYSCurrentVersion;
}

+ (void)install {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        if (![DYSSettings boolForKey:DYSKeyUpdaterAutoCheck default:NO]) return;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(6.0 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            [self checkForUpdatesSilent:YES from:nil];
        });
    });
}

+ (void)checkForUpdatesSilent:(BOOL)silent from:(UIViewController *)host {
    NSString *urlStr = DYSEffectiveUpdateURL();
    if ([urlStr containsString:@"YOUR_SERVER_DOMAIN"]) {
        if (!silent) DYSShowToast(@"请先在上方填写你的服务器 version.json 地址");
        return;
    }
    NSURL *url = [NSURL URLWithString:urlStr];
    if (!url) {
        if (!silent) DYSShowToast(@"更新地址格式无效");
        return;
    }
    if (!silent) DYSShowToast(@"正在检查更新…");

    NSURLRequest *req = [NSURLRequest requestWithURL:url
                                         cachePolicy:NSURLRequestReloadIgnoringLocalCacheData
                                     timeoutInterval:8.0];
    NSURLSessionDataTask *task = [[NSURLSession sharedSession] dataTaskWithRequest:req
                                                                 completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (err || !data) {
                if (!silent) DYSShowToast(@"检查更新失败，请确认服务器地址可访问");
                return;
            }
            id obj = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
            if (![obj isKindOfClass:[NSDictionary class]]) {
                if (!silent) DYSShowToast(@"服务器返回的 JSON 格式不正确");
                return;
            }
            NSDictionary *info = (NSDictionary *)obj;
            NSString *remoteVer = [info[@"version"] description] ?: @"";
            NSString *changelog = [info[@"changelog"] description] ?: @"包含功能优化与稳定性修复";
            NSString *downloadUrl = [info[@"downloadUrl"] description] ?: @"";

            if (!DYSIsNewerVersion(remoteVer, kDYSCurrentVersion)) {
                if (!silent) {
                    DYSShowToast([NSString stringWithFormat:@"当前 v%@ 已是最新版本", kDYSCurrentVersion]);
                }
                return;
            }

            UIViewController *vc = host ?: DYSTopViewController();
            if (!vc) return;
            NSString *msg = [NSString stringWithFormat:@"发现新版本 v%@（当前 v%@）\n\n更新内容：\n%@",
                             remoteVer, kDYSCurrentVersion, changelog];
            UIAlertController *al = [UIAlertController alertControllerWithTitle:@"DYStudio 有新版本可用"
                                                                        message:msg
                                                                 preferredStyle:UIAlertControllerStyleAlert];
            [al addAction:[UIAlertAction actionWithTitle:@"稍后再说" style:UIAlertActionStyleCancel handler:nil]];
            if (downloadUrl.length) {
                [al addAction:[UIAlertAction actionWithTitle:@"前往下载更新" style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a) {
                    NSURL *dl = [NSURL URLWithString:downloadUrl];
                    if (dl) {
                        [UIApplication.sharedApplication openURL:dl options:@{} completionHandler:nil];
                    }
                }]];
            }
            [vc presentViewController:al animated:YES completion:nil];
        });
    }];
    [task resume];
}

+ (void)presentFrom:(UIViewController *)host {
    UIViewController *vc = host ?: DYSTopViewController();
    if (!vc) return;
    DYSUpdaterSettingsVC *sub = [[DYSUpdaterSettingsVC alloc] initWithStyle:UITableViewStyleInsetGrouped];
    if (vc.navigationController) [vc.navigationController pushViewController:sub animated:YES];
    else [vc presentViewController:[[UINavigationController alloc] initWithRootViewController:sub] animated:YES completion:nil];
}

@end

__attribute__((constructor))
static void DYSRegisterUpdater(void) {
    [DYSModuleRegistry registerModule:@"Updater" stage:3 installer:^{
        [DYSUpdater install];
    }];
}
