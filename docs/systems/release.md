# Builds and updates

Players open one file, `Rainshadow.exe`. It gets the newest build, then starts it. No Godot needed.
Download: https://github.com/ArthurJClack/rainprivate/releases/latest/download/Rainshadow.exe

**A push to main is a release.** `.github/workflows/release.yml` exports the Windows game, runs the launcher's test with it (which plays
the waterfront for a moment), and publishes GitHub release `build-<n>`. If any of that fails nothing is published and players keep the
build they have. It doesn't run `tools/run_tests.py`, so do that before pushing. Pushes that only touch docs don't make a build.

- `tools/launcher/Launcher.cs` is Rainshadow.exe. It reads `manifest.json` of the latest release, downloads the files whose sha256
  changed (usually only the .pck), and starts the game. Without internet, or if a download breaks, it starts the build it has.
  Everything sits in `%LOCALAPPDATA%\Rainshadow`, `launcher.log` included. Saves are elsewhere (`%APPDATA%\rainshadow`).
- Changed the launcher? Raise `Version` in it, and older copies replace themselves.
- `tools/launcher/test.ps1` runs it against a feed on disk. Windows only.
- `RainshadowServer.exe`, the world server's program, uses Launcher.cs to stay up to date and is tested the same way: docs/systems/server.md.
- `Rainshadow-game.exe -- --check` (src/ui/build_check.gd) opens the waterfront and prints `BUILD_CHECK OK`.
- Exported games can't compress textures. `addons/raw_files` puts `baked/materials/` in the build, so bake before exporting.
  Maps are built on the player's machine the first time, in `user://baked/`.
- Other files the game reads with FileAccess have to match `include_filter` in export_presets.cfg (all .json does).

**Before the repo goes private:** its releases stop being downloadable. First publish one build with `"feed": "https://..."` added to the
manifest, pointing at the manifest.json of wherever builds go next. Every launcher that opens after that follows it there.
