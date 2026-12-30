## 2026-12-30 | ビットタラン戦の効果音81種を今後の流用向けに整理

- 依頼は、好評だった白色工廠・100万最適化版のSEを、次回以降の制作で使い道から探せるようにすること。
- [SERAナレッジの用途別一覧](https://github.com/shejklgaia-png/SERA_knowledge/blob/main/knowledge/references/2026/12/2026-12-30-18-references-manual-bittaran-se81.md)と[検索用CSV](https://github.com/shejklgaia-png/SERA_knowledge/blob/main/knowledge/references/2026/12/2026-12-30-18-references-manual-bittaran-se81.csv)に、音源ID、長さ、音の特徴、発音条件、流用案を記録。CSVはパス・音量・ピッチ・容量・SHA-256・導入コミットも保持。[本体のサウンド資料](../../SERA_ASSETS_FX_AUDIO.md)とナレッジのREADMEから参照できる。
- 登録IDは `2026-12-30-18-references-manual-bittaran-se81`。ナレッジの[反映差分](https://github.com/shejklgaia-png/SERA_knowledge/commit/9dd2716004981f41e18d5f10857bf44774a96a9d)。分類は駆動、四脚歩行、脚攻撃、装甲・破壊、砲、セラの移動、武器、防御、通知の9つ。
- [導入・配信記録](v834-slim-bittaran-se.md)と導入コミット `e266659c55d1fb6f617fa4b79230a7a8b4fc965d` の81音（単発71、ループ10）を使用。音源のGitオブジェクトIDを照合し、実装と資料の差分を手で確認。脚の離地と着地、振り出しと命中、盾破壊と脚破壊、ボス・セラ・ENの復帰を分けた。
- ナレッジの `game_settings/combat.md` は戦闘用語、`2026-12-30-02-references-manual-million-poly-battle` は版の区別に使用。既存の効果音一覧は検索で見当たらず。別の場面への流用例は未検証の候補として明記した。
- 変更は資料のみ。ゲーム本体、音源、版番号は変更せず、APK再配信の対象外。CI・ゲームのテストは実施していない。
