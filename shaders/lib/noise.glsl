/*
 * Celestia — lib/noise.glsl
 * Purpose : hash / value-noise / fbm toolkit. Every function is analytic (no
 *           texturing, no arrays) so it survives GLES translation layers and
 *           costs the same on every driver.
 * Author  : Celestia contributors (HackFire). License: MIT.
 */
#ifndef CELESTIA_NOISE_GLSL
#define CELESTIA_NOISE_GLSL

// 2D hash -> 0..1.
float hash12(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

// 3D hash -> 0..1.
float hash13(vec3 p) {
    p = fract(p * 0.1031);
    p += dot(p, p.zyx + 31.32);
    return fract((p.x + p.y) * p.z);
}

// Smooth value noise on a unit grid.
float vnoise2(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float a = hash12(i), b = hash12(i + vec2(1.0, 0.0));
    float c = hash12(i + vec2(0.0, 1.0)), d = hash12(i + vec2(1.0, 1.0));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// Trilinear value noise, used for clouds, fog and nebula.
float vnoise3(vec3 p) {
    vec3 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float n000 = hash13(i);
    float n100 = hash13(i + vec3(1.0, 0.0, 0.0));
    float n010 = hash13(i + vec3(0.0, 1.0, 0.0));
    float n110 = hash13(i + vec3(1.0, 1.0, 0.0));
    float n001 = hash13(i + vec3(0.0, 0.0, 1.0));
    float n101 = hash13(i + vec3(1.0, 0.0, 1.0));
    float n011 = hash13(i + vec3(0.0, 1.0, 1.0));
    float n111 = hash13(i + vec3(1.0, 1.0, 1.0));
    return mix(mix(mix(n000, n100, f.x), mix(n010, n110, f.x), f.y),
               mix(mix(n001, n101, f.x), mix(n011, n111, f.x), f.y), f.z);
}

// Two-octave fbm, the workhorse for cloud shapes and wind.
float fbm2(vec2 p) {
    return vnoise2(p) * 0.68 + vnoise2(p * 2.31 + 17.7) * 0.24 + vnoise2(p * 5.07 - 3.1) * 0.08;
}

// Three-octave fbm for the volumetric cloud detail lobe.
float fbm3(vec3 p) {
    return vnoise3(p) * 0.55 + vnoise3(p * 2.17 + 11.3) * 0.30 + vnoise3(p * 4.53 - 7.1) * 0.15;
}

// Sobel-ish gradient of a 2D noise field, used for water wave normals.
vec2 noiseGrad2(vec2 p, float e) {
    float dx = vnoise2(p + vec2(e, 0.0)) - vnoise2(p - vec2(e, 0.0));
    float dy = vnoise2(p + vec2(0.0, e)) - vnoise2(p - vec2(0.0, e));
    return vec2(dx, dy) / (2.0 * e);
}

// Star field: returns brightness 0..1 for a sky direction.
float starField(vec3 dir, float density, float brightness) {
    // Project onto a cube-ish grid so stars stay round near the zenith.
    vec3 p = dir * 620.0;
    vec3 cell = floor(p);
    float h = hash13(cell);
    float threshold = 1.0 - 0.0032 * density;
    if (h < threshold) return 0.0;
    vec3 centre = cell + 0.5 + (vec3(hash13(cell + 3.1), hash13(cell + 7.7), hash13(cell + 13.3)) - 0.5) * 0.7;
    float d = length(p - centre);
    float core = exp(-d * d * 90.0);
    float twinkle = 0.75 + 0.25 * sin(h * 91.0);
    return core * twinkle * brightness * (0.4 + 0.6 * hash13(cell + 1.7));
}

// Milky-way style band: two fbm layers stretched along a great circle.
float galaxyBand(vec3 dir) {
    float band = exp(-pow(abs(dir.y * 2.4 + dir.x * 0.9), 1.6) * 3.2);
    vec3 q = dir * 3.4;
    float dust = fbm3(q) * 0.7 + fbm3(q * 2.7 + 5.0) * 0.3;
    return band * (dust * dust) * 0.9;
}

// Aurora ribbon: two drapes of noise that drift along the x axis.
float auroraBands(vec3 dir, float time) {
    if (dir.y < 0.05) return 0.0;
    float heightFalloff = exp(-dir.y * 3.0);
    vec2 p = vec2(atan(dir.z, dir.x) * 2.4 + time * 0.06, dir.y * 4.2);
    float band = fbm2(p * vec2(1.0, 2.6) + vec2(time * 0.04, 0.0));
    band = pow(saturate(band * 1.35 - 0.42), 2.2);
    float curtain = 0.55 + 0.45 * sin(p.x * 6.0 + time * 0.9);
    return band * curtain * heightFalloff;
}

// 3D cellular-ish sparkle used for nether ash and end dust.
float sparkle(vec3 p) {
    vec3 i = floor(p);
    float h = hash13(i);
    return smoothstep(0.985, 1.0, h);
}

#endif
