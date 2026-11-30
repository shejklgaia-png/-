/* Texsta R13 approved preview UV transfer. Exact pinned surface functions, no generated imagery.
 * This does not recover original unquantized R2 or authorize runtime adoption. */
'use strict';
const fs=require('node:fs'),path=require('node:path'),zlib=require('node:zlib'),crypto=require('node:crypto');
/* GRAVE R8: deterministic, model-anchored pixel wear. No AI images. */
const GraveWear=(()=>{
const step=.0022, clamp=(v,a,b)=>Math.max(a,Math.min(b,v));
const rgb=[[0,0,0,0],[.34,.37,.40,.42],[.18,.21,.23,.90],[.065,.077,.09,.88],[.115,.046,.021,.91],[.34,.126,.045,.83],[.22,.097,.037,.39],[.035,.04,.045,.96],[.008,.010,.013,1],[.56,.59,.60,.76],[.14,.125,.105,.29],[.55,.53,.47,.68]];
function random(seed){return ()=>{seed=(Math.imul(seed,1664525)+1013904223)>>>0;return seed/4294967296;};}
function hash(x,y,s){let n=Math.imul(x,374761393)^Math.imul(y,668265263)^Math.imul(s,1274126177);n=Math.imul(n^(n>>>13),1274126177);return ((n^(n>>>16))>>>0)/4294967296;}
function projection(p,axis,stage,pid){
 const ax=axis===0?1:0, ay=axis===2?1:2, pts=p.pos;let lo=[Infinity,Infinity],hi=[-Infinity,-Infinity];
 for(let i=0;i<pts.length;i+=3){lo[0]=Math.min(lo[0],pts[i+ax]);hi[0]=Math.max(hi[0],pts[i+ax]);lo[1]=Math.min(lo[1],pts[i+ay]);hi[1]=Math.max(hi[1],pts[i+ay]);}
 const ox=Math.floor(lo[0]/step)-2,oy=Math.floor(lo[1]/step)-2,w=Math.ceil(hi[0]/step)-ox+3,h=Math.ceil(hi[1]/step)-oy+3,mask=new Uint8Array(w*h),out=new Uint8Array(w*h),dist=new Uint16Array(w*h);
 const coord=(i,k)=>[pts[i+k*3+ax]/step-ox,pts[i+k*3+ay]/step-oy];
 for(let i=0;i<pts.length;i+=9){const a=coord(i,0),b=coord(i,1),c=coord(i,2),den=(b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0]);if(Math.abs(den)<1e-8)continue;
 for(let y=Math.max(0,Math.floor(Math.min(a[1],b[1],c[1])));y<=Math.min(h-1,Math.ceil(Math.max(a[1],b[1],c[1])));y++)for(let x=Math.max(0,Math.floor(Math.min(a[0],b[0],c[0])));x<=Math.min(w-1,Math.ceil(Math.max(a[0],b[0],c[0])));x++){const dx=x+.5-a[0],dy=y+.5-a[1],u=(dx*(c[1]-a[1])-dy*(c[0]-a[0]))/den,v=((b[0]-a[0])*dy-(b[1]-a[1])*dx)/den;if(u>=-.0001&&v>=-.0001&&u+v<=1.0001)mask[y*w+x]=1;}}
 for(let i=0;i<dist.length;i++)dist[i]=mask[i]?65535:0;
 for(let y=1;y<h-1;y++)for(let x=1;x<w-1;x++){let i=y*w+x;if(mask[i])dist[i]=Math.min(dist[i],dist[i-1]+1,dist[i-w]+1,dist[i-w-1]+1,dist[i-w+1]+1);}
 for(let y=h-2;y>0;y--)for(let x=w-2;x>0;x--){let i=y*w+x;if(mask[i])dist[i]=Math.min(dist[i],dist[i+1]+1,dist[i+w]+1,dist[i+w-1]+1,dist[i+w+1]+1);}
 const edge=[],inner=[],lower=[],all=[];for(let i=0;i<mask.length;i++)if(mask[i]){all.push(i);if(dist[i]<=3)edge.push(i);if(dist[i]>=4)inner.push(i);if(dist[i]<=5&&(axis===2||Math.floor(i/w)<h*.45))lower.push(i);}
 const major=/^Armor(CrownUnified|Cheek_|RearFlank_|RearUpper|RearShoulder_|ChinGuard|TempleInfill_|CrownSpine)/.test(p.name), painted=p.material==='ivory'||p.material==='chin_alloy'||p.material==='temple_alloy'||p.material==='bridge_alloy', rustable=painted||/^(metal|bearing|frame|heatsink|dark|core)$/.test(p.material), active=major?1: .58;
 const seed=(pid+1)*9109+axis*173, r=random(seed), set=(x,y,k)=>{x|=0;y|=0;if(x>=0&&x<w&&y>=0&&y<h&&mask[y*w+x])out[y*w+x]=k;};
 function center(pool){if(!pool.length)pool=all;const i=pool[Math.floor(r()*pool.length)]||0;return [i%w,Math.floor(i/w)];}
 function patch(cx,cy,rx,ry,k,salt){for(let y=Math.floor(cy-ry*1.3);y<=cy+ry*1.3;y++)for(let x=Math.floor(cx-rx*1.3);x<=cx+rx*1.3;x++){const d=((x-cx)/rx)**2+((y-cy)/ry)**2;if(d<.78+.54*hash(x,y,salt))set(x,y,k);}}
 if(!all.length)return {axis,ax,ay,ox,oy,w,h,out};
 const area=all.length, edgeN=Math.max(2,Math.round(edge.length*.095*active)), spotN=Math.max(1,Math.round(area/530*active)), scratchN=Math.max(1,Math.round(area/730*active));
 // All locations are seeded independently; previous damage remains and enlarges.
 for(let i=0;i<spotN*4;i++){const [x,y]=center(lower.length&&r()<.74?lower:inner),start=2+Math.floor(r()*4),size=1.5+r()*3.2,shape=.55+r()*.8,streak=r(),salt=seed+i*31; if(stage<start||!rustable)continue;const g=stage-start,rad=size*(.7+g*.45);patch(x,y,rad*1.8,rad*shape*1.45,10,salt);if(stage>=3||(stage===2&&i%4===0)){patch(x,y,rad,rad*shape,4,salt+1);patch(x+.4,y+.3,Math.max(.8,rad*.52),Math.max(.7,rad*shape*.5),5,salt+2);if(axis!==2&&streak<.73){let len=Math.round((g+1)*(5+size*2.3));for(let j=0;j<len;j++){const xx=x+Math.round(Math.sin(j*.41+salt)*.8);if(hash(xx,y-j,salt)>.16+j/(len*2))set(xx,y-j,6);if(stage>=5&&j<len*.6&&hash(xx+1,y-j,salt)>.48)set(xx+1,y-j,6);}}}}
 for(let i=0;i<edgeN*3;i++){const [x,y]=center(edge),start=1+Math.floor(r()*5),size=.8+r()*2.3,shape=.45+r()*.9,salt=seed+i*41+9,kind=r();if(stage<start||(stage===1&&i%3!==0))continue;const g=stage-start,rad=size*(.65+.31*g);if(stage>=3&&rustable&&kind<.58)patch(x,y,rad*1.7,rad*shape*1.7,4,salt);patch(x,y,rad,rad*shape,painted?3:2,salt+1);patch(x-.35,y+.35,Math.max(.65,rad*.52),Math.max(.6,rad*shape*.5),kind<.45?9:2,salt+2);}
 for(let i=0;i<scratchN*5;i++){const [x,y]=center(i%3===0?edge:inner),start=1+Math.floor(r()*5),ang=(r()-.5)*2.3,len0=2+r()*8,salt=seed+i*19+37; if(stage<start||(stage===1&&i%2!==0))continue;const len=Math.round(len0*(.65+.34*(stage-start))),dx=Math.cos(ang),dy=Math.sin(ang);for(let j=0;j<len;j++){const xx=Math.round(x+j*dx),yy=Math.round(y+j*dy);if(hash(xx,yy,salt)>.13)set(xx,yy,stage<=2?1:3);if(stage>=3&&j%3!==0)set(xx,yy+1,9);}}
 if(major&&painted){const num=Math.max(1,Math.round(area/950));for(let i=0;i<num*2;i++){const [x,y]=center(inner),start=3+Math.floor(r()*3),base=.9+r()*2.4,salt=seed+91+i*53; if(stage<start)continue;const rad=base*(.7+.55*(stage-start));patch(x,y,rad*1.5,rad*1.35,4,salt);patch(x,y,rad,rad*.86,7,salt+1);if(stage>=4&&i%4===0){const rr=rad*(stage===5?1.65:.85);patch(x,y,rr*1.4,rr*1.4,5,salt+5);patch(x,y,rr,rr*.8,8,salt+6);patch(x,y+rr*.87,rr*.65,.55,9,salt+7);}}}
 if(stage>=4)for(const i of all)if(out[i]===0){const x=i%w,y=Math.floor(i/w),noise=hash(Math.floor(x/5),Math.floor(y/5),seed);if(noise>(stage===5?.77:.93)&&hash(x,y,seed)>.36)out[i]=10;}
 return {axis,ax,ay,ox,oy,w,h,out};
}
function build(parts,stage){return parts.map((p,pid)=>{if(/^(cyan|cyan_core)$/.test(p.material)||/Lens/.test(p.name))return null;return [0,1,2].map(axis=>projection(p,axis,stage,pid));});}
function mapFor(maps,pid,n){const m=maps&&maps[pid];if(!m)return null;const a=Math.abs(n[0]),b=Math.abs(n[1]),c=Math.abs(n[2]);return m[a>=b&&a>=c?0:b>=c?1:2];}
function sample(m,x,y,z){if(!m)return 0;const pos=[x,y,z],xx=Math.floor(pos[m.ax]/step)-m.ox,yy=Math.floor(pos[m.ay]/step)-m.oy;if(xx<0||yy<0||xx>=m.w||yy>=m.h)return 0;return m.out[yy*m.w+xx];}
return {build,mapFor,sample,rgb,step};})();
if(typeof module!=='undefined')module.exports=GraveWear;

/* GRAVE R10, actual Q08 surface anchors, not added geometry.
 * 32 near-flush hex socket fasteners; local position/normal/radius in metres.
 * Independent metallic fastener finish, with limited wear. All locations derived from the corresponding mesh. */
const GraveFasteners=(()=>{
const raw={"ArmorCheek_R":[[0.168523,-0.158,0.349,0.98143,-0.13878,-0.13245,0.00702],[0.192169,0.014,0.344,0.98143,-0.13878,-0.13245,0.00702],[0.152379,-0.15,0.221,0.98143,-0.13878,-0.13245,0.00702],[0.169097,-0.027,0.216,0.98143,-0.13878,-0.13245,0.00702]],"ArmorRearFlank_R":[[0.1589,0.076,0.229,0.9959,0.01393,-0.08936,0.006075],[0.159283,0.209,0.254,0.9959,0.01393,-0.08936,0.006075]],"ArmorRearShoulder_R":[[0.159911,0.105,0.433,0.99614,0.02784,-0.08328,0.006075],[0.155975,0.195,0.416,0.99614,0.02784,-0.08328,0.006075]],"ArmorCheek_L":[[-0.168523,-0.158,0.349,-0.98143,-0.13878,-0.13245,0.00702],[-0.192169,0.014,0.344,-0.98143,-0.13878,-0.13245,0.00702],[-0.152379,-0.15,0.221,-0.98143,-0.13878,-0.13245,0.00702],[-0.169097,-0.027,0.216,-0.98143,-0.13878,-0.13245,0.00702]],"ArmorRearFlank_L":[[-0.1589,0.076,0.229,-0.9959,0.01393,-0.08936,0.006075],[-0.159283,0.209,0.254,-0.9959,0.01393,-0.08936,0.006075]],"ArmorRearShoulder_L":[[-0.159911,0.105,0.433,-0.99614,0.02784,-0.08328,0.006075],[-0.155975,0.195,0.416,-0.99614,0.02784,-0.08328,0.006075]],"ArmorCrownUnified":[[-0.118,-0.103,0.497876,-0.32044,-0.43155,0.84326,0.00675],[-0.11,0.075,0.529872,-0.33563,0.3275,0.88323,0.00675],[-0.061,-0.245,0.431146,-0.27242,-0.64175,0.7169,0.00675],[0.118,-0.103,0.497876,0.32044,-0.43155,0.84326,0.00675],[0.11,0.075,0.529872,0.33563,0.3275,0.88323,0.00675],[0.061,-0.245,0.431146,0.27242,-0.64175,0.7169,0.00675]],"ArmorChinGuard":[[-0.072,-0.222403,0.244,-0.803,-0.46944,-0.36717,0.00567],[-0.041,-0.216378,0.171,-0.78826,-0.5439,-0.28779,0.00567],[0.072,-0.222116,0.244,0.82123,-0.44201,-0.36084,0.00567],[0.041,-0.20926,0.171,0.67015,-0.42602,-0.60779,0.00567]],"ArmorRearUpper":[[-0.093,0.22,0.48315,0,0.63638,0.77137,0.006075],[0.093,0.22,0.48315,0,0.63638,0.77137,0.006075]],"RearServiceHatch":[[-0.045,0.252222,0.28,-0.04924,0.99876,-0.00754,0.006075],[-0.045,0.252924,0.373,-0.04924,0.99876,-0.00754,0.005625],[0.045,0.251971,0.28,0.01257,0.99847,-0.05388,0.006075],[0.045,0.25699,0.373,0.01257,0.99847,-0.05388,0.006075]]};
const dot=(a,b)=>a[0]*b[0]+a[1]*b[1]+a[2]*b[2],unit=a=>{const l=Math.hypot(...a)||1;return a.map(x=>x/l);};
const cross=(a,b)=>[a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]];
const data=Object.fromEntries(Object.entries(raw).map(([name,rows])=>[name,rows.map(a=>{
 const p=a.slice(0,3),n=unit(a.slice(3,6)),ref=Math.abs(n[2])<.8?[0,0,1]:[1,0,0],u=unit(ref.map((x,i)=>x-n[i]*dot(ref,n))),v=cross(n,u);return {p,n,u,v,r:a[6]};
})]));
const dark=[.034,.043,.052],bevelHi=[.86,.90,.94],bevelLo=[.33,.39,.45],head=[.55,.63,.70],socket=[.025,.032,.040],lip=[.73,.79,.83];
function triangle(part,i){
 const list=data[part.name];if(!list)return null;
 const a=part.pos,j=i*9;
 const selected=list.filter(f=>{for(let k=0;k<3;k++){const min=Math.min(a[j+k],a[j+k+3],a[j+k+6]),max=Math.max(a[j+k],a[j+k+3],a[j+k+6]);if(f.p[k]<min-f.r-.0018||f.p[k]>max+f.r+.0018)return false;}return true;});
 return selected.length?selected:null;
}
function sample(list,x,y,z){
 for(const f of list){
 const dx=x-f.p[0],dy=y-f.p[1],dz=z-f.p[2],plane=dx*f.n[0]+dy*f.n[1]+dz*f.n[2];
 if(Math.abs(plane)>=.0018)continue;
 const X=(dx*f.u[0]+dy*f.u[1]+dz*f.u[2])/f.r,Y=(dx*f.v[0]+dy*f.v[1]+dz*f.v[2])/f.r,rho=Math.hypot(X,Y);
 if(rho>1)continue;
 const pi=Math.PI,ang=Math.atan2(Y,X),period=pi/3,hex=rho*Math.cos((((ang+pi/6)%period)+period)%period-pi/6),hi=Y+X*.25>0;
 if(hex<.39)return {rgb:socket,wear:0,rough:.65,metal:.25};
 if(hex<.49&&hi)return {rgb:lip,wear:.08,rough:.27,metal:.88};
 if(rho>.86)return {rgb:dark,wear:.08,rough:.54,metal:.45};
 if(rho>.65)return {rgb:hi?bevelHi:bevelLo,wear:.10,rough:.24,metal:.92};
 return {rgb:head,wear:.20,rough:.32,metal:.88};
 }
 return null;
}
return {triangle,sample,count:Object.values(raw).reduce((s,a)=>s+a.length,0)};})();

/* R11 deterministic surface relief and maintained-state wear. No geometry change, no AI images.
 * The surface factor is evaluated in mesh coordinates, before illumination, not a screen-space shadow.
 */
const GraveRelief=(()=>{
const clamp=(x,a=0,b=1)=>Math.min(b,Math.max(a,x)),sub=(a,b)=>a.map((v,i)=>v-b[i]),dot=(a,b)=>a.reduce((s,v,i)=>s+v*b[i],0),cross=(a,b)=>[a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]],len=a=>Math.hypot(...a);
const key=v=>v.map(x=>Math.round(x*1e6)).join(',');
function edges(name,pos,norm){
 const count=pos.length/9,out=Array.from({length:count},()=>[]);if(!/^Armor|^RearServiceHatch|^CheekCarrier/.test(name))return out;
 const adj=new Map();
 for(let t=0;t<count;t++){
  const a=[0,1,2].map(k=>pos.slice(t*9+k*3,t*9+k*3+3)),cr=cross(sub(a[1],a[0]),sub(a[2],a[0])),l=len(cr);if(l<1e-10)continue;
  let n=cr.map(v=>v/l);if(dot(n,norm.slice(t*9,t*9+3))<0)n=n.map(v=>-v);
  for(let k=0;k<3;k++){const u=a[(k+1)%3],v=a[(k+2)%3],h=l/Math.max(1e-9,len(sub(v,u))),id=[key(u),key(v)].sort().join('|'),row={t,k,h,n,u,opp:a[k]};if(!adj.has(id))adj.set(id,[]);adj.get(id).push(row);}
 }
 for(const rows of adj.values()){
  if(rows.length!==2)continue;const [a,b]=rows,cos=clamp(dot(a.n,b.n),-1,1),angle=Math.acos(cos);if(angle<Math.PI/6)continue;
  const sa=dot(a.n,sub(b.opp,a.u)),sb=dot(b.n,sub(a.opp,b.u));if(Math.abs(sa)<.00012||Math.abs(sb)<.00012||sa*sb<=0)continue;
  const convex=sa<0,strength=clamp((angle-Math.PI/6)/(Math.PI/2),.22,1),width=convex?.0032:.0065;
  for(const q of rows)out[q.t].push({k:q.k,h:q.h,width:Math.min(width,q.h*.35),gain:(convex?.17:-.31)*strength});
 }
 return out;
}
function factor(es,a,b,c){let hi=0,lo=0;const w=[a,b,c];for(const e of es){const q=clamp(1-Math.max(0,w[e.k])*e.h/e.width),v=e.gain*q*q;if(v>0)hi=Math.max(hi,v);else lo=Math.min(lo,v);}return clamp(1+hi+lo,.65,1.18);}
function lip(d){const s=Math.abs(d);if(s<.0012||s>.008)return 1;const f=clamp(1-Math.abs(s-.0034)/.0046);return 1+(d>0?.14:-.23)*f;}
function maintained(parts){
 const target={ArmorCrownUnified:2,ArmorCheek_R:0,ArmorCheek_L:0,ArmorRearUpper:1};
 const full=GraveWear.build(parts,1);return full.map((maps,pid)=>{
  if(!maps||!Object.prototype.hasOwnProperty.call(target,parts[pid].name))return null;
  return maps.map((m,axis)=>{const out=new Uint8Array(m.out.length);if(axis!==target[parts[pid].name])return {...m,out};
   const candidates=[];for(let i=0;i<m.out.length;i++)if(m.out[i]===1)candidates.push(i);
   if(candidates.length){const i=candidates[Math.floor(candidates.length*.57)],x=i%m.w,y=Math.floor(i/m.w);for(let dy=-1;dy<=1;dy++)for(let dx=-1;dx<=1;dx++){const xx=x+dx,yy=y+dy;if(xx>=0&&xx<m.w&&yy>=0&&yy<m.h&&m.out[yy*m.w+xx]===1)out[yy*m.w+xx]=1;}}
   return {...m,out};
  });
 });
}
return {edges,factor,lip,maintained};})();

function prepare(data,normalData,uv,manifest){
 const transform=(v,p,translate)=>{let [x,y,z]=v;const [a,b,k]=p.rot.map(x=>x*Math.PI/180);[y,z]=[y*Math.cos(a)-z*Math.sin(a),y*Math.sin(a)+z*Math.cos(a)];[x,z]=[x*Math.cos(b)+z*Math.sin(b),-x*Math.sin(b)+z*Math.cos(b)];[x,y]=[x*Math.cos(k)-y*Math.sin(k),x*Math.sin(k)+y*Math.cos(k)];return translate?[x+p.loc[0],y+p.loc[1],z+p.loc[2]]:[x,y,z];};
 let at=0;return data.parts.map(p=>{const pos=[],norm=[];let n=0;for(const f of p.f)for(const id of f){pos.push(...transform(p.v[id],p,true));norm.push(...transform(normalData.parts[p.name].corner_normals[n++],p,false));}const count=p.f.length*6,coords=uv.subarray(at,at+count);at+=count;return {name:p.name,group:p.group,loc:p.loc,pos,norm,uv:coords,color:p.rgb,material:manifest.part_materials[p.name],emission:0,relief:GraveRelief.edges(p.name,pos,norm)};});
}


const archive=JSON.parse(fs.readFileSync(process.argv[2],'utf8')),out=process.argv[3],sha=b=>crypto.createHash('sha256').update(b).digest('hex'),cl=(x,l,h)=>Math.max(l,Math.min(h,x));
if(archive.approved_version!=='Q08-T5-R13'||archive.source_commit!=='d5a1251f242fdac494e952a33c00619001b4d9cf')throw Error('wrong archive');
const files=new Map(archive.files.map(e=>{const b=Buffer.from(e.content_base64,'base64');if(crypto.createHash('sha1').update('blob '+b.length+'\0').update(b).digest('hex')!==e.git_blob_sha)throw Error('blob mismatch '+e.path);return [e.path,b]}));
const get=n=>{if(!files.has(n))throw Error('missing '+n);return files.get(n)},check=(b,h,n)=>{if(sha(b)!==h)throw Error(n+' hash mismatch');return b},html=get('v64a-l3-q08-t5-r13.html').toString(),start=html.indexOf('manifest={'),manifest=JSON.parse(html.slice(start+9,html.indexOf(';const sha=',start))),v=manifest.variants[0],N=1024*1024;
const packed=Buffer.from(check(zlib.inflateSync(check(get('texsta-r2-preview.zlib'),v.map_sha256,'compressed')),v.raw_sha256,'raw')),p3=check(zlib.inflateSync(Buffer.from(get('texsta-r3-patch.b64').toString().trim(),'base64')),'8c744df972d5b1f9575eb4a95255ce04ffcb0faa6e311d8b1ce05418664c617c','R3'),p4=check(zlib.inflateSync(Buffer.from(get('texsta-r4-patch.b64').toString().trim(),'base64')),'b3c156f82728441b65374aa9d42061f5c62412bc20e647af321d1e7e2fa3ff90','R4');
if(packed.length!==N||p3.length!==2*N||p4.length!==2*N)throw Error('invalid map size');const oldWear=Buffer.from(p3.subarray(N));for(let i=0;i<N;i++){packed[i]^=p3[i]^p4[i];oldWear[i]^=p4[N+i]}check(packed,'f91aa71aa9fd5a11b086c0c894c114c55adc1e915505f917a6e7e7c6777f4365','R4 packed');check(oldWear,'d38c3d7e1a59a509c2802b9eea2a396048fee127115db95ba731377a968b3761','R4 mask');
const tex=new Uint8Array(N*4);for(let i=0;i<N;i++){const q=packed[i];tex[i*4]=255-32*(q&7);tex[i*4+1]=Math.min(255,32*((q>>3)&7));tex[i*4+2]=64*(q>>6);tex[i*4+3]=oldWear[i]}
const ub=check(get('texsta-r1-assets/viewer/uv.f32'),manifest.uv_sha256,'UV'),uv=new Float32Array(ub.length/4);for(let i=0;i<uv.length;i++)uv[i]=ub.readFloatLE(4*i);
const parts=prepare(JSON.parse(get('v64a-l3-q08.json')),JSON.parse(get('v64a-l3-q08-normals.json')),uv,manifest);let total=0;
for(const p of parts){const m=v.materials[p.material];p.roughness=m.roughness;p.metallic=m.metallic;p.emission=m.emission||0;p.color=m.rgb;total+=p.pos.length/9;}if(total!==2990||parts.length!==59||uv.length!==total*6)throw Error('geometry mismatch');
const runtimeUV=new Float32Array(uv);
// Only the collinear internal cheek triangle gets a new atlas island. Preserve original UVs for sampling the approved appearance.
const repairedTriangle=253,cx=12.5/43,cy=3.5/43,half=.0095;
for(let t=0;t<total;t++){if(t===repairedTriangle)continue;const j=t*6,x=[uv[j],uv[j+2],uv[j+4]],y=[uv[j+1],uv[j+3],uv[j+5]];if(Math.min(...x)<=cx+half&&Math.max(...x)>=cx-half&&Math.min(...y)<=cy+half&&Math.max(...y)>=cy-half)throw Error('repair island occupied '+t);}
runtimeUV.set([cx-.003,cy-.003,cx+.003,cy-.003,cx,cy+.003],repairedTriangle*6);
const damageMaps=[GraveRelief.maintained(parts),...Array.from({length:5},(_,i)=>GraveWear.build(parts,i+1))],res=1024,o={textured:true,relief:true};
function surf(p,i,a0,b,c,fasteners,reliefEdges){const ui=i*6;let al=1,rough=p.roughness,metal=p.metallic,wear=0,trim=0;if(tex&&o.textured){const U=p.uv[ui]*a0+p.uv[ui+2]*b+p.uv[ui+4]*c,V=p.uv[ui+1]*a0+p.uv[ui+3]*b+p.uv[ui+5]*c,tx=cl(U*res-.5,0,res-1),ty=cl(V*res-.5,0,res-1),ix=Math.floor(tx),iy=Math.floor(ty),jx=Math.min(ix+1,res-1),jy=Math.min(iy+1,res-1),fx=tx-ix,fy=ty-iy;const sample=k=>((tex[(iy*res+ix)*4+k]*(1-fx)+tex[(iy*res+jx)*4+k]*fx)*(1-fy)+(tex[(jy*res+ix)*4+k]*(1-fx)+tex[(jy*res+jx)*4+k]*fx)*fy)/255;al=sample(0);if(/^(ArmorCheek_[RL]|ArmorRearFlank_[RL]|ArmorCrownUnified|ArmorChinGuard)$/.test(p.name)){const X=p.pos[i*9]*a0+p.pos[i*9+3]*b+p.pos[i*9+6]*c,Z=-(p.pos[i*9+1]*a0+p.pos[i*9+4]*b+p.pos[i*9+7]*c),Y=p.pos[i*9+2]*a0+p.pos[i*9+5]*b+p.pos[i*9+8]*c;const inside=(l,b,r,t)=>Z>=l&&Z<=r&&Y>=b&&Y<=t;const cover=d=>cl((.00165-Math.abs(d))/.0008,0,1);let ink=0,stepDistance=0;if(/^ArmorCheek_/.test(p.name)){const protect=inside(-.010,.284,.078,.345)||inside(.106,.289,.159,.325)||inside(.018,.265,.060,.283);if(!protect)al=1;const target=.243+.017*Math.min(cl((Z-.016)/.029,0,1),cl((.144-Z)/.029,0,1));stepDistance=Y-target;ink=cover(stepDistance);}else if(/^ArmorRearFlank_/.test(p.name)){al=1;stepDistance=Y-.237;ink=cover(stepDistance);}else if(p.name==='ArmorCrownUnified'){al=1;stepDistance=.160-Z;ink=cover(stepDistance);}else{al=1;const threshold=.176+Math.min(.034,Math.max(0,Math.abs(X)-.039)*(.016/.019))+cl((.20-Z)/.10,0,1)*.014;stepDistance=Y-threshold;ink=cover(stepDistance);trim=cl((threshold-Y+.0004)/.0008,0,1);}al*=1-.86*ink;al*=1-.43*trim;if(o.relief){const invertLip=/^Armor(Cheek|RearFlank)_[RL]$/.test(p.name)||p.name==="ArmorChinGuard";al*=GraveRelief.lip(invertLip?-stepDistance:stepDistance);}}rough=cl(p.roughness+sample(1),.12,.95);metal=cl(p.metallic+sample(2),0,1);wear=0;}
   if(reliefEdges&&tex){const f=GraveRelief.factor(reliefEdges,a0,b,c);const rearGray=/^ArmorRear(Upper|Shoulder_[RL])$/.test(p.name);al*=rearGray?cl(2-f,.65,1.31):f;}
   let bolt=null;if(fasteners){const px=p.pos[i*9]*a0+p.pos[i*9+3]*b+p.pos[i*9+6]*c,py=p.pos[i*9+1]*a0+p.pos[i*9+4]*b+p.pos[i*9+7]*c,pz=p.pos[i*9+2]*a0+p.pos[i*9+5]*b+p.pos[i*9+8]*c;bolt=GraveFasteners.sample(fasteners,px,py,pz);if(bolt){rough=bolt.rough;metal=bolt.metal;}}
return {al,rough,metal,bolt};}
const crcTable=Array.from({length:256},(_,n)=>{for(let j=0;j<8;j++)n=n&1?0xedb88320^(n>>>1):n>>>1;return n>>>0});
function chunk(name,data){const k=Buffer.from(name),len=Buffer.alloc(4),crc=Buffer.alloc(4);len.writeUInt32BE(data.length);let c=0xffffffff;for(const a of [k,data])for(const b of a)c=crcTable[(c^b)&255]^(c>>>8);crc.writeUInt32BE((c^0xffffffff)>>>0);return Buffer.concat([len,k,data,crc])}
function png(file,H,buf){const ih=Buffer.alloc(13);ih.writeUInt32BE(H);ih.writeUInt32BE(H,4);ih[8]=8;ih[9]=6;const raw=Buffer.alloc(H*(H*4+1));for(let y=0;y<H;y++)buf.copy(raw,y*(H*4+1)+1,y*H*4,(y+1)*H*4);fs.writeFileSync(file,Buffer.concat([Buffer.from([137,80,78,71,13,10,26,10]),chunk('IHDR',ih),chunk('IDAT',zlib.deflateSync(raw,{level:6})),chunk('IEND',Buffer.alloc(0))]));}
const byte=x=>Math.round(cl(x,0,1)*255);
function bake(H){
 const size=H*H,owner=new Int32Array(size).fill(-1),region=Buffer.alloc(size*4),detail=Buffer.alloc(size*4),fast=Buffer.alloc(size*4),base=Buffer.alloc(size*4),wear=Array.from({length:6},()=>Buffer.alloc(size*4)),maps={region,detail,fastener:fast,base_color_linear:base,...Object.fromEntries(wear.map((m,i)=>['wear_'+i,m]))};let overlap=0,covered=0,missed=0,tri=0;
 for(let pid=0;pid<parts.length;pid++){const p=parts[pid];for(let i=0;i<p.pos.length/9;i++,tri++){
 const k=tri*6,A=[runtimeUV[k]*H,runtimeUV[k+1]*H],B=[runtimeUV[k+2]*H,runtimeUV[k+3]*H],C=[runtimeUV[k+4]*H,runtimeUV[k+5]*H],den=(B[0]-A[0])*(C[1]-A[1])-(B[1]-A[1])*(C[0]-A[0]);if(Math.abs(den)<1e-12)throw Error('degenerate UV '+tri);
 const reliefEdges=p.relief[i],fasteners=GraveFasteners.triangle(p,i),n=p.norm.slice(i*9,i*9+3),dm=damageMaps.map(m=>GraveWear.mapFor(m,pid,n));let count=0;
 for(let y=Math.max(0,Math.floor(Math.min(A[1],B[1],C[1])));y<Math.min(H,Math.ceil(Math.max(A[1],B[1],C[1])));y++)for(let x=Math.max(0,Math.floor(Math.min(A[0],B[0],C[0])));x<Math.min(H,Math.ceil(Math.max(A[0],B[0],C[0])));x++){
 const dx=x+.5-A[0],dy=y+.5-A[1],b=(dx*(C[1]-A[1])-dy*(C[0]-A[0]))/den,c=((B[0]-A[0])*dy-(B[1]-A[1])*dx)/den,a0=1-b-c;if(Math.min(a0,b,c)<-1e-7)continue;const idx=y*H+x,k=idx*4;count++;if(owner[idx]>=0){overlap++;continue;}owner[idx]=tri;covered++;
 const s=surf(p,i,a0,b,c,fasteners,reliefEdges),bolt=s.bolt;region[k]=pid+1;region[k+1]=Object.keys(v.materials).indexOf(p.material)+1;region[k+2]=byte(p.emission);region[k+3]=255;detail[k]=byte(s.al/1.5);detail[k+1]=byte(s.rough);detail[k+2]=byte(s.metal);detail[k+3]=255;
 for(let c=0;c<3;c++){fast[k+c]=bolt?byte(bolt.rgb[c]):0;base[k+c]=byte(bolt?bolt.rgb[c]:p.color[c]*s.al)}fast[k+3]=bolt?255:0;base[k+3]=255;
 const px=p.pos[i*9]*a0+p.pos[i*9+3]*b+p.pos[i*9+6]*c,py=p.pos[i*9+1]*a0+p.pos[i*9+4]*b+p.pos[i*9+7]*c,pz=p.pos[i*9+2]*a0+p.pos[i*9+5]*b+p.pos[i*9+8]*c;
 for(let stage=0;stage<=5;stage++){const e=GraveWear.rgb[GraveWear.sample(dm[stage],px,py,pz)],w=wear[stage];for(let c=0;c<3;c++)w[k+c]=byte(e[c]);w[k+3]=byte(e[3]*(bolt?bolt.wear:1));}
 }if(count===0)missed++;}}
 // Four-pixel common-donor padding, do not change covered UV samples.
 const donor=new Int32Array(size).fill(-1);let front=[];for(let i=0;i<size;i++)if(owner[i]>=0){donor[i]=i;const x=i%H;if((x>0&&owner[i-1]<0)||(x<H-1&&owner[i+1]<0)||(i>=H&&owner[i-H]<0)||(i<size-H&&owner[i+H]<0))front.push(i)}
 let padded=0;for(let k=0;k<4;k++){const next=[];for(const i of front){const x=i%H;for(const j of [x?i-1:-1,x<H-1?i+1:-1,i>=H?i-H:-1,i<size-H?i+H:-1])if(j>=0&&donor[j]<0){donor[j]=donor[i];next.push(j);padded++;for(const b of Object.values(maps))b.copy(b,j*4,donor[j]*4,donor[j]*4+4);}}front=next;}
 const target=path.join(out,String(H));fs.mkdirSync(target,{recursive:true});const hashes={};for(const [n,m] of Object.entries(maps)){const file=path.join(target,n+'.png');png(file,H,m);hashes[n]=sha(fs.readFileSync(file));}return {resolution:H,triangles:tri,covered,padded,overlap_samples:overlap,triangles_without_center_sample:missed,hashes};}
fs.mkdirSync(out,{recursive:true});const uvOut=Buffer.alloc(runtimeUV.length*4);for(let i=0;i<runtimeUV.length;i++)uvOut.writeFloatLE(runtimeUV[i],4*i);fs.writeFileSync(path.join(out,'runtime_uv.f32'),uvOut);
const geom=JSON.parse(get('v64a-l3-q08.json')),cheek=geom.parts.find(p=>p.name==='CheekCarrier_R');if(JSON.stringify(cheek.v[22])!==JSON.stringify([-0.032131276,-0.075691028,-0.095683434]))throw Error('unexpected cheek source');cheek.v[22]=[-0.03208297440792675,-0.0756848954355029,-0.09569480711988322];
const runtime=prepare(geom,JSON.parse(get('v64a-l3-q08-normals.json')),runtimeUV,manifest);const rp=runtime.find(p=>p.name==='CheekCarrier_R'),j=25*9,a=rp.pos.slice(j,j+3),b=rp.pos.slice(j+3,j+6),c=rp.pos.slice(j+6,j+9),ab=b.map((x,i)=>x-a[i]),ac=c.map((x,i)=>x-a[i]),n=[ab[1]*ac[2]-ab[2]*ac[1],ab[2]*ac[0]-ab[0]*ac[2],ab[0]*ac[1]-ab[1]*ac[0]],len=Math.hypot(...n);if(len<1e-12)throw Error('runtime cheek repair failed');for(let k=0;k<3;k++)for(let l=0;l<3;l++)rp.norm[j+k*3+l]=n[l]/len;
fs.writeFileSync(path.join(out,'runtime_geometry.json'),JSON.stringify({format:'SERA_GRAVE_R13_RUNTIME_TRANSFER_V1',source_triangle_count:total,parts:runtime.map(p=>({name:p.name,material:p.material,pos:p.pos,norm:p.norm,uv:Array.from(p.uv)})),materials:v.materials,source_coordinate_system:'Blender metres Z-up front -Y',uv_origin:'top-left',repair:{triangle:253,part:'CheekCarrier_R',vertex:22,displacement_mm:.05}}));
const report={format:'SERA_TEXSTA_GRAVE_R13_PREVIEW_TRANSFER_V1',approval_commit:archive.source_commit,source_geometry:archive.files.find(x=>x.path==='v64a-l3-q08.json').git_blob_sha,uv_sha256:manifest.uv_sha256,runtime_uv_sha256:sha(uvOut),runtime_geometry_sha256:sha(fs.readFileSync(path.join(out,'runtime_geometry.json'))),uv_repair:{triangle:253,part:'CheekCarrier_R',source_uv_preserved_for_sampling:true,other_triangles_unchanged:2989},parts:parts.map((p,i)=>({id:i+1,name:p.name,material:p.material})),materials:Object.keys(v.materials),detail_gain_decode:1.5,encoding:'linear data maps; region R=part ID G=material ID B=emission; detail R=gain/1.5 G=roughness B=metallic; fastener alpha=override; wear RGB/alpha separate by stage',limits:'Quantized approved preview transfer; original unquantized texture not recovered. Wear material response and Android runtime integration pending. Original lightweight triangle UVs, not dense quad master UV. Native visual approval pending.',resolutions:[512,1024,2048].map(bake)};fs.writeFileSync(path.join(out,'transfer_report.json'),JSON.stringify(report,null,2));console.log(JSON.stringify(report.resolutions.map(({resolution,covered,overlap_samples,triangles_without_center_sample})=>({resolution,covered,overlap_samples,triangles_without_center_sample}))));
