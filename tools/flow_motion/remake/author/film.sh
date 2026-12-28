#!/bin/bash
# 実際のゲームで通して撮る: film.sh 場所(game|gbase) 名前 並び(K,U) [ほかの指定…]  → out/pg/名前_game 名前_left と 名前.json
set -u
P=/home/user/flowwork/out/pg; N="${2:?名前が要る}"; cd "/home/user/flowwork/${1:?}"; Q="${3:?}"; shift 3; mkdir -p "$P"
rm -rf "/home/user/flowwork/out/pg/${N:?}_game" "/home/user/flowwork/out/pg/${N:?}_left"
G=/home/user/tools_dl/godot/Godot_v4.7.2-stable_linux.x86_64
shot(){ timeout 170 xvfb-run -a $G --path . --audio-driver Dummy --rendering-driver opengl3 --resolution $2 --fixed-fps 60 res://tools/flow_motion/film.tscn -- out=$P cam=$1 seq=$Q step=1 frames=$P/${N}_$1 after=${AFT:-16} "${@:3}" > $P/${N}_$1.log 2>&1; }
if [ -n "${ONECAM:-}" ]; then shot $ONECAM 720x720 log=$P/$N.json "$@"; else shot game 1080x1080 log=$P/$N.json "$@" & shot left 720x720 zoom=50 "$@" & wait; fi 2>/dev/null
grep -h "SCRIPT\|FILM" $P/${N}_*.log | cut -c1-200; ls -d $P/${N}_*
