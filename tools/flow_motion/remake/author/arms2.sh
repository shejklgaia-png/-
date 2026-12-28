#!/bin/bash
# ほかの腕・武器で、並びを通して記録だけ取る（2本ずつ）: arms2.sh 並び(K,U+K,SR) 腕[:武器:グループ] …  → out/pg/a2_腕[_武器].json
G=/home/user/tools_dl/godot/Godot_v4.7.2-stable_linux.x86_64; O=/home/user/flowwork/out/pg; Q=$1; shift; cd /home/user/flowwork/game; export G O Q
one(){ IFS=: read -r a w g Q <<<"$1"; n=$a${w:+_$w}_${Q//,/}; timeout 100 xvfb-run -a $G --path . --audio-driver Dummy --rendering-driver opengl3 --resolution 160x160 --fixed-fps 60 res://tools/flow_motion/film.tscn -- out=$O/a2 cam=left seq=$Q step=200 after=4 arms=$a ${w:+weapon=$w group=$g} log=$O/a2_$n.json > $O/a2_$n.log 2>&1; echo "$n $(grep -c 'SCRIPT ERROR' $O/a2_$n.log)"; }
export -f one; mkdir -p $O/a2; for q in ${Q//+/ }; do for a in "$@"; do IFS=: read -r x w g <<<"$a"; echo "$x:$w:$g:$q"; done; done | xargs -P 2 -I{} bash -c 'one {}'
