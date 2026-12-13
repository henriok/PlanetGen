# PlanGen3

**[Download the latest release](Downloads/README.md)**

Procedural planet generator for macOS 27 on Apple Silicon, built on Metal.
Planets are described by the FAB classification (physical type, atmosphere,
biology) plus a seed, and rendered with **geometry only**: relief, colour,
clouds, atmosphere and rings all live in vertex data. No textures are used.

Phase 2 (current): PlanetCore – full FAB rules, the named-body catalogue and
the versioned `.planet` format ([docs/PLANET_FORMAT.md](docs/PLANET_FORMAT.md)).
Phase 1 added signed and notarised release builds, local checks and visual
regression tests. Phase 0 delivered two visual demos:

- **Demo A** – Earth-like `FAC`: ~12 tectonic plates with mountain ranges and
  shelves at plate borders, fractal amplification, adaptive quadtree cube
  sphere drawn camera-relative, per-vertex biome colour, ocean depth, ice caps,
  a cloud layer on the same adaptive patches and a per-vertex atmosphere shell.
- **Demo B** – cratered airless `ACA` world and banded gas giants (`TFA`,
  `SFA` with rings).

## Layout

| Path | Contents |
| --- | --- |
| `App/` | SwiftUI app: Metal view, editor panel, fps overlay, self-test |
| `Packages/PlanetKit` | Shared package for PlanGen3 and the galaxy viewer |
| `PlanetCore` | FAB schema, rules and `PlanetSpec` presets |
| `PlanetRender` | Metal renderer (quadtree, patch generation, shells, capture) |
| `planet-shots` | CLI that renders the review shots |
| `scripts/` | Build, icon and screenshot tooling |

## Build

Requires Xcode 27.3, XcodeGen and access to the IO-IT Gitea packages
(AppMoverKit 0.3.x, UpgradeKit 0.5.x).

```sh
scripts/check.sh                  # unit tests, regression shots, dev build, app self-test
scripts/build-dev.sh              # builds builds/dev/PlanGen3.app (ad hoc signed)
scripts/demo-shots.sh             # renders builds/demo-shots/*.png with timings
UPDATE=1 scripts/regression-shots.sh  # accept intended visual changes as new baselines
```

### Release

```sh
scripts/build-release.sh              # Developer ID, hardened runtime, checks, self-test
NOTARIZE=1 scripts/build-release.sh   # also notarise, staple and zip
```

Output goes to `builds/releases/<version>/`. Version and build number come
from `project.yml` unless `VERSION` and `BUILD_NUMBER` are set. Notarisation
uses the `notary` keychain profile (override with `NOTARY_PROFILE`).

Local builds are ad hoc signed without the hardened runtime, because library
validation would reject the embedded Sparkle framework. Release builds are
signed by team ZB7365UQBS with the hardened runtime, and the script fails if
Sparkle's helpers, the runtime flag or the version do not match.

### Checks

- `app-selftest.sh` launches the built app headless, renders four views through
  the bundled shaders and fails below the 30 fps floor at 2560×1600.
- `regression-shots.sh` renders the eight demo shots at 640×400 and compares
  them with `Tests/Baselines`. Rendering is deterministic per seed, so any
  difference above the tolerance means terrain, colour or framing changed.

Startup order is fixed: `AppMover.moveIfNecessary()` completes before
`Updater.start()`. Update feed and EdDSA key are not configured yet, so the
updater reports "disabled" in this phase.

## Controls

Drag to orbit, scroll or pinch to zoom from orbit down to ~20 m. Buttons in the
camera section jump to orbit, region and low-flight views.
