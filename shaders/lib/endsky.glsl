/*
 * Celestia v2 — lib/endsky.glsl
 * Purpose : The End sky: violet nebula, stars, a huge ringed planet and a black
 *           hole. Needs atmos.glsl (starField). Pure function of a direction.
 */
#ifndef CELESTIA_ENDSKY_GLSL
#define CELESTIA_ENDSKY_GLSL

#define END_SAT_DIR normalize(vec3(0.34, 0.20, -0.92))
#define END_BH_DIR  normalize(vec3(-0.62, 0.22, 0.75))

vec3 endPlanet(vec3 d, vec3 base) {
    vec3 sd = END_SAT_DIR;
    float D = 900.0;
    float Rp = 430.0;
    vec3 C = sd * D;
    vec3 col = base;

    /* planet: ray-sphere from the player at the origin */
    float b = dot(d, C);
    float disc = b * b - (D * D - Rp * Rp);
    float tP = 1.0e9;
    vec3 n = vec3(0.0, 1.0, 0.0);
    if (disc > 0.0 && b > 0.0) tP = b - sqrt(disc);

    /* ring plane: contains the planet centre, the player floats 140 blocks above it */
    vec3 nr = normalize(cross(sd, vec3(1.0, 0.15, 0.0)));
    float dn = dot(nr, d);
    float tR = 1.0e9;
    float ringA = 0.0;
    vec3 ringC = vec3(0.0);
    if (abs(dn) > 1.0e-4) {
        float t = -140.0 / dn;
        if (t > 0.0) {
            float r = length(d * t - C);
            float rr = (r - 520.0) / 480.0;
            if (rr > 0.0 && rr < 1.0) {
                float bands = 0.55 + 0.45 * sin(rr * 70.0 + vnoise2(vec2(rr * 18.0, 1.0)) * 6.0);
                float gap = smoothstep(0.0, 0.05, abs(rr - 0.62));
                ringA = smoothstep(0.0, 0.06, rr) * (1.0 - smoothstep(0.90, 1.0, rr)) * gap * bands * 0.85;
                ringC = vec3(0.88, 0.76, 0.60) * (0.30 + 0.70 * bands);
                tR = t;
            }
        }
    }

    if (tP < 1.0e8) {
        vec3 p = d * tP;
        n = normalize(p - C);
        vec3 L = normalize(vec3(0.55, 0.40, 0.55));
        float diff = saturate(dot(n, L) * 0.85 + 0.20);
        float lat = dot(n, nr);
        float bands = 0.5 + 0.5 * sin(lat * 26.0 + vnoise2(vec2(lat * 7.0, 3.0)) * 5.0);
        vec3 pc = mix(vec3(0.80, 0.63, 0.43), vec3(0.50, 0.35, 0.26), bands);
        pc *= 0.06 + 1.10 * diff;
        pc += vec3(0.45, 0.35, 0.75) * pow(1.0 - saturate(dot(n, -d)), 3.0) * 0.30;
        col = pc;
    }
    /* rings in front of the planet, or with no planet behind them */
    float inFront = step(tR, tP);
    col = mix(col, ringC, ringA * inFront);
    return col;
}

vec3 endBlackHole(vec3 d, vec3 base) {
    vec3 bh = END_BH_DIR;
    float c = dot(d, bh);
    if (c <= 0.0) return base;
    float rb = 0.050;
    vec3 t1 = normalize(cross(bh, vec3(0.0, 1.0, 0.0)));
    vec3 t2 = cross(bh, t1);
    vec2 g = vec2(dot(d, t1), dot(d, t2)) / c;
    float rr = length(g);
    vec3 col = base;

    /* accretion disc: a tilted, swirling ellipse */
    vec2 e = vec2(g.x, g.y / 0.20);
    float er = length(e);
    float swirl = 0.65 + 0.35 * sin(atan(e.y, e.x) * 6.0 + er * 60.0 - frameTimeCounter * 1.2);
    float disc = smoothstep(rb * 1.35, rb * 1.7, er) * (1.0 - smoothstep(rb * 3.0, rb * 5.0, er));
    vec3 discCol = mix(vec3(1.0, 0.75, 0.40), vec3(0.90, 0.25, 0.08), smoothstep(rb * 1.5, rb * 4.5, er));
    col += discCol * disc * swirl * 1.8;

    /* lensed arc above the shadow and the photon ring */
    float arc = exp(-sq((rr - rb * 1.85) / (rb * 0.28))) * smoothstep(-0.2, 0.6, g.y / rb);
    col += vec3(1.0, 0.7, 0.4) * arc * 1.0;
    float ring = exp(-sq((rr - rb * 1.15) / (rb * 0.10)));
    col += vec3(1.0, 0.92, 0.80) * ring * 1.9;

    /* event horizon */
    float shadow = 1.0 - smoothstep(rb * 0.92, rb * 1.02, rr);
    col = mix(col, vec3(0.0), shadow);
    return col;
}

vec3 renderSkyEnd(vec3 d) {
    float up = saturate(abs(d.y));
    vec3 c = mix(vec3(0.014, 0.008, 0.030), vec3(0.070, 0.030, 0.130), pow(1.0 - up, 2.0));
#ifdef END_NEBULA
    float t = frameTimeCounter * 0.003;
    float n1 = fbm3(d * 2.6 + vec3(0.0, t, 0.0), 4);
    float n2 = fbm3(d * 3.8 + vec3(7.0, 1.0, 3.0), 3);
    c += vec3(0.42, 0.14, 0.62) * pow(n1, 2.6) * 1.1 + vec3(0.06, 0.30, 0.42) * pow(n2, 3.0) * 0.8;
#endif
#ifdef STARS
    c += starField(d) * 1.3;
#endif
#ifdef END_SATURN
    c = endPlanet(d, c);
#endif
#ifdef END_BLACK_HOLE
    c = endBlackHole(d, c);
#endif
    return c;
}

#endif
