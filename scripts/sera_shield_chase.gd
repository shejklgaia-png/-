extends RefCounted
## 盾が割れた所への追撃の時計。どのボスの技(〇〇_moves.gd)からも使う。
## 自機は割れてから2.25秒(ノックダウン)動けない。追撃は、動けるようになってから mercy 秒後に当たるように、技の始まりを合わせる。
## 溜めは動けない間から見えている。盾は割れたままなので、受けずに、離れるかステップで避ける。必ず当たる罰にはしない。
##  使い方: 盾が割れたら crack()、毎コマ tick()。on の間は間合いを詰めて待ち、ready(技の始まりから当たりまでの秒) で技を始める。
const LATE := -0.8                 # これより遅れたら、追撃にならないので、ふだんの選び方へ戻る

var on := false                    # 追撃を狙っている
var live := false                  # 今出している技が追撃
var left := 0.0                    # 当てたい時までの秒
var count := 0                     # 出した回数(試行の集計)


func crack(stun: float, mercy: float) -> void:
	if live:
		return
	on = true
	left = stun + mercy


func tick(dt: float) -> void:
	if on:
		left -= dt


func ready(lead: float) -> bool:
	return on and left <= lead


## 遅れすぎた
func missed(lead: float) -> bool:
	return on and left < lead + LATE


func go() -> void:
	on = false
	live = true
	count += 1


func drop() -> void:
	on = false
	live = false


## 今の技の当たりが、もう全部済んだか。済んでいれば、残りの構え直しを飛ばして追撃へ移る
func spent(strikes: Array, clip_time: float) -> bool:
	if not on:
		return false
	for s: Dictionary in strikes:
		if clip_time < float(s.until) + 0.12:
			return false
	return true
