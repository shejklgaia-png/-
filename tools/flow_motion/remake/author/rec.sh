#!/bin/bash
# 実ゲームで並びを通して、関節と剣の実際の位置を1コマずつ記録する: rec.sh 出力の頭 "コンボ:腕[:武器:グループ]:並び" …  3本ずつ同時
G=/home/user/tools_dl/godot/Godot_v4.7.2-stable_linux.x86_64; O=/home/user/flowwork/out/pg; H=$1; shift; cd /home/user/flowwork/${GAME:-game}; export G O H; mkdir -p $O/rec
one(){ IFS=: read -r c a w g q <<<"$1"; [ $c = NORMAL ] && c2=NORMAL; n=${H}_${c}_$a${w:+_$w}_${q//,/}; timeout 110 xvfb-run -a $G --path . --audio-driver Dummy --rendering-driver opengl3 --resolution 160x160 --fixed-fps 60 res://tools/flow_motion/film.tscn -- out=$O/rec cam=left seq=$q step=200 after=${AFT:-4} arms=$a combo=$c ${w:+weapon=$w group=$g} log=$O/$n.json ${X:-} > $O/rec/$n.log 2>&1; echo "$n 誤り$(grep -c 'SCRIPT ERROR' $O/rec/$n.log) $(grep -o 'FILM.*' $O/rec/$n.log)"; }
export -f one; printf '%s\n' "$@" | xargs -P 3 -I{} bash -c 'one {}'
