extends Control
## Reusable, legible 1-color vector symbols; no raster art or world models.
var id: String
var signal_color:=Color("#79dce4")
func _poly(points:Array,closed:bool=false)->void:
    var p:PackedVector2Array=[]
    for point in points:p.append(Vector2(point[0],point[1]))
    if closed:p.append(p[0])
    draw_polyline(p,signal_color,1.65,true)
func _draw()->void:
    var s:=minf(size.x,size.y)/36.0
    draw_set_transform(size/2.0-Vector2(18,18)*s,0,Vector2(s,s))
    match id:
        "NEXUS":
            _poly([[8,24],[8,13],[18,7],[28,13],[28,24],[18,29]],true)
            _poly([[12,20],[16,20],[18,14],[20,23],[24,18]])
        "LABO":
            _poly([[10,27],[10,22],[15,16],[15,9],[21,9],[21,16],[26,22],[26,27]],true)
            _poly([[12,22],[16,20],[21,23],[24,22]])
        "STORAGE":
            _poly([[8,13],[18,8],[28,13],[28,25],[18,30],[8,25]],true)
            _poly([[8,13],[18,18],[28,13]])
            _poly([[18,18],[18,30]])
            _poly([[13,10.5],[23,15.7]])
        "SCRAP_COLLECTOR":
            _poly([[8,10],[8,17],[14,23],[22,23],[28,17],[28,10]])
            _poly([[11,17],[15,15],[15,24],[18,28],[21,24],[21,15],[25,17]])
        "SMELTER":
            _poly([[9,27],[9,15],[14,15],[14,10],[22,10],[22,15],[27,15],[27,27]],true)
            _poly([[13,24],[16,19],[18,23],[21,17],[24,24]])
        "RECYCLER":
            _poly([[13,11],[19,8],[25,13],[27,19]])
            _poly([[24,17],[27,19],[29,16]])
            _poly([[24,25],[18,29],[11,25],[8,19]])
            _poly([[6,22],[8,19],[11,22]])
            _poly([[13,17],[18,20],[22,16]])
        "GENERATOR":
            _poly([[9,10],[27,10],[27,26],[9,26]],true)
            _poly([[20,12],[15,19],[20,19],[17,24]])
        "BUILD_TERMINAL":
            _poly([[9,9],[27,9],[27,26],[9,26]],true)
            _poly([[13,15],[23,15]])
            _poly([[13,19],[17,19]])
            _poly([[20,19],[24,19]])
            _poly([[14,29],[22,29]])
        "OUTDOOR":
            _poly([[8,25],[13,19],[17,22],[22,15],[27,21],[30,18]])
            _poly([[9,26],[28,26]])
