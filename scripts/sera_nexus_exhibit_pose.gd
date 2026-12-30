extends RefCounted
## NEXUS editor pose and sole contact baked from the visible equipment meshes.
## Offsets are stand-local meters at the NEXUS display scale of 1.35.
const UPPER := {
    "Chest": Quaternion(-0.056692794, 0.0, 0.0, 0.998391688),
    "Forearm_L": Quaternion(-0.048038103, -0.244333625, 0.022017762, 0.968250275),
    "Forearm_R": Quaternion(-0.048038103, 0.244333625, -0.022017762, 0.968250275),
    "Hand_L": Quaternion(0.043577871, 0.001902651, 0.043577871, 0.998097349),
    "Hand_R": Quaternion(0.045369685, 0.032152813, -0.062526546, 0.996492982),
    "Head": Quaternion(0.216439635, 0.0, 0.0, 0.976296008),
    "Neck": Quaternion(-0.224951059, 0.0, 0.0, 0.974370062),
    "Shoulder_L": Quaternion(-0.036185380, 0.049085543, -0.053766530, 0.996689737),
    "Shoulder_R": Quaternion(-0.036185380, -0.049085543, 0.053766530, 0.996689737),
    "Torso": Quaternion(-0.078459099, 0.0, 0.0, 0.996917307),
    "UpperArm_L": Quaternion(-0.044857793, 0.022783671, 0.533884346, 0.844059348),
    "UpperArm_R": Quaternion(-0.044857793, -0.022783671, -0.533884346, 0.844059348),
    "Waist": Quaternion(0.152123377, 0.0, 0.0, 0.988361537),
}

# The visible WHT and R07 soles are horizontal with this common stance.
const WHT_R07_LEG_ROTATIONS := {
    "Foot_L": Quaternion(-0.003207487, 0.010532060, 0.084827043, 0.996334851),
    "Foot_R": Quaternion(-0.003207489, -0.010532060, -0.084827043, 0.996334851),
    "LowerLeg_L": Quaternion(0.108866878, 0.0, 0.0, 0.994056344),
    "LowerLeg_R": Quaternion(0.108866878, 0.0, 0.0, 0.994056344),
    "Thigh_L": Quaternion(-0.264244825, 0.127915218, -0.090082206, 0.951681435),
    "Thigh_R": Quaternion(-0.264244825, -0.127915218, 0.090082206, 0.951681435),
}

const LEGS := {
    "A": {
        "stand_offset_y": 0.069836408,
        "rotations": {
            "Foot_L": Quaternion(-0.011153406, 0.009816395, 0.073792838, 0.997162879),
            "Foot_R": Quaternion(-0.011153406, -0.009816395, -0.073792838, 0.997162879),
            "LowerLeg_L": Quaternion(0.108866878, 0.0, 0.0, 0.994056344),
            "LowerLeg_R": Quaternion(0.108866878, 0.0, 0.0, 0.994056344),
            "Thigh_L": Quaternion(-0.254802644, 0.116371632, -0.079768375, 0.956645370),
            "Thigh_R": Quaternion(-0.254802644, -0.116371632, 0.079768375, 0.956645370),
        },
    },
    "ARIA": {
        "stand_offset_y": 0.103899088,
        "rotations": {
            "Foot_L": Quaternion(0.009120476, 0.011813716, 0.084618427, 0.996301651),
            "Foot_R": Quaternion(0.009144462, -0.011816246, -0.084617995, 0.996301413),
            "LowerLeg_L": Quaternion(0.108866878, 0.0, 0.0, 0.994056344),
            "LowerLeg_R": Quaternion(0.108866878, 0.0, 0.0, 0.994056344),
            "Thigh_L": Quaternion(-0.264244825, 0.127915218, -0.090082206, 0.951681435),
            "Thigh_R": Quaternion(-0.264244825, -0.127915218, 0.090082206, 0.951681435),
        },
    },
    "B": {
        "stand_offset_y": 0.069836408,
        "rotations": {
            "Foot_L": Quaternion(-0.011153406, 0.009816395, 0.073792838, 0.997162879),
            "Foot_R": Quaternion(-0.011153406, -0.009816395, -0.073792838, 0.997162879),
            "LowerLeg_L": Quaternion(0.108866878, 0.0, 0.0, 0.994056344),
            "LowerLeg_R": Quaternion(0.108866878, 0.0, 0.0, 0.994056344),
            "Thigh_L": Quaternion(-0.254802644, 0.116371632, -0.079768375, 0.956645370),
            "Thigh_R": Quaternion(-0.254802644, -0.116371632, 0.079768375, 0.956645370),
        },
    },
    "C": {
        "stand_offset_y": -0.088335355,
        "rotations": {
            "Bird_Foot_L": Quaternion(0.027631484, 0.157593787, 0.043529227, 0.986157179),
            "Bird_Foot_R": Quaternion(0.027631495, -0.157593787, -0.043529227, 0.986157179),
            "Bird_LowerLeg_L": Quaternion(0.442288667, 0.0, 0.0, 0.896872759),
            "Bird_LowerLeg_R": Quaternion(0.442288667, 0.0, 0.0, 0.896872759),
            "Bird_Thigh_L": Quaternion(-0.441341907, 0.058658704, -0.088135712, 0.891071618),
            "Bird_Thigh_R": Quaternion(-0.441341907, -0.058658704, 0.088135712, 0.891071618),
        },
    },
    "D": {
        "stand_offset_y": 0.069836529,
        "rotations": {
            "Foot_L": Quaternion(-0.011153454, 0.009816390, 0.073792897, 0.997162879),
            "Foot_R": Quaternion(-0.011153453, -0.009816390, -0.073792897, 0.997162879),
            "LowerLeg_L": Quaternion(0.108866878, 0.0, 0.0, 0.994056344),
            "LowerLeg_R": Quaternion(0.108866878, 0.0, 0.0, 0.994056344),
            "Thigh_L": Quaternion(-0.254802644, 0.116371632, -0.079768375, 0.956645370),
            "Thigh_R": Quaternion(-0.254802644, -0.116371632, 0.079768375, 0.956645370),
        },
    },
    "WHT": {
        "stand_offset_y": 0.099831901,
        "rotations": WHT_R07_LEG_ROTATIONS,
    },
    "S04": {
        # Project thigh swing onto the S04 bind plane, then relevel each sole.
        # Current S04 sole minimum = -0.0613213 m in the static rig.
        # At NEXUS display scale 1.35 the pad surface is +0.010 m.
        "stand_offset_y": 0.09278375,
        "rotations": {
            "Thigh_L": Quaternion(-0.282054287, 0.050486395, -0.079667092, 0.954751097),
            "LowerLeg_L": Quaternion(0.052975191, 0.000000000, 0.000000000, 0.998595829),
            "Foot_L": Quaternion(0.069659577, 0.083990681, 0.085053796, 0.990383239),
            "Thigh_R": Quaternion(-0.282054287, -0.050486395, 0.079667092, 0.954751097),
            "LowerLeg_R": Quaternion(0.052975191, 0.000000000, 0.000000000, 0.998595829),
            "Foot_R": Quaternion(0.069659575, -0.083990681, -0.085053796, 0.990383239),
        },
    },
    "S01": {
        # Heel plane is 0.358 mm higher than S13 in the same WHT stance.
        "stand_offset_y": 0.099300947,
        "rotations": WHT_R07_LEG_ROTATIONS,
    },
    "PAK": {
        "stand_offset_y": 0.099784144,
        "rotations": WHT_R07_LEG_ROTATIONS,
    },
    "ORG": {
        "stand_offset_y": 0.099784144,
        "rotations": WHT_R07_LEG_ROTATIONS,
    },
    "R07": {
        "stand_offset_y": 0.000000000,
        "rotations": {
            "Thigh_L": Quaternion(-0.095846901, 0.004450150, -0.026020689, 0.995045975),
            "LowerLeg_L": Quaternion(-0.153877607, 0.000000000, 0.000000000, 0.988089916),
            "Foot_L": Quaternion(0.097259747, 0.002432209, 0.024880970, 0.994945005),
            "Thigh_R": Quaternion(-0.095847232, -0.004450172, 0.026020731, 0.995045942),
            "LowerLeg_R": Quaternion(-0.153876995, 0.000000000, 0.000000000, 0.988090011),
            "Foot_R": Quaternion(0.097259468, -0.002432206, -0.024881008, 0.994945032),
        },
    },
    "FIN": {
        "stand_offset_y": 0.099784144,
        "rotations": WHT_R07_LEG_ROTATIONS,
    },
    "S13": {
        "stand_offset_y": 0.099784144, # measured NEXUS sole -0.066506773m at display scale 1.35
        "rotations": WHT_R07_LEG_ROTATIONS,
    },
    "AST": {
        "stand_offset_y": 0.0998,
        "rotations": WHT_R07_LEG_ROTATIONS,
    },
    "MAR": {
        "stand_offset_y": 0.0935,
        "rotations": WHT_R07_LEG_ROTATIONS,
    },
    "TWN": {
        "stand_offset_y": 0.0935,
        "rotations": WHT_R07_LEG_ROTATIONS,
    },
    "SUI": {
        "stand_offset_y": 0.0935, # measured NEXUS sole at display scale 1.35
        "rotations": WHT_R07_LEG_ROTATIONS,
    },
    "HWK": {
        "stand_offset_y": 0.0998,
        "rotations": WHT_R07_LEG_ROTATIONS,
    },
    "DOM": {
        "stand_offset_y": 0.0998,
        "rotations": WHT_R07_LEG_ROTATIONS,
    },
    "GRN": {
        "stand_offset_y": 0.0998,
        "rotations": WHT_R07_LEG_ROTATIONS,
    },
    "RIN": {
        "stand_offset_y": 0.0998,
        "rotations": WHT_R07_LEG_ROTATIONS,
    },
    "VAL": {
        "stand_offset_y": 0.0998,
        "rotations": WHT_R07_LEG_ROTATIONS,
    },
    "OBS": {
        "stand_offset_y": 0.0998,
        "rotations": WHT_R07_LEG_ROTATIONS,
    },
    "SND": {
        "stand_offset_y": 0.0998,
        "rotations": WHT_R07_LEG_ROTATIONS,
    },
    "SWF": {
        "stand_offset_y": 0.0998,
        "rotations": WHT_R07_LEG_ROTATIONS,
    },
    "RNG": {
        "stand_offset_y": 0.0935,
        "rotations": WHT_R07_LEG_ROTATIONS,
    },
    "MNO": {
        "stand_offset_y": 0.0935,
        "rotations": WHT_R07_LEG_ROTATIONS,
    },
    "SPK": {
        "stand_offset_y": 0.0935,
        "rotations": WHT_R07_LEG_ROTATIONS,
    },
    "TAL": {
        "stand_offset_y": 0.0935,
        "rotations": WHT_R07_LEG_ROTATIONS,
    },
    "BLD": {
        "stand_offset_y": 0.0935,
        "rotations": WHT_R07_LEG_ROTATIONS,
    },
    "WHL": {
        "stand_offset_y": 0.0935,
        "rotations": WHT_R07_LEG_ROTATIONS,
    },
    "IVR": {
        "stand_offset_y": 0.0935, # measured NEXUS sole at display scale 1.35
        "rotations": WHT_R07_LEG_ROTATIONS,
    },
    "RBA": {
        "stand_offset_y": 0.0935,
        "rotations": WHT_R07_LEG_ROTATIONS,
    },
    "RBC": {
        "stand_offset_y": 0.0935,
        "rotations": WHT_R07_LEG_ROTATIONS,
    },
    "RBD": {
        "stand_offset_y": 0.0935,
        "rotations": WHT_R07_LEG_ROTATIONS,
    },
    "RBG": {
        "stand_offset_y": 0.0935,
        "rotations": WHT_R07_LEG_ROTATIONS,
    },
    "HKG": {
        "stand_offset_y": 0.0935,
        "rotations": WHT_R07_LEG_ROTATIONS,
    },
    "RAI": {
        "stand_offset_y": 0.0935,
        "rotations": WHT_R07_LEG_ROTATIONS,
    },
    "TAR": {
        "stand_offset_y": 0.0935,
        "rotations": WHT_R07_LEG_ROTATIONS,
    },
    "FUJ": {
        "stand_offset_y": 0.0935,
        "rotations": WHT_R07_LEG_ROTATIONS,
    },
    "CRW": {
        "stand_offset_y": 0.0935,
        "rotations": WHT_R07_LEG_ROTATIONS,
    },
    "SHR": {
        "stand_offset_y": 0.0935,
        "rotations": WHT_R07_LEG_ROTATIONS,
    },
    "FLR": {
        "stand_offset_y": 0.0935,
        "rotations": {
            "Chest": Quaternion(0.013089596, 0.000000000, 0.000000000, 0.999914328),
            "Foot_L": Quaternion(-0.013080805, -0.000479651, 0.036640569, 0.999242779),
            "Foot_R": Quaternion(-0.013080805, 0.000479651, -0.036640569, 0.999242779),
            "LowerLeg_L": Quaternion(0.039154383, 0.002875318, 0.000000000, 0.999229036),
            "LowerLeg_R": Quaternion(0.039154383, -0.002875318, -0.000000000, 0.999229036),
            "Thigh_L": Quaternion(-0.028952774, 0.077423271, -0.034465790, 0.995981668),
            "Thigh_R": Quaternion(-0.028952774, -0.077423271, 0.034465790, 0.995981668),
            "Torso": Quaternion(-0.008726535, 0.000000000, 0.000000000, 0.999961923),
            "Waist": Quaternion(0.000000000, 0.000000000, 0.000000000, 1.000000000),
        },
    },
    "LPS": {
        "stand_offset_y": 0.0935,
        "rotations": WHT_R07_LEG_ROTATIONS,
    },
    "LNX": {
        "stand_offset_y": 0.0935,
        "rotations": WHT_R07_LEG_ROTATIONS,
    },
    "RBH": {
        "stand_offset_y": 0.0935,
        "rotations": WHT_R07_LEG_ROTATIONS,
    },
    "GAI": {
        "stand_offset_y": 0.0998,
        "rotations": WHT_R07_LEG_ROTATIONS,
    },
    "KAM": {
        "stand_offset_y": 0.0998,
        "rotations": WHT_R07_LEG_ROTATIONS,
    },
    "BEN": {
        "stand_offset_y": 0.0998,
        "rotations": WHT_R07_LEG_ROTATIONS,
    },
    "BAN": {
        "stand_offset_y": 0.0998,
        "rotations": WHT_R07_LEG_ROTATIONS,
    },
    "MAK": {
        "stand_offset_y": 0.0998,
        "rotations": WHT_R07_LEG_ROTATIONS,
    },
    "DME": {
        "stand_offset_y": 0.0998,
        "rotations": WHT_R07_LEG_ROTATIONS,
    },
    "SOH": {
        "stand_offset_y": 0.09,
        "rotations": WHT_R07_LEG_ROTATIONS,
    },
    "KRG": {
        "stand_offset_y": 0.0998,
        "rotations": WHT_R07_LEG_ROTATIONS,
    },
    "TIN": {
        "stand_offset_y": 0.0998,
        "rotations": WHT_R07_LEG_ROTATIONS,
    },
}
