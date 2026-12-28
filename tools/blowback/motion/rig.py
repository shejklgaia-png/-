"""標準機の関節の位置と、角度から位置を出す計算"""
import numpy as np
from scipy.spatial.transform import Rotation as R
J=["Waist","Torso","Chest","Neck","Head","Shoulder_L","UpperArm_L","Forearm_L","Hand_L","Thigh_L","LowerLeg_L","Foot_L","Shoulder_R","UpperArm_R","Forearm_R","Hand_R","Thigh_R","LowerLeg_R","Foot_R"]
POS={"Waist":(0,1.0175,-.049),"Torso":(0,.147207,-.018995),"Chest":(0,.132962,.006332),"Neck":(0,.240597,.031657),"Head":(0,.036406,0),
"Shoulder_L":(-.26434,.150373,.075978),"UpperArm_L":(0,0,0),"Forearm_L":(-.239228,0,-.021641),"Hand_L":(-.269089,0,0),
"Shoulder_R":(.26434,.150373,.075978),"UpperArm_R":(0,0,0),"Forearm_R":(.243165,0,-.010571),"Hand_R":(.269089,0,0),
"Thigh_L":(-.174116,-.004749,0),"LowerLeg_L":(0,-.323316,-.007778),"Foot_L":(0,-.568252,.03324),
"Thigh_R":(.174116,-.004749,0),"LowerLeg_R":(0,-.305878,-.012),"Foot_R":(0,-.568252,.03324)}
PAR={"Torso":"Waist","Chest":"Torso","Neck":"Chest","Head":"Neck"}
for s in "LR": PAR.update({"Shoulder_"+s:"Chest","UpperArm_"+s:"Shoulder_"+s,"Forearm_"+s:"UpperArm_"+s,"Hand_"+s:"Forearm_"+s,"Thigh_"+s:"Waist","LowerLeg_"+s:"Thigh_"+s,"Foot_"+s:"LowerLeg_"+s})
def fk(rot,w):
    """rot: dict joint->Rotation local, w waist delta"""
    P={};Q={}
    for j in J:
        if j=="Waist": Q[j]=rot[j]; P[j]=np.array(POS[j])+w
        else:
            p=PAR[j]; Q[j]=Q[p]*rot[j]; P[j]=P[p]+Q[p].apply(POS[j])
    return P,Q
