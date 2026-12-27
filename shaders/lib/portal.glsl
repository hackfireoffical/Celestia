/*
 * Celestia v2 - lib/portal.glsl
 * Parallax portals: several animated layers placed behind the block face.
 */
vec3 portal3D(vec3 rel, vec3 nw, bool isEnd) {
    vec3 wp = rel + mod(cameraPosition, 256.0);
    vec3 v = normalize(rel);
    vec3 an = abs(nw);
    vec2 uv;
    vec2 ray;
    float vn;
    if (an.x > 0.5)      { uv = wp.zy; ray = v.zy; vn = abs(v.x); }
    else if (an.y > 0.5) { uv = wp.xz; ray = v.xz; vn = abs(v.y); }
    else                 { uv = wp.xy; ray = v.xy; vn = abs(v.z); }
    ray /= max(vn, 0.18);
    float t = frameTimeCounter;
    vec3 col = isEnd ? vec3(0.002, 0.006, 0.012) : vec3(0.070, 0.004, 0.160);
    for (int i = 0; i < PORTAL_LAYERS; i++) {
        float k = float(i);
        float fade = 1.0 / (1.0 + k * 0.45);
        if (isEnd) {
            float sc = 5.0 + k * 1.5;
            vec2 q = (uv + ray * (0.35 + k * 0.55)) * sc + vec2(t * (0.10 + 0.04 * k), -t * 0.07 * k);
            vec2 c = floor(q);
            float h = hash12(c + k * 17.0);
            float star = step(0.84, h) * smoothstep(0.42, 0.0, length(q - c - 0.5));
            vec3 tint = mix(vec3(0.20, 0.90, 0.75), vec3(0.65, 0.45, 1.00), hash12(c + 3.0));
            col += tint * star * fade * (1.6 + 0.8 * sin(t * 2.0 + h * 40.0));
            col += vec3(0.01, 0.09, 0.11) * sq(vnoise2(q * 0.22 + k * 5.0)) * fade;
        } else {
            vec2 q = uv + ray * (0.06 + k * 0.28);
            q += 0.22 * vec2(sin(q.y * 3.1 + t * 1.1 + k), cos(q.x * 2.7 - t * 0.9 + k * 2.0));
            float n = vnoise2(q * (2.4 + k * 0.4) + vec2(t * 0.25, -t * (0.55 - 0.05 * k)));
            float s = 1.0 - abs(n * 2.0 - 1.0);
            s *= s * s;
            col += mix(vec3(0.30, 0.02, 0.75), vec3(1.00, 0.45, 1.00), s) * s * fade * 0.85;
        }
    }
    return col;
}
