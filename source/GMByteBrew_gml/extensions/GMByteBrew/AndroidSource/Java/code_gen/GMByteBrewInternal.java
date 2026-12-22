// ##### extgen :: Auto-generated file do not edit!! #####

package ${YYAndroidPackageName};

import java.nio.ByteBuffer;
import java.util.*;
import ${YYAndroidPackageName}.GMExtWire;
import ${YYAndroidPackageName}.GMExtWire.GMFunction;
import ${YYAndroidPackageName}.GMExtWire.GMValue;

public abstract class GMByteBrewInternal extends RunnerSocial implements GMByteBrewInterface {

    private final GMExtWire.DispatchQueue __dispatch_queue = new GMExtWire.DispatchQueue();
    public double __EXT_NATIVE__GMByteBrew_invocation_handler(ByteBuffer __ret_buffer, double __ret_buffer_length)
    {
        return __dispatch_queue.fetch(__ret_buffer);
    }

    public double __EXT_NATIVE____bytebrew_sdk_set_listener(ByteBuffer __arg_buffer, double __arg_buffer_length)
    {
        GMExtWire.order(__arg_buffer);

        // field: callback, type: Function
        GMFunction callback = GMExtWire.readGMFunction(__arg_buffer, __dispatch_queue);

        __bytebrew_sdk_set_listener(callback);
        return 0;
    }

    public double __EXT_NATIVE____bytebrew_sdk_available()
    {
        int __result = __bytebrew_sdk_available();
        return (double)__result;
    }

    public String __EXT_NATIVE____bytebrew_sdk_call(String what, String data)
    {
        String __result = __bytebrew_sdk_call(what, data);
        return __result;
    }

}