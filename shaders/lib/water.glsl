/*
 * Celestia v2 - lib/water.glsl
 * Screen-space reflection and refraction against the opaque scene copy.
 */
uniform sampler2D gaux1;       /* colortex4: opaque scene, written by deferred */
uniform sampler2D depthtex1;   /* opaque depth */

vec3 toScreen(vec3 p) {
    vec4 c = gbufferProjection * vec4(p, 1.0);
    return c.xyz / c.w * 0.5 + 0.5;
}

/* rgb = reflected colour, a = confidence */
vec4 traceReflection(vec3 start, vec3 r, float jitter) {
    float stp = 0.20 + 0.01 * length(start);
    vec3 prev = start;
    vec3 p = start + r * stp * (0.5 + jitter);
    for (int i = 0; i < 20; i++) {
        vec3 s = toScreen(p);
        if (p.z > -near || s.x < 0.0 || s.x > 1.0 || s.y < 0.0 || s.y > 1.0) break;
        float d = texture2D(depthtex1, s.xy).r;
        float behind = viewPosFromDepth(s.xy, d).z - p.z;
        if (d < 1.0 && d > 0.56 && behind > 0.0 && behind < stp * 2.0 + 0.3) {
            vec3 lo = prev;
            vec3 hi = p;
            for (int j = 0; j < 4; j++) {
                vec3 mid = (lo + hi) * 0.5;
                vec3 m = toScreen(mid);
                if (viewPosFromDepth(m.xy, texture2D(depthtex1, m.xy).r).z > mid.z) hi = mid;
                else lo = mid;
            }
            vec2 uv = toScreen(hi).xy;
            vec2 e = smoothstep(vec2(0.0), vec2(0.08), uv) * smoothstep(vec2(0.0), vec2(0.08), 1.0 - uv);
            return vec4(texture2D(gaux1, uv).rgb, e.x * e.y);
        }
        prev = p;
        stp *= 1.22;
        p += r * stp;
    }
    return vec4(0.0);
}

/* what is under the surface, bent by the waves and tinted by depth */
vec3 refractScene(vec3 pos, vec3 bend, vec3 deep) {
    vec2 base = gl_FragCoord.xy / vec2(viewWidth, viewHeight);
    float dist = length(pos);
    float floorDist = length(viewPosFromDepth(base, texture2D(depthtex1, base).r));
    float shallow = clamp(floorDist - dist, 0.0, 1.0);        /* no bending at the shoreline */
    vec2 uv = clamp(base + bend.xy * 0.11 * shallow / (1.0 + dist * 0.08), vec2(0.001), vec2(0.999));
    float d = length(viewPosFromDepth(uv, texture2D(depthtex1, uv).r));
    if (d < dist) { uv = base; d = floorDist; }               /* never pull in things in front */
    vec3 trans = exp(-max(d - dist, 0.0) * vec3(0.42, 0.15, 0.11) * (WATER_OPACITY * 1.6));
    return texture2D(gaux1, uv).rgb * trans + deep * (1.0 - trans);
}
