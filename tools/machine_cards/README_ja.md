# カスタマイズ画面の絵の作り方

カスタマイズの「機体」で並ぶカードと、機体を開いた時の左の絵は、**本編の3Dモデルを NEXUS の中でそのまま撮った静止画**（照明・陰影・枠線・立ち姿も NEXUS の物）。47体を同時に3Dで動かすとスマホに重いので、選ぶ所だけ静止画にしている。「自分の機体」「塗装」と、機体を開いた時の右側は、その場で動く本物の3D。

| 置き場所 | 中身 | 作る道具 |
| --- | --- | --- |
| `assets/machines/card/型式.webp` | 頭から腿までのカード（340×482） | `shoot.gd` → `build.py` |
| `assets/machines/full/型式.webp` | 全身（600×1000） | `shoot.gd` → `build.py` |
| `assets/machines/parts.gd` | 全身の絵のどこを押すとどの部位か | `shoot.gd` → `build.py`（自動。手で直さない） |
| `assets/ui/sera_equipment_icons/customize/型番.webp` | 部位と武器の絵（192px） | `icons.py`（512pxの装備アイコンを縮めるだけ） |

## いつ作り直すか

- **新しい機体を足した時・機体の見た目（形・色・大きさ）を変えた時**：下の1〜3。変わった機体だけでよい。
- **装備アイコン（512px）を足した時・撮り直した時**：下の2と3だけ。
- 作り忘れても画面は動く。カードが無い機体は胴部のアイコンで、192pxの絵が無い装備は512pxの原本で代わりに出る。一覧への登録は要らない（カタログから自動で並ぶ）。

## 手順

1. 撮る。1機およそ20秒。型式を書かなければ全機。`0 4` は「4つに分けた0番目」で、`0`〜`3` を同時に走らせると速い。
   ```
   xvfb-run -a -s "-screen 0 1440x3200x24" Godot4.7.2 --path . --audio-driver Dummy --rendering-driver opengl3 \
     --fixed-fps 60 --resolution 600x1000 -s tools/machine_cards/shoot.gd -- 撮った絵のフォルダ 0 4 TAR,SOH
   ```
   先に一度 `Godot4.7.2 --headless --path . --import` を通しておく。撮った絵のフォルダは空の物を使う。
2. 絵にする（`pip install numpy pillow`）。
   ```
   python3 tools/machine_cards/build.py 撮った絵のフォルダ .
   python3 tools/machine_cards/icons.py .
   ```
3. もう一度 `--import` を通す。**新しくできた `.webp.import` は、隣の物と同じく `compress/mode=1`・`detect_3d/compress_to=0`** に直してからもう一度通す（直さないと、無劣化で入って更新が大きくなる）。`compress/lossy_quality` は、機体が 0.86、装備が 0.88。

## 機体の並び

棚（重装・とがり・流線・うさぎ・さび・L型・ほね）は `scripts/sera_prototype_catalog.gd` の `KINDRED`。どこにも書いていない機体は「そのほか」の棚に自動で出る。武器の棚は同じファイルの `RACKS`。
