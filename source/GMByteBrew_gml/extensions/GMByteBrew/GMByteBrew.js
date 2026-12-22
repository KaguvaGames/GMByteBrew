// GMByteBrew on HTML5: the same private functions as Android and iOS (see source/spec.gmidl), over ByteBrew's web SDK
// (ByteBrewSDK.js of npm bytebrew-web-sdk). That file is not part of this extension: "init" loads it from the address in
// its data (the option "Web SDK file"), and finds its ByteBrew class when it has loaded.
//
// In the HTML5 build every function of the extension is one of the functions at the end of this file (externalName
// gmbb_js_<name>, written by tools/make_ext_yy.py). Callbacks are queued here and handed to GML by
// __GMByteBrew_invocation_handler, which ExtensionCore's dispatcher calls every frame (extgen's dispatch format).
// The web SDK has custom events, remote configs, the user ID and tracking on/off only: other calls answer an error, and
// the GML side returns ByteBrewStatus.NotSupported for them on HTML5 before they get here.

var GMBB = (function () {
    "use strict";

    var st = {
        listener: null,      // 8 raw bytes of the GML handle (Uint8Array) or null
        queue: [],           // packets on their way to GML: Uint8Array each
        sdk: null,           // ByteBrew's class once its file has loaded
        loading: false,
        started: false,
        tracking: true,      // false after stop_tracking, or when an earlier visit turned tracking off
        pending: [],         // events held while ByteBrew is not initialized (see sendEvent)
        ids: null,           // [game ID, key, build] given to initializeByteBrew
        startedOff: false,   // the start found tracking off: ByteBrew never kept the IDs
        timer: 0
    };
    var START_LIMIT_MS = 20000, POLL_MS = 100, PENDING_MAX = 1000;

    // GameMaker puts a game's Included Files beside this file (html5game/): a plain file name is looked for there
    var here = (typeof document !== "undefined" && document.currentScript && document.currentScript.src)
        ? document.currentScript.src.replace(/[^\/]*$/, "") : "html5game/";
    function address(url) { return /^([a-z][a-z0-9+.-]*:|\/|\.)/i.test(url) ? url : here + url; }

    function str(v) { return (v === undefined || v === null) ? "" : String(v); }
    function ok(value) { return JSON.stringify(value === undefined ? { ok: 1 } : { ok: 1, value: value }); }
    function fail(message) { return JSON.stringify({ ok: 0, error: str(message) }); }
    function warn(text) { if (typeof console !== "undefined") console.warn("GMByteBrew: " + text); }

    // ByteBrew's class: the bundle is a UMD module, so in a page it is a global object holding ByteBrew, or ByteBrew itself
    function findSdk() {
        var w = (typeof window !== "undefined") ? window : {};
        var isSdk = function (o) { return !!o && typeof o.initializeByteBrew === "function"; };
        if (w.ByteBrewSDK && isSdk(w.ByteBrewSDK.ByteBrew)) return w.ByteBrewSDK.ByteBrew;  // bytebrew-web-sdk 1.0.1
        if (isSdk(w.ByteBrew)) return w.ByteBrew;
        var names = Object.keys(w);
        for (var i = 0; i < names.length && i < 100000; i++) {
            if (!/bytebrew/i.test(names[i])) continue;
            var o = w[names[i]];
            if (isSdk(o)) return o;
            if (o && isSdk(o.ByteBrew)) return o.ByteBrew;
            if (o && o.default && isSdk(o.default.ByteBrew)) return o.default.ByteBrew;
        }
        return null;
    }

    // ------------------------------------------------------------------ callbacks to GML (extgen dispatch format)

    var encoder = (typeof TextEncoder !== "undefined") ? new TextEncoder() : null;

    function utf8(s) {
        if (encoder) return encoder.encode(s);
        var b = unescape(encodeURIComponent(s)), out = new Uint8Array(b.length);
        for (var i = 0; i < b.length; i++) out[i] = b.charCodeAt(i);
        return out;
    }

    // One "call" packet: u64 handle, u8 command 1, then the arguments as a GML array value
    function packCall(handle, args) {
        var parts = [], size = 8 + 1 + 1 + 2;
        for (var i = 0; i < args.length; i++) {
            if (typeof args[i] === "string") { var b = utf8(args[i]); parts.push(b); size += 1 + 4 + b.length + 1; }
            else { parts.push(null); size += 1 + 8; }
        }
        var out = new Uint8Array(size), dv = new DataView(out.buffer), p = 0;
        out.set(handle, 0); p += 8;
        dv.setUint8(p, 1); p += 1;                 // command: call
        dv.setUint8(p, 254); p += 1;               // array
        dv.setUint16(p, args.length, true); p += 2;
        for (var j = 0; j < args.length; j++) {
            if (parts[j]) {
                dv.setUint8(p, 11); p += 1;        // buffer_string
                dv.setUint32(p, parts[j].length, true); p += 4;
                out.set(parts[j], p); p += parts[j].length;
                dv.setUint8(p, 0); p += 1;
            } else {
                dv.setUint8(p, 9); p += 1;         // buffer_f64
                dv.setFloat64(p, Number(args[j]), true); p += 8;
            }
        }
        return out;
    }

    function emit(kind, request, data) {
        if (st.listener && st.queue.length < 4096) st.queue.push(packCall(st.listener, [kind, Number(request) || 0, JSON.stringify(data || {})]));
    }

    // ExtensionCore's dispatcher calls this every frame with its async buffer. Returns the bytes written, 0 when nothing
    // is queued. Only what fits is sent; the rest waits for the next frame: asking GML to grow the buffer (a negative
    // return) breaks in the browser, where buffer_read stops at the old used size (found in GMGameAnalytics).
    function invocationHandler(buf, size) {
        if (st.queue.length === 0) return 0;
        size = Math.floor(Number(size));
        var count = 0, need = 3, limit = Math.min(st.queue.length, 65535);
        while (count < limit && need + st.queue[count].length <= size) { need += st.queue[count].length; count++; }
        if (count === 0) return -(3 + st.queue[0].length);
        var bytes = new Uint8Array(buf, 0, size), dv = new DataView(buf), p = 0;
        dv.setUint8(p, 254); p += 1;
        dv.setUint16(p, count, true); p += 2;
        for (var j = 0; j < count; j++) { bytes.set(st.queue[j], p); p += st.queue[j].length; }
        st.queue.splice(0, count);
        return p;
    }

    // ------------------------------------------------------------------ the SDK

    function start(d) {
        if (st.started || st.loading) return fail("init was called already");
        var begin = function () {
            st.loading = false;
            var sdk = findSdk();
            if (!sdk) { emit("start_failed", 0, { message: "ByteBrew's web SDK loaded, but its ByteBrew class was not found" }); return; }
            try {
                sdk.initializeByteBrew(str(d.game_id), str(d.key), str(d.build));
            } catch (e) {
                emit("start_failed", 0, { message: "initializeByteBrew: " + e });
                return;
            }
            // A player who turned tracking off on an earlier visit: ByteBrew does not start, and keeps it off
            // until restartTracking. The game is told, so that bytebrew_restart_tracking still works.
            st.ids = [str(d.game_id), str(d.key), str(d.build)];
            if (trackingCookie() === "false") {
                st.sdk = sdk; st.started = true; st.tracking = false; st.startedOff = true;
                emit("ready", 0, { tracking: 0 });
                return;
            }
            // ByteBrew's start is done when its server answers (isByteBrewInitialized turns true): events sent before
            // that are dropped by the SDK, so the game hears "ready" only then
            var began = Date.now();
            var wait = function () {
                var done = false;
                try { done = !!sdk.isByteBrewInitialized(); } catch (e) { }
                if (done) { st.sdk = sdk; st.started = true; emit("ready", 0, {}); return; }
                if (Date.now() - began >= START_LIMIT_MS) {
                    emit("start_failed", 0, { message: "ByteBrew did not confirm the start in " + (START_LIMIT_MS / 1000) +
                        " s: a wrong game ID or SDK key, no network, or a blocker (the browser's console has ByteBrew's words)" });
                    return;
                }
                setTimeout(wait, POLL_MS);
            };
            wait();
        };
        st.loading = true;
        if (findSdk()) { setTimeout(begin, 0); return ok(); }  // the page loaded it already
        var url = str(d.sdk_url);
        if (url === "") { st.loading = false; return fail("no address of ByteBrew's web SDK"); }
        if (typeof document === "undefined") { st.loading = false; return fail("no document"); }
        var tag = document.createElement("script");
        tag.async = true;
        url = address(url);
        tag.src = url;
        tag.onload = begin;
        tag.onerror = function () { st.loading = false; emit("start_failed", 0, { message: "could not load " + url }); };
        (document.head || document.body || document.documentElement).appendChild(tag);
        return ok();
    }

    // ByteBrew's tracking cookie (bb_tr_on): "false" after stopTracking, also on a later visit
    function trackingCookie() {
        if (typeof document === "undefined" || !document.cookie) return "";
        var m = /(?:^|;\s*)bb_tr_on=([^;]*)/.exec(document.cookie);
        return m ? decodeURIComponent(m[1]) : "";
    }

    function initialized() { try { return !!st.sdk.isByteBrewInitialized(); } catch (e) { return true; } }

    function sendNow(sdk, d) {
        switch (Number(d.kind)) {
            case 1: sdk.newCustomEvent(str(d.name), str(d.text)); break;
            case 2: sdk.newCustomEvent(str(d.name), Number(d.number)); break;
            case 3: sdk.newCustomEvent(str(d.name), d.object || {}); break;
            default: sdk.newCustomEvent(str(d.name)); break;
        }
    }

    // ByteBrew drops events while it is not initialized: after restartTracking, and while it starts a new session when
    // the page comes back after being hidden. Such events wait here and go out once it is initialized again.
    function sendEvent(d) {
        if (initialized() && st.pending.length === 0) { sendNow(st.sdk, d); return; }
        if (st.pending.length >= PENDING_MAX) st.pending.shift();
        st.pending.push(d);
        if (!st.timer) st.timer = setInterval(flush, POLL_MS);
    }
    function flush() {
        if (!st.tracking) { st.pending = []; }
        else if (initialized()) {
            var list = st.pending; st.pending = [];
            for (var i = 0; i < list.length; i++) { try { sendNow(st.sdk, list[i]); } catch (e) { warn("event: " + e); } }
        }
        if (st.pending.length === 0 && st.timer) { clearInterval(st.timer); st.timer = 0; }
    }

    function run(what, d) {
        if (what === "init") return start(d);
        var sdk = st.sdk;
        if (!sdk) return fail("ByteBrew's web SDK is not started");
        switch (what) {
            case "is_initialized":
                return ok(typeof sdk.isByteBrewInitialized === "function" ? (sdk.isByteBrewInitialized() ? 1 : 0) : 1);
            case "event":
                if (!st.tracking) return ok();
                sendEvent(d);
                return ok();
            case "load_remote_configs":
                var request = Number(d.request) || 0, answered = false;
                sdk.loadRemoteConfigs(function () {
                    if (answered) return;
                    answered = true;
                    var loaded = 1;
                    try { if (typeof sdk.hasRemoteConfigsBeenSet === "function") loaded = sdk.hasRemoteConfigsBeenSet() ? 1 : 0; } catch (e) { }
                    emit("remote_configs", request, { loaded: loaded });
                });
                return ok();
            case "has_remote_configs":
                return ok(sdk.hasRemoteConfigsBeenSet() ? 1 : 0);
            case "remote_config":
                var v = sdk.retreiveRemoteConfigValue(str(d.key), str(d["default"]));  // the SDK's own spelling
                return ok((v === undefined || v === null) ? str(d["default"]) : str(v));
            case "user_id":
                return ok(str(sdk.getUserID()));
            case "stop_tracking":
                st.tracking = false;
                st.pending = [];
                sdk.stopTracking();
                return ok();
            case "restart_tracking":
                if (typeof sdk.restartTracking !== "function") return fail("restartTracking is not in this web SDK");
                st.tracking = true;
                sdk.restartTracking();
                // ByteBrew 1.0.1 does not keep the IDs when it starts with tracking off, so its own restart cannot start
                // it: start it here. Events wait for it meanwhile (sendEvent).
                if (st.startedOff && !initialized() && st.ids) { st.startedOff = false; sdk.initializeByteBrew(st.ids[0], st.ids[1], st.ids[2]); }
                return ok();
        }
        return fail(what + " is not in ByteBrew's web SDK");
    }

    return {
        setListener: function (buf) {
            if (st.listener) return 0; // GML registers its listener once per game
            st.listener = new Uint8Array(buf, 0, 8).slice(0);
            return 0;
        },
        call: function (what, data) {
            var d;
            try { d = JSON.parse(str(data) || "{}"); } catch (e) { return fail("unreadable data: " + e); }
            try { return run(str(what), d || {}); }
            catch (e) { warn(what + ": " + e); return fail(str(e)); }
        },
        invocationHandler: invocationHandler
    };
})();

function gmbb_js_bytebrew_sdk_set_listener(buf, len) { return GMBB.setListener(buf, len); }
function gmbb_js_bytebrew_sdk_available() { return 1; }
function gmbb_js_bytebrew_sdk_call(what, data) { return GMBB.call(what, data); }
function gmbb_js_GMByteBrew_invocation_handler(buf, size) { return GMBB.invocationHandler(buf, size); }
