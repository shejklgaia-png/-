## 2026-12-23 | Fin mech R11 をSERAポータルへ登録（ゲーム本体の変更なし）

- [SERAポータル](https://shejklgaia-png.github.io/Create_Tool/) の「機体一式」に Fin mech を追加し、専用の可動ビューワー R11-N1 を公開（Create_Tool 6151648）。既存のビューワーと版は変更なし。
- 描画は本編と同じGodot 4.7.2 Compatibility。`sera_flat_armor_shader.gd`、`sera_view_edges.gd`、`sera_part_preview_lighting.gd` を直接使う。発光部は元の材質のまま。モデルの正面は+Z。
- 待機と前後左右の移動は、本編v595のリグ（WHT、標準剣）で実際に表示される最終姿勢を1周期採取し、Fin mechの関節へ移した（待機3.6秒、走行31〜32フレーム）。脚の長さの比0.965で接地の高さを合わせ、膝はヒンジ軸のみ（軸外0度）、膝装甲は膝の半分だけ追従。しゃがみと腕の可動はR11の確認用の動き。
- 膝・股・肘・腕・腰・首の手動操作、外装の透過、枠線・陰影・床の切替、4方向の視点、タッチ操作に対応。
- 制作環境のChromium（スマホ幅とPC幅）で、起動、全ボタンの主要操作、1本指の回転、ピンチ、一覧からの往復を確認。
- 残る点：既存パーツとの組み換え、武器の装備、攻撃や回避の動きは未対応。走行時は膝が最大約130度まで曲がり、装甲同士の細かな干渉は未計測。本編には未採用。Android実機は未確認。
- ソース：`tools/modeling_studio/native_preview/variants/fin_mech_r11/`。モデルは `modeling/fin-mech-r11-20261223` のR11（GLB SHA-256 7e5364e5…）。

