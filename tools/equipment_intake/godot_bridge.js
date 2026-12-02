/* SERA web form → actual Godot 4.7 GL Compatibility WASM.
   No JavaScript meshes, shaders, WebGL canvas or approximated shading. */
(()=>{"use strict";
const $=id=>document.getElementById(id);
const NAMESPACE="SERA_EQUIPMENT_GODOT_V1";
const DEFAULT_CAMERA={yaw:160,pitch:-18,roll:0,zoom:1,panX:0,panY:0,outlinePx:3};
const params={...DEFAULT_CAMERA};
let externalVersion=0;
const modelCache=new Map();
const loadedCandidates=new Map();
let ready=false,seq=0,renderQueue=Promise.resolve(),engineSlots=null,attachmentVersion=0,fullBodyMotionVersion=0,attachmentLiveVersion=0;
let bootPromise=null,bootResolve=null,bootReject=null,bootTimer=0,pingTimer=0,bootGeneration=0,bootFailed=false,renderEpoch=0;
let queuedAttachment=null,attachmentBusy=false;
const pending=new Map();

let lastRender={mode:"icon",selected:{head:"D",torso:"A",arms:"A",legs:"A",booster:"A",weapon_r:"A",weapon_l:"A"},size:1,keep_aspect:false,editing_slot:"head"};
const MAX_MESSAGE_LENGTH=3_000_000;
const clamp=(x,a,b)=>Math.max(a,Math.min(b,x));
const csrfOrigin=location.origin;
function status(message,failed=false){const el=$("status");if(el){el.textContent=message;el.className=failed?"error":""}const retry=$("retryGodotPreview");if(retry)retry.hidden=!failed;}
function frame(){
 const iframe=$("godotPreview");
 return iframe?.contentWindow;
}
function post(type,payload={}){
 const windowFrame=frame();
 if(!windowFrame)throw Error("Godot iframe is not mounted");
 windowFrame.postMessage(JSON.stringify({namespace:NAMESPACE,type,...payload}),csrfOrigin);
}
function stopBootTimers(){clearTimeout(bootTimer);clearInterval(pingTimer);bootTimer=pingTimer=0;}
function failBoot(message){
 stopBootTimers();bootFailed=true;ready=false;status(message,true);
 const reject=bootReject;bootResolve=bootReject=null;bootPromise=null;if(reject)reject(Error(message));
}
function pingEngine(){try{post("PING",{boot_generation:bootGeneration})}catch{}}
async function engineReady(){
 if(ready)return;
 if(bootFailed)throw Error("3Dプレビューの起動に失敗しました。再起動ボタンを押してください。");
 if(bootPromise)return bootPromise;
 const iframe=$("godotPreview");if(!iframe)throw Error("3Dプレビューの表示領域がありません。");
 const card=$("intake-viewer-card");if(card?.hidden)throw Error("3D表示を開いてから再試行してください。");
 const generation=++bootGeneration;
 status("Godotエンジン起動中（最大60秒）");
 bootPromise=new Promise((resolve,reject)=>{bootResolve=resolve;bootReject=reject});
 const url=new URL(iframe.dataset.src,location.href);url.searchParams.set("boot",String(Date.now())+"-"+generation);
 bootTimer=setTimeout(()=>{if(!ready&&generation===bootGeneration)failBoot("Godotから起動応答がありません。再起動してください（60秒タイムアウト）。")},60000);
 // Detect a missing published renderer before putting a 404 in the iframe.
 // No unversioned fallback: an older PCK may interpret connector edits incorrectly.
 fetch(url.href,{method:"HEAD",cache:"no-store"}).then(result=>{
  if(generation!==bootGeneration||bootFailed||!bootPromise)return;
  if(!result.ok){failBoot("Godot公開ファイルを取得できません（HTTP "+result.status+"）: "+url.pathname);return;}
  iframe.src=url.href;
  pingTimer=setInterval(pingEngine,750);
 }).catch(error=>{if(generation===bootGeneration&&!bootFailed&&bootPromise)failBoot("Godot公開ファイルへの接続に失敗しました: "+error.message)});
 return bootPromise;
}
function restartPreview(){
 ++renderEpoch;++bootGeneration;stopBootTimers();
 if(bootReject)bootReject(Error("3Dプレビューを再起動します。"));
 bootPromise=bootResolve=bootReject=null;ready=false;bootFailed=false;engineSlots=null;externalVersion=0;loadedCandidates.clear();queuedAttachment=null;attachmentBusy=false;
 for(const item of pending.values())item.reject(Error("3Dプレビュー再起動"));pending.clear();
 renderQueue=Promise.resolve();
 const iframe=$("godotPreview");if(iframe)iframe.src="about:blank";
 if(window.SERA_INTAKE_REQUEST_REFRESH)window.SERA_INTAKE_REQUEST_REFRESH();
 else engineReady().catch(e=>status(e.message,true));
}
function cameraState(){
 return {yaw:params.yaw,pitch:params.pitch,roll:params.roll,zoom:params.zoom,panX:params.panX,panY:params.panY,outlinePx:params.outlinePx};
}
function applyFields(){
 for(const k of Object.keys(DEFAULT_CAMERA)){
  const field=$(k);if(field)field.value=String(params[k]);
  const value=$(k+"Val");
  if(value)value.textContent=k==="zoom"?Math.round(params[k]*100)+"%":k==="outlinePx"?params[k]+"px":k==="yaw"||k==="pitch"||k==="roll"?Math.round(params[k])+"°":Number(params[k]).toFixed(3);
 }
 const border=$("frame");if(border)border.classList.toggle("hidden",!$("showFrame")?.checked);
 updateIconPreset();
}
function updateIconPreset(){
 const target=$("presetText"),ctx=window.SERA_INTAKE_CONTEXT?.();if(!ctx?.part)return;
 const p=ctx.part;
 const source={repository_path:p.path,fingerprint:p.sha256,fingerprint_algorithm:"SHA-256",name:p.model_name,element_count:p.element_count,...(p.runtime_mesh_sha256?{runtime_mesh_sha256:p.runtime_mesh_sha256,surface_transfer_sha256:p.surface_transfer_sha256}:{})};
 const preset={format:"SERA_ICON_PRESET_V1",version:1,source,
  equipment:{blueprint_id:p.blueprint_id,slot:ctx.slot,rig_set:ctx.variant},
  ...(ctx.fit?{model_fit:ctx.fit}:{}),
  render:{engine:"SERA Godot 4.7 GL Compatibility",camera:"orthographic_front",
    model_rotation_deg:{x:params.pitch,y:params.yaw,z:params.roll},
    model_scale:params.zoom,pan_clip:{x:params.panX,y:params.panY},
    auto_fit:0.76,outline:{enabled:params.outlinePx>0,stroke_px_at_512:params.outlinePx,
      crease_degrees:80,color:"#17212F"},
    image:{width:512,height:512,background:"transparent",ui_frame_baked:false}},
  note:"SERA actual Godot SeraRig / Equipment / ViewEdges. New classifications and effects require ChatGPT approval."};
 const text="SERA_ICON_PRESET_V1\n"+JSON.stringify(preset,null,2);
 if(target&&document.activeElement!==target)target.value=text;
 return text;
}
function response(seqExpected,type){
 return new Promise((resolve,reject)=>{
  const timer=setTimeout(()=>{pending.delete(seqExpected);reject(Error("Godot rendering response timed out ("+type+")"));},18000);
  pending.set(seqExpected,{type,resolve:value=>{clearTimeout(timer);resolve(value)},reject:error=>{clearTimeout(timer);reject(error)}});
 });
}
async function ensureCandidate(slot,variant){
 const key=slot+"/"+variant,p=window.SERA_INTAKE_EXTERNAL?.get(key);
 if(!p)return;
 if(externalVersion!==1)throw Error("公開Godot版が旧版です（外部候補対応 "+externalVersion+" / 必須1）。モデルの問題ではありません。");
 if(loadedCandidates.get(key)===p.sha256)return;
 let raw=modelCache.get(p.sha256);
 if(!raw){
  const paths=[p.url,"https://raw.githubusercontent.com/shejklgaia-png/-/"+p.commit+"/"+p.path];
  let bytes=null;const errors=[];
  for(const url of paths){
   const ctrl=new AbortController(),timer=setTimeout(()=>ctrl.abort(),12000);
   try{
    const response=await fetch(url,{cache:"force-cache",signal:ctrl.signal});
    if(!response.ok)throw Error("HTTP "+response.status);
    const data=await response.arrayBuffer();
    if(data.byteLength>5000000)throw Error("容量超過");
    const actual=Array.from(new Uint8Array(await crypto.subtle.digest("SHA-256",data)),v=>v.toString(16).padStart(2,"0")).join("");
    if(actual!==p.sha256)throw Error("SHA-256不一致");
    bytes=data;break;
   }catch(e){errors.push(new URL(url).hostname+": "+e.message)}finally{clearTimeout(timer);}
  }
  if(!bytes)throw Error("モデル取得失敗: "+errors.join(" / "));
  raw=new TextDecoder("utf-8",{fatal:true}).decode(bytes);modelCache.set(p.sha256,raw);
 }
 const id=++seq,wait=response(id,"SERA_PREVIEW_CANDIDATE_LOADED");
 post("LOAD_CANDIDATE",{seq:id,entry:p,model:raw});
 const result=await wait;engineSlots=result.slots||engineSlots;loadedCandidates.set(key,p.sha256);
}
function runSerialized(data){
 // Prevent an out-of-order camera/mesh change from invalidating a PNG frame.
 const epoch=renderEpoch;
 const work=renderQueue.then(async()=>{
  if(epoch!==renderEpoch)return;
  await engineReady();
  if(epoch!==renderEpoch)return;
  for(const [slot,variant] of Object.entries(data.selected||{}))await ensureCandidate(slot,variant);
  if(epoch!==renderEpoch)return;
  if(engineSlots){for(const [slot,variant] of Object.entries(data.selected||{})){if(!engineSlots[slot]?.includes(variant))throw Error("Godot Web版のモデル未収録: "+slot+"/"+variant+"。最新の公開版が必要です。");}}
  if(data.mode==="body"&&data.attachment_points&&attachmentVersion!==4)throw Error("接続点編集には最新Godot公開版が必要です。");
  if(data.mode==="body"&&data.r24_motion_clip&&fullBodyMotionVersion!==1)throw Error("全身モーションには最新Godot公開版が必要です。");
  const id=++seq;
  const wait=response(id,"SERA_PREVIEW_RENDERED");
  post("SET",{...data,seq:id,camera:cameraState()});
  await wait;
  if(epoch===renderEpoch)status("Godot GL Compatibility / 装備設定反映済み");
 });
 renderQueue=work.catch(e=>{if(epoch===renderEpoch)status(e.message,true)});
 return work;
}
async function render(mode,selected={},size=1,keep_aspect=false,editing_slot=null,fit={}){
 lastRender={mode,selected:{...selected},size:Number(size)||1,keep_aspect:!!keep_aspect,
   editing_slot:editing_slot||window.SERA_INTAKE_ACTIVE_SLOT||"head",attachment_points:fit.attachment_points??null,candidate_sizes:fit.candidate_sizes??{},booster_offset_mm:fit.booster_offset_mm??{x:0,y:156,z:68},booster_size_percent:fit.booster_size_percent??172,r24_size_percent:fit.r24_size_percent??143,neck_depth_percent:fit.neck_depth_percent??120,shoulder_offset_mm:fit.shoulder_offset_mm??{x:100,y:0,z:-44},waist_offset_mm:fit.waist_offset_mm??{x:0,y:4,z:34},r24_motion_clip:mode==="body"?(fit.r24_motion_clip??""):"",r24_motion_phase:mode==="body"?(fit.r24_motion_phase??0):0,r24_motion_playing:mode==="body"&&!!fit.r24_motion_playing,r24_motion_loop:fit.r24_motion_loop!==false,r24_motion_speed:fit.r24_motion_speed??1,r24_motion_generation:fit.r24_motion_generation??0,move_direction_deg:fit.move_direction_deg??0,move_sweep:mode==="body"&&!!fit.move_sweep,move_speed:fit.move_speed??1};
 return runSerialized(lastRender);
}
function updateAttachments(points,selected,generation){
 if(lastRender.mode!=="body"||lastRender.r24_motion_generation!==generation||
    lastRender.editing_slot!==points.owner_slot||Object.keys(selected).some(k=>lastRender.selected[k]!==selected[k]))return;
 // Keep camera-triggered redraws and future SETs on the latest draft.
 lastRender={...lastRender,attachment_points:points};
 queuedAttachment={points,selected:{...selected},generation};
 flushAttachments();
}
function flushAttachments(){
 if(attachmentBusy||!queuedAttachment)return;
 attachmentBusy=true;
 const request=queuedAttachment;queuedAttachment=null;const epoch=renderEpoch;
 const work=renderQueue.then(async()=>{
  if(epoch!==renderEpoch)return;
  await engineReady();
  if(epoch!==renderEpoch)return;
  if(!request||lastRender.mode!=="body"||lastRender.r24_motion_generation!==request.generation)return;
  if(attachmentLiveVersion!==4)throw Error("接続点のリアルタイム更新には最新Godot公開版が必要です。");
  const id=++seq,wait=response(id,"SERA_PREVIEW_ATTACHMENTS");
  post("ATTACHMENTS",{seq:id,attachment_points:request.points,selected:request.selected,generation:request.generation});
  await wait;
 });
 renderQueue=work.catch(e=>{if(epoch===renderEpoch)status(e.message,true)});
 renderQueue.finally(()=>{if(epoch!==renderEpoch)return;attachmentBusy=false;if(queuedAttachment)flushAttachments()});
}
async function snapshot(){
 await renderQueue;
 await engineReady();
 const id=++seq,wait=response(id,"SERA_PREVIEW_SNAPSHOT");
 post("SNAPSHOT",{seq:id});
 const payload=await wait;
 if(!payload.data_uri?.startsWith("data:image/png;base64,"))throw Error("Godot PNG capture failed");
 return payload.data_uri;
}
function cameraUpdate(){
 // Keep appearance consistent with both the standalone portrait and NEXUS.
 runSerialized(lastRender).catch(e=>status(e.message,true));
 applyFields();
}
function parsePreset(text){
 const start=text.indexOf("{");
 if(start<0)throw Error("JSON形式のアイコン設定が見つかりません");
 const p=JSON.parse(text.slice(start));
 if(p.format!=="SERA_ICON_PRESET_V1")throw Error("アイコン設定の形式が違います");
 const r=p.render||{},angles=r.model_rotation_deg||{},pan=r.pan_clip||{};
 return {yaw:angles.y,pitch:angles.x,roll:angles.z,zoom:r.model_scale,panX:pan.x,panY:pan.y,
   outlinePx:r.outline?.stroke_px_at_512};
}
function initPreset(){
 $("retryGodotPreview")?.addEventListener("click",restartPreview);
 for(const key of Object.keys(DEFAULT_CAMERA)){
  const input=$(key);if(!input)continue;
  input.addEventListener("input",()=>{const n=Number(input.value);if(Number.isFinite(n)){params[key]=n;cameraUpdate()}});
 }
 $("showFrame")?.addEventListener("change",applyFields);
 $("reset")?.addEventListener("click",()=>{Object.assign(params,DEFAULT_CAMERA);post("RESET_CAMERA");applyFields()});
 $("copy")?.addEventListener("click",async()=>{updateIconPreset();const txt=$("presetText").value;
  try{await navigator.clipboard.writeText(txt);status("アイコン設定をコピーしました")}catch{$("presetText").select();status("設定を選択しました。手動でコピーしてください。")}
 });
 $("applyPreset")?.addEventListener("click",()=>{try{
  Object.assign(params,parsePreset($("presetText").value));applyFields();cameraUpdate();status("Godot撮影設定を適用しました");
 }catch(e){status("設定を読み込めません: "+e.message,true)}});
 const storageKey="SERA_GODOT_ICON_PRESETS_V1";
 function storage(){try{return JSON.parse(localStorage.getItem(storageKey)||"{}")}catch{return {}}}
 function updateList(){const picker=$("saved");if(!picker)return;picker.replaceChildren(new Option("設定を選択",""));
  for(const key of Object.keys(storage()))picker.add(new Option(key,key));
 }
 $("savePreset")?.addEventListener("click",()=>{updateIconPreset();const all=storage(),key="GODOT "+new Date().toLocaleString("ja-JP");all[key]=$("presetText").value;
  try{localStorage.setItem(storageKey,JSON.stringify(all));updateList();$("saved").value=key;status("この端末に保存しました");}catch(e){status("保存失敗: "+e.message,true)}
 });
 $("loadSaved")?.addEventListener("click",()=>{const chosen=storage()[$("saved").value];if(chosen){$("presetText").value=chosen;$("applyPreset").click()}});
 $("exportPreset")?.addEventListener("click",()=>{updateIconPreset();const url=URL.createObjectURL(new Blob([$("presetText").value],{type:"application/json"}));
  const a=document.createElement("a");a.href=url;a.download="SERA_GODOT_ICON_PRESET.json";a.click();setTimeout(()=>URL.revokeObjectURL(url),1000);
 });
 $("downloadPng")?.addEventListener("click",async()=>{try{
  const dataUri=await snapshot();const a=document.createElement("a");
  a.href=dataUri;a.download="SERA_GODOT_"+(lastRender.selected[lastRender.editing_slot]||"A")+"_512.png";a.click();
  status("GodotからPNG画像を取得しました");
 }catch(e){status("PNG保存失敗："+e.message,true)}});
 updateList();applyFields();
}
window.addEventListener("message",event=>{
 if(event.origin!==csrfOrigin||event.source!==frame())return;
 if(typeof event.data!=="string"||event.data.length>MAX_MESSAGE_LENGTH)return;
 let data;try{data=JSON.parse(event.data)}catch{return}
 if(!data||typeof data.type!=="string")return;
 switch(data.type){
  case "SERA_PREVIEW_READY":
   engineSlots=data.slots||null;externalVersion=Number(data.external_candidate_version)||0;attachmentVersion=Number(data.attachment_points_version)||0;fullBodyMotionVersion=Number(data.full_body_motion_version)||0;attachmentLiveVersion=Number(data.attachment_live_version)||0;
   if(!bootPromise&&!ready)return;
   if(!ready){
    if(attachmentVersion!==4||attachmentLiveVersion!==4||fullBodyMotionVersion!==1||Number(data.bootstrap_version)!==1){failBoot("Godot公開版とUIのバージョンが一致しません。再起動してください。");return;}
    ready=true;bootFailed=false;stopBootTimers();const resolve=bootResolve;bootPromise=bootResolve=bootReject=null;if(resolve)resolve();
   }
   motionVisible(!document.hidden&&document.body.classList.contains("intake-rig-workspace"));
   status("Godot起動完了 / モデル描画中");
   break;
  case "SERA_PREVIEW_CANDIDATE_LOADED":
  case "SERA_PREVIEW_RENDERED":
  case "SERA_PREVIEW_ATTACHMENTS":
  case "SERA_PREVIEW_SNAPSHOT": {
    if(data.attachment_points&&data.attachment_points.generation===lastRender.r24_motion_generation)window.dispatchEvent(new CustomEvent("sera-attachment-points",{detail:data.attachment_points}));
    const result=pending.get(data.seq);
    if(result&&result.type===data.type){pending.delete(data.seq);result.resolve(data)}
    break;
  }
  case "SERA_PREVIEW_ATTACHMENT_POSE":
   if(lastRender.mode==="body"&&data.attachment_points?.generation===lastRender.r24_motion_generation)
    window.dispatchEvent(new CustomEvent("sera-attachment-points",{detail:data.attachment_points}));
   break;
  case "SERA_PREVIEW_MOTION":
   if(lastRender.mode==="body"&&data.generation===lastRender.r24_motion_generation&&data.clip===lastRender.r24_motion_clip){
    if(Number.isFinite(data.phase))lastRender.r24_motion_phase=data.phase;
    if(Number.isFinite(data.direction_deg))lastRender.move_direction_deg=data.direction_deg;
    lastRender.r24_motion_playing=!!data.playing;
    window.dispatchEvent(new CustomEvent("sera-r24-motion",{detail:data}));
   }
   break;
  case "SERA_PREVIEW_CAMERA":
   for(const [key,value] of Object.entries(data.camera||{})){
    if(Object.prototype.hasOwnProperty.call(DEFAULT_CAMERA,key)&&Number.isFinite(value))params[key]=value;
   }
   applyFields();
   break;
  case "SERA_PREVIEW_ERROR":
   if(!ready&&bootPromise){failBoot("Godot起動エラー: "+String(data.message||"unknown"));break;}
   status("Godotエラー: "+String(data.message||"unknown"),true);
   {const result=pending.get(data.seq);if(result){pending.delete(data.seq);result.reject(Error(data.message))}}
   break;
 }
});
function motionVisible(visible){if(ready)post("MOTION_VISIBLE",{visible:!!visible});}
window.SERA_INTAKE_RENDER={render,snapshot,motionVisible,updateAttachments,restart:restartPreview,camera:cameraState,previewKind:()=>lastRender.mode,ready:engineReady,refreshPreset:updateIconPreset};
window.addEventListener("DOMContentLoaded",initPreset);
})();
