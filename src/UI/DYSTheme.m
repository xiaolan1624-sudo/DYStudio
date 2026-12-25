#import "DYSTheme.h"
#import "../Core/DYSSettings.h"

@implementation DYSTheme

+ (UIColor *)canvasBg {
    return [UIColor colorWithRed:0.067 green:0.071 blue:0.090 alpha:1.0]; // #111217
}

+ (UIColor *)cardBg {
    return [UIColor colorWithRed:0.110 green:0.118 blue:0.149 alpha:1.0]; // #1C1E26
}

+ (UIColor *)cardHighlightBg {
    return [UIColor colorWithRed:0.155 green:0.165 blue:0.212 alpha:1.0]; // #272A36
}

+ (UIColor *)cardBorder {
    return [UIColor colorWithWhite:1.0 alpha:0.08];
}

+ (UIColor *)amberAccent {
    NSInteger idx = (NSInteger)[DYSSettings doubleForKey:DYSKeyAppearThemeAccent default:0];
    switch (idx) {
        case 1: return [UIColor colorWithRed:0.345 green:0.337 blue:0.839 alpha:1.0]; // 极光靛蓝 #5856D6
        case 2: return [UIColor colorWithRed:0.957 green:0.247 blue:0.369 alpha:1.0]; // 樱花粉 #F43F5E
        case 3: return [UIColor colorWithRed:0.063 green:0.725 blue:0.506 alpha:1.0]; // 翡翠绿 #10B981
        case 4: return [UIColor colorWithRed:0.220 green:0.741 blue:0.973 alpha:1.0]; // 晴空蓝 #38BDF8
        default: return [UIColor colorWithRed:0.961 green:0.620 blue:0.043 alpha:1.0]; // 琥珀橙 #F59E0B
    }
}

+ (UIColor *)amberSoftBg {
    return [[self amberAccent] colorWithAlphaComponent:0.16];
}

+ (UIColor *)amberLightText {
    return [UIColor colorWithRed:0.988 green:0.827 blue:0.302 alpha:1.0]; // #FCD34D
}

+ (UIColor *)primaryText {
    return [UIColor colorWithRed:0.973 green:0.980 blue:0.988 alpha:1.0]; // #F8FAFC
}

+ (UIColor *)secondaryText {
    return [UIColor colorWithRed:0.580 green:0.639 blue:0.722 alpha:1.0]; // #94A3B8
}

+ (UIColor *)emeraldAccent {
    return [UIColor colorWithRed:0.063 green:0.725 blue:0.506 alpha:1.0]; // #10B981
}

+ (UIColor *)coralDanger {
    return [UIColor colorWithRed:0.957 green:0.247 blue:0.369 alpha:1.0]; // #F43F5E
}

+ (void)applyAmberStyleToViewController:(UIViewController *)vc {
    if (!vc) return;
    vc.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
    vc.view.backgroundColor = [self canvasBg];

    UINavigationController *nav = vc.navigationController;
    if (nav) {
        nav.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
        UINavigationBarAppearance *app = [[UINavigationBarAppearance alloc] init];
        [app configureWithOpaqueBackground];
        app.backgroundColor = [self canvasBg];
        app.shadowColor = [UIColor colorWithWhite:1.0 alpha:0.06];
        app.titleTextAttributes = @{
            NSForegroundColorAttributeName: [self primaryText],
            NSFontAttributeName: [UIFont boldSystemFontOfSize:17.0]
        };
        nav.navigationBar.standardAppearance = app;
        nav.navigationBar.scrollEdgeAppearance = app;
        nav.navigationBar.tintColor = [self amberAccent];
    }
}

+ (void)applyAmberStyleToTableView:(UITableView *)tableView {
    if (!tableView) return;
    tableView.backgroundColor = [self canvasBg];
    tableView.separatorColor = [UIColor colorWithWhite:1.0 alpha:0.07];
    tableView.tintColor = [self amberAccent];
}

+ (void)styleCell:(UITableViewCell *)cell {
    if (!cell) return;
    cell.backgroundColor = [self cardBg];
    cell.textLabel.textColor = [self primaryText];
    cell.detailTextLabel.textColor = [self secondaryText];
    cell.tintColor = [self amberAccent];
    UIView *selBg = [[UIView alloc] init];
    selBg.backgroundColor = [self cardHighlightBg];
    cell.selectedBackgroundView = selBg;
}

+ (UISwitch *)amberSwitchOn:(BOOL)isOn onChange:(void (^)(BOOL))handler {
    UISwitch *sw = [[UISwitch alloc] init];
    sw.on = isOn;
    sw.onTintColor = [self amberAccent];
    sw.tintColor = [UIColor colorWithWhite:1.0 alpha:0.18];
    __weak UISwitch *weakSw = sw;
    [sw addAction:[UIAction actionWithHandler:^(__unused __kindof UIAction *a) {
        if (handler && weakSw) handler(weakSw.on);
    }] forControlEvents:UIControlEventValueChanged];
    return sw;
}

+ (nullable UIImage *)symbol:(NSString *)symbolName tint:(nullable UIColor *)tint {
    if (!symbolName.length) return nil;
    UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:17 weight:UIImageSymbolWeightSemibold];
    UIImage *img = [UIImage systemImageNamed:symbolName withConfiguration:cfg];
    if (img) {
        return [img imageWithTintColor:(tint ?: [self amberAccent]) renderingMode:UIImageRenderingModeAlwaysOriginal];
    }
    return nil;
}

+ (UIView *)buildHubHeroHeaderWithWidth:(CGFloat)width
                            versionText:(NSString *)versionText
                            statusPills:(NSArray<NSString *> *)pills {
    CGFloat w = (width > 120) ? width : [UIScreen mainScreen].bounds.size.width;
    UIView *wrap = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 136)];
    wrap.backgroundColor = UIColor.clearColor;
    wrap.autoresizingMask = UIViewAutoresizingFlexibleWidth;

    CGFloat cardW = MAX(200.0, w - 32.0);
    UIView *card = [[UIView alloc] initWithFrame:CGRectMake(16.0, 12.0, cardW, 114.0)];
    card.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    card.backgroundColor = [self cardBg];
    card.layer.cornerRadius = 18.0;
    card.layer.borderWidth = 1.0;
    card.layer.borderColor = [[self amberAccent] colorWithAlphaComponent:0.35].CGColor;
    card.clipsToBounds = YES;
    [wrap addSubview:card];

    UIView *accentBar = [[UIView alloc] initWithFrame:CGRectMake(14.0, 16.0, 4.5, 82.0)];
    accentBar.backgroundColor = [self amberAccent];
    accentBar.layer.cornerRadius = 2.25;
    [card addSubview:accentBar];

    UILabel *titleLbl = [[UILabel alloc] initWithFrame:CGRectMake(30.0, 15.0, 160.0, 26.0)];
    titleLbl.text = @"✦ DYStudio 助手";
    titleLbl.font = [UIFont boldSystemFontOfSize:19.0];
    titleLbl.textColor = [self primaryText];
    [titleLbl sizeToFit];
    [card addSubview:titleLbl];

    UILabel *badge = [[UILabel alloc] init];
    badge.text = [NSString stringWithFormat:@" %@ · 琥珀版 ", versionText ?: @"v2.0.0"];
    badge.font = [UIFont boldSystemFontOfSize:11.0];
    badge.textColor = [self amberLightText];
    badge.backgroundColor = [self amberSoftBg];
    badge.layer.cornerRadius = 9.0;
    badge.clipsToBounds = YES;
    [badge sizeToFit];
    CGFloat bw = badge.bounds.size.width + 10.0;
    badge.frame = CGRectMake(CGRectGetMaxX(titleLbl.frame) + 8.0, CGRectGetMidY(titleLbl.frame) - 10.0, bw, 20.0);
    badge.textAlignment = NSTextAlignmentCenter;
    [card addSubview:badge];

    UILabel *subLbl = [[UILabel alloc] initWithFrame:CGRectMake(30.0, 46.0, cardW - 44.0, 18.0)];
    subLbl.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    subLbl.text = @"温暖活力琥珀面板 · 适配抖音 41.6.0 · 全功能本地纯净运行";
    subLbl.font = [UIFont systemFontOfSize:11.8];
    subLbl.textColor = [self secondaryText];
    [card addSubview:subLbl];

    NSArray<NSString *> *usePills = pills.count ? pills : @[@"主页模仿", @"本地礼物", @"播放增强", @"防撤回"];
    CGFloat px = 30.0;
    for (NSString *p in usePills) {
        UILabel *pl = [[UILabel alloc] init];
        pl.text = [NSString stringWithFormat:@" %@ ", p];
        pl.font = [UIFont systemFontOfSize:11.0 weight:UIFontWeightSemibold];
        pl.textColor = [self primaryText];
        pl.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.08];
        pl.layer.cornerRadius = 10.0;
        pl.clipsToBounds = YES;
        pl.textAlignment = NSTextAlignmentCenter;
        [pl sizeToFit];
        CGFloat pw = pl.bounds.size.width + 10.0;
        if (px + pw > cardW - 12.0) break;
        pl.frame = CGRectMake(px, 74.0, pw, 22.0);
        [card addSubview:pl];
        px += pw + 6.0;
    }

    return wrap;
}

@end

@implementation DYSAmberTableViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    [DYSTheme applyAmberStyleToViewController:self];
    [DYSTheme applyAmberStyleToTableView:self.tableView];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [DYSTheme applyAmberStyleToViewController:self];
}

- (void)tableView:(UITableView *)tableView willDisplayCell:(UITableViewCell *)cell forRowAtIndexPath:(NSIndexPath *)indexPath {
    cell.backgroundColor = [DYSTheme cardBg];
    cell.tintColor = [DYSTheme amberAccent];
    UIView *selBg = [[UIView alloc] init];
    selBg.backgroundColor = [DYSTheme cardHighlightBg];
    cell.selectedBackgroundView = selBg;
    if (cell.textLabel.textColor == UIColor.labelColor || cell.textLabel.textColor == nil) {
        cell.textLabel.textColor = [DYSTheme primaryText];
    }
    cell.detailTextLabel.textColor = cell.detailTextLabel.textColor ?: [DYSTheme secondaryText];
    if ([cell.accessoryView isKindOfClass:[UISwitch class]]) {
        ((UISwitch *)cell.accessoryView).onTintColor = [DYSTheme amberAccent];
    }
}

- (void)tableView:(UITableView *)tableView willDisplayHeaderView:(UIView *)view forSection:(NSInteger)section {
    if ([view isKindOfClass:[UITableViewHeaderFooterView class]]) {
        UITableViewHeaderFooterView *hf = (UITableViewHeaderFooterView *)view;
        hf.textLabel.textColor = [DYSTheme amberLightText];
        hf.textLabel.font = [UIFont boldSystemFontOfSize:12.5];
    }
}

- (void)tableView:(UITableView *)tableView willDisplayFooterView:(UIView *)view forSection:(NSInteger)section {
    if ([view isKindOfClass:[UITableViewHeaderFooterView class]]) {
        ((UITableViewHeaderFooterView *)view).textLabel.textColor = [DYSTheme secondaryText];
    }
}

@end
