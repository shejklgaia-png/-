vec3 crw_window(vec3 p, vec3 n, vec3 r, float v, float pitch) {
    bool slat = v > 0.5;
    float t = clamp((slat ? v - 0.52 : v - 0.01) / 0.47, 0.0, 1.0);
    vec3 slip = r / max(-dot(r, n), 0.30) + n;
    float tilt = p.x < 0.0 ? -0.22 : 0.22;
    vec3 across = vec3(tilt, 1.0, 0.0);
    // 縁の暗い枠と、奥へ落ちる側の壁
    float wall = smoothstep(0.10, 0.52, t);
    // 奥の面: 中央が明るい。むらは奥行きに合わせてずれる
    vec3 low = p + slip * pitch * 1.6;
    float haze = 0.5 + 0.5 * sin(dot(low, vec3(1.0, 0.7, 0.6)) / pitch * 1.3);
    vec3 col = mix(vec3(0.23, 0.35, 0.002), vec3(0.60, 0.84, 0.009), clamp(t * 1.15 - 0.06 + haze * 0.12, 0.0, 1.0));
    col = mix(col, vec3(0.86, 1.0, 0.17), smoothstep(0.78, 1.0, t) * (0.25 + 0.35 * haze));
    if (slat) {
        // 手前の桟と、奥の面に落ちるその影
        float near = abs(fract(dot(p + slip * pitch * 0.45, across) / pitch) - 0.5);
        float shade = abs(fract(dot(p + slip * pitch * 1.6, across) / pitch) - 0.5);
        col *= mix(0.50, 1.0, smoothstep(0.08, 0.26, shade)) * mix(0.45, 1.0, smoothstep(0.15, 0.85, t));
        col = mix(col * 0.22, col, smoothstep(0.06, 0.13, near));
    }
    col = mix(vec3(0.020, 0.042, 0.002), col, wall);
    vec3 mirror = reflect(r, n);
    col += vec3(0.42, 0.55, 0.40) * smoothstep(0.05, 0.0, abs(mirror.y - 0.58)) * step(0.08, t);
    return clamp(col, 0.0, 1.0);
}
