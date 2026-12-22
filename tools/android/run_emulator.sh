#!/bin/bash
# On the Mac mini: runs the self-test APK in the Android emulator.
#     bash run_emulator.sh <apk> <output folder>
# First with network, then without (ONLINE_ONLY=1 skips that). When the test says "READY FOR THE SCREEN", this script turns
# the phone and turns it back, then leaves the game and comes back. Closes the emulator if it opened it.
export ANDROID_HOME=~/Library/Android/sdk; A="$ANDROID_HOME/platform-tools/adb -s emulator-5554"
APK="$1"; O="$2"; P=$($ANDROID_HOME/build-tools/35.0.0/aapt2 dump packagename "$APK"); rm -rf "$O"; mkdir -p "$O"
L=~/emu/.lock; mkdir -p ~/emu   # the same lock as emu_run.sh
for i in $(seq 1 480); do mkdir $L 2>/dev/null && break; P0=$(cat $L/pid 2>/dev/null); [ -n "$P0" ] && ! kill -0 $P0 2>/dev/null && rm -rf $L; sleep 5; done
[ -d $L ] && [ ! -f $L/pid ] && echo $$ > $L/pid; [ "$(cat $L/pid 2>/dev/null)" = $$ ] || { echo "emulator busy"; exit 9; }
STARTED=
trap '$A shell "svc wifi enable; svc data enable; settings put system user_rotation 0" >/dev/null 2>&1; $A uninstall $P >/dev/null 2>&1; [ -n "$STARTED" ] && $A emu kill >/dev/null 2>&1; rm -rf $L' EXIT
# The emulator without a window (emu_start.sh needs a Terminal that answers)
UP=; booted() { $ANDROID_HOME/platform-tools/adb devices | grep -q "emulator-5554.*device" && [ "$($A shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ]; }
booted && UP=1
for i in 1 2; do
    [ -n "$UP" ] && break
    STARTED=1
    nohup $ANDROID_HOME/emulator/emulator -avd gmphone -no-window -gpu ${EMU_GPU:-host} -no-audio -no-snapshot -no-boot-anim -no-metrics > "$O/emulator.txt" 2>&1 </dev/null &
    for k in $(seq 80); do sleep 3; booted && { UP=1; break; }; done
    [ -n "$UP" ] || { $A emu kill >/dev/null 2>&1; kill $! 2>/dev/null; sleep 8; }
done
[ -n "$UP" ] || { echo "the emulator did not start"; exit 8; }
ACT=$($ANDROID_HOME/build-tools/35.0.0/aapt2 dump badging "$APK" 2>/dev/null | sed -n "s/^launchable-activity: name='\([^']*\)'.*/\1/p" | head -1)
shot() { $A exec-out screencap -p > "$O/$1.png"; }

one() { # name seconds
    $A uninstall $P >/dev/null 2>&1; $A install -r -g "$APK" 2>&1 | tail -1; $A logcat -c
    $A shell "settings put system accelerometer_rotation 0; settings put system user_rotation 0"
    $A shell am start -W -n "$P/$ACT" 2>&1 | grep -E "Status|Error"
    local E=$(( $(date +%s) + $2 )) TURNED= AGAIN=
    while [ $(date +%s) -lt $E ]; do
        sleep 2; $A logcat -d > "$O/$1.log" 2>/dev/null
        grep -q "done RESULT=" "$O/$1.log" && break
        if ! $A shell pidof $P >/dev/null; then
            # Just after the emulator's boot, Android changes its theme and makes the open app anew. GameMaker's runner ends
            # itself then (onDestroy). Only that case is tried again, once.
            if [ -z "$AGAIN" ] && grep -q "attempt kill of process in onDestroy" "$O/$1.log" && ! grep -q "start GMByteBrew" "$O/$1.log"; then
                AGAIN=1; echo "ended by Android's theme change after the boot: started again"; $A logcat -c
                $A shell am start -W -n "$P/$ACT" 2>&1 | grep -E "Status|Error"; continue
            fi
            echo "app gone"; break
        fi
        if [ -z "$TURNED" ] && grep -q "READY FOR THE SCREEN" "$O/$1.log"; then
            TURNED=1; shot $1_upright
            $A shell settings put system user_rotation 1; sleep 5; shot $1_sideways
            $A shell settings put system user_rotation 0; sleep 4
            $A shell input keyevent KEYCODE_HOME; sleep 6
            $A shell am start -n "$P/$ACT" >/dev/null 2>&1; sleep 2; shot $1_back
        fi
    done
    sleep 3; shot $1_end; $A logcat -d > "$O/$1.log"
    echo "== $1"; grep -E "FATAL|AndroidRuntime|UnsatisfiedLink|VerifyError|NoClassDef|GMByteBrew *: .*failed" "$O/$1.log" | head -8
    grep "yoyo" "$O/$1.log" | grep -E "FAIL|INFO|\[sdk\]|\[beside\]|checks:|RESULT|start GMByteBrew" | sed -E 's/^[0-9-]+ [0-9:.]+ +[0-9]+ +[0-9]+ //' | cut -c1-700; }
one online 420
[ -n "${ONLINE_ONLY:-}" ] || { $A shell "svc wifi disable; svc data disable"; sleep 5; one offline 420; }
