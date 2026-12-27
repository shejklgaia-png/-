extends "res://scripts/sera_customize_tiles.gd".Tile
## 機体1つの全身の絵。部位を直接押せる。
const Tiles = preload("res://scripts/sera_customize_tiles.gd")

var item: Dictionary = {}
var art: Texture2D
var tint := Color.WHITE


## 絵が描かれている範囲
func picture_area() -> Rect2:
    var shape := Vector2(0.6, 1.0) if art == null or item.get("whole", false) else Vector2.ONE
    var room := Rect2(4.0, 40.0, size.x - 8.0, size.y - 48.0)
    var grown := minf(room.size.x / shape.x, room.size.y / shape.y)
    return Rect2(room.get_center() - shape * grown * 0.5, shape * grown)


func _draw() -> void:
    draw_rect(Rect2(Vector2.ZERO, size), tint)
    if art != null:
        draw_texture_rect(art, picture_area(), false)
    Tiles.Pen.tag(self, "この機体から" if item.get("whole", false) else "この装備から", Vector2(8.0, 8.0), Color(Tiles.DESK, 0.85), Tiles.TEXT, 18)
    draw_held()
