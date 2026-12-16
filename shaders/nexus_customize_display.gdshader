// Opaque, depth-tested monitor glass. Existing HUD is sampled, not lit as paint.
shader_type spatial;
render_mode unshaded, cull_back, fog_disabled;

uniform sampler2D content_texture : source_color, filter_linear, repeat_disable;
uniform vec4 content_crop = vec4(0.0, 0.0, 1.0, 1.0);
uniform bool use_content = false;
uniform float boot = 0.20;
uniform float feed = 0.0;
uniform vec4 glass_tint : source_color = vec4(0.051, 0.082, 0.106, 1.0);
uniform vec4 boot_tint : source_color = vec4(0.076, 0.14, 0.176, 1.0);

void fragment() {
    vec3 glass = mix(glass_tint.rgb, boot_tint.rgb, (1.0 - smoothstep(0.0, 1.0, UV.y)) * boot);
    vec3 color = glass;
    if (use_content) {
        // Keep texture filtering inside the selected rect on small displays.
        vec2 inset = min(0.5 / vec2(textureSize(content_texture, 0)), 0.49 * content_crop.zw);
        vec2 pixel = clamp(UV * content_crop.zw, inset, content_crop.zw - inset);
        vec4 content = texture(content_texture, content_crop.xy + pixel);
        // Composited 2D viewport footage has premultiplied coverage. A fully
        // transparent section leaves physical glass, not a hole in the pane.
        color = mix(glass, glass * (1.0 - content.a) + content.rgb, feed);
    }
    ALBEDO = color;
}
