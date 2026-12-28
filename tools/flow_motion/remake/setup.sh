#!/bin/bash
# 作業の場所 /home/user/flowwork を作る。使い方: bash tools/flow_motion/remake/setup.sh Godotの実行ファイル [今のゲームとして比べるコミット]
# game/=この枝の写し(ここで試す)  gbase/=main の写し(今のゲーム。比べる元。書き換えない)  author/=作る・測る道具  out/=計算の結果
set -e
G=$1; OLD=${2:-origin/main}; HERE=$(cd "$(dirname "$0")" && pwd); REPO=$(git -C "$HERE" rev-parse --show-toplevel); W=/home/user/flowwork
[ -x "$G" ] || { echo "Godot 4.7.2 の実行ファイルを指定する"; exit 1; }
[ -e $W ] && { echo "$W がもうある。中を見てから、名前を変えるか消す"; exit 1; }
mkdir -p $W/{game,gbase,out/pg,out/kf,author/cache}
git -C "$REPO" archive HEAD | tar -x -C $W/game; git -C "$REPO" archive "$OLD" | tar -x -C $W/gbase
cp -r "$HERE"/author/. $W/author/; cp -r "$HERE"/view $W/view
for x in "$HERE"/data/*.xz; do xz -dc "$x" > $W/out/$(basename "$x" .xz); done
cp "$HERE"/data/kf/*.pkl $W/out/kf/; mkdir -p $W/out/ok; cp $W/out/w_*.pkl $W/out/ok/
sed -i "s#/home/user/tools_dl/godot/Godot_v4.7.2-stable_linux.x86_64#$G#" $W/author/*.sh
for d in game gbase; do (cd $W/$d && timeout 1500 "$G" --headless --import > $W/out/import_$d.log 2>&1) & done; wait
echo "できた: $W。確かめ方: cd $W/author && bash rebuild.sh  (3つとも「同じ」なら、本体の動きを作り直せている)"
