extends RefCounted
## Stable blueprint IDs are independent of localized display names.
## Each minted copy has a never-reused item UID "H01-0001", "H01-0002" etc.
## One blueprint per real, independently equipable SeraRig part.
## The manufacturing letters are mesh reference keys, never equipment sets.
## Existing H01/H02/T01/A01/L01/B01/WR01/WL01 IDs and UIDs are preserved;
## obsolete image-only prototype records have been replaced by real parts.
const ORDER = ["H01", "H02", "H03", "H04", "H05", "H06", "H07", "H08", "H09", "H10", "H11", "H12", "H13", "H14", "H15", "H16", "H17", "H18", "H19", "H20", "H21", "H22", "T01", "T02", "T03", "T04", "T05", "T06", "T07", "T08", "T09", "T10", "T11", "T12", "T13", "T14", "T15", "T16", "T17", "T18", "T19", "T20", "A01", "A02", "A03", "A04", "A05", "A06", "A07", "A08", "A09", "A10", "A11", "A12", "A13", "A14", "A15", "A16", "A17", "A18", "A19", "A20", "L01", "L02", "L03", "L04", "L05", "L06", "L07", "L08", "L09", "L10", "L11", "L12", "L13", "L14", "L15", "L16", "L17", "L18", "L19", "L20", "L21", "B01", "B02", "B03", "B04", "B05", "B06", "B07", "B08", "B09", "B10", "B11", "B12", "B13", "B14", "B15", "B16", "WR01", "WR02", "WR03", "WR04", "WR05", "WR06", "WR07", "WR08", "WR09", "WR10", "WR11", "WR12", "WR13", "WR14", "WR15", "WR16", "WR17", "WR18", "WR19", "WR20", "WR21", "WR22", "WR23", "WR24", "WR25", "WR26", "WR27", "WR28", "WR29", "WR30", "WR31", "WR32", "WR33", "WR34", "WR35", "WR36", "WR37", "WR38", "WR39", "WR40", "WR41", "WR42", "WR43", "WL01", "WL02", "WL03", "WL04", "WL05", "WL06", "WL07", "WL08", "WL09", "WL10", "WL11", "WL12", "WL13", "WL14", "WL15"]
# Valid owned UIDs, never free model choices, starter issues or LAB recipes.
const OWNED_ONLY := ["B07"]
const FIELD_ISSUE_D02 := ["H08", "T06", "A06", "L07"]
const FIELD_ISSUE_VESPA := ["H09", "T07", "A07", "L08", "B05"]
const FIELD_ISSUE := FIELD_ISSUE_D02 + FIELD_ISSUE_VESPA
const VALIDATION_EXCLUSIVE_ORDER = ["HBT01","LBT01","WRBT01"]
# Archived identities must remain valid for existing save data and serials.
const RETIRED_BLUEPRINTS := ["H01", "H03", "H04", "T01", "T02", "A01", "A02",
    "L01", "L02", "L03", "L04", "B01", "B02", "WR01", "WR02", "WL01", "WL02",
    "HBT01", "LBT01", "WRBT01"]
# White H06/T04/A04/L05 are the freely selectable baseline, not crafted UIDs.
const WHITE_BODY_SLOTS := ["head", "torso", "arms", "legs"]
const MAX_SERIAL: int = 2147483646
const PROTOTYPES = {
    "H01": {"name": "標準 頭部", "slot": "head",
        "rig_set": "A", "source_model": "models/core/Standard.bbmodel",
        "description": "実装済み頭部モデル"},
    "H02": {"name": "アイリス 頭部", "slot": "head",
        "rig_set": "D", "source_model": "models/storage/カメラアイ頭部.bbmodel",
        "description": "実装済み頭部モデル"},
    "H03": {"name": "重装 頭部", "slot": "head",
        "rig_set": "B", "source_model": "models/core/Equipment.bbmodel",
        "description": "実装済み頭部モデル"},
    "H04": {"name": "軽量 頭部", "slot": "head",
        "rig_set": "C", "source_model": "models/storage/Head_C.bbmodel",
        "description": "実装済み頭部モデル"},
    "H05": {"name": "グレイブ 頭部", "slot": "head",
        "rig_set": "E", "source_model": "assets/grave_h05/mesh.json",
        "description": "GRAVE R13 頭部モデル（中量・耐久／索敵／追尾強化）"},
    "T01": {"name": "標準 胴部", "slot": "torso",
        "rig_set": "A", "source_model": "models/core/Standard.bbmodel",
        "description": "実装済み胴体モデル"},
    "T02": {"name": "重装 胴部", "slot": "torso",
        "rig_set": "B", "source_model": "models/core/Equipment.bbmodel",
        "description": "実装済み胴体モデル"},
    "T03": {"name": "R24-M2 胴部", "slot": "torso",
        "rig_set": "C", "source_model": "tools/modeling_studio/torso_r24.json",
        "description": "三関節可動胴体モデル"},
    "A01": {"name": "標準 腕部", "slot": "arms",
        "rig_set": "A", "source_model": "models/core/Standard.bbmodel",
        "description": "実装済み腕部モデル"},
    "A02": {"name": "重装 腕部", "slot": "arms",
        "rig_set": "B", "source_model": "models/core/Equipment.bbmodel",
        "description": "実装済み腕部モデル"},
    "A03": {"name": "F1 MECHANICAL R31 腕部", "slot": "arms",
        "rig_set": "C", "source_model": "tools/modeling_studio/f1_mechanical_l2c_bilateral.json",
        "description": "左右腕・二重肘関節可動モデル"},
    "L01": {"name": "標準 脚部", "slot": "legs",
        "rig_set": "A", "source_model": "models/core/Standard.bbmodel",
        "description": "実装済み脚部モデル"},
    "L02": {"name": "重装B 脚部", "slot": "legs",
        "rig_set": "B", "source_model": "models/core/Equipment.bbmodel",
        "description": "実装済み脚部モデル"},
    "L03": {"name": "鳥脚 脚部", "slot": "legs",
        "rig_set": "C", "source_model": "models/core/BirdLeg.bbmodel",
        "description": "実装済み脚部モデル"},
    "L04": {"name": "重装D 脚部", "slot": "legs",
        "rig_set": "D", "source_model": "models/storage/LowerBody_D.bbmodel",
        "description": "実装済み脚部モデル"},
    "B01": {"name": "標準 ブースター", "slot": "booster",
        "rig_set": "A", "source_model": "models/core/Equipment.bbmodel",
        "description": "実装済み推進器モデル"},
    "B02": {"name": "重装 ブースター", "slot": "booster",
        "rig_set": "B", "source_model": "models/core/Equipment.bbmodel",
        "description": "実装済み推進器モデル"},
    "B03": {"name": "BST-S01 ブースター", "slot": "booster",
        "rig_set": "C", "source_model": "tools/modeling_studio/type_s_booster_r03.json",
        "description": "R03 背面推進器・左右下面スラスター"},
    "WR01": {"name": "標準ブレード", "slot": "weapon_r",
        "rig_set": "A", "source_model": "models/core/Standard.bbmodel",
        "description": "実装済み右手武器モデル"},
    "WR02": {"name": "重装ブレード", "slot": "weapon_r",
        "rig_set": "B", "source_model": "models/core/Equipment.bbmodel",
        "description": "実装済み右手武器モデル"},
    "WR03": {"name": "カタナ", "slot": "weapon_r",
        "rig_set": "K", "source_model": "models/core/Katana.bbmodel",
        "description": "実装済み右手武器モデル"},
    "WR04": {"name": "メカニカルソード", "slot": "weapon_r",
        "rig_set": "AMB", "source_model": "models/modular/WR04.bbmodel",
        "description": "白い外装と琥珀色の発光部を持つソード。基礎性能は標準型と共通。"},
    "WR05": {"name": "スラスター大剣", "slot": "weapon_r",
        "rig_set": "GS", "source_model": "models/modular/WR05.glb",
        "description": "両手装備。ブーストで接近し、交差からの切り返しと上段からの振り下ろしへつなぐ。"},
    "WR06": {"name": "断鋼", "slot": "weapon_r",
        "rig_set": "DKO", "source_model": "models/modular/DKO_Blade.glb",
        "description": "黒い大板を分割装甲の峰で支え、金の留め板と鋲で締めた幅広の片手剣。基礎性能は標準型と共通。"},
    "WR07": {"name": "裂鋼", "slot": "weapon_r",
        "rig_set": "RKO", "source_model": "models/modular/RKO_Blade.glb",
        "description": "断鋼の柄と峰を使い、先へ広がる刃を丸く反り上げたマチェット型の片手剣。基礎性能は標準型と共通。"},
    "WR08": {"name": "雷鋼", "slot": "weapon_r",
        "rig_set": "AXA", "source_model": "models/modular/AXA_Blade.glb",
        "description": "銅色のコイルを背負い、長い一枚刃を持つ片手斧。基礎性能は標準型と共通。"},
    "WR09": {"name": "翼鋼", "slot": "weapon_r",
        "rig_set": "AXB", "source_model": "models/modular/AXB_Blade.glb",
        "description": "青い翼を背へ伸ばし、柄を細く反らせた片手斧。基礎性能は標準型と共通。"},
    "WR10": {"name": "砕鋼", "slot": "weapon_r",
        "rig_set": "AXC", "source_model": "models/modular/AXC_Blade.glb",
        "description": "背に槌、刃側に赤いガードを備えた重い片手斧。基礎性能は標準型と共通。"},
    "WR11": {"name": "弦鋼", "slot": "weapon_r",
        "rig_set": "AXD", "source_model": "models/modular/AXD_Blade.glb",
        "description": "骨組みで三日月形の刃を張った、軍用色の片手斧。基礎性能は標準型と共通。"},
    "WR12": {"name": "灼鋼", "slot": "weapon_r",
        "rig_set": "AXE", "source_model": "models/modular/AXE_Blade.glb",
        "description": "中央の窓が橙に光り、背にも小さな刃を持つ片手斧。基礎性能は標準型と共通。"},
    "WR13": {"name": "円鋼", "slot": "weapon_r",
        "rig_set": "AXF", "source_model": "models/modular/AXF_Blade.glb",
        "description": "大きな穴の開いた円盤刃に、三連の送風口を付けた片手斧。基礎性能は標準型と共通。"},
    "WR14": {"name": "弧鋼", "slot": "weapon_r",
        "rig_set": "AXG", "source_model": "models/modular/AXG_Blade.glb",
        "description": "柄から続く黒い弧で刃を抱える、細身の片手斧。基礎性能は標準型と共通。"},
    "WR15": {"name": "双鋼", "slot": "weapon_r",
        "rig_set": "AXH", "source_model": "models/modular/AXH_Blade.glb",
        "description": "両手装備。左右に大きな刃を張り、中央に赤い核が光る両刃の斧。動きと基礎性能はスラスター大剣と共通。"},
    "WR16": {"name": "噴鋼", "slot": "weapon_r",
        "rig_set": "AXI", "source_model": "models/modular/AXI_Blade.glb",
        "description": "背に二つの噴射口を積んだ、橙色の片手斧。基礎性能は標準型と共通。"},
    "WR17": {"name": "牙鋼", "slot": "weapon_r",
        "rig_set": "AXJ", "source_model": "models/modular/AXJ_Blade.glb",
        "description": "牙のように垂れる大きな曲刃に、紫の光が走る片手斧。基礎性能は標準型と共通。"},
    "WR18": {"name": "晶鋼", "slot": "weapon_r",
        "rig_set": "CLA", "source_model": "models/modular/CLA_Claw.glb",
        "description": "両手装備。白い肋骨形の装甲と、手の甲に琥珀色の結晶を持つ三本爪クロー。基礎性能は標準型と共通。"},
    "WR19": {"name": "鴉鋼", "slot": "weapon_r",
        "rig_set": "CLB", "source_model": "models/modular/CLB_Claw.glb",
        "description": "両手装備。紫の羽根を重ねた甲から、二本の大爪が向かい合うクロー。基礎性能は標準型と共通。"},
    "WR20": {"name": "瞳鋼", "slot": "weapon_r",
        "rig_set": "CLC", "source_model": "models/modular/CLC_Claw.glb",
        "description": "両手装備。球の関節から細い爪が五本伸び、横の目が光るクロー。基礎性能は標準型と共通。"},
    "WR21": {"name": "熊鋼", "slot": "weapon_r",
        "rig_set": "CLD", "source_model": "models/modular/CLD_Claw.glb",
        "description": "両手装備。橙色の装甲と放熱口を備えた、太い四本爪クロー。基礎性能は標準型と共通。"},
    "WR22": {"name": "隼鋼", "slot": "weapon_r",
        "rig_set": "CLE", "source_model": "models/modular/CLE_Claw.glb",
        "description": "両手装備。長い大爪が一本と、小さな副爪が二本クロー。基礎性能は標準型と共通。"},
    "WR23": {"name": "骸鋼", "slot": "weapon_r",
        "rig_set": "CLF", "source_model": "models/modular/CLF_Claw.glb",
        "description": "両手装備。頭蓋骨の形の甲から、骨の形の指が五本伸びるクロー。基礎性能は標準型と共通。"},
    "WR24": {"name": "鉤鋼", "slot": "weapon_r",
        "rig_set": "CLG", "source_model": "models/modular/CLG_Claw.glb",
        "description": "両手装備。赤い甲に二本の爪と、向かい合う親指の爪を持つクロー。基礎性能は標準型と共通。"},
    "WR25": {"name": "繰鋼", "slot": "weapon_r",
        "rig_set": "CLH", "source_model": "models/modular/CLH_Claw.glb",
        "description": "両手装備。骨組みだけの手首に、節のある五本の指を付けたクロー。基礎性能は標準型と共通。"},
    "WR26": {"name": "氷鋼", "slot": "weapon_r",
        "rig_set": "CLI", "source_model": "models/modular/CLI_Claw.glb",
        "description": "両手装備。白い甲から、水色に光る五本の刃が伸びるクロー。基礎性能は標準型と共通。"},
    "WR27": {"name": "鍬鋼", "slot": "weapon_r",
        "rig_set": "CLJ", "source_model": "models/modular/CLJ_Claw.glb",
        "description": "両手装備。角のように曲がる外側の二本と、内側の細い三本を持つクロー。基礎性能は標準型と共通。"},
    "WR28": {"name": "星鋼", "slot": "weapon_r",
        "rig_set": "LNC", "source_model": "models/modular/AST_Lance.glb",
        "description": "白い羽根を斜めに重ね、金の刃先へ細く絞った片手槍。突きで攻める。基礎性能は標準型と共通。"},
    "WR29": {"name": "流鋼", "slot": "weapon_r",
        "rig_set": "SWA", "source_model": "models/modular/SWA_Blade.glb",
        "description": "刃が根元で大きく反り、そのままガードの下まで流れる細身の片手剣。基礎性能は標準型と共通。"},
    "WR30": {"name": "剛鋼", "slot": "weapon_r",
        "rig_set": "SWB", "source_model": "models/modular/SWB_Blade.glb",
        "description": "幅の広いまっすぐな刀身に、角ばった太いガードを組んだ重い片手剣。基礎性能は標準型と共通。"},
    "WR31": {"name": "燕鋼", "slot": "weapon_r",
        "rig_set": "SWC", "source_model": "models/modular/SWC_Blade.glb",
        "description": "針のように尖る先端と、窓の並ぶ骨組みの峰を持つ軽い片手剣。基礎性能は標準型と共通。"},
    "WR32": {"name": "廻鋼", "slot": "weapon_r",
        "rig_set": "SWD", "source_model": "models/modular/SWD_Blade.glb",
        "description": "刀身を長い窓が貫き、歯のある大きな円盤で締めた片手剣。基礎性能は標準型と共通。"},
    "WR33": {"name": "月鋼", "slot": "weapon_r",
        "rig_set": "SWE", "source_model": "models/modular/SWE_Blade.glb",
        "description": "広い銀の刃が、ガードの外を回って柄尻の下まで続く片手剣。基礎性能は標準型と共通。"},
    "WR34": {"name": "閃鋼", "slot": "weapon_r",
        "rig_set": "RPA", "source_model": "models/modular/RPA_Blade.glb",
        "description": "椀形のつばと紫の宝石を備えた、細身のレイピア。空中から鋭く突き抜く。基礎性能は標準型と共通。"},
    "WR35": {"name": "天鋼", "slot": "weapon_r",
        "rig_set": "RPB", "source_model": "models/modular/RPB_Blade.glb",
        "description": "天球儀を模した輪のつばに青紫の核を抱く、細身のレイピア。空中から鋭く突き抜く。基礎性能は標準型と共通。"},
    "WR36": {"name": "獅鋼", "slot": "weapon_r",
        "rig_set": "KNA", "source_model": "models/modular/KNA_Blade.glb",
        "description": "つばの左右に獅子が吠える、幅広の片手剣。基礎性能は標準型と共通。"},
    "WR37": {"name": "竜鋼", "slot": "weapon_r",
        "rig_set": "KNB", "source_model": "models/modular/KNB_Blade.glb",
        "description": "二頭の竜がつばで渦を巻き、刃が炎のように波打つ片手剣。基礎性能は標準型と共通。"},
    "WR38": {"name": "塔鋼", "slot": "weapon_r",
        "rig_set": "KNC", "source_model": "models/modular/KNC_Blade.glb",
        "description": "尖塔と飾り窓を刃元に組んだ、大聖堂の片手剣。基礎性能は標準型と共通。"},
    "WR39": {"name": "鷲鋼", "slot": "weapon_r",
        "rig_set": "KND", "source_model": "models/modular/KND_Blade.glb",
        "description": "柄頭に鷲を据え、枝の護拳で手を包む曲刀。基礎性能は標準型と共通。"},
    "WR40": {"name": "豹鋼", "slot": "weapon_r",
        "rig_set": "KNE", "source_model": "models/modular/KNE_Blade.glb",
        "description": "籠形のつばで手を包み、柄頭から豹が睨む片手剣。基礎性能は標準型と共通。"},
    "WR41": {"name": "鵬鋼", "slot": "weapon_r",
        "rig_set": "GSA", "source_model": "models/modular/GSA_Blade.glb",
        "description": "両手装備。翼と舵輪をつばに組んだ機械仕掛けの大剣。動きと基礎性能はスラスター大剣と共通。"},
    "WR42": {"name": "炉鋼", "slot": "weapon_r",
        "rig_set": "GSB", "source_model": "models/modular/GSB_Blade.glb",
        "description": "両手装備。刃の中に炉の火を抱えた、四角く重い大剣。動きと基礎性能はスラスター大剣と共通。"},
    "WR43": {"name": "曙鋼", "slot": "weapon_r",
        "rig_set": "GSC", "source_model": "models/modular/GSC_Blade.glb",
        "description": "両手装備。銀の装甲の合わせ目を、金の光の筋が走る大剣。動きと基礎性能はスラスター大剣と共通。"},
    "WL01": {"name": "標準シールド", "slot": "weapon_l",
        "rig_set": "A", "source_model": "models/core/Standard.bbmodel",
        "description": "実装済み左手武器モデル"},
    "WL02": {"name": "強化シールド", "slot": "weapon_l",
        "rig_set": "B", "source_model": "models/core/Equipment.bbmodel",
        "description": "実装済み左手武器モデル"},
    "WL03": {"name": "メカニカルシールド", "slot": "weapon_l",
        "rig_set": "AMB", "source_model": "models/modular/WL03.bbmodel",
        "description": "白い外装と琥珀色の発光部を持つシールド。基礎性能は標準型と共通。"},
    "WL04": {"name": "黒鋼シールド", "slot": "weapon_l",
        "rig_set": "KRG", "source_model": "models/modular/KRG_Shield.glb",
        "description": "濃紺の装甲を青銅の縁で挟み、中央に赤い発光部を持つ左手用シールド。基礎性能は標準型と共通。"},
    "WL05": {"name": "衛鋼シールド", "slot": "weapon_l",
        "rig_set": "J01", "source_model": "models/modular/J01_Shield.glb",
        "description": "縦長の六角盾。左右3枚ずつの装甲羽根と、中央を下る剣形の装甲に縦の発光線を持つ。基礎性能は標準型と共通。"},
    "WL06": {"name": "壁鋼シールド", "slot": "weapon_l",
        "rig_set": "J02", "source_model": "models/modular/J02_Shield.glb",
        "description": "大きな平板を立てた長方形の塔盾。左右に緩衝シリンダを備える。基礎性能は標準型と共通。"},
    "WL07": {"name": "旋鋼シールド", "slot": "weapon_l",
        "rig_set": "J03", "source_model": "models/modular/J03_Shield.glb",
        "description": "6枚の羽根が渦を巻いて動力核を囲む円盾。基礎性能は標準型と共通。"},
    "WL08": {"name": "牙鋼シールド", "slot": "weapon_l",
        "rig_set": "J04", "source_model": "models/modular/J04_Shield.glb",
        "description": "2本の角と、下へ伸びる一枚刃を持つ細長い盾。基礎性能は標準型と共通。"},
    "WL09": {"name": "鎧鋼シールド", "slot": "weapon_l",
        "rig_set": "J05", "source_model": "models/modular/J05_Shield.glb",
        "description": "六角の動力核の下に山形の装甲を3段重ね、肩を横へ張り出した盾。基礎性能は標準型と共通。"},
    "WL10": {"name": "翼鋼シールド", "slot": "weapon_l",
        "rig_set": "J06", "source_model": "models/modular/J06_Shield.glb",
        "description": "斜めの大刃と3枚の羽根を並べた、左右非対称の盾。基礎性能は標準型と共通。"},
    "WL11": {"name": "叉鋼シールド", "slot": "weapon_l",
        "rig_set": "J07", "source_model": "models/modular/J07_Shield.glb",
        "description": "下半分が二股に分かれ、内側に縦の発光管を持つ盾。基礎性能は標準型と共通。"},
    "WL12": {"name": "殻鋼シールド", "slot": "weapon_l",
        "rig_set": "J08", "source_model": "models/modular/J08_Shield.glb",
        "description": "長円の胴に左右4段の肋を並べ、動力核を環で押さえた盾。基礎性能は標準型と共通。"},
    "WL13": {"name": "峰鋼シールド", "slot": "weapon_l",
        "rig_set": "J09", "source_model": "models/modular/J09_Shield.glb",
        "description": "上へ伸びる槍形の装甲を3つの爪で支える三角形の盾。基礎性能は標準型と共通。"},
    "WL14": {"name": "冠鋼シールド", "slot": "weapon_l",
        "rig_set": "J10", "source_model": "models/modular/J10_Shield.glb",
        "description": "冠形の頂部と左右の棘、中央に暗い剣を収めた盾。基礎性能は標準型と共通。"},
    "WL15": {"name": "星鋼シールド", "slot": "weapon_l",
        "rig_set": "AST", "source_model": "models/modular/AST_Shield.glb",
        "description": "白い円盤を金の留め具で囲み、中央に青いレンズと四芒星を持つ円盾。基礎性能は標準型と共通。"},
    "H06": {"name": "セラホワイト 頭部", "slot": "head",
        "rig_set": "WHT", "source_model": "models/modular/H06.bbmodel",
        "description": "標準骨格対応。部位単位で換装可能。"},
    "T04": {"name": "セラホワイト 胴部", "slot": "torso",
        "rig_set": "WHT", "source_model": "models/modular/T04.bbmodel",
        "description": "標準骨格対応。部位単位で換装可能。"},
    "A04": {"name": "セラホワイト 腕部", "slot": "arms",
        "rig_set": "WHT", "source_model": "models/modular/A04.bbmodel",
        "description": "標準骨格対応。部位単位で換装可能。"},
    "L05": {"name": "セラホワイト 脚部", "slot": "legs",
        "rig_set": "WHT", "source_model": "models/modular/L05.bbmodel",
        "description": "標準骨格対応。部位単位で換装可能。"},
    "H07": {"name": "ARIA 頭部", "slot": "head",
        "rig_set": "ARIA", "source_model": "models/modular/H07.bbmodel",
        "description": "標準骨格対応。部位単位で換装可能。"},
    "T05": {"name": "ARIA 胴部", "slot": "torso",
        "rig_set": "ARIA", "source_model": "models/modular/T05.bbmodel",
        "description": "標準骨格対応。部位単位で換装可能。"},
    "A05": {"name": "ARIA 腕部", "slot": "arms",
        "rig_set": "ARIA", "source_model": "models/modular/A05.bbmodel",
        "description": "標準骨格対応。部位単位で換装可能。"},
    "L06": {"name": "ARIA 脚部", "slot": "legs",
        "rig_set": "ARIA", "source_model": "models/modular/L06.bbmodel",
        "description": "標準骨格対応。部位単位で換装可能。"},
    "B04": {"name": "ARIA ブースター", "slot": "booster",
        "rig_set": "ARIA", "source_model": "models/modular/B04.bbmodel",
        "description": "標準骨格対応。部位単位で換装可能。"},
    "H08": {"name": "破損 頭部", "slot": "head",
        "rig_set": "D02", "source_model": "models/modular/white_d02.glb",
        "description": "ひさしと後頭部に破損が残る頭部。"},
    "T06": {"name": "破損 胴部", "slot": "torso",
        "rig_set": "D02", "source_model": "models/modular/white_d02.glb",
        "description": "装甲に打痕と塗装剥がれが残る胴体。"},
    "A06": {"name": "破損 腕部", "slot": "arms",
        "rig_set": "D02", "source_model": "models/modular/white_d02.glb",
        "description": "左腕を欠損。装備中は左手装備・両手武器を使用できない。"},
    "L07": {"name": "破損 脚部", "slot": "legs",
        "rig_set": "D02", "source_model": "models/modular/white_d02.glb",
        "description": "装甲に亀裂と摩耗が残る腰・脚。"},
    "H09": {"name": "ベスパ 頭部", "slot": "head",
        "rig_set": "VSP", "source_model": "models/modular/vespa_r10.glb",
        "description": "一対の長いアンテナと琥珀色のバイザーを備えた頭部。"},
    "T07": {"name": "ベスパ 胴部", "slot": "torso",
        "rig_set": "VSP", "source_model": "models/modular/vespa_r10.glb",
        "description": "白い胸部装甲と細い腹部フレームを備えた胴体。"},
    "A07": {"name": "ベスパ 腕部", "slot": "arms",
        "rig_set": "VSP", "source_model": "models/modular/vespa_r10.glb",
        "description": "巨大な前腕でボクシングの構えを取る。左右の武器は装備不可。現在は攻撃できない。"},
    "L08": {"name": "ベスパ 脚部", "slot": "legs",
        "rig_set": "VSP", "source_model": "models/modular/vespa_r10.glb",
        "description": "膝と足首に関節を備えた標準走行脚。"},
    "B05": {"name": "ベスパ ブースター", "slot": "booster",
        "rig_set": "VSP", "source_model": "models/modular/vespa_r10.glb",
        "description": "背面に並ぶ一対のブースター。"},
    "H10": {"name": "R07 Fit 頭部", "slot": "head",
        "rig_set": "R07", "source_model": "models/modular/heavy_white_r23.glb",
        "description": "大きな襟に沈む小型の頭部。"},
    "T08": {"name": "R07 Fit 胴部", "slot": "torso",
        "rig_set": "R07", "source_model": "models/modular/heavy_white_r23.glb",
        "description": "肩に通気ポッドを載せた大型の胴。腹部は二段で曲がる。"},
    "A08": {"name": "R07 Fit 腕部", "slot": "arms",
        "rig_set": "R07", "source_model": "models/modular/heavy_white_r23.glb",
        "description": "太い前腕と厚い肩装甲。肘は二重関節。"},
    "L09": {"name": "R07 Fit 脚部", "slot": "legs",
        "rig_set": "R07", "source_model": "models/modular/heavy_white_r23.glb",
        "description": "大型の膝装甲を持つ長い脚。膝は二重関節。"},
    "B06": {"name": "R07 Fit ブースター", "slot": "booster",
        "rig_set": "R07", "source_model": "models/modular/r07_fit_split.glb",
        "description": "R07 Fitの背面中央ユニット。胴体とは独立して着脱可能。推進性能は標準型と共通。"},
    "B07": {"name": "破損 ブースター", "slot": "booster",
        "rig_set": "D02", "source_model": "models/modular/b07_d02.glb",
        "description": "外装の一部が欠けた、セラの背面ユニット。"},
    "H11": {"name": "旧式重装機04 頭部", "slot": "head",
        "rig_set": "S04", "source_model": "models/modular/s04_r5.glb",
        "description": "シアンの単眼を深いひさしで保護する低い頭部。"},
    "T09": {"name": "旧式重装機04 胴部", "slot": "torso",
        "rig_set": "S04", "source_model": "models/modular/s04_r5.glb",
        "description": "左右の円形機構と露出した配管を備える胴体。"},
    "A09": {"name": "旧式重装機04 腕部", "slot": "arms",
        "rig_set": "S04", "source_model": "models/modular/s04_r5.glb",
        "description": "角を丸めた前腕装甲と独立した肘軸を持つ両腕。"},
    "L10": {"name": "旧式重装機04 脚部", "slot": "legs",
        "rig_set": "S04", "source_model": "models/modular/s04_r5.glb",
        "description": "幅広の足底と分割式の膝を備える標準歩行型。"},
    "H12": {"name": "ネオン 頭部", "slot": "head",
        "rig_set": "NEON", "source_model": "models/modular/neon_r16.glb",
        "description": "透過装甲のヘルメットと可動式の機械髪。"},
    "T10": {"name": "ネオン 胴体部", "slot": "torso", "category_label": "胴体部",
        "rig_set": "NEON", "source_model": "models/modular/neon_r16.glb",
        "description": "ピンクと水色の装甲越しに機械内骨格を見せる胴体。"},
    "A10": {"name": "ネオン 腕部", "slot": "arms",
        "rig_set": "NEON", "source_model": "models/modular/neon_r16.glb",
        "description": "内骨格と独立した五指の把持部を持つ両腕。"},
    "L11": {"name": "ネオン 脚部", "slot": "legs",
        "rig_set": "NEON", "source_model": "models/modular/neon_r16.glb",
        "description": "支持フレームと透過外装を持つ標準歩行型。"},
    "H13": {"name": "セラ13 頭部", "slot": "head",
        "rig_set": "S13", "source_model": "models/modular/s13_heavy_r05.glb",
        "description": "頭頂部に6本で留めた円い蓋。首は動かず、胴と一体で動く。"},
    "T11": {"name": "セラ13 胴部", "slot": "torso",
        "rig_set": "S13", "source_model": "models/modular/s13_heavy_r05.glb",
        "description": "前へ張り出す重装甲の胸。腹部は分かれて曲がる。"},
    "A11": {"name": "セラ13 腕部", "slot": "arms",
        "rig_set": "S13", "source_model": "models/modular/s13_heavy_r05.glb",
        "description": "大きな肩装甲と長い前腕。肘は二重関節。"},
    "L12": {"name": "セラ13 脚部", "slot": "legs",
        "rig_set": "S13", "source_model": "models/modular/s13_heavy_r05.glb",
        "description": "厚いすねと大型の靴を持つ長い脚。膝は二重関節。"},
    "B08": {"name": "セラ13 ブースター", "slot": "booster",
        "rig_set": "S13", "source_model": "models/modular/s13_heavy_r05.glb",
        "description": "肩上の立ち板と、左右に垂れる長い装甲板。ブースト時に開く。"},
    "B09": {"name": "セラホワイト ブースター", "slot": "booster",
        "rig_set": "WHT", "source_model": "models/modular/b09_white.glb",
        "description": "白色装甲と左右の推進ノズルを備えた正規型。推進性能は標準型と共通。"},
    "H14": {"name": "セラ01 頭部", "slot": "head",
        "rig_set": "S01", "source_model": "models/modular/s01_fit26.glb",
        "description": "細い琥珀色のバイザーと後方へ流れる冠羽。"},
    "T12": {"name": "セラ01 胴部", "slot": "torso",
        "rig_set": "S01", "source_model": "models/modular/s01_fit26.glb",
        "description": "胸部の発光スリットを囲む白い装甲。"},
    "A12": {"name": "セラ01 腕部", "slot": "arms",
        "rig_set": "S01", "source_model": "models/modular/s01_fit26.glb",
        "description": "独立した肩装甲と手首を覆う前腕部。"},
    "L13": {"name": "セラ01 脚部", "slot": "legs",
        "rig_set": "S01", "source_model": "models/modular/s01_fit26.glb",
        "description": "青い膝装甲とヒール形状の標準歩行脚。"},
    "B10": {"name": "セラ01 ブースター", "slot": "booster",
        "rig_set": "S01", "source_model": "models/modular/s01_fit26.glb",
        "description": "背中に接続する後傾式の双発ユニット。"},
    "H15": {"name": "フィン 頭部", "slot": "head",
        "rig_set": "FIN", "source_model": "models/modular/fin_r13.glb",
        "description": "横長の黄色いバイザーと、後方へ伸びる冠状フィン。"},
    "T13": {"name": "フィン 胴部", "slot": "torso",
        "rig_set": "FIN", "source_model": "models/modular/fin_r13.glb",
        "description": "尖った胸部装甲。腹部は二段で曲がる。"},
    "A13": {"name": "フィン 腕部", "slot": "arms",
        "rig_set": "FIN", "source_model": "models/modular/fin_r13.glb",
        "description": "多面の大型肩装甲。肘は二重関節。"},
    "L14": {"name": "フィン 脚部", "slot": "legs",
        "rig_set": "FIN", "source_model": "models/modular/fin_r13.glb",
        "description": "足首の左右ローラーと二又の爪先。膝は二重関節。"},
    "B11": {"name": "フィン ブースター", "slot": "booster",
        "rig_set": "FIN", "source_model": "models/modular/fin_r13.glb",
        "description": "左右の噴射パックと、背中に立つ一枚の尾翼。"},
    "H18": {"name": "オレンジ機 頭部", "slot": "head",
        "rig_set": "ORG", "source_model": "models/modular/orange_r04.glb",
        "description": "後ろへ長く伸びる一枚の兜と、二本の細いアンテナ。"},
    "T16": {"name": "オレンジ機 胴部", "slot": "torso",
        "rig_set": "ORG", "source_model": "models/modular/orange_r04.glb",
        "description": "前へ張り出す白い胸と、肩上の丸いポッド。腹部は二段で曲がる。"},
    "A16": {"name": "オレンジ機 腕部", "slot": "arms",
        "rig_set": "ORG", "source_model": "models/modular/orange_r04.glb",
        "description": "窓付きの肩装甲と、肘外側の円盤。肘は二重関節。"},
    "L17": {"name": "オレンジ機 脚部", "slot": "legs",
        "rig_set": "ORG", "source_model": "models/modular/orange_r04.glb",
        "description": "前へ張る長い腿装甲と、後方へ伸びる踵の刃。膝は二重関節。"},
    "B13": {"name": "オレンジ機 ブースター", "slot": "booster",
        "rig_set": "ORG", "source_model": "models/modular/orange_r04.glb",
        "description": "大型の噴射口二基と、左右に下がる長い刃。"},
    "H19": {"name": "黒鋼機 頭部", "slot": "head",
        "rig_set": "KRG", "source_model": "models/modular/krg_r03.glb",
        "description": "前へ突き出た単眼と、後ろへ長く流れる角。"},
    "T17": {"name": "黒鋼機 胴部", "slot": "torso",
        "rig_set": "KRG", "source_model": "models/modular/krg_r03.glb",
        "description": "赤い吸気口を持つ細い胸。腹部は二段で曲がる。"},
    "A17": {"name": "黒鋼機 腕部", "slot": "arms",
        "rig_set": "KRG", "source_model": "models/modular/krg_r03.glb",
        "description": "肩を覆う大きな装甲と、五本指の手。肘は二重関節。"},
    "L18": {"name": "黒鋼機 脚部", "slot": "legs",
        "rig_set": "KRG", "source_model": "models/modular/krg_r03.glb",
        "description": "細く長い脚と、腿に合わせて開く腰板。膝は二重関節。"},
    "B14": {"name": "黒鋼機 ブースター", "slot": "booster",
        "rig_set": "KRG", "source_model": "models/modular/krg_r03.glb",
        "description": "腰に追従し水平を保つ双発エンジンと四枚の翼。使わない間は垂れる。装着して走ると腕を振らない。"},
    "H20": {"name": "アストラ機 頭部", "slot": "head",
        "rig_set": "AST", "source_model": "models/modular/ast_r01.glb",
        "description": "左右へ湾曲して立つ金の角と、細く光る青い目。"},
    "T18": {"name": "アストラ機 胴部", "slot": "torso",
        "rig_set": "AST", "source_model": "models/modular/ast_r01.glb",
        "description": "胸に金の四芒星。大きな襟を持ち、腹部は三段で曲がる。"},
    "A18": {"name": "アストラ機 腕部", "slot": "arms",
        "rig_set": "AST", "source_model": "models/modular/ast_r01.glb",
        "description": "先の尖った肩装甲と、外側に円筒を抱えた前腕。肘は二重関節。"},
    "L19": {"name": "アストラ機 脚部", "slot": "legs",
        "rig_set": "AST", "source_model": "models/modular/ast_r01.glb",
        "description": "外へ広がる長い腰板と、細く高い脚。膝は二重関節。"},
    "B15": {"name": "アストラ機 ブースター", "slot": "booster",
        "rig_set": "AST", "source_model": "models/modular/ast_r01.glb",
        "description": "左右の球形の噴射器と、上へ伸びる尾翼。"},
    "H22": {"name": "翠嵐機 頭部", "slot": "head",
        "rig_set": "SUI", "source_model": "models/modular/sui_r01.glb",
        "description": "V字のつばの青緑の兜。黒いバイザーの奥で、二つの目が光る。"},
    "T20": {"name": "翠嵐機 胴部", "slot": "torso",
        "rig_set": "SUI", "source_model": "models/modular/sui_r01.glb",
        "description": "V字の胸板と、山形の節が続く背骨。腹部は二段で曲がる。"},
    "A20": {"name": "翠嵐機 腕部", "slot": "arms",
        "rig_set": "SUI", "source_model": "models/modular/sui_r01.glb",
        "description": "肩から水平に伸びる槍と、前腕を覆う釣鐘形の盾。肘は二重関節。"},
    "L21": {"name": "翠嵐機 脚部", "slot": "legs",
        "rig_set": "SUI", "source_model": "models/modular/sui_r01.glb",
        "description": "木の葉形の腿の装甲と、細く長い紺の脛。膝は二重関節。"},
    "B16": {"name": "翠嵐機 ブースター", "slot": "booster",
        "rig_set": "SUI", "source_model": "models/modular/sui_r01.glb",
        "description": "二つの噴射口と、斜めに伸びる四枚の刃。"},
    "H21": {"name": "白刃機 頭部", "slot": "head",
        "rig_set": "IVR", "source_model": "models/modular/ivr_r01.glb",
        "description": "くちばしのように前へ伸びる白い兜と、橙色の細い目。"},
    "T19": {"name": "白刃機 胴部", "slot": "torso",
        "rig_set": "IVR", "source_model": "models/modular/ivr_r01.glb",
        "description": "V字の胸板と、濃紺の腹。腹部は二段で曲がる。"},
    "A19": {"name": "白刃機 腕部", "slot": "arms",
        "rig_set": "IVR", "source_model": "models/modular/ivr_r01.glb",
        "description": "角のある肩の覆いと、赤い線の入った長い前腕。肘は二重関節。"},
    "L20": {"name": "白刃機 脚部", "slot": "legs",
        "rig_set": "IVR", "source_model": "models/modular/ivr_r01.glb",
        "description": "細く長い脚と、二つに割れたつま先。膝は二重関節。"},
    "H16": {"name": "ブリキ 頭部", "slot": "head",
        "rig_set": "TIN", "source_model": "models/modular/tin_r01.glb",
        "description": "丸い一体の頭殻に、二つの橙色のレンズ。"},
    "T14": {"name": "ブリキ 胴部", "slot": "torso",
        "rig_set": "TIN", "source_model": "models/modular/tin_r01.glb",
        "description": "鋲で留めた樽形の胴。腹部は二段で曲がる。"},
    "A14": {"name": "ブリキ 腕部", "slot": "arms",
        "rig_set": "TIN", "source_model": "models/modular/tin_r01.glb",
        "description": "むき出しの骨組みに前腕の筒。肘は二重関節。"},
    "L15": {"name": "ブリキ 脚部", "slot": "legs",
        "rig_set": "TIN", "source_model": "models/modular/tin_r01.glb",
        "description": "骨組みの脚と丸い大きな靴。膝は二重関節。"},
    "H17": {"name": "バックパック機 頭部", "slot": "head",
        "rig_set": "PAK", "source_model": "models/modular/pak_r01.glb",
        "description": "前へ傾く丸い兜と、横一文字の黄色いバイザー。"},
    "T15": {"name": "バックパック機 胴部", "slot": "torso",
        "rig_set": "PAK", "source_model": "models/modular/pak_r01.glb",
        "description": "橙の印が付いた、折れ板の白い胸。腹部は二段で曲がる。"},
    "A15": {"name": "バックパック機 腕部", "slot": "arms",
        "rig_set": "PAK", "source_model": "models/modular/pak_r01.glb",
        "description": "上に取っ手の付いた丸い肩装甲と、厚い前腕。肘は二重関節。"},
    "L16": {"name": "バックパック機 脚部", "slot": "legs",
        "rig_set": "PAK", "source_model": "models/modular/pak_r01.glb",
        "description": "腿・すね・足首の三段装甲。膝は円盤を挟む二重関節。"},
    "B12": {"name": "バックパック機 ブースター", "slot": "booster",
        "rig_set": "PAK", "source_model": "models/modular/pak_r01.glb",
        "description": "取っ手と左右のドラムを備えた、大型の背負い式動力部。"},
    "HBT01": {"name": "ビットタラン・測距頭部（仮）", "slot": "head",
        "rig_set": "E", "source_model": "assets/grave_h05/mesh.json",
        "proxy_blueprint": "H05", "description": "固有装備の経済検証用。グレイブの外観・性能を仮使用。"},
    "LBT01": {"name": "ビットタラン・多脚駆動脚（仮）", "slot": "legs",
        "rig_set": "D", "source_model": "models/storage/LowerBody_D.bbmodel",
        "proxy_blueprint": "L04", "description": "固有装備の経済検証用。重装脚部Dの外観・性能を仮使用。多脚造形は未実装。"},
    "WRBT01": {"name": "ビットタラン・破砕ブレード（仮）", "slot": "weapon_r",
        "rig_set": "B", "source_model": "models/core/Equipment.bbmodel",
        "proxy_blueprint": "WR02", "description": "固有装備の経済検証用。重装ブレードの外観・性能を仮使用。"}
}

static func order_for_mode(validation: bool) -> Array:
    var result: Array = ORDER.duplicate()
    if validation:
        result.append_array(VALIDATION_EXCLUSIVE_ORDER)
    return result

static func is_retired(id: String) -> bool:
    return RETIRED_BLUEPRINTS.has(id)

static func selectable_order(validation: bool) -> Array:
    return order_for_mode(validation).filter(func(id: String) -> bool:
        return not is_retired(id) and not OWNED_ONLY.has(id))

static func is_retired_set(slot: String, set_id: String) -> bool:
    # A and B are retired in every slot: body, booster, blades and shields.
    return set_id in ["A", "B"] or (slot == "head" and set_id == "C") or (
        slot == "legs" and set_id in ["C", "D"])

static func default_rig_set(slot: String) -> String:
    if WHITE_BODY_SLOTS.has(slot):
        return "WHT"
    return "ARIA" if slot == "booster" else "AMB"

static func live_rig_set(slot: String, set_id: String) -> String:
    if is_retired_set(slot, set_id) or set_id.is_empty() or (
            WHITE_BODY_SLOTS.has(slot) and set_id == "NONE"):
        return default_rig_set(slot)
    if WHITE_BODY_SLOTS.has(slot):
        # Unknown or wrong-slot saved keys must not appear in NEXUS records.
        for id in ORDER:
            var part: Dictionary = PROTOTYPES[id]
            if part["slot"] == slot and part["rig_set"] == set_id:
                return set_id
        return default_rig_set(slot)
    return set_id

static func is_validation_exclusive(id: String) -> bool:
    return VALIDATION_EXCLUSIVE_ORDER.has(id)

static func valid(id: String) -> bool:
    return PROTOTYPES.has(id)

static func spec(id: String) -> Dictionary:
    return PROTOTYPES.get(id, {}).duplicate(true)

# Keep a single-line catalog name for logs and inline text. In equipment
# panels the final body label or weapon class always starts a new line.
const PART_LABELS := {
    "head": "頭部", "arms": "腕部", "torso": "胴部", "legs": "脚部", "booster": "ブースター"
}
const WEAPON_CLASSES := {
    "WR01": "ブレード", "WR02": "ブレード", "WR03": "刀", "WR04": "ソード",
    "WR05": "大剣", "WR06": "ブレード", "WR07": "マチェット",
    "WR08": "アックス", "WR09": "アックス", "WR10": "アックス", "WR11": "アックス", "WR12": "アックス",
    "WR13": "アックス", "WR14": "アックス", "WR15": "両手武器", "WR16": "アックス", "WR17": "アックス",
    "WR18": "クロー", "WR19": "クロー", "WR20": "クロー", "WR21": "クロー", "WR22": "クロー",
    "WR23": "クロー", "WR24": "クロー", "WR25": "クロー", "WR26": "クロー", "WR27": "クロー", "WR28": "ランス",
    "WR29": "ブレード", "WR30": "ブレード", "WR31": "ブレード", "WR32": "ブレード", "WR33": "ブレード",
    "WR34": "レイピア", "WR35": "レイピア", "WR36": "ブレード", "WR37": "ブレード", "WR38": "ブレード", "WR39": "ブレード", "WR40": "ブレード", "WR41": "両手武器", "WR42": "両手武器", "WR43": "両手武器",
    "WL01": "シールド", "WL02": "シールド", "WL03": "シールド", "WL04": "シールド",
    "WL05": "シールド", "WL06": "シールド", "WL07": "シールド", "WL08": "シールド", "WL09": "シールド",
    "WL10": "シールド", "WL11": "シールド", "WL12": "シールド", "WL13": "シールド", "WL14": "シールド", "WL15": "シールド"
}

static func equipment_lines(id: String) -> String:
    if not PROTOTYPES.has(id):
        return id
    var record: Dictionary = PROTOTYPES[id]
    var title: String = record["name"]
    var part_label := str(record.get("category_label", PART_LABELS.get(record["slot"], "")))
    var category := str(WEAPON_CLASSES.get(id, part_label))
    if category.is_empty() or VALIDATION_EXCLUSIVE_ORDER.has(id):
        return title
    var base_name := title.trim_suffix(category).strip_edges()
    return base_name + "\n" + category

static func display_name(id: String) -> String:
    var record: Dictionary = spec(id)
    if record.is_empty():
        return ""
    return id + " " + str(record["name"])

## Canonical, per-save-profile item identity: BLUEPRINT-0001, -0002, ...
## Blueprint IDs are fixed even when translated display names change.
## Serial numbers are never reused, including after future item dismantling.
static func uid_for(blueprint: String, serial: int) -> String:
    if not valid(blueprint) or serial <= 0 or serial > MAX_SERIAL:
        return ""
    return "%s-%04d" % [blueprint, serial]


static func valid_uid(uid: String, expected_blueprint: String = "") -> bool:
    var blueprint: String = uid.get_slice("-", 0)
    if not valid(blueprint) or (
            not expected_blueprint.is_empty() and expected_blueprint != blueprint):
        return false
    if not uid.begins_with(blueprint + "-"):
        return false
    var number_text: String = uid.substr(blueprint.length() + 1)
    if not number_text.is_valid_int():
        return false
    return uid == uid_for(blueprint, int(number_text))


static func display_instance(uid: String) -> String:
    if not valid_uid(uid):
        return ""
    var blueprint: String = uid.get_slice("-", 0)
    return str(PROTOTYPES[blueprint]["name"]) + "  " + uid
