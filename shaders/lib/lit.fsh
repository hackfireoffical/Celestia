/*
 * Celestia — lib/lit.fsh
 * Purpose : the shared gbuffer fragment stage. Decodes the texture (sRGB ->
 *           linear), resolves the material, computes sky ambient + colour-tinted
 *           block light + shadowed direct light, optional labPBR normal/specular,
 *           subsurface scatter and the water surface, then writes the three
 *           scene buffers:
 *             colortex0  rgb = lit radiance (HDR), a = blend alpha
 *             colortex1  rgb = world normal,           a = emissive mask
 *             colortex2  r   = material class / 32
 * Author  : Celestia contributors (HackFire). License: MIT.
 */
#ifndef CELESTIA_LIT_FSH
#define CELESTIA_LIT_FSH

#include "/lib/settings.glsl"
#include "/lib/common.glsl"
#include "/lib/noise.glsl"
#include "/lib/uniforms.glsl"
#include "/lib/varyings.glsl"
#include "/lib/color.glsl"
#include "/lib/sky.glsl"
#include "/lib/lighting.glsl"
#include "/lib/shadows.glsl"
#include "/lib/water.glsl"

/* Cotangent frame for normal mapping without a tangent attribute. */
mat3 cotangentFrame(vec3 n, vec3 p, vec2 uv) {
    vec3 dp1 = dFdx(p);
    vec3 dp2 = dFdy(p);
    vec2 duv1 = dFdx(uv);
    vec2 duv2 = dFdy(uv);
    vec3 dp2perp = cross(dp2, n);
    vec3 dp1perp = cross(n, dp1);
    vec3 t = dp2perp * duv1.x + dp1perp * duv2.x;
    vec3 b = dp2perp * duv1.y + dp1perp * duv2.y;
    float invmax = inversesqrt(max(max(dot(t, t), dot(b, b)), 1e-8));
    return mat3(t * invmax, b * invmax, n);
}

void main() {
    /* ------------------------------------------------------------ albedo -- */
    vec4 tex = texture2D(gtexture, vTex) * vColor;
#if !defined(WATER) && !defined(GLINT)
    if (tex.a < 0.10) discard;
#endif
    vec3 albedo = srgbToLinear(tex.rgb);
    float alpha = clamp(tex.a, 0.0, 1.0);

    float matId = vSkyLight.w * 32.0;
    if (matId < 0.5) matId = 0.0;            // 0 = no material id

    /* ------------------------------------------------------------ normals -- */
    vec3 nW = normalize(vWorldNormal);
    vec3 viewDirW = normalize(vWorldPos);    // camera -> fragment
    vec3 eyeDirW = -viewDirW;

    // Declared unconditionally: the specular block below is shared with the
    // wet-surface path, which exists even when PBR is disabled.
    float pbrRoughness = 1.0;
    vec3 pbrF0 = vec3(0.04);
    float porosity = 0.0;
    float pbrSSS = 0.0;
    float pbrEmission = 0.0;
#if PBR > 0
    vec4 rawNormal = texture2D(normals, vTex);
    vec4 rawSpec = texture2D(specular, vTex);
    // A completely flat normal map means the resource pack has no PBR data.
    float hasNormal = (abs(rawNormal.x - 0.5) + abs(rawNormal.y - 0.5)) > 0.004 ? 1.0 : 0.0;
    vec3 nTangent;
    decodePBR(rawNormal, rawSpec, hasNormal, nTangent, pbrRoughness, pbrF0,
              porosity, pbrSSS, pbrEmission);
    if (hasNormal > 0.5) {
        mat3 tbn = cotangentFrame(nW, vWorldPos, vTex);
        nW = normalize(tbn * nTangent);
    }
#endif

    /* -------------------------------------------------------------- light -- */
    float skyLight = saturate(vLight.y);
    float blockLight = saturate(vLight.x);

    vec3 ambient = skyAmbientLight(nW, skyLight);
    vec3 blockCol = blockLightColor(blockLight) * 0.55;

#if defined(NIGHT_VISION_FIX)
    // Night vision brightens the vanilla lightmap far beyond what the coords
    // explain; add that surplus back as neutral ambient.
    vec3 lmTex = texture2D(lightmap, clamp(vLight, 0.0, 1.0)).rgb;
    float nvExtra = saturate(luma(lmTex) - max(skyLight * skyLight, blockLight));
    ambient += vec3(0.80, 0.92, 1.00) * nvExtra * 1.4;
#endif

    // Wet surfaces darken and get glossier (rain, and after rain).
    float upFacing = saturate(nW.y * 1.4);
    // Blending rainStrength into wetness smooths the on/off of the rain state so
    // nothing pops when a shower starts or stops.
    float wetAmount = mix(wetness, max(wetness, rainStrength), 0.5 * WEATHER_SMOOTH);
    albedo = applyWetness(albedo, upFacing, wetAmount);

    vec3 lightDirW = shadowLightWorldDir();
    float ndl = dot(nW, lightDirW);
    float lightUp = smoothstep(-0.02, 0.14, lightDirW.y);

    vec3 shadowTint = vec3(1.0);
    float shadow = 1.0;
#if !defined(HAND) && !defined(GLINT) && !defined(WEATHER)
    // Skip the shadow map entirely in dark places: it is the most bundled term.
    if (SHADOW_MODE > 0 && ndl > 0.0 && skyLight > 0.04) {
        shadow = shadowVisibility(vShadowPos, saturate(ndl), shadowTint);
        shadow = mix(1.0, shadow, SHADOW_STRENGTH);
    }
#endif

    float cloudShadow = cloudShadowFactor(vWorldPos, lightDirW);
    float directAmt = saturate(smoothstep(0.0, 0.22, ndl) * shadow * lightUp * cloudShadow);
    vec3 direct = celestialLightColor() * directAmt * SUN_DIRECTIONAL * shadowTint;

    // Cool shade keeps the pack's warm-light / cool-dark identity.
    vec3 shadeTint = mix(vec3(0.52, 0.60, 0.82), vec3(0.78, 0.86, 1.00), vSkyLight.x);
    vec3 col = albedo * (ambient + blockCol + direct);
    col += albedo * shadeTint * (1.0 - directAmt) * ambient * 0.55 * SHADOW_TINT;

    /* ------------------------------------------------------------- towards -- */
#if SSS > 0
    if (matId > 2.5 && matId < 5.5) {
        // Leaves, plants and vines: cheap backlit translucency.
        float back = pow(saturate(dot(eyeDirW, -normalize(lightDirW + nW * 0.3))), 4.0);
        col += albedo * celestialLightColor() * back * 0.45 * directAmt;
    }
#endif
#if PBR > 0
    if (pbrSSS > 0.01) {
        float back = pow(saturate(dot(eyeDirW, -lightDirW)), 3.0);
        col += albedo * pbrSSS * celestialLightColor() * back * 0.6;
    }
#endif

    /* ------------------------------------------------------------ specular -- */
    float emissive = emissiveAmount(matId);
    vec3 emissiveCol = emissiveTint(matId);

    float gloss = 0.0;
#if PBR > 0
    gloss = 1.0 - pbrRoughness;
#endif
#if defined(WET_SURFACES)
    gloss = max(gloss, wetness * upFacing * 0.7);
#endif

#if PBR > 0 || defined(WET_SURFACES)
    if (gloss > 0.02) {
        vec3 f0 = vec3(0.04);
#if PBR > 0
        f0 = pbrF0;
        if (matId > 8.5 && matId < 9.5) f0 = metalF0(matId, albedo);
#endif
        float spec = specularGGX(nW, eyeDirW, lightDirW, max(1.0 - gloss, 0.06));
        vec3 specCol = fresnel(f0, saturate(dot(nW, eyeDirW))) * spec * PI;
        col += specCol * direct * gloss * (1.0 - porosity * 0.5);
    }
#endif

    /* ---------------------------------------------------------------- emit -- */
#if PBR > 0
    emissive = max(emissive, pbrEmission * 1.5);
#endif
    emissive = saturate(emissive * EMISSIVE_STRENGTH);
    if (emissive > 0.0) {
        vec3 glow = emissiveCol * (0.35 + 0.65 * tex.rgb);
        col = mix(col, glow * (0.8 + emissive), emissive * 0.85);
    }

    /* --------------------------------------------------------------- water -- */
#if defined(WATER)
    vec3 wn = waterNormal(vWorldPos, frameTimeCounter, 1.0);
    if (matId > 0.5 && matId < 1.5) {
        // Only actual water gets waves; glass, ice and slime keep their own normal.
        wn = normalize(mix(vWorldNormal, wn, 0.85));
        // Rain rings on the surface while it is actually raining.
        vec2 ripple = rainRipple(vWorldPos.xz * 0.35, frameTimeCounter, rainStrength * wetAmount);
        wn = normalize(wn + vec3(ripple.x, 0.0, ripple.y));
        float sunSpec = specularGGX(wn, eyeDirW, lightDirW, 0.22) * shadow * lightUp;
        float foam = waterFoam(0.6, vWorldPos, frameTimeCounter);
        vec3 body = col * 0.9;
        col = waterSurfaceColor(body, wn, viewDirW, albedo, lightDirW, sunSpec * 2.2, foam);
        alpha = max(alpha, 0.55);
        nW = wn;
    }
#endif

#if defined(GLINT)
    // Enchantment glint: additive, driven by the glint texture and brightness.
    col = tex.rgb * vColor.rgb * 1.6;
    alpha = tex.a;
#endif

    /* --------------------------------------------------------- held light -- */
#if defined(HAND_LIGHT)
    {
        // A torch, lantern or lava bucket in either hand lights the scene around
        // it. The falloff is a smooth squared exponential: no visible banding.
        float held = max(heldBlockLightValue, heldBlockLightValue2) / 15.0;
        if (held > 0.001) {
            float d2 = dot(vWorldPos, vWorldPos);
            float att = exp(-d2 * 0.0125) * held * 1.6;
            col += albedo * vec3(1.00, 0.72, 0.42) * att * HAND_LIGHT_STRENGTH;
        }
    }
#endif

#if defined(WATER_CAUSTICS)
    // Caustics on upward-facing surfaces while the camera is underwater.
    if (isEyeInWater == 1 && nW.y > 0.35) {
        float c = caustics(vWorldPos, frameTimeCounter);
        col += albedo * celestialLightColor() * c * 0.55;
    }
#endif

#if defined(COZY_LAMPS)
    if (matId > 10.5 && matId < 12.5) {
        // Warm halo hugging the lantern: reads as a real light source in fog.
        float halo = exp(-dot(vWorldPos, vWorldPos) * 0.55);
        col += emissiveCol * halo * 0.10;
    }
#endif

    /* -------------------------------------------------------------- output -- */
    col = hdrClamp(max(sanitize3(col), vec3(0.0)));
    // Never let a surface fall completely to black: MIN_LIGHT keeps caves readable.
    col = max(col, albedo * vec3(0.80, 0.90, 1.00) * MIN_LIGHT * skyLight + albedo * MIN_LIGHT * 0.35);

    gl_FragData[0] = vec4(col, alpha);
    gl_FragData[1] = vec4(encodeNormal(normalize(nW)), emissive);
    gl_FragData[2] = vec4(matId / 32.0, 0.0, 0.0, 1.0);
}

#endif
