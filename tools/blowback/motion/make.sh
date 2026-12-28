#!/bin/bash
# 3つの動きの表 assets/sera_blowback_data.gd を作り直す。numpy と scipy が要る。約1分。
# 途中の結果は、毎回新しい作業フォルダーに置く
set -e
here=$(cd "$(dirname "$0")" && pwd); work=$(mktemp -d); cd "$work"
python3 "$here/anim2.py"             # 吹っ飛び、ノックダウン(と、使っていない前の倒れ込み)
python3 "$here/axis.py" C            # 3回目の倒れ込み
python3 "$here/bake.py" anim_C.json "${1:-$here/../../../assets/sera_blowback_data.gd}"
echo "途中の結果: $work"
