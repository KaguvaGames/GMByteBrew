// the space to draw in: as the window, or as the phone is held now
var _phone = os_browser == browser_not_a_browser && (os_type == os_android || os_type == os_ios);
var _web = os_browser != browser_not_a_browser;
var _ww = max(1, _web ? browser_width : window_get_width());
var _wh = max(1, _web ? browser_height : window_get_height());
if (_web && (window_get_width() != _ww || window_get_height() != _wh)) window_set_size(_ww, _wh);
var _k = min(_ww, _wh) / 720; // pixels per unit
var _w = _ww / _k;
var _h = _wh / _k;
if (_phone) display_set_gui_maximise(_k, _k, 0, 0);
else if (display_get_gui_width() != round(_w) || display_get_gui_height() != round(_h)) display_set_gui_size(round(_w), round(_h));
draw_clear(DEMO_BACK);
if (!is_undefined(tests))
{
    demo_text(_w / 2, _h / 2 - 30, $"self-test running: {array_length(tests.list)} checks", 28, DEMO_SOFT, fa_center, _w - 40);
    demo_text(_w / 2, _h / 2 + 10, tests.now_name(), 22, DEMO_SOFT, fa_center, _w - 40);
    exit;
}
// phones: room for the camera and the round corners
var _wide = _w > _h;
var _l = 16 + ((_phone && _wide) ? 80 : 0);
var _t = 12 + ((_phone && !_wide) ? 90 : 0);
var _r = _w - _l;
var _b = _h - 12 - (_phone ? 40 : 0);
var _pretending = bytebrew_is_pretending();

// ------------------------------------------------------------------------------------------------------ title and pages
demo_text(_l, _t, "GMByteBrew", 30);
demo_text(_r, _t + 4, _pretending ? "PRETEND MODE: nothing is sent" : (bytebrew_is_supported() ? "REAL SDK" : "no SDK on this system"), 22, DEMO_BAD, fa_right);
var _y = _t + 42;
var _n = array_length(pages);
var _bw = (_r - _l - 8 * (_n - 1)) / _n;
for (var _i = 0; _i < _n; _i++) if (demo_button(_l + _i * (_bw + 8), _y, _bw, 48, pages[_i], true, page == _i)) page = _i;
_y += 60;

// ------------------------------------------------------------------------------------------ the places of the two parts
var _px = _l;
var _py = _y;
var _pw = _wide ? (_r - _l) * 0.5 - 8 : _r - _l;
var _ph = _wide ? _b - _y : (_b - _y) * 0.56;
var _lx = _wide ? _l + _pw + 16 : _l;
var _ly = _wide ? _y : _y + _ph + 12;
var _lw = _wide ? _r - _lx : _pw;
var _lh = _b - _ly;

// ------------------------------------------------------------------------------------------------------------- the log
demo_card(_lx, _ly, _lw, _lh);
demo_text(_lx + 14, _ly + 8, _pretending ? "What ByteBrew would get (newest first)" : "Log (newest first)", 20, DEMO_SOFT, fa_left, _lw - 28);
for (var _i = 0; _i < min(array_length(lines), floor((_lh - 44) / 27)); _i++)
    demo_text(_lx + 14, _ly + 38 + _i * 27, lines[_i][0], 20, lines[_i][1], fa_left, _lw - 28);

// ------------------------------------------------------------------------------------------------------------ the page
demo_card(_px, _py, _pw, _ph);
var _x = _px + 16;
var _in = _pw - 32;
var _half = (_in - 10) / 2;
var _on = bytebrew_is_started();
_y = _py + 14;
var _web = __bytebrew_platform() == "web" && !_pretending; // the web SDK: events and remote configs only
switch (page)
{
    case 0:
        demo_text(_x, _y, "Start ByteBrew after the player agreed to analytics, where the", 22, DEMO_SOFT, fa_left, _in);
        demo_text(_x, _y + 26, "law asks for it. ByteBrew's SDK has no consent switch of its own.", 22, DEMO_SOFT, fa_left, _in);
        demo_text(_x, _y + 62, $"Started: {_on ? "yes" : "no"}    Sending: {bytebrew_is_tracking() ? "yes" : "no"}    Player: {bytebrew_get_user_id()}", 24, DEMO_TEXT, fa_left, _in);
        _y += 102;
        if (demo_button(_x, _y, _in, 58, "Start ByteBrew", !bytebrew_is_started())) begin_bytebrew();
        _y += 70;
        if (demo_button(_x, _y, _half, 54, "Stop sending", bytebrew_is_tracking(), false)) did("Stop", bytebrew_stop_tracking());
        if (demo_button(_x + _half + 10, _y, _half, 54, "Send again", !bytebrew_is_tracking(), false)) did("Restart", bytebrew_restart_tracking());
        _y += 66;
        if (demo_button(_x, _y, _in, 50, _pretending ? "Use the real SDK and your keys" : "Back to the pretend mode", _pretending ? bytebrew_is_supported() : !_on, false)) pretend(!_pretending);
        break;
    case 1:
        demo_text(_x, _y, "Tell ByteBrew what the player does.", 22, DEMO_SOFT, fa_left, _in);
        _y += 42;
        if (demo_button(_x, _y, _in, 62, $"Finish level {level}")) { did("Event", bytebrew_send_event("level_done", { level: level, stars: irandom_range(1, 3) })); if (!_web) did("Progression", bytebrew_send_progression(ByteBrewProgression.Completed, "Level", string(level))); level++; }
        _y += 74;
        if (demo_button(_x, _y, _in, 54, "Finish the tutorial", true, false)) did("Event", bytebrew_send_event("tutorial_done"));
        _y += 66;
        if (demo_button(_x, _y, _in, 54, "The player is a VIP", !_web, false)) did("Custom data", bytebrew_set_custom_data("vip", true));
        break;
    case 2:
        demo_text(_x, _y, _web ? "ByteBrew's web SDK has no purchases or ad revenue." : "What the player bought, and what ads earned.", 22, DEMO_SOFT, fa_left, _in);
        _y += 42;
        if (demo_button(_x, _y, _in, 58, "Buy 100 gems for 4.99", !_web)) demo_buy();
        _y += 70;
        if (demo_button(_x, _y, _in, 54, "Buy with a receipt ByteBrew checks", !_web && _pretending, false))
            did("Checked purchase", bytebrew_send_purchase({ item_id: "gems_500", currency: "USD", amount: 9.99, receipt: "{}", signature: "demo" },
                function(_r) { log($"ByteBrew says: {_r.valid ? "real" : "fake"} purchase. {_r.message}", _r.valid ? DEMO_GOOD : DEMO_BAD); }));
        _y += 66;
        if (demo_button(_x, _y, _in, 54, "A rewarded ad earned $0.012", !_web, false)) did("Ad", bytebrew_send_ad_event(ByteBrewAdType.Reward, { provider: "AdMob", location: "level_end", revenue: 0.012 }));
        break;
    case 3:
        demo_text(_x, _y, "Remote configs and A/B tests: values you change in ByteBrew's", 22, DEMO_SOFT, fa_left, _in);
        demo_text(_x, _y + 26, "dashboard without a new build.", 22, DEMO_SOFT, fa_left, _in);
        _y += 64;
        if (demo_button(_x, _y, _in, 58, "Ask again", _on)) { configs = undefined; did("Remote configs", bytebrew_load_remote_configs(function(_r) { configs = _r; })); }
        _y += 76;
        demo_text(_x, _y, is_undefined(configs) ? "Waiting for the configs..." : (configs.success ? "The configs came" : $"No configs: {configs.code_name}"), 24, is_undefined(configs) ? DEMO_SOFT : (configs.success ? DEMO_GOOD : DEMO_BAD), fa_left, _in);
        demo_text(_x, _y + 36, $"daily_weapon = {bytebrew_get_remote_config("daily_weapon", "wooden_sword")}", 24, DEMO_TEXT, fa_left, _in);
        demo_text(_x, _y + 68, $"button_colour = {bytebrew_get_remote_config("button_colour", "blue")}", 24, DEMO_TEXT, fa_left, _in);
        break;
}
