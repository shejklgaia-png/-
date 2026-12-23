"""KITEの14技(+つかみの空振り)。各技の頭に、設計の意図と予備/攻撃/後隙の秒数を書く。"""
from acts import *
HOV = dict(ik=0, hfL=26, knL=46, anL=44, hfR=4, knR=34, anR=50, ho=5)      # 浮いている時の脚
SPREAD = dict(aoL=34, aoR=34, el=34, fist=-.1)
LAND = dict(fx=6, bz=-54, lean=13, hf=30, kn=50, an=10)
def back(t0, t1, **k): return [(t0, {**k}), (t1, REST)]
M = {}

# 1 浮遊・斜閃 ── 最小限の構えから真っすぐ刺す牽制。小さく縮こまる影が合図。横へ半歩で外れ、後隙は並
M['浮遊・斜閃'] = [(0, REST), (.12, dict(bz=-44, lean=11, plean=5, spin=6, el=26, wing=-3)),
 (.36, dict(HOV, spin=46, bz=46, by=16, flip=-8, lean=10, plean=-6, hfR=106, knR=126, anR=10, hoR=8, hfL=6, knL=58, anL=56, afL=56, aoL=12, elL=92, afR=38, aoR=10, elR=100, fist=.6, sweep=18, wing=12, flap=-14, nose=-8, turn=-28, nod=2)),
 (0.68, dict(spin=52, bz=52, by=24, flip=-11, hfR=110, knR=131, sweep=22)),
 (0.775, dict(spin=26, by=-44, bz=-2, flip=-30, bank=-8, lean=-6, plean=-8, hfR=30, hoR=8, knR=4, anR=52, hfL=30, knL=92, anL=54, afL=-34, aoL=30, elL=26, afR=-22, aoR=26, elR=30, sweep=-6, wing=-6, flap=24, nose=16, turn=-14, nod=6)),
 (0.9, dict(spin=22, by=-60, bz=-16, flip=-32, hfR=29, knR=1, anR=55)),
 (1.1, dict(spin=16, by=-34, bz=2, flip=-8, bank=-2, lean=6, plean=2, hfR=40, knR=56, anR=30, hfL=12, knL=44, anL=36, afL=8, aoL=20, afR=6, aoR=18, sweep=0, wing=9, flap=4, nose=0, turn=-8, nod=0)),
 (1.32, dict(LAND, ik=1, spin=5, by=0, flip=0, bz=-74, lean=17, plean=6, af=6, ao=10, el=24, wing=-5, flap=12, turn=0, bank=0)), (1.74, REST)]

# 2 浮遊・銀弧 ── 横へ逃げる相手を刈る広い弧。翼を縦に開き脚を大きく後ろへ残す影が合図。下がれば外れ、背中を見せる後隙が長い
M['浮遊・銀弧'] = [(0, REST), (.16, dict(bz=-52, lean=12, spin=12, plean=6, el=30)),
 (.46, dict(HOV, spin=62, bz=30, bank=20, flip=6, lean=6, yaw=24, hfL=-34, hoL=26, knL=20, anL=58, hfR=34, knR=62, anR=40, afL=-40, aoL=38, elL=16, afR=66, aoR=16, elR=54, fist=.2, wingL=26, wingR=8, flap=-10, turn=-34, nod=0, nose=-6)),
 (.76, dict(spin=76, bz=38, bank=24, yaw=30, hfL=-38, hoL=30, wingL=31)),
 (.875, dict(spin=12, bz=-26, bank=-8, flip=2, lean=16, plean=2, yaw=0, hfL=58, hoL=20, knL=6, anL=48, hfR=26, knR=84, anR=44, afL=40, aoL=52, elL=14, afR=-36, aoR=40, elR=18, wingL=-6, wingR=-10, flap=26, turn=0)),
 (.97, dict(spin=-74, bz=-32, bank=-16, yaw=-22, hfL=60, hoL=20, knL=2, nose=14)),
 (1.12, dict(spin=-146, bz=-20, bank=-12, flip=-2, yaw=-26, hfL=48, hoL=24, knL=18, afL=30, aoL=40, nose=6)),
 (1.42, dict(spin=-232, bz=-6, bank=0, flip=0, yaw=-8, lean=8, hfL=24, hoL=8, knL=40, anL=26, hfR=14, knR=46, af=6, ao=20, el=24, wing=8, flap=6, nose=0)),
 (1.68, dict(LAND, ik=1, spin=-318, yaw=-4, bz=-78, lean=18, af=4, ao=10, el=22, wing=-5, flap=12)), (2.15, dict(REST, spin=-360))]

# 3 浮遊・交差双閃 ── 一段目で動いた相手を待つ二段蹴り。間で一度静止し、膝の向きが変わるのが二段目の合図。終わりの隙が大きい
M['浮遊・交差双閃'] = [(0, REST), (.13, dict(bz=-44, lean=11, spin=6, plean=5, el=26)),
 (.36, dict(HOV, spin=40, bz=26, bank=10, lean=6, yaw=14, hfL=40, hoL=34, knL=100, anL=20, hfR=2, knR=40, afL=-24, aoL=30, elL=50, afR=60, aoR=10, elR=70, fist=.4, wing=12, sweep=8, turn=-20)),
 (.54, dict(spin=46, bz=30, bank=13, hfL=44, knL=106)),
 (.64, dict(spin=2, bz=-22, bank=-8, flip=0, yaw=-6, lean=12, hfL=58, hoL=20, knL=6, anL=44, hfR=22, knR=78, afL=36, aoL=40, elL=20, afR=-20, aoR=30, elR=30, wing=-6, flap=20, turn=0)),
 (.74, dict(spin=-42, bank=-12, yaw=-18, hfL=52, hoL=16, knL=12)),
 (.96, dict(spin=-58, bz=40, by=20, bank=-6, flip=-4, yaw=-10, lean=14, hfL=8, hoL=6, knL=60, anL=52, hfR=100, hoR=14, knR=126, anR=6, af=60, aoL=-4, aoR=-4, el=94, fist=.7, wing=20, sweep=14, flap=-12, turn=36, nose=-8)),
 (1.16, dict(spin=-62, bz=45, by=28, hfR=105, knR=130, wing=23)),
 (1.255, dict(spin=16, by=-44, bz=-4, bank=8, flip=-28, yaw=6, lean=-5, plean=-8, hfR=32, hoR=12, knR=4, anR=50, hfL=26, knL=88, afL=-30, aoL=32, afR=-36, aoR=36, el=22, wing=-8, sweep=-8, flap=26, turn=-8, nose=16, nod=6)),
 (1.4, dict(spin=20, by=-60, bz=-18, flip=-30, hfR=31, knR=1)),
 (1.72, dict(spin=8, by=-36, bz=-2, flip=-4, bank=0, yaw=0, lean=8, plean=4, hfR=34, knR=52, anR=20, hfL=10, knL=40, af=8, ao=22, el=30, wing=11, sweep=0, flap=2, turn=0, nose=0, nod=0)),
 (1.98, dict(LAND, ik=1, by=-8, spin=0, bz=-96, lean=22, wing=-6, flap=14, ao=12)), (2.12, dict(bz=-90, lean=20, wing=-2)), (2.5, REST)]

# 4 前方着地打ち ── 居座る相手をどかす大技。深い沈み込み→翼を立てた滞空が合図。落下位置は床に出る。着地で足が食い込み、隙は最大級
M['前方着地打ち'] = [(0, REST), (.34, dict(bz=-168, by=16, lean=34, plean=12, fx=16, fxR=16, fyL=-10, fyR=14, af=-46, ao=18, el=20, wing=-14, flap=26, nod=-18, nose=10, fist=.3)),
 (.52, dict(bz=-180, by=18, lean=38, af=-54, wing=-17)),
 (.74, dict(HOV, bz=150, by=0, lean=-8, plean=-4, flip=-8, hfL=70, knL=96, anL=20, hfR=-10, knR=40, af=60, ao=44, el=40, wing=26, flap=-24, nod=6, nose=-12)),
 (.98, dict(bz=204, lean=-14, flip=-16, hfL=104, knL=60, anL=-6, hfR=-18, knR=58, afL=96, afR=80, ao=52, el=30, wing=38, flap=-30)),
 (1.2, dict(bz=214, lean=-17, flip=-18, hfL=112, knL=44, anL=-10, wing=42)),
 (1.34, dict(ikL=1, ikR=1, bz=-130, by=-20, lean=40, plean=20, flip=0, fyL=-84, fxL=2, fyR=70, fpR=52, fxR=20, hfL=40, knL=40, af=-10, ao=46, el=26, wing=-20, flap=36, nod=-14, nose=24, fist=.5)),
 (1.46, dict(bz=-190, by=-22, lean=48, af=-2, ao=40, wing=-12, skirt=8)), (1.88, dict(bz=-182, by=-20, lean=44, wing=-7, flap=24, nose=14)),
 (2.24, dict(bz=-78, by=-14, lean=20, plean=8, fyL=-80, fyR=30, fpR=22, fxR=10, af=6, ao=14, el=24, wing=4, flap=4, nose=2, nod=-4, skirt=2)),
 (2.4, dict(bz=-34, by=-6, lean=8, plean=4, fyL=-36, fzL=16, fyR=0, fpR=0, fxR=0)), (2.68, REST)]

# 5 変形発進 ── 間合いを詰め直す奇襲。その場で素早く畳み、片翼を地面へ下げるのが合図。機体を立てて抜けるので当たる幅は狭い
M['変形発進'] = [(0, REST), (.16, dict(bz=-46, lean=14, yaw=-12, el=30, wing=-6)),
 (.62, dict(HOV, k=.82, bz=-60, lean=0, yaw=0, spin=0, bank=-14, flip=-8, by=20)), (.74, dict(k=1, bz=-96, bank=-40, flip=-4, by=34, fw=7, ff=-9)), (.98, dict(bz=-104, bank=-50, flip=-2, by=44, fw=9)),
 (1.12, dict(bz=-196, bank=-64, flip=8, by=-30, fw=-6, ff=8, ft=4)), (1.42, dict(bz=-190, bank=-58, flip=2, by=-24, fw=-3)),
 (1.62, dict(bz=-120, bank=-16, flip=-14, by=0, fw=4, ff=-6, ft=-4)), (1.84, dict(k=.86, bz=-40, bank=6, flip=-10)),
 (2.3, dict(LAND, ik=1, k=0, bank=0, flip=0, bz=-60, lean=15, wing=-5, flap=12, ao=14, el=26, fw=0, ff=0, ft=0)), (2.72, REST)]

# 6 低空直線通過 ── 長い直線を幅ごと薙ぐ。高く上がり機体を縦に立てて止まる一枚の線が合図。水平に戻った瞬間に来る。予備が長い分だけ速い
M['低空直線通過'] = [(0, REST), (.18, dict(bz=-58, lean=16, el=30, wing=-8, ao=8)),
 (.66, dict(HOV, k=.84, bz=36, lean=0, flip=-20, bank=26)), (.86, dict(k=1, bz=78, flip=-14, bank=72, by=10)), (1.1, dict(bz=86, flip=-9, bank=84, by=16)), (1.28, dict(bz=82, flip=-6, bank=87, by=30, ff=-10)),
 (1.46, dict(bz=-212, flip=12, bank=8, by=-40, fw=-5, ff=8, ft=5)), (1.58, dict(bz=-236, flip=1, bank=0)), (2.0, dict(bz=-230, flip=-2, by=-30, fw=1, ff=0, ft=0)),
 (2.24, dict(bz=-110, flip=-26, by=0, fw=6, ff=-10, ft=-5)), (2.46, dict(k=.86, bz=-6, flip=-16)),
 (2.94, dict(LAND, ik=1, k=0, flip=0, bz=-70, lean=18, wing=-7, flap=14, ao=16, el=28, fw=0, ff=0, ft=0)), (3.4, REST)]

# 7 二方向の折り返し ── 一度避けた後を試す往復。右翼を下げた一往路、大きく傾けて向き直り、逆の翼を下げて一拍置くのが二度目の合図
M['二方向の折り返し'] = [(0, REST), (.16, dict(bz=-46, lean=14, yaw=12, el=30, wing=-6)),
 (.62, dict(HOV, k=.84, bz=-50, lean=0, yaw=0, flip=-10, bank=10)), (.76, dict(k=1, bz=-110, bank=30, flip=-4, by=24)), (1.0, dict(bz=-116, bank=36, by=34, fw=5)),
 (1.14, dict(bz=-196, bank=52, flip=7, by=-26, fw=-4, ff=7)), (1.42, dict(bz=-190, bank=48, flip=0)),
 (1.62, dict(bz=-96, bank=76, flip=-16, by=0, fw=6, ff=-10, ft=-6)), (1.98, dict(bz=-84, bank=66, flip=-14)),
 (2.2, dict(bz=-112, bank=-30, flip=-5, by=26, fw=4, ff=-3, ft=0)), (2.5, dict(bz=-118, bank=-38, by=36, fw=6)),
 (2.64, dict(bz=-196, bank=-54, flip=7, by=-26, fw=-4, ff=7)), (2.92, dict(bz=-188, bank=-46, flip=0)),
 (3.14, dict(bz=-104, bank=-8, flip=-18, by=0, fw=5, ff=-8, ft=-4)), (3.34, dict(k=.86, bz=-30, bank=0, flip=-10)),
 (3.8, dict(LAND, ik=1, k=0, flip=0, bz=-62, lean=15, wing=-5, flap=12, ao=14, el=26, fw=0, ff=0, ft=0)), (4.24, REST)]

# 8 着地払い ── 通り過ぎると見せて手前に降り、一拍遅らせて低く薙ぐ。先に降りた足ではなく、翼を地面へ寝かせる姿勢が本当の合図
M['着地払い'] = [(0, REST), (.16, dict(bz=-46, lean=14, el=30, wing=-6)), (.58, dict(HOV, k=.86, bz=-30, lean=0, flip=-10, bank=-8)), (.7, dict(k=1, bz=-80, bank=-22, flip=2, by=0)), (.88, dict(bz=-110, bank=-18, flip=-4)),
 (1.22, dict(k=.12, bz=-70, bank=0, flip=-10, hfL=52, knL=30, anL=0, hfR=-8, knR=60, anR=30, af=10, ao=40, el=40)),
 (1.34, dict(ik=1, k=0, bz=-160, by=6, spin=40, flip=0, bank=0, lean=26, plean=14, yaw=16, roll=30, proll=8, fxL=40, fyL=-52, fxR=48, fyR=60, fpR=34, fyawL=14, afL=-30, aoL=56, elL=20, afR=48, aoR=20, elR=70, wingL=-18, wingR=14, flap=14, nod=-10, turn=-20)),
 (1.66, dict(bz=-176, spin=54, lean=28, roll=38, yaw=26, wingL=-24, wingR=20, afL=-38)),
 (1.76, dict(spin=8, by=-14, lean=32, roll=42, yaw=2, bz=-178, fspin=-14, afL=20, aoL=64, elL=12, wingL=-24, wingR=10, flap=30, turn=0)),
 (1.92, dict(spin=-104, by=-16, lean=30, roll=36, yaw=-30, fspin=-82, afL=62, aoL=44, wingL=-20, wingR=6, nose=16)),
 (2.08, dict(spin=-114, lean=30, roll=28, yaw=-34, fspin=-86, bz=-168, afL=56, aoL=34, elL=24, wingL=-12, flap=18, nose=8)),
 (2.26, dict(spin=-92, bz=-128, lean=26, roll=12, yaw=-24, fspinR=-50, fzR=10)),
 (2.44, dict(spin=-44, by=-10, bz=-88, lean=20, plean=8, roll=0, proll=0, yaw=-12, fspinR=-12, fzR=0, fspinL=-46, fzL=10, fxL=16, fxR=16, fyL=-34, fyR=34, fpR=16, fyawL=0, afL=20, aoL=16, afR=8, aoR=14, elR=26, wing=4, flap=4, nose=0, nod=-3)),
 (2.62, dict(spin=-12, bz=-38, lean=9, plean=4, yaw=-3, by=-3, fspinL=-4, fspinR=-2, fzL=2, fxL=4, fyL=-10, fxR=2, fyR=4, fpR=2)), (2.9, REST)]

# 9 よろけ着地 ── 翼を壊した見返り。飛ぼうとして崩れ、片足の衝撃だけが危ない。攻撃は弱く、立て直しに全技で最長の隙をさらす
M['よろけ着地'] = [(0, REST), (.22, dict(bz=-64, lean=18, wing=-10, el=30, af=-10)),
 (.46, dict(HOV, bz=30, lean=2, bank=8, wing=26, flap=-20, ao=26, hfL=24, knL=50)), (.64, dict(bz=44, bank=24, spin=-10, flip=6, roll=8, wing=6, aoR=66, afR=20, aoL=20, afL=40, elL=60, hoL=16, hfL=44, knL=70, hfR=-14, knR=44, turn=14)),
 (.9, dict(bz=26, bank=32, spin=-20, flip=14, aoR=82, afR=34, wing=-8, flap=22, hfL=60, hoL=22, knL=50, nod=-10)),
 (1.04, dict(ikL=1, ikR=1, bz=-108, by=-20, bank=12, spin=-14, flip=0, lean=36, plean=18, roll=-4, fxL=26, fyL=-60, fyR=56, fpR=40, fxR=10, afR=-20, aoR=50, elR=20, afL=20, aoL=34, elL=30, wing=-18, flap=34, nod=-16, nose=22)),
 (1.16, dict(bz=-146, by=-28, lean=44, bank=8, wing=-13)),
 (1.42, dict(bz=-128, by=-52, bx=10, lean=40, bank=-6, spin=-6, fyR=-20, fzR=24, fpR=10, fxR=24, roll=4, aoR=36, aoL=46, wing=-4)), (1.58, dict(bz=-140, by=-56, bx=2, lean=38, fyR=-74, fzR=0, fpR=0, bank=-3, spin=0, wing=-10)),
 (1.86, dict(bz=-150, lean=42, bank=0, roll=0, bx=0, afR=36, aoR=6, elR=34, afL=14, aoL=20, elL=30, wing=-15, flap=26, nod=-20)), (2.3, dict(bz=-142, lean=39, nod=-12, wing=-11, flap=18, nose=12)),
 (2.72, dict(bz=-70, by=-30, lean=20, plean=8, fyL=-60, fyR=-40, afR=10, aoR=10, afL=6, aoL=10, el=20, turn=0, nod=4, wing=0, flap=6, nose=2)),
 (2.92, dict(bz=-36, by=-14, lean=8, plean=3, fyL=-30, fzL=14, fxL=6, fyR=-22)), (3.06, dict(bz=-24, by=-6, fyL=0, fzL=0, fxL=0, fyR=-14, fzR=12, fxR=4)), (3.3, REST)]

# 10 地上突進 ── 正面を断つ直線。翼を後ろへ引いた低い矢じりの姿勢が合図。最短で届くので予備ははっきり止め、滑って止まる間が隙
M['地上突進'] = [(0, REST), (.28, dict(bz=-176, by=10, lean=44, plean=20, fxL=8, fxR=18, fyL=-70, fyR=92, fpR=50, afL=-34, afR=-40, ao=14, el=22, sweep=-8, wing=-34, flap=8, nod=-26, fist=.7, nose=-6)),
 (.62, dict(bz=-196, by=26, lean=52, plean=24, fyL=-72, fyR=108, fpR=56, afL=-50, afR=-56, sweep=-12, wing=-44, nod=-34)),
 (.74, dict(bz=-190, by=-40, lean=60, plean=28, fyL=-128, fpL=-4, fyR=104, fpR=60, afL=-60, afR=-64, el=10, sweep=-14, wing=-50, flap=-6, nose=6)),
 (1.06, dict(bz=-186, by=-44, lean=58, fyL=-132, fpL=-4, fyR=108)),
 (1.24, dict(bz=-150, by=26, lean=-4, plean=10, spin=26, yaw=8, fyL=-104, fpL=-10, fxL=16, fyR=66, fpR=14, fxR=34, afL=44, afR=20, ao=44, el=30, sweep=-4, wing=20, flap=36, flapo=8, nod=8, nose=18, turn=-20, fist=0)),
 (1.54, dict(bz=-146, by=16, lean=10, plean=10, spin=30, wing=14, flap=22, ao=34, afL=26, afR=10, nose=6)),
 (1.9, dict(bz=-74, by=0, lean=15, plean=6, spin=12, yaw=2, fyL=-44, fpL=0, fyR=28, fpR=8, fxL=4, fxR=8, af=6, ao=14, el=24, wing=3, flap=4, flapo=0, turn=-6, nod=0, nose=0)), (2.06, dict(bz=-32, lean=8, plean=3, spin=4, fyL=-14, fzL=12, fyR=12, fpR=2, fxL=2, fxR=2)), (2.32, REST)]

# 11 キリモミ・銀鷹 ── 頭上を取り、逆さに一拍止まってからひねり落とす。上がり切るまで追い、頂点で狙いが固まる。前へ潜れば背後を取れる
M['キリモミ・銀鷹'] = [(0, REST), (.22, dict(bz=-84, lean=20, plean=6, af=-24, ao=6, el=24, wing=-10, flap=16, nod=8)),
 (.56, dict(HOV, bz=110, lean=-4, flip=16, spin=0, af=150, ao=8, el=16, hfL=0, hfR=0, knL=14, knR=10, an=62, ho=0, sweep=24, wing=-10, nod=12, flap=-6)),
 (.88, dict(bz=176, flip=118, af=26, ao=10, el=80, fist=.6, hfL=34, knL=60, hfR=4, knR=22, an=60, sweep=28)),
 (1.08, dict(bz=192, flip=164, hfL=46, knL=80, hfR=-4, knR=8, sweep=32)), (1.26, dict(bz=194, flip=174, hfL=48, knL=84)),
 (1.4, dict(bz=140, by=-10, flip=232, bank=-90, hfR=40, knR=2, anR=44, hfL=20, knL=70, afL=20, afR=-20, ao=34, el=26, sweep=10)),
 (1.53, dict(bz=56, by=-34, flip=300, bank=0, hfR=48, knR=0, anR=36, hfL=-6, knL=54, af=-30, ao=44, wing=10, sweep=-4, flap=28, nose=16)),
 (1.64, dict(bz=6, by=-30, flip=344, hfR=52, knR=4, wing=16)),
 (1.78, dict(ik=1, bz=-120, by=-10, flip=360, lean=30, plean=12, fyR=-62, fyL=44, fpL=30, fxL=12, af=-6, ao=40, wing=-14, flap=34, nod=-10, hfR=40, knR=40)),
 (2.08, dict(bz=-128, lean=31, wing=-6, flap=16, nose=6)), (2.44, dict(bz=-60, by=-4, lean=15, plean=6, fyR=-30, fyL=20, fpL=10, fxL=4, af=4, ao=12, el=22, wing=4, flap=2, nose=0, nod=0)), (2.6, dict(bz=-28, by=0, lean=7, plean=3, fyR=-10, fzR=12, fyL=4, fpL=2, fxL=0)), (2.86, dict(REST, flip=360))]

# 12 螺旋上昇から低空突入 ── 姿を消す切り札。合図は機体ではなく床の進路。静かな間を長く取り、一瞬で抜ける。避ければ大きな隙
M['螺旋上昇から低空突入'] = [(0, REST), (.2, dict(bz=-70, lean=20, el=30, wing=-10, ao=8)), (.66, dict(HOV, k=.86, bz=10, lean=0, flip=-34, bank=-30)), (.8, dict(k=1, bz=60, flip=-58, bank=-90, by=-6)),
 (1.06, dict(bz=230, flip=-66, bank=-270, by=-10, fw=-3)), (1.4, dict(bz=620, flip=-70, bank=-480, by=-20)), (1.7, dict(bz=1100, flip=-60, bank=-630)), (1.9, dict(bz=1100, flip=0, bank=-720)),
 (2.3, dict(bz=600, flip=26, bank=-720, by=60)), (2.56, dict(bz=-196, flip=10, by=0, fw=-5, ff=6, ft=4)), (2.68, dict(bz=-238, flip=0, fw=-2)), (3.12, dict(bz=-230, flip=-3, fw=1, ff=0, ft=0)),
 (3.36, dict(bz=-104, flip=-30, bank=-700, fw=6, ff=-10, ft=-5)), (3.6, dict(k=.86, bz=0, flip=-16, bank=-720)),
 (4.08, dict(LAND, ik=1, k=0, flip=0, bz=-84, lean=22, wing=-9, flap=16, ao=18, el=28, fw=0, ff=0, ft=0)), (4.36, dict(bz=-76, lean=19, wing=-5, flap=8)), (4.84, dict(REST, bank=-720))]

# 13 サイドスライド ── 正面で待つ相手の横を取る崩し。行く側と逆へ体を沈めるのが合図。回り込みは無害で、止まった足から低い蹴りが来る
M['サイドスライド'] = [(0, REST), (.24, dict(bz=-104, bx=-34, lean=18, roll=-20, proll=-8, fxL=44, fxR=10, afL=24, aoL=50, elL=30, afR=20, aoR=12, elR=60, wingL=16, wingR=-12, turn=14, plean=8)),
 (.4, dict(bz=-116, bx=-42, roll=-24)),
 (.58, dict(bz=-132, bx=34, roll=24, proll=10, lean=24, fxL=62, fxR=54, fyL=-14, fyR=14, fpR=16, aoR=66, afR=-6, elR=24, aoL=18, afL=36, elL=66, wingL=-14, wingR=20, flap=-10, turn=-6)),
 (.88, dict(bz=-138, bx=38, roll=22, lean=26)),
 (1.04, dict(bz=-150, bx=34, spin=-28, roll=8, lean=30, plean=12, yaw=-14, fxL=30, fyL=-24, fxR=44, fyR=74, fpR=42, afR=-34, aoR=46, wing=8, flap=4)),
 (1.22, dict(bz=-158, spin=-37, fyR=84, yaw=-20)),
 (1.32, dict(bz=-128, spin=14, bx=10, lean=6, plean=-4, roll=-8, yaw=6, ikR=0, hfR=58, hoR=24, knR=6, anR=36, afR=34, aoR=50, elR=18, afL=-26, aoL=36, elL=30, wing=-6, flap=24, nose=12)),
 (1.42, dict(spin=58, yaw=14, bz=-124, hfR=56, hoR=22, knR=5)), (1.56, dict(spin=70, bz=-108, hfR=42, knR=26, lean=9)),
 (1.8, dict(ikR=1, spin=44, bx=4, bz=-84, lean=17, plean=6, roll=0, yaw=6, fxL=14, fyL=-14, fxR=10, fyR=22, fpR=8, af=6, ao=16, el=24, wing=3, flap=4, nose=0)), (2.02, dict(spin=14, bz=-36, bx=0, lean=8, plean=3, yaw=0, fxL=0, fyL=0, fxR=4, fyR=4, fzR=10, fpR=0, turn=0)), (2.28, REST)]

# 14 天鉤・反転落とし ── 固まって待つ相手への答え。開いた右手を高く掲げて長く見せる。外せば前へ流れて大きな隙、つかめば逆さに落とす
GRAB = [(0, REST), (.2, dict(bz=-56, lean=13, yaw=-10, el=30, spin=-6)),
 (.56, dict(HOV, bz=30, spin=-20, yaw=-16, flip=-8, lean=2, bank=-8, afR=20, aoR=128, elR=34, wrR=-30, fistR=-.55, afL=58, aoL=10, elL=22, fistL=.7, wingR=20, wingL=-4, flap=-14, hfL=36, knL=62, hfR=-8, knR=40, turn=26, nod=0)),
 (.92, dict(bz=38, spin=-26, yaw=-20, aoR=136, elR=42, wingR=24, fistR=-.62)),
 (1.04, dict(bz=-104, by=-56, spin=12, yaw=20, flip=26, bank=4, lean=16, plean=4, afR=52, aoR=10, elR=6, wrR=6, fistR=-.4, afL=-34, aoL=30, elL=30, wing=-8, flap=26, turn=-16, nod=-14, hfL=-10, knL=34, hfR=-24, knR=30, anL=60, anR=60, nose=14)),
 (1.14, dict(bz=-112, by=-70, spin=18, yaw=24, fistR=.55))]
M['天鉤・反転落とし'] = GRAB + [(1.3, dict(bz=-20, by=-50, spin=12, flip=4, nod=0, afR=96, elR=18, hfL=30, knL=70, hfR=10, knR=60, fistR=.7, wing=-14)),
 (1.6, dict(bz=176, by=-10, spin=0, yaw=6, flip=-60, lean=0, afR=136, elR=10, afL=30, aoL=40, wing=14, sweep=14, flap=-10, hfL=14, knL=40, hfR=0, knR=30, turn=0)),
 (1.84, dict(bz=280, flip=-150, afR=150, wing=20)), (2.06, dict(bz=292, flip=-178, afR=154, elR=8, hfL=40, knL=80, hfR=8, knR=40)),
 (2.22, dict(bz=-50, by=-20, flip=-186, afR=160, elR=26, fistR=.8, afL=20, aoL=52, wing=-10, sweep=6, flap=22, hfL=10, knL=30, hfR=-10, knR=16)),
 (2.4, dict(bz=-64, flip=-190, elR=40, fistR=-.3, hfL=20, knL=44)),
 (2.72, dict(bz=70, by=10, flip=-300, yaw=0, afR=60, aoR=30, elR=30, afL=20, aoL=30, fistR=.1, fistL=.1, wing=12, sweep=0, hfL=50, knL=80, hfR=24, knR=60, nose=0)),
 (2.98, dict(LAND, ik=1, by=0, flip=-360, bz=-96, lean=24, plean=8, af=2, ao=20, el=26, wing=-8, flap=16)), (3.22, dict(bz=-84, lean=20, wing=-3, flap=6)), (3.6, dict(REST, flip=-360))]
M['天鉤・空振り'] = GRAB + [(1.24, dict(bz=-60, by=-80, spin=32, yaw=28, flip=20, lean=26, fistR=.8, afR=74)),
 (1.4, dict(ik=1, bz=-140, by=-60, spin=30, flip=0, bank=0, lean=44, plean=20, yaw=20, fyL=-90, fxL=10, fyR=50, fpR=36, fxR=14, afR=52, aoR=0, elR=14, afL=-30, aoL=40, wing=-14, flap=30, nod=-14, turn=-14, nose=18)),
 (1.72, dict(bz=-146, by=-56, spin=24, lean=47, afR=36, fistR=.3, wing=-9, flap=18)), (2.06, dict(bz=-134, by=-50, lean=40, spin=18, wing=-6, nose=8)),
 (2.42, dict(bz=-66, by=-22, spin=6, lean=18, plean=8, yaw=6, fyL=-56, fyR=24, fpR=10, fxR=4, fxL=4, afR=12, aoR=12, afL=4, aoL=14, el=24, wing=3, flap=4, nod=-2, turn=0, nose=0)), (2.6, dict(bz=-32, by=-6, lean=8, plean=3, yaw=1, spin=2, fyL=-24, fzL=14, fyR=6, fpR=2)), (2.86, REST)]
