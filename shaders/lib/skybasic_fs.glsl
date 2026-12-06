/*
 * Celestia — gbuffers_skybasic.fsh
 * Purpose : the whole sky. Analytic gradient, sun and moon discs (with the real
 *           moon phase), stars, galaxy, shooting stars, aurora, the rainbow and
 *           the boxy volumetric clouds. Per dimension behaviour comes from
 *           lib/dimension.glsl via the world-1 / world1 folders.
 * Author  : Celestia contributors (HackFire). License: MIT.
 */
#include "/lib/settings.glsl"
#include "/lib/common.glsl"
#include "/lib/noise.glsl"
#include "/lib/uniforms.glsl"
#include "/lib/sky.glsl"
#include "/lib/clouds.glsl"
#include "/lib/dimension.glsl"

/* Six-stop rainbow ramp (red on the outside of the bow, violet inside). */
vec3 rainbowRamp(float t) {
    t = saturate(t);
    vec3 c = vec3(1.0, 0.25, 0.15);
    c = mix(c, vec3(1.0, 0.85, 0.20), smoothstep(0.10, 0.30, t));
    c = mix(c, vec3(0.35, 1.0, 0.35), smoothstep(0.30, 0.48, t));
    c = mix(c, vec3(0.30, 0.75, 1.0), smoothstep(0.48, 0.66, t));
    c = mix(c, vec3(0.40, 0.40, 1.0), smoothstep(0.66, 0.86, t));
    c = mix(c, vec3(0.75, 0.45, 0.95), smoothstep(0.86, 1.0, t));
    return c;
}

void main() {
    vec2 uv = gl_FragCoord.xy / vec2(viewWidth, viewHeight);
    vec3 ndc = vec3(uv * 2.0 - 1.0, 1.0);
    vec3 viewPos = (gbufferProjectionInverse * vec4(ndc, 1.0)).xyz;
    vec3 dir = normalize(mat3(gbufferModelViewInverse) * viewPos);

    float day, twil, night, sunVis, moonVis;
    skyGlobals(day, twil, night, sunVis, moonVis);

    vec3 col = skyRadiance(dir, 1.0);

    /* ---- stars, galaxy, aurora are in skyRadiance; add twinkle + meteors ---- */
#if defined(NIGHT_STARS) && !defined(DIM_NETHER) && !defined(DIM_END)
    {
        float stars = starField(dir, STAR_DENSITY, STAR_BRIGHTNESS);
        float twinkle = 0.80 + 0.20 * sin(frameTimeCounter * 2.4 + stars * 60.0);
        col += vec3(0.74, 0.83, 1.00) * stars * night * twinkle
             * (1.0 - rainStrength) * smoothstep(0.0, 0.18, dir.y);
    }
#endif

#if defined(SHOOTING_STARS) && !defined(DIM_NETHER) && !defined(DIM_END)
    {
        // One meteor every ~12 seconds, deterministic from the clock (no state).
        float period = 12.0;
        float slot = floor(frameTimeCounter / period);
        float phase = fract(frameTimeCounter / period);
        vec3 seed = vec3(hash13(vec3(slot, 1.0, 2.0)), hash13(vec3(slot, 3.0, 4.0)), 0.0);
        vec3 start = sphereDir(vec2(seed.x, seed.y));
        start.y = abs(start.y) * 0.75 + 0.20;
        vec3 travel = normalize(vec3(seed.y - 0.5, -0.45, seed.x - 0.5));
        vec3 pos = normalize(normalize(start) + travel * (phase * 0.55));
        float streak = pow(max(dot(dir, pos), 0.0), 1400.0);
        float fade = smoothstep(0.0, 0.08, phase) * (1.0 - smoothstep(0.55, 1.0, phase));
        col += vec3(1.0, 0.96, 0.88) * streak * fade * 10.0 * night * (1.0 - rainStrength);
    }
#endif

#if defined(RAINBOW) && !defined(DIM_NETHER) && !defined(DIM_END)
    {
        // A bow opposite the sun while the world is still drying off.
        float ang = acos(clamp(dot(dir, sunWorldDir()), -1.0, 1.0));
        float ring = exp(-pow((ang - 1.15) * 6.0, 2.0));
        float hue = saturate((ang - 1.06) / 0.20);
        float strength = saturate(wetness) * day * (1.0 - rainStrength * 0.55);
        col += rainbowRamp(hue) * ring * strength * 0.28;
    }
#endif

    /* ---- clouds ---- */
    vec3 sunDir = sunWorldDir();
    vec4 clouds = renderBoxyClouds(dir, sunDir, day, twil, rainStrength);
    col = col * (1.0 - clouds.a) + clouds.rgb;

    gl_FragColor = vec4(max(sanitize3(col), vec3(0.0)), 1.0);
}
