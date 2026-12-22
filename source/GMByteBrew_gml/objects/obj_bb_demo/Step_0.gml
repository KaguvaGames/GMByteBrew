if (keyboard_check_pressed(vk_escape) && os_browser == browser_not_a_browser && os_type != os_ios) game_end();
// what went to the pretended SDK since the last frame
if (bytebrew_is_pretending() && is_undefined(tests))
{
    var _calls = bytebrew_pretend_get_calls();
    for (; seen_calls < array_length(_calls); seen_calls++) log("-> " + demo_call_text(_calls[seen_calls]));
}
if (!autotest) exit;

// the self-test: log every check as it comes, then take pictures of the demo in its states
if (!is_undefined(tests))
{
    var _done = tests.step();
    for (; logged < array_length(tests.list); logged++)
    {
        var _c = tests.list[logged];
        log_line((_c.pass ? "PASS " : "FAIL ") + _c.name + ((_c.detail != "") ? $"  ({_c.detail})" : ""));
    }
    for (; info_logged < array_length(tests.info); info_logged++) log_line("INFO " + tests.info[info_logged]);
    if (!_done) exit;
    failed = tests.failed();
    total = array_length(tests.list);
    tests = undefined;
    shot = 1;
    shot_timer = 0;
    pretend(true);
    exit;
}
if (current_time < hold_until) exit; // the test script outside takes the picture now
shot_timer++;
var _save = function(_name)
{
    if (os_browser == browser_not_a_browser) shot_name = _name;
    else { show_debug_message($"GMBYTEBREW SHOT {_name}"); hold_until = current_time + 3000; }
};
switch (shot)
{
    case 1:
        if (shot_timer == 2) begin_bytebrew();
        if (shot_timer == 70) _save("1_start");
        if (shot_timer == 80) { page = 1; did("Event", bytebrew_send_event("level_done", { level: 1, stars: 3 })); did("Progression", bytebrew_send_progression(ByteBrewProgression.Completed, "Level", "1")); level = 2; }
        if (shot_timer == 100) _save("2_events");
        if (shot_timer == 110) { page = 2; demo_buy(); did("Ad", bytebrew_send_ad_event(ByteBrewAdType.Reward, { provider: "AdMob", location: "level_end", revenue: 0.012 })); }
        if (shot_timer == 130) _save("3_money");
        if (shot_timer == 140) page = 3;
        if (shot_timer == 160) _save("4_configs");
        if (shot_timer == 170) { page = 0; shot = 10; shot_timer = 0; }
        break;
    case 10:
        if (shot_timer < 20) break;
        log_line($"checks: {total - failed} passed, {failed} failed, {total} total");
        log_line((failed == 0) ? "done RESULT=PASS" : "done RESULT=FAIL");
        shot = 11;
        shot_timer = 0;
        break;
    case 11:
        if (shot_timer == 10 && !bytebrew_is_supported() && os_browser == browser_not_a_browser) game_end();
        if (shot_timer > 10) autotest = false;
        break;
}
