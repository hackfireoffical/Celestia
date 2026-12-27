/*
 * Celestia v2 — lib/endsky.glsl
 * Purpose : The End sky: violet nebula, stars, a huge ringed planet and a black
 *           hole. Needs atmos.glsl (starField). Pure function of a direction.
 */
#ifndef CELESTIA_ENDSKY_GLSL
#define CELESTIA_ENDSKY_GLSL

#define END_SAT_DIR normalize(vec3(0.34, 0.20, -0.92))
#define END_BH_DIR  normalize(vec3(-0.62, 0.38, 0.75))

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
                vec3 rel = d * t - C;
                float swirl = atan(dot(rel, cross(nr, sd)), dot(rel, sd) + 1.0e-4);
                float bands = 0.55 + 0.45 * sin(rr * 70.0 + vnoise2(vec2(rr * 18.0, 1.0)) * 6.0);
                bands *= 0.82 + 0.36 * vnoise2(vec2(swirl * 14.0 - frameTimeCounter * (0.9 - rr * 0.5), rr * 40.0));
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
        float bands = 0.5 + 0.5 * sin(lat * 26.0 + vnoise2(vec2(lat * 7.0 + n.x * 2.0 + frameTimeCounter * 0.03, 3.0)) * 5.0);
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

#define END_BH_R 0.125

/* gravity bends the view of whatever is behind the hole */
vec3 endLens(vec3 d) {
    vec3 bh = END_BH_DIR;
    if (dot(d, bh) <= 0.0) return d;
    vec3 off = d - bh * dot(d, bh);
    float r2 = max(dot(off, off), 1.0e-4);
    float k = sq(END_BH_R) * 1.8 / r2 * smoothstep(0.55, 0.20, sqrt(r2));
    return normalize(d - off * min(k, 1.6));
}

vec3 endBlackHole(vec3 d, vec3 base) {
    vec3 bh = END_BH_DIR;
    float c = dot(d, bh);
    if (c <= 0.35) return base;
    float rb = END_BH_R;
    float t = frameTimeCounter;
    vec3 t1 = normalize(cross(bh, vec3(0.0, 1.0, 0.0)));
    vec3 t2 = cross(bh, t1);
    vec2 g = vec2(dot(d, t1), dot(d, t2)) / c;
    g = vec2(g.x * 0.985 + g.y * 0.174, g.y * 0.985 - g.x * 0.174);   /* slight tilt */
    float rr = length(g);

    /* soft halo */
    vec3 col = base + vec3(0.55, 0.22, 0.55) * exp(-max(rr - rb, 0.0) / (rb * 1.1)) * 0.22;

    /* lensed image of the far side of the disc, wrapping over and under */
    float lr = (rr - rb * 1.55) / (rb * 0.42);
    float wrap = exp(-lr * lr) * (g.y > 0.0 ? 1.0 : 0.45);
    float flow = 0.70 + 0.30 * vnoise2(vec2(atan(g.y, g.x) * 5.0 - t * 0.6, rr * 60.0));
    col += vec3(1.0, 0.62, 0.30) * wrap * flow * 1.3;
    col += vec3(1.0, 0.95, 0.85) * exp(-sq((rr - rb * 1.08) / (rb * 0.055))) * 2.2;

    /* event horizon */
    col *= smoothstep(rb * 0.96, rb * 1.04, rr);

    /* accretion disc: its near half passes in front of the hole */
    vec2 e = vec2(g.x, g.y / 0.16);
    float er = length(e) / rb;
    float front = (g.y < 0.0 || rr > rb) ? 1.0 : 0.0;
    float disc = smoothstep(1.25, 1.65, er) * (1.0 - smoothstep(2.6, 4.2, er)) * front;
    if (disc > 0.001) {
        float a = atan(e.y, e.x);
        float spin = a * 3.0 + er * 5.0 - t * 1.4;
        float n = vnoise2(vec2(er * 7.0, spin)) * 0.6 + vnoise2(vec2(er * 19.0, spin * 2.0)) * 0.4;
        vec3 dc = mix(vec3(1.0, 0.93, 0.78), vec3(1.0, 0.45, 0.10), smoothstep(1.3, 2.3, er));
        dc = mix(dc, vec3(0.50, 0.08, 0.35), smoothstep(2.3, 4.0, er));
        float doppler = 1.0 - 0.55 * e.x / max(length(e), 1.0e-4);   /* approaching side is brighter */
        col = col * (1.0 - disc * 0.55) + dc * disc * (0.35 + 1.3 * n * n) * doppler * 1.5;
    }

    /* faint polar jets */
    float jet = exp(-sq(g.x / (rb * (0.10 + 0.05 * abs(g.y) / rb)))) * smoothstep(rb * 1.6, rb * 2.2, abs(g.y))
              * exp(-abs(g.y) / (rb * 2.5));
    col += vec3(0.45, 0.55, 1.0) * jet * (0.8 + 0.2 * sin(abs(g.y) * 90.0 - t * 6.0));
    return col;
}

vec3 renderSkyEnd(vec3 d) {
    vec3 viewDir = d;
#ifdef END_BLACK_HOLE
    d = endLens(d);
#endif
    float up = saturate(abs(d.y));
    vec3 c = mix(vec3(0.014, 0.008, 0.030), vec3(0.070, 0.030, 0.130), pow(1.0 - up, 2.0));
#ifdef END_NEBULA
    float t = frameTimeCounter;
    float w = vnoise3(d * 2.0 + vec3(0.0, t * 0.012, 0.0));
    float n1 = fbm3(d * 2.6 + w * 1.4 + vec3(t * 0.004, 0.0, 0.0), 3);
    float n2 = vnoise3(d * 5.0 - w * 2.0 + vec3(7.0, 1.0 - t * 0.010, 3.0));
    c += vec3(0.50, 0.10, 0.62) * pow(n1, 2.4) * 1.2 + vec3(0.03, 0.34, 0.44) * pow(n2, 4.0) * 0.55;
    /* slow energy ribbons circling the void */
    float rib = d.y - 0.18 * sin(d.x * 4.0 + t * 0.11 + w * 3.0) - 0.12 * sin(d.z * 6.0 - t * 0.08);
    c += vec3(0.10, 0.75, 0.70) * exp(-sq((rib - 0.12) * 16.0)) * sq(n2) * 0.55;
    c += vec3(0.70, 0.20, 0.85) * exp(-sq((rib + 0.22) * 12.0)) * n1 * 0.22;
    /* gas spiralling into the black hole */
    float cb = dot(d, END_BH_DIR);
    if (cb > 0.6) {
        vec3 b1 = normalize(cross(END_BH_DIR, vec3(0.0, 1.0, 0.0)));
        vec2 g = vec2(dot(d, b1), dot(d, cross(END_BH_DIR, b1)));
        float r = length(g);
        float a = atan(g.y, g.x + 1.0e-6);
        float arm = pow(0.5 + 0.5 * sin(a * 3.0 + log(r + 0.02) * 9.0 + t * 0.7), 3.0);
        c += mix(vec3(0.95, 0.35, 0.55), vec3(0.30, 0.15, 0.80), saturate(r * 2.0))
             * arm * exp(-r * 4.0) * smoothstep(0.6, 0.8, cb) * (0.35 + n2);
    }
#endif
#ifdef STARS
    c += starField(d) * 1.3;
#endif
#ifdef END_SATURN
    c = endPlanet(d, c);
#endif
#ifdef END_BLACK_HOLE
    c = endBlackHole(viewDir, c);
#endif
    return c;
}

#endif
