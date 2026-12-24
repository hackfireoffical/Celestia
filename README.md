Celestia

A mobile optimised set of shaders for Minecraft Java – including 3D blocky clouds, an impressive night time sky, and personalised End world. There is also a profile for all phones.

Features

Lighting

Pixel based (8, 16 or 32) and/or soft shadows.

Coloured light through windows.

Torch and lanterns illuminate areas.

Flaming torches and glowing blocks.

Sun and moon ‘god rays’ and lens flares.

Bloom.

Sky and weather

Blocky 3D clouds which darken during rain.

Stars, Milky Way and northern lights, along with falling stars and comets.

Oblique rain and puddles. Ground gets wet.

Lightning (Iris only).

Rainbow when rain stops.

World

Water and sky reflections.

Swaying vegetation.

End – a big ringed world, large black hole which distorts light and a nebula.

Customised lights and mist in the Nether.

Colours

Five colour themes – Natural, Celestia, Golden Hour, Frost and Pastel.

Three different ‘tone mapping’ options plus controls for saturation, vibrancy, contrast, colour temperature and exposure together with a vignette option.

Optional motion blur.

Profiles

Profile For

Max Verstappen (max FPS) Speed. Shadows, clouds, bloom and special effects are disabled.

Low Under-powered devices. Basic shadows – no ‘god rays’ or coloured shadows.

Medium Good all-round option.

High Powerful devices.

Install

1. Install Iris (and Sodium).

2. Place the shader pack .ZIP file into the ‘shaderpacks’ folder – do NOT un-ZIP.

3. In Video Settings select ‘Celestia’ from the list of Shader Packs.

4. Then select one of the profiles from Shader Pack Settings.

Following an update re-set your shader settings to utilise any new default settings.

Known restrictions

Device performance has a major impact on frame rates – 60fps may not be achieved.

Only held items are affected by dynamic lighting – both thrown items and creatures are unaffected.

Lens flares are obscured by blocks but not by clouds.

Puddle rings can appear when it is snowing.

OptiFine has not been tested.

Reporting issues

Please provide information regarding your device, game launcher, graphics processor, Minecraft and Iris versions together with both a screen shot and latest.log file.

Building

```bash

python3 tools/generate_lang.py

python3 tools/make_programs.py

python3 tools/validate_shaders.py   # needs glslang-tools

zip -r Celestia.zip shaders LICENSE README.md CHANGELOG.md

```
Edit the ‘tools/options.py’ file – do NOT edit any of the automatically created files.

License

MIT. Created by HackFire. See LICENSE.
