#import "DYSProfileMimicEditorVC.h"
#import "DYSProfileMimic.h"
#import "../Core/DYSSettings.h"
#import "../Core/DYSUtils.h"
#import "../UI/DYSTheme.h"

@interface DYSProfileMimicEditorVC () <UIImagePickerControllerDelegate, UINavigationControllerDelegate>
@property (nonatomic, strong) NSMutableDictionary *draft;
@end

@implementation DYSProfileMimicEditorVC

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"主页模仿";
    self.draft = [DYSProfileMimic currentMimicData];

    if (self.navigationController.viewControllers.firstObject == self) {
        self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc]
            initWithTitle:@"关闭" style:UIBarButtonItemStylePlain target:self action:@selector(dys_close)];
    }
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc]
        initWithTitle:@"应用" style:UIBarButtonItemStyleDone target:self action:@selector(dys_apply)];
}

- (void)dys_close {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)dys_apply {
    [DYSProfileMimic saveMimicData:self.draft];
    [DYSSettings setBool:YES forKey:DYSKeyProfileMimicEnabled];
    DYSShowToast(@"主页模仿已更新，切回「我」主页刷新即可查看");
    [self.tableView reloadData];
}

- (NSArray<NSDictionary *> *)fieldDefinitions {
    return @[
        @{@"key": @"nickname",       @"title": @"昵称",     @"placeholder": @"留空则保留原昵称", @"num": @NO},
        @{@"key": @"uniqueId",       @"title": @"抖音号",   @"placeholder": @"例如：dystudio888",  @"num": @NO},
        @{@"key": @"signature",      @"title": @"个人简介", @"placeholder": @"自定义个性签名",   @"num": @NO},
        @{@"key": @"ipLocation",     @"title": @"IP 属地",  @"placeholder": @"例如：IP属地：上海", @"num": @NO},
        @{@"key": @"totalFavorited", @"title": @"获赞数",   @"placeholder": @"纯数字，如 8888888", @"num": @YES},
        @{@"key": @"followingCount", @"title": @"关注数",   @"placeholder": @"纯数字，如 128",     @"num": @YES},
        @{@"key": @"followerCount",  @"title": @"粉丝数",   @"placeholder": @"纯数字，如 1250000", @"num": @YES},
        @{@"key": @"awemeCount",     @"title": @"作品数",   @"placeholder": @"纯数字，如 66",      @"num": @YES},
        @{@"key": @"customVerify",   @"title": @"认证文案", @"placeholder": @"例如：优质生活创作者", @"num": @NO},
    ];
}

#pragma mark - TableView DataSource

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 6;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    switch (section) {
        case 0: return @"总控与入口";
        case 1: return @"头像设置";
        case 2: return @"自定义资料（留空保留原值）";
        case 3: return @"认证徽章";
        case 4: return @"粉丝团灯牌";
        case 5: return @"快捷模板与恢复";
        default: return nil;
    }
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    if (section == 0) {
        return @"开启后仅修改本机「我」主页的展示层，绝不影响真实账号数据与正常互动。浏览他人主页时可点右上角「模仿主页」一键克隆。";
    }
    return nil;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    switch (section) {
        case 0: return 3;
        case 1: return 2;
        case 2: return (NSInteger)self.fieldDefinitions.count;
        case 3: return 1;
        case 4: return 2;
        case 5: return 3;
        default: return 0;
    }
}

- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    if (ip.section == 0) {
        UITableViewCell *cell = [tv dequeueReusableCellWithIdentifier:@"sw"];
        if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"sw"];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        UISwitch *sw = [[UISwitch alloc] init];
        if (ip.row == 0) {
            cell.textLabel.text = @"启用主页模仿";
            cell.detailTextLabel.text = @"关闭后立即还原为真实主页";
            sw.on = [DYSSettings boolForKey:DYSKeyProfileMimicEnabled default:NO];
            [sw addAction:[UIAction actionWithHandler:^(__unused __kindof UIAction *a) {
                [DYSSettings setBool:sw.on forKey:DYSKeyProfileMimicEnabled];
            }] forControlEvents:UIControlEventValueChanged];
        } else if (ip.row == 1) {
            cell.textLabel.text = @"他人主页显示「模仿主页」按钮";
            cell.detailTextLabel.text = @"浏览他人主页时右上角出现一键克隆入口";
            sw.on = [DYSSettings boolForKey:DYSKeyProfileMimicShowClone default:YES];
            [sw addAction:[UIAction actionWithHandler:^(__unused __kindof UIAction *a) {
                [DYSSettings setBool:sw.on forKey:DYSKeyProfileMimicShowClone];
            }] forControlEvents:UIControlEventValueChanged];
        } else {
            cell.textLabel.text = @"「我」主页下拉刷新自动恢复";
            cell.detailTextLabel.text = @"大力下拉刷新时自动关闭模仿";
            sw.on = [DYSSettings boolForKey:DYSKeyProfileMimicPullReset default:YES];
            [sw addAction:[UIAction actionWithHandler:^(__unused __kindof UIAction *a) {
                [DYSSettings setBool:sw.on forKey:DYSKeyProfileMimicPullReset];
            }] forControlEvents:UIControlEventValueChanged];
        }
        cell.accessoryView = sw;
        return cell;
    }

    UITableViewCell *cell = [tv dequeueReusableCellWithIdentifier:@"val"];
    if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:@"val"];
    cell.accessoryView = nil;
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    cell.textLabel.textColor = [DYSTheme primaryText];
    cell.detailTextLabel.textColor = [DYSTheme secondaryText];

    if (ip.section == 1) {
        if (ip.row == 0) {
            UIImage *localImg = [DYSProfileMimic loadCustomAvatarImage];
            NSString *remote = self.draft[@"avatarURL"];
            cell.textLabel.text = @"选择自定义头像（相册）";
            cell.detailTextLabel.text = localImg ? @"已选本地图片" : (remote.length ? @"已克隆远程头像" : @"未设置");
        } else {
            cell.textLabel.text = @"清除自定义头像";
            cell.detailTextLabel.text = @"";
            cell.accessoryType = UITableViewCellAccessoryNone;
            cell.textLabel.textColor = [DYSTheme coralDanger];
        }
        return cell;
    }

    if (ip.section == 2) {
        NSDictionary *def = self.fieldDefinitions[(NSUInteger)ip.row];
        NSString *val = [self.draft[def[@"key"]] description] ?: @"";
        cell.textLabel.text = def[@"title"];
        if ([def[@"num"] boolValue] && val.length) {
            cell.detailTextLabel.text = [NSString stringWithFormat:@"%@ (%@)", DYSFormatCount(val.longLongValue), val];
        } else {
            cell.detailTextLabel.text = val.length ? val : @"默认";
        }
        return cell;
    }

    if (ip.section == 3) {
        NSInteger vt = [self.draft[@"verificationType"] integerValue];
        cell.textLabel.text = @"认证图标类型";
        cell.detailTextLabel.text = (vt == 1) ? @"个人黄 V" : (vt == 2 ? @"企业蓝 V" : @"无认证");
        return cell;
    }

    if (ip.section == 4) {
        if (ip.row == 0) {
            NSString *name = [self.draft[@"fansClubName"] description];
            cell.textLabel.text = @"粉丝团灯牌名称";
            cell.detailTextLabel.text = name.length ? name : @"默认";
        } else {
            NSInteger lv = [self.draft[@"fansClubLevel"] integerValue];
            cell.textLabel.text = @"粉丝团等级（1~20 级）";
            cell.detailTextLabel.text = lv > 0 ? [NSString stringWithFormat:@"Lv.%ld", (long)lv] : @"默认";
        }
        return cell;
    }

    if (ip.row == 0) {
        cell.textLabel.text = @"套用模板：百万粉丝创作者";
        cell.detailTextLabel.text = @"";
    } else if (ip.row == 1) {
        cell.textLabel.text = @"套用模板：千万粉丝顶流";
        cell.detailTextLabel.text = @"";
    } else {
        cell.textLabel.text = @"清空所有模仿数据并恢复默认";
        cell.detailTextLabel.text = @"";
        cell.textLabel.textColor = [DYSTheme coralDanger];
        cell.accessoryType = UITableViewCellAccessoryNone;
    }
    return cell;
}

#pragma mark - TableView Delegate

- (void)tableView:(UITableView *)tv didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [tv deselectRowAtIndexPath:ip animated:YES];

    if (ip.section == 1) {
        if (ip.row == 0) {
            UIImagePickerController *picker = [[UIImagePickerController alloc] init];
            picker.sourceType = UIImagePickerControllerSourceTypePhotoLibrary;
            picker.allowsEditing = YES;
            picker.delegate = self;
            [self presentViewController:picker animated:YES completion:nil];
        } else {
            [DYSProfileMimic clearCustomAvatarImage];
            [self.draft removeObjectForKey:@"avatarURL"];
            [DYSProfileMimic saveMimicData:self.draft];
            DYSShowToast(@"已清除自定义头像");
            [tv reloadData];
        }
        return;
    }

    if (ip.section == 2) {
        NSDictionary *def = self.fieldDefinitions[(NSUInteger)ip.row];
        NSString *key = def[@"key"];
        BOOL isNum = [def[@"num"] boolValue];
        UIAlertController *al = [UIAlertController alertControllerWithTitle:def[@"title"]
                                                                    message:def[@"placeholder"]
                                                             preferredStyle:UIAlertControllerStyleAlert];
        [al addTextFieldWithConfigurationHandler:^(UITextField *tf) {
            tf.text = [self.draft[key] description] ?: @"";
            tf.placeholder = def[@"placeholder"];
            tf.keyboardType = isNum ? UIKeyboardTypeNumberPad : UIKeyboardTypeDefault;
            tf.clearButtonMode = UITextFieldViewModeWhileEditing;
        }];
        [al addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
        [al addAction:[UIAlertAction actionWithTitle:@"保存" style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a) {
            NSString *val = [al.textFields.firstObject.text stringByTrimmingCharactersInSet:
                             [NSCharacterSet whitespaceAndNewlineCharacterSet]] ?: @"";
            if (val.length) self.draft[key] = val;
            else [self.draft removeObjectForKey:key];
            [DYSProfileMimic saveMimicData:self.draft];
            [tv reloadData];
        }]];
        [self presentViewController:al animated:YES completion:nil];
        return;
    }

    if (ip.section == 3) {
        UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"选择认证徽章"
                                                                       message:nil
                                                                preferredStyle:UIAlertControllerStyleActionSheet];
        NSArray *opts = @[@[@"无认证", @0], @[@"个人黄 V 认证", @1], @[@"企业蓝 V 认证", @2]];
        for (NSArray *o in opts) {
            [sheet addAction:[UIAlertAction actionWithTitle:o[0] style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a) {
                self.draft[@"verificationType"] = o[1];
                [DYSProfileMimic saveMimicData:self.draft];
                [tv reloadData];
            }]];
        }
        [sheet addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
        sheet.popoverPresentationController.sourceView = self.view;
        [self presentViewController:sheet animated:YES completion:nil];
        return;
    }

    if (ip.section == 4) {
        if (ip.row == 0) {
            UIAlertController *al = [UIAlertController alertControllerWithTitle:@"粉丝团灯牌名称"
                                                                        message:@"例如：虎家军（留空恢复默认）"
                                                                 preferredStyle:UIAlertControllerStyleAlert];
            [al addTextFieldWithConfigurationHandler:^(UITextField *tf) {
                tf.text = [self.draft[@"fansClubName"] description] ?: @"";
                tf.placeholder = @"灯牌名称";
                tf.clearButtonMode = UITextFieldViewModeWhileEditing;
            }];
            [al addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
            [al addAction:[UIAlertAction actionWithTitle:@"保存" style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a) {
                NSString *val = [al.textFields.firstObject.text stringByTrimmingCharactersInSet:
                                 [NSCharacterSet whitespaceAndNewlineCharacterSet]] ?: @"";
                if (val.length > 8) val = [val substringToIndex:8];
                if (val.length) self.draft[@"fansClubName"] = val;
                else [self.draft removeObjectForKey:@"fansClubName"];
                [DYSProfileMimic saveMimicData:self.draft];
                [tv reloadData];
            }]];
            [self presentViewController:al animated:YES completion:nil];
        } else {
            UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"选择粉丝团等级"
                                                                           message:nil
                                                                    preferredStyle:UIAlertControllerStyleActionSheet];
            for (NSInteger lv = 1; lv <= 20; lv += 1) {
                [sheet addAction:[UIAlertAction actionWithTitle:[NSString stringWithFormat:@"Lv.%ld", (long)lv]
                                                          style:UIAlertActionStyleDefault
                                                        handler:^(__unused UIAlertAction *a) {
                    self.draft[@"fansClubLevel"] = @(lv);
                    [DYSProfileMimic saveMimicData:self.draft];
                    [tv reloadData];
                }]];
            }
            [sheet addAction:[UIAlertAction actionWithTitle:@"恢复默认" style:UIAlertActionStyleDestructive handler:^(__unused UIAlertAction *a) {
                [self.draft removeObjectForKey:@"fansClubLevel"];
                [DYSProfileMimic saveMimicData:self.draft];
                [tv reloadData];
            }]];
            [sheet addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
            sheet.popoverPresentationController.sourceView = self.view;
            [self presentViewController:sheet animated:YES completion:nil];
        }
        return;
    }

    if (ip.section == 5) {
        if (ip.row == 0) {
            self.draft[@"totalFavorited"] = @"18600000";
            self.draft[@"followingCount"] = @"86";
            self.draft[@"followerCount"]  = @"1285000";
            self.draft[@"awemeCount"]     = @"142";
            self.draft[@"verificationType"] = @1;
            self.draft[@"customVerify"]   = @"优质生活领域创作者";
            [DYSProfileMimic saveMimicData:self.draft];
            [DYSSettings setBool:YES forKey:DYSKeyProfileMimicEnabled];
            DYSShowToast(@"已套用「百万粉丝创作者」模板");
            [tv reloadData];
        } else if (ip.row == 1) {
            self.draft[@"totalFavorited"] = @"235000000";
            self.draft[@"followingCount"] = @"32";
            self.draft[@"followerCount"]  = @"15680000";
            self.draft[@"awemeCount"]     = @"368";
            self.draft[@"verificationType"] = @1;
            self.draft[@"customVerify"]   = @"知名娱乐内容创作者";
            [DYSProfileMimic saveMimicData:self.draft];
            [DYSSettings setBool:YES forKey:DYSKeyProfileMimicEnabled];
            DYSShowToast(@"已套用「千万粉丝顶流」模板");
            [tv reloadData];
        } else {
            [self.draft removeAllObjects];
            [DYSProfileMimic clearCustomAvatarImage];
            [DYSProfileMimic saveMimicData:@{}];
            [DYSProfileMimic restoreOriginalProfile];
            DYSShowToast(@"已清空模仿数据并恢复真实主页");
            [tv reloadData];
        }
    }
}

#pragma mark - UIImagePickerControllerDelegate

- (void)imagePickerController:(UIImagePickerController *)picker didFinishPickingMediaWithInfo:(NSDictionary<UIImagePickerControllerInfoKey,id> *)info {
    UIImage *img = info[UIImagePickerControllerEditedImage] ?: info[UIImagePickerControllerOriginalImage];
    [picker dismissViewControllerAnimated:YES completion:^{
        if (img) {
            [DYSProfileMimic saveCustomAvatarImage:img];
            DYSShowToast(@"自定义头像已保存");
            [self.tableView reloadData];
        }
    }];
}

- (void)imagePickerControllerDidCancel:(UIImagePickerController *)picker {
    [picker dismissViewControllerAnimated:YES completion:nil];
}

@end
