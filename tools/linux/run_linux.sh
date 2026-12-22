#!/bin/bash
# Compiles the demo for Linux on the Windows PC (Git Bash there; no Linux device needed) and runs the self-test in the Ubuntu
# machine's desktop (lxrun).   bash tools/linux/run_linux.sh [output folder]
# Needs C:/GMByteBrew_work/linux_runner.zip there: "linux/runner.zip" of GameMaker's runtime.
cd "$(dirname "$0")/../.." || exit 1
OUT="${1:-_work/linux}"; rm -rf "$OUT"; mkdir -p "$OUT"; W='C:\GMByteBrew_work\lin'
ssh windowspc "(if exist $W rmdir /s /q $W) & mkdir $W\\src" >/dev/null 2>&1
tar cf - -C source --exclude=out --exclude=third_party --exclude='*.zip' GMByteBrew_gml -C ../tools/linux compile_on_pc.sh | ssh windowspc "cd /d $W\\src && tar xmf -" 2>/dev/null
ssh windowspc '"C:\Program Files\Git\bin\bash.exe" /c/GMByteBrew_work/lin/src/compile_on_pc.sh' 2>/dev/null
ssh windowspc 'type C:\GMByteBrew_work\lin\lx.tar' 2>/dev/null | ssh ubuntuvm 'rm -rf ~/run/gmbytebrew; mkdir -p ~/run/gmbytebrew && tar xf - -C ~/run/gmbytebrew && chmod +x ~/run/gmbytebrew/GMByteBrew && echo GMByteBrew > ~/run/gmbytebrew/.program' 2>/dev/null
ssh ubuntuvm 'LXRUN_TIMEOUT=240 lxrun gmbytebrew GMBYTEBREW_AUTOTEST=1 </dev/null' > "$OUT/linux.txt" 2>/dev/null
grep -vE "PASS \[" "$OUT/linux.txt" | tail -25 | cut -c1-300
ssh ubuntuvm 'cd ~/.config/GMByteBrew && tar cf - gmbytebrew_autotest_*' 2>/dev/null | tar xf - -C "$OUT"
ssh ubuntuvm 'rm -rf ~/run/gmbytebrew ~/.config/GMByteBrew' 2>/dev/null; ssh windowspc "rmdir /s /q $W" >/dev/null 2>&1
