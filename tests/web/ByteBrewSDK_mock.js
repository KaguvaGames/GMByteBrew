// A stand-in for ByteBrew's web SDK (npm bytebrew-web-sdk), for GMByteBrew's HTML5 self-test only. It is NOT ByteBrew's code:
// it has the same functions as ByteBrew's TypeScript declaration (dist/types/ByteBrew.d.ts of 1.0.1), sends nothing and keeps
// every call in window.__bbMock.calls. It copies what the real 1.0.1 does, as seen in a browser on 2026-12-22:
// - the bundle puts window.ByteBrewSDK = { ByteBrew };
// - initializeByteBrew never throws. Without both IDs it only logs. It is done when ByteBrew's server answers, so
//   isByteBrewInitialized() turns true a moment later (here 300 ms), and events sent before that are dropped;
// - stopTracking / restartTracking keep the choice in the cookie bb_tr_on, and a later start with "false" does not start;
// - loadRemoteConfigs needs only the game ID, and calls back only when configs came.
(function () {
    "use strict";
    var mock = window.__bbMock = { calls: [], configs: { color: "blue" }, dropped: 0 };
    var state = { initialized: false, configsSet: false, tracking: true, appID: "", userID: undefined };
    function log(text) { if (typeof console !== "undefined") console.log(text); }
    function note(name, args) {
        mock.calls.push({ name: name, args: Array.prototype.slice.call(args) });
        log("BBMOCK " + name + " " + JSON.stringify(Array.prototype.slice.call(args)));
    }
    function cookie() { var m = /(?:^|;\s*)bb_tr_on=([^;]*)/.exec(document.cookie || ""); return m ? m[1] : ""; }
    function setCookie(on) { document.cookie = "bb_tr_on=" + (on ? "true" : "false") + "; path=/"; }
    var ByteBrew = {
        initializeByteBrew: function (appID, appKey, appVersion) {
            note("initializeByteBrew", arguments);
            if (state.initialized) return;
            if (!appID || !appKey) { log("BBMOCK init failed: missing IDs"); return; }
            state.tracking = cookie() !== "false";
            if (!state.tracking) { log("BBMOCK tracking is off: not initializing"); return; }
            state.appID = appID;
            state.userID = "mock-user-42";
            setTimeout(function () { state.initialized = true; log("BBMOCK initialized"); }, 300);
        },
        isByteBrewInitialized: function () { return state.initialized; },
        newCustomEvent: function (eventName, value) {
            if (!(state.initialized && state.tracking)) { mock.dropped++; note("DROPPED newCustomEvent", arguments); return; }
            note("newCustomEvent", arguments);
        },
        loadRemoteConfigs: function (onConfigsLoaded) {
            note("loadRemoteConfigs", []);
            if (!state.appID) return;
            setTimeout(function () {
                state.configsSet = true;
                onConfigsLoaded(new Map(Object.entries(mock.configs)));
            }, 200);
        },
        retreiveRemoteConfigValue: function (key, defaultValue) {
            return (state.configsSet && Object.prototype.hasOwnProperty.call(mock.configs, key)) ? mock.configs[key] : defaultValue;
        },
        hasRemoteConfigsBeenSet: function () { return state.configsSet; },
        restartTracking: function () {
            note("restartTracking", arguments);
            state.tracking = true; setCookie(true);
            if (!state.initialized && state.appID) setTimeout(function () { state.initialized = true; }, 300);
        },
        stopTracking: function () { note("stopTracking", arguments); state.tracking = false; setCookie(false); },
        getUserID: function () { return state.userID; }
    };
    // as ByteBrew's own session end when the page is hidden, and its new start when it comes back
    mock.newSession = function () { state.initialized = false; setTimeout(function () { state.initialized = true; }, 300); };
    window.ByteBrewSDK = { ByteBrew: ByteBrew };
})();
