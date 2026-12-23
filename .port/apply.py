def edit(p, pairs):
    a = open(p).read()
    for o, n in pairs:
        assert a.count(o) == 1, o
        a = a.replace(o, n)
    open(p, 'w').write(a)

p = 'shaders/lib/atmos.glsl'
a = open(p).read()
s = a.index('/* Returns premultiplied-style colour'); e = a.index('/* ------------------------------------------------------------ full sky pass')
new = '''/* Blocky 3D clouds: a thin slab of 12-block cells walked with a grid DDA, so
 * each cloud has a flat bottom and shaded sides. rgb = colour, a = coverage. */
float cloudCell(vec2 c, float thr) {
    float n = vnoise2(c * 0.11) * 0.70 + vnoise2(c * 0.31 + vec2(17.0, 9.0)) * 0.30;
    return step(thr, n);
}

vec4 cloudLayer(vec3 d, vec3 sunD, vec3 moonD) {
    if (d.y < 0.03) return vec4(0.0);
    const float CELL = 12.0;
    const float THICK = 5.0;
    float base = clamp(192.0 - cameraPosition.y, 40.0, 400.0);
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
    float thr = 0.80 - CLOUD_AMOUNT * 0.42 - rainStrength * 0.22;

    float hit = -1.0;
    float t = 0.0;
    vec3 n = vec3(0.0, -1.0, 0.0);
    for (int i = 0; i < 12; i++) {
        if (cloudCell(cell, thr) > 0.5) { hit = t; break; }
        if (tMax.x < tMax.y) {
            t = tMax.x; tMax.x += tDelta.x; cell.x += stp.x; n = vec3(-stp.x, 0.0, 0.0);
        } else {
            t = tMax.y; tMax.y += tDelta.y; cell.y += stp.y; n = vec3(0.0, 0.0, -stp.y);
        }
        if (t > len) break;
    }
    if (hit < 0.0) return vec4(0.0);

    float sunH = sunD.y;
    float day = dayFactor(sunH);
    vec3 lightD = mix(moonD, sunD, smoothstep(-0.05, 0.10, sunH));
    float side = saturate(dot(n, lightD) * 0.5 + 0.5);
    /* bottoms are the soft base tone, sides catch the sun or moon */
    float lit = (n.y < -0.5) ? 0.35 + 0.25 * saturate(hit / len) : 0.45 + 0.55 * side;

    float tw = twilightFactor(sunH);
    vec3 sunC = sunColorAt(sunH);
    vec3 dayCol = mix(vec3(0.42, 0.48, 0.66), sunC * 1.05 + vec3(0.08, 0.10, 0.16), lit);
    dayCol += vec3(1.0, 0.45, 0.30) * tw * pow(max(dot(d, sunD), 0.0), 3.0) * 0.7;
    float mg = pow(max(dot(d, moonD), 0.0), 8.0);
    vec3 nightCol = mix(vec3(0.010, 0.014, 0.040), vec3(0.060, 0.085, 0.190), lit)
                  + vec3(0.20, 0.25, 0.48) * mg * 0.30;
    vec3 col = mix(nightCol * NIGHT_VISIBILITY, dayCol, day);
    col = mix(col, vec3(luma(col)) * 0.7, rainStrength * 0.6);
    return vec4(col, fade * mix(0.72, 0.85, day));
}

'''
open(p, 'w').write(a[:s] + new + a[e:])

edit(p, [
 ('c += duskCol * dusk * side * pow(1.0 - saturate(d.y), 4.0) * 0.85;',
  'c += duskCol * dusk * side * pow(1.0 - saturate(d.y), 4.0) * smoothstep(-0.30, 0.02, d.y) * 0.85;\n    /* below the horizon the night sky deepens instead of staying one flat band */\n    c *= 1.0 - 0.55 * (1.0 - day) * smoothstep(0.0, 0.45, -d.y);'),
 ('vec3 fd = normalize(vec3(d.x, mix(d.y, 0.0, 0.75), d.z));',
  '/* below the horizon use the exact sky colour, so the world edge has no seam */\n    vec3 fd = normalize(vec3(d.x, d.y > 0.0 ? d.y * 0.25 : d.y, d.z));'),
 ('float nightAmt = night * open * horizonFade * rainDim;', 'float nightAmt = night * open * rainDim;'),
])
edit('shaders/lib/nightsky.glsl', [
 ('if (d.y <= 0.0) return vec3(0.0);\n    float t = frameTimeCounter;', 'if (d.y <= -0.30) return vec3(0.0);\n    float t = frameTimeCounter;'),
 ('float above = smoothstep(0.0, 0.10, d.y);', 'float above = smoothstep(-0.30, 0.08, d.y);'),
])
