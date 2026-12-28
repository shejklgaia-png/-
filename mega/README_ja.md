# 超巨大重機（ボス）

場面は `mega_battle.tscn`。履帯から登り、頭と戦い、壊れた穴から内部へ降りて、ガーディアンと核を壊す。操作は本編と同じ指1本（なぞる、はじく、タップ、長押し）。

## ファイル
| ファイル | 役目 |
| --- | --- |
| `battle.gd` | 本編の戦闘（`main.gd`）とのつなぎ。体力、終わり方、カメラ |
| `battle_late.gd` ← `battle_climb.gd` ← `play.gd` ← `climb.gd` | 進み方。`battle_late.gd` が第2甲板から結末まで |
| `battle_parts.gd` | 斬れる所の的の大きさ |
| `climb_map.gd` | 立てる面と、はじいて跳ぶ場所。数値は機体の座標（m） |
| `script_climb.gd` | 攻撃と演出の台本 |
| `boss_show.gd` `arms.gd` `sun.gd` `pile.gd` `sweep.gd` `gouge.gd` | 機体の動き、砲と当たり、影、履帯の崩れ、刃の跡、床のえぐれ |
| `guardian.gd` `gmove.gd` | ガーディアンの組み立てと動きの表 |
| `mobs.gd` | 小型の敵 |
| `fx.gd` `slam.gd` | 煙と破片。`slam.gd` は `scripts/bittaran_ground_fx.gd` の白い衝撃を、丸い範囲と好きな高さで使う |
| `mega_kit.gd` | 形の読み込み。`FACE` に別の顔の名前を書くと、頭だけ替えられる |
| `*.bin` | 形（glb）と質感（png）。取り込みで変わらないよう、名前だけ変えてある |
| `snd/*.snd` | 効果音（Ogg）。本編の効果音と合成音から作った |
| `bgm.mp3` | `BGM/steel_riot/steel_riot_02_tread_riot.ogg` を軽くした物 |

## 途中からの再開
区切りは S4（第2甲板）、S5（第3甲板）、S6（荷台）、S7（怒った頭）、S9（内部）、S10（ガーディアン）。倒されると、その区切りの頭から始まる。自分でNEXUSへ帰ると、最初からになる。セーブには書かない。

## 守ること
- 重機は機械生命体。人間向けの文字、注意書き、人が置いた物を付けない。
- 床に予告の輪を描かない。小石と砂が跳ねる、首を引く、砲口が光る、などで知らせる。
- 内部へ入ったら外側を描かない（`boss.inside(true)`）。
- 立てる面と当たりを変える時は、`climb_map.gd` と `arms.gd` の両方を見る。
