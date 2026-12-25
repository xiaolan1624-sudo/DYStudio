#import "DYSSettings.h"

@implementation DYSSettings

+ (BOOL)boolForKey:(NSString *)key default:(BOOL)def {
    if (!key.length) return def;
    id v = [[NSUserDefaults standardUserDefaults] objectForKey:key];
    return v ? [v boolValue] : def;
}

+ (double)doubleForKey:(NSString *)key default:(double)def {
    if (!key.length) return def;
    id v = [[NSUserDefaults standardUserDefaults] objectForKey:key];
    return v ? [v doubleValue] : def;
}

+ (NSString *)stringForKey:(NSString *)key {
    if (!key.length) return nil;
    id v = [[NSUserDefaults standardUserDefaults] objectForKey:key];
    return [v isKindOfClass:[NSString class]] ? v : nil;
}

+ (NSDictionary *)dictionaryForJSONKey:(NSString *)key {
    NSString *json = [self stringForKey:key];
    if (!json.length) return nil;
    NSData *data = [json dataUsingEncoding:NSUTF8StringEncoding];
    if (!data) return nil;
    id obj = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    return [obj isKindOfClass:[NSDictionary class]] ? obj : nil;
}

+ (void)setBool:(BOOL)v forKey:(NSString *)key {
    if (!key.length) return;
    [[NSUserDefaults standardUserDefaults] setBool:v forKey:key];
    [[NSNotificationCenter defaultCenter] postNotificationName:DYSSettingsChangedNotification object:key];
}

+ (void)setDouble:(double)v forKey:(NSString *)key {
    if (!key.length) return;
    [[NSUserDefaults standardUserDefaults] setDouble:v forKey:key];
    [[NSNotificationCenter defaultCenter] postNotificationName:DYSSettingsChangedNotification object:key];
}

+ (void)setString:(NSString *)v forKey:(NSString *)key {
    if (!key.length) return;
    [[NSUserDefaults standardUserDefaults] setObject:v ?: @"" forKey:key];
    [[NSNotificationCenter defaultCenter] postNotificationName:DYSSettingsChangedNotification object:key];
}

+ (void)setDictionary:(NSDictionary *)dict forJSONKey:(NSString *)key {
    if (!key.length) return;
    if (!dict) {
        [self setString:@"" forKey:key];
        return;
    }
    NSData *data = [NSJSONSerialization dataWithJSONObject:dict options:0 error:nil];
    NSString *json = data ? [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] : @"";
    [self setString:json forKey:key];
}

@end
