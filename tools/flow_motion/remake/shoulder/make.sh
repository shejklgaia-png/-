#!/bin/bash
# 大剣ノーマル3段の表を作り直す: make.sh 出力.gd
# 元は、肩を入れる前の表(v778 = 4f3abfa)。腰、脚、当たりのコマ、指の表は変えない
set -e
cd "$(dirname "$0")"; w=$(mktemp -d)
git show 4f3abfa:assets/wr05/poses.gd > "$w/base.gd"; git show 4f3abfa:assets/arms/poses.gd > "$w/arms.gd"
python3 lean.py "$w/base.gd" "$w/lean.gd" > /dev/null
python3 ret.py "$w/lean.gd" "$w/arms.gd" "$1" "$w/base.gd"
