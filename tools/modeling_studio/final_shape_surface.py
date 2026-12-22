"""V2 evidence only. Pure Python; no model creation. Lengths in m in a rigid Z-up local frame."""
import hashlib, itertools, json, math, struct
from collections import defaultdict
from pathlib import Path

EPS=2e-6  # world-space correspondence only; never a design tolerance
EXT={'section_width','face_normal_angle','section_fit_radius'}
AX={'X':0,'Y':1,'Z':2}
def req(cond,msg):
    if not cond:raise ValueError(msg)
def finite(x):return type(x) in (int,float) and math.isfinite(x)
def dot(a,b):return sum(x*y for x,y in zip(a,b))
def sub(a,b):return tuple(x-y for x,y in zip(a,b))
def cross(a,b):return a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]
def norm(v):return math.sqrt(dot(v,v))
def angle(a,b):
    req(norm(a)*norm(b)>1e-16,'degenerate normal or angle')
    return math.degrees(math.atan2(norm(cross(a,b)),dot(a,b)))
def sig(path):return hashlib.sha256(Path(path).read_bytes()).hexdigest()
def js(p):return json.loads(Path(p).read_text())
def dump(p,x):Path(p).write_text(json.dumps(x,ensure_ascii=False,allow_nan=False,separators=(',',':')))
def layout(m):
    k=m['kind']; n=len(m['landmarks'])
    req(k in EXT,'unknown extended measure')
    if k=='face_normal_angle':req(n==4,'four landmarks: shared-edge ends and one vertex on each adjacent triangle')
    else:
        req(m.get('axis') in AX and finite(m.get('station')) and 0<m['station']<1,'section axis/station')
        req(n==4 if k=='section_width' else (10<=n<=128 and n%2==0),'section rail pairs')
        if k=='section_fit_radius':req(finite(m.get('max_rms')) and m['max_rms']>=0,'freeze max_rms in m')
def metric(m,points,faces):
    # faces have oriented winding and indices into the model, not display normals.
    verts=points; ids=m['vertices']; q=[verts[i] for i in ids]; k=m['kind']
    req(all(all(finite(v) for v in p) for p in q),'nonfinite coordinates')
    if k=='distance':return math.dist(q[0],q[1]),'m',{}
    if k=='angle':return angle(sub(q[0],q[1]),sub(q[2],q[1])),'deg',{}
    if k=='circumradius':
        a,b=sub(q[0],q[1]),sub(q[2],q[1]);den=2*norm(cross(a,b));req(den>1e-14,'collinear circle')
        return norm(a)*norm(b)*math.dist(q[0],q[2])/den,'m',{}
    layout(m)
    if k=='face_normal_angle':
        e=set(ids[:2]); both=[f for f in faces if e<=set(f)]
        req(len(both)==2 and {frozenset(f) for f in both}=={frozenset([*ids[:2],i]) for i in ids[2:]},'two actual adjacent triangles required')
        ns=[cross(sub(verts[c],verts[b]),sub(verts[d],verts[b])) for b,c,d in both]
        return angle(*ns),'deg',{'normals':[list(v/norm(n) for v in n) for n in ns]}
    axis=AX[m['axis']];pairs=list(zip(ids[::2],ids[1::2]));edges={tuple(sorted((a,b))) for f in faces for a,b in zip(f,f[1:]+f[:1])}
    req(all(tuple(sorted(x)) in edges for x in pairs),'section rail not an actual edge')
    ranges=[sorted((verts[i][axis],verts[j][axis])) for i,j in pairs]
    lo=max(r[0] for r in ranges);hi=min(r[1] for r in ranges);req(hi-lo>1e-8,'no common interval for section')
    at=lo+(hi-lo)*m['station'];samples=[]
    for i,j in pairs:
        a,b=verts[i],verts[j];t=(at-a[axis])/(b[axis]-a[axis]);samples.append([a[d]+t*(b[d]-a[d]) for d in range(3)])
    # Prove a continuous intersection, not a connection at one endpoint.
    # Conservative: each pair must bound an unambiguous two-triangle strip.
    band=[]
    for h,rail in enumerate(pairs):
        incident=[f for f in faces if set(rail)<=set(f)]
        req(len(incident) in ((2,) if 0<h<len(pairs)-1 else (1,2)),'branching or missing section rail')
        if len(incident)==2:
            def edgedir(f):return any(x==rail[0] and y==rail[1] for x,y in zip(f,f[1:]+f[:1]))
            req(edgedir(incident[0])!=edgedir(incident[1]),'inconsistent rail winding')
    for ra,rb in zip(pairs,pairs[1:]):
        support=set(ra+rb);patch=[tuple(f) for f in faces if set(f)<=support]
        req(len(support)==4 and len(patch)==2 and set(patch[0])|set(patch[1])==support,'not a two-triangle surface band')
        shared=set(patch[0])&set(patch[1]);req(len(shared)==2 and shared!=set(ra) and shared!=set(rb) and len(shared&set(ra))==len(shared&set(rb))==1, 'wrong band diagonal')
        req(any(set(ra)<=set(f) for f in patch) and any(set(rb)<=set(f) for f in patch),'surface band lacks actual rail boundary')
        req(sum(shared<=set(f) for f in faces)==2,'nonmanifold strip diagonal')
        i,j=tuple(sorted(shared)); da=verts[i][axis]-at;db=verts[j][axis]-at
        req(da*db<0,'cut does not cross the shared diagonal')
        crossp=[verts[i][k]+da/(da-db)*(verts[j][k]-verts[i][k]) for k in range(3)]
        for f in patch:
            req(norm(cross(sub(verts[f[1]],verts[f[0]]),sub(verts[f[2]],verts[f[0]])))>1e-16,'degenerate band face')
        def order(f,x,y):return any(a==x and b==y for a,b in zip(f,f[1:]+f[:1]))
        req(order(patch[0],i,j)!=order(patch[1],i,j),'inconsistent strip winding')
        band.append({'faces':[list(f) for f in patch],'shared_edge':[i,j],'crossing_m':crossp})
    logs={'band_intersections':band,'plane_axis':m['axis'],'plane_at_m':at,'shared_span_m':[lo,hi],'intersections_m':samples}
    if k=='section_width':return math.dist(*samples),'m',logs
    coords=[[v[i] for i in range(3) if i!=axis] for v in samples]
    req(len({tuple(p) for p in coords})==len(coords),'repeated section samples')
    cx,cy=(sum(p[i] for p in coords)/len(coords) for i in (0,1)); scale=max(math.hypot(x-cx,y-cy) for x,y in coords);req(scale>1e-9,'coincident fit')
    xy=[((x-cx)/scale,(y-cy)/scale) for x,y in coords]
    a=sum(x*x for x,y in xy);b=sum(x*y for x,y in xy);c=sum(y*y for x,y in xy)
    d=sum(x*(x*x+y*y) for x,y in xy)/2;e=sum(y*(x*x+y*y) for x,y in xy)/2;det=a*c-b*b
    req(det>1e-9*(a+c)**2,'ill-conditioned circle')
    u=(d*c-b*e)/det;v=(a*e-b*d)/det;rr=math.sqrt(u*u+v*v+(a+c)/len(xy))
    errors=[scale*(math.hypot(x-u,y-v)-rr) for x,y in xy];r=rr*scale
    logs.update(radius_m=r,rms_m=math.sqrt(sum(g*g for g in errors)/len(errors)),max_abs_residual_m=max(map(abs,errors)),curvature_per_m=1/r,center2_m=[cx+scale*u,cy+scale*v],fit='centered algebraic least squares; geometric radial residual')
    return r,'m',logs

I=((1,0,0,0),(0,1,0,0),(0,0,1,0),(0,0,0,1))
def mm(a,b):return [[sum(a[i][k]*b[k][j] for k in range(4)) for j in range(4)] for i in range(4)]
def apply(a,p):return tuple(dot(row,(*p,1)) for row in a[:3])
def node_matrix(n):
    if 'matrix' in n:
        req(not any(k in n for k in ('translation','rotation','scale')),'mixed matrix/TRS')
        v=n['matrix'];req(len(v)==16,'bad matrix');return [[v[j*4+i] for j in range(4)] for i in range(4)]
    t=n.get('translation',[0]*3);x,y,z,w=n.get('rotation',[0,0,0,1]);s=n.get('scale',[1]*3)
    req(abs(x*x+y*y+z*z+w*w-1)<1e-5,'nonunit quaternion')
    rot=[[1-2*y*y-2*z*z,2*x*y-2*z*w,2*x*z+2*y*w],[2*x*y+2*z*w,1-2*x*x-2*z*z,2*y*z-2*x*w],[2*x*z-2*y*w,2*y*z+2*x*w,1-2*x*x-2*y*y]]
    return [[*(r[j]*s[j] for j in range(3)),t[i]] for i,r in enumerate(rot)]+[[0,0,0,1]]
def rigid(m):
    cols=[tuple(m[j][i] for j in range(3)) for i in range(3)]
    return all(abs(dot(a,b)-(i==j))<1e-5 for i,a in enumerate(cols) for j,b in enumerate(cols)) and dot(cross(cols[0],cols[1]),cols[2])>0.99999
def glb_faces(path):
    raw=Path(path).read_bytes()
    req(len(raw)>=28 and struct.unpack_from('<4sII',raw)==(b'glTF',2,len(raw)),'bad GLB header')
    at=12;blocks=[]
    while at<len(raw):
        n,kind=struct.unpack_from('<I4s',raw,at);at+=8;req(n%4==0 and at+n<=len(raw),'bad GLB chunk')
        blocks.append((kind,raw[at:at+n]));at+=n
    req([k for k,v in blocks]==[b'JSON',b'BIN\x00'],'embedded GLB JSON/BIN only')
    g=json.loads(blocks[0][1]);binary=blocks[1][1];req(len(g['buffers'])==1 and 'uri' not in g['buffers'][0] and not g.get('extensionsRequired'),'unsupported external buffer or required extension')
    req(not g.get('skins') and not g.get('animations'),'static geometry only')
    def item(seq,i):
        req(type(i) is int and 0<=i<len(seq),'index out of bounds');return seq[i]
    def access(idx,pos):
        a=item(g['accessors'],idx);fm={5121:'B',5123:'H',5125:'I',5126:'f'}
        req('sparse' not in a and not a.get('normalized') and ((a['componentType']==5126 and a['type']=='VEC3') if pos else (a['componentType'] in (5121,5123,5125) and a['type']=='SCALAR')),'unsupported accessor')
        bv=item(g['bufferViews'],a['bufferView']);req(bv.get('buffer',0)==0 and not bv.get('extensions'),'unsupported view');fmt='<'+fm[a['componentType']]*(3 if pos else 1);size=struct.calcsize(fmt);step=bv.get('byteStride',size)
        start=bv.get('byteOffset',0);off=a.get('byteOffset',0);count=a['count'];length=bv['byteLength']
        req(start>=0 and off>=0 and step>=size and count>0 and off+(count-1)*step+size<=length and start+length<=g['buffers'][0]['byteLength']<=len(binary),'accessor bounds')
        return [struct.unpack_from(fmt,binary,start+off+j*step) for j in range(count)]
    seen=set(); out=[]
    def walk(i,parent):
        req(i not in seen,'shared/cyclic node');seen.add(i);n=item(g['nodes'],i);m=mm(parent,node_matrix(n))
        req(not n.get('extensions') and not n.get('weights') and 'skin' not in n,'unsupported node')
        if 'mesh' in n:
            mesh=item(g['meshes'],n['mesh'])
            for pidx,p in enumerate(mesh['primitives']):
                req(p.get('mode',4)==4 and 'targets' not in p and not p.get('extensions'),'only static uncompressed triangles')
                verts=access(p['attributes']['POSITION'],True);idx=[r[0] for r in access(p['indices'],False)] if 'indices' in p else list(range(len(verts)))
                req(len(idx)%3==0,'nontriangle primitive');points=[]
                for xyz in verts:
                    x,y,z=apply(m,xyz);req(all(finite(v) for v in (x,y,z)),'nonfinite transformed position');points.append((x,-z,y)) # y-up -> Blender Z-up
                for j in range(0,len(idx),3):out.append(((i,pidx,j//3),tuple(item(points,k) for k in idx[j:j+3])))
        for c in n.get('children',[]):walk(c,m)
    for i in item(g['scenes'],g.get('scene',0))['nodes']:walk(i,I)
    req(out,'empty exported scene');return out

def correspondence(source,dest,eps=EPS):
    """Unique winding-preserving bijection, no source/GLB index equality assumption."""
    req(len(source)==len(dest),'triangle count changed: source %d / output %d'%(len(source),len(dest)))
    key=lambda t:tuple(math.floor(sum(v[i] for v in t)/3/eps) for i in range(3))
    bins=defaultdict(list)
    for idx,(_,tri) in enumerate(dest):bins[key(tri)].append(idx)
    use=set();mapping={}
    for tag,src in source:
        tile=key(src);hits=[]
        for d in itertools.product((-1,0,1),repeat=3):
            for i in bins.get(tuple(a+b for a,b in zip(tile,d)),()):
                tt=dest[i][1]
                for j in range(3):
                    if all(math.dist(src[k],tt[(j+k)%3])<=eps for k in range(3)):hits.append((i,j))
        req(len(hits)==1,'missing or ambiguous oriented triangle: '+str(tag));idx,roll=hits[0]
        req(idx not in use,'nonbijective output surface');use.add(idx);dt,tri=dest[idx]
        mapping[tag]=(dt,tuple(tri[(k+roll)%3] for k in range(3)))
    return mapping

def project_support(source_match, local_inv, assembly):
    faces=[];points={};raw=[]
    for tri,dest,roll in source_match:
        tri=tuple(tri);world=assembly[tuple(dest)]
        req(type(roll) is int and 0<=roll<3,'bad corner order')
        for k,i in enumerate(tri):
            pt=apply(local_inv,world[(k+roll)%3])
            if i in points:req(math.dist(points[i],pt)<=2*EPS,'split corner mismatch')
            else:points[i]=pt
        raw.append(list(dest));faces.append(tri)
    req(len({tuple(x) for x in raw})==len(raw),'duplicate mapped face')
    return points,faces

def declared_outputs(root, expected):
    allowed={'model.glb','model_grouped.glb','model_lod.glb'}
    req(type(expected) is list and all(type(x) is str and x in allowed for x in expected)
        and 'model.glb' in expected and len(set(expected))==len(expected), 'invalid export declaration')
    req(set(expected)=={f for f in allowed if (root/f).is_file()},'final export set mismatch')
    req(all(not (root/f).is_symlink() for f in expected),'final export must be a regular local file')
    return expected

def check_output(out,plan,bound,src_report):
    """Reopen each GLB and replay the scoped selectors, never trusting scalar receipts alone."""
    root=Path(out);ev=js(root/'shape_final_outputs.json')
    req(ev['format']=='SERA_FINAL_SURFACE_V1' and ev['status']=='measured','no postexport geometry verification')
    req(sig(root/'model.blend')==ev['source_blend_sha256'] and ev['source_meshes']==src_report['mesh_sha256'],'edited source mismatch')
    req(ev['plan_sha256']==src_report['plan_definition_sha256'],'final plan mismatch')
    want=declared_outputs(root,js(root/'shape_plan_receipt.json')['expected_final_outputs'])
    req(set(want)==set(ev['outputs']),'final export set mismatch')
    for f,row in ev['outputs'].items():
        path=root/f;req(sig(path)==row['sha256'],'changed final GLB: '+f)
        table=dict(glb_faces(path));req(len(table)==row['matched_oriented_triangles']==ev['source_triangles'],'full surface match inventory')
        req(set(row['units'])==set(bound),'output measurement unit coverage')
        for u in plan['units']:
            if u['status']!='adopt':continue
            uid=u['id']; req(set(row['units'][uid])==set(bound[uid]),'output metric coverage')
            for m in u['measurements']:
                mid=m['id'];r=row['units'][uid][mid]; req(r['vertices']==bound[uid][mid]['vertices'],'output binding mismatch')
                sv=r['source_value'];req(finite(sv) and abs(sv-m['target'])<=m['tolerance'] and finite(r['delta_output_minus_source']) and abs((r['value']-sv)-r['delta_output_minus_source'])<=1e-12,'source value/delta receipt mismatch')
                inv=r['world_to_source_local_m'];req(rigid(inv),'nonrigid measurement frame')
                pts,faces=project_support(r['support'],inv,table)
                value,unit,extras=metric(dict(m,vertices=r['vertices']),pts,faces)
                req(unit==r['unit'] and abs(value-m['target'])<=m['tolerance'] and abs(value-r['value'])<=1e-10 and extras==r['details'],'output value, tolerance or detailed receipt mismatch')
                if m['kind']=='section_fit_radius':req(extras['rms_m']<=m['max_rms'],'output arc residual limit')
    return ev

def blender_verify(root, result_path=None):
    import bpy
    import shape_knowledge_v2 as v2
    root=Path(root);receipt=js(root/'shape_plan_receipt.json');p=receipt['plan'];report=js(root/'shape_measurements.json')
    out={'format':'SERA_FINAL_SURFACE_V1','status':'pending','outputs':{},'plan_sha256':v2.fingerprint(p),'source_blend_sha256':sig(root/'model.blend')}
    try:
        req(Path(bpy.data.filepath).resolve()==(root/'model.blend').resolve(),'source must be reopened saved blend')
        req(bpy.context.scene.unit_settings.system in ('NONE','METRIC') and abs(bpy.context.scene.unit_settings.scale_length-1)<1e-9,'meters require 1 Blender unit per metre')
        meshes={o.name:o for o in bpy.context.scene.objects if o.type=='MESH'}
        out['source_meshes']=v2.mesh_descriptor(meshes);req(out['source_meshes']==report['mesh_sha256'],'saved blend / source mesh identities differ')
        units={u['id']:u for u in p['units']};bound=v2.check_bindings(receipt.get('bindings'),v2.fingerprint(p),out['source_meshes'],units)
        world=[];items={}
        for name,o in meshes.items():
            o.data.calc_loop_triangles()
            ts=[tuple(t.vertices) for t in o.data.loop_triangles];m=[list(r) for r in o.matrix_world];loc=[tuple(v.co) for v in o.data.vertices]
            inv=[list(r) for r in o.matrix_world.inverted()];req(rigid(m),name+': unsupported scale/shear/reflection; resolve physical metric explicitly')
            items[name]=(ts,loc,inv);world.extend(((name,i),tuple(apply(m,loc[j]) for j in ids)) for i,ids in enumerate(ts))
        out['source_triangles']=len(world)
        for fn in declared_outputs(root,receipt['expected_final_outputs']):
            dest=glb_faces(root/fn);table=dict(dest);mapping=correspondence(world,dest)
            data=out['outputs'][fn]={'sha256':sig(root/fn),'matched_oriented_triangles':len(mapping),'units':{}}
            for uid,unit in units.items():
                if uid not in bound:continue
                batch=data['units'][uid]={}
                for m in unit['measurements']:
                    name=m['object'];ts,loc,inv=items[name];ids=bound[uid][m['id']]['vertices'];chosen=set(ids);m=dict(m,vertices=ids)
                    va,un,ex=metric(m,loc,ts);sup=[]
                    logged=[r for r in report['measurements'][uid] if r['id']==m['id']]
                    req(len(logged)==1 and logged[0]['vertices']==ids and logged[0]['unit']==un and finite(logged[0]['value']),'source measurement scope')
                    lv=logged[0]['value'];req(math.isclose(lv,va,rel_tol=2e-7,abs_tol=2e-5 if un=='deg' else 2e-6),'logged measurement differs from reopened source')
                    if m['kind'] in EXT:req(logged[0].get('details')==ex,'logged section/support differs from reopened source')
                    for i,tri in enumerate(ts):
                        if not chosen.intersection(tri):continue
                        d,aligned=mapping[(name,i)];raw=table[d];shift=next(k for k in range(3) if raw[k]==aligned[0])
                        sup.append([tri,d,shift])
                    pts,fc=project_support(sup,inv,table);vb,un2,de=metric(m,pts,fc)
                    req(un==un2 and abs(va-m['target'])<=m['tolerance'] and abs(vb-m['target'])<=m['tolerance'],fn+'/'+uid+'/'+m['id']+': outside target tolerance')
                    if m['kind']=='section_fit_radius':req(max(ex['rms_m'],de['rms_m'])<=m['max_rms'],'arc residual limit')
                    batch[m['id']]={'vertices':ids,'source_value':va,'value':vb,'unit':un,'delta_output_minus_source':vb-va,'details':de,'support':sup,'world_to_source_local_m':inv}
        out['status']='measured'
    except (ValueError,KeyError,IndexError,OSError,TypeError,struct.error,OverflowError,RuntimeError) as e:
        out['blocker']=str(e)
    dump(result_path or root/'shape_final_outputs.json',out)
if __name__=='__main__':
    import sys
    sys.path.insert(0,str(Path(__file__).resolve().parent))
    args=sys.argv[sys.argv.index('--')+1:];req(len(args) in (1,2),'expected source folder and optional verification report');blender_verify(*args)
