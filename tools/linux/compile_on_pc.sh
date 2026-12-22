#!/bin/bash
# Runs on the Windows PC, started by run_linux.sh: GameMaker's asset compiler for Linux, packed with the runner into lx.tar
set -e
W=/c/GMByteBrew_work/lin; GN=GMByteBrew; G=$W/src/${GN}_gml
R='C:\ProgramData\GameMakerStudio2\Cache\runtimes\runtime-2024.14.4.268'
U=$(cygpath -w "$(dirname "$(ls "$APPDATA"/GameMakerStudio2/*/licence.plist | head -1)")")
mkdir -p $W/{c,o,pkg/assets}; export MSYS2_ARG_CONV_EXCL='*'
C=$(cygpath -w $W/c); O=$(cygpath -w $W/o); P=$(cygpath -w $G/$GN.yyp)
printf '[Linux]\r\nMachineType="x86_64"\r\n' > $W/o/options.ini; cp $W/o/options.ini $W/options.ini
A=(/c /mv=1 /zpex /iv=0 /rv=0 /bv=0 /j=4 "/gn=$GN" "/td=$C" "/cd=$C" "/rtp=$R" "/zpuf=$U" /prefabs= /projecttool= /m=linux /tgt=128 /nodnd /cfg=Default "/o=$O" /sh=True "/optionsini=$O\\options.ini" /cvm "/baseproject=$R\\BaseProject\\BaseProject.yyp" "$P")
X="$(cygpath -u "$R")/bin/assetcompiler/windows/x64/GMAssetCompiler.exe"
"$X" "${A[@]}" "/preprocess=$C" > $W/pre.log 2>&1 || { tail -30 $W/pre.log; exit 1; }
"$X" "${A[@]}" /bt=exe /rt=vm /arch=64 > $W/compile.log 2>&1 || { grep -a -i error $W/compile.log | head -30; exit 1; }
cp -r $W/o/. $W/pkg/assets/; [ -f $W/pkg/assets/$GN.unx ] && mv $W/pkg/assets/$GN.unx $W/pkg/assets/game.unx
unzip -q -o /c/GMByteBrew_work/linux_runner.zip -d $W/pkg; mv $W/pkg/runner $W/pkg/$GN
tar -C $W/pkg -cf $W/lx.tar .; echo compiled
