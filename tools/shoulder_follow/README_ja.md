# 肩が上腕に従っているかを測る道具

決まりは `docs/agent/RULES_MOTION_ja.md` の「肩は上腕に従って回す」。動きや映像を見せる前に、これで測り、止め絵と動画でも見る。制作用の測定で、CIや既存テストではない。Godot 4.7.2 と Python 3（numpy）が要る。

```bash
godot --headless --fixed-fps 60 --path . -s res://tools/shoulder_follow/battle.gd -- /tmp/b.json WHT/WHT/WHT/WHT/ARIA/AMB/AMB WHT/WHT/WHT/WHT/ARIA/K/AMB WHT/WHT/WHT/WHT/ARIA/GS/AMB
godot --headless --path . -s res://tools/shoulder_follow/film.gd -- /tmp/f.json        # 秒を2つ足すと、その間だけ
python3 tools/shoulder_follow/check.py /tmp/b.json [前の版の記録.json]
```

- **2026-12-31 から、肩アーマーは胴体の軸だけで回り、45度で止まる**（`scripts/sera_shoulder_slide.gd`）。下の「ずれは0度に近い」は、前の肩のままの機体だけに当てはまる。
- 組は 頭/胴/腕/脚/背中/右手/左手。形の違う頭と胴（ARIA、S13、VSP、NEON）に、直した腕だけを付けた組も流す。
- **見る所**：ずれの大きい順だけでなく、跳ねと逃げの大きい順でも必ず見る。ずれは、頭をよける時を除いて0度に近い。跳ねと逃げは、腕そのものの動きより大きくない。大きい所は、その前後8コマを撮って見る。
- 今のセラホワイトと破損外装（v768 の形）は、肩の骨に付く部品 `*_arms__Shoulder_*` の向きを記録する（2026-12-29 から）。口は部品の +X 向きなので、`check.py` の「ずれ」ではなく、上から見た口と上腕の角度で見る（`cover.py` と同じ見方）。目安は、大剣の構えで26度、片手剣の構えで12度。
- 装備の画面の見え方は `tools/flow_motion/hangar.tscn`（使い方は `hangar.gd` の先頭）。
- v774 の形のセラホワイトの値：戦闘はずれの中央0度、頭をよける時の最大27度。オープニングは中央0度、最大20度。前の版（v769）は中央38度、最大178度。
- `film.gd` は肩のほかに、手、足、頭、鉄骨の1コマの跳ねも並べる。
- 元の形のセラホワイト（WHT）が大剣で斬る間の肩当ては、`tools/flow_motion/close.tscn` に `log=` を付けて記録し、`cover.py 記録.json` で見る（2026-12-29 から。`near=右への角度,上への角度,距離,C` で近くから撮り、`hidepack=1` で背中を隠せる）。
