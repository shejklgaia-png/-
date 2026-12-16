## Film-only distance/footfall anchors for the longer rescue approach.
extends RefCounted
const S=preload("res://opening/cinema/score.gd")
const START:=72.482
const FINISH:=75.732
# Heel contact, settlement to full sole, unload and foot. Coordinates
# and body keys are stored separately in D02_RescueLongStride.
# D02_Urgency supplied the escape take's heel-return / compression phase;
# these rescue-only pins leave the pickup, camera time and launch intact.
const STEPS:=[
    [72.535,72.588,72.733,"R"],
    [72.848,72.893,73.027,"L"],
    [73.174,73.215,73.349,"R"],
    [73.512,73.557,73.692,"L"],
    [73.849,73.893,74.035,"R"],
    [74.190,74.233,74.392,"L"],
    [74.510,74.550,74.704,"R"],
    [74.829,74.870,75.021,"L"],
    [75.034,75.063,75.276,"R"],
    [75.703,75.728,75.731,"L"]]
static func offset(t:float)->Vector3:
    # Get farther in the first two seconds. The final planted approach
    # returns to the original path before the fixed push/airborne marks.
    return Vector3.FORWARD*.325*S.hold(t,72.560,73.345,74.620,75.718)
