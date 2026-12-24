import pathlib
def sub(f,old,new,c=1):
    p=pathlib.Path(f);s=p.read_text();assert old in s,(f,old);p.write_text(s.replace(old,new,c))
L='shaders/lib/';o='tools/options.py'

sub(L+'uniforms.glsl','uniform int isEyeInWater;\n','uniform int isEyeInWater;\nuniform int heldBlockLightValue;\nuniform int heldBlockLightValue2;\n')
sub(L+'lit.fsh','    float b = bl * bl * bl;\n','''#if DYNAMIC_LIGHT == 1
    /* a held torch or lantern lights its surroundings, fading with distance */
    float held = float(max(heldBlockLightValue, heldBlockLightValue2));
    bl = max(bl, saturate((held - length(viewPos)) / 15.0));
#endif
    float b = bl * bl * bl;
''')

sub(L+'composite.fsh','    FRAG_OUT = vec4(color, 1.0);','''#if LENS_FLARE == 1 && !defined(DIM_END) && !defined(DIM_NETHER)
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

    FRAG_OUT = vec4(color, 1.0);''')

sub(o,'"EMISSIVE_STRENGTH"],','"EMISSIVE_STRENGTH", "DYNAMIC_LIGHT"],')
sub(o,'"GODRAY_STRENGTH",','"GODRAY_STRENGTH", "LENS_FLARE", "LENS_FLARE_STRENGTH",')
sub(o,'    # ---- shadows\n','''    ("DYNAMIC_LIGHT", "1", S("0", "1"), "Dynamic Held Light",
     "Torches and lanterns in your hand light up the area. Cost: low."),
    # ---- shadows
''')
sub(o,'    # ---- water\n','''    ("LENS_FLARE", "1", S("0", "1"), "Lens Flare", "Flare from the sun and moon. Cost: low."),
    ("LENS_FLARE_STRENGTH", "1.0", S("0.5", "1.0", "1.5"), "Lens Flare Strength",
     "How bright the flare is. Cost: none."),
    # ---- water
''')
sub(o,'    "TONEMAP": {','    "DYNAMIC_LIGHT": {"0": "Off", "1": "On"},\n    "LENS_FLARE": {"0": "Off", "1": "On"},\n    "TONEMAP": {')

# profiles: every preset sets the same switches, so changing preset restores them
bools="SHADOWS STARS MILKY_WAY AURORA SHOOTING_STARS CLOUDS BLOOM WATER_WAVES WAVING END_NEBULA END_SATURN END_BLACK_HOLE".split()
full=" ".join(bools)+" PIXEL_SHADOWS=16 WATER_REFLECTION=1 RAIN_EFFECTS=1 LIGHTNING_FLASH=1 RAINBOW=1 COLOR_SCHEME=1 DYNAMIC_LIGHT=1 LENS_FLARE=1 "
for n in ("LOW","MEDIUM","HIGH"):
    sub(o,f'    "{n}": "',f'    "{n}": "{full}')
fast=" ".join("!"+b for b in bools)+(" SHADOW_RES=512 SHADOW_DISTANCE=48.0 SHADOW_QUALITY=0 COLORED_SHADOWS=0 PIXEL_SHADOWS=0"
      " SKY_QUALITY=0 GODRAYS=0 MOTION_BLUR=0 WATER_REFLECTION=0 RAIN_EFFECTS=0 LIGHTNING_FLASH=0 RAINBOW=0"
      " COLOR_SCHEME=0 DYNAMIC_LIGHT=0 LENS_FLARE=0 SATURATION=0.8")
sub(o,'PROFILES = {\n',f'PROFILES = {{\n    "MAX_VERSTAPPEN": "{fast}",\n')
sub(o,'PROFILE_LABELS = {','PROFILE_LABELS = {"MAX_VERSTAPPEN": "Max Verstappen (max FPS)", ')

# skip whole passes when their feature is off
extra="".join(f"program.{d}{p}.enabled={k}\n" for d in ("","world-1/","world1/") for p,k in (("shadow","SHADOWS"),("composite1","BLOOM")))
g='tools/generate_lang.py'
f=g if 'rain.depth=false' in pathlib.Path(g).read_text() else o
sub(f,'rain.depth=false\n','rain.depth=false\n'+extra)
sub('CHANGELOG.md','### Fixed\n','''### Added
- Dynamic held light, sun and moon lens flare, "Max Verstappen" maximum-FPS profile.

### Fixed
''')
