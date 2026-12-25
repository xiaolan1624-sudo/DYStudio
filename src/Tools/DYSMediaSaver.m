#import "DYSMediaSaver.h"
#import "../Core/DYSModuleRegistry.h"
#import "../Core/DYSSettings.h"
#import "../Core/DYSSwizzle.h"
#import "../Core/DYSUtils.h"
#import <Photos/Photos.h>
#import <objc/message.h>

static IMP gOrigShareSetupUI;

static NSArray<NSString *> *DYSExtractURLStrings(id addr) {
    if ([addr isKindOfClass:[NSString class]]) return @[addr];
    id list = DYSSafeValue(addr, @[@"urlList", @"url_list", @"urls", @"originURLList", @"URLList"]);
    if ([list isKindOfClass:[NSArray class]]) {
        NSMutableArray<NSString *> *out = [NSMutableArray array];
        for (id s in list) {
            if ([s isKindOfClass:[NSString class]] && [s length]) [out addObject:s];
        }
        return out;
    }
    id single = DYSSafeValue(addr, @[@"url", @"uri"]);
    return [single isKindOfClass:[NSString class]] ? @[single] : @[];
}

static NSURL *DYSNoWatermarkURL(NSString *s) {
    NSString *clean = [s stringByReplacingOccurrencesOfString:@"playwm" withString:@"play"];
    return [NSURL URLWithString:clean];
}

static void DYSDownloadToTemp(NSURL *url, NSString *ext, void (^done)(NSURL *fileURL, NSError *err)) {
    if (!url) {
        if (done) done(nil, [NSError errorWithDomain:@"DYStudio" code:-1 userInfo:@{NSLocalizedDescriptionKey: @"无效媒体链接"}]);
        return;
    }
    NSURLSessionDownloadTask *task = [[NSURLSession sharedSession] downloadTaskWithURL:url completionHandler:^(NSURL *loc, NSURLResponse *resp, NSError *err) {
        if (err || !loc) {
            dispatch_async(dispatch_get_main_queue(), ^{ if (done) done(nil, err); });
            return;
        }
        NSString *name = [NSString stringWithFormat:@"dys_%@.%@", NSUUID.UUID.UUIDString, ext ?: @"mp4"];
        NSURL *dst = [NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:name]];
        NSError *mvErr = nil;
        [[NSFileManager defaultManager] moveItemAtURL:loc toURL:dst error:&mvErr];
        dispatch_async(dispatch_get_main_queue(), ^{
            if (done) done(mvErr ? nil : dst, mvErr);
        });
    }];
    [task resume];
}

static void DYSSaveVideoURLs(NSArray<NSURL *> *urls, NSUInteger idx) {
    if (idx >= urls.count) {
        DYSShowToast(@"视频下载失败，请稍后重试");
        return;
    }
    DYSDownloadToTemp(urls[idx], @"mp4", ^(NSURL *fileURL, NSError *err) {
        if (!fileURL || err) {
            DYSSaveVideoURLs(urls, idx + 1);
            return;
        }
        [[PHPhotoLibrary sharedPhotoLibrary] performChanges:^{
            [PHAssetChangeRequest creationRequestForAssetFromVideoAtFileURL:fileURL];
        } completionHandler:^(BOOL ok, NSError *saveErr) {
            [[NSFileManager defaultManager] removeItemAtURL:fileURL error:nil];
            dispatch_async(dispatch_get_main_queue(), ^{
                if (ok) {
                    DYSShowToast(@"无水印视频已保存到相册");
                } else {
                    DYSShowToast(saveErr.localizedDescription ?: @"保存相册失败，请检查相册权限");
                }
            });
        }];
    });
}

static void DYSSaveImageURLs(NSArray<NSURL *> *urls) {
    if (!urls.count) {
        DYSShowToast(@"未找到可保存的图片");
        return;
    }
    dispatch_group_t group = dispatch_group_create();
    NSMutableArray<NSURL *> *files = [NSMutableArray array];
    for (NSURL *u in urls) {
        dispatch_group_enter(group);
        DYSDownloadToTemp(u, @"jpg", ^(NSURL *fileURL, NSError *err) {
            if (fileURL && !err) {
                @synchronized (files) { [files addObject:fileURL]; }
            }
            dispatch_group_leave(group);
        });
    }
    dispatch_group_notify(group, dispatch_get_main_queue(), ^{
        if (!files.count) {
            DYSShowToast(@"图片下载失败");
            return;
        }
        [[PHPhotoLibrary sharedPhotoLibrary] performChanges:^{
            for (NSURL *f in files) {
                [PHAssetChangeRequest creationRequestForAssetFromImageAtFileURL:f];
            }
        } completionHandler:^(BOOL ok, NSError *err) {
            for (NSURL *f in files) [[NSFileManager defaultManager] removeItemAtURL:f error:nil];
            dispatch_async(dispatch_get_main_queue(), ^{
                if (ok) {
                    DYSShowToast([NSString stringWithFormat:@"已无水印保存 %lu 张图片到相册", (unsigned long)files.count]);
                } else {
                    DYSShowToast(err.localizedDescription ?: @"保存相册失败，请检查相册权限");
                }
            });
        }];
    });
}

static NSDictionary *DYSParseMedia(id model) {
    NSMutableArray<NSURL *> *videos = [NSMutableArray array];
    NSMutableArray<NSURL *> *images = [NSMutableArray array];
    NSMutableArray<NSDictionary *> *tiers = [NSMutableArray array];

    id video = DYSSafeValue(model, @[@"video", @"videoModel"]);
    id bitRates = DYSSafeValue(video, @[@"bitRate", @"bit_rate", @"bitrateList"]);
    if ([bitRates isKindOfClass:[NSArray class]]) {
        NSMutableArray<NSDictionary *> *entries = [NSMutableArray array];
        for (id br in bitRates) {
            NSMutableArray<NSURL *> *urls = [NSMutableArray array];
            for (NSString *s in DYSExtractURLStrings(DYSSafeValue(br, @[@"playAddr", @"play_addr"]))) {
                NSURL *u = DYSNoWatermarkURL(s);
                if (u && ![urls containsObject:u]) [urls addObject:u];
            }
            if (!urls.count) continue;
            id pa = DYSSafeValue(br, @[@"playAddr", @"play_addr"]);
            double h = [DYSSafeValue(br, @[@"height", @"videoHeight"]) doubleValue];
            if (h <= 0) h = [DYSSafeValue(pa, @[@"height"]) doubleValue];
            double w = [DYSSafeValue(br, @[@"width", @"videoWidth"]) doubleValue];
            if (w <= 0) w = [DYSSafeValue(pa, @[@"width"]) doubleValue];
            double rate = [DYSSafeValue(br, @[@"bitRate", @"bit_rate"]) doubleValue];
            [entries addObject:@{@"urls": urls, @"px": @(MAX(h, w)), @"rate": @(rate)}];
        }
        [entries sortUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
            double pa = [a[@"px"] doubleValue], pb = [b[@"px"] doubleValue];
            if (fabs(pa - pb) > 8) return pa < pb ? NSOrderedDescending : NSOrderedAscending;
            double ra = [a[@"rate"] doubleValue], rb = [b[@"rate"] doubleValue];
            return ra < rb ? NSOrderedDescending : (ra > rb ? NSOrderedAscending : NSOrderedSame);
        }];
        for (NSDictionary *e in entries) {
            double px = [e[@"px"] doubleValue];
            NSString *label = px >= 3000 ? @"4K 超清" : px >= 1900 ? @"2K"
                : px >= 1000 ? @"1080P" : px >= 700 ? @"720P"
                : (px > 0 ? [NSString stringWithFormat:@"%.0fP", px] : @"最高画质");
            if (![tiers.lastObject[@"label"] isEqualToString:label]) {
                [tiers addObject:@{@"label": label, @"urls": e[@"urls"]}];
            }
            for (NSURL *u in e[@"urls"]) {
                if (![videos containsObject:u]) [videos addObject:u];
            }
        }
    }
    for (NSString *s in DYSExtractURLStrings(DYSSafeValue(video, @[@"playAddr", @"play_addr", @"downloadAddr"]))) {
        NSURL *u = DYSNoWatermarkURL(s);
        if (u && ![videos containsObject:u]) [videos addObject:u];
    }

    id imageInfos = DYSSafeValue(model, @[@"imageInfos", @"images", @"imageList"]);
    if ([imageInfos isKindOfClass:[NSArray class]]) {
        for (id info in imageInfos) {
            NSArray<NSString *> *urls = DYSExtractURLStrings(DYSSafeValue(info, @[@"urlList", @"displayImage", @"ownerWatermarkImage", @"thumbnail"]));
            if (!urls.count) urls = DYSExtractURLStrings(info);
            NSString *pick = urls.firstObject;
            for (NSString *s in urls) {
                if (![s containsString:@"watermark"]) { pick = s; break; }
            }
            if (pick.length) {
                NSURL *u = DYSNoWatermarkURL(pick);
                if (u) [images addObject:u];
            }
        }
    }

    id author = DYSSafeValue(model, @[@"author", @"authorModel", @"user"]);
    NSArray<NSString *> *avatarURLs = DYSExtractURLStrings(DYSSafeValue(author, @[@"avatarLarger", @"avatarMedium", @"avatarThumb"]));
    NSURL *avatar = avatarURLs.firstObject ? [NSURL URLWithString:avatarURLs.firstObject] : nil;

    return @{
        @"videos": videos,
        @"images": images,
        @"tiers": tiers,
        @"avatar": avatar ?: [NSNull null],
        @"isImage": @(images.count > 0 && videos.count == 0)
    };
}

static void DYSPresentSaveSheet(id model, UIViewController *host) {
    NSDictionary *media = DYSParseMedia(model);
    NSArray<NSURL *> *videos = media[@"videos"];
    NSArray<NSURL *> *images = media[@"images"];
    NSArray<NSDictionary *> *tiers = media[@"tiers"];
    BOOL isImage = [media[@"isImage"] boolValue];

    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"DYStudio 无水印保存"
                                                                   message:nil
                                                            preferredStyle:UIAlertControllerStyleActionSheet];
    if (isImage) {
        [sheet addAction:[UIAlertAction actionWithTitle:[NSString stringWithFormat:@"保存全部图集（%lu 张）", (unsigned long)images.count]
                                                  style:UIAlertActionStyleDefault
                                                handler:^(__unused UIAlertAction *a) {
            DYSShowToast(@"正在下载无水印图集…");
            DYSSaveImageURLs(images);
        }]];
        NSInteger cur = [DYSSafeValue(model, @[@"currentIndex", @"currentImageIndex", @"pageIndex"]) integerValue];
        if (cur < 0 || cur >= (NSInteger)images.count) cur = 0;
        [sheet addAction:[UIAlertAction actionWithTitle:[NSString stringWithFormat:@"仅保存当前第 %ld 张", (long)cur + 1]
                                                  style:UIAlertActionStyleDefault
                                                handler:^(__unused UIAlertAction *a) {
            DYSShowToast(@"正在下载当前图片…");
            DYSSaveImageURLs(@[images[(NSUInteger)cur]]);
        }]];
    } else if (tiers.count) {
        for (NSDictionary *tier in tiers) {
            [sheet addAction:[UIAlertAction actionWithTitle:[NSString stringWithFormat:@"保存 %@ 无水印视频", tier[@"label"]]
                                                      style:UIAlertActionStyleDefault
                                                    handler:^(__unused UIAlertAction *a) {
                DYSShowToast(@"正在下载无水印视频…");
                DYSSaveVideoURLs(tier[@"urls"], 0);
            }]];
        }
    } else if (videos.count) {
        [sheet addAction:[UIAlertAction actionWithTitle:@"一键保存无水印视频"
                                                  style:UIAlertActionStyleDefault
                                                handler:^(__unused UIAlertAction *a) {
            DYSShowToast(@"正在下载无水印视频…");
            DYSSaveVideoURLs(videos, 0);
        }]];
    }

    NSURL *avatar = [media[@"avatar"] isKindOfClass:[NSURL class]] ? media[@"avatar"] : nil;
    if (avatar) {
        [sheet addAction:[UIAlertAction actionWithTitle:@"保存作者高清头像"
                                                  style:UIAlertActionStyleDefault
                                                handler:^(__unused UIAlertAction *a) {
            DYSShowToast(@"正在保存作者头像…");
            DYSSaveImageURLs(@[avatar]);
        }]];
    }

    [sheet addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    sheet.popoverPresentationController.sourceView = host.view;
    [host presentViewController:sheet animated:YES completion:nil];
}

static void DYSHookShareSetupUI(id self, SEL _cmd) {
    if (gOrigShareSetupUI) ((void (*)(id, SEL))gOrigShareSetupUI)(self, _cmd);
    if (![DYSSettings boolForKey:DYSKeyMediaNoWatermark default:YES]) return;
    UIView *view = DYSSafeValue(self, @[@"view"]);
    if (![view isKindOfClass:[UIView class]]) return;
    if ([view viewWithTag:0x4459534D]) return;

    UIButton *btn = [UIButton buttonWithType:UIButtonTypeSystem];
    btn.tag = 0x4459534D;
    [btn setTitle:@"⬇ 无水印保存" forState:UIControlStateNormal];
    [btn setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    btn.titleLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];
    btn.backgroundColor = [UIColor.blackColor colorWithAlphaComponent:0.65];
    btn.layer.cornerRadius = 18;
    btn.frame = CGRectMake(16, 56, 118, 36);
    __weak id weakSelf = self;
    [btn addAction:[UIAction actionWithHandler:^(__unused __kindof UIAction *action) {
        id model = DYSSafeValue(weakSelf, @[@"awemeModel", @"model", @"aweme", @"dataModel", @"itemModel"]);
        if (!model) {
            DYSShowToast(@"未能获取当前作品数据");
            return;
        }
        NSDictionary *media = DYSParseMedia(model);
        BOOL oneTap = [DYSSettings boolForKey:DYSKeyMediaOneTapVideo default:YES];
        if (!oneTap || [media[@"isImage"] boolValue]) {
            UIViewController *host = [weakSelf isKindOfClass:[UIViewController class]] ? weakSelf : DYSTopViewController();
            if (host) {
                DYSPresentSaveSheet(model, host);
                return;
            }
        }
        DYSShowToast(@"正在直存最高画质无水印视频…");
        DYSSaveVideoURLs(media[@"videos"], 0);
    }] forControlEvents:UIControlEventTouchUpInside];
    [view addSubview:btn];
}

@implementation DYSMediaSaver

+ (void)install {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        DYSSwizzle(DYSClass(@"AWESharePanelController"), NSSelectorFromString(@"p_setupUI"),
                   (IMP)DYSHookShareSetupUI, &gOrigShareSetupUI);
    });
}

@end

__attribute__((constructor))
static void DYSRegisterMediaSaver(void) {
    [DYSModuleRegistry registerModule:@"MediaSaver" stage:2 installer:^{
        [DYSMediaSaver install];
    }];
}
