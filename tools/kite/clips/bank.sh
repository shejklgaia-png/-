#!/bin/bash
# author -> GLB -> bank -> repo and copy
set -e; cd /tmp/boss_kit/kit; unset KOUT; python3 kite2_clips.py all > /tmp/clips.log; tail -1 /tmp/clips.log
cp /tmp/boss_kit/out/KITE2.glb /home/claude/-/docs/modeling_reviews/kite_v3/KITE_motions.glb; /tmp/sync.sh
cd /home/claude/g; /home/claude/tools/godot/Godot_v4.7.2-stable_linux.x86_64 --headless --path . -s tools/kite/build_motion_bank.gd -- /tmp/boss_kit/out/KITE2.glb 2>&1 | grep -E "saved|ERROR|error" | cut -c1-200
cp /home/claude/g/kite_gate/kite_motion_bank.res /home/claude/-/kite_gate/; ls -la /home/claude/-/kite_gate/kite_motion_bank.res
