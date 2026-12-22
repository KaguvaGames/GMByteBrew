// ##### extgen :: Auto-generated file do not edit!! #####

// #####################################################################
// # Macros
// #####################################################################

// #####################################################################
// # Enums
// #####################################################################

// #####################################################################
// # Constructors
// #####################################################################

// #####################################################################
// # Codecs
// #####################################################################

// #####################################################################
// # Functions
// #####################################################################

/**
 * @param {Function} _callback
 */
function __bytebrew_sdk_set_listener(_callback)
{
    var __available__ = __GMByteBrew_is_available();
    if (!__available__) return;

    var __dispatcher__ = __GMByteBrew_get_dispatcher();

    var __args_buffer__ = __ext_core_get_args_buffer();

    // param: _callback, type: Function
    if (!is_callable(_callback)) show_error($"{_GMFUNCTION_} :: _callback expected callable type", true);
    var _callback_handle = __ext_core_function_register(_callback, __dispatcher__);
    buffer_write(__args_buffer__, buffer_u64, _callback_handle);

    var __return_value__ = ____bytebrew_sdk_set_listener(buffer_get_address(__args_buffer__), buffer_tell(__args_buffer__));

    return __return_value__;
}

// Skipping function __bytebrew_sdk_available (no wrapper is required)


// Skipping function __bytebrew_sdk_call (no wrapper is required)


/// @ignore
function __GMByteBrew_get_decoders()
{
    static __decoders__ = [];
    return __decoders__;
}
/// @ignore
function __GMByteBrew_get_dispatcher()
{
    static __dispatcher__ = new __GMNativeFunctionDispatcher(__GMByteBrew_invocation_handler, __GMByteBrew_get_decoders());
    return __dispatcher__;
}
/// @ignore
function __GMByteBrew_is_available()
{
    static __available__ = extension_exists("GMByteBrew");
    return __available__;
}
// #####################################################################
// # Exports
// #####################################################################

#export __bytebrew_sdk_set_listener
