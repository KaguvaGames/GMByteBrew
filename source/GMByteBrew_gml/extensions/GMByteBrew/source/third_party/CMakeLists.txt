cmake_minimum_required(VERSION 3.18)

# third_party: nothing. ByteBrew's SDK is found at run time (NSClassFromString on iOS, reflection on Android), so the
# extension builds without any file of ByteBrew. A game adds the SDK itself: see docs/GUIDE.md.

add_library(ext_third_party INTERFACE)
# no paths of the machine that compiled it inside the library
target_compile_options(ext_third_party INTERFACE "-ffile-prefix-map=${CMAKE_SOURCE_DIR}=GMByteBrew")

set(EXT_TP_RUNTIME_DLLS "" PARENT_SCOPE)
