"""One-time update: applies the rain, color and advanced-settings changes."""
import pathlib,re
def sub(f,old,new,c=1):
    p=pathlib.Path(f);s=p.read_text();assert s.count(old)>=1,(f,old);p.write_text(s.replace(old,new,c))
L='shaders/lib/'
sub(L+'uniforms.glsl','uniform float wetness;\n','uniform float wetness;\nuniform float thunderStrength;       /* Iris only, stays 0 elsewhere */\nuniform vec4 lightningBoltPosition;  /* Iris only */\n')
sub(L+'atmos.glsl','#include "/lib/nightsky.glsl"\n','''#include "/lib/nightsky.glsl"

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
''')
sub(L+'atmos.glsl','    ambSky = top * AMBIENT_STRENGTH;\n    ambGround = bottom * AMBIENT_STRENGTH;','''    top *= 1.0 - 0.35 * thunderStrength;
    float fl = lightningFlash();
    ambSky = top * AMBIENT_STRENGTH + vec3(0.75, 0.82, 1.0) * fl * 1.4;
    ambGround = bottom * AMBIENT_STRENGTH + vec3(0.75, 0.82, 1.0) * fl * 0.5;''')
sub(L+'atmos.glsl','vec3(0.85, 0.90, 1.00), r * 0.80);\n','vec3(0.85, 0.90, 1.00), r * 0.80);\n    c *= 1.0 - r * (0.35 + 0.25 * thunderStrength);\n')
sub(L+'atmos.glsl','    col = mix(col, vec3(luma(col)) * 0.7, rainStrength * 0.6);\n    return vec4(col, fade * mix(0.72, 0.85, day));','''    /* storm clouds: heavy slate grey, lit from inside by lightning */
    vec3 storm = vec3(0.085, 0.100, 0.135) * (0.55 + 0.75 * lit) * mix(0.12, 1.0, day);
    storm *= 1.0 - 0.45 * thunderStrength;
    col = mix(col, storm, rainStrength * 0.92);
    col += vec3(0.65, 0.72, 1.0) * lightningFlash() * (0.6 + lit);
    return vec4(col, fade * mix(mix(0.72, 0.85, day), 0.96, rainStrength));''')

sub(L+'shadow.glsl','    wp += normalW * (0.05 + (1.0 - nl) * 0.20);\n','''#if PIXEL_SHADOWS > 0
    /* one shadow value per block texel, like Vibrant Visuals: snap along the face only */
    vec3 ap = wp + cameraPosition;
    vec3 snapped = (floor(ap * float(PIXEL_SHADOWS) + normalW * 0.01) + 0.5) / float(PIXEL_SHADOWS);
    snapped += normalW * dot(ap - snapped, normalW);
    wp = snapped - cameraPosition;
#endif
    wp += normalW * (0.05 + (1.0 - nl) * 0.20);
''')
sub(L+'shadow.glsl','    float rot = ign(gl_FragCoord.xy) * TAU;\n','''  #if PIXEL_SHADOWS > 0
    float rot = 0.7;   /* per-pixel noise would break the flat texels */
  #else
    float rot = ign(gl_FragCoord.xy) * TAU;
  #endif
''')

sub(L+'lit.fsh','    vec3 color = albedo * (sunL * direct + amb + torch + minL);\n','''    torch *= 1.0 + 0.05 * sin(frameTimeCounter * 9.0) * sin(frameTimeCounter * 5.3);

    float wet = 0.0;
#if RAIN_EFFECTS == 1 && defined(TERRAIN) && !defined(DIM_END) && !defined(DIM_NETHER)
    wet = wetness * smoothstep(0.85, 0.97, sl) * smoothstep(0.6, 0.95, Nw.y);
    albedo *= 1.0 - 0.28 * wet;
#endif

    vec3 color = albedo * (sunL * direct + amb + torch + minL);

#if RAIN_EFFECTS == 1 && defined(TERRAIN) && !defined(DIM_END) && !defined(DIM_NETHER)
    if (wet > 0.01) {
        float F = 0.03 + 0.5 * pow(1.0 - saturate(dot(-normalize(viewPos), N)), 4.0);
        color += ambS * F * wet;
        /* pixelated splash rings where drops land, nearby only */
        float fadeD = 1.0 - smoothstep(12.0, 24.0, length(viewPos));
        if (fadeD > 0.0 && rainStrength > 0.01) {
            vec2 p = (floor(((gbufferModelViewInverse * vec4(viewPos, 1.0)).xz + cameraPosition.xz) * 16.0) + 0.5) / 16.0 * 2.5;
            vec2 c = floor(p);
            float h = hash12(c);
            float phase = fract(frameTimeCounter * 1.6 + h);
            vec2 centre = 0.3 + 0.4 * hash22(c + 7.0);
            float ring = 1.0 - smoothstep(0.04, 0.11, abs(length(p - c - centre) - phase * 0.3));
            color += (ambS + vec3(0.08)) * ring * (1.0 - phase) * rainStrength * wet * fadeD * 0.9;
        }
    }
#endif
''')
sub(L+'lit.fsh','    color += albedo * em * EMISSIVE_STRENGTH;\n','''    if (em > 0.0) {
        vec3 gp = (gbufferModelViewInverse * vec4(viewPos, 1.0)).xyz + cameraPosition;
        em *= 0.88 + 0.12 * sin(frameTimeCounter * 2.4 + gp.x * 1.7 + gp.z * 1.3 + gp.y);
    }
    color += albedo * em * EMISSIVE_STRENGTH;
''')

sub(L+'simple.vsh','    gl_Position = ftransform();\n','''#if defined(WEATHER) && RAIN_EFFECTS == 1
    /* slanted, gusting rain */
    vec4 vp = gl_ModelViewMatrix * gl_Vertex;
    vec3 rp = (gbufferModelViewInverse * vp).xyz;
    float gust = 0.7 + 0.3 * sin(frameTimeCounter * 0.9 + (rp.x + cameraPosition.x) * 0.15);
    rp.xz += vec2(0.16, 0.06) * rp.y * gust * (1.0 + 0.8 * thunderStrength);
    gl_Position = gl_ProjectionMatrix * (gbufferModelView * vec4(rp, 1.0));
#else
    gl_Position = ftransform();
#endif
''')
sub(L+'simple.fsh','#ifdef ALPHA_TEST\n','''#if defined(WEATHER) && RAIN_EFFECTS == 1
    /* rain is blue, snow is white: only rain gets the extra drops */
    vec4 base = texture2D(gtexture, texcoord);
    if (base.b - base.r > 0.08 || base.a < 0.05) {
        vec4 extra = texture2D(gtexture, texcoord * vec2(1.0, 1.7) + vec2(0.43, 0.27)) * glcolor;
        if (extra.b - extra.r > 0.05) {
            float a = max(c.a, extra.a * 0.7);
            c = vec4(mix(c.rgb, extra.rgb, step(c.a, 0.05)), a);
        }
        c.rgb = mix(c.rgb, vec3(0.72, 0.80, 0.92), 0.45);
        c.a *= 0.75;
    }
#endif
#ifdef ALPHA_TEST
''')
sub('tools/make_programs.py','vert([], "/lib/simple.vsh"))\n        wr(ROOT / f"gbuffers_{name}.fsh"','vert(["WEATHER"] if name == "weather" else [], "/lib/simple.vsh"))\n        wr(ROOT / f"gbuffers_{name}.fsh"')
sub('tools/make_programs.py','"weather": (["USE_TEXTURE", "USE_LIGHTSCALE"]','"weather": (["WEATHER", "USE_TEXTURE", "USE_LIGHTSCALE"]')

o='tools/options.py'
sub(o,'"SHADOW_STRENGTH"],','"SHADOW_STRENGTH", "PIXEL_SHADOWS"],')
sub(o,'"GODRAY_STRENGTH"],','"GODRAY_STRENGTH",\n                   "RAIN_EFFECTS", "LIGHTNING_FLASH"],')
sub(o,'    # ---- sky\n','''    ("PIXEL_SHADOWS", "16", S("0", "8", "16", "32"), "Pixel Shadows",
     "Snaps shadows to block pixels: 0 = smooth, 16 = matches vanilla textures. Cost: none."),
    # ---- sky
''')
sub(o,'    # ---- water\n','''    ("RAIN_EFFECTS", "1", S("0", "1"), "Rain Effects",
     "Slanted denser rain, splash rings and wet ground. Cost: low to medium."),
    ("LIGHTNING_FLASH", "1", S("0", "1"), "Lightning Flashes",
     "Flashes during thunderstorms (Iris only). Turn off if flashing lights bother you. Cost: none."),
    # ---- water
''')
sub(o,'    "TONEMAP": {','    "PIXEL_SHADOWS": {"0": "Off", "8": "Chunky", "16": "Vanilla", "32": "Fine"},\n    "RAIN_EFFECTS": {"0": "Off", "1": "On"},\n    "LIGHTNING_FLASH": {"0": "Off", "1": "On"},\n    "TONEMAP": {')
# 60 fps mobile defaults
for n,old,new in [("SHADOW_RES","2048","1536"),("SHADOW_DISTANCE","96.0","64.0"),("SKY_QUALITY","1","0")]:
    sub(o,f'("{n}", "{old}"',f'("{n}", "{new}"')
sub(o,'"MEDIUM": "SHADOW_RES=2048 SHADOW_DISTANCE=96.0 SHADOW_QUALITY=1 SKY_QUALITY=1','"MEDIUM": "SHADOW_RES=1536 SHADOW_DISTANCE=64.0 SHADOW_QUALITY=1 SKY_QUALITY=0')
sub(o,'"LOW": "SHADOW_RES=1024 SHADOW_DISTANCE=64.0','"LOW": "SHADOW_RES=1024 SHADOW_DISTANCE=48.0')
sub('tools/generate_lang.py','shadowBlockEntities=true','shadowBlockEntities=false') if 'shadowBlockEntities=true' in pathlib.Path('tools/generate_lang.py').read_text() else sub(o,'shadowBlockEntities=true','shadowBlockEntities=false')
o='tools/options.py'
sub(o,'("GODRAYS", "0"','("GODRAYS", "1"')
sub(o,'"CAMERA": ["MOTION_BLUR", "MOTION_BLUR_STRENGTH"],','''"CAMERA": ["MOTION_BLUR", "MOTION_BLUR_STRENGTH"],
    "ADVANCED": ["GODRAY_SAMPLES", "SHADOW_BIAS", "RAIN_SLANT", "RIPPLE_DISTANCE", "STORM_DARKNESS",
                 "FLICKER_STRENGTH", "RAINBOW", "SCHEME_STRENGTH", "VIBRANCE"],''')
sub(o,'"CAMERA": "Camera",','"CAMERA": "Camera",\n    "ADVANCED": "Advanced",')
sub(o,'"POST": ["BLOOM",','"POST": ["COLOR_SCHEME", "BLOOM",')
def opt(n,d,vals,label,text):
    return f'    ("{n}", "{d}", S({", ".join(chr(34)+v+chr(34) for v in vals.split())}), "{label}",\n     "{text}"),\n'
new=(opt("COLOR_SCHEME","1","0 1 2 3 4","Color Scheme","Overall look of the picture. Cost: none.")
 +opt("SCHEME_STRENGTH","1.0","0.5 0.75 1.0 1.25 1.5","Color Scheme Strength","How strong the color scheme is. Cost: none.")
 +opt("VIBRANCE","0.15","0.0 0.15 0.3 0.45","Vibrance","Lifts dull colors more than vivid ones. Cost: none.")
 +opt("GODRAY_SAMPLES","6","4 6 8 12 16","God Ray Samples","More samples give smoother rays. Cost: medium.")
 +opt("SHADOW_BIAS","1.0","0.5 1.0 1.5 2.0","Shadow Bias","Raise if surfaces show stripes. Cost: none.")
 +opt("RAIN_SLANT","1.0","0.0 0.5 1.0 1.5 2.0","Rain Slant","How far wind tilts the rain. Cost: none.")
 +opt("RIPPLE_DISTANCE","24.0","12.0 24.0 40.0","Splash Distance","How far splash rings are drawn. Cost: low.")
 +opt("STORM_DARKNESS","1.0","0.5 0.75 1.0","Storm Cloud Darkness","How much rain darkens the clouds. Cost: none.")
 +opt("FLICKER_STRENGTH","1.0","0.0 0.5 1.0 2.0","Torch Flicker","Amount of torch flicker. Cost: none.")
 +opt("RAINBOW","1","0 1","Rainbow","A rainbow opposite the sun after rain. Cost: low."))
sub(o,'    # ---- water\n',new+'    # ---- water\n')
sub(o,'    "TONEMAP": {','    "COLOR_SCHEME": {"0": "Natural", "1": "Celestia", "2": "Golden Hour", "3": "Frost", "4": "Pastel"},\n    "RAINBOW": {"0": "Off", "1": "On"},\n    "TONEMAP": {')
p=pathlib.Path(o);s=p.read_text()
a=s.index('PROFILES = {');h,t=s[:a],s[a:]
t=t.replace('GODRAYS=0','GODRAYS=1 GODRAY_SAMPLES=6').replace('GODRAYS=1 GODRAY_SAMPLES=6','GODRAYS=0 GODRAY_SAMPLES=4',1).replace('GODRAYS=1 MOTION','GODRAYS=1 GODRAY_SAMPLES=12 MOTION')
p.write_text(h+t)

C=L+'composite.fsh'
sub(C,'float vis = smoothstep(0.0, 0.15, sunD.y) * (1.0 - rainStrength);','''bool moonUp = sunD.y < -0.05;
        float vis = smoothstep(0.0, 0.15, moonUp ? moonDirW().y : sunD.y) * (1.0 - rainStrength);''')
sub(C,'vec4(sunPosition, 1.0)','vec4(moonUp ? moonPosition : sunPosition, 1.0)')
sub(C,'(suv - texcoord) / 8.0','(suv - texcoord) / float(GODRAY_SAMPLES)')
sub(C,'i < 8;','i < GODRAY_SAMPLES;')
sub(C,'acc /= 8.0;','acc /= float(GODRAY_SAMPLES);')
sub(C,'color += sunColorAt(sunD.y) * acc','vec3 rayCol = moonUp ? vec3(0.20, 0.28, 0.60) : sunColorAt(sunD.y);\n            color += rayCol * acc')

sub(L+'post.glsl','    vec3 c = encodeSRGB(lin);\n','''    float mx = max(lin.r, max(lin.g, lin.b));
    float mn = min(lin.r, min(lin.g, lin.b));
    lin = max(mix(vec3(luma(lin)), lin, 1.0 + VIBRANCE * (1.0 - saturate(mx - mn))), vec3(0.0));
    vec3 c = encodeSRGB(lin);
#if COLOR_SCHEME > 0
    float y = saturate(luma(c));
    float dk = (1.0 - y) * (1.0 - y);
    float hi = y * y;
  #if COLOR_SCHEME == 1
    vec3 tint = vec3(0.015, -0.010, 0.060) * dk + vec3(0.050, 0.022, -0.035) * hi;
  #elif COLOR_SCHEME == 2
    vec3 tint = vec3(0.035, 0.005, -0.015) * dk + vec3(0.065, 0.030, -0.045) * hi;
  #elif COLOR_SCHEME == 3
    vec3 tint = vec3(-0.020, 0.010, 0.050) * dk + vec3(-0.030, 0.005, 0.035) * hi;
  #else
    vec3 tint = vec3(0.060, 0.040, 0.070) * dk + vec3(0.010, -0.005, 0.010) * hi;
  #endif
    /* fade out at pure black and white so neither gets washed */
    c += tint * SCHEME_STRENGTH * smoothstep(0.0, 0.12, y) * (1.0 - smoothstep(0.92, 1.0, y));
#endif
''')

A=L+'atmos.glsl'
sub(A,'rainStrength * 0.92);','rainStrength * 0.92 * STORM_DARKNESS);')
sub(A,'    col = mix(col, cl.rgb, cl.a);\n    return col;','''#if RAINBOW == 1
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

    col = mix(col, cl.rgb, cl.a);
    return col;''')
sub(L+'shadow.glsl','(0.0004 + 0.0010 * (1.0 - nl))','(0.0004 + 0.0010 * (1.0 - nl)) * SHADOW_BIAS')
sub(L+'simple.vsh','rp.y * gust *','rp.y * gust * RAIN_SLANT *')
sub(L+'lit.fsh','torch *= 1.0 + 0.05 *','torch *= 1.0 + 0.05 * FLICKER_STRENGTH *')
sub(L+'lit.fsh','smoothstep(12.0, 24.0, length','smoothstep(RIPPLE_DISTANCE * 0.5, RIPPLE_DISTANCE, length')
c=pathlib.Path('CHANGELOG.md');s=c.read_text();i=s.index('## [')
c.write_text(s[:i]+"""## [Unreleased]

### Added
- Rain: slanted drops, splash rings, wet ground. Dark storm clouds and lightning flashes (Iris).
- God rays on by default, now with moon rays.
- Color schemes, rainbow after rain, pixel shadows, torch flicker and pulsing glow blocks.
- Advanced settings screen.

### Changed
- Mobile defaults: shadow map 1536, distance 64, low sky quality, no block-entity shadows.

"""+s[i:])
