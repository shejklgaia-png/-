extends "res://scripts/sera_customize_browser.gd"
## 一式も部位別の候補も同じ画面で扱う。
const CARD := "res://assets/machines/card/%s.webp"


func _art_for(node: Control, item: Dictionary) -> void:
    if item["slot"] == "set":
        var path := CARD % item["id"]
        if Parts.PrototypeCatalog.high_models_only and ResourceLoader.exists(CARD % (item["id"] + "_HI")): # ハイモデル版だけ形の違う機体
            path = CARD % (item["id"] + "_HI")
        if ResourceLoader.exists(path):
            show_art(node, path)
        else:
            show_icon(node, item["items"]["torso"]["id"])
    else:
        show_icon(node, item["id"])


func _description(item: Dictionary) -> String:
    if item["slot"] == "set":
        return "一式　%d部位" % item["items"].size()
    return Parts.slot_label(item["slot"])
