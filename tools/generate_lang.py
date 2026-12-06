#!/usr/bin/env python3
"""Generate and verify Celestia's language files and option tree.

Single source of truth = ``shaders/lib/settings.glsl`` (the options) plus
``shaders/shaders.properties`` (the screens, sliders and profiles).

* ``python3 tools/generate_lang.py``        rewrite lang/en_us.lang + en_US.lang
* ``python3 tools/generate_lang.py --check`` only verify, non-zero exit on drift

The check fails when:
  * an option has no ``option.NAME`` line or no ``option.NAME.comment``
  * a value in an option's ``//[...]`` list has no ``value.NAME.v`` line
  * shaders.properties references an option or screen that does not exist
  * a profile sets an option to a value that is not in its list
  * both language files differ
"""
from __future__ import annotations

import argparse
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
SHADERS = ROOT / "shaders"
SETTINGS = SHADERS / "lib" / "settings.glsl"
PROPERTIES = SHADERS / "shaders.properties"
LANG_FILES = [SHADERS / "lang" / "en_us.lang", SHADERS / "lang" / "en_US.lang"]

OPTION_RE = re.compile(r"^\s*(//)?#define\s+([A-Z0-9_]+)(?:\s+([^\s/]+))?\s*(?://\[([^\]]*)\])?")

# ------------------------------------------------------------------ names ----
OPTION_NAMES = {
    "PERFORMANCE_MODE": "Performance Mode",
    "DEBUG_VIEW": "Debug View",
    "SUN_DIRECTIONAL": "Directional Sunlight",
    "MIN_LIGHT": "Minimum Light",
    "AMBIENT_STRENGTH": "Ambient Light",
    "SKY_AMBIENT": "Sky Light Strength",
    "SSS": "Subsurface Scattering",
    "PBR": "PBR Materials",
    "PBR_NORMAL_STRENGTH": "Normal Map Strength",
    "EMISSIVE_STRENGTH": "Emissive Strength",
    "EMISSIVE_ORES": "Glinting Ores",
    "COLORED_LIGHTS": "Coloured Block Light",
    "LIGHT_FLICKER": "Torch Flicker",
    "HAND_LIGHT": "Held Light",
    "HAND_LIGHT_STRENGTH": "Held Light Strength",
    "NIGHT_VISION_FIX": "Night Vision Support",
    "TORCH_WARMTH": "Torch Colour",
    "SHADOW_MODE": "Shadow Filtering",
    "SHADOW_RES": "Shadow Resolution",
    "SHADOW_DISTANCE": "Shadow Distance",
    "SHADOW_SOFTNESS": "Shadow Softness",
    "SHADOW_STRENGTH": "Shadow Strength",
    "SHADOW_TINT": "Shade Tint",
    "SHADOW_DISTORT": "Shadow Detail Bias",
    "CLOUD_SHADOWS": "Cloud Shadows",
    "COLORED_SHADOWS": "Coloured Shadows",
    "SSAO": "Ambient Occlusion",
    "SSAO_RADIUS": "AO Radius",
    "SSAO_STRENGTH": "AO Strength",
    "SKY_GLOW": "Atmospheric Glow",
    "SKY_SATURATION": "Sky Saturation",
    "SUN_SIZE": "Sun Size",
    "MOON_SIZE": "Moon Size",
    "NIGHT_STARS": "Night Stars",
    "STAR_DENSITY": "Star Density",
    "STAR_BRIGHTNESS": "Star Brightness",
    "CLOUD_MODE": "Cloud Rendering",
    "CLOUD_QUALITY": "Cloud Quality",
    "CLOUD_AMOUNT": "Cloud Coverage",
    "CLOUD_CELL": "Cloud Block Size",
    "CLOUD_SPEED": "Cloud Speed",
    "CLOUD_HEIGHT": "Cloud Height",
    "CLOUD_THICKNESS": "Cloud Thickness",
    "WET_SURFACES": "Wet Surfaces",
    "WET_STRENGTH": "Wetness Strength",
    "RAIN_RIPPLES": "Rain Ripples",
    "THUNDER_FLASH": "Thunder Flashes",
    "WEATHER_SMOOTH": "Weather Smoothing",
    "WATER_MODE": "Water Quality",
    "WATER_WAVES": "Water Waves",
    "WATER_WAVE_SPEED": "Wave Speed",
    "WATER_WAVE_SCALE": "Wave Size",
    "WATER_REFLECT": "Water Reflections",
    "WATER_ABSORPTION": "Water Absorption",
    "WATER_CAUSTICS": "Underwater Caustics",
    "WATER_FOAM": "Shore Foam",
    "WATER_FOG_DENSITY": "Underwater Fog",
    "LIGHT_SHAFTS": "Underwater Light Shafts",
    "WAVING_PLANTS": "Waving Foliage",
    "WAVE_STRENGTH": "Wind Strength",
    "WIND_GUSTS": "Wind Gusts",
    "FIRE_WAVE": "Animated Fire",
    "WAVING_HAND": "Hand Sway",
    "EXPOSURE_MODE": "Exposure Mode",
    "EXPOSURE": "Exposure",
    "TONEMAP": "Tone Mapping",
    "CONTRAST": "Contrast",
    "SATURATION": "Saturation",
    "VIBRANCE": "Vibrance",
    "GAMMA": "Gamma",
    "TEMPERATURE": "White Balance",
    "COLOR_SCHEME": "Colour Scheme",
    "BLOOM": "Bloom",
    "BLOOM_STRENGTH": "Bloom Strength",
    "BLOOM_THRESHOLD": "Bloom Threshold",
    "GODRAYS": "God Rays",
    "GODRAY_STRENGTH": "God Ray Strength",
    "GODRAY_SAMPLES": "God Ray Quality",
    "VOLUMETRIC_LIGHT": "Volumetric Light",
    "FXAA": "FXAA",
    "TAA": "TAA",
    "TAA_BLEND": "TAA Blend",
    "SHARPEN": "Sharpening",
    "VIGNETTE": "Vignette",
    "FILM_GRAIN": "Film Grain",
    "CHROMATIC_ABERRATION": "Chromatic Aberration",
    "DOF": "Depth of Field",
    "DOF_STRENGTH": "DOF Strength",
    "DOF_FOCUS": "DOF Focus",
    "MOTION_BLUR": "Motion Blur",
    "MOTION_BLUR_STRENGTH": "Motion Blur Strength",
    "DITHER": "Dithering",
    "UNDERWATER_DISTORTION": "Underwater Wobble",
    "FOG_MODE": "Fog Quality",
    "FOG_DENSITY": "Fog Density",
    "FOG_HEIGHT": "Height Fog",
    "GALAXY": "Milky Way",
    "SHOOTING_STARS": "Shooting Stars",
    "AURORA": "Aurora",
    "RAINBOW": "Rainbow",
    "COZY_LAMPS": "Cozy Lamp Glow",
}

# ------------------------------------------------------------- descriptions ---
# Every line ends with the performance hint the settings screen shows.
OPTION_COMMENTS = {
    "PERFORMANCE_MODE": "Turns off every expensive effect at once (shadows down to one tap, no SSAO, bloom, god rays, TAA, DOF or motion blur). Use this on weak phones. Cost: lowest.",
    "DEBUG_VIEW": "Developer view of the internal buffers. Leave at Off for normal play. Cost: none.",
    "SUN_DIRECTIONAL": "How strongly the sun and moon light the world from their direction. 0 makes everything flat like vanilla. Cost: Low.",
    "MIN_LIGHT": "Minimum brightness a surface keeps even in full darkness. Raise it if caves are too dark to navigate. Cost: Low.",
    "AMBIENT_STRENGTH": "Strength of the ambient sky light that fills the shadows. Cost: Low.",
    "SKY_AMBIENT": "How much colour the sky contributes to lit surfaces. Higher values tint shadows blue. Cost: Low.",
    "SSS": "Light bleeding through leaves, grass and vines when the sun is behind them. Cost: Low.",
    "PBR": "Reads labPBR 1.3 / OldPBR resource packs for normal maps, roughness and metalness. Off keeps a flatter vanilla-parity look; the pack still reads plain textures. Cost: Medium.",
    "PBR_NORMAL_STRENGTH": "Intensity of the PBR normal maps. Only visible when PBR Materials is enabled. Cost: Low.",
    "EMISSIVE_STRENGTH": "Brightness of glowing blocks (lava, lanterns, glowstone, portals, fire). Cost: Low.",
    "EMISSIVE_ORES": "Gives ore blocks a faint glint so they read at night without turning into lamps. Cost: Low.",
    "COLORED_LIGHTS": "Block light shifts from candle orange at low levels to warm white where torches overlap. Cost: Low.",
    "LIGHT_FLICKER": "Subtle breathing of torch light, keyed to a slow noise field so all lamps pulse together. Cost: Low.",
    "HAND_LIGHT": "A torch, lantern or lava bucket in either hand lights the world around you. Cost: Low.",
    "HAND_LIGHT_STRENGTH": "Radius and brightness of the held light. Cost: Low.",
    "NIGHT_VISION_FIX": "Detects the night vision lightmap and adds matching ambient light so the effect still works with the pack's own lighting. Cost: Low.",
    "TORCH_WARMTH": "How orange torch light is. Below 1.0 is more neutral, above 1.0 is warmer. Cost: Low.",
    "SHADOW_MODE": "Shadow filter. PCF is cheap, PCSS gives contact-hardening soft shadows. High modes cost more per pixel but look much better. Cost: Low to Very High.",
    "SHADOW_RES": "Shadow map resolution. Iris resizes the texture to match. 1024 is plenty on a phone; 8192 is desktop only. Cost: Medium to Very High (memory and fill rate).",
    "SHADOW_DISTANCE": "How far shadows reach, in blocks. Shorter is sharper and cheaper. Cost: Medium.",
    "SHADOW_SOFTNESS": "Penumbra size of the soft shadow filter. Cost: Low.",
    "SHADOW_STRENGTH": "How dark the shadow is. 1.0 is fully occluded sunlight. Cost: none.",
    "SHADOW_TINT": "How strongly the cool blue tint is applied to shaded areas. 0 gives neutral grey shadows. Cost: none.",
    "SHADOW_DISTORT": "Spends more shadow texels close to the camera, so nearby shadows stay sharp with a small map. 0 disables the distortion. Cost: none.",
    "CLOUD_SHADOWS": "Projected cloud shadows drifting over the terrain. Cost: Low.",
    "COLORED_SHADOWS": "Stained glass and water tint the sunlight that passes through them. Cost: Low.",
    "SSAO": "Screen-space ambient occlusion: darkens corners, crevices and the contact between blocks and entities. Cost: Medium to Very High.",
    "SSAO_RADIUS": "How far the occlusion search reaches, in blocks. Cost: Low.",
    "SSAO_STRENGTH": "How dark occluded corners get. Cost: none.",
    "SKY_GLOW": "Strength of the sun halo and the twilight glow on the horizon. Cost: Low.",
    "SKY_SATURATION": "Colour intensity of the sky dome. Lower is a greyer, hazier sky. Cost: none.",
    "SUN_SIZE": "Angular size of the sun disc. Cost: none.",
    "MOON_SIZE": "Angular size of the moon disc. Cost: none.",
    "NIGHT_STARS": "Procedural star field with twinkling. Cost: Low.",
    "STAR_DENSITY": "How many stars are drawn. Cost: none.",
    "STAR_BRIGHTNESS": "Brightness of the star field. Cost: none.",
    "CLOUD_MODE": "Boxy volumetric clouds (the pack's signature look), a detailed variant, or a cheap layered 2D fallback. Cost: Medium to High, 2D is Low.",
    "CLOUD_QUALITY": "Number of cubes the cloud ray marches through. Higher is denser and more detailed. Cost: High to Very High.",
    "CLOUD_AMOUNT": "Cloud coverage. Higher means more and taller cloud mounds. Cost: none.",
    "CLOUD_CELL": "Size of one cloud cube in blocks. Bigger cubes look blockier and march faster. Cost: Low.",
    "CLOUD_SPEED": "How fast the cloud field drifts with the wind. Cost: none.",
    "CLOUD_HEIGHT": "Altitude of the cloud deck. Cost: none.",
    "CLOUD_THICKNESS": "Vertical size of the cloud deck, which caps how tall the mounds can grow. Cost: Low.",
    "WET_SURFACES": "Rain darkens and glosses the top faces of blocks. Cost: Low.",
    "WET_STRENGTH": "How wet surfaces become during rain. Cost: none.",
    "RAIN_RIPPLES": "Expanding rain rings on the water surface while it rains. Cost: Low.",
    "THUNDER_FLASH": "Approximate thunder: full storms occasionally flash the scene. Cost: Low.",
    "WEATHER_SMOOTH": "Smooths the change between clear and raining so the look never pops. Cost: none.",
    "WATER_MODE": "Water shading path: simple blend, detailed surface, or full refraction with depth absorption. Cost: Low to High.",
    "WATER_WAVES": "Octaves of procedural wave normals. No textures are used, so the waves never tile. Cost: Low to Medium.",
    "WATER_WAVE_SPEED": "Animation speed of the waves. Cost: none.",
    "WATER_WAVE_SCALE": "Physical size of the wave pattern. Cost: none.",
    "WATER_REFLECT": "None, sky only, screen-space reflections, or SSR with a softer look. Cost: Medium to High.",
    "WATER_ABSORPTION": "How quickly water absorbs light with depth. Higher means deeper-looking, darker water. Cost: Low.",
    "WATER_CAUSTICS": "Dancing light patterns on surfaces while the camera is underwater. Cost: Low.",
    "WATER_FOAM": "Foam along shorelines and on wave crests. Cost: Low.",
    "WATER_FOG_DENSITY": "Thickness of the underwater fog. Cost: Low.",
    "LIGHT_SHAFTS": "Sun shafts under the water surface when submerged. Cost: Low.",
    "WAVING_PLANTS": "Wind animation for grass, flowers, crops, leaves and vines, anchored at the base so nothing floats away. Cost: Low.",
    "WAVE_STRENGTH": "How far foliage swings in the wind. Cost: none.",
    "WIND_GUSTS": "Slow gusting that makes the wind feel alive instead of a steady loop. Cost: Low.",
    "FIRE_WAVE": "Fire and lava surfaces breathe and flutter. Cost: Low.",
    "WAVING_HAND": "A very subtle sway on the far end of held items. Cost: none.",
    "EXPOSURE_MODE": "Manual exposure, or adaptive exposure that reacts to the sky light at the camera (not a true HDR histogram). Cost: Low.",
    "EXPOSURE": "Overall brightness of the final image. Cost: none.",
    "TONEMAP": "Highlight curve: ACES, Uncharted, Reinhard, an AgX-like film look, or vanilla-like clipping. Cost: Low.",
    "CONTRAST": "Global contrast of the final image. Cost: none.",
    "SATURATION": "Global colour saturation. Cost: none.",
    "VIBRANCE": "Boosts saturation where it is low, protecting fire and lava from turning neon. Cost: none.",
    "GAMMA": "Display gamma used to encode the final image. 2.2 matches sRGB. Cost: none.",
    "TEMPERATURE": "Warm or cool white balance of the whole image. Cost: none.",
    "COLOR_SCHEME": "Preset colour grade: natural, warm golden, cool moonlit, pastel, vivid, cinematic, dark fantasy or realistic. Cost: none.",
    "BLOOM": "Soft glow around bright areas and emissive blocks. Cost: Medium.",
    "BLOOM_STRENGTH": "How far the glow spreads. Cost: none.",
    "BLOOM_THRESHOLD": "Brightness where bloom starts. Lower values glow more of the image. Cost: none.",
    "GODRAYS": "Screen-space shafts from the sun and moon, cut by terrain and trees. Cost: Medium to High.",
    "GODRAY_STRENGTH": "Intensity of the shafts. Cost: none.",
    "GODRAY_SAMPLES": "Samples per shaft ray. More samples mean smoother shafts. Cost: Medium to High.",
    "VOLUMETRIC_LIGHT": "Off, cheap, detailed, or shadow-map volumetrics that march the real shadow map (Ultra). Cost: Low to Very High.",
    "FXAA": "Cheap post anti-aliasing. Cost: Low.",
    "TAA": "Temporal anti-aliasing with reprojection and neighbourhood clamping. Costs an extra HDR history buffer. Cost: Medium.",
    "TAA_BLEND": "How much of the history is kept each frame. Higher is smoother but more prone to ghosting. Cost: none.",
    "SHARPEN": "Contrast-adaptive sharpening to recover detail after anti-aliasing. Cost: Low.",
    "VIGNETTE": "Darkens the corners of the screen. Cost: none.",
    "FILM_GRAIN": "Subtle animated grain over the image. Cost: Low.",
    "CHROMATIC_ABERRATION": "Colour fringing toward the edges of the frame. Cinematic, off by default. Cost: Low.",
    "DOF": "Depth of field focused on whatever is at the centre of the screen. Cost: Medium.",
    "DOF_STRENGTH": "Amount of blur outside the focus plane. Cost: none.",
    "DOF_FOCUS": "Shifts the focus distance closer or further than the centre of the screen. Cost: none.",
    "MOTION_BLUR": "Camera motion blur from the reprojection trail. Per-object motion is not tracked. Cost: Medium.",
    "MOTION_BLUR_STRENGTH": "Length of the blur trail. Cost: none.",
    "DITHER": "Ordered dithering that hides banding in the sky and fog gradients. Cost: none.",
    "UNDERWATER_DISTORTION": "The whole image wobbles gently while the camera is underwater. Cost: Low.",
    "FOG_MODE": "Distance fog complexity: linear, exponential with height, or dense atmospheric haze. Cost: Low.",
    "FOG_DENSITY": "Thickness of the distance fog. Cost: none.",
    "FOG_HEIGHT": "How quickly the fog thins out with altitude. Cost: none.",
    "GALAXY": "Adds a Milky Way band to the night sky. Cost: Low.",
    "SHOOTING_STARS": "A meteor streak crosses the night sky every few seconds. Cost: Low.",
    "AURORA": "Polar lights on clear nights, and a permanent nebula curtain in the End. Cost: Low.",
    "RAINBOW": "A bow opposite the sun while the world dries off after rain. Cost: Low.",
    "COZY_LAMPS": "A soft warm halo around lanterns and torches so they read as real light sources. Cost: Low.",
}

# --------------------------------------------------------------- value labels -
GENERIC = {
    "SHADOW_MODE": ["Off", "1 tap", "PCF 4x", "PCSS", "PCSS high"],
    "SSAO": ["Off", "Fast", "Balanced", "High", "Very high"],
    "SSS": ["Off", "Fast", "Quality"],
    "PBR": ["Off", "Specular + normals", "Full"],
    "CLOUD_MODE": ["Off", "Boxy volumetric", "Volumetric detailed", "Layered 2D"],
    "CLOUD_QUALITY": ["Low", "Medium", "High", "Very high", "Extreme"],
    "WATER_MODE": ["Simple", "Detailed", "Refraction + absorption"],
    "WATER_WAVES": ["Off", "1 octave", "2 octaves", "3 octaves"],
    "WATER_REFLECT": ["None", "Sky only", "SSR", "SSR + fresnel"],
    "VOLUMETRIC_LIGHT": ["Off", "Cheap", "Detailed", "Shadow-map volumetrics"],
    "FOG_MODE": ["Linear", "Exponential", "Dense atmospheric"],
    "EXPOSURE_MODE": ["Manual", "Adaptive"],
    "TONEMAP": ["Clamp", "ACES", "Uncharted 2", "Reinhard", "AgX-like", "Vanilla-like"],
    "COLOR_SCHEME": ["Natural", "Warm Golden", "Cool Moonlit", "Pastel Cozy", "Vivid",
                     "Cinematic", "Dark Fantasy", "Realistic"],
    "SHARPEN": ["Off", "CAS light", "CAS strong"],
    "DEBUG_VIEW": ["Off", "Normals", "Depth", "Shadow map", "Emissive", "Luminance",
                   "Materials", "AO / bloom"],
}

SCREEN_NAMES = {
    "LIGHTING": "Lighting & Materials",
    "SHADOWS": "Shadows",
    "SKY": "Sky & Clouds",
    "WEATHER": "Weather",
    "WATER": "Water",
    "TERRAIN": "Terrain & Foliage",
    "POST": "Post-Processing",
    "CAMERA": "Camera Effects",
    "COLOR": "Colour",
    "FUN": "Fun",
    "PERFORMANCE": "Performance",
    "DEBUG": "Debug",
}

PROFILE_NAMES = {
    "POTATO": "Potato (lowest)",
    "MOBILE": "Mobile",
    "LOW": "Low",
    "MEDIUM": "Medium (recommended)",
    "HIGH": "High",
    "ULTRA": "Ultra",
    "EXTREME": "Extreme",
}


def parse_options() -> dict[str, dict]:
    text = SETTINGS.read_text(encoding="utf-8")
    # Only the hand-authored section above the "derived" banner holds user options;
    # everything below is computed and must not appear in the GUI.
    text = text.split("derived */")[0]
    options: dict[str, dict] = {}
    for line in text.splitlines():
        m = OPTION_RE.match(line)
        if not m:
            continue
        name = m.group(2)
        if name.endswith("_GLSL"):        # include guard, not an option
            continue
        values = m.group(4).split() if m.group(4) else None
        options[name] = {
            "default_off": bool(m.group(1)),
            "values": values,
        }
    return options


def parse_properties() -> dict:
    text = PROPERTIES.read_text(encoding="utf-8")
    data = {"screens": {}, "main": [], "profiles": {}, "sliders": []}
    for line in text.splitlines():
        s = line.strip()
        if not s or s.startswith("#"):
            continue
        if s.startswith("screen."):
            key, _, rest = s.partition("=")
            data["screens"][key.split(".", 1)[1].strip()] = rest.split()
        elif s.startswith("screen "):
            _, _, rest = s.partition("=")
            data["main"] = rest.split()
        elif s.startswith("profile."):
            key, _, rest = s.partition("=")
            data["profiles"][key.split(".", 1)[1].strip()] = rest.split()
        elif s.startswith("sliders"):
            _, _, rest = s.partition("=")
            data["sliders"] = rest.split()
    return data


def build_lang(options: dict[str, dict], props: dict) -> list[str]:
    lines: list[str] = ["# Celestia language file. Generated by tools/generate_lang.py — do not edit by hand.", ""]
    lines.append("profile=Quality Preset")
    for key, label in PROFILE_NAMES.items():
        lines.append(f"profile.{key}={label}")
    lines.append("")
    for name, label in SCREEN_NAMES.items():
        lines.append(f"screen.{name}={label}")
    lines.append("")
    for name in options:
        lines.append(f"option.{name}={OPTION_NAMES[name]}")
        lines.append(f"option.{name}.comment={OPTION_COMMENTS[name]}")
        for value in options[name]["values"] or []:
            label = value
            generic = GENERIC.get(name)
            numeric = options[name]["values"]
            if generic and value in numeric:
                idx = numeric.index(value)
                if idx < len(generic):
                    label = generic[idx]
            lines.append(f"value.{name}.{value}={label}")
        lines.append("")
    return lines


def check(options: dict[str, dict], props: dict) -> list[str]:
    problems: list[str] = []
    for name in options:
        if name not in OPTION_NAMES:
            problems.append(f"missing display name for option {name}")
        if name not in OPTION_COMMENTS:
            problems.append(f"missing description for option {name}")
    for name in OPTION_NAMES:
        if name not in options:
            problems.append(f"language entry for unknown option {name}")
    for name in OPTION_COMMENTS:
        if name not in options:
            problems.append(f"description for unknown option {name}")

    referenced = set(props["main"]) | set(props["sliders"])
    for items in props["screens"].values():
        referenced |= set(items)
    for key, items in props["profiles"].items():
        for item in items:
            referenced.add(item.lstrip("!").split("=")[0])
    for name in sorted(referenced):
        if name.startswith("[") or name.startswith("<"):
            continue
        if name not in options:
            problems.append(f"shaders.properties references unknown option {name}")

    for key, items in props["screens"].items():
        if key not in SCREEN_NAMES:
            problems.append(f"screen {key} has no language entry")
    for token in props["main"]:
        if token.startswith("[") and token[1:-1] not in props["screens"]:
            problems.append(f"main screen references unknown screen {token}")
    for key, items in props["profiles"].items():
        if key not in PROFILE_NAMES:
            problems.append(f"profile {key} has no language entry")
        for item in items:
            if item.startswith("!"):
                if item[1:] not in options:
                    problems.append(f"profile {key} disables unknown option {item[1:]}")
                continue
            name, _, value = item.partition("=")
            if name not in options:
                problems.append(f"profile {key} sets unknown option {name}")
                continue
            values = options[name]["values"]
            if not value:
                continue                      # bare flag: "BLOOM", "TAA", ...
            if values is None:
                problems.append(f"profile {key} sets flag {name} with a value")
            elif value not in values:
                problems.append(f"profile {key} sets {name}={value}, not in {values}")
    for name in options:
        if options[name]["values"] and name not in props["sliders"]:
            problems.append(f"slider option {name} is not listed in `sliders`")
    return problems


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()

    options = parse_options()
    props = parse_properties()
    problems = check(options, props)
    if problems:
        print("pack check failed:")
        for problem in problems:
            print("  -", problem)
        return 1

    lines = build_lang(options, props)
    text = "\n".join(lines) + "\n"
    if args.check:
        for path in LANG_FILES:
            if not path.is_file():
                print(f"missing language file {path.relative_to(ROOT)}")
                return 1
            if path.read_text(encoding="utf-8") != text:
                print(f"{path.relative_to(ROOT)} is out of date; run tools/generate_lang.py")
                return 1
        print(f"ok: {len(options)} options, {len(props['screens'])} screens, "
              f"{len(props['profiles'])} profiles, language files in sync")
        return 0

    for path in LANG_FILES:
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8")
        print("wrote", path.relative_to(ROOT))
    print(f"ok: {len(options)} options, {len(props['screens'])} screens, {len(props['profiles'])} profiles")
    return 0


if __name__ == "__main__":
    sys.exit(main())
