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
    return mix(vec3(1.0, 0.93, 0.82), vec3(1.0, 0.50, 0.20), twilightFactor(sunH));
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

    vec3 dayTop = vec3(0.30, 0.50, 1.00) * 0.80;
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

    ambSky = top * AMBIENT_STRENGTH;
    ambGround = bottom * AMBIENT_STRENGTH;
}

/* ------------------------------------------------------------- sky colour */
vec3 skyDayColor(vec3 d, vec3 sunD) {
    float up = saturate(d.y);
    float tw = twilightFactor(sunD.y);

    vec3 zenith  = mix(vec3(0.09, 0.27, 0.86), vec3(0.20, 0.18, 0.52), tw * 0.7);
    vec3 horizon = mix(vec3(0.50, 0.70, 0.98), vec3(0.95, 0.58, 0.44), tw);
    vec3 c = mix(zenith, horizon, pow(1.0 - up, 3.5));
    c = mix(c, horizon * 0.55, saturate(-d.y * 2.0));

    float cg = max(dot(d, sunD), 0.0);
    vec3 mieCol = mix(vec3(1.00, 0.85, 0.62), vec3(1.00, 0.45, 0.18), tw);
    c += mieCol * (pow(cg, 5.0) * 0.30 + pow(cg, 40.0) * 0.80) * (0.5 + 0.5 * tw);
    /* sunset belt on the sun's side of the horizon */
    c += vec3(1.0, 0.42, 0.18) * tw * cg * cg * pow(1.0 - up, 6.0) * 0.80;
    return c;
}

vec3 skyNightColor(vec3 d) {
    float up = saturate(d.y);
    vec3 zen = vec3(0.004, 0.007, 0.032);
    vec3 hor = vec3(0.046, 0.028, 0.112);
    vec3 c = mix(zen, hor, pow(1.0 - up, 2.5));
    c = mix(c, hor * 0.6, saturate(-d.y * 2.0));
    return c * NIGHT_VISIBILITY;
}

/* Sky gradient only: no stars, clouds or discs. Used for fog and reflections. */
vec3 skyBase(vec3 d, vec3 sunD) {
    float day = dayFactor(sunD.y);
    vec3 c = mix(skyNightColor(d), skyDayColor(d, sunD), day);
    /* civil/nautical dusk: a violet-to-orange horizon glow that outlasts the sun */
    float dusk = smoothstep(-0.32, -0.05, sunD.y) * (1.0 - smoothstep(-0.05, 0.10, sunD.y));
    vec2 hd = normalize(d.xz + vec2(1.0e-4));
    vec2 hs = normalize(sunD.xz + vec2(1.0e-4));
    float side = 0.30 + 0.70 * pow(saturate(dot(hd, hs) * 0.5 + 0.5), 2.0);
    vec3 duskCol = mix(vec3(0.26, 0.09, 0.38), vec3(0.95, 0.38, 0.30), smoothstep(-0.22, 0.0, sunD.y));
    c += duskCol * dusk * side * pow(1.0 - saturate(d.y), 4.0) * 0.85;
    float r = rainStrength;
    c = mix(c, vec3(luma(c) * 0.9 + 0.01) * vec3(0.85, 0.90, 1.00), r * 0.80);
    return c;
}

/* Colour that distant terrain fades into: the horizon band in the view direction. */
vec3 skyFog(vec3 d, vec3 sunD) {
    vec3 fd = normalize(vec3(d.x, mix(d.y, 0.0, 0.75), d.z));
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
/* Returns premultiplied-style colour in rgb and coverage in a. */
vec4 cloudLayer(vec3 d, vec3 sunD, vec3 moonD) {
    if (d.y < 0.015) return vec4(0.0);
    float sunH = sunD.y;
    float day = dayFactor(sunH);
    float tw = twilightFactor(sunH);
    float t = frameTimeCounter * CLOUD_SPEED;

    vec2 p = d.xz / (d.y + 0.12);
    vec2 q = p * 0.55 + vec2(t * 0.020, t * 0.007);
    float n = fbm2(q, CLOUD_OCTAVES);
    float thr = 0.78 - CLOUD_AMOUNT * 0.55 - rainStrength * 0.25;
    float dens = smoothstep(thr, thr + 0.22, n);
    float fade = smoothstep(0.015, 0.20, d.y);
    float a = dens * fade * 0.95;
    if (a <= 0.002) return vec4(0.0);

    /* thickness toward the light decides which side of a cloud is lit */
    vec3 lightD = mix(moonD, sunD, smoothstep(-0.05, 0.10, sunH));
    float n2 = fbm2(q + lightD.xz * 0.35, CLOUD_OCTAVES);
    float lit = saturate(0.55 + (n - n2) * 4.0);

    vec3 sunC = sunColorAt(sunH);
    vec3 dayShadow = vec3(0.60, 0.65, 0.80) * 0.75;
    vec3 dayLit = sunC * 1.15 + vec3(0.10, 0.12, 0.18);
    vec3 dayCol = mix(dayShadow, dayLit, lit);
    float cg = max(dot(d, sunD), 0.0);
    dayCol += vec3(1.0, 0.45, 0.30) * tw * pow(cg, 3.0) * 0.9;
    dayCol += sunC * pow(cg, 8.0) * 0.35 * (1.0 - dens * 0.5);

    float mg = max(dot(d, moonD), 0.0);
    vec3 nightCol = mix(vec3(0.014, 0.014, 0.045), vec3(0.11, 0.13, 0.30), lit * 0.55)
                  + vec3(0.20, 0.24, 0.50) * pow(mg, 6.0) * 0.20;
    nightCol *= NIGHT_VISIBILITY;

    vec3 col = mix(nightCol, dayCol, day);
    float r = rainStrength;
    col = mix(col, vec3(luma(col)) * 0.7, r * 0.6);
    return vec4(col, a);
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
    cl = cloudLayer(d, sunD, moonD);
    cloudA = cl.a;
#endif
    float open = 1.0 - cloudA;
    float horizonFade = smoothstep(-0.05, 0.12, d.y);

    vec3 nightStuff = vec3(0.0);
#ifdef STARS
    nightStuff += starField(d);
#endif
#ifdef MILKY_WAY
    nightStuff += milkyWay(d);
#endif
#ifdef AURORA
    nightStuff += aurora(d);
#endif
#ifdef SHOOTING_STARS
    nightStuff += shootingStars(d);
#endif
    col += nightStuff * night * open * horizonFade * rainDim;

    /* sun disc and glow */
    float cs = dot(d, sunD);
    float ang = acos(clamp(cs, -1.0, 1.0));
    float sr = 0.032 * SUN_SIZE;
    float disc = 1.0 - smoothstep(sr * 0.85, sr, ang);
    float sunGlow = exp(-ang * 22.0 / SUN_SIZE) * 0.55;
    col += sunColorAt(sunH) * (disc * 14.0 + sunGlow) * open * horizonFade * (1.0 - rainStrength * 0.8);

    /* vanilla moon quad (phases, pixel look) plus a soft halo */
    float mg = max(dot(d, moonD), 0.0);
    vec3 halo = vec3(0.25, 0.32, 0.65) * (pow(mg, 220.0) * 0.50 + pow(mg, 30.0) * 0.06);
    col += (moonTex * 2.4 * (0.35 + 0.65 * night) + halo * night) * MOON_BRIGHTNESS * open * rainDim;

    col = mix(col, cl.rgb, cl.a);
    return col;
}

/* Reflection colour for water: sky gradient, stars and the sun/moon glow. */
vec3 skyReflection(vec3 d) {
    vec3 sunD = sunDirW();
    vec3 moonD = moonDirW();
    float night = nightFactor(sunD.y);
    vec3 col = skyBase(d, sunD);
#ifdef STARS
    col += starField(d) * night * smoothstep(0.0, 0.1, d.y) * 0.8 * (1.0 - rainStrength);
#endif
    float cs = max(dot(d, sunD), 0.0);
    col += sunColorAt(sunD.y) * (pow(cs, 600.0) * 12.0 + pow(cs, 24.0) * 0.25) * (1.0 - rainStrength);
    float mg = max(dot(d, moonD), 0.0);
    col += vec3(0.50, 0.60, 1.00) * (pow(mg, 900.0) * 2.0 + pow(mg, 30.0) * 0.06) * night * MOON_BRIGHTNESS;
    return col;
}

#endif
