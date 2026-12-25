#import "DYSSettingsPanel.h"
#import "DYSTheme.h"
#import "DYSAbout.h"
#import "../Core/DYSModuleRegistry.h"
#import "../Core/DYSSettings.h"
#import "../Core/DYSSwizzle.h"
#import "../Core/DYSUtils.h"
#import "../Core/DYSDiagnostics.h"
#import "../Core/DYSAccessGate.h"
#import "../Core/DYSUpdater.h"
#import "../ProfileMimic/DYSProfileMimic.h"
#import "../LocalGift/DYSLocalGift.h"
#import "../Tools/DYSConfigBackup.h"
#import "../Purify/DYSPurify.h"
#import "../Playback/DYSPlayback.h"
#import "../Appearance/DYSAppearance.h"
#import "../Social/DYSSocial.h"
#import <objc/runtime.h>
#import <objc/message.h>

static NSString *const kDYSSettingItemID = @"DYStudio_MainSettingEntry";
static const NSInteger kDYSFallbackCardTag = 948722;

static UIButton *gFloatingBall;
static UITapGestureRecognizer *gThreeFingerTap;
static BOOL gSuppressBallTap;
static IMP gOrigSectionDataArray;
static IMP gOrigBaseSectionDataArray;
static IMP gOrigSettingsVCDidAppear;

#pragma mark - 液态玻璃控制台主界面（5 Tab 悬浮药丸底栏）

@interface DYSSettingsViewController : UIViewController <UITextFieldDelegate>
@property (nonatomic, assign) NSInteger selectedTab; // 0常用 1美化 2视频 3社交 4系统
@property (nonatomic, strong) UIScrollView *scrollView;
@property (nonatomic, strong) UIStackView *contentStack;
@property (nonatomic, strong) UITextField *searchField;
@property (nonatomic, strong) NSMutableArray<UIButton *> *tabButtons;
@property (nonatomic, copy) NSString *searchQuery;
@end

@implementation DYSSettingsViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
    self.view.backgroundColor = [UIColor colorWithRed:0.055 green:0.063 blue:0.086 alpha:1.0];
    self.searchQuery = @"";
    self.tabButtons = [NSMutableArray array];

    [self dys_setupBackdrop];
    [self dys_setupChrome];
    [self dys_rebuildContent];

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(dys_onSettingsChanged)
                                                 name:DYSSettingsChangedNotification
                                               object:nil];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self.navigationController setNavigationBarHidden:YES animated:animated];
    [self dys_rebuildContent];
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    if (self.navigationController.viewControllers.count > 1) {
        [self.navigationController setNavigationBarHidden:NO animated:animated];
    }
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)dys_onSettingsChanged {
    dispatch_async(dispatch_get_main_queue(), ^{
        [self dys_rebuildContent];
    });
}

- (void)dys_close {
    [self dismissViewControllerAnimated:YES completion:nil];
}

#pragma mark - 布局与液态玻璃材质组件

- (void)dys_setupBackdrop {
    CAGradientLayer *grad = [CAGradientLayer layer];
    grad.frame = UIScreen.mainScreen.bounds;
    grad.colors = @[
        (id)[UIColor colorWithRed:0.082 green:0.102 blue:0.153 alpha:1.0].CGColor,
        (id)[UIColor colorWithRed:0.043 green:0.047 blue:0.067 alpha:1.0].CGColor,
        (id)[UIColor colorWithRed:0.067 green:0.071 blue:0.106 alpha:1.0].CGColor,
    ];
    grad.startPoint = CGPointMake(0.1, 0.0);
    grad.endPoint = CGPointMake(0.9, 1.0);
    [self.view.layer insertSublayer:grad atIndex:0];

    UIVisualEffectView *blur = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemUltraThinMaterialDark]];
    blur.frame = self.view.bounds;
    blur.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    blur.alpha = 0.65;
    [self.view addSubview:blur];
}

- (UIButton *)dys_circleIconButton:(NSString *)symbol action:(SEL)sel {
    UIButton *btn = [UIButton buttonWithType:UIButtonTypeCustom];
    btn.translatesAutoresizingMaskIntoConstraints = NO;
    btn.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.08];
    btn.layer.cornerRadius = 18.0;
    btn.layer.borderWidth = 0.7;
    btn.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.16].CGColor;
    [btn setImage:[DYSTheme symbol:symbol tint:[UIColor colorWithWhite:0.95 alpha:1.0]] forState:UIControlStateNormal];
    [btn addTarget:self action:sel forControlEvents:UIControlEventTouchUpInside];
    [NSLayoutConstraint activateConstraints:@[
        [btn.widthAnchor constraintEqualToConstant:36.0],
        [btn.heightAnchor constraintEqualToConstant:36.0],
    ]];
    return btn;
}

- (void)dys_setupChrome {
    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;

    // 顶部拖拽条 Grabber
    UIView *grabber = [[UIView alloc] init];
    grabber.translatesAutoresizingMaskIntoConstraints = NO;
    grabber.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.25];
    grabber.layer.cornerRadius = 2.0;
    [self.view addSubview:grabber];

    // 标题行
    UIView *header = [[UIView alloc] init];
    header.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:header];

    UILabel *titleLbl = [[UILabel alloc] init];
    titleLbl.translatesAutoresizingMaskIntoConstraints = NO;
    titleLbl.text = @"DYStudio";
    titleLbl.font = [UIFont boldSystemFontOfSize:22.0];
    titleLbl.textColor = UIColor.whiteColor;
    [header addSubview:titleLbl];

    UILabel *verBadge = [[UILabel alloc] init];
    verBadge.translatesAutoresizingMaskIntoConstraints = NO;
    verBadge.text = [NSString stringWithFormat:@"  v%@  ", @DYS_VERSION];
    verBadge.font = [UIFont systemFontOfSize:11.5 weight:UIFontWeightSemibold];
    verBadge.textColor = [UIColor colorWithWhite:0.78 alpha:1.0];
    verBadge.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.09];
    verBadge.layer.cornerRadius = 10.0;
    verBadge.clipsToBounds = YES;
    [header addSubview:verBadge];

    UIButton *btnDiag = [self dys_circleIconButton:@"stethoscope" action:@selector(dys_openDiagnostics)];
    UIButton *btnAbout = [self dys_circleIconButton:@"bubble.left.and.bubble.right" action:@selector(dys_openAbout)];
    UIButton *btnClose = [self dys_circleIconButton:@"xmark" action:@selector(dys_close)];

    UIStackView *topBtns = [[UIStackView alloc] initWithArrangedSubviews:@[btnDiag, btnAbout, btnClose]];
    topBtns.translatesAutoresizingMaskIntoConstraints = NO;
    topBtns.spacing = 8.0;
    [header addSubview:topBtns];

    // 搜索栏
    UIView *searchBox = [[UIView alloc] init];
    searchBox.translatesAutoresizingMaskIntoConstraints = NO;
    searchBox.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.07];
    searchBox.layer.cornerRadius = 20.0;
    searchBox.layer.borderWidth = 0.7;
    searchBox.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.14].CGColor;
    [self.view addSubview:searchBox];

    UIImageView *sIcon = [[UIImageView alloc] initWithImage:[DYSTheme symbol:@"magnifyingglass" tint:[UIColor colorWithWhite:0.65 alpha:1.0]]];
    sIcon.translatesAutoresizingMaskIntoConstraints = NO;
    sIcon.contentMode = UIViewContentModeScaleAspectFit;
    [searchBox addSubview:sIcon];

    self.searchField = [[UITextField alloc] init];
    self.searchField.translatesAutoresizingMaskIntoConstraints = NO;
    self.searchField.delegate = self;
    self.searchField.textColor = UIColor.whiteColor;
    self.searchField.font = [UIFont systemFontOfSize:14.0];
    self.searchField.clearButtonMode = UITextFieldViewModeWhileEditing;
    self.searchField.returnKeyType = UIReturnKeySearch;
    self.searchField.attributedPlaceholder = [[NSAttributedString alloc]
        initWithString:@"搜索功能（主页模仿 / 本地礼物 / 去广告 / 防撤回…）"
            attributes:@{NSForegroundColorAttributeName: [UIColor colorWithWhite:0.58 alpha:1.0]}];
    [self.searchField addTarget:self action:@selector(dys_searchChanged:) forControlEvents:UIControlEventEditingChanged];
    [searchBox addSubview:self.searchField];

    // 中间滚动区
    self.scrollView = [[UIScrollView alloc] init];
    self.scrollView.translatesAutoresizingMaskIntoConstraints = NO;
    self.scrollView.alwaysBounceVertical = YES;
    self.scrollView.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    self.scrollView.contentInset = UIEdgeInsetsMake(8, 0, 102, 0);
    [self.view addSubview:self.scrollView];

    self.contentStack = [[UIStackView alloc] init];
    self.contentStack.translatesAutoresizingMaskIntoConstraints = NO;
    self.contentStack.axis = UILayoutConstraintAxisVertical;
    self.contentStack.spacing = 12.0;
    [self.scrollView addSubview:self.contentStack];

    // 底部悬浮毛玻璃药丸 5-Tab 栏
    UIVisualEffectView *dock = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThinMaterialDark]];
    dock.translatesAutoresizingMaskIntoConstraints = NO;
    dock.layer.cornerRadius = 31.0;
    dock.clipsToBounds = YES;
    dock.layer.borderWidth = 0.8;
    dock.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.20].CGColor;
    [self.view addSubview:dock];

    UIStackView *dockStack = [[UIStackView alloc] init];
    dockStack.translatesAutoresizingMaskIntoConstraints = NO;
    dockStack.axis = UILayoutConstraintAxisHorizontal;
    dockStack.distribution = UIStackViewDistributionFillEqually;
    dockStack.spacing = 4.0;
    [dock.contentView addSubview:dockStack];

    NSArray<NSArray<NSString *> *> *tabs = @[
        @[@"常用", @"sparkles"],
        @[@"美化", @"paintpalette"],
        @[@"视频", @"play.rectangle"],
        @[@"社交", @"bubble.left.and.bubble.right"],
        @[@"系统", @"slider.horizontal.3"],
    ];
    [tabs enumerateObjectsUsingBlock:^(NSArray<NSString *> *t, NSUInteger idx, BOOL *stop) {
        UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
        b.tag = (NSInteger)idx;
        b.layer.cornerRadius = 25.0;
        b.clipsToBounds = YES;
        [b addTarget:self action:@selector(dys_tabTapped:) forControlEvents:UIControlEventTouchUpInside];

        UIImageView *iv = [[UIImageView alloc] init];
        iv.tag = 101;
        iv.translatesAutoresizingMaskIntoConstraints = NO;
        iv.contentMode = UIViewContentModeScaleAspectFit;
        iv.userInteractionEnabled = NO;
        [b addSubview:iv];

        UILabel *lb = [[UILabel alloc] init];
        lb.tag = 102;
        lb.translatesAutoresizingMaskIntoConstraints = NO;
        lb.text = t[0];
        lb.font = [UIFont systemFontOfSize:10.5 weight:UIFontWeightSemibold];
        lb.textAlignment = NSTextAlignmentCenter;
        lb.userInteractionEnabled = NO;
        [b addSubview:lb];

        [NSLayoutConstraint activateConstraints:@[
            [iv.centerXAnchor constraintEqualToAnchor:b.centerXAnchor],
            [iv.topAnchor constraintEqualToAnchor:b.topAnchor constant:7.0],
            [iv.widthAnchor constraintEqualToConstant:19.0],
            [iv.heightAnchor constraintEqualToConstant:19.0],
            [lb.centerXAnchor constraintEqualToAnchor:b.centerXAnchor],
            [lb.topAnchor constraintEqualToAnchor:iv.bottomAnchor constant:2.0],
        ]];
        objc_setAssociatedObject(b, "sym", t[1], OBJC_ASSOCIATION_COPY_NONATOMIC);
        [self.tabButtons addObject:b];
        [dockStack addArrangedSubview:b];
    }];

    [NSLayoutConstraint activateConstraints:@[
        [grabber.topAnchor constraintEqualToAnchor:safe.topAnchor constant:8.0],
        [grabber.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [grabber.widthAnchor constraintEqualToConstant:38.0],
        [grabber.heightAnchor constraintEqualToConstant:4.0],

        [header.topAnchor constraintEqualToAnchor:grabber.bottomAnchor constant:10.0],
        [header.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:16.0],
        [header.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-16.0],
        [header.heightAnchor constraintEqualToConstant:40.0],

        [titleLbl.leadingAnchor constraintEqualToAnchor:header.leadingAnchor],
        [titleLbl.centerYAnchor constraintEqualToAnchor:header.centerYAnchor],
        [verBadge.leadingAnchor constraintEqualToAnchor:titleLbl.trailingAnchor constant:8.0],
        [verBadge.centerYAnchor constraintEqualToAnchor:header.centerYAnchor],
        [verBadge.heightAnchor constraintEqualToConstant:20.0],
        [topBtns.trailingAnchor constraintEqualToAnchor:header.trailingAnchor],
        [topBtns.centerYAnchor constraintEqualToAnchor:header.centerYAnchor],

        [searchBox.topAnchor constraintEqualToAnchor:header.bottomAnchor constant:10.0],
        [searchBox.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:16.0],
        [searchBox.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-16.0],
        [searchBox.heightAnchor constraintEqualToConstant:40.0],

        [sIcon.leadingAnchor constraintEqualToAnchor:searchBox.leadingAnchor constant:14.0],
        [sIcon.centerYAnchor constraintEqualToAnchor:searchBox.centerYAnchor],
        [sIcon.widthAnchor constraintEqualToConstant:16.0],
        [sIcon.heightAnchor constraintEqualToConstant:16.0],
        [self.searchField.leadingAnchor constraintEqualToAnchor:sIcon.trailingAnchor constant:8.0],
        [self.searchField.trailingAnchor constraintEqualToAnchor:searchBox.trailingAnchor constant:-12.0],
        [self.searchField.topAnchor constraintEqualToAnchor:searchBox.topAnchor],
        [self.searchField.bottomAnchor constraintEqualToAnchor:searchBox.bottomAnchor],

        [self.scrollView.topAnchor constraintEqualToAnchor:searchBox.bottomAnchor constant:6.0],
        [self.scrollView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.scrollView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.scrollView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],

        [self.contentStack.topAnchor constraintEqualToAnchor:self.scrollView.contentLayoutGuide.topAnchor],
        [self.contentStack.leadingAnchor constraintEqualToAnchor:self.scrollView.frameLayoutGuide.leadingAnchor constant:16.0],
        [self.contentStack.trailingAnchor constraintEqualToAnchor:self.scrollView.frameLayoutGuide.trailingAnchor constant:-16.0],
        [self.contentStack.bottomAnchor constraintEqualToAnchor:self.scrollView.contentLayoutGuide.bottomAnchor],

        [dock.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:14.0],
        [dock.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-14.0],
        [dock.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor constant:-8.0],
        [dock.heightAnchor constraintEqualToConstant:62.0],

        [dockStack.topAnchor constraintEqualToAnchor:dock.contentView.topAnchor constant:5.0],
        [dockStack.bottomAnchor constraintEqualToAnchor:dock.contentView.bottomAnchor constant:-5.0],
        [dockStack.leadingAnchor constraintEqualToAnchor:dock.contentView.leadingAnchor constant:6.0],
        [dockStack.trailingAnchor constraintEqualToAnchor:dock.contentView.trailingAnchor constant:-6.0],
    ]];

    [self dys_refreshTabBarAppearance];
}

- (void)dys_refreshTabBarAppearance {
    for (UIButton *b in self.tabButtons) {
        BOOL sel = (b.tag == self.selectedTab);
        NSString *sym = objc_getAssociatedObject(b, "sym");
        UIImageView *iv = [b viewWithTag:101];
        UILabel *lb = [b viewWithTag:102];
        b.backgroundColor = sel ? [UIColor colorWithWhite:0.96 alpha:0.95] : UIColor.clearColor;
        UIColor *fg = sel ? UIColor.blackColor : [UIColor colorWithWhite:0.68 alpha:1.0];
        iv.image = [DYSTheme symbol:sym tint:fg];
        lb.textColor = fg;
    }
}

- (void)dys_tabTapped:(UIButton *)sender {
    if (self.selectedTab == sender.tag && self.searchQuery.length == 0) return;
    self.selectedTab = sender.tag;
    self.searchField.text = @"";
    self.searchQuery = @"";
    [self.view endEditing:YES];
    [self dys_refreshTabBarAppearance];
    [self dys_rebuildContent];
    [self.scrollView setContentOffset:CGPointMake(0, -8) animated:NO];
}

- (void)dys_searchChanged:(UITextField *)tf {
    self.searchQuery = [tf.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] ?: @"";
    [self dys_rebuildContent];
}

- (BOOL)textFieldShouldReturn:(UITextField *)textField {
    [textField resignFirstResponder];
    return YES;
}

- (void)dys_openDiagnostics { [DYSDiagnostics presentFrom:self]; }
- (void)dys_openAbout { [DYSAbout presentFrom:self]; }

#pragma mark - 卡片构建助手

- (UIView *)dys_glassCard {
    UIView *card = [[UIView alloc] init];
    card.translatesAutoresizingMaskIntoConstraints = NO;
    card.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.065];
    card.layer.cornerRadius = 22.0;
    card.layer.borderWidth = 0.8;
    card.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.15].CGColor;
    card.clipsToBounds = YES;
    return card;
}

- (UILabel *)dys_sectionTitle:(NSString *)text {
    UILabel *l = [[UILabel alloc] init];
    l.text = [NSString stringWithFormat:@"  %@", text];
    l.font = [UIFont systemFontOfSize:12.5 weight:UIFontWeightMedium];
    l.textColor = [UIColor colorWithWhite:0.62 alpha:1.0];
    return l;
}

- (UIView *)dys_groupCardWithRows:(NSArray<UIView *> *)rows {
    UIView *card = [self dys_glassCard];
    UIStackView *st = [[UIStackView alloc] init];
    st.translatesAutoresizingMaskIntoConstraints = NO;
    st.axis = UILayoutConstraintAxisVertical;
    st.spacing = 0;
    [card addSubview:st];
    [NSLayoutConstraint activateConstraints:@[
        [st.topAnchor constraintEqualToAnchor:card.topAnchor constant:2.0],
        [st.bottomAnchor constraintEqualToAnchor:card.bottomAnchor constant:-2.0],
        [st.leadingAnchor constraintEqualToAnchor:card.leadingAnchor],
        [st.trailingAnchor constraintEqualToAnchor:card.trailingAnchor],
    ]];
    [rows enumerateObjectsUsingBlock:^(UIView *row, NSUInteger idx, BOOL *stop) {
        [st addArrangedSubview:row];
        if (idx + 1 < rows.count) {
            UIView *sepWrap = [[UIView alloc] init];
            UIView *sep = [[UIView alloc] init];
            sep.translatesAutoresizingMaskIntoConstraints = NO;
            sep.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.08];
            [sepWrap addSubview:sep];
            [NSLayoutConstraint activateConstraints:@[
                [sep.leadingAnchor constraintEqualToAnchor:sepWrap.leadingAnchor constant:50.0],
                [sep.trailingAnchor constraintEqualToAnchor:sepWrap.trailingAnchor constant:-14.0],
                [sep.topAnchor constraintEqualToAnchor:sepWrap.topAnchor],
                [sep.bottomAnchor constraintEqualToAnchor:sepWrap.bottomAnchor],
                [sep.heightAnchor constraintEqualToConstant:0.5],
            ]];
            [st addArrangedSubview:sepWrap];
        }
    }];
    return card;
}

- (UIView *)dys_navRow:(NSString *)title subtitle:(NSString *)sub icon:(NSString *)icon
                status:(NSString *)status statusColor:(UIColor *)stColor action:(void (^)(void))block {
    UIButton *btn = [UIButton buttonWithType:UIButtonTypeCustom];
    btn.translatesAutoresizingMaskIntoConstraints = NO;
    [btn addAction:[UIAction actionWithHandler:^(__unused __kindof UIAction *a) {
        if (block) block();
    }] forControlEvents:UIControlEventTouchUpInside];

    UIImageView *iv = [[UIImageView alloc] initWithImage:[DYSTheme symbol:icon tint:[UIColor colorWithWhite:0.78 alpha:1.0]]];
    iv.translatesAutoresizingMaskIntoConstraints = NO;
    iv.contentMode = UIViewContentModeScaleAspectFit;
    iv.userInteractionEnabled = NO;
    [btn addSubview:iv];

    UILabel *tl = [[UILabel alloc] init];
    tl.translatesAutoresizingMaskIntoConstraints = NO;
    tl.text = title;
    tl.font = [UIFont systemFontOfSize:15.5 weight:UIFontWeightSemibold];
    tl.textColor = UIColor.whiteColor;
    tl.userInteractionEnabled = NO;
    [btn addSubview:tl];

    UILabel *sl = [[UILabel alloc] init];
    sl.translatesAutoresizingMaskIntoConstraints = NO;
    sl.text = sub;
    sl.font = [UIFont systemFontOfSize:12.0];
    sl.textColor = [UIColor colorWithWhite:0.58 alpha:1.0];
    sl.numberOfLines = 1;
    sl.userInteractionEnabled = NO;
    [btn addSubview:sl];

    UILabel *stLbl = [[UILabel alloc] init];
    stLbl.translatesAutoresizingMaskIntoConstraints = NO;
    stLbl.text = status ?: @"";
    stLbl.font = [UIFont systemFontOfSize:13.0 weight:UIFontWeightMedium];
    stLbl.textColor = stColor ?: [UIColor colorWithWhite:0.56 alpha:1.0];
    stLbl.textAlignment = NSTextAlignmentRight;
    stLbl.userInteractionEnabled = NO;
    [stLbl setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [btn addSubview:stLbl];

    UILabel *chev = [[UILabel alloc] init];
    chev.translatesAutoresizingMaskIntoConstraints = NO;
    chev.text = @"›";
    chev.font = [UIFont systemFontOfSize:20.0 weight:UIFontWeightRegular];
    chev.textColor = [UIColor colorWithWhite:0.45 alpha:1.0];
    chev.userInteractionEnabled = NO;
    [btn addSubview:chev];

    [NSLayoutConstraint activateConstraints:@[
        [btn.heightAnchor constraintGreaterThanOrEqualToConstant:(sub.length ? 64.0 : 52.0)],
        [iv.leadingAnchor constraintEqualToAnchor:btn.leadingAnchor constant:16.0],
        [iv.centerYAnchor constraintEqualToAnchor:btn.centerYAnchor],
        [iv.widthAnchor constraintEqualToConstant:22.0],
        [iv.heightAnchor constraintEqualToConstant:22.0],

        [chev.trailingAnchor constraintEqualToAnchor:btn.trailingAnchor constant:-14.0],
        [chev.centerYAnchor constraintEqualToAnchor:btn.centerYAnchor],
        [stLbl.trailingAnchor constraintEqualToAnchor:chev.leadingAnchor constant:-6.0],
        [stLbl.centerYAnchor constraintEqualToAnchor:btn.centerYAnchor],

        [tl.leadingAnchor constraintEqualToAnchor:iv.trailingAnchor constant:12.0],
        [tl.trailingAnchor constraintLessThanOrEqualToAnchor:stLbl.leadingAnchor constant:-8.0],
        [tl.topAnchor constraintEqualToAnchor:btn.topAnchor constant:(sub.length ? 12.0 : 16.0)],

        [sl.leadingAnchor constraintEqualToAnchor:tl.leadingAnchor],
        [sl.trailingAnchor constraintLessThanOrEqualToAnchor:stLbl.leadingAnchor constant:-8.0],
        [sl.topAnchor constraintEqualToAnchor:tl.bottomAnchor constant:3.0],
        [sl.bottomAnchor constraintLessThanOrEqualToAnchor:btn.bottomAnchor constant:-10.0],
    ]];
    return btn;
}

- (UIView *)dys_switchRow:(NSString *)title subtitle:(NSString *)sub icon:(NSString *)icon
                       on:(BOOL)on onChange:(void (^)(BOOL))handler {
    UIView *row = [[UIView alloc] init];
    row.translatesAutoresizingMaskIntoConstraints = NO;

    UIImageView *iv = [[UIImageView alloc] initWithImage:[DYSTheme symbol:icon tint:[UIColor colorWithWhite:0.78 alpha:1.0]]];
    iv.translatesAutoresizingMaskIntoConstraints = NO;
    iv.contentMode = UIViewContentModeScaleAspectFit;
    [row addSubview:iv];

    UILabel *tl = [[UILabel alloc] init];
    tl.translatesAutoresizingMaskIntoConstraints = NO;
    tl.text = title;
    tl.font = [UIFont systemFontOfSize:15.5 weight:UIFontWeightSemibold];
    tl.textColor = UIColor.whiteColor;
    [row addSubview:tl];

    UISwitch *sw = [DYSTheme amberSwitchOn:on onChange:handler];
    sw.translatesAutoresizingMaskIntoConstraints = NO;
    sw.onTintColor = [DYSTheme emeraldAccent];
    [row addSubview:sw];

    NSMutableArray *c = [NSMutableArray arrayWithArray:@[
        [row.heightAnchor constraintGreaterThanOrEqualToConstant:(sub.length ? 64.0 : 54.0)],
        [iv.leadingAnchor constraintEqualToAnchor:row.leadingAnchor constant:16.0],
        [iv.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
        [iv.widthAnchor constraintEqualToConstant:22.0],
        [iv.heightAnchor constraintEqualToConstant:22.0],
        [sw.trailingAnchor constraintEqualToAnchor:row.trailingAnchor constant:-14.0],
        [sw.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
        [tl.leadingAnchor constraintEqualToAnchor:iv.trailingAnchor constant:12.0],
        [tl.trailingAnchor constraintLessThanOrEqualToAnchor:sw.leadingAnchor constant:-10.0],
    ]];

    if (sub.length) {
        UILabel *sl = [[UILabel alloc] init];
        sl.translatesAutoresizingMaskIntoConstraints = NO;
        sl.text = sub;
        sl.font = [UIFont systemFontOfSize:12.0];
        sl.textColor = [UIColor colorWithWhite:0.58 alpha:1.0];
        [row addSubview:sl];
        [c addObjectsFromArray:@[
            [tl.topAnchor constraintEqualToAnchor:row.topAnchor constant:12.0],
            [sl.leadingAnchor constraintEqualToAnchor:tl.leadingAnchor],
            [sl.trailingAnchor constraintLessThanOrEqualToAnchor:sw.leadingAnchor constant:-10.0],
            [sl.topAnchor constraintEqualToAnchor:tl.bottomAnchor constant:3.0],
            [sl.bottomAnchor constraintLessThanOrEqualToAnchor:row.bottomAnchor constant:-10.0],
        ]];
    } else {
        [c addObject:[tl.centerYAnchor constraintEqualToAnchor:row.centerYAnchor]];
    }
    [NSLayoutConstraint activateConstraints:c];
    return row;
}

- (UIView *)dys_tileCard:(NSString *)title subtitle:(NSString *)sub icon:(NSString *)icon
                  active:(BOOL)active action:(void (^)(void))block {
    UIButton *tile = [UIButton buttonWithType:UIButtonTypeCustom];
    tile.translatesAutoresizingMaskIntoConstraints = NO;
    tile.backgroundColor = [UIColor colorWithWhite:1.0 alpha:(active ? 0.11 : 0.065)];
    tile.layer.cornerRadius = 20.0;
    tile.layer.borderWidth = 0.8;
    tile.layer.borderColor = (active ? [[DYSTheme emeraldAccent] colorWithAlphaComponent:0.55]
                                     : [UIColor colorWithWhite:1.0 alpha:0.15]).CGColor;
    [tile addAction:[UIAction actionWithHandler:^(__unused __kindof UIAction *a) {
        if (block) block();
    }] forControlEvents:UIControlEventTouchUpInside];

    UIImageView *iv = [[UIImageView alloc] initWithImage:[DYSTheme symbol:icon tint:(active ? [DYSTheme emeraldAccent] : [UIColor colorWithWhite:0.82 alpha:1.0])]];
    iv.translatesAutoresizingMaskIntoConstraints = NO;
    iv.contentMode = UIViewContentModeScaleAspectFit;
    iv.userInteractionEnabled = NO;
    [tile addSubview:iv];

    UIView *dot = [[UIView alloc] init];
    dot.translatesAutoresizingMaskIntoConstraints = NO;
    dot.layer.cornerRadius = 4.0;
    dot.backgroundColor = active ? [DYSTheme emeraldAccent] : [UIColor colorWithWhite:1.0 alpha:0.16];
    dot.userInteractionEnabled = NO;
    [tile addSubview:dot];

    UILabel *tl = [[UILabel alloc] init];
    tl.translatesAutoresizingMaskIntoConstraints = NO;
    tl.text = title;
    tl.font = [UIFont systemFontOfSize:15.5 weight:UIFontWeightBold];
    tl.textColor = UIColor.whiteColor;
    tl.userInteractionEnabled = NO;
    [tile addSubview:tl];

    UILabel *sl = [[UILabel alloc] init];
    sl.translatesAutoresizingMaskIntoConstraints = NO;
    sl.text = sub;
    sl.font = [UIFont systemFontOfSize:11.8];
    sl.textColor = [UIColor colorWithWhite:0.58 alpha:1.0];
    sl.userInteractionEnabled = NO;
    [tile addSubview:sl];

    [NSLayoutConstraint activateConstraints:@[
        [tile.heightAnchor constraintEqualToConstant:94.0],
        [iv.topAnchor constraintEqualToAnchor:tile.topAnchor constant:14.0],
        [iv.leadingAnchor constraintEqualToAnchor:tile.leadingAnchor constant:14.0],
        [iv.widthAnchor constraintEqualToConstant:22.0],
        [iv.heightAnchor constraintEqualToConstant:22.0],

        [dot.topAnchor constraintEqualToAnchor:tile.topAnchor constant:14.0],
        [dot.trailingAnchor constraintEqualToAnchor:tile.trailingAnchor constant:-14.0],
        [dot.widthAnchor constraintEqualToConstant:8.0],
        [dot.heightAnchor constraintEqualToConstant:8.0],

        [tl.leadingAnchor constraintEqualToAnchor:tile.leadingAnchor constant:14.0],
        [tl.trailingAnchor constraintEqualToAnchor:tile.trailingAnchor constant:-14.0],
        [tl.topAnchor constraintEqualToAnchor:iv.bottomAnchor constant:10.0],

        [sl.leadingAnchor constraintEqualToAnchor:tl.leadingAnchor],
        [sl.trailingAnchor constraintEqualToAnchor:tl.trailingAnchor],
        [sl.topAnchor constraintEqualToAnchor:tl.bottomAnchor constant:3.0],
    ]];
    return tile;
}

- (UIView *)dys_pillButton:(NSString *)title icon:(NSString *)icon action:(void (^)(void))block {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
    b.translatesAutoresizingMaskIntoConstraints = NO;
    b.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.075];
    b.layer.cornerRadius = 21.0;
    b.layer.borderWidth = 0.8;
    b.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.15].CGColor;
    [b setTitle:[NSString stringWithFormat:@" %@", title] forState:UIControlStateNormal];
    [b setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    b.titleLabel.font = [UIFont systemFontOfSize:12.5 weight:UIFontWeightSemibold];
    [b setImage:[DYSTheme symbol:icon tint:[UIColor colorWithWhite:0.9 alpha:1.0]] forState:UIControlStateNormal];
    [b addAction:[UIAction actionWithHandler:^(__unused __kindof UIAction *a) {
        if (block) block();
    }] forControlEvents:UIControlEventTouchUpInside];
    [b.heightAnchor constraintEqualToConstant:42.0].active = YES;
    return b;
}

- (NSInteger)dys_activeFeatureCount {
    NSInteger c = 0;
    if ([DYSProfileMimic isActive]) c++;
    if ([DYSSettings boolForKey:DYSKeyLocalGiftEnabled default:NO]) c++;
    if ([DYSSettings boolForKey:DYSKeyLocalGiftWealthOn default:NO]) c++;
    if ([DYSSettings boolForKey:DYSKeyAppearGlassTabBar default:NO]) c++;
    if ([DYSSettings boolForKey:DYSKeyPurifyFilterAds default:YES]) c++;
    if ([DYSSettings boolForKey:DYSKeyPurifyPureMode default:NO]) c++;
    if ([DYSSettings boolForKey:DYSKeyMediaNoWatermark default:YES]) c++;
    if ([DYSSettings boolForKey:DYSKeySocialAntiRecall default:YES]) c++;
    return c;
}

#pragma mark - 构建 5 个分页视图

- (void)dys_rebuildContent {
    for (UIView *v in [self.contentStack.arrangedSubviews copy]) {
        [self.contentStack removeArrangedSubview:v];
        [v removeFromSuperview];
    }

    if (self.searchQuery.length > 0) {
        [self dys_buildSearchResults:self.searchQuery];
        return;
    }

    switch (self.selectedTab) {
        case 0: [self dys_buildCommonTab]; break;
        case 1: [self dys_buildBeautyTab]; break;
        case 2: [self dys_buildVideoTab]; break;
        case 3: [self dys_buildSocialTab]; break;
        default: [self dys_buildSystemTab]; break;
    }
}

// Tab 0：常用（1:1 贴近截图 1）
- (void)dys_buildCommonTab {
    __weak typeof(self) ws = self;

    // 1) 液态玻璃与评论透明大卡片
    UIView *glassCard = [self dys_glassCard];
    UIStackView *gs = [[UIStackView alloc] init];
    gs.translatesAutoresizingMaskIntoConstraints = NO;
    gs.axis = UILayoutConstraintAxisVertical;
    gs.spacing = 12.0;
    [glassCard addSubview:gs];
    [NSLayoutConstraint activateConstraints:@[
        [gs.topAnchor constraintEqualToAnchor:glassCard.topAnchor constant:14.0],
        [gs.bottomAnchor constraintEqualToAnchor:glassCard.bottomAnchor constant:-14.0],
        [gs.leadingAnchor constraintEqualToAnchor:glassCard.leadingAnchor constant:14.0],
        [gs.trailingAnchor constraintEqualToAnchor:glassCard.trailingAnchor constant:-14.0],
    ]];

    BOOL glassOn = [DYSSettings boolForKey:DYSKeyAppearGlassTabBar default:NO];
    UIView *topRow = [[UIView alloc] init];
    UIImageView *dropIv = [[UIImageView alloc] initWithImage:[DYSTheme symbol:@"drop.fill" tint:UIColor.whiteColor]];
    dropIv.translatesAutoresizingMaskIntoConstraints = NO;
    dropIv.contentMode = UIViewContentModeScaleAspectFit;
    [topRow addSubview:dropIv];

    UILabel *gTitle = [[UILabel alloc] init];
    gTitle.translatesAutoresizingMaskIntoConstraints = NO;
    gTitle.text = @"液态玻璃与评论透明 ›";
    gTitle.font = [UIFont systemFontOfSize:16.0 weight:UIFontWeightBold];
    gTitle.textColor = UIColor.whiteColor;
    [topRow addSubview:gTitle];

    UILabel *gSub = [[UILabel alloc] init];
    gSub.translatesAutoresizingMaskIntoConstraints = NO;
    gSub.text = glassOn ? @"已开启 · 底栏液态玻璃生效中" : @"未开启 · 点此进入底栏与视觉细调";
    gSub.font = [UIFont systemFontOfSize:12.0];
    gSub.textColor = [UIColor colorWithWhite:0.60 alpha:1.0];
    [topRow addSubview:gSub];

    UISwitch *gSw = [DYSTheme amberSwitchOn:glassOn onChange:^(BOOL on) {
        [DYSSettings setBool:on forKey:DYSKeyAppearGlassTabBar];
    }];
    gSw.translatesAutoresizingMaskIntoConstraints = NO;
    gSw.onTintColor = [DYSTheme emeraldAccent];
    [topRow addSubview:gSw];

    [NSLayoutConstraint activateConstraints:@[
        [topRow.heightAnchor constraintEqualToConstant:44.0],
        [dropIv.leadingAnchor constraintEqualToAnchor:topRow.leadingAnchor],
        [dropIv.centerYAnchor constraintEqualToAnchor:topRow.centerYAnchor],
        [dropIv.widthAnchor constraintEqualToConstant:20.0],
        [dropIv.heightAnchor constraintEqualToConstant:20.0],
        [gSw.trailingAnchor constraintEqualToAnchor:topRow.trailingAnchor],
        [gSw.centerYAnchor constraintEqualToAnchor:topRow.centerYAnchor],
        [gTitle.leadingAnchor constraintEqualToAnchor:dropIv.trailingAnchor constant:10.0],
        [gTitle.topAnchor constraintEqualToAnchor:topRow.topAnchor constant:2.0],
        [gSub.leadingAnchor constraintEqualToAnchor:gTitle.leadingAnchor],
        [gSub.topAnchor constraintEqualToAnchor:gTitle.bottomAnchor constant:2.0],
    ]];
    [gs addArrangedSubview:topRow];

    // 4 个材质预设胶囊
    NSInteger presetIdx = (NSInteger)[DYSSettings doubleForKey:DYSKeyAppearGlassPreset default:0];
    NSArray<NSString *> *presets = @[@"露珠清透", @"曜影电影", @"棱镜透镜", @"空间云"];
    UIStackView *pRow = [[UIStackView alloc] init];
    pRow.axis = UILayoutConstraintAxisHorizontal;
    pRow.distribution = UIStackViewDistributionFillEqually;
    pRow.spacing = 6.0;
    [presets enumerateObjectsUsingBlock:^(NSString *name, NSUInteger idx, BOOL *stop) {
        UIButton *pb = [UIButton buttonWithType:UIButtonTypeCustom];
        BOOL sel = ((NSInteger)idx == presetIdx);
        pb.backgroundColor = sel ? [UIColor colorWithWhite:1.0 alpha:0.22] : [UIColor colorWithWhite:1.0 alpha:0.08];
        pb.layer.cornerRadius = 15.0;
        pb.layer.borderWidth = 0.6;
        pb.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:(sel ? 0.35 : 0.12)].CGColor;
        [pb setTitle:name forState:UIControlStateNormal];
        [pb setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
        pb.titleLabel.font = [UIFont systemFontOfSize:11.5 weight:UIFontWeightSemibold];
        [pb.heightAnchor constraintEqualToConstant:30.0].active = YES;
        [pb addAction:[UIAction actionWithHandler:^(__unused __kindof UIAction *a) {
            [DYSSettings setDouble:(double)idx forKey:DYSKeyAppearGlassPreset];
            DYSShowToast([NSString stringWithFormat:@"已切换玻璃预设：%@", name]);
        }] forControlEvents:UIControlEventTouchUpInside];
        [pRow addArrangedSubview:pb];
    }];
    [gs addArrangedSubview:pRow];

    // 雾透 <-> 清透滑块
    double clarity = [DYSSettings doubleForKey:DYSKeyAppearGlassClarity default:78.0];
    UIView *slHeader = [[UIView alloc] init];
    UILabel *slLeft = [[UILabel alloc] init];
    slLeft.translatesAutoresizingMaskIntoConstraints = NO;
    slLeft.text = @"雾透 ↔ 清透";
    slLeft.font = [UIFont systemFontOfSize:12.0];
    slLeft.textColor = [UIColor colorWithWhite:0.62 alpha:1.0];
    [slHeader addSubview:slLeft];

    UILabel *slRight = [[UILabel alloc] init];
    slRight.translatesAutoresizingMaskIntoConstraints = NO;
    slRight.text = [NSString stringWithFormat:@"%.0f%%", clarity];
    slRight.font = [UIFont monospacedDigitSystemFontOfSize:12.5 weight:UIFontWeightSemibold];
    slRight.textColor = UIColor.whiteColor;
    [slHeader addSubview:slRight];
    [NSLayoutConstraint activateConstraints:@[
        [slHeader.heightAnchor constraintEqualToConstant:18.0],
        [slLeft.leadingAnchor constraintEqualToAnchor:slHeader.leadingAnchor],
        [slLeft.centerYAnchor constraintEqualToAnchor:slHeader.centerYAnchor],
        [slRight.trailingAnchor constraintEqualToAnchor:slHeader.trailingAnchor],
        [slRight.centerYAnchor constraintEqualToAnchor:slHeader.centerYAnchor],
    ]];
    [gs addArrangedSubview:slHeader];

    UISlider *slider = [[UISlider alloc] init];
    slider.minimumValue = 10.0;
    slider.maximumValue = 100.0;
    slider.value = (float)clarity;
    slider.minimumTrackTintColor = UIColor.whiteColor;
    slider.maximumTrackTintColor = [UIColor colorWithWhite:1.0 alpha:0.2];
    __weak UISlider *weakSl = slider;
    [slider addAction:[UIAction actionWithHandler:^(__unused __kindof UIAction *a) {
        if (!weakSl) return;
        slRight.text = [NSString stringWithFormat:@"%.0f%%", weakSl.value];
        [DYSSettings setDouble:weakSl.value forKey:DYSKeyAppearGlassClarity];
    }] forControlEvents:UIControlEventTouchUpInside];
    [gs addArrangedSubview:slider];

    [self.contentStack addArrangedSubview:glassCard];

    // 2) 2x2 快捷磁贴网格
    UIStackView *gridRow1 = [[UIStackView alloc] initWithArrangedSubviews:@[
        [self dys_tileCard:@"主页模仿" subtitle:@"克隆他人与手动编辑" icon:@"person.crop.rectangle.stack"
                    active:[DYSProfileMimic isActive] action:^{ [DYSProfileMimic presentEditorFrom:ws]; }],
        [self dys_tileCard:@"本地礼物" subtitle:@"零扣真钻全屏特效" icon:@"gift"
                    active:[DYSSettings boolForKey:DYSKeyLocalGiftEnabled default:NO]
                    action:^{ [DYSLocalGift presentLocalGiftFrom:ws]; }],
    ]];
    gridRow1.distribution = UIStackViewDistributionFillEqually;
    gridRow1.spacing = 10.0;
    [self.contentStack addArrangedSubview:gridRow1];

    BOOL adOn = [DYSSettings boolForKey:DYSKeyPurifyFilterAds default:YES];
    BOOL pureOn = [DYSSettings boolForKey:DYSKeyPurifyPureMode default:NO];
    UIStackView *gridRow2 = [[UIStackView alloc] initWithArrangedSubviews:@[
        [self dys_tileCard:@"广告拦截" subtitle:@"一键跳过广告与投流" icon:@"shield.lefthalf.filled"
                    active:adOn action:^{
            [DYSSettings setBool:!adOn forKey:DYSKeyPurifyFilterAds];
            DYSShowToast(!adOn ? @"已开启广告拦截" : @"已关闭广告拦截");
        }],
        [self dys_tileCard:@"全图清屏" subtitle:@"纯净沉浸全屏刷视频" icon:@"viewfinder"
                    active:pureOn action:^{
            [DYSSettings setBool:!pureOn forKey:DYSKeyPurifyPureMode];
            DYSShowToast(!pureOn ? @"已开启全图清屏" : @"已关闭全图清屏");
        }],
    ]];
    gridRow2.distribution = UIStackViewDistributionFillEqually;
    gridRow2.spacing = 10.0;
    [self.contentStack addArrangedSubview:gridRow2];

    // 3) 3 个横向药丸快捷按钮
    UIStackView *pills = [[UIStackView alloc] initWithArrangedSubviews:@[
        [self dys_pillButton:@"无水印保存" icon:@"arrow.down.circle" action:^{
            BOOL nw = ![DYSSettings boolForKey:DYSKeyMediaNoWatermark default:YES];
            [DYSSettings setBool:nw forKey:DYSKeyMediaNoWatermark];
            DYSShowToast(nw ? @"无水印保存已开启" : @"无水印保存已关闭");
        }],
        [self dys_pillButton:@"41.6 自检" icon:@"stethoscope" action:^{ [DYSDiagnostics presentFrom:ws]; }],
        [self dys_pillButton:@"配置备份" icon:@"externaldrive" action:^{ [DYSConfigBackup presentFrom:ws]; }],
    ]];
    pills.distribution = UIStackViewDistributionFillEqually;
    pills.spacing = 8.0;
    [self.contentStack addArrangedSubview:pills];

    // 4) 状态管理与快捷维护
    [self.contentStack addArrangedSubview:[self dys_sectionTitle:@"状态管理与快捷维护"]];
    BOOL pSave = [DYSSettings boolForKey:DYSKeySystemPowerSave default:NO];
    [self.contentStack addArrangedSubview:[self dys_groupCardWithRows:@[
        [self dys_navRow:@"已开启的功能"
                subtitle:@"主页模仿 · 本地礼物 · 净化过滤 · 防撤回等总览"
                    icon:@"checkmark.circle.fill"
                  status:[NSString stringWithFormat:@"%ld 项", (long)[self dys_activeFeatureCount]]
             statusColor:[DYSTheme emeraldAccent]
                  action:^{ [DYSDiagnostics presentFrom:ws]; }],
        [self dys_navRow:@"省电流畅模式"
                subtitle:@"发热/耗电高时一键减负提速"
                    icon:@"battery.75"
                  status:pSave ? @"已开启" : @"未开启"
             statusColor:pSave ? [DYSTheme emeraldAccent] : nil
                  action:^{
            [DYSSettings setBool:!pSave forKey:DYSKeySystemPowerSave];
            DYSShowToast(!pSave ? @"已开启省电流畅模式" : @"已关闭省电流畅模式");
        }],
        [self dys_navRow:@"一键恢复默认设置"
                subtitle:@"备份导入、撤销或将全部开关重置为初始状态"
                    icon:@"arrow.counterclockwise.circle"
                  status:@"一键还原"
             statusColor:[DYSTheme coralDanger]
                  action:^{ [DYSConfigBackup presentFrom:ws]; }],
    ]]];
}

// Tab 1：美化（1:1 贴近截图 4）
- (void)dys_buildBeautyTab {
    __weak typeof(self) ws = self;
    BOOL glassOn = [DYSSettings boolForKey:DYSKeyAppearGlassTabBar default:NO];
    double topAlpha = [DYSSettings doubleForKey:DYSKeyAppearTopBarAlpha default:1.0];
    BOOL hasBg = [DYSSettings stringForKey:DYSKeyAppearBgImagePath].length > 0;

    [self.contentStack addArrangedSubview:[self dys_sectionTitle:@"主题、壁纸与全局材质"]];
    [self.contentStack addArrangedSubview:[self dys_groupCardWithRows:@[
        [self dys_navRow:@"主题强调色库" subtitle:@"琥珀橙 · 极光靛蓝 · 樱花粉 · 翡翠绿 · 晴空蓝"
                    icon:@"paintpalette" status:@"自定义" statusColor:nil
                  action:^{ [DYSAppearance presentFrom:ws]; }],
        [self dys_navRow:@"自定义背景壁纸" subtitle:@"从相册选取图片作为插件/主页自定义背景"
                    icon:@"photo.on.rectangle.angled" status:hasBg ? @"已设置" : @"默认"
             statusColor:hasBg ? [DYSTheme emeraldAccent] : nil
                  action:^{ [DYSAppearance presentFrom:ws]; }],
        [self dys_navRow:@"液态玻璃与评论透明" subtitle:@"全局玻璃预设 · 底栏透镜 · 雾透清透调节"
                    icon:@"drop" status:glassOn ? @"已开启" : @"未开启"
             statusColor:glassOn ? [DYSTheme emeraldAccent] : nil
                  action:^{ [DYSAppearance presentFrom:ws]; }],
    ]]];

    [self.contentStack addArrangedSubview:[self dys_sectionTitle:@"首页顶栏、布局与底栏"]];
    [self.contentStack addArrangedSubview:[self dys_groupCardWithRows:@[
        [self dys_navRow:@"首页顶栏透明度" subtitle:@"自由调节推荐/关注顶栏的视觉通透度"
                    icon:@"menubar.rectangle" status:[NSString stringWithFormat:@"%.0f%%", topAlpha * 100] statusColor:nil
                  action:^{ [DYSAppearance presentFrom:ws]; }],
        [self dys_switchRow:@"底栏液态玻璃质感" subtitle:@"底部导航栏呈现半透明毛玻璃圆角"
                       icon:@"dock.rectangle" on:glassOn
                   onChange:^(BOOL on) { [DYSSettings setBool:on forKey:DYSKeyAppearGlassTabBar]; }],
        [self dys_switchRow:@"隐藏底栏拍摄（+）按钮" subtitle:@"精简底部导航栏，避免误触打开相机"
                       icon:@"minus.circle" on:[DYSSettings boolForKey:DYSKeyPurifyHidePlusTab default:NO]
                   onChange:^(BOOL on) { [DYSSettings setBool:on forKey:DYSKeyPurifyHidePlusTab]; }],
        [self dys_switchRow:@"隐藏右侧交互按钮栏" subtitle:@"纯净浏览视频画面，隐藏右侧图标列"
                       icon:@"sidebar.right" on:[DYSSettings boolForKey:DYSKeyPurifyHideRightRail default:NO]
                   onChange:^(BOOL on) { [DYSSettings setBool:on forKey:DYSKeyPurifyHideRightRail]; }],
    ]]];
}

// Tab 2：视频
- (void)dys_buildVideoTab {
    __weak typeof(self) ws = self;
    double defSp = [DYSSettings doubleForKey:DYSKeyPlayDefaultSpeed default:1.0];
    double lpSp = [DYSSettings doubleForKey:DYSKeyPlayLongPressSpeed default:2.0];

    [self.contentStack addArrangedSubview:[self dys_sectionTitle:@"播放控制与倍速"]];
    [self.contentStack addArrangedSubview:[self dys_groupCardWithRows:@[
        [self dys_navRow:@"视频播放增强与倍速" subtitle:@"默认倍速 · 长按快进倍速 · 防误触设置"
                    icon:@"bolt.circle" status:[NSString stringWithFormat:@"%.2gx / %.2gx", defSp, lpSp] statusColor:[DYSTheme emeraldAccent]
                  action:^{ [DYSPlayback presentFrom:ws]; }],
        [self dys_switchRow:@"自动连播下一条" subtitle:@"视频播放结束自动切换下一条"
                       icon:@"forward.end.circle" on:[DYSSettings boolForKey:DYSKeyPlayAutoNext default:NO]
                   onChange:^(BOOL on) { [DYSSettings setBool:on forKey:DYSKeyPlayAutoNext]; }],
        [self dys_switchRow:@"进度条常驻显示" subtitle:@"播放时始终显示底部进度条方便拖动"
                       icon:@"slider.horizontal.below.rectangle" on:[DYSSettings boolForKey:DYSKeyPlayAlwaysProgress default:YES]
                   onChange:^(BOOL on) { [DYSSettings setBool:on forKey:DYSKeyPlayAlwaysProgress]; }],
        [self dys_switchRow:@"打开评论区暂停视频" subtitle:@"展开评论列表时自动暂停当前画面"
                       icon:@"pause.circle" on:[DYSSettings boolForKey:DYSKeyPlayPauseOnComment default:NO]
                   onChange:^(BOOL on) { [DYSSettings setBool:on forKey:DYSKeyPlayPauseOnComment]; }],
    ]]];

    [self.contentStack addArrangedSubview:[self dys_sectionTitle:@"信息流净化与无水印保存"]];
    [self.contentStack addArrangedSubview:[self dys_groupCardWithRows:@[
        [self dys_navRow:@"界面净化与广告过滤" subtitle:@"广告 / 直播推送 / 带货视频过滤细项"
                    icon:@"sparkles.rectangle.stack" status:@"进入配置" statusColor:nil
                  action:^{ [DYSPurify presentFrom:ws]; }],
        [self dys_switchRow:@"无水印保存（视频 / 图集 / 头像）" subtitle:@"分享面板注入「无水印保存」按钮"
                       icon:@"arrow.down.circle" on:[DYSSettings boolForKey:DYSKeyMediaNoWatermark default:YES]
                   onChange:^(BOOL on) { [DYSSettings setBool:on forKey:DYSKeyMediaNoWatermark]; }],
        [self dys_switchRow:@"视频一键直存最高画质" subtitle:@"关闭后保存时弹出 4K/2K/1080P 选择"
                       icon:@"film" on:[DYSSettings boolForKey:DYSKeyMediaOneTapVideo default:YES]
                   onChange:^(BOOL on) { [DYSSettings setBool:on forKey:DYSKeyMediaOneTapVideo]; }],
    ]]];
}

// Tab 3：社交（1:1 贴近截图 3）
- (void)dys_buildSocialTab {
    __weak typeof(self) ws = self;
    BOOL recallOn = [DYSSettings boolForKey:DYSKeySocialAntiRecall default:YES];
    BOOL mimicOn = [DYSProfileMimic isActive];
    BOOL giftOn = [DYSSettings boolForKey:DYSKeyLocalGiftEnabled default:NO];
    BOOL wealthOn = [DYSSettings boolForKey:DYSKeyLocalGiftWealthOn default:NO];

    [self.contentStack addArrangedSubview:[self dys_sectionTitle:@"私信隐私与消息工具"]];
    [self.contentStack addArrangedSubview:[self dys_groupCardWithRows:@[
        [self dys_navRow:@"隐私保护与防撤回" subtitle:@"消息防撤回 · 撤回存档 · 隐身输入 · 拦截已读"
                    icon:@"lock.shield" status:recallOn ? @"已开启" : @"未开启"
             statusColor:recallOn ? [DYSTheme emeraldAccent] : nil
                  action:^{ [DYSSocial presentFrom:ws]; }],
        [self dys_switchRow:@"评论区图片无水印保存" subtitle:@"支持保存评论区高清配图到相册"
                       icon:@"photo.badge.arrow.down" on:[DYSSettings boolForKey:DYSKeySocialCommentImgSave default:YES]
                   onChange:^(BOOL on) { [DYSSettings setBool:on forKey:DYSKeySocialCommentImgSave]; }],
    ]]];

    [self.contentStack addArrangedSubview:[self dys_sectionTitle:@"主页监控与模拟娱乐"]];
    [self.contentStack addArrangedSubview:[self dys_groupCardWithRows:@[
        [self dys_navRow:@"主页数据与伪装模拟" subtitle:@"本地自定义获赞/粉丝/灯牌等级 · 一键克隆他人主页"
                    icon:@"theatermasks" status:mimicOn ? @"生效中" : @"未开启"
             statusColor:mimicOn ? [DYSTheme emeraldAccent] : nil
                  action:^{ [DYSProfileMimic presentEditorFrom:ws]; }],
    ]]];

    [self.contentStack addArrangedSubview:[self dys_sectionTitle:@"直播间全能助手"]];
    [self.contentStack addArrangedSubview:[self dys_groupCardWithRows:@[
        [self dys_navRow:@"直播本地礼物特效" subtitle:@"本地模拟刷礼 · 虚拟余额零扣真钻 · 稀有礼物捕获库"
                    icon:@"gift" status:giftOn ? @"已开启" : @"未开启"
             statusColor:giftOn ? [DYSTheme emeraldAccent] : nil
                  action:^{ [DYSLocalGift presentLocalGiftFrom:ws]; }],
        [self dys_navRow:@"神豪进房与神秘人横幅" subtitle:@"财富等级 Lv.1~75 · 左上角豪华送礼与进房横幅"
                    icon:@"crown" status:wealthOn ? @"已开启" : @"未开启"
             statusColor:wealthOn ? [DYSTheme emeraldAccent] : nil
                  action:^{ [DYSLocalGift presentBannerFrom:ws]; }],
    ]]];
}

// Tab 4：系统（1:1 贴近截图 2）
- (void)dys_buildSystemTab {
    __weak typeof(self) ws = self;

    [self.contentStack addArrangedSubview:[self dys_sectionTitle:@"常用系统开关"]];
    [self.contentStack addArrangedSubview:[self dys_groupCardWithRows:@[
        [self dys_switchRow:@"省电流畅模式" subtitle:nil icon:@"battery.75"
                         on:[DYSSettings boolForKey:DYSKeySystemPowerSave default:NO]
                   onChange:^(BOOL on) { [DYSSettings setBool:on forKey:DYSKeySystemPowerSave]; }],
        [self dys_switchRow:@"屏蔽抖音官方强制更新" subtitle:nil icon:@"hand.raised"
                         on:[DYSSettings boolForKey:DYSKeyPurifyBlockUpdate default:YES]
                   onChange:^(BOOL on) { [DYSSettings setBool:on forKey:DYSKeyPurifyBlockUpdate]; }],
        [self dys_switchRow:@"快捷悬浮球" subtitle:nil icon:@"circle.grid.3x3"
                         on:[DYSSettings boolForKey:DYSKeyShowFloatingBall default:NO]
                   onChange:^(BOOL on) {
            [DYSSettings setBool:on forKey:DYSKeyShowFloatingBall];
            [DYSSettingsPanel refreshFloatingBall];
        }],
    ]]];

    [self.contentStack addArrangedSubview:[self dys_sectionTitle:@"插件入口与面板设置"]];
    [self.contentStack addArrangedSubview:[self dys_groupCardWithRows:@[
        [self dys_switchRow:@"三指轻点呼出面板" subtitle:@"任意页面三指轻点屏幕快速打开控制台"
                       icon:@"hand.tap" on:[DYSSettings boolForKey:DYSKeyThreeFingerTap default:YES]
                   onChange:^(BOOL on) {
            [DYSSettings setBool:on forKey:DYSKeyThreeFingerTap];
            [DYSSettingsPanel refreshThreeFingerGesture];
        }],
        [self dys_navRow:@"切换插件界面风格" subtitle:@"当前为 5-Tab 液态玻璃控制台，支持 5 套强调色"
                    icon:@"square.grid.2x2" status:@"液态控制台" statusColor:[DYSTheme emeraldAccent]
                  action:^{ [DYSAppearance presentFrom:ws]; }],
        [self dys_navRow:@"系统诊断与 41.6 自检" subtitle:@"一键探测抖音 41.6.0 核心 Hook 命中报告"
                    icon:@"gearshape.2" status:@"自检" statusColor:nil
                  action:^{ [DYSDiagnostics presentFrom:ws]; }],
    ]]];

    [self.contentStack addArrangedSubview:[self dys_sectionTitle:@"更新、备份与关于"]];
    [self.contentStack addArrangedSubview:[self dys_groupCardWithRows:@[
        [self dys_navRow:@"版本检测与发布更新" subtitle:@"对接国内服务器 version.json，支持自动/手动检查"
                    icon:@"arrow.triangle.2.circlepath" status:[NSString stringWithFormat:@"v%@", @DYS_VERSION] statusColor:nil
                  action:^{ [DYSUpdater presentFrom:ws]; }],
        [self dys_navRow:@"备份与恢复配置" subtitle:@"导出/导入剪贴板配置口令 · 撤销上次导入"
                    icon:@"externaldrive.badge.icloud" status:@"备份" statusColor:nil
                  action:^{ [DYSConfigBackup presentFrom:ws]; }],
        [self dys_navRow:@"关于作者与口令锁" subtitle:@"作者抖音主页链接 · 重新锁定本地授权口令"
                    icon:@"person.circle" status:@"关于" statusColor:nil
                  action:^{ [DYSAbout presentFrom:ws]; }],
    ]]];
}

- (void)dys_buildSearchResults:(NSString *)q {
    __weak typeof(self) ws = self;
    NSString *low = q.lowercaseString;
    NSArray<NSDictionary *> *catalog = @[
        @{@"t": @"主页模仿与伪装模拟", @"s": @"克隆他人主页 / 自定义头像昵称粉丝获赞灯牌", @"i": @"theatermasks", @"a": ^{ [DYSProfileMimic presentEditorFrom:ws]; }},
        @{@"t": @"直播间本地礼物特效", @"s": @"虚拟余额零扣真钻 / 原生全屏特效 / 稀有礼物库", @"i": @"gift", @"a": ^{ [DYSLocalGift presentLocalGiftFrom:ws]; }},
        @{@"t": @"神豪进房与神秘人横幅", @"s": @"财富等级 Lv.1~75 / 左上角送礼与进房横幅", @"i": @"crown", @"a": ^{ [DYSLocalGift presentBannerFrom:ws]; }},
        @{@"t": @"界面净化与广告过滤", @"s": @"去广告 / 过滤直播与带货 / 全图清屏 / 隐藏加号", @"i": @"shield.lefthalf.filled", @"a": ^{ [DYSPurify presentFrom:ws]; }},
        @{@"t": @"视频播放增强与倍速", @"s": @"自动连播 / 默认倍速 / 长按倍速 / 防误触 / 进度条", @"i": @"bolt.circle", @"a": ^{ [DYSPlayback presentFrom:ws]; }},
        @{@"t": @"液态玻璃与外观定制", @"s": @"主题强调色 / 液态玻璃底栏 / 顶栏透明 / 自定义壁纸", @"i": @"paintpalette", @"a": ^{ [DYSAppearance presentFrom:ws]; }},
        @{@"t": @"私信防撤回与隐私护盾", @"s": @"消息防撤回存档 / 隐藏正在输入 / 拦截已读 / 评论存图", @"i": @"lock.shield", @"a": ^{ [DYSSocial presentFrom:ws]; }},
        @{@"t": @"配置备份与一键恢复", @"s": @"剪贴板导入导出 / 撤销导入 / 恢复默认设置", @"i": @"externaldrive", @"a": ^{ [DYSConfigBackup presentFrom:ws]; }},
        @{@"t": @"版本检测与国内服务器更新", @"s": @"配置 version.json / 自动或手动检查新版本", @"i": @"arrow.triangle.2.circlepath", @"a": ^{ [DYSUpdater presentFrom:ws]; }},
        @{@"t": @"41.6 运行时自检", @"s": @"一键探测所有核心类与方法命中情况", @"i": @"stethoscope", @"a": ^{ [DYSDiagnostics presentFrom:ws]; }},
        @{@"t": @"关于作者与口令锁", @"s": @"打开作者抖音主页 / 重新锁定本地口令", @"i": @"person.circle", @"a": ^{ [DYSAbout presentFrom:ws]; }},
    ];

    NSMutableArray<UIView *> *rows = [NSMutableArray array];
    for (NSDictionary *item in catalog) {
        NSString *hay = [[NSString stringWithFormat:@"%@ %@", item[@"t"], item[@"s"]] lowercaseString];
        if ([hay containsString:low]) {
            [rows addObject:[self dys_navRow:item[@"t"] subtitle:item[@"s"] icon:item[@"i"]
                                      status:@"进入" statusColor:[DYSTheme emeraldAccent]
                                      action:item[@"a"]]];
        }
    }
    [self.contentStack addArrangedSubview:[self dys_sectionTitle:[NSString stringWithFormat:@"搜索结果（%lu 项）", (unsigned long)rows.count]]];
    if (rows.count) {
        [self.contentStack addArrangedSubview:[self dys_groupCardWithRows:rows]];
    } else {
        UILabel *empty = [[UILabel alloc] init];
        empty.text = @"未找到匹配功能，试试搜索「主页」「礼物」「广告」「防撤回」";
        empty.font = [UIFont systemFontOfSize:13.5];
        empty.textColor = [UIColor colorWithWhite:0.55 alpha:1.0];
        empty.textAlignment = NSTextAlignmentCenter;
        empty.numberOfLines = 0;
        [self.contentStack addArrangedSubview:empty];
    }
}

@end

#pragma mark - 抖音设置页入口注入（策略 A：数据模型注入 / 策略 B：表头卡片兜底）

static id DYSGetProp(id obj, NSString *key) {
    if (!obj || !key.length) return nil;
    SEL sel = NSSelectorFromString(key);
    if (![obj respondsToSelector:sel]) return nil;
    @try { return [obj valueForKey:key]; } @catch (__unused NSException *e) { return nil; }
}

static void DYSSetProp(id obj, NSString *setter, id val) {
    if (!obj) return;
    SEL sel = NSSelectorFromString(setter);
    if (![obj respondsToSelector:sel]) return;
    @try { ((void (*)(id, SEL, id))objc_msgSend)(obj, sel, val); } @catch (__unused NSException *e) {}
}

static void DYSSetIntProp(id obj, NSString *setter, NSInteger val) {
    if (!obj) return;
    SEL sel = NSSelectorFromString(setter);
    if (![obj respondsToSelector:sel]) return;
    @try { ((void (*)(id, SEL, NSInteger))objc_msgSend)(obj, sel, val); } @catch (__unused NSException *e) {}
}

static void DYSSetBoolProp(id obj, NSString *setter, BOOL val) {
    if (!obj) return;
    SEL sel = NSSelectorFromString(setter);
    if (![obj respondsToSelector:sel]) return;
    @try { ((void (*)(id, SEL, BOOL))objc_msgSend)(obj, sel, val); } @catch (__unused NSException *e) {}
}

static NSArray *DYSItemsOfSection(id sec) {
    id arr = DYSGetProp(sec, @"itemArray");
    if ([arr isKindOfClass:[NSArray class]]) return arr;
    arr = DYSGetProp(sec, @"items");
    return [arr isKindOfClass:[NSArray class]] ? arr : nil;
}

static BOOL DYSSectionsLookLikeMainSettings(NSArray *sections) {
    if (![sections isKindOfClass:[NSArray class]] || !sections.count) return NO;
    for (id sec in sections) {
        for (id item in DYSItemsOfSection(sec)) {
            id title = DYSGetProp(item, @"title");
            if ([title isKindOfClass:[NSString class]]) {
                NSString *t = title;
                if ([t containsString:@"账号与安全"] || [t containsString:@"隐私设置"] || [t containsString:@"通用设置"]) return YES;
            }
        }
    }
    return NO;
}

static BOOL DYSSectionsAlreadyHaveEntry(NSArray *sections) {
    for (id sec in sections) {
        for (id item in DYSItemsOfSection(sec)) {
            id ident = DYSGetProp(item, @"identifier");
            if ([ident isKindOfClass:[NSString class]] && [ident isEqualToString:kDYSSettingItemID]) return YES;
        }
    }
    return NO;
}

static NSArray *DYSInjectEntryIntoSections(NSArray *orig) {
    if (!DYSSectionsLookLikeMainSettings(orig) || DYSSectionsAlreadyHaveEntry(orig)) return orig;

    Class secCls = NSClassFromString(@"AWESettingSectionModel");
    Class itemCls = NSClassFromString(@"AWESettingItemModel");
    if (!secCls && orig.count) secCls = [orig.firstObject class];
    if (!itemCls && orig.count) {
        NSArray *existing = DYSItemsOfSection(orig.firstObject);
        if (existing.count) itemCls = [existing.firstObject class];
    }
    if (!secCls || !itemCls) return orig;

    id item = [[itemCls alloc] init];
    if (!item) return orig;
    DYSSetProp(item, @"setIdentifier:", kDYSSettingItemID);
    DYSSetProp(item, @"setTitle:", @"DYStudio 助手");
    DYSSetProp(item, @"setDetail:", [NSString stringWithFormat:@"v%@ · 液态控制台", @DYS_VERSION]);
    DYSSetIntProp(item, @"setType:", 0);
    DYSSetBoolProp(item, @"setIsEnable:", YES);

    UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:18 weight:UIImageSymbolWeightMedium];
    UIImage *icon = [[UIImage systemImageNamed:@"sparkles" withConfiguration:cfg]
                     imageWithTintColor:UIColor.labelColor renderingMode:UIImageRenderingModeAlwaysOriginal];
    if (icon) DYSSetProp(item, @"setIconImage:", icon);

    void (^tap)(void) = ^{
        dispatch_async(dispatch_get_main_queue(), ^{ [DYSSettingsPanel presentFrom:nil]; });
    };
    if ([item respondsToSelector:NSSelectorFromString(@"setCellTappedBlock:")]) {
        DYSSetProp(item, @"setCellTappedBlock:", tap);
    } else if ([item respondsToSelector:NSSelectorFromString(@"setTappedBlock:")]) {
        DYSSetProp(item, @"setTappedBlock:", tap);
    }

    id section = [[secCls alloc] init];
    if (!section) return orig;
    DYSSetIntProp(section, @"setType:", 0);
    DYSSetProp(section, @"setSectionHeaderTitle:", @"");
    if ([section respondsToSelector:NSSelectorFromString(@"setItemArray:")]) {
        DYSSetProp(section, @"setItemArray:", @[item]);
    } else if ([section respondsToSelector:NSSelectorFromString(@"setItems:")]) {
        DYSSetProp(section, @"setItems:", @[item]);
    } else {
        return orig;
    }

    NSMutableArray *out = [orig mutableCopy];
    [out insertObject:section atIndex:0];
    return out;
}

static id DYSHookSectionDataArray(id self, SEL _cmd) {
    id result = gOrigSectionDataArray ? ((id (*)(id, SEL))gOrigSectionDataArray)(self, _cmd) : nil;
    return [result isKindOfClass:[NSArray class]] ? DYSInjectEntryIntoSections(result) : result;
}

static id DYSHookBaseSectionDataArray(id self, SEL _cmd) {
    id result = gOrigBaseSectionDataArray ? ((id (*)(id, SEL))gOrigBaseSectionDataArray)(self, _cmd) : nil;
    return [result isKindOfClass:[NSArray class]] ? DYSInjectEntryIntoSections(result) : result;
}

static UITableView *DYSFindTableView(UIView *view) {
    if ([view isKindOfClass:[UITableView class]]) return (UITableView *)view;
    for (UIView *sub in view.subviews) {
        UITableView *tv = DYSFindTableView(sub);
        if (tv) return tv;
    }
    return nil;
}

static BOOL DYSViewContainsText(UIView *view, NSString *needle) {
    if ([view isKindOfClass:[UILabel class]]) {
        NSString *t = ((UILabel *)view).text;
        if (t && [t containsString:needle]) return YES;
    }
    for (UIView *sub in view.subviews) {
        if (DYSViewContainsText(sub, needle)) return YES;
    }
    return NO;
}

static void DYSHookSettingsViewDidAppear(id self, SEL _cmd, BOOL animated) {
    if (gOrigSettingsVCDidAppear) ((void (*)(id, SEL, BOOL))gOrigSettingsVCDidAppear)(self, _cmd, animated);
    if (![self isKindOfClass:[UIViewController class]]) return;
    UIViewController *vc = (UIViewController *)self;
    NSString *clsName = NSStringFromClass([vc class]);
    if ([clsName hasPrefix:@"DYS"]) return;
    if (![clsName containsString:@"Setting"] && ![vc.title isEqualToString:@"设置"] && ![vc.navigationItem.title isEqualToString:@"设置"]) return;

    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (!vc.view.window) return;
        UITableView *tv = DYSFindTableView(vc.view);
        if (!tv) return;
        if (!DYSViewContainsText(tv, @"账号与安全") && !DYSViewContainsText(tv, @"隐私设置")) return;
        if (DYSViewContainsText(tv, @"DYStudio 助手")) return;
        if ([tv.tableHeaderView viewWithTag:kDYSFallbackCardTag]) return;

        CGFloat width = tv.bounds.size.width > 0 ? tv.bounds.size.width : UIScreen.mainScreen.bounds.size.width;
        UIView *wrapper = [[UIView alloc] initWithFrame:CGRectMake(0, 0, width, 68)];
        wrapper.backgroundColor = UIColor.clearColor;

        UIButton *card = [UIButton buttonWithType:UIButtonTypeCustom];
        card.tag = kDYSFallbackCardTag;
        card.frame = CGRectMake(16, 10, width - 32, 52);
        card.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        card.backgroundColor = [DYSTheme cardBg];
        card.layer.cornerRadius = 14.0;
        card.layer.borderWidth = 0.8;
        card.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.18].CGColor;
        [card addTarget:[DYSSettingsPanel class] action:@selector(dys_settingsEntryTapped:) forControlEvents:UIControlEventTouchUpInside];

        UIImageView *iv = [[UIImageView alloc] initWithFrame:CGRectMake(16, 15, 22, 22)];
        iv.image = [DYSTheme symbol:@"sparkles" tint:[DYSTheme emeraldAccent]];
        iv.contentMode = UIViewContentModeScaleAspectFit;
        iv.userInteractionEnabled = NO;
        [card addSubview:iv];

        UILabel *titleL = [[UILabel alloc] initWithFrame:CGRectMake(48, 0, 160, 52)];
        titleL.text = @"DYStudio 助手";
        titleL.font = [UIFont systemFontOfSize:15.5 weight:UIFontWeightSemibold];
        titleL.textColor = [DYSTheme primaryText];
        titleL.userInteractionEnabled = NO;
        [card addSubview:titleL];

        UILabel *detailL = [[UILabel alloc] initWithFrame:CGRectMake(width - 32 - 150, 0, 122, 52)];
        detailL.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
        detailL.text = [NSString stringWithFormat:@"v%@ · 液态控制台", @DYS_VERSION];
        detailL.font = [UIFont systemFontOfSize:12.5];
        detailL.textColor = [DYSTheme emeraldAccent];
        detailL.textAlignment = NSTextAlignmentRight;
        detailL.userInteractionEnabled = NO;
        [card addSubview:detailL];

        UILabel *arrow = [[UILabel alloc] initWithFrame:CGRectMake(width - 32 - 24, 0, 16, 52)];
        arrow.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
        arrow.text = @"›";
        arrow.font = [UIFont systemFontOfSize:20];
        arrow.textColor = [DYSTheme secondaryText];
        arrow.userInteractionEnabled = NO;
        [card addSubview:arrow];

        [wrapper addSubview:card];
        tv.tableHeaderView = wrapper;
    });
}

#pragma mark - DYSSettingsPanel（入口管理）

@implementation DYSSettingsPanel

+ (void)dys_settingsEntryTapped:(__unused id)sender {
    [self presentFrom:nil];
}

+ (void)dys_threeFingerTriggered:(UITapGestureRecognizer *)gr {
    if (gr.state == UIGestureRecognizerStateEnded) [self presentFrom:nil];
}

+ (void)presentFrom:(UIViewController *)host {
    UIViewController *target = host ?: DYSTopViewController();
    if (!target) return;
    if ([target isKindOfClass:[DYSSettingsViewController class]]) return;
    if ([target isKindOfClass:[UINavigationController class]] &&
        [((UINavigationController *)target).viewControllers.firstObject isKindOfClass:[DYSSettingsViewController class]]) return;
    [DYSAccessGate ensureUnlockedFrom:target onUnlocked:^{
        DYSSettingsViewController *vc = [[DYSSettingsViewController alloc] init];
        UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:vc];
        nav.modalPresentationStyle = UIModalPresentationPageSheet;
        [target presentViewController:nav animated:YES completion:nil];
    }];
}

+ (void)refreshThreeFingerGesture {
    UIWindow *win = DYSKeyWindow();
    if (!win) return;
    BOOL on = [DYSSettings boolForKey:DYSKeyThreeFingerTap default:YES];
    if (!on) {
        if (gThreeFingerTap.view) [gThreeFingerTap.view removeGestureRecognizer:gThreeFingerTap];
        gThreeFingerTap = nil;
        return;
    }
    if (!gThreeFingerTap) {
        gThreeFingerTap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(dys_threeFingerTriggered:)];
        gThreeFingerTap.numberOfTouchesRequired = 3;
        gThreeFingerTap.numberOfTapsRequired = 1;
        gThreeFingerTap.cancelsTouchesInView = NO;
    }
    if (gThreeFingerTap.view != win) {
        [gThreeFingerTap.view removeGestureRecognizer:gThreeFingerTap];
        [win addGestureRecognizer:gThreeFingerTap];
    }
}

+ (void)refreshFloatingBall {
    BOOL show = [DYSSettings boolForKey:DYSKeyShowFloatingBall default:NO];
    if (!show) {
        [gFloatingBall removeFromSuperview];
        gFloatingBall = nil;
        return;
    }
    UIWindow *win = DYSKeyWindow();
    if (!win) return;
    CGFloat size = 48.0;
    if (!gFloatingBall) {
        gFloatingBall = [UIButton buttonWithType:UIButtonTypeCustom];
        double savedX = [DYSSettings doubleForKey:DYSKeyBallX default:-1];
        double savedY = [DYSSettings doubleForKey:DYSKeyBallY default:-1];
        CGFloat cx = (savedX >= 0) ? (CGFloat)savedX : (win.bounds.size.width - size * 0.5 - 8);
        CGFloat cy = (savedY >= 0) ? (CGFloat)savedY : (win.bounds.size.height * 0.58);
        gFloatingBall.frame = CGRectMake(cx - size * 0.5, cy - size * 0.5, size, size);
        gFloatingBall.layer.cornerRadius = size * 0.5;
        gFloatingBall.backgroundColor = [UIColor colorWithWhite:0.12 alpha:0.86];
        gFloatingBall.layer.borderWidth = 1.0;
        gFloatingBall.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.28].CGColor;
        [gFloatingBall setTitle:@"DY" forState:UIControlStateNormal];
        [gFloatingBall setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
        gFloatingBall.titleLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightBold];
        gFloatingBall.layer.shadowColor = UIColor.blackColor.CGColor;
        gFloatingBall.layer.shadowOpacity = 0.35;
        gFloatingBall.layer.shadowRadius = 8;
        gFloatingBall.layer.shadowOffset = CGSizeMake(0, 3);
        [gFloatingBall addTarget:self action:@selector(dys_ballTapped) forControlEvents:UIControlEventTouchUpInside];
        UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(dys_ballPanned:)];
        [gFloatingBall addGestureRecognizer:pan];
    }
    if (gFloatingBall.superview != win) [win addSubview:gFloatingBall];
    [win bringSubviewToFront:gFloatingBall];
}

+ (void)dys_ballTapped {
    if (gSuppressBallTap) {
        gSuppressBallTap = NO;
        return;
    }
    [self presentFrom:nil];
}

+ (void)dys_ballPanned:(UIPanGestureRecognizer *)g {
    UIView *sv = gFloatingBall.superview;
    if (!sv) return;
    CGPoint t = [g translationInView:sv];
    gFloatingBall.center = CGPointMake(gFloatingBall.center.x + t.x, gFloatingBall.center.y + t.y);
    [g setTranslation:CGPointZero inView:sv];
    if (fabs(t.x) > 2 || fabs(t.y) > 2) gSuppressBallTap = YES;

    if (g.state == UIGestureRecognizerStateEnded) {
        CGRect b = sv.bounds;
        CGFloat half = gFloatingBall.bounds.size.width * 0.5;
        CGFloat x = (gFloatingBall.center.x < b.size.width * 0.5) ? (half + 6) : (b.size.width - half - 6);
        CGFloat y = MIN(MAX(gFloatingBall.center.y, half + 54), b.size.height - half - 54);
        [DYSSettings setDouble:x forKey:DYSKeyBallX];
        [DYSSettings setDouble:y forKey:DYSKeyBallY];
        [UIView animateWithDuration:0.2 animations:^{
            gFloatingBall.center = CGPointMake(x, y);
        }];
    }
}

+ (void)installEntry {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        SEL sel = NSSelectorFromString(@"sectionDataArray");
        BOOL hookedPrimary = NO;
        for (NSString *clsName in @[@"AWESettingsViewModel", @"AWESettingViewModel", @"AWESettingsTableViewModel"]) {
            Class cls = NSClassFromString(clsName);
            if (cls && DYSSwizzle(cls, sel, (IMP)DYSHookSectionDataArray, &gOrigSectionDataArray)) {
                hookedPrimary = YES;
                break;
            }
        }
        if (!hookedPrimary) {
            DYSSwizzle(NSClassFromString(@"AWESettingBaseViewModel"), sel,
                       (IMP)DYSHookBaseSectionDataArray, &gOrigBaseSectionDataArray);
        }
        DYSSwizzle([UIViewController class], @selector(viewDidAppear:),
                   (IMP)DYSHookSettingsViewDidAppear, &gOrigSettingsVCDidAppear);

        dispatch_async(dispatch_get_main_queue(), ^{
            [self refreshThreeFingerGesture];
            [self refreshFloatingBall];
        });
        [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationDidBecomeActiveNotification
                                                          object:nil
                                                           queue:[NSOperationQueue mainQueue]
                                                      usingBlock:^(__unused NSNotification *n) {
            [self refreshThreeFingerGesture];
            [self refreshFloatingBall];
        }];
    });
}

@end

__attribute__((constructor))
static void DYSRegisterSettingsUI(void) {
    [DYSModuleRegistry registerModule:@"SettingsUI" stage:0 installer:^{
        [DYSSettingsPanel installEntry];
    }];
}
