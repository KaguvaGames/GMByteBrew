/// The self-test's pictures. On Windows, screen_save does not see what is still waiting to be drawn: hence draw_flush
if (shot_name == "") exit;
draw_flush();
screen_save($"gmbytebrew_autotest_{shot_name}.png");
shot_name = "";
