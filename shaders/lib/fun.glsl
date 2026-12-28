/*
 * Celestia v2 — lib/fun.glsl
 * Purpose : the Fun Zone screen effects used by final.fsh. Needs colortex0 and
 *           depthtex0 to be declared before it is included.
 */
#ifndef CELESTIA_FUN_GLSL
#define CELESTIA_FUN_GLSL

vec2 funWarp(vec2 uv) {
#if UPSIDE_DOWN == 1
    uv.y = 1.0 - uv.y;
#endif
#if MIRROR_MODE == 1
    uv.x = 0.5 - abs(uv.x - 0.5);
#elif MIRROR_MODE == 2
    vec2 k = (uv - 0.5) * vec2(aspectRatio, 1.0);
    float ang = atan(k.y, k.x) + frameTimeCounter * 0.08;
    ang = abs(mod(ang, 1.0471976) - 0.5235988);
    uv = 0.5 + vec2(cos(ang), sin(ang)) * length(k) / vec2(aspectRatio, 1.0);
    uv = 1.0 - abs(mod(uv, 2.0) - 1.0);        /* fold back instead of smearing */
#endif
#if FUN_FILTER == 9
    float line = floor(uv.y * 120.0);
    uv.x += (hash12(vec2(line, floor(frameTimeCounter * 12.0))) - 0.5) * 0.006
          + step(0.97, fract(uv.y * 0.7 - frameTimeCounter * 0.23)) * 0.025;
#endif
#if DIZZY == 1
    uv += vec2(sin(uv.y * 5.0 + frameTimeCounter * 1.7), cos(uv.x * 4.0 + frameTimeCounter * 1.3)) * 0.009;
#endif
#if BODYCAM == 1
    vec2 q = uv - 0.5;
    uv = 0.5 + q * (0.86 + 0.42 * dot(q, q));
#endif
#if FUN_FILTER == 1
    vec2 c = uv * 2.0 - 1.0;
    c *= 1.0 + 0.045 * c.yx * c.yx;
    uv = c * 0.5 + 0.5;
#elif FUN_FILTER == 8
    vec2 grid = vec2(110.0, 110.0 / aspectRatio);
    uv = (floor(uv * grid) + 0.5) / grid;
#endif
    return clamp(uv, vec2(0.001), vec2(0.999));
}

float funEdge(vec2 uv) {
    vec2 px = 1.6 / vec2(viewWidth, viewHeight);
    float c = 1.0 / max(1.0 - texture2D(depthtex0, uv).r, 0.00002);
    float s = 1.0 / max(1.0 - texture2D(depthtex0, uv + vec2(px.x, 0.0)).r, 0.00002)
            + 1.0 / max(1.0 - texture2D(depthtex0, uv - vec2(px.x, 0.0)).r, 0.00002)
            + 1.0 / max(1.0 - texture2D(depthtex0, uv + vec2(0.0, px.y)).r, 0.00002)
            + 1.0 / max(1.0 - texture2D(depthtex0, uv - vec2(0.0, px.y)).r, 0.00002);
    return smoothstep(0.03, 0.12, abs(s - 4.0 * c) / c);
}

/* display colour in, display colour out. tc = screen position, uv = warped */
vec3 funColor(vec3 o, vec2 tc, vec2 uv) {
    float y = luma(o);
#if FUN_FILTER == 1
    o *= 0.88 + 0.12 * sin(tc.y * viewHeight * 1.6);
    o *= vec3(1.05, 1.0, 1.08);
#elif FUN_FILTER == 2
    o = vec3(saturate((y - 0.45) * 1.35 + 0.45));
#elif FUN_FILTER == 3
    o = saturate(vec3(y) * vec3(1.15, 0.95, 0.70) + vec3(0.03, 0.015, 0.0));
#elif FUN_FILTER == 4
    o = saturate(vec3(y * 2.6 - 0.8, 1.0 - abs(y * 2.6 - 1.3), 1.0 - y * 2.6));
#elif FUN_FILTER == 5
    float n = hash12(tc * vec2(viewWidth, viewHeight) + mod(float(frameCounter), 97.0));
    o = vec3(0.12, 1.0, 0.22) * saturate(pow(y, 0.6) * 1.25 + (n - 0.5) * 0.14);
    o *= smoothstep(0.95, 0.35, length(tc - 0.5) * 1.25);
#elif FUN_FILTER == 6
    o = floor(saturate(o * 1.15) * 5.0 + 0.5) / 5.0;
    o *= 1.0 - funEdge(uv);
#elif FUN_FILTER == 7
    vec3 soft = vec3(0.0);
    for (int i = 0; i < 8; i++) {
        float a = float(i) * 0.7854;
        soft += texture2D(colortex0, uv + vec2(cos(a) / aspectRatio, sin(a)) * 0.012).rgb;
    }
    soft /= 8.0;
    o = saturate(mix(o, sqrt(max(soft / (soft + 0.6), vec3(0.0))), 0.35) * vec3(1.05, 0.98, 1.08) + 0.04);
#elif FUN_FILTER == 8
    o = floor(o * 6.0 + 0.5) / 6.0;
#elif FUN_FILTER == 9
    o.r = mix(o.r, texture2D(colortex0, uv + vec2(0.006, 0.0)).r, 0.6);
    o.b = mix(o.b, texture2D(colortex0, uv - vec2(0.006, 0.0)).b, 0.6);
    o = mix(vec3(luma(o)), o, 0.75) * (0.90 + 0.10 * sin(tc.y * viewHeight * 1.3));
    o += (hash12(tc * 700.0 + fract(frameTimeCounter) * 91.0) - 0.5) * 0.09;
#elif FUN_FILTER == 10
    float st = floor(saturate(pow(y, 0.95) * 1.25 - 0.06) * 3.0 + 0.5);
    o = st < 0.5 ? vec3(0.06, 0.22, 0.06) : st < 1.5 ? vec3(0.19, 0.38, 0.19)
      : st < 2.5 ? vec3(0.55, 0.67, 0.06) : vec3(0.61, 0.74, 0.06);
#elif FUN_FILTER == 11
    o = mix(vec3(0.16, 0.02, 0.36), vec3(0.45, 1.0, 0.95), saturate(y * 1.2));
    o = mix(o, vec3(1.0, 0.38, 0.78), smoothstep(0.25, 0.55, y) * (1.0 - smoothstep(0.55, 0.85, y)));
#elif FUN_FILTER == 12
    float e = funEdge(uv);
    vec3 neon = 0.5 + 0.5 * cos(6.2831 * (uv.y + frameTimeCounter * 0.12 + vec3(0.0, 0.33, 0.67)));
    o = o * 0.12 + neon * e;
#elif FUN_FILTER == 13
    vec2 px = 2.5 / vec2(viewWidth, viewHeight);
    vec3 best = o;
    float bestV = 10.0;
    for (int q = 0; q < 4; q++) {
        vec2 dir = vec2((q == 0 || q == 2) ? -1.0 : 1.0, q < 2 ? -1.0 : 1.0) * px;
        vec3 m = vec3(0.0);
        float m2 = 0.0;
        for (int i = 0; i < 4; i++) {
            vec3 s = texture2D(colortex0, uv + dir * vec2(float(i / 2) + 0.3, mod(float(i), 2.0) + 0.3)).rgb;
            s = sqrt(s / (s + 0.6));
            m += s;
            m2 += luma(s) * luma(s);
        }
        m *= 0.25;
        float v = m2 * 0.25 - luma(m) * luma(m);
        if (v < bestV) { bestV = v; best = m; }
    }
    o = saturate(mix(vec3(luma(best)), best, 1.3));
#elif FUN_FILTER == 14
    o = 1.0 - saturate(o);
#endif
#if RAINBOW_VISION == 1
    {
        float a = frameTimeCounter * 0.6;
        vec3 ax = vec3(0.57735);
        o = saturate(o * cos(a) + cross(ax, o) * sin(a) + ax * dot(ax, o) * (1.0 - cos(a)));
    }
#endif
#if FILM_GRAIN == 1
    float g = hash12(tc * vec2(viewWidth, viewHeight) + mod(float(frameCounter), 61.0) * 3.1) - 0.5;
    o += g * 0.07 * (1.0 - 0.6 * y);
#endif
#if CINEMA_BARS == 1
    o *= step(0.10, tc.y) * step(tc.y, 0.90);
#endif
    return o;
}

#endif
