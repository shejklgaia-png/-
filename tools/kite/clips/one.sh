# one.sh '{"who":..,"seed":..}' limit level
d=$(mktemp -d); echo "{\"scene\":\"res://kite_gate/kite_battle.tscn\",\"view\":\"res://tools/battle_bots/kite_view.gd\",\"limit\":$2,\"level\":\"$3\",\"tuning\":\"res://kite_gate/kite_tuning.gd\",\"fights\":[$1]}" > $d/j.json
cd /home/claude/g; HOME=$d XDG_DATA_HOME=$d XDG_CONFIG_HOME=$d DBG=1 /home/claude/tools/godot/Godot_v4.7.2-stable_linux.x86_64 --headless --fixed-fps 60 --audio-driver Dummy --path . -s res://tools/battle_bots/run.gd -- $d/j.json 2>&1 | grep -E "^D|FIGHT|ERROR|at:" | cut -c1-420
