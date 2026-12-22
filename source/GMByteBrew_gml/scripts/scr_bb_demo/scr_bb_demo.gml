// The demo's screen: four pages with buttons, and a list of everything that goes to ByteBrew.
// Everything is drawn in a space whose shorter side is 720; the longer side follows the window or the phone.

#macro DEMO_AUTOTEST false // the Autotest configuration turns it on for phones, which have no environment variables
#macro Autotest:DEMO_AUTOTEST true
#macro DEMO_BACK #f3f5f9
#macro DEMO_CARD #ffffff
#macro DEMO_TEXT #1d2733
#macro DEMO_SOFT #5b6b7d
#macro DEMO_BLUE #1a5fd2
#macro DEMO_GOOD #1b8a4b
#macro DEMO_BAD #c0392b
#macro DEMO_GREY #9aa6b4

/// A text of a fixed height, made smaller when it is too wide
function demo_text(_x, _y, _text, _size, _colour = DEMO_TEXT, _align = fa_left, _max = 100000)
{
    draw_set_halign(_align);
    draw_set_valign(fa_top);
    var _s = _size / string_height("A");
    _s = min(_s, _max / max(1, string_width(_text)));
    draw_text_transformed_colour(_x, _y, _text, _s, _s, 0, _colour, _colour, _colour, _colour, 1);
    draw_set_halign(fa_left);
}

function demo_card(_x, _y, _w, _h, _colour = DEMO_CARD)
{
    draw_set_colour(_colour);
    draw_roundrect_ext(_x, _y, _x + _w, _y + _h, 14, 14, false);
    draw_set_colour(c_white);
}

/// A button. Returns true in the frame it is pressed.
function demo_button(_x, _y, _w, _h, _label, _on = true, _strong = true)
{
    demo_card(_x, _y, _w, _h, _on ? (_strong ? DEMO_BLUE : #dfe7f5) : #e3e7ec);
    demo_text(_x + _w / 2, _y + _h / 2 - 12, _label, 24, _on ? (_strong ? c_white : DEMO_BLUE) : DEMO_GREY, fa_center, _w - 16);
    return _on && mouse_check_button_pressed(mb_left) && point_in_rectangle(device_mouse_x_to_gui(0), device_mouse_y_to_gui(0), _x, _y, _x + _w, _y + _h);
}

/// One line for a call that went to the (pretended) SDK
function demo_call_text(_call)
{
    var _d = _call.data;
    switch (_call.name)
    {
        case "init": return $"SDK started  {_d.game_id}  build {_d.build}";
        case "event":
            var _e = "event  " + _d.name;
            if (_d.kind == 1) _e += "  " + _d.text;
            if (_d.kind == 2) _e += "  " + string(_d.number);
            if (_d.kind == 3) _e += "  " + json_stringify(_d.object);
            return _e;
        case "progression":
            var _how = "failed";
            if (_d.status == 0) _how = "started";
            if (_d.status == 1) _how = "completed";
            return $"progression  {_how}  {_d.environment} {_d.stage}";
        case "custom_data":
            var _v = string(_d.number);
            if (_d.kind == 1) _v = _d.text;
            if (_d.kind == 4) _v = (_d.number != 0) ? "true" : "false";
            return $"custom data  {_d.key} = {_v}";
        case "ad": return $"ad  {_d.type}  {_d.provider} {_d.location}" + ((_d.revenue >= 0) ? "  " + string_format(_d.revenue, 1, 4) + " USD" : "");
        case "purchase": return $"purchase  {_d.item_id}  {string_format(_d.amount, 1, 2)} {_d.currency}" + ((_d.mode == 2) ? "  (checked)" : "");
        case "load_remote_configs": return "remote configs asked";
    }
    return string_replace_all(_call.name, "_", " ");
}
