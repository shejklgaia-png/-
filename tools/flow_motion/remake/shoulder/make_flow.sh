#!/bin/bash
# 大きい斬り(フロウ・ヘヴィ)の表を作り直す: make_flow.sh 出力.gd
# 元は、肩を入れる前の表(v782 = 55bf3162 の assets/arms/poses.gd)
set -e
cd "$(dirname "$0")"; w=$(mktemp -d)
git show 55bf3162:assets/arms/poses.gd > "$w/arms.gd"
python3 lean_flow.py "$w/arms.gd" "$1"
