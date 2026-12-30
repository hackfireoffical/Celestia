# Changelog

All notable changes to Celestia are documented here.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the pack uses
[semantic versioning](https://semver.org/).

---

## [2_1.8.0] - 2026-12-30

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

## [2_1.7.0] - 2026-12-28

### Added
- Cozy Snow menu: falling snow (flurries, cozy, blizzard), snow on the ground with ice sparkles that melts near torches, and frosty screen edges.

---

## [2_1.6.1] - 2026-12-28

### Added
- Real Life Mobile profile: the golden Real Life look without the heavy effects.

---

## [2_1.6.0] - 2026-12-28

### Added
- Golden Sunlight in Real Life, with a warmer level in High and Extreme.
- Fireflies (Real Life and Extreme), season paint, sky themes, particles, flashlight, sonar, lava floor, mirror tricks, upside down, rainbow vision and six new screen filters.

### Changed
- Fun Zone is now called Fun.

---

## [2_1.5.0] - 2026-12-27

### Added
- Real Life Surfaces menu: relief from block textures, parallax depth, labPBR resource pack support, reflective materials, bounced light, distance haze and dawn mist, detailed water with shore foam, TAA and human night sight.

---

## [2_1.4.0] - 2026-12-27

### Added
- Real Life profile: physical sky, volumetric clouds and cirrus, volumetric sun shafts, eye adaptation and a natural film tone curve.
- Ambient occlusion, variable soft shadows, sunlit leaves, cloud shadows, surface shine, puddles, caustics and glowing ores, each with its own setting.
- Fun Zone menu: screen filters, disco, tiny planet, jelly world, dizzy screen, bodycam, cinema bars, film grain and water colours.

### Changed
- High and Extreme profiles gained several of the new realism features.

---

## [2_1.3.0] - 2026-12-27

### Added
- 3D aurora with real depth and an Andromeda galaxy.
- Frequent shooting stars and rarer comets, with their own settings menu.
- Falling rain drops, drips down wet walls and raindrops on the screen.
- Storm clouds that merge into one deck, then break into small pieces.
- 3D nether and end portals, Nether heat haze and embers.
- EXTREME profile, coloured settings menu and credits.

### Improved
- Water: reflects blocks and lights, refracts the floor, bigger rolling waves.
- Reworked End sky and Celestia colour scheme.
- More animation: sun rays, moon glow, Saturn bands and rings.
- Performance: cheaper sky reflections, shooting star early-out, lighter End nebula.

## [Unreleased]

### Added
- Fullbright toggle in the Lighting menu (off by default).
- Rain: slanted drops, splash rings, wet ground. Dark storm clouds and lightning flashes (Iris).
- God rays on by default, now with moon rays.
- Color schemes, rainbow after rain, pixel shadows, torch flicker and pulsing glow blocks.
- Advanced settings screen.

### Added
- Dynamic held light, sun and moon lens flare, "Max Verstappen" maximum-FPS profile.

### Fixed
- Glass, water and rain now blend over the sky (no more dark glass or dark rain).

### Changed
- Bigger black hole with lensing, overhead aurora, thicker clouds, softer sun and moon.
- Colored shadows. Saturation 0.8 on every profile.
- Mobile defaults: shadow map 1536, distance 64, low sky quality, no block-entity shadows.

## [3.0.0] — 2026-12-06

The "ultimate" rebuild: the same identity (boxy clouds, warm light, cool shade, mobile-friendly
GLSL 1.20), with a real rendering pipeline behind it.

### Added

**Pipeline**
- Three scene buffers: `colortex0` (RGBA16F HDR radiance), `colortex1` (world normals + emissive mask),
  `colortex2` (material class). Linear-space lighting with a single sRGB encode in `final`.
- New composite chain: `composite` (TAA resolve, water, light shafts, fog, media) →
  `composite1` (raw SSAO) → `composite2` (bilateral blur + apply) → `composite3` (bloom) →
  `composite4` (FXAA, CAS, chromatic aberration) → `final` (DOF, motion blur, grade, display).
- New include library: `settings`, `common`, `noise`, `color`, `dimension`, `sky`, `clouds`, `lighting`,
  `shadow_distort`, `shadows`, `water`, `fog`, `post`, `uniforms`, `varyings`, `lit.vsh/fsh`.
- Overworld / Nether / End handling through `world-1/` and `world1/` override folders.

**Programs that did not exist before**
- `gbuffers_block`, `gbuffers_line`, `gbuffers_clouds`, `gbuffers_weather`, `gbuffers_beaconbeam`,
  `gbuffers_spidereyes`, `gbuffers_armor_glint`, `gbuffers_damagedblock`, `gbuffers_hand_water`,
  `gbuffers_entities_glowing`, `gbuffers_textured_lit`, `deferred`-free `composite1`–`composite4`.

**Features**
- PCSS contact-hardening shadows, shadow edge fade, shadow texel snapping, coloured glass/water shadows
  and cloud shadows.
- SSAO with a depth-aware bilateral blur.
- labPBR 1.3 / OldPBR materials (normal maps, roughness, F0, porosity, SSS, emission) with a safe
  no-resource-pack fallback.
- Procedural water: wave normals, fresnel sky, SSR, foam, refraction, depth absorption, caustics,
  underwater fog, light shafts, underwater wobble.
- Analytic sky with moon phases, galaxy, shooting stars, aurora and rainbows.
- HDR post chain: ACES / Uncharted 2 / Reinhard / AgX-like / vanilla tone maps, adaptive exposure,
  vibrance, white balance, monotonic grades, bloom, FXAA, optional TAA, CAS sharpening, vignette,
  grain, chromatic aberration, optional DOF and motion blur.
- Wind system with gusts, animated fire, hand sway, wet surfaces, rain ripples, thunder flashes.
- 101 options across 12 screens, 7 quality profiles, and a full `en_us` / `en_US` language file with a
  cost hint on every entry.
- `block.properties` / `item.properties` / `entity.properties` material tables (23 material ids).
- `tools/generate_lang.py`: generates and verifies the option tree, profiles, screens and language files.
- `tools/validate_shaders.py`: rewritten — nine profiles, Iris-style option rewriting, Iris buffer token
  injection, and it no longer edits the repository while running.

### Changed
- `SHADOW_QUALITY` → **`SHADOW_MODE`** (0 off, 1 single tap, 2 PCF, 3 PCSS, 4 PCSS high). Old values
  0/1/2 map to new 1/2/3.
- `CLOUD_MODE` keeps its old meaning (0 off, 1 boxy) and gains 2 = detailed volumetric, 3 = layered 2D.
- `CLOUD_QUALITY` 1–3 keep their step counts and gain 4 and 5.
- `COLOR_SCHEME` values 0–4 are unchanged; 5 cinematic, 6 dark fantasy, 7 realistic are new.
- `BLOOM_*`, `GODRAY_*`, `SKY_GLOW`, `STAR_*`, `CLOUD_AMOUNT`, `CLOUD_CELL`, `CLOUD_SPEED`,
  `MIN_LIGHT`, `SUN_DIRECTIONAL`, `TORCH_*`… keep their names and value lists.
- Shadows, god rays and bloom are now off in the new **Potato** profile only; **Medium** remains the
  default and keeps all three.
- The pack is now titled **Celestia** (was "Celestia Mobile"); "Mobile" survives as the name of a profile.

### Removed
- `lib/sky_vars.glsl`, `lib/sky_setup.glsl`, `lib/sky_fs.glsl`, `lib/skybasic_vars.glsl` — dead code that
  nothing included (the pack had no distance fog as a result). Replaced by `lib/sky.glsl`, which is wired
  into the sky, the water reflections and the fog.
- The `SHADOW_QUALITY` option name (see *Changed*).
- The in-place rewrite of `lib/settings.glsl` in the validator.
- Ten keys in `shaders.properties` that neither Iris nor OptiFine reads there: `fog` (no such key in
  either loader) and `shadowMapResolution`, `shadowDistance`, `shadowIntervalSize`, `sunPathRotation`,
  `shadowHardwareFiltering`, `shadowtexNearest`, `shadowtex1Nearest`, `shadowcolor0Nearest` and
  `shadowcolor0Mipmap` (both loaders take these from `const` directives in the shader sources).
  The intended values are now declared as `const` directives in `lib/settings.glsl`, so the 128-block
  shadow distance, 2-block interval and −24° sun path actually take effect instead of silently
  falling back to Iris' defaults.

### Fixed
- `tools/validate_shaders.py` now checks every render-state key in `shaders.properties`, not just
  `blend.*`/`alphaTest.*`: boolean keys, `clouds`/`dhClouds`/`shadow.culling`/`particles.ordering`
  enums, `fallbackTex`/`screen.*.columns` integers, `weather`, the `scale.*`/`size.buffer.*` pass
  directives, and report-only lists. It also fails on keys no loader reads from that file, and says
  when a key belongs in a `const` directive instead.
- The pack no longer fails to load in Iris with "No value present". `shaders.properties` declared
  `blend.*=on`, which Iris parses as four GL blend functions and rejects by throwing
  `NoSuchElementException`; the same file also set `alphaTest.*=true`, which Iris logs as
  "Invalid alpha test directive" because it needs `<function> <reference>`. Both blocks are gone
  (Minecraft's own render state already matches) and `tools/validate_shaders.py` now rejects any
  `blend.*`/`alphaTest.*` value Iris cannot parse.
- `shadowDistort()` dropped the outer ~35 % of the shadow map, so distant shadows silently disappeared.
  The distortion is now normalised so the map corner maps exactly onto the corner.
- The distortion was applied to clip-space `xy` instead of NDC, so the shadow writer and reader disagreed.
- `gbuffers_skybasic.vsh` built its view ray from a world-transformed far-plane vertex, which is a
  ~zero vector; the ray is now rebuilt from the screen position and inverse projection.
- Missing `#version` directives and missing programs (block breaking, weather, beacon beam, spider eyes,
  enchantment glint) that made Minecraft fall back to its internal shaders mid-frame.
- `en_us.lang` is now also shipped as `en_US.lang` for OptiFine, generated from one source.
- NaN/Inf handling without `isnan`/`isinf` (**those are GLSL 1.30 functions and do not exist in 1.20**).
- `saturate()` now exists for `vec3` as well as `float`.

### Notes
- No new dependencies. Everything is still MIT and self-written.
- Default profile: **Medium**.

---

## [2.x]

Prior history: mobile volumetric clouds, PCF shadows with distortion, screen-space god rays, emissive
bloom and a colour-scheme selector on a single-backbuffer pipeline. See the git history for details.
