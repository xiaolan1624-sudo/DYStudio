#import <Foundation/Foundation.h>

@interface DYSModuleRegistry : NSObject
+ (void)registerModule:(NSString *)name stage:(NSInteger)stage installer:(void (^)(void))installer;
+ (void)installStage:(NSInteger)stage;
+ (NSArray<NSString *> *)registeredModuleNames;
@end
