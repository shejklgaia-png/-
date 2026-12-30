extends RefCounted
## 組み替えた時に首が長く見えすぎないよう、頭と首をまとめて下げる量(mm)。{胴: {頭: 量}}
## 見える首(正面から見た、あごから襟まで)は 6cm まで。元の機体の組み合わせは変えない。
## 手で書かず、tools/neck_cap で作り直す。機体を足した時と、頭や胴の形・首の高さを変えた時に行う。
const DROP := {
    "ARIA": {"BAN": 24, "DOM": 16, "HWK": 18, "KAM": 26, "OBS": 2, "RIN": 22, "SND": 14, "VAL": 18, "WHL": 12},
    "AST": {"BAN": 40, "BLD": 4, "DOM": 84, "HKG": 10, "HWK": 24, "IVR": 38, "KAM": 30, "LNX": 2, "OBS": 46, "PAK": 10, "RIN": 58, "RNG": 16, "SND": 24, "TIN": 6, "TWN": 9, "VAL": 28, "WHL": 34},
    "BAN": {"HWK": 10, "OBS": 2, "RIN": 20, "SND": 12, "VAL": 18, "WHL": 12},
    "BEN": {"BAN": 16, "HWK": 8, "RIN": 18, "SND": 10, "VAL": 12, "WHL": 4},
    "BLD": {"BAN": 18, "DOM": 20, "HWK": 26, "KAM": 8, "OBS": 8, "RIN": 30, "SND": 22, "VAL": 22, "WHL": 16},
    "C": {"ARIA": 8, "BAN": 12, "DOM": 66, "HKG": 36, "HWK": 52, "OBS": 46, "RBG": 12, "RIN": 58, "S04": 22, "SND": 58, "SWF": 22, "TIN": 6, "VAL": 48},
    "D02": {"BAN": 14, "RIN": 8, "VAL": 6},
    "DME": {"BAN": 16, "RIN": 10, "SND": 2, "VAL": 8, "WHL": 2},
    "DOM": {"BAN": 14, "RIN": 8, "VAL": 6},
    "FIN": {"BAN": 20, "HWK": 8, "RIN": 18, "SND": 10, "VAL": 16, "WHL": 10},
    "FUJ": {"BAN": 14, "RIN": 8, "VAL": 6},
    "GAI": {"BAN": 22, "BLD": 4, "DOM": 32, "HKG": 8, "HWK": 42, "KAM": 18, "OBS": 34, "RBG": 6, "RIN": 40, "SND": 44, "VAL": 32, "WHL": 24},
    "GRN": {"BAN": 48, "D02": 24, "DOM": 50, "FIN": 22, "HKG": 4, "HWK": 36, "IVR": 26, "KAM": 32, "LNX": 6, "OBS": 28, "PAK": 8, "RBG": 2, "RIN": 38, "RNG": 6, "SHR": 24, "SND": 38, "TIN": 2, "TWN": 2, "VAL": 34, "VSP": 2, "WHL": 38, "WHT": 24},
    "HKG": {"BAN": 4},
    "HWK": {"BAN": 4},
    "IVR": {"BAN": 18, "BLD": 14, "DOM": 84, "HKG": 50, "HWK": 48, "KAM": 40, "OBS": 34, "RBG": 12, "RIN": 58, "S04": 12, "SND": 54, "TIN": 6, "VAL": 38, "WHL": 32},
    "KRG": {"ARIA": 6, "BAN": 46, "BLD": 20, "D02": 10, "DOM": 74, "FIN": 6, "HKG": 30, "HWK": 42, "IVR": 38, "KAM": 40, "OBS": 32, "RBG": 10, "RBH": 6, "RIN": 44, "RNG": 16, "S04": 8, "SND": 46, "SWF": 12, "TIN": 6, "TWN": 10, "VAL": 40, "VSP": 16, "WHL": 64, "WHT": 10},
    "LNX": {"BAN": 28, "BLD": 24, "DOM": 68, "HKG": 34, "HWK": 48, "IVR": 2, "KAM": 48, "OBS": 46, "RBG": 12, "RIN": 58, "SHR": 22, "SND": 56, "SWF": 6, "TIN": 6, "VAL": 36, "WHL": 44},
    "MAK": {"BAN": 12, "DOM": 2, "WHL": 14},
    "MAR": {"BAN": 22, "DOM": 8, "HWK": 12, "KAM": 4, "RIN": 16, "SND": 8, "VAL": 14, "WHL": 8},
    "MNO": {"ARIA": 27, "BAN": 18, "BLD": 30, "DOM": 84, "HKG": 50, "HWK": 52, "KAM": 78, "OBS": 46, "RBG": 12, "RIN": 58, "S04": 28, "SND": 58, "SWF": 22, "TIN": 6, "VAL": 48, "WHL": 68},
    "NEON": {"BAN": 20, "BLD": 22, "DOM": 74, "HKG": 50, "HWK": 52, "KAM": 50, "OBS": 46, "RBG": 12, "RIN": 58, "S04": 18, "SND": 58, "TIN": 6, "VAL": 40, "WHL": 36},
    "OBS": {"BAN": 14, "RIN": 8, "VAL": 6},
    "RAI": {"BAN": 8, "RIN": 10, "SND": 2, "VAL": 4},
    "RBA": {"BAN": 22, "DOM": 14, "HWK": 18, "KAM": 24, "OBS": 6, "RIN": 24, "SND": 16, "VAL": 20, "WHL": 14},
    "RBC": {"BAN": 4, "DOM": 84, "HKG": 50, "HWK": 40, "KAM": 60, "RBG": 12, "RIN": 26, "S04": 8, "SND": 20, "TIN": 6, "VAL": 8},
    "RBD": {"TIN": 6},
    "RBH": {"BAN": 8, "DOM": 18, "HWK": 6, "KAM": 10, "RIN": 8, "TIN": 6, "VAL": 4},
    "RNG": {"DOM": 16},
    "S01": {"BAN": 26, "D": 54, "DOM": 24, "HWK": 8, "IVR": 16, "KAM": 22, "PAK": 4, "RIN": 4, "SND": 12, "VAL": 12, "WHL": 26},
    "SOH": {"BAN": 14, "HWK": 8, "RIN": 12, "SND": 4, "VAL": 8, "WHL": 2},
    "SPK": {"BAN": 18, "BLD": 30, "DOM": 84, "HKG": 50, "HWK": 52, "KAM": 30, "OBS": 46, "RBG": 12, "RIN": 58, "S04": 28, "SND": 58, "SWF": 22, "TIN": 6, "VAL": 44, "WHL": 50},
    "SUI": {"BAN": 38, "BLD": 18, "DOM": 54, "HKG": 20, "HWK": 52, "IVR": 22, "KAM": 34, "OBS": 46, "PAK": 6, "RBG": 12, "RIN": 38, "RNG": 4, "S04": 2, "SND": 58, "SWF": 8, "VAL": 48, "VSP": 6, "WHL": 52},
    "SWF": {"BAN": 8, "DOM": 56, "HWK": 18, "KAM": 15, "RIN": 16, "SND": 8, "TIN": 6, "VAL": 8},
    "TAR": {"BAN": 6, "DOM": 4, "HWK": 12, "RIN": 12, "SND": 2, "VAL": 2},
    "VAL": {"BAN": 2},
    "VSP": {"BAN": 28, "DOM": 14, "HWK": 6, "IVR": 14, "KAM": 24, "RIN": 4, "SND": 10, "VAL": 10, "WHL": 26},
    "WHL": {"BAN": 18, "BLD": 8, "DOM": 56, "HKG": 24, "HWK": 46, "KAM": 20, "OBS": 26, "RBG": 12, "RIN": 58, "S04": 2, "SND": 48, "TIN": 6, "VAL": 32},
    "WHT": {"BAN": 14, "RIN": 8, "VAL": 6},
}

static func drop(head: String, torso: String) -> float:
    return DROP.get(torso, {}).get(head, 0) * 0.001
