# PlanetGen

Procedural planet generator for macOS 27 on Apple Silicon, built on Metal.
Planets are described by the FAB classification (physical type, atmosphere,
biology) plus a seed and rendered with procedural shaders only: no textures,
any level of detail from a whole star system down to low flight.

**[Download the latest release](https://github.com/henriok/PlanetGen/releases/latest)**
— signed with Developer ID, notarised, updates itself (Sparkle).

The planet engine is [PlanetKit](https://github.com/henriok/PlanetKit), a
separate Swift package shared with the galaxy simulator. PlanetKit also
documents the `.planet` file format.

## Features

- One window with a sidebar of six views (⌘1–⌘6), each with its controls in
  the inspector.
- Planet: from orbit down to standing on the surface, an editor with every
  parameter, presets for every FAB class and the named-body catalogue, undo.
  Moving weather, places worth visiting and an expedition report.
- Map: equirectangular colour map with places, PNG export.
- Star System: a star with its planets, moons, belts and comets on their
  orbits, the habitable zone, variable and massive stars, and systems forged
  from any star. Opens Galaxy Simulator's `.planetsystem` files.
- Star Close-up: the star's surface, with an editor for the star.
- Black Holes: ray-traced black holes with disks and companion stars.
- Stellar Objects: neutron stars and pulsars, close binaries, nebulae and
  young stars in their protoplanetary disks.
- Help window with the full FAB system, illustrated, and every control.
- Quick Look previews and Finder thumbnails for `.planet` and
  `.planetsystem` files.

## Build

Requires Xcode 27.3 and XcodeGen. Swift packages: PlanetKit (GitHub),
AppMoverKit and UpgradeKit (IO-IT Gitea, access required).

```sh
git clone https://github.com/henriok/PlanetKit.git ../PlanetKit   # for tests and shots
scripts/check.sh                      # PlanetKit tests, regression shots, dev build, app self-test
scripts/build-dev.sh                  # builds builds/dev/PlanetGen.app (ad hoc signed)
scripts/demo-shots.sh                 # renders builds/demo-shots/*.png with timings
UPDATE=1 scripts/regression-shots.sh  # accept intended visual changes as new baselines
```

The scripts use the PlanetKit checkout next to this repo (`../PlanetKit`),
or `PLANETKIT_DIR`. The app itself resolves PlanetKit from GitHub.

### Release

```sh
NOTARIZE=1 scripts/build-release.sh   # Developer ID, hardened runtime, checks, notarise, zip
```

Output goes to `builds/releases/<version>/`. Version and build number come
from `project.yml` unless `VERSION` and `BUILD_NUMBER` are set. Releases are
published on GitHub Releases; the Sparkle feed is served from the `gh-pages`
branch (`https://henriok.github.io/PlanetGen/updates/appcast.xml`).
Credentials come from 1Password through `op run` (see `*.env.example`).

### Checks

- `app-selftest.sh` launches the built app headless, renders every view
  through the bundled shaders and fails below the fps floor at 2560×1600
  (33 ms per frame; `FPS_FLOOR_MS` overrides it, e.g. 85 on an M1).
- `regression-shots.sh` renders the review shots at 640×400 and compares them
  with `Tests/Baselines`. Rendering is deterministic per seed.

## Controls

Drag to orbit, scroll or pinch to zoom. Help ▸ PlanetGen Help (⌘?) explains
every control and shortcut.
