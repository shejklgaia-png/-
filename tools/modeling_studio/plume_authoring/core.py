"""PLUME | KITE. Front drafting coordinates (outboard, aft, down), 200 units per metre.
Curved castings, bevelled spines, a hinged tail and telescoping feather fan."""
import math,bpy,bmesh,json
from pathlib import Path
from math import sin,cos,radians as rad,pi
from mathutils import Vector,Quaternion,Euler,Matrix
from mathutils.bvhtree import BVHTree
V=Vector
nodes={};pos={};parts={};flip=1;unit=200
export=Path('export')
pigment=['191821','302d36','48434b','675e63','827980','9e9498','b7adb0','cdc2c0','e0d7d4','f1eae4','f9f6ef','a6dcff','61738d','302b29']
def linear(c):
 return tuple(((int(c[i:i+2],16)/255+.055)/1.055)**2.4 for i in (0,2,4))+(1.,)
swatch=[linear(c) for c in pigment]
def vec(p):return V((flip*p[0],p[1],909-p[2]))/unit
def pivot(n,p,base=None):
 global active
 if flip<0:n=n.replace('.L','.R');base=base.replace('.L','.R')
 active=n
 a=bpy.data.objects.new(n,None)
 bpy.context.collection.objects.link(a)
 a.empty_display_size=.042
 nodes[n]=a;pos[n]=vec(p)
 if base:a.parent=nodes[base]
 a.location=pos[n]-(pos[base] if base else V())
 parts[n]=[[],[],[]]
def rings(R,c,accent=None,tone=None):
 verts,faces,colors=parts[active]
 start=len(verts);d=len(R[0]);assert d%2==0
 for row in R:
  assert len(row)==d
  verts.extend([vec(p)-pos[active] for p in row])
 def quad(a,b,g,h,col):
  faces.append((a+start,b+start,g+start,h+start));colors.append(col)
 for j in range(len(R)-1):
  for k in range(d):
   a=j*d+k;b=j*d+(k+1)%d
   mat=tone[j] if tone else (accent[k] if accent else c)
   quad(a,b,b+d,a+d,mat)
 for t in (0,(len(R)-1)*d):
  for j in range(d//2-1):quad(t+j,t+j+1,t+d-j-2,t+d-j-1,c)
def beam(c,points,steps=8):
 # shaped metal hose or actuator of changing radius
 P=[V(t[:3])for t in points]
 A=(P[-1]-P[0]).normalized();u=A.orthogonal().normalized();v=A.cross(u).normalized()
 rings([[x+(cos(2*pi*(j+.5)/steps)*u+sin(2*pi*(j+.5)/steps)*v)*r[-1] for j in range(steps)] for x,r in zip(P,points)],c)
def ram(c,a,b,r):
 u=V(a);v=V(b);t=(v-u).normalized()*min(r*.21,(v-u).length*.2)
 beam(c,[(*u,r*.86),(*(u+t),r),(*(v-t),r),(*v,r*.86)])
def hub(o,r,w,angle=0,rich=True):
 # rolls on a transverse spindle, banded outer race and recessed pin
 x,y,z=o;u=V((cos(rad(angle)),-sin(rad(angle)),0));v=V((-u.y,u.x,0));k=V((0,0,1))
 def lathe(profile,tints,count=16):
  rings([[V(o)+w*d*u+r*s*(v*cos(2*pi*i/count)+k*sin(2*pi*i/count)) for i in range(count)]for d,s in profile],1,tone=tints)
 lathe([(-.51,.68),(-.45,.91),(-.38,.95),(-.29,.95),(-.25,.82),(.23,.82),(.27,1),(.409,1),(.47,.93),(.47,.68),(.412,.61),(.412,.34),(.49,.29)],[3,2,1,4,0,3,2,5,3,1,2,4],16 if rich else 10)
 if rich:
  lathe([(-.158,.83),(-.132,.94),(.068,.94),(.096,.83)],[4,2,4],14)
  lathe([(.413,.41),(.5,.39),(.532,.27),(.532,.19),(.487,.15)],[3,4,3,0],10)
def shell(c,*rows):
 # stations: down,x,aft, transverse and sagittal diameter
 rings([[(x+u*w,y+v*d,z) for u,v in [(-.48,-.262),(-.21,-.5),(.248,-.5),(.5,-.19),(.479,.22),(.202,.5),(-.286,.482),(-.5,.214)]] for z,x,y,w,d in rows],c)
def fin(c,*rows,peak=.41):
 # section across a skew-cut, ridged front plate. Inner and outer corners can have independent height.
 stack=[]
 for r in rows:
  a,l,b,h,y,d=r[:6];bend=r[6] if len(r)>6 else 0
  def pt(t,q):return (a+(b-a)*t,y+d*q+t*bend,l+(h-l)*t)
  stack.append([pt(0,.26),pt(.055,.17),pt(peak,0),pt(.932,.165),pt(1,.3),pt(.955,.87),pt(.75,1),pt(.28,.96),pt(.058,.845),pt(.008,.58)])
 rings(stack,c,accent=[min(10,c+1),c,max(1,c-1),c,max(0,c-2),max(0,c-2),max(0,c-2),max(0,c-1),c,c])
def roof(c,*rows):
 # station: aft / inner and outer x / upper z / thickness / crossfall
 out=[]
 for a,l,r,z,t,s in rows:
  out.append([(l+(r-l)*u,a,z+u*s+t*v) for u,v in [(0,.23),(.042,.095),(.38,0),(.948,.145),(1,.35),(.922,.67),(.51,1),(.032,.895)]])
 rings(out,c,accent=[c,min(10,c+1),c,max(c-1,0),max(0,c-2),max(0,c-3),max(0,c-2),max(0,c-1)])
def facet(c,a,b,d,e,depth):
 # four corner strip on an arbitrary plane, with a turned perimeter
 ring=[V(t)for t in (a,b,d,e)]
 center=sum(ring,V())*.25
 rings([[center+(q-center)*k+V(depth)*f for q in ring] for f,k in ((0,.938),(.12,1),(.786,.997),(1,.882))],c,tone=[min(10,c+1),max(0,c-1),max(0,c-2)])
def shin():
 pivot('Haunch.L',(52,9,348),'Basin')
 hub((57,6,352),38,56,10,False)
 beam(1,[(66,2,356,39),(97,5,400,47),(124,-10,496,32),(126,-12,537,23)])
 shell(2,(365,70,12,94,101),(422,100,16,117,135),(480,123,1,81,94),(516,127,-8,58,59))
 # outer knife cut thigh and inner knee fork
 fin(7,(57,328,92,333,-44,84,25),(89,380,135,372,-66,124,17),(135,462,158,429,-69,96,18),(162,516,166,513,-55,33,4),peak=.29)
 fin(9,(73,319,106,329,-59,42),(63,361,122,353,-72,91),(79,414,142,450,-80,80),(121,462,164,510,-79,42,12),(151,500,157,511,-65,22),peak=.473)
 fin(6,(28,385,47,347,-36,79),(37,434,73,384,-62,109),(52,458,86,420,-65,105),(125,527,129,502,-60,30),peak=.63)
 fin(1,(80,425,85,429,-73,27),(107,471,128,479,-77,31),(128,498,138,498,-72,18))
 fin(11,(89,444,94,446,-80,8),(116,480,121,478,-81,9))
 fin(4,(112,349,130,366,33,41),(153,409,169,427,11,65),(148,500,152,493,-5,41))
 pivot('Hock.L',(130,-14,543),'Haunch.L')
 hub((130,-14,543),35,61,23)
 beam(1,[(132,-9,550,23),(160,14,632,43),(189,27,739,21),(227,9,838,18)])
 # inset joint end and V-shaped rear slot
 fin(3,(95,534,113,548,-33,56),(103,600,161,588,-36,82),(128,644,161,611,-25,67))
 shell(3,(588,151,11,78,98),(618,162,22,103,119),(684,177,36,81,108),(732,190,27,49,65),(810,213,7,38,46))
 fin(6,(95,534,102,539,3,16),(96,611,118,568,-17,103),(104,633,139,589,-10,136),(173,698,178,685,4,72))
 fin(5,(109,592,151,568,-40,46),(128,631,193,586,-25,77),(177,704,216,629,18,80),(203,761,212,742,19,25))
 # narrow light-catching outside guard, forked crown
 fin(8,(164,543,168,518,-15,25),(161,573,213,585,-39,73),(194,695,222,640,-22,78),(208,727,214,702,-16,33))
 fin(1,(115,610,127,608,-57,22),(148,666,177,676,-47,35),(177,702,186,711,-29,18))
 fin(8,(89,538,106,547,-49,25),(96,591,170,592,-64,54),(102,612,180,617,-63,86),(161,653,199,683,-53,73),(191,723,204,732,-41,47),peak=.766)
 # long curved tibia flaring into two ankle blades
 fin(9,(152,584,166,595,-62,33),(158,628,206,582,-67,89),(185,708,217,679,-53,95),(211,777,245,753,-50,83),(229,859,253,820,-61,54),(234,855,243,840,-52,38),peak=.622)
 fin(7,(209,699,214,690,1,34),(228,792,266,774,-24,64),(252,822,278,854,-44,28),(271,843,279,856,-35,16))
 fin(7,(194,729,201,737,-16,20),(177,803,224,789,-22,48),(219,851,232,833,-41,37))
 fin(8,(162,771,168,774,4,15),(177,806,196,779,-16,44),(214,829,221,818,-25,39))
 # polished leading arris and dark inlaid cheek at the ankle
 fin(10,(189,658,193,647,-63,13),(209,721,213,713,-57,14),(229,792,234,791,-55,17),(242,836,244,833,-64,13))
 fin(2,(194,760,199,768,-26,22),(196,789,204,800,-37,24),(206,813,210,814,-39,18))
 pivot('Toe.L',(228,6,837),'Hock.L')
 hub((228,6,837),26,52,-30,False)
 # split toe bearing, open heel
 ram(1,(224,0,838),(254,-73,887),22)
 ram(2,(226,14,838),(204,65,883),18)
 fin(6,(178,854,201,842,31,33),(156,898,203,881,46,45),(159,909,197,909,42,55))
 shell(1,(848,236,-23,36,71),(884,248,-41,52,113),(908,251,-53,60,147))
 # two articulated landing prongs
 pivot('Spur.L',(250,-46,880),'Toe.L')
 fin(9,(216,852,232,843,-81,39),(211,871,260,872,-111,67),(230,898,304,906,-134,78),(281,909,311,909,-143,60),peak=.75)
 fin(8,(270,845,279,850,-22,17),(279,882,311,878,-54,39),(308,909,340,909,-94,44),peak=.36)
 fin(1,(248,880,268,874,-74,28),(278,907,321,909,-96,38))
def arm():
 pivot('Cap.L',(221,0,145),'Canard.L')
 hub((222,0,145),36,94,9,False)
 ram(2,(224,3,83),(222,0,146),19)
 pivot('Upper.L',(222,0,145),'Cap.L')
 beam(1,[(224,0,147,30),(236,-1,205,28),(248,-4,264,22)])
 fin(7,(176,143,198,121,-8,54),(187,169,225,169,-38,86),(218,229,231,214,-21,54))
 fin(9,(179,111,268,94,-58,116),(209,160,271,130,-53,88),(227,192,250,180,-54,64),(242,226,247,211,-32,34))
 fin(6,(262,124,281,103,-17,53),(246,167,277,139,-26,73),(260,227,267,229,-23,44))
 ram(4,(255,-12,147),(274,-10,220),7)
 ram(4,(223,-17,196),(239,-25,240),11)
 pivot('Cuff.L',(250,23,253),'Upper.L')
 hub((250,-4,260),31,64,22)
 beam(1,[(251,0,261,24),(272,-24,317,34),(265,-58,390,17),(263,-65,410,20)])
 fin(7,(210,249,219,259,-23,21),(208,310,244,290,-34,57),(235,330,267,324,-41,68),(252,380,259,371,-49,30))
 fin(5,(292,228,304,237,-14,39),(282,298,326,307,-52,85),(278,372,313,363,-62,69),(302,452,307,441,-54,33))
 fin(9,(271,261,289,228,-39,25),(259,316,302,288,-66,60),(249,358,282,323,-71,69),(237,385,275,362,-91,56),(235,402,258,387,-96,42),peak=.55)
 fin(8,(285,288,308,303,-21,42),(286,362,322,314,-56,56),(282,404,302,382,-83,46),(298,453,304,420,-75,29))
 fin(7,(244,385,275,357,-92,38),(235,402,289,411,-103,51),(246,417,302,452,-87,30))
 fin(2,(298,319,315,299,-45,32),(282,367,298,360,-74,31),(287,401,292,393,-71,20))
 pivot('Claw.L',(268,-8,400),'Cuff.L')
 hub((265,-70,409),16,39,16,False)
 shell(2,(399,259,-71,34,35),(428,270,-76,47,58),(465,279,-68,43,59))
 fin(7,(278,404,283,410,-78,20),(275,443,302,434,-95,43),(289,476,297,462,-78,22))
 def digit(points,r):
  for j,(a,b) in enumerate(zip(points,points[1:])):
   u=V(a);v=V(b);R=r*(1-.119*j)
   beam((3,2,4,1)[j],[(*u,R*.65),(*u.lerp(v,.19),R),(*u.lerp(v,.76),R*.92),(*v,R*.67 if j!=len(points)-2 else 1)],6)
 pivot('Thumb.L',(261,-7,416),'Claw.L')
 digit([(257,-84,424),(229,-113,438),(217,-123,458),(223,-134,485)],12)
 pivot('Fingers.L',(280,7,440),'Claw.L')
 for i in range(4):
  y=-88+12*i;h=[-12,0,-10,-23][i];x=261+i*10
  digit([(x,y,448),(x+4,y-9,477+h*.37),(x+1,y-15,499+h*.62),(x-9+i*2,y-27,521+h),(x-38+i*3,y-54,543+h)],9-i*.5)
def hull():
 global flip
 flip=1
 pivot('Frame',(0,0,105))
 pivot('Pectoral',(0,0,130),'Frame')
 shell(1,(91,0,22,260,216),(149,0,-1,291,218),(231,0,0,111,154),(249,0,3,78,101))
 pivot('Belly',(0,0,211),'Pectoral')
 shell(1,(212,0,-3,130,142),(282,0,0,78,89),(332,0,2,107,105))
 for i in range(3):
  z=234+i*26
  shell(2,(z,0,-7,105-i*10,134-i*11),(z+11,0,-1,114-i*10,136-i*11),(z+36,0,-5,71,91))
 pivot('Basin',(0,2,324),'Belly')
 shell(2,(299,0,-1,131,110),(343,0,0,178,134),(388,0,6,75,97))
 fin(9,(-26,302,32,297,-77,45),(-23,327,30,320,-92,64),(-1,427,4,436,-81,25),peak=.54)
 pivot('Mask',(0,-159,133),'Pectoral')
 shell(1,(91,0,-145,85,68),(129,0,-189,126,131),(164,0,-186,102,110),(194,0,-187,22,44))
 fin(2,(-50,123,50,123,-254,49),(-28,146,28,146,-269,51),(-3,171,3,171,-247,26))
 pivot('Dart',(0,0,94),'Frame')
 roof(8,(-445,-1,1,93,3,0),(-291,-39,39,80,30,0),(-93,-85,85,49,81,0),(121,-76,76,53,63,0),(204,-69,69,72,28,0))
 pivot('Spear',(0,-445,94),'Dart')
 for flip in [1,-1]:
  pivot('Sight.L',(0,-254,133),'Mask')
  fin(2,(0,127,40,111,-278,18,17),(3,142,30,130,-273,19,12))
  fin(11,(0,129,38,114,-281,10,15),(2,135,28,124,-280,11,11))
  fin(6,(6,142,44,124,-258,14,21),(9,174,27,151,-230,28,13))
  pivot('Breast.L',(61,-89,157),'Pectoral')
  fin(5,(0,199,106,127,-155,81,36),(14,245,120,168,-128,95,42),(18,253,66,223,-118,59,23))
  fin(9,(1,178,51,134,-196,49,6),(5,205,107,133,-190,67,14),(14,217,89,162,-172,64,11))
  fin(6,(16,212,53,173,-149,56),(27,205,147,123,-150,96,87),(77,206,155,168,-87,67,46))
  fin(11,(54,199,100,170,-126,8,21),(53,204,96,177,-126,10,20))
  fin(1,(101,138,211,98,-72,119),(92,192,187,162,-33,105),(100,191,118,193,-24,77))
  pivot('Skirt.L',(77,7,311),'Basin')
  fin(7,(8,304,63,273,-68,70,33),(18,328,82,285,-79,71,26),(34,339,91,306,-77,67,41))
  fin(8,(91,270,97,277,-29,29),(105,316,156,342,-40,65,31),(140,346,175,375,-12,53,12),(182,429,192,443,13,24))
  fin(4,(96,277,111,297,17,51),(144,362,179,370,21,49),(177,411,191,446,22,18))
  pivot('Canard.L',(143,-25,111),'Frame')
  roof(5,(-363,20,31,94,12,8),(-199,37,182,87,61,5),(-71,39,279,79,91,13),(87,41,420,71,54,20),(203,50,480,84,27,8))
  roof(9,(-388,15,18,95,5,1),(-193,62,166,71,32,14),(18,121,235,63,40,18),(198,91,215,72,18,14))
  roof(8,(-189,165,169,87,15,1),(-17,161,309,67,48,16),(152,185,432,67,41,18),(220,208,469,80,22,8))
  roof(9,(-60,266,273,89,8,1),(100,335,411,80,27,5),(224,403,493,79,16,10),(241,493,502,91,4,3))
  roof(8,(-207,99,118,109,14,-5),(-121,123,245,92,72,-2),(-35,161,266,93,42,2))
  roof(2,(-76,87,126,66,12,5),(60,77,149,64,33,12),(161,72,159,67,30,13))
  for i in range(4):
   y=-34+36*i
   roof(4,(y,87,131,58,13,2),(y+13,86,133,56,13,4))
  # deep root under both the shoulder and deployable flight rail
  shell(2,(83,262,102,117,176),(116,274,106,137,193),(137,271,103,111,184))
  ram(2,(249,15,95),(238,-18,197),24)
  ram(4,(250,17,95),(234,-15,178),32)
  # chamfered forward service hatches and paired vent lips
  roof(7,(-127,159,201,78,15,1),(-69,155,240,68,14,5),(-29,180,255,67,15,8),(3,190,206,68,12,3))
  roof(8,(29,233,338,63,18,16),(90,264,385,66,18,14),(132,338,380,76,12,7))
  roof(2,(-157,73,103,69,15,2),(-52,89,131,61,19,5),(104,74,138,58,28,6),(156,82,118,65,19,2))
  roof(4,(112,362,408,85,11,1),(145,370,425,82,13,2),(159,385,425,85,12,2))
  roof(11,(113,373,406,84,7,1),(120,373,410,84,9,2))
  # blue-white navigation slit in dark shoe
  roof(2,(-9,288,302,87,13,1),(36,321,351,85,14,0),(88,366,386,85,12,0))
  roof(11,(18,316,325,84,14,1),(62,357,365,84,15,0))
  # sealing lip spanning the changing incidence of the wing root
  roof(3,(120,251,312,102,26,1),(184,244,338,95,32,6),(229,259,340,94,22,7),(250,311,343,97,12,4))
  roof(7,(117,266,317,89,18,7),(170,263,347,82,25,11),(243,305,356,92,17,6),(265,325,340,98,8,2))
  pivot('Locus.L',(486,277,94),'Canard.L')
  arm();shin();wing();jets()
  refine()
def refine():
 def reshape(k,fn):
  name=k+('.L' if flip==1 else '.R')
  v=parts[name][0]
  for i,xyz in enumerate(v):
   t=(xyz+pos[name])*unit
   a=fn(t.x*flip,t.y,909-t.z)
   v[i]=vec(a)-pos[name]
 for k in ['Upper','Cuff','Claw','Thumb','Fingers']:
  reshape(k,lambda x,y,z:(x+max(0,min(1,(z-260)/148))*4,y+min(63,max(0,(z-145)*.24)),z-7))
 for k in ['Haunch','Hock','Skirt','Toe','Spur']:
  reshape(k,lambda x,y,z:(x-(x-(56+(z-336)*.362))*(.16 if k=='Haunch' else .084)-3,y+11,z))
 reshape('Canard',lambda x,y,z:(x*.968,y+36,94+(z-94)*.80-18*sin(pi*min(1,x/486))))
 reshape('Breast',lambda x,y,z:(x*.93,y,z-10))
 reshape('Upper',lambda x,y,z:(240+(x-240)*.93,y+12,z+2))
 reshape('Cuff',lambda x,y,z:(269+(x-269)*.955,y+17,z+1))
 for k in ['Claw','Thumb','Fingers']:reshape(k,lambda x,y,z:(256+(x-256)*.98,y+14,z-1))
def wing():
 # Laminate fan around transverse rotor. Stored at an angle, unrolls only after lifting.
 pivot('Foil.L',(307,178,144),'Canard.L')
 hub((307,178,144),31,61,19)
 shell(2,(116,308,172,66,81),(147,312,198,57,68),(169,312,213,41,49))
 for j in range(6):
  pivot('Leaf'+str(j)+'.L',(307,178,144),'Foil.L')
  z=117+j*9
  far=[(520,598),(430,501),(373,421),(342,376),(341,346),(356,325)][j]
  a,b=far
  roof(5,(178,291,325,z+2,8,0),(220,270,348,z+2,9,0),(357,260,359,z+2,8,0),(176+min(a,b),266,348,z+2,7,0))
  if j==0:
   roof(8,(204,280,351,z-4,14,1),(264,274,385,z-8,19,3),(432,251,381,z-7,16,0),(564,256,368,z-4,12,0),(676,243,348,z,7,1),(728,316,354,z,6,0),(749,351,355,z,5,0))
   roof(9,(211,315,347,z-13,15,0),(284,298,382,z-16,19,1),(503,331,377,z-12,17,1),(671,327,369,z-8,12,2),(747,349,356,z,6,0))
   roof(6,(310,303,347,z+3,16,1),(415,262,362,z+3,13,2),(563,259,344,z+2,11,1),(697,305,351,z,9,2))
   roof(2,(469,341,367,z+7,9,0),(619,342,366,z+5,9,0),(738,346,354,z+3,3,0))
   roof(2,(499,341,361,z-12,10,1),(591,335,374,z-13,13,0),(692,345,367,z-9,8,2),(739,350,356,z-2,7,1))
   roof(11,(578,359,367,z-15,7,0),(639,357,365,z-13,6,0))
  else:
   # snub-ended trapezoid compensates its deployed yaw
   roof(7 if j%2 else 8,(203,279,333,z,9,1),(321,247,372,z,9,0),(142+min(a,b),235,379,z,9,1),(177+min(a,b),233,377,z,7,1))
   if abs(a-b)>8:
    l,r=(368,378) if b>a else (233,250)
    roof(7,(158+min(a,b),234,378,z,9,1),(178+max(a,b),l,r,z,7,0))
   if j==5:
    roof(8,(218,297,324,z+2,12,4),(249,260,345,z+4,20,3),(343,261,379,z+4,25,-2),(450,265,354,z+4,20,4),(498,313,351,z+3,13,3))
    roof(7,(255,256,287,z+6,12,2),(324,239,289,z+6,20,5),(407,239,287,z+5,18,4),(507,270,285,z+5,6,2))
    roof(8,(348,325,369,z+6,19,6),(429,305,361,z+5,26,-1),(517,333,353,z+3,14,4))
 pivot('Mantle.L',(113,165,94),'Canard.L')
 roof(5,(-53,4,93,91,27,1),(27,2,170,86,36,12),(189,1,211,84,41,14),(239,1,142,89,21,7))
 roof(8,(-55,13,56,83,12,5),(57,7,137,66,21,19),(189,11,163,70,26,10),(240,31,112,88,11,0))
 pivot('Tail.L',(82,182,100),'Mantle.L')
 roof(2,(-52,12,135,109,38,10),(121,6,189,112,42,7),(224,26,152,111,39,5))
 roof(7,(-45,25,62,119,33,-15),(52,12,165,84,54,20),(173,24,152,91,56,12),(265,56,122,106,27,11))
 roof(5,(84,65,157,94,39,2),(258,60,144,108,38,4),(290,75,116,115,18,4))
def jets():
 pivot('Jets.L',(189,75,714),'Hock.L')
 shell(3,(606,152,70,40,44),(649,167,78,95,79),(725,192,81,93,85),(790,216,71,63,56))
 fin(7,(131,591,158,570,73,42),(122,639,200,654,88,62),(184,754,226,728,80,54),(210,780,236,770,62,35))
 shell(1,(739,198,79,74,67),(809,222,74,62,49),(839,230,70,42,45))
 shell(6,(734,202,79,87,76),(747,204,78,88,82),(780,218,76,78,71),(784,220,76,72,66))
 shell(2,(795,221,73,69,61),(860,235,72,57,52),(879,239,73,53,45))
 shell(4,(808,222,73,76,65),(821,225,73,74,63),(845,232,73,62,59))
 shell(1,(862,236,73,48,43),(891,241,73,39,38))
 shell(11,(847,233,99,16,10),(883,239,98,20,11),(896,242,75,24,23))
def bake():
 materials=[]
 for key in ('Porcelain','Cryo'):
  m=bpy.data.materials.new(key);m.use_nodes=True
  tree=m.node_tree;shade=tree.nodes.get('Principled BSDF')
  attr=tree.nodes.new('ShaderNodeVertexColor');attr.layer_name='Enamel'
  tree.links.new(attr.outputs[0],shade.inputs['Base Color'])
  shade.inputs['Metallic'].default_value=.19;shade.inputs['Roughness'].default_value=.42
  if key=='Cryo':
   shade.inputs['Emission Color'].default_value=(.335,.658,1,1)
   shade.inputs['Emission Strength'].default_value=1.8
  materials.append(m)
 for key,(vs,qs,colors) in parts.items():
  if not qs:continue
  mesh=bpy.data.meshes.new(key+'_body')
  mesh.from_pydata(vs,[],qs)
  mesh.materials.append(materials[0])
  if 11 in colors:mesh.materials.append(materials[1])
  bm=bmesh.new();bm.from_mesh(mesh)
  bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
  assert all(e.is_manifold for e in bm.edges)
  assert all(p.calc_area()>1.0e-11 for p in bm.faces),key
  # Make a narrow shadow break and a polished return on broad load-bearing panels.
  # Ring topology stays quad-based, even after cutting the edge.
  bm.normal_update();bm.faces.index_update();bm.verts.index_update()
  for face in bm.faces:
   color=colors[face.index]
   if color<6 or color>10 or key.startswith(('Leaf1','Leaf2','Leaf3','Leaf4','Leaf5')):continue
   if face.normal.z<.12 and face.normal.y>-.3:continue
   if face.calc_area()*unit*unit < 1970 or min(e.calc_length() for e in face.edges)*unit<11:continue
   vs4=[v.co.copy()for v in face.verts]; ids=[v.index for v in face.verts]
   axes=[(vs4[(i+1)%4]-v).normalized() for i,v in enumerate(vs4)]
   if any(axes[j-1].cross(d).dot(face.normal)<.33 for j,d in enumerate(axes)):continue
   boundary=ids
   for inset,depth,shade in [(1.07,.08,max(color-4,3)),(2.0,.81,min(color+1,10))]:
    new=[]
    for i,v in enumerate(vs4):
     new.append(len(vs))
     vs.append(v+((axes[i]-axes[i-1])*inset+face.normal*depth)/unit)
    for i in range(4):
     qs.append((boundary[i-1],boundary[i],new[i],new[i-1]));colors.append(shade)
    boundary=new
   qs[face.index]=boundary
  bm.free();mesh.clear_geometry();mesh.from_pydata(vs,[],qs)
  bm=bmesh.new();bm.from_mesh(mesh)
  bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
  assert all(e.is_manifold for e in bm.edges)
  assert all(p.calc_area()>1.0e-11 for p in bm.faces),key
  bm.to_mesh(mesh);bm.free()
  attr=mesh.color_attributes.new(name='Enamel',type='BYTE_COLOR',domain='CORNER')
  for face,index in zip(mesh.polygons,colors):
   for lp in face.loop_indices:attr.data[lp].color=swatch[index]
   if index==11:face.material_index=1
  mesh.update()
  obj=bpy.data.objects.new(key+'_Armor',mesh);bpy.context.collection.objects.link(obj)
  obj.parent=nodes[key]
def motion():
 sc=bpy.context.scene;sc.name='Deploy';sc.frame_start=0;sc.frame_end=72;sc.render.fps=30
 for frame in range(0,73,3):
  def ease(a,b):
   f=max(0,min(1,(frame-a)/(b-a)))
   return f*f*(3-2*f)
  def drive(k,x=0,y=0,z=0,offset=(0,0,0)):
   o=nodes[k]
   o.location=pos[k]-pos[o.parent.name]+V(offset)/unit
   o.rotation_mode='QUATERNION'
   o.rotation_quaternion=Euler(tuple(map(rad,(x,y,z)))).to_quaternion()
   if k.startswith('Leaf'):
    o.rotation_quaternion=Quaternion((0,1,0),rad(76*side*(1-e)))@o.rotation_quaternion
   for path in ['rotation_quaternion','location']:o.keyframe_insert(data_path=path,frame=frame)
  root=nodes['Frame']
  root.location=pos['Frame']+V((0,0,13.0*sin(pi*ease(0,28))/unit))
  root.keyframe_insert(data_path='location',frame=frame)
  e=ease(4,38)
  f=ease(31,64)
  hip=ease(8,59);final=ease(31,71);a=ease(10,54);w=ease(14,62)
  b=sin(pi*ease(0,55));fold=sin(pi*ease(7,61))
  drive('Belly',78*hip,offset=(0,-55*hip,-33*fold-29*final))
  drive('Basin',10*final)
  drive('Mask',-6*w,offset=(0,28*w,-8*w))
  for side in (1,-1):
   lr='.L' if side==1 else '.R'
   drive('Foil'+lr,-40*(1-e),side*13*(1-e),-side*14*(1-e),offset=(0,-44*(1-e),30*e))
   drive('Mantle'+lr,offset=(0,194*e,4*e))
   drive('Tail'+lr,offset=(0,159*f,32*f))
   drive('Cap'+lr,offset=(side*17*a,0,-63*a))
   drive('Upper'+lr,77*w,-side*6*fold,side*6*w)
   drive('Cuff'+lr,10*w-14*fold)
   drive('Claw'+lr,23*final,side*14*final)
   drive('Thumb'+lr,10*a,side*2*a,-8*side*a)
   drive('Fingers'+lr,-14*a,side*17*a,0)
   drive('Skirt'+lr,0,-side*4*b)
   drive('Haunch'+lr,-15*b,side*11*hip)
   drive('Hock'+lr,39*b+3*final,side*3*hip)
   drive('Toe'+lr,-103*hip-15*b)
   drive('Spur'+lr,-6*hip)
   drive('Jets'+lr,offset=(0,-15*final,-119*final))
   for j in range(6):
    drive('Leaf'+str(j)+lr,0,0,side*([-50,-36,-21,-5,11,25][j]*f))
 sc.frame_set(0)
def build(stage='final'):
 export.mkdir(exist_ok=True)
 hull();bake();motion()
 bpy.ops.wm.save_as_mainfile(filepath=str(export.absolute()/'KITE.blend'),compress=True)
 bpy.ops.export_scene.gltf(filepath=str(export.absolute()/'KITE.glb'),export_format='GLB',export_animation_mode='SCENE',export_anim_scene_split_object=False,export_frame_range=True,export_force_sampling=True,export_optimize_animation_size=True)
 return {'quads':sum(len(q[1])for q in parts.values()),'count':len(nodes),'stage':stage}
def inspect_export():
 path=str(export.absolute()/'KITE.glb')
 bpy.ops.wm.read_factory_settings(use_empty=True)
 bpy.ops.import_scene.gltf(filepath=path)
 o=bpy.context.scene.objects
 return {'distance':[list(o[k].matrix_world.translation)for k in ['Spear','Locus.L','Locus.R']],'n':len(o)}

