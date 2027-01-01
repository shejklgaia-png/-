// Index maps are R8 or RG8 (low byte first). The palette is 1024 texels wide.
uniform highp sampler2D af_data : filter_nearest, repeat_disable;
uniform highp sampler2D af_palette : filter_nearest, repeat_disable;
uniform highp vec4 af_region = vec4(0.0);
uniform highp int af_base = 0;
uniform highp int af_split = 0;

vec3 af_read(highp vec2 uv) {
    highp int offset = af_base;
    // ORG needs two independent 16-bit palettes. Claws share a stack of ten strips.
    if (af_split > 0 && uv.y >= 0.5) {
        offset += af_split;
    }
    if (af_region.x != af_region.z) {
        uv.y = (clamp(uv.y * af_region.x, 0.0, af_region.x - 0.0002) + af_region.y) / af_region.z;
    }
    highp vec2 code = round(texture(af_data, uv).rg * 255.0);
    highp int entry = offset + int(code.r);
    if (af_region.w > 1.5) {
        entry += int(code.g) * 256;
    }
    return texelFetch(af_palette, ivec2(entry & 1023, entry >> 10), 0).rgb;
}
