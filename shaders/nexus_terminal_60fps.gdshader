// Opaque, depth-tested replacement for the three R6 meshes carrying N01–N06.
// No extra geometry, viewport, decoded video frames or per-frame texture uploads.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform sampler2D albedo_image : source_color, filter_linear_mipmap, repeat_enable;
uniform float brightness : hint_range(0.5, 1.5) = 1.0;
// Zero selects R6. The recovery room uses its original eight-key 4x2 sheets.
uniform float sheet_rate = 0.0;
uniform int sheet_mode = -1;
uniform float playback_fps = 60.0;
varying float seconds;

void vertex() {
    // 480 samples. Every motion and each integer-rate sheet loops in 8 seconds.
    seconds = floor(mod(TIME, 8.0) * playback_fps) / playback_fps;
}

vec3 sheet_frame(vec2 uv, float index) {
    vec2 cell = vec2(mod(index, 4.0), floor(index / 4.0));
    vec2 inset = vec2(0.5) / vec2(textureSize(albedo_image, 0));
    vec2 origin = cell * vec2(0.25, 0.5);
    return textureLod(albedo_image, origin + clamp(uv * vec2(0.25, 0.5),
        inset, vec2(0.25, 0.5) - inset), 0.0).rgb;
}

vec3 recovery_frame(vec2 uv, float key) {
    float current = mod(floor(key), 8.0);
    float amount = fract(key);
    if (sheet_mode == 1 || sheet_mode == 4) {
        // OS DIAG and ARCHIVE advance ten texels per key. Read the upper
        // and lower halves from aligned rows instead of blending letters.
        float h = float(textureSize(albedo_image, 0).y) * 0.5;
        float y = uv.y * h;
        if (y >= 38.0 && y < h - 25.0) {
            if (current == 7.0) {
                // The last and first pages contain different lines.
                return sheet_frame(uv, y < mix(38.0, h - 25.0, amount) ? 0.0 : 7.0);
            }
            float lower = step(h * 0.5, y);
            vec2 shifted = uv + vec2(0.0, (amount - lower) * 10.0 / h);
            return sheet_frame(shifted, current + lower);
        }
    } else if (sheet_mode == 0 && uv.x < 0.24 && uv.y < 0.55) {
        // Keep the CORE LOAD digits legible during a value change.
        amount = step(0.5, amount);
    }
    return mix(sheet_frame(uv, current), sheet_frame(uv, mod(current + 1.0, 8.0)), amount);
}

// Keep the ends of each graph fixed. Move the original bars and their caps
// within the chart, without scaling the labels or sampling adjacent tiles.
float bar_offset(float y, float top, float bottom, float column, float angle) {
    float h = bottom - top;
    float u = clamp((y - top) / h, 0.0, 1.0);
    float wave = 0.55 * sin(2.0 * angle + 1.7 * column)
        + 0.32 * sin(5.0 * angle - 0.9 * column);
    return h * u * (1.0 - u) * wave;
}

vec3 room_frame(vec2 uv, float angle) {
    // Coordinates are texels of the authored 2048-square R6 atlas.
    // Archive/Housing also contains ordinary metal and signage. Pass them through.
    vec2 p = uv * 2048.0;
    vec2 tap = p;
    vec2 radar = p - vec2(640.0, 656.0);
    float link_gain = 1.0;
    float sweep = 0.0;
    if (p.y >= 512.0 && p.y < 768.0) {
        if (p.x >= 85.0 && p.x < 245.0 && p.y >= 580.0 && p.y < 712.0) {
            // SYSTEM — scroll the original trace between matching endpoints.
            tap.x = 86.0 + mod(p.x - 86.0 + seconds * 78.0, 156.0);
        } else if (p.x >= 370.0 && p.x < 497.0 && p.y >= 575.0 && p.y < 751.0) {
            // LINK — the SHELL row contains all six illuminated segments.
            float row = floor((p.y - 575.0) / 44.0);
            tap.y += (1.0 - row) * 44.0;
            float end_x = 466.0 + 19.0 * sin(angle * 3.0 + row * 1.7)
                + 9.0 * sin(angle * 5.0 - row);
            link_gain = 1.0 - 0.72 * smoothstep(end_x - 6.0, end_x + 6.0, p.x);
        } else if (dot(radar, radar) < 88.0 * 88.0) {
            // TRAINING — erase the baked wedge using the opposite grid quadrant.
            if (radar.x > 0.0 && radar.y < 0.0) {
                tap -= 2.0 * radar;
            }
            vec2 ray = vec2(cos(angle * 2.0), sin(angle * 2.0));
            float along = dot(radar, ray);
            float behind = dot(radar, vec2(ray.y, -ray.x));
            float core = 1.0 - smoothstep(1.5, 3.5, abs(behind));
            float tail = smoothstep(0.0, 2.0, behind)
                * (1.0 - smoothstep(0.0, max(1.0, along * 0.8), behind));
            sweep = smoothstep(6.0, 14.0, along) * max(core, 0.5 * tail);
        } else if (p.x >= 787.0 && p.x < 1000.0) {
            // TRACK — thirteen independent amber columns.
            float column = floor((p.x - 787.0) / 16.4);
            tap.y += bar_offset(p.y, 570.0, 695.0, column, angle);
        }
    } else if (p.y >= 768.0 && p.y < 1024.0) {
        if (p.x < 256.0 && p.y >= 828.0 && p.y < 1004.0) {
            // ARCHIVE — four rows of 44 pixels. Keep the header stationary.
            tap.y = 828.0 + mod(p.y - 828.0 + seconds * 44.0, 176.0);
        } else if (p.x >= 270.0 && p.x < 498.0) {
            // ANALYSIS — leave the horizontal grid between columns untouched.
            float lane = (p.x - 269.5) / 22.7;
            if (abs(fract(lane) - 0.5) < 0.36) {
                tap.y += bar_offset(p.y, 823.0, 984.0, floor(lane), -angle);
            }
        }
    }
    // Use the undistorted footprint at the scroll seams so a wrap never
    // samples an unrelated low-resolution mip of the entire room.
    vec3 pixel = textureGrad(albedo_image, tap / 2048.0, dFdx(uv), dFdy(uv)).rgb;
    pixel *= mix(1.0, link_gain, smoothstep(0.25, 0.8, pixel.g));
    return mix(pixel, vec3(1.0, 0.72, 0.24), sweep);
}

void fragment() {
    if (sheet_rate > 0.0) {
        ALBEDO = recovery_frame(UV, seconds * sheet_rate);
    } else {
        vec3 tint = COLOR.rgb;
        if (!OUTPUT_IS_SRGB) {
            tint = mix(tint / 12.92, pow((tint + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), tint));
        }
        ALBEDO = room_frame(UV, seconds * (TAU / 8.0)) * tint * brightness;
    }
}
