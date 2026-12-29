extends "res://works_gate/works_shadow.gd"
## 100万版の足元の影。部品ごとの塊の角を、折れ線でなく丸くする(44 → 140三角形)。大きさは同じ。


func _solid() -> ArrayMesh:
    const RINGS := 6
    const SIDES := 14
    var kit := SurfaceTool.new()
    kit.begin(Mesh.PRIMITIVE_TRIANGLES)
    var at := func(r: int, i: int) -> Vector3:
        var tilt := PI * float(r) / RINGS
        var turn := TAU * float(i) / SIDES
        var p := Vector3(sin(tilt) * cos(turn), cos(tilt), sin(tilt) * sin(turn))
        # 面が箱の面に届き、角だけが丸い形(5乗のまるい四角)
        var size := pow(pow(absf(p.x), 5.0) + pow(absf(p.y), 5.0) + pow(absf(p.z), 5.0), 0.2)
        return p / size * 0.985
    for r in RINGS:
        for i in SIDES:
            var a: Vector3 = at.call(r, i)
            var b: Vector3 = at.call(r, i + 1)
            var c: Vector3 = at.call(r + 1, i + 1)
            var d: Vector3 = at.call(r + 1, i)
            if r > 0:
                for p: Vector3 in [a, b, c]:
                    kit.add_vertex(p)
            if r < RINGS - 1:
                for p: Vector3 in [a, c, d]:
                    kit.add_vertex(p)
    kit.index()
    return kit.commit()
