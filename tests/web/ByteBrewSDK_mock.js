// A stand-in for ByteBrew's web SDK (npm bytebrew-web-sdk), for GMByteBrew's HTML5 self-test only. It is NOT ByteBrew's code:
// it has the same functions as ByteBrew's TypeScript declaration (dist/types/ByteBrew.d.ts of 1.0.1), sends nothing and keeps
// every call in window.__bbMock.calls. Like the real bundle (a UMD module) it puts an object holding ByteBrew on window.
(function () {
    "use strict";
    var mock = window.__bbMock = { calls: [], configs: { color: "blue" } };
    var state = { initialized: false, configsSet: false, tracking: true };
    function note(name, args) {
        mock.calls.push({ name: name, args: Array.prototype.slice.call(args) });
        if (typeof console !== "undefined") console.log("BBMOCK " + name + " " + JSON.stringify(Array.prototype.slice.call(args)));
    }
    function need() { if (!state.initialized) throw new Error("ByteBrew mock: not initialized"); }
    var ByteBrew = {
        initializeByteBrew: function (appID, appKey, appVersion) {
            note("initializeByteBrew", arguments);
            if (!appID || !appKey) throw new Error("ByteBrew mock: missing IDs");
            state.initialized = true;
        },
        isByteBrewInitialized: function () { return state.initialized; },
        newCustomEvent: function (eventName, value) { need(); note("newCustomEvent", arguments); },
        loadRemoteConfigs: function (onConfigsLoaded) {
            need(); note("loadRemoteConfigs", []);
            setTimeout(function () { state.configsSet = true; onConfigsLoaded(mock.configs); }, 200);
        },
        retreiveRemoteConfigValue: function (key, defaultValue) {
            need();
            return (state.configsSet && Object.prototype.hasOwnProperty.call(mock.configs, key)) ? mock.configs[key] : defaultValue;
        },
        hasRemoteConfigsBeenSet: function () { return state.configsSet; },
        restartTracking: function () { note("restartTracking", arguments); state.tracking = true; },
        stopTracking: function () { note("stopTracking", arguments); state.tracking = false; },
        getUserID: function () { return "mock-user-42"; }
    };
    window.ByteBrewSDKMock = { ByteBrew: ByteBrew };
})();
