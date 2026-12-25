#import "DYSAppearance.h"
#import "../Core/DYSModuleRegistry.h"
#import "../Core/DYSSettings.h"
#import "../Core/DYSSwizzle.h"
#import "../Core/DYSUtils.h"
#import "../UI/DYSTheme.h"

static IMP gOrigAppearTabBarLayout;
static IMP gOrigTopBarLayout;

static BOOL gGlassTabBar;
static double gTopBarAlpha;
static const NSInteger kDYSGlassViewTag = 0x44595347;

static void DYSRefreshAppearFlags(void) {
    gGlassTabBar = [DYSSettings boolForKey:DYSKeyAppearGlassTabBar default:NO];
    gTopBarAlpha = [DYSSettings doubleForKey:DYSKeyAppearTopBarAlpha default:1.0];
}

static void DYSHookAppearTabBarLayout(id self, SEL _cmd) {
    if (gOrigAppearTabBarLayout) ((void (*)(id, SEL))gOrigAppearTabBarLayout)(self, _cmd);
    if (![self isKindOfClass:[UIView class]]) return;
    UIView *bar = (UIView *)self;
    UIView *glass = [bar viewWithTag:kDYSGlassViewTag];
    if (!gGlassTabBar) {
        [glass removeFromSuperview];
        return;
    }
    if (!glass) {
        UIBlurEffect *blur = [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemUltraThinMaterialDark];
        UIVisualEffectView *ev = [[UIVisualEffectView alloc] initWithEffect:blur];
        ev.tag = kDYSGlassViewTag;
        ev.userInteractionEnabled = NO;
        ev.layer.cornerRadius = 20;
        ev.clipsToBounds = YES;
        [bar insertSubview:ev atIndex:0];
        glass = ev;
    }
    glass.frame = CGRectInset(bar.bounds, 8, 4);
    bar.backgroundColor = UIColor.clearColor;
}

static void DYSHookTopBarLayout(id self, SEL _cmd) {
    if (gOrigTopBarLayout) ((void (*)(id, SEL))gOrigTopBarLayout)(self, _cmd);
    if (![self isKindOfClass:[UIView class]]) return;
    UIView *v = (UIView *)self;
    if (gTopBarAlpha > 0.05 && gTopBarAlpha < 0.99) {
        v.alpha = (CGFloat)gTopBarAlpha;
    }
}

#pragma mark - Settings UI

@interface DYSAppearanceSettingsVC : DYSAmberTableViewController <UIImagePickerControllerDelegate, UINavigationControllerDelegate>
@end

@implementation DYSAppearanceSettingsVC

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"外观与视觉定制";
}

- (NSArray<NSString *> *)accentNames {
    return @[@"琥珀橙（默认）", @"极光靛蓝", @"樱花粉", @"翡翠绿", @"晴空蓝"];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tv { return 3; }

- (NSString *)tableView:(UITableView *)tv titleForHeaderInSection:(NSInteger)s {
    if (s == 0) return @"导航栏视觉";
    if (s == 1) return @"插件主题色";
    return @"自定义背景图";
}

- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)s {
    if (s == 0) return 2;
    if (s == 1) return 1;
    return 2;
}

- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    if (ip.section == 0 && ip.row == 0) {
        UITableViewCell *cell = [tv dequeueReusableCellWithIdentifier:@"sw"];
        if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"sw"];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        cell.textLabel.text = @"底栏液态玻璃质感";
        cell.detailTextLabel.text = @"底部导航栏改为半透明毛玻璃圆角卡片";
        UISwitch *sw = [[UISwitch alloc] init];
        sw.on = [DYSSettings boolForKey:DYSKeyAppearGlassTabBar default:NO];
        [sw addAction:[UIAction actionWithHandler:^(__unused __kindof UIAction *a) {
            [DYSSettings setBool:sw.on forKey:DYSKeyAppearGlassTabBar];
        }] forControlEvents:UIControlEventValueChanged];
        cell.accessoryView = sw;
        return cell;
    }

    UITableViewCell *cell = [tv dequeueReusableCellWithIdentifier:@"val"];
    if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:@"val"];
    cell.accessoryView = nil;
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    cell.textLabel.textColor = [DYSTheme primaryText];

    if (ip.section == 0 && ip.row == 1) {
        double a = [DYSSettings doubleForKey:DYSKeyAppearTopBarAlpha default:1.0];
        cell.textLabel.text = @"首页顶栏透明度";
        cell.detailTextLabel.text = [NSString stringWithFormat:@"%.0f%%", a * 100];
    } else if (ip.section == 1) {
        NSInteger idx = (NSInteger)[DYSSettings doubleForKey:DYSKeyAppearThemeAccent default:0];
        if (idx < 0 || idx >= (NSInteger)self.accentNames.count) idx = 0;
        cell.textLabel.text = @"主题强调色";
        cell.detailTextLabel.text = self.accentNames[(NSUInteger)idx];
    } else if (ip.section == 2 && ip.row == 0) {
        NSString *p = [DYSSettings stringForKey:DYSKeyAppearBgImagePath];
        BOOL exists = p.length && [[NSFileManager defaultManager] fileExistsAtPath:p];
        cell.textLabel.text = @"选择自定义背景图片（相册）";
        cell.detailTextLabel.text = exists ? @"已设置" : @"未设置";
    } else {
        cell.textLabel.text = @"清除自定义背景图";
        cell.detailTextLabel.text = @"";
        cell.textLabel.textColor = [DYSTheme coralDanger];
        cell.accessoryType = UITableViewCellAccessoryNone;
    }
    return cell;
}

- (void)tableView:(UITableView *)tv didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [tv deselectRowAtIndexPath:ip animated:YES];
    if (ip.section == 0 && ip.row == 1) {
        UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"首页顶栏透明度" message:nil preferredStyle:UIAlertControllerStyleActionSheet];
        for (NSNumber *n in @[@1.0, @0.85, @0.65, @0.45]) {
            [sheet addAction:[UIAlertAction actionWithTitle:[NSString stringWithFormat:@"%.0f%%", n.doubleValue * 100]
                                                      style:UIAlertActionStyleDefault
                                                    handler:^(__unused UIAlertAction *a) {
                [DYSSettings setDouble:n.doubleValue forKey:DYSKeyAppearTopBarAlpha];
                [tv reloadData];
            }]];
        }
        [sheet addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
        sheet.popoverPresentationController.sourceView = self.view;
        [self presentViewController:sheet animated:YES completion:nil];
    } else if (ip.section == 1) {
        UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"选择主题强调色" message:nil preferredStyle:UIAlertControllerStyleActionSheet];
        [self.accentNames enumerateObjectsUsingBlock:^(NSString *name, NSUInteger idx, BOOL *stop) {
            [sheet addAction:[UIAlertAction actionWithTitle:name style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a) {
                [DYSSettings setDouble:(double)idx forKey:DYSKeyAppearThemeAccent];
                [tv reloadData];
            }]];
        }];
        [sheet addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
        sheet.popoverPresentationController.sourceView = self.view;
        [self presentViewController:sheet animated:YES completion:nil];
    } else if (ip.section == 2 && ip.row == 0) {
        UIImagePickerController *picker = [[UIImagePickerController alloc] init];
        picker.sourceType = UIImagePickerControllerSourceTypePhotoLibrary;
        picker.delegate = self;
        [self presentViewController:picker animated:YES completion:nil];
    } else if (ip.section == 2 && ip.row == 1) {
        NSString *p = [DYSSettings stringForKey:DYSKeyAppearBgImagePath];
        if (p.length) [[NSFileManager defaultManager] removeItemAtPath:p error:nil];
        [DYSSettings setString:@"" forKey:DYSKeyAppearBgImagePath];
        DYSShowToast(@"已清除自定义背景图");
        [tv reloadData];
    }
}

- (void)imagePickerController:(UIImagePickerController *)picker didFinishPickingMediaWithInfo:(NSDictionary<UIImagePickerControllerInfoKey,id> *)info {
    UIImage *img = info[UIImagePickerControllerOriginalImage];
    [picker dismissViewControllerAnimated:YES completion:^{
        if (!img) return;
        NSData *data = UIImageJPEGRepresentation(img, 0.85);
        NSString *path = [DYSStorageDirectory() stringByAppendingPathComponent:@"custom_bg.jpg"];
        if (data && [data writeToFile:path atomically:YES]) {
            [DYSSettings setString:path forKey:DYSKeyAppearBgImagePath];
            DYSShowToast(@"自定义背景图已保存");
            [self.tableView reloadData];
        }
    }];
}

@end

@implementation DYSAppearance

+ (UIColor *)accentColor {
    return [DYSTheme amberAccent];
}

+ (void)install {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        DYSRefreshAppearFlags();
        [[NSNotificationCenter defaultCenter] addObserverForName:DYSSettingsChangedNotification
                                                          object:nil
                                                           queue:[NSOperationQueue mainQueue]
                                                      usingBlock:^(__unused NSNotification *n) {
            DYSRefreshAppearFlags();
        }];
        DYSSwizzle(DYSClass(@"AWETabBar"), @selector(layoutSubviews),
                   (IMP)DYSHookAppearTabBarLayout, &gOrigAppearTabBarLayout);
        DYSSwizzle(DYSClass(@"AWEFeedSegmentedControl"), @selector(layoutSubviews),
                   (IMP)DYSHookTopBarLayout, &gOrigTopBarLayout);
    });
}

+ (void)presentFrom:(UIViewController *)host {
    UIViewController *vc = host ?: DYSTopViewController();
    if (!vc) return;
    DYSAppearanceSettingsVC *sub = [[DYSAppearanceSettingsVC alloc] initWithStyle:UITableViewStyleInsetGrouped];
    if (vc.navigationController) [vc.navigationController pushViewController:sub animated:YES];
    else [vc presentViewController:[[UINavigationController alloc] initWithRootViewController:sub] animated:YES completion:nil];
}

@end

__attribute__((constructor))
static void DYSRegisterAppearance(void) {
    [DYSModuleRegistry registerModule:@"Appearance" stage:2 installer:^{
        [DYSAppearance install];
    }];
}
