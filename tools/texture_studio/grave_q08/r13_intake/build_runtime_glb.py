"""Package verified GRAVE R13 production data; no new mesh authoring."""
import argparse, hashlib, json, struct, io
from pathlib import Path
import numpy as np
from PIL import Image

def main():
 ap=argparse.ArgumentParser();ap.add_argument('transfer',type=Path);ap.add_argument('output',type=Path);ap.add_argument('--resolution',type=int,default=2048,choices=[512,1024,2048]);a=ap.parse_args();root=a.transfer;src=root/'runtime_geometry.json';g=json.loads(src.read_text());r=json.loads((root/'transfer_report.json').read_text());H=a.resolution;record=next(x for x in r['resolutions'] if x['resolution']==H);check=lambda b,h:hashlib.sha256(b).hexdigest()==h
 if not check(src.read_bytes(),r['runtime_geometry_sha256']):raise ValueError('geometry digest mismatch')
 for n,h in record['hashes'].items():
  if not check((root/str(H)/(n+'.png')).read_bytes(),h):raise ValueError('map digest mismatch '+n)
 if sum(len(p['pos'])//9 for p in g['parts'])!=2990 or len(g['parts'])!=59:raise ValueError('wrong source geometry')
 def img(n):return np.asarray(Image.open(root/str(H)/(n+'.png')).convert('RGBA'),dtype=np.float32)/255
 base=img('base_color_linear');wear=img('wear_0');detail=img('detail');rgb=base[:,:,:3]*(1-wear[:,:,3:4])+wear[:,:,:3]*wear[:,:,3:4];rgb=np.clip(rgb,0,1);srgb=np.where(rgb<=.0031308,12.92*rgb,1.055*np.power(rgb,1/2.4)-.055)
 def png(x):
  b=io.BytesIO();Image.fromarray(np.round(np.clip(x,0,1)*255).astype('uint8')).save(b,format='PNG',optimize=True);return b.getvalue()
 orm=np.stack([np.ones_like(detail[:,:,0]),detail[:,:,1],detail[:,:,2]],axis=-1)
 payload=bytearray();views=[];access=[]
 def view(data,target=None):
  payload.extend(b'\0'*((-len(payload))%4));i=len(views);v={'buffer':0,'byteOffset':len(payload),'byteLength':len(data)};payload.extend(data)
  if target:v['target']=target
  views.append(v);return i
 def accessor(data,kind,ctype,target,limits=False):
  i=len(access);v={'bufferView':view(data.tobytes(),target),'componentType':ctype,'count':len(data),'type':kind}
  if limits:v.update(min=data.min(0).tolist(),max=data.max(0).tolist())
  access.append(v);return i
 images=[{'bufferView':view(png(srgb)),'mimeType':'image/png','name':'R13 maintained base color (sRGB)'},{'bufferView':view(png(orm)),'mimeType':'image/png','name':'R13 roughness and metallic (linear)'}]
 materials=[];meshes=[];nodes=[{'name':'GRAVE_H05_HEAD_E','children':list(range(1,len(g['parts'])+1))}];flips=0
 # Rotate Blender Z-up to Godot Y-up with front -Z; determinant +1.
 T=np.array([[-1,0,0],[0,0,1],[0,1,0]],dtype=np.float64)
 for part in g['parts']:
  pos=np.asarray(part['pos'],dtype=np.float64).reshape(-1,3)@T.T;norm=np.asarray(part['norm'],dtype=np.float64).reshape(-1,3)@T.T;uv=np.asarray(part['uv'],dtype=np.float64).reshape(-1,2);length=np.linalg.norm(norm,axis=1)
  if not np.isfinite(pos).all() or not np.isfinite(uv).all() or np.any(length<1e-10):raise ValueError('bad vertex data '+part['name'])
  norm/=length[:,None];tri=pos.reshape(-1,3,3);face=np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0]);dots=np.einsum('ij,ij->i',face,norm.reshape(-1,3,3).mean(1));idx=np.arange(len(pos),dtype='<u2').reshape(-1,3);bad=dots<0;idx[bad]=idx[bad][:,[0,2,1]];flips+=int(bad.sum());idx=idx.reshape(-1)
  m=g['materials'][part['material']];mid=len(materials);pbr={'baseColorTexture':{'index':0},'metallicRoughnessTexture':{'index':1},'baseColorFactor':[1,1,1,1],'metallicFactor':1,'roughnessFactor':1};mat={'name':part['material']+'__'+part['name'],'pbrMetallicRoughness':pbr,'extras':{'sera_paint_region_id':part['name'],'sera_paint_material_id':part['material'],'sera_preview_base_is_baked_color':True}}
  if m.get('emission',0)>0:mat['emissiveTexture']={'index':0};mat['emissiveFactor']=[min(1,m['emission'])]*3
  materials.append(mat);attrs={'POSITION':accessor(pos.astype('<f4'),'VEC3',5126,34962,True),'NORMAL':accessor(norm.astype('<f4'),'VEC3',5126,34962),'TEXCOORD_0':accessor(uv.astype('<f4'),'VEC2',5126,34962)};meshes.append({'name':part['name'],'primitives':[{'attributes':attrs,'indices':accessor(idx,'SCALAR',5123,34963),'material':mid,'mode':4}]});nodes.append({'name':part['name'],'mesh':mid,'extras':{'sera_paint_region_id':part['name'],'sera_paint_material_id':part['material']}})
 doc={'asset':{'version':'2.0','generator':'SERA GRAVE R13 verified-transfer packaging','extras':{'source_geometry_sha256':r['runtime_geometry_sha256'],'source_uv_sha256':r['runtime_uv_sha256'],'stage':0,'texture_resolution':H,'note':'Review GLB uses baked default color. Runtime recoloring requires separate neutral detail/fastener/region/wear maps.'}},'scene':0,'scenes':[{'nodes':[0]}],'nodes':nodes,'meshes':meshes,'materials':materials,'images':images,'textures':[{'source':0,'sampler':0},{'source':1,'sampler':0}],'samplers':[{'magFilter':9729,'minFilter':9729,'wrapS':33071,'wrapT':33071}],'bufferViews':views,'accessors':access,'buffers':[{'byteLength':len(payload)}]};j=json.dumps(doc,separators=(',',':')).encode();j+=b' '*((-len(j))%4);payload.extend(b'\0'*((-len(payload))%4));glb=struct.pack('<4sII',b'glTF',2,12+8+len(j)+8+len(payload))+struct.pack('<I4s',len(j),b'JSON')+j+struct.pack('<I4s',len(payload),b'BIN\0')+payload;a.output.parent.mkdir(parents=True,exist_ok=True);a.output.write_bytes(glb);print(json.dumps({'file':str(a.output),'bytes':len(glb),'sha256':hashlib.sha256(glb).hexdigest(),'meshes':len(meshes),'triangles':2990,'winding_adjustments':flips,'resolution':H}))
if __name__=='__main__':main()
