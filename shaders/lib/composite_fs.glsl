/*
 * Celestia — composite.fsh
 * Purpose : the first and heaviest composite pass. Optional TAA resolve, water
 *           refraction / screen-space reflections / depth absorption, sun and
 *           moon shafts (screen space, or shadow-map volumetrics on Ultra),
 *           distance/height/cave fog and the underwater, lava and powder-snow
 *           media. Reads every gbuffer buffer, writes colortex0 (and the TAA
 *           history in colortex4 when TAA is on).
 * Author  : Celestia contributors (HackFire). License: MIT.
 */
#include "/lib/settings.glsl"
#include "/lib/common.glsl"
#include "/lib/noise.glsl"
#include "/lib/uniforms.glsl"
#include "/lib/sky.glsl"
#include "/lib/shadows.glsl"
#include "/lib/fog.glsl"
#include "/lib/water.glsl"
#include "/lib/post.glsl"

/* Buffer formats. Iris reads these consts from any program in the pack. */
const int colortex0Format = RGBA16F;
const int colortex1Format = RGBA8;
const int colortex2Format = RGBA8;
const int colortex3Format = RGBA16F;
const int colortex4Format = RGBA16F;
const bool colortex4Clear = false;

#if VOLUMETRIC_LIGHT == 1
  #define GR_SAMPLES 6
#elif VOLUMETRIC_LIGHT == 2
  #define GR_SAMPLES GODRAY_SAMPLES
#else
  #define GR_SAMPLES (GODRAY_SAMPLES + 6)
#endif

in vec2 texcoord;

layout(location = 0) out vec4 celestiaColor;
layout(location = 1) out vec4 celestiaHistory;

vec3 viewPosAt(vec2 uv, float depth) {
    return viewPosFromDepth(uv, depth, gbufferProjectionInverse);
}

/* ------------------------------------------------------------- godrays ---- */
/* Screen-space shafts: march toward the light's screen position and count how
 * much open sky the ray sees, so terrain and trees cut real shafts. */
vec3 applyGodrays(vec2 uv, vec3 color, float depth) {
#if defined(GODRAYS) && !defined(DIM_NETHER) && !defined(DIM_END)
    if (VOLUMETRIC_LIGHT <= 0) return color;
    vec3 lightW = shadowLightWorldDir();
    float lightUp = smoothstep(-0.02, 0.15, lightW.y);
    if (lightUp <= 0.001) return color;

    vec4 lc = gbufferProjection * vec4(shadowLightPosition, 1.0);
    if (lc.w <= 0.0) return color;
    vec2 luv = (lc.xy / lc.w) * 0.5 + 0.5;

    vec2 delta = luv - uv;
    delta.x *= aspectRatio;
    float distToLight = length(delta);
    // Fade the shafts out when the light is off screen or too far away.
    float falloff = pow(saturate(1.0 - distToLight * 0.55), 2.0);
    float outdoors = smoothstep(0.30, 0.85, float(eyeBrightnessSmooth.y) / 240.0);
    float amount = GODRAY_STRENGTH * falloff * lightUp * outdoors * (1.0 - rainStrength * 0.7);
    if (amount <= 0.002) return color;

    vec2 stepv = (luv - uv) * (0.92 / float(GR_SAMPLES));
    vec2 p = uv + stepv * ign(gl_FragCoord.xy);
    float sum = 0.0;
    float decay = 1.0;
    float wsum = 0.0;
    for (int i = 0; i < GR_SAMPLES; i++) {
        p += stepv;
        float inside = step(0.0, p.x) * step(p.x, 1.0) * step(0.0, p.y) * step(p.y, 1.0);
        float sky = step(0.99999, texture2D(depthtex0, clamp(p, vec2(0.001), vec2(0.999))).r);
        sky = mix(1.0, sky, inside);   // off-screen counts as open sky
        sum += sky * decay;
        wsum += decay;
        decay *= 0.955;
    }
    float rays = (sum / max(wsum, 1e-4));
    rays *= rays;                       // contrast: sharper shafts

    float day, twil, night, sunVis, moonVis;
    skyGlobals(day, twil, night, sunVis, moonVis);
    vec3 col = mix(vec3(1.00, 0.86, 0.62), vec3(1.00, 0.52, 0.28), twil);
    col = mix(vec3(0.55, 0.66, 1.00) * 0.45, col, day);

    float selfSky = step(0.99999, depth);
    return color + col * rays * amount * mix(1.0, 0.35, selfSky) * 0.55;
#else
    return color;
#endif
}

/* Shadow-map volumetrics (Ultra only): march the view ray through the shadow map
 * and accumulate the lit part of the medium. 10 shadow lookups. */
vec3 applyVolumetricLight(vec2 uv, vec3 color, float depth) {
#if defined(GODRAYS) && VOLUMETRIC_LIGHT >= 3 && !defined(DIM_NETHER) && !defined(DIM_END)
    float lightUp = smoothstep(-0.02, 0.15, shadowLightWorldDir().y);
    float outdoors = smoothstep(0.30, 0.85, float(eyeBrightnessSmooth.y) / 240.0);
    float amount = GODRAY_STRENGTH * lightUp * outdoors * (1.0 - rainStrength * 0.8) * FOG_DENSITY;
    if (amount <= 0.002 || depth >= 0.99999) return color;

    const int STEPS = 10;
    vec3 viewPos = viewPosAt(uv, depth);
    float farDist = length(viewPos);
    vec3 worldEnd = mat3(gbufferModelViewInverse) * viewPos;
    float jitter = ign(gl_FragCoord.xy);
    float acc = 0.0;
    for (int i = 0; i < STEPS; i++) {
        float t = (float(i) + jitter) / float(STEPS);
        // Sample density biased toward the camera, where the air is closest.
        vec3 p = worldEnd * t;
        vec4 sp = shadowProjection * (shadowModelView * vec4(p, 1.0));
        if (sp.w <= 0.0) continue;
        vec3 ndc = sp.xyz / sp.w;
        vec2 duv = shadowDistortNDC(ndc.xy) * 0.5 + 0.5;
        float z = ndc.z * 0.5 + 0.5;
        float lit = 1.0;
        if (duv.x > 0.001 && duv.x < 0.999 && duv.y > 0.001 && duv.y < 0.999) {
            lit = step(z - 0.0025, texture2D(shadowtex1, duv).r);
        }
        acc += lit * (1.0 - t * 0.55);
    }
    acc /= float(STEPS);
    float heightFade = exp(-max(worldEnd.y, 0.0) * 0.004);
    vec3 shaft = celestialLightColor() * acc * amount * heightFade * 0.9;
    return color + shaft;
#else
    return color;
#endif
}

/* ---------------------------------------------------------------- water --- */
/* Screen-space reflection for water: march the reflected ray in world space and
 * project each step until it lands behind an opaque surface. */
vec3 waterReflection(vec2 uv, vec3 normalW, vec3 color) {
#if WATER_REFLECT >= 2 && WATER_MODE > 1
    vec3 viewPos = viewPosAt(uv, texture2D(depthtex0, uv).r);
    vec3 worldPos = mat3(gbufferModelViewInverse) * viewPos;
    vec3 dir = normalize(worldPos);                     // camera -> surface
    vec3 refl = reflect(dir, normalW);
    if (refl.y < -0.05) return color;                   // pointing into the water

    float stepLen = 0.7;
    vec3 p = worldPos + normalW * 0.08;
    for (int i = 0; i < 8; i++) {
        p += refl * stepLen;
        stepLen *= 1.55;
        vec4 clip = gbufferProjection * (gbufferModelView * vec4(p, 1.0));
        if (clip.w <= 0.0) break;
        vec2 suv = (clip.xy / clip.w) * 0.5 + 0.5;
        if (suv.x < 0.0 || suv.x > 1.0 || suv.y < 0.0 || suv.y > 1.0) break;
        float sd = texture2D(depthtex1, suv).r;
        float sceneDist = length(viewPosFromDepth(suv, sd, gbufferProjectionInverse));
        float rayDist = length(gbufferModelView * vec4(p, 1.0));
        if (rayDist > sceneDist) {
            vec3 hit = texture2D(colortex0, suv).rgb;
            float fres = 0.02 + 0.98 * pow(1.0 - saturate(dot(normalW, -dir)), 5.0);
            return mix(color, hit, saturate(fres) * 0.9);
        }
    }
    return color;
#else
    return color;
#endif
}

/* ------------------------------------------------------------------ main -- */
void main() {
    vec2 uv = texcoord;

#if defined(UNDERWATER_DISTORTION)
    if (isEyeInWater == 1) {
        // Gentle wobble of the whole screen while submerged; also moves the water
        // edge, which sells the refraction without a second depth pass.
        vec2 wob = vec2(vnoise2(uv * 8.0 + frameTimeCounter * 0.6),
                        vnoise2(uv * 8.0 - frameTimeCounter * 0.8));
        uv = clamp(uv + (wob - 0.5) * 0.006, vec2(0.001), vec2(0.999));
    }
#endif

    float depth0 = texture2D(depthtex0, uv).r;
    float depth1 = texture2D(depthtex1, uv).r;
    vec3 color = texture2D(colortex0, uv).rgb;

    vec4 gbuffer1 = texture2D(colortex1, uv);      // one fetch: rgb normal, a emissive
    vec3 normalW = decodeNormal(gbuffer1.rgb);
    float matClass = texture2D(colortex2, uv).r * 32.0;
    bool isWater = abs(matClass - 1.0) < 0.35;

    /* ---- TAA resolve (writes the history buffer for the next frame) ---- */
#if defined(TAA)
    {
        vec3 viewPos = viewPosAt(uv, depth0);
        vec3 worldPos = mat3(gbufferModelViewInverse) * viewPos;
        // Previous world position: undo the camera's motion since last frame.
        vec3 prevWorld = worldPos + (previousCameraPosition - cameraPosition);
        vec4 prevView = gbufferPreviousModelView * vec4(prevWorld, 1.0);
        vec4 prevClip = gbufferPreviousProjection * prevView;
        if (prevClip.w > 0.0) {
            vec2 prevUV = (prevClip.xy / prevClip.w) * 0.5 + 0.5;
            prevUV = clamp(prevUV, vec2(0.001), vec2(0.999));
            vec3 hist = texture2D(colortex4, prevUV).rgb;
            // Neighbourhood clamp kills ghosting behind moving objects.
            vec2 px = 1.0 / vec2(viewWidth, viewHeight);
            vec3 mn = color, mx = color;
            for (int i = 0; i < 4; i++) {
                vec2 o = vec2(i == 0 ? -1.0 : (i == 1 ? 1.0 : 0.0),
                              i == 2 ? -1.0 : (i == 3 ? 1.0 : 0.0)) * px;
                vec3 s = texture2D(colortex0, clamp(uv + o, vec2(0.001), vec2(0.999))).rgb;
                mn = min(mn, s);
                mx = max(mx, s);
            }
            hist = clamp(hist, mn, mx);
            color = mix(color, hist, TAA_BLEND);
        }
    }
#endif

    /* ---- water ---- */
    if (isWater) {
        float dist0 = length(viewPosAt(uv, depth0));
        float dist1 = length(viewPosAt(uv, depth1));
        float thickness = max(dist1 - dist0, 0.0);

#if WATER_MODE > 1
        // Refraction: warp the background lookup along the surface normal, scaled
        // by the water thickness so thin puddles barely distort.
        vec2 off = normalW.xz * 0.022 * saturate(thickness * 0.5);
        color = texture2D(colortex0, clamp(uv + off, vec2(0.002), vec2(0.998))).rgb;
#endif
        color = waterReflection(uv, normalW, color);

        // Depth absorption: the body colour of the water, biome tint approximated
        // from the vanilla fog color so swamps stay green and oceans stay blue.
        vec3 waterTint = mix(vec3(0.05, 0.18, 0.28), fogColor, 0.45);
        color = applyWaterAbsorption(color, waterTint, thickness);
    }

    /* ---- light shafts ---- */
    color = applyVolumetricLight(uv, color, depth0);
    color = applyGodrays(uv, color, depth0);

    /* ---- fog and media ---- */
    float viewDist = length(viewPosAt(uv, depth0));
    vec3 dirW = worldDirFromDepth(uv, depth0, gbufferProjectionInverse, gbufferModelViewInverse);
    vec3 worldPos = mat3(gbufferModelViewInverse) * viewPosAt(uv, depth0);

    if (isEyeInWater == 1) {
        color = applyUnderwaterFog(color, dirW, viewDist, mix(vec3(0.05, 0.18, 0.28), fogColor, 0.5));
#if defined(LIGHT_SHAFTS)
        // Underwater god rays from the surface, plus a gentle vignette.
        float shaft = pow(saturate(dirW.y), 3.0) * (1.0 - saturate(viewDist / 48.0));
        color += vec3(0.25, 0.55, 0.70) * shaft * 0.25;
#endif
    } else if (isEyeInWater > 1) {
        color = applyMediaFog(color, dirW, viewDist);
    } else {
        if (depth0 < 0.99999) {
            color = applyFog(color, worldPos, dirW, viewDist);
        }
    }

#if defined(THUNDER_FLASH)
    {
        // Thunder is not exposed as a uniform, so it is approximated: only a full
        // storm can flash, and the pulse comes from a slow noise field.
        float storm = smoothstep(0.88, 1.0, rainStrength);
        if (storm > 0.0) {
            float pulse = pow(saturate(vnoise2(vec2(frameTimeCounter * 0.6, 3.1)) * 1.7 - 0.72), 3.0);
            color += vec3(0.55, 0.60, 0.78) * pulse * storm * 1.1;
        }
    }
#endif

    /* ---- output ---- */
    color = hdrClamp(max(sanitize3(color), vec3(0.0)));
    celestiaColor = vec4(color, 1.0);
#if defined(TAA)
    celestiaHistory = vec4(color, 1.0);
#endif
}
