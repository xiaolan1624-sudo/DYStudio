#import "DYSModuleRegistry.h"

static NSMutableDictionary<NSNumber *, NSMutableArray<NSDictionary *> *> *gDYSStages;

@implementation DYSModuleRegistry

+ (void)initialize {
    if (self == [DYSModuleRegistry class]) {
        gDYSStages = [NSMutableDictionary dictionary];
    }
}

+ (void)registerModule:(NSString *)name stage:(NSInteger)stage installer:(void (^)(void))installer {
    if (!installer) return;
    @synchronized (gDYSStages) {
        NSMutableArray *list = gDYSStages[@(stage)];
        if (!list) {
            list = [NSMutableArray array];
            gDYSStages[@(stage)] = list;
        }
        [list addObject:@{
            @"name": name ?: @"Unnamed",
            @"installer": [installer copy]
        }];
    }
}

+ (void)installStage:(NSInteger)stage {
    NSArray<NSDictionary *> *list = nil;
    @synchronized (gDYSStages) {
        list = [gDYSStages[@(stage)] copy];
    }
    for (NSDictionary *entry in list) {
        @try {
            void (^installer)(void) = entry[@"installer"];
            if (installer) installer();
        } @catch (NSException *e) {
            NSLog(@"[DYStudio] 模块 %@ 安装异常: %@", entry[@"name"], e);
        }
    }
}

+ (NSArray<NSString *> *)registeredModuleNames {
    NSMutableArray<NSString *> *names = [NSMutableArray array];
    @synchronized (gDYSStages) {
        NSArray<NSNumber *> *keys = [gDYSStages.allKeys sortedArrayUsingSelector:@selector(compare:)];
        for (NSNumber *stage in keys) {
            for (NSDictionary *entry in gDYSStages[stage]) {
                [names addObject:entry[@"name"]];
            }
        }
    }
    return names;
}

@end
