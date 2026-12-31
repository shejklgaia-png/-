extends "res://scripts/sera_customize_browser.gd"
## 武器種と持ち方を別々に絞る。盾や腕内蔵の長刃も同じ操作で選べる。


func _init() -> void:
    catalog.armed = true


func _description(item: Dictionary) -> String:
    if Catalog.Edition.demo() and item["id"] == "WR04":
        return "ソード＋シールド"
    if item["slot"] == "weapon_l":
        return "左手　" + str(item["kind"])
    return ("両手　" if item["two_handed"] else "片手　") + str(item["kind"])
