// GMByteBrew on HTML5: two fixes for extgen's ExtensionCore in the web runner (found in GMMaps and GMGameAnalytics). This
// script is part of the extension: keep it with GMByteBrew_API when you copy the extension into a game. It runs once at
// game start.
//
// 1) GMByteBrew_API hands the extension function __GMByteBrew_invocation_handler to ExtensionCore's callback dispatcher
//    as a value. The HTML5 compiler turns an extension function used as a value into a variable lookup on `self`, so the
//    dispatcher got undefined ("unable to call function undefined"). The dispatcher is a static made on first use:
//    making it here, inside a struct whose field of that name holds a real function, gives it a callable handler.
// 2) buffer_read(buffer_string) on HTML5 stops at the buffer's used size, and bytes written by the extension's JavaScript
//    don't move it: the texts of callbacks came back "". Filling the shared buffers once makes their used size their size.
if (os_browser != browser_not_a_browser && extension_exists("GMByteBrew"))
{
    with ({ __GMByteBrew_invocation_handler: function(_address, _size) { return __GMByteBrew_invocation_handler(_address, _size); } })
    {
        __GMByteBrew_get_dispatcher();
    }
    var _ret = __ext_core_get_ret_buffer();
    buffer_fill(_ret, 0, buffer_u8, 0, buffer_get_size(_ret));
    var _async = __ext_core_get_async_buffer();
    buffer_fill(_async, 0, buffer_u8, 0, buffer_get_size(_async));
}
