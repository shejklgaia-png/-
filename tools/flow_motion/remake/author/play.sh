#!/bin/bash
# 袈裟斬りを実際のゲームで通して撮る: play.sh 名前 → out/pg/名前_game, 名前_left (1コマごと)
cd /home/user/flowwork/author; python3 put1.py $1 || exit 1
G=/home/user/tools_dl/godot/Godot_v4.7.2-stable_linux.x86_64; O=/home/user/flowwork/out/pg; mkdir -p $O; rm -rf $O/$1_game $O/$1_left; cd ../game
shot(){ timeout 100 xvfb-run -a $G --path . --audio-driver Dummy --rendering-driver opengl3 --resolution $3 --fixed-fps 60 res://tools/flow_motion/film.tscn -- out=$O cam=$1 seq=K step=1 frames=$O/$N_$4_$1 after=16 $2 > $O/$4_$1.log 2>&1; }
(shot game "log=$O/$1.json" 1080x1080 $1 & shot left zoom=50 720x720 $1 & wait) 2>/dev/null; grep -h "SCRIPT\|FILM" $O/$1_*.log | cut -c1-90; ls $O/$1_game | wc -l
