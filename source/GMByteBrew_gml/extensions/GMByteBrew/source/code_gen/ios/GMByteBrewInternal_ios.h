// ##### extgen :: Auto-generated file do not edit!! #####

#pragma once
#import <Foundation/Foundation.h>

#include <cstdint>
#include <string_view>
#include <vector>
#include <array>
#include <optional>
#include "core/GMExtWire.h"

namespace gm_consts
{
}


namespace gm_enums
{
}


namespace gm_structs
{

}

namespace gm::wire::codec
{
}

namespace gm::wire::details
{
}

@protocol GMByteBrewInterface <NSObject>
- (void)__bytebrew_sdk_set_listener:(gm::wire::GMFunction)callback;
- (std::int32_t)__bytebrew_sdk_available;
- (std::string)__bytebrew_sdk_call:(std::string_view)what data:(std::string_view)data;
@end


@interface GMByteBrewInternal : NSObject
- (double)__EXT_NATIVE____bytebrew_sdk_set_listener:(char*)__arg_buffer arg1:(double)__arg_buffer_length;
- (double)__EXT_NATIVE____bytebrew_sdk_available;
- (char*)__EXT_NATIVE____bytebrew_sdk_call:(char*)what arg1:(char*)data;
- (double)__EXT_NATIVE__GMByteBrew_invocation_handler:(char*)__ret_buffer arg1:(double)__ret_buffer_length;
@end


