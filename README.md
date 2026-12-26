# GMByteBrew

**ByteBrew** is a free service for game analytics, remote configs and A/B tests. GMByteBrew connects GameMaker games to it on
**HTML5** (also inside CrazyGames), **Android** and **iOS**.

- Events with a text, a number or several values, progression, custom data about the player.
- Remote configs and A/B tests: values you change in ByteBrew's dashboard without a new build.
- Android and iOS: purchases (ByteBrew can check the receipt), ad revenue, push notifications.
- Stop and restart tracking, for example when the player says no.
- A **pretend mode** to build and test your game without an account or network, on every system.

**Not made or endorsed by ByteBrew.** You need your own ByteBrew account.

```gml
bytebrew_start();   // after the player agreed to analytics, where the law asks for it
bytebrew_send_event("level_done", { level: 3, stars: 2 });
bytebrew_load_remote_configs(function (_r) {
    if (_r.success) daily_weapon = bytebrew_get_remote_config("daily_weapon", "wooden_sword");
});
```

**[Guide](docs/GUIDE.md)**: setup, every function, CrazyGames, problems.

## When to use it

**A good choice for:**

- Web games on CrazyGames, which names ByteBrew among its partners, that want statistics and values changed from a dashboard.
- Phone games that want events, A/B tests, purchases and ad income in one free service.

**Better with something else:**

- Computer games: ByteBrew has no SDK there. GMGameAnalytics works on Windows, macOS and Linux.
- Projects that want everything in one import: ByteBrew's terms make you download its SDK yourself.
- A release with no time for testing: it has never been started with a real ByteBrew key.

## ByteBrew's SDK is not in this repository

ByteBrew's terms ([docs.bytebrew.io, terms of service](https://docs.bytebrew.io/BBSettings/termsservice)) do not allow sharing its SDK, and
whoever uses it accepts them. So you download it yourself, and you accept the terms yourself:

| System | ByteBrew's file | Where it goes |
|---|---|---|
| HTML5 | `dist/ByteBrewSDK.js` of the npm package [bytebrew-web-sdk](https://www.npmjs.com/package/bytebrew-web-sdk) 1.0.1 | an Included File of your game, or a web address in the extension's option *Web SDK file* |
| Android | `bytebrewlibrary-native.aar` of [ByteBrewAndroidSDK](https://github.com/ByteBrewIO/ByteBrewAndroidSDK) | `tools/add_bytebrew_sdk.py --aar` |
| iOS | `ByteBrew.xcframework` of [ByteBrewiOSSDK](https://github.com/ByteBrewIO/ByteBrewiOSSDK) | `tools/add_bytebrew_sdk.py --ios` |

Without the file the game still builds and runs: `bytebrew_start` answers `NoSdk` (`SdkError` on HTML5) and nothing is sent.

## Platforms

| Platform | What works |
|---|---|
| HTML5 | ByteBrew's web SDK: start, events, remote configs, player ID, stop and restart tracking. ByteBrew's web SDK has nothing else: the other calls answer `NotSupported` |
| Android 5.1 (API 22) or later | everything, with ByteBrew's Android library |
| iOS 15 or later | everything, with ByteBrew's iOS framework |
| Windows, macOS, Linux | no SDK (ByteBrew has none for them, nor a web API to send events to): every call answers `NotSupported`. The pretend mode works |

## CrazyGames

CrazyGames lists ByteBrew among its partners and recommends it for analytics. What its developer pages say (read 2026-12-22):

- Invite CrazyGames to your ByteBrew game as a data partner: `bytebrew@crazygames.com`
  ([partners](https://docs.crazygames.com/resources/partners/), [requirements](https://docs.crazygames.com/requirements/intro/)).
- **Consent is yours.** A game that collects personal data beyond the CrazyGames SDK's own needs a privacy notice or terms the player
  can read, not a pop-up that blocks play (*User Consent* in the technical requirements). Under the developer terms each of you is a
  separate data controller: you answer for GDPR. The CrazyGames SDK has no consent call to read. ByteBrew's web SDK sets cookies and
  sends the session at `bytebrew_start`, so start it only once your notice allows it, and call `bytebrew_stop_tracking()` when the
  player says no.
- No rule there forbids third-party analytics, scripts from a CDN, cookies or calls to other servers. External links and ads are not
  allowed: GMByteBrew shows neither.
- Gameplay within 20 seconds, and a small first download: GMByteBrew loads ByteBrew's script only at `bytebrew_start`, after the
  game has started. Don't wait for the remote configs before play.
- If your game has a site lock, allow `*.crazygames.com` (and `capacitor://*.crazygames.com` for their app).

Tested: the demo plays inside a page of `www.crazygames.com` that frames `games.crazygames.com`, as CrazyGames does (both names
mapped to a local server), with the same results as on its own.

## Test results

2026-12-22, GameMaker runtime 2024.14.4.268. **ByteBrew's SDK has never been started with a game ID and key**: no account was
used, and nothing ever reached ByteBrew. The tests use the pretend mode, the parts around the SDK, and on HTML5 a stand-in of
ByteBrew's web SDK written for these tests (`tests/web/ByteBrewSDK_mock.js`). It behaves as ByteBrew's real web SDK 1.0.1 does
(see below).

**ByteBrew's real web SDK file was loaded** (npm bytebrew-web-sdk 1.0.1, with the user's approval, empty keys only), and read in a
browser:
- Its global is `window.ByteBrewSDK.ByteBrew`, with the 9 functions of its type declarations. GMByteBrew finds it. Loading it sends
  nothing and sets no cookie.
- `initializeByteBrew` never throws. ByteBrew is started only when its server answers, and **events sent before that are
  dropped**. The same happens after the page was hidden (ByteBrew ends the session and starts a new one when the player comes
  back). So GMByteBrew reports the start as done only once ByteBrew confirms it (or `SdkError` after 20 seconds), and holds events
  while ByteBrew starts again.
- A player who turned tracking off keeps a cookie (`bb_tr_on`): on the next visit ByteBrew does not start, and does not keep the
  game ID, so its own `restartTracking` cannot start it. GMByteBrew starts with tracking off (`bytebrew_is_tracking()` false), and
  `bytebrew_restart_tracking()` starts ByteBrew with the IDs again.
- Remote configs need only the game ID, and ByteBrew answers only when they came: GMByteBrew's time limit covers the rest.

| Where | Checks | What ran |
|---|---|---|
| Windows | 65 passed, 0 failed | every function without an SDK, the pretend mode |
| macOS | 65 passed, 0 failed | the same |
| Linux (Ubuntu 24.04) | 65 passed, 0 failed | the same |
| HTML5, Edge | 80 passed, 0 failed | the same; a missing SDK file; the stand-in SDK: start, events of each kind, remote configs, player ID, stop and restart |
| HTML5, Edge, in a CrazyGames frame | 80 passed, 0 failed | the same, the game in an iframe of games.crazygames.com |
| HTML5 glue, without GameMaker (`tools/web/run_glue_test.sh`) | 32 passed, 0 failed | the stand-in: start, a new session, stop and restart, tracking off from an earlier visit; ByteBrew's real file with empty keys: found, the start fails after the time limit, nothing sent |
| iOS simulator (iOS 27.2) | 67 passed, 0 failed | the pretend mode; the native part without ByteBrew's framework |
| Android 15 emulator | 67 passed, 0 failed | the same, with and without network |
| Android 15 emulator, every option of the extension on | 67 passed, 0 failed | the same; push (Firebase) in the app, the advertising ID permission taken out |

The Java compiles without ByteBrew's library (it finds the SDK at run time). A test library put into `AndroidSource/libs-aar` was in
the finished APK.

### Not tried

- ByteBrew's SDK with a real game ID and key on any system, so nothing ever reached ByteBrew. A ByteBrew account and its dashboard.
- The real web SDK's answers from ByteBrew's server (a start, events, remote configs): only its file was loaded, with empty keys.
- A real phone, real purchases and receipt checks, real ads, push notifications.

### With a ByteBrew account: a checklist

Put your game ID and SDK key into the extension's options, add ByteBrew's file (above), and run the demo with *Use the real SDK and your keys*.

1. *Start ByteBrew*: a session arrives in the dashboard. Leave the game for a minute and come back.
2. Each button on the pages Events and Money arrives once, with the right values.
3. A remote config that you set in the dashboard shows on the page Configs.
4. *Stop sending*: nothing arrives any more. *Send again*: it arrives again.
5. Android and iOS: a test purchase with its receipt shows as checked. A test ad's revenue arrives once.
6. HTML5 inside CrazyGames (their developer preview): the same as 1 to 4.

## ByteBrew's own GameMaker extension

ByteBrew publishes one ([ByteBrewGameMakerSDK](https://github.com/ByteBrewIO/ByteBrewGameMakerSDK), 0.1.5, last change August 2024).
It covers Android and iOS only, and its Android code of 0.1.5 does not compile (a missing comma in `ByteBrewCaller.java`). GMByteBrew
adds HTML5 (and with it CrazyGames), callbacks, checks of every argument, time limits, the pretend mode, and runs on desktop without
errors. It uses none of that extension's code.

## The demo

`source/GMByteBrew_gml`: four pages with buttons for everything above, and a list of what would go to ByteBrew. It starts in the
pretend mode.

| ![Events](docs/pictures/events.png) | ![Money](docs/pictures/money.png) |
|---|---|

## Files

| Folder | |
|---|---|
| `source/GMByteBrew_gml/extensions/GMByteBrew` | the extension: `source/spec.gmidl`, Java, Objective-C++, JavaScript |
| `source/GMByteBrew_gml/scripts/GMByteBrew_*` | the GML side: functions, pretend mode, the HTML5 fix |
| `tests` | the HTML5 stand-in SDK and CrazyGames frame, the helper for the iOS simulator |
| `tools` | build and test scripts, `add_bytebrew_sdk.py` |

[HANDOFF.md](HANDOFF.md) is for whoever works on the extension. Licence: [LICENSE](LICENSE) (free, with the credit line
*Uses GMByteBrew by Kaguva Games*), [LICENSE-THIRD-PARTY.txt](LICENSE-THIRD-PARTY.txt).
