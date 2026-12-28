#!/bin/bash
# vs.sh 名前...: var.sh の結果を短く並べる
for a in "$@"; do echo "== $a"; cut -c1-300 "$(dirname "$0")/../out/$a.log" | grep -v "^ *[a-z]*Error\|Traceback" ; done
