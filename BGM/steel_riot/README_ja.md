# STEEL RIOT — 重機戦BGM候補

全10曲。Godot向け Ogg Vorbis、48 kHz、ステレオ、各ファイルをループ開始0秒で再生します。

既存BGMの割り当ては変更していません。採用時に `tracks.json` の `resource_path` を使ってください。

|曲|BPM（目安）|ループ秒|想定敵|
|---|---:|---:|---|
|Piledriver（杭打ち機の咆哮）|160|90.005|杭打ち機|
|Tread Riot（履帯暴走）|144|89.999|ブルドーザー|
|Bore Rush（地底突破）|174|99.308|トンネル掘削機|
|Dead Press（圧壊寸前）|120|95.999|油圧プレス|
|Chain Swing（磁力の罠）|150|89.599|マグネットクレーン|
|Wrecking Arc（鉄球の軌道）|135|85.331|解体用鉄球|
|Twin Saws（火花の中へ）|180|85.333|双刃の切断機|
|Rail Jack（鋼の大脱線）|156|98.459|重装甲の工事列車|
|Redline（炉心臨界）|132|101.820|溶鉱炉の運搬機|
|Still Standing（それでも、立ち上がる）|168|122.859|合体重機|

試聴：[SERA BGMライブラリ](https://shejklgaia-png.github.io/Create_Tool/music/)

## 演出制作向け分離音源

- [演出用ステム音源・使用案内](stems/README_ja.md)（全10曲・6パート、フル尺）
- [金属打撃・機械音の切り出し候補時刻](stems/metal_fx_cues_ja.md)
- [同期・音量・ファイル索引](stems/manifest.json)

制作専用素材です。ゲーム用のループ版とは時間位置が異なり、通常のGodotインポート対象外です。
