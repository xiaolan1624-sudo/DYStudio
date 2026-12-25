#import <Foundation/Foundation.h>
#import <objc/runtime.h>

// 纯 ObjC Runtime Swizzle 工具，按类名动态查找，不同抖音版本缺失类时自动跳过不崩溃。
static inline Class DYSClass(NSString *name) {
    return name.length ? NSClassFromString(name) : Nil;
}

static inline BOOL DYSSwizzle(Class cls, SEL sel, IMP newImp, IMP *origOut) {
    if (!cls || !sel || !newImp) return NO;
    Method m = class_getInstanceMethod(cls, sel);
    if (!m) return NO;
    IMP orig = method_getImplementation(m);
    if (orig == newImp) return YES; // 防止重复替换导致递归死循环
    if (origOut) *origOut = orig;
    if (!class_addMethod(cls, sel, newImp, method_getTypeEncoding(m))) {
        method_setImplementation(m, newImp);
    }
    return YES;
}

static inline BOOL DYSSwizzleClass(Class cls, SEL sel, IMP newImp, IMP *origOut) {
    if (!cls || !sel || !newImp) return NO;
    Method m = class_getClassMethod(cls, sel);
    if (!m) return NO;
    IMP orig = method_getImplementation(m);
    if (orig == newImp) return YES;
    if (origOut) *origOut = orig;
    Class meta = object_getClass(cls);
    if (!class_addMethod(meta, sel, newImp, method_getTypeEncoding(m))) {
        method_setImplementation(m, newImp);
    }
    return YES;
}
