# Roadmap after phase 0

Phase 0 was approved on 2026-12-11 ("very impressive"). Feedback: inverted
horizontal drag (fixed) and FAB tooltips (added). The geometry-only direction
holds, so phases 1–10 keep their goals; the order and scope below reflect what
the demo proved and where it is weak.

## What phase 0 established

- Adaptive quadtree cube sphere, GPU patch generation and camera-relative
  doubles work from orbit down to ~1 km without detail running out.
- Measured on Mac14,10 (M2 Pro) at 2560×1600: 60–85 fps at orbital
  distances and 48–50 fps in low flight at ~12 km. The adaptive detail
  controller (GPU-timed, ~14 ms budget) coarsens geometry under load.
- Clouds cached per patch vertex were necessary: a separate cloud quadtree
  pushed low-flight frames to 33–128 ms.

## Known gaps carried into the phases

1. Low flight stays below the 60 fps target; vertex count dominates.
2. Patch generation lags behind fast camera moves (parent patches show
   meanwhile).
3. Tectonics is a Voronoi approximation; no erosion, rivers or real climate.
4. Atmosphere is a vertex-lit shell; the limb is coarse close up.
5. Updater feed and EdDSA key do not exist; hardened runtime is off locally.

## Phases

| # | Phase | Scope | Exit criterion |
| --- | --- | --- | --- |
| 1 | Project foundation | Release script with Developer ID export and hardened runtime, CI-style `swift test` + app self-test, demo shots as regression images | One command produces a signed, launching Release build |
| 2 | PlanetCore | Full FAB rules, catalogue tests (Solar System + protoplanet examples), `PlanetSpec` JSON schema with versioning | All catalogue codes validate; invalid combinations rejected with reasons |
| 3 | Production view 2 renderer | Mesh/object shaders with GPU culling and LOD selection, geomorphing between levels, async generation with priority by screen size, triple-buffered params | Low flight ≥ 60 fps at full detail; no visible popping |
| 4 | Global layer on GPU | Plate simulation (motion, subduction, orogeny age), hydraulic erosion, flow accumulation, climate bands from tilt and star, biome classification | Coastlines, ranges and biomes look plausible for 10 random seeds per FAB class |
| 5 | Fractal amplification | Erosion-aware detail, river channels from flow, multi-scale craters with ejecta rays, biome-specific micro colour | Close-up shots read as landscape, not noise |
| 6 | Atmosphere, weather, giants | Precomputed scattering evaluated per vertex (per-pixel optional, still no textures), storm systems, Q–W giants, ring shadows, star type lighting | Limb and sunsets hold at 1 km altitude; giants distinct per class |
| 7 | Civilisation | Cities and roads as geometry, night lights by B code and population | Night side shows believable settlement patterns |
| 8 | Editor | All parameters, presets, JSON import/export, map view (`albedoMap`), undo | A planet can be authored and reloaded identically |
| 9 | View 1 API | `PlanetSummary` (colour, bands, rings, albedo) and a system renderer for one star and its planets (0–20 bodies), sample integration | A system renders at full frame rate; summaries build in well under a second |
| 10 | Performance and release | Instruments passes, notarisation, Sparkle EdDSA key in 1Password, first feed | Notarised build updates from an older version |

Phase 3 moves ahead of 4–6 because the performance floor is the only
measured risk; the visual phases build on its patch pipeline.

## Phase 3 status (2026-12-11)

Exit criterion "low flight ≥ 60 fps at full detail" is met: 86–88 fps at
12 km, 2560×1600 (was 29). Done:

1. Clouds on their own, coarser patch set (35 % of ground detail): −8 ms.
2. Less detail for patches seen at a grazing angle (floor 40 %): −12 ms.
3. Geomorphing: vertices blend to the parent's shape near the merge distance.
   Zoom sequences showed no pops with or without it, so its benefit is
   unproven by measurement; kept because it costs nothing measurable.

Measured and rejected: generating patches in order of on-screen size gave
more coarse stand-ins during fast pans than the existing coarse-first order;
raising the generation budget from 256 to 512–1024 patches per frame did not
reduce them reliably and raised p95 frame time.

Open: during a fast pan in low flight, thousands of patches show coarse
stand-ins every frame. Generation throughput, not order, is the limit. Next
candidates are cheaper generation (fewer octaves for distant patches, reuse
of parent heights) and prefetching ahead of the motion. GPU culling with a
single indirect draw is only worth doing if CPU frame time shows up as a
limit, which has not been measured yet.

## Phase 4 status (2026-12-11)

Global layer in `PlanetGen` (CPU, pure Swift, unit tested) on a gnomonic
cube grid of 6 × 192² cells (~25 km at Earth size), about 1 s per planet,
computed in the background in the app:

1. `CubeGrid`: cell lookup in O(1), 8-neighbour adjacency across cube edges.
2. `Hydrology`: priority-flood depression filling, drainage without cycles,
   upstream accumulation weighted by rain.
3. `Erosion`: stream power (sqrt(area) × slope, 5 passes) plus thermal
   diffusion; never cuts below the downstream cell.
4. `Climate`: insolation from latitude and tilt, lapse rate, prevailing
   winds carrying ocean moisture with rain shadow, meandering ITCZ, dry
   subtropics and storm tracks; mean temperature from star and atmosphere.
5. `Biome`: Whittaker classification (15 classes), vegetation tinted by the
   planet's vegetation colour.
6. Renderer: one structured buffer per planet (32 bytes per cell, no
   texture), sampled bilinearly and continuously across cube edges when a
   patch is generated. Height gets the erosion delta; colour, snow line and
   river corridors come from the fields.

Not yet: plate motion over time and orogeny age (still the analytic plate
model of phase 0), visible river channels (phase 5).
`planet-shots GLOBAL=1 [GLOBAL_BIOME=1]` writes height/river or biome maps.

Plate history without simulation: continents rise and crumple into young
cordillera on the leading edge of their plate's motion, thin into shelves
on the trailing edge, and carry worn suture ranges through their interiors.

Exit review (`REVIEW=FAC,JDC,EBA,CCA,ACA planet-shots <dir>`): 10 seeds per
class, contact sheet and statistics in [docs/review](review/). Fixed on the
way: dry worlds classed as 100 % ice sheet (ice now needs water; dry worlds
use the median surface as datum), and too much desert on Earth-like worlds
(moisture recycling over vegetated land; desert 12–31 % on FAC, 20–53 % on
the warmer JDC). Phase 4 exit criterion met on that review.

## Phase 5 status (2026-12-12)

Done, each approved by eye in the app:

1. Rivers: lakes in deep depressions (spill-level surface, fresh-water
   colour), rivers end in the sea, a lake or another river (0 dead ends on
   the test planet), mouths reach the fractal coast, lake outlets connect;
   rivers reflect the sun. Rivers and lakes water nearby biomes.
2. Relief under a high sun: per-pixel micro relief (procedural noise, no
   textures) plus curvature-based albedo, with a character per surface
   class: forest, plains, dunes, snow, ridged rock.
3. Craters: power-law sizes down to ~100 m, depth from crater size (not the
   mountain slider), complex craters with flat floors and central peaks,
   age (worn old, bright young with rays); few small craters under air.
4. Maria: flooded basalt basins on dry, airless, dark-rock bodies; amount
   random per seed, nearside bias, buried old craters.
5. Seabed: shelves and shelf break, seabed visible in shallow water,
   abyssal tone, reefs in warm shallows, river sediment plumes.

Review (`REVIEW=FAC,JDC,EBA,CCA,ACA`, sheet in [docs/review](review/)):
FAC desert fell from 12–31 % to ~8 % on average (river and lake wetness),
airless relief rose from 0.7 to ~3.5 km (physical crater depth). Frame
rates 72–190 fps across the A shots on M2 Pro. Exit criterion met.

Carried to phase 6: view-dependent transparency in shallow water; cloud
shadows; atmosphere edge.

### Phase 6 progress

1. Atmosphere: per-pixel raymarch with exponential density, Rayleigh and Mie
   phase, sun transmittance, soft planet shadow; jitter and dither against
   twilight banding. No hard edge against space.
2. Clouds: ground shadows cached per vertex, thickness-dependent opacity,
   dark undersides seen from below, twilight glow.
3. Giants per class (Q–W): band count, contrast and turbulence per class;
   zonal jets with eddies along band edges; storms (great red spot on T,
   white ovals, dark spots with bright companions on ice giants, polar
   hexagon on S); limb darkening and soft terminator; per-pixel ring shadow
   on the planet from the same ring density as the ring mesh; emitted glow
   on V (night side) and W (everywhere). Shots: `SHOT=G planet-shots`.

4. Shallow water, view-dependent: the seabed shows looking straight down
   and fades into water colour at a slant (refracted path, Snell n = 1.33).
   Shot: `SHOT=W1`.

5. One water model for sea, lakes and rivers (depth, bed, sediment), so
   rivers and lakes join the sea as the same water. Shot: `MOUTH=1 SHOT=W2`.

Phase 6 done.

## Phase 7 status (2026-12-13)

Exit criterion met (night side and city fabric approved in review, 2026-12-13).

1. `PlanetGen.Settlements` (CPU, global grid): suitability from climate,
   water, height, slope, coasts, rivers and mouths; rural density; cities
   picked greedily with population-dependent spacing and rank–size sizes;
   roads by Dijkstra over land between nearest cities. ~0.4 s at n = 192.
2. Field buffer grows to 48 bytes per cell (rural, urban, road mask).
3. Patch vertices: farmland tint, built-up grey, roads by day; a new
   `lights` channel (vertex 80 bytes) glows on the night side, coloured by
   tech level.
4. `PlanetSpec.population` and `techLevel`, defaults from the B letter;
   sliders in the app. Shots C1 (night, `CIV=1 NIGHT=1`), C3 (city).
5. Uneven settlement (feedback 2026-12-13): seeded heartlands of varied
   reach and weight drive density and city spacing; Zipf exponent ~1.1 with
   scatter and primacy; footprint ~ sqrt(size); hierarchical roads (towns to
   nearest larger city, trunk lines between the top 15 %).
6. Buildings dropped by decision.
7. Sky glow (vertex channel, 88-byte vertex): light pollution in the air
   haze, orange-lit cloud bases over cities, Fresnel reflection of city
   light on sea, lakes and rivers; close up, night light follows streets.
   This closes the items left open in the first pass.

## Protoplanets F:N and F:O (2026-12-13)

The FAB document moved N and O out of the reserve ("proto beats size"; P and
X–Z stay reserved). F:N renders as a solid body with a magma ocean: molten
seas, foundering crust rafts with glowing cracks, hot impact scars, emission
on both day and night side that also lights steam clouds from below; no
plates, water, ice, biomes or settlements. F:O renders as a swollen (~2 RJ)
gas giant with T-like banding and its own formation-heat glow. Rules: N
forbids A:A/A:F/A:H, N + A:C is unlikely (mini body only), O requires A:F,
both require B:A (per the updated FAB document). F:N has an optional debris
ring (toggle "Debris ring" in Surface, off by default, 1.3–3.0 radii, Roche
zone): broad, clumpy, unsorted dark grey-brown rock with a faint orange
underlight from the magma, own density branch for disc and shadow. Shots P1–P4.
Decided: no protoplanetary or circumplanetary disc for O here; disc
environments belong to the galaxy simulator.

## Phase 8 status (2026-12-13)

Exit criterion met: a planet authored in the editor saves and reloads
identically (test `everyEditableFieldRoundTrips` sets every field away from
its preset for FAC, NEA, TFA, QFA and OFA and compares after a JSON round
trip).

1. Inspector rebuilt from compact one-line rows (`InspectorControls.swift`)
   in collapsible sections whose state persists (`@AppStorage`).
2. Every `PlanetSpec` field has a control: name, hex seed, radius (solid and
   giant ranges), ring inner/outer for giants and the N debris ring (inner
   kept below outer), sky colour, star temperature, tilt 0–180°.
3. Undo/redo: the model owns one `UndoManager` shared by both windows; the
   Edit menu, ⌘Z/⇧⌘Z and toolbar are bound to it. A slider drag is one step
   (changes join the step until the controls are still for 0.6 s); preset,
   catalogue, seed and file loads are always separate steps.
4. Map window renders the GPU `albedoMap` kernel (2048×1024, debounced, and
   refreshed when the background global layer lands); PNG export at 4096×2048.
5. Renaming no longer regenerates the planet (the name is metadata).

Regression shots unchanged (0.0 %), self-test 39–90 fps at 2560×1600.

## Phase 10 status (2026-12-14)

Done:
1. Sparkle EdDSA key (login Keychain `se.wannheden.planetgen`, personal
   1Password, Private, "PlanetGen - Sparkle EdDSA key"); public key only in
   Release builds. (Until 0.4.0, PlanGen3 used a separate iO key.)
2. Feed on GitHub Pages since 0.5.0: `SUFeedURL`
   `https://henriok.github.io/PlanetGen/updates/appcast.xml` (`gh-pages`),
   archives on GitHub Releases, automatic checks on, installation after
   confirmation, Help ▸ Release Notes.
   `build-release.sh` checks feed URL, key and Sparkle helper signatures.
3. Profiling: `PLANETGEN_PROFILE=1` in the self-test writes per-pass cost and a
   quarter-pixel run (vertex vs fragment). The surface fragment shader was
   the bottleneck; an analytic noise gradient (one lattice lookup instead of
   four) and front-to-back patch order cut 23–27 ms to 9–21 ms per frame.
   Reference views now 47–112 fps at 2560×1600; regression shots unchanged.

4. Exit criterion met (2026-12-14): 0.3.0 (build 3), the first Sparkle-enabled
   release, was published on public distribution and installed by hand from
   the published archive; it found 0.3.1 (build 4) in the live feed and
   updated itself in `/Applications` (notarised, signature valid, Quick Look
   extensions re-registered at 0.3.1).

## Phase 9 status (2026-12-14)

Scope changed with the user: the galaxy simulator shows one system at a time
(a star and 0–20 planets), so phase 9 draws each planet as a proper lit
sphere instead of mass-produced orbs.

1. `PlanetSummary` (PlanetRender): equirectangular colour map with clouds and
   haze, a glow map for magma worlds and hot giants, area-weighted mean
   colour, albedo, ring profile and colour; from the same shaders as view 2
   (`60_Summary.metal`). Global layer at 64 cells per face for speed.
2. `PlanetSystem` / `SystemBody` / `SystemLayout` (PlanetCore, Codable):
   star temperature and radius, circular orbits with Kepler periods,
   compressed display scale (log distance, √radius size). `PlanetSystem.sol`.
3. `SystemRenderer`: instanced planet spheres with terminator, ring shadow on
   the planet, planet shadow on the rings, atmosphere halo, star with corona,
   orbit lines, focus/follow and hit testing; separate shader library.
4. Sample integration: System window in the app (⌥⌘Y).

Measured (release, M-series): Sol with six planets builds in ~0.2 s and draws
in 0.3–0.7 ms per frame at 1280×800 with 4× MSAA.

## Visual feedback backlog (2026-12-11)

Reported after phase 2; each item is assigned to the phase that owns the
system, with what causes it today.

| Issue | Cause today | Phase | Planned fix |
| --- | --- | --- | --- |
| Atmosphere has a hard edge against space | Shell is one mesh at a fixed radius; opacity is driven by view angle only, not by the remaining path through air near the top | 6 | Density falling off exponentially with height, so scattering fades out over the top of the shell; several thin shells or a limb ring of vertices if one shell is too coarse |
| Airless bodies (Moon, Mercury) look less cratered than they are | Crater depth scales with peak mountain height and per-level amplitude drops fast; small craters only appear at deep LOD | 5 | Crater size–frequency distribution (many small, few large), saturation cratering for A:C bodies, rims and ejecta rays in colour, depth independent of mountain height |
| Land looks smooth except near the terminator | Relief only lives in vertex normals, which are as coarse as the patch grid; under high sun there is no shading cue, and colour hardly varies with slope or height | 3 and 5 | Phase 3: denser grids where the budget allows. Phase 5: slope, curvature and erosion-based colour so relief shows in albedo, not only in light. Option to decide: normals from analytic noise derivatives per pixel (procedural, still no textures) |
| Clouds: on the ground or above, and shadows | Clouds already float about 9 km up (plus 20 % of peak mountain height), but cast no shadow | 6 | Cloud shadow on the ground from the same cloud function sampled along the sun direction, per vertex; thickness-dependent opacity and darker undersides |
| Ocean floor barely visible | The sea surface is drawn at sea level over the seabed; the seabed only tints the water colour by depth | 5 and 6 | Stronger depth-dependent colour with shelves, reefs and turbid coastal water; optional view-dependent transparency in shallow water |

## Decisions still needed

- Whether per-pixel procedural normals (noise derivatives in the fragment
  shader, no textures) are acceptable for relief under high sun (phase 5).
- Update feed location and approval to create the EdDSA key (phase 10, can
  start earlier).
- Whether per-pixel atmosphere lighting is acceptable if vertex lighting is not
  enough at the limb (phase 6).

## Later: Galaxy simulator integration

After integration with the galaxy simulator, extend the `.planet` format
(new document version, backwards compatible) with the host star and its
properties, moons, and the position in the galaxy.
