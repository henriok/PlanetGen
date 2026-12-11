# Changelog

All notable changes to this project are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses
[Semantic Versioning](https://semver.org/).

## [Unreleased]

### Changed
- Horizontal drag now rotates the planet in the direction of the cursor.

### Added
- Hover tooltips on the FAB preset buttons and an explanation of the entered code.
- Release script: Developer ID signing with hardened runtime, signature and
  version checks, optional notarisation, stapling and verified zip.
- Headless app self-test with a 30 fps floor, visual regression shots against
  stored baselines, and `scripts/check.sh` running all checks.

### Fixed
- Development build script now fails on build errors instead of hiding them.
- Swift 6 concurrency warnings in the renderer (main-actor isolation).

## [0.1.0] – phase 0 demo

### Added
- Phase 0 demo app: SwiftUI + Metal planet view with fps, patch and altitude overlay.
- PlanetKit package: FAB code parsing and rules, `PlanetSpec` presets per FAB axis.
- Geometry-only renderer: adaptive quadtree cube sphere, GPU patch generation,
  simplified plate tectonics, fractal amplification, craters, gas giant bands,
  storms, rings, per-vertex clouds and atmosphere, star field.
- Adaptive detail controller that keeps GPU time within the 60 fps budget.
- Editor sliders for water, vegetation, mountains, plates, craters, ice, clouds,
  atmosphere, axial tilt, star temperature and colours; new-seed button.
- Screenshot export and `planet-shots` CLI for review renders.
- App icon generated from the supplied artwork.
- AppMoverKit 0.3 and UpgradeKit 0.5 integration with the required startup order.
