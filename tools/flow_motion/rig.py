import re,base64,gzip,json,numpy as np
from scipy.spatial.transform import Rotation as R
G="../out/poses_before.gd"
J=["Waist","Torso","Chest","Neck","Head","Shoulder_L","UpperArm_L","Forearm_L","Hand_L","Thigh_L","LowerLeg_L","Foot_L","Shoulder_R","UpperArm_R","Forearm_R","Hand_R","Thigh_R","LowerLeg_R","Foot_R"]
POS={"Waist":(0,1.0175,-.049),"Torso":(0,.147207,-.018995),"Chest":(0,.132962,.006332),"Neck":(0,.240597,.031657),"Head":(0,.036406,0),
"Shoulder_L":(-.26434,.150373,.075978),"UpperArm_L":(0,0,0),"Forearm_L":(-.239228,0,-.021641),"Hand_L":(-.269089,0,0),
"Shoulder_R":(.26434,.150373,.075978),"UpperArm_R":(0,0,0),"Forearm_R":(.243165,0,-.010571),"Hand_R":(.269089,0,0),
"Thigh_L":(-.174116,-.004749,0),"LowerLeg_L":(0,-.323316,-.007778),"Foot_L":(0,-.568252,.03324),
"Thigh_R":(.174116,-.004749,0),"LowerLeg_R":(0,-.305878,-.012),"Foot_R":(0,-.568252,.03324)}
PAR={"Torso":"Waist","Chest":"Torso","Neck":"Chest","Head":"Neck"}
for s in "LR": PAR.update({"Shoulder_"+s:"Chest","UpperArm_"+s:"Shoulder_"+s,"Forearm_"+s:"UpperArm_"+s,"Hand_"+s:"Forearm_"+s,"Thigh_"+s:"Waist","LowerLeg_"+s:"Thigh_"+s,"Foot_"+s:"LowerLeg_"+s})
GR=np.array([.168,-.058,0.]); GL=np.array([-.168,-.058,0.])
def load():
    t=open(G).read(); m=re.search(r'const FRAMES = "([^"]+)"',t)[1]
    return t,np.frombuffer(gzip.decompress(base64.b64decode(m)),'<i2').reshape(-1,96)
def fk(rot,w):
    """rot: dict joint->Rotation local, w waist delta"""
    P={};Q={}
    for j in J:
        if j=="Waist": Q[j]=rot[j]; P[j]=np.array(POS[j])+w
        else:
            p=PAR[j]; Q[j]=Q[p]*rot[j]; P[j]=P[p]+Q[p].apply(POS[j])
    return P,Q
def unrow(r):
    rot={j:R.from_quat(r[i*4:i*4+4]/32767.) for i,j in enumerate(J)}
    return rot,r[76:79]/32767.,R.from_quat(r[92:96]/32767.),r[80]*.001,r[81]*.001,r[79]*.001
def sword(rot,w,seat,s0,s1):
    P,Q=fk(rot,w); h=P["Hand_R"]+Q["Hand_R"].apply(GR); B=Q["Hand_R"]*seat
    return P,Q,h,B # B: -Z tip, +X edge
