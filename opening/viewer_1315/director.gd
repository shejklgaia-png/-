## 「映像だけ見る」と「カットを選ぶ」. The very film the new game opens with: the
## same bodies, props, cues and clocks, so that nothing can be mended in the one
## and go on jumping in the other. Only the lens on her first steps out of the
## container is another one.
extends "res://opening/cinema/director.gd"

func _init()->void:
    # 10C. Outside the jamb on D02's right: a locked, low side view lets the
    # threshold, planted boots and burst share the frame. Left-to-right travel
    # matches the incoming iron insert. Offsets from the lens in blocking.gd.
    cut_offsets={"10C":{"eye":Vector3(3.23,.87,17.43)-Vector3(-.825,1.496,20.748),
        "aim":Vector3(.08,.82,17.57)-Vector3(.401,.955,17.746),"fov":71.2-68.9}}
