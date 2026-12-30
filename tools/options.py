"""Celestia v2 — single source of truth for every user-facing option.

tools/generate_lang.py turns this table into
  shaders/lib/options.glsl, shaders/shaders.properties, shaders/lang/en_us.lang

Each option: (name, default, values, label, comment)
  values == None  -> checkbox (default True/False)
  values == [...] -> slider / list; default must be one of them (as text)

Note: options that are OFF by default are value options (0/1), not commented-out
`//#define` flags: Iris failed to resolve a commented-out flag on a real device.
"""

SCREENS = {
    "REALISM": ["GOLDEN_LIGHT", "REAL_SKY", "CLOUD_STYLE", "CIRRUS", "CLOUD_SHADOWS", "VOL_LIGHT", "VOL_SAMPLES", "MIST",
                "AO", "SOFT_PENUMBRA", "FOLIAGE_SSS", "SURFACE_SHINE", "PUDDLES", "CAUSTICS", "ORE_GLOW",
                "AUTO_EXPOSURE", "SHARPEN", "DEPTH_OF_FIELD"],
    "SURFACES": ["AUTO_NORMALS", "BUMP_DEPTH", "PARALLAX", "LABPBR", "MATERIALS", "BOUNCE_LIGHT", "AERIAL",
                 "REAL_WATER", "TAA", "NIGHT_EYES"],
    "FUN": ["FUN_FILTER", "DISCO", "WORLD_CURVE", "JELLY_WORLD", "DIZZY", "BODYCAM", "CINEMA_BARS",
            "FILM_GRAIN", "WATER_COLOR",
            "LEAF_THEME", "SKY_THEME", "PARTICLES", "FIREFLIES", "FLASHLIGHT", "SONAR", "LAVA_FLOOR",
            "MIRROR_MODE", "UPSIDE_DOWN", "RAINBOW_VISION"],
    "LIGHTING": ["SUN_STRENGTH", "AMBIENT_STRENGTH", "NIGHT_VISIBILITY", "BLOCKLIGHT_STRENGTH",
                 "MIN_LIGHT", "FULLBRIGHT", "EMISSIVE_STRENGTH", "DYNAMIC_LIGHT"],
    "SHADOWS": ["SHADOWS", "SHADOW_RES", "SHADOW_DISTANCE", "SHADOW_QUALITY", "SHADOW_SOFTNESS",
                "SHADOW_STRENGTH", "PIXEL_SHADOWS", "COLORED_SHADOWS"],
    "SKY": ["SKY_QUALITY", "STARS", "STAR_DENSITY", "STAR_BRIGHTNESS", "MILKY_WAY", "AURORA",
            "AURORA_STRENGTH", "ANDROMEDA", "ANDROMEDA_OPACITY", "SUN_SIZE", "MOON_BRIGHTNESS"],
    "METEORS": ["SHOOTING_STARS", "METEOR_RATE", "METEOR_BRIGHTNESS", "COMETS", "COMET_RATE", "COMET_SIZE"],
    "CLOUDS": ["CLOUDS", "CLOUD_AMOUNT", "CLOUD_SPEED", "CLOUD_MERGE"],
    "EFFECTS": ["SCREEN_DROPS", "SCREEN_DROPS_AMOUNT", "NETHER_HEAT", "NETHER_EMBERS", "PORTAL_3D", "PORTAL_LAYERS"],
    "ATMOSPHERE": ["FOG_DENSITY", "GODRAYS", "GODRAY_STRENGTH", "LENS_FLARE", "LENS_FLARE_STRENGTH",
                   "RAIN_EFFECTS", "LIGHTNING_FLASH"],
    "WATER": ["WATER_WAVES", "WATER_WAVE_STRENGTH", "WATER_OPACITY", "WATER_REFLECTION"],
    "FOLIAGE": ["WAVING", "WAVE_AMOUNT"],
    "POST": ["COLOR_SCHEME", "BLOOM", "BLOOM_STRENGTH", "BLOOM_THRESHOLD", "EXPOSURE", "TONEMAP", "CONTRAST",
             "SATURATION", "TEMPERATURE", "VIGNETTE"],
    "CAMERA": ["MOTION_BLUR", "MOTION_BLUR_STRENGTH"],
    "ADVANCED": ["GODRAY_SAMPLES", "SHADOW_BIAS", "RAIN_SLANT", "RIPPLE_DISTANCE", "STORM_DARKNESS",
                 "FLICKER_STRENGTH", "RAINBOW", "SCHEME_STRENGTH", "VIBRANCE"],
    "SNOW": ["SNOWFALL", "SNOW_COVER", "FROST_EDGE"],
    "END": ["END_NEBULA", "END_SATURN", "END_BLACK_HOLE"],
    "CREDITS": ["CREDIT_AUTHOR", "CREDIT_LINK"],
}

SCREEN_LABELS = {
    "REALISM": "Real Life Graphics",
    "SURFACES": "Real Life Surfaces",
    "FUN": "Fun",
    "LIGHTING": "Lighting",
    "SHADOWS": "Shadows",
    "SKY": "Night & Day Sky",
    "METEORS": "Comets & Shooting Stars",
    "EFFECTS": "Rain Lens, Nether & Portals",
    "CREDITS": "Credits",
    "CLOUDS": "Clouds",
    "ATMOSPHERE": "Atmosphere",
    "WATER": "Water",
    "FOLIAGE": "Foliage",
    "POST": "Post-Processing & Colour",
    "CAMERA": "Camera",
    "ADVANCED": "Advanced",
    "END": "The End",
    "SNOW": "Cozy Snow",
}

S = lambda *v: [str(x) for x in v]

OPTIONS = [
    # ---- lighting
    ("SUN_STRENGTH", "1.0", S("0.5", "0.75", "1.0", "1.25", "1.5"), "Sun / Moon Light",
     "Strength of the direct sun and moon light. Cost: none."),
    ("AMBIENT_STRENGTH", "1.0", S("0.5", "0.75", "1.0", "1.25", "1.5"), "Sky Ambient Light",
     "Strength of the soft light from the sky that fills shadows. Cost: none."),
    ("NIGHT_VISIBILITY", "1.0", S("0.5", "0.75", "1.0", "1.5", "2.0"), "Night Visibility",
     "How bright moonlit nights are. Raise it if nights feel too dark. Cost: none."),
    ("BLOCKLIGHT_STRENGTH", "1.0", S("0.5", "0.75", "1.0", "1.5", "2.0"), "Torch Light Strength",
     "Strength of warm light from torches, lava and other light blocks. Cost: none."),
    ("MIN_LIGHT", "0.03", S("0.0", "0.015", "0.03", "0.05", "0.08"), "Minimum Light",
     "Lowest light level everywhere, so caves never turn pitch black. Cost: none."),
    ("FULLBRIGHT", "0", S("0", "1"), "Fullbright",
     "Lights up caves, nights and interiors so everything is clearly visible. Cost: none."),
    ("EMISSIVE_STRENGTH", "1.0", S("0.0", "0.5", "1.0", "1.5", "2.0"), "Glow Strength",
     "How strongly glowing blocks (lava, glowstone, lanterns, fire) shine and bloom. Cost: none."),
    ("DYNAMIC_LIGHT", "1", S("0", "1"), "Dynamic Held Light",
     "Torches and lanterns in your hand light up the area. Cost: low."),
    # ---- shadows
    ("SHADOWS", True, None, "Shadows",
     "Real-time sun and moon shadows. The biggest cost in the pack. Cost: high."),
    ("SHADOW_RES", "1536", S("512", "1024", "1536", "2048", "3072", "4096"), "Shadow Resolution",
     "Sharpness of shadows. Higher uses more GPU and memory. Cost: medium to high."),
    ("SHADOW_DISTANCE", "64.0", S("48.0", "64.0", "96.0", "128.0", "160.0"), "Shadow Distance",
     "How far from you shadows are drawn, in blocks. Cost: low."),
    ("SHADOW_QUALITY", "1", S("0", "1", "2"), "Shadow Softness Quality",
     "Number of samples per shadow pixel: 0 = 1 hard tap, 1 = 4 taps, 2 = 8 taps. Cost: medium."),
    ("SHADOW_SOFTNESS", "1.0", S("0.5", "1.0", "1.5", "2.0"), "Shadow Blur",
     "Width of the shadow edge. Needs Shadow Softness Quality 1 or higher. Cost: none."),
    ("SHADOW_STRENGTH", "0.9", S("0.5", "0.7", "0.9", "1.0"), "Shadow Darkness",
     "How dark shadows are. Cost: none."),
    ("PIXEL_SHADOWS", "16", S("0", "8", "16", "32"), "Pixel Shadows",
     "Snaps shadows to block pixels: 0 = smooth, 16 = matches vanilla textures. Cost: none."),
    ("COLORED_SHADOWS", "1", S("0", "1"), "Colored Shadows",
     "Sunlight through stained glass casts its color. Cost: low to medium."),
    # ---- sky
    ("SKY_QUALITY", "0", S("0", "1", "2"), "Sky Quality",
     "Detail of the night sky, aurora and Milky Way: 0 = fast, 1 = balanced, 2 = best. Cost: low to medium."),
    ("STARS", True, None, "Stars", "Twinkling coloured stars with soft glow. Cost: low."),
    ("STAR_DENSITY", "1.0", S("0.5", "0.75", "1.0", "1.5", "2.0"), "Star Density",
     "How many stars fill the night sky. Cost: none."),
    ("STAR_BRIGHTNESS", "1.0", S("0.5", "0.75", "1.0", "1.5", "2.0"), "Star Brightness",
     "How bright stars and their halos are. Cost: none."),
    ("MILKY_WAY", True, None, "Milky Way", "A soft galaxy band across the night sky. Cost: low."),
    ("AURORA", True, None, "Aurora", "Slow violet and green ribbons of light in the night sky. Cost: medium."),
    ("AURORA_STRENGTH", "1.0", S("0.5", "0.75", "1.0", "1.5", "2.0"), "Aurora Strength",
     "Brightness of the aurora. Cost: none."),
    ("SHOOTING_STARS", True, None, "Shooting Stars", "Quick meteors streak across the night sky. Cost: low."),
    ("SUN_SIZE", "1.0", S("0.5", "0.75", "1.0", "1.5", "2.0"), "Sun Size",
     "Size of the round sun disc and its glow. Cost: none."),
    ("MOON_BRIGHTNESS", "1.0", S("0.5", "1.0", "1.5", "2.0"), "Moon Brightness",
     "How bright the moon and its halo are. Cost: none."),
    # ---- clouds
    ("CLOUDS", True, None, "Clouds", "Soft procedural clouds lit by the sun, moon and sunset. Cost: low to medium."),
    ("CLOUD_AMOUNT", "0.45", S("0.2", "0.3", "0.45", "0.6", "0.8"), "Cloud Amount",
     "How much of the sky is covered. Cost: none."),
    ("CLOUD_SPEED", "1.0", S("0.0", "0.5", "1.0", "2.0", "4.0"), "Cloud Speed",
     "How fast clouds drift. Cost: none."),
    # ---- atmosphere
    ("FOG_DENSITY", "1.0", S("0.0", "0.5", "1.0", "1.5", "2.0"), "Fog Density",
     "Distance haze that blends terrain into the sky. 0 turns haze off (the distance edge fog stays). Cost: none."),
    ("GODRAYS", "1", S("0", "1"), "God Rays", "Light shafts from the sun through gaps in terrain. Cost: medium."),
    ("GODRAY_STRENGTH", "1.0", S("0.5", "0.75", "1.0", "1.5", "2.0"), "God Ray Strength",
     "Brightness of the light shafts. Cost: none."),
    ("RAIN_EFFECTS", "1", S("0", "1"), "Rain Effects",
     "Slanted denser rain, splash rings and wet ground. Cost: low to medium."),
    ("LIGHTNING_FLASH", "1", S("0", "1"), "Lightning Flashes",
     "Flashes during thunderstorms (Iris only). Turn off if flashing lights bother you. Cost: none."),
    ("COLOR_SCHEME", "1", S("0", "1", "2", "3", "4"), "Color Scheme",
     "Overall look of the picture. Cost: none."),
    ("SCHEME_STRENGTH", "1.0", S("0.5", "0.75", "1.0", "1.25", "1.5"), "Color Scheme Strength",
     "How strong the color scheme is. Cost: none."),
    ("VIBRANCE", "0.15", S("0.0", "0.15", "0.3", "0.45"), "Vibrance",
     "Lifts dull colors more than vivid ones. Cost: none."),
    ("GODRAY_SAMPLES", "6", S("4", "6", "8", "12", "16"), "God Ray Samples",
     "More samples give smoother rays. Cost: medium."),
    ("SHADOW_BIAS", "1.0", S("0.5", "1.0", "1.5", "2.0"), "Shadow Bias",
     "Raise if surfaces show stripes. Cost: none."),
    ("RAIN_SLANT", "1.0", S("0.0", "0.5", "1.0", "1.5", "2.0"), "Rain Slant",
     "How far wind tilts the rain. Cost: none."),
    ("RIPPLE_DISTANCE", "24.0", S("12.0", "24.0", "40.0"), "Splash Distance",
     "How far splash rings are drawn. Cost: low."),
    ("STORM_DARKNESS", "1.0", S("0.5", "0.75", "1.0"), "Storm Cloud Darkness",
     "How much rain darkens the clouds. Cost: none."),
    ("FLICKER_STRENGTH", "1.0", S("0.0", "0.5", "1.0", "2.0"), "Torch Flicker",
     "Amount of torch flicker. Cost: none."),
    ("RAINBOW", "1", S("0", "1"), "Rainbow",
     "A rainbow opposite the sun after rain. Cost: low."),
    ("LENS_FLARE", "1", S("0", "1"), "Lens Flare", "Flare from the sun and moon. Cost: low."),
    ("LENS_FLARE_STRENGTH", "1.0", S("0.5", "1.0", "1.5"), "Lens Flare Strength",
     "How bright the flare is. Cost: none."),
    # ---- water
    ("WATER_WAVES", True, None, "Water Waves", "Moving ripples on the water surface. Cost: low."),
    ("WATER_WAVE_STRENGTH", "1.0", S("0.5", "1.0", "1.5", "2.0"), "Wave Strength",
     "How choppy the water looks. Cost: none."),
    ("WATER_OPACITY", "0.55", S("0.35", "0.45", "0.55", "0.7", "0.85"), "Water Opacity",
     "How see-through water is. Cost: none."),
    ("WATER_REFLECTION", "2", S("0", "1", "2"), "Water Reflections",
     "Off, sky only, or realistic: blocks and lights reflect and the floor bends through the waves. Cost: medium."),
    # ---- foliage
    ("WAVING", True, None, "Waving Plants & Leaves", "Wind sways grass, flowers and leaves. Cost: low."),
    ("WAVE_AMOUNT", "1.0", S("0.5", "1.0", "1.5", "2.0"), "Wind Strength",
     "How far plants and leaves sway. Cost: none."),
    # ---- post
    ("BLOOM", True, None, "Bloom", "Soft glow around bright things: stars, the moon, torches, lava. Cost: medium."),
    ("BLOOM_STRENGTH", "0.35", S("0.1", "0.2", "0.35", "0.5", "0.75", "1.0"), "Bloom Strength",
     "How strong the glow is. Cost: none."),
    ("BLOOM_THRESHOLD", "1.0", S("0.6", "0.8", "1.0", "1.2", "1.5"), "Bloom Threshold",
     "How bright something must be to glow. Lower makes more things glow. Cost: none."),
    ("EXPOSURE", "1.0", S("0.6", "0.8", "1.0", "1.2", "1.5", "2.0"), "Exposure",
     "Overall brightness of the image. Cost: none."),
    ("TONEMAP", "0", S("0", "1", "2", "3"), "Tone Mapping",
     "How bright light is squeezed onto the screen: Soft Filmic, ACES or Reinhard. Cost: none."),
    ("CONTRAST", "1.05", S("0.9", "1.0", "1.05", "1.1", "1.2"), "Contrast",
     "Difference between dark and bright. Cost: none."),
    ("SATURATION", "0.8", S("0.8", "0.9", "1.0", "1.1", "1.2", "1.3"), "Saturation",
     "Colour intensity. Cost: none."),
    ("TEMPERATURE", "0.0", S("-0.2", "-0.1", "0.0", "0.1", "0.2"), "Colour Temperature",
     "Negative is cooler and bluer, positive is warmer. Cost: none."),
    ("VIGNETTE", "0.2", S("0.0", "0.1", "0.2", "0.3", "0.45"), "Vignette",
     "Darkens the screen corners. Cost: none."),
    # ---- camera
    ("MOTION_BLUR", "0", S("0", "1"), "Motion Blur", "Light camera motion blur so turning feels smooth. Cost: low to medium."),
    ("MOTION_BLUR_STRENGTH", "0.6", S("0.3", "0.6", "1.0", "1.5"), "Motion Blur Strength",
     "How long the blur trails are. Cost: none."),
    ("METEOR_RATE", "2", S("1", "2", "3"), "Shooting Star Frequency", "How often shooting stars appear. Cost: none."),
    ("METEOR_BRIGHTNESS", "1.0", S("0.5", "1.0", "1.5", "2.0"), "Shooting Star Brightness", "Brightness of shooting stars. Cost: none."),
    ("COMETS", True, None, "Comets", "Rare, slow comets with a warm dust tail. Cost: low."),
    ("COMET_RATE", "1", S("1", "2", "3"), "Comet Frequency", "How often comets appear. Always rarer than shooting stars."),
    ("COMET_SIZE", "1.0", S("0.75", "1.0", "1.5", "2.0"), "Comet Size", "Thickness of comet heads and tails. Cost: none."),
    ("ANDROMEDA", True, None, "Andromeda Galaxy", "A small tilted spiral galaxy. Cost: very low."),
    ("ANDROMEDA_OPACITY", "0.6", S("0.3", "0.45", "0.6", "0.8"), "Andromeda Opacity", "How solid Andromeda looks. Cost: none."),
    ("CLOUD_MERGE", "1", S("0", "1"), "Storm Cloud Merging", "Clouds merge into one deck in rain, then break into small pieces. Cost: low."),
    ("SCREEN_DROPS", "1", S("0", "1"), "Raindrops on Screen", "Droplets on the lens while you stand in the rain. Cost: low, only in rain."),
    ("SCREEN_DROPS_AMOUNT", "1.0", S("0.5", "1.0", "1.5"), "Raindrop Amount", "How many droplets hit the screen."),
    ("NETHER_HEAT", "1", S("0", "1"), "Nether Heat Haze", "Shimmering hot air in the Nether. Cost: low."),
    ("NETHER_EMBERS", "1", S("0", "1"), "Nether Embers", "Glowing embers rising through the air. Cost: low."),
    ("PORTAL_3D", "1", S("0", "1"), "3D Portals", "Portals with real parallax depth. Cost: low, only on portal pixels."),
    ("PORTAL_LAYERS", "4", S("2", "3", "4", "6"), "Portal Depth Layers", "More layers look deeper."),
    ("CREDIT_AUTHOR", "0", S("0"), "Celestia Shaders by HackFire", "Decoration only."),
    ("CREDIT_LINK", "0", S("0"), "github.com/hackfireoffical/Celestia", "Decoration only."),
    ('REAL_SKY', '0', ['0', '1'], 'Physical Sky', 'Air-scattering sky with natural sun colours. Cost: low.'),
    ('CLOUD_STYLE', '0', ['0', '1'], 'Cloud Style', 'Blocky Celestia clouds or soft volumetric clouds. Realistic cost: high.'),
    ('CIRRUS', '0', ['0', '1'], 'High Wispy Clouds', 'Thin feathery clouds far above. Cost: low.'),
    ('CLOUD_SHADOWS', '0', ['0', '1'], 'Cloud Shadows', 'Clouds drift shade across the land. Cost: low.'),
    ('VOL_LIGHT', '0', ['0', '1'], 'Volumetric Light', 'Real sun shafts through leaves and windows. Needs Shadows. Cost: high.'),
    ('VOL_SAMPLES', '12', ['8', '12', '16', '24', '32'], 'Volumetric Samples', 'Smoothness of the shafts. Cost: high.'),
    ('MIST', '1.0', ['0.5', '1.0', '1.5', '2.0'], 'Air Mist', 'Thickness of the air that catches light, more at sunrise.'),
    ('AO', '0', ['0', '1', '2'], 'Ambient Occlusion', 'Soft contact shading in corners and under leaves. Cost: medium.'),
    ('SOFT_PENUMBRA', '0', ['0', '1'], 'Realistic Soft Shadows', 'Sharp near the caster, soft further away. Cost: medium.'),
    ('FOLIAGE_SSS', '1', ['0', '1'], 'Sunlit Leaves', 'Sunlight shines through leaves and grass. Cost: low.'),
    ('SURFACE_SHINE', '0', ['0', '1'], 'Surface Shine', 'Sun glints and grazing sheen on blocks. Cost: low.'),
    ('PUDDLES', '0', ['0', '1'], 'Rain Puddles', 'Reflective puddles with ripples. Cost: medium, only in rain.'),
    ('CAUSTICS', '0', ['0', '1'], 'Underwater Caustics', 'Dancing light on the sea floor while diving. Cost: low.'),
    ('ORE_GLOW', '0', ['0', '1'], 'Glowing Ores', 'Ore flecks glint and glow. Cost: very low.'),
    ('AUTO_EXPOSURE', '0', ['0', '1'], 'Eye Adaptation', 'Brightens dark places like your eyes do. Cost: none.'),
    ('SHARPEN', '0.0', ['0.0', '0.25', '0.5'], 'Sharpening', 'Crisper detail. Cost: low.'),
    ('DEPTH_OF_FIELD', '0', ['0', '1'], 'Depth of Field', 'Camera focus blur. Cost: medium.'),
    ('FUN_FILTER', '0', ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9', '10', '11', '12', '13', '14'], 'Screen Filter', 'Silly full-screen looks.'),
    ('DISCO', '0', ['0', '1'], 'Disco World', 'Coloured party lights on the ground. Flashing colours.'),
    ('WORLD_CURVE', '0', ['0', '1', '2'], 'Tiny Planet', 'Bends the world like a little planet.'),
    ('JELLY_WORLD', '0', ['0', '1'], 'Jelly World', 'Everything wobbles.'),
    ('DIZZY', '0', ['0', '1'], 'Dizzy Screen', 'The view sways. Skip if you get motion sick.'),
    ('BODYCAM', '0', ['0', '1'], 'Bodycam Lens', 'Wide fisheye with colour fringes.'),
    ('CINEMA_BARS', '0', ['0', '1'], 'Cinema Bars', 'Black movie bars.'),
    ('FILM_GRAIN', '0', ['0', '1'], 'Film Grain', 'Old camera noise.'),
    ('WATER_COLOR', '0', ['0', '1', '2', '3'], 'Water Flavour', 'Change what the sea looks like.'),
    ('AUTO_NORMALS', '0', ['0', '1'], '3D Block Textures', 'Gives stone, bark and soil real relief from their own texture. Cost: medium.'),
    ('BUMP_DEPTH', '1.0', ['0.5', '1.0', '1.5', '2.0'], 'Relief Strength', 'How deep the relief looks.'),
    ('PARALLAX', '0', ['0', '1', '2'], 'Deep Parallax', 'Texture depth that shifts as you move. Cost: high.'),
    ('LABPBR', '0', ['0', '1'], 'PBR Resource Pack', 'Use the normal and shine maps of a labPBR resource pack.'),
    ('MATERIALS', '0', ['0', '1'], 'Real Materials', 'Metal, ice and polished blocks reflect the sky. Cost: low.'),
    ('BOUNCE_LIGHT', '0', ['0', '1'], 'Bounced Light', 'Sunlit ground and walls tint what is near them. Cost: high.'),
    ('AERIAL', '0', ['0', '1'], 'Distance Air & Mist', 'Blue haze far away and low mist at dawn. Cost: low.'),
    ('REAL_WATER', '0', ['0', '1'], 'Detailed Water', 'Fine ripples and shore foam. Cost: low to medium.'),
    ('TAA', '0', ['0', '1'], 'Smooth Edges (TAA)', 'Removes shimmer and jagged edges. Cost: medium.'),
    ('NIGHT_EYES', '0', ['0', '1'], 'Human Night Sight', 'Colours fade in the dark, as to real eyes. Cost: none.'),
    ('GOLDEN_LIGHT', '0', ['0', '1', '2'], 'Golden Sunlight', 'Warm rich sun, deeper shade, brighter shafts. Cost: very low.'),
    ('LEAF_THEME', '0', ['0', '1', '2', '3', '4'], 'Season Paint', 'Repaint leaves and grass.'),
    ('SKY_THEME', '0', ['0', '1', '2', '3'], 'Sky Theme', 'Swap the sky for something strange.'),
    ('PARTICLES', '0', ['0', '1', '2', '3'], 'Floating Particles', 'Petals, snow or embers around you. Cost: medium.'),
    ('FIREFLIES', '0', ['0', '1'], 'Fireflies', 'Little lights at dusk and night. Cost: medium.'),
    ('FLASHLIGHT', '0', ['0', '1'], 'Flashlight', 'A torch beam from your eyes, visual only.'),
    ('SONAR', '0', ['0', '1'], 'Sonar Pulse', 'Rings of light sweep out from you.'),
    ('LAVA_FLOOR', '0', ['0', '1'], 'Floor Is Lava', 'Glowing cracks on the ground, visual only.'),
    ('MIRROR_MODE', '0', ['0', '1', '2'], 'Mirror Tricks', 'Mirror or kaleidoscope view.'),
    ('UPSIDE_DOWN', '0', ['0', '1'], 'Upside Down', 'Flips the world. The HUD stays upright.'),
    ('RAINBOW_VISION', '0', ['0', '1'], 'Rainbow Vision', 'Colours slowly cycle.'),
    # ---- snow
    ('SNOWFALL', '2', ['0', '1', '2', '3'], 'Falling Snow', 'Soft flakes drifting around you under open sky. Cost: low to medium.'),
    ('SNOW_COVER', '1', ['0', '1', '2'], 'Snow On Ground', 'Snow settles under open sky and melts near torches. Visual only. Cost: low.'),
    ('FROST_EDGE', '1', ['0', '1'], 'Frosty Screen Edges', 'Delicate frost in the screen corners outdoors. Cost: very low.'),
    # ---- the end
    ("END_NEBULA", True, None, "End Nebula", "Violet and teal nebula clouds in the End sky. Cost: low."),
    ("END_SATURN", True, None, "End Ringed Planet",
     "A giant ringed planet with rings sweeping across the End sky. Cost: low."),
    ("END_BLACK_HOLE", True, None, "End Black Hole",
     "A black hole with a glowing accretion disc in the End sky. Cost: low."),
]

VALUE_LABELS = {
    'SNOWFALL': {'0': 'Off', '1': 'Flurries', '2': 'Cozy', '3': 'Blizzard'},
    'SNOW_COVER': {'0': 'Off', '1': 'Dusting', '2': 'Deep'},
    'FROST_EDGE': {'0': 'Off', '1': 'On'},
    'FIREFLIES': {'0': 'Off', '1': 'On'},
    'FLASHLIGHT': {'0': 'Off', '1': 'On'},
    'SONAR': {'0': 'Off', '1': 'On'},
    'LAVA_FLOOR': {'0': 'Off', '1': 'On'},
    'UPSIDE_DOWN': {'0': 'Off', '1': 'On'},
    'RAINBOW_VISION': {'0': 'Off', '1': 'On'},
    'GOLDEN_LIGHT': {'0': 'Off', '1': 'Warm', '2': 'Golden'},
    'LEAF_THEME': {'0': 'Normal', '1': 'Autumn', '2': 'Cherry', '3': 'Rainbow', '4': 'Frosted'},
    'SKY_THEME': {'0': 'Normal', '1': 'Synthwave', '2': 'Alien', '3': 'Candy'},
    'PARTICLES': {'0': 'Off', '1': 'Petals', '2': 'Snow', '3': 'Embers'},
    'MIRROR_MODE': {'0': 'Off', '1': 'Mirror', '2': 'Kaleidoscope'},
    'AUTO_NORMALS': {'0': 'Off', '1': 'On'},
    'LABPBR': {'0': 'Off', '1': 'On'},
    'MATERIALS': {'0': 'Off', '1': 'On'},
    'BOUNCE_LIGHT': {'0': 'Off', '1': 'On'},
    'AERIAL': {'0': 'Off', '1': 'On'},
    'REAL_WATER': {'0': 'Off', '1': 'On'},
    'TAA': {'0': 'Off', '1': 'On'},
    'NIGHT_EYES': {'0': 'Off', '1': 'On'},
    'PARALLAX': {'0': 'Off', '1': 'Fast', '2': 'Deep'},
    'REAL_SKY': {'0': 'Off', '1': 'On'},
    'CLOUD_STYLE': {'0': 'Blocky', '1': 'Realistic'},
    'CIRRUS': {'0': 'Off', '1': 'On'},
    'CLOUD_SHADOWS': {'0': 'Off', '1': 'On'},
    'VOL_LIGHT': {'0': 'Off', '1': 'On'},
    'SOFT_PENUMBRA': {'0': 'Off', '1': 'On'},
    'FOLIAGE_SSS': {'0': 'Off', '1': 'On'},
    'SURFACE_SHINE': {'0': 'Off', '1': 'On'},
    'PUDDLES': {'0': 'Off', '1': 'On'},
    'CAUSTICS': {'0': 'Off', '1': 'On'},
    'ORE_GLOW': {'0': 'Off', '1': 'On'},
    'AUTO_EXPOSURE': {'0': 'Off', '1': 'On'},
    'DEPTH_OF_FIELD': {'0': 'Off', '1': 'On'},
    'DISCO': {'0': 'Off', '1': 'On'},
    'JELLY_WORLD': {'0': 'Off', '1': 'On'},
    'DIZZY': {'0': 'Off', '1': 'On'},
    'BODYCAM': {'0': 'Off', '1': 'On'},
    'CINEMA_BARS': {'0': 'Off', '1': 'On'},
    'FILM_GRAIN': {'0': 'Off', '1': 'On'},
    'AO': {'0': 'Off', '1': 'Soft', '2': 'Detailed'},
    'FUN_FILTER': {'0': 'Off', '1': 'Retro CRT', '2': 'Film Noir', '3': 'Sepia', '4': 'Heat Vision', '5': 'Night Vision', '6': 'Comic Book', '7': 'Dream', '8': '8-Bit', '9': 'VHS Tape', '10': 'Handheld', '11': 'Vaporwave', '12': 'Neon Lines', '13': 'Oil Paint', '14': 'Negative'},
    'WORLD_CURVE': {'0': 'Off', '1': 'Planet', '2': 'Tiny Planet'},
    'WATER_COLOR': {'0': 'Normal', '1': 'Tropical', '2': 'Slime', '3': 'Grape Soda'},
    "FULLBRIGHT": {"0": "Off", "1": "On"},
    "PIXEL_SHADOWS": {"0": "Off", "8": "Chunky", "16": "Vanilla", "32": "Fine"},
    "RAIN_EFFECTS": {"0": "Off", "1": "On"},
    "LIGHTNING_FLASH": {"0": "Off", "1": "On"},
    "COLOR_SCHEME": {"0": "Natural", "1": "Celestia", "2": "Golden Hour", "3": "Frost", "4": "Pastel"},
    "RAINBOW": {"0": "Off", "1": "On"},
    "COLORED_SHADOWS": {"0": "Off", "1": "On"},
    "DYNAMIC_LIGHT": {"0": "Off", "1": "On"},
    "LENS_FLARE": {"0": "Off", "1": "On"},
    "TONEMAP": {"0": "Soft Filmic", "1": "ACES", "2": "Reinhard", "3": "Natural Film"},
    "SHADOW_QUALITY": {"0": "Fast (1 tap)", "1": "Soft (4 taps)", "2": "Smooth (8 taps)"},
    "SKY_QUALITY": {"0": "Low", "1": "Medium", "2": "High"},
    "WATER_REFLECTION": {"0": "Off", "1": "Sky", "2": "Realistic"},
    "GODRAYS": {"0": "Off", "1": "On"},
    "MOTION_BLUR": {"0": "Off", "1": "On"},
    "CLOUD_MERGE": {"0": "Off", "1": "On"},
    "SCREEN_DROPS": {"0": "Off", "1": "On"},
    "NETHER_HEAT": {"0": "Off", "1": "On"},
    "NETHER_EMBERS": {"0": "Off", "1": "On"},
    "PORTAL_3D": {"0": "Off", "1": "On"},
    "METEOR_RATE": {"1": "Calm", "2": "Frequent", "3": "Meteor Storm"},
    "COMET_RATE": {"1": "Rare", "2": "Sometimes", "3": "Often"},
    "CREDIT_AUTHOR": {"0": "\u00a7d\u2605"},
    "CREDIT_LINK": {"0": "\u00a79\u2605"},
}

PROFILE_LABELS = {"REAL_MOBILE": "\u00a7aReal Life Mobile", "REAL_LIFE": "\u00a7e\u00a7lReal Life (very heavy)", "MAX_VERSTAPPEN": "\u00a76\u00a7lMax Verstappen (max FPS)", "LOW": "\u00a7a\u00a7lLow (fastest)",
                  "MEDIUM": "\u00a7b\u00a7lMedium (recommended)", "HIGH": "\u00a7d\u00a7lHigh", "EXTREME": "\u00a74\u00a7lEXTREME"}

SCREEN_COLORS = {"REALISM": "e", "SURFACES": "6", "FUN": "d", "LIGHTING": "e", "SHADOWS": "7", "SKY": "b", "METEORS": "d", "CLOUDS": "f", "ATMOSPHERE": "3",
                 "EFFECTS": "c", "WATER": "9", "FOLIAGE": "a", "POST": "6", "CAMERA": "2", "ADVANCED": "8",
                 "END": "5", "CREDITS": "6", "SNOW": "b"}

PROFILES = {
    "MAX_VERSTAPPEN": "!SHADOWS !STARS !MILKY_WAY !AURORA !SHOOTING_STARS !CLOUDS !BLOOM !WATER_WAVES !WAVING !END_NEBULA !END_SATURN !END_BLACK_HOLE SHADOW_RES=512 SHADOW_DISTANCE=48.0 SHADOW_QUALITY=0 COLORED_SHADOWS=0 PIXEL_SHADOWS=0 SKY_QUALITY=0 GODRAYS=0 MOTION_BLUR=0 WATER_REFLECTION=0 RAIN_EFFECTS=0 LIGHTNING_FLASH=0 RAINBOW=0 COLOR_SCHEME=0 DYNAMIC_LIGHT=0 LENS_FLARE=0 SATURATION=0.8 !COMETS !ANDROMEDA SCREEN_DROPS=0 CLOUD_MERGE=0 NETHER_HEAT=0 NETHER_EMBERS=0 PORTAL_3D=0",
    "LOW": "SHADOWS STARS MILKY_WAY AURORA SHOOTING_STARS CLOUDS BLOOM WATER_WAVES WAVING END_NEBULA END_SATURN END_BLACK_HOLE PIXEL_SHADOWS=16 WATER_REFLECTION=1 RAIN_EFFECTS=1 LIGHTNING_FLASH=1 RAINBOW=1 COLOR_SCHEME=1 DYNAMIC_LIGHT=1 LENS_FLARE=1 COLORED_SHADOWS=0 SHADOW_RES=1024 SHADOW_DISTANCE=48.0 SHADOW_QUALITY=0 SKY_QUALITY=0 BLOOM_STRENGTH=0.35 GODRAYS=0 GODRAY_SAMPLES=4 MOTION_BLUR=0 SATURATION=0.8 COMETS ANDROMEDA SCREEN_DROPS=1 CLOUD_MERGE=1 NETHER_HEAT=1 NETHER_EMBERS=1 PORTAL_3D=1 METEOR_RATE=2 PORTAL_LAYERS=2",
    "MEDIUM": "SHADOWS STARS MILKY_WAY AURORA SHOOTING_STARS CLOUDS BLOOM WATER_WAVES WAVING END_NEBULA END_SATURN END_BLACK_HOLE PIXEL_SHADOWS=16 WATER_REFLECTION=1 RAIN_EFFECTS=1 LIGHTNING_FLASH=1 RAINBOW=1 COLOR_SCHEME=1 DYNAMIC_LIGHT=1 LENS_FLARE=1 COLORED_SHADOWS=1 SHADOW_RES=1536 SHADOW_DISTANCE=64.0 SHADOW_QUALITY=1 SKY_QUALITY=0 GODRAYS=1 GODRAY_SAMPLES=6 MOTION_BLUR=0 SATURATION=0.8 COMETS ANDROMEDA SCREEN_DROPS=1 CLOUD_MERGE=1 NETHER_HEAT=1 NETHER_EMBERS=1 PORTAL_3D=1 METEOR_RATE=2 PORTAL_LAYERS=3",
    "HIGH": "SHADOWS STARS MILKY_WAY AURORA SHOOTING_STARS CLOUDS BLOOM WATER_WAVES WAVING END_NEBULA END_SATURN END_BLACK_HOLE PIXEL_SHADOWS=16 WATER_REFLECTION=2 RAIN_EFFECTS=1 LIGHTNING_FLASH=1 RAINBOW=1 COLOR_SCHEME=1 DYNAMIC_LIGHT=1 LENS_FLARE=1 COLORED_SHADOWS=1 SHADOW_RES=3072 SHADOW_DISTANCE=128.0 SHADOW_QUALITY=2 SKY_QUALITY=2 GODRAYS=1 GODRAY_SAMPLES=12 MOTION_BLUR=0 SATURATION=0.8 COMETS ANDROMEDA SCREEN_DROPS=1 CLOUD_MERGE=1 NETHER_HEAT=1 NETHER_EMBERS=1 PORTAL_3D=1 METEOR_RATE=2 PORTAL_LAYERS=4",
    "EXTREME": "SHADOWS STARS MILKY_WAY AURORA SHOOTING_STARS CLOUDS BLOOM WATER_WAVES WAVING END_NEBULA END_SATURN END_BLACK_HOLE PIXEL_SHADOWS=16 WATER_REFLECTION=2 RAIN_EFFECTS=1 LIGHTNING_FLASH=1 RAINBOW=1 COLOR_SCHEME=1 DYNAMIC_LIGHT=1 LENS_FLARE=1 COLORED_SHADOWS=1 SHADOW_RES=4096 SHADOW_DISTANCE=160.0 SHADOW_QUALITY=2 SKY_QUALITY=2 GODRAYS=1 GODRAY_SAMPLES=16 MOTION_BLUR=0 SATURATION=0.8 COMETS ANDROMEDA SCREEN_DROPS=1 CLOUD_MERGE=1 NETHER_HEAT=1 NETHER_EMBERS=1 PORTAL_3D=1 METEOR_RATE=3 PORTAL_LAYERS=6",
}


def _tokens(line):
    return {t.lstrip("!").split("=")[0]: t for t in line.split()}


def _merge(line, changes):
    d = _tokens(line)
    d.update(_tokens(changes))
    return " ".join(d.values())


# look settings shared by all the stylised profiles
_BASE = ("REAL_SKY=0 CLOUD_STYLE=0 CIRRUS=0 CLOUD_SHADOWS=0 VOL_LIGHT=0 VOL_SAMPLES=12 MIST=1.0 AO=0 "
         "SOFT_PENUMBRA=0 FOLIAGE_SSS=0 SURFACE_SHINE=0 PUDDLES=0 CAUSTICS=0 ORE_GLOW=0 AUTO_EXPOSURE=0 "
         "GOLDEN_LIGHT=0 AUTO_NORMALS=0 BUMP_DEPTH=1.0 PARALLAX=0 LABPBR=0 MATERIALS=0 BOUNCE_LIGHT=0 AERIAL=0 REAL_WATER=0 TAA=0 NIGHT_EYES=0 "
         "SHARPEN=0.0 DEPTH_OF_FIELD=0 TONEMAP=0 EXPOSURE=1.0 CONTRAST=1.05 BLOOM_STRENGTH=0.35 "
         "BLOOM_THRESHOLD=1.0 FOG_DENSITY=1.0 VIGNETTE=0.2 CLOUD_AMOUNT=0.45")
_BASE += " FIREFLIES=0 SNOWFALL=2 SNOW_COVER=1 FROST_EDGE=1"
_EXTRA = {
    "MAX_VERSTAPPEN": "SNOWFALL=0 SNOW_COVER=0 FROST_EDGE=0 VIGNETTE=0.0 VIBRANCE=0.0 FLICKER_STRENGTH=0.0",
    "LOW": ("SNOWFALL=0 SNOW_COVER=0 FROST_EDGE=0 LENS_FLARE=0 CLOUD_MERGE=0 SCREEN_DROPS=0 NETHER_HEAT=0 "
            "RAINBOW=0 FLICKER_STRENGTH=0.0 !AURORA !ANDROMEDA !COMETS"),
    "MEDIUM": ("SNOWFALL=1 FROST_EDGE=0 LENS_FLARE=0 SCREEN_DROPS=0 FOLIAGE_SSS=0 COLORED_SHADOWS=0 "
               "SHADOW_RES=1024 GODRAY_SAMPLES=4"),
    "HIGH": "GOLDEN_LIGHT=1 FOLIAGE_SSS=1 AO=1 CLOUD_SHADOWS=1 SURFACE_SHINE=1 CAUSTICS=1",
    "EXTREME": ("GOLDEN_LIGHT=1 FIREFLIES=1 FOLIAGE_SSS=1 AO=2 CLOUD_SHADOWS=1 SURFACE_SHINE=1 CAUSTICS=1 VOL_LIGHT=1 VOL_SAMPLES=16 "
                "SOFT_PENUMBRA=1 PUDDLES=1 ORE_GLOW=1"),
}
PROFILES = {k: _merge(v, _BASE + " " + _EXTRA[k]) for k, v in PROFILES.items()}
PROFILES["REAL_LIFE"] = _merge(PROFILES["EXTREME"], (
    "AUTO_NORMALS=1 PARALLAX=1 LABPBR=1 MATERIALS=1 BOUNCE_LIGHT=1 AERIAL=1 REAL_WATER=1 TAA=1 NIGHT_EYES=1 "
    "GOLDEN_LIGHT=2 REAL_SKY=1 CLOUD_STYLE=1 CIRRUS=1 VOL_SAMPLES=24 ORE_GLOW=0 AUTO_EXPOSURE=1 SHARPEN=0.25 TONEMAP=3 "
    "COLOR_SCHEME=0 SATURATION=1.0 CONTRAST=1.05 BLOOM_STRENGTH=0.2 BLOOM_THRESHOLD=1.2 VIGNETTE=0.2 FOG_DENSITY=0.5 "
    "PIXEL_SHADOWS=0 SHADOW_RES=3072 SHADOW_DISTANCE=128.0 !AURORA !ANDROMEDA !COMETS METEOR_RATE=1"))

# Real Life look for phones: Medium's cost plus only the cheap realism
PROFILES["REAL_MOBILE"] = _merge(PROFILES["MEDIUM"], (
    "GOLDEN_LIGHT=2 REAL_SKY=1 FOLIAGE_SSS=1 TONEMAP=3 COLOR_SCHEME=0 SATURATION=1.0 "
    "PIXEL_SHADOWS=0 !AURORA !ANDROMEDA !COMETS "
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
}
