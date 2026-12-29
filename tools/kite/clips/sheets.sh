#!/bin/bash
# sheets.sh "NAME times size cy" ...  : up to 4 in parallel, stacked into out/all.png
i=0; L=""; for a in "$@"; do set -- $a; /tmp/boss_kit/kit/k2.sh $1 $2 $3 $4 p$i & L="$L /tmp/boss_kit/out/k_p$i.png"; i=$((i+1)); done > /tmp/boss_kit/out/log.txt 2>&1; wait; grep -v "sheet\|KB\|Done\|\^\^\|~~" /tmp/boss_kit/out/log.txt | cut -c1-260
python3 - <<P
from PIL import Image
a=[Image.open(f'/tmp/boss_kit/out/k_p{i}.png') for i in range($i)]; W=Image.new('RGB',(max(i.width for i in a),sum(i.height for i in a))); y=0
for i in a: W.paste(i,(0,y)); y+=i.height
W.save('/tmp/boss_kit/out/all.png'); print(W.size)
P
