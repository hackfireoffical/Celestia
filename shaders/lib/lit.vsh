/*
 * Celestia — lib/lit.vsh
 * Purpose : the shared gbuffer vertex stage. Computes the world position and
 *           normal, applies the wind system (plants, leaves, vines, fire) and the
 *           small water-surface displacement, then builds the shadow-space
 *           position with a normal-offset bias.
 * Author  : Celestia contributors (HackFire). License: MIT.
 */
#ifndef CELESTIA_LIT_VSH
#define CELESTIA_LIT_VSH

#include "/lib/settings.glsl"
#include "/lib/common.glsl"
#include "/lib/uniforms.glsl"
#include "/lib/noise.glsl"
#include "/lib/varyings.glsl"

/* mc_Entity.x is the material id. Iris fills it from block.properties in terrain,
 * water and block-entity passes, from entity.properties in the entity pass and
 * from item.properties in the hand passes. It is simply 0 where unsupported. */
#if defined(TERRAIN) || defined(WATER) || defined(BLOCK) || defined(ENTITY) || defined(HAND)
attribute vec4 mc_Entity;
#endif

/* Material class: 1 = water, 2 = generic emissive, 3 = leaves, 4 = plant,
 * 5 = vine, 6 = glass, 7 = ice, 8 = slime, 9 = metal, 10 = fire,
 * 11 = lantern, 12 = soul, 13 = redstone, 14 = end rod, 15 = sea lantern,
 * 16 = glowstone, 17 = ore, 18 = portal, 19 = beacon, 20 = wax. */
float materialClassFromId(float id) {
    if (id < 10000.5) return 0.0;
    return id - 10000.0;
}

/* Small horizontal sway, anchored so that plants stay attached at their base.
 * worldPos is used for the phase, so neighbouring chunks agree exactly. */
vec2 windOffset(vec3 worldPos, float weight, float amplitude) {
    float t = frameTimeCounter;
    vec2 dir = normalize(vec2(1.0, 0.35));
    float gust = 1.0;
#if defined(WIND_GUSTS)
    gust = 0.55 + 0.85 * vnoise2(worldPos.xz * 0.045 + vec2(t * 0.10, t * 0.06));
#endif
    float phase = dot(worldPos.xz, dir) * 0.55 + t * 1.6;
    float sway = sin(phase) * 0.6 + sin(phase * 2.17 + 1.3) * 0.4;
    return dir * sway * amplitude * WAVE_STRENGTH * gust * weight;
}

void main() {
    vec4 viewPos = gl_ModelViewMatrix * gl_Vertex;
    vec3 worldPos = (gbufferModelViewInverse * viewPos).xyz;
    vec3 normalIn = gl_Normal;
    if (dot(normalIn, normalIn) < 1e-6) normalIn = vec3(0.0, 1.0, 0.0);
    vec3 worldNormal = normalize(mat3(gbufferModelViewInverse) * normalize(gl_NormalMatrix * normalIn));

    float matClass = 0.0;
#if defined(TERRAIN) || defined(WATER) || defined(BLOCK) || defined(ENTITY) || defined(HAND)
    matClass = materialClassFromId(mc_Entity.x);
#endif

    /* ------------------------------------------------------------- wind ---- */
#if defined(TERRAIN) || defined(BLOCK)
  #if defined(WAVING_PLANTS)
    float anchor = 1.0;
    float amp = 0.0;
    if (matClass > 3.5 && matClass < 4.5) {          // plants: anchored at the base
        amp = 0.105; anchor = saturate(gl_Vertex.y);
    } else if (matClass > 2.5 && matClass < 3.5) {   // leaves: the whole block moves
        amp = 0.042; anchor = 1.0;
    } else if (matClass > 4.5 && matClass < 5.5) {   // vines: hang, swing less
        amp = 0.075; anchor = saturate(gl_Vertex.y) * 0.8 + 0.2;
    }
    if (amp > 0.0) {
        vec2 sway = windOffset(worldPos, anchor, amp);
        worldPos.xz += sway;
        worldPos.y -= dot(sway, sway) * 1.6;         // keep stem length roughly constant
    }
  #endif

  #if defined(FIRE_WAVE)
    if (matClass > 9.5 && matClass < 10.5) {
        // Fire and lava breathe instead of waving: vertical flutter only.
        float f = vnoise2(worldPos.xz * 1.7 + vec2(0.0, frameTimeCounter * 2.2));
        worldPos.y += (f - 0.5) * 0.06 * saturate(gl_Vertex.y);
    }
  #endif
#endif

#if defined(HAND) && defined(WAVING_HAND)
    {
        // Very subtle bob so a held torch or sword feels alive without wobbling
        // the aim point: only the far end of the item moves.
        float w = saturate(gl_Vertex.y) * 0.012;
        worldPos.x += sin(frameTimeCounter * 1.7) * w;
        worldPos.y += cos(frameTimeCounter * 1.3) * w * 0.6;
    }
#endif

#if defined(WATER) && WATER_OCTAVES > 0
    // Gentle surface displacement; kept tiny so block edges never open up.
    float waveH = vnoise2(worldPos.xz * 0.55 * WATER_WAVE_SCALE
                          + vec2(frameTimeCounter * 0.35, -frameTimeCounter * 0.25));
    worldPos.y += (waveH - 0.5) * 0.05 * float(WATER_OCTAVES > 2 ? 2 : 1);
#endif

    vec4 finalView = gbufferModelView * vec4(worldPos, 1.0);
    gl_Position = gl_ProjectionMatrix * finalView;

    vTex = (gl_TextureMatrix[0] * gl_MultiTexCoord0).st;
    vColor = gl_Color;
    vLight = (gl_TextureMatrix[1] * gl_MultiTexCoord1).st;
    vNormal = normalize(gl_NormalMatrix * normalIn);
    vWorldNormal = worldNormal;
    vWorldPos = worldPos;
    vShadowPos = vec4(0.0, 0.0, 0.0, 1.0);

    /* ------------------------------------------------ shadow position ---- */
    vec3 lightDirW = normalize(mat3(gbufferModelViewInverse) * shadowLightPosition);
    // Normal-offset bias: push the sample along the normal, less at grazing angles.
    float offset = 0.035 + 0.11 * (1.0 - abs(dot(worldNormal, lightDirW)));
    vec4 shadowPos = shadowProjection * (shadowModelView * vec4(worldPos + worldNormal * offset, 1.0));
    vShadowPos = shadowPos;

    /* -------------------------------------------------------- light info -- */
    vec3 sunDirW = normalize(mat3(gbufferModelViewInverse) * sunPosition);
    float day = smoothstep(-0.10, 0.22, sunDirW.y);
    float twil = smoothstep(-0.30, -0.02, sunDirW.y) * (1.0 - smoothstep(0.02, 0.38, sunDirW.y));
    vSkyLight = vec4(day, twil, lightDirW.y, matClass * 0.03125);
}

#endif
