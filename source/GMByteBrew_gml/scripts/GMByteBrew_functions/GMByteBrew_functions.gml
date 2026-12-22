// GMByteBrew_functions: game analytics, remote configs and A/B tests with ByteBrew for GameMaker. Not made or endorsed by
// ByteBrew. Android and iOS use ByteBrew's native SDKs, HTML5 its web SDK (CrazyGames recommends ByteBrew). Windows, macOS
// and Linux have no SDK: every function can be called there, does nothing and answers ByteBrewStatus.NotSupported. The
// pretend mode (script GMByteBrew_pretend) tests a game without an account, on every system.
//
// Nothing is sent before bytebrew_start. Calls made before the SDK is ready wait for it and go out in their order.
// Answers to callbacks always come in a later frame, exactly once.

#macro BYTEBREW_VERSION "1.0.0"

/// What every function gives back, and the code of an answer
enum ByteBrewStatus
{
    Ok = 0,
    NotSupported = -1,       // no SDK on this system, or the call is not in the SDK of this system (HTML5 has events and remote configs only)
    NotStarted = -2,         // call bytebrew_start first
    InvalidArgument = -3,    // bytebrew_get_last_error says which one
    NoSdk = -4,              // ByteBrew's SDK file is not in this build (see the guide)
    SdkError = -5,           // bytebrew_get_last_error has the SDK's words
    NoKeys = -6,             // no game ID or SDK key for this system
    AlreadyStarted = -7,
    Timeout = -8,            // no answer in time
    TrackingStopped = -9     // bytebrew_stop_tracking was called: nothing is sent
}

enum ByteBrewAdType { Interstitial = 0, Reward = 1, Banner = 2 }
enum ByteBrewProgression { Started = 0, Completed = 1, Failed = 2 }

#macro __BYTEBREW_WAITING 500           // calls that wait for the SDK
#macro __BYTEBREW_CONFIG_DELAY 1.5      // seconds between the SDK's start and the first remote config request (ByteBrew's advice)

// ------------------------------------------------------------------------------------------------------ private state

/// @ignore
function __bytebrew_state()
{
    static _s = { ticking: false, listening: false, last_error: "", pretend: undefined };
    if (_s[$ "started"] == undefined) __bytebrew_clear(_s);
    return _s;
}

/// @ignore As if bytebrew_start was never called
function __bytebrew_clear(_s)
{
    _s.started = false;          // bytebrew_start was called
    _s.ready = false;            // the SDK said it runs
    _s.ready_at = 0;             // current_time of that
    _s.start_callback = undefined;
    _s.tracking = true;
    _s.waiting = [];             // calls made before the SDK was ready: { name, data }
    _s.queue = [];               // answers on their way: { target, value }
    _s.next_request = 1;
    _s.configs = [];             // waiting for remote configs: { callback, limit }
    _s.configs_request = 0;      // the request out at the SDK, 0 = none
    _s.configs_planned = false;  // a request waits for the SDK or for __BYTEBREW_CONFIG_DELAY
    _s.configs_loaded = false;
    _s.validations = {};         // request -> { callback, limit }
}

/// @ignore "android", "ios", "web" or "" (no SDK on this system)
function __bytebrew_platform()
{
    if (os_browser != browser_not_a_browser) return "web";
    if (os_type == os_android) return "android";
    if (os_type == os_ios) return "ios";
    return "";
}

/// @ignore Is the extension's native or web part in this build?
function __bytebrew_native()
{
    static _native = __bytebrew_platform() != "" && extension_exists("GMByteBrew");
    return _native;
}

/// @ignore
function __bytebrew_can() { return __bytebrew_native() || !is_undefined(__bytebrew_state().pretend); }

/// @ignore Is this call in the SDK of this system? The web SDK has custom events, remote configs, the user ID and tracking.
function __bytebrew_has(_call)
{
    if (!is_undefined(__bytebrew_state().pretend) && !__bytebrew_native()) return true; // the pretend mode on a desktop: every call
    if (__bytebrew_platform() != "web") return true;
    return !array_contains(["progression", "custom_data", "ad", "purchase", "start_push"], _call);
}

/// @ignore
function __bytebrew_option(_name)
{
    if (!extension_exists("GMByteBrew")) return "";
    var _v = extension_get_option_value("GMByteBrew", _name);
    return is_undefined(_v) ? "" : string(_v);
}

/// @ignore Remembers and logs what went wrong
function __bytebrew_fail(_status, _text)
{
    __bytebrew_state().last_error = _text;
    show_debug_message("GMByteBrew: " + _text);
    return _status;
}

/// @ignore
function __bytebrew_text(_v) { return is_string(_v) && string_trim(_v) != ""; }

/// @ignore
function __bytebrew_number(_v) { return is_numeric(_v) && !is_nan(_v) && !is_infinity(_v); }

/// @ignore "" or what is wrong: every name of the struct must be in _names, so that a typing mistake does not stay hidden
function __bytebrew_check_names(_struct, _names)
{
    if (!is_struct(_struct)) return "a struct is needed";
    var _got = struct_get_names(_struct);
    for (var _i = 0; _i < array_length(_got); _i++) if (!array_contains(_names, _got[_i])) return $"there is no field '{_got[_i]}'";
    return "";
}

/// @ignore "" or the first field that should be a text and is not
function __bytebrew_check_texts(_struct, _names)
{
    for (var _i = 0; _i < array_length(_names); _i++)
    {
        var _v = _struct[$ _names[_i]];
        if (!is_undefined(_v) && !is_string(_v)) return $"'{_names[_i]}' must be a text";
    }
    return "";
}

/// @ignore ByteBrew drops an event whose name, keys or values hold a space, a dot or a colon; ; and = would break "key=value;"
function __bytebrew_clean_word(_v)
{
    if (!is_string(_v) || _v == "" || string_length(_v) > 128) return false;
    var _bad = [" ", ".", ":", ";", "=", "\n", "\r", "\t"];
    for (var _i = 0; _i < array_length(_bad); _i++) if (string_pos(_bad[_i], _v) > 0) return false;
    return true;
}

/// @ignore
function __bytebrew_callback_ok(_callback) { return is_undefined(_callback) || is_callable(_callback); }

/// @ignore Starts the work that needs time. Once per game.
function __bytebrew_wake()
{
    var _s = __bytebrew_state();
    if (!_s.ticking)
    {
        _s.ticking = true;
        time_source_start(time_source_create(time_source_global, 1, time_source_units_frames, __bytebrew_tick, [], -1));
    }
    if (__bytebrew_native() && !_s.listening)
    {
        _s.listening = true;
        __bytebrew_sdk_set_listener(function(_kind, _request, _json) { if (is_undefined(__bytebrew_state().pretend)) __bytebrew_receive(_kind, _request, _json); });
    }
}

/// @ignore Gives `_callback` its answer in a later frame
function __bytebrew_later(_callback, _value)
{
    if (is_undefined(_callback)) return;
    __bytebrew_wake();
    array_push(__bytebrew_state().queue, { target: _callback, value: _value });
}

/// @ignore
function __bytebrew_result(_code, _message, _extra = undefined)
{
    var _r = { success: _code == ByteBrewStatus.Ok, code: _code, code_name: bytebrew_status_name(_code), message: _message, pretend: bytebrew_is_pretending() };
    if (is_struct(_extra))
    {
        var _names = struct_get_names(_extra);
        for (var _i = 0; _i < array_length(_names); _i++) _r[$ _names[_i]] = _extra[$ _names[_i]];
    }
    return _r;
}

/// @ignore
function __bytebrew_tick()
{
    var _s = __bytebrew_state();
    if (!is_undefined(_s.pretend)) __bytebrew_pretend_tick();

    // remote configs: the request waits ByteBrew's advised time after the start; callers wait until their limit
    if (_s.configs_planned && _s.ready && current_time >= _s.ready_at + __BYTEBREW_CONFIG_DELAY * 1000) __bytebrew_ask_configs();
    for (var _i = array_length(_s.configs) - 1; _i >= 0; _i--)
    {
        if (current_time < _s.configs[_i].limit) continue;
        var _w = _s.configs[_i];
        array_delete(_s.configs, _i, 1);
        __bytebrew_later(_w.callback, __bytebrew_result(ByteBrewStatus.Timeout, "ByteBrew did not send the remote configs in time", { loaded: false }));
    }
    if (array_length(_s.configs) == 0 && !_s.configs_planned) _s.configs_request = 0;
    var _keys = struct_get_names(_s.validations);
    for (var _i = 0; _i < array_length(_keys); _i++)
    {
        var _v = _s.validations[$ _keys[_i]];
        if (current_time < _v.limit) continue;
        struct_remove(_s.validations, _keys[_i]);
        __bytebrew_later(_v.callback, __bytebrew_validation(ByteBrewStatus.Timeout, "ByteBrew did not check the purchase in time", {}));
    }

    // only the answers that are here now: a callback may cause new ones
    repeat (array_length(_s.queue))
    {
        if (array_length(_s.queue) == 0) break;
        var _e = _s.queue[0];
        array_delete(_s.queue, 0, 1);
        var _f = _e.target;
        _f(_e.value);
    }
}

/// @ignore Everything the SDK or the pretend mode has to say comes in here
function __bytebrew_receive(_kind, _request, _json)
{
    var _s = __bytebrew_state();
    var _d = {};
    try { _d = json_parse(_json); } catch (_e) { __bytebrew_fail(ByteBrewStatus.SdkError, $"unreadable answer of the kind {_kind}"); }
    if (!is_struct(_d)) _d = {};
    switch (_kind)
    {
        case "ready":
            if (!_s.started || _s.ready) break;
            _s.ready = true;
            _s.ready_at = current_time;
            if (real(_d[$ "tracking"] ?? 1) == 0) _s.tracking = false; // HTML5: the player turned tracking off on an earlier visit
            __bytebrew_later(_s.start_callback, __bytebrew_result(ByteBrewStatus.Ok, ""));
            _s.start_callback = undefined;
            var _waiting = _s.waiting;
            _s.waiting = [];
            for (var _i = 0; _i < array_length(_waiting); _i++) __bytebrew_do(_waiting[_i].name, _waiting[_i].data);
            break;
        case "start_failed":
            if (!_s.started || _s.ready) break;
            var _message = string(_d[$ "message"] ?? "ByteBrew's SDK did not start");
            __bytebrew_fail(ByteBrewStatus.SdkError, _message);
            var _callback = _s.start_callback;
            var _configs = _s.configs;
            var _validations = _s.validations;
            var _pretend = _s.pretend;
            __bytebrew_clear(_s); // bytebrew_start may be called again
            _s.pretend = _pretend;
            __bytebrew_later(_callback, __bytebrew_result(ByteBrewStatus.SdkError, _message));
            for (var _i = 0; _i < array_length(_configs); _i++) __bytebrew_later(_configs[_i].callback, __bytebrew_result(ByteBrewStatus.SdkError, _message, { loaded: false }));
            var _keys = struct_get_names(_validations);
            for (var _i = 0; _i < array_length(_keys); _i++) __bytebrew_later(_validations[$ _keys[_i]].callback, __bytebrew_validation(ByteBrewStatus.SdkError, _message, {}));
            break;
        case "remote_configs":
            if (_request != _s.configs_request) break; // an answer that came after its time limit
            _s.configs_request = 0;
            var _loaded = real(_d[$ "loaded"] ?? 0) > 0;
            if (_loaded) _s.configs_loaded = true;
            var _waiters = _s.configs;
            _s.configs = [];
            var _code = _loaded ? ByteBrewStatus.Ok : ByteBrewStatus.SdkError;
            for (var _i = 0; _i < array_length(_waiters); _i++) __bytebrew_later(_waiters[_i].callback, __bytebrew_result(_code, _loaded ? "" : "ByteBrew sent no remote configs", { loaded: _loaded }));
            break;
        case "validation":
            var _key = string(_request);
            var _v = _s.validations[$ _key];
            if (is_undefined(_v)) break;
            struct_remove(_s.validations, _key);
            var _processed = real(_d[$ "processed"] ?? 0) > 0;
            __bytebrew_later(_v.callback, __bytebrew_validation(_processed ? ByteBrewStatus.Ok : ByteBrewStatus.SdkError, string(_d[$ "message"] ?? ""), _d));
            break;
    }
}

/// @ignore The answer of a purchase check
function __bytebrew_validation(_code, _message, _d)
{
    return __bytebrew_result(_code, _message, {
        processed: real(_d[$ "processed"] ?? 0) > 0,
        valid: real(_d[$ "valid"] ?? 0) > 0,
        item_id: string(_d[$ "item_id"] ?? ""),
        timestamp: string(_d[$ "timestamp"] ?? "")
    });
}

// ------------------------------------------------------------------------------------------------ calls to the SDK

/// @ignore One call, real or pretended. Returns the SDK's answer: { ok, value, error }
function __bytebrew_call(_name, _data)
{
    var _s = __bytebrew_state();
    if (!is_undefined(_s.pretend)) return __bytebrew_pretend_call(_name, _data);
    var _answer = undefined;
    try { _answer = json_parse(__bytebrew_sdk_call(_name, json_stringify(_data))); } catch (_e) { }
    if (!is_struct(_answer)) _answer = { ok: 0, error: "unreadable answer" };
    return _answer;
}

/// @ignore A call that answers only ok or not
function __bytebrew_do(_name, _data)
{
    var _a = __bytebrew_call(_name, _data);
    return (real(_a[$ "ok"] ?? 0) > 0) ? ByteBrewStatus.Ok : __bytebrew_fail(ByteBrewStatus.SdkError, $"{_name}: {_a[$ "error"] ?? ""}");
}

/// @ignore A value of the SDK, or _otherwise before it runs or when it fails
function __bytebrew_value(_name, _data, _otherwise)
{
    var _s = __bytebrew_state();
    if (!__bytebrew_can() || !_s.ready || !__bytebrew_has(_name)) return _otherwise;
    var _a = __bytebrew_call(_name, _data);
    if (real(_a[$ "ok"] ?? 0) > 0) return _a[$ "value"] ?? _otherwise;
    __bytebrew_fail(ByteBrewStatus.SdkError, $"{_name}: {_a[$ "error"] ?? ""}");
    return _otherwise;
}

/// @ignore May this be sent? NotSupported, NotStarted, TrackingStopped or Ok
function __bytebrew_may_send(_function, _call)
{
    var _s = __bytebrew_state();
    if (!__bytebrew_can()) return ByteBrewStatus.NotSupported;
    if (!__bytebrew_has(_call)) return __bytebrew_fail(ByteBrewStatus.NotSupported, $"{_function}: ByteBrew's web SDK has no such call");
    if (!_s.started) return __bytebrew_fail(ByteBrewStatus.NotStarted, $"{_function}: call bytebrew_start first");
    if (!_s.tracking) return ByteBrewStatus.TrackingStopped;
    return ByteBrewStatus.Ok;
}

/// @ignore For everything that sends data: after the checks of __bytebrew_may_send, now or when the SDK is ready
function __bytebrew_send(_function, _name, _data)
{
    var _s = __bytebrew_state();
    var _status = __bytebrew_may_send(_function, _name);
    if (_status != ByteBrewStatus.Ok) return _status;
    if (_s.ready) return __bytebrew_do(_name, _data);
    if (array_length(_s.waiting) >= __BYTEBREW_WAITING) return __bytebrew_fail(ByteBrewStatus.SdkError, $"{_function}: too many calls wait for the SDK");
    array_push(_s.waiting, { name: _name, data: _data });
    return ByteBrewStatus.Ok;
}

/// @ignore Sends the one remote config request for everybody who waits
function __bytebrew_ask_configs()
{
    var _s = __bytebrew_state();
    _s.configs_planned = false;
    var _request = _s.next_request++;
    _s.configs_request = _request;
    if (__bytebrew_do("load_remote_configs", { request: _request }) == ByteBrewStatus.Ok) return;
    _s.configs_request = 0;
    var _waiters = _s.configs;
    _s.configs = [];
    for (var _i = 0; _i < array_length(_waiters); _i++) __bytebrew_later(_waiters[_i].callback, __bytebrew_result(ByteBrewStatus.SdkError, _s.last_error, { loaded: false }));
}

// ---------------------------------------------------------------------------------------------------- the functions

/// @desc Is ByteBrew's SDK on this system (Android, iOS, HTML5)? False on Windows, macOS and Linux, also in the pretend mode.
function bytebrew_is_supported() { return __bytebrew_native(); }

/// @desc Is ByteBrew's SDK file in this build? Android and iOS: the .aar / framework (see the guide). HTML5: true, its file loads at the start.
function bytebrew_is_sdk_in_build() { return __bytebrew_native() && __bytebrew_sdk_available() > 0; }

/// @desc The version of this extension
function bytebrew_get_version() { return BYTEBREW_VERSION; }

/// @desc What went wrong last, in words
function bytebrew_get_last_error() { return __bytebrew_state().last_error; }

/// @desc The name of a ByteBrewStatus, for logs
function bytebrew_status_name(_code)
{
    switch (_code)
    {
        case ByteBrewStatus.Ok: return "Ok";
        case ByteBrewStatus.NotSupported: return "NotSupported";
        case ByteBrewStatus.NotStarted: return "NotStarted";
        case ByteBrewStatus.InvalidArgument: return "InvalidArgument";
        case ByteBrewStatus.NoSdk: return "NoSdk";
        case ByteBrewStatus.SdkError: return "SdkError";
        case ByteBrewStatus.NoKeys: return "NoKeys";
        case ByteBrewStatus.AlreadyStarted: return "AlreadyStarted";
        case ByteBrewStatus.Timeout: return "Timeout";
        case ByteBrewStatus.TrackingStopped: return "TrackingStopped";
    }
    return "Unknown";
}

/// @desc Starts ByteBrew. Call it once, after the player agreed to analytics where the law asks for it: ByteBrew's SDK has
///   no consent switch of its own, and it sends the session start at once.
/// @param {Struct} [_options] All may be left out:
///   game_id, sdk_key   ByteBrew's IDs; default: the extension's options of this system
///   build_version      the game's version that ByteBrew shows; default: GM_version
///   sdk_url            HTML5: where ByteBrew's web SDK is loaded from; default: the option "Web SDK file"
/// @param {Function} [_callback] callback(result) once: { success, code, code_name, message, pretend }
/// @returns {Real} ByteBrewStatus
function bytebrew_start(_options = {}, _callback = undefined)
{
    var _s = __bytebrew_state();
    var _wrong = __bytebrew_check_names(_options, ["game_id", "sdk_key", "build_version", "sdk_url"]);
    if (_wrong == "") _wrong = __bytebrew_check_texts(_options, ["game_id", "sdk_key", "build_version", "sdk_url"]);
    if (_wrong == "" && !__bytebrew_callback_ok(_callback)) _wrong = "the callback must be a function";
    if (_wrong != "") return __bytebrew_fail(ByteBrewStatus.InvalidArgument, "bytebrew_start: " + _wrong);
    if (!__bytebrew_can()) return ByteBrewStatus.NotSupported;
    if (_s.started) return __bytebrew_fail(ByteBrewStatus.AlreadyStarted, "bytebrew_start: it was called already");

    var _platform = __bytebrew_platform();
    var _suffix = "Web";
    if (_platform == "android") _suffix = "Android";
    if (_platform == "ios") _suffix = "IOS";
    var _config = {
        game_id: _options[$ "game_id"] ?? __bytebrew_option("GameId" + _suffix),
        key: _options[$ "sdk_key"] ?? __bytebrew_option("Key" + _suffix),
        engine: "GameMaker " + GM_runtime_version,
        build: _options[$ "build_version"] ?? GM_version,
        sdk_url: _options[$ "sdk_url"] ?? __bytebrew_option("WebSdkUrl")
    };
    var _pretending = !is_undefined(_s.pretend);
    if (!_pretending)
    {
        if (string_trim(_config.game_id) == "" || string_trim(_config.key) == "")
            return __bytebrew_fail(ByteBrewStatus.NoKeys, $"bytebrew_start: no game ID or SDK key for {_suffix} (the extension's options, or game_id and sdk_key)");
        if (__bytebrew_sdk_available() <= 0)
            return __bytebrew_fail(ByteBrewStatus.NoSdk, "bytebrew_start: ByteBrew's SDK is not in this build (see the guide)");
    }
    __bytebrew_wake();
    _s.started = true;
    _s.start_callback = _callback;
    var _status = __bytebrew_do("init", _config);
    if (_status != ByteBrewStatus.Ok)
    {
        var _pretend = _s.pretend;
        __bytebrew_clear(_s);
        _s.pretend = _pretend;
        return _status;
    }
    return ByteBrewStatus.Ok;
}

/// @desc Has the SDK started? (HTML5: its file has loaded.) Calls made before wait for it.
function bytebrew_is_started() { return __bytebrew_state().ready; }

/// @desc A custom event, such as "level_done" or "shop_opened"
/// @param {String} _name No spaces, dots or colons (ByteBrew drops such events)
/// @param {Any} [_value] Left out, a text, a number, or a struct of keys and values ({ weapon: "bow", level: 3 }). A struct
///   becomes ByteBrew's "weapon=bow;level=3;" on Android and iOS; keys and text values follow the same rule as the name,
///   numbers must be whole (a fraction would need a dot), true / false become "true" / "false".
/// @returns {Real} ByteBrewStatus
function bytebrew_send_event(_name, _value = undefined)
{
    if (!__bytebrew_clean_word(_name)) return __bytebrew_fail(ByteBrewStatus.InvalidArgument, "bytebrew_send_event: the name must be a text of 1 to 128 letters without spaces, dots or colons");
    var _data = { name: _name, kind: 0 };
    if (is_string(_value)) { _data.kind = 1; _data.text = _value; }
    else if (is_bool(_value)) return __bytebrew_fail(ByteBrewStatus.InvalidArgument, "bytebrew_send_event: the value is a text, a number or a struct, not true or false");
    else if (__bytebrew_number(_value)) { _data.kind = 2; _data.number = _value; }
    else if (is_struct(_value))
    {
        var _keys = struct_get_names(_value);
        array_sort(_keys, true);
        if (array_length(_keys) == 0) return __bytebrew_fail(ByteBrewStatus.InvalidArgument, "bytebrew_send_event: the struct is empty");
        var _text = "";
        var _object = {};
        for (var _i = 0; _i < array_length(_keys); _i++)
        {
            var _k = _keys[_i];
            var _v = _value[$ _k];
            if (!__bytebrew_clean_word(_k)) return __bytebrew_fail(ByteBrewStatus.InvalidArgument, $"bytebrew_send_event: the key '{_k}' has a space, a dot, a colon, ; or =");
            if (is_bool(_v)) _v = _v ? "true" : "false";
            else if (__bytebrew_number(_v))
            {
                if (_v != floor(_v)) return __bytebrew_fail(ByteBrewStatus.InvalidArgument, $"bytebrew_send_event: the value of '{_k}' has a fraction, and ByteBrew takes no dots: round it, or send it as the event's own value");
                _v = string(int64(_v));
            }
            if (!is_string(_v) || !__bytebrew_clean_word(_v))
                return __bytebrew_fail(ByteBrewStatus.InvalidArgument, $"bytebrew_send_event: the value of '{_k}' must be a number, true / false, or a text without spaces, dots, colons, ; or =");
            _text += $"{_k}={_v};";
            _object[$ _k] = _value[$ _k];
        }
        if (__bytebrew_platform() == "web") { _data.kind = 3; _data.object = _object; }
        else { _data.kind = 1; _data.text = _text; }
    }
    else if (!is_undefined(_value)) return __bytebrew_fail(ByteBrewStatus.InvalidArgument, "bytebrew_send_event: the value is a text, a number or a struct");
    return __bytebrew_send("bytebrew_send_event", "event", _data);
}

/// @desc A step of the player's progress (Android and iOS)
/// @param {Real} _status ByteBrewProgression.Started, Completed or Failed
/// @param {String} _environment such as "Tutorial" or "Level"
/// @param {String} _stage such as "1-1"
/// @param {Any} [_value] a text or a number
/// @returns {Real} ByteBrewStatus
function bytebrew_send_progression(_status, _environment, _stage, _value = undefined)
{
    if (!is_numeric(_status) || _status < 0 || _status > 2 || _status != floor(_status)) return __bytebrew_fail(ByteBrewStatus.InvalidArgument, "bytebrew_send_progression: the status must be a ByteBrewProgression");
    if (!__bytebrew_clean_word(_environment) || !__bytebrew_clean_word(_stage)) return __bytebrew_fail(ByteBrewStatus.InvalidArgument, "bytebrew_send_progression: environment and stage must be texts without spaces, dots or colons");
    var _data = { status: _status, environment: _environment, stage: _stage, kind: 0 };
    if (is_string(_value)) { _data.kind = 1; _data.text = _value; }
    else if (__bytebrew_number(_value) && !is_bool(_value)) { _data.kind = 2; _data.number = _value; }
    else if (!is_undefined(_value)) return __bytebrew_fail(ByteBrewStatus.InvalidArgument, "bytebrew_send_progression: the value is a text or a number");
    return __bytebrew_send("bytebrew_send_progression", "progression", _data);
}

/// @desc A fact about the player that ByteBrew keeps with every event, such as { "vip", true } (Android and iOS)
/// @param {String} _key
/// @param {Any} _value a text, a whole number, a number, or true / false
/// @returns {Real} ByteBrewStatus
function bytebrew_set_custom_data(_key, _value)
{
    if (!__bytebrew_clean_word(_key)) return __bytebrew_fail(ByteBrewStatus.InvalidArgument, "bytebrew_set_custom_data: the key must be a text without spaces, dots or colons");
    var _data = { key: _key };
    if (is_string(_value)) { _data.kind = 1; _data.text = _value; }
    else if (is_bool(_value)) { _data.kind = 4; _data.number = _value ? 1 : 0; }
    else if (__bytebrew_number(_value)) { _data.kind = (_value == floor(_value) && abs(_value) < 2147483648) ? 2 : 3; _data.number = _value; }
    else return __bytebrew_fail(ByteBrewStatus.InvalidArgument, "bytebrew_set_custom_data: the value is a text, a number or true / false");
    return __bytebrew_send("bytebrew_set_custom_data", "custom_data", _data);
}

/// @desc An ad that the player saw (Android and iOS). ByteBrew needs the revenue for its pLTV and pROAS.
/// @param {Real} _type ByteBrewAdType.Interstitial, Reward or Banner
/// @param {Struct} [_ad] All may be left out: provider ("AdMob"), unit (the ad unit's name), location ("level_end"),
///   revenue (in US dollars, as the ad network reports it)
/// @returns {Real} ByteBrewStatus
function bytebrew_send_ad_event(_type, _ad = {})
{
    if (!is_numeric(_type) || _type < 0 || _type > 2 || _type != floor(_type)) return __bytebrew_fail(ByteBrewStatus.InvalidArgument, "bytebrew_send_ad_event: the type must be a ByteBrewAdType");
    var _wrong = __bytebrew_check_names(_ad, ["provider", "unit", "location", "revenue"]);
    if (_wrong != "") return __bytebrew_fail(ByteBrewStatus.InvalidArgument, "bytebrew_send_ad_event: " + _wrong);
    if (_wrong == "") _wrong = __bytebrew_check_texts(_ad, ["provider", "unit", "location"]);
    var _revenue = _ad[$ "revenue"] ?? -1;
    if (_wrong == "" && (!__bytebrew_number(_revenue) || is_bool(_revenue) || (_revenue < 0 && !is_undefined(_ad[$ "revenue"])))) _wrong = "'revenue' must be a number of 0 or more";
    if (_wrong == "" && _revenue >= 0 && (_ad[$ "provider"] ?? "") == "") _wrong = "a revenue needs the 'provider'";
    if (_wrong != "") return __bytebrew_fail(ByteBrewStatus.InvalidArgument, "bytebrew_send_ad_event: " + _wrong);
    var _names = ["Interstitial", "Reward", "Banner"];
    return __bytebrew_send("bytebrew_send_ad_event", "ad", { type: _names[_type], provider: _ad[$ "provider"] ?? "", unit: _ad[$ "unit"] ?? "",
        location: _ad[$ "location"] ?? "", revenue: _revenue });
}

/// @desc A purchase (Android and iOS). With a receipt ByteBrew can check it; with a callback too, you get its answer.
///   Send each purchase once: with a check, or without, never both (ByteBrew would count it twice).
/// @param {Struct} _purchase
///   item_id, currency ("USD"), amount (the price paid)    needed
///   category                                             such as "Currencies"; default "Purchase"
///   store                                                default "Google Play Store" / "Apple App Store"
///   receipt                                              Android: the purchase's JSON; iOS: the app receipt (Base64)
///   signature                                            Android, with the receipt
/// @param {Function} [_callback] With a receipt: ByteBrew checks it, callback(result) once:
///   { success, code, code_name, message, valid, processed, item_id, timestamp, pretend }
/// @param {Real} [_seconds] How long to wait for the check. Default 30
/// @returns {Real} ByteBrewStatus
function bytebrew_send_purchase(_purchase, _callback = undefined, _seconds = 30)
{
    var _fields = ["item_id", "currency", "amount", "category", "store", "receipt", "signature"];
    var _wrong = __bytebrew_check_names(_purchase, _fields);
    if (_wrong != "") return __bytebrew_fail(ByteBrewStatus.InvalidArgument, "bytebrew_send_purchase: " + _wrong);
    if (_wrong == "") _wrong = __bytebrew_check_texts(_purchase, ["item_id", "currency", "category", "store", "receipt", "signature"]);
    if (_wrong == "" && !__bytebrew_text(_purchase[$ "item_id"])) _wrong = "'item_id' is needed";
    if (_wrong == "")
    {
        var _c = _purchase[$ "currency"] ?? "";
        if (string_length(_c) != 3 || string_upper(_c) != _c || string_letters(_c) != _c) _wrong = "'currency' must be 3 capital letters, such as USD";
    }
    var _amount = _purchase[$ "amount"];
    if (_wrong == "" && (!__bytebrew_number(_amount) || is_bool(_amount) || _amount < 0)) _wrong = "'amount' must be a number of 0 or more";
    var _receipt = _purchase[$ "receipt"] ?? "";
    if (_wrong == "" && !__bytebrew_callback_ok(_callback)) _wrong = "the callback must be a function";
    if (_wrong == "" && !is_undefined(_callback) && _receipt == "") _wrong = "a check needs the 'receipt'";
    if (_wrong == "" && __bytebrew_platform() == "android" && _receipt != "" && (_purchase[$ "signature"] ?? "") == "") _wrong = "an Android receipt needs its 'signature'";
    if (_wrong == "" && (!__bytebrew_number(_seconds) || _seconds <= 0)) _wrong = "the seconds must be more than 0";
    if (_wrong != "") return __bytebrew_fail(ByteBrewStatus.InvalidArgument, "bytebrew_send_purchase: " + _wrong);

    var _s = __bytebrew_state();
    var _store = _purchase[$ "store"] ?? ((__bytebrew_platform() == "ios") ? "Apple App Store" : "Google Play Store");
    var _data = { store: _store, currency: _purchase.currency, amount: _amount, item_id: _purchase.item_id, category: _purchase[$ "category"] ?? "Purchase",
        receipt: _receipt, signature: _purchase[$ "signature"] ?? "", mode: (_receipt == "") ? 0 : (is_undefined(_callback) ? 1 : 2), request: 0 };
    if (_data.mode == 2)
    {
        var _status = __bytebrew_may_send("bytebrew_send_purchase", "purchase");
        if (_status != ByteBrewStatus.Ok) return _status;
        _data.request = _s.next_request++;
        _s.validations[$ string(_data.request)] = { callback: _callback, limit: current_time + _seconds * 1000 };
        __bytebrew_wake();
    }
    var _result = __bytebrew_send("bytebrew_send_purchase", "purchase", _data);
    if (_result != ByteBrewStatus.Ok && _data.mode == 2) struct_remove(_s.validations, string(_data.request));
    return _result;
}

/// @desc Asks ByteBrew for the remote configs and the A/B tests of this player. The answer comes once. Calls while one
///   request is out join it; the first request waits until 1.5 seconds after the SDK's start, as ByteBrew advises.
///   Ask at the start of a game or a level, never every frame.
/// @param {Function} _callback callback(result) once: { success, code, code_name, message, loaded, pretend }
/// @param {Real} [_seconds] How long to wait. Default 15
/// @returns {Real} ByteBrewStatus
function bytebrew_load_remote_configs(_callback, _seconds = 15)
{
    if (!is_callable(_callback)) return __bytebrew_fail(ByteBrewStatus.InvalidArgument, "bytebrew_load_remote_configs: the callback must be a function");
    if (!__bytebrew_number(_seconds) || _seconds <= 0) return __bytebrew_fail(ByteBrewStatus.InvalidArgument, "bytebrew_load_remote_configs: the seconds must be more than 0");
    var _s = __bytebrew_state();
    var _status = __bytebrew_may_send("bytebrew_load_remote_configs", "load_remote_configs");
    if (_status != ByteBrewStatus.Ok) return _status;
    __bytebrew_wake();
    array_push(_s.configs, { callback: _callback, limit: current_time + _seconds * 1000 });
    if (_s.configs_request == 0 && !_s.configs_planned)
    {
        if (_s.ready && current_time >= _s.ready_at + __BYTEBREW_CONFIG_DELAY * 1000) __bytebrew_ask_configs();
        else _s.configs_planned = true;
    }
    return ByteBrewStatus.Ok;
}

/// @desc Have the remote configs come?
function bytebrew_has_remote_configs()
{
    var _s = __bytebrew_state();
    return _s.configs_loaded && real(__bytebrew_value("has_remote_configs", {}, 0)) > 0;
}

/// @desc The value of a remote config or A/B test, as a text. Before the configs came, for players in a test's control
///   group, and on systems without the SDK: the default.
/// @param {String} _key
/// @param {String} _default
function bytebrew_get_remote_config(_key, _default)
{
    if (!is_string(_key) || !is_string(_default)) { __bytebrew_fail(ByteBrewStatus.InvalidArgument, "bytebrew_get_remote_config: the key and the default must be texts"); return is_string(_default) ? _default : ""; }
    if (!__bytebrew_state().configs_loaded) return _default;
    var _data = { key: _key };
    _data[$ "default"] = _default; // "default" is a word of GML
    return string(__bytebrew_value("remote_config", _data, _default));
}

/// @desc ByteBrew's ID of this player, "" before the start
function bytebrew_get_user_id() { return string(__bytebrew_value("user_id", {}, "")); }

/// @desc Stops sending anything, for a player who said no. Until bytebrew_restart_tracking; ByteBrew remembers it.
/// @returns {Real} ByteBrewStatus
function bytebrew_stop_tracking()
{
    var _s = __bytebrew_state();
    if (!__bytebrew_can()) return ByteBrewStatus.NotSupported;
    if (!_s.started) return __bytebrew_fail(ByteBrewStatus.NotStarted, "bytebrew_stop_tracking: call bytebrew_start first");
    _s.tracking = false;
    _s.waiting = [];
    return _s.ready ? __bytebrew_do("stop_tracking", {}) : ByteBrewStatus.Ok;
}

/// @desc Sends again after bytebrew_stop_tracking
/// @returns {Real} ByteBrewStatus
function bytebrew_restart_tracking()
{
    var _s = __bytebrew_state();
    if (!__bytebrew_can()) return ByteBrewStatus.NotSupported;
    if (!_s.started) return __bytebrew_fail(ByteBrewStatus.NotStarted, "bytebrew_restart_tracking: call bytebrew_start first");
    _s.tracking = true;
    return _s.ready ? __bytebrew_do("restart_tracking", {}) : ByteBrewStatus.Ok;
}

/// @desc Is anything sent? False after bytebrew_stop_tracking
function bytebrew_is_tracking() { return __bytebrew_state().tracking; }

/// @desc ByteBrew's push notifications (Android and iOS; see the guide for what the build needs)
/// @returns {Real} ByteBrewStatus
function bytebrew_start_push() { return __bytebrew_send("bytebrew_start_push", "start_push", {}); }
