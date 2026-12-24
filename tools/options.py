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
    "LIGHTING": ["SUN_STRENGTH", "AMBIENT_STRENGTH", "NIGHT_VISIBILITY", "BLOCKLIGHT_STRENGTH",
                 "MIN_LIGHT", "EMISSIVE_STRENGTH", "DYNAMIC_LIGHT"],
    "SHADOWS": ["SHADOWS", "SHADOW_RES", "SHADOW_DISTANCE", "SHADOW_QUALITY", "SHADOW_SOFTNESS",
                "SHADOW_STRENGTH", "PIXEL_SHADOWS", "COLORED_SHADOWS"],
    "SKY": ["SKY_QUALITY", "STARS", "STAR_DENSITY", "STAR_BRIGHTNESS", "MILKY_WAY", "AURORA",
            "AURORA_STRENGTH", "SHOOTING_STARS", "SUN_SIZE", "MOON_BRIGHTNESS"],
    "CLOUDS": ["CLOUDS", "CLOUD_AMOUNT", "CLOUD_SPEED"],
    "ATMOSPHERE": ["FOG_DENSITY", "GODRAYS", "GODRAY_STRENGTH", "LENS_FLARE", "LENS_FLARE_STRENGTH",
                   "RAIN_EFFECTS", "LIGHTNING_FLASH"],
    "WATER": ["WATER_WAVES", "WATER_WAVE_STRENGTH", "WATER_OPACITY", "WATER_REFLECTION"],
    "FOLIAGE": ["WAVING", "WAVE_AMOUNT"],
    "POST": ["COLOR_SCHEME", "BLOOM", "BLOOM_STRENGTH", "BLOOM_THRESHOLD", "EXPOSURE", "TONEMAP", "CONTRAST",
             "SATURATION", "TEMPERATURE", "VIGNETTE"],
    "CAMERA": ["MOTION_BLUR", "MOTION_BLUR_STRENGTH"],
    "ADVANCED": ["GODRAY_SAMPLES", "SHADOW_BIAS", "RAIN_SLANT", "RIPPLE_DISTANCE", "STORM_DARKNESS",
                 "FLICKER_STRENGTH", "RAINBOW", "SCHEME_STRENGTH", "VIBRANCE"],
    "END": ["END_NEBULA", "END_SATURN", "END_BLACK_HOLE"],
}

SCREEN_LABELS = {
    "LIGHTING": "Lighting",
    "SHADOWS": "Shadows",
    "SKY": "Night & Day Sky",
    "CLOUDS": "Clouds",
    "ATMOSPHERE": "Atmosphere",
    "WATER": "Water",
    "FOLIAGE": "Foliage",
    "POST": "Post-Processing & Colour",
    "CAMERA": "Camera",
    "ADVANCED": "Advanced",
    "END": "The End",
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
    ("SHOOTING_STARS", True, None, "Shooting Stars", "Occasional meteors streak across the night sky. Cost: low."),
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
    ("WATER_REFLECTION", "1", S("0", "1"), "Water Reflections",
     "0 = plain tinted water, 1 = the sky, moon and stars reflect on the surface. Cost: low."),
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
    ("TONEMAP", "0", S("0", "1", "2"), "Tone Mapping",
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
    # ---- the end
    ("END_NEBULA", True, None, "End Nebula", "Violet and teal nebula clouds in the End sky. Cost: low."),
    ("END_SATURN", True, None, "End Ringed Planet",
     "A giant ringed planet with rings sweeping across the End sky. Cost: low."),
    ("END_BLACK_HOLE", True, None, "End Black Hole",
     "A black hole with a glowing accretion disc in the End sky. Cost: low."),
]

VALUE_LABELS = {
    "PIXEL_SHADOWS": {"0": "Off", "8": "Chunky", "16": "Vanilla", "32": "Fine"},
    "RAIN_EFFECTS": {"0": "Off", "1": "On"},
    "LIGHTNING_FLASH": {"0": "Off", "1": "On"},
    "COLOR_SCHEME": {"0": "Natural", "1": "Celestia", "2": "Golden Hour", "3": "Frost", "4": "Pastel"},
    "RAINBOW": {"0": "Off", "1": "On"},
    "COLORED_SHADOWS": {"0": "Off", "1": "On"},
    "DYNAMIC_LIGHT": {"0": "Off", "1": "On"},
    "LENS_FLARE": {"0": "Off", "1": "On"},
    "TONEMAP": {"0": "Soft Filmic", "1": "ACES", "2": "Reinhard"},
    "SHADOW_QUALITY": {"0": "Fast (1 tap)", "1": "Soft (4 taps)", "2": "Smooth (8 taps)"},
    "SKY_QUALITY": {"0": "Low", "1": "Medium", "2": "High"},
    "WATER_REFLECTION": {"0": "Off", "1": "Sky"},
    "GODRAYS": {"0": "Off", "1": "On"},
    "MOTION_BLUR": {"0": "Off", "1": "On"},
}

PROFILE_LABELS = {"MAX_VERSTAPPEN": "Max Verstappen (max FPS)", "LOW": "Low (fastest)", "MEDIUM": "Medium (recommended)", "HIGH": "High"}

PROFILES = {
    "MAX_VERSTAPPEN": "!SHADOWS !STARS !MILKY_WAY !AURORA !SHOOTING_STARS !CLOUDS !BLOOM !WATER_WAVES !WAVING !END_NEBULA !END_SATURN !END_BLACK_HOLE SHADOW_RES=512 SHADOW_DISTANCE=48.0 SHADOW_QUALITY=0 COLORED_SHADOWS=0 PIXEL_SHADOWS=0 SKY_QUALITY=0 GODRAYS=0 MOTION_BLUR=0 WATER_REFLECTION=0 RAIN_EFFECTS=0 LIGHTNING_FLASH=0 RAINBOW=0 COLOR_SCHEME=0 DYNAMIC_LIGHT=0 LENS_FLARE=0 SATURATION=0.8",
    "LOW": "SHADOWS STARS MILKY_WAY AURORA SHOOTING_STARS CLOUDS BLOOM WATER_WAVES WAVING END_NEBULA END_SATURN END_BLACK_HOLE PIXEL_SHADOWS=16 WATER_REFLECTION=1 RAIN_EFFECTS=1 LIGHTNING_FLASH=1 RAINBOW=1 COLOR_SCHEME=1 DYNAMIC_LIGHT=1 LENS_FLARE=1 COLORED_SHADOWS=0 SHADOW_RES=1024 SHADOW_DISTANCE=48.0 SHADOW_QUALITY=0 SKY_QUALITY=0 BLOOM_STRENGTH=0.35 "
           "GODRAYS=0 GODRAY_SAMPLES=4 MOTION_BLUR=0 SATURATION=0.8",
    "MEDIUM": "SHADOWS STARS MILKY_WAY AURORA SHOOTING_STARS CLOUDS BLOOM WATER_WAVES WAVING END_NEBULA END_SATURN END_BLACK_HOLE PIXEL_SHADOWS=16 WATER_REFLECTION=1 RAIN_EFFECTS=1 LIGHTNING_FLASH=1 RAINBOW=1 COLOR_SCHEME=1 DYNAMIC_LIGHT=1 LENS_FLARE=1 COLORED_SHADOWS=1 SHADOW_RES=1536 SHADOW_DISTANCE=64.0 SHADOW_QUALITY=1 SKY_QUALITY=0 GODRAYS=1 GODRAY_SAMPLES=6 MOTION_BLUR=0 SATURATION=0.8",
    "HIGH": "SHADOWS STARS MILKY_WAY AURORA SHOOTING_STARS CLOUDS BLOOM WATER_WAVES WAVING END_NEBULA END_SATURN END_BLACK_HOLE PIXEL_SHADOWS=16 WATER_REFLECTION=1 RAIN_EFFECTS=1 LIGHTNING_FLASH=1 RAINBOW=1 COLOR_SCHEME=1 DYNAMIC_LIGHT=1 LENS_FLARE=1 COLORED_SHADOWS=1 SHADOW_RES=3072 SHADOW_DISTANCE=128.0 SHADOW_QUALITY=2 SKY_QUALITY=2 GODRAYS=1 GODRAY_SAMPLES=12 MOTION_BLUR=0 SATURATION=0.8",
}
