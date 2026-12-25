#import "DYSAbout.h"
#import "../Core/DYSUtils.h"
#import "../Core/DYSAccessGate.h"
#import "../Core/DYSSettings.h"
#import "DYSTheme.h"

static NSString *const kDYSAuthorProfileURL = @"https://v.douyin.com/47sg8uVAz8I/";

@interface DYSAboutViewController : DYSAmberTableViewController
@end

@implementation DYSAboutViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"关于作者";
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tv {
    return 2;
}

- (NSString *)tableView:(UITableView *)tv titleForHeaderInSection:(NSInteger)section {
    return section == 0 ? @"插件信息" : @"作者主页（自愿访问）";
}

- (NSString *)tableView:(UITableView *)tv titleForFooterInSection:(NSInteger)section {
    if (section == 1) {
        return @"所有功能均免费开放，无需关注或解锁；欢迎自愿访问作者主页交流反馈。";
    }
    return nil;
}

- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)section {
    return section == 0 ? 2 : 3;
}

- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    if (ip.section == 0) {
        UITableViewCell *cell = [tv dequeueReusableCellWithIdentifier:@"info"];
        if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:@"info"];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        if (ip.row == 0) {
            cell.textLabel.text = @"插件名称";
            cell.detailTextLabel.text = @"DYStudio";
        } else {
            cell.textLabel.text = @"当前版本";
            cell.detailTextLabel.text = [NSString stringWithFormat:@"%@ (琥珀版 · 适配 41.6.0)", @DYS_VERSION];
        }
        return cell;
    }

    UITableViewCell *cell = [tv dequeueReusableCellWithIdentifier:@"act"];
    if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"act"];
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    if (ip.row == 0) {
        cell.textLabel.text = @"打开作者抖音主页";
        cell.detailTextLabel.text = kDYSAuthorProfileURL;
    } else if (ip.row == 1) {
        cell.textLabel.text = @"复制作者主页链接";
        cell.detailTextLabel.text = @"复制到剪贴板，打开抖音自动识别";
    } else {
        cell.textLabel.text = @"重新锁定本地授权口令";
        cell.detailTextLabel.text = @"下次打开设置面板将重新要求输入口令";
        cell.textLabel.textColor = [DYSTheme coralDanger];
        cell.accessoryType = UITableViewCellAccessoryNone;
    }
    return cell;
}

- (void)tableView:(UITableView *)tv didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [tv deselectRowAtIndexPath:ip animated:YES];
    if (ip.section != 1) return;
    if (ip.row == 0) {
        NSURL *url = [NSURL URLWithString:kDYSAuthorProfileURL];
        if (url) {
            [UIApplication.sharedApplication openURL:url options:@{} completionHandler:^(BOOL ok) {
                if (!ok) {
                    UIPasteboard.generalPasteboard.string = kDYSAuthorProfileURL;
                    DYSShowToast(@"跳转失败，已复制链接到剪贴板");
                }
            }];
        }
    } else if (ip.row == 1) {
        UIPasteboard.generalPasteboard.string = kDYSAuthorProfileURL;
        DYSShowToast(@"已复制作者主页链接");
    } else {
        [DYSAccessGate lock];
        DYSShowToast(@"已重新锁定，下次打开面板需重新验证口令");
    }
}

@end

@implementation DYSAbout

+ (void)presentFrom:(UIViewController *)host {
    UIViewController *vc = host ?: DYSTopViewController();
    if (!vc) return;
    DYSAboutViewController *sub = [[DYSAboutViewController alloc] initWithStyle:UITableViewStyleInsetGrouped];
    if (vc.navigationController) {
        [vc.navigationController pushViewController:sub animated:YES];
    } else {
        UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:sub];
        [vc presentViewController:nav animated:YES completion:nil];
    }
}

@end
