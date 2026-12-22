// GMByteBrew_pretend: a test without a ByteBrew account, on every system. ByteBrew's SDK is never touched and nothing is
// sent. Every call is kept in a list that your test can read, and the answers are made up. It is off until you turn it on.
// Never ship a game that turns it on: `pretend: true` in each answer tells you.

/// @desc Turns the pretend mode on or off. Both start from the beginning, as if bytebrew_start was never called.
/// @param {Bool} _on
/// @returns {Bool} false: the real SDK runs already, it is too late in this run of the game
function bytebrew_pretend_enable(_on)
{
    var _s = __bytebrew_state();
    if (is_undefined(_s.pretend))
    {
        if (!_on) return true;
        if (_s.started) { __bytebrew_fail(ByteBrewStatus.AlreadyStarted, "bytebrew_pretend_enable: call it before bytebrew_start"); return false; }
    }
    __bytebrew_clear(_s);
    _s.pretend = _on ? {
        calls: [],
        events: [],                 // { at, kind, request, json }: what the pretended SDK says later
        remote_configs: { pretend_config: "on" },
        configs_answer: true,       // does the pretended ByteBrew send the configs?
        configs_here: false,
        purchase_valid: true,
        start_fails: false,
        tracking: true,
        user_id: "pretend-user-0001",
        seconds: 0.5
    } : undefined;
    return true;
}

/// @desc Is the pretend mode on?
function bytebrew_is_pretending() { return !is_undefined(__bytebrew_state().pretend); }

/// @desc What the pretended SDK answers
/// @param {Struct} _answers All of them may be left out:
///   remote_configs   { key: "value", ... } that ByteBrew would send
///   configs_answer   false: ByteBrew sends no configs (the callbacks then get SdkError)
///   purchase_valid   the answer of a purchase check
///   start_fails      true: the SDK does not start (as an HTML5 SDK file that does not load)
///   user_id          the player's ID
///   seconds          how long an answer takes
/// @returns {Bool} false: the pretend mode is off, or a wrong field
function bytebrew_pretend_setup(_answers)
{
    var _p = __bytebrew_state().pretend;
    var _wrong = is_undefined(_p) ? "the pretend mode is off" : __bytebrew_check_names(_answers, ["remote_configs", "configs_answer", "purchase_valid", "start_fails", "user_id", "seconds"]);
    if (_wrong == "" && !is_struct(_answers[$ "remote_configs"] ?? {})) _wrong = "'remote_configs' must be a struct";
    if (_wrong == "" && !__bytebrew_number(_answers[$ "seconds"] ?? 0)) _wrong = "'seconds' must be a number";
    if (_wrong == "" && !is_string(_answers[$ "user_id"] ?? "")) _wrong = "'user_id' must be a text";
    if (_wrong != "") { __bytebrew_fail(ByteBrewStatus.InvalidArgument, "bytebrew_pretend_setup: " + _wrong); return false; }
    _p.remote_configs = _answers[$ "remote_configs"] ?? _p.remote_configs;
    _p.configs_answer = _answers[$ "configs_answer"] ?? _p.configs_answer;
    _p.purchase_valid = _answers[$ "purchase_valid"] ?? _p.purchase_valid;
    _p.start_fails = _answers[$ "start_fails"] ?? _p.start_fails;
    _p.user_id = _answers[$ "user_id"] ?? _p.user_id;
    _p.seconds = _answers[$ "seconds"] ?? _p.seconds;
    return true;
}

/// @desc Every call that the real SDK would have got, oldest first
/// @returns {Array<Struct>} { name, data }. The names: init, event, progression, custom_data, ad, purchase,
///   load_remote_configs, stop_tracking, restart_tracking, start_push (questions such as user_id are not kept)
function bytebrew_pretend_get_calls()
{
    var _p = __bytebrew_state().pretend;
    return is_undefined(_p) ? [] : variable_clone(_p.calls);
}

/// @desc Empties that list
function bytebrew_pretend_clear_calls() { if (bytebrew_is_pretending()) __bytebrew_state().pretend.calls = []; }

/// @ignore
function __bytebrew_pretend_say(_kind, _request, _data)
{
    var _p = __bytebrew_state().pretend;
    array_push(_p.events, { at: current_time + _p.seconds * 1000, kind: _kind, request: _request, json: json_stringify(_data) });
}

/// @ignore What the SDK would answer: { ok, value, error }
function __bytebrew_pretend_call(_name, _data)
{
    var _p = __bytebrew_state().pretend;
    switch (_name)
    {
        case "is_initialized": return { ok: 1, value: __bytebrew_state().ready ? 1 : 0 };
        case "has_remote_configs": return { ok: 1, value: _p.configs_here ? 1 : 0 };
        case "remote_config":
            var _v = _p.configs_here ? _p.remote_configs[$ _data.key] : undefined;
            return { ok: 1, value: is_undefined(_v) ? _data[$ "default"] : string(_v) };
        case "user_id": return { ok: 1, value: _p.user_id };
    }
    array_push(_p.calls, { name: _name, data: variable_clone(_data) });
    if (array_length(_p.calls) > 1000) array_delete(_p.calls, 0, 1);
    switch (_name)
    {
        case "init":
            if (_p.start_fails) __bytebrew_pretend_say("start_failed", 0, { message: "the pretended SDK did not start" });
            else __bytebrew_pretend_say("ready", 0, {});
            break;
        case "load_remote_configs":
            if (_p.configs_answer) _p.configs_here = true;
            __bytebrew_pretend_say("remote_configs", _data.request, { loaded: _p.configs_answer ? 1 : 0 });
            break;
        case "purchase":
            if (_data.mode == 2) __bytebrew_pretend_say("validation", _data.request, { processed: 1, valid: _p.purchase_valid ? 1 : 0, item_id: _data.item_id,
                message: _p.purchase_valid ? "Validation Successful, real purchase." : "Validation Failed, fake purchase.", timestamp: string(date_current_datetime()) });
            break;
        case "stop_tracking": _p.tracking = false; break;
        case "restart_tracking": _p.tracking = true; break;
    }
    return { ok: 1 };
}

/// @ignore
function __bytebrew_pretend_tick()
{
    var _events = __bytebrew_state().pretend.events;
    for (var _i = 0; _i < array_length(_events); _i++)
    {
        var _e = _events[_i];
        if (current_time < _e.at) continue;
        array_delete(_events, _i, 1);
        _i--;
        __bytebrew_receive(_e.kind, _e.request, _e.json);
        if (is_undefined(__bytebrew_state().pretend)) return; // a callback turned the pretend mode off
    }
}
