#!/bin/bash
# 途中の道具と結果を作業枝へ保存する: save.sh "説明" 結果の名前.pkl …
set -eu
M="$1"; shift; T=/home/user/remake/tools/flow_motion/remake; cd /home/user/flowwork/author
for f in nf.py kt.py fr.py sh.py t.sh putn.py film.sh ig.py strip2.py yaw.py make.py floor.py cmpmov.py arms2.sh hitnum.py pgvid.sh save.sh nh.py joint.py numall.py numn.py gapn.py normal2.py elbowdir.py cutin.py rec.sh der.sh putall.sh; do cp "$f" "$T/author/$f"; done
cp ../out/kf/ktab.pkl "$T/data/kf/ktab.pkl"; for n in "$@"; do xz -kc "../out/$n.pkl" > "$T/data/$n.pkl.xz"; done
cd /home/user/remake; git add tools/flow_motion/remake docs/agent; git commit -qm "$M

Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01RG8aknzT3czPnN9bwErBRi" || { echo 変更なし; exit 0; }
git push -q origin claude/great-sword-remake && git log --oneline -1
