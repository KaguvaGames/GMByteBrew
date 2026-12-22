// The self-test: every check of GMByteBrew that a program can do without a ByteBrew account. new ByteBrewTests(), then
// step() once per frame until it returns true. list holds { name, pass, detail }, info holds lines of text. Marked:
//   [any]     arguments and names, the same on every platform
//   [stub]    Windows, macOS, Linux: no SDK, so nothing happens
//   [phone]   Android, iOS: the native part without ByteBrew's SDK file in the build (NoSdk)
//   [web]     HTML5: the JavaScript part. A missing SDK file must fail the start; with ?bbmock=1 the page has a stand-in for
//             ByteBrew's web SDK (tests/web/ByteBrewSDK_mock.js) and the real JavaScript glue runs against it
//   [pretend] the whole flow in the pretend mode, on every platform: what would go to the SDK, in which order

function ByteBrewTests() constructor
{
    list = [];
    info = [];
    steps = [];       // { name, seconds, run, until }: run once, then until() every frame until it is true
    index = -1;
    limit = 0;
    in_call = false;
    answers = {};     // name -> results of callbacks
    platform = __bytebrew_platform();
    native = bytebrew_is_supported();
    mock = false;
    for (var _i = 0; _i <= parameter_count(); _i++) if (string_pos("bbmock", string(parameter_string(_i))) > 0) mock = true;
    waits_until = 0;

    static check = function(_name, _pass, _detail = "")
    {
        array_push(list, { name: _name, pass: bool(_pass), detail: string(_detail) });
        return _pass;
    };
    static equal = function(_name, _got, _want)
    {
        var _a = string(_got);
        var _b = string(_want);
        return check(_name, _a == _b, (_a == _b) ? string_copy(_a, 1, 80) : $"got {string_copy(_a, 1, 300)}, want {string_copy(_b, 1, 300)}");
    };
    static note = function(_text) { array_push(info, _text); };
    static failed = function()
    {
        var _n = 0;
        for (var _i = 0; _i < array_length(list); _i++) if (!list[_i].pass) _n++;
        return _n;
    };
    static now_name = function() { return (index >= 0 && index < array_length(steps)) ? steps[index].name : ""; };
    static add = function(_name, _seconds, _run, _until = undefined) { array_push(steps, { name: _name, seconds: _seconds, run: _run, until: _until }); };

    /// A callback that keeps its results under a name, and checks it never comes inside the call that asked
    static answer = function(_name)
    {
        answers[$ _name] = [];
        var _t = self;
        return method({ t: _t, n: _name }, function(_result)
        {
            if (t.in_call) t.check($"{n}: not inside the call itself", false);
            array_push(t.answers[$ n], _result);
        });
    };
    static answered = function(_name) { return array_length(answers[$ _name] ?? []); };
    static first = function(_name) { return (answered(_name) > 0) ? answers[$ _name][0] : { code_name: "no answer", code: -99, success: false, message: "", loaded: false, valid: false, processed: false, item_id: "" }; };
    /// The names of the pretended calls since the last forget(), in order
    static calls = function()
    {
        var _c = bytebrew_pretend_get_calls();
        var _s = "";
        for (var _i = 0; _i < array_length(_c); _i++) _s += ((_s == "") ? "" : " ") + _c[_i].name;
        return _s;
    };
    /// The data of the newest pretended call with this name
    static data = function(_name)
    {
        var _c = bytebrew_pretend_get_calls();
        for (var _i = array_length(_c) - 1; _i >= 0; _i--) if (_c[_i].name == _name) return _c[_i].data;
        return undefined;
    };
    static forget = function() { bytebrew_pretend_clear_calls(); };
    /// A pretend mode from the beginning
    static again = function(_setup = {}) { bytebrew_pretend_enable(true); _setup[$ "seconds"] ??= 0.1; bytebrew_pretend_setup(_setup); };
    static wait = function(_seconds) { waits_until = current_time + _seconds * 1000; };
    static waited = function() { return current_time > waits_until; };

    static step = function()
    {
        if (index >= 0 && index < array_length(steps))
        {
            var _s = steps[index];
            if (!is_undefined(_s.until) && !_s.until())
            {
                if (current_time < limit) return false;
                check(_s.name + ": in time", false, $"waited {_s.seconds} s");
            }
        }
        index++;
        if (index >= array_length(steps)) return true;
        limit = current_time + steps[index].seconds * 1000;
        in_call = true;
        steps[index].run();
        in_call = false;
        return false;
    };

    static BAD = ByteBrewStatus.InvalidArgument;

    // ---------------------------------------------------------------------------------------------------- [any]

    /// Wrong arguments: refused before anything else, started or not, pretend or not
    static wrong_arguments = function(_mark)
    {
        var _long = string_repeat("x", 129);
        check(_mark + " start: wrong options", bytebrew_start(5) == BAD && bytebrew_start("key") == BAD && bytebrew_start({ gameid: "a" }) == BAD && bytebrew_start({ game_id: 5 }) == BAD
            && bytebrew_start({ sdk_key: [] }) == BAD && bytebrew_start({}, "no function") == BAD);
        check(_mark + " the last error names the field", string_pos("gameid", (bytebrew_start({ gameid: "a" }) == BAD) ? bytebrew_get_last_error() : "") > 0, bytebrew_get_last_error());
        check(_mark + " event: wrong names", bytebrew_send_event("") == BAD && bytebrew_send_event("level done") == BAD && bytebrew_send_event("level.done") == BAD && bytebrew_send_event("a:b") == BAD
            && bytebrew_send_event(5) == BAD && bytebrew_send_event(undefined) == BAD && bytebrew_send_event(_long) == BAD && bytebrew_send_event("a=b") == BAD);
        check(_mark + " event: wrong values", bytebrew_send_event("a", true) == BAD && bytebrew_send_event("a", NaN) == BAD && bytebrew_send_event("a", []) == BAD && bytebrew_send_event("a", {}) == BAD
            && bytebrew_send_event("a", { "my key": 1 }) == BAD && bytebrew_send_event("a", { k: "two words" }) == BAD && bytebrew_send_event("a", { k: "a;b" }) == BAD && bytebrew_send_event("a", { k: [] }) == BAD && bytebrew_send_event("a", { k: 1.5 }) == BAD);
        check(_mark + " progression: wrong arguments", bytebrew_send_progression(3, "Level", "1") == BAD && bytebrew_send_progression(-1, "Level", "1") == BAD && bytebrew_send_progression(0.5, "Level", "1") == BAD
            && bytebrew_send_progression(0, "", "1") == BAD && bytebrew_send_progression(0, "Level", "1-1 b") == BAD && bytebrew_send_progression(0, "Level", "1", true) == BAD);
        check(_mark + " custom data: wrong arguments", bytebrew_set_custom_data("", 1) == BAD && bytebrew_set_custom_data("a b", 1) == BAD && bytebrew_set_custom_data("a", undefined) == BAD
            && bytebrew_set_custom_data("a", []) == BAD && bytebrew_set_custom_data("a", NaN) == BAD);
        check(_mark + " ad: wrong arguments", bytebrew_send_ad_event(3) == BAD && bytebrew_send_ad_event(-1) == BAD && bytebrew_send_ad_event(0, 5) == BAD && bytebrew_send_ad_event(0, { revnue: 1 }) == BAD
            && bytebrew_send_ad_event(0, { provider: 5 }) == BAD && bytebrew_send_ad_event(0, { provider: "a", revenue: -1 }) == BAD && bytebrew_send_ad_event(0, { provider: "a", revenue: "1" }) == BAD
            && bytebrew_send_ad_event(0, { revenue: 0.01 }) == BAD);
        check(_mark + " purchase: wrong fields", bytebrew_send_purchase(undefined) == BAD && bytebrew_send_purchase({}) == BAD && bytebrew_send_purchase({ item_id: "a", currency: "dollar", amount: 1 }) == BAD
            && bytebrew_send_purchase({ item_id: "a", currency: "USD", amount: "1" }) == BAD && bytebrew_send_purchase({ item_id: "a", currency: "USD", amount: -1 }) == BAD
            && bytebrew_send_purchase({ item_id: "a", currency: "USD", amount: 1, recipt: "x" }) == BAD && bytebrew_send_purchase({ item_id: "a", currency: "USD", amount: 1 }, function(_r) { }) == BAD
            && bytebrew_send_purchase({ item_id: "a", currency: "USD", amount: 1, receipt: "r", signature: "s" }, "no function") == BAD
            && bytebrew_send_purchase({ item_id: "a", currency: "USD", amount: 1, receipt: "r", signature: "s" }, function(_r) { }, 0) == BAD);
        check(_mark + " remote configs: wrong arguments", bytebrew_load_remote_configs(undefined) == BAD && bytebrew_load_remote_configs("x") == BAD && bytebrew_load_remote_configs(function(_r) { }, -1) == BAD);
        equal(_mark + " remote config: wrong key gives the default", bytebrew_get_remote_config(5, "d"), "d");
        check(_mark + " pretend setup: wrong fields", !bytebrew_pretend_setup({ remote_config: {} }) && !bytebrew_pretend_setup(5));
    };

    static stub_checks = function()
    {
        var NS = ByteBrewStatus.NotSupported;
        check("[stub] no SDK here", !bytebrew_is_supported() && !bytebrew_is_sdk_in_build());
        check("[stub] start: NotSupported", bytebrew_start({ game_id: "a", sdk_key: "b" }, answer("stub_start")) == NS && !bytebrew_is_started());
        check("[stub] the rest: NotSupported", bytebrew_send_event("a") == NS && bytebrew_send_progression(0, "Level", "1") == NS && bytebrew_set_custom_data("a", 1) == NS
            && bytebrew_send_ad_event(0) == NS && bytebrew_send_purchase({ item_id: "a", currency: "USD", amount: 1 }) == NS && bytebrew_load_remote_configs(answer("stub_rc")) == NS
            && bytebrew_stop_tracking() == NS && bytebrew_restart_tracking() == NS && bytebrew_start_push() == NS);
        check("[stub] questions: their defaults", bytebrew_get_remote_config("k", "d") == "d" && bytebrew_get_user_id() == "" && !bytebrew_has_remote_configs());
    };

    static phone_checks = function()
    {
        var _in = bytebrew_is_sdk_in_build();
        note($"{platform}: ByteBrew's SDK in this build: {_in}");
        equal("[phone] the extension is here", bytebrew_is_supported(), true);
        if (_in) { note("the SDK is in this build: the [phone] checks of a build without it are skipped"); return; }
        equal("[phone] start without keys: NoKeys", bytebrew_status_name(bytebrew_start({ game_id: "", sdk_key: "" })), "NoKeys");
        equal("[phone] start without the SDK: NoSdk", bytebrew_status_name(bytebrew_start({ game_id: "made-up", sdk_key: "made-up" })), "NoSdk");
        check("[phone] the error says what to do", string_pos("guide", bytebrew_get_last_error()) > 0, bytebrew_get_last_error());
        check("[phone] not started", !bytebrew_is_started() && bytebrew_send_event("a") == ByteBrewStatus.NotStarted);
        var _a = json_parse(__bytebrew_sdk_call("user_id", "{}"));
        check("[phone] the native call answers an error without the SDK", _a.ok == 0 && string_pos("not in this build", _a.error) > 0, _a.error);
        var _b = json_parse(__bytebrew_sdk_call("init", "not json"));
        check("[phone] bad data: an error, no crash", _b.ok == 0, _b[$ "error"]);
    };

    static any_checks = function()
    {
        wrong_arguments("[any]");
        equal("[any] version", bytebrew_get_version(), BYTEBREW_VERSION);
        equal("[any] status names", $"{bytebrew_status_name(ByteBrewStatus.NoSdk)} {bytebrew_status_name(ByteBrewStatus.TrackingStopped)} {bytebrew_status_name(42)}", "NoSdk TrackingStopped Unknown");
        check("[any] not started at first", !bytebrew_is_started() && bytebrew_is_tracking() && !bytebrew_is_pretending());
        check("[any] before the start", bytebrew_send_event("a") == (native ? ByteBrewStatus.NotStarted : ByteBrewStatus.NotSupported));
    };

    // ---------------------------------------------------------------------------------------------------- [web]

    static web_steps = function()
    {
        add("[web] a SDK file that is not there", 15, function()
        {
            equal("[web] the start is accepted", bytebrew_status_name(bytebrew_start({ game_id: "made-up", sdk_key: "made-up", sdk_url: "gmbytebrew_no_such_file.js" }, answer("web_missing"))), "Ok");
            check("[web] not ready at once", !bytebrew_is_started());
            equal("[web] a call waits", bytebrew_status_name(bytebrew_send_event("waits")), "Ok");
            equal("[web] a remote config request waits", bytebrew_status_name(bytebrew_load_remote_configs(answer("web_missing_rc"))), "Ok");
            equal("[web] progression: not in the web SDK", bytebrew_status_name(bytebrew_send_progression(0, "Level", "1")), "NotSupported");
            equal("[web] purchases: not in the web SDK", bytebrew_status_name(bytebrew_send_purchase({ item_id: "a", currency: "USD", amount: 1 })), "NotSupported");
        }, function() { return answered("web_missing") > 0 && answered("web_missing_rc") > 0; });
        add("[web] the failed start", 5, function()
        {
            equal("[web] start: SdkError", first("web_missing").code_name, "SdkError");
            check("[web] the message names the file", string_pos("gmbytebrew_no_such_file.js", first("web_missing").message) > 0, first("web_missing").message);
            equal("[web] the waiting request: SdkError", first("web_missing_rc").code_name, "SdkError");
            check("[web] it may be started again", !bytebrew_is_started() && bytebrew_send_event("a") == ByteBrewStatus.NotStarted);
            equal("[web] each answer once", $"{answered("web_missing")} {answered("web_missing_rc")}", "1 1");
        });
        if (!mock) { add("[web] no stand-in SDK in this page (?bbmock=1)", 1, function() { note("[web] the JavaScript glue was not run against the stand-in SDK"); }); return; }
        add("[web] the stand-in SDK", 15, function()
        {
            equal("[web] start", bytebrew_status_name(bytebrew_start({ game_id: "mock-game", sdk_key: "mock-key", build_version: "1.2.3", sdk_url: "ByteBrewSDK_mock.js" }, answer("web_start"))), "Ok");
            bytebrew_send_event("before_ready");
            bytebrew_load_remote_configs(answer("web_rc"));
        }, function() { return answered("web_start") > 0 && answered("web_rc") > 0; });
        add("[web] the stand-in SDK answered", 10, function()
        {
            equal("[web] started", $"{first("web_start").code_name} {bytebrew_is_started()}", "Ok 1");
            equal("[web] remote configs", $"{first("web_rc").code_name} {first("web_rc").loaded}", "Ok 1");
            check("[web] remote configs: here", bytebrew_has_remote_configs());
            equal("[web] remote config value", bytebrew_get_remote_config("color", "red"), "blue");
            equal("[web] remote config default", bytebrew_get_remote_config("nothing", "red"), "red");
            equal("[web] user id", bytebrew_get_user_id(), "mock-user-42");
            equal("[web] events", $"{bytebrew_send_event("plain")} {bytebrew_send_event("texted", "hello")} {bytebrew_send_event("counted", 7)} {bytebrew_send_event("detailed", { weapon: "bow", level: 3 })}", "0 0 0 0");
            equal("[web] stop", bytebrew_stop_tracking(), ByteBrewStatus.Ok);
            equal("[web] nothing after the stop", bytebrew_send_event("hidden"), ByteBrewStatus.TrackingStopped);
            equal("[web] restart", bytebrew_restart_tracking(), ByteBrewStatus.Ok);
            equal("[web] sent again", bytebrew_send_event("after_restart"), ByteBrewStatus.Ok);
            note("WEBMOCK CHECK"); // tools/web reads the stand-in's list of calls when it sees this
        });
    };

    // ---------------------------------------------------------------------------------------------------- [pretend]

    static pretend_steps = function()
    {
        add("[pretend] a whole game", 10, function()
        {
            again();
            wrong_arguments("[pretend]");
            equal("[pretend] start", bytebrew_status_name(bytebrew_start({ game_id: "pretend-game", sdk_key: "pretend-key", build_version: "2.0" }, answer("p_start"))), "Ok");
            equal("[pretend] a second start", bytebrew_status_name(bytebrew_start()), "AlreadyStarted");
            check("[pretend] not ready at once", !bytebrew_is_started());
            equal("[pretend] the questions: defaults before the SDK runs", $"{bytebrew_get_user_id()}|{bytebrew_get_remote_config("k", "d")}|{bytebrew_has_remote_configs()}", "|d|0");
            bytebrew_send_event("level_done");
            bytebrew_send_event("level_done", 5);
            bytebrew_send_event("shop", "opened");
            bytebrew_send_event("detail", { weapon: "bow", level: 3, fast: true, speed: -2 });
            var _web = platform == "web"; // the web SDK has events and remote configs only: the rest answers NotSupported
            equal("[pretend] progression", bytebrew_status_name(bytebrew_send_progression(ByteBrewProgression.Completed, "Level", "1-1", 120)), _web ? "NotSupported" : "Ok");
            bytebrew_set_custom_data("vip", true);
            bytebrew_set_custom_data("gems", 40);
            bytebrew_set_custom_data("ratio", 0.25);
            bytebrew_set_custom_data("class", "mage");
            bytebrew_send_ad_event(ByteBrewAdType.Reward, { provider: "AdMob", unit: "rewarded_1", location: "level_end", revenue: 0.012 });
            bytebrew_send_ad_event(ByteBrewAdType.Interstitial, { location: "menu" });
            bytebrew_send_purchase({ item_id: "gems_100", currency: "USD", amount: 4.99, category: "Currencies" });
            bytebrew_send_purchase({ item_id: "gems_500", currency: "EUR", amount: 9.99, receipt: "{\"orderId\":\"1\"}", signature: "sig" }, answer("p_valid"));
            if (_web) answers.p_valid = [{ code_name: "Ok", valid: true, processed: true, item_id: "gems_500" }]; // never asked on the web
            bytebrew_load_remote_configs(answer("p_rc"));
            bytebrew_load_remote_configs(answer("p_rc2"));
            equal("[pretend] only the start went out", calls(), "init");
            var _init = data("init");
            equal("[pretend] the start's data", $"{_init.game_id} {_init.key} {_init.build} {string_pos("GameMaker", _init.engine) == 1}", "pretend-game pretend-key 2.0 1");
        }, function() { return answered("p_start") > 0 && answered("p_rc") > 0 && answered("p_valid") > 0; });
        add("[pretend] after the start", 5, function()
        {
            equal("[pretend] start answer", $"{first("p_start").code_name} {first("p_start").pretend}", "Ok 1");
            var _web = platform == "web";
            var _want = _web ? "init event event event event load_remote_configs" : "init event event event event progression custom_data custom_data custom_data custom_data ad ad purchase purchase load_remote_configs";
            equal("[pretend] every call, in order, the configs once", calls(), _want);
            var _c = bytebrew_pretend_get_calls();
            var _events = "";
            for (var _i = 0; _i < array_length(_c); _i++) if (_c[_i].name == "event") _events += $"[{_c[_i].data.kind} {_c[_i].data[$ "text"] ?? ""} {_c[_i].data[$ "number"] ?? ""}]";
            var _detail = (platform == "web") ? "[3  ]" : "[1 fast=true;level=3;speed=-2;weapon=bow; ]";
            equal("[pretend] the events' values", _events, "[0  ][2  5][1 opened ]" + _detail);
            var _kinds = "";
            for (var _i = 0; _i < array_length(_c); _i++) if (_c[_i].name == "custom_data") _kinds += string(_c[_i].data.kind);
            equal("[pretend] custom data kinds: bool, whole, number, text", _kinds, _web ? "" : "4231");
            if (!_web) {
            var _ad = data("ad");
            equal("[pretend] the last ad", $"{_ad.type} {_ad.location} {_ad.revenue}", "Interstitial menu -1");
            var _p = data("purchase");
            equal("[pretend] the checked purchase", $"{_p.mode} {_p.store} {_p.currency} {_p.item_id} {_p.category}", "2 " + ((platform == "ios") ? "Apple App Store" : "Google Play Store") + " EUR gems_500 Purchase");
            equal("[pretend] the check", $"{first("p_valid").code_name} {first("p_valid").valid} {first("p_valid").processed} {first("p_valid").item_id}", "Ok 1 1 gems_500");
            }
            equal("[pretend] both config callers, once each", $"{answered("p_rc")} {answered("p_rc2")} {first("p_rc").loaded} {first("p_rc2").code_name}", "1 1 1 Ok");
            equal("[pretend] remote config", $"{bytebrew_has_remote_configs()} {bytebrew_get_remote_config("pretend_config", "off")} {bytebrew_get_remote_config("other", "x")}", "1 on x");
            equal("[pretend] user id", bytebrew_get_user_id(), "pretend-user-0001");
            forget();
            equal("[pretend] push", bytebrew_status_name(bytebrew_start_push()), _web ? "NotSupported" : "Ok");
            equal("[pretend] stop", bytebrew_status_name(bytebrew_stop_tracking()), "Ok");
            check("[pretend] nothing while stopped", bytebrew_send_event("a") == ByteBrewStatus.TrackingStopped && bytebrew_load_remote_configs(answer("p_stopped")) == ByteBrewStatus.TrackingStopped && !bytebrew_is_tracking());
            equal("[pretend] restart", bytebrew_status_name(bytebrew_restart_tracking()), "Ok");
            bytebrew_send_event("again");
            equal("[pretend] the calls", calls(), (_web ? "" : "start_push ") + "stop_tracking restart_tracking event");
        });
        add("[pretend] a failed start, then a good one", 5, function()
        {
            again({ start_fails: true });
            bytebrew_start({ game_id: "a", sdk_key: "b" }, answer("f_start"));
            bytebrew_load_remote_configs(answer("f_rc"));
            if (platform != "web") bytebrew_send_purchase({ item_id: "x", currency: "USD", amount: 1, receipt: "r", signature: "s" }, answer("f_valid"));
            else answers.f_valid = [{ code_name: "SdkError" }];
        }, function() { return answered("f_start") > 0 && answered("f_rc") > 0 && answered("f_valid") > 0; });
        add("[pretend] after the failed start", 5, function()
        {
            equal("[pretend] each waiting call answers once", $"{first("f_start").code_name} {first("f_rc").code_name} {first("f_valid").code_name}", "SdkError SdkError SdkError");
            check("[pretend] not started, may start again", !bytebrew_is_started() && bytebrew_send_event("a") == ByteBrewStatus.NotStarted);
            bytebrew_pretend_setup({ start_fails: false, configs_answer: false, purchase_valid: false });
            forget();
            equal("[pretend] second start", bytebrew_status_name(bytebrew_start({}, answer("g_start"))), "Ok");
            bytebrew_load_remote_configs(answer("g_rc"));
            if (platform != "web") bytebrew_send_purchase({ item_id: "fake", currency: "USD", amount: 1, receipt: "r", signature: "s" }, answer("g_valid"));
            else answers.g_valid = [{ code_name: "Ok", valid: false, message: "Validation Failed, fake purchase." }];
        }, function() { return answered("g_start") > 0 && answered("g_rc") > 0 && answered("g_valid") > 0; });
        add("[pretend] no configs, a fake purchase", 5, function()
        {
            equal("[pretend] the start", first("g_start").code_name, "Ok");
            equal("[pretend] configs did not come", $"{first("g_rc").code_name} {first("g_rc").loaded} {bytebrew_has_remote_configs()} {bytebrew_get_remote_config("pretend_config", "off")}", "SdkError 0 0 off");
            equal("[pretend] a fake purchase", $"{first("g_valid").code_name} {first("g_valid").valid}", "Ok 0");
            check("[pretend] the message says why", string_pos("fake", first("g_valid").message) > 0, first("g_valid").message);
        });
        add("[pretend] time limits", 8, function()
        {
            again({ seconds: 4 });
            bytebrew_start();
            bytebrew_load_remote_configs(answer("t_rc"), 1);
            if (platform != "web") bytebrew_send_purchase({ item_id: "slow", currency: "USD", amount: 1, receipt: "r", signature: "s" }, answer("t_valid"), 1);
            else answers.t_valid = [{ code_name: "Timeout" }];
        }, function() { return answered("t_rc") > 0 && answered("t_valid") > 0; });
        add("[pretend] late answers are dropped", 8, function()
        {
            equal("[pretend] timeouts", $"{first("t_rc").code_name} {first("t_valid").code_name}", "Timeout Timeout");
            wait(6);
        }, function() { return waited(); });
        add("[pretend] still once", 5, function()
        {
            equal("[pretend] each callback once", $"{answered("t_rc")} {answered("t_valid")}", "1 1");
            check("[pretend] started in the end", bytebrew_is_started());
            check("[pretend] turned off", bytebrew_pretend_enable(false) && !bytebrew_is_pretending() && !bytebrew_is_started());
            equal("[pretend] the calls are gone", array_length(bytebrew_pretend_get_calls()), 0);
        });
    };

    // after the statics: they are set as the constructor runs through them the first time
    add("[any] everything", 5, function()
    {
        any_checks();
        if (platform == "android" || platform == "ios") phone_checks();
        else if (!native) stub_checks();
    });
    if (!native)
    {
        add("[stub] answers", 5, function() { wait(0.3); }, function() { return waited(); });
        add("[stub] no answers came", 5, function() { equal("[stub] the callbacks of refused calls never come", $"{answered("stub_start")} {answered("stub_rc")}", "0 0"); });
    }
    pretend_steps(); // first: the pretend mode can't be turned on after a real start
    if (platform == "web" && native) web_steps();
}
