#!/bin/bash
# 確認ページ用に、左=今・右=新しい を横に並べた動画を作る: pgvid.sh 名前 新 前 始めのコマ [コマ数]
P=/home/user/flowwork/out/pg; S=$P/${SITE:-site2}; mkdir -p $S; F=/usr/local/bin/ffmpeg; n=$1
for c in game left; do
  [ $c = game ] && V="${GC:-crop=720:620:230:170}" || V="crop=720:620:0:50"
  $F -y -v error -framerate 60 -start_number $4 -i "$P/$3_$c/%04d.jpg" -framerate 60 -start_number $4 -i "$P/$2_$c/%04d.jpg" -filter_complex "[0]$V[a];[1]$V[b];[a][b]hstack,format=yuv420p" ${5:+-frames:v $5} -c:v libx264 -crf 22 -preset fast -g 10 -movflags +faststart $S/$n-$c.mp4 &
done; wait; ls -la $S/$n-*.mp4 | awk '{print $5,$9}'
