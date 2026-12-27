# BREAK CIRCUIT — 演出用分離レイヤー（10曲・40音源）

通常ミックスは [曲一覧](../README_ja.md) のまま保持。演出用に同じループ音源を4成分へ分離した補助素材です。元のステレオ音源を周波数・時間変化・左右成分で推定分離したため、楽器別の完全なマルチトラックではありません。音の回り込みや残響の重複があります。各レイヤーの音量は個別正規化せず、4本を0 dBで重ねると元ミックスに近づきます。

## ファイル構成

| レイヤー | 主な音 | 演出例 |
|---|---|---|
| `drums.ogg` | ジャングル/DnBのブレイク、スネア、ハット、打撃成分 | 戦闘開始、攻撃連打、加速 |
| `bass.ogg` | サブベース、低音シンセ、低域の持続成分 | 敵の接近、巨大感、緊迫 |
| `synth.ogg` | リード、シーケンス、電子的な旋律・和音 | ボス登場、覚醒、クライマックス |
| `ambience.ogg` | 広がりのあるパッド、残響、空間成分 | 探索、無音に近い緊張、戦闘後 |

| 曲 | BPM | 1ループ（秒） | 分離音源 |
|---|---:|---:|---|
| Glassline | 172 | 89.302 | [4音源](01_glassline/) |
| Hex Maw | 176 | 98.172 | [4音源](02_hex_maw/) |
| Tidal Memory | 164 | 87.797 | [4音源](03_tidal_memory/) |
| Phase Thief | 180 | 106.669 | [4音源](04_phase_thief/) |
| Amber Guard | 170 | 124.235 | [4音源](05_amber_guard/) |
| Null Sanctum | 160 | 90.000 | [4音源](06_null_sanctum/) |
| Skyhook | 178 | 107.866 | [4音源](07_skyhook/) |
| Iron Swarm | 182 | 110.769 | [4音源](08_iron_swarm/) |
| Whiteout | 168 | 91.440 | [4音源](09_whiteout/) |
| Last Relay | 174 | 137.938 | [4音源](10_last_relay/) |

- 全40ファイルは 48 kHz、ステレオ、Ogg Vorbis。各曲の4本は通常版のループと同じサンプル数・先頭位置。Loop=true、Loop Offset=0秒。
- 合計約 63.2 MiB。詳細なパス、曲ID、音量、サンプル数、SHA-256、Git blob SHAは [index.json](index.json)。
- 元の10曲とは別の追加素材。現在のBGM設定・APKは変更していません。

## Godot 4での使い方

4本を別々のタイミングでplayするのではなく、1つの `AudioStreamSynchronized` にまとめます。Godot公式の同期ストリームで開始をそろえ、演出中は各レイヤーの音量だけを変更します。ミュート中も同じ時間軸を進めるため、切り替え時に曲が頭へ戻りません。

1. エディターで各OGGのImportを確認し、Loopを有効、Loop Offset=0にします（設定ファイル同梱）。
2. 1つの `AudioStreamPlayer` をBGMバスへ接続し、以下の例のように曲のフォルダを選び4音源を割り当てます。
3. 1曲につき1回だけplayし、以後の演出で音量を0.3～1秒程度かけて変更します。曲変更時は古いプレイヤーをフェードアウトして停止します。

```gdscript
# 演出管理ノードで使用する例。既存BGMへの自動接続はしない。
const STEM_ROOT := "res://BGM/break_circuit/stems/"
const ROLES := ["drums", "bass", "synth", "ambience"]
var layers: AudioStreamSynchronized
var layer_tween: Tween

func start_layers(player: AudioStreamPlayer, folder: String, gains: Array[float]) -> void:
    if layer_tween and layer_tween.is_valid():
        layer_tween.kill()
    if gains.size() != 4:
        return
    var next := AudioStreamSynchronized.new()
    next.stream_count = 4
    for i in range(4):
        var path := STEM_ROOT + folder + "/" + ROLES[i] + ".ogg"
        var audio := load(path) as AudioStreamOggVorbis
        if audio == null:
            push_warning("Missing stem: " + path)
            return
        audio.loop = true
        audio.loop_offset = 0.0
        next.set_sync_stream(i, audio)
        next.set_sync_stream_volume(i, gains[i])
    player.stop()
    layers = next
    player.stream = layers
    player.play()

func fade_layers(gains: Array[float], seconds: float = 0.6) -> void:
    if layers == null or gains.size() != 4:
        return
    if layer_tween and layer_tween.is_valid():
        layer_tween.kill()
    layer_tween = create_tween().set_parallel(true)
    for i in range(4):
        layer_tween.tween_method(
            func(db: float): layers.set_sync_stream_volume(i, db),
            layers.get_sync_stream_volume(i), gains[i], seconds)
```

例として `start_layers(player, "01_glassline", [-60.0, -22.0, -18.0, 0.0])` で探索中の演出を開始。戦闘開始イベントから `fade_layers([0.0, 0.0, 0.0, 0.0])` を呼びます。

| 演出 | drums | bass | synth | ambience |
|---|---:|---:|---:|---:|
| 敵の気配・探索 | -60 dB | -22 dB | -18 dB | 0 dB |
| ボス登場直前 | -24 dB | -6 dB | -15 dB | 0 dB |
| 戦闘開始・通常戦闘 | 0 dB | 0 dB | 0 dB | 0 dB |
| 強攻撃・打撃の強調 | 0 dB | 0 dB | -24 dB | -30 dB |
| 覚醒・旋律を強調 | -8 dB | -6 dB | 0 dB | -6 dB |
| 戦闘後の余韻 | -60 dB | -60 dB | -20 dB | 0 dB |

値は演出例で、採用時に画面・効果音と合わせて調整してください。通常のフルミックスと4レイヤーを同時に0 dBで流すと音が重複します。レイヤー使用時は通常ミックスを停止し、曲全体の音量はBGMバス側で調整してください。Androidでは同時に複数曲の全レイヤーを読み込まず、演出が必要な曲だけ4本を同期再生することを推奨します。

## 確認内容と制約

- FFmpegによるデコードで各曲の4本のサンプル数が元OGGと完全一致することを確認。4本の加算ピークは全曲0 dBFS未満。
- 加算音と元OGGのサンプル相関は 0.9985～0.9998、再エンコード後の相対RMS誤差は 2.18～5.53%。これはミックス再構成の目安であり、楽器の分離精度・聴感の保証ではありません。
- Godot実行や実機での同期・ループ・聴感は未確認。採用前に必要な確認は現在のSERA運用規約に従って行うこと。
- 公式API参照 [Godot AudioStreamSynchronized](https://docs.godotengine.org/en/stable/classes/class_audiostreamsynchronized.html)。GDScriptは未実行の導入例です。
