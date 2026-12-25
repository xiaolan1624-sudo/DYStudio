#import "DYSLogger.h"
#import "DYSDiagnostics.h"
#import "DYSUtils.h"
#import "../UI/DYSTheme.h"

static NSMutableArray<NSString *> *gDYSLogLines;
static NSMutableDictionary<NSString *, NSString *> *gDYSHookRecords; // "Class::sel" -> status
static dispatch_queue_t gDYSLogQueue;
static NSDateFormatter *gDYSLogTimeFmt;
static const NSUInteger kDYSMaxMemoryLogs = 400;
static const unsigned long long kDYSMaxLogFileBytes = 512 * 1024; // 512 KB 上限

static void DYSEnsureLogInit(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        gDYSLogLines = [NSMutableArray array];
        gDYSHookRecords = [NSMutableDictionary dictionary];
        gDYSLogQueue = dispatch_queue_create("com.local.dystudio.logger", DISPATCH_QUEUE_SERIAL);
        gDYSLogTimeFmt = [[NSDateFormatter alloc] init];
        gDYSLogTimeFmt.dateFormat = @"HH:mm:ss.SSS";

        // 启动时写入分隔头，方便定位崩溃前的最后一条记录
        dispatch_async(gDYSLogQueue, ^{
            NSString *path = [DYSLogger logFilePath];
            NSFileManager *fm = NSFileManager.defaultManager;
            NSDictionary *attr = [fm attributesOfItemAtPath:path error:nil];
            if ([attr fileSize] > kDYSMaxLogFileBytes) {
                // 超过 512KB 自动截断保留后半段
                NSData *old = [NSData dataWithContentsOfFile:path];
                if (old.length > kDYSMaxLogFileBytes / 2) {
                    NSData *tail = [old subdataWithRange:NSMakeRange(old.length - kDYSMaxLogFileBytes / 2, kDYSMaxLogFileBytes / 2)];
                    [tail writeToFile:path atomically:YES];
                }
            }
            NSBundle *main = NSBundle.mainBundle;
            NSString *ver = main.infoDictionary[@"CFBundleShortVersionString"] ?: @"?";
            NSString *build = main.infoDictionary[@"CFBundleVersion"] ?: @"?";
            NSString *header = [NSString stringWithFormat:@"\n===== DYStudio 启动 (%@ / %@) %@ =====\n",
                                ver, build, [NSDate date]];
            NSFileHandle *fh = [NSFileHandle fileHandleForWritingAtPath:path];
            if (!fh) {
                [header writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:nil];
            } else {
                [fh seekToEndOfFile];
                [fh writeData:[header dataUsingEncoding:NSUTF8StringEncoding]];
                [fh closeFile];
            }
        });
    });
}

@interface DYSLogViewerVC : DYSAmberTableViewController
@property (nonatomic, strong) NSArray<NSString *> *hookMisses;
@property (nonatomic, strong) NSArray<NSString *> *recentLines;
@property (nonatomic, assign) NSInteger okCount;
@property (nonatomic, assign) NSInteger missClassCount;
@property (nonatomic, assign) NSInteger missSelCount;
@end

@implementation DYSLogViewerVC

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"真机日志与 41.6 诊断";
    if (self.navigationController.viewControllers.firstObject == self) {
        self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc]
            initWithTitle:@"关闭" style:UIBarButtonItemStylePlain target:self action:@selector(dys_close)];
    }
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc]
        initWithTitle:@"复制报告" style:UIBarButtonItemStyleDone target:self action:@selector(dys_copyAll)];
    [self dys_refreshData];
}

- (void)dys_close { [self dismissViewControllerAnimated:YES completion:nil]; }

- (void)dys_refreshData {
    DYSEnsureLogInit();
    __block NSArray<NSString *> *lines = nil;
    __block NSDictionary<NSString *, NSString *> *hooks = nil;
    dispatch_sync(gDYSLogQueue, ^{
        lines = [gDYSLogLines copy];
        hooks = [gDYSHookRecords copy];
    });

    NSInteger ok = 0, mc = 0, ms = 0;
    NSMutableArray<NSString *> *misses = [NSMutableArray array];
    for (NSString *k in [hooks.allKeys sortedArrayUsingSelector:@selector(compare:)]) {
        NSString *st = hooks[k];
        if ([st isEqualToString:@"OK"]) {
            ok++;
        } else if ([st isEqualToString:@"MISS_CLASS"]) {
            mc++;
            [misses addObject:[NSString stringWithFormat:@"✗ 缺类: %@", k]];
        } else {
            ms++;
            [misses addObject:[NSString stringWithFormat:@"△ 缺方法: %@", k]];
        }
    }
    self.okCount = ok;
    self.missClassCount = mc;
    self.missSelCount = ms;
    self.hookMisses = misses;
    self.recentLines = [[lines reverseObjectEnumerator] allObjects];
    [self.tableView reloadData];
}

- (void)dys_copyAll {
    NSString *bundle = [DYSLogger buildFullDiagnosticBundle];
    UIPasteboard.generalPasteboard.string = bundle;
    DYSShowToast(@"已复制完整真机排错日志，直接粘贴发给我即可");
}

- (void)dys_shareLogFile {
    NSString *path = [DYSLogger logFilePath];
    NSURL *url = [NSURL fileURLWithPath:path];
    if (![[NSFileManager defaultManager] fileExistsAtPath:path]) {
        DYSShowToast(@"暂无日志文件");
        return;
    }
    UIActivityViewController *avc = [[UIActivityViewController alloc] initWithActivityItems:@[url] applicationActivities:nil];
    avc.popoverPresentationController.sourceView = self.view;
    [self presentViewController:avc animated:YES completion:nil];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tv { return 4; }

- (NSString *)tableView:(UITableView *)tv titleForHeaderInSection:(NSInteger)s {
    switch (s) {
        case 0: return @"快捷操作（真机测试完直接复制或导出）";
        case 1: return @"Hook 实时命中统计";
        case 2: return [NSString stringWithFormat:@"未命中 Hook 列表（%lu 项）", (unsigned long)self.hookMisses.count];
        default: return [NSString stringWithFormat:@"实时运行日志（最新在前，共 %lu 条）", (unsigned long)self.recentLines.count];
    }
}

- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)s {
    if (s == 0) return 4;
    if (s == 1) return 3;
    if (s == 2) return MAX(1, (NSInteger)self.hookMisses.count);
    return MAX(1, MIN(80, (NSInteger)self.recentLines.count));
}

- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    if (ip.section == 0) {
        UITableViewCell *cell = [tv dequeueReusableCellWithIdentifier:@"act"];
        if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"act"];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        cell.textLabel.textColor = [DYSTheme primaryText];
        if (ip.row == 0) {
            cell.textLabel.text = @"一键复制完整排错报告（推荐）";
            cell.detailTextLabel.text = @"包含 41.6 版本、类名探测、未命中 Hook 与最近 120 条日志";
            cell.textLabel.textColor = [DYSTheme emeraldAccent];
        } else if (ip.row == 1) {
            cell.textLabel.text = @"导出 .log 日志文件（分享 / 隔空投送）";
            cell.detailTextLabel.text = @"保存含历史启动记录的完整磁盘日志";
        } else if (ip.row == 2) {
            cell.textLabel.text = @"查看 41.6 核心类探测快照";
            cell.detailTextLabel.text = @"对比 22 个关键类与 Selector 存在状态";
        } else {
            cell.textLabel.text = @"清空日志缓存";
            cell.detailTextLabel.text = @"清除内存和沙盒中的旧日志";
            cell.textLabel.textColor = [DYSTheme coralDanger];
            cell.accessoryType = UITableViewCellAccessoryNone;
        }
        return cell;
    }

    if (ip.section == 1) {
        UITableViewCell *cell = [tv dequeueReusableCellWithIdentifier:@"stat"];
        if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:@"stat"];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        if (ip.row == 0) {
            cell.textLabel.text = @"✓ 成功挂载的 Hook";
            cell.detailTextLabel.text = [NSString stringWithFormat:@"%ld 项", (long)self.okCount];
            cell.detailTextLabel.textColor = [DYSTheme emeraldAccent];
        } else if (ip.row == 1) {
            cell.textLabel.text = @"✗ 未找到类名（版本改名）";
            cell.detailTextLabel.text = [NSString stringWithFormat:@"%ld 项", (long)self.missClassCount];
            cell.detailTextLabel.textColor = self.missClassCount > 0 ? [DYSTheme coralDanger] : [DYSTheme secondaryText];
        } else {
            cell.textLabel.text = @"△ 类在但方法名变更";
            cell.detailTextLabel.text = [NSString stringWithFormat:@"%ld 项", (long)self.missSelCount];
            cell.detailTextLabel.textColor = self.missSelCount > 0 ? [DYSTheme amberLightText] : [DYSTheme secondaryText];
        }
        return cell;
    }

    UITableViewCell *cell = [tv dequeueReusableCellWithIdentifier:@"log"];
    if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"log"];
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    cell.textLabel.numberOfLines = 0;
    cell.textLabel.font = [UIFont monospacedSystemFontOfSize:11.5 weight:UIFontWeightRegular];
    if (ip.section == 2) {
        if (!self.hookMisses.count) {
            cell.textLabel.text = @"全部已尝试 Hook 均 100% 命中！";
            cell.textLabel.textColor = [DYSTheme emeraldAccent];
        } else {
            cell.textLabel.text = self.hookMisses[(NSUInteger)ip.row];
            cell.textLabel.textColor = [DYSTheme amberLightText];
        }
    } else {
        if (!self.recentLines.count) {
            cell.textLabel.text = @"暂无运行日志";
            cell.textLabel.textColor = [DYSTheme secondaryText];
        } else {
            cell.textLabel.text = self.recentLines[(NSUInteger)ip.row];
            cell.textLabel.textColor = [DYSTheme primaryText];
        }
    }
    return cell;
}

- (void)tableView:(UITableView *)tv didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [tv deselectRowAtIndexPath:ip animated:YES];
    if (ip.section != 0) return;
    if (ip.row == 0) {
        [self dys_copyAll];
    } else if (ip.row == 1) {
        [self dys_shareLogFile];
    } else if (ip.row == 2) {
        [DYSDiagnostics presentFrom:self];
    } else {
        [DYSLogger clearLogs];
        [self dys_refreshData];
        DYSShowToast(@"已清空日志");
    }
}

@end

@implementation DYSLogger

+ (NSString *)logFilePath {
    return [DYSStorageDirectory() stringByAppendingPathComponent:@"dystudio_debug.log"];
}

+ (void)log:(NSString *)tag format:(NSString *)fmt, ... {
    if (!fmt.length) return;
    DYSEnsureLogInit();
    va_list args;
    va_start(args, fmt);
    NSString *body = [[NSString alloc] initWithFormat:fmt arguments:args];
    va_end(args);

    dispatch_async(gDYSLogQueue, ^{
        NSString *ts = [gDYSLogTimeFmt stringFromDate:NSDate.date];
        NSString *line = [NSString stringWithFormat:@"[%@] [%@] %@", ts, tag ?: @"CORE", body];
        [gDYSLogLines addObject:line];
        if (gDYSLogLines.count > kDYSMaxMemoryLogs) {
            [gDYSLogLines removeObjectsInRange:NSMakeRange(0, gDYSLogLines.count - kDYSMaxMemoryLogs)];
        }
        NSLog(@"[DYStudio] %@", line);

        NSString *path = [self logFilePath];
        NSString *diskLine = [line stringByAppendingString:@"\n"];
        NSFileHandle *fh = [NSFileHandle fileHandleForWritingAtPath:path];
        if (!fh) {
            [diskLine writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:nil];
        } else {
            [fh seekToEndOfFile];
            [fh writeData:[diskLine dataUsingEncoding:NSUTF8StringEncoding]];
            [fh closeFile];
        }
    });
}

+ (void)recordHookClass:(NSString *)clsName selector:(NSString *)selName status:(NSString *)status {
    DYSEnsureLogInit();
    NSString *key = [NSString stringWithFormat:@"%@::%@", clsName ?: @"(nil)", selName ?: @"(nil)"];
    NSString *st = status ?: @"UNKNOWN";
    dispatch_async(gDYSLogQueue, ^{
        gDYSHookRecords[key] = st;
    });
    if (![st isEqualToString:@"OK"]) {
        [self log:@"HOOK" format:@"%@ -> %@", st, key];
    } else {
        [self log:@"HOOK" format:@"OK -> %@", key];
    }
}

+ (NSString *)buildFullDiagnosticBundle {
    DYSEnsureLogInit();
    __block NSArray<NSString *> *lines = nil;
    __block NSDictionary<NSString *, NSString *> *hooks = nil;
    dispatch_sync(gDYSLogQueue, ^{
        lines = [gDYSLogLines copy];
        hooks = [gDYSHookRecords copy];
    });

    UIDevice *dev = UIDevice.currentDevice;
    NSMutableString *out = [NSMutableString stringWithFormat:
        @"================ DYStudio 真机排错包 ================\n"
        @"设备：%@ · %@ %@\n\n%@\n",
        dev.model ?: @"iPhone", dev.systemName ?: @"iOS", dev.systemVersion ?: @"",
        [DYSDiagnostics buildReport]];

    [out appendString:@"\n--- 实际执行过的 Swizzle Hook 汇总 ---\n"];
    NSInteger ok = 0, fail = 0;
    for (NSString *k in [hooks.allKeys sortedArrayUsingSelector:@selector(compare:)]) {
        NSString *st = hooks[k];
        if ([st isEqualToString:@"OK"]) {
            ok++;
        } else {
            fail++;
            [out appendFormat:@"  [%@] %@\n", st, k];
        }
    }
    [out appendFormat:@"实际 Swizzle 统计：成功 %ld / 失败 %ld\n", (long)ok, (long)fail];

    [out appendString:@"\n--- 最近运行时间线（最多 120 条） ---\n"];
    NSUInteger start = (lines.count > 120) ? (lines.count - 120) : 0;
    for (NSUInteger i = start; i < lines.count; i++) {
        [out appendFormat:@"%@\n", lines[i]];
    }
    [out appendString:@"===================================================\n"];
    return out;
}

+ (void)clearLogs {
    DYSEnsureLogInit();
    dispatch_async(gDYSLogQueue, ^{
        [gDYSLogLines removeAllObjects];
        [[NSFileManager defaultManager] removeItemAtPath:[self logFilePath] error:nil];
    });
}

+ (void)presentViewerFrom:(UIViewController *)host {
    UIViewController *vc = host ?: DYSTopViewController();
    if (!vc) return;
    DYSLogViewerVC *viewer = [[DYSLogViewerVC alloc] initWithStyle:UITableViewStyleInsetGrouped];
    if (vc.navigationController) {
        [vc.navigationController pushViewController:viewer animated:YES];
    } else {
        UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:viewer];
        nav.modalPresentationStyle = UIModalPresentationPageSheet;
        [vc presentViewController:nav animated:YES completion:nil];
    }
}

@end
