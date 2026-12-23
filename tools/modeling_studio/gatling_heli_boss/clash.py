import bpy,json,sys,math
from mathutils import Matrix,Euler
from mathutils.bvhtree import BVHTree
bpy.ops.wm.open_mainfile(filepath=sys.argv[sys.argv.index("--")+1])
O=bpy.data.objects;M=[o for o in O if o.type=="MESH"];rest={o.name:o.rotation_euler.copy() for o in O if o.type=="EMPTY"}
loc={o.name:o.location.copy() for o in O if o.type=="EMPTY"}
P={"rest":(0,)*5,"gatling":(-12,0,5,-14,-4),"sweep":(-10,22,0,-5,8),"slam_up":(-40,17,0,-9,0),"slam_hit":(-30,3,17,11,0),"forward":(24,5,5,-28,-4),"fold":(30,0,28,17,0),"open30_back":(-45,30,0,0,0),"open30_fwd":(30,30,0,0,0),"open0_back":(-45,0,0,0,0),"gun_up":(0,0,0,-28,8),"gun_up2":(0,0,0,-28,-8),"gun_down":(0,0,0,30,8),"gun_down2":(0,0,0,30,-8)}
def group(o):
    n=o.parent.name
    for k in("MainRotor","TailRotor"):
        if n==k:return k
    if n.startswith(("Hose","Strut")):return "flex"
    if n.startswith(("Gear_","TailGear")):return "gear"
    if "Door" in n:return "door"
    if n.startswith("Shoulder_"):return "hinge_"+n[-1]
    if n.split("_")[0] in("Gun","Barrel"):return "gun_"+n[-1]
    return ("arm_"+n[-1]) if n.split("_")[0] in("ShoulderPitch","Elbow") else "body"
G={}
for o in M:G.setdefault(group(o),[]).append(o)
def bvh(os):
    V=[];F=[];N=[]
    for o in os:
        k=len(V);V+=[o.matrix_world@v.co for v in o.data.vertices]
        for p in o.data.polygons:
            q=[k+i for i in p.vertices];F+=[(q[0],q[1],q[2]),(q[0],q[2],q[3])];N+=[o.name]*2
    return BVHTree.FromPolygons(V,F,all_triangles=True),N
def hit(a,b):
    A,B=bvh(a),bvh(b);return sorted({(A[1][i],B[1][j]) for i,j in A[0].overlap(B[0])})
out={}
def R(x,y,z):return Euler((math.radians(x),0,0)).to_matrix(),y,z
for name,(sx,sz,ex,gx,gy) in P.items():
    for s,k in(("L",1),("R",-1)):
        # 設計軸 Y@X@Z → Blender軸: X=X, 設計Y=Z, 設計Z=-Y
        def m(x,y,z):
            r=math.radians;return Matrix.Rotation(r(y*k),4,"Z")@Matrix.Rotation(r(x),4,"X")@Matrix.Rotation(-r(z*k),4,"Y")
        for n,a in(("Shoulder_",(0,0,sz)),("ShoulderPitch_",(sx,0,0)),("Elbow_",(ex,0,0)),("Gun_",(gx,gy,0))):
            o=O[n+s];o.rotation_euler=(rest[n+s].to_matrix().to_4x4()@m(*a)).to_euler()
    bpy.context.view_layer.update();res={}
    for a,b in(("hinge_L","body"),("arm_L","hinge_L"),("arm_L","body"),("gun_L","body"),("gun_L","hinge_L"),("gun_L","gun_R"),("gun_L","arm_L"),("gear","gun_L"),("gear","arm_L"),("door","gun_L"),("door","arm_L")):
        h=hit(G[a],G[b]);res[a+"/"+b]=[list(x) for x in h][:12]
    st=[o for g in("body","TailRotor","hinge_L","hinge_R","arm_L","arm_R","gun_L","gun_R") for o in G[g] if not any(w in o.name for w in("mast","swash"))];hs=set();S=bvh(st)
    for d in range(0,360,15):
        O["MainRotor"].rotation_euler=(0,0,math.radians(d));O["TailRotor"].rotation_euler=(math.radians(d*3.7),0,0);bpy.context.view_layer.update()
        A=bvh([o for o in G["MainRotor"] if any(w in o.name for w in("blade","tip","root"))]);S=bvh(st)
        hs|={(A[1][i],S[1][j]) for i,j in A[0].overlap(S[0])}
    res["rotor_24steps"]=[list(x) for x in sorted(hs)];out[name]=res
for n,r in rest.items(): O[n].rotation_euler=r
def turn(n,x,z):
    r=math.radians;O[n].rotation_euler=(rest[n].to_matrix().to_4x4()@Matrix.Rotation(r(x),4,"X")@Matrix.Rotation(-r(z),4,"Y")).to_euler()
g=out["gear"]={}
def gear(f,d):
    for s,k in(("L",1),("R",-1)):
        turn("Gear_"+s,75.8*f,0);turn("GearDoorOut_"+s,0,-90*k*d);turn("GearDoorIn_"+s,0,90*k*d);turn("TailDoor_"+s,0,-90*k*d)
    turn("TailGear",-156.2*f,0);bpy.context.view_layer.update()
for f,d in [(i/16,0) for i in range(17)]+[(1,i/8) for i in range(1,9)]:
    gear(f,d);h=[x for a,b in(("gear","body"),("gear","door"),("door","body")) for x in hit(G[a],G[b])]
    for x in h: g.setdefault("|".join(x),[]).append([round(f,2),d])
print("CLASH "+json.dumps(out,ensure_ascii=False))

if len(sys.argv)>sys.argv.index("--")+2:           # 格納した姿勢をGLBに書き出す
    for o in O: o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=sys.argv[sys.argv.index("--")+2],export_format="GLB",export_yup=True)
