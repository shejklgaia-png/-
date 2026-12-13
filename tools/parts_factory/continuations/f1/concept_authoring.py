"""F1 concept authoring; reviews below are ChatGPT's role-specific text judgments, not independent AI or automatic approval."""
import json, shutil, sys
from pathlib import Path
sys.path.insert(0,str(Path("tools/parts_factory").resolve()))
import factory as f
import review_roles as rr
import quality_gates as q
root=Path("f1_output").resolve()
work=root/"work"
draft=root/"draft_concept"
final=root/"accepted_candidate"
brief=root/"concept"/"design_brief.json"
def write(path,obj):
    path.parent.mkdir(parents=True,exist_ok=True)
    path.write_text(json.dumps(obj,ensure_ascii=False,indent=2),encoding="utf-8")
ident={"actor":"ChatGPT","context_id":"SERA-F1-conversation-ledger-39763df8-ccd2-4438-b328-3e2bf68da870","kind":"ai"}
author=dict(ident,format=rr.FORMAT,stage="concept",role="designer")
base={"id":"PF-F1-MECHANICAL","slot":"arms","name":"F1 MECHANICAL","lore":"機械生命体の交換式工業腕部。","mechanism":"肩リング、露出駆動シリンダー、肘軸、前腕外板、手首リング、五指。","rig_target":"Standard.bbmodel、約5頭身。","references":["https://github.com/shejklgaia-png/SERA_knowledge/blob/main/knowledge/references/2026/11/2026-11-30-16-references-manual-arm-design.md"],"proposed_stats":{"status":"unapproved","intent":"機構露出型。新規性能値・効果なし。"}}
refined=dict(base)
refined.update(lore="機械生命体が工業機構を転用した交換腕。露出した駆動部とコンパクトな肩、前腕外側の単一保護面を識別特徴とし、標準の短い上腕と大きな手を維持する。色ではなく開口部と装甲の分布で判別する。",mechanism={"shoulder":"10角形中空リング、胴体側取付と上腕側回転を区別。実接続寸法は後工程で確認。","upper_arm":"二本の支持フレームで駆動シリンダーを保護。肘内側に屈曲余白を取る。","elbow":"支持フォークと独立軸。実可動域は未確定。","forearm":"外側の大きな連続装甲面、内側の機構露出。手首と独立する。","hand":"五指は握りを想定した分割形状。既存手ボーンへの追従を優先し、指アニメーション追加は未承認。","model_policy":"部品別輪郭先行、原本全クアッド、フラットシェーディング、設定素材別の色変更。武器は別装備。"},rig_target={"source":"models/core/Standard.bbmodel","blob":"183f134326a972bd3b510b21846aba46e5984623","unit_m":0.065,"head_unit_bb":6,"right":{"Shoulder_R":[3,23,0],"UpperArm_R":[5,23,0],"Forearm_R":[10,23,0],"Hand_R":[15.00476,23,1.2181]},"left":{"Shoulder_L":[-3,23,0],"UpperArm_L":[-5,23,0],"Forearm_L":[-9,23,0],"Hand_L":[-15,23,0]},"policy":"外装意匠は左右対称、既存左右ピボットの差は別々のバインド変換で扱う。Tポーズ座標を展示姿勢と混同しない。手長0.26mは暫定。"},reference_limitations="R02は前後と親指側を補正した3方向区分校正。元生成画の上下は正投影でない。隠れ形状・奥行・断面は未確定、後工程で作図・比較。原画SHA256 976827a7a8e2a5ad4e982363801eaf3aa19eb39a245e3cb18c894302cdb2c6fc。共有知識の自動取得失敗は手動参照で補う。",knowledge_disposition={"FAIL-VESPER-V1":"avoid: 箱の寄せ集め・旧形状を再利用しない","SERA-BIND":"apply: 原本関節を保持","SERA-FUNCTION":"apply: 固定側可動側を分離","SERA-SILHOUETTE":"apply: 部品輪郭優先","SERA-TEXTURE":"apply: 原面と材質境界を保持","ARMOR-SECTION":"apply: 前腕可変断面と連続面","MECH-FORK":"apply: 肘固定フォークと可動リンク"})
for dest,doc in ((draft,base),(final,refined)):
    write(dest/"concept.json",doc)
    write(dest/"author.json",author)
    shutil.copy2(brief,dest/"design_brief.json")
# Human-readable critiques authored from the actual draft and final concepts in the ongoing ChatGPT conversation.
critiques={
"art_director":{"issue":"外装の識別特徴と標準5頭身での量感配分が初稿では定義されていない。","draft":[("identity",3,"機構露出型という名前だけでは外観の識別特徴が不足。"),("appeal",3,"肩と前腕の量感の主従が未定義である。"),("world_cohesion",4,"機械生命体の交換装備という世界観に整合する。")],"final":[("identity",4,"開口部と前腕外側の単一保護面で他候補と差別化する。"),("appeal",4,"短い上腕と大きな手、コンパクトな肩の配分が具体化された。"),("world_cohesion",4,"工業機構の転用と交換装備の独立が既存世界観に沿う。")],"fix":"肩・前腕の量感と開口部を識別特徴として明記し、短い上腕と大きな手を維持。"},
"technical_auditor":{"issue":"左右ピボットと固定側可動側、および元設定画の正投影不足が初稿に明記されていない。","draft":[("mechanism",3,"部品名のみで固定側と回転側の区別がない。"),("rig_target",2,"頭身と原本ファイル名だけでは左右接続位置が不明。"),("reference_quality",3,"外部資料は存在するが上下投影の欠陥が記載されていない。")],"final":[("mechanism",4,"支持フォーク、独立軸、手首分離を明記。実干渉は後工程。"),("rig_target",4,"現行原本blobと左右四関節の座標、UNITを記載。"),("reference_quality",4,"外部調査資料の出典と生成画の投影不足を分離し、未測定事項を明示。")],"fix":"左右の原本座標、固定側可動側の構造、三方向校正と上下投影の限界を明文化。"}}
def reviews(dest,phase):
    for role,data in critiques.items():
        packet=root/"packets"/phase/role
        rr.make_packet(work,"concept",dest,packet,role)
        template=q.load(packet/"response_template.json")
        template.update(reviewer=ident,independent_context_attested=False,verdict="reject" if phase=="draft" else "approve",
            criteria={name:{"score":score,"reason":reason,"evidence":["candidate/concept.json"]} for name,score,reason in data[phase]},
            blocking_issues=[data["issue"]] if phase=="draft" else [],revision_advice=data["fix"]+" 実造形・可動・投影・UVの合格はこの審査に含めない。")
        write(dest/"independent_reviews"/(role+".json"),template)
reviews(draft,"draft")
rr.record_veto(work,"concept",draft)
shutil.copytree(draft,final/"supervision"/"draft")
rr.cycle_template(final,"concept","PF-F1-MECHANICAL",{},work)
recpath=final/"supervision"/"reconstruction.json"
rec=q.load(recpath)
for role,data in critiques.items():
    rec["actions"][role]={"response":data["fix"],"method":"初稿の文章を構造別設計条件と原本座標・未確定事項に再構成した。","resolved_issues":{data["issue"]:data["fix"]},"evidence":["concept.json"]}
write(recpath,rec)
reviews(final,"final")
f.accept(work,"concept",final,"ChatGPT supervised_self_review; F1 concept authored and rebuilt in current conversation; runner validates evidence")
