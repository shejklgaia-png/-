// SERAゲーム内描画の移植(WebGL2)。セラ向けキャラクターをHTMLで確認する時は、必ずこのファイルを通して描く。
// 位置づけは確認用。正式なプレビューは実Godotの出力(AGENTS.md 本編同一描画の恒久必須規約)。
// 正本: shejklgaia-png/- @ 755f06d (2026-12-23) / 適用プロファイル: 登場キャラクター(actor)
//   陰影  shaders/sera_armor_cel.gdshaderinc, shaders/sera_fullbody_material_shading_back.gdshader
//   割当  scripts/sera_fullbody_material_preview.gd :: apply_imported_character_surfaces
//   枠線  shaders/sera_visible_mesh_id_outline_core.gdshaderinc, scripts/sera_outline_standard.gd, scripts/sera_scene_id_outlines.gd
//   背景と光  scripts/main.gd :: _build_world
// 正本が変わったら、ここの式と数値を合わせ直してから使う。照合は capture.gd と compare.py。
export const SERA_SOURCE = { repo: 'shejklgaia-png/-', commit: '755f06d', profile: 'actor', outsidePx: 4, insidePx: 0, seamPx: 1, ink: '#17212f', background: '#70899a', celStrength: 1 };

// Godot GL Compatibilityの出力変換(近似式で線形へ直し、画面の色へ戻す)。暗い色がわずかに沈む所まで同じにする
const OUT = `vec3 toLinear(vec3 c){return c*(c*(c*.305306011+.682171111)+.012522878);}
vec3 toDisplay(vec3 c){return max(vec3(1.055)*pow(max(c,vec3(0.)),vec3(.416666667))-vec3(.055),vec3(0.));}
`;
const VERT = `attribute vec3 pigment;attribute vec4 emit;varying vec3 vPig,vPos,vNor;varying vec4 vEmi;
void main(){vPig=pigment;vEmi=emit;vec4 m=modelViewMatrix*vec4(position,1.);vPos=m.xyz;vNor=normalMatrix*normal;gl_Position=projectionMatrix*m;}`;
const CEL = OUT + `uniform float cel;uniform vec3 sunView;varying vec3 vPig,vPos,vNor;varying vec4 vEmi;
vec3 sera_armor_cel(vec3 pigment,vec3 normal_view,float metalness,float gloss){
  vec3 n=normal_view.z<0.?-normal_view:normal_view;
  float key=dot(n,normalize(vec3(-.71,.73,.44)));
  vec3 neutral=pigment*mix(.55,1.05,clamp(key*.5+.5,0.,1.));
  if(cel<=0.)return neutral;
  float low_band=smoothstep(-.27,-.18,key),mid_band=smoothstep(.095,.18,key),high_band=smoothstep(.55,.61,key);
  float shade=.492+.115*low_band+.223*mid_band+.182*high_band+.064*key;
  float lum=dot(pigment,vec3(.30,.60,.10)),pale=smoothstep(.47,.69,lum);
  float chroma=max(pigment.r,max(pigment.g,pigment.b))-min(pigment.r,min(pigment.g,pigment.b));
  vec3 base=mix(vec3(lum),pigment,.65+.35*smoothstep(.06,.26,chroma));
  vec3 dark=vec3(.024,.020,.034)+base*(shade*.85+.056);
  vec3 ivory=base*shade+vec3(.038,.024,.039)*(1.-high_band);
  vec3 paint=mix(dark,ivory,pale);
  float silk=smoothstep(.55,.88,dot(n,normalize(vec3(.83,.61,.12))));
  float graze=clamp(1.-n.z,0.,1.);
  vec3 ray=reflect(vec3(0.,0.,-1.),n);
  float strip=smoothstep(.944,.979,dot(ray,normalize(vec3(-.92,.49,-.20))));
  float sheen=smoothstep(.91,.96,dot(ray,normalize(vec3(-.70,.81,.25))));
  vec3 edge=vec3(.062,.079,.098)*(silk+.72*graze*graze*graze)*(.67+pale*.62);
  edge+=vec3(.037,.041,.050)*smoothstep(.68,.94,dot(n,normalize(vec3(.70,.65,-.10))))*(.6+.4*pale);
  vec3 shine=vec3(.158,.167,.178)*strip*(.58+metalness)+vec3(.075,.074,.079)*sheen*(.48+metalness+.22*pale);
  paint+=edge+shine*gloss;
  paint+=smoothstep(.37,.95,key)*vec3(.036,.024,.013)*(.56+metalness);
  paint+=vec3(.012,.018,.026)*smoothstep(-.84,-.20,key)*(1.-high_band);
  if(pigment.r>1.5*pigment.g)paint=mix(base,pigment,.62)*(.71+.28*shade);
  return mix(neutral,mix(pigment*shade,paint,smoothstep(.012,.085,lum)),clamp(cel,0.,1.));
}
void main(){
  vec3 face=cross(dFdx(vPos),dFdy(vPos)),authored=normalize(vNor),flatN=authored;float l=dot(face,face);
  if(l>1e-20){flatN=face*inversesqrt(l);if(dot(flatN,authored)<0.)flatN=-flatN;}
  vec3 c;
  // 発光材はゲームでも変換されず、標準材質のまま(線形で光を足す)
  if(vEmi.a>.5)c=toLinear(vPig)*(vec3(.497,.584,.753)*.60+vec3(.768,.839,1.)*1.7*max(dot(authored,sunView),0.))+toLinear(vEmi.rgb);
  else c=toLinear(clamp(sera_armor_cel(vPig,flatN,.32,1.),0.,1.));      // 材質の色は画面の色(sRGB値)のまま計算する
  gl_FragColor=vec4(toDisplay(clamp(c,0.,1.)),1.);
}`;
const INK = OUT + `precision highp int;uniform sampler2D ids;uniform vec3 ink;uniform float outPx,outside,seam;
int role(vec3 v){return v.g<.06?0:clamp(int(floor(v.g*8.+.5)),1,7);}
bool owner(vec3 a,vec3 b){ivec3 l=ivec3(floor(a*255.+.5)),r=ivec3(floor(b*255.+.5));if(l.g!=r.g)return l.g>r.g;if(l.b!=r.b)return l.b>r.b;return l.r>r.r;}
vec3 at(ivec2 p,ivec2 s){return any(lessThan(p,ivec2(0)))||any(greaterThanEqual(p,s))?vec3(0.):texelFetch(ids,p,0).rgb;}
bool disk(int x,int y,float w){vec2 o=vec2(float(x),float(y))*min(vec2(outPx),vec2(w));return dot(o,o)<=w*w+.001;}
int search(float w){return clamp(int(ceil(w/max(.125,outPx))),1,16);}
void main(){
  ivec2 s=textureSize(ids,0),p=ivec2(gl_FragCoord.xy);vec3 c=at(p,s);int ro=role(c);bool on=false;
  if(ro!=0){                                   // 部品の境目: 片側だけに1px。斜めの隣も含む
    int r=search(seam);
    for(int y=-r;y<=r;y++)for(int x=-r;x<=r;x++){
      if((x==0&&y==0)||on)continue;
      if(!(abs(x)==1&&abs(y)==1)&&!disk(x,y,seam))continue;
      vec3 n=at(p+ivec2(x,y),s);if(all(equal(c,n))||role(n)!=ro)continue;
      float h=max(seam*.5,.5);vec2 q=vec2(abs(float(x)),abs(float(y)))*min(vec2(outPx),vec2(h));
      if(max(q.x,q.y)<=h+.001&&owner(c,n))on=true;
    }
  }else{                                       // 外周: 機体の外側の画素だけに、半径4pxの円で置く
    int r=search(outside);
    for(int y=-r;y<=r;y++)for(int x=-r;x<=r;x++){if((x==0&&y==0)||on||!disk(x,y,outside))continue;if(role(at(p+ivec2(x,y),s))!=0)on=true;}
  }
  if(!on)discard;gl_FragColor=vec4(toDisplay(toLinear(ink)),1.);
}`;

export function makeSeraRender(THREE, renderer) {
  renderer.outputColorSpace = THREE.LinearSRGBColorSpace;      // 値を変換せず、そのまま画面へ出す
  const raw = hex => { const v = parseInt(hex.slice(1), 16); return new THREE.Color().setRGB((v >> 16) / 255, (v >> 8 & 255) / 255, (v & 255) / 255); };  // 画面の値をそのまま使う
  const U = { cel: { value: 1 }, sunView: { value: new THREE.Vector3() } }, sun = new THREE.Vector3(-.2505, .7880, .5627).normalize(), bg = raw(SERA_SOURCE.background);
  const surface = new THREE.ShaderMaterial({ uniforms: U, vertexShader: VERT, fragmentShader: CEL, side: THREE.FrontSide });
  const target = new THREE.WebGLRenderTarget(4, 4, { minFilter: THREE.NearestFilter, magFilter: THREE.NearestFilter, samples: 0, generateMipmaps: false });
  const inkU = { ids: { value: target.texture }, ink: { value: raw(SERA_SOURCE.ink) }, outPx: { value: 1 }, outside: { value: SERA_SOURCE.outsidePx }, seam: { value: SERA_SOURCE.seamPx } };
  const quad = new THREE.Mesh(new THREE.PlaneGeometry(2, 2), new THREE.ShaderMaterial({ uniforms: inkU, vertexShader: 'void main(){gl_Position=vec4(position.xy,0.,1.);}', fragmentShader: INK, depthTest: false, depthWrite: false })); quad.frustumCulled = false;
  const inkScene = new THREE.Scene(), inkCam = new THREE.Camera(), ID = 1, px = new THREE.Vector2(); inkScene.add(quad); let next = 1;
  return {
    surface, source: SERA_SOURCE, shading: true, outline: true, outputPx: 1,
    // 1つの部品(ゲームのMeshInstance3D 1個)に見える面と、枠線用の番号を付ける
    dress(mesh, id = next++) {
      const code = id * 1733 % 4096, m = new THREE.ShaderMaterial({ uniforms: { v: { value: new THREE.Vector3(code % 64 / 63, 1 / 8, (code >> 6) / 63) } }, vertexShader: 'void main(){gl_Position=projectionMatrix*(modelViewMatrix*vec4(position,1.));}', fragmentShader: 'uniform vec3 v;void main(){gl_FragColor=vec4(v,1.);}', side: THREE.DoubleSide });
      const c = new THREE.Mesh(mesh.geometry, m); c.layers.set(ID); c.frustumCulled = false; mesh.material = surface; mesh.add(c); return c;
    },
    render(scene, cam) {
      U.cel.value = this.shading ? SERA_SOURCE.celStrength : 0; cam.updateMatrixWorld(); U.sunView.value.copy(sun).transformDirection(cam.matrixWorldInverse);
      renderer.setRenderTarget(null); renderer.setClearColor(bg, 1); cam.layers.set(0); renderer.render(scene, cam); if (!this.outline) return;
      renderer.getDrawingBufferSize(px); if (target.width !== px.x || target.height !== px.y) target.setSize(px.x, px.y); inkU.outPx.value = this.outputPx;
      renderer.setRenderTarget(target); renderer.setClearColor(0, 0); cam.layers.set(ID); renderer.render(scene, cam); cam.layers.set(0);
      renderer.setRenderTarget(null); renderer.setClearColor(bg, 1); const a = renderer.autoClear; renderer.autoClear = false; renderer.render(inkScene, inkCam); renderer.autoClear = a;
    },
  };
}
