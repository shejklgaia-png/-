"""KITE / SERA. Studio coordinates X left, H up, F forward. Blender X,-F,H. Dimensions in m."""
import bpy,bmesh,math,os,json
from pathlib import Path
from mathutils import Vector, Euler, Matrix
from math import sin,cos,radians,pi
out=Path('export')
P={}; O={}; V={}; F={}; C={}; mats=[]
s=1
detail=False
def B(v):return Vector((v[0],-v[2],v[1]))
def pt(v):return (s*v[0],v[1],v[2])
def joint(name,pos,parent=None):
 o=bpy.data.objects.new(name,None);bpy.context.collection.objects.link(o)
 o.empty_display_type='PLAIN_AXES';o.empty_display_size=.075
 if parent:o.parent=O[parent]
 P[name]=B(pt(pos));O[name]=o
 o.location=P[name]-(P[parent] if parent else Vector())
 V[name]=[];F[name]=[];C[name]=[]
def begin(n):
 global name
 name=n
def ring(coords,color):
 # All sections in source are explicit polygonal rings. Split caps along paired sides.
 idx=len(V[name]); k=len(coords[0]);assert k%2==0
 for r in coords:V[name].extend([B(pt(v))-P[name] for v in r])
 def q(*a):
  F[name].append([idx+i for i in a]);C[name].append(color)
 for i in range(len(coords)-1):
  for j in range(k):
   a=i*k+j;b=i*k+(j+1)%k
   q(a,b,b+k,a+k)
 for t in (0,k*(len(coords)-1)):
  for j in range(k//2-1):q(t+j,t+j+1,t+k-2-j,t+k-1-j)
def section(w,d,b):
 a=w*.5;c=d*.5;b=min(b,a*.83,c*.83)
 return [(-a+b,-c),(a-b,-c),(a,-c+b),(a,c-b),(a-b,c),(-a+b,c),(-a,c-b),(-a,-c+b)]
def loft(rows,m='porcelain',axis=1):
 def make(t,u,v,w,d,b):
  return [[(t,u+a,v+c),(u+a,t,v+c),(u+a,v+c,t)][axis] for a,c in section(w,d,b)]
 ring([make(*r) for r in rows],m)
def slab(x,y,z,w,h,d,b=.04,m='porcelain',axis=1):
 a,u,v,l,p,r=[(x,y,z,w,h,d),(y,x,z,h,w,d),(z,x,y,d,w,h)][axis]
 t=min(l*.2,b*.5,p*.16,r*.16)
 loft([(a-l/2,u,v,p-t*1.5,r-t*1.5,b*.7),(a-l/2+t,u,v,p,r,b),(a+l/2-t,u,v,p,r,b),(a+l/2,u,v,p-t*1.5,r-t*1.5,b*.7)],m,axis)
def axle(x,y,z,r,l,m='carbon',axis=0,n=12):
 a,u,v=[(x,y,z),(y,x,z),(z,x,y)][axis];e=min(.022,l*.2,r*.2)
 def rr(t,rad):
  return [[(t,u+c,v+d),(u+c,t,v+d),(u+c,v+d,t)][axis] for c,d in [(rad*cos(2*pi*(j+.5)/n),rad*sin(2*pi*(j+.5)/n)) for j in range(n)]]
 ring([rr(a-l*.5,r-e),rr(a-l*.5+e,r),rr(a+l*.5-e,r),rr(a+l*.5,r-e)],m)
def plate(corners,bottom,top,m,bevel=.025):
 # Trapezoid in X,F with defined outer rail, land & underside. Shrink ends independently.
 cx=sum(i for i,j in corners)/4;cz=sum(j for i,j in corners)/4
 e=min(bevel,(top-bottom)*.33)
 def r(y,f):return [(x+(cx-x)*f,y,z+(cz-z)*f)for x,z in corners]
 ring([r(bottom,.09),r(bottom+e,0),r(top-e,0),r(top,min(.13,bevel*2))],m)
def shell():
 global s
 s=1
 joint('Rig',(0,0,0));joint('Pelvis',(0,1.8,0),'Rig');joint('Torso',(0,1.94,0),'Pelvis')
 joint('Chest',(0,3.35,0),'Torso');joint('Head',(0,3.06,.68),'Chest')
 joint('Mantle',(0,3.395,-.875),'Chest')
 begin('Mantle')
 loft([(-3.19,0,3.40,.33,.085,.035),(-2.63,0,3.435,.73,.204,.079),(-1.37,0,3.46,.66,.215,.078),(-.724,0,3.435,.413,.13,.044)],'porcelain',2)
 axle(0,3.37,-.891,.144,1.51,'steel')
 joint('Nose',(0,3.48,2.55),'Chest')
 begin('Pelvis')
 loft([(1.49,0,0,.53,.44,.09),(1.65,0,0,1.03,.67,.13),(1.91,0,0,1.14,.77,.13),(2.,0,0,.89,.63,.13)],'carbon')
 loft([(1.48,0,.28,.18,.21,.04),(1.75,0,.32,.45,.32,.08),(1.93,0,.32,.52,.31,.06),(1.98,0,.29,.38,.24,.07)],'alloy')
 begin('Torso')
 loft([(1.80,0,0,.52,.44,.07),(2.12,0,0,.62,.54,.08),(2.39,0,0,.72,.64,.11),(2.76,0,.02,1.15,.92,.14),(3.26,0,.04,1.27,1.05,.18)],'carbon')
 loft([(2.15,0,.27,.23,.13,.03),(2.45,0,.30,.56,.27,.06),(2.67,0,.39,.79,.32,.09),(2.81,0,.34,.72,.31,.07)],'steel')
 begin('Chest')
 loft([(-1,0,3.29,1.26,.28,.08),(-.75,0,3.29,1.54,.62,.12),(.18,0,3.23,1.78,.94,.18),(.95,0,3.32,1.04,.48,.115),(2.49,0,3.46,.10,.08,.023)],'carbon',2)
 loft([(-.84,0,3.53,.42,.14,.055),(-.53,0,3.52,.86,.29,.07),(.18,0,3.54,.88,.32,.09),(1.46,0,3.48,.48,.24,.067),(2.45,0,3.48,.116,.117,.04),(2.55,0,3.48,.048,.041,.011)],'pearl',2)
 begin('Head')
 loft([(2.65,0,.88,.22,.26,.06),(2.81,0,.89,.62,.52,.09),(3.05,0,.91,.69,.66,.13),(3.19,0,.85,.46,.48,.08)],'carbon')
 loft([(2.68,0,1.05,.115,.18,.03),(2.79,0,1.11,.34,.25,.048),(2.89,0,1.12,.47,.30,.062),(2.94,0,1.09,.4,.28,.04)],'alloy')
 loft([(.98,0,2.999,.59,.09,.019),(1.19,0,2.991,.62,.085,.016),(1.296,0,2.982,.23,.069,.012)],'ice',2)
 for s in (1,-1):
  h='_L' if s==1 else '_R'
  def j(n,p,pa):joint(n+h,p,pa)
  j('Shoulder',(1.01,3.35,-.14),'Chest');j('Edge',(2.28,3.48,-.74),'Shoulder'+h)
  j('Wing',(1.53,3.28,-.51),'Shoulder'+h)
  j('Tip',(3.73,3.245,-3.32),'Wing'+h)
  j('UpperArm',(1.24,3.17,-.04),'Shoulder'+h);j('Forearm',(1.37,2.31,-.10),'UpperArm'+h)
  j('Thigh',(.40,1.76,0),'Pelvis');j('Shin',(.54,.99,.12),'Thigh'+h);j('Foot',(.64,.265,-.045),'Shin'+h)
  begin('Chest')
  plate([(.045,2.49),(.935,1.19),(.99,-.71),(.26,-.79)],3.28,3.48,'steel',.041)
  plate([(.035,2.51),(.947,1.217),(.963,-.65),(.38,-.58)],3.40,3.535,'porcelain',.034)
  begin('Shoulder'+h)
  plate([(.895,1.265),(2.28,-.74),(1.42,-.96),(.936,-.7)],3.19,3.48,'alloy',.048)
  plate([(.958,1.201),(2.28,-.74),(1.62,-.823),(.972,-.55)],3.39,3.563,'pearl',.039)
  loft([(.98,3.21,.11,.44,1.34,.136),(1.31,3.22,.014,.53,1.31,.132),(1.72,3.28,-.335,.384,.93,.1),(2.23,3.425,-.732,.105,.105,.03)],'porcelain',0)
  axle(1.43,3.237,-.585,.205,.59,'carbon')
  begin('Wing'+h)
  axle(1.53,3.28,-.575,.223,.52,'steel',2)
  plate([(1.69,-.495),(2.209,-.717),(3.695,-3.293),(2.601,-2.201)],3.22,3.341,'alloy',.024)
  plate([(2.082,-.726),(2.227,-.751),(3.71,-3.304),(3.313,-2.902)],3.292,3.398,'pearl',.018)
  plate([(1.33,-.43),(1.81,-.50),(3.73,-3.32),(1.235,-2.89)],3.17,3.298,'carbon',.04)
  plate([(1.398,-.47),(1.85,-.452),(3.72,-3.32),(2.85,-2.89)],3.196,3.388,'pearl',.04)
  plate([(1.405,-.648),(1.72,-.716),(2.78,-2.877),(1.277,-2.72)],3.273,3.36,'alloy',.027)
  begin('Mantle')
  plate([(.06,-.79),(.839,-.86),(1.375,-2.94),(.15,-2.854)],3.282,3.392,'steel',.041)
  plate([(.24,-1.01),(.99,-1.18),(1.333,-2.845),(.624,-2.669)],3.34,3.446,'alloy',.042)
  loft([(-2.97,.523,3.384,.524,.295,.057),(-2.61,.524,3.413,.675,.361,.089),(-1.42,.474,3.396,.569,.351,.098),(-1.068,.424,3.359,.448,.244,.063)],'carbon',2)
  loft([(-2.76,.528,3.476,.593,.142,.047),(-2.47,.531,3.506,.651,.221,.062),(-1.546,.479,3.492,.546,.228,.066),(-1.162,.458,3.434,.346,.152,.035)],'porcelain',2)
  begin('UpperArm'+h)
  axle(1.24,3.065,-.04,.26,.525)
  loft([(2.26,1.37,-.1,.267,.285,.06),(2.57,1.348,-.076,.351,.42,.083),(2.99,1.24,-.04,.475,.51,.109)],'carbon')
  loft([(2.504,1.345,-.043,.31,.375,.06),(2.74,1.35,-.018,.464,.51,.10),(2.986,1.327,-.029,.493,.56,.118),(3.076,1.308,-.05,.41,.47,.108)],'alloy')
  begin('Forearm'+h)
  axle(1.37,2.31,-.1,.192,.413,'steel')
  loft([(1.44,1.51,.228,.286,.295,.073),(1.71,1.468,.164,.396,.421,.07),(2.13,1.405,.015,.529,.64,.12),(2.295,1.405,-.05,.376,.443,.085)],'carbon')
  loft([(1.52,1.556,.235,.297,.36,.069),(1.654,1.523,.23,.428,.49,.087),(2.07,1.469,.095,.572,.635,.116),(2.354,1.477,-.072,.401,.396,.08)],'pearl')
  slab(1.515,1.329,.243,.365,.389,.438,.082,'carbon')
  begin('Thigh'+h)
  axle(.43,1.76,0,.236,.48)
  loft([(.97,.532,.115,.327,.373,.067),(1.445,.465,.05,.471,.49,.104),(1.77,.404,0,.427,.523,.091)],'carbon')
  loft([(1.145,.547,.17,.363,.376,.067),(1.279,.548,.122,.494,.537,.1),(1.677,.502,.043,.56,.618,.111),(1.797,.5,0,.403,.535,.105)],'porcelain')
  begin('Shin'+h)
  axle(.54,.99,.12,.199,.497,'steel')
  loft([(.214,.64,-.042,.304,.316,.067),(.58,.6,-.028,.378,.464,.102),(.984,.54,.113,.465,.418,.09)],'carbon')
  loft([(.246,.655,.063,.262,.303,.063),(.595,.633,.134,.379,.385,.064),(.961,.585,.237,.49,.47,.104),(1.142,.557,.229,.34,.348,.063),(1.238,.545,.19,.199,.199,.054)],'pearl')
  loft([(.342,.65,-.23,.191,.171,.036),(.775,.636,-.164,.551,.56,.097),(.94,.605,-.092,.484,.48,.078)],'alloy')
  begin('Foot'+h)
  axle(.64,.262,-.041,.149,.397,'steel')
  loft([(.0,.64,.12,.418,.94,.063),(.077,.64,.128,.478,.99,.079),(.157,.64,.119,.461,.945,.074),(.244,.64,.075,.373,.662,.096)],'carbon')
  loft([(.055,.64,.26,.397,.7,.053),(.14,.64,.26,.469,.715,.059),(.226,.64,.184,.424,.565,.071),(.343,.64,.095,.344,.347,.064)],'porcelain')
  if detail:trim(h)
 s=1
def trim(h):
 # segmented undercarriage, thruster pods and split-panel wing rails
 begin('Mantle')
 slab(.524,3.38,-2.985,.497,.258,.105,.058,'steel',2)
 slab(.524,3.388,-3.045,.42,.167,.036,.031,'dark',2)
 slab(.524,3.394,-3.065,.324,.05,.022,.011,'ice',2)
 for i in range(3):
  z=-2.47+.116*i
  slab(.512,3.616-.003*i,z,.353,.035,.062,.014,'steel')
 plate([(.705,-1.424),(.856,-1.484),(1.16,-2.582),(.968,-2.534)],3.419,3.484,'dark')
 plate([(.936,-1.498),(1.019,-1.519),(1.244,-2.436),(1.173,-2.365)],3.43,3.476,'pearl')
 loft([(-2.761,.851,3.584,.049,.32,.019),(-2.529,.822,3.597,.081,.447,.029),(-1.818,.739,3.479,.093,.119,.026)],'steel',2)
 begin('Wing'+h)
 # exposed yoke and detachable spar
 axle(1.53,3.282,-.875,.184,.163,'porcelain',2)
 axle(1.53,3.282,-.959,.109,.025,'carbon',2)
 axle(1.53,3.282,-.975,.065,.017,'ice',2)
 plate([(1.672,-.467),(1.861,-.512),(3.606,-3.109),(3.248,-2.875)],3.349,3.413,'porcelain',.017)
 plate([(1.64,-.708),(1.702,-.789),(2.708,-2.86),(2.559,-2.804)],3.336,3.402,'steel',.018)
 plate([(1.57,-1.074),(1.733,-1.387),(2.243,-2.576),(1.473,-2.45)],3.352,3.399,'porcelain',.02)
 plate([(1.516,-1.088),(1.619,-1.253),(1.543,-2.339),(1.401,-2.327)],3.362,3.411,'pearl',.018)
 plate([(1.509,-2.571),(2.463,-2.771),(2.559,-2.987),(1.452,-2.828)],3.285,3.375,'dark',.019)
 for j in range(3):
  x=1.541+j*.23;z=-2.674-j*.042
  slab(x,3.375,z,.154,.017,.042,.008,'ice')
 plate([(2.826,-2.112),(3.015,-2.335),(3.288,-2.947),(2.988,-2.798)],3.375,3.416,'blue',.012)
 plate([(2.973,-2.319),(3.017,-2.386),(3.195,-2.831),(3.122,-2.79)],3.412,3.425,'ice',.004)
 plate([(1.458,-.553),(1.9,-.727),(3.512,-3.159),(3.002,-2.883)],3.112,3.201,'alloy')
 plate([(1.472,-1.004),(1.593,-1.036),(2.418,-2.771),(1.422,-2.565)],3.107,3.176,'steel')
 begin('Chest')
 # Spine, intake and continuous leading edge
 plate([(.159,2.193),(.235,2.059),(.425,.639),(.382,.783)],3.518,3.567,'steel',.019)
 plate([(.236,1.721),(.27,1.669),(.358,.886),(.327,.907)],3.562,3.575,'ice',.005)
 plate([(.447,.687),(.819,1.162),(.846,-.282),(.442,-.55)],3.422,3.568,'alloy')
 plate([(.491,.503),(.759,.782),(.746,-.275),(.492,-.417)],3.510,3.59,'carbon')
 for j in range(5):
  slab(.615,3.589,.419-j*.152,.182,.038,.074,.013,'steel')
 loft([(-.823,.812,3.339,.242,.314,.069),(-.42,.888,3.335,.323,.505,.062),(.585,.849,3.28,.267,.545,.079),(.988,.764,3.322,.133,.176,.035)],'alloy',2)
 plate([(.391,1.904),(.664,1.537),(.69,1.381),(.442,1.625)],3.482,3.546,'pearl',.015)
 begin('Head')
 loft([(2.715,.268,1.013,.108,.193,.043),(2.815,.319,.977,.145,.47,.036),(3.019,.351,.918,.147,.565,.056),(3.134,.258,.922,.121,.314,.044)],'pearl')
 loft([(1.042,.201,3.093,.332,.142,.049),(1.176,.194,3.083,.337,.123,.046),(1.335,.127,3.064,.183,.078,.026)],'steel',2)
 begin('Shoulder'+h)
 plate([(1.079,.99),(1.798,-.005),(1.743,-.32),(1.065,-.563)],3.523,3.61,'porcelain')
 plate([(1.188,.583),(1.576,.066),(1.58,-.088),(1.18,-.236)],3.594,3.63,'dark',.014)
 plate([(1.245,.336),(1.473,.037),(1.474,-.019),(1.239,-.121)],3.627,3.641,'blue',.005)
 plate([(1.617,-.472),(1.98,-.331),(2.183,-.661),(1.729,-.728)],3.505,3.586,'steel',.019)
 plate([(1.852,-.523),(1.96,-.486),(2.064,-.629),(1.91,-.654)],3.582,3.595,'ice',.005)
 loft([(1.073,3.236,.564,.23,.537,.052),(1.425,3.251,.192,.184,.447,.044),(1.797,3.332,-.232,.113,.211,.026)],'carbon',0)
 loft([(1.119,3.252,.79,.071,.079,.016),(1.427,3.272,.411,.053,.058,.014),(1.66,3.324,.094,.029,.038,.011)],'ice',0)
 begin('Torso')
 for i in range(3):
  y=2.287+.147*i
  slab(.302+.062*i,y,.132,.138,.079,.354+.051*i,.034,'alloy')
 loft([(2.432,.34,.12,.167,.387,.061),(2.71,.515,.197,.336,.653,.072),(2.928,.657,.204,.344,.76,.072),(3.02,.688,.197,.309,.52,.053)],'porcelain')
 loft([(2.538,.239,.445,.062,.086,.018),(2.678,.32,.548,.092,.077,.026),(2.735,.354,.558,.072,.081,.023)],'ice')
 begin('Pelvis')
 loft([(1.537,.673,-.081,.171,.467,.043),(1.704,.66,-.026,.228,.729,.052),(1.939,.535,-.017,.288,.656,.074),(2.036,.484,.004,.205,.485,.062)],'steel')
 loft([(1.612,.692,-.025,.156,.443,.047),(1.846,.654,.061,.216,.597,.058),(1.991,.55,.053,.126,.457,.037)],'porcelain')
 begin('UpperArm'+h)
 axle(1.494,3.065,-.04,.187,.068,'steel')
 axle(1.534,3.065,-.04,.113,.026,'alloy')
 slab(1.356,2.701,.222,.212,.222,.102,.035,'steel')
 begin('Forearm'+h)
 axle(1.576,2.31,-.1,.119,.057,'carbon')
 axle(1.617,2.31,-.1,.078,.027,'alloy')
 loft([(1.611,1.696,.176,.079,.316,.023),(1.934,1.755,.11,.154,.523,.043),(2.216,1.681,-.082,.187,.489,.045),(2.503,1.581,-.366,.082,.133,.028)],'alloy')
 loft([(1.689,1.547,.462,.212,.091,.024),(1.984,1.49,.429,.273,.127,.028),(2.229,1.464,.223,.176,.129,.038)],'porcelain')
 slab(1.508,1.824,.481,.087,.194,.045,.017,'steel')
 slab(1.521,1.474,.236,.387,.153,.416,.031,'steel')
 for i in range(3):
  slab(1.59,1.25,.383-.139*i,.287,.262,.118,.032,'steel')
  slab(1.588,1.191,.383-.139*i,.305,.109,.104,.021,'carbon')
 slab(1.428,1.303,.443,.131,.208,.136,.032,'alloy')
 begin('Thigh'+h)
 loft([(1.261,.522,.348,.187,.123,.039),(1.454,.51,.367,.314,.106,.033),(1.646,.475,.333,.273,.094,.023)],'alloy')
 begin('Shin'+h)
 axle(.777,.99,.12,.161,.066,'carbon');axle(.816,.99,.12,.101,.037,'alloy')
 loft([(.338,.635,.204,.149,.11,.033),(.792,.624,.381,.272,.117,.044),(.968,.594,.436,.255,.121,.045),(1.132,.557,.379,.151,.102,.023)],'alloy')
 loft([(.747,.637,.418,.096,.065,.024),(.935,.601,.487,.147,.067,.019),(1.058,.568,.435,.123,.059,.022)],'dark')
 loft([(.835,.636,.475,.057,.027,.007),(.951,.599,.526,.057,.023,.008)],'ice')
 loft([(.302,.785,-.312,.088,.131,.032),(.694,.882,-.206,.163,.447,.049),(.859,.839,-.121,.134,.385,.041)],'porcelain')
 begin('Foot'+h)
 slab(.641,.144,-.246,.411,.257,.278,.063,'steel')
 loft([(.165,.643,.348,.254,.434,.054),(.238,.642,.303,.297,.326,.052),(.351,.644,.179,.276,.199,.039)],'alloy')

def finish():
 pal={'carbon':'17212d','steel':'45576b','alloy':'91a4b9','porcelain':'cddce6','pearl':'eef3f5','ice':'87f6ff','dark':'232d3c','blue':'346287','fuel':'e68644'}
 def rgb(v):
  return tuple((int(v[i:i+2],16)/255)**2.2 for i in (0,2,4))+(1.,)
 for n in ['KITE_Silver','KITE_Photon']:
  mat=bpy.data.materials.new(n);mats.append(mat)
  mat.use_backface_culling=True;mat.use_nodes=True;mat.diffuse_color=(.68,.75,.83,1)
  tree=mat.node_tree;pn=tree.nodes.get("Principled BSDF")
  pn.inputs['Roughness'].default_value=.41;pn.inputs['Metallic'].default_value=.24 if len(mats)==1 else .02
  if len(mats)==2:
   pn.inputs['Emission Color'].default_value=rgb(pal['ice']);pn.inputs['Emission Strength'].default_value=1.2
  c=tree.nodes.new('ShaderNodeVertexColor');c.layer_name='Paint';tree.links.new(c.outputs[0],pn.inputs['Base Color'])
 for key,v in V.items():
  if not v:continue
  me=bpy.data.meshes.new(key+'_Panel')
  me.from_pydata(v,[],F[key]);me.update()
  for mat in mats:me.materials.append(mat)
  col=me.color_attributes.new(name='Paint',domain='CORNER',type='BYTE_COLOR')
  for p,color in zip(me.polygons,C[key]):
   p.material_index=1 if color=='ice' else 0
   for i in p.loop_indices:col.data[i].color=rgb(pal[color])
  bm=bmesh.new();bm.from_mesh(me);bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:])
  if bm.calc_volume(signed=True)<0:bmesh.ops.reverse_faces(bm,faces=bm.faces[:])
  assert all(e.is_manifold for e in bm.edges)
  assert all(len(f.verts)==4 and f.calc_area()>1e-9 for f in bm.faces)
  bm.to_mesh(me);bm.free();me.update()
  ob=bpy.data.objects.new(key+'_Armor',me);bpy.context.collection.objects.link(ob);ob.parent=O[key]
def smooth(t):
 t=max(0,min(1,t));return t*t*(3-2*t)
def pose(clip,t):
 # Joint space: leg pitching positive folds toward the back. Compensate chest pitch.
 a=smooth((t-.05)/.86) if clip in ('Transform','Glide') else 0
 air=clip=='Transform'; g=clip=='Glide'
 fold=smooth((t-.14)/.76) if a else 0
 k=smooth(t/.4)-smooth((t-.4)/.28);p=smooth((t-.4)/.28)-smooth((t-.68)/.32)
 yaw=th=0
 if clip.startswith('Sweep'):yaw=(18*k-80*p)*(1 if clip[-1]=='L' else -1)
 if clip=='Thrust':th=-.31*k+.34*p
 crouch=.0
 if clip in ('Rest','Jump'):
  crouch=smooth(t) if clip=='Rest' else .61*(.5-.5*cos(4*pi*t))
 elif clip.startswith('Sweep') or clip=='Thrust':crouch=.96*(k+p)
 if a:crouch=sin(t*pi)**2*.55
 pitch=66*fold if air else (54*fold if g else 14*crouch)
 if clip=='Thrust':pitch+=th*27
 dive=20.5*(k+p) if clip=='Thrust' else 0
 bank=(21 if clip=='Sweep_L' else -21)*(k+p) if clip.startswith('Sweep') else 0
 def r(n,x=0,y=0,z=0):
  O[n].rotation_quaternion=Euler((radians(x),radians(y),radians(z)),'ZYX').to_quaternion()
 r('Torso',pitch,0,0);r('Chest',-pitch,0,0)
 O['Chest'].rotation_quaternion=Euler((radians(-pitch),0,0)).to_quaternion() @ Euler((radians(dive),radians(bank),radians(yaw)),'XYZ').to_quaternion()
 r('Mantle',-79*(1-smooth(t/.53)) if air or g else -79+24*crouch+23*abs(bank)/21)
 r('Head',18*a,0,-yaw*.42)
 for sign in (1,-1):
  h='_L' if sign==1 else '_R'
  r('Shoulder'+h,0,0,sign*3*k if clip=='Thrust' else 0)
  wing=smooth((t-.14)/.63) if air else 0
  r('Wing'+h,0,sign*(76*(1-wing)-max(0,bank*sign)*2.91 if not g else 76-44*a),0)
  arm=(-9*crouch + (53 if air else 57.6)*a)
  if clip.startswith('Sweep'):arm+=sign*yaw*.12+max(0,sign*bank)*2.27
  r('UpperArm'+h,arm,-sign*(5*crouch+3*sin(pi*a)),0)
  r('Forearm'+h,-16*crouch+(36 if air else -70.6)*fold+(50./21)*max(0.,sign*bank),0,0)
  thigh=-54*crouch+(66 if air else 74)*fold
  shin=108*crouch+(42 if air else 36)*fold
  r('Thigh'+h,thigh);r('Shin'+h,shin);r('Foot'+h,-thigh-shin+(86 if air else 45)*fold)
 # kinematic floor based on actual pads, keep them on ground when standing.
 bpy.context.view_layer.update()
 def floor(keys):
  return min((O[n].matrix_world@v).z for n in keys for v in V[n])
 pelvis=O['Pelvis']
 target=2.10 if air else 1.15
 pelvis.location=B((0,1.80,(-1.41*sin(radians(pitch)) if a else th-1.41*sin(radians(pitch)))))
 bpy.context.view_layer.update()
 lift=-floor(['Foot_L','Foot_R','Shin_L','Shin_R'])
 if a:
  lift=(1-fold)*lift+fold*(target-O['Chest'].matrix_world.translation.z)
 pelvis.location.z+=lift
 bpy.context.view_layer.update()
 clearance=floor([i for i in V if V[i]])
 if clearance<0 or (g and fold>=.99):pelvis.location.z-=clearance
 bpy.context.view_layer.update()
def animate():
 scene=bpy.context.scene
 keys={'Transform':[0,3,6,9,12,15,18,21,24,27,30,33,36],'Glide':[0,3,6,9,12,15,18,21,24,27,30,33,36],'Rest':[0,3,6,9,12,15,18,21,24],'Thrust':[0,5,10,15,20,24,29,34,38,44,50],'Sweep_L':[0,5,10,15,20,24,29,34,38,44,50],'Sweep_R':[0,5,10,15,20,24,29,34,38,44,50],'Jump':list(range(0,41,2))}
 for ob in O.values():ob.rotation_mode='QUATERNION'
 metrics={}
 for clip,frames in keys.items():
  metrics[clip]=[]
  for o in O.values():
   if o.animation_data:o.animation_data.use_nla=False
  for f in frames:
   t=f/frames[-1];pose(clip,t)
   if f in (0,20,24,29,34,36) and clip not in ('Jump','Sweep_R'):
    heights={key: round(min((O[key].matrix_world@v).z for v in vs),3) for key,vs in V.items() if vs and key in ('Wing_L','Mantle','Forearm_L','Foot_L','Shin_L','Foot_R','Forearm_R','Shoulder_L')}
    print('STANCE',clip,f,round(O['Nose'].matrix_world.translation.z,3),round(O['Edge_L'].matrix_world.translation.z,3),heights,flush=True)
   for key,o in O.items():
    if key.startswith(('Nose','Edge','Tip','Rig')):continue
    o.keyframe_insert('rotation_quaternion',frame=f)
    if key=='Pelvis':o.keyframe_insert('location',frame=f)
   metrics[clip].append([f]+[list(round(i,4)for i in O[n].matrix_world.translation)for n in ['Nose','Edge_L','Tip_L','Wing_L','Foot_L','Forearm_L']])
  for key,ob in O.items():
   ad=ob.animation_data
   if not ad or not ad.action:continue
   action=ad.action;action.name=clip+'_'+key
   for fc in action.fcurves:
    for kp in fc.keyframe_points:kp.interpolation='LINEAR'
   ad.action=None;tr=ad.nla_tracks.new();tr.name=clip;tr.strips.new(clip,0,action);tr.mute=True
 for o in O.values():
  if o.animation_data:
   o.animation_data.use_nla=True
   for tr in o.animation_data.nla_tracks:tr.mute=False
 pose('Transform',0)
 (out/'poses.json').write_text(json.dumps(metrics))
 scene.frame_start=0;scene.frame_end=36;scene.frame_set(0)
def build(stage='final'):
 global detail
 detail=stage!='prototype'
 out.mkdir(parents=True,exist_ok=True)
 bpy.ops.wm.read_factory_settings(use_empty=True)
 scene=bpy.context.scene;scene.name='SERA KITE';scene.unit_settings.system='METRIC';scene.render.fps=30
 shell();finish();animate()
 for ob in O.values():
  if ob.animation_data:
   for tr in ob.animation_data.nla_tracks:tr.mute=tr.name!='Transform'
 bpy.ops.wm.save_as_mainfile(filepath=str((out/'KITE.blend').resolve()),compress=True)
 for ob in O.values():
  if ob.animation_data:
   for tr in ob.animation_data.nla_tracks:tr.mute=False
 bpy.ops.export_scene.gltf(filepath=str((out/'KITE.glb').resolve()),export_format='GLB',export_animation_mode='NLA_TRACKS',export_force_sampling=True,export_frame_range=False,export_yup=True,export_optimize_animation_size=True,export_morph=False,export_cameras=False,export_lights=False)
 return {'stage':stage,'quads':sum(len(x) for x in F.values()),'glb_bytes':(out/'KITE.glb').stat().st_size}
def inspect_export():
 bpy.ops.wm.read_factory_settings(use_empty=True);bpy.ops.import_scene.gltf(filepath=str((out/'KITE.glb').resolve()))
 sc=bpy.context.scene;sc.frame_set(0)
 result={}
 for o in sc.objects:
  if o.type=='MESH':
   result[o.name]=[round(min([v.co[i] for v in o.data.vertices]),5) for i in range(3)]+[round(max([v.co[i] for v in o.data.vertices]),5) for i in range(3)]
 (out/'dimensions.json').write_text(json.dumps(result,indent=1))
 return {'count':len(result),'refs':{n:list(bpy.data.objects[n].matrix_world.translation) for n in ['Nose','Edge_L','Edge_R']},'actions':len(bpy.data.actions)}
