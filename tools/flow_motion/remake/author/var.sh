#!/bin/bash
# var.sh 名前 "環境変数" "flow.py を書き換える python 文(s が中身)" [技]: となりに写しを作り、元を変えずに1つの技だけ解いて測る
cd "$(dirname "$0")"; n=$1; T=${4:-FLOW_1}; d=../v_$n; rm -rf $d; mkdir $d; cp *.py *.sh *.json $d/; [ -d cache ] && ln -s ../author/cache $d/cache; cd $d
[ -n "$3" ] && { python3 -c "
s=open('flow.py').read(); s0=s
$3
assert s!=s0,'変わっていない'
open('flow.py','w').write(s)" || exit 1; }
sed -i "s#\.\./out/try.pkl#../out/$n.pkl#" try.sh; ( env $2 bash try.sh $T; python3 meas.py ../out/$n.pkl $T ) > ../out/$n.log 2>&1; sed -i "/^  File\|^^/d" ../out/$n.log; cd ..; rm -rf v_$n
