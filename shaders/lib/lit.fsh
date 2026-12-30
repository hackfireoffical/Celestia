/*
 * Celestia v2 — lib/lit.fsh
 * Purpose : forward lighting for every lit geometry program. One HDR colour
 *           output: sun/moon with soft shadows, hemispherical sky ambient, warm
 *           torch light, glow for emissive blocks, and the water surface.
 *           Defines picked by the wrapper: TERRAIN, WATER, ENTITY, TRANSLUCENT,
 *           DIM_END, DIM_NETHER.
 */
#include "/lib/settings.glsl"
#include "/lib/common.glsl"
#include "/lib/uniforms.glsl"
#define SHADOW_SAMPLING
#include "/lib/shadow.glsl"
#include "/lib/atmos.glsl"
#include "/lib/portal.glsl"
#if defined(WATER) && WATER_REFLECTION == 2
#include "/lib/water.glsl"
#endif

uniform sampler2D gtexture;
varying vec2 tileMid;
varying vec2 tileHalf;
#if AUTO_NORMALS == 1 || PARALLAX > 0 || LABPBR == 1
  #if defined(TERRAIN)
    #define SURFACE_DETAIL
  #endif
#endif
#ifdef SURFACE_DETAIL
uniform ivec2 atlasSize;
  #if LABPBR == 1
uniform sampler2D normals;
uniform sampler2D specular;
  #endif
/* keep a lookup inside its own block texture */
vec2 inTile(vec2 uv) { return tileMid - tileHalf + fract((uv - tileMid + tileHalf) / max(2.0 * tileHalf, vec2(1.0e-6))) * 2.0 * tileHalf; }
float heightAt(vec2 uv) { return dot(texture2D(gtexture, inTile(uv)).rgb, vec3(0.30, 0.55, 0.15)); }
#endif
#ifdef BLOCK_ENTITY
uniform int blockEntityId;
#endif
#ifdef ENTITY
uniform vec4 entityColor;
#endif

varying vec2 texcoord;
varying vec2 lmcoord;
varying vec4 glcolor;
varying vec3 normalV;
varying vec3 viewPos;
varying float matId;
varying vec3 sunLight;
varying vec3 ambSky;
varying vec3 ambGround;

#ifdef WATER
vec2 waveWarp(vec2 p, float t) {
    return p + 0.6 * vec2(vnoise2(p * 0.23 + t * 0.11), vnoise2(p * 0.23 - t * 0.09 + 7.0));
}
float waveH(vec2 w, float t) {
    float h = vnoise2(w * 0.55 + vec2(t * 0.30, t * 0.17)) * 0.62
            + vnoise2(w * 1.35 - vec2(t * 0.42, -t * 0.27)) * 0.28;
  #if SKY_QUALITY > 0
    h += vnoise2(w * 3.60 + vec2(-t * 0.65, t * 0.80)) * 0.07;
  #endif
    return h;
}
#endif

void main() {
    vec2 tc = texcoord;
#ifdef SURFACE_DETAIL
    /* tangent frame from screen derivatives: no vertex tangents needed */
    vec3 gN = normalize(normalV);
    vec3 dp1 = dFdx(viewPos);
    vec3 dp2 = dFdy(viewPos);
    vec2 du1 = dFdx(texcoord);
    vec2 du2 = dFdy(texcoord);
    vec3 p2 = cross(dp2, gN);
    vec3 p1 = cross(gN, dp1);
    vec3 T = p2 * du1.x + p1 * du2.x;
    vec3 B = p2 * du1.y + p1 * du2.y;
    float im = inversesqrt(max(max(dot(T, T), dot(B, B)), 1.0e-20));
    mat3 tbn = mat3(T * im, B * im, gN);
    bool solidBlock = !(matId > MAT_LEAVES - 0.5 && matId < MAT_PLANT + 0.5) && tileHalf.x > 0.0 && tileHalf.y > 0.0;
    float detailFade = 1.0 - smoothstep(20.0, 40.0, length(viewPos));
  #if PARALLAX > 0
    if (solidBlock && detailFade > 0.0) {
        vec3 vt = normalize(-viewPos) * tbn;
        const int PS = (PARALLAX == 2) ? 24 : 12;
        vec2 stepUV = -vt.xy / max(vt.z, 0.25) * tileHalf * 2.0 * 0.07 * BUMP_DEPTH * detailFade / float(PS);
        float layer = 1.0;
        for (int i = 0; i < PS; i++) {
            if (heightAt(tc) >= layer) break;
            tc += stepUV;
            layer -= 1.0 / float(PS);
        }
        tc = inTile(tc);
    }
  #endif
#endif
    vec4 tex = texture2D(gtexture, tc);
    vec4 col = tex * glcolor;
#if PORTAL_3D == 1 && defined(BLOCK_ENTITY)
    /* end portal and gateway are block entities */
    if (blockEntityId == 10012) {
        vec3 pr = (gbufferModelViewInverse * vec4(viewPos, 1.0)).xyz;
        vec3 pn = mat3(gbufferModelViewInverse) * normalize(normalV);
        gl_FragData[0] = vec4(portal3D(pr, pn, true), 1.0);
        return;
    }
#endif
#ifdef TRANSLUCENT
    if (col.a < 0.01) discard;
#else
    if (col.a < 0.1) discard;
#endif
#ifdef ENTITY
    col.rgb = mix(col.rgb, entityColor.rgb, entityColor.a);
#endif
    vec3 albedo = toLinear(col.rgb);
#if LEAF_THEME > 0 && defined(TERRAIN)
    /* anything clearly green is leaf or grass */
    float green = smoothstep(0.01, 0.07, col.g - max(col.r, col.b));
    if (green > 0.0) {
        vec3 wq = floor((gbufferModelViewInverse * vec4(viewPos, 1.0)).xyz + mod(cameraPosition, 512.0) - 0.01);
        float l = luma(albedo);
        float h = hash13(floor(wq / 3.0));
  #if LEAF_THEME == 1
        vec3 paint = mix(vec3(2.9, 0.62, 0.10), vec3(2.6, 1.55, 0.12), h);
  #elif LEAF_THEME == 2
        vec3 paint = mix(vec3(2.6, 0.80, 1.45), vec3(2.3, 1.45, 1.85), h);
  #elif LEAF_THEME == 3
        float hue = fract((wq.x + wq.z) * 0.045 + wq.y * 0.03);
        vec3 paint = saturate(abs(fract(hue + vec3(0.0, 0.667, 0.333)) * 6.0 - 3.0) - 1.0) * 2.4 + 0.15;
  #else
        vec3 paint = vec3(1.7, 2.1, 2.6) * (0.85 + 0.3 * h);
  #endif
        albedo = mix(albedo, l * paint, green);
    }
#endif

    float sl = saturate((lmcoord.y - 0.03125) / 0.9375);
    float bl = saturate((lmcoord.x - 0.03125) / 0.9375);
    vec3 N = normalize(normalV);
    vec3 Nw = mat3(gbufferModelViewInverse) * N;

    vec3 sunL = sunLight;
    vec3 ambS = ambSky;
    vec3 ambG = ambGround;
#if defined(DIM_END)
    sunL = vec3(0.0);
    ambS = vec3(0.20, 0.13, 0.34);
    ambG = vec3(0.12, 0.08, 0.20);
    sl = 1.0;
#elif defined(DIM_NETHER)
    sunL = vec3(0.0);
    ambS = vec3(0.36, 0.15, 0.09);
    ambG = vec3(0.30, 0.12, 0.07);
    sl = 1.0;
#endif

    float smoothness = 0.10;
    float metal = 0.0;
#if MATERIALS == 1 && defined(TERRAIN)
    if (matId > MAT_METAL - 0.5 && matId < MAT_METAL + 0.5) { smoothness = 0.72; metal = 1.0; }
    else if (matId > MAT_SMOOTH - 0.5 && matId < MAT_SMOOTH + 0.5) smoothness = 0.70;
#endif
    float cavity = 1.0;
#ifdef SURFACE_DETAIL
    if (solidBlock && detailFade > 0.0) {
        vec3 tn = vec3(0.0, 0.0, 1.0);
  #if AUTO_NORMALS == 1
        vec2 px = 1.0 / vec2(atlasSize);
        float hx = heightAt(tc + vec2(px.x, 0.0)) - heightAt(tc - vec2(px.x, 0.0));
        float hy = heightAt(tc + vec2(0.0, px.y)) - heightAt(tc - vec2(0.0, px.y));
        tn = normalize(vec3(-vec2(hx, hy) * 1.6 * BUMP_DEPTH, 1.0));
  #endif
  #if LABPBR == 1
        vec4 nm = texture2D(normals, tc);
        vec4 sm = texture2D(specular, tc);
        if (abs(nm.r - 0.5) + abs(nm.g - 0.5) > 0.012) {
            vec2 xy = nm.rg * 2.0 - 1.0;
            tn = normalize(vec3(xy * BUMP_DEPTH, sqrt(max(1.0 - dot(xy, xy), 0.04))));
            cavity = mix(1.0, nm.b, 0.8);
        }
        if (sm.r > 0.004) { smoothness = sm.r; metal = step(229.5 / 255.0, sm.g); }
  #endif
        N = normalize(mix(gN, tbn * tn, detailFade));
        Nw = mat3(gbufferModelViewInverse) * N;
    }
#endif

    bool foliage = false;
#if FOLIAGE_SSS == 1 && defined(TERRAIN)
    foliage = matId > MAT_LEAVES - 0.5 && matId < MAT_PLANT + 0.5;
#endif

    bool isWater = false;
    float alpha = col.a;
#ifdef WATER
    isWater = (matId > MAT_WATER - 0.5 && matId < MAT_WATER + 0.5);
    if (isWater) {
        vec3 body = mix(vec3(0.015, 0.100, 0.150), albedo * 0.30, 0.5);
  #if WATER_COLOR == 1
        body = vec3(0.010, 0.270, 0.260);
  #elif WATER_COLOR == 2
        body = vec3(0.090, 0.300, 0.015);
  #elif WATER_COLOR == 3
        body = vec3(0.160, 0.020, 0.230);
  #endif
        albedo = body;
  #ifdef WATER_WAVES
        if (Nw.y > 0.5) {
            vec3 wp = (gbufferModelViewInverse * vec4(viewPos, 1.0)).xyz + cameraPosition;
            float t = frameTimeCounter;
            float e = 0.15;
            vec2 w = waveWarp(wp.xz, t);
            float h0 = waveH(w, t);
            float hx = waveH(w + vec2(e, 0.0), t);
            float hz = waveH(w + vec2(0.0, e), t);
            float s = 0.42 * WATER_WAVE_STRENGTH / (1.0 + length(viewPos) * 0.025);
            vec2 grad = vec2(hx - h0, hz - h0) / e * s;
  #if REAL_WATER == 1
            vec2 q = wp.xz * 4.5 + vec2(t * 0.9, -t * 0.6);
            vec2 q2 = wp.xz * 9.0 - vec2(t * 1.3, t * 1.1);
            float fine = 1.0 - smoothstep(10.0, 40.0, length(viewPos));
            grad += (vec2(vnoise2(q), vnoise2(q + 19.0)) - 0.5) * 0.07 * fine
                  + (vec2(vnoise2(q2), vnoise2(q2 + 41.0)) - 0.5) * 0.04 * fine;
  #endif
            Nw = normalize(vec3(-grad.x, 1.0, -grad.y));
            N = normalize(mat3(gbufferModelView) * Nw);
        }
  #endif
    }
#endif

    vec3 L = normalize(shadowLightPosition);
    float nl = dot(N, L);
    vec3 shadow = vec3(1.0);
#ifdef SHADOWS
    if ((nl > 0.0 || foliage) && sl > 0.02 && luma(sunL) > 0.001)
        shadow = getShadow(viewPos, (foliage && nl <= 0.0) ? -Nw : Nw, abs(nl));
#endif
    float gate = smoothstep(0.25, 0.85, sl);
    vec3 direct = saturate(nl) * mix(vec3(1.0), shadow, SHADOW_STRENGTH) * gate;

#if (CLOUD_SHADOWS == 1) && !defined(DIM_END) && !defined(DIM_NETHER)
    if (sl > 0.02) {
        vec3 cw = (gbufferModelViewInverse * vec4(viewPos, 1.0)).xyz + cameraPosition;
        sunL *= 1.0 - 0.70 * cloudShadow(cw, mat3(gbufferModelViewInverse) * L) * (1.0 - rainStrength);
    }
#endif

    vec3 amb = mix(ambG, ambS, Nw.y * 0.5 + 0.5) * (0.06 + 0.94 * sl * sl);
#if DYNAMIC_LIGHT == 1
    /* a held torch or lantern lights its surroundings, fading with distance */
    float held = float(max(heldBlockLightValue, heldBlockLightValue2));
    bl = max(bl, saturate((held - length(viewPos)) / 15.0));
#endif
    float b = bl * bl * bl;
    vec3 torch = vec3(1.00, 0.55, 0.24) * (b * 1.9 + bl * 0.12) * BLOCKLIGHT_STRENGTH;
    vec3 minL = vec3(0.92, 0.96, 1.08) * MIN_LIGHT;

    torch *= 1.0 + 0.05 * FLICKER_STRENGTH * sin(frameTimeCounter * 9.0) * sin(frameTimeCounter * 5.3);

    float snow = 0.0;
#if SNOW_COVER > 0 && defined(TERRAIN) && !defined(DIM_END) && !defined(DIM_NETHER)
    vec3 snowP = (gbufferModelViewInverse * vec4(viewPos, 1.0)).xyz + mod(cameraPosition, 512.0);
    float open = smoothstep(0.82, 0.96, sl) * smoothstep(0.55, 0.95, Nw.y);
    if (open > 0.0 && (matId < MAT_EMIT_HI - 0.5 || matId > MAT_PORTAL + 0.5)) {
        float drift = vnoise2(snowP.xz * 0.35) * 0.65 + vnoise2(floor(snowP.xz * 16.0) / 16.0 * 2.7) * 0.35;
        snow = open;
        snow *= (SNOW_COVER == 2) ? 0.96 : smoothstep(0.28, 0.62, drift);
        snow *= 1.0 - smoothstep(0.62, 0.85, bl);        /* torches melt it */
        if (matId > MAT_LEAVES - 0.5 && matId < MAT_PLANT + 0.5) snow *= 0.55;
        albedo = mix(albedo, vec3(0.74, 0.80, 0.90) * (0.93 + 0.07 * drift), snow);
    }
#endif

    float wet = 0.0;
#if RAIN_EFFECTS == 1 && defined(TERRAIN) && !defined(DIM_END) && !defined(DIM_NETHER)
    wet = wetness * smoothstep(0.85, 0.97, sl) * smoothstep(0.6, 0.95, Nw.y);
    albedo *= 1.0 - 0.28 * wet;
#endif

    amb *= cavity;
    vec3 light = sunL * direct + amb + torch + minL;
#if FULLBRIGHT == 1
    light = max(light, vec3(1.0));
#endif
    vec3 color = albedo * light;
    vec3 rel = (gbufferModelViewInverse * vec4(viewPos, 1.0)).xyz;
    vec3 worldP = rel + mod(cameraPosition, 512.0);
    if (snow > 0.3 && dot(viewPos, viewPos) < 676.0) {
        /* tiny ice crystals that twinkle as you move */
        float h = hash13(floor(worldP * 16.0 + 0.01));
        float tw = pow(0.5 + 0.5 * sin(h * 700.0 + dot(normalize(viewPos), vec3(31.0, 47.0, 23.0)) + frameTimeCounter * 1.5), 8.0);
        float near = 1.0 - smoothstep(10.0, 26.0, length(viewPos));
        color += (sunL * direct + torch + ambS * 0.6) * step(0.975, h) * tw * near * snow * 2.2;
    }

#if FOLIAGE_SSS == 1 && defined(TERRAIN)
    if (foliage) {
        /* light passing through thin leaves, strongest looking towards the sun */
        float through = pow(saturate(dot(normalize(viewPos), L)), 4.0) * (1.3 + 0.4 * float(GOLDEN_LIGHT)) + 0.22 * (1.0 - saturate(nl));
        color += albedo * sunL * through * gate * (0.20 + 0.80 * luma(shadow));
    }
#endif
#if SURFACE_SHINE == 1 && !defined(WATER)
    {
        vec3 Vv = normalize(viewPos);
        vec3 Hh = normalize(L - Vv);
        float grazing = pow(1.0 - saturate(dot(-Vv, N)), 5.0);
        float spec = pow(saturate(dot(N, Hh)), 28.0) * (0.035 + 0.25 * grazing);
        color += sunL * direct * spec * (foliage ? 0.4 : 1.0) + ambS * grazing * 0.035 * sl;
    }
#endif
#if (MATERIALS == 1 || LABPBR == 1) && defined(TERRAIN)
    {
        float sm2 = max(smoothness, wet * 0.55);
        if (sm2 > 0.3) {
            vec3 Vm = normalize(viewPos);
            vec3 Hm = normalize(L - Vm);
            float rough = max((1.0 - sm2) * (1.0 - sm2), 0.03);
            float a2 = rough * rough;
            float nh = saturate(dot(N, Hm));
            float den = nh * nh * (a2 - 1.0) + 1.0;
            vec3 f0 = mix(vec3(0.04), albedo, metal);
            vec3 F = f0 + (1.0 - f0) * pow(1.0 - saturate(dot(-Vm, N)), 5.0);
            color *= 1.0 - 0.6 * metal;
            color += sunL * direct * F * min(a2 / (PI * den * den), 12.0) * 0.25;
            vec3 Rm = normalize(mat3(gbufferModelViewInverse) * reflect(Vm, N));
  #if !defined(DIM_END) && !defined(DIM_NETHER)
            vec3 env = skyReflection(normalize(vec3(Rm.x, abs(Rm.y), Rm.z))) * sl * sl;
            /* below the horizon the mirror shows the ground, not the sky */
            env *= mix(0.30, 1.0, smoothstep(-0.25, 0.15, Rm.y));
  #else
            vec3 env = ambS;
  #endif
            color += (env + torch * 0.3) * F * sm2 * sm2;
        }
    }
#endif
#if CAUSTICS == 1
    if (isEyeInWater == 1) {
        vec2 cp = worldP.xz * 0.9 + worldP.y * 0.35;
        float a = vnoise2(cp + vec2(frameTimeCounter * 0.55, frameTimeCounter * 0.31));
        float b = vnoise2(cp * 1.17 - vec2(frameTimeCounter * 0.43, frameTimeCounter * 0.52));
        color += albedo * (sunL + ambS * 0.4) * pow(saturate(1.0 - abs(a - b) * 3.2), 4.0) * 0.55 * sl;
    }
#endif
#if FLASHLIGHT == 1
    {
        float fd = length(viewPos);
        float cone = smoothstep(0.86, 0.97, dot(viewPos / max(fd, 0.001), vec3(0.0, 0.0, -1.0)));
        color += albedo * vec3(1.0, 0.94, 0.82) * cone * 3.2 / (1.0 + fd * fd * 0.012);
    }
#endif
#if SONAR == 1
    {
        float fd = length(rel);
        float wave = fract((fd - frameTimeCounter * 9.0) / 28.0);
        color += vec3(0.05, 0.9, 1.0) * smoothstep(0.90, 1.0, wave) * (1.0 - smoothstep(40.0, 80.0, fd)) * 0.9;
    }
#endif
#if LAVA_FLOOR == 1 && defined(TERRAIN)
    if (Nw.y > 0.9 && !foliage) {
        vec2 lp = worldP.xz * 1.4;
        float n = vnoise2(lp + vnoise2(lp * 0.5 + frameTimeCounter * 0.15) * 2.0);
        float crack = pow(saturate(1.0 - abs(n - 0.5) * 9.0), 2.0);
        color = mix(color * 0.35, vec3(3.2, 0.75, 0.05) * (0.7 + 0.3 * sin(frameTimeCounter * 2.0 + n * 9.0)), crack);
    }
#endif
#if DISCO == 1 && !defined(WATER)
    {
        vec2 cell = floor(worldP.xz / 3.0);
        float hue = fract(hash12(cell) + frameTimeCounter * 0.35);
        vec3 party = saturate(abs(fract(hue + vec3(0.0, 0.667, 0.333)) * 6.0 - 3.0) - 1.0);
        float spot = smoothstep(0.75, 0.1, length(fract(worldP.xz / 3.0) - 0.5));
        color += albedo * party * (0.35 + 1.4 * spot);
    }
#endif

#if RAIN_EFFECTS == 1 && defined(TERRAIN) && !defined(DIM_END) && !defined(DIM_NETHER)
    if (wet > 0.01) {
        float F = 0.03 + 0.5 * pow(1.0 - saturate(dot(-normalize(viewPos), N)), 4.0);
        color += ambS * F * wet;
        /* pixelated splash rings where drops land, nearby only */
        float fadeD = 1.0 - smoothstep(RIPPLE_DISTANCE * 0.5, RIPPLE_DISTANCE, length(viewPos));
        if (fadeD > 0.0 && rainStrength > 0.01) {
            vec2 p = (floor(((gbufferModelViewInverse * vec4(viewPos, 1.0)).xz + cameraPosition.xz) * 16.0) + 0.5) / 16.0 * 2.5;
            vec2 c = floor(p);
            float h = hash12(c);
            float phase = fract(frameTimeCounter * 1.6 + h);
            vec2 centre = 0.3 + 0.4 * hash22(c + 7.0);
            float ring = 1.0 - smoothstep(0.04, 0.11, abs(length(p - c - centre) - phase * 0.3));
            color += (ambS + vec3(0.08)) * ring * (1.0 - phase) * rainStrength * wet * fadeD * ((REAL_SKY == 1) ? 0.30 : 0.9);
        }
    }
#endif

#if RAIN_EFFECTS == 1 && defined(TERRAIN) && !defined(DIM_END) && !defined(DIM_NETHER)
    /* drops running down wet walls */
    float wall = wetness * smoothstep(0.85, 0.97, sl) * (1.0 - smoothstep(0.2, 0.5, abs(Nw.y)));
    float dripFade = 1.0 - smoothstep(12.0, 24.0, length(viewPos));
    if (wall * dripFade > 0.01) {
        vec3 rw = (gbufferModelViewInverse * vec4(viewPos, 1.0)).xyz + mod(cameraPosition, 256.0);
        float across = (abs(Nw.x) > 0.5 ? rw.z : rw.x) * 9.0;
        float lane = floor(across);
        float h = hash11(lane * 3.7 + 1.0);
        float y = fract(rw.y * (0.55 + 0.4 * h) + frameTimeCounter * (0.25 + 0.55 * h) + h * 9.0);
        float thin = smoothstep(0.22, 0.04, abs(fract(across) - 0.5 - 0.12 * sin(rw.y * 7.0 + h * 20.0)));
        float drop = thin * (smoothstep(0.0, 0.05, y) * (1.0 - smoothstep(0.05, 0.12, y)) + 0.25 * smoothstep(0.55, 0.05, y));
        color += (ambS + vec3(0.06)) * drop * wall * dripFade * step(0.45, h) * 0.9;
    }
#endif

#if PUDDLES == 1 && RAIN_EFFECTS == 1 && defined(TERRAIN) && !defined(DIM_END) && !defined(DIM_NETHER)
    if (wet > 0.01 && Nw.y > 0.9) {
        float pud = smoothstep(0.40, 0.56, vnoise2(worldP.xz * 0.23) * 0.75 + vnoise2(worldP.xz * 0.9) * 0.25) * wet;
        if (pud > 0.01) {
            float t = frameTimeCounter * 3.0;
            vec2 rip = vec2(vnoise2(worldP.xz * 5.0 + t), vnoise2(worldP.xz * 5.0 - t + 9.0)) - 0.5;
            vec3 pn = normalize(vec3(rip.x * 0.12 * rainStrength, 1.0, rip.y * 0.12 * rainStrength));
            vec3 I = normalize(rel);
            vec3 R = reflect(I, pn);
            R.y = abs(R.y);
            float F = 0.12 + 0.85 * pow(1.0 - saturate(dot(-I, pn)), 3.0);
            color = mix(color, color * 0.45 * (1.0 - F) + skyReflection(normalize(R)) * F, pud);
        }
    }
#endif

#if defined(TERRAIN) || defined(WATER)
    float em = 0.0;
    if (matId > MAT_EMIT_HI - 0.5 && matId < MAT_EMIT_HI + 0.5) em = 2.6;
    else if (matId > MAT_EMIT_MID - 0.5 && matId < MAT_EMIT_MID + 0.5)
        em = 1.7 * smoothstep(0.30, 0.85, max(max(tex.r, tex.g), tex.b));
    else if (matId > MAT_PORTAL - 0.5 && matId < MAT_PORTAL + 0.5) em = 1.5;
    if (em > 0.0) {
        vec3 gp = (gbufferModelViewInverse * vec4(viewPos, 1.0)).xyz + cameraPosition;
        em *= 0.88 + 0.12 * sin(frameTimeCounter * 2.4 + gp.x * 1.7 + gp.z * 1.3 + gp.y);
    }
    color += albedo * em * EMISSIVE_STRENGTH;
  #if ORE_GLOW == 1
    if (matId > MAT_ORE - 0.5 && matId < MAT_ORE + 0.5) {
        /* only the coloured flecks: grey stone has no saturation */
        float mx = max(tex.r, max(tex.g, tex.b));
        float sat = (mx - min(tex.r, min(tex.g, tex.b))) / max(mx, 0.001);
        float glint = 0.75 + 0.25 * sin(frameTimeCounter * 2.0 + dot(floor(worldP * 16.0), vec3(0.7, 1.3, 0.9)));
        color += albedo * smoothstep(0.22, 0.45, sat) * 2.2 * glint * EMISSIVE_STRENGTH;
    }
  #endif
#endif

#ifdef WATER
    if (isWater) {
        vec3 V = normalize(viewPos);
        float cosT = saturate(dot(-V, N));
        float F = 0.02 + 0.98 * pow(1.0 - cosT, 5.0);
  #if WATER_REFLECTION == 0
        F = 0.04;
  #endif
        if (isEyeInWater == 1) F *= 0.3;
        vec3 refl = mix(ambG, ambS, 0.5) * 0.6;
  #if !defined(DIM_END) && !defined(DIM_NETHER) && WATER_REFLECTION == 1
        vec3 Rw = mat3(gbufferModelViewInverse) * reflect(V, N);
        Rw.y = abs(Rw.y);
        refl = skyReflection(normalize(Rw)) * (0.25 + 0.75 * sl);
  #endif
  #if WATER_REFLECTION == 2
        if (isEyeInWater == 0) {
            vec3 flatN = normalize(mat3(gbufferModelView) * (mat3(gbufferModelViewInverse) * normalize(normalV)));
            vec3 R = reflect(V, N);
            /* indoors there is no sky to fall back on */
            vec3 fallback = mix((ambS + ambG) * 0.10, refl, smoothstep(0.55, 0.95, sl));
            vec4 hit = traceReflection(viewPos, R, ign(gl_FragCoord.xy));
            refl = mix(fallback, hit.rgb, hit.a);
            F = 0.05 + 0.95 * pow(1.0 - cosT, 4.0);
            vec3 deep = vec3(0.004, 0.035, 0.050) * (0.25 + luma(ambS + torch));
            color = mix(refractScene(viewPos, N - flatN, deep), refl, F) + max(color - albedo * (sunL * direct + amb + torch + minL), vec3(0.0));
  #if REAL_WATER == 1
            vec2 suv = gl_FragCoord.xy / vec2(viewWidth, viewHeight);
            float fd = length(viewPosFromDepth(suv, texture2D(depthtex1, suv).r)) - length(viewPos);
            float thick = fd * max(-(mat3(gbufferModelViewInverse) * V).y, 0.05);   /* vertical depth */
            vec2 fp = (mat3(gbufferModelViewInverse) * viewPos).xz + mod(cameraPosition.xz, 512.0);
            float lace = vnoise2(fp * 5.0 + frameTimeCounter * 0.5) * vnoise2(fp * 11.0 - frameTimeCounter * 0.8);
            float foam = (1.0 - smoothstep(0.02, 0.45, thick)) * smoothstep(0.12, 0.45, lace);
            color = mix(color, (ambS + sunL * direct * 0.4) * 0.8, foam * 0.75);
  #endif
            alpha = 1.0;
        } else {
            color = mix(color, refl, F);
            alpha = mix(WATER_OPACITY, 1.0, F);
        }
  #else
        color = mix(color, refl, F);
        alpha = mix(WATER_OPACITY, 1.0, F);
  #endif
        /* sun and torch glints on the wave crests */
        vec3 H = normalize(L - V);
        color += sunL * direct * pow(saturate(dot(N, H)), 220.0) * 3.0;
    }
#endif

#if PORTAL_3D == 1 && defined(WATER)
    if (matId > MAT_PORTAL - 0.5 && matId < MAT_PORTAL + 0.5) {
        vec3 pr = (gbufferModelViewInverse * vec4(viewPos, 1.0)).xyz;
        color = portal3D(pr, Nw, false) * EMISSIVE_STRENGTH;
        alpha = 0.90;
    }
#endif

    gl_FragData[0] = vec4(color, alpha);
}
