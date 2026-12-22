#!/bin/bash
# From the laptop: copies the project to the Windows PC, compiles it there with Igor and runs the self-test in its desktop session.
#     bash tools/windows/on_windowspc.sh [folder for the log and pictures]
cd "$(dirname "$0")/../.." || exit 1
OUT="$(realpath -m "${1:-_work/windows}")"; mkdir -p "$OUT"; SRC="${2:-source}"   # SRC: another folder that holds GMByteBrew_gml
W='C:\GMByteBrew_work'
ssh windowspc "(if exist $W\\GMByteBrew rmdir /s /q $W\\GMByteBrew) & mkdir $W\\GMByteBrew" >/dev/null 2>&1
tar cf - --exclude=out --exclude=third_party --exclude="*.zip" --transform "s,^GMByteBrew_gml,source/GMByteBrew_gml," tools/windows -C "$SRC" GMByteBrew_gml | ssh windowspc "cd /d $W\\GMByteBrew && tar xmf -"
ssh windowspc "powershell -NoProfile -ExecutionPolicy Bypass -File $W\\GMByteBrew\\tools\\windows\\bb_task.ps1 -Root $W\\GMByteBrew -Work $W\\work" | tee "$OUT/windows.txt" | grep -vE "^PASS" | head -60
scp -q "windowspc:C:/GMByteBrew_work/work/out/gmbytebrew_autotest_*" "$OUT/" 2>/dev/null
ls "$OUT"
