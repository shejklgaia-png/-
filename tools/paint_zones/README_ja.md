# 塗装7区分のデータを作る道具

塗装画面の7区分（装甲・副装甲・フレーム・副フレーム・キーカラー・アクセント・ジョイント）が、機体のどこにあたるかを決める。
作るもの：

- `assets/sera_paint_zone_data.gd`：材質と区分の表、元の色
- `assets/paint_zones/*.res`：1枚の絵に区分が混ざる機体や武器の「区分図」（1画素ごとに区分番号0〜7）
- `assets/sera_paint_weapon_data.gd`：武器の材質と区分の表、元の色（下の「武器」）

## 新しい機体を足した時

何もしなくても塗れる。材質名（`armor` `armorsub` `frame` `framesub` `accent` `glow` `core` など）と元の色から、ゲームが区分を決める。
次の時だけ、`bake.py` に決まりを足して作り直す。

- 1枚の絵の中に、装甲・フレーム・差し色が混ざっている → 機体セットと同じ名前の関数を足す
- 材質名からは区分が分からない、または違う区分にしたい → `MATERIALS` に1行足す

キーカラーは、正面から見て分かる所に置く。

`ready.json` にある機体（うさぎの5機と大盾、ベテラン）は、機体の制作の時に区分図まで作ってある。`bake.py` は計算し直さず、`ready.json` の値を表へ写す。区分図は `assets/paint_zones/` の物をそのまま使う。

## 手順

```sh
W=$(mktemp -d)   # 作業フォルダ。リポジトリの外に置く
godot --path . -s tools/paint_zones/zones.gd -- export=$W        # 画面が要る。無い環境では xvfb-run を付ける
python3 tools/paint_zones/bake.py $W 機体セット名 --preview       # $W/preview_機体セット名.png で見て直す（左2つが元の色、右2つが区分）
python3 tools/paint_zones/bake.py $W                             # 全機体。表を書き換える（約30秒）
godot --headless --path . -s tools/paint_zones/zones.gd -- pack=$W  # 区分図を assets/paint_zones/ へ
```

Pythonの numpy と Pillow を使う。区分番号の並びは `scripts/sera_paint_zones.gd` の `ZONES` と同じ。
関節（ひじ・ひざ・首・手首・足首の骨に付いたフレーム）をジョイントにする決まりは、`bake.py` と `sera_paint_zones.gd` の両方にある。変える時は揃える。

## 武器

新しい武器も、何もしなくても塗れる。材質名が `weapons.py` の `COMMON`（`main` `plate` `steel` `gold` `grip` など）にあればその区分、無ければ材質名と元の色から決まる。
違う区分にしたい時は `SETS` に、1枚の絵に全部の色が入っている時は `MAPS` に足して、作り直す。
`ready.json` に `weapon_r`・`weapon_l` の区分図がある武器は、その値をそのまま写す。

```sh
W=$(mktemp -d)
godot --path . -s tools/paint_zones/zones.gd -- export-weapons=$W   # 画面が要る。無い環境では xvfb-run を付ける
python3 -B tools/paint_zones/weapons.py $W                          # 表を書き換える（約10秒）。区分の決まりが無い材質があれば止まる
godot --headless --path . -s tools/paint_zones/zones.gd -- pack=$W   # 区分図を assets/paint_zones/ へ（MAPS を変えた時だけ）
```
