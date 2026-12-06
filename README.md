<div align="center">
  <h1>✨ Celestia</h1>
  <strong>See more. Feel Like RTX5090. Keep it mobile.</strong><br><br>
  A lightweight-but-beautiful Iris shader pack for Minecraft Java, built for phones first and scaled up to desktop.<br>
  <sub>Version 3.0.0 · Minecraft 1.20.1 – 1.21.x · Iris 1.7+ / OptiFine HD U J+</sub>
</div>

---

## What is Celestia?

Celestia is a mobile-first shader pack that aims for an atmospheric look without a desktop-only rendering
stack. Version 3 keeps the pack's identity — boxy volumetric clouds, warm light, cool blue shade, a low
instruction count — and rebuilds everything around it: real shadow filtering, ambient occlusion, procedural
water, a physical-ish sky, a proper HDR post chain, and quality profiles from *Potato* to *Extreme*.

One universal ZIP covers **Minecraft 1.20.1 → 1.21.x** and later versions; see the compatibility workflow
below.

## Features

**Lighting & materials**
- Two direct light sources (sun / moon) with shadowed, slope-biased, normal-offset shadow mapping.
- PCF, PCSS contact-hardening soft shadows, radial shadow-map distortion so nearby shadows stay sharp,
  a 20 % edge fade instead of clipping, and shadow texel snapping in the shadow pass.
- Coloured shadows: stained glass and water tint the light they let through.
- Cloud shadows projected onto the terrain from the same cloud field the sky uses.
- SSAO with a depth-aware bilateral blur, 6 → 24 taps.
- Colour-temperature torch light with an optional flicker, plus a warm→cyan emissive table for lava,
  glows, soul fire, redstone, end rods, sea lanterns, glowstone, portals and beacons.
- Dynamic held light: a torch, lantern or lava bucket in either hand lights the world around you.
- labPBR 1.3 / OldPBR: normal maps (with a derived cotangent frame), perceptual roughness, F0, porosity,
  SSS and emission channels; graceful when a resource pack ships no PBR data.
- Hardcoded metal sheen for iron/gold/copper, subsurface scattering for leaves/grass/plants/vines,
  night-vision support, minimum light for readable caves.

**Sky & weather**
- Analytic sky: Rayleigh-ish zenith, horizon gradient, Mie-ish sun halo, twilight arc, purple belt opposite
  the sun, overcast collapse in rain.
- Sun and moon discs with a **real moon phase terminator**, adjustable sizes, glow.
- Stars with twinkling, a Milky Way band, shooting stars, aurora ribbons, and a rainbow after rain.
- Boxy volumetric clouds (the pack's signature): 3D DDA through stacked cubes, per-face lighting,
  one-cell self-shadowing, silver lining, wind drift, adjustable deck height/thickness/coverage, plus a
  cheap layered 2D fallback and an extra-detailed mode.
- Wet surfaces, rain ripples on water, an approximate thunder flash and smoothed weather transitions.
- Biome-aware fog (vanilla biome fog colour mixed into the analytic sky colour), height fog, cave fog.

**Water**
- Procedural wave normals from analytic noise — no textures, so no tiling seams — with up to three octaves.
- Fresnel sky reflection, sun/moon glint, screen-space reflections, shore foam and wave-crest foam.
- Screen-space refraction with clamped edges, depth-based absorption, underwater fog, light shafts,
  caustics and a gentle underwater wobble.

**Terrain, foliage, entities**
- Wind system for grass, flowers, crops, leaves, vines, kelp and seagrass with gusts, anchored at the base
  so plants never detach; animated fire/lava surfaces; a subtle sway on held items.
- Complete program coverage: terrain, water, hand, hand_water, entities, entities_glowing, textured,
  textured_lit, block, damagedblock, armor_glint, weather, clouds, basic, line, spidereyes, beaconbeam,
  skybasic, skytextured and the shadow pass.
- Overworld, Nether and End each get their own sky, fog and ambient light through `world-1/` and `world1/`.

**Post-processing**
- HDR pipeline (RGBA16F scene buffer), linear-space lighting, one sRGB encode at the end.
- Tone mapping: ACES, Uncharted 2, Reinhard (luminance), AgX-like, vanilla-like clamp.
- Manual or adaptive exposure, contrast, saturation, vibrance, temperature, gamma.
- Eight colour schemes: Natural, Warm Golden, Cool Moonlit, Pastel Cozy, Vivid, Cinematic, Dark Fantasy,
  Realistic.
- Bloom fed by both bright pixels and the emissive mask; screen-space god rays; optional shadow-map
  volumetric light.
- FXAA and optional TAA (reprojection + neighbourhood clamp), CAS sharpening, vignette, film grain,
  chromatic aberration, optional DOF and camera motion blur.
- Dithering to kill banding, NaN/Inf guards, and a debug view for normals/depth/shadow/emissive/luminance.

## Requirements

| | |
|---|---|
| Minecraft | Java Edition 1.20.1 or newer (1.21.x tested target) |
| Loader | Fabric + Sodium + **Iris 1.7+**, or OptiFine HD U J1+ |
| OpenGL | GLSL 1.20 capable GPU (everything is `#version 120` on purpose) |
| Memory | ~64 MB extra for the buffers at 1080p; the TAA history adds one RGBA16F buffer |

The pack deliberately stays on GLSL 1.20 so it keeps working through the GLES translation layers that Android
launchers (Pojav, Zalith, MobileGlues, gl4es-style renderers) rely on.

## Install

1. Install Fabric, Sodium and a matching Iris version (or OptiFine).
2. Download the shader ZIP from the repository's Releases page.
3. Drop the ZIP — **do not extract it** — into `.minecraft/shaderpacks`.
4. Select **Celestia** in Video Settings → Shader Packs.
5. Open Shader Pack Settings and pick a profile (see below).

## Recommended settings per tier

| Hardware | Profile | Notes |
|---|---|---|
| Phone (Adreno/Mali, 4–6 GB), integrated laptop iGPU | **Potato** / **Mobile** | Shadows off or 1 tap, no SSAO, 2D clouds, no bloom. 60 fps target at 720p. |
| Mid-range desktop GPU, decent phone (8 GB) | **Low** | Boxy clouds at low quality, sky reflections, cheap god rays. |
| *Default* — mid-range GPU | **Medium** | PCF 4x shadows, SSAO fast, detailed water with SSR, god rays, bloom, FXAA. This is what the pack boots with. |
| Strong desktop GPU | **High** | PCSS shadows, SSAO balanced, detailed clouds, coloured shadows, TAA, 3-octave water. |
| Enthusiast | **Ultra** | 4096 shadow map, 20-sample shafts, shadow-map volumetrics, PBR, DOF, motion blur. |
| Benchmarking / screenshots | **Extreme** | 8192 shadow map, 24-tap SSAO, five-step cloud quality. |

Every option shows its cost (Low … Very High) in its description. If you only change one thing on weak
hardware, turn on **Performance Mode** — it disables every expensive effect in one click.

## Known issues / limitations

- **Shadow shimmer**: the shadow map is snapped to the texel grid, but on very large shadow distances a
  slow crawl can still be visible on thin geometry. Lower *Shadow Distance* if it bothers you.
- **TAA** needs an extra HDR history buffer and can ghost on fast-moving particles; it is off below High.
  FXAA is the cheap alternative and is on by default.
- **Motion blur** only tracks camera motion (per-object velocity would need another buffer).
- **SSR** (water reflections) is screen-space: reflections disappear at the screen edge and behind
  foreground objects. The sky reflection underneath keeps water looking right.
- **Refraction** is a single-layer approximation: glass in front of water (or vice versa) uses the
  first surface only.
- **Water/fog layering**: only one water layer per pixel is shaded; nested translucent stacks can band.
- **Thunder flashes** are approximated from rain strength — Minecraft exposes no thunder uniform.
- **Nether/End overrides** use the `world-1/` and `world1/` folders; a launcher that ignores dimension
  folders will show overworld lighting in those dimensions.
- **OptiFine**: shadow quality is driven by the `const` directives in `lib/settings.glsl` and
  `shadow.vsh` (both loaders read those), so the resolution follows `SHADOW_RES` on either; only the
  per-profile presets are Iris-side.
- The pack has been statically compiled for nine option profiles, but the visual result of every toggle
  still needs in-game checking on real hardware (see *Testing status* below).
- Mobile launchers vary wildly. If a profile fails to compile, report the launcher, Minecraft, Iris and
  renderer versions with your `latest.log`.

## Testing status

What has actually been verified for 3.0.0:

- ✅ All 68 shader stages compile with `glslangValidator` in nine configurations (Potato, Mobile, Low,
  Medium, High, Ultra, Extreme, Performance Mode, everything-off).
- ✅ Every option has a language entry, a description with a cost hint, and appears on exactly one screen.
- ✅ Every profile value is a legal value of the option it sets.
- ❌ **Not** verified: in-game rendering on any device. No OpenGL/Minecraft runtime was available while
  this version was built, so brightness, exposure, cloud look, water colour and shadow softness have been
  tuned on paper. Please report anything that looks off.

## Building a ZIP locally

The `shaders/` directory is the pack root. From the repository root:

```bash
python3 tools/generate_lang.py --check     # option tree / language consistency
python3 tools/validate_shaders.py           # compile every stage for every profile
zip -r Celestia_3.0.0.zip shaders LICENSE README.md CHANGELOG.md
```

`tools/validate_shaders.py` needs `glslangValidator` on the PATH (`apt install glslang-tools`).
It expands `#include`s exactly like Iris, rewrites option values the way the GUI does, and injects the
Iris buffer-format tokens so `const int colortexNFormat = …` lines compile.

## Releasing

Releases are driven by the **Release Celestia** workflow:

1. Add the version's section to [CHANGELOG.md](CHANGELOG.md) (`## [3.1.0] — …`) and push it to `main`.
2. Actions → **Release Celestia** → *Run workflow*.
   - **version** — leave blank to use the newest changelog entry, or type `3.1.0`.
   - **Upload to Modrinth? (yes/no)** — tick it only if you have a `MODRINTH_TOKEN` secret and want
     the version published there; leave it unticked and the release stays on GitHub.
3. The workflow validates every shader profile, builds `Celestia_<version>.zip`, creates the `v<version>`
   tag, and publishes the GitHub release using the changelog section as its notes.

Pushing a `v*` tag by hand releases that tag too, but never uploads to Modrinth — that only happens when
the box is ticked.

## Automated compatibility checks

GitHub Actions runs the compatibility workflow whenever shader files or this README change. It discovers the
Minecraft versions that currently have both **Iris and Sodium Fabric** releases, limited to
**1.20.1 through 26.3**, then checks every matching version against the same shared shader source, plus the
option tree and language files. One universal ZIP is produced after the complete matrix passes.

**What PASS means:** the loader ecosystem publishes matching releases and Celestia's stages pass GLSL static
compilation in every profile. It is **not** a Minecraft launch or a visual render test.

## Credits

- **Author & maintainer:** HackFire ([@hackfireoffical](https://github.com/hackfireoffical)).
- **Pack:** Celestia, MIT licensed (see [LICENSE](LICENSE)).
- **Ideas and conventions:** the shader-pack community's shared knowledge of Iris/OptiFine pipelines —
  labPBR channel layout by the LabPBR standard, the cotangent-frame normal mapping technique, golden-angle
  disk sampling, and the classic DDA voxel march used for the boxy clouds.
- **No third-party shader code is included.** Everything here was written for this pack, so the MIT licence
  covers the whole repository.
- Iris, Sodium, OptiFine and Minecraft are the property of their respective authors.

## Contributing

Bug reports and pull requests are welcome — see [CONTRIBUTING.md](CONTRIBUTING.md). Include your Minecraft,
Iris, Sodium, launcher and renderer versions, plus a log or screenshot where possible.

## Changelog

See [CHANGELOG.md](CHANGELOG.md). The 3.0.0 entry lists every added, renamed and removed option, so you can
migrate an existing configuration safely.
