#!/bin/bash
# Builds the demo for HTML5 on the Windows PC, with the stand-in for ByteBrew's web SDK among its Included Files
# (tests/web/add_mock.py), and runs the self-test in a headless Edge on this machine, twice:
#   1. at http://localhost:<port>/index.html?autotest=1&bbmock=1
#   2. as on CrazyGames: the game in an iframe of games.crazygames.com inside a page of www.crazygames.com (Edge maps both
#      names to this machine; tests/web/crazygames_frame.html)
#     bash tools/web/run_web_pc.sh [output folder]
# Needs: python and node on this machine, Edge, the Windows PC (ssh windowspc) with GameMaker.
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"; O="${1:-$ROOT/_work/web}"; W='C:\GMByteBrew_work\web'
PS="powershell -NoProfile -ExecutionPolicy Bypass"
rm -rf "$O"; mkdir -p "$O"
python "$ROOT/tests/web/add_mock.py" "$O/proj/GMByteBrew_gml" > /dev/null || exit 1
ssh windowspc "(if exist $W rmdir /s /q $W) & mkdir $W\\src" >/dev/null 2>&1
tar cf - -C "$O/proj" GMByteBrew_gml | ssh windowspc "cd /d $W\\src && tar xmf -" 2>/dev/null
scp -q "$ROOT/tools/web/build_html5.ps1" windowspc:C:/GMByteBrew_work/ 2>/dev/null
ssh windowspc "$PS -File C:\\GMByteBrew_work\\build_html5.ps1 -Project $W\\src\\GMByteBrew_gml\\GMByteBrew.yyp -Out $W" 2>/dev/null
scp -q windowspc:C:/GMByteBrew_work/web/build.log windowspc:C:/GMByteBrew_work/web/out/game.zip "$O/" 2>/dev/null
ssh windowspc "rmdir /s /q $W" >/dev/null 2>&1
rm -rf "$O/proj"
[ -f "$O/game.zip" ] || { echo "BUILD FAILED"; grep -iE "error" "$O/build.log" | head -20; exit 1; }
mkdir -p "$O/site" && (cd "$O/site" && unzip -q ../game.zip) && cp "$ROOT/tests/web/crazygames_frame.html" "$O/site/"
echo "site: $(cd "$O/site" && find . -type f | sort | tr '\n' ' ')"
PORT=$((20000 + RANDOM % 10000))
python -m http.server $PORT --bind 127.0.0.1 --directory "$O/site" > "$O/serve.log" 2>&1 & SERVER=$!
trap 'kill $SERVER 2>/dev/null' EXIT
sleep 2
run() { # name url [edge flags]
    mkdir -p "$O/$1"
    EDGE_ARGS="$3" node "$ROOT/tools/web/bb_cdp.mjs" "$2" "$O/$1" "$ROOT/tools/web/plan_autotest.json"
    echo "== $1"; grep -E "\] (FAIL|INFO|start|done|checks)|BBMOCK|\[eval\]|\[exception\]|\[timeout\]|Unhandled|\[cdp-error\]" "$O/$1/console.txt" | cut -c1-400
    if grep -q "BBMOCK DROPPED" "$O/$1/console.txt"; then echo "FAIL: ByteBrew (the stand-in) dropped an event sent before it was ready"; fi
}
run localhost "http://localhost:$PORT/index.html?autotest=1&bbmock=1"
run crazygames "http://www.crazygames.com:$PORT/crazygames_frame.html?port=$PORT" "--host-resolver-rules=MAP *.crazygames.com 127.0.0.1"
