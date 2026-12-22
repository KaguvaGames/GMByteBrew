#!/bin/bash
# Tests the HTML5 glue (extensions/GMByteBrew/GMByteBrew.js) without GameMaker, in a local headless Edge:
#     bash tools/web/run_glue_test.sh [ByteBrewSDK.js of npm bytebrew-web-sdk]
# Always against the stand-in SDK (tests/web/ByteBrewSDK_mock.js). With ByteBrew's real file too, but with empty keys only:
# then ByteBrew's SDK does not start and sends nothing (the test checks that). The real file is only copied into a temporary
# folder: it never goes into this repository.
set -u
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
REAL="${1:-}"
W="$(mktemp -d)"; trap 'kill $SERVER 2>/dev/null; rm -rf "$W"' EXIT
mkdir -p "$W/site"
cp "$ROOT/source/GMByteBrew_gml/extensions/GMByteBrew/GMByteBrew.js" "$ROOT/tests/web/ByteBrewSDK_mock.js" "$ROOT/tests/web/glue_selftest.html" "$W/site/"
[ -n "$REAL" ] && cp "$REAL" "$W/site/ByteBrewSDK.js"
printf '{"timeout": 60000, "pre": [], "steps": [{"until": "GLUE RESULT=", "timeout": 45000}]}\n' > "$W/plan.json"
PORT=$((20000 + RANDOM % 9000))
python -m http.server $PORT --bind 127.0.0.1 --directory "$W/site" > "$W/serve.log" 2>&1 & SERVER=$!
sleep 2
FAILED=0
run() { # name query
    node "$ROOT/tools/web/bb_cdp.mjs" "http://localhost:$PORT/glue_selftest.html?$2" "$W/$1" "$W/plan.json" > /dev/null 2>&1
    echo "== $1"; grep -E "GLUE (FAIL|checks|RESULT)|\[exception\]" "$W/$1/console.txt" | sed 's/^ *[0-9.]* //'
    grep -q "GLUE RESULT=PASS" "$W/$1/console.txt" || FAILED=1
}
run mock "sdk=ByteBrewSDK_mock.js"
run mock_tracking_off "sdk=ByteBrewSDK_mock.js&cookieoff=1"
if [ -n "$REAL" ]; then
    run real_empty_keys "sdk=ByteBrewSDK.js&real=1"
    run real_tracking_off "sdk=ByteBrewSDK.js&real=1&cookieoff=1"
fi
[ $FAILED = 0 ] && echo "ALL PASS" || echo "SOME FAILED"
exit $FAILED
