#!/bin/bash
# 解いて、測って、絵にする: t.sh 名前 技 始め 終わり コマ,…
cd /home/user/flowwork/author; export OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1 DRAFT=1
python3 nf.py $1 $2 2>&1 | tail -6 | cut -c1-420
(python3 fr.py $1 $2 $3 $4 1 > ../out/$1.txt & python3 sh.py $1 $2 /tmp/claude-0/s/293457622661/scratchpad/$1.png ${6:-game,left,top} $5 & wait) 2>/dev/null; cat ../out/$1.txt
