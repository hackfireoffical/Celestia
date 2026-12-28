import pathlib
def sub(f,old,new):
    p=pathlib.Path(f); s=p.read_text(); assert s.count(old)==1,(f,old); p.write_text(s.replace(old,new))
o='tools/options.py'
sub(o,'    "END": ["END_NEBULA"','    "SNOW": ["SNOWFALL", "SNOW_COVER", "FROST_EDGE"],\n    "END": ["END_NEBULA"')
sub(o,'    "END": "The End",\n}','    "END": "The End",\n    "SNOW": "Cozy Snow",\n}')
sub(o,'    # ---- the end\n','''    # ---- snow
    ('SNOWFALL', '2', ['0', '1', '2', '3'], 'Falling Snow', 'Soft flakes drifting around you under open sky. Cost: low to medium.'),
    ('SNOW_COVER', '1', ['0', '1', '2'], 'Snow On Ground', 'Snow settles under open sky and melts near torches. Visual only. Cost: low.'),
    ('FROST_EDGE', '1', ['0', '1'], 'Frosty Screen Edges', 'Delicate frost in the screen corners outdoors. Cost: very low.'),
    # ---- the end
''')
sub(o,"VALUE_LABELS = {\n","""VALUE_LABELS = {
    'SNOWFALL': {'0': 'Off', '1': 'Flurries', '2': 'Cozy', '3': 'Blizzard'},
    'SNOW_COVER': {'0': 'Off', '1': 'Dusting', '2': 'Deep'},
    'FROST_EDGE': {'0': 'Off', '1': 'On'},
""")
sub(o,'"END": "5", "CREDITS": "6"}','"END": "5", "CREDITS": "6", "SNOW": "b"}')
sub(o,'_BASE += " FIREFLIES=0"','_BASE += " FIREFLIES=0 SNOWFALL=2 SNOW_COVER=1 FROST_EDGE=1"')
sub(o,'    "MAX_VERSTAPPEN": "",\n    "LOW": "",','    "MAX_VERSTAPPEN": "SNOWFALL=0 SNOW_COVER=0 FROST_EDGE=0",\n    "LOW": "SNOWFALL=1",')

pathlib.Path('shaders/lib/snow.glsl').write_text('''/*
 * Celestia v2 - lib/snow.glsl
 * Falling snow drawn on world-anchored planes, so flakes parallax as you walk
 * and hide behind blocks. Returns coverage 0..1.
 */
float snowPlane(vec2 p, float t, float px, float density) {
    p.y += frameTimeCounter * 0.8;
    p.x += sin(p.y * 0.9 + frameTimeCounter * 0.4) * 0.25;
    vec2 cell = floor(p / 0.8);
    float h = hash12(mod(cell, 960.0));
    if (h > density) return 0.0;
    vec2 c = (cell + 0.2 + 0.6 * hash22(mod(cell, 960.0) + 3.0)) * 0.8;
    c.x += 0.10 * sin(frameTimeCounter * 1.3 + h * 60.0);
    float r = max(0.028 + 0.040 * fract(h * 17.0), px);
    return smoothstep(r, r * 0.25, length(p - c));
}

float snowfall(vec3 dirW, float dist) {
    float density = (SNOWFALL == 1) ? 0.16 : ((SNOWFALL == 2) ? 0.34 : 0.62);
    vec3 cam = mod(cameraPosition, 768.0);
    vec3 d = dirW;
    d.x += 1.0e-5;
    d.z += 1.0e-5;
    float wind = (SNOWFALL == 3) ? frameTimeCounter * 2.4 : frameTimeCounter * 0.25;
    float sum = 0.0;
    for (int axis = 0; axis < 2; axis++) {
        float o = (axis == 0) ? cam.x : cam.z;
        float v = (axis == 0) ? d.x : d.z;
        float weight = smoothstep(0.15, 0.65, abs(v));
        if (weight <= 0.0) continue;
        float first = (v > 0.0) ? floor(o / 3.0) + 1.0 : ceil(o / 3.0) - 1.0;
        for (int i = 0; i < 4; i++) {
            float k = first + float(i) * sign(v);
            float t = (k * 3.0 - o) / v;
            if (t > dist || t > 20.0) break;
            vec3 hit = cam + d * t;
            vec2 p = (axis == 0) ? hit.zy : hit.xy;
            p.x += wind + mod(k, 256.0) * 1.37;
            float fade = smoothstep(0.4, 1.8, t) * (1.0 - smoothstep(9.0, 20.0, t));
            sum += snowPlane(p, t, t * 0.0016, density) * fade * weight;
        }
    }
    return saturate(sum);
}
''')

c='shaders/lib/composite.fsh'
sub(c,'#include "/lib/endsky.glsl"\n','#include "/lib/endsky.glsl"\n#if SNOWFALL > 0 && !defined(DIM_END) && !defined(DIM_NETHER)\n#include "/lib/snow.glsl"\n#endif\n')
sub(c,'    FRAG_OUT = vec4(color, 1.0);','''#if SNOWFALL > 0 && !defined(DIM_END) && !defined(DIM_NETHER)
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

    FRAG_OUT = vec4(color, 1.0);''')

l='shaders/lib/lit.fsh'
sub(l,'    float wet = 0.0;\n','''    float snow = 0.0;
#if SNOW_COVER > 0 && defined(TERRAIN) && !defined(DIM_END) && !defined(DIM_NETHER)
    vec3 snowP = (gbufferModelViewInverse * vec4(viewPos, 1.0)).xyz + mod(cameraPosition, 512.0);
    if (matId < MAT_EMIT_HI - 0.5 || matId > MAT_PORTAL + 0.5) {
        float drift = vnoise2(snowP.xz * 0.35) * 0.65 + vnoise2(floor(snowP.xz * 16.0) / 16.0 * 2.7) * 0.35;
        snow = smoothstep(0.82, 0.96, sl) * smoothstep(0.55, 0.95, Nw.y);
        snow *= (SNOW_COVER == 2) ? 0.96 : smoothstep(0.28, 0.62, drift);
        snow *= 1.0 - smoothstep(0.62, 0.85, bl);        /* torches melt it */
        if (matId > MAT_LEAVES - 0.5 && matId < MAT_PLANT + 0.5) snow *= 0.55;
        albedo = mix(albedo, vec3(0.74, 0.80, 0.90) * (0.93 + 0.07 * drift), snow);
    }
#endif

    float wet = 0.0;
''')
sub(l,'''    vec3 worldP = rel + mod(cameraPosition, 512.0);
''','''    vec3 worldP = rel + mod(cameraPosition, 512.0);
    if (snow > 0.3) {
        /* tiny ice crystals that twinkle as you move */
        float h = hash13(floor(worldP * 16.0 + 0.01));
        float tw = pow(0.5 + 0.5 * sin(h * 700.0 + dot(normalize(viewPos), vec3(31.0, 47.0, 23.0)) + frameTimeCounter * 1.5), 8.0);
        float near = 1.0 - smoothstep(10.0, 26.0, length(viewPos));
        color += (sunL * direct + torch + ambS * 0.6) * step(0.975, h) * tw * near * snow * 2.2;
    }
''')

sub('shaders/final.fsh','    o = funColor(o, texcoord, uv);\n','''#if FROST_EDGE == 1
    {
        float open = smoothstep(150.0, 230.0, float(eyeBrightnessSmooth.y));
        vec2 fp = (texcoord - 0.5) * 2.0;
        float edge = smoothstep(0.95, 1.38, length(fp));
        if (open * edge > 0.0) {
            vec2 n = texcoord * vec2(aspectRatio, 1.0);
            float ice = vnoise2(n * 22.0) * 0.55 + vnoise2(n * 61.0) * 0.45;
            float frost = smoothstep(0.62 - edge * 0.45, 0.95, ice) * edge * open;
            o = mix(o, vec3(0.80, 0.89, 1.0) * mix(1.0, 0.35, night), frost * 0.55);
        }
    }
#endif
    o = funColor(o, texcoord, uv);
''')
sub('CHANGELOG.md','## [2_1.6.1]','''## [2_1.7.0] - 2026-12-28

### Added
- Cozy Snow menu: falling snow (flurries, cozy, blizzard), snow on the ground with ice sparkles that melts near torches, and frosty screen edges.

---

## [2_1.6.1]''')
