#!/bin/bash
# 残りの技の撮影(今のゲーム=o_、新しい=n_): filmall.sh 名前… (2本ずつ)
cd "$(dirname "$0")"; declare -A Q=([n]="1,N,N combo=NORMAL" [h]="1,N,N combo=GHEAVY" [m]="1,N,N3 combo=GHEAVY" [sr]="1,R combo=GHEAVY" [sl]="1,N,L combo=GHEAVY" [f1]="K,U,SR" [f2]="K,SR,SL" [f3]="K,SL,V")
for x in "$@"; do for g in game:n gbase:o; do echo "${g%:*} ${g#*:}_$x ${Q[$x]}"; done; done | AFT=60 xargs -P 2 -L 1 bash film.sh
