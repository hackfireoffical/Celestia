/*
 * Celestia — lib/dimension.glsl
 * Purpose : one place that decides which dimension the current program is
 *           compiled for. Dimension folders (world-1/, world1/) define
 *           DIM_NETHER / DIM_END and include the shared program bodies, so every
 *           other include can simply ask these macros.
 * Author  : Celestia contributors (HackFire). License: MIT.
 */
#ifndef CELESTIA_DIMENSION_GLSL
#define CELESTIA_DIMENSION_GLSL

#if !defined(DIM_NETHER) && !defined(DIM_END)
  #define DIM_OVERWORLD
#endif

// 1 when the dimension has a normal sky with sun, moon and clouds.
float hasSky() {
#if defined(DIM_NETHER) || defined(DIM_END)
    return 0.0;
#else
    return 1.0;
#endif
}

// Ambient light that the dimension adds on its own (nether glow / end void).
vec3 dimensionAmbient() {
#if defined(DIM_NETHER)
    return vec3(0.42, 0.16, 0.07);
#elif defined(DIM_END)
    return vec3(0.10, 0.07, 0.16);
#else
    return vec3(0.0);
#endif
}

// Fog colour of the dimension when the sky cannot be used.
vec3 dimensionFogColor(float day) {
#if defined(DIM_NETHER)
    // Lava haze near the floor, cold ash grey near the ceiling.
    return mix(vec3(0.36, 0.12, 0.05), vec3(0.42, 0.20, 0.09), day);
#elif defined(DIM_END)
    return vec3(0.09, 0.07, 0.13);
#else
    return mix(vec3(0.035, 0.070, 0.165), vec3(0.62, 0.79, 0.96), day);
#endif
}

#endif
