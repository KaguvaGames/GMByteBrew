// GMByteBrew on iOS: ByteBrew's native SDK (ByteBrew.xcframework, class ByteBrewNativeiOSPlugin). The contract is in
// spec.gmidl.
//
// The SDK is not part of this extension: a developer adds ByteBrew's framework to the game (tools/add_bytebrew_sdk.py).
// So the class is looked up at run time and every method is called through objc_msgSend with the types of ByteBrew's
// public header (0.1.4): the game builds and runs without the SDK, and __bytebrew_sdk_available says whether it is there.
// GMFunction::call only queues the call: the game gets it in its next frame.

#import "GMByteBrew_ios.h"

#import <UIKit/UIKit.h>
#import <objc/message.h>
#import <objc/runtime.h>

#include <mutex>
#include <string>

using gm::wire::GMFunction;

namespace
{
    std::mutex gMutex;
    GMFunction gListener;

    Class sdk() { return NSClassFromString(@"ByteBrewNativeiOSPlugin"); }

    NSString* toNS(std::string_view s)
    {
        NSString* r = [[NSString alloc] initWithBytes:s.data() length:s.size() encoding:NSUTF8StringEncoding];
        return r ? r : @"";
    }

    NSDictionary* parse(std::string_view s)
    {
        NSData* data = [toNS(s) dataUsingEncoding:NSUTF8StringEncoding];
        id o = data.length ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
        return [o isKindOfClass:NSDictionary.class] ? o : nil;
    }

    std::string toJson(NSDictionary* d)
    {
        NSData* data = [NSJSONSerialization isValidJSONObject:d] ? [NSJSONSerialization dataWithJSONObject:d options:0 error:nil] : nil;
        return data ? std::string(static_cast<const char*>(data.bytes), data.length) : std::string("{}");
    }

    void emit(const char* kind, int request, NSDictionary* data)
    {
        GMFunction f;
        { std::lock_guard<std::mutex> lock(gMutex); f = gListener; }
        if (f) f.call(std::string(kind), static_cast<double>(request), toJson(data ? data : @{}));
    }

    std::string ok(id value = nil) { return toJson(value ? @{ @"ok": @1, @"value": value } : @{ @"ok": @1 }); }
    std::string fail(NSString* message) { return toJson(@{ @"ok": @0, @"error": message ? message : @"unknown" }); }

    NSString* str(NSDictionary* d, NSString* key)
    {
        id v = d[key];
        if ([v isKindOfClass:NSString.class]) return v;
        return v ? [v description] : @"";
    }
    double num(NSDictionary* d, NSString* key, double otherwise = 0)
    {
        id v = d[key];
        return [v respondsToSelector:@selector(doubleValue)] ? [v doubleValue] : otherwise;
    }

    // ByteBrew's methods, with the types of its header. Each returns NO when this SDK does not have the method.
    template <typename R, typename... A> bool send(R* result, SEL sel, A... args)
    {
        Class c = sdk();
        if (!c || ![c respondsToSelector:sel]) return false;
        auto f = reinterpret_cast<R (*)(id, SEL, A...)>(reinterpret_cast<void*>(objc_msgSend));
        if (result) *result = f(c, sel, args...);
        else f(c, sel, args...);
        return true;
    }
    template <typename... A> bool sendVoid(SEL sel, A... args)
    {
        Class c = sdk();
        if (!c || ![c respondsToSelector:sel]) return false;
        reinterpret_cast<void (*)(id, SEL, A...)>(reinterpret_cast<void*>(objc_msgSend))(c, sel, args...);
        return true;
    }

    NSString* missing(SEL sel) { return [NSString stringWithFormat:@"ByteBrewNativeiOSPlugin %@ is not in this SDK", NSStringFromSelector(sel)]; }

    // NSDictionary of the validation -> plain JSON
    NSDictionary* validation(NSDictionary* r)
    {
        auto flag = [&](NSString* k) { id v = r[k]; return @([v respondsToSelector:@selector(boolValue)] && [v boolValue] ? 1 : 0); };
        auto text = [&](NSString* k) { id v = r[k]; return v ? [v description] : @""; };
        if (!r) return @{ @"processed": @0, @"valid": @0, @"item_id": @"", @"message": @"no result", @"timestamp": @"" };
        return @{ @"processed": flag(@"purchaseProcessed"), @"valid": flag(@"isValid"), @"item_id": text(@"itemID"),
                  @"message": text(@"message"), @"timestamp": text(@"timestamp") };
    }
}

@implementation GMByteBrew

- (void)__bytebrew_sdk_set_listener:(GMFunction)callback
{
    std::lock_guard<std::mutex> lock(gMutex);
    gListener = callback;
}

- (std::int32_t)__bytebrew_sdk_available { return sdk() ? 1 : 0; }

- (std::string)__bytebrew_sdk_call:(std::string_view)what data:(std::string_view)data
{
    if (!sdk()) return fail(@"ByteBrew's SDK is not in this build (see the guide: tools/add_bytebrew_sdk.py)");
    NSDictionary* d = parse(data);
    if (!d) d = @{};
    @try { return [self run:toNS(what) data:d]; }
    @catch (NSException* e) { return fail([NSString stringWithFormat:@"%@: %@", e.name, e.reason]); }
}

- (std::string)run:(NSString*)what data:(NSDictionary*)d
{
    if ([what isEqualToString:@"init"])
    {
        SEL s = @selector(InitializeWithSettings:SecretKey:EngineVersion:BuildVersion:);
        if (!sendVoid(s, str(d, @"game_id"), str(d, @"key"), str(d, @"engine"), str(d, @"build"))) return fail(missing(s));
        emit("ready", 0, nil);
        return ok();
    }
    if ([what isEqualToString:@"is_initialized"])
    {
        BOOL r = YES;
        send(&r, @selector(IsByteBrewInitialized));
        return ok(@(r ? 1 : 0));
    }
    if ([what isEqualToString:@"event"])
    {
        NSString* name = str(d, @"name");
        int kind = (int)num(d, @"kind");
        SEL s = kind == 1 ? @selector(AddNewCustomEventWithStringValue:Value:) : kind == 2 ? @selector(AddNewCustomEventWithNumericValue:Value:) : @selector(AddNewCustomEvent:);
        bool done = kind == 1 ? sendVoid(s, name, str(d, @"text")) : kind == 2 ? sendVoid(s, name, (Float64)num(d, @"number")) : sendVoid(s, name);
        return done ? ok() : fail(missing(s));
    }
    if ([what isEqualToString:@"progression"])
    {
        int status = (int)num(d, @"status"), kind = (int)num(d, @"kind");  // ByteBrewProgressionType: Started, Completed, Failed
        NSString *env = str(d, @"environment"), *stage = str(d, @"stage");
        SEL s = kind == 1 ? @selector(AddProgressionEventWithStringValue:Environment:Stage:Value:)
              : kind == 2 ? @selector(AddProgressionEventWithNumericValue:Environment:Stage:Value:) : @selector(AddProgressionEvent:Environment:Stage:);
        bool done = kind == 1 ? sendVoid(s, status, env, stage, str(d, @"text"))
                  : kind == 2 ? sendVoid(s, status, env, stage, (Float64)num(d, @"number")) : sendVoid(s, status, env, stage);
        return done ? ok() : fail(missing(s));
    }
    if ([what isEqualToString:@"custom_data"])
    {
        NSString* key = str(d, @"key");
        int kind = (int)num(d, @"kind");
        double v = num(d, @"number");
        SEL s = kind == 1 ? @selector(AddCustomDataAttributeWithStringValue:Value:) : kind == 2 ? @selector(AddCustomDataAttributeWithIntegerValue:Value:)
              : kind == 3 ? @selector(AddCustomDataAttributeWithDoubleValue:Value:) : @selector(AddCustomDataAttributeWithBooleanValue:Value:);
        bool done = kind == 1 ? sendVoid(s, key, str(d, @"text")) : kind == 2 ? sendVoid(s, key, (int)v)
                  : kind == 3 ? sendVoid(s, key, v) : sendVoid(s, key, (BOOL)(v != 0));
        return done ? ok() : fail(missing(s));
    }
    if ([what isEqualToString:@"ad"])
    {
        NSString *type = str(d, @"type"), *provider = str(d, @"provider"), *unit = str(d, @"unit"), *location = str(d, @"location");
        double revenue = num(d, @"revenue", -1);
        SEL s;
        bool done;
        if (revenue >= 0 && location.length == 0)
            done = sendVoid(s = @selector(NewTrackedAdEvent:AdProvider:AdUnitName:Revenue:), type, provider, unit, revenue);
        else if (revenue >= 0)
            done = sendVoid(s = @selector(NewTrackedAdEvent:AdProvider:AdUnitName:AdLocation:Revenue:), type, provider, unit, location, revenue);
        else if (provider.length)
            done = sendVoid(s = @selector(NewTrackedAdEvent:AdLocation:AdID:AdProvider:), type, location, unit, provider);
        else if (unit.length)
            done = sendVoid(s = @selector(NewTrackedAdEvent:AdLocation:AdID:), type, location, unit);
        else
            done = sendVoid(s = @selector(NewTrackedAdEvent:AdLocation:), type, location);
        return done ? ok() : fail(missing(s));
    }
    if ([what isEqualToString:@"purchase"])
    {
        NSString *store = str(d, @"store"), *currency = str(d, @"currency"), *item = str(d, @"item_id"), *category = str(d, @"category"), *receipt = str(d, @"receipt");
        Float64 amount = num(d, @"amount");
        int mode = (int)num(d, @"mode"), request = (int)num(d, @"request");
        SEL s;
        bool done;
        if (mode == 1)
            done = sendVoid(s = @selector(AddTrackediOSInAppPurchaseEvent:Currency:Amount:ItemID:Category:Receipt:), store, currency, amount, item, category, receipt);
        else if (mode == 2)
        {
            void (^block)(NSMutableDictionary*) = ^(NSMutableDictionary* r) { emit("validation", request, validation(r)); };
            done = sendVoid(s = @selector(ValidateiOSInAppPurchaseEvent:Currency:Amount:ItemID:Category:Receipt:finishedValidationResult:),
                            store, currency, amount, item, category, receipt, block);
        }
        else
            done = sendVoid(s = @selector(AddTrackedInAppPurchaseEvent:Currency:Amount:ItemID:Category:), store, currency, amount, item, category);
        return done ? ok() : fail(missing(s));
    }
    if ([what isEqualToString:@"load_remote_configs"])
    {
        int request = (int)num(d, @"request");
        void (^block)(BOOL) = ^(BOOL loaded) { emit("remote_configs", request, @{ @"loaded": @(loaded ? 1 : 0) }); };
        SEL s = @selector(LoadRemoteConfigs:);
        return sendVoid(s, block) ? ok() : fail(missing(s));
    }
    if ([what isEqualToString:@"has_remote_configs"])
    {
        BOOL r = NO;
        SEL s = @selector(HasRemoteConfigs);
        return send(&r, s) ? ok(@(r ? 1 : 0)) : fail(missing(s));
    }
    if ([what isEqualToString:@"remote_config"])
    {
        NSString* r = nil;
        SEL s = @selector(RetrieveRemoteConfigs:DefaultValue:);
        if (!send(&r, s, str(d, @"key"), str(d, @"default"))) return fail(missing(s));
        return ok(r ? r : str(d, @"default"));
    }
    if ([what isEqualToString:@"user_id"])
    {
        NSString* r = nil;
        SEL s = @selector(GetUserID);
        return send(&r, s) ? ok(r ? r : @"") : fail(missing(s));
    }
    if ([what isEqualToString:@"stop_tracking"] || [what isEqualToString:@"restart_tracking"])
    {
        SEL s = [what isEqualToString:@"stop_tracking"] ? @selector(StopTracking) : @selector(RestartTracking);
        return sendVoid(s) ? ok() : fail(missing(s));
    }
    if ([what isEqualToString:@"start_push"])
    {
        SEL s = @selector(StartPushNotification);
        if (![sdk() respondsToSelector:s]) return fail(missing(s));
        dispatch_async(dispatch_get_main_queue(), ^{ sendVoid(s); });
        return ok();
    }
    return fail([@"unknown call " stringByAppendingString:what]);
}

@end
