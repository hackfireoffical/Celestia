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

uniform sampler2D gtexture;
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
float waveH(vec2 p, float t) {
    return vnoise2(p * 0.9 + vec2(t * 0.35, t * 0.20)) * 0.60
         + vnoise2(p * 2.3 - vec2(t * 0.50, -t * 0.30)) * 0.30
         + vnoise2(p * 5.1 + vec2(-t * 0.70, t * 0.90)) * 0.10;
}
#endif

void main() {
    vec4 tex = texture2D(gtexture, texcoord);
    vec4 col = tex * glcolor;
#ifdef TRANSLUCENT
    if (col.a < 0.01) discard;
#else
    if (col.a < 0.1) discard;
#endif
#ifdef ENTITY
    col.rgb = mix(col.rgb, entityColor.rgb, entityColor.a);
#endif
    vec3 albedo = toLinear(col.rgb);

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

    bool isWater = false;
    float alpha = col.a;
#ifdef WATER
    isWater = (matId > MAT_WATER - 0.5 && matId < MAT_WATER + 0.5);
    if (isWater) {
        vec3 body = mix(vec3(0.015, 0.100, 0.150), albedo * 0.30, 0.5);
        albedo = body;
  #ifdef WATER_WAVES
        if (Nw.y > 0.5) {
            vec3 wp = (gbufferModelViewInverse * vec4(viewPos, 1.0)).xyz + cameraPosition;
            float t = frameTimeCounter;
            float e = 0.15;
            float h0 = waveH(wp.xz, t);
            float hx = waveH(wp.xz + vec2(e, 0.0), t);
            float hz = waveH(wp.xz + vec2(0.0, e), t);
            float s = 0.30 * WATER_WAVE_STRENGTH;
            Nw = normalize(vec3(-(hx - h0) / e * s, 1.0, -(hz - h0) / e * s));
            N = normalize(mat3(gbufferModelView) * Nw);
        }
  #endif
    }
#endif

    vec3 L = normalize(shadowLightPosition);
    float nl = dot(N, L);
    vec3 shadow = vec3(1.0);
#ifdef SHADOWS
    if (nl > 0.0 && sl > 0.02 && luma(sunL) > 0.001) shadow = getShadow(viewPos, Nw, nl);
#endif
    float gate = smoothstep(0.25, 0.85, sl);
    vec3 direct = saturate(nl) * mix(vec3(1.0), shadow, SHADOW_STRENGTH) * gate;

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

    float wet = 0.0;
#if RAIN_EFFECTS == 1 && defined(TERRAIN) && !defined(DIM_END) && !defined(DIM_NETHER)
    wet = wetness * smoothstep(0.85, 0.97, sl) * smoothstep(0.6, 0.95, Nw.y);
    albedo *= 1.0 - 0.28 * wet;
#endif

    vec3 color = albedo * (sunL * direct + amb + torch + minL);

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
            color += (ambS + vec3(0.08)) * ring * (1.0 - phase) * rainStrength * wet * fadeD * 0.9;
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
        color = mix(color, refl, F);
        alpha = mix(WATER_OPACITY, 1.0, F);
    }
#endif

    gl_FragData[0] = vec4(color, alpha);
}
