#!/bin/bash
# ほかの腕で袈裟斬りを撮り、当たりの前後の連続写真を作る: arms1.sh 名前 腕…
G=/home/user/tools_dl/godot/Godot_v4.7.2-stable_linux.x86_64; O=/home/user/flowwork/out/pg; N=$1; shift; cd /home/user/flowwork/game
for a in "$@"; do (timeout 110 xvfb-run -a $G --path . --audio-driver Dummy --rendering-driver opengl3 --resolution 480x480 --fixed-fps 60 res://tools/flow_motion/film.tscn -- out=$O/arm_$a cam=left zoom=46 seq=K step=3 from=34 wide=12 after=4 arms=$a log=$O/${N}_$a.json > $O/arm_$a.log 2>&1) & done; wait
