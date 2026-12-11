# PlanGen3

Procedural planet generator for macOS 27 on Apple Silicon, built on Metal.
Planets are described by the FAB classification (physical type, atmosphere,
biology) plus a seed, and rendered with **geometry only**: relief, colour,
clouds, atmosphere and rings all live in vertex data. No textures are used.

Phase 0 (current): two visual demos for review.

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
scripts/build-dev.sh              # builds builds/dev/PlanGen3.app
cd Packages/PlanetKit && swift test
scripts/demo-shots.sh             # renders builds/demo-shots/*.png with timings
```

Startup order is fixed: `AppMover.moveIfNecessary()` completes before
`Updater.start()`. Update feed and EdDSA key are not configured yet, so the
updater reports "disabled" in this phase.

## Controls

Drag to orbit, scroll or pinch to zoom from orbit down to ~20 m. Buttons in the
camera section jump to orbit, region and low-flight views.
