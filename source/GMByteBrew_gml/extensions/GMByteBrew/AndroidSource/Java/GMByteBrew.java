package ${YYAndroidPackageName};

import ${YYAndroidPackageName}.GMExtWire.GMFunction;

import android.app.Activity;
import android.content.Context;
import android.util.Log;

import org.json.JSONObject;

import java.lang.reflect.InvocationHandler;
import java.lang.reflect.InvocationTargetException;
import java.lang.reflect.Method;
import java.lang.reflect.Proxy;

// GMByteBrew on Android: ByteBrew's native SDK (bytebrewlibrary-native.aar, package com.bytebrew.bytebrewlibrary). The
// contract is in source/spec.gmidl.
//
// The SDK is not part of this extension: a developer copies ByteBrew's .aar into AndroidSource/libs-aar. So every call
// goes through reflection: the game builds and runs without the SDK, and __bytebrew_sdk_available() says whether it is
// there. The signatures are those of ByteBrew's own React Native module (github.com/ByteBrewIO/react-native-bytebrew-sdk);
// where a version may use float or double, both are tried.
//
// Calls run on GameMaker's thread, as ByteBrew's own GameMaker extension does it. GMFunction.call only queues the call:
// the game gets it on its own thread, in the next frame.
public class GMByteBrew extends GMByteBrewInternal {

    private static final String TAG = "GMByteBrew";
    private static final String PKG = "com.bytebrew.bytebrewlibrary.";

    private volatile GMFunction listener;

    // ------------------------------------------------------------------------------------------------------- helpers

    private static Class<?> sdkClass(String name) {
        try { return Class.forName(PKG + name); } catch (Throwable t) { return null; }
    }

    private static Context context() {
        Activity a = RunnerActivity.CurrentActivity;
        return a == null ? null : a.getApplicationContext();
    }

    private void emit(String kind, int request, JSONObject data) {
        GMFunction f = listener;
        if (f != null) f.call(kind, (double) request, data == null ? "{}" : data.toString());
    }

    /** A public static method of ByteBrew with exactly these parameter types, or null */
    private static Method find(String name, Class<?>... types) {
        Class<?> c = sdkClass("ByteBrew");
        if (c == null) return null;
        try { return c.getMethod(name, types); } catch (NoSuchMethodException e) { return null; }
    }

    private static Object call(Method m, Object... args) throws Exception {
        try { return m.invoke(null, args); }
        catch (InvocationTargetException e) { Throwable t = e.getCause(); throw (t instanceof Exception) ? (Exception) t : new RuntimeException(t); }
    }

    /** Calls ByteBrew.<name> with the first signature it has: each one is {types...} and args are converted to them */
    private static Object callAny(String name, Class<?>[][] signatures, Object... args) throws Exception {
        for (Class<?>[] types : signatures) {
            Method m = find(name, types);
            if (m == null) continue;
            Object[] a = new Object[types.length];
            for (int i = 0; i < types.length; i++) a[i] = convert(args[i], types[i]);
            return call(m, a);
        }
        throw new NoSuchMethodException("ByteBrew." + name + " with " + args.length + " arguments is not in this SDK");
    }

    private static Object convert(Object v, Class<?> type) {
        if (v instanceof Number) {
            Number n = (Number) v;
            if (type == float.class || type == Float.class) return n.floatValue();
            if (type == double.class || type == Double.class) return n.doubleValue();
            if (type == int.class || type == Integer.class) return n.intValue();
            if (type == long.class || type == Long.class) return n.longValue();
        }
        return v;
    }

    @SuppressWarnings({"unchecked", "rawtypes"})
    private static Object enumValue(String enumName, String value) throws Exception {
        Class c = sdkClass(enumName);
        if (c == null || !c.isEnum()) throw new ClassNotFoundException(PKG + enumName);
        return Enum.valueOf(c, value);
    }

    private static final Class<?> S = String.class, CTX = Context.class;
    private static final Class<?> F = float.class, D = double.class, I = int.class, B = boolean.class;

    private static Class<?>[][] sig(Class<?>[]... s) { return s; }
    private static Class<?>[] t(Class<?>... c) { return c; }

    private static String ok(Object value) {
        JSONObject o = new JSONObject();
        try { o.put("ok", 1); if (value != null) o.put("value", value instanceof Boolean ? (((Boolean) value) ? 1 : 0) : value); }
        catch (Exception ignored) { }
        return o.toString();
    }

    private static String error(String message) {
        JSONObject o = new JSONObject();
        try { o.put("ok", 0); o.put("error", message == null ? "unknown" : message); } catch (Exception ignored) { }
        return o.toString();
    }

    // --------------------------------------------------------------------------------------------------------- the SDK

    @Override
    public void __bytebrew_sdk_set_listener(GMFunction callback) { listener = callback; }

    @Override
    public int __bytebrew_sdk_available() { return sdkClass("ByteBrew") != null ? 1 : 0; }

    @Override
    public String __bytebrew_sdk_call(String what, String data) {
        if (sdkClass("ByteBrew") == null) return error("ByteBrew's SDK is not in this build (see the guide: libs-aar)");
        JSONObject d;
        try { d = new JSONObject(data == null || data.isEmpty() ? "{}" : data); }
        catch (Exception e) { return error("unreadable data: " + e); }
        try { return run(what, d); }
        catch (Throwable t) {
            Log.e(TAG, what + " failed", t);
            return error(t.toString());
        }
    }

    private String run(String what, JSONObject d) throws Exception {
        Class<?> bb = sdkClass("ByteBrew");
        switch (what) {
            case "init": {
                Context c = context();
                if (c == null) return error("no activity yet");
                // the SDK's engine text is one string: "GameMaker <runtime> <game version>" as ByteBrew's GameMaker extension sends it
                String engine = d.optString("engine") + (d.optString("build").isEmpty() ? "" : " " + d.optString("build"));
                callAny("InitializeByteBrew", sig(t(S, S, S, CTX)), d.optString("game_id"), d.optString("key"), engine, c);
                emit("ready", 0, null);
                return ok(null);
            }
            case "is_initialized": {
                Method m = find("IsByteBrewInitialized");
                return ok(m == null ? Boolean.TRUE : call(m));
            }
            case "event": {
                String name = d.optString("name");
                switch (d.optInt("kind")) {
                    case 1: callAny("NewCustomEvent", sig(t(S, S)), name, d.optString("text")); break;
                    case 2: callAny("NewCustomEvent", sig(t(S, F), t(S, D)), name, d.optDouble("number")); break;
                    default: callAny("NewCustomEvent", sig(t(S)), name); break;
                }
                return ok(null);
            }
            case "progression": {
                String[] names = {"Started", "Completed", "Failed"};
                Object status = enumValue("ByteBrewProgressionType", names[Math.max(0, Math.min(2, d.optInt("status")))]);
                Class<?> P = status.getClass();
                String env = d.optString("environment"), stage = d.optString("stage");
                switch (d.optInt("kind")) {
                    case 1: callAny("NewProgressionEvent", sig(t(P, S, S, S)), status, env, stage, d.optString("text")); break;
                    case 2: callAny("NewProgressionEvent", sig(t(P, S, S, F), t(P, S, S, D)), status, env, stage, d.optDouble("number")); break;
                    default: callAny("NewProgressionEvent", sig(t(P, S, S)), status, env, stage); break;
                }
                return ok(null);
            }
            case "custom_data": {
                String key = d.optString("key");
                switch (d.optInt("kind")) {
                    case 1: callAny("SetCustomData", sig(t(S, S)), key, d.optString("text")); break;
                    case 2: callAny("SetCustomData", sig(t(S, I), t(S, D)), key, d.optDouble("number")); break;
                    case 3: callAny("SetCustomData", sig(t(S, D), t(S, F)), key, d.optDouble("number")); break;
                    default: callAny("SetCustomData", sig(t(S, B)), key, d.optDouble("number") != 0); break;
                }
                return ok(null);
            }
            case "ad": {
                Object type = enumValue("ByteBrewAdType", d.optString("type"));
                Class<?> A = type.getClass();
                String provider = d.optString("provider"), unit = d.optString("unit"), location = d.optString("location");
                double revenue = d.optDouble("revenue", -1);
                if (revenue >= 0) {
                    if (location.isEmpty()) callAny("TrackAdEvent", sig(t(A, S, S, D), t(A, S, S, F)), type, provider, unit, revenue);
                    else callAny("TrackAdEvent", sig(t(A, S, S, S, D), t(A, S, S, S, F)), type, provider, unit, location, revenue);
                } else if (!provider.isEmpty()) {
                    callAny("TrackAdEvent", sig(t(A, S, S, S)), type, location, unit, provider); // adLocation, adID, adProvider
                } else if (!unit.isEmpty()) {
                    callAny("TrackAdEvent", sig(t(A, S, S)), type, location, unit);
                } else {
                    callAny("TrackAdEvent", sig(t(A, S)), type, location);
                }
                return ok(null);
            }
            case "purchase": return purchase(d);
            case "load_remote_configs": {
                final int request = d.optInt("request");
                Class<?> L = sdkClass("RemoteConfigListener");
                if (L == null) return error("RemoteConfigListener is not in this SDK");
                Object proxy = Proxy.newProxyInstance(bb.getClassLoader(), new Class<?>[]{L}, new InvocationHandler() {
                    @Override public Object invoke(Object p, Method m, Object[] a) {
                        if (m.getDeclaringClass() == Object.class) return objectMethod(p, m, a);
                        JSONObject o = new JSONObject();
                        try { o.put("loaded", (a != null && a.length > 0 && Boolean.TRUE.equals(a[0])) ? 1 : 0); } catch (Exception ignored) { }
                        emit("remote_configs", request, o);
                        return null;
                    }
                });
                callAny("LoadRemoteConfigs", sig(t(L)), proxy);
                return ok(null);
            }
            case "has_remote_configs": return ok(callAny("HasRemoteConfigsBeenSet", sig(t())));
            case "remote_config": return ok(String.valueOf(callAny("RetrieveRemoteConfigValue", sig(t(S, S)), d.optString("key"), d.optString("default"))));
            case "user_id": return ok(String.valueOf(callAny("GetUserID", sig(t()))));
            case "stop_tracking": {
                Context c = context();
                if (find("StopTracking", CTX) != null && c != null) callAny("StopTracking", sig(t(CTX)), c);
                else callAny("StopTracking", sig(t()));
                return ok(null);
            }
            case "restart_tracking": {
                Context c = context();
                if (find("RestartTracking", CTX) != null && c != null) callAny("RestartTracking", sig(t(CTX)), c);
                else callAny("RestartTracking", sig(t()));
                return ok(null);
            }
            case "start_push": {
                Context c = context();
                if (c == null) return error("no activity yet");
                callAny("StartPushNotifications", sig(t(CTX)), c);
                return ok(null);
            }
        }
        return error("unknown call " + what);
    }

    private String purchase(JSONObject d) throws Exception {
        String store = d.optString("store"), currency = d.optString("currency"), item = d.optString("item_id"), category = d.optString("category");
        double amount = d.optDouble("amount");
        switch (d.optInt("mode")) {
            case 1:
                callAny("TrackGoogleInAppPurchaseEvent", sig(t(S, S, F, S, S, S, S), t(S, S, D, S, S, S, S)),
                        store, currency, amount, item, category, d.optString("receipt"), d.optString("signature"));
                return ok(null);
            case 2: {
                final int request = d.optInt("request");
                Class<?> L = sdkClass("PurchaseResponseListener");
                if (L == null) return error("PurchaseResponseListener is not in this SDK");
                Object proxy = Proxy.newProxyInstance(L.getClassLoader(), new Class<?>[]{L}, new InvocationHandler() {
                    @Override public Object invoke(Object p, Method m, Object[] a) {
                        if (m.getDeclaringClass() == Object.class) return objectMethod(p, m, a);
                        emit("validation", request, result(a != null && a.length > 0 ? a[0] : null));
                        return null;
                    }
                });
                callAny("ValidateGoogleInAppPurchaseEvent", sig(t(S, S, F, S, S, S, S, L), t(S, S, D, S, S, S, S, L)),
                        store, currency, amount, item, category, d.optString("receipt"), d.optString("signature"), proxy);
                return ok(null);
            }
            default:
                callAny("TrackInAppPurchaseEvent", sig(t(S, S, F, S, S), t(S, S, D, S, S)), store, currency, amount, item, category);
                return ok(null);
        }
    }

    /** ByteBrewPurchaseResult -> {processed, valid, item_id, message, timestamp} */
    private static JSONObject result(Object r) {
        JSONObject o = new JSONObject();
        try {
            o.put("processed", truth(get(r, "isPurchaseProcessed")) ? 1 : 0);
            o.put("valid", truth(get(r, "isPurchaseValid")) ? 1 : 0);
            Object item = get(r, "getItemID"), message = get(r, "getMessage"), time = get(r, "getValidationTime");
            o.put("item_id", item == null ? "" : item.toString());
            o.put("message", message == null ? (r == null ? "no result" : "") : message.toString());
            o.put("timestamp", time == null ? "" : time.toString());
        } catch (Exception ignored) { }
        return o;
    }

    private static Object get(Object o, String method) {
        if (o == null) return null;
        try { return o.getClass().getMethod(method).invoke(o); } catch (Throwable t) { return null; }
    }

    private static boolean truth(Object v) { return Boolean.TRUE.equals(v); }

    private static Object objectMethod(Object proxy, Method m, Object[] a) {
        switch (m.getName()) {
            case "equals": return a != null && a.length == 1 && proxy == a[0];
            case "hashCode": return System.identityHashCode(proxy);
            case "toString": return "GMByteBrew listener";
        }
        return null;
    }
}
