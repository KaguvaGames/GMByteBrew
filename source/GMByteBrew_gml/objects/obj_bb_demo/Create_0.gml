/// The demo of GMByteBrew, and its self-test (-autotest, GMBYTEBREW_AUTOTEST=1, or ?autotest=1 in the browser)
pages = ["Start", "Events", "Money", "Configs"];
page = 0;
lines = [];        // the log: [text, colour]
seen_calls = 0;    // how many pretended calls are in the log
level = 1;
configs = undefined; // the answer of bytebrew_load_remote_configs

log = function(_text, _colour = DEMO_TEXT)
{
    array_insert(lines, 0, [_text, _colour]);
    if (array_length(lines) > 60) array_resize(lines, 60);
    show_debug_message("[GMByteBrew demo] " + _text);
};
/// For calls that answer with a ByteBrewStatus: only problems are logged, the calls themselves are in the list already
did = function(_what, _status)
{
    if (_status < 0) log($"{_what}: {bytebrew_status_name(_status)}. {bytebrew_get_last_error()}", DEMO_BAD);
    else if (!bytebrew_is_pretending()) log(_what, DEMO_GOOD);
};
/// What a game does at its start, once the player agreed
begin_bytebrew = function()
{
    did("Start", bytebrew_start({}, function(_r) { log(_r.success ? "ByteBrew runs" : $"ByteBrew did not start: {_r.message}", _r.success ? DEMO_GOOD : DEMO_BAD); }));
    bytebrew_load_remote_configs(function(_r) { configs = _r; log(_r.success ? "Remote configs came" : $"Remote configs: {_r.code_name}", _r.success ? DEMO_GOOD : DEMO_BAD); });
};
/// The demo begins in the pretend mode: nobody needs an account to look at it
pretend = function(_on)
{
    if (!bytebrew_pretend_enable(_on)) { log("The real SDK runs already: start the demo again", DEMO_BAD); return; }
    if (_on) bytebrew_pretend_setup({ remote_configs: { daily_weapon: "golden_bow", button_colour: "green" } });
    seen_calls = 0;
    configs = undefined;
    log(_on ? "Pretend mode: nothing is sent" : "Real SDK: it sends data to ByteBrew after the start", _on ? DEMO_SOFT : DEMO_BAD);
};
demo_buy = function()
{
    if (__bytebrew_platform() == "web" && !bytebrew_is_pretending()) { log("Purchases: not in ByteBrew's web SDK", DEMO_SOFT); return; }
    did("Purchase", bytebrew_send_purchase({ item_id: "gems_100", currency: "USD", amount: 4.99, category: "Currencies" }));
};

// ------------------------------------------------------------------------------------------------------------ self-test
autotest = DEMO_AUTOTEST || environment_get_variable("GMBYTEBREW_AUTOTEST") != "";
for (var _i = 0; _i <= parameter_count(); _i++) if (string_pos("autotest", string(parameter_string(_i))) > 0) autotest = true;
tests = undefined;
log_name = "gmbytebrew_autotest_log.txt";
hold_until = 0;
shot_name = "";     // saved in Draw GUI End
shot = 0;
shot_timer = 0;
failed = 0;
total = 0;
log_line = function(_line)
{
    show_debug_message("[GMByteBrew autotest] " + _line);
    var _f = file_text_open_append(log_name);
    file_text_write_string(_f, _line);
    file_text_writeln(_f);
    file_text_close(_f);
};
window_set_caption("GMByteBrew demo");
if (autotest)
{
    if (file_exists(log_name)) file_delete(log_name);
    log_line($"start GMByteBrew {bytebrew_get_version()}, os {os_type}, browser {os_browser}, SDK here {bytebrew_is_supported()}, runtime {GM_runtime_version}");
    // an error ends the run with a FAIL instead of a window that waits for a click
    global.bb_log_line = log_line;
    exception_unhandled_handler(function(_e)
    {
        with (obj_bb_demo) if (!is_undefined(tests)) // the checks of the step that stopped
            for (; logged < array_length(tests.list); logged++) log_line((tests.list[logged].pass ? "PASS " : "FAIL ") + tests.list[logged].name + "  " + tests.list[logged].detail);
        global.bb_log_line("FAIL the game stopped: " + string(_e.longMessage));
        global.bb_log_line("done RESULT=FAIL");
        return 1;
    });
    tests = new ByteBrewTests();
    logged = 0;
    info_logged = 0;
}
else pretend(true);
