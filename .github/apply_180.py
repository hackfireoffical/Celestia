import pathlib,re
def sub(f,a,b,c=1):
    p=pathlib.Path(f); s=p.read_text(); assert s.count(a)==c,(f,a,s.count(a)); p.write_text(s.replace(a,b))
F='shaders/lib/snow.glsl'
sub(F,"for (int i = 0; i < 4; i++) {","for (int i = 0; i < SNOW_PLANES; i++) {")
sub(F,"if (t > dist || t > 20.0) break;","if (t > dist || t > SNOW_REACH) break;")
sub(F,"smoothstep(9.0, 20.0, t)","smoothstep(SNOW_REACH * 0.5, SNOW_REACH, t)")
sub(F,"float snowPlane(","""/* fewer planes for lighter snow: the cost is per screen pixel */
#if SNOWFALL == 1
  #define SNOW_PLANES 2
  #define SNOW_REACH 10.0
#elif SNOWFALL == 2
  #define SNOW_PLANES 3
  #define SNOW_REACH 14.0
#else
  #define SNOW_PLANES 4
  #define SNOW_REACH 20.0
#endif

float snowPlane(""")
F='shaders/lib/lit.fsh'
sub(F,"""    if (matId < MAT_EMIT_HI - 0.5 || matId > MAT_PORTAL + 0.5) {
        float drift""","""    float open = smoothstep(0.82, 0.96, sl) * smoothstep(0.55, 0.95, Nw.y);
    if (open > 0.0 && (matId < MAT_EMIT_HI - 0.5 || matId > MAT_PORTAL + 0.5)) {
        float drift""")
sub(F,"snow = smoothstep(0.82, 0.96, sl) * smoothstep(0.55, 0.95, Nw.y);","snow = open;")
sub(F,"if (snow > 0.3) {","if (snow > 0.3 && dot(viewPos, viewPos) < 676.0) {")
# water: warp once, fewer octaves on the light sky quality
sub(F,"""float waveH(vec2 p, float t) {
    vec2 w = p + 0.6 * vec2(vnoise2(p * 0.23 + t * 0.11), vnoise2(p * 0.23 - t * 0.09 + 7.0));
    return vnoise2(w * 0.55 + vec2(t * 0.30, t * 0.17)) * 0.62
         + vnoise2(w * 1.35 - vec2(t * 0.42, -t * 0.27)) * 0.28
         + vnoise2(w * 3.60 + vec2(-t * 0.65, t * 0.80)) * 0.07;
}""","""vec2 waveWarp(vec2 p, float t) {
    return p + 0.6 * vec2(vnoise2(p * 0.23 + t * 0.11), vnoise2(p * 0.23 - t * 0.09 + 7.0));
}
float waveH(vec2 w, float t) {
    float h = vnoise2(w * 0.55 + vec2(t * 0.30, t * 0.17)) * 0.62
            + vnoise2(w * 1.35 - vec2(t * 0.42, -t * 0.27)) * 0.28;
  #if SKY_QUALITY > 0
    h += vnoise2(w * 3.60 + vec2(-t * 0.65, t * 0.80)) * 0.07;
  #endif
    return h;
}""")
sub(F,"""            float h0 = waveH(wp.xz, t);
            float hx = waveH(wp.xz + vec2(e, 0.0), t);
            float hz = waveH(wp.xz + vec2(0.0, e), t);""","""            vec2 w = waveWarp(wp.xz, t);
            float h0 = waveH(w, t);
            float hx = waveH(w + vec2(e, 0.0), t);
            float hz = waveH(w + vec2(0.0, e), t);""")
F='shaders/lib/shadow.glsl'
sub(F,"""    nl = saturate(nl);
    vec3 wp""","""    nl = saturate(nl);
    /* past the shadow distance everything is lit: skip all the texture reads */
    float fd = length(viewPos) / shadowDistance;
    if (fd >= 1.0) return vec3(1.0);
    vec3 wp""")
sub(F,"    float fd = length(viewPos) / shadowDistance;\n    float fade","    float fade")
sub('shaders/lib/uniforms.glsl',"const float shadowIntervalSize  = 2.0;","""const float shadowIntervalSize  = 2.0;
/* do not draw shadow casters beyond the shadow distance */
const float shadowDistanceRenderMul = 1.0;""")
F='shaders/lib/atmos.glsl'
sub(F,"""    vec3 c = mix(skyNightColor(d), skyDayColor(d, sunD), day);""","""    /* only work out the sky that is actually visible */
    vec3 c;
    if (day >= 1.0) c = skyDayColor(d, sunD);
    else if (day <= 0.0) c = skyNightColor(d);
    else c = mix(skyNightColor(d), skyDayColor(d, sunD), day);""")
# richer day sky
sub(F,"vec3 zenith  = mix(vec3(0.07, 0.24, 0.74)","vec3 zenith  = mix(vec3(0.05, 0.21, 0.70)")
sub(F,"""    c = mix(c, horizon * 0.55, saturate(-d.y * 2.0));
""","""    /* pale haze resting on the horizon */
    float low = sq(sq(1.0 - up));
    c = mix(c, vec3(0.72, 0.84, 0.95), sq(low) * 0.45 * (1.0 - tw));
    c = mix(c, horizon * 0.55, saturate(-d.y * 2.0));
""")
# sun
a=F; s=pathlib.Path(a).read_text()
i=s.index("    /* sun disc and glow */"); j=s.index("    /* vanilla moon quad")
s=s[:i]+"""    /* sun: soft-edged disc with a darker rim, warm corona and slow rays.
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

"""+s[j:]
# moon
i=s.index("    /* vanilla moon quad"); j=s.index("#if RAINBOW == 1",i)
s=s[:i]+"""    /* vanilla moon quad (phases, pixel look), tinted silver-blue, with a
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

"""+s[j:]
pathlib.Path(a).write_text(s)
# night extras: nothing to do when every night feature is off
sub('shaders/lib/nightsky.glsl',"""    if (d.y <= -0.30) return vec3(0.0);""","""#if !defined(STARS) && !defined(MILKY_WAY) && !defined(ANDROMEDA) && !defined(AURORA) && !defined(SHOOTING_STARS) && !defined(COMETS)
    return vec3(0.0);
#endif
    if (d.y <= -0.30) return vec3(0.0);""")

F='tools/options.py'
sub(F,'"MAX_VERSTAPPEN": "SNOWFALL=0 SNOW_COVER=0 FROST_EDGE=0",','''"MAX_VERSTAPPEN": "SNOWFALL=0 SNOW_COVER=0 FROST_EDGE=0 VIGNETTE=0.0 VIBRANCE=0.0 FLICKER_STRENGTH=0.0",''')
sub(F,'"LOW": "SNOWFALL=1",','''"LOW": ("SNOWFALL=0 SNOW_COVER=0 FROST_EDGE=0 LENS_FLARE=0 CLOUD_MERGE=0 SCREEN_DROPS=0 NETHER_HEAT=0 "
            "RAINBOW=0 FLICKER_STRENGTH=0.0 !AURORA !ANDROMEDA !COMETS"),''')
sub(F,'"MEDIUM": "FOLIAGE_SSS=1",','''"MEDIUM": ("SNOWFALL=1 FROST_EDGE=0 LENS_FLARE=0 SCREEN_DROPS=0 FOLIAGE_SSS=0 COLORED_SHADOWS=0 "
               "SHADOW_RES=1024 GODRAY_SAMPLES=4"),''')
# Real Life Mobile keeps its old look
sub(F,'"PIXEL_SHADOWS=0 !AURORA !ANDROMEDA !COMETS"))','''"PIXEL_SHADOWS=0 !AURORA !ANDROMEDA !COMETS "
    "SNOWFALL=2 FROST_EDGE=1 LENS_FLARE=1 SCREEN_DROPS=1 COLORED_SHADOWS=1 SHADOW_RES=1536 GODRAY_SAMPLES=6"))

# a fresh install starts on Medium
_MEDIUM = dict(t.split("=", 1) for t in PROFILES["MEDIUM"].split() if "=" in t)
OPTIONS = [(n, _MEDIUM.get(n, d) if v is not None else d, v, l, c) for n, d, v, l, c in OPTIONS]

# main menu: a few groups instead of one long list
GROUPS = {
    "G_LIGHT": ("Light & Shadows", "e", ["LIGHTING", "SHADOWS"]),
    "G_SKY": ("Sky & Weather", "b", ["SKY", "METEORS", "CLOUDS", "ATMOSPHERE", "SNOW"]),
    "G_WORLD": ("World & Dimensions", "a", ["WATER", "FOLIAGE", "EFFECTS", "END"]),
    "G_IMAGE": ("Image & Camera", "6", ["POST", "CAMERA", "ADVANCED"]),
    "G_REAL": ("Real Life (heavy)", "c", ["REALISM", "SURFACES"]),
}''')
F='tools/generate_lang.py'
sub(F,'''    out.append("screen = <profile> <empty> " + " ".join(f"[{s}]" for s in screens))''','''    grouped = {s for _l, _c, subs in O.GROUPS.values() for s in subs}
    top = list(O.GROUPS) + [s for s in screens if s not in grouped]
    out.append("screen = <profile> <empty> " + " ".join(f"[{s}]" for s in top))''')
sub(F,'''    out.append("")
    placed =''','''    for g, (_l, _c, subs) in O.GROUPS.items():
        out.append(f"screen.{g} = " + " ".join(f"[{s}]" for s in subs))
    out.append("")
    placed =''')
sub(F,'''    out.append("")
    for name, _d''','''    for g, (label, color, _s) in O.GROUPS.items():
        out.append(f"screen.{g}=\\u00a7{color}\\u00a7l{label}")
    out.append("")
    for name, _d''')
F='CHANGELOG.md'
sub(F,"## [2_1.7.0]","""## [2_1.8.0] - 2026-12-30

### Performance
- Falling snow draws fewer layers (Flurries 2, Cozy 3, Blizzard 4) and ground snow skips its noise where snow cannot settle.
- Shadows: no shadow reads past the shadow distance, and no shadow casters drawn beyond it.
- Water waves need about half the noise work on Low and Medium.
- The sky only calculates the day or night colour that is visible.
- Max Verstappen: no vignette, vibrance, torch flicker or empty night-sky pass.
- Low: no snow, frost, lens flare, lens raindrops, Nether heat, rainbow, cloud merging, aurora, Andromeda or comets.
- Medium: flurry snow, 1024 shadows without colour, no frost, lens flare, lens raindrops or leaf translucency.

### Changed
- A fresh install now starts on Medium.
- Settings are grouped: Light & Shadows, Sky & Weather, World & Dimensions, Image & Camera, Real Life, Fun, Credits.
- New sun with a darker rim, warm corona and soft rays.
- New silver-blue moon with a layered halo and faint ring that follow the moon phase.
- Deeper day sky with a pale horizon haze.

---

## [2_1.7.0]""")
