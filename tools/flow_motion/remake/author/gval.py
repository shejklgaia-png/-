import json,sys; from kf import *
for k in ('wind','out','hit','mid','A'):
    r=np.array(json.load(open(f'../out/kf/{k}.json'))[0]['row'],float); P,Q,B,g=view.world(r); d=-B.as_matrix()[:,2]; e=B.as_matrix()[:,0]
    E=lambda q:np.round(q.as_euler('YXZ',degrees=True),1).tolist(); C=Q['Chest']
    print(k,'腰',E(Q['Waist']),'胸',E(C),'握り',np.round(C.inv().apply(g-P['Chest']),3).tolist(),'剣',round(np.degrees(np.arctan2(d[0],-d[2])),1),round(np.degrees(np.arcsin(d[1])),1),'刃',np.round(e,2).tolist(),'80..87',r[79:88].tolist(),'腰移動',(r[76:79]/32767).round(3).tolist())
