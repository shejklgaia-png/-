# 片手剣の一回転切り（ノーマル3段目）を作る道具

`assets/sera_normal_n04_keys.gd` の `Melee3` と `ComboRecovery3` は、これで作る。手で書き足さない。決まりは `docs/agent/RULES_MOTION_ja.md` の「体ごとの1回転」の例外、経緯は `MOTION_FIX_LOG_ja.md`。

```bash
python3 tools/one_hand_spin/make.py              # 表を書き換える（numpy と scipy が要る）
python3 tools/one_hand_spin/make.py /tmp/k.gd    # 別の場所へ出して比べる
```

- `v719.json`：v719 の3段目と戻りの原本を、処理をかける前に1/60秒ごとに書き出した物。`nudge` は、着いた足がゲームの中で止まるように、測って足し引きした量。
- `make.py` の順番：`elbow`（右ひじを伸ばす）→ `left`（左手を肩より下へ）→ `pad`（肩当てを上腕へ寄せる）→ `join`（今の2段目の終わりから入る）。戻りは `pad` → `plant`（足を1点に置く）。`TRAIL` は剣の軌跡の板の置き場所。
- 2段目の終わりの姿勢を変えた時は、作り直す。3段目の形を変えた時は、`tools/strike_aim/bake.gd` の表の `Melee3` の行も作り直して差し替える（C腕は引退したので `F1/` の行は作れない。触らない）。
- 顔の向きは表ではなく `scripts/sera_sword_gaze.gd` の `spin` が決める。
