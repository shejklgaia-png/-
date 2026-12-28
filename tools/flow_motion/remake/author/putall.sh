# 全部の技を試しの写し(game/)の表へ入れる
D="d_U_V d_U_U d_U_SR d_U_SL d_SR_V d_SR_U d_SR_SR d_SR_SL d_SL_V d_SL_U d_SL_SR d_SL_SL d_V_V d_V_U d_V_SR d_V_SL"
DRAFT=1 python3 putn.py ${1:-../game/assets/arms/poses.gd} w_uk w_srk w_slk w_vk w_h w_a w_m $D w_heavy
