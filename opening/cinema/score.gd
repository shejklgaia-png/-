## Editorial master. Camera from/aim → camera to/aim, vertical FOV in degrees.
## One metre = one world unit. Positive Y up; hero faces -Z at the handoff.
extends RefCounted
const END := 89.0
const OUT := 97.0
const RESCUE_HIT := 76.55
# F40: the written wind-up crests into the forward sweep. Both edits share this clock.
const RESCUE_SWING_CUT := 76.4500032
# Leave the last tread contact and the lift into the air in the 10D view.
const RESCUE_PUSH_VIEW := 76.0955874
const RESCUE_AIR_FRAMING_START := 76.1875032
# Last .0078 authored seconds before F40: 1.30 seconds at 0.6% speed.
const RESCUE_FLOAT_CUT := 76.4422032
const RESCUE_FLOAT_SECONDS := 1.30
# Let the eye find the yellow jaw for the final quarter-second of the
# suspended take. The original float and strike clocks remain unchanged.
const RESCUE_WIDE_CUT := RESCUE_SWING_CUT - .25*(RESCUE_SWING_CUT-RESCUE_FLOAT_CUT)/RESCUE_FLOAT_SECONDS
const JUMP_START := 76.12
const JUMP_END := 77.06
const CRATE_SEEN := 69.22
const CRATE_SEEN_CLOSE := 69.79
const RESCUE_DECIDE := 70.74
const RESCUE_DOOR_INSERT := 71.105
# One low locked view: the eyes and the right fingers share the door edge.
const RESCUE_DOOR_EYE := Vector3(.255,.65,16.93)
const RESCUE_DOOR_AIM := Vector3(.236,1.055,18.550)
const RESCUE_DOOR_FOV := 71.
const BOOST_LIGHT := 72.551
# Two seconds, at source speed, in the same ignition shot.
const BOOST_RUN_CUT := BOOST_LIGHT + 2.0
const CRATE_RELEASE_VIEW := 76.646
const CRATE_LAND := 77.166
# The matched two-shot must retain both of Sera's feet and Crate's outside
# runner on the 9:16 plate. The approach and response keep the same lens.
const RESCUE_RESPONSE_FOV := 55.8
const REAR_VIEW_BEGIN := 31.16
const REAR_DAMAGE_VIEW := 31.378
const REAR_VIEW_END := 31.431
# Establish the rear quarter, then reframe the same side for the wound
# and the brief tap. Match the hull/rim rather than crossing the actors.
const REAR_VIEW_EYE := Vector3(1.58,1.66,-13.44)
const REAR_VIEW_AIM := Vector3(.109,.842,-11.073)
const REAR_DAMAGE_EYE := Vector3(1.52,1.28,-12.72)
const REAR_DAMAGE_AIM := Vector3(-.205,.647,-11.195)
const REAR_DAMAGE_FOV := 49.5
# One working side and comparable eye heights through the rear tack,
# handoff and track. Pull back to read the action; never reverse the insert.
const TRACK_VIEW_EYE := Vector3(-1.84,1.47,-13.04)
const TRACK_VIEW_AIM := Vector3(-.812,.708,-11.029)
const TRACK_VIEW_FOV := 51.5
const TRACK_PRESS_AIM := TRACK_VIEW_AIM + Vector3(-.062,-.028,.030)
const TRACK_PRESS_FOV := 48.0
const TRACK_PRESS_OUT := 32.726
const TRACK_TOOL_EYE := Vector3(-2.43,1.56,-10.63)
const TRACK_TOOL_AIM := Vector3(-1.087,.701,-10.035)
const TRACK_TOOL_FOV := 50.5
const BACK_SERVICE_CUT:=32.355
const BACK_CASE_CUT:=20.85
const BOX_CUT:=23.04
const BOX_END:=24.453
const CASE_GROUNDED_CUT:=21.955
# One bench-side view shares the rear opening, Sera and the workpiece.
const REPAIR_WIDE_EYE:=Vector3(-1.80,1.74,-8.93)
const REPAIR_WIDE_AIM:=Vector3(-.692,.722,-10.46)
const REPAIR_WIDE_FOV:=52.
const FLOOR := -0.0335
const REPACK_ESTABLISH := 34.237
const REPACK_CUT := 34.59
const HOME := Vector3(1.5, 0.0, 1.65)
const REUNION := Vector3(.475, 0.0, 1.30)
const REUNION_RUN_AT := 92.55
const REUNION_LOOK_AT := 93.92
const MACHINE := Vector3(0.0, 0.0, -10.0)

const SHOTS := [
    [0.0,1,"01A","鉄の谷に一体",Vector3(4.4,8.4,13.8),Vector3(-.4,4.04,2.2),Vector3(2.3,4.5,10),Vector3(.02,1.04,3.1),54.8],
    [4.8,1,"01B","手と屑板。頭は映さない",Vector3(0.938,1.29,1.618),Vector3(0.25,0.573,2.658),Vector3(1.424,0.823,1.761),Vector3(0.493,0.3,2.619),49.0],
    [7.05,1,"01C","振動に気づき、正面のまま少し見上げる",Vector3(1.38,1.49,1.42),Vector3(.36,1.43,3.38),Vector3(1.34,1.51,1.41),Vector3(.35,1.45,3.35),44.5],
    [8,2,"02A","金属の震え、鋼板へ",Vector3(0.68,1.43,4.53),Vector3(-0.01,1.25,2.87),Vector3(0.132,1.099,4.316),Vector3(-1.815,0.88,2.596),55],
    [10.6,2,"02B","片膝で、通り過ぎるのを見送る",Vector3(0.147,1.065,5.706),Vector3(-1.794,1.151,2.684),Vector3(-0.085,0.981,5.732),Vector3(-1.828,1.178,2.658),51.7],
    [14.5,2,"02C","遠ざかる重機。片膝から立ち、そのまま歩みを戻す",Vector3(0.128,1.262,5.489),Vector3(-1.802,1.22,2.665),Vector3(1.88,1.272,4.998),Vector3(-0.112,1.08,3.31),53.2],
    [16.5,3,"03Reach","あの切り欠きに爪を伸ばす",Vector3(2.94,1.015,2.348),Vector3(1.279,0.216,2.173),Vector3(2.94,1.015,2.348),Vector3(1.279,0.216,2.173),49.5],
    [17.176,3,"03A","足音に手が止まり、顔を上げる",Vector3(5.074,1.228,2.146),Vector3(1.059,0.786,2.045),Vector3(5.074,1.228,2.146),Vector3(1.059,0.786,2.045),59.5],
    [18.74,3,"03B","視線が脛へ落ちる",Vector3(1.91,0.926,2.63),Vector3(1.152,0.862,1.405),Vector3(1.91,0.926,2.63),Vector3(1.152,0.862,1.405),45],
    [19.58,3,"03C","脛の裂け目。上と下の両端が垂れている",Vector3(.62,.53,1.765),Vector3(.819,.367,2.310),Vector3(.535,.50,1.800),Vector3(.823,.369,2.312),48.],
    [BACK_CASE_CUT,3,"03DR","背の箱。フックが外れて足元に落ちる",Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,52.],
    [CASE_GROUNDED_CUT,3,"03D","床の同じ箱を振り返る",Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,58.],
    [BOX_CUT,3,"03Box","箱を探って溶接機を引き抜き、給電線を接続",Vector3(-3.0205093,1.7300000,-11.9625206),Vector3(-0.8222186,0.5370000,-12.2236005),Vector3(-3.0205093,1.7300000,-11.9625206),Vector3(-0.8222186,0.5370000,-12.2236005),48.0],
    [24.077,3,"03EC","置き台が溶接機を固定してから爪が開く",Vector3(-1.8451886,0.9240000,-11.7085458),Vector3(-0.9672592,0.5580000,-12.0942049),Vector3(-1.8451886,0.9240000,-11.7085458),Vector3(-0.9672592,0.5580000,-12.0942049),59.0],
    [BOX_END,3,"03F","左右の手で上下の端子をつかみ、二本を接合する",Vector3(-1.341,0.579,-11.996),Vector3(-1.274,0.447,-11.431),Vector3(-1.341,0.579,-11.996),Vector3(-1.274,0.447,-11.431),44.0],
    [24.668,3,"03FS","右手でつないだ線を脛の中に押し込む",Vector3(-1.307,.519,-11.704),Vector3(-1.354,.433,-11.358),Vector3(-1.307,.519,-11.704),Vector3(-1.354,.433,-11.358),39.],
    [24.9,4,"04A","箱の縁で薄い板の上端をつかむ",Vector3(-2.018,1.286,-12.343),Vector3(-0.837,0.556,-11.777),Vector3(-2.018,1.286,-12.343),Vector3(-0.837,0.556,-11.777),42.3],
    [26.147,4,"04AC","一枚の板から二辺を切り落とす",Vector3(-1.385,1.252,-11.817),Vector3(-0.971,0.578,-11.437),Vector3(-1.385,1.252,-11.817),Vector3(-0.971,0.578,-11.437),50.5],
    [28,4,"04B","縁を合わせ、そこから奥へ",Vector3(-0.605,0.793,-12.826),Vector3(-0.913,0.54,-11.495),Vector3(-1.071,0.54,-12.63),Vector3(-1.359,0.464,-11.247),50],
    [28.915,4,"04BR","口金を持ち上げて、脛のふちを留める",Vector3(-1.011,.962,-12.812),Vector3(-1.12,.461,-11.42),Vector3(-1.011,.962,-12.812),Vector3(-1.18,.44,-11.49),43.0],
    [REAR_VIEW_BEGIN,4,"04BX","切れ端を拾い箱へ戻すクレート。セラが背を見る",REAR_VIEW_EYE,REAR_VIEW_AIM,REAR_VIEW_EYE,REAR_VIEW_AIM,58.],
    [REAR_DAMAGE_VIEW,4,"04BD","セラの目線の先。背の裂けた縁と露出した配線",REAR_DAMAGE_EYE,REAR_DAMAGE_AIM,REAR_DAMAGE_EYE,REAR_DAMAGE_AIM,REAR_DAMAGE_FOV],
    [REAR_VIEW_END,4,"04BT","ちょん、ちょん。顔が上がり、こちらを向く",REAR_VIEW_EYE,REAR_VIEW_AIM,REAR_VIEW_EYE,REAR_VIEW_AIM,58.],
    [31.55,4,"04BB","同じ箱の残った一枚に手を伸ばす",TRACK_TOOL_EYE,TRACK_TOOL_AIM,TRACK_TOOL_EYE,TRACK_TOOL_AIM,TRACK_TOOL_FOV],
    [31.919,4,"04C","セラが残った青い切欠き板でクレートの背を塞ぐ",REPAIR_WIDE_EYE,REPAIR_WIDE_AIM,REPAIR_WIDE_EYE,REPAIR_WIDE_AIM,REPAIR_WIDE_FOV],
    [BACK_SERVICE_CUT,4,"04CP","溶接機を台から取り、同じ背板の縁へ当てる",REPAIR_WIDE_EYE,REPAIR_WIDE_AIM,REPAIR_WIDE_EYE,REPAIR_WIDE_AIM,REPAIR_WIDE_FOV],
    [32.495,4,"04CL","溶接機の冷えた先で留め具を奥まで収める",Vector3(-1.43,1.50,-14.12),Vector3(-1.01,.663,-11.035),Vector3(-1.43,1.50,-14.12),Vector3(-1.01,.663,-11.035),45.8],
    [33.075,4,"04CW","同じ履帯の留め具へノズルを当て、溶接を見せる",Vector3(-1.43,1.50,-14.12),Vector3(-1.01,.663,-11.035),Vector3(-1.43,1.50,-14.12),Vector3(-1.01,.663,-11.035),45.8],
    [REPACK_ESTABLISH,4,"04D","工具は元の台。ひとつの画面でふたりの視線が合う",Vector3(-.731,.979,-6.98),Vector3(-.690,.756,-10.625),Vector3(-.731,.979,-6.98),Vector3(-.690,.756,-10.625),55.65],
    [REPACK_CUT,4,"04Pack","腰を落とし、後ろ手で箱をすくって背のフックに掛ける",Vector3(-1.233319,1.170000,-7.417162),Vector3(0.044448,0.625000,-10.849790),Vector3(-1.233319,1.170000,-7.417162),Vector3(0.044448,0.625000,-10.849790),55.5],
    [34.68,4,"04E","箱を背負い、ふたりは奥へまっすぐ去る",Vector3(-.731,.979,-6.98),Vector3(-.460,.756,-10.625),Vector3(-.731,.979,-6.98),Vector3(-.460,.756,-10.625),68.0],
    [35.0,5,"05A","同じ屋根、同じ遠く",Vector3(-2.69,.893,-5.245),Vector3(-.543,1.048,-10.927),Vector3(-2.69,.893,-5.245),Vector3(-.543,1.048,-10.927),52.8],
    [38.95,5,"05B","手元を離れたセンサー。小刻みな地響き",Vector3(-0.113, 0.961, -9.131),Vector3(0.311, 0.799, -11.036),Vector3(-0.113, 0.961, -9.131),Vector3(0.311, 0.799, -11.036),39.4],
    [42.0,6,"06A","セラが反応し、クレートが横向きのまま重機へ顔を向ける",Vector3(1.008, 1.276, -8.193),Vector3(-0.517, 0.921, -11.087),Vector3(1.008, 1.276, -8.193),Vector3(-0.517, 0.921, -11.087),67.5],
    [42.691,6,"06A2","背後にいたもの",Vector3(-.839,1.261,-7.308),Vector3(-.109,2.115,-19.839),Vector3(-.839,1.261,-7.308),Vector3(-.109,2.115,-19.839),63.1],
    [44.55,6,"06B","回る回収機の目、青に切り替わる直前",Vector3(1.93, 1.315, -12.632),Vector3(.105, 3.401, -20.787),Vector3(1.93, 1.315, -12.632),Vector3(.105, 3.401, -20.787),37.6],
    [47.58,7,"07B","廃材群、クレートの背の傷と全体。判定が出ると向き直って後ずさり、続いてセラを診断",Vector3(-0.08, 2.06, -15.4),Vector3(-2.12, 0.38, -12.04),Vector3(-0.08, 2.06, -15.4),Vector3(-2.12, 0.38, -12.04),34.0],
    [50.63,7,"07C","セラとクレートが手前へ逃げてカメラの脇を抜ける。迫る重機が屋根を押し崩す",Vector3(-0.942, 0.141, -7.235),Vector3(-0.032, 4.333, -17.71),Vector3(-0.942, 0.141, -7.235),Vector3(-0.032, 4.333, -17.71),72.8],
    [51.255,7,"07D","逃げるセラとクレートを並べて追う",Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,51.0],
    [54.54,8,"08C","同じ並走カットの後半（切替なし）",Vector3(4.767,0.44,-2.054),Vector3(-0.077,0.606,-3.135),Vector3(4.873,0.35,2.995),Vector3(0.536,0.508,1.756),49.0],
    [58.361,8,"08D","遅れたクレートが廃材の間へ。右の後端が引っかかる",Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,58.],
    [59.84,9,"09A","同じ継ぎ目から履帯がほどける。欠けた車輪が空転し、片側で逃げる",Vector3(3.65,.53,2.95),Vector3(1.91,.56,1.57),Vector3(3.16,.32,2.39),Vector3(2.03,.34,1.78),58.0],
    [61.29,9,"09B","雨の中を斜めに駆け込む",Vector3(2.23,8.77,2.36),Vector3(-.130,.664,5.825),Vector3(2.23,8.77,2.36),Vector3(-.130,.664,5.825),42.2],
    [62.202,9,"09C","伏せたまま気づき、小さく顔を上げて、振り返る",Vector3(.71,.439,11.682),Vector3(-.073,.622,9.716),Vector3(.71,.535,11.682),Vector3(-.073,.731,9.716),60.7],
    [65.025,9,"09D","左から入口に身を乗り出し、外を探す",Vector3(1.255,1.135,8.110),Vector3(.035,1.202,8.285),Vector3(1.255,1.135,8.110),Vector3(.035,1.202,8.285),55.8],
    [CRATE_SEEN,10,"10A","セラが隙間から見ると、クレートは既に両側を掴まれ持ち上げられている",Vector3(-.08,1.26,5.98),Vector3(-.608,.91,1.73),Vector3(.028,1.35,5.73),Vector3(1.50,.79,1.65),53.0],
    [CRATE_SEEN_CLOSE,10,"10B","右脇と左の頭の下を支える爪。宙に浮いた履帯",Vector3(.028,1.35,5.73),Vector3(1.50,.79,1.65),Vector3(.065,1.46,5.38),Vector3(1.5,1.58,1.65),44.0],
    [RESCUE_DECIDE,10,"10Choice","固定。引戸へ腕を伸ばすセラを手のひらまで見せる",RESCUE_DOOR_EYE,RESCUE_DOOR_AIM,RESCUE_DOOR_EYE,RESCUE_DOOR_AIM,RESCUE_DOOR_FOV],
    [RESCUE_DOOR_INSERT,10,"10CG","開いた右手を添え、俯いて三秒。目線を戻し、戸を押す",RESCUE_DOOR_EYE,RESCUE_DOOR_AIM,RESCUE_DOOR_EYE,RESCUE_DOOR_AIM,RESCUE_DOOR_FOV],
    [71.374,10,"10C","一歩目の勢いで引戸を押し開き、そのまま外へ",Vector3(-.026,1.077,8.457),Vector3(.268,.932,4.80),Vector3(-.026,1.077,8.457),Vector3(.268,.932,4.80),55.0],
    [72.087,10,"10CR","足元の鉄塊を見せ、右手で持ち上げ切るまで定点",Vector3(1.588,.136,16.887),Vector3(.39,.359,15.07),Vector3(1.588,.136,16.887),Vector3(.39,.359,15.07),55.],
    [72.289,10,"10CX","背面の斜め横、四度の不発と再点火",Vector3(.16,1.56,10.8),Vector3(.01,1.15,7.3),Vector3(.25,2.12,7.3),Vector3(.01,1.24,6.43),49.0],
    [BOOST_RUN_CUT,10,"10D","一直線に加速、回り込むレールから踏切まで",Vector3(1.99,.62,2.60),Vector3(.14,.37,3.74),Vector3(1.55,.59,2.69),Vector3(.31,.785,2.79),58.0],
    [RESCUE_FLOAT_CUT,11,"11AJ","宙に浮く全身、0.6%の速度で1.05秒",
        # Low fixed oblique side: blade and both boots share one silhouette.
        # Look only at D02. The next cut still reveals the crane and load.
        Vector3(-3.82893,1.15133,.58609),Vector3(-.02112,3.20936,3.40778),
        Vector3(-3.82893,1.15133,.58609),Vector3(-.02112,3.20936,3.40778),46.0208],
    [RESCUE_WIDE_CUT,11,"11A","滞空の最後に三者を見せてから等速で振り抜く",
        Vector3(-5.000000,1.010000,-2.600000),Vector3(.737108,2.098573,2.367791),Vector3(-5.000000,1.010000,-2.600000),Vector3(.737108,2.098573,2.367791),62.8],
    [CRATE_RELEASE_VIEW,11,"11A1","開いた爪が打点の反対へ振れ、荷がその下に落ちる",Vector3(.85,.070,4.91),Vector3(1.81,2.34,1.57),Vector3(.40,.05,5.77),Vector3(2.08,2.18,1.30),68.5],
    [CRATE_LAND-.122,11,"11A2","着地の全身、続いて頭と両腕が落ちる",Vector3(.315,1.135,5.03),Vector3(1.52,.863,1.64),Vector3(.315,1.135,5.03),Vector3(1.52,.863,1.64),60.4],
    [77.878,11,"11A2R","クレートの元へ駆け寄る二歩。止まって返事を待つ",Vector3(3.72,.97,5.84),Vector3(1.055,.84,1.96),Vector3(3.61,.573,5.58),Vector3(1.022,.921,1.96),RESCUE_RESPONSE_FOV],
    [78.42,11,"11A3","セラに向きかけるクレート、火花。見上げきれずに俯き、消灯",
        Vector3(3.61,.573,5.58),Vector3(1.022,.921,1.96),Vector3(3.45,.491,5.43),Vector3(1.00,.886,1.96),RESCUE_RESPONSE_FOV],
    [80.47,11,"11B","視線に遅れて体を起こし、クレートをかばう",Vector3(1.82,.76,-1.76),Vector3(.52,.96,1.76),Vector3(-0.65,0.71,-4.41),Vector3(0.39,0.97,0.21),57.0],
    [83.0,12,"12A","同一空間で背後へ",Vector3(-.65,.71,-4.41),Vector3(.39,.97,.21),Vector3(1.04,3.52,5),Vector3(0,1.55,-3),57.0],
    [89.0,13,"13A","睨み合い。向こうが先に背を向ける",Vector3(0.,0.34,9.55),Vector3(0.,1.595586,0.),Vector3(0.,0.34,9.55),Vector3(0.,1.595586,0.),22.2],
    [90.667,13,"13Off","見送った先から、徐々に音が消える",Vector3(2.35,0.95,-4.89),Vector3(0.135,1.069,-0.114),Vector3(2.35,0.95,-4.89),Vector3(0.135,1.069,-0.114),31.2],
    [REUNION_RUN_AT,13,"13R","固定。右奥から駆け込み、動かないクレートの右後ろへ",Vector3(5.49,1.94,-2.38),Vector3(.42,.91,1.66),Vector3(5.49,1.94,-2.38),Vector3(.42,.91,1.66),61.],
    [REUNION_LOOK_AT,13,"13Look","相棒の伏せた顔へ体を傾け、右手を添える。そっと離し、振り向く",Vector3(1.69, 1.48, 4.61), Vector3(1.03, 0.75, 1.62), Vector3(1.69, 1.48, 4.61), Vector3(1.03, 0.75, 1.62), 54.0],
    [94.264000000,13,"13Pile","屈んだ姿勢から立ち上がりながら駆け出し、青灰の板の前で速度を落とす",Vector3(4.20,2.99,-2.65),Vector3(.78,.72,.61),Vector3(4.20,2.99,-2.65),Vector3(.78,.72,.61),68.],
    [94.266875969,13,"13Scrap","瓦礫の下の青灰板へ手を伸ばす",Vector3(1.58,1.01,1.20),Vector3(.75,.76,-.61),Vector3(1.58,1.01,1.20),Vector3(.75,.76,-.61),71.],
    [94.267467441860,13,"13GripDeck","指が順に握り込み、親指を向こう側へ掛ける",Vector3(1.626,.823,-.73),Vector3(.964,.795,-.515),Vector3(1.626,.823,-.73),Vector3(.964,.795,-.515),51.],
    [94.267721395349,13,"13PullDeck","握ったまま足を踏ん張り、食い込んだ板を引き抜く",Vector3(1.58,1.01,1.20),Vector3(.75,.76,-.61),Vector3(1.58,1.01,1.20),Vector3(.75,.76,-.61),71.],
    [94.268525581,13,"13CarryDeck","抜いた同じ青灰板を持ち、瓦礫を離れてクレートへ",Vector3(4.50,2.20,1.54),Vector3(.65,.62,-.68),Vector3(4.52,2.20,1.89),Vector3(.8,.58,.76),57.],
    [94.270207752,13,"13SetDeck","クレートの傍で、青灰板の底を床につけて手を離す",Vector3(2.95, 1.95, -0.15), Vector3(0.92, 0.48, 0.93), Vector3(2.95, 1.95, -0.15), Vector3(0.92, 0.48, 0.93), 53.0],
    [94.271325581,13,"13BackToPile","青灰板は置いたまま。同じ瓦礫へ取りに戻る",Vector3(8.14, 3.45, 0.22), Vector3(0.66, 0.59, -0.46), Vector3(8.14, 3.45, 0.22), Vector3(0.66, 0.59, -0.46), 65.5],
    [94.273506977,13,"13ScrapBack","橙の背板は寝かせたまま、短く踏ん張って瓦礫から抜く",Vector3(2.71,1.86,2.14),Vector3(.94,.64,-1.32),Vector3(2.71,1.86,2.14),Vector3(.94,.64,-1.32),60.],
    [94.274798450,13,"13CarryBack","固定の斜め横。橙の背板を寝かせたまま地面を引きずる",Vector3(4.25,3.42,1.40),Vector3(.74,.53,-.78),Vector3(4.25,3.42,1.40),Vector3(.74,.53,-.78),59.0],
    [94.275992248,13,"13Join","止めた背板の下縁を支点に立て、青灰板の背へ差す",Vector3(5.4,2.73,2.12),Vector3(0.721,0.576,-0.058),Vector3(5.4,2.73,2.12),Vector3(0.721,0.576,-0.058),58.0],
    [94.278,13,"13Deck","組み上げたL字台を残し、セラがクレートへ手を伸ばす",Vector3(4.40,2.45,.73),Vector3(1.10,.59,1.07),Vector3(4.40,2.45,.73),Vector3(1.10,.59,1.07),63.],
    [94.44,13,"13Seat","据えた同じ底板へクレートを押し乗せる",Vector3(1.50,1.80,4.72),Vector3(1.09,.739,1.09),Vector3(1.50,1.80,4.72),Vector3(1.09,.739,1.09),53.7],
    [94.602,13,"13Tie","セラの後ろ姿。肩と右肘が動き、手元は身体の向こうに隠す",Vector3(-1.65,.97,-.32),Vector3(.345,.756,.756),Vector3(-1.65,.97,-.32),Vector3(.345,.756,.756),40.],
    [94.806,13,"13Bind","輪に巻いた編み紐を二つの止め結びで締めた状態",Vector3(.644,1.07,1.43),Vector3(.623,.631,.770),Vector3(.644,1.07,1.43),Vector3(.623,.631,.770),47.],
    [94.848,13,"13Dock","結び終えたL字板を背で受け、左右の支持面を噛み合わせる",Vector3(-.27495,1.187,-.0555),Vector3(1.10797,.873,.0112),Vector3(-.27495,1.187,-.0555),Vector3(1.10797,.873,.0112),38.0],
    [95.175,13,"13Rise","固定した背で荷重を受け、立ち上がる",Vector3(-3.70,1.335,-.91),Vector3(1.045,.783,.09),Vector3(-3.70,1.335,-.91),Vector3(1.045,.783,.09),62.0],
    [95.953,13,"13Home","二人を静かに見送り、ゆっくり引きつつ暗転する",Vector3(-4.64,7.98,6.35),Vector3(.39,.5,-1.80),Vector3(-4.64,7.98,6.35),Vector3(.39,.5,-1.80),52.5],
]

# Pair display→blocking keys. Camera edits, labels and transport are in
# display seconds. The poses and props retain their authored metre cadence.
# The two clocks rejoin on the leading foot, well before the live handoff.
const TIMELINE := [
    [44.55,44.55], [47.58,49.4], [50.63,52.45], [51.78,54.],
    [54.54,57.2], [62.84,65.50], [65.52,67.78], [68.02,69.65],
    [70.94,70.94]
]

static func remap(seconds:float, inverse:bool = false)->float:
    if seconds <= 44.55 or seconds >= 70.94:return seconds
    if inverse and absf(seconds-63.95)<1e-7:return 61.29
    if not inverse and absf(seconds-61.29)<1e-7:return 63.95
    var x:=1 if inverse else 0
    var y:=1-x
    for i in range(1,TIMELINE.size()):
        var a:Array=TIMELINE[i-1]
        var b:Array=TIMELINE[i]
        if seconds==b[x]:return b[y]
        if seconds<b[x]:return lerpf(a[y],b[y],inverse_lerp(a[x],b[x],seconds))
    return seconds

static func shot_index(t: float, after: bool = false) -> int:
    var last: int = SHOTS.size()-1
    for i in range(last, -1, -1):
        if not after and SHOTS[i][0]>=END:continue
        if t >= SHOTS[i][0]: return i
    return 0

static func edge(t: float, a: float, b: float) -> float:
    var u := clampf((t-a)/(b-a), 0., 1.)
    return u*u*u*(10.+u*(-15.+6.*u))

static func hold(t: float,a: float,b: float,c: float,d: float) -> float:
    return edge(t,a,b)*(1.0-edge(t,c,d))

static func stride(t: float,a: float,b: float, ramp: float = .19) -> float:
    # Linear section with quadratic blends; distance, not time, drives the feet.
    var l := b-a
    var r := minf(l*.5, ramp)
    var u := clampf(t-a,0,l)
    if u < r: return u*u*.5/r/(l-r)
    if u > l-r: return 1.0-(l-u)*(l-u)*.5/r/(l-r)
    return (u-r*.5)/(l-r)
