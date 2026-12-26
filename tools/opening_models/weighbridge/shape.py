"""The weighbridge roof: what it is built of, in world metres (floor at -0.0335).
Shared by the crash and by the model, so that both speak of the same nodes."""
import numpy as np
FLOOR = -.0335
X0, X1, XM = -3.35, 1.45, -.95          # post lines and the middle rafter
ZF, ZR = -9.75, -12.75                  # front line, rear line
def top(z): return 3.44+(z-ZF)*.125      # underside of the sheets falls to the rear
MEMBERS = []                             # name, p, q, stations, section(w,h), mass per metre
def _m(n, p, q, k, sec, mass): MEMBERS.append((n, np.array(p, float), np.array(q, float), k, sec, mass))
for i, x in enumerate((X0, X1)):
    _m(f'PostF{i}', (x,FLOOR+.085,ZF), (x,top(ZF)-.42,ZF), 9, (.17,.17), 24)
    _m(f'PostR{i}', (x,FLOOR+.085,ZR), (x,top(ZR)-.42,ZR), 8, (.17,.17), 24)
_m('BeamF', (X0-.28,top(ZF)-.31,ZF), (X1+.28,top(ZF)-.31,ZF), 14, (.14,.22), 22)
_m('BeamR', (X0-.28,top(ZR)-.31,ZR), (X1+.28,top(ZR)-.31,ZR), 14, (.14,.22), 22)
for i, x in enumerate((X0, XM, X1)): _m(f'Rafter{i}', (x,top(-9.05)-.14,-9.05), (x,top(-13.35)-.14,-13.35), 11, (.10,.13), 11)
PURLIN_Z = (-9.14, -10.28, -11.30, -12.32, -13.26)
for i, z in enumerate(PURLIN_Z): _m(f'Purlin{i}', (-3.98,top(z)-.045,z), (1.92,top(z)-.045,z), 15, (.06,.075), 5)
# knee braces: post to beam, post to rafter
for i, x in enumerate((X0, X1)):
    s = 1 if i == 0 else -1
    _m(f'BraceF{i}', (x+s*.06,2.42,ZF), (x+s*.78,top(ZF)-.42,ZF), 4, (.07,.07), 7)
    _m(f'BraceR{i}', (x+s*.06,2.05,ZR), (x+s*.78,top(ZR)-.42,ZR), 4, (.07,.07), 7)
    _m(f'BraceS{i}', (x,2.45,ZF-.06), (x,top(-10.5)-.20,-10.5), 4, (.07,.07), 7)
COLS, NU, NV = 6, 4, 8
SHEETS = []                              # name, x0, x1, z0(front), z1(rear), lift above the purlins
w = 5.90/COLS
for c in range(COLS):
    for r, (z0, z1) in enumerate(((-8.93,-11.42),(-11.14,-13.47))):
        SHEETS.append((f'Sheet{c}{r}', -4.03+c*w-.035, -4.03+(c+1)*w+.035, z0, z1, .012+.012*(c%2)+(.022 if r == 0 else 0.)))
def sheet_nodes(s):
    n, x0, x1, z0, z1, up = s; g = np.zeros((NU, NV, 3))
    for i, x in enumerate(np.linspace(x0,x1,NU)):
        for j, z in enumerate(np.linspace(z0,z1,NV)): g[i,j] = (x, top(z)+up, z)
    return g
# loose things that stand under it: name, centre of the box, half size, mass
PROPS = [('Seat',(-1.44,.205,-10.997),(.33,.235,.26),38.),('Left',(-2.57,.31,-11.54),(.30,.34,.30),30.),('Right',(1.90,.39,-10.95),(.36,.42,.55),60.),('Bin',(2.60,.335,-12.53),(.42,.365,.31),45.)]
