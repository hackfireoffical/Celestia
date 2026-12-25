/*
 * Celestia v2 — lib/composite.fsh
 * Purpose : first full-screen pass. Draws the sky into every sky pixel (the
 *           geometry sky is discarded), then fogs terrain with the matching
 *           horizon colour, applies underwater/lava tint and optional god rays.
 *           Wrapper defines: DIM_END, DIM_NETHER.
 */
#include "/lib/compat.glsl"
#include "/lib/settings.glsl"
#include "/lib/common.glsl"
#include "/lib/uniforms.glsl"
#include "/lib/atmos.glsl"
#include "/lib/endsky.glsl"

uniform sampler2D colortex0;
uniform sampler2D depthtex0;
#ifdef VOXY
uniform sampler2D vxDepthTexOpaque;
uniform sampler2D vxDepthTexTrans;
uniform mat4 vxProjInv;
#endif

varying vec2 texcoord;

void main() {
    vec3 color = texture2D(colortex0, texcoord).rgb;
    float depth = texture2D(depthtex0, texcoord).r;
    vec3 vp = viewPosFromDepth(texcoord, depth);
    bool isSky = depth >= 1.0;
#ifdef VOXY
    float lodDepth = min(texture2D(vxDepthTexOpaque, texcoord).r, texture2D(vxDepthTexTrans, texcoord).r);
    if (isSky && lodDepth < 1.0) {
        vec4 lv = vxProjInv * vec4(vec3(texcoord, lodDepth) * 2.0 - 1.0, 1.0);
        vp = lv.xyz / lv.w;
        isSky = false;
    }
#endif
    float dist = max(length(vp), 0.001);
    vec3 dirW = mat3(gbufferModelViewInverse) * (vp / dist);

    float skyLight = saturate(float(eyeBrightnessSmooth.y) / 200.0);

#if defined(DIM_END)
    vec3 fogCol = vec3(0.045, 0.025, 0.085);
  #ifdef VOXY
    float haze = 1.0 - exp(-dist * 0.0008 * FOG_DENSITY);
  #else
    float haze = 1.0 - exp(-dist * 0.0025 * FOG_DENSITY);
  #endif
#elif defined(DIM_NETHER)
    vec3 fogCol = toLinear(fogColor);
  #ifdef VOXY
    float haze = 1.0 - exp(-dist * 0.006 * FOG_DENSITY);
  #else
    float haze = 1.0 - exp(-dist * 0.018 * FOG_DENSITY);
  #endif
#else
    vec3 sunD = sunDirW();
    vec3 fogCol = skyFog(dirW, sunD) * (0.04 + 0.96 * skyLight);
  #ifdef VOXY
    float haze = 1.0 - exp(-dist * 0.0008 * FOG_DENSITY);
  #else
    float haze = 1.0 - exp(-dist * 0.0030 * FOG_DENSITY);
  #endif
    haze = mix(haze, 1.0 - exp(-dist * 0.012), rainStrength * 0.8);
#endif

    if (!isSky) {
        if (isEyeInWater == 0) {
#ifdef VOXY
            float border = 0.0;    /* terrain continues past the render distance */
#else
            float fe = (fogEnd > 8.0) ? fogEnd : far * 0.5;
            float border = smoothstep(fe * 0.70, fe * 0.98, dist);
#endif
            float f = 1.0 - (1.0 - haze) * (1.0 - border);
            color = mix(color, fogCol, f);
        }
    }

    if (isEyeInWater == 1) {
        float wd = isSky ? 90.0 : dist;
        float k = 1.0 - exp(-wd * 0.045);
        vec3 deep = vec3(0.010, 0.090, 0.130) * (0.15 + 0.85 * skyLight);
#if !defined(DIM_END) && !defined(DIM_NETHER)
        deep *= 0.15 + 0.85 * dayFactor(sunD.y);
#endif
        color = mix(color * vec3(0.55, 0.85, 0.95), deep, k);
    } else if (isEyeInWater >= 2) {
        float k = smoothstep(0.0, max(fogEnd, 2.0), isSky ? 1000.0 : dist);
        color = mix(color, toLinear(fogColor), k);
    }

#if GODRAYS == 1 && !defined(DIM_END) && !defined(DIM_NETHER)
    if (isEyeInWater == 0) {
        bool moonUp = sunD.y < -0.05;
        float vis = smoothstep(0.0, 0.15, moonUp ? moonDirW().y : sunD.y) * (1.0 - rainStrength);
        vec4 sc = gbufferProjection * vec4(moonUp ? moonPosition : sunPosition, 1.0);
        if (sc.w > 0.0 && vis > 0.0) {
            vec2 suv = sc.xy / sc.w * 0.5 + 0.5;
            vec2 delta = (suv - texcoord) / float(GODRAY_SAMPLES);
            vec2 p = texcoord + delta * ign(gl_FragCoord.xy);
            float acc = 0.0;
            for (int i = 0; i < GODRAY_SAMPLES; i++) {
                p += delta;
                acc += step(0.9999, texture2D(depthtex0, clamp(p, vec2(0.001), vec2(0.999))).r);
            }
            acc /= float(GODRAY_SAMPLES);
            float fall = sq(saturate(1.0 - length((suv - texcoord) * vec2(aspectRatio, 1.0)) * 0.6));
            vec3 rayCol = moonUp ? vec3(0.08, 0.12, 0.28) : sunColorAt(sunD.y);
            color += rayCol * acc * fall * vis * 0.25 * GODRAY_STRENGTH;
        }
    }
#endif

#if LENS_FLARE == 1 && !defined(DIM_END) && !defined(DIM_NETHER)
    if (isEyeInWater == 0) {
        bool night = sunD.y < -0.05;
        vec3 lp = night ? moonPosition : sunPosition;
        vec4 lc = gbufferProjection * vec4(lp, 1.0);
        if (lp.z < 0.0 && lc.w > 0.0) {
            vec2 s = lc.xy / lc.w * 0.5 + 0.5;
            float edge = 1.0 - smoothstep(0.75, 1.15, length(s * 2.0 - 1.0));
            float up = smoothstep(0.0, 0.10, night ? moonDirW().y : sunD.y);
            float power = edge * up * (1.0 - rainStrength);
            if (power > 0.001) {
                float open = 0.0;      /* hidden behind blocks = no flare */
                for (int i = 0; i < 5; i++) {
                    vec2 off = (i == 0) ? vec2(0.0) : vec2((i < 3) ? 0.012 : -0.012, (i == 1 || i == 3) ? 0.02 : -0.02);
                    open += step(1.0, texture2D(depthtex0, clamp(s + off, vec2(0.001), vec2(0.999))).r);
                }
                power *= open / 5.0;
                vec2 asp = vec2(aspectRatio, 1.0);
                vec2 rel = (texcoord - s) * asp;
                vec2 axis = vec2(0.5) - s;
                vec3 flare = vec3(1.0, 0.80, 0.55) * exp(-abs(rel.y) * 120.0) * exp(-abs(rel.x) * 3.5) * 0.30;
                for (int i = 0; i < 4; i++) {
                    float fi = float(i);
                    float k = 0.55 + fi * 0.42;
                    float r = 0.030 + 0.022 * mod(fi * 2.0, 3.0);
                    float d = length((texcoord - (s + axis * k)) * asp);
                    vec3 tint = (i == 0) ? vec3(1.0, 0.55, 0.25) : ((i == 1) ? vec3(0.35, 0.80, 0.55)
                              : ((i == 2) ? vec3(0.45, 0.50, 1.00) : vec3(0.85, 0.40, 0.90)));
                    flare += tint * smoothstep(r, r * 0.6, d) * 0.07;
                }
                float ring = length((texcoord - (s + axis * 2.0)) * asp);
                flare += vec3(0.40, 0.55, 1.0) * exp(-sq((ring - 0.30) / 0.012)) * 0.06;
                if (night) flare = vec3(luma(flare)) * vec3(0.45, 0.60, 1.0) * 0.6;
                color += flare * power * LENS_FLARE_STRENGTH;
            }
        }
    }
#endif

    FRAG_OUT = vec4(color, 1.0);
}
