/*
 * Celestia v2 - lib/nightsky.glsl
 * Overworld night sky ported from Celestia Mobile 1.21.11: stars, Milky Way,
 * aurora, comets and meteor showers. Colours inside are display-space; the
 * result is converted to linear at the end.
 */
#ifndef CELESTIA_NIGHTSKY_GLSL
#define CELESTIA_NIGHTSKY_GLSL

uniform int worldDay;
uniform int moonPhase;

#define SKY_GLOW 1.0
#define STAR_TWINKLE
#if SKY_QUALITY == 2
  #define STAR_QUALITY 2
#else
  #define STAR_QUALITY 1
#endif
#define AURORA_QUALITY (SKY_QUALITY + 1)

float cmYaw = 0.0;   /* per-night aurora direction */
float cmCheap = 0.0; /* 1 in water reflections: skips the costly extras */

#if SKY_QUALITY == 0
  #define AUR_STEPS 8
#elif SKY_QUALITY == 1
  #define AUR_STEPS 12
#else
  #define AUR_STEPS 18
#endif

/* Screen colour -> scene light: undoes final.fsh's contrast and default filmic
 * curve, which would otherwise crush the dark gradient to black. */
vec3 cmToScene(vec3 c) {
    c = clamp((c - 0.5) / CONTRAST + 0.5, vec3(0.0), vec3(0.92));
#if TONEMAP == 0
    vec3 qa = 6.2 * (1.0 - c);
    vec3 qb = 0.5 - 1.7 * c;
    return (-qb + sqrt(qb * qb + 0.24 * qa * c)) / (2.0 * qa) + 0.004;
#else
    return toLinear(c);
#endif
}

vec3 cmNightGradient(vec3 d) {
    float inv = 1.0 - saturate(d.y);
    float t = inv * inv * inv * inv * inv;
    return mix(vec3(0.012, 0.026, 0.080), vec3(0.035, 0.070, 0.165), t);
}

// FRAGMENT: stars, comets, aurora. All procedural, no textures, no raymarching.

// One layer of stars. The view direction is scaled onto a 3D grid; every cell may hold
// one star at a random position. Cell-to-sphere distance varies, which gives natural
// size and brightness variety for free.
vec3 cmStarLayer(vec3 p, float N, float prob, float rMin, float rMax, float gain, float t) {
    vec3 q = p * N;
    vec3 c = floor(q);
    vec3 f = q - c;
    float on = step(1.0 - prob, hash13(c + vec3(11.7, 3.3, 5.1)));
    if (on < 0.5) return vec3(0.0);
    vec3 r = hash33(c);
    vec3 sp = 0.30 + 0.40 * r;
    float rb = fract(r.x * 7.31 + r.y * 3.17);
    float rad = mix(rMin, rMax, rb * rb);
    float dd = length(f - sp);
    float s = clamp(1.0 - dd / rad, 0.0, 1.0);
    s *= s;
    float halo = clamp(1.0 - dd * 3.6, 0.0, 1.0);     // soft glow, mostly on the bright stars
    halo = halo * halo * halo * rb * rb;
    s += halo * (0.6 * SKY_GLOW);
    float bright = gain * (0.30 + 1.30 * rb * rb * rb);
#ifdef STAR_TWINKLE
    float tw = 0.80 + 0.20 * sin(t * (1.4 + 2.6 * r.z) + r.y * 40.0);
#else
    float tw = 1.0;
#endif
    vec3 sc = mix(vec3(1.0, 0.86, 0.70), vec3(0.72, 0.82, 1.0), fract(r.z * 5.7 + r.x * 2.3));
    return sc * (s * bright * tw);
}

vec3 cmStarField(vec3 p, float t) {
    vec3 s = cmStarLayer(p, 52.0, min(0.60 * STAR_DENSITY, 0.95), 0.08, 0.19, 0.85, t);
    // a few big, bright, glowing stars (the glow comes from the halo term in cmStarLayer)
    s += cmStarLayer(p.zyx, 22.0, min(0.10 * STAR_DENSITY, 0.5), 0.05, 0.09, 2.4, t);
#if STAR_QUALITY >= 2
    s += cmStarLayer(p.zxy, 95.0, min(0.50 * STAR_DENSITY, 0.95), 0.08, 0.17, 0.55, t);
#endif
    return s;
}

// Milky Way: a wide, slowly flowing band. Cool blue-lavender arms, a pale-gold core that gently
// breathes, one continuous soft dust lane, fine grain and a dense twinkling speckle of tiny stars.
// Turns with the other stars. Only evaluated inside the band.
vec3 cmMilkyWay(vec3 p, float t) {
    const vec3 bn = vec3(0.30305, 0.80812, 0.50508);
    float a = dot(p, bn);
    float wide = exp(-a * a * 6.0);
    if (wide < 0.04) return vec3(0.0);
    float cu = dot(p, vec3(-0.8576, 0.0, 0.5145));
    vec2 uv = vec2(cu, dot(p, vec3(0.41578, -0.58907, 0.69304)));

    float core = exp(-(1.0 - cu) * 2.2);                       // bright bulge on one side
    float pulse = 0.93 + 0.07 * sin(t * 0.35 + cu * 2.0);      // slow breathing
    float wob = (vnoise2(vec2(cu * 2.0 + 1.3, 4.0 + t * 0.015)) - 0.5) * 0.14;   // band slowly meanders
    float b = a - wob;
    float band = exp(-b * b * (40.0 - 22.0 * core));

    // dust clouds drift in opposite directions at two scales -> the band slowly flows
    vec2 fl = vec2(t * 0.006, t * 0.002);
    float cloud = vnoise2(uv * 6.0 + fl) * 0.40 + vnoise2(uv * 15.0 + 5.3 - fl * 1.6) * 0.30;
#if STAR_QUALITY >= 2
    cloud += vnoise2(uv * 37.0 + 9.1 + fl * 2.5) * 0.30;
#else
    cloud += 0.15;
#endif
    float grain = 0.75 + 0.5 * vnoise2(uv * 70.0 + 3.3);        // fine texture: reads as dust/stars, not mud
    // one continuous, softly varying dust lane along the middle (no broken dashes)
    float lane = exp(-(b - 0.012) * (b - 0.012) * 380.0) * (0.30 + 0.55 * vnoise2(vec2(cu * 5.0 + t * 0.01, 1.7)));
    float dens = band * (0.30 + 1.2 * cloud) * grain * (1.0 - 0.7 * lane) + wide * 0.08;

    vec3 col = mix(vec3(0.60, 0.68, 1.0), vec3(0.85, 0.72, 1.0), smoothstep(0.15, 0.70, band));
    col = mix(col, vec3(1.0, 0.62, 0.90), smoothstep(0.55, 0.85, cloud) * 0.30 * band);
    col = mix(col, vec3(1.0, 0.90, 0.78), clamp(core * 1.1, 0.0, 1.0) * smoothstep(0.3, 0.9, band) * 0.75);
    vec3 res = col * (dens * (0.40 + 1.5 * core) * 0.26 * pulse);
    // dense faint speckle inside the band (twinkles through cmStarLayer)
    float sp = 1.0 - 0.5 * lane;
    res += cmStarLayer(p.yzx, 130.0, 0.70 * band, 0.07, 0.14, 0.75, t) * sp;
    res += cmStarLayer(p.zxy, 210.0, 0.45 * band, 0.07, 0.12, 0.60, t) * sp;
    return res;
}

// Shooting star / comet: soft tapered trail between tail and head plus a glowing head.
// Big comets also get a warm curved dust tail. tc = tint code (see skybasic_vars.glsl).
vec3 cometColor(vec3 d, vec3 hd, vec3 tl, float big, float tc, vec3 dustEnd, float t) {
    if (dot(d, hd) < 0.75) return vec3(0.0);   /* early out: far from this streak */
    vec3 tint = (tc > 1.5) ? vec3(0.78, 1.12, 0.92) : mix(vec3(0.88, 0.96, 1.08), vec3(1.08, 1.0, 0.88), tc);
    vec3 seg = hd - tl;
    float l2 = max(dot(seg, seg), 1e-7);
    vec3 dp = d - tl;
    float h = clamp(dot(dp, seg) / l2, 0.0, 1.0);
    vec3 q = dp - seg * h;
    float d2 = dot(q, q);

    float w = mix(0.0016, 0.0030 * COMET_SIZE, big) * (0.35 + 0.65 * h);
    float w2 = w * w;
    float core = exp(-d2 / w2) * h * h;
    float wide = exp(-d2 / (w2 * 14.0)) * h * 0.30;

    vec3 e = d - hd;
    float e2 = dot(e, e);
    float r1 = mix(0.0045, 0.0070 * COMET_SIZE, big);
    float flick = 0.93 + 0.07 * sin(t * 37.0);
    float head = exp(-e2 / (r1 * r1)) * flick;
    float halo = exp(-e2 / (0.0004 + 0.0004 * big)) * 0.35 + exp(-e2 / 0.004) * (0.10 * SKY_GLOW);

    vec3 trailCol = mix(mix(vec3(0.60, 0.78, 1.0), vec3(1.0, 0.97, 0.92), h * h),
                        mix(vec3(0.40, 0.85, 1.0), vec3(1.0, 0.95, 0.80), h * h), big) * tint;
    vec3 headCol = mix(vec3(1.0, 0.97, 0.92), vec3(0.80, 1.0, 1.0), big) * tint;
    vec3 res = trailCol * (core * 1.2 + wide) + headCol * (head * 1.8 + halo);

    if (big > 0.5) {
        vec3 seg2 = hd - dustEnd;
        float m2 = max(dot(seg2, seg2), 1e-7);
        vec3 dq = d - dustEnd;
        float h2 = clamp(dot(dq, seg2) / m2, 0.0, 1.0);
        vec3 qq = dq - seg2 * h2;
        float w3 = 0.0065 * (0.25 + 0.75 * h2);
        res += vec3(1.0, 0.80, 0.52) * (exp(-dot(qq, qq) / (w3 * w3)) * h2 * h2 * 0.30);
    }
    return res;
}

// Aurora: a few vertical "curtains" along wavy lines in the northern sky. Each ray
// hits a curtain through a short fixed-point solve (3 iterations) - no marching.
float curtainWave(float x, float ph, float t) {
    return 0.30 * sin(x * 0.70 + t * 0.060 + ph) + 0.14 * sin(x * 1.90 - t * 0.085 + ph * 2.3);
}

// 3D curtains: horizontal slices through a tall layer, so the folds have real
// height and parallax. Green hem, teal body, violet crown.
vec3 auroraColor(vec3 d, float t) {
    float vis = smoothstep(0.06, 0.30, d.y);
    if (vis <= 0.0) return vec3(0.0);
    float purple = 0.30 + 0.70 * hash11(cmYaw * 91.7 + 3.0);
    float jitter = hash13(d * 917.0);          /* hides the slicing */
    float inv = 1.0 / (d.y + 0.18);
    vec3 acc = vec3(0.0);
    for (int k = 0; k < AUR_STEPS; k++) {
        float h = (float(k) + jitter) / float(AUR_STEPS);
        vec2 q = d.xz * ((0.85 + h * 0.9) * inv);
        float a = q.y - curtainWave(q.x * 1.4, 0.0, t);
        float b = q.y - 0.80 - curtainWave(q.x * 1.1, 2.4, t * 1.3);
        float band = exp(-a * a * 55.0) + 0.65 * exp(-b * b * 70.0);
        if (band < 0.02) continue;
        float rays = vnoise2(vec2(q.x * 11.0 + sin(q.y * 3.0 + t * 0.2), t * 0.25));
        vec3 col = mix(vec3(0.12, 1.00, 0.48), vec3(0.10, 0.70, 0.90), saturate(h * 2.0));
        col = mix(col, vec3(0.55, 0.22, 0.95), saturate(h * 2.0 - 0.8) * purple);
        float fall = smoothstep(0.0, 0.08, h) * (1.0 - h) * (1.0 - h);
        acc += col * (band * (0.20 + 0.80 * rays * rays) * fall);
    }
    acc *= vis * (6.0 / float(AUR_STEPS));
    return acc / (1.0 + acc);
}

// Andromeda: a small, tilted, slowly turning spiral. Much fainter and smaller
// than the Milky Way.
vec3 cmAndromeda(vec3 p, float t) {
    const vec3 ad = vec3(-0.7473, -0.2491, -0.6160);
    float c = dot(p, ad);
    if (c < 0.96) return vec3(0.0);
    vec3 a1 = normalize(cross(ad, vec3(0.0, 1.0, 0.0)));
    vec3 a2 = cross(ad, a1);
    vec2 g = vec2(dot(p, a1), dot(p, a2)) / c;
    g = vec2(g.x * 0.82 + g.y * 0.57, g.y * 0.82 - g.x * 0.57);
    vec2 e = vec2(g.x, g.y * 2.7);
    float r = length(e) / 0.17;
    float ang = atan(e.y, e.x + 1.0e-6);
    float arms = 0.5 + 0.5 * sin(2.0 * ang + r * 10.0 - t * 0.12);
    float grain = 0.65 + 0.70 * vnoise2(e * 190.0);
    float disk = exp(-r * r * 2.6) * (0.30 + 0.70 * arms) * grain;
    float core = exp(-r * r * 38.0);
    vec3 col = vec3(0.56, 0.66, 1.0) * disk * 0.42 + vec3(1.0, 0.88, 0.70) * core * 0.60;
    return col * (ANDROMEDA_OPACITY * 1.25);
}

// One randomised event stream. Time is cut into slots; each slot has a chance to hold one
// event at a random moment, position and direction. useRad = 1 makes every event fly away
// from one radiant point (meteor shower look).
void cometEvent(float t, float SLOT, float prob, float seed, float bigThr, vec2 durR,
                float useRad, vec3 radiant,
                out vec4 head, out vec4 tail, out vec3 dust, out float tint) {
    float slot = floor(t / SLOT);
    float lt = t - slot * SLOT;
    vec3 r  = hash33(vec3(slot, 3.7 + seed, 9.1));
    vec3 r2 = hash33(vec3(slot, 17.3 + seed, 5.9));
    vec3 r3 = hash33(vec3(slot, 29.1 + seed, 2.2));
    vec3 r4 = hash33(vec3(slot, 41.7 + seed, 6.3));

    float on  = step(r.x, prob);
    float big = step(bigThr, r.y);                       // slow long-tailed comet
    float dur = mix(mix(durR.x, durR.y, r2.x), mix(5.0, 7.0, r2.x), big);
    float start = r2.y * max(SLOT - dur - 0.5, 0.0);
    float u = (lt - start) / dur;
    float ev = on * step(0.0, u) * step(u, 1.0);

    float az = r.z * 6.2831853;
    float el = mix(0.22, 1.20, r2.z);
    vec3 p0 = vec3(cos(el) * cos(az), sin(el), cos(el) * sin(az));
    vec3 tgR = r3 * 2.0 - 1.0;
    tgR -= p0 * dot(tgR, p0);
    tgR = normalize(tgR + vec3(1e-4));
    vec3 tgS = p0 - radiant;
    tgS -= p0 * dot(tgS, p0);
    tgS = normalize(tgS + vec3(1e-4));
    vec3 tg = normalize(mix(tgR, tgS, useRad));

    float span = mix(0.75, 0.55, big);
    float trail = mix(0.38, 0.30, big);
    float th = clamp(u, 0.0, 1.0) * span;
    float th2 = max(th - trail, 0.0);
    vec3 h3 = p0 * cos(th) + tg * sin(th);
    vec3 t3 = p0 * cos(th2) + tg * sin(th2);
    float env = smoothstep(0.0, 0.12, u) * (1.0 - smoothstep(0.75, 1.0, u));

    // Curved dust tail for big comets: swings sideways off the straight ion tail.
    vec3 side = normalize(cross(h3, t3 - h3) + vec3(1e-5));
    dust = normalize(t3 + side * 0.11);

    // Colour code: mostly white-blue to warm white, a few green comets.
    tint = (r4.y > 0.88) ? 2.0 : r4.x;

    head = vec4(h3, ev * env);
    tail = vec4(t3, big);
}


/* Linear-light amount to ADD on top of the night gradient. */
vec3 cmNightExtras(vec3 d, vec3 sunD, vec3 moonD) {
#if !defined(STARS) && !defined(MILKY_WAY) && !defined(ANDROMEDA) && !defined(AURORA) && !defined(SHOOTING_STARS) && !defined(COMETS)
    return vec3(0.0);
#endif
    if (d.y <= -0.30) return vec3(0.0);
    float t = frameTimeCounter;
    float wd = float(worldDay);
    float above = smoothstep(-0.30, 0.08, d.y);
    vec3 add = vec3(0.0);

    vec2 sxy = sunD.xy;
    float l = length(sxy);
    sxy = (l > 1.0e-4) ? sxy / l : vec2(1.0, 0.0);
    vec3 p = vec3(d.x * sxy.x + d.y * sxy.y, d.y * sxy.x - d.x * sxy.y, d.z);
    float moonB = abs(4.0 - float(moonPhase)) * 0.25;
    float moonVis = smoothstep(-0.05, 0.10, moonD.y) * (0.25 + 0.75 * moonB);
    float dim = 1.0 - 0.85 * pow(max(dot(d, moonD), 0.0), 16.0) * moonVis;
#ifdef STARS
    add += cmStarField(p, t) * dim * STAR_BRIGHTNESS;
#endif
#ifdef MILKY_WAY
    if (cmCheap < 0.5 || SKY_QUALITY == 2) add += cmMilkyWay(p, t) * dim;
#endif
#ifdef ANDROMEDA
    if (cmCheap < 0.5) add += cmAndromeda(p, t) * dim;
#endif

#ifdef AURORA
    if (cmCheap < 0.5 && d.y > 0.06) {
        float perNight = 0.55 + 0.45 * hash11(wd * 1.37 + 4.2);
        float s1 = 0.5 + 0.5 * sin(t * 0.031 + wd * 2.1);
        float s2 = 0.5 + 0.5 * sin(t * 0.073 + 1.7);
        cmYaw = (hash11(wd * 2.71 + 1.3) - 0.5) * 0.8;
        float ca = cos(cmYaw);
        float sa = sin(cmYaw);
        vec3 da = vec3(ca * d.x - sa * d.z, d.y, sa * d.x + ca * d.z);
        add += auroraColor(da, t) * (AURORA_STRENGTH * perNight * mix(0.40, 1.0, s1 * 0.6 + s2 * 0.4));
    }
#endif

    vec4 h;
    vec4 tl;
    vec3 du;
    float tn;
#ifdef SHOOTING_STARS
    if (cmCheap < 0.5) {
  #if METEOR_RATE == 1
        float slotLen = 6.0;
        float chance = 0.55;
  #elif METEOR_RATE == 2
        float slotLen = 2.8;
        float chance = 0.65;
  #else
        float slotLen = 1.5;
        float chance = 0.80;
  #endif
        /* about one night in five is a shower from a single radiant */
        float shower = step(0.80, hash11(wd * 0.83 + 9.1));
        vec3 rr = hash33(vec3(wd, 7.7, 1.3));
        float raz = rr.x * 6.2831853;
        float rel = 0.45 + 0.7 * rr.y;
        vec3 radiant = vec3(cos(rel) * cos(raz), sin(rel), cos(rel) * sin(raz));
        cometEvent(t, slotLen, chance, 50.0, 2.0, vec2(0.5, 1.1), shower, radiant, h, tl, du, tn);
        if (h.w > 0.002) add += cometColor(d, h.xyz, tl.xyz, 0.0, tn, tl.xyz, t) * (h.w * METEOR_BRIGHTNESS);
    }
#endif
#ifdef COMETS
    if (cmCheap < 0.5) {
  #if COMET_RATE == 1
        float cslot = 90.0;
  #elif COMET_RATE == 2
        float cslot = 45.0;
  #else
        float cslot = 22.0;
  #endif
        cometEvent(t, cslot, 0.55, 0.0, -1.0, vec2(5.0, 7.0), 0.0, vec3(0.0, 1.0, 0.0), h, tl, du, tn);
        if (h.w > 0.002) add += cometColor(d, h.xyz, tl.xyz, 1.0, tn, du, t) * h.w;
    }
#endif

    vec3 g = cmNightGradient(d);
    return max(cmToScene(g + add * above) - cmToScene(g), vec3(0.0));
}

#endif
