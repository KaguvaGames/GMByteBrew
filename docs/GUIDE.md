# GMByteBrew: the guide

1. [What you need](#1-what-you-need)
2. [Put it into your game](#2-put-it-into-your-game)
3. [Start](#3-start)
4. [Events](#4-events)
5. [Remote configs and A/B tests](#5-remote-configs-and-ab-tests)
6. [Purchases and ads (Android, iOS)](#6-purchases-and-ads-android-ios)
7. [Consent, stopping, push](#7-consent-stopping-push)
8. [HTML5 and CrazyGames](#8-html5-and-crazygames)
9. [The pretend mode](#9-the-pretend-mode)
10. [Every function](#10-every-function)
11. [When something does not work](#11-when-something-does-not-work)

GMByteBrew is not made or endorsed by ByteBrew.

## 1. What you need

- A ByteBrew account (free) with your game in it. *Game Settings* there shows a **game ID** and an **SDK key** for each platform:
  Android, iOS and Web each have their own.
- ByteBrew's SDK file for each system you build for. **It is not part of GMByteBrew**: ByteBrew's terms do not allow sharing it, and
  you accept those terms when you download and use it.
  - HTML5: `dist/ByteBrewSDK.js` of the npm package `bytebrew-web-sdk` (1.0.1).
  - Android: `bytebrewlibrary-native.aar` of github.com/ByteBrewIO/ByteBrewAndroidSDK.
  - iOS: `ByteBrew.xcframework` of github.com/ByteBrewIO/ByteBrewiOSSDK.
- GameMaker 2024.14 or later.

## 2. Put it into your game

1. Import the extension's local package, or copy `extensions/GMByteBrew`, `extensions/ExtensionCore` and the scripts
   `GMByteBrew_functions`, `GMByteBrew_pretend`, `GMByteBrew_web`, `GMByteBrew_API`, `ExtensionCore_api` from the demo.
2. Fill in the extension's options: the game ID and SDK key of each platform.
3. Add ByteBrew's files:
   - **HTML5**: add `ByteBrewSDK.js` to your game's *Included Files* (it lands beside the game's script). Or put a full `https://`
     address into the option *Web SDK file*.
   - **Android and iOS**: close GameMaker, then run
     `python tools/add_bytebrew_sdk.py <your game>/extensions/GMByteBrew --aar bytebrewlibrary-native.aar --ios ByteBrew.xcframework`.
     The .aar goes to `AndroidSource/libs-aar`; the framework is packed into `iOSSourceFromMac/ByteBrew.zip` and named in the
     extension (embedded, it is a dynamic framework). `--remove` takes them out again.
4. Android: the extension adds Google's advertising ID and install referrer libraries, as ByteBrew's guide asks.

`bytebrew_is_sdk_in_build()` tells whether the SDK made it into a build.

### The options

| Option | |
|---|---|
| Android / iOS / Web game ID, SDK key | from ByteBrew's dashboard. Empty: give `game_id` and `sdk_key` to `bytebrew_start` |
| Web SDK file | where HTML5 loads ByteBrew's script from. Default `ByteBrewSDK.js` (an Included File) |
| Push notifications (Android) | adds Firebase Cloud Messaging and the notification permission, for `bytebrew_start_push` |
| Remove the advertising ID permission (Android) | for games made for children. It removes it from every other library too |

## 3. Start

```gml
bytebrew_start({}, function (_r) {
    if (!_r.success) show_debug_message("ByteBrew: " + _r.message);
});
```

- Call it once, **after the player agreed to analytics where the law asks for it**: ByteBrew's SDK has no consent switch, and it sends
  the session as soon as it starts.
- All options may be left out: `game_id`, `sdk_key` (default: the extension's options), `build_version` (default `GM_version`),
  `sdk_url` (HTML5).
- The callback comes once: `{ success, code, code_name, message, pretend }`.
- Events sent before the SDK is ready wait and go out once it is. On HTML5 the start loads ByteBrew's script, which takes a moment.

## 4. Events

```gml
bytebrew_send_event("tutorial_done");
bytebrew_send_event("shop_opened", "main_menu");          // a text
bytebrew_send_event("coins", 250);                         // a number
bytebrew_send_event("level_done", { level: 3, stars: 2, weapon: "bow" });
bytebrew_send_progression(ByteBrewProgression.Completed, "Level", "1-3", 120);
bytebrew_set_custom_data("vip", true);                     // Android, iOS
```

- **Names, keys and texts have no spaces, dots or colons**: ByteBrew drops such events. GMByteBrew refuses them with
  `InvalidArgument` and says why (`bytebrew_get_last_error()`).
- A struct's numbers must be whole (no dots). Send a fraction as the event's own value instead.
- On Android and iOS a struct becomes ByteBrew's `key=value;` text; on HTML5 it goes as an object.
- Progression and custom data are not in ByteBrew's web SDK: on HTML5 they answer `NotSupported`.

## 5. Remote configs and A/B tests

```gml
bytebrew_load_remote_configs(function (_r) {
    if (_r.success) speed = real(bytebrew_get_remote_config("enemy_speed", "4"));
});
```

- Values come as texts. Until they come, and for players in a test's control group, `bytebrew_get_remote_config` gives the default.
- Several calls before the answer share one request. The callback comes once, also when nothing comes in time (`Timeout`,
  default 15 seconds).
- Don't hold back play for them: start with the defaults.

## 6. Purchases and ads (Android, iOS)

```gml
bytebrew_send_purchase({ item_id: "gems_100", currency: "USD", amount: 4.99, category: "Currencies" });

// with the store's receipt, ByteBrew checks it
bytebrew_send_purchase({ item_id: "gems_100", currency: "USD", amount: 4.99, receipt: _receipt, signature: _signature },
    function (_r) { show_debug_message($"valid {_r.valid}: {_r.message}"); });

bytebrew_send_ad_event(ByteBrewAdType.Reward, { provider: "AdMob", unit: "rewarded_main", location: "level_end", revenue: 0.012 });
```

- Send each purchase once, with a check or without, never both.
- `receipt`: Android, the purchase's JSON from Google Play (with its `signature`); iOS, the app receipt in Base64.
- `revenue` is in US dollars, as your ad network reports it.
- None of these is in ByteBrew's web SDK: on HTML5 they answer `NotSupported`.

## 7. Consent, stopping, push

- `bytebrew_stop_tracking()` stops all sending, for a player who says no; `bytebrew_restart_tracking()` sends again.
  `bytebrew_is_tracking()` tells which.
- Ask before starting where the law asks for it (GDPR in Europe, and the rules of the store or portal). On iOS, ByteBrew does not ask
  Apple's tracking question for you.
- `bytebrew_start_push()` (Android, iOS) starts ByteBrew's push notifications. Android needs the option *Push notifications* and
  Firebase set up for your game as ByteBrew's push guide says; iOS needs the push capability in your app.

## 8. HTML5 and CrazyGames

- The script loads at `bytebrew_start`, not with the page, so it never slows the first frame.
- If it cannot load (file missing, blocked by an ad blocker, no network) the start's callback gets `SdkError`, and the other calls
  answer `NotStarted`. The game goes on.
- The start is done when ByteBrew's server confirms it: a wrong game ID or key, no network or a blocker give `SdkError` after
  20 seconds. ByteBrew drops events sent before its start, and while it starts a new session when the page comes back after being
  hidden: GMByteBrew holds them meanwhile and sends them after.
- A player who turned tracking off keeps that choice in a cookie: on the next visit the start answers `Ok` with
  `bytebrew_is_tracking()` false, and `bytebrew_restart_tracking()` turns it on again.
- ByteBrew's web SDK sets cookies and talks to ByteBrew's servers.
- **CrazyGames** (its developer pages, read 2026-12-22): it recommends ByteBrew and asks you to invite `bytebrew@crazygames.com` as a
  data partner. You are responsible for consent: a privacy notice the player can read, no pop-up that blocks play. It has no rule
  against third-party analytics or scripts from elsewhere. External links and ads are not allowed. Gameplay must start within
  20 seconds. A site lock must allow `*.crazygames.com` and `capacitor://*.crazygames.com`.

## 9. The pretend mode

For building and testing without an account, a key, ByteBrew's file or network, on every system:

```gml
bytebrew_pretend_enable(true);       // before bytebrew_start
bytebrew_pretend_setup({ remote_configs: { enemy_speed: "6" }, purchase_valid: true, seconds: 0.5 });
bytebrew_start();
// ...
var _calls = bytebrew_pretend_get_calls();   // what would have gone to ByteBrew: [{ name, data }, ...]
```

`bytebrew_pretend_setup` fields, all optional: `remote_configs`, `configs_answer` (false: none come), `purchase_valid`, `start_fails`,
`user_id`, `seconds` (how long an answer takes). The pretend mode answers as the system the game runs on: on HTML5, purchases answer
`NotSupported` as they would for real.

## 10. Every function

All functions that send return a `ByteBrewStatus`. `bytebrew_get_last_error()` has the reason of the last failure.

| Function | |
|---|---|
| `bytebrew_start([options], [callback])` | starts ByteBrew (section 3) |
| `bytebrew_is_started()` | the SDK is ready |
| `bytebrew_send_event(name, [value])` | value: nothing, a text, a number or a struct |
| `bytebrew_send_progression(status, environment, stage, [value])` | `ByteBrewProgression.Started`, `Completed`, `Failed`. Android, iOS |
| `bytebrew_set_custom_data(key, value)` | a text, a number or true / false. Android, iOS |
| `bytebrew_send_ad_event(type, [ad])` | `ByteBrewAdType.Interstitial`, `Reward`, `Banner`; ad: `provider`, `unit`, `location`, `revenue`. Android, iOS |
| `bytebrew_send_purchase(purchase, [callback], [seconds])` | `item_id`, `currency`, `amount`, `category`, `store`, `receipt`, `signature`. Android, iOS |
| `bytebrew_load_remote_configs(callback, [seconds])` | callback `{ success, code, code_name, message, loaded, pretend }` |
| `bytebrew_has_remote_configs()` | they came |
| `bytebrew_get_remote_config(key, default)` | a text |
| `bytebrew_get_user_id()` | ByteBrew's ID of this player, "" before the start |
| `bytebrew_stop_tracking()`, `bytebrew_restart_tracking()`, `bytebrew_is_tracking()` | section 7 |
| `bytebrew_start_push()` | Android, iOS |
| `bytebrew_is_supported()` | this system has a ByteBrew SDK (HTML5, Android, iOS) |
| `bytebrew_is_sdk_in_build()` | ByteBrew's file is in this build |
| `bytebrew_get_version()`, `bytebrew_get_last_error()`, `bytebrew_status_name(code)` | |
| `bytebrew_pretend_enable(on)`, `bytebrew_is_pretending()`, `bytebrew_pretend_setup(answers)`, `bytebrew_pretend_get_calls()`, `bytebrew_pretend_clear_calls()` | section 9 |

### `ByteBrewStatus`

| Name | Value | |
|---|---|---|
| `Ok` | 0 | |
| `NotSupported` | -1 | no SDK on this system, or the call is not in this system's SDK |
| `NotStarted` | -2 | call `bytebrew_start` first |
| `InvalidArgument` | -3 | `bytebrew_get_last_error()` says which |
| `NoSdk` | -4 | ByteBrew's file is not in this build (section 2) |
| `SdkError` | -5 | the SDK failed; `bytebrew_get_last_error()` has its words |
| `NoKeys` | -6 | no game ID or SDK key for this system |
| `AlreadyStarted` | -7 | |
| `Timeout` | -8 | no answer in time |
| `TrackingStopped` | -9 | `bytebrew_stop_tracking` was called: nothing is sent |

## 11. When something does not work

- **`NoSdk`**: ByteBrew's .aar or framework is not in the build. Run `tools/add_bytebrew_sdk.py` with GameMaker closed, and build again.
- **HTML5 `SdkError` at the start**: the script did not load, or ByteBrew did not confirm the start in 20 seconds (the browser's
  console shows ByteBrew's own messages). Is `ByteBrewSDK.js` in the Included Files, and is the option *Web SDK file*
  its name? The browser's console shows the address it tried. An ad blocker may block it too.
- **`NoKeys`**: fill in the options of this platform, or give `game_id` and `sdk_key` to `bytebrew_start`.
- **Nothing in ByteBrew's dashboard**: events can take a while to show. Check that the game ID and key are of this platform, and that
  `bytebrew_is_tracking()` is true.
- **An event is refused**: a name, key or text with a space, dot or colon. `bytebrew_get_last_error()` names it.
