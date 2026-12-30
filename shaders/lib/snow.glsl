/*
 * Celestia v2 - lib/snow.glsl
 * Falling snow drawn on world-anchored planes, so flakes parallax as you walk
 * and hide behind blocks. Returns coverage 0..1.
 */
/* fewer planes for lighter snow: the cost is per screen pixel */
#if SNOWFALL == 1
  #define SNOW_PLANES 2
  #define SNOW_REACH 10.0
#elif SNOWFALL == 2
  #define SNOW_PLANES 3
  #define SNOW_REACH 14.0
#else
  #define SNOW_PLANES 4
  #define SNOW_REACH 20.0
#endif

float snowPlane(vec2 p, float t, float px, float density) {
    p.y += frameTimeCounter * 0.8;
    p.x += sin(p.y * 0.9 + frameTimeCounter * 0.4) * 0.25;
    vec2 cell = floor(p / 0.8);
    float h = hash12(mod(cell, 960.0));
    if (h > density) return 0.0;
    vec2 c = (cell + 0.2 + 0.6 * hash22(mod(cell, 960.0) + 3.0)) * 0.8;
    c.x += 0.10 * sin(frameTimeCounter * 1.3 + h * 60.0);
    float r = max(0.028 + 0.040 * fract(h * 17.0), px);
    return smoothstep(r, r * 0.25, length(p - c));
}

float snowfall(vec3 dirW, float dist) {
    float density = (SNOWFALL == 1) ? 0.16 : ((SNOWFALL == 2) ? 0.34 : 0.62);
    vec3 cam = mod(cameraPosition, 768.0);
    vec3 d = dirW;
    d.x += 1.0e-5;
    d.z += 1.0e-5;
    float wind = (SNOWFALL == 3) ? frameTimeCounter * 2.4 : frameTimeCounter * 0.25;
    float sum = 0.0;
    for (int axis = 0; axis < 2; axis++) {
        float o = (axis == 0) ? cam.x : cam.z;
        float v = (axis == 0) ? d.x : d.z;
        float weight = smoothstep(0.15, 0.65, abs(v));
        if (weight <= 0.0) continue;
        float first = (v > 0.0) ? floor(o / 3.0) + 1.0 : ceil(o / 3.0) - 1.0;
        for (int i = 0; i < SNOW_PLANES; i++) {
            float k = first + float(i) * sign(v);
            float t = (k * 3.0 - o) / v;
            if (t > dist || t > SNOW_REACH) break;
            vec3 hit = cam + d * t;
            vec2 p = (axis == 0) ? hit.zy : hit.xy;
            p.x += wind + mod(k, 256.0) * 1.37;
            float fade = smoothstep(0.4, 1.8, t) * (1.0 - smoothstep(SNOW_REACH * 0.5, SNOW_REACH, t));
            sum += snowPlane(p, t, t * 0.0016, density) * fade * weight;
        }
    }
    return saturate(sum);
}
