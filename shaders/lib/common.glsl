/*
 * Celestia — lib/common.glsl
 * Purpose : tiny, uniform-free math helpers shared by every stage. Nothing here
 *           declares a uniform, so it is safe to include twice via different
 *           paths (still guarded).
 * Author  : Celestia contributors (HackFire). License: MIT.
 */
#ifndef CELESTIA_COMMON_GLSL
#define CELESTIA_COMMON_GLSL

const vec3 LUMA_WEIGHTS = vec3(0.2126, 0.7152, 0.0722);

// Clamp to 0..1 (GLSL 1.20 has no built-in saturate()). Overloaded for vec3 so
// callers never have to remember which one to use.
float saturate(float x) { return clamp(x, 0.0, 1.0); }
vec3 saturate(vec3 x) { return clamp(x, 0.0, 1.0); }
vec3 saturate3(vec3 x) { return clamp(x, 0.0, 1.0); }

// Perceptual luminance of a linear colour.
float luma(vec3 c) { return dot(c, LUMA_WEIGHTS); }

// Division that cannot explode on 0.
float safeDiv(float a, float b) { return a / max(abs(b), EPSILON) * sign(b + 10.0 * EPSILON); }
vec3 safeNormalize(vec3 v) { return v / max(length(v), EPSILON); }

// Smooth 0..1 ramp with a zero derivative at both ends (cheaper than smoothstep^2).
float ramp(float x) { x = saturate(x); return x * x * (3.0 - 2.0 * x); }

// Encode/decode a world-space normal in RGBA8: two extra bits of precision over
// a raw 0..1 mapping are not worth a 16-bit buffer on mobile.
vec3 encodeNormal(vec3 n) { return n * 0.5 + 0.5; }
vec3 decodeNormal(vec3 e) { return normalize(e * 2.0 - 1.0); }

// Rebuild view-space position from a depth-buffer sample.
vec3 viewPosFromDepth(vec2 uv, float depth, mat4 projInverse) {
    vec4 ndc = vec4(uv * 2.0 - 1.0, depth * 2.0 - 1.0, 1.0);
    vec4 view = projInverse * ndc;
    return view.xyz / max(view.w, EPSILON);
}

// World-space view direction for a screen sample (modelViewInverse = camera -> world).
vec3 worldDirFromDepth(vec2 uv, float depth, mat4 projInverse, mat4 modelViewInverse) {
    return normalize(mat3(modelViewInverse) * viewPosFromDepth(uv, depth, projInverse));
}

// 0 close to the camera, 1 at `far` metres. Stable for any projection.
float distanceFade(float dist, float far) { return saturate(dist / max(far, EPSILON)); }

// Cheap remap that keeps 0..1 endpoints.
float remap(float x, float a, float b) { return saturate((x - a) / max(b - a, EPSILON)); }

// Interleaved-gradient noise: per-pixel dither for PCF/godrays/banding.
float ign(vec2 p) { return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715)))); }

// Ordered 4x4 dither, used before 8-bit writes to hide gradient banding.
float bayer4(vec2 p) {
    vec2 f = floor(mod(p, 4.0));
    float i = f.x + f.y * 4.0;
    // 0,8,2,10 / 12,4,14,6 / 3,11,1,9 / 15,7,13,5 scaled to 0..1
    float v = 0.0;
    if (i < 0.5) v = 0.0; else if (i < 1.5) v = 8.0; else if (i < 2.5) v = 2.0;
    else if (i < 3.5) v = 10.0; else if (i < 4.5) v = 12.0; else if (i < 5.5) v = 4.0;
    else if (i < 6.5) v = 14.0; else if (i < 7.5) v = 6.0; else if (i < 8.5) v = 3.0;
    else if (i < 9.5) v = 11.0; else if (i < 10.5) v = 1.0; else if (i < 11.5) v = 9.0;
    else if (i < 12.5) v = 15.0; else if (i < 13.5) v = 7.0; else if (i < 14.5) v = 13.0;
    else v = 5.0;
    return v / 16.0;
}

// Cheap spherical direction from two hash values (for star fields, dust motes).
vec3 sphereDir(vec2 uv) {
    float z = uv.x * 2.0 - 1.0;
    float a = uv.y * 6.2831853;
    float r = sqrt(max(1.0 - z * z, 0.0));
    return vec3(r * cos(a), z, r * sin(a));
}

// Angle between two directions, 0..1 (1 = facing).
float facing(vec3 a, vec3 b) { return saturate(dot(normalize(a), normalize(b)) * 0.5 + 0.5); }

// Compress a very bright value without a divide (keeps HDR buffers sane).
vec3 hdrClamp(vec3 c) { return min(c, vec3(64.0)); }

// NaN/Inf guard. isnan()/isinf() only exist from GLSL 1.30, so this uses the fact
// that NaN compares false with itself and infinities exceed any finite bound.
float sanitize(float x) { return (x == x && abs(x) < 1e30) ? x : 0.0; }
vec3 sanitize3(vec3 v) { return vec3(sanitize(v.x), sanitize(v.y), sanitize(v.z)); }

#endif
