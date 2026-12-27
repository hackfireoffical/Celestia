/*
 * Celestia v2 - lib/raindrops.glsl
 * Lens droplets. Returns xy = refraction offset, z = mask.
 */
vec3 dropLayer(vec2 uv, float scale, float t, float amount) {
    vec2 p = uv * vec2(scale, scale * 0.6);
    vec2 cell = floor(p);
    float h = hash12(cell + scale);
    if (h > 0.34 * amount) return vec3(0.0);
    vec2 r = hash22(cell + 11.0);
    float life = fract(t * (0.10 + 0.16 * r.x) + r.y);
    float slide = step(0.55, r.x) * life * life * 0.45;      /* heavy drops run down */
    vec2 centre = vec2(0.3 + 0.4 * r.y, 0.72 - slide);
    centre.x += sin(slide * 30.0 + h * 40.0) * 0.04 * step(0.55, r.x);
    vec2 q = (fract(p) - centre) * vec2(1.0, 1.0 / 0.6);
    float size = 0.10 + 0.12 * r.y;
    float m = smoothstep(size, size * 0.55, length(q * vec2(1.0, 0.85)));
    /* bead trail left behind a running drop */
    float above = fract(p).y - centre.y;
    vec2 b = vec2(q.x, (fract(above * 11.0) - 0.5) * 0.15);
    float trail = smoothstep(size * 0.35, 0.0, length(b)) * step(0.0, above) * step(above, slide) ;
    float fade = smoothstep(0.0, 0.06, life) * (1.0 - smoothstep(0.65, 1.0, life));
    float mask = max(m, trail * 0.7) * fade;
    return vec3(q / size * mask, mask);
}

vec3 screenDrops(vec2 uv, float aspect, float t, float amount) {
    vec2 p = vec2(uv.x * aspect, uv.y);
    return dropLayer(p, 7.0, t, amount) + dropLayer(p + 3.7, 13.0, t * 1.3, amount);
}
