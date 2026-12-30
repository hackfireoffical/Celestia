/*
 * Celestia v2 — lib/atmos.glsl
 * Purpose : the Overworld atmosphere. Sun/moon vectors, light colours, the day and
 *           night sky gradients, stars, Milky Way, aurora, shooting stars, clouds
 *           and the full sky renderer used by the composite pass.
 *           Everything is a pure function of a world-space direction.
 */
#ifndef CELESTIA_ATMOS_GLSL
#define CELESTIA_ATMOS_GLSL

vec3 sunDirW()  { return normalize(mat3(gbufferModelViewInverse) * sunPosition); }
vec3 moonDirW() { return normalize(mat3(gbufferModelViewInverse) * moonPosition); }

/* 0 at night, 1 in full day; the ramp straddles the horizon so dusk blends. */
float dayFactor(float sunH)      { return smoothstep(-0.14, 0.14, sunH); }
/* peaks when the sun is on the horizon */
float twilightFactor(float sunH) { return exp(-sq((sunH - 0.02) / 0.20)); }
/* 1 at deep night */
float nightFactor(float sunH)    { return 1.0 - smoothstep(-0.30, -0.06, sunH); }

vec3 sunColorAt(float sunH) {
#if REAL_SKY == 1
    /* sunlight that survives the path through the air */
    return exp(-vec3(0.0525, 0.1225, 0.2975) * (0.50 / (max(sunH, 0.0) + 0.07)));
#endif
    return mix(vec3(1.0, 0.93, 0.82), vec3(1.0, 0.50, 0.20), twilightFactor(sunH));
}

#include "/lib/nightsky.glsl"

/* 0..1 lightning flash: random double pulses in a storm, or a live bolt */
float lightningFlash() {
#if LIGHTNING_FLASH == 1
    float t = frameTimeCounter / 4.0;
    float x = fract(t) * 4.0;
    float on = step(0.55, hash11(floor(t) * 7.13 + 2.0));
    float pulse = exp(-x * 9.0) + step(0.22, x) * exp(-(x - 0.22) * 7.0) * 0.7;
    return saturate(max(on * pulse * thunderStrength, step(0.5, lightningBoltPosition.w) * 0.8));
#else
    return 0.0;
#endif
}

/* ------------------------------------------------------------ light terms */
/* Direct light and hemispherical sky ambient for lit geometry. Colours are linear
 * HDR; the final stage tone-maps them. */
void computeLights(vec3 sunD, vec3 moonD, out vec3 sunL, out vec3 ambSky, out vec3 ambGround) {
    float sunH = sunD.y;
    float day = smoothstep(-0.15, 0.15, sunH);
    float tw = twilightFactor(sunH);

    float sunVis = smoothstep(-0.02, 0.12, sunH);
    float moonVis = smoothstep(-0.02, 0.12, moonD.y) * (1.0 - sunVis);
    vec3 sunL0 = sunColorAt(sunH) * 2.3 * sunVis;
    vec3 moonL0 = vec3(0.30, 0.42, 1.00) * 0.42 * moonVis * NIGHT_VISIBILITY;
    sunL = (sunL0 + moonL0) * SUN_STRENGTH;

#if REAL_SKY == 1
    sunL = (sunColorAt(sunH) * 3.1 * sunVis + moonL0) * SUN_STRENGTH;
#endif
    vec3 dayTop = vec3(0.30, 0.50, 1.00) * 0.80;
#if REAL_SKY == 1
    dayTop = vec3(0.34, 0.52, 0.86) * 0.68;
#endif
#if GOLDEN_LIGHT > 0
    {
        float g = float(GOLDEN_LIGHT) * 0.5;
        sunL = mix(sunL, sunL * vec3(1.40, 1.07, 0.64), g * sunVis);
    }
#endif
    vec3 twiTop = vec3(0.55, 0.38, 0.75) * 0.50;
    vec3 nightTop = vec3(0.08, 0.10, 0.30) * 0.60 * NIGHT_VISIBILITY;
    vec3 top = mix(nightTop, mix(dayTop, twiTop, tw * 0.6), day);
    vec3 bottom = mix(nightTop * 0.55, mix(vec3(0.36, 0.30, 0.22), vec3(0.40, 0.25, 0.20), tw) * 0.65, day);

    /* rain greys and dims everything */
    float r = rainStrength;
    sunL *= 1.0 - 0.85 * r;
    vec3 grey = vec3(luma(top));
    top = mix(top, grey * 0.9, r * 0.7);
    bottom = mix(bottom, vec3(luma(bottom)), r * 0.7);

    top *= 1.0 - 0.35 * thunderStrength;
#if GOLDEN_LIGHT > 0
    /* darker shade makes the lit patches glow */
    top *= 1.0 - 0.09 * float(GOLDEN_LIGHT);
    bottom *= vec3(1.0) + vec3(0.12, 0.08, 0.0) * float(GOLDEN_LIGHT);
#endif
    float fl = lightningFlash();
    ambSky = top * AMBIENT_STRENGTH + vec3(0.75, 0.82, 1.0) * fl * 1.4;
    ambGround = bottom * AMBIENT_STRENGTH + vec3(0.75, 0.82, 1.0) * fl * 0.5;
}

/* ------------------------------------------------------------- sky colour */
vec3 skyDayColor(vec3 d, vec3 sunD) {
    float up = saturate(d.y);
    float tw = twilightFactor(sunD.y);
#if REAL_SKY == 1
    {
        vec3 beta = vec3(0.038, 0.115, 0.340);
        float m = 1.0 / (up * 0.92 + 0.11);                 /* air thickness along the view */
        vec3 sunT = sunColorAt(sunD.y);
        vec3 sc = (vec3(1.0) - exp(-beta * m)) * exp(-beta * m * 0.16);
        float hz = pow(1.0 - up, 4.0);
        vec3 r = sc * mix(vec3(1.0), sunT, 0.35 + 0.65 * tw) * 1.25;
        r = mix(r, vec3(0.50, 0.66, 0.86) * sunT, hz * 0.40);
        float mu = max(dot(d, sunD), 0.0);
        r += sunT * (pow(mu, 8.0) * 0.16 + pow(mu, 90.0) * 0.45);
        r += vec3(1.0, 0.36, 0.10) * tw * mu * mu * pow(1.0 - up, 5.0) * 0.9;
        return mix(r, r * 0.45, saturate(-d.y * 2.0));
    }
#endif

    vec3 zenith  = mix(vec3(0.05, 0.21, 0.70), vec3(0.16, 0.14, 0.46), tw * 0.7);
    vec3 horizon = mix(vec3(0.48, 0.73, 0.92), vec3(0.98, 0.52, 0.36), tw);
    vec3 c = mix(zenith, horizon, pow(1.0 - up, 3.5));
    /* pale haze resting on the horizon */
    float low = sq(sq(1.0 - up));
    c = mix(c, vec3(0.72, 0.84, 0.95), sq(low) * 0.45 * (1.0 - tw));
    c = mix(c, horizon * 0.55, saturate(-d.y * 2.0));

    float cg = max(dot(d, sunD), 0.0);
    vec3 mieCol = mix(vec3(1.00, 0.85, 0.62), vec3(1.00, 0.45, 0.18), tw);
    c += mieCol * (pow(cg, 5.0) * 0.18 + pow(cg, 40.0) * 0.35) * (0.5 + 0.5 * tw);
    /* sunset belt on the sun's side of the horizon */
    c += vec3(1.0, 0.42, 0.18) * tw * cg * cg * pow(1.0 - up, 6.0) * 0.80;
    return c;
}

vec3 skyNightColor(vec3 d) {
    return cmToScene(cmNightGradient(d)) * NIGHT_VISIBILITY;
}

/* Sky gradient only: no stars, clouds or discs. Used for fog and reflections. */
vec3 skyBase(vec3 d, vec3 sunD) {
    float day = dayFactor(sunD.y);
    /* only work out the sky that is actually visible */
    vec3 c;
    if (day >= 1.0) c = skyDayColor(d, sunD);
    else if (day <= 0.0) c = skyNightColor(d);
    else c = mix(skyNightColor(d), skyDayColor(d, sunD), day);
    /* civil/nautical dusk: a violet-to-orange horizon glow that outlasts the sun */
    float dusk = smoothstep(-0.32, -0.05, sunD.y) * (1.0 - smoothstep(-0.05, 0.10, sunD.y));
    vec2 hd = normalize(d.xz + vec2(1.0e-4));
    vec2 hs = normalize(sunD.xz + vec2(1.0e-4));
    float side = 0.30 + 0.70 * pow(saturate(dot(hd, hs) * 0.5 + 0.5), 2.0);
    vec3 duskCol = mix(vec3(0.26, 0.09, 0.38), vec3(0.95, 0.38, 0.30), smoothstep(-0.22, 0.0, sunD.y));
    c += duskCol * dusk * side * pow(1.0 - saturate(d.y), 4.0) * smoothstep(-0.30, 0.02, d.y) * 0.85;
    /* below the horizon the night sky deepens instead of staying one flat band */
    c *= 1.0 - 0.55 * (1.0 - day) * smoothstep(0.0, 0.45, -d.y);
    float r = rainStrength;
    c = mix(c, vec3(luma(c) * 0.9 + 0.01) * vec3(0.85, 0.90, 1.00), r * 0.80);
    c *= 1.0 - r * (0.35 + 0.25 * thunderStrength);
    return c;
}

/* Colour that distant terrain fades into: the horizon band in the view direction. */
vec3 skyFog(vec3 d, vec3 sunD) {
    /* below the horizon use the exact sky colour, so the world edge has no seam */
    vec3 fd = normalize(vec3(d.x, d.y > 0.0 ? d.y * 0.25 : d.y, d.z));
    return skyBase(fd, sunD);
}

/* ------------------------------------------------------------------ stars */
vec3 starLayer(vec3 d, float scale, float density, float rad, float seed,
               float haloAmt, float pixAng) {
    vec3 p = d * scale + vec3(seed);
    vec3 ip = floor(p);
    vec3 fp = p - ip;
    float exist = step(1.0 - density * STAR_DENSITY, hash13(ip + vec3(7.7)));
    vec3 h = hash33(ip + vec3(3.3));
    vec3 center = vec3(0.25) + 0.5 * h;
    float dist = length(fp - center);
    float r = max(rad, pixAng * scale * 0.9);
    float halo = min(r * 4.0, 0.24);
    float core = smoothstep(r, 0.0, dist);
    float glow = haloAmt * sq(smoothstep(halo, 0.0, dist));
    float mag = pow(hash13(ip + vec3(1.9)), 3.0);
    float bright = 0.45 + 4.5 * mag;
    vec3 tint = mix(vec3(1.00, 0.78, 0.60), vec3(0.62, 0.78, 1.00), h.y);
    tint = mix(tint, vec3(0.78, 0.62, 1.00), step(0.85, h.z));
    float twinkle = 1.0 + 0.30 * sin(frameTimeCounter * (1.5 + 3.0 * h.z) + h.x * 60.0);
    return tint * (core + glow) * bright * twinkle * exist;
}

vec3 starField(vec3 d) {
    float pixAng = 2.0 / (gbufferProjection[1][1] * viewHeight);
    vec3 s = starLayer(d, 80.0, 0.16, 0.070, 0.0, 0.00, pixAng);
    s += starLayer(d, 34.0, 0.10, 0.060, 11.0, 0.60, pixAng);
#if STAR_LAYERS >= 3
    s += starLayer(d, 14.0, 0.07, 0.050, 23.0, 1.60, pixAng);
#endif
    return s * 1.2 * STAR_BRIGHTNESS;
}

/* --------------------------------------------------------------- Milky Way */
vec3 milkyWay(vec3 d) {
    vec3 gn = normalize(vec3(0.42, 0.62, 0.66));
    float lat = dot(d, gn);
    float band = exp(-lat * lat * 14.0);
    vec3 gc = normalize(vec3(-0.55, 0.25, 0.80));
    float core = pow(saturate(dot(d, gc) * 0.5 + 0.5), 3.0);
    float dust = fbm3(d * 5.0 + vec3(3.0), MW_OCTAVES);
    float cloud = smoothstep(0.25, 0.75, dust);
    float lane = smoothstep(0.50, 0.62, fbm3(d * 9.0 + vec3(11.0), 2));
    vec3 col = mix(vec3(0.30, 0.34, 0.85), vec3(0.95, 0.62, 0.55), core * 0.7);
    return col * band * (0.25 + 0.75 * cloud) * (0.5 + core) * (1.0 - 0.6 * lane * band) * 0.15;
}

/* ----------------------------------------------------------------- aurora */
vec3 aurora(vec3 d) {
    vec3 acc = vec3(0.0);
    if (d.y > 0.04) {
        float t = frameTimeCounter;
        for (int i = 0; i < AURORA_LAYERS; i++) {
            float fi = float(i);
            float h = 2.0 + fi * 0.55;
            vec2 p = d.xz * (h / (d.y + 0.10));
            /* the curtain line meanders slowly along its length (p.y) */
            float meander = vnoise2(vec2(p.y * 0.18 + fi * 4.0, t * 0.015)) * 2.2
                          + vnoise2(vec2(p.y * 0.55, t * 0.03 + fi)) * 0.5;
            float x = p.x * 0.16 + meander + fi * 0.37;
            float f = fract(x) - 0.5;
            float band = exp(-f * f * 28.0);
            /* vertical ray streaks and patchy extent */
            float rays = 0.55 + 0.45 * vnoise2(vec2(p.x * 1.6 + fi * 9.0, p.y * 0.12 + t * 0.05));
            float extent = smoothstep(0.30, 0.70, vnoise2(vec2(p.y * 0.07 + fi * 3.0, p.x * 0.05 - t * 0.01)));
            float vert = smoothstep(0.04, 0.28, d.y) * (1.0 - 0.5 * smoothstep(0.55, 1.0, d.y));
            float k = fi / float(AURORA_LAYERS);
            vec3 col = mix(vec3(0.20, 1.00, 0.60), vec3(0.55, 0.28, 1.00), smoothstep(0.0, 1.0, k + 0.2 * meander));
            acc += col * band * rays * extent * vert * exp(-fi * 0.30);
        }
    }
    return acc * 0.50 * AURORA_STRENGTH;
}

/* --------------------------------------------------------- shooting stars */
vec3 shootingStars(vec3 d) {
    vec3 acc = vec3(0.0);
    for (int i = 0; i < 2; i++) {
        float period = 7.0 + 3.0 * float(i);
        float t = frameTimeCounter / period + float(i) * 0.37;
        float slot = floor(t);
        float lt = fract(t) * period;
        float life = 0.9;
        float chance = hash11(slot * 1.7 + float(i) * 31.0);
        if (chance < 0.55 && lt < life) {
            vec3 h1 = hash33(vec3(slot, float(i), 5.0));
            vec3 s = normalize(vec3(h1.x * 2.0 - 1.0, 0.45 + 0.5 * h1.y, h1.z * 2.0 - 1.0));
            vec3 rnd = hash33(vec3(slot, float(i), 9.0)) * 2.0 - 1.0;
            vec3 v = normalize(rnd - s * dot(rnd, s));
            float head = lt / life * 0.45;
            vec3 n = cross(s, v);
            float dist = abs(dot(d, n));
            float along = atan(dot(d, v), dot(d, s));
            float tr = head - along;
            float streak = exp(-sq(dist / 0.0018));
            float trail = step(0.0, tr) * exp(-tr * 14.0) * step(tr, 0.30);
            float fade = smoothstep(0.0, 0.1, lt) * (1.0 - smoothstep(0.6, life, lt));
            acc += vec3(0.85, 0.92, 1.0) * streak * trail * fade * 3.0 * smoothstep(0.0, 0.2, d.y);
        }
    }
    return acc;
}

/* ----------------------------------------------------------------- clouds */
/* Blocky 3D clouds: a thin slab of 12-block cells walked with a grid DDA, so
 * each cloud has a flat bottom and shaded sides. rgb = colour, a = coverage. */
float cloudCell(vec2 c, float thr, float small) {
    float n = mix(vnoise2(c * 0.11), vnoise2(c * 0.37 + vec2(5.0, 31.0)), small) * 0.70 + vnoise2(c * 0.31 + vec2(17.0, 9.0)) * 0.30;
    return step(thr, n);
}

vec4 cloudLayer(vec3 d, vec3 sunD, vec3 moonD) {
    if (d.y < 0.03) return vec4(0.0);
    const float CELL = 12.0;
    const float THICK = 11.0;
    float base = clamp(186.0 - cameraPosition.y, 34.0, 400.0);
    float t0 = base / d.y;
    float fade = (1.0 - smoothstep(350.0, 1100.0, t0)) * smoothstep(0.03, 0.12, d.y);
    if (fade <= 0.002) return vec4(0.0);

    vec2 wind = vec2(frameTimeCounter * CLOUD_SPEED * 1.2, 0.0);
    vec2 o = (cameraPosition.xz + wind + d.xz * t0) / CELL;
    vec2 dir = d.xz / CELL;
    dir += (1.0 - step(vec2(1.0e-5), abs(dir))) * 1.0e-5;
    vec2 cell = floor(o);
    vec2 stp = sign(dir);
    vec2 tDelta = abs(1.0 / dir);
    vec2 tMax = (cell + max(stp, 0.0) - o) / dir;
    float len = THICK / d.y;
    float thr = 0.80 - CLOUD_AMOUNT * 0.42;
    float merge = 0.0;      /* rain: everything closes into one deck */
    float broken = 0.0;     /* after rain: the deck splits into small pieces */
#if CLOUD_MERGE == 1
    merge = smoothstep(0.05, 0.95, rainStrength);
    broken = saturate((wetness - rainStrength) * 1.4);
    thr = mix(thr + 0.03 * broken, -0.05, merge);
#else
    thr -= rainStrength * 0.16;
#endif

    float hit = -1.0;
    float t = 0.0;
    vec3 n = vec3(0.0, -1.0, 0.0);
    for (int i = 0; i < 12; i++) {
        if (cloudCell(cell, thr, broken) > 0.5) { hit = t; break; }
        if (tMax.x < tMax.y) {
            t = tMax.x; tMax.x += tDelta.x; cell.x += stp.x; n = vec3(-stp.x, 0.0, 0.0);
        } else {
            t = tMax.y; tMax.y += tDelta.y; cell.y += stp.y; n = vec3(0.0, 0.0, -stp.y);
        }
        if (t > len) break;
    }
    if (hit < 0.0) return vec4(0.0);

    vec2 hp = o + dir * hit + vec2(frameTimeCounter * 0.05, -frameTimeCounter * 0.03);
    float churn = vnoise2(hp * 0.45) * 0.6 + vnoise2(hp * 1.3 - frameTimeCounter * 0.07) * 0.4;

    float sunH = sunD.y;
    float day = dayFactor(sunH);
    vec3 lightD = mix(moonD, sunD, smoothstep(-0.05, 0.10, sunH));
    float side = saturate(dot(n, lightD) * 0.5 + 0.5);
    /* bottoms are the soft base tone, sides catch the sun or moon */
    float lit = (n.y < -0.5) ? 0.35 + 0.25 * saturate(hit / len) : 0.45 + 0.55 * side;

    lit *= mix(0.92 + 0.16 * churn, 0.45 + 1.10 * churn, merge);

    float tw = twilightFactor(sunH);
    vec3 sunC = sunColorAt(sunH);
    vec3 dayCol = mix(vec3(0.42, 0.48, 0.66), sunC * 1.05 + vec3(0.08, 0.10, 0.16), lit);
    dayCol += vec3(1.0, 0.45, 0.30) * tw * pow(max(dot(d, sunD), 0.0), 3.0) * 0.7;
    float mg = pow(max(dot(d, moonD), 0.0), 8.0);
    vec3 nightCol = mix(vec3(0.010, 0.014, 0.040), vec3(0.060, 0.085, 0.190), lit)
                  + vec3(0.20, 0.25, 0.48) * mg * 0.30;
    vec3 col = mix(nightCol * NIGHT_VISIBILITY, dayCol, day);
    /* storm clouds: heavy slate grey, lit from inside by lightning */
    vec3 storm = vec3(0.085, 0.100, 0.135) * (0.55 + 0.75 * lit) * mix(0.12, 1.0, day);
    storm *= 1.0 - 0.45 * thunderStrength;
    col = mix(col, storm, rainStrength * 0.92 * STORM_DARKNESS);
    col += vec3(0.65, 0.72, 1.0) * lightningFlash() * (0.6 + lit);
    return vec4(col, fade * mix(mix(0.72, 0.85, day), 0.96, rainStrength));
}

/* -------------------------------------------------------- realistic clouds */
#if SKY_QUALITY == 2
  #define CLOUD_STEPS 24
#else
  #define CLOUD_STEPS 14
#endif
#define CLOUD_BASE 195.0
#define CLOUD_TOP  300.0

vec2 cloudWind() { return vec2(frameTimeCounter * CLOUD_SPEED * 1.6, frameTimeCounter * CLOUD_SPEED * 0.4); }

float cloudCover() { return mix(0.66 - CLOUD_AMOUNT * 0.40, 0.18, rainStrength); }

/* weather map: where cumulus towers stand (shared with the ground shadows) */
float cloudMap(vec2 xz) {
    vec2 p = (xz + cloudWind()) * 0.0062;
    float n = fbm2(p, 4) + 0.10 * (vnoise2(p * 0.31 + 7.0) - 0.5);
    return saturate((n - cloudCover()) * 3.4);
}

float cloudDensity(vec3 p, float base, float detail) {
    float h = (p.y - base) / (CLOUD_TOP - CLOUD_BASE);
    if (h < 0.0 || h > 1.0) return 0.0;
    float m = cloudMap(p.xz);
    if (m <= 0.0) return 0.0;
    float shape = smoothstep(0.0, 0.10, h) * (1.0 - smoothstep(0.25 + 0.65 * m, 0.40 + 0.70 * m, h));
    float d = m * shape;
    if (detail > 0.5) {
        vec3 q = (p + vec3(cloudWind().x, -frameTimeCounter * 0.5, cloudWind().y)) * 0.038;
        d -= (1.0 - fbm3(q, 3) * 1.15) * 0.34 * (1.0 - d * 0.6);
    }
    return saturate(d * 1.7);
}

vec4 cloudVolume(vec3 d, vec3 sunD, vec3 moonD) {
    if (d.y < 0.025) return vec4(0.0);
    float base = max(CLOUD_BASE - cameraPosition.y, 40.0);
    float t0 = base / d.y;
    float fade = (1.0 - smoothstep(700.0, 2600.0, t0)) * smoothstep(0.025, 0.12, d.y);
    if (fade <= 0.002) return vec4(0.0);
    float len = min((CLOUD_TOP - CLOUD_BASE) / d.y, 420.0);
    float stepL = len / float(CLOUD_STEPS);
    float jit = hash13(d * 913.0);
    vec3 origin = vec3(cameraPosition.x, CLOUD_BASE - base, cameraPosition.z);

    float sunUp = smoothstep(-0.08, 0.08, sunD.y);
    vec3 L = normalize(mix(moonD, sunD, sunUp));
    float day = dayFactor(sunD.y);
    float mu = dot(d, L);
    /* forward scattering gives the bright silver lining */
    float phase = 0.55 + 0.45 * 0.36 / pow(1.36 - 1.6 * mu * 0.5, 1.5) + pow(max(mu, 0.0), 12.0) * 0.9;
    vec3 sunC = mix(vec3(0.10, 0.13, 0.24) * NIGHT_VISIBILITY, sunColorAt(sunD.y) * 1.35, sunUp);
    vec3 skyC = mix(vec3(0.010, 0.014, 0.035) * NIGHT_VISIBILITY, vec3(0.36, 0.48, 0.70), day);
    sunC *= 1.0 - 0.80 * rainStrength;
    skyC = mix(skyC, vec3(luma(skyC)) * 0.55, rainStrength);

    float T = 1.0;
    vec3 acc = vec3(0.0);
    for (int i = 0; i < CLOUD_STEPS; i++) {
        vec3 p = origin + d * (t0 + stepL * (float(i) + jit));
        float dens = cloudDensity(p, CLOUD_BASE, 1.0);
        if (dens > 0.01) {
            float od = cloudDensity(p + L * 9.0, CLOUD_BASE, 0.0) * 9.0
                     + cloudDensity(p + L * 26.0, CLOUD_BASE, 0.0) * 22.0
                     + cloudDensity(p + L * 60.0, CLOUD_BASE, 0.0) * 36.0;
            float beer = max(exp(-od * 0.055), 0.30 * exp(-od * 0.012));
            float h = saturate((p.y - CLOUD_BASE) / (CLOUD_TOP - CLOUD_BASE));
            vec3 light = sunC * beer * phase + skyC * (0.50 + 0.65 * h);
            float a = 1.0 - exp(-dens * stepL * 0.075);
            acc += light * a * T;
            T *= 1.0 - a;
            if (T < 0.03) break;
        }
    }
    float alpha = 1.0 - T;
    if (alpha <= 0.002) return vec4(0.0);
    vec3 col = acc / alpha;
    col += vec3(0.65, 0.72, 1.0) * lightningFlash() * 0.9;
    /* aerial perspective: distant clouds melt into the sky */
    col = mix(col, skyBase(normalize(vec3(d.x, 0.08, d.z)), sunD), smoothstep(350.0, 1800.0, t0) * 0.75);
    return vec4(col, alpha * fade);
}

#if CIRRUS == 1
vec4 cirrusLayer(vec3 d, vec3 sunD) {
    if (d.y < 0.04) return vec4(0.0);
    vec2 p = d.xz / (d.y + 0.08) * 1.3 + vec2(frameTimeCounter * 0.0025 * CLOUD_SPEED, 0.0);
    float warp = vnoise2(p * 0.7);
    float streak = fbm2(vec2(p.x * 0.8 + warp * 1.6, p.y * 5.5 + warp * 2.5), 4);
    float patchy = smoothstep(0.35, 0.75, fbm2(p * 0.55 + 21.0, 3));
    float a = smoothstep(0.42, 0.80, streak) * patchy * smoothstep(0.04, 0.25, d.y) * 0.65 * (1.0 - rainStrength);
    float day = dayFactor(sunD.y);
    vec3 c = mix(vec3(0.012, 0.016, 0.040), sunColorAt(sunD.y) * 0.85 + vec3(0.10, 0.12, 0.16), day);
    c += vec3(1.0, 0.40, 0.22) * twilightFactor(sunD.y) * 0.45;
    return vec4(c, a);
}
#endif

/* 0 = open sun .. 1 = fully under a cloud. wp: world position, L: to the light. */
float cloudShadow(vec3 wp, vec3 L) {
#if defined(CLOUDS) && CLOUD_SHADOWS == 1
    float up = max(L.y, 0.18);
  #if CLOUD_STYLE == 1
    vec2 p = wp.xz + L.xz / up * max(230.0 - wp.y, 0.0);
    return smoothstep(0.02, 0.45, cloudMap(p));
  #else
    vec2 p = wp.xz + L.xz / up * max(190.0 - wp.y, 0.0);
    vec2 c = floor((p + vec2(frameTimeCounter * CLOUD_SPEED * 1.2, 0.0)) / 12.0);
    return cloudCell(c, 0.80 - CLOUD_AMOUNT * 0.42 - rainStrength * 0.16, 0.0) * 0.8;
  #endif
#else
    return 0.0;
#endif
}

/* ------------------------------------------------------------ full sky pass */
vec3 renderSky(vec3 d, vec3 moonTex) {
    vec3 sunD = sunDirW();
    vec3 moonD = moonDirW();
    float sunH = sunD.y;
    float night = nightFactor(sunH);
    float rainDim = 1.0 - rainStrength * 0.85;

    vec3 col = skyBase(d, sunD);

    float cloudA = 0.0;
    vec4 cl = vec4(0.0);
#ifdef CLOUDS
  #if CLOUD_STYLE == 1
    cl = cloudVolume(d, sunD, moonD);
  #else
    cl = cloudLayer(d, sunD, moonD);
  #endif
    cloudA = cl.a;
#endif
    float open = 1.0 - cloudA;
    float horizonFade = smoothstep(-0.05, 0.12, d.y);

    float nightAmt = night * open * rainDim;
    if (nightAmt > 0.003) col += cmNightExtras(d, sunD, moonD) * nightAmt;

    /* sun: soft-edged disc with a darker rim, warm corona and slow rays.
     * Skipped for pixels that are nowhere near it. */
    float cs = dot(d, sunD);
    if (cs > 0.90) {
        float ang = acos(clamp(cs, -1.0, 1.0));
        float sr = 0.034 * SUN_SIZE;
        float disc = 1.0 - smoothstep(sr * 0.90, sr, ang);
        float limb = sqrt(saturate(1.0 - sq(ang / sr)));
        vec3 sunC = sunColorAt(sunH);
        vec3 core = mix(sunC, vec3(1.0, 0.97, 0.90), limb * 0.65) * (3.2 + 2.2 * limb);
        float near = smoothstep(0.90, 0.97, cs);
        float corona = exp(-ang * 55.0 / SUN_SIZE) * 0.55 + exp(-ang * 16.0 / SUN_SIZE) * 0.16;
        vec3 sx = normalize(cross(sunD, vec3(0.0, 0.0, 1.0)));
        vec2 q = vec2(dot(d, sx), dot(d, cross(sunD, sx)));
        float a = atan(q.y, q.x + 1.0e-6);
        float rays = 0.5 + 0.25 * sin(a * 12.0 + frameTimeCounter * 0.25) + 0.25 * sin(a * 8.0 - frameTimeCounter * 0.18);
        corona += rays * exp(-ang * 24.0 / SUN_SIZE) * 0.12;
        vec3 sun = core * disc + sunC * vec3(1.0, 0.88, 0.70) * corona * near * (1.0 - disc);
        col += sun * open * horizonFade * (1.0 - rainStrength * 0.8);
    }

    /* vanilla moon quad (phases, pixel look), tinted silver-blue, with a
     * layered halo that is strongest at full moon */
    float mg = dot(d, moonD);
    vec3 halo = vec3(0.0);
    if (mg > 0.85) {
        float full = 0.35 + 0.65 * abs(4.0 - float(moonPhase)) * 0.25;
        float ang = acos(clamp(mg, -1.0, 1.0));
        halo = vec3(0.34, 0.44, 0.85) * (exp(-ang * 30.0) * 0.22 + exp(-ang * 9.0) * 0.05);
        halo += vec3(0.22, 0.30, 0.55) * exp(-sq((ang - 0.17) / 0.018)) * 0.025;   /* faint ring */
        halo *= full * smoothstep(0.85, 0.93, mg);
    }
    col += (moonTex * vec3(1.08, 1.14, 1.30) * (0.35 + 0.65 * night) + halo * night) * MOON_BRIGHTNESS * open * rainDim;

#if RAINBOW == 1
    float bow = wetness * (1.0 - rainStrength) * smoothstep(0.05, 0.30, sunH) * smoothstep(0.0, 0.10, d.y);
    if (bow > 0.01) {
        float k = (dot(d, -sunD) - 0.719) / 0.045;   /* 0 = violet edge, 1 = red edge */
        if (k > 0.0 && k < 1.0) {
            float h = 1.0 - k;
            vec3 rgb = saturate(vec3(abs(h * 4.5 - 3.0) - 1.0, 2.0 - abs(h * 4.5 - 2.0), 2.0 - abs(h * 4.5 - 4.0)));
            col += rgb * sin(k * PI) * bow * 0.22;
        }
    }
#endif

#if CIRRUS == 1
    vec4 ci = cirrusLayer(d, sunD);
    col = mix(col, ci.rgb, ci.a);
#endif
    col = mix(col, cl.rgb, cl.a);
#if SKY_THEME > 0
    {
        float h = saturate(d.y);
        float l = luma(col);
  #if SKY_THEME == 1
        vec3 th = mix(vec3(1.0, 0.16, 0.45), vec3(0.04, 0.01, 0.18), smoothstep(0.0, 0.55, h));
        float band = smoothstep(0.92, 1.0, abs(sin(h * 70.0 - frameTimeCounter))) * (1.0 - smoothstep(0.02, 0.28, h));
        th += vec3(0.1, 0.8, 1.0) * band * 0.7;
  #elif SKY_THEME == 2
        vec3 th = mix(vec3(0.55, 0.95, 0.25), vec3(0.10, 0.03, 0.22), smoothstep(0.0, 0.7, h));
  #else
        vec3 th = mix(vec3(1.0, 0.55, 0.75), vec3(0.30, 0.65, 1.0), smoothstep(0.0, 0.6, h));
  #endif
        col = pow(th, vec3(1.7)) * (0.20 + 0.45 * min(l, 1.0));
    }
#endif
    return col;
}

/* Reflection colour for water: sky gradient, stars and the sun/moon glow. */
vec3 skyReflection(vec3 d) {
    vec3 sunD = sunDirW();
    vec3 moonD = moonDirW();
    float night = nightFactor(sunD.y);
    vec3 col = skyBase(d, sunD);
    if (night > 0.003) {
        cmCheap = 1.0;
        col += cmNightExtras(d, sunD, moonD) * (night * 0.8 * (1.0 - rainStrength));
        cmCheap = 0.0;
    }
    float cs = max(dot(d, sunD), 0.0);
    col += sunColorAt(sunD.y) * (pow(cs, 600.0) * 12.0 + pow(cs, 24.0) * 0.25) * (1.0 - rainStrength);
    float mg = max(dot(d, moonD), 0.0);
    col += vec3(0.50, 0.60, 1.00) * (pow(mg, 900.0) * 2.0 + pow(mg, 30.0) * 0.06) * night * MOON_BRIGHTNESS;
    return col;
}

#endif
