extends RefCounted
## 組み替えた時に、つなぎ目に残った隙間を閉じる量(mm)。ほかの寄せが全部済んだ後に、最後に足す。
## 手で書かず、道具(付け替えテストの「全部の組」)で測って作り直す。形を変えた機体の行は、測り直して消すか直す。
const ARMS := {
    "BLD": {"CRW": 33, "D02": 9, "VSP": 15, "WHT": 11},
    "D02": {"AST": 11, "VSP": 21},
    "MNO": {"VSP": 9},
    "NEON": {"D02": 25, "PAK": 33, "VAL": 5, "WHT": 25},
    "RBD": {"FLR": 7},
    "RBG": {"D02": 7},
    "RNG": {"PAK": 11},
    "SPK": {"PAK": 19},
    "TAL": {"VSP": 5},
    "TAR": {"D02": 9, "HKG": 7, "VSP": 15, "WHT": 11},
    "VAL": {"D02": 5, "WHT": 9},
    "WHL": {"VSP": 13, "WHT": 9},
    "WHT": {"AST": 7, "VSP": 15},
} # {胴: {腕: 両肩を内へ寄せる量}}
const PACK := {
    "AST": {"FIN": [0, 0, -9], "LPS": [0, 0, -49], "MAK": [-31, -2, -35]},
    "BAN": {"MAK": [-12, 0, -20]},
    "BLD": {"BEN": [0, 0, -11], "LPS": [0, 0, -29], "PAK": [0, 0, -13], "SOH": [0, -3, -14]},
    "DME": {"BEN": [0, 0, -13]},
    "DOM": {"AST": [0, 0, -5]},
    "FLR": {"BEN": [0, 0, -11], "PAK": [0, 0, -43]},
    "GRN": {"AST": [0, 0, -9], "BEN": [0, 0, -37]},
    "HKG": {"RIN": [0, 0, -33]},
    "HWK": {"BEN": [0, 0, -11]},
    "IVR": {"ORG": [0, 0, -5]},
    "KRG": {"BEN": [0, 0, -21], "MAK": [0, 0, -13], "RBA": [0, 0, -9], "RBH": [0, 0, -19], "WHT": [0, 0, -13]},
    "MAR": {"KAM": [0, 0, -11]},
    "NEON": {"AST": [0, 0, -31], "BEN": [0, 0, -7], "KAM": [0, -68, -78], "LNX": [0, 0, -19], "MAK": [-200, 0, -230], "PAK": [0, 0, -13], "RBA": [0, 0, -21], "RBC": [0, 0, -9], "RBD": [0, 0, -57], "RBG": [0, 0, -17], "RIN": [0, 0, -103], "SND": [0, 0, -25], "SOH": [0, -12, -86], "SUI": [0, 0, -23], "SWF": [0, 0, -53]},
    "PAK": {"RIN": [0, 0, -27]},
    "R07": {"AST": [0, 0, -27], "FIN": [0, 0, -13]},
    "RBA": {"SOH": [0, -12, 0]},
    "RBC": {"BEN": [0, 0, -17], "FIN": [0, 0, -13], "LPS": [0, 0, -53], "PAK": [0, 0, -9]},
    "RBH": {"FIN": [0, 0, -17], "LPS": [0, 0, -39], "PAK": [0, 0, -13], "SOH": [0, -32, 0]},
    "RNG": {"SOH": [0, 0, -19]},
    "SPK": {"BEN": [0, 0, -7], "LPS": [0, 0, -25]},
    "SUI": {"PAK": [0, 0, -23]},
    "TAL": {"BEN": [0, 0, -9], "LPS": [0, 0, -41]},
    "TAR": {"FIN": [0, 0, -9], "GAI": [0, 0, -8], "LPS": [0, 0, -25]},
    "TWN": {"KAM": [0, 0, -23]},
    "VAL": {"BEN": [0, 0, -11]},
    "VSP": {"RIN": [0, 0, -21]},
    "WHL": {"BEN": [0, 0, -14], "RBA": [0, 0, -7]},
} # {胴: {背部: [右, 上, 後ろ]へ動かす量}}
const S13_WIDE := {"AST": 78, "KRG": 78, "TAR": 77, "BAN": 93, "NEON": 54} # {胴: モノリスの背部(左右に分かれている)の幅の割合 %}
const HEAD := {
    "AST": {"KRG": 22},
    "MAK": {"KRG": 18},
    "RBG": {"KRG": 8},
    "SUI": {"KRG": 16},
    "VSP": {"KRG": 14, "TIN": 14},
} # {胴: {頭: 下げる量}}
const WAIST := {
    "D02": {"AST": 12, "LPS": 10},
    "WHT": {"AST": 14, "LPS": 10},
} # {胴: {脚: 胴から上を下げる量}}

static func arms(torso: String, set_id: String) -> float:
    return ARMS.get(torso, {}).get(set_id, 0) * 0.001

static func pack(torso: String, set_id: String) -> Vector3:
    var move: Array = PACK.get(torso, {}).get(set_id, [0, 0, 0])
    return Vector3(move[0], move[1], move[2]) * 0.001

static func head(torso: String, set_id: String) -> float:
    return HEAD.get(torso, {}).get(set_id, 0) * 0.001

static func waist(torso: String, set_id: String) -> float:
    return WAIST.get(torso, {}).get(set_id, 0) * 0.001
