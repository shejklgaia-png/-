"""ヘヴィ3段目(真上を通して後ろへ構え、刀身を横に寝かせ、垂直に斬る)の決めポーズを探す: hv.py 名前,… 回数 種"""
from ks import *
import ks
UP=[40,70,90,110,130]   # 面90: 正面→真上→後ろ
def s_ch(hy=None):
    def f(q):
        s=s_wind(q)+hi(abs(q['el']-0),6,2)+hi(abs(q['az']+95),14,1)
        return s
    return f
W3=dict(
 # A 深くひねって右肩の後ろ  B 反って頭の真後ろの高い所  C 背中を見せて腰の高さ
 vA=(s_ch(),dict(cy=(-138,18),cx=(8,10),cz=(6,8),gx=(.22,.12),gy=(.42,.10),gz=(-.30,.12),LG=(.33,.07),daz=(-98,10),de=(0,5)),
   lambda v:hold2([40,90,130,(180,14),(-130,2),(v['daz'],v['de'])],90,(-78,0,5),(.14,.12),(v['cy'],v['cx'],v['cz']),(v['gx'],v['gy'],v['gz']),v['LG'],FT(-46,-.42,-.52))),
 vB=(s_ch(),dict(cy=(-58,16),cx=(22,8),cz=(0,8),gx=(.10,.16),gy=(.60,.10),gz=(-.02,.16),LG=(.30,.10),daz=(-98,12),de=(2,6)),
   lambda v:hold2([40,90,130,(180,14),(-130,2),(v['daz'],v['de'])],90,(-34,10,2),(.24,.08),(v['cy'],v['cx'],v['cz']),(v['gx'],v['gy'],v['gz']),v['LG'],FOLD)),
 vC=(s_ch(),dict(cy=(-168,12),cx=(-12,12),cz=(4,8),gx=(.16,.12),gy=(.14,.12),gz=(-.40,.08),LG=(.33,.08),daz=(-95,10),de=(0,5)),
   lambda v:hold2([40,90,130,(180,10),(-130,0),(v['daz'],v['de'])],90,(-104,-26,3),(.02,.04),(v['cy'],v['cx'],v['cz']),(v['gx'],v['gy'],v['gz']),v['LG'],LOW)),
 # 振り出し: 剣が真上を越える所
 vo=(s_wind,dict(cy=(-26,16),cx=(10,10),cz=(-4,8),gx=(.20,.14),gy=(.52,.10),gz=(-.24,.12),LG=(.33,.07),ph=(128,8)),
   lambda v:hold2([40,90,v['ph']],90,(-14,-4,0),(.22,.04),(v['cy'],v['cx'],v['cz']),(v['gx'],v['gy'],v['gz']),v['LG'],AIR_R)),
)
for k,x in W3.items(): SPEC[k]=x
def down(ph,W,w,C,g,LG,feet=AIR_R): return hold2([-30,ph] if ph<-30 else [ph],90,W,w,C,g,LG,feet)
SPEC['vd']=(lambda q:s_wind(q)+hi(q['br'],35,.5),dict(cy=(14,24),cx=(-26,12),cz=(0,8),gx=(.20,.30),gy=(-.16,.16),gz=(-.52,.08),LG=(.30,.10),ph=(-30,5),az=(205,25)),
   lambda v:hold2([-15,v['ph']],90,(v['cy']*.4,-30,0),(.36,-.06),(v['cy'],v['cx'],v['cz']),(v['gx'],v['gy'],v['gz']),v['LG'],AIR_R,az=v['az']))
if __name__=='__main__':
    n=int(sys.argv[2]); jobs=[(k,n,s) for k in sys.argv[1].split(',') for s in range(int(sys.argv[3]))]; o={}
    for k,b in pmap(fj,jobs):
        if k not in o or b[0]<o[k][0]: o[k]=b
    cells=[]
    for k,b in o.items(): print(k,'%.0f'%b[0],{x:round(y,2) for x,y in b[1].items()}); info(k,b[3],b[4]); cells+=[view.label(view.draw(b[3],c,330,dist=6.0),k+' '+c) for c in ('game','left','top','front')]
    p='../out/kf/hv.pkl'; d=pk.load(open(p,'rb')) if os.path.exists(p) else {}; d.update(o); pk.dump(d,open(p,'wb')); view.sheet(cells,4,'/root/work/out/hv.png')
