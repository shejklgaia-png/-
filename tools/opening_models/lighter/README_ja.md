# 映画の形を軽くする道具

ハイモデル版のオープニングで、画面にも影にも出ない面を省き、遠くの形と、輪郭線と影だけに使う軽い形を作る。
カメラ、演技、重機や背景の形を変えたら、作り直す。順番を守れば、同じ入力から同じ結果になる。

作業フォルダーを環境変数 `LIGHT` に入れる。中に `m/keep/` と `keep/`(省く前の `yard_road_high.scn` `yard_shell_high.scn` `HighProps_full.res` `ScrapEater_parts.scn`)を置く。`.gd` は `go(引数)` か `_ready` で動くので、それを付けた場面を1つ作って開く。

1. 省く前の形を入れた木で `see.gd`(引数 `film 0..3 枚数 コマのずらし`、`orbit`、`fight`、`sun`)を動かし、`gather.py film` などで見えた三角形を集める。窓は必ず9:16にする。違う形だとカメラの画角が変わり、端に映る面を落とす。
2. `keep.py`(背景と小物)、`arr.gd`(重機とクレートの形を書き出す)、`simp.py eater` と `simp.py crate`(面を減らす。`meshoptimizer` 0.2.30a0)。
3. `weld.gd`(重機を4つの網へ)、`cull.gd`(背景と小物)、`crlod.gd`(クレートの遠くの形)、最後に `thin.gd`(輪郭線と影の形)。
4. 省く前と後を、全編で同じコマどうし比べる。
