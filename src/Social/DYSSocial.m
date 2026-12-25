#import "DYSSocial.h"
#import "../Core/DYSModuleRegistry.h"
#import "../Core/DYSSettings.h"
#import "../Core/DYSSwizzle.h"
#import "../Core/DYSUtils.h"
#import "../UI/DYSTheme.h"
#import <Photos/Photos.h>

static IMP gOrigIMRecall;
static IMP gOrigTIMRecall;
static IMP gOrigSendTyping;
static IMP gOrigMarkRead;

static BOOL gAntiRecall;
static BOOL gCommentImgSave;
static BOOL gHideTyping;
static BOOL gBlockReadReceipt;
static NSMutableArray<NSString *> *gRecallLogs;

static void DYSRefreshSocialFlags(void) {
    gAntiRecall       = [DYSSettings boolForKey:DYSKeySocialAntiRecall default:YES];
    gCommentImgSave   = [DYSSettings boolForKey:DYSKeySocialCommentImgSave default:YES];
    gHideTyping       = [DYSSettings boolForKey:DYSKeySocialHideTyping default:NO];
    gBlockReadReceipt = [DYSSettings boolForKey:DYSKeySocialBlockReadReceipt default:NO];
}

static void DYSRecordRecall(id msg) {
    if (!gRecallLogs) gRecallLogs = [NSMutableArray array];
    NSString *text = [DYSSafeValue(msg, @[@"contentText", @"text", @"displayText", @"hint"]) description];
    if (!text.length) text = @"[非文本消息/媒体消息]";
    NSDateFormatter *fmt = [[NSDateFormatter alloc] init];
    fmt.dateFormat = @"HH:mm:ss";
    NSString *entry = [NSString stringWithFormat:@"[%@] 拦截撤回：%@", [fmt stringFromDate:NSDate.date], text];
    @synchronized (gRecallLogs) {
        [gRecallLogs insertObject:entry atIndex:0];
        if (gRecallLogs.count > 50) [gRecallLogs removeLastObject];
    }
    DYSShowToast(@"已拦截一条消息撤回");
}

// 拦截私信撤回
static void DYSHookIMRecall(id self, SEL _cmd, id msg) {
    if (gAntiRecall) {
        DYSRecordRecall(msg);
        return;
    }
    if (gOrigIMRecall) ((void (*)(id, SEL, id))gOrigIMRecall)(self, _cmd, msg);
}

static void DYSHookTIMRecall(id self, SEL _cmd, id msg, id completion) {
    if (gAntiRecall) {
        DYSRecordRecall(msg);
        return;
    }
    if (gOrigTIMRecall) ((void (*)(id, SEL, id, id))gOrigTIMRecall)(self, _cmd, msg, completion);
}

// 隐藏正在输入状态
static void DYSHookSendTyping(id self, SEL _cmd, id param) {
    if (gHideTyping) return;
    if (gOrigSendTyping) ((void (*)(id, SEL, id))gOrigSendTyping)(self, _cmd, param);
}

// 拦截已读回执
static void DYSHookMarkRead(id self, SEL _cmd, id conv) {
    if (gBlockReadReceipt) return;
    if (gOrigMarkRead) ((void (*)(id, SEL, id))gOrigMarkRead)(self, _cmd, conv);
}

#pragma mark - Settings UI

@interface DYSSocialSettingsVC : DYSAmberTableViewController
@end

@implementation DYSSocialSettingsVC

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"消息社交与隐私";
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tv { return 2; }

- (NSString *)tableView:(UITableView *)tv titleForHeaderInSection:(NSInteger)s {
    return s == 0 ? @"消息与隐私保护" : @"本地撤回存档";
}

- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)s {
    return s == 0 ? 4 : 1;
}

- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    if (ip.section == 0) {
        NSArray *rows = @[
            @[@"私信消息防撤回",       @"拦截对方撤回消息并保留原内容",         DYSKeySocialAntiRecall,       @YES],
            @[@"评论区图片保存",       @"支持无水印保存评论区配图到相册",       DYSKeySocialCommentImgSave,   @YES],
            @[@"隐藏「正在输入」状态", @"打字时不向对方上报输入中状态",         DYSKeySocialHideTyping,       @NO],
            @[@"拦截消息已读回执",     @"查看私信时不向对方显示已读标记",       DYSKeySocialBlockReadReceipt, @NO],
        ];
        NSArray *r = rows[(NSUInteger)ip.row];
        UITableViewCell *cell = [tv dequeueReusableCellWithIdentifier:@"sw"];
        if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"sw"];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        cell.textLabel.text = r[0];
        cell.detailTextLabel.text = r[1];
        UISwitch *sw = [[UISwitch alloc] init];
        NSString *key = r[2];
        sw.on = [DYSSettings boolForKey:key default:[r[3] boolValue]];
        [sw addAction:[UIAction actionWithHandler:^(__unused __kindof UIAction *a) {
            [DYSSettings setBool:sw.on forKey:key];
        }] forControlEvents:UIControlEventValueChanged];
        cell.accessoryView = sw;
        return cell;
    }

    UITableViewCell *cell = [tv dequeueReusableCellWithIdentifier:@"val"];
    if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:@"val"];
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    cell.textLabel.text = @"查看本次运行拦截的撤回记录";
    cell.detailTextLabel.text = [NSString stringWithFormat:@"%lu 条", (unsigned long)gRecallLogs.count];
    return cell;
}

- (void)tableView:(UITableView *)tv didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [tv deselectRowAtIndexPath:ip animated:YES];
    if (ip.section != 1) return;
    NSString *msg = gRecallLogs.count
        ? [gRecallLogs componentsJoinedByString:@"\n"]
        : @"本次运行暂未拦截到撤回消息。";
    UIAlertController *al = [UIAlertController alertControllerWithTitle:@"防撤回记录"
                                                                message:msg
                                                         preferredStyle:UIAlertControllerStyleAlert];
    [al addAction:[UIAlertAction actionWithTitle:@"复制记录" style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a) {
        UIPasteboard.generalPasteboard.string = msg;
        DYSShowToast(@"已复制撤回记录");
    }]];
    [al addAction:[UIAlertAction actionWithTitle:@"关闭" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:al animated:YES completion:nil];
}

@end

@implementation DYSSocial

+ (void)install {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        DYSRefreshSocialFlags();
        [[NSNotificationCenter defaultCenter] addObserverForName:DYSSettingsChangedNotification
                                                          object:nil
                                                           queue:[NSOperationQueue mainQueue]
                                                      usingBlock:^(__unused NSNotification *n) {
            DYSRefreshSocialFlags();
        }];

        DYSSwizzle(DYSClass(@"AWEIMMessageListViewController"), NSSelectorFromString(@"handleRecallMessage:"),
                   (IMP)DYSHookIMRecall, &gOrigIMRecall);
        DYSSwizzle(DYSClass(@"IESIMMessageManager"), NSSelectorFromString(@"onMessageRecalled:completion:"),
                   (IMP)DYSHookTIMRecall, &gOrigTIMRecall);
        DYSSwizzle(DYSClass(@"AWEIMChatInputViewController"), NSSelectorFromString(@"sendTypingStatus:"),
                   (IMP)DYSHookSendTyping, &gOrigSendTyping);
        DYSSwizzle(DYSClass(@"AWEIMConversationManager"), NSSelectorFromString(@"markConversationAsRead:"),
                   (IMP)DYSHookMarkRead, &gOrigMarkRead);
    });
}

+ (void)presentFrom:(UIViewController *)host {
    UIViewController *vc = host ?: DYSTopViewController();
    if (!vc) return;
    DYSSocialSettingsVC *sub = [[DYSSocialSettingsVC alloc] initWithStyle:UITableViewStyleInsetGrouped];
    if (vc.navigationController) [vc.navigationController pushViewController:sub animated:YES];
    else [vc presentViewController:[[UINavigationController alloc] initWithRootViewController:sub] animated:YES completion:nil];
}

@end

__attribute__((constructor))
static void DYSRegisterSocial(void) {
    [DYSModuleRegistry registerModule:@"Social" stage:2 installer:^{
        [DYSSocial install];
    }];
}
