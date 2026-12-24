import pathlib,re
def sub(f,old,new,c=1):
    p=pathlib.Path(f);s=p.read_text();assert old in s,(f,old);p.write_text(s.replace(old,new,c))
L='shaders/lib/';A=L+'atmos.glsl';C=L+'composite.fsh'

# ---- sky moves to a deferred pass so glass, water and rain blend over it
src=pathlib.Path(C).read_text()
pathlib.Path(L+'sky.fsh').write_text('''/*
 * Celestia v2 — lib/sky.fsh
 * Purpose : deferred pass. Draws the sky into empty pixels BEFORE glass, water and
 *           rain are blended, so they sit on top of it.
 */
'''+src[src.index('#include'):src.index('void main()')]+'''void main() {
    vec3 color = texture2D(colortex0, texcoord).rgb;
    float depth = texture2D(depthtex0, texcoord).r;
    if (depth >= 1.0) {
        vec3 dirW = mat3(gbufferModelViewInverse) * normalize(viewPosFromDepth(texcoord, depth));
#if defined(DIM_END)
        color = renderSkyEnd(dirW);
#elif defined(DIM_NETHER)
        color = toLinear(fogColor);
#else
        color = renderSky(dirW, color);
#endif
    }
    FRAG_OUT = vec4(color, 1.0);
}
''')
sub(C,'    if (isSky) color = renderSkyEnd(dirW);\n','')
sub(C,'    if (isSky) color = fogCol;\n','')
sub(C,'    if (isSky) color = renderSky(dirW, color);\n','')
M='tools/make_programs.py'
sub(M,'for n in ("composite", "composite1",','for n in ("deferred", "composite", "composite1",')
sub(M,'    wr(ROOT / "composite.fsh", frag([], "/lib/composite.fsh", es=True))\n','''    wr(ROOT / "composite.fsh", frag([], "/lib/composite.fsh", es=True))
    wr(ROOT / "deferred.fsh", frag([], "/lib/sky.fsh", es=True))
''')
sub(M,'        wr(ROOT / folder / "composite.fsh", frag([], "/lib/composite.fsh", dim, es=True))\n','''        wr(ROOT / folder / "composite.fsh", frag([], "/lib/composite.fsh", dim, es=True))
        wr(ROOT / folder / "deferred.fsh", frag([], "/lib/sky.fsh", dim, es=True))
''')
for f in ('tools/generate_lang.py','tools/options.py'):
    p=pathlib.Path(f);s=p.read_text();p.write_text(s.replace('rain.depth=true','rain.depth=false'))

# ---- rain drops: soft and pale, never near-black
sub(L+'simple.fsh','    c.rgb *= BRIGHT;\n','''    c.rgb *= BRIGHT;
#if defined(WEATHER) && RAIN_EFFECTS == 1
    c.rgb = max(c.rgb, toLinear(vec3(0.62, 0.70, 0.84)) * clamp(luma(ambSky) * 1.6, 0.12, 0.85));
    c.a *= 0.75;
#endif
''')

# ---- clouds: thicker downwards, calmer in rain
sub(A,'const float THICK = 5.0;','const float THICK = 11.0;')
sub(A,'clamp(192.0 - cameraPosition.y, 40.0, 400.0)','clamp(186.0 - cameraPosition.y, 34.0, 400.0)')
sub(A,'rainStrength * 0.22;','rainStrength * 0.16;')

# ---- softer sun and moon
sub(A,'(disc * 14.0 + sunGlow)','(disc * 4.0 + sunGlow)')
sub(A,'* 22.0 / SUN_SIZE) * 0.55;','* 22.0 / SUN_SIZE) * 0.22;')
sub(A,'pow(cg, 5.0) * 0.30 + pow(cg, 40.0) * 0.80','pow(cg, 5.0) * 0.18 + pow(cg, 40.0) * 0.35')
sub(A,'pow(mg, 220.0) * 0.50 + pow(mg, 30.0) * 0.06','pow(mg, 220.0) * 0.20 + pow(mg, 30.0) * 0.025')
sub(A,'moonTex * 2.4 *','moonTex * 1.1 *')
sub(C,'vec3(0.20, 0.28, 0.60)','vec3(0.08, 0.12, 0.28)')
sub(C,'* vis * 0.35 * GODRAY_STRENGTH','* vis * 0.25 * GODRAY_STRENGTH')

# ---- coloured shadows
S=L+'shadow.glsl'
sub(S,'uniform sampler2D shadowtex1;\n','''uniform sampler2D shadowtex1;
#if COLORED_SHADOWS == 1
uniform sampler2D shadowtex0;    /* everything, glass included */
uniform sampler2D shadowcolor0;
#endif

/* one tap: white = lit, black = shadowed, tinted = light came through glass */
vec3 shadowTap(vec2 uv, float z) {
    float solid = step(z, texture2D(shadowtex1, uv).r);
#if COLORED_SHADOWS == 1
    if (solid > 0.0 && texture2D(shadowtex0, uv).r < z) {
        vec4 g = texture2D(shadowcolor0, uv);
        return mix(vec3(1.0), toLinear(g.rgb) * 1.5, saturate(g.a * 1.6));
    }
#endif
    return vec3(solid);
}
''')
sub(S,'float getShadow(','vec3 getShadow(')
sub(S,'sc.z > 1.0) return 1.0;','sc.z > 1.0) return vec3(1.0);')
sub(S,'float lit = 0.0;','vec3 lit = vec3(0.0);')
sub(S,'lit = step(z, texture2D(shadowtex1, sc.xy).r);','lit = shadowTap(sc.xy, z);')
sub(S,'lit += step(z, texture2D(shadowtex1, sc.xy + o).r);','lit += shadowTap(sc.xy + o, z);')
sub(S,'return mix(lit, 1.0, fade);','return mix(lit, vec3(1.0), fade);')
F=L+'lit.fsh'
sub(F,'float shadow = 1.0;','vec3 shadow = vec3(1.0);')
sub(F,'float direct = saturate(nl) * mix(1.0, shadow, SHADOW_STRENGTH) * gate;','vec3 direct = saturate(nl) * mix(vec3(1.0), shadow, SHADOW_STRENGTH) * gate;')
p=pathlib.Path(L+'uniforms.glsl');p.write_text(p.read_text().replace('const bool shadowtex1Nearest    = true;','const bool shadowtex1Nearest    = true;\nconst bool shadowtex0Nearest    = true;'))

# ---- bigger black hole with lensing
E=L+'endsky.glsl'
sub(E,'vec3(-0.62, 0.22, 0.75)','vec3(-0.62, 0.38, 0.75)')
s=pathlib.Path(E).read_text();a=s.index('vec3 endBlackHole');b=s.index('vec3 renderSkyEnd')
s=s[:a]+'''#define END_BH_R 0.125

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

'''+s[b:]
s=s.replace('vec3 renderSkyEnd(vec3 d) {\n','''vec3 renderSkyEnd(vec3 d) {
    vec3 viewDir = d;
#ifdef END_BLACK_HOLE
    d = endLens(d);
#endif
''').replace('c = endBlackHole(d, c);','c = endBlackHole(viewDir, c);')
pathlib.Path(E).write_text(s)

# ---- aurora across the middle of the sky
N=L+'nightsky.glsl'
s=pathlib.Path(N).read_text();a=s.index('// d must already be yawed');b=s.index('// One randomised event stream')
s=s[:a]+'''// Curtains on a layer overhead, running across the middle of the sky.
// d is already yawed by the per-night angle (cmYaw).
vec3 auroraColor(vec3 d, float t) {
    float vis = smoothstep(0.06, 0.30, d.y);
    if (vis <= 0.0) return vec3(0.0);
    vec2 p = d.xz / (d.y + 0.22);
    float pn = cmYaw * 91.7 + 3.0;
    float purple = 0.30 + 0.70 * hash11(pn);
    vec3 acc = vec3(0.0);
    for (int k = 0; k < AURORA_QUALITY; k++) {
        float fk = float(k);
        float side = (fk < 0.5) ? 0.0 : ((fk < 1.5) ? 0.75 : -0.75);
        float off = p.y - side - curtainWave(p.x * 1.4, fk * 1.9, t);
        float w = (off > 0.0) ? off * 3.2 : off * 9.0;      /* sharp hem, long soft side */
        float band = exp(-w * w);
        float rays = 0.25 + 0.75 * vnoise2(vec2(p.x * 9.0, t * 0.22 + fk * 5.0));
        float env = 0.35 + 0.65 * smoothstep(0.20, 0.70, vnoise2(vec2(p.x * 0.8 + t * 0.02, fk * 3.3 + 1.7)));
        vec3 col = mix(vec3(0.15, 1.0, 0.45), vec3(0.10, 0.85, 0.80), saturate(off * 3.0));
        col = mix(col, vec3(0.50, 0.28, 0.95), saturate(off * 2.2 - 0.3) * purple);
        acc += col * (band * rays * rays * env * (1.0 - 0.25 * fk));
    }
    acc *= vis * (1.0 - smoothstep(1.6, 3.2, abs(p.x))) * 1.6;
    return acc / (1.0 + acc);
}

'''+s[b:]
s=s.replace('(hash11(wd * 2.71 + 1.3) - 0.5) * 1.5;','(hash11(wd * 2.71 + 1.3) - 0.5) * 0.8;').replace('if (da.z < -0.03 && da.y > 0.02)','if (da.y > 0.06)')
pathlib.Path(N).write_text(s)

# ---- options: saturation 0.8 everywhere, coloured shadows toggle
o='tools/options.py'
sub(o,'("SATURATION", "1.1"','("SATURATION", "0.8"')
sub(o,'"PIXEL_SHADOWS"],','"PIXEL_SHADOWS", "COLORED_SHADOWS"],')
sub(o,'    # ---- sky\n','''    ("COLORED_SHADOWS", "1", S("0", "1"), "Colored Shadows",
     "Sunlight through stained glass casts its color. Cost: low to medium."),
    # ---- sky
''')
sub(o,'    "TONEMAP": {','    "COLORED_SHADOWS": {"0": "Off", "1": "On"},\n    "TONEMAP": {')
s=pathlib.Path(o).read_text();a=s.index('PROFILES = {')
t=s[a:].replace('MOTION_BLUR=0','MOTION_BLUR=0 SATURATION=0.8').replace('"LOW": "','"LOW": "COLORED_SHADOWS=0 ',1)
t=t.replace('"MEDIUM": "','"MEDIUM": "COLORED_SHADOWS=1 ').replace('"HIGH": "','"HIGH": "COLORED_SHADOWS=1 ')
pathlib.Path(o).write_text(s[:a]+t)
sub('CHANGELOG.md','### Changed\n','''### Fixed
- Glass, water and rain now blend over the sky (no more dark glass or dark rain).

### Changed
- Bigger black hole with lensing, overhead aurora, thicker clouds, softer sun and moon.
- Colored shadows. Saturation 0.8 on every profile.
''')
