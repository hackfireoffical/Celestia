/*
 * Celestia v2 - lib/voxylight.glsl
 * Lighting for LOD terrain. Same sun, moon, sky ambient, torch and glow terms
 * as lib/lit.fsh, without shadows. No uniform declarations: voxy.json lists them.
 */
#include "/lib/settings.glsl"
#include "/lib/common.glsl"

vec4 celestiaLod(VoxyFragmentParameters p, out bool isWater) {
    vec4 col = p.sampledColour * p.tinting;
    vec3 albedo = toLinear(col.rgb);
    float id = float(p.customId);
    isWater = abs(id - MAT_WATER) < 0.5;

    vec3 Nw = vec3(uint((p.face >> 1) == 2u), uint((p.face >> 1) == 0u), uint((p.face >> 1) == 1u))
            * (float(int(p.face) & 1) * 2.0 - 1.0);
    if (abs(id - MAT_PLANT) < 0.5) Nw = vec3(0.0, 1.0, 0.0);

    float sl = saturate((p.lightMap.y - 0.03125) / 0.9375);
    float bl = saturate((p.lightMap.x - 0.03125) / 0.9375);

    vec3 sunD = normalize(mat3(gbufferModelViewInverse) * sunPosition);
    vec3 moonD = normalize(mat3(gbufferModelViewInverse) * moonPosition);
    vec3 lightDir = sunD.y > -0.02 ? sunD : moonD;

    vec3 sunL = vec3(0.0);
    vec3 ambS;
    vec3 ambG;
#if defined(DIM_END)
    ambS = vec3(0.20, 0.13, 0.34);
    ambG = vec3(0.12, 0.08, 0.20);
    sl = 1.0;
#elif defined(DIM_NETHER)
    ambS = vec3(0.36, 0.15, 0.09);
    ambG = vec3(0.30, 0.12, 0.07);
    sl = 1.0;
#else
    float day = smoothstep(-0.15, 0.15, sunD.y);
    float tw = exp(-sq((sunD.y - 0.02) / 0.20));
    float sunVis = smoothstep(-0.02, 0.12, sunD.y);
    float moonVis = smoothstep(-0.02, 0.12, moonD.y) * (1.0 - sunVis);
    vec3 sunCol = mix(vec3(1.0, 0.93, 0.82), vec3(1.0, 0.50, 0.20), tw);
    sunL = (sunCol * 2.3 * sunVis + vec3(0.30, 0.42, 1.00) * 0.42 * moonVis * NIGHT_VISIBILITY) * SUN_STRENGTH;

    vec3 dayTop = vec3(0.30, 0.50, 1.00) * 0.80;
    vec3 twiTop = vec3(0.55, 0.38, 0.75) * 0.50;
    vec3 nightTop = vec3(0.08, 0.10, 0.30) * 0.60 * NIGHT_VISIBILITY;
    vec3 top = mix(nightTop, mix(dayTop, twiTop, tw * 0.6), day);
    vec3 bottom = mix(nightTop * 0.55, mix(vec3(0.36, 0.30, 0.22), vec3(0.40, 0.25, 0.20), tw) * 0.65, day);

    sunL *= 1.0 - 0.85 * rainStrength;
    top = mix(top, vec3(luma(top)) * 0.9, rainStrength * 0.7);
    bottom = mix(bottom, vec3(luma(bottom)), rainStrength * 0.7);
    top *= 1.0 - 0.35 * thunderStrength;
    ambS = top * AMBIENT_STRENGTH;
    ambG = bottom * AMBIENT_STRENGTH;
#endif

    float direct = saturate(dot(Nw, lightDir)) * smoothstep(0.25, 0.85, sl);
    vec3 amb = mix(ambG, ambS, Nw.y * 0.5 + 0.5) * (0.06 + 0.94 * sl * sl);
    vec3 torch = vec3(1.00, 0.55, 0.24) * (bl * bl * bl * 1.9 + bl * 0.12) * BLOCKLIGHT_STRENGTH;
    vec3 minL = vec3(0.92, 0.96, 1.08) * MIN_LIGHT;

    vec3 light = sunL * direct + amb + torch + minL;
#if FULLBRIGHT == 1
    light = max(light, vec3(1.0));
#endif
    vec3 color = albedo * light;

    float em = 0.0;
    if (abs(id - MAT_EMIT_HI) < 0.5) em = 2.6;
    else if (abs(id - MAT_EMIT_MID) < 0.5)
        em = 1.7 * smoothstep(0.30, 0.85, max(max(p.sampledColour.r, p.sampledColour.g), p.sampledColour.b));
    color += albedo * em * EMISSIVE_STRENGTH;

    return vec4(color, col.a);
}
