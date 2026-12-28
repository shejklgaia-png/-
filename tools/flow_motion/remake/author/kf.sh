#!/bin/bash
# 決めポーズを実際のゲームで撮る。使い方: kf.sh ポーズ名… (2つずつ同時)
G=/home/user/tools_dl/godot/Godot_v4.7.2-stable_linux.x86_64; O=/home/user/flowwork/out/kf; cd /home/user/flowwork/game
printf '%s\n' "$@" | xargs -P 3 -I{} timeout 80 xvfb-run -a $G --path . --audio-driver Dummy --rendering-driver opengl3 --resolution 1080x1080 --fixed-fps 60 res://tools/flow_motion/still.tscn -- list=$O/{}.json frames=$O zoom=62 2>&1 | grep "STILL\|YDATA"
