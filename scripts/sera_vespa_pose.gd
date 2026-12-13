extends RefCounted
## VESPA R10 Clean. Local rotations in the Standard rig basis, in metres.
## Both arms share the Standard T axes. The elbow and wrist retain the
## authored spacing even on another torso. Only the two shin yaw export
## artifacts are zeroed, leaving flexion on the hinge.
const SHOULDER_BIND := {
    "Shoulder_L": Vector3(-0.284339900, 0.150372950, 0.075978500),
    "UpperArm_L": Vector3(-0.059007650, -0.039261950, -0.017047550),
    "Shoulder_R": Vector3(0.284339900, 0.150372950, 0.075978500),
    "UpperArm_R": Vector3(0.059007650, -0.039261950, -0.017047550),
}
const ARM_BIND := {
    "Forearm_L": Vector3(-0.484516500, 0.0, 0.0),
    "Hand_L": Vector3(-0.708000150, 0.0, 0.067999750),
    "Forearm_R": Vector3(0.484516500, 0.0, 0.0),
    "Hand_R": Vector3(0.708000150, 0.0, 0.067999750),
}
const EXHIBIT := {
    "Shoulder_L": Quaternion(-0.033393475, -0.001858692, -0.055543638, 0.997895949),
    "UpperArm_L": Quaternion(-0.196788804, -0.069340424, 0.585205788, 0.783581686),
    "Forearm_L": Quaternion(0.0, -0.325568154, 0.0, 0.945518576),
    "Hand_L": Quaternion(0.0, 0.0, 0.052335956, 0.998629535),
    "Shoulder_R": Quaternion(-0.033393475, 0.001858692, 0.055543638, 0.997895949),
    "UpperArm_R": Quaternion(-0.196788804, 0.069340424, -0.585205788, 0.783581686),
    "Forearm_R": Quaternion(0.0, 0.325568154, 0.0, 0.945518576),
    "Hand_R": Quaternion(0.0, 0.0, -0.052335956, 0.998629535),
}
const UPPER := {
    "Torso": Quaternion(-0.080430133, -0.237625627, -0.052768243, 0.966581899),
    "Chest": Quaternion(-0.147217958, 0.062133880, 0.088061747, 0.983214820),
    "Neck": Quaternion(-0.297718316, 0.019143250, -0.007381551, 0.954433263),
    "Head": Quaternion(0.236845618, 0.193841121, 0.099160828, 0.946835204),
    "Shoulder_L": Quaternion(-0.044591032, -0.006296164, -0.119574791, 0.991803341),
    "UpperArm_L": Quaternion(0.048183707, 0.045512908, 0.396646791, 0.915575354),
    "Forearm_L": Quaternion(0.0, -0.941176015, 0.0, 0.337916718),
    "Hand_L": Quaternion(-0.044465493, -0.053038401, -0.015129386, 0.997487268),
    "Shoulder_R": Quaternion(0.032386632, 0.001270547, 0.185087289, 0.982187450),
    "UpperArm_R": Quaternion(0.077679958, 0.200265372, -0.568104548, 0.794428617),
    "Forearm_R": Quaternion(0.0, 0.911762044, 0.0, 0.410718853),
    "Hand_R": Quaternion(0.001369996, 0.052318022, -0.026141074, 0.998287329),
}
const STANCE := {
    "Waist": Quaternion(0.171627188, -0.149812290, 0.026415951, 0.973346076),
    "Thigh_L": Quaternion(0.396794258, -0.067827051, -0.188588352, 0.895761264),
    "LowerLeg_L": Quaternion(-0.575235104, 0.0, 0.0, 0.817988126),
    "Foot_L": Quaternion(0.005958431, 0.063354720, 0.124900914, 0.990126476),
    "Thigh_R": Quaternion(0.134086149, -0.066603822, 0.092207582, 0.984419929),
    "LowerLeg_R": Quaternion(-0.535707530, 0.0, 0.0, 0.844403602),
    "Foot_R": Quaternion(0.262384757, -0.027924357, -0.137739199, 0.954673967),
}
const WAIST_HEIGHT := 0.921539303
