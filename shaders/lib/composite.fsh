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

varying vec2 texcoord;

void main() {
    vec3 color = texture2D(colortex0, texcoord).rgb;
    float depth = texture2D(depthtex0, texcoord).r;
    vec3 vp = viewPosFromDepth(texcoord, depth);
    float dist = max(length(vp), 0.001);
    vec3 dirW = mat3(gbufferModelViewInverse) * (vp / dist);
    bool isSky = depth >= 1.0;

    float skyLight = saturate(float(eyeBrightnessSmooth.y) / 200.0);

#if defined(DIM_END)
    if (isSky) color = renderSkyEnd(dirW);
    vec3 fogCol = vec3(0.045, 0.025, 0.085);
    float haze = 1.0 - exp(-dist * 0.0025 * FOG_DENSITY);
#elif defined(DIM_NETHER)
    vec3 fogCol = toLinear(fogColor);
    if (isSky) color = fogCol;
    float haze = 1.0 - exp(-dist * 0.018 * FOG_DENSITY);
#else
    vec3 sunD = sunDirW();
    if (isSky) color = renderSky(dirW, color);
    vec3 fogCol = skyFog(dirW, sunD) * (0.04 + 0.96 * skyLight);
    float haze = 1.0 - exp(-dist * 0.0030 * FOG_DENSITY);
    haze = mix(haze, 1.0 - exp(-dist * 0.012), rainStrength * 0.8);
#endif

    if (!isSky) {
        if (isEyeInWater == 0) {
            float fe = (fogEnd > 8.0) ? fogEnd : far * 0.5;
            float border = smoothstep(fe * 0.70, fe * 0.98, dist);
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
            vec3 rayCol = moonUp ? vec3(0.20, 0.28, 0.60) : sunColorAt(sunD.y);
            color += rayCol * acc * fall * vis * 0.35 * GODRAY_STRENGTH;
        }
    }
#endif

    FRAG_OUT = vec4(color, 1.0);
}
