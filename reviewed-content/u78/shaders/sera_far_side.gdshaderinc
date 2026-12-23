// Depth cue for the player's far-side arm and leg (scripts/sera_far_side.gd).
// Both values stay 0 everywhere else, which leaves the shaded color unchanged.
uniform float far_amount = 0.0; // darken
uniform float far_haze = 0.0;
uniform float far_haze_light = 0.44;

vec3 sera_far_side(vec3 color) {
    color = mix(color, mix(color * 0.55, vec3(0.090, 0.129, 0.184), 0.35), far_amount);
    return mix(color, mix(vec3(0.090, 0.129, 0.184), vec3(0.439, 0.537, 0.604), far_haze_light), far_haze * 0.75);
}

float sera_far_glow() {
    return 1.0 - 0.35 * max(far_amount, far_haze);
}
