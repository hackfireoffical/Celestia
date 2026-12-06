/*
 * Celestia — lib/fog.glsl
 * Purpose : distance / height / cave / weather fog plus the underwater, lava and
 *           powder-snow media. The fog colour always comes from the same analytic
 *           sky the dome uses, with the vanilla biome fogColor mixed in, so the
 *           horizon matches the terrain fade.
 * Author  : Celestia contributors (HackFire). License: MIT.
 */
#ifndef CELESTIA_FOG_GLSL
#define CELESTIA_FOG_GLSL

#include "/lib/settings.glsl"
#include "/lib/common.glsl"
#include "/lib/sky.glsl"

/* Colour of the fog for a viewing direction and world height. */
vec3 fogColorFor(vec3 worldDir, float worldY) {
    vec3 sky = skyFogColor(worldDir);
    // The biome fog colour is what MC would have used; keep a little of it.
    sky = mix(sky, fogColor, 0.35);
#if defined(DIM_NETHER)
    // Lava glow from below, ash grey from above.
    float low = saturate(1.0 - (worldY + 24.0) / 96.0);
    sky = mix(vec3(0.10, 0.03, 0.03), vec3(0.55, 0.17, 0.06), low);
    sky *= 0.9 + 0.1 * vnoise2(worldDir.xz * 3.0 + frameTimeCounter * 0.05);
#endif
    return sky;
}

/* Optical density for a distance in blocks. FOG_MODE 1 is the cheap linear
 * version, 3 adds the exponential haze that makes depth read better. */
float fogDensityAt(float dist, vec3 worldPos) {
    float base = 0.0016 * FOG_DENSITY;
#if FOG_MODE == 1
    float d = base * 0.8;
#elif FOG_MODE == 2
    float d = base * (1.0 + rainStrength * 0.9);
#else
    float d = base * (1.0 + rainStrength * 1.2);
#endif

    // Height fog: thickest near sea level, gone high up.
    float heightTerm = 1.0;
#if FOG_MODE >= 2
    float h = max(worldPos.y + 62.0, 0.0);
    heightTerm = exp(-h * 0.012 * FOG_HEIGHT);
#endif

    // Cave / indoor darkness: fog gets denser and darker underground.
    float skyLight = float(eyeBrightnessSmooth.y) / 240.0;
    float cave = 1.0 - smoothstep(0.18, 0.55, skyLight);
    d *= mix(1.0, 2.4, cave * cave);

    return d * heightTerm;
}

/* Returns `color` blended with the fog. `dist` in blocks, `worldPos` in the same
 * space as the camera-relative world (y is still absolute height). */
vec3 applyFog(vec3 color, vec3 worldPos, vec3 worldDir, float dist) {
    float density = fogDensityAt(dist, worldPos);
    float amount = 1.0 - exp(-dist * density * dist * 0.0125 - dist * density);

    // Fade the fog in over the first metres so nothing pops at the near plane.
    amount *= smoothstep(2.0, 14.0, dist);

    vec3 fogCol = fogColorFor(worldDir, worldPos.y);
    return mix(color, fogCol, saturate(amount));
}

/* Underwater medium: dense, blue-green, absorbs with distance. */
vec3 applyUnderwaterFog(vec3 color, vec3 worldDir, float dist, vec3 waterTint) {
    float d = 0.055 * WATER_FOG_DENSITY;
    float amount = 1.0 - exp(-dist * d);
    vec3 deep = mix(waterTint * 0.55, waterTint * 0.18, saturate(worldDir.y * 0.5 + 0.5));
    return mix(color, deep, saturate(amount));
}

/* Lava and powder-snow media (isEyeInWater 2 and 3). */
vec3 applyMediaFog(vec3 color, vec3 worldDir, float dist) {
    if (isEyeInWater == 2) {
        float amount = 1.0 - exp(-dist * 0.75);
        return mix(color, vec3(0.85, 0.22, 0.03) * (1.1 + 0.25 * vnoise2(worldDir.xz * 6.0)), saturate(amount));
    }
    if (isEyeInWater == 3) {
        float amount = 1.0 - exp(-dist * 0.10);
        return mix(color, vec3(0.80, 0.86, 0.95), saturate(amount));
    }
    return color;
}

#endif
