# UV Toolkit / PartUV調査と作者パーツ保持経路
UV Toolkit 1.0.0（GPL-3.0-or-later）固定 3eba2c837f1c0e318b6ff1c311d0164d51fb595a の core/packer.py を独立環境で使用。既存V4原本面handoff・xatlas提案を入力に、原本の面/cornerと作者パーツ内のUV島を保持して再パック。上流の未配置時原点fallback、位置だけの正規化に対し、出力の矩形間隔・外周・既存V6三角面重複/伸び/相対密度を独立検査。回転90°のみ、島500上限、6候補、共通スケール。8px島間/4px外周は暫定。最大占有率の有効候補を選ぶが絶対密度/占有率は元より低下しうる。既存手動承認を変更しない。
```sh
python tools/texture_studio/uv_toolkit_proposal.py HANDOFF XATLAS_PROPOSAL.json /reviewed/uv-toolkit/uv_toolkit/core/packer.py NEW_OUTPUT
```
PartUV公式 https://github.com/EricWang12/PartUV 固定46bad07092a9396f00d7e04ea90369ded7de3d18。本体Apache 2.0、preprocess_utils/partfield_officialはNVIDIA非商用研究教育限定。Windows fork 8914d7f889c92aa554f414d12d29e641506f3101 はCUDA必須、CUDA arch80/89/90固定。RTX5080の対応は未確認。GPU実機もなくPartUV本体・重みは導入しない。既存xatlasの作者パーツ別add_meshと本再パックをCPU補助として使用し、PartUVアルゴリズム実行とは扱わない。パーツの新規推論・原本トポロジー変更・承認済みUV上書きはなし。ゲームCIなし。

実装備run47709060472では全5候補を重複・島間隔不足で拒否。上流BSSFの候補順・評価を保持したサブクラスで、全交差空き矩形の分割、重複矩形除去、配置済み実範囲から位置正規化の逆変換、未配置拒否を追加。独立検査を緩めない。修正版の実測は制作ジョブで確認。
