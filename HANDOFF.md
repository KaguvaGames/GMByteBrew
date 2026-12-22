# GMByteBrew: for the next person who works on it

## How it is built

- **A thin native layer.** `source/spec.gmidl` has three private functions: `__bytebrew_sdk_set_listener` (one callback for every
  event), `__bytebrew_sdk_available` and `__bytebrew_sdk_call(what, json)`, which answers JSON `{"ok":1,"value":..}` or
  `{"ok":0,"error":..}`. Android: `AndroidSource/Java/GMByteBrew.java`. iOS: `source/src/ios/GMByteBrew_ios.mm`. HTML5:
  `extensions/GMByteBrew/GMByteBrew.js`, which mirrors the same functions (`gmbb_js_*`).
- **ByteBrew's SDK is found at run time**, so every build works without it and no ByteBrew file is needed to build or test:
  - Android: reflection on `com.bytebrew.bytebrewlibrary.ByteBrew`; the method signatures are those of ByteBrew's react-native module
    (MIT). Several float/double variants are tried.
  - iOS: `NSClassFromString(@"ByteBrewNativeiOSPlugin")` and `objc_msgSend` with the types of the 0.1.4 header.
  - Web: a script tag with the option *Web SDK file*; a relative name resolves against the folder of the extension's own script
    (`html5game/`). `findSdk()` takes `window.ByteBrew`, or any window property whose name has "bytebrew" and holds a `ByteBrew`
    with `initializeByteBrew`. The real 1.0.1 file puts `window.ByteBrewSDK.ByteBrew` (checked 2026-12-22).
  "ready" waits for `isByteBrewInitialized()`, and events wait in `sendEvent` while it is false (see README, Test results).
- **Everything else is GML:** checks, the waiting queue, joined remote-config requests (asked 1.5 s after the start), time limits,
  the pretend mode. All calls go through `__bytebrew_do` (real or pretended); sending ones through `__bytebrew_send`.
- Change `spec.gmidl`, run `bash tools/extgen_on_mac.sh` (extgen, the HTML5 callback patch, `tools/make_ext_yy.py`).
- `python tools/android/check_java.py` compiles the Java in seconds. After a change of the iOS code: `tools/mac/build_xcframework.sh`
  on the Mac, and keep the new `iOSSourceFromMac/GMByteBrew.zip`.
- The developer's SDK files: `tools/add_bytebrew_sdk.py`. Android `.aar`/`.jar` in `AndroidSource/libs-aar` are copied into the app
  module and taken by `fileTree` (proven with a test jar, 2026-12-22). iOS: `iOSSourceFromMac/ByteBrew.zip` plus an embedded
  framework entry, as GMMediaPipe does; not tried with ByteBrew's framework.

## The rules about ByteBrew

- ByteBrew's terms (docs.bytebrew.io/BBSettings/termsservice) call the SDKs proprietary, forbid copying and sharing them, and count
  any use as accepting the terms. So: **no ByteBrew file in this repository**, and `.gitignore` keeps a developer's copy out.
- Ask the project's owner before running the real SDK or using a ByteBrew account or key.
- The HTML5 tests use `tests/web/ByteBrewSDK_mock.js`, our own stand-in. It copies how ByteBrew's real web SDK 1.0.1 behaves
  (read in a browser on 2026-12-22): `window.ByteBrewSDK.ByteBrew`, a start that completes when the server answers, events dropped
  before it, the `bb_tr_on` cookie, no stored IDs when starting with tracking off. Keep it in step when ByteBrew changes.
- `tools/web/run_glue_test.sh [ByteBrewSDK.js]` tests the JavaScript glue without GameMaker; with ByteBrew's real file (empty keys
  only) it checks the file is found and sends nothing. The real file is copied to a temporary folder only.

## Tests

| What | How |
|---|---|
| Windows PC | `tools/windows/on_windowspc.sh` |
| HTML5, on its own and in a CrazyGames frame | `tools/web/run_web_pc.sh` (builds on the PC, runs a local headless Edge twice) |
| iOS simulator | `tools/mac/build_xcframework.sh`, `tools/mac/bb_ios_build.sh sim`, then `tools/mac/run_simulator.sh` (on the Mac) |
| Android | `tools/android/build_android.ps1 -Config Autotest` (or `on_windowspc.sh`), then `tools/android/run_emulator.sh` on the Mac |
| Other options of the extension | `tests/make_project.py`, then build that project with the same scripts |
| Mac, Linux | `tools/mac/bb_run_mac.sh` (on the Mac, after `tools/mac/sync_to_mac.sh`), `tools/linux/run_linux.sh` |

The configuration `Autotest` starts the self-test by itself; `-autotest`, `GMBYTEBREW_AUTOTEST=1` and `?autotest=1` do too
(`&bbmock=1` adds the stand-in web SDK, which `tests/web/add_mock.py` puts into a copy of the project).
Marks: `[any]` everywhere, `[stub]` systems without an SDK, `[pretend]` the pretend mode, `[phone]` the native part as far as it
goes without ByteBrew's SDK, `[web]` the JavaScript part. The pretend steps run before the web steps: the pretend mode cannot be
turned on after a real start.
