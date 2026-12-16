## Film-only treatment for the existing rain plates.
## Exposure is optically downstream of the approved cel bands. These are
## fixed cut cues, never clocks, and do not touch optics, lamp geometry or VFX.
extends RefCounted

static func at(cut:String)->Vector3:
    match cut:
        "06B":
            # Spare the white bevel from becoming the brightest character.
            # The actual detector is an emissive source, not part of this fill.
            return Vector3(.89,.93,.975)
        "09B":
            # Upward-reading neutral reflection from the open gray sky.
            # Enough to separate the small runner, without lighting the pod.
            return Vector3(1.045,1.060,1.065)
    return Vector3.ONE
