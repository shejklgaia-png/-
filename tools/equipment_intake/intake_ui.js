/* SERA Equipment Intake — no network, never auto-register unapproved values. */
(()=>{"use strict";
const $=id=>document.getElementById(id);
const DB=JSON.parse($("intake-reference-data").textContent);
const SLOT_NAMES={head:"頭部",torso:"胴体",arms:"腕部",legs:"下半身",booster:"ブースター",weapon_r:"右手武器",weapon_l:"左手武器"};
const STAT_NAMES={weight_pct:"重量",hp:"HP",defense:"防御率",en_output_mult:"EN出力",lock_range:"ロック距離",tracking:"追従性能",attack_mult:"攻撃倍率",guard_defense_mult:"ガード防御倍率",guard_speed_mult:"ガード速度",guard_reaction:"ガード反動",run_speed:"歩行速度",boost_speed_mult:"ブースト速度倍率",damage_time_mult:"被弾硬直",damage_push_mult:"ノックバック",down_hits:"ダウン被弾回数",weight_class:"重量区分",run_motion:"移動モーション",boost_speed:"ブースト速度",energy_cost_mult:"EN消費倍率",step_speed_mult:"ステップ速度倍率",step_time_mult:"ステップ時間倍率",melee_boost_speed:"攻撃追尾速度",melee_boost_duration:"攻撃追尾時間",attack_damage:"近接攻撃力",break_damage:"部位破壊力",stagger_gain:"怯み蓄積",attack_energy:"攻撃EN消費",stagger_extend:"怯み延長",guard_cost_mult:"ガードEN消費",guard_transition:"ガード移行時間",bash_damage:"バッシュ攻撃力",bash_break:"バッシュ破壊力",charge_damage:"チャージ攻撃力",charge_break:"チャージ破壊力",charge_guard_mult:"チャージガード",energy_shield:"ENシールド"};
const STAT_KEYS=[...new Set(Object.values(DB.profiles).flatMap(v=>Object.values(v).flatMap(spec=>Object.keys(spec))))].filter(x=>x!=="weight_class");
const materials=[["scrap_low","汎用スクラップ"],["scrap_mid","応用スクラップ"],["scrap_high","高度スクラップ"],["alloy_low","基礎金属複合材"],["alloy_mid","精密金属複合材"],["alloy_high","高次金属複合材"],["electronics_low","汎用電子部品"],["electronics_mid","精密電子部品"],["electronics_high","高度電子部品"],["organic_low","微弱有機素材"],["organic_mid","活性有機素材"],["organic_high","旺盛有機素材"]];
const choices=Object.fromEntries(Object.entries(DB.parts).map(([s, variants])=>[s,Object.keys(variants).sort()]));
const labels=Object.fromEntries(Object.entries(DB.parts).map(([s,variants])=>[s,Object.fromEntries(Object.entries(variants).map(([v,p])=>[v,v+" "+p.name]))]));
let activeTab="batch",slot="head",selected=Object.fromEntries(Object.keys(choices).map(x=>[x,x==="head"?"D":"A"])),scaleDelta=0,keepAspect=true;
let statPct={},customClassifications={},materialEntries=[{id:"scrap_low",count:0}],showAll=true;
const partDrafts=new Map();
const batchQueue=new Map(), batchBaselines=new Map();
let zeroStats={};
// Native fitted mount is the default; independent drafts per slot and model variant.
const ATTACHMENT_LABELS={torso:"胴体（腰接続）",arms_l:"左腕（肩）",arms_r:"右腕（肩）",legs:"下半身（腰）",booster:"ブースター（背面）",head:"頭部（首）",weapon_r:"右手武器",weapon_l:"左手武器"};
const ATTACHMENT_KEYS=Object.keys(ATTACHMENT_LABELS);
const ATTACHMENT_LIMIT=500;
const attachmentDrafts=new Map(),confirmedAttachments=new Map(),symmetricDraftPairs=new Set();
const shoulderPairKey=()=>slot+"/"+selected[slot];
const canMirrorShoulder=()=>["torso","arms"].includes(slot)&&["arms_l","arms_r"].includes(attachmentFocus);
const oppositeShoulder=k=>k==="arms_l"?"arms_r":"arms_l";
// World is the game rig frame, not the orbit/camera or a rotating connector.
// Local AP V4 offsets remain the persisted canonical representation.
const apAxes=["x","y","z"];
const worldFrame=k=>attachmentReport[k]?.edit_frame_world;
const validWorldFrame=k=>{const f=worldFrame(k);return !!f&&Array.isArray(f.columns)&&f.columns.length===3&&f.columns.every(c=>apAxes.every(a=>Number.isFinite(c[a])))&&apAxes.every(a=>Number.isFinite(f.origin_mm?.[a]));};
function worldOffset(k,p){const c=worldFrame(k)?.columns;if(!validWorldFrame(k))return null;return Object.fromEntries(apAxes.map(a=>[a,apAxes.reduce((sum,b,i)=>sum+c[i][a]*p[b],0)]));}
function localOffset(k,w){if(!validWorldFrame(k))return null;const c=worldFrame(k).columns;return Object.fromEntries(apAxes.map((a,i)=>[a,Math.round(apAxes.reduce((sum,b)=>sum+c[i][b]*w[b],0)*1000)/1000]));}
function worldPoint(k,p){const w=worldOffset(k,p),o=worldFrame(k)?.origin_mm;return w?Object.fromEntries(apAxes.map(a=>[a,o[a]+w[a]])):null;}
function mirrorOffset(from,to,p){const w=worldPoint(from,p),o=worldFrame(to)?.origin_mm;if(!w||!o)return null;return localOffset(to,{x:-w.x-o.x,y:w.y-o.y,z:w.z-o.z});}
const apInBounds=p=>p&&apAxes.every(a=>Number.isFinite(p[a])&&Math.abs(p[a])<=ATTACHMENT_LIMIT+0.00001);
let attachmentWorldNotice="";
function setWorldAxis(axis,value){if(!validWorldFrame(attachmentFocus))return false;const w=worldOffset(attachmentFocus,partAttachmentDraft()[attachmentFocus]);w[axis]=value;const p=localOffset(attachmentFocus,w);if(!apInBounds(p)){attachmentWorldNotice="接続点の保存範囲（各ローカル軸±500mm）を超えます。";return false;}const previous=partAttachmentDraft()[attachmentFocus];partAttachmentDraft()[attachmentFocus]=p;if(!syncShoulderDraft()){partAttachmentDraft()[attachmentFocus]=previous;return false;}attachmentWorldNotice="";return true;}
const symmetricPending=()=>canMirrorShoulder()&&symmetricDraftPairs.has(shoulderPairKey());
function mirrorShoulderDraft(){if(!canMirrorShoulder())return;const other=oppositeShoulder(attachmentFocus),p=mirrorOffset(attachmentFocus,other,partAttachmentDraft()[attachmentFocus]);if(!apInBounds(p)){attachmentWorldNotice="左右のワールド基準未取得、または反対側の保存範囲を超えています。";refreshAttachmentPanel();return;}partAttachmentDraft()[other]=p;symmetricDraftPairs.add(shoulderPairKey());attachmentWorldNotice="";refreshAttachmentPanel();scheduleAttachmentPreview();}
function syncShoulderDraft(){if(!symmetricPending())return true;const other=oppositeShoulder(attachmentFocus),p=mirrorOffset(attachmentFocus,other,partAttachmentDraft()[attachmentFocus]);if(!apInBounds(p)){attachmentWorldNotice="反対側のワールド基準未取得、または保存範囲超過。";return false;}partAttachmentDraft()[other]=p;return true;}
function attachmentEditPoints(){return symmetricPending()?["arms_l","arms_r"]:[attachmentFocus];}
function cancelAttachmentDraft(){for(const k of attachmentEditPoints())partAttachmentDraft()[k]={...confirmedAttachment()[k]};if(symmetricPending())symmetricDraftPairs.delete(shoulderPairKey());refreshAttachmentPanel();scheduleAttachmentPreview();}
let attachmentFocus="torso",attachmentMarkers=true,attachmentReport={},attachmentTimer=0,attachmentRevision=0,attachmentAppliedRevision=-1;
let commonConnectorReport={};
const PART_POINTS={torso:ATTACHMENT_KEYS,head:["head"],arms:["arms_l","arms_r"],legs:["legs"],booster:["booster"],weapon_r:["weapon_r"],weapon_l:["weapon_l"]};
function registeredAttachment(s,v){const values=DB.parts[s]?.[v]?.registered_attachment_mm??{};return Object.fromEntries(PART_POINTS[s].map(k=>[k,{...(values[k]??{x:0,y:0,z:0})}]));}
function confirmedAttachment(s=slot,v=selected[s]){
 const key=s+"/"+v;
 if(!confirmedAttachments.has(key))confirmedAttachments.set(key,registeredAttachment(s,v));
 return confirmedAttachments.get(key);
}
function partAttachmentDraft(s=slot,v=selected[s]){
 const key=s+"/"+v;
 if(!attachmentDrafts.has(key))attachmentDrafts.set(key,Object.fromEntries(Object.entries(confirmedAttachment(s,v)).map(([k,p])=>[k,{...p}])));
 return attachmentDrafts.get(key);
}
function attachmentDirty(k=attachmentFocus){const a=partAttachmentDraft()[k],b=confirmedAttachment()[k];return !!a&&!!b&&["x","y","z"].some(axis=>a[axis]!==b[axis]);}
function confirmAttachment(){
 if(symmetricPending()&&!syncShoulderDraft()){refreshAttachmentPanel();return;}
 const points=attachmentEditPoints().filter(k=>attachmentDirty(k));
 if(!points.length||points.some(k=>!validWorldFrame(k)))return;
 for(const point of points)confirmedAttachment()[point]={...partAttachmentDraft()[point]};
 if(symmetricPending())symmetricDraftPairs.delete(shoulderPairKey());
 attachmentAppliedRevision=-1;
 attachmentRevision++;
 attachmentReport={};
 // A previously staged batch entry must not retain the former connector value.
 const source=activePart(),record=batchQueue.get(source.blueprint_id),baseline=batchBaselines.get(slot+"/"+selected[slot]);
 if(record&&baseline){
  const data=attachmentFit().attachment_points;
  for(const point of points)batchPut(record,"model.attachment_points.offsets_mm."+point,baseline.model.attachment_points.offsets_mm[point],data.offsets_mm[point],{reference:data.reference,units:data.units,axes:data.axes,owner_slot:data.owner_slot,owner_variant:data.owner_variant,format:data.format,semantics:data.semantics,...(data.frame_revision?{frame_revision:data.frame_revision}:{})});
  // Refresh any requested icon capture preset with the confirmed fit.
  if(record.changes.render_preset_text)record.changes.render_preset_text.after=window.SERA_INTAKE_RENDER?.refreshPreset?.()??record.changes.render_preset_text.after;
  batchStore(record);
 }
 refreshAttachmentPanel();window.SERA_INTAKE_RENDER?.refreshPreset?.();
 persistAutosave();scheduleAttachmentPreview();
}
function attachmentFit(){
 return {attachment_points:{format:"SERA_PART_ATTACHMENTS_V4",version:4,owner_slot:slot,owner_variant:selected[slot],blueprint_id:activePart().blueprint_id,
  reference:"fitted_model_connector_frame_v4",...(activePart().attachment_frame_revision?{frame_revision:activePart().attachment_frame_revision}:{}),units:"mm",axes:"fitted connector frame +X right, +Y up, +Z forward (-Z); mm",semantics:"independent_parent_socket_and_child_plug",offsets_mm:Object.fromEntries(Object.entries(confirmedAttachment()).map(([k,v])=>[k,{...v}]))}};
}
function assemblyAttachmentFit(){
 const owners=Object.fromEntries(Object.keys(PART_POINTS).map(s=>[s,Object.fromEntries(Object.entries(confirmedAttachment(s,selected[s])).map(([k,v])=>[k,{...v}]))]));
 if(!PART_POINTS[slot].includes(attachmentFocus))attachmentFocus=PART_POINTS[slot][0];
 const draft={...partAttachmentDraft()[attachmentFocus]};
 return {attachment_points:{format:"SERA_ASSEMBLY_ATTACHMENTS_V4",version:4,owner_slot:slot,owner_variant:selected[slot],owner_offsets_mm:owners,focus:attachmentFocus,show_markers:attachmentMarkers,preview_mode:"confirmed",draft_offset_mm:draft,draft_offsets_mm:symmetricPending()?Object.fromEntries(["arms_l","arms_r"].map(k=>[k,{...partAttachmentDraft()[k]}])):{[attachmentFocus]:draft},confirmed_revision:attachmentRevision}};
}
function refreshAttachmentPanel(){
 const panel=$("torsoAttachmentPoints");if(!panel)return;
 panel.hidden=false;
 const allowed=PART_POINTS[slot],picker=$("attachmentTarget");
 if(!allowed.includes(attachmentFocus))attachmentFocus=allowed[0];
 const key=allowed.join("|");
 if(picker.dataset.keys!==key){picker.replaceChildren();for(const k of allowed)picker.add(new Option(ATTACHMENT_LABELS[k],k));picker.dataset.keys=key;}
 picker.value=attachmentFocus;
 const point=worldOffset(attachmentFocus,partAttachmentDraft()[attachmentFocus]),worldReady=!!point;
 for(const axis of apAxes){const slide=$("attachment_"+axis),number=$("attachment_"+axis+"Number");slide.disabled=number.disabled=!worldReady;if(document.activeElement!==slide)slide.value=worldReady?Math.round(point[axis]):0;if(document.activeElement!==number)number.value=worldReady?Math.round(point[axis]):"";}
 $("attachmentMarkers").checked=attachmentMarkers;
 const saved=worldOffset(attachmentFocus,confirmedAttachment()[attachmentFocus]),dirty=attachmentEditPoints().some(k=>attachmentDirty(k));
 const mirror=$("attachmentMirror");mirror.hidden=!canMirrorShoulder();mirror.disabled=!worldReady||!validWorldFrame(oppositeShoulder(attachmentFocus));mirror.textContent=canMirrorShoulder()?((slot==="torso"?"胴体側肩":"腕側付け根")+"："+(attachmentFocus==="arms_l"?"左 → 右":"右 → 左")+" 対称化"):"左右対称化";
 $("attachmentConfirm").textContent=symmetricPending()?"左右の接続点を確定":"接続点を確定";
 $("attachmentCancel").textContent=symmetricPending()?"左右の未確定変更を取消":"未確定変更を取消";
 $("attachmentConfirm").disabled=!dirty||!worldReady||(symmetricPending()&&!validWorldFrame(oppositeShoulder(attachmentFocus)));
 $("attachmentCancel").disabled=!dirty;
 $("attachmentCommitState").textContent=(dirty?(symmetricPending()?"左右対称の未確定変更あり":"未確定の変更あり"):attachmentAppliedRevision===attachmentRevision?"確定値を装着中":Number.isFinite(attachmentReport[attachmentFocus]?.error_mm)&&attachmentReport[attachmentFocus].error_mm>0.5?"確定済み・接続誤差あり":"確定済み・3D反映待ち")+(saved?" ｜ 確定ワールド移動量 X "+Math.round(saved.x)+" / Y "+Math.round(saved.y)+" / Z "+Math.round(saved.z)+" mm":" ｜ ワールド座標取得待ち")+(attachmentWorldNotice?" ｜ "+attachmentWorldNotice:"");
 const report=attachmentReport[attachmentFocus];
 const coord=v=>v?"X "+v.x+" / Y "+v.y+" / Z "+v.z+" mm":"未取得";
 $("attachmentReference").textContent="ワールド確定点: "+coord(report?.reference_mm)+" ｜ 編集点: "+coord(report?.position_mm);
 $("attachmentError").textContent=Number.isFinite(report?.error_mm)?("装着誤差 "+report.error_mm.toFixed(2)+" mm ｜ "+({model_socket:"モデル原点",native_mount_v1:"本編共通装着基準",katana_drawn_v1:"刀：右手・抜刀",katana_sheathed_v1:"刀：左前腕・納刀"}[report.source_kind]??"標準装着基準（暫定）")+" ｜ 受側 "+coord(report.socket_mm)+" / パーツ側 "+coord(report.plug_mm)):"接続点の照合未取得";
}
function scheduleAttachmentPreview(){
 // Coalesce touch events to one update per animation frame, without re-equipping.
 if(attachmentTimer)return;
 attachmentTimer=requestAnimationFrame(()=>{
  attachmentTimer=0;
  if(activeTab!=="rig")return;
  const bridge=window.SERA_INTAKE_RENDER;
  if(!bridge?.updateAttachments)return;
  bridge.updateAttachments(assemblyAttachmentFit().attachment_points,selected,r24MotionGeneration);
 });
}
function initAttachmentPanel(rigPanel){
 const panel=document.createElement("section");panel.id="torsoAttachmentPoints";panel.hidden=true;
 const title=document.createElement("div");title.className="subhead";title.textContent="アタッチポイント";
 const help=document.createElement("p");help.className="helper";help.textContent="編集中は現在の装着位置を保持し、マーカーだけ移動します。「接続点を確定」で選択点の値を適用し、双方の接続点を合わせて再装着します。操作軸はゲームのワールドXYZ（カメラ・モデル回転非依存）、表示値は各接続点の基準からのワールド移動量mmです。左右対称化はワールド原点のX=0を中心に絶対座標を反転。登録・共有は既存AP V4の確定ローカル値へ変換します。";
 const picker=document.createElement("select");picker.id="attachmentTarget";picker.setAttribute("aria-label","調整する接続点");for(const [key,label] of Object.entries(ATTACHMENT_LABELS))picker.add(new Option(label,key));
 picker.addEventListener("change",()=>{attachmentFocus=picker.value;refreshAttachmentPanel();scheduleAttachmentPreview();});
 const markLabel=document.createElement("label"),mark=document.createElement("input");mark.type="checkbox";mark.id="attachmentMarkers";mark.checked=true;markLabel.append(mark," 接続点を3D表示");
 mark.addEventListener("change",()=>{attachmentMarkers=mark.checked;scheduleAttachmentPreview()});
 const coords=document.createElement("p");coords.id="attachmentReference";coords.className="helper";
 const state=document.createElement("p");state.id="attachmentCommitState";state.className="helper";state.setAttribute("aria-live","polite");
 const error=document.createElement("p");error.id="attachmentError";error.className="helper";
 const freeze=document.createElement("button");freeze.type="button";freeze.textContent="Tポーズで接続確認";freeze.onclick=()=>{r24MotionClip="T_POSE";r24MotionPhase=0;r24MotionPlaying=false;const motion=document.querySelector("#r24MotionField select");if(motion){motion.value="T_POSE";motion.dispatchEvent(new Event("change"));}else renderActivePreview();};
 panel.append(title,help,picker,markLabel,freeze,coords,error,state);
 for(const [axis,label] of [["x","World 左右 X"],["y","World 上下 Y"],["z","World 前後 Z"]]){
  const row=document.createElement("div");row.className="field";
  const labelNode=document.createElement("label");labelNode.htmlFor="attachment_"+axis;labelNode.textContent=label;
  const slide=document.createElement("input");slide.type="range";slide.id="attachment_"+axis;slide.min=-Math.ceil(Math.sqrt(3)*ATTACHMENT_LIMIT);slide.max=Math.ceil(Math.sqrt(3)*ATTACHMENT_LIMIT);slide.step=1;
  const number=document.createElement("input");number.type="number";number.id=slide.id+"Number";number.className="ratioNumber";number.min=slide.min;number.max=slide.max;number.step=1;number.setAttribute("aria-label",label+" mm");
  const change=value=>{if(!Number.isFinite(value))return;const n=clamp(Math.round(value),Number(slide.min),Number(slide.max));if(setWorldAxis(axis,n)){slide.value=number.value=n;scheduleAttachmentPreview();}else{const w=worldOffset(attachmentFocus,partAttachmentDraft()[attachmentFocus]);slide.value=number.value=w?Math.round(w[axis]):0;}refreshAttachmentPanel();};
  slide.addEventListener("input",()=>change(Number(slide.value)));
  number.addEventListener("input",()=>{if(number.value!==""&&Number.isFinite(Number(number.value))&&Number(number.value)>=Number(slide.min)&&Number(number.value)<=Number(slide.max)){const n=Math.round(Number(number.value));if(setWorldAxis(axis,n)){slide.value=n;scheduleAttachmentPreview();}refreshAttachmentPanel();}});
  number.addEventListener("change",()=>{if(number.value===""){const w=worldOffset(attachmentFocus,partAttachmentDraft()[attachmentFocus]);number.value=w?Math.round(w[axis]):"";return}change(Number(number.value))});
  row.append(labelNode,slide,number);panel.append(row);
 }
 const buttons=document.createElement("div");buttons.style.cssText="display:flex;gap:6px;flex-wrap:wrap;margin:6px 0";
 const confirm=document.createElement("button");confirm.type="button";confirm.id="attachmentConfirm";confirm.className="attachmentConfirmPrimary";confirm.textContent="接続点を確定";confirm.addEventListener("click",confirmAttachment);
 const cancel=document.createElement("button");cancel.type="button";cancel.id="attachmentCancel";cancel.textContent="未確定変更を取消";cancel.addEventListener("click",cancelAttachmentDraft);
 const one=document.createElement("button");one.type="button";one.textContent="選択点を0に戻す";one.addEventListener("click",()=>{const previous=partAttachmentDraft()[attachmentFocus];partAttachmentDraft()[attachmentFocus]={x:0,y:0,z:0};if(!syncShoulderDraft())partAttachmentDraft()[attachmentFocus]=previous;refreshAttachmentPanel();scheduleAttachmentPreview()});
 const all=document.createElement("button");all.type="button";all.textContent="全接続点を0に戻す（未確定）";all.addEventListener("click",()=>{symmetricDraftPairs.delete(shoulderPairKey());for(const key of PART_POINTS[slot])partAttachmentDraft()[key]={x:0,y:0,z:0};refreshAttachmentPanel();scheduleAttachmentPreview()});
 const mirror=document.createElement("button");mirror.type="button";mirror.id="attachmentMirror";mirror.hidden=true;mirror.style.cssText="flex:1 1 100%;min-height:44px";mirror.textContent="左右対称化";mirror.addEventListener("click",mirrorShoulderDraft);
 buttons.append(mirror,confirm,cancel,one,all);panel.append(buttons);rigPanel.prepend(panel);
 window.addEventListener("sera-attachment-points",e=>{if(e.detail.owner_slot!==slot||e.detail.owner_variant!==selected[slot]||e.detail.generation!==r24MotionGeneration)return;if(e.detail.confirmed_revision!==attachmentRevision)return;attachmentReport=e.detail.points||{};commonConnectorReport=e.detail.common_connectors||{};refreshPartContext();const point=attachmentReport[attachmentFocus];attachmentAppliedRevision=Number.isFinite(point?.error_mm)&&point.error_mm<=0.5?e.detail.confirmed_revision:-1;refreshAttachmentPanel()});
}

let radarNear="", thumbnailCache={}, imageCache=new Map(), hiddenVariants=new Set();
let statsTicket=0, captureQueue=Promise.resolve();
const clamp=(x,a,b)=>Math.max(a,Math.min(b,x));
const profile=(s,set)=>DB.profiles[s][set]||DB.profiles[s].A;
const metric=(key,base)=>key==="defense"?((base*100).toFixed(2)+"%"):typeof base==="number"?Number(base.toFixed(4)).toString():String(base);
const percentValue=(key,index)=>{const id=key+(index==null?"":"."+index);return Object.prototype.hasOwnProperty.call(statPct,id)?statPct[id]:100;};
function getDraft(){
 const base=profile(slot,"A"),result={};
 for(const key of Object.keys(base)){
  if(typeof base[key]==="number")result[key]=base[key]===0?(zeroStats[key]??0):base[key]*percentValue(key)/100;
  else if(Array.isArray(base[key]))result[key]=base[key].map((v,i)=>v===0?(zeroStats[key+"."+i]??0):v*percentValue(key,i)/100);
  else if(typeof base[key]==="string"||typeof base[key]==="boolean")result[key]=customClassifications[key]??base[key];
 }
 return result;
}
function weightClass(pct){return pct<=70?"light":pct>=140?"heavy":"medium"}
function effectiveWeight(){
 const weights=Object.keys(DB.shares);let mass=0;
 for(const s of weights){if(s==="weapon_l"&&selected.weapon_r==="K")continue;const w=s===slot?getDraft().weight_pct:profile(s,selected[s]).weight_pct||100;mass+=(DB.shares[s]||0)*w}
 return mass;
}
const zeroOffset=()=>({x:0,y:0,z:0});
const r24DefaultShoulder=()=>({... (DB.parts.torso?.C?.model_fit?.shoulder??{x:100,y:0,z:-44})});
const r24DefaultWaist=()=>({... (DB.parts.torso?.C?.model_fit?.waist??{x:0,y:4,z:34})});
const bstDefaultOffset=()=>({... (DB.parts.booster?.C?.model_fit?.offset??{x:0,y:156,z:68})});
const bstDefaultSize=()=>DB.parts.booster?.C?.model_fit?.size??172;
// Registered connection offsets are immutable preview baselines; only attachment points are editable.
const isF1=()=>slot==="arms"&&selected.arms==="C";
const isBst=()=>slot==="booster"&&selected.booster==="C";
function bstFit(){return {booster_size_percent:partSizeState("booster","C").size*100,booster_offset_mm:bstDefaultOffset()};}
let r24MotionClip="",r24MotionPhase=0,r24MotionPlaying=false,r24MotionLoop=true,r24MotionSpeed=1,r24MotionGeneration=0,moveDirection=0,moveSweep=false;
function syncMotionVisibility(){window.SERA_INTAKE_RENDER?.motionVisible(activeTab==="rig"&&!document.hidden);}
const isR24=()=>slot==="torso"&&selected.torso==="C";
function r24Fit(){return {...bstFit(),assembly_sizes:assemblySizes(),f1_size:partSizeState("arms","C").size,...assemblyAttachmentFit(),r24_size_percent:partSizeState("torso","C").size*100,neck_depth_percent:DB.parts.torso?.C?.model_fit?.neck??120,shoulder_offset_mm:r24DefaultShoulder(),waist_offset_mm:r24DefaultWaist()};}
function activePreviewMode(){return activeTab==="rig"?"body":"icon";}
function renderActivePreview(){
 if(activeTab!=="rig"&&activeTab!=="icon")return Promise.resolve();
 if(activeTab==="rig"){attachmentReport={};attachmentAppliedRevision=-1;refreshAttachmentPanel();}
 return window.SERA_INTAKE_RENDER?.render(activePreviewMode(),selected,
   sizeMultiplier(),keepAspect,slot,{...r24Fit(),r24_motion_clip:r24MotionClip,r24_motion_phase:r24MotionPhase,
    r24_motion_playing:r24MotionPlaying,r24_motion_loop:r24MotionLoop,r24_motion_speed:r24MotionSpeed,
    r24_motion_generation:++r24MotionGeneration,move_direction_deg:moveDirection,move_sweep:moveSweep,move_speed:Number(profile("legs",selected.legs).run_speed)||1}).catch(console.warn) ?? Promise.resolve();
}
function withStagedPreview(operation){
 const panel=$("intake-viewer-card");
 const work=captureQueue.catch(()=>{}).then(async()=>{
  const needed=panel.hidden;
  if(needed){panel.hidden=false;panel.classList.add("capture-staging");}
  try{return await operation()}
  finally{
   panel.classList.remove("capture-staging");
   if(activeTab!=="rig"&&activeTab!=="icon")panel.hidden=true;
   else{panel.hidden=false;await renderActivePreview();}
  }
 });
 captureQueue=work.catch(()=>{});
 return work;
}
async function updateStatsPreview(){
 const photo=$("statsPartPreview");
 if(!photo||!window.SERA_INTAKE_RENDER?.snapshot)return;
 const ticket=++statsTicket;
 photo.alt="読み込み中："+SLOT_NAMES[slot]+" / "+selected[slot];
 try{
  await withStagedPreview(async()=>{
   await window.SERA_INTAKE_RENDER.render("icon",selected,sizeMultiplier(),keepAspect,slot,r24Fit());
   const image=await window.SERA_INTAKE_RENDER.snapshot();
   if(ticket===statsTicket&&activeTab==="stats"){
    photo.src=image;
    photo.alt=SLOT_NAMES[slot]+" "+selected[slot]+" 単体プレビュー";
   }
  });
 }catch(e){photo.alt="単体プレビューを取得できません";console.warn(e);}
}
function setTab(name){
 if(!["setup","rig","icon","stats","materials","analysis","output","batch"].includes(name))return;
 activeTab=name;
 if(name==="icon")restorePartCamera();
 document.body.dataset.intakeTab=name;
 refreshPartContext();
 document.body.classList.toggle("intake-rig-workspace",name==="rig");
 document.querySelectorAll("[data-section]").forEach(n=>n.hidden=n.dataset.section!==name);
 document.querySelectorAll("#intakeTabs [data-nav]").forEach(n=>{const current=n.dataset.nav===name;n.classList.toggle("active",current);if(current)n.setAttribute("aria-current","page");else n.removeAttribute("aria-current");});
 if(name!=="rig")window.scrollTo(0,0);
 $("intake-controls").hidden=name!=="icon";
 $("intake-picker").hidden=name!=="rig";
 $("intake-viewer-card").hidden=name!=="rig"&&name!=="icon";
 $("downloadPng").hidden=name!=="icon";
 if($("iris"))$("iris").hidden=name!=="icon";
 $("rigHint").textContent="他部位はそれぞれの基準モデルを初期表示します。英数字は制作時のモデル識別子であり、一括装備セットではありません。";
 window.SERA_INTAKE_ACTIVE_SLOT=slot;
 syncMotionVisibility();refreshAttachmentPanel();
 if(name==="rig"||name==="icon")renderActivePreview();
 if(name==="stats")updateStatsPreview();
 if(name==="analysis"){drawCharts();warmComparisonThumbnails();}
 if(name==="output")updateOutput();
 if(name==="batch")renderBatch();
}
function partSizeState(s,v,live=true){
 const special=v==="C"&&["torso","arms","booster"].includes(s);
 const current=live&&s===slot&&v===selected[s],saved=live?partDrafts.get(s+"/"+v):null;
 const base=s==="torso"&&v==="C"?(DB.parts.torso?.C?.model_fit?.size??105)-100:s==="booster"&&v==="C"?bstDefaultSize()-100:s==="arms"&&v==="C"?(DB.parts.arms?.C?.model_fit?.size??120)-100:0;
 const delta=current?scaleDelta:(saved?.size??base);
 const size=s==="torso"&&v==="C"?(100+delta)/100:delta>=0?1+delta/100:1/(1-delta/100);
 return {size,keep_aspect:special?true:(current?keepAspect:saved?.aspect??true)};
}
function assemblySizes(selection=selected,live=true){return Object.fromEntries(Object.entries(selection).map(([s,v])=>[s,{variant:v,...partSizeState(s,v,live)}]));}
function sizeMultiplier(){return partSizeState(slot,selected[slot]).size;}
function renderSize(){
 for(const id of ["sizeDelta","sizeNumber"]){$(id).min=isR24()?0:-300;$(id).max=isR24()?100:300;}
 $("sizeAspect").disabled=isR24()||isBst()||isF1();if(isBst()||isF1())keepAspect=true;
 $("sizeDelta").setAttribute("aria-label",isR24()?"R24-M1基準の胴体サイズ差分":"大きさ差分");
 
 if($("r24MotionField"))$("r24MotionField").hidden=false;
 syncMotionVisibility();
 
 $("sizeDelta").value=scaleDelta;$("sizeNumber").value=scaleDelta;
 $("sizeEffective").textContent=(sizeMultiplier()*100).toFixed(1)+"%";
 $("sizeAspect").checked=keepAspect;
 refreshAttachmentPanel();
 if(activeTab==="rig"||activeTab==="icon")renderActivePreview();
  if(activeTab==="stats")updateStatsPreview();
}
function numericRow(key,base,index=null){
 const id=key+(index==null?"":"."+index), val=percentValue(key,index),number=base*val/100;
 const box=document.createElement("div");box.className="statrow";
 const name=document.createElement("span");name.textContent=(STAT_NAMES[key]||key)+(index!=null?" "+(index+1)+"段目":"");
 if(base===0){box.classList.add("zeroStat");const input=document.createElement("input");input.type="number";input.min="0";input.step="any";input.value=zeroStats[id]??0;input.setAttribute("aria-label",name.textContent+" 絶対値");input.addEventListener("change",()=>{const n=Number(input.value);if(input.value!==""&&Number.isFinite(n)&&n>=0)zeroStats[id]=n;input.value=zeroStats[id]??0;updateWeight()});box.append(name,input,document.createTextNode("絶対値（A=0）"));return box;}
 const slide=document.createElement("input");slide.type="range";slide.min=0;slide.max=400;slide.step=1;slide.value=val;
 const numberInput=document.createElement("input");numberInput.type="number";numberInput.min=0;numberInput.max=400;numberInput.step=1;numberInput.value=val;numberInput.className="ratioNumber";numberInput.setAttribute("aria-label",name.textContent+" A比 %");numberInput.title="標準Aに対する割合（%）";
 const absolute=document.createElement("output");absolute.textContent=metric(key,number);
 function sync(e){const n=clamp(Number(e.target.value)||0,0,400);statPct[id]=n;slide.value=n;numberInput.value=n;absolute.textContent=metric(key,base*n/100);updateWeight();if(activeTab==="analysis")drawCharts();}
 slide.addEventListener("input",sync);numberInput.addEventListener("input",sync);
 box.append(name,slide,numberInput,absolute);return box;
}
function classifyRow(key,base){
 const box=document.createElement("div");box.className="statrow classrow";
 const name=document.createElement("span");name.textContent=STAT_NAMES[key]||key;box.append(name);
 const select=document.createElement("select");
 const current=customClassifications[key]??base;
 const options=Array.from(new Set(Object.values(DB.profiles[slot]).map(o=>o[key]).filter(x=>x!==undefined).concat([base])));
 options.forEach(option=>{const e=document.createElement("option");e.value=String(option);e.textContent=String(option);select.append(e)});
 const customOpt=document.createElement("option");customOpt.value="__other__";customOpt.textContent="新しい分類（要相談）";select.append(customOpt);
 const custom=document.createElement("input");custom.type="text";custom.placeholder="新規分類名（ChatGPTと要相談）";custom.hidden=true;custom.className="wide";
 if(options.some(o=>String(o)===String(current)))select.value=String(current);else{select.value="__other__";custom.hidden=false;custom.value=String(current)}
 select.addEventListener("change",()=>{custom.hidden=select.value!=="__other__";customClassifications[key]=select.value==="__other__"?custom.value:(typeof base==="boolean"?select.value==="true":select.value)});
 custom.addEventListener("input",()=>{customClassifications[key]=custom.value});
 box.append(select,custom);return box;
}
function renderStats(){
 const root=$("statRows");root.replaceChildren();
 const base=DB.profiles[slot].A;
 $("statSlot").textContent=SLOT_NAMES[slot];
 for(const key of STAT_KEYS){
  const value=base[key];
  if(value===undefined){const div=document.createElement("div");div.className="statrow disabled";div.textContent=(STAT_NAMES[key]||key)+"　— 対象外";root.append(div);continue}
  if(typeof value==="number")root.append(numericRow(key,value));
  else if(Array.isArray(value))value.forEach((v,i)=>root.append(numericRow(key,v,i)));
  else root.append(classifyRow(key,value));
 }
 updateWeight();
}
function updateWeight(){
 const draft=getDraft(),weight=Number(draft.weight_pct||100),total=effectiveWeight();
 $("massStatus").textContent="部位 "+weight.toFixed(1)+"% ["+weightClass(weight)+"] ／ 全身 "+total.toFixed(1)+"% ["+weightClass(total)+"]";
}
function renderMaterials(){
 const root=$("materialRows");root.replaceChildren();
 materialEntries.forEach((entry,i)=>{
  const row=document.createElement("div");row.className="materialRow";
  const sel=document.createElement("select");materials.forEach(([id,name])=>{const o=document.createElement("option");o.value=id;o.textContent=name;sel.append(o)});sel.value=entry.id;sel.addEventListener("change",()=>entry.id=sel.value);
  const num=document.createElement("input");num.type="number";num.min=0;num.max=9999;num.value=entry.count;num.addEventListener("input",()=>entry.count=clamp(Math.round(Number(num.value)||0),0,9999));
  const del=document.createElement("button");del.textContent="削除";del.addEventListener("click",()=>{materialEntries.splice(i,1);renderMaterials()});
  row.append(sel,num,del);root.append(row);
 });
}
function chartCanvas(id,fn){
 const can=$(id),width=Math.min(630,Math.max(180,can.parentElement.clientWidth-30));can.width=width*2;can.height=width*2;can.style.width=width+"px";can.style.height=width+"px";const c=can.getContext("2d");c.scale(2,2);fn(c,width);
}
function drawRadar(){
 const base=DB.profiles[slot].A,draft=getDraft();
 const keys=Object.keys(base).filter(k=>typeof base[k]==="number"&&k!=="weight_pct"&&base[k]!==0).slice(0,8);if(keys.length<3){$("nearest").textContent="比較可能な3項目以上の数値が必要です";return}
 let nearest="",score=Infinity;
 for(const [variant,spec] of Object.entries(DB.profiles[slot])){let loss=0;for(const key of keys){const ratio=(draft[key]||0)/(base[key]||1),other=(spec[key]||0)/(base[key]||1);loss+=(ratio-other)**2;}if(loss<score){nearest=variant;score=loss}}
 radarNear=nearest;$("nearest").textContent="最も近い既存パーツ："+SLOT_NAMES[slot]+" "+nearest+"　（性能形状距離 "+Math.sqrt(score).toFixed(3)+"）";
 const image=$("nearestThumb");image.src=thumbnailCache[slot+nearest]||"";image.alt=SLOT_NAMES[slot]+nearest+" 3Dサムネイル";
 chartCanvas("radar", (c,w)=>{
  const cx=w/2,cy=w/2,r=w*.30,n=keys.length; c.fillStyle="#132532";c.fillRect(0,0,w,w);
  for(let ring=1;ring<=4;ring++){c.strokeStyle="#365265";c.beginPath();for(let i=0;i<n;i++){const a=-Math.PI/2+i*2*Math.PI/n;const x=cx+Math.cos(a)*r*ring/4,y=cy+Math.sin(a)*r*ring/4;if(!i)c.moveTo(x,y);else c.lineTo(x,y)}c.closePath();c.stroke()}
  function polygon(spec,color,fill){c.beginPath();keys.forEach((key,i)=>{const a=-Math.PI/2+i*2*Math.PI/n,v=clamp((spec[key]||0)/(base[key]||1),0,2)/2;const x=cx+Math.cos(a)*r*v,y=cy+Math.sin(a)*r*v;if(!i)c.moveTo(x,y);else c.lineTo(x,y)});c.closePath();c.fillStyle=fill;c.fill();c.strokeStyle=color;c.lineWidth=2;c.stroke()}
  polygon(DB.profiles[slot][nearest],"#7999aa","rgba(121,153,170,.10)");polygon(draft,"#92dbef","rgba(93,193,216,.18)");
  keys.forEach((key,i)=>{const a=-Math.PI/2+i*2*Math.PI/n;c.fillStyle="#cfdee4";c.font="11px sans-serif";c.textAlign="center";c.fillText((STAT_NAMES[key]||key).slice(0,8),cx+Math.cos(a)*r*1.17,cy+Math.sin(a)*r*1.17+4)});
 });
}
function drawDistribution(){
 const bx=$("distX").value,by=$("distY").value;
 const base=DB.profiles[slot].A,draft=getDraft();if(!bx||!by)return;
 const xTitle=STAT_NAMES[bx]||bx,yTitle=STAT_NAMES[by]||by;
 $("distXAxisTitle").textContent="横軸 X → "+xTitle+"（右ほど高い）";
 $("distYAxisTitle").textContent="縦軸 Y ↑ "+yTitle+"（上ほど高い）";
 chartCanvas("distribution",(c,w)=>{
  c.fillStyle="#132532";c.fillRect(0,0,w,w);
  const side=w*.68,left=w*.20,top=w*.13,bottom=top+side;
  c.strokeStyle="#385769";c.lineWidth=1;
  for(let i=0;i<=4;i++){
   const t=side*i/4;
   c.beginPath();c.moveTo(left+t,top);c.lineTo(left+t,bottom);
   c.moveTo(left,top+t);c.lineTo(left+side,top+t);c.stroke();
  }
  c.strokeStyle="#94bacb";c.lineWidth=2;c.strokeRect(left,top,side,side);
  const query=$("distSearch").value.trim().toLowerCase();
  const points=Object.entries(DB.profiles[slot]).map(([key,p])=>({key,p})).filter(x=>(showAll||x.key===selected[slot])&&!hiddenVariants.has(slot+x.key)&&(!query||(labels[slot]?.[x.key]||x.key).toLowerCase().includes(query)));
  points.push({key:"NEW",p:draft});
  const pos=(v,key)=>clamp(Number(v||0)/Number(base[key]||1)*.36,0,1)*side;
  for(const {key,p} of points){
   const x=left+pos(p[bx],bx),y=bottom-pos(p[by],by);
   c.fillStyle=key==="NEW"?"#b0ecf7":"#7398aa";
   const pic=key==="NEW"?null:imageCache.get(slot+key);
   if(pic&&pic.complete&&pic.naturalWidth){
    c.drawImage(pic,x-16,y-16,32,32);c.strokeStyle="#80b2c4";c.strokeRect(x-16,y-16,32,32);
   }else{c.beginPath();c.arc(x,y,key==="NEW"?8:6,0,Math.PI*2);c.fill()}
   c.font="12px sans-serif";c.textAlign="left";c.fillText(key,x+18,y-13);
  }
  // Axis names are placed beside their respective axes, not stacked at top.
  c.fillStyle="#dceaf0";c.font="bold "+Math.max(12,Math.round(w*.023))+"px sans-serif";
  c.textAlign="center";
  c.fillText("X → "+xTitle+" ／ 右ほど高い",left+side*.5,bottom+w*.10,w*.86);
  c.save();c.translate(left-w*.13,top+side*.5);c.rotate(-Math.PI/2);
  c.fillText("Y ↑ "+yTitle+" ／ 上ほど高い",0,0,w*.86);c.restore();
 });
}
function renderDistributionLegend(){
 const root=$("distLegend");root.replaceChildren();
 for(const value of Object.keys(DB.profiles[slot])){
  const name=labels[slot]?.[value]||SLOT_NAMES[slot]+" "+value;
  if($("distSearch").value.trim()&&!name.toLowerCase().includes($("distSearch").value.trim().toLowerCase()))continue;
  const row=document.createElement("label");row.className="distLegendRow";
  const show=document.createElement("input");show.type="checkbox";show.checked=!hiddenVariants.has(slot+value);
  show.addEventListener("change",()=>{if(show.checked)hiddenVariants.delete(slot+value);else hiddenVariants.add(slot+value);drawDistribution()});
  const img=document.createElement("img");img.width=40;img.height=40;img.alt=name;img.src=thumbnailCache[slot+value]||"";
  const txt=document.createElement("span");txt.textContent=name;row.append(show,img,txt);root.append(row);
 }
}
function drawCharts(){renderDistributionLegend();drawRadar();drawDistribution()}
async function warmComparisonThumbnails(){
 if(!window.SERA_INTAKE_RENDER?.snapshot)return;
 const targetSlot=slot,saved={...selected};
 try{await withStagedPreview(async()=>{
  for(const variant of Object.keys(DB.profiles[targetSlot])){
   const key=targetSlot+variant;
   if(thumbnailCache[key])continue;
   await window.SERA_INTAKE_RENDER.render("icon",{...saved,[targetSlot]:variant},1,true,targetSlot);
   thumbnailCache[key]=await window.SERA_INTAKE_RENDER.snapshot();
   const image=new Image();image.src=thumbnailCache[key];
   image.onload=()=>{if(activeTab==="analysis"&&slot===targetSlot)drawDistribution()};
   imageCache.set(key,image);
  }
 });if(activeTab==="analysis"&&slot===targetSlot)drawCharts();
 }catch(e){console.warn("Comparison thumbnails:",e);}
}
function activePart(){return DB.parts[slot][selected[slot]];}
window.SERA_INTAKE_CONTEXT=()=>({slot,variant:selected[slot],part:activePart(),iconCamera:activeTab==="icon"?null:partDrafts.get(slot+"/"+selected[slot])?.iconCamera,fit:{...(slot==="torso"||isBst()?r24Fit():{}),...attachmentFit()}});
function restorePartCamera(){
 const saved=partDrafts.get(slot+"/"+selected[slot]);
 if($("showFrame"))$("showFrame").checked=saved?.iconFrame??true;
 window.SERA_INTAKE_RENDER?.restoreCamera?.(saved?.iconCamera,true);
}
function rememberDraft(){
 const previous=partDrafts.get(slot+"/"+selected[slot]);
 const iconCamera=activeTab==="icon"?window.SERA_INTAKE_RENDER?.camera?.():previous?.iconCamera;
 const iconFrame=activeTab==="icon"?$("showFrame")?.checked:previous?.iconFrame;
 partDrafts.set(slot+"/"+selected[slot],{iconCamera,iconFrame,name:$("equipName").value,id:$("blueprint").value,stats:{...statPct},zeroStats:{...zeroStats},classes:{...customClassifications},recipe:materialEntries.map(x=>({...x})),effect:$("specialEffect").value,size:scaleDelta,aspect:keepAspect});
}
function resetDraftForPart(){
 const part=activePart(),base=profile(slot,"A"),value=profile(slot,selected[slot]);
 $("blueprint").value=part.blueprint_id;$("equipName").value=part.name;
 statPct={};zeroStats={};customClassifications={};materialEntries=[{id:"scrap_low",count:0}];
 $("specialEffect").value="";scaleDelta=isR24()?(DB.parts.torso?.C?.model_fit?.size??105)-100:isBst()?bstDefaultSize()-100:isF1()?(DB.parts.arms?.C?.model_fit?.size??120)-100:0;keepAspect=true;
 for(const [key,x] of Object.entries(base)){
  const y=value[key];
  if(typeof x==="number"&&typeof y==="number"){if(x!==0)statPct[key]=y/x*100;else zeroStats[key]=y;}
  else if(Array.isArray(x)&&Array.isArray(y))x.forEach((v,i)=>{if(typeof y[i]==="number"){if(v!==0)statPct[key+"."+i]=y[i]/v*100;else zeroStats[key+"."+i]=y[i];}});
  else if(typeof x==="string"||typeof x==="boolean")customClassifications[key]=y??x;
 }
 const key=slot+"/"+selected[slot];
 if(!batchBaselines.has(key)){const baseline=buildOutputData(false);if(baseline.model.attachment_points)baseline.model.attachment_points.offsets_mm=registeredAttachment(slot,selected[slot]);batchBaselines.set(key,baseline);}
 const saved=partDrafts.get(key);
 if(saved){$("equipName").value=saved.name;$("blueprint").value=saved.id;statPct={...saved.stats};zeroStats={...saved.zeroStats};customClassifications={...saved.classes};materialEntries=saved.recipe.map(x=>({...x}));$("specialEffect").value=saved.effect;scaleDelta=saved.size;keepAspect=saved.aspect;}
 if(!saved)applyQueuedStats(slot,selected[slot]);if(activeTab==="icon")restorePartCamera();renderStats();renderMaterials();renderSize();
 window.SERA_INTAKE_RENDER?.refreshPreset?.();
 refreshPartContext();
}
function buildOutputData(includeRender=true){
 const source=activePart();
 const data={format:"SERA_EQUIPMENT_INTAKE_V1",version:1,
  handoff:{format:"SERA_EQUIPMENT_CHAT_HANDOFF_V1",repository:"https://github.com/shejklgaia-png/-",branch:"main",
   instruction:"この設定をSERAのGitHub mainにある正本モデルへ適用してください。モデルの出典/ハッシュを確認してからLABO製作、倉庫、NEXUS、セーブ、戦闘性能、アイコンとテストまで実装します。未承認の特殊効果や分類値は勝手に追加せず相談してください。",
   guide:"docs/SERA_EQUIPMENT_CROSS_CHAT_HANDOFF_ja.md",
   editor:"tools/equipment_intake/dist/SERA_Equipment_Intake_IRIS.html",
   live_preview:"https://shejklgaia-png.github.io/-/",
   background:{mode:"grid",solid:"#111e28",grid:"#55798A",grid_opacity:0.36,grid_divisions:8},
   ui_contract:"FULL BODY=NEXUS_pose+個別部位変更/サイズ、ICON=単体、STATS=単体小型+特殊効果、RECIPE=素材、ANALYSIS=X横/Y縦",
   model_ids_are_authoring_only:true,thumbnail_capture:"native_godot",capture_source:"scripts/sera_icon_background.gd"},
  source:{repository_path:source.path,sha256:source.sha256,base_commit:source.commit,
    repository_url:"https://github.com/shejklgaia-png/-",model_path:source.path,...(source.preview_glb_sha256?{preview_glb_sha256:source.preview_glb_sha256}:{}),...(source.native_scene_sha256?{native_scene_sha256:source.native_scene_sha256}:{}),...(source.runtime_mesh_sha256?{runtime_mesh_sha256:source.runtime_mesh_sha256,surface_transfer_sha256:source.surface_transfer_sha256}:{})},
  equipment:{candidate:!!source.candidate,blueprint_id:$("blueprint").value.trim(),name:$("equipName").value.trim(),slot,rig_set:selected[slot],rig_selection:{...selected}},
  model:{size_delta_percent:scaleDelta,effective_scale_percent:sizeMultiplier()*100,keep_aspect:keepAspect,...attachmentFit(),
    standard:isF1()?"F1 R31 bilateral native dimensions; shoulder mount; elbow 80+64 degrees":isR24()?"R24-M1 fit baseline 0.8125; uniform scale; standard depth 0.065":isBst()?"BST-S01 R03 native dimensions; Chest/BOOSTER_A mount":"Native Godot SeraRig / bind-pose A bounding-box normalization per equipped slot",...(isBst()?{...bstFit(),attachment_offset_convention:"Chest local +X, +Y up, +Z input forward (-Z); unscaled mm",rear_opening_role:"exhaust",lower_thruster_count:2,lower_thruster_aft_tilt_deg:20}:{}),...(isR24()?{preview_fit_percent:100+scaleDelta,neck_depth_percent:DB.parts.torso?.C?.model_fit?.neck??120,uniform_scale:0.8125*(100+scaleDelta)/100,neck_pivot_offset_from_rim:-0.065*(DB.parts.torso?.C?.model_fit?.neck??120)/100,shoulder_offset_mm:r24DefaultShoulder(),waist_offset_mm:r24DefaultWaist(),attachment_offset_convention:"rig axes: shoulder x outward per side; waist x +X; y up; z forward (-Z); unscaled mm; waist shifts torso/head/arms relative to lower body"}:{})},
  stats:{a_relative_percent:{...statPct},absolute:getDraft(),part_weight_class:weightClass(getDraft().weight_pct||100),
    whole_weight_pct:effectiveWeight(),whole_weight_class:weightClass(effectiveWeight()),unapproved_classifications:{...customClassifications}},
  recipe:materialEntries.filter(x=>x.count>0).map(x=>({...x})),
  special_effects:{description:$("specialEffect").value,approval_required:true,implementation_status:"PENDING_CHATGPT_DISCUSSION"},
  render_preset_text:includeRender?(window.SERA_INTAKE_RENDER?.refreshPreset?.()??$("presetText").value):null,review_required:true};
 return data;
}
function updateOutput(){
 const data=buildOutputData();
 const content="SERA_EQUIPMENT_INTAKE_V1\n"+JSON.stringify(data,null,2);$("exportText").value=content;return content;
}
async function copy(){
 const txt=updateOutput();try{await navigator.clipboard.writeText(txt);$("intakeMessage").textContent="コピーしました。ChatGPTへ貼り付けて送信してください。"}catch{if($("intakeReview"))$("intakeReview").open=true;$("exportText").focus();$("exportText").select();$("intakeMessage").textContent="手動で選択中のテキストをコピーしてください。"}
}
function renderPickers(){
 const root=$("partChoices");root.replaceChildren();
 for(const [key,opts] of Object.entries(choices)){
  const wrapper=document.createElement("div");wrapper.className="pickRow";
  const label=document.createElement("span");label.textContent=SLOT_NAMES[key];
  const picker=document.createElement("details");picker.className="pickDropdown";
  const summary=document.createElement("summary");
  summary.textContent=labels[key]?.[selected[key]]||key+" "+selected[key];
  picker.append(summary);
  const list=document.createElement("div");list.className="pickerMenu";
  for(const value of opts){
   const btn=document.createElement("button");btn.type="button";
   const img=document.createElement("img");img.alt=SLOT_NAMES[key]+" "+value;
   img.src=thumbnailCache[key+value]||"";img.width=40;img.height=40;
   const txt=document.createElement("span");txt.textContent=labels[key]?.[value]||key+" "+value;
   btn.append(img,txt);
   btn.addEventListener("click",async()=>{
    const changed=selected[key]!==value;if(changed&&key===slot)rememberDraft();selected[key]=value;picker.open=false;if(changed&&key===slot)resetDraftForPart();refreshPartContext();if(changed){attachmentReport={};refreshAttachmentPanel();}renderPickers();updateWeight();
    if(activeTab==="stats")updateStatsPreview();else await renderActivePreview();
   });
   list.append(btn);
  }
  picker.append(list);wrapper.append(label,picker);root.append(wrapper);
  picker.addEventListener("toggle",async()=>{
   if(!picker.open||activeTab!=="rig"||!window.SERA_INTAKE_RENDER?.snapshot)return;
   const saved={...selected};
   try{await withStagedPreview(async()=>{
    for(const value of opts){
     const id=key+value;if(thumbnailCache[id])continue;
     await window.SERA_INTAKE_RENDER.render("icon",{...saved,[key]:value},1,true,key);
     thumbnailCache[id]=await window.SERA_INTAKE_RENDER.snapshot();
     const image=[...list.querySelectorAll("button img")][opts.indexOf(value)];
     if(image)image.src=thumbnailCache[id];
    }
   });}catch(e){console.warn("Picker thumbnails:",e);}
  });
 }
}

const batchParts=Object.entries(DB.parts).flatMap(([s,vs])=>Object.entries(vs).filter(([,p])=>!p.candidate).map(([v,p])=>({s,v,p})));
const batchSelected=new Set();
let batchFilter="",batchStatus="";
const clone=v=>structuredClone(v);
const equal=(a,b)=>typeof a==="number"&&typeof b==="number"?Math.abs(a-b)<=1e-10*Math.max(1,Math.abs(a),Math.abs(b)):Array.isArray(a)&&Array.isArray(b)?a.length===b.length&&a.every((v,i)=>equal(v,b[i])):a&&b&&typeof a==="object"&&typeof b==="object"?Object.keys(a).length===Object.keys(b).length&&Object.keys(a).every(k=>Object.hasOwn(b,k)&&equal(a[k],b[k])):a===b;
function batchRecord(s,v,p){
 return {operation:"update_existing",equipment:{blueprint_id:p.blueprint_id,slot:s,rig_set:v},source:{repository_path:p.path,sha256:p.sha256,base_commit:p.commit,...Object.fromEntries(["preview_glb_sha256","native_scene_sha256","runtime_mesh_sha256","surface_transfer_sha256"].filter(k=>p[k]).map(k=>[k,p[k]]))},changes:{}};
}
function batchPut(record,path,before,after,extra={}){
 if(equal(before,after)){delete record.changes[path];return}
 record.changes[path]={before:clone(before),after:clone(after),...extra};
}
function batchStore(record){
 const id=record.equipment.blueprint_id;
 if(Object.keys(record.changes).length)batchQueue.set(id,record);else batchQueue.delete(id);
}
function stageCurrent(includeIcon=false,replaceRecipe=false,replaceEffect=false){
 const source=activePart(),key=slot+"/"+selected[slot];
 if(source.candidate||$("blueprint").value.trim()!==source.blueprint_id){batchStatus="既存パーツのIDを保持してください。新規登録は通常のEXPORTを使用します。";renderBatch();return false;}
 if(!$("equipName").value.trim()){batchStatus="装備名を入力してください。";renderBatch();return false;}
 const baseline=batchBaselines.get(key),now=buildOutputData(includeIcon);
 if(!baseline){batchStatus="初期設定が取得できません。";renderBatch();return false;}
 const record=batchQueue.get(source.blueprint_id)??batchRecord(slot,selected[slot],source);
 batchPut(record,"equipment.name",source.name,now.equipment.name);
 for(const [k,value] of Object.entries(now.stats.absolute)){
  const original=profile(slot,selected[slot])[k];
  if(original!==undefined)batchPut(record,"stats.absolute."+k,original,value,typeof original==="boolean"||typeof original==="string"?{approval_required:true}:{});
 }
 // Only edited fit values are included. Never export an untouched preview as a replacement.
 for(const [k,value] of Object.entries(now.model)){
  if(["standard","uniform_scale","neck_pivot_offset_from_rim","attachment_offset_convention","rear_opening_role","lower_thruster_count","lower_thruster_aft_tilt_deg"].includes(k))continue;
  if(k==="attachment_points"){
   for(const [point,offset] of Object.entries(value.offsets_mm))batchPut(record,"model.attachment_points.offsets_mm."+point,baseline.model.attachment_points.offsets_mm[point],offset,{reference:value.reference,units:value.units,axes:value.axes,owner_slot:value.owner_slot,owner_variant:value.owner_variant,format:value.format,semantics:value.semantics,...(value.frame_revision?{frame_revision:value.frame_revision}:{})});
  }else if(Object.hasOwn(baseline.model,k))batchPut(record,"model."+k,baseline.model[k],value,{before_kind:"editor_initial_value"});
 }
 // Existing recipe/effects are not supplied by the catalog. Empty initial values are not authoritative.
 if(now.recipe.length||replaceRecipe)record.changes.recipe={before:null,after:now.recipe,before_kind:"verify_main",operation:"replace_explicit"};
 else if(!record.changes.recipe||record.changes.recipe.after.length)delete record.changes.recipe;
 if(now.special_effects.description.trim()||replaceEffect)record.changes.special_effects={before:null,after:now.special_effects,before_kind:"verify_main",approval_required:true};
 else if(!record.changes.special_effects||record.changes.special_effects.after.description.trim())delete record.changes.special_effects;
 if(includeIcon&&now.render_preset_text)record.changes.render_preset_text={before:null,after:now.render_preset_text,before_kind:"verify_main",operation:"request_capture"};
 batchStore(record);rememberDraft();
 batchStatus=source.blueprint_id+"：変更 "+Object.keys(record.changes).length+"項目を反映しました。";
 renderBatch();return true;
}
function applyQueuedStats(s,v){
 const p=DB.parts[s][v],record=batchQueue.get(p.blueprint_id);if(!record)return;
 const base=profile(s,"A");
 for(const [path,change] of Object.entries(record.changes)){
  if(!path.startsWith("stats.absolute."))continue;
  const k=path.slice(15),x=base[k],y=change.after;
  if(typeof x==="number"){if(x===0)zeroStats[k]=y;else statPct[k]=y/x*100;}
  else if(Array.isArray(x)&&Array.isArray(y))x.forEach((n,i)=>{if(n===0)zeroStats[k+"."+i]=y[i];else statPct[k+"."+i]=y[i]/n*100;});
  else if(typeof x==="string"||typeof x==="boolean")customClassifications[k]=y;
 }
}
function openBatchPart(item){
 rememberDraft();slot=item.s;selected[slot]=item.v;$("slot").value=slot;attachmentReport={};
 resetDraftForPart();renderPickers();setTab("setup");
}
function batchPayload(){
 return "SERA_EQUIPMENT_BATCH_UPDATE_V1\n"+JSON.stringify({format:"SERA_EQUIPMENT_BATCH_UPDATE_V1",version:1,handoff:{repository:"https://github.com/shejklgaia-png/-",branch:"main",guide:"docs/SERA_EQUIPMENT_CROSS_CHAT_HANDOFF_ja.md",instruction:"既存装備の変更項目だけを一括反映。最新mainのID・原本SHA・変更前値を照合し、競合は報告。未承認分類・効果は確定しない。既存ID・UID・モデル・セーブを維持。ゲームCI・テスト禁止を遵守。"},updates:[...batchQueue.values()]},null,2);
}
function renderBatch(){
 const root=$("batchList");if(!root)return;
 const term=batchFilter.trim().toLowerCase();root.replaceChildren();
 const visible=batchParts.filter(({s,p})=>!term||[p.name,p.blueprint_id,SLOT_NAMES[s]].join(" ").toLowerCase().includes(term));
 let lastSlot="";
 for(const item of visible){
  const {s,p}=item,id=p.blueprint_id,record=batchQueue.get(id);
  if(s!==lastSlot){const title=document.createElement("div");title.className="batchGroupTitle";title.textContent=SLOT_NAMES[s];root.append(title);lastSlot=s;}
  const row=document.createElement("div");row.className="batchRow"+(batchSelected.has(id)?" is-selected":"");
  const mark=document.createElement("input");mark.type="checkbox";mark.checked=batchSelected.has(id);mark.setAttribute("aria-label",id+" 一括対象");mark.onchange=()=>{if(mark.checked)batchSelected.add(id);else batchSelected.delete(id);row.classList.toggle("is-selected",mark.checked);$("batchCount").textContent="選択 "+batchSelected.size+" / 登録済み "+batchParts.length+" ｜ 共有する変更 "+batchQueue.size+"パーツ";};
  const checkLabel=document.createElement("label");checkLabel.className="batchCheck";checkLabel.append(mark);
  const label=document.createElement("div");label.className="batchIdentity";const name=document.createElement("strong");name.textContent=p.name;const meta=document.createElement("small");meta.textContent=id+" / "+SLOT_NAMES[s];label.append(name,meta);if(record){const changed=document.createElement("em");changed.textContent="変更 "+Object.keys(record.changes).length+"項目";label.append(changed);}
  const edit=document.createElement("button");edit.type="button";edit.textContent="編集";edit.onclick=()=>openBatchPart(item);
  row.append(checkLabel,label,edit);
  if(record){const remove=document.createElement("button");remove.type="button";remove.className="batchRemove";remove.textContent="変更を共有対象から除外";remove.onclick=()=>{batchQueue.delete(id);batchStatus=id+" の変更を共有対象から除外しました。";renderBatch()};row.append(remove);}
  root.append(row);
 }
 $("batchCount").textContent="選択 "+batchSelected.size+" / 登録済み "+batchParts.length+" ｜ 共有する変更 "+batchQueue.size+"パーツ";
 $("batchMessage").textContent=batchStatus;
 $("batchText").value=batchQueue.size?batchPayload():"";
 const review=$("batchSummary");if(review){review.replaceChildren();for(const item of batchQueue.values()){const p=document.createElement("p");const part=batchParts.find(x=>x.p.blueprint_id===item.equipment.blueprint_id);p.textContent=item.equipment.blueprint_id+" "+(part?.p.name??"")+"：変更 "+Object.keys(item.changes).length+"項目";review.append(p);}}
 const nav=document.querySelector('[data-nav="batch"]');if(nav)nav.textContent="一括修正"+(batchQueue.size?" "+batchQueue.size:"");
 $("batchCopy").disabled=$("batchShare").disabled=$("batchDownload").disabled=!batchQueue.size;
}
function applyCommonStat(){
 const key=$("batchStat").value,input=$("batchValue"),n=Number(input.value);
 if(!batchSelected.size||input.value===""||!Number.isFinite(n)||n<0){batchStatus="対象を選び、有効な0以上の絶対値を入力してください。";renderBatch();return}
 let changed=0,skipped=0;
 for(const {s,v,p} of batchParts){
  if(!batchSelected.has(p.blueprint_id))continue;
  const before=profile(s,v)[key],base=profile(s,"A")[key];
  if(typeof before!=="number"||typeof base!=="number"||(key==="down_hits"&&(!Number.isInteger(n)||n<1))||(key==="defense"&&n>1)||(base>0&&n/base>4)){skipped++;continue}
  const record=batchQueue.get(p.blueprint_id)??batchRecord(s,v,p);
  batchPut(record,"stats.absolute."+key,before,n);batchStore(record);
  const saved=partDrafts.get(s+"/"+v);
  if(saved){if(base===0)(saved.zeroStats??={})[key]=n;else saved.stats[key]=n/base*100;}
  if(s===slot&&v===selected[s]){if(base===0)zeroStats[key]=n;else statPct[key]=n/base*100;renderStats();}
  changed++;
 }
 batchStatus="一括設定："+changed+"パーツ（対象外・範囲外 "+skipped+"）";renderBatch();
}
function initBatch(){
 const nav=document.createElement("button");nav.type="button";nav.dataset.nav="batch";nav.textContent="既存・一括修正";$("intakeTabs").append(nav);
 const panel=document.createElement("section");panel.className="card intakePanel";panel.dataset.section="batch";panel.hidden=true;
 // Static markup only; all catalog values are rendered using textContent.
 panel.innerHTML='<h2>既存パーツの一括修正</h2><p class="helper">一覧で選択し、共通性能を変更するか、個別編集で設定を追加します。</p><section class="batchSection"><h3>変更内容を共有</h3><p id="batchCount" role="status"></p><div id="batchSummary"></div><div class="two"><button type="button" class="primary" id="batchShare">ChatGPTへ共有</button><button type="button" id="batchCopy">一括コピー</button></div><button type="button" id="batchDownload">JSONを保存</button><p id="batchMessage" role="status"></p><details id="batchReview"><summary>共有データの全文</summary><textarea id="batchText" readonly rows="9" aria-label="一括変更JSON"></textarea></details></section><section class="batchSection"><h3>共通性能を一括変更</h3><p class="helper">選択したパーツに適用します。防御率は0〜1、HPは本編の絶対値です。</p><select id="batchStat" aria-label="共通性能"></select><input type="number" step="any" min="0" id="batchValue" placeholder="絶対値" aria-label="共通性能の絶対値"><button type="button" class="primary" id="batchApply">選択パーツに適用</button></section><h3>登録済みパーツ</h3><input id="batchSearch" type="search" placeholder="ID・装備名・部位で絞り込み" aria-label="パーツ検索"><div class="two"><button type="button" id="batchAll">表示中を全選択</button><button type="button" id="batchNone">選択解除</button></div><div id="batchList"></div>';
 $("intake-main").append(panel);
 const output=document.querySelector('[data-section="output"]');
 const group=document.createElement("div");group.className="stageActions";group.style.margin="10px 0";
 const mark=document.createElement("input");mark.type="checkbox";const label=document.createElement("label");label.append(mark," アイコン撮影設定も更新する");
 const recipeMark=document.createElement("input");recipeMark.type="checkbox";const recipeLabel=document.createElement("label");recipeLabel.append(recipeMark," 空のレシピも明示適用");
 const effectMark=document.createElement("input");effectMark.type="checkbox";const effectLabel=document.createElement("label");effectLabel.append(effectMark," 空の特殊効果も変更提案");
 const stage=document.createElement("button");stage.type="button";stage.className="primary";stage.textContent="既存パーツの変更を一括リストに追加";stage.onclick=()=>{if(stageCurrent(mark.checked,recipeMark.checked,effectMark.checked)){mark.checked=recipeMark.checked=effectMark.checked=false;setTab("batch");}else $("intakeMessage").textContent=batchStatus;};group.append(stage,label,recipeLabel,effectLabel);output.prepend(group);
 $("batchSearch").oninput=e=>{batchFilter=e.target.value;renderBatch();};
 $("batchAll").onclick=()=>{const term=batchFilter.trim().toLowerCase();for(const {s,p} of batchParts)if(!term||[p.name,p.blueprint_id,SLOT_NAMES[s]].join(" ").toLowerCase().includes(term))batchSelected.add(p.blueprint_id);renderBatch();};
 $("batchNone").onclick=()=>{batchSelected.clear();renderBatch();};
 for(const k of STAT_KEYS)if(Object.values(DB.profiles).some(v=>typeof v.A?.[k]==="number"))$("batchStat").add(new Option(STAT_NAMES[k]||k,k));
 $("batchApply").onclick=applyCommonStat;
 const copyBatch=async()=>{try{await navigator.clipboard.writeText(batchPayload());batchStatus="コピーしました。ChatGPTへ貼り付けて送信してください。";renderBatch();}catch{$("batchReview").open=true;$("batchText").focus();$("batchText").select();$("batchMessage").textContent="選択中のテキストを手動でコピーしてください。";}};
 $("batchCopy").onclick=copyBatch;
 $("batchShare").onclick=async()=>{if(!navigator.share){await copyBatch();return;}try{await navigator.share({title:"SERA 既存装備一括変更",text:batchPayload()});}catch(e){if(e.name!=="AbortError")await copyBatch();}};
 $("batchDownload").onclick=()=>{const url=URL.createObjectURL(new Blob([JSON.stringify(JSON.parse(batchPayload().split("\n").slice(1).join("\n")),null,2)],{type:"application/json"}));const a=document.createElement("a");a.href=url;a.download="SERA_Equipment_Batch_Update.json";a.click();setTimeout(()=>URL.revokeObjectURL(url),3000);};
 renderBatch();
}


const NAV_LABELS={setup:"基本情報",rig:"全身・接続",icon:"アイコン",stats:"性能・効果",materials:"必要素材",analysis:"性能比較",output:"登録・共有",batch:"一括修正"};
function refreshPartContext(){
 const picker=$("activePartSelect");if(!picker)return;
 picker.value=slot+"/"+selected[slot];
 const badge=$("commonConnectorStatus");if(!badge)return;
 const meta=DB.parts[slot]?.[selected[slot]]?.common_connector;
 const actual=commonConnectorReport[slot];
 const count=actual?.variant===selected[slot]?Number(actual.mesh_count)||0:0;
 badge.textContent=count>0?"共通関節 R02："+count+"メッシュ反映中":meta?.state==="adapter"?(actual?.variant===selected[slot]?"共通関節 R02：旧形状を保持（適合条件未達）":"共通関節 R02：組込対象・実描画確認待ち"):"共通関節：移行待ち（既存形状）";
}
function initMobileWorkspace(){
 const nav=$("intakeTabs");
 for(const button of nav.querySelectorAll("[data-nav]"))button.textContent=NAV_LABELS[button.dataset.nav]||button.textContent;
 // Always expose the actual editing target, separate from the full-body combination.
 const context=document.createElement("div");context.id="partContext";
 const label=document.createElement("label");label.htmlFor="activePartSelect";label.textContent="編集中";
 const picker=document.createElement("select");picker.id="activePartSelect";picker.setAttribute("aria-label","編集対象パーツ");
 for(const [s,variants] of Object.entries(DB.parts)){
  const group=document.createElement("optgroup");group.label=SLOT_NAMES[s];
  for(const [v,p] of Object.entries(variants))group.append(new Option(p.blueprint_id+" "+p.name,s+"/"+v));
  picker.append(group);
 }
 picker.addEventListener("change",()=>{const [s,v]=picker.value.split("/");if(!DB.parts[s]?.[v])return;rememberDraft();slot=s;selected[s]=v;$("slot").value=s;attachmentReport={};resetDraftForPart();renderPickers();setTab(activeTab);});
 const connector=document.createElement("small");connector.id="commonConnectorStatus";connector.className="helper";connector.setAttribute("aria-live","polite");
 context.append(label,picker,connector);nav.before(context);refreshPartContext();
 const titles={setup:"基本情報",rig:"全身サイズ・接続位置",stats:"性能・特殊効果",materials:"必要素材",analysis:"性能比較",output:"登録・ChatGPT共有"};
 for(const [name,title] of Object.entries(titles)){const h=document.querySelector('[data-section="'+name+'"] h2');if(h)h.textContent=title;}
 const setup=document.querySelector('[data-section="setup"] .loaded-note');if(setup)setup.textContent="装備名称・設計図ID・部位を設定します。登録済み装備を変更する場合はIDを維持し、登録・共有から一括変更に追加してください。";
 const rig=document.querySelector('[data-section="rig"]');
 if(rig){const sub=[...rig.querySelectorAll(".subhead")].find(n=>n.textContent.startsWith("SIZE /"));if(sub)sub.textContent="サイズ調整";const picker=$("intake-picker");if(picker){const h=picker.querySelector(".subhead");if(h)h.textContent="全身の装備構成";}}
 const info=document.querySelector('[data-section="stats"] .loaded-note');if(info)info.textContent="各項目の右上が絶対値、右下が標準Aに対する割合（%）です。A=0の項目は絶対値で入力します。";
 const fx=document.querySelector('[data-section="stats"] .subhead:not(#statSlot)');if(fx)fx.textContent="特殊効果（要承認）";
 const icon=document.querySelector("#intake-controls h2");if(icon)icon.textContent="アイコン撮影設定";
 const data=$("exportText");if(data){const details=document.createElement("details");details.id="intakeReview";const summary=document.createElement("summary");summary.textContent="単体登録データの全文";data.before(details);details.append(summary,data);}
 const msg=$("intakeMessage");if(msg)msg.textContent="新規登録は単体データを共有。既存パーツは一括変更に追加できます。";
 const old=document.createElement("a");old.href="https://shejklgaia-png.github.io/Create_Tool/previews/modeling/torso/r24-intake.html";old.textContent="R24-M2 旧専用受付（予備）";const extra=document.createElement("p");extra.className="helper";extra.append(old);document.querySelector('[data-section="setup"]')?.append(extra);
}

 // Local authoring storage: never writes the published catalog or registers equipment.
 const AUTOSAVE_KEY="SERA_EQUIPMENT_INTAKE_AUTOSAVE_V1";
 let autosaveReady=false,autosaveRaw=null,autosaveArchive=[],autosaveNotice="",autosaveBlocked=false;
 function storageIdentity(s,v){
  const p=DB.parts[s]?.[v];if(!p)return null;
  return JSON.stringify([p.blueprint_id,p.path,p.sha256,p.preview_glb_sha256,p.native_scene_sha256,p.runtime_mesh_sha256,p.surface_transfer_sha256,p.attachment_frame_revision,p.model_fit,registeredAttachment(s,v),profile(s,"A"),profile(s,v)]);
 }
 function saveLabel(message,failed=false){
  const el=$("intakeAutosaveState");if(el){el.textContent=message;el.style.color=failed?"#e7a7a5":"#a8dbc5";}
 }
 function validAttachmentMap(s,m){
  return m&&typeof m==="object"&&PART_POINTS[s].every(k=>apInBounds(m[k]));
 }
 function restoreAutosave(){
  const el=document.createElement("p");el.id="intakeAutosaveState";el.setAttribute("role","status");el.style.cssText="margin:5px 14px;font-size:12px;color:#a8dbc5";document.querySelector("header")?.after(el);
  try{
   autosaveRaw=localStorage.getItem(AUTOSAVE_KEY);
   if(!autosaveRaw){saveLabel("自動保存：この端末・ブラウザ");return;}
   const data=JSON.parse(autosaveRaw);
   if(data.version!==1||!Array.isArray(data.parts))throw Error("保存形式を読み込めません");
   for(const record of data.parts){
    const {s,v,identity}=record;
    if(!DB.parts[s]?.[v]||identity!==storageIdentity(s,v)){autosaveArchive.push(record);continue;}
    const key=s+"/"+v,d=record.draft;
    if(d&&typeof d.name==="string"&&typeof d.id==="string"&&d.stats&&d.zeroStats&&d.classes&&Array.isArray(d.recipe)&&typeof d.effect==="string"&&Number.isFinite(d.size)&&typeof d.aspect==="boolean")partDrafts.set(key,d);
    if(validAttachmentMap(s,record.confirmed))confirmedAttachments.set(key,record.confirmed);
    if(validAttachmentMap(s,record.pending))attachmentDrafts.set(key,record.pending);
    if(record.symmetric&&["torso","arms"].includes(s))symmetricDraftPairs.add(key);
    const p=DB.parts[s][v],q=record.batch;
    if(!p.candidate&&q?.equipment?.blueprint_id===p.blueprint_id&&q.equipment.slot===s&&q.equipment.rig_set===v&&q.source?.sha256===p.sha256&&q.changes&&typeof q.changes==="object")batchQueue.set(p.blueprint_id,q);
   }
   for(const [s,v] of Object.entries(data.selected||{}))if(DB.parts[s]?.[v])selected[s]=v;
   if(DB.parts[data.slot]?.[selected[data.slot]])slot=data.slot;
   if(["setup","rig","icon","stats","materials","analysis","output","batch"].includes(data.tab))activeTab=data.tab;
   for(const id of data.batchSelected||[])if(batchParts.some(x=>x.p.blueprint_id===id))batchSelected.add(id);
   if(typeof data.showFrame==="boolean"&&$("showFrame"))$("showFrame").checked=data.showFrame;
   window.SERA_INTAKE_RENDER?.restoreCamera?.(data.camera);
   autosaveNotice=autosaveArchive.length?" ／ 原本・基準変更 "+autosaveArchive.length+"件は旧版として保留":"";
   saveLabel("自動保存：復元済み"+autosaveNotice);
  }catch(e){autosaveBlocked=true;saveLabel("自動保存データを読み込めません。既存データを保護するため保存停止："+e.message,true);}
 }
 function persistAutosave(){
  if(!autosaveReady||autosaveBlocked)return;
  try{
   rememberDraft();
   const records=[...autosaveArchive];
   for(const [s,variants] of Object.entries(DB.parts))for(const [v,p] of Object.entries(variants)){
    const key=s+"/"+v,draft=partDrafts.get(key),confirmed=confirmedAttachments.get(key),pending=attachmentDrafts.get(key),batch=batchQueue.get(p.blueprint_id);
    if(!draft&&!confirmed&&!pending&&!batch)continue;
    records.push({s,v,identity:storageIdentity(s,v),draft,confirmed,pending,symmetric:symmetricDraftPairs.has(key),batch});
   }
   const raw=JSON.stringify({version:1,parts:records,slot,selected,tab:activeTab,batchSelected:[...batchSelected],camera:window.SERA_INTAKE_RENDER?.camera?.(),showFrame:$("showFrame")?.checked});
   if(raw===autosaveRaw)return;
   if(localStorage.getItem(AUTOSAVE_KEY)!==autosaveRaw){autosaveBlocked=true;saveLabel("別タブで設定が更新されました。上書き防止のため保存停止。再読込してください。",true);return;}
   localStorage.setItem(AUTOSAVE_KEY,raw);autosaveRaw=raw;
   saveLabel("自動保存済み "+new Date().toLocaleTimeString("ja-JP")+autosaveNotice);
  }catch(e){saveLabel("自動保存失敗："+e.message+" ／ EXPORTで設定を保全してください。",true);}
 }
 function initAutosaveEvents(){
  autosaveReady=true;
  for(const type of ["input","change","click"])document.addEventListener(type,e=>{
   const path=e.composedPath();if(path.includes($("intake-main"))||path.includes($("intakeTabs"))||path.includes($("partContext")))persistAutosave();
  });
  window.addEventListener("sera-intake-camera-changed",persistAutosave);
  window.addEventListener("pagehide",persistAutosave);
  document.addEventListener("visibilitychange",()=>{if(document.hidden)persistAutosave();});
 }
function init(){
 const version=document.createElement("small");version.textContent="登録済み A03 / UI "+String(DB.release?.commit||DB.source?.commit||"unknown").slice(0,12);version.style.cssText="display:block;font-size:11px;color:#abc0cb";document.querySelector("header")?.append(version);
 // Move only controls; the live Godot iframe stays mounted in its original card.
 const rigPanel=document.querySelector('[data-section="rig"]');
 if(rigPanel){
  const motionField=document.createElement("div");motionField.id="r24MotionField";motionField.hidden=true;
  const title=document.createElement("div");title.className="subhead";title.textContent="全身モーション";
  const picker=document.createElement("select");picker.setAttribute("aria-label","可動連動モーション");
  for(const [key,label] of [["","NEXUS 立ち姿"],["T_POSE","Tポーズ（静止）"],["Wait_motion","待機"],["run_front_original","移動（360°）"],["Boost_front","ブースト"],["melee1","攻撃1"],["Melee2","攻撃2"],["Melee3","攻撃3"],["Melee_katana","刀：抜刀・攻撃1"],["Melee_katana2","刀：攻撃2"],["Guard","ガード"],["Damageknock","被弾"],["Step_R","右ステップ"],["Jump","ジャンプ"]]){
   const o=document.createElement("option");o.value=key;o.textContent=label;picker.append(o);
  }
  picker.value=r24MotionClip;
  const phase=document.createElement("input");phase.type="range";phase.min=0;phase.max=100;phase.step=1;phase.value=0;phase.setAttribute("aria-label","モーションの進行位置");
  const value=document.createElement("output");value.textContent="0%";
  const controls=document.createElement("div");controls.style.cssText="display:flex;flex-wrap:wrap;gap:8px;align-items:center;margin:8px 0";
  const play=document.createElement("button");play.type="button";
  const restart=document.createElement("button");restart.type="button";restart.textContent="最初から";
  const speed=document.createElement("select");speed.setAttribute("aria-label","再生速度");
  for(const n of [0.25,0.5,1,1.5,2]){const o=document.createElement("option");o.value=n;o.textContent=n+"倍速";speed.append(o)}speed.value="1";
  const loopLabel=document.createElement("label");const loop=document.createElement("input");loop.type="checkbox";loop.checked=true;loopLabel.append(loop," ループ");
  const directionRow=document.createElement("div");directionRow.className="field";
  const directionLabel=document.createElement("label");directionLabel.htmlFor="moveDirection";directionLabel.textContent="移動方向";
  const direction=document.createElement("input");direction.id="moveDirection";direction.type="range";direction.min=0;direction.max=359;direction.step=1;direction.value=0;
  const degree=document.createElement("output");degree.textContent="0°";
  directionRow.append(directionLabel,direction,degree);
  const sweepLabel=document.createElement("label"),sweep=document.createElement("input");sweep.type="checkbox";sweepLabel.append(sweep," 全方向を自動巡回");
  const moveHelp=document.createElement("p");moveHelp.className="helper";moveHelp.textContent="0°前進・90°右・180°後退・270°左。選択した下半身の本編モーションを使用します。";
  let directionSeeking=false;
  const sync=()=>{const directional=["run_front_original","Boost_front"].includes(r24MotionClip);directionRow.hidden=sweepLabel.hidden=moveHelp.hidden=!directional;direction.disabled=moveSweep;degree.textContent=moveDirection+"°";if(!directionSeeking)direction.value=moveDirection;play.textContent=r24MotionPlaying?"⏸ 一時停止":"▶ 再生";phase.disabled=play.disabled=restart.disabled=speed.disabled=loop.disabled=!r24MotionClip||r24MotionClip==="T_POSE";phase.value=Math.round(r24MotionPhase*100);value.textContent=phase.value+"%"};
  const refresh=()=>{sync();renderActivePreview()};
  direction.addEventListener("input",()=>{directionSeeking=true;moveDirection=Number(direction.value);degree.textContent=moveDirection+"°"});
  direction.addEventListener("change",()=>{directionSeeking=false;moveDirection=Number(direction.value);refresh()});
  sweep.addEventListener("change",()=>{moveSweep=sweep.checked;refresh()});
  picker.addEventListener("change",()=>{r24MotionClip=picker.value;r24MotionPhase=0;r24MotionPlaying=!!r24MotionClip&&r24MotionClip!=="T_POSE";refresh()});
  play.addEventListener("click",()=>{r24MotionPlaying=!r24MotionPlaying;if(r24MotionPlaying&&r24MotionPhase>=1)r24MotionPhase=0;refresh()});
  restart.addEventListener("click",()=>{r24MotionPhase=0;r24MotionPlaying=true;refresh()});
  speed.addEventListener("change",()=>{r24MotionSpeed=Number(speed.value);refresh()});
  loop.addEventListener("change",()=>{r24MotionLoop=loop.checked;refresh()});
  let seeking=false;
  phase.addEventListener("input",()=>{seeking=true;r24MotionPlaying=false;r24MotionPhase=Number(phase.value)/100;value.textContent=phase.value+"%"});
  phase.addEventListener("change",()=>{seeking=false;refresh()});
  window.addEventListener("sera-r24-motion",e=>{const d=e.detail;if(seeking||activeTab!=="rig"||d.generation!==r24MotionGeneration||d.clip!==r24MotionClip)return;r24MotionPhase=clamp(Number(d.phase)||0,0,1);r24MotionPlaying=!!d.playing;if(!directionSeeking&&moveSweep&&Number.isFinite(d.direction_deg))moveDirection=Math.round(d.direction_deg)%360;sync()});
  document.addEventListener("visibilitychange",syncMotionVisibility);
  controls.append(play,restart,speed,loopLabel);sync();
  motionField.append(title,picker,controls,phase,value,directionRow,sweepLabel,moveHelp);rigPanel.prepend(motionField);
  rigPanel.append($("intake-picker"));
  initAttachmentPanel(rigPanel);
  rigPanel.prepend(motionField);
 }
 restoreAutosave();
 initBatch();
 initMobileWorkspace();
 document.querySelectorAll("[data-nav]").forEach(btn=>btn.addEventListener("click",()=>setTab(btn.dataset.nav)));
 $("slot").addEventListener("change",e=>{rememberDraft();slot=e.target.value;attachmentReport={};window.SERA_INTAKE_ACTIVE_SLOT=slot;resetDraftForPart();renderPickers();setTab(activeTab)});
 $("sizeDelta").addEventListener("input",e=>{scaleDelta=Number(e.target.value);renderSize()});
 $("sizeNumber").addEventListener("input",e=>{scaleDelta=clamp(Number(e.target.value)||0,isR24()?0:-300,isR24()?100:300);renderSize()});
 $("sizeAspect").addEventListener("change",e=>{keepAspect=e.target.checked;renderSize()});
 $("addMaterial").addEventListener("click",()=>{materialEntries.push({id:"scrap_low",count:0});renderMaterials()});
 $("copyIntake").addEventListener("click",copy);
 $("shareIntake").addEventListener("click",async()=>{const text=updateOutput();try{if(navigator.share)await navigator.share({text,title:"SERA EQUIPMENT INTAKE"});else await copy()}catch{await copy()}});
 $("distAll").addEventListener("change",e=>{showAll=e.target.checked;drawDistribution()});
 for(const s of Object.keys(DB.profiles)){const o=document.createElement("option");o.value=s;o.textContent=SLOT_NAMES[s];$("slot").append(o)}
 for(const [key,name] of Object.entries(STAT_NAMES)){const o1=document.createElement("option");o1.value=key;o1.textContent=name;const o2=o1.cloneNode(true);$("distX").append(o1);$("distY").append(o2)}
 $("distX").value="weight_pct";$("distY").value="defense";
 $("distX").addEventListener("change",drawDistribution);$("distY").addEventListener("change",drawDistribution);
 $("distSearch").addEventListener("input",drawCharts);
 const requestedPart=new URLSearchParams(location.search).get("part");
 let foundRequested=false;
 for(const [s,variants] of Object.entries(DB.parts))for(const [v,p] of Object.entries(variants))if(p.blueprint_id===requestedPart){slot=s;selected[s]=v;window.SERA_INTAKE_ACTIVE_SLOT=slot;foundRequested=true;}
 if(requestedPart&&!foundRequested){const warning=document.createElement("p");warning.setAttribute("role","alert");warning.textContent="指定パーツ "+requestedPart+" が未収録です。別パーツの設定は行いません。";document.querySelector("header")?.after(warning);document.querySelector("#intake-main")?.setAttribute("inert","");document.querySelector("#intakeTabs")?.setAttribute("inert","");return;}
 $("slot").value=slot;
 resetDraftForPart();renderPickers();setTab(requestedPart?"rig":activeTab);
 initAutosaveEvents();
}
window.SERA_INTAKE_REQUEST_REFRESH=renderActivePreview;
window.addEventListener("DOMContentLoaded",()=>{try{init()}catch(error){console.error(error);const message=document.createElement("p");message.setAttribute("role","alert");message.textContent="装備設定UIの初期化に失敗しました: "+error.message;document.querySelector("header")?.after(message);const status=$("status");if(status)status.textContent=message.textContent;}});
})();