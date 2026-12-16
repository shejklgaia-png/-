## Film-only distance/footfall anchors for the longer rescue approach.
extends RefCounted
const S=preload("res://opening/cinema/score.gd")
const START:=72.482
const FINISH:=75.732
# Heel contact, settlement to full sole, unload and foot. Coordinates
# and body keys are stored separately in D02_RescueLongStride.
const STEPS:=[
    [72.535,72.588,72.868,"R"],
    [73.126,73.179,73.483,"L"],
    [73.760,73.833,74.115,"R"],
    [74.371,74.454,74.735,"L"],
    [74.997,75.062,75.276,"R"],
    [75.703,75.728,75.731,"L"]]
static func offset(t:float)->Vector3:
    # Get farther in the first two seconds. The final planted approach
    # returns to the original path before the fixed push/airborne marks.
    return Vector3.FORWARD*.325*S.hold(t,72.560,73.345,74.620,75.718)
