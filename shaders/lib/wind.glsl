/*
 * Celestia v2 — lib/wind.glsl
 * Purpose : vertex wind for leaves and plants, shared by the gbuffer and shadow
 *           passes so shadows follow the swaying geometry.
 */
#ifndef CELESTIA_WIND_GLSL
#define CELESTIA_WIND_GLSL

/* wp: world position, id: mc_Entity.x, top: 1 for the upper vertices of a plant */
vec3 windOffset(vec3 wp, float id, float top) {
    float amp = 0.0;
    if (id > MAT_LEAVES - 0.5 && id < MAT_LEAVES + 0.5) amp = 0.035;
    else if (id > MAT_PLANT - 0.5 && id < MAT_PLANT + 0.5) amp = 0.09 * top;
    amp *= WAVE_AMOUNT * (1.0 + rainStrength * 0.8);
    float t = frameTimeCounter;
    float gust = 0.6 + 0.4 * sin(t * 0.4 + wp.x * 0.05 + wp.z * 0.03);
    float sx = sin(t * 1.7 + wp.x * 0.8 + wp.z * 0.6 + wp.y * 0.4);
    float sz = cos(t * 1.3 + wp.x * 0.5 - wp.z * 0.9);
    return vec3(sx, 0.0, sz) * amp * gust;
}

#endif
