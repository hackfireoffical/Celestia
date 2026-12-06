# Contributing to Celestia

Thanks for your interest in improving the pack!

## How to contribute

1. **Fork** the repository.
2. Create a feature branch from `main`.
3. Make your changes (shaders live under `shaders/`).
4. Run the two checks below — both must pass.
5. Open a Pull Request with a clear description of what you changed and why.

```bash
python3 tools/generate_lang.py --check   # option tree, profiles, screens, language files
python3 tools/validate_shaders.py        # compile every stage for 9 option profiles
```

`validate_shaders.py` needs `glslangValidator` (`apt install glslang-tools`, or grab a release build).

## Guidelines

- Keep the pack **lightweight and mobile-first**: prefer a cheap approximation plus an opt-in for the
  expensive version, and always guard a disabled option so it costs nothing.
- Stay on `#version 120` unless there is a documented reason to move up; GLES translation layers on
  Android break on newer language features. That means no `in`/`out`, no bitwise operators, no
  `isnan`/`isinf`, no `texelFetch`, no dynamic array indexing in loops, and `texture2D()` everywhere.
- Put shared code in `shaders/lib/` and keep the entry points thin. A program file should be a
  `#define` plus an include; the `world-1/` and `world1/` folders are the reference for this.
- Every option lives in `shaders/lib/settings.glsl` with a `//[value list]`, and gets a display name and
  a description (with a cost hint) in `tools/generate_lang.py`. Then run the generator:
  `python3 tools/generate_lang.py` — never hand-edit `lang/*.lang`.
- Add new screens, sliders and profile entries in `shaders/shaders.properties`; `--check` will catch a
  stale reference or an illegal profile value.
- Document new features in `README.md` and add an entry to `CHANGELOG.md` (rename an option? say so
  there, so existing configurations can be migrated).
- Prefer readable GLSL and small, focused changes. No third-party code without a compatible licence and
  a credit.

## Reporting issues

Please include:

- Minecraft, Iris and Sodium versions (and OptiFine if that is what you used)
- Device / OS and GPU, especially on mobile
- The profile you were using
- The exact error from `latest.log` if a shader fails to compile
- Screenshots when relevant

Thank you!
