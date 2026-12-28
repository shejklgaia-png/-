# 前の技ちがい16本を本番の細かさで解く(4本ずつ同時)
export OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1 DRAFT=1; unset FAST
printf '%s\n' ${@:-SL_U SL_V SL_SL SL_SR U_U SR_SR SR_U SR_V SR_SL U_V U_SL U_SR V_U V_V V_SL V_SR} | xargs -P 4 -I{} sh -c 'python3 nf.py d_{} FLOW_{} > ../out/d_{}.log 2>&1 || echo 失敗 {}'
