#import <UIKit/UIKit.h>
#import "Core/DYSModuleRegistry.h"

// 分阶段延迟启动，避免阻塞宿主首帧，并在 App 回到前台时做一次兜底检查。
__attribute__((constructor))
static void DYStudioEntry(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        NSArray<NSNumber *> *delays = @[@0.20, @0.90, @1.60, @2.50];
        [delays enumerateObjectsUsingBlock:^(NSNumber *delay, NSUInteger stage, BOOL *stop) {
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay.doubleValue * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), ^{
                [DYSModuleRegistry installStage:(NSInteger)stage];
            });
        }];

        [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationDidBecomeActiveNotification
                                                          object:nil
                                                           queue:[NSOperationQueue mainQueue]
                                                      usingBlock:^(__unused NSNotification *note) {
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), ^{
                [DYSModuleRegistry installStage:4];
            });
        }];
    });
}
