/*
 * Celestia v2 — lib/composite.fsh
 * Purpose : first full-screen pass. Draws the sky into every sky pixel (the
 *           geometry sky is discarded), then fogs terrain with the matching
 *           horizon colour, applies underwater/lava tint and optional god rays.
 *           Wrapper defines: DIM_END, DIM_NETHER.
 */
#include "/lib/compat.glsl"
#include "/lib/settings.glsl"
#include "/lib/common.glsl"
#include "/lib/uniforms.glsl"
#include "/lib/atmos.glsl"
#include "/lib/endsky.glsl"
#if SNOWFALL > 0 && !defined(DIM_END) && !defined(DIM_NETHER)
#include "/lib/snow.glsl"
#endif

uniform sampler2D colortex0;
uniform sampler2D depthtex0;
#ifdef VOXY
uniform sampler2D vxDepthTexOpaque;
uniform sampler2D vxDepthTexTrans;
uniform mat4 vxProjInv;
#endif

varying vec2 texcoord;

float frameDither() {
#if TAA == 1
    return ign(gl_FragCoord.xy + 5.588238 * mod(float(frameCounter), 8.0));
#else
    return ign(gl_FragCoord.xy);
#endif
}

#if BOUNCE_LIGHT == 1
/* light that nearby lit surfaces throw back, gathered from the screen */
vec3 bounceLight(vec3 p, float dist) {
    vec3 n = normalize(cross(dFdx(p), dFdy(p)));
    if (dot(n, p) > 0.0) n = -n;
    float screen = min(3.0 * gbufferProjection[1][1] * 0.5 / max(dist, 1.0), 0.30);
    float rot = frameDither() * TAU;
    vec3 sum = vec3(0.0);
    for (int i = 0; i < 12; i++) {
        float a = rot + float(i) * 2.39996323;
        float r = sqrt((float(i) + 0.5) / 12.0) * screen;
        vec2 uv = clamp(texcoord + vec2(cos(a) / aspectRatio, sin(a)) * r, vec2(0.001), vec2(0.999));
        float d = texture2D(depthtex0, uv).r;
        if (d >= 1.0 || d < 0.56) continue;
        vec3 v = viewPosFromDepth(uv, d) - p;
        float l = length(v);
        float w = max(dot(n, v) / max(l, 0.001), 0.0) * (1.0 - smoothstep(2.5, 6.0, l));
        sum += min(textureLod(colortex0, uv, 0.0).rgb, vec3(2.5)) * w;
    }
    return sum / 12.0;
}
#endif

#if !defined(DIM_END) && !defined(DIM_NETHER)
  #if VOL_LIGHT == 1 && defined(SHADOWS)
    #define USE_VOLUME
    #include "/lib/shadow.glsl"
uniform sampler2D shadowtex1;
  #endif
#endif

#if AO > 0
uniform sampler2D depthtex1;
/* contact shading from the depth buffer: how much of the hemisphere is blocked */
float ambientOcclusion(vec3 p, float dist) {
    vec3 n = normalize(cross(dFdx(p), dFdy(p)));
    if (dot(n, p) > 0.0) n = -n;
    const int N = (AO == 2) ? 14 : 8;
    float radius = 0.9;
    float screen = min(radius * gbufferProjection[1][1] * 0.5 / max(dist, 1.0), 0.12);
    float rot = ign(gl_FragCoord.xy) * TAU;
    float occ = 0.0;
    for (int i = 0; i < N; i++) {
        float a = rot + float(i) * 2.39996323;
        float r = sqrt((float(i) + 0.5) / float(N)) * screen;
        vec2 uv = clamp(texcoord + vec2(cos(a) / aspectRatio, sin(a)) * r, vec2(0.001), vec2(0.999));
        vec3 v = viewPosFromDepth(uv, texture2D(depthtex0, uv).r) - p;
        float l = length(v);
        occ += max(dot(n, v) / max(l, 0.001) - 0.08, 0.0) * (1.0 - smoothstep(radius, radius * 2.2, l));
    }
    return saturate(1.0 - occ / float(N) * 1.7);
}
#endif

#ifdef USE_VOLUME
/* march the view ray and ask the shadow map which bits of air see the light */
vec3 volumetricLight(vec3 dirW, float dist, vec3 sunD, float skyLight) {
    bool moonUp = sunD.y < -0.05;
    vec3 L = moonUp ? moonDirW() : sunD;
    float vis = smoothstep(0.0, 0.12, L.y) * (1.0 - rainStrength * 0.85);
    if (vis <= 0.0) return vec3(0.0);
    float range = min(dist, shadowDistance);
    float stepL = range / float(VOL_SAMPLES);
    float jit = frameDither();
    float acc = 0.0;
    for (int i = 0; i < VOL_SAMPLES; i++) {
        float t = (float(i) + jit) * stepL;
        vec3 p = gbufferModelViewInverse[3].xyz + dirW * t;
        vec4 sp = shadowProjection * (shadowModelView * vec4(p, 1.0));
        sp.xy = distortShadow(sp.xy);
        vec3 sc = sp.xyz * 0.5 + 0.5;
        float lit = skyLight;
        if (sc.x > 0.0 && sc.x < 1.0 && sc.y > 0.0 && sc.y < 1.0 && sc.z < 1.0)
            lit = step(sc.z - 0.0006, textureLod(shadowtex1, sc.xy, 0.0).r);
        float height = exp(-max(p.y + cameraPosition.y - 64.0, 0.0) / 28.0);
        acc += lit * height * stepL;
    }
    float mu = dot(dirW, L);
    float g = 0.62;
    float phase = (1.0 - g * g) / pow(1.0 + g * g - 2.0 * g * mu, 1.5) * 0.34 + 0.025;
    float dawn = 1.0 + 1.8 * twilightFactor(sunD.y);
    float amount = 1.0 - exp(-acc * 0.0030 * MIST * dawn);
    vec3 tint = moonUp ? vec3(0.07, 0.10, 0.22) : sunColorAt(sunD.y) * 1.25;
    #if GOLDEN_LIGHT > 0
    tint *= mix(vec3(1.0), vec3(1.20, 1.04, 0.72), float(GOLDEN_LIGHT) * 0.5);
    amount *= 1.0 + 0.30 * float(GOLDEN_LIGHT);
#endif
    return tint * amount * phase * vis * GODRAY_STRENGTH;
}
#endif

#if PARTICLES > 0 || FIREFLIES == 1
/* small glowing or falling specks living in a grid of world cells along the view ray */
vec3 specks(vec3 dirW, float dist, float kind, float size, float fall) {
    vec3 cam = mod(cameraPosition, 768.0);
    vec3 sum = vec3(0.0);
    vec3 drift = vec3(sin(frameTimeCounter * 0.3) * 0.6, frameTimeCounter * fall, cos(frameTimeCounter * 0.23) * 0.6);
    float reach = min(dist, 22.0);
    for (int i = 0; i < 18; i++) {
        float t = 1.2 + float(i) * 1.2 + frameDither() * 1.2;
        if (t > reach + 1.0) break;
        vec3 cell = floor((cam + dirW * t + drift) / 2.4);
        float h = hash13(cell + kind * 31.0);
        if (h < 0.55) continue;
        vec3 jit = vec3(hash13(cell + 1.7), hash13(cell + 5.3), hash13(cell + 9.1));
        vec3 c = (cell + 0.25 + 0.5 * jit) * 2.4 - drift;
        c += 0.35 * vec3(sin(frameTimeCounter * 1.1 + h * 40.0), sin(frameTimeCounter * 0.8 + h * 71.0),
                         cos(frameTimeCounter * 0.9 + h * 23.0));
        vec3 v = c - cam;
        float along = dot(v, dirW);
        if (along < 0.8 || along > dist) continue;
        float off = length(v - dirW * along);
        float glow = smoothstep(size, size * 0.25, off);
        float twinkle = (kind < 0.5) ? smoothstep(-0.2, 0.8, sin(frameTimeCounter * 2.2 + h * 90.0)) : 1.0;
        sum += vec3(glow * twinkle * (1.0 - along / 24.0));
    }
    return min(sum, vec3(1.0));
}
#endif

void main() {
    vec3 color = texture2D(colortex0, texcoord).rgb;
    float depth = texture2D(depthtex0, texcoord).r;
    vec3 vp = viewPosFromDepth(texcoord, depth);
    bool isSky = depth >= 1.0;
#ifdef VOXY
    float lodDepth = min(texture2D(vxDepthTexOpaque, texcoord).r, texture2D(vxDepthTexTrans, texcoord).r);
    if (isSky && lodDepth < 1.0) {
        vec4 lv = vxProjInv * vec4(vec3(texcoord, lodDepth) * 2.0 - 1.0, 1.0);
        vp = lv.xyz / lv.w;
        isSky = false;
    }
#endif
    float dist = max(length(vp), 0.001);
    vec3 dirW = mat3(gbufferModelViewInverse) * (vp / dist);
#if defined(DIM_NETHER) && NETHER_HEAT == 1
    /* rising hot air bends what is further away */
    float hot = smoothstep(6.0, 40.0, dist) * step(0.56, depth) * 0.0045;
    vec2 wob = vec2(vnoise2(texcoord * vec2(18.0, 11.0) - vec2(0.0, frameTimeCounter * 2.2)),
                    vnoise2(texcoord * vec2(13.0, 17.0) - vec2(4.0, frameTimeCounter * 1.7))) - 0.5;
    color = texture2D(colortex0, clamp(texcoord + wob * hot, vec2(0.001), vec2(0.999))).rgb;
#endif

    float skyLight = saturate(float(eyeBrightnessSmooth.y) / 200.0);

#if defined(DIM_END)
    vec3 fogCol = vec3(0.045, 0.025, 0.085);
  #ifdef VOXY
    float haze = 1.0 - exp(-dist * 0.0008 * FOG_DENSITY);
  #else
    float haze = 1.0 - exp(-dist * 0.0025 * FOG_DENSITY);
  #endif
#elif defined(DIM_NETHER)
    vec3 fogCol = toLinear(fogColor);
  #ifdef VOXY
    float haze = 1.0 - exp(-dist * 0.006 * FOG_DENSITY);
  #else
    float haze = 1.0 - exp(-dist * 0.018 * FOG_DENSITY);
  #endif
#else
    vec3 sunD = sunDirW();
    vec3 fogCol = skyFog(dirW, sunD) * (0.04 + 0.96 * skyLight);
  #ifdef VOXY
    float haze = 1.0 - exp(-dist * 0.0008 * FOG_DENSITY);
  #else
    float haze = 1.0 - exp(-dist * 0.0030 * FOG_DENSITY);
  #endif
    haze = mix(haze, 1.0 - exp(-dist * 0.012), rainStrength * 0.8);
#endif

#if AO > 0
    /* opaque surfaces only: not the hand, water or glass */
    if (!isSky && depth > 0.56 && texture2D(depthtex1, texcoord).r <= depth + 0.000001) {
        float ao = ambientOcclusion(viewPosFromDepth(texcoord, depth), dist);
        ao = mix(ao, 1.0, saturate(luma(color) - 0.8));          /* light sources stay bright */
        color *= mix(ao, 1.0, smoothstep(48.0, 96.0, dist));
    }
#endif

#if BOUNCE_LIGHT == 1
    if (!isSky && depth > 0.56) {
        vec3 b = bounceLight(viewPosFromDepth(texcoord, depth), dist);
        /* the surface's own hue stands in for its albedo */
        vec3 hue = color / max(max(color.r, max(color.g, color.b)), 0.02);
        color += b * hue * 0.9 * (1.0 - smoothstep(30.0, 60.0, dist));
    }
#endif
#if AERIAL == 1 && !defined(DIM_END) && !defined(DIM_NETHER)
    if (!isSky && isEyeInWater == 0) {
        vec3 air = skyFog(dirW, sunD) * skyLight;
        vec3 ext = vec3(1.0) - exp(-max(dist - 12.0, 0.0) * vec3(0.0007, 0.0014, 0.0030));
        color = mix(color, air, ext);
        vec3 wpos = dirW * dist + cameraPosition;
        float dawn = twilightFactor(sunD.y - 0.08);
        float low = exp(-max(wpos.y - 64.0, 0.0) / 5.0);
        float patchy = 0.5 + vnoise2((wpos.xz + vec2(frameTimeCounter * 0.6, 0.0)) * 0.07);
        float mist = (1.0 - exp(-max(dist - 6.0, 0.0) * 0.016 * dawn * MIST)) * low * patchy;
        color = mix(color, air * 1.1 + 0.015, saturate(mist) * 0.75);
    }
#endif

    if (!isSky) {
        if (isEyeInWater == 0) {
#ifdef VOXY
            float border = 0.0;    /* terrain continues past the render distance */
#else
            float fe = (fogEnd > 8.0) ? fogEnd : far * 0.5;
            float border = smoothstep(fe * 0.70, fe * 0.98, dist);
#endif
            float f = 1.0 - (1.0 - haze) * (1.0 - border);
            color = mix(color, fogCol, f);
        }
    }

#if defined(DIM_NETHER)
    if (isEyeInWater == 0) {
        float breathe = 0.80 + 0.20 * sin(frameTimeCounter * 0.8 + dirW.x * 3.0) * sin(frameTimeCounter * 0.53 + dirW.z * 4.0);
        float low = pow(1.0 - saturate(dirW.y * 0.5 + 0.5), 2.0);
        color += vec3(0.16, 0.035, 0.004) * low * breathe * smoothstep(8.0, 60.0, dist);
  #if NETHER_EMBERS == 1
        float az = atan(dirW.z, dirW.x + 1.0e-6) / TAU;
        for (int i = 0; i < 2; i++) {
            float fi = float(i);
            float n = 34.0 + 22.0 * fi;
            vec2 q = vec2(az * n, dirW.y * n / TAU - frameTimeCounter * (0.55 + 0.30 * fi));
            q.x += 0.35 * sin(q.y * 1.7 + frameTimeCounter + fi * 3.0);
            vec2 cell = floor(q);
            cell.x = mod(cell.x, n);
            float h = hash12(cell + fi * 31.0);
            if (h > 0.90 && dist > 3.0 + 6.0 * fi) {
                float m = smoothstep(0.14, 0.0, length(fract(q) - 0.5));
                color += vec3(1.0, 0.36, 0.05) * m * (1.6 + sin(frameTimeCounter * 7.0 + h * 90.0)) * (1.2 - 0.4 * fi);
            }
        }
  #endif
    }
#endif

    if (isEyeInWater == 1) {
        float wd = isSky ? 90.0 : dist;
        float k = 1.0 - exp(-wd * 0.045);
        vec3 deep = vec3(0.010, 0.090, 0.130) * (0.15 + 0.85 * skyLight);
#if !defined(DIM_END) && !defined(DIM_NETHER)
        deep *= 0.15 + 0.85 * dayFactor(sunD.y);
#endif
        color = mix(color * vec3(0.55, 0.85, 0.95), deep, k);
    } else if (isEyeInWater >= 2) {
        float k = smoothstep(0.0, max(fogEnd, 2.0), isSky ? 1000.0 : dist);
        color = mix(color, toLinear(fogColor), k);
    }

#ifdef USE_VOLUME
    if (isEyeInWater == 0 && depth > 0.56) color += volumetricLight(dirW, dist, sunD, skyLight);
#endif

#if FIREFLIES == 1 && !defined(DIM_END) && !defined(DIM_NETHER)
    if (isEyeInWater == 0 && rainStrength < 0.5) {
        float dusk = 1.0 - smoothstep(-0.02, 0.22, sunD.y);
        if (dusk > 0.0) color += vec3(1.6, 2.2, 0.45) * specks(dirW, dist, 0.0, 0.07, 0.0).r * dusk * skyLight;
    }
#endif
#if PARTICLES == 1
    if (isEyeInWater == 0) color = mix(color, vec3(0.95, 0.45, 0.60), specks(dirW, dist, 1.0, 0.085, 0.7).r);
#elif PARTICLES == 2
    if (isEyeInWater == 0) color = mix(color, vec3(0.85, 0.90, 1.0), specks(dirW, dist, 2.0, 0.065, 1.1).r);
#elif PARTICLES == 3
    if (isEyeInWater == 0) color += vec3(4.0, 1.1, 0.15) * specks(dirW, dist, 3.0, 0.045, -0.8).r;
#endif

/* screen-space rays are the cheap stand-in when volumetric light is off */
#if GODRAYS == 1 && !defined(USE_VOLUME) && !defined(DIM_END) && !defined(DIM_NETHER)
    if (isEyeInWater == 0) {
        bool moonUp = sunD.y < -0.05;
        float vis = smoothstep(0.0, 0.15, moonUp ? moonDirW().y : sunD.y) * (1.0 - rainStrength);
        vec4 sc = gbufferProjection * vec4(moonUp ? moonPosition : sunPosition, 1.0);
        if (sc.w > 0.0 && vis > 0.0) {
            vec2 suv = sc.xy / sc.w * 0.5 + 0.5;
            vec2 delta = (suv - texcoord) / float(GODRAY_SAMPLES);
            vec2 p = texcoord + delta * ign(gl_FragCoord.xy);
            float acc = 0.0;
            for (int i = 0; i < GODRAY_SAMPLES; i++) {
                p += delta;
                acc += step(0.9999, texture2D(depthtex0, clamp(p, vec2(0.001), vec2(0.999))).r);
            }
            acc /= float(GODRAY_SAMPLES);
            float fall = sq(saturate(1.0 - length((suv - texcoord) * vec2(aspectRatio, 1.0)) * 0.6));
            vec3 rayCol = moonUp ? vec3(0.08, 0.12, 0.28) : sunColorAt(sunD.y);
            color += rayCol * acc * fall * vis * 0.25 * GODRAY_STRENGTH;
        }
    }
#endif

#if LENS_FLARE == 1 && !defined(DIM_END) && !defined(DIM_NETHER)
    if (isEyeInWater == 0) {
        bool night = sunD.y < -0.05;
        vec3 lp = night ? moonPosition : sunPosition;
        vec4 lc = gbufferProjection * vec4(lp, 1.0);
        if (lp.z < 0.0 && lc.w > 0.0) {
            vec2 s = lc.xy / lc.w * 0.5 + 0.5;
            float edge = 1.0 - smoothstep(0.75, 1.15, length(s * 2.0 - 1.0));
            float up = smoothstep(0.0, 0.10, night ? moonDirW().y : sunD.y);
            float power = edge * up * (1.0 - rainStrength);
            if (power > 0.001) {
                float open = 0.0;      /* hidden behind blocks = no flare */
                for (int i = 0; i < 5; i++) {
                    vec2 off = (i == 0) ? vec2(0.0) : vec2((i < 3) ? 0.012 : -0.012, (i == 1 || i == 3) ? 0.02 : -0.02);
                    open += step(1.0, texture2D(depthtex0, clamp(s + off, vec2(0.001), vec2(0.999))).r);
                }
                power *= open / 5.0;
                vec2 asp = vec2(aspectRatio, 1.0);
                vec2 rel = (texcoord - s) * asp;
                vec2 axis = vec2(0.5) - s;
                vec3 flare = vec3(1.0, 0.80, 0.55) * exp(-abs(rel.y) * 120.0) * exp(-abs(rel.x) * 3.5) * 0.30;
                for (int i = 0; i < 4; i++) {
                    float fi = float(i);
                    float k = 0.55 + fi * 0.42;
                    float r = 0.030 + 0.022 * mod(fi * 2.0, 3.0);
                    float d = length((texcoord - (s + axis * k)) * asp);
                    vec3 tint = (i == 0) ? vec3(1.0, 0.55, 0.25) : ((i == 1) ? vec3(0.35, 0.80, 0.55)
                              : ((i == 2) ? vec3(0.45, 0.50, 1.00) : vec3(0.85, 0.40, 0.90)));
                    flare += tint * smoothstep(r, r * 0.6, d) * 0.07;
                }
                float ring = length((texcoord - (s + axis * 2.0)) * asp);
                flare += vec3(0.40, 0.55, 1.0) * exp(-sq((ring - 0.30) / 0.012)) * 0.06;
                if (night) flare = vec3(luma(flare)) * vec3(0.45, 0.60, 1.0) * 0.6;
                color += flare * power * LENS_FLARE_STRENGTH;
            }
        }
    }
#endif

#if SNOWFALL > 0 && !defined(DIM_END) && !defined(DIM_NETHER)
    if (isEyeInWater == 0) {
        float outside = smoothstep(150.0, 230.0, float(eyeBrightnessSmooth.y));
        if (outside > 0.0) {
            float flake = snowfall(dirW, (isSky || depth < 0.56) ? 1000.0 : dist);
            if (depth < 0.56) flake = 0.0;      /* never over the hand */
            vec3 tint = mix(vec3(0.16, 0.21, 0.36), vec3(0.90, 0.93, 1.0), dayFactor(sunD.y));
            color = mix(color, tint, flake * outside * 0.9);
        }
    }
#endif

    FRAG_OUT = vec4(color, 1.0);
}
