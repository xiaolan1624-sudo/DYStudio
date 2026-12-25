#import "DYSUtils.h"

UIWindow *DYSKeyWindow(void) {
    UIWindow *fallback = nil;
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:[UIWindowScene class]]) continue;
        UIWindowScene *ws = (UIWindowScene *)scene;
        for (UIWindow *w in ws.windows) {
            if (w.isKeyWindow && !w.hidden) return w;
            if (!fallback && !w.hidden && w.windowLevel == UIWindowLevelNormal) fallback = w;
        }
    }
    if (fallback) return fallback;
    return UIApplication.sharedApplication.windows.firstObject;
}

static UIViewController *DYSDrillTopVC(UIViewController *vc) {
    while (vc) {
        if (vc.presentedViewController && !vc.presentedViewController.isBeingDismissed) {
            vc = vc.presentedViewController;
        } else if ([vc isKindOfClass:[UINavigationController class]]) {
            UIViewController *top = [(UINavigationController *)vc topViewController];
            if (!top || top == vc) break;
            vc = top;
        } else if ([vc isKindOfClass:[UITabBarController class]]) {
            UIViewController *sel = [(UITabBarController *)vc selectedViewController];
            if (!sel || sel == vc) break;
            vc = sel;
        } else {
            break;
        }
    }
    return vc;
}

UIViewController *DYSTopViewController(void) {
    UIWindow *win = DYSKeyWindow();
    if (!win.rootViewController) return nil;
    return DYSDrillTopVC(win.rootViewController);
}

id DYSSafeValue(id obj, NSArray<NSString *> *keys) {
    if (!obj || !keys.count) return nil;
    for (NSString *k in keys) {
        @try {
            id v = [obj valueForKey:k];
            if (v && v != [NSNull null]) return v;
        } @catch (__unused NSException *e) {}
    }
    return nil;
}

BOOL DYSSafeSetValue(id obj, id value, NSString *key) {
    if (!obj || !key.length) return NO;
    @try {
        [obj setValue:value forKey:key];
        return YES;
    } @catch (__unused NSException *e) {
        return NO;
    }
}

void DYSShowToast(NSString *text) {
    if (!text.length) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        UIWindow *win = DYSKeyWindow();
        if (!win) return;
        UIView *old = [win viewWithTag:0x44595354];
        [old removeFromSuperview];

        UILabel *label = [[UILabel alloc] init];
        label.tag = 0x44595354;
        label.text = [NSString stringWithFormat:@"  %@  ", text];
        label.textColor = UIColor.whiteColor;
        label.backgroundColor = [UIColor.blackColor colorWithAlphaComponent:0.82];
        label.font = [UIFont systemFontOfSize:13.5 weight:UIFontWeightMedium];
        label.numberOfLines = 0;
        label.textAlignment = NSTextAlignmentCenter;
        label.layer.cornerRadius = 16;
        label.clipsToBounds = YES;
        label.alpha = 0;

        CGFloat maxW = win.bounds.size.width - 56;
        CGSize sz = [label sizeThatFits:CGSizeMake(maxW, 120)];
        CGFloat w = MIN(maxW, sz.width + 24);
        CGFloat h = MAX(36, sz.height + 16);
        label.frame = CGRectMake((win.bounds.size.width - w) * 0.5,
                                 win.safeAreaInsets.top + 64, w, h);
        [win addSubview:label];

        [UIView animateWithDuration:0.18 animations:^{
            label.alpha = 1.0;
        } completion:^(__unused BOOL finished) {
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.2 * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), ^{
                [UIView animateWithDuration:0.22 animations:^{
                    label.alpha = 0;
                } completion:^(__unused BOOL done) {
                    [label removeFromSuperview];
                }];
            });
        }];
    });
}

NSString *DYSFormatCount(long long count) {
    if (count < 0) return @"0";
    if (count >= 100000000LL) {
        return [NSString stringWithFormat:@"%.1f亿", (double)count / 100000000.0];
    }
    if (count >= 10000LL) {
        return [NSString stringWithFormat:@"%.1f万", (double)count / 10000.0];
    }
    return [NSString stringWithFormat:@"%lld", count];
}

NSString *DYSStorageDirectory(void) {
    NSString *docs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
    NSString *dir = [docs stringByAppendingPathComponent:@"DYStudio"];
    NSFileManager *fm = [NSFileManager defaultManager];
    if (![fm fileExistsAtPath:dir]) {
        [fm createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
    }
    return dir;
}
