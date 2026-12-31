uniform bool disable_reveal = false;

// Positive IEEE-754 floats sort in unsigned bit order. Check the bits before
// arithmetic so fast-math cannot fold away NaN/Inf tests on mobile GPUs.
bool reveal_unit(float x) {
    return floatBitsToUint(x) <= floatBitsToUint(1.0);
}

void apply_reveal(vec2 v, float depth, inout vec3 color, inout float z) {
    if (disable_reveal) return;
    vec2 delta = (v - playerUV) * vec2(span, span / viewAspect);
    float radius = length(vec2(delta.x, max(0.0, abs(delta.y) - 0.61)));
    if (radius >= 1.22) return;
    vec2 uv = (v - patchUV.xy) * patchUV.zw;
    if (!reveal_unit(uv.x) || !reveal_unit(uv.y)) return;

    // A zero fade also skips drawing the patch. Its textures may be empty.
    float visibility = texture(fade, vec2(0.5)).r;
    if (!reveal_unit(visibility) || visibility == 0.0) return;
    float opacity = visibility * (1.0 - smoothstep(0.57, 1.22, radius));
    if (opacity == 0.0) return;

    vec4 encoded = texture(throughDepth, _fy(uv));
    if (!reveal_unit(encoded.r) || !reveal_unit(encoded.g)) return;
    float behind = _unpack(encoded).r;
    // The depth viewport clears to (1, 0, 1), with no surface to reveal.
    if (behind <= 0.0 || behind >= 1.0) return;
    float separation = (behind - depth) * range;
    float weight = opacity * smoothstep(0.003, 0.04, separation);
    if (!reveal_unit(weight) || weight == 0.0) return;

    vec3 patch_color = texture(throughColor, _fy(uv)).rgb;
    // Preserve HDR highlights up to the viewport's half-float limit.
    if (any(greaterThan(floatBitsToUint(patch_color), uvec3(floatBitsToUint(65504.0))))) return;
    if (all(equal(patch_color, vec3(0.0)))) return;
    color = mix(color, patch_color, 0.86 * weight);
    z = mix(z, 0.0, weight);
}
