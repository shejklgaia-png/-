shader_type spatial;
// 遠景の霞は生成時に頂点色へ適用済み。空(α=0.5)だけカメラに追従し、床用の距離計算を省く。
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

void vertex() {
    if (abs(COLOR.a - 0.5) < 0.2) {
        VERTEX += CAMERA_POSITION_WORLD - NODE_POSITION_WORLD;
    }
}

void fragment() {
    ALBEDO = COLOR.rgb;
}
