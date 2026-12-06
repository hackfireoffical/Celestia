/*
 * Celestia — lib/clouds.glsl
 * Purpose : the pack's signature clouds. CLOUD_MODE 1/2 march cubes with a 3D
 *           DDA (crisp faces, self shadow, silver lining), CLOUD_MODE 3 is a
 *           cheap layered 2D fallback for phones. Also exports the coverage
 *           field used for cloud shadows on the ground.
 * Author  : Celestia contributors (HackFire). License: MIT.
 */
#ifndef CELESTIA_CLOUDS_GLSL
#define CELESTIA_CLOUDS_GLSL

#include "/lib/settings.glsl"
#include "/lib/common.glsl"
#include "/lib/noise.glsl"
#include "/lib/sky.glsl"

#define CLOUD_CELL_Y 7.0
#define CLOUD_TOP_BIAS 0.72        // top faces brighter than sides
#define CLOUD_BOTTOM_BIAS 0.16

// Cloud slab in shader space (the camera sits at the origin).
void cloudSlab(out float y0, out float y1) {
    y0 = CLOUD_HEIGHT - cameraPosition.y;
    y1 = y0 + CLOUD_THICKNESS;
}

// Two-lobe value noise: the shape driver for the boxy cloud field.
float cloudNoise(vec2 col, float amount) {
    return vnoise2(col * 0.17 + vec2(11.3, 4.7)) * 0.68
         + vnoise2(col * 0.43 + vec2(2.1, 9.4)) * 0.24
         + hash12(col) * 0.08;
}

// Coverage field: how many cubes are stacked in this column (0 = clear sky).
float cloudLayersAt(vec2 col, float amount, float maxLayers) {
    vec2 drift = vec2(1.10, 0.45) * (frameTimeCounter * CLOUD_SPEED * 0.35);
    float h;
#if CLOUD_MODE == 2
    // Detailed mode warps the field so the mounds are less grid-like.
    vec2 warp = vec2(vnoise2(col * 0.06), vnoise2(col * 0.06 + 19.3)) * 1.6;
    h = fbm2((col + warp + drift) * 0.055) * 0.86 + hash12(col) * 0.14;
#else
    h = cloudNoise(col + drift, amount);
#endif
    float thresh = 0.74 - amount * 0.45;
    if (h <= thresh) return 0.0;
    return clamp(floor((h - thresh) * maxLayers * 0.45) + 1.0, 1.0, maxLayers);
}

// 1 when the neighbouring cube toward the sun is solid (cheap self shadow).
float cloudSunShadow(vec3 c, vec3 sunDir, float amount, float maxLayers) {
    vec3 q = c + floor(sunDir * 1.5 + 0.5);
    if (q.y < 0.0 || q.y >= maxLayers) return 0.0;
    return step(q.y + 0.5, cloudLayersAt(q.xz, amount, maxLayers));
}

// Layered 2D fallback: a soft sheet with a fake light tilt, no marching at all.
vec4 renderFlatClouds(vec3 rd, vec3 sunDir, float day, float twil, float rain) {
    float y0, y1;
    cloudSlab(y0, y1);
    if (abs(rd.y) < 0.02) return vec4(0.0);
    float t = (y0 + (y1 - y0) * 0.5) / rd.y;
    if (t <= 0.0) return vec4(0.0);
    vec2 p = rd.xz * t;
    float amount = clamp(CLOUD_AMOUNT + rain * 0.30, 0.0, 0.95);
    float n = fbm2(p * 0.0026 + vec2(1.1, 0.45) * frameTimeCounter * CLOUD_SPEED * 0.004);
    float cov = smoothstep(0.72 - amount * 0.45, 0.95 - amount * 0.30, n);
    float fade = smoothstep(0.02, 0.18, abs(rd.y)) * (1.0 - saturate(length(p) / 2600.0));
    vec3 ambient = mix(vec3(0.10, 0.13, 0.24), vec3(0.62, 0.70, 0.86), day);
    ambient = mix(ambient, vec3(0.64, 0.52, 0.52), twil * 0.4);
    vec3 sunC = mix(vec3(1.05, 0.98, 0.88), vec3(1.00, 0.54, 0.26), twil) * day;
    sunC *= 1.0 - rain * 0.8;
    float silver = pow(max(dot(rd, sunDir), 0.0), 8.0);
    vec3 col = ambient * 0.92 + sunC * (0.55 + silver * 0.9);
    col = mix(col, vec3(dot(col, vec3(0.3333))) * 0.75, rain * 0.6);
    return vec4(col * cov * fade, cov * fade);
}

// Volumetric boxy clouds. Returns premultiplied rgb and coverage in .a.
vec4 renderBoxyClouds(vec3 rd, vec3 sunDir, float day, float twil, float rain) {
#if CLOUD_MODE == 0
    return vec4(0.0);
#else
#if CLOUD_MODE == 3
    return renderFlatClouds(rd, sunDir, day, twil, rain);
#else
    float fade = smoothstep(0.035, 0.20, abs(rd.y));
    if (fade <= 0.0) return vec4(0.0);

    float y0, y1;
    cloudSlab(y0, y1);
    if (abs(rd.y) < 1e-4) return vec4(0.0);
    float tA = y0 / rd.y;
    float tB = y1 / rd.y;
    float tStart = max(min(tA, tB), 0.0);
    float tEnd = max(tA, tB);
    if (tEnd <= tStart) return vec4(0.0);

    float amount = clamp(CLOUD_AMOUNT + rain * 0.30, 0.0, 0.95);
    float maxLayers = max(CLOUD_THICKNESS / CLOUD_CELL_Y, 1.0);
    vec3 cs = vec3(CLOUD_CELL, CLOUD_CELL_Y, CLOUD_CELL);

    vec3 p = rd * tStart;
    vec3 c = floor(p / cs);
    vec3 fr = p / cs - c;
    vec3 stp = vec3(rd.x >= 0.0 ? 1.0 : -1.0, 1.0, rd.z >= 0.0 ? 1.0 : -1.0);
    vec3 inv = 1.0 / max(abs(rd), vec3(1e-4));
    vec3 tDelta = cs * inv;
    vec3 tMax = mix(fr, 1.0 - fr, step(0.0, stp)) * cs * inv;

    vec3 ambient = mix(vec3(0.10, 0.13, 0.26), vec3(0.60, 0.68, 0.84), day);
    ambient = mix(ambient, vec3(0.66, 0.52, 0.52), twil * 0.4);
    vec3 sunC = mix(vec3(1.05, 0.98, 0.88), vec3(1.00, 0.54, 0.26), twil) * day;
    ambient = mix(ambient, vec3(dot(ambient, vec3(0.3333))) * 0.80, rain * 0.70);
    sunC *= 1.0 - rain * 0.80;
    float silver = pow(max(dot(rd, sunDir), 0.0), 7.0);

    vec3 n = vec3(0.0, -1.0, 0.0);
    float s = tStart;
    float trans = 1.0;
    vec3 col = vec3(0.0);
    float layers = cloudLayersAt(c.xz, amount, maxLayers);

    for (int i = 0; i < CLOUD_STEPS; i++) {
        if (c.y >= maxLayers) break;
        float sNext = min(tMax.x, min(tMax.y, tMax.z));
        if (c.y >= 0.0 && c.y < layers) {
            float seg = max(sNext - s, 0.0);
            float a = 1.0 - exp(-seg * 0.085);
            float ndl = max(dot(n, sunDir), 0.0);
            float sh = cloudSunShadow(c, sunDir, amount, maxLayers);
            float faceLight = n.y > 0.5 ? CLOUD_TOP_BIAS
                            : (n.y < -0.5 ? CLOUD_BOTTOM_BIAS : 0.45);
            vec3 lit = ambient * (0.55 + 0.62 * faceLight)
                     + sunC * (ndl * (1.0 - sh * 0.90) + silver * 0.30 * (1.0 - sh * 0.60));
            col += trans * a * lit;
            trans *= 1.0 - a;
            if (trans < 0.04) break;
        }
        s = sNext;
        bool newCol = false;
        if (tMax.x <= tMax.y && tMax.x <= tMax.z) {
            c.x += stp.x; tMax.x += tDelta.x; n = vec3(-stp.x, 0.0, 0.0); newCol = true;
        } else if (tMax.y <= tMax.z) {
            c.y += 1.0; tMax.y += tDelta.y; n = vec3(0.0, -1.0, 0.0);
        } else {
            c.z += stp.z; tMax.z += tDelta.z; n = vec3(0.0, 0.0, -stp.z); newCol = true;
        }
        if (newCol) layers = cloudLayersAt(c.xz, amount, maxLayers);
        if (s > tEnd) break;
    }
    return vec4(col * fade, (1.0 - trans) * fade);
#endif
#endif
}

/* ---------------------------------------------------------------------------
 * Cloud shadows on the ground: project the world position along the sun onto the
 * cloud base and read the same coverage field. One noise lookup, no marching.
 * ------------------------------------------------------------------------- */
float cloudShadowFactor(vec3 worldPos, vec3 sunDir) {
#if defined(CLOUD_SHADOWS) && CLOUD_MODE != 0
    float y0, y1;
    cloudSlab(y0, y1);
    if (sunDir.y < 0.08) return 1.0;
    float t = (y0 - worldPos.y) / max(sunDir.y, 0.08);
    if (t < 0.0) return 1.0;
    vec2 p = worldPos.xz + sunDir.xz * t;
    float amount = clamp(CLOUD_AMOUNT + rainStrength * 0.30, 0.0, 0.95);
    float thresh = 0.74 - amount * 0.45;
    float h = cloudNoise(p, amount);
    float cov = smoothstep(thresh - 0.06, thresh + 0.10, h);
    // Soften with distance so the field never reads as a grid far away.
    float soften = smoothstep(240.0, 900.0, length(worldPos.xz));
    return mix(1.0 - cov * 0.55, 0.78, soften);
#else
    return 1.0;
#endif
}

#endif
