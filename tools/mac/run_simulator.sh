#!/bin/bash
# Runs an app of bb_ios_build.sh in an iOS simulator of its own and waits for the self-test.
#     bash tools/mac/run_simulator.sh [app] [output folder] [seconds]
# tests/ios_helper.m turns the phone; this script then leaves the app and comes back. OFFLINE=1: as without network.
set -u
APP="${1:-/tmp/gmbytebrew_ios_sim/GMByteBrew.app}"; OUT="${2:-/tmp/gmbytebrew_ios_sim/out}"; MAX="${3:-420}"
SIM_NAME=gmbytebrew_autotest_sim; B=$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$APP/Info.plist")
rm -rf "$OUT"; mkdir -p "$OUT"
UDID=$(xcrun simctl list devices | grep " $SIM_NAME (" | head -1 | sed -E 's/.*\(([0-9A-F-]{36})\).*/\1/')
if [ -z "$UDID" ]; then
    RUNTIME=$(xcrun simctl list runtimes | grep -E "^iOS " | grep -v unavailable | grep -E "SimRuntime\.iOS-[0-9-]+$" | tail -1 | sed -E 's/.* - (com\.apple\.[^ ]+).*/\1/')
    TYPE=$(xcrun simctl list devicetypes | grep -E "^iPhone 17 \(" | head -1 | sed -E 's/.*\((com\.apple\.[^)]+)\).*/\1/')
    UDID=$(xcrun simctl create "$SIM_NAME" "$TYPE" "$RUNTIME")
fi
trap 'xcrun simctl shutdown "$UDID" 2>/dev/null; [ -n "${KEEP:-}" ] || xcrun simctl delete "$UDID" 2>/dev/null' EXIT
xcrun simctl boot "$UDID" 2>/dev/null; xcrun simctl bootstatus "$UDID" -b > /dev/null 2>&1
xcrun simctl uninstall "$UDID" "$B" 2>/dev/null
xcrun simctl install "$UDID" "$APP" || { echo "INSTALL FAILED"; exit 1; }
xcrun -sdk iphonesimulator clang -arch arm64 -mios-simulator-version-min=16.0 -dynamiclib -fobjc-arc -framework UIKit \
    -o "$OUT/helper.dylib" "$(dirname "$0")/../../tests/ios_helper.m" && codesign -f -s - "$OUT/helper.dylib" 2>/dev/null
export SIMCTL_CHILD_DYLD_INSERT_LIBRARIES="$OUT/helper.dylib" SIMCTL_CHILD_BB_TURN=1
[ -n "${OFFLINE:-}" ] && export SIMCTL_CHILD_BB_OFFLINE=1
xcrun simctl launch --console-pty "$UDID" "$B" > "$OUT/console.log" 2>&1 & LPID=$!
says() { for i in $(seq 1 60); do grep -q "BBHELPER $1" "$OUT/console.log" && return; sleep 0.5; done; }
shot() { xcrun simctl io "$UDID" screenshot "$OUT/$1.png" >/dev/null 2>&1; }
DATA=""; S=0; LEFT=
while [ $S -lt $MAX ]; do
    sleep 2; S=$((S + 2))
    [ -z "$DATA" ] && DATA=$(xcrun simctl get_app_container "$UDID" "$B" data 2>/dev/null)
    LOG=$(find "$DATA" -name gmbytebrew_autotest_log.txt 2>/dev/null | head -1)
    if [ -z "$LEFT" ] && [ -n "$LOG" ] && grep -q "READY FOR THE SCREEN" "$LOG"; then
        LEFT=1; shot upright; says turned; sleep 3; shot sideways; says "upright again"; sleep 3
        xcrun simctl launch "$UDID" com.apple.Preferences >/dev/null 2>&1; says left; sleep 5; shot away
        xcrun simctl launch "$UDID" "$B" >/dev/null 2>&1; sleep 2; shot back
    fi
    [ -n "$LOG" ] && grep -q "RESULT=" "$LOG" && break
    kill -0 $LPID 2>/dev/null || { echo "app ended"; break; }
done
sleep 2; shot end
xcrun simctl terminate "$UDID" "$B" 2>/dev/null; kill $LPID 2>/dev/null
grep BBHELPER "$OUT/console.log" | sort | uniq -c | head
if [ -n "${LOG:-}" ]; then cp "$LOG" "$OUT/"; grep -v "^PASS \[any\]" "$LOG" | cut -c1-600; else echo "NO LOG after ${S}s"; tail -30 "$OUT/console.log"; fi
