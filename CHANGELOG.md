# Changelog

All notable changes to this project are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses
[Semantic Versioning](https://semver.org/).

## [Unreleased]

## [1.0.0] (22) – 2026-12-29

PlanetGen 1.0: stable, complete and tested on an M1. Six views (Planet,
Map, Star System, Star, Black Holes, Stellar Objects), `.planet` and
`.planetsystem` documents with frozen formats, VoiceOver and keyboard
control, Reduce Motion, and automatic updates. Requires macOS 27.

### Known issues
- The light curve marker of β Lyrae and AW UMa does not follow the view
  (#55, henriok/PlanetKit#157).

### Changed
- Built against PlanetKit 1.0.0 (`from: 1.0.0`, Semantic Versioning: no
  source break before 2.0). Same code as the 1.0.0-rc.2 used by beta 0.16.1.

## [0.16.1] (21) – 2026-12-27

Second 1.0 beta, built against PlanetKit 1.0.0-rc.2.

### Fixed
- Close binaries: Algol and β Lyrae are sharp and run at 60 fps on an M1
  (they used to drop to half resolution). AW UMa has no loose fragments
  past its companion (PlanetKit 1.0.0-rc.1).
- Nebulae on full quality are about twice as fast: Cassiopeia A, Veil and
  Crab went from 16–20 to 37–40 fps on an M1. "Fast" keeps them at 60.

### Changed
- Betelgeuse is listed once in the Star System samples, as a red
  supergiant with its semi-regular pulsation. The plain variable-star
  version looked different in the cinematic close-up.
- "Fast" in the Stellar Objects view now also covers close binaries.
- The Stellar Objects frame rate counts the frames that are actually
  shown. Neutron stars on full quality used to read too high.

## [0.16.0] (20) – 2026-12-26

### Performance
- "Fast" in the Stellar Objects view now also covers young-star disks and
  neutron stars (PlanetKit 0.31): HL Tauri draws in about 8 ms instead of
  37 ms on an M1. The setting is shared and on by default.

### Added
- Stellar Objects view (⌘6) with PlanetKit's new close-ups. Pick an example,
  drag to turn it and scroll to zoom. "Open in Star System" loads the same
  system in the system view.
  - Neutron stars: the Vela pulsar, magnetar SGR 1806−20, millisecond pulsar
    PSR J0437−4715, and PSR B1257+12 with its three planets. They are
    ray-traced through curved space, with sweeping beams and a meter
    showing how much of the pulse reaches the camera.
  - Close binaries: W Ursae Majoris, AW UMa, Algol, β Lyrae and Spica, drawn
    as Roche-shaped stars with a gas stream and disk. The light curve, worked
    out from the shapes, shows a marker that follows the orbit.
  - Nebulae: the Ring, Helix, Cat's Eye and Butterfly nebulae, Cassiopeia A,
    the Veil, the Crab with its pulsar, M1-67 round WR 124, and the
    Homunculus round Eta Carinae.
  - Young stars with protoplanetary disks: HL Tauri, TW Hydrae and a
    transition disk.
- New Star System samples: Sol with comets (Halley, Hale–Bopp and a Kreutz
  sungrazer, with ion and dust tails that grow towards perihelion),
  supergiants and Wolf-Rayet stars (Betelgeuse, Antares, Rigel, WR 124,
  WR 104 with its dust pinwheel, Eta Carinae), and PSR B1257+12. The star
  close-up shows the supergiant's lumpy limb or the star wind.
- Nebulae have a "Fast" option, on by default. It uses PlanetKit's
  half-resolution quality, about four times faster than full quality.
- "Faster from afar" in the planet view: distant patches skip the per-pixel
  roads and city lights, about 10 % faster from orbit.
- The star editor has a Supergiant stage.
- Quick Look names the new kinds of object (pulsar, close binary, nebula,
  young star, massive star).
- Undo and redo in the Star System view: adding or replacing a body, editing
  the star (also from Star Close-up) and loading a sample or new system.
  ⌘Z, ⇧⌘Z and the toolbar buttons follow the view you are in.
- Help: a Stellar Objects page, and the system, planet and star pages cover
  comets, massive stars, the time rate, moving weather, ocean glint, the
  Supergiant stage and "Faster from afar". New illustrations.

- Frozen test files for every file format version (star systems 1–4,
  planets 1); the self-test opens and re-saves all of them and feeds the
  app damaged, truncated and future files.

- Steadier frame rate on slower Macs: every view drops to a lower render
  resolution (down to half) when frames run long and goes back to full
  resolution when there is headroom. On an M1 every view now stays at or
  above 30 fps. Frame rate is capped at 60 fps.
- `scripts/live-bench.sh` measures frame rate, render scale and CPU in the
  real window, view by view.

- File ▸ Open Recent for planets and star systems (also in the Dock menu).
- Drop a `.planet` or `.planetsystem` file on the window to open it.
- PlanetGen comes back as you left it: the planet you were editing and the
  star system with its file, besides the view and window size.

- A welcome sheet on first launch introduces the six views; click one to
  go there. Help ▸ Welcome to PlanetGen shows it again.
- A view that cannot draw says so in the view: no Metal device, or a
  stellar object whose renderer failed, instead of a black area and a log
  line.
- Accessibility: VoiceOver reads every inspector slider with its name, value
  and unit, the inspector sections as headings, and describes the picture
  in each view (the planet and its FAB, the star system and its focus, the
  example). Tab reaches the picture too; the arrow keys then turn the
  camera and + and − zoom, so every view works without a mouse.
- Reduce Motion is respected: the planet's rotation, the system's time, the
  star's rotation and the stellar objects' spin start paused, and standing
  on the surface cuts instead of flying.

- The About window credits PlanetKit, Sparkle, AppMoverKit and UpgradeKit
  and the astronomy sources, with the licence and copyright.

### Fixed
- Warnings and errors in the inspector were small orange or red text, hard
  to read in light mode. They now have a coloured symbol and normal text.
- Opening a file from Finder or the Dock while PlanetGen was not running
  started the app without a window, and the file did not open.
- A `.planet` file that can't be opened from Finder or the Dock now shows
  an alert, not only a note in the planet inspector.

### Changed
- Every view has a golden reference image; the self-test, the release
  script and `scripts/check.sh` fail on a visual regression. App logic has
  unit tests (`xcodebuild test`).
- Nothing is drawn while the window is minimised, hidden or covered, so a
  PlanetGen in the background uses no CPU or GPU.
- "Faster from afar" is now on by default.
- The self-test's 30 fps floor applies at the lowest adaptive resolution
  and no longer needs a looser limit on an M1.
- A star system file that can't be opened now says why in plain words:
  damaged, not a PlanetGen file, or saved by a newer PlanetGen.
- Built against PlanetKit 0.31.0, a tagged release (was a branch). The
  "Fast" and "Faster from afar" options use PlanetKit's shared quality levels.
- The close binaries' light curve is computed in the background, so the
  example opens at once.
- Weather moves: cyclones drift, fade and form again as the planet turns.
  Sun glint on oceans follows the wind (PlanetKit 0.29).
- Uses PlanetKit 0.29. Files with the new objects are `.planetsystem`
  version 4. Other files keep their earlier version.

### Fixed
- Close binaries: the star field no longer turns with the orbit, AW UMa has
  no loose fragments, and in β Lyrae the stream ends in a hot spot on the
  disk rim ([PlanetKit#123](https://github.com/henriok/PlanetKit/issues/123)).
- Moon orbits no longer reach past neighbouring planets in the system view
  ([PlanetKit#109](https://github.com/henriok/PlanetKit/pull/109)).

## [0.15.1] (19) – 2026-12-22

### Changed
- Time is now set as simulated time per second, like in Galaxy Simulator:
  1 min/s to 1 year/s. In the system view the speed slider (0–0.5 "years
  per second") is replaced by a "Time" menu, default 1 week/s, with the
  elapsed time shown next to it. In the planet view, "Rotate planet" has its
  own "Time" menu (default 1 h/s). The planet turns on its real day length
  (24 h, Mars 24.6 h, Jupiter 9.9 h, the Moon 27 days...), so standing on the
  surface the sun crosses the sky at a known pace.

## [0.15.0] (18) – 2026-12-22

### Added
- Sol now has the large moons of its planets: the Moon, Phobos and Deimos,
  Jupiter's four Galilean moons, Titan, Uranus's five major moons (Miranda,
  Ariel, Umbriel, Titania, Oberon) and Triton. Each one is drawn from its
  FAB class and orbits in its planet's equatorial plane at its real
  distance. Triton orbits backwards. The moons PlanetKit's catalogue lacks
  (Deimos, Ganymede, Callisto, the Uranian moons, Triton) are now in the
  planet view's Catalogue › Sol menu too.

### Changed
- Editing a planet now updates its FAB class when the edits no longer fit
  it: an ACA world grown to 11 000 km with a 1 bar atmosphere becomes IDA,
  and the expedition report follows (size, gravity, air and sky). A letter
  that still fits is kept, so small edits, presets and catalogue bodies keep
  their code. Giants, micro bodies and protoplanets are not reclassified.
- PlanetKit 0.21: the faint rings around small bodies in the system view
  (at whole-system zoom, the rocky planets) are gone; tiny bodies keep a
  minimum size so they stay visible and clickable.
- Map place labels no longer cover the place: a dot marks the spot and a
  short line leads to the label, which sits beside it (flipped near the map's
  edges).

## [0.14.0] (17) – 2026-12-22

### Added
- Quick Look for star systems: Finder thumbnails and the space-bar preview
  now work for `.planetsystem` files too, including systems from Galaxy
  Simulator and black holes. A system is shown from above at an angle with
  its orbits, belts and habitable zone. The preview lists the star, planets,
  moons, pairs, belts and habitable zone, plus one row per body with moons
  indented.
- The map can show the surveyed places: a "Places" switch in the map
  inspector puts a small label with an icon and name on each place, and the
  map inspector lists them too. Click a label to select it and turn the
  globe there.

### Changed
- Star temperatures are limited to what PlanetGen can draw as a star:
  2 000–50 000 K for main-sequence stars and giants, 3 000–150 000 K for
  white dwarfs. Colder bodies are brown dwarfs, hotter ones stellar remnants;
  the editor explains why a value is refused.
- Quick Look images and facts now come from PlanetKit 0.19.0
  (`DocumentSnapshot` and `PlanetFileContent`), so they match the app.
  PlanetGen's own snapshot and fact code is gone.

### Fixed
- The Places section is shown for gas and ice giants too (storms, aurora,
  rings); before it only appeared for rocky worlds.
- Magma-ocean protoplanets (F:N) no longer get Earth-like places: instead of
  "widest desert" and a hottest spot of 34 °C they list the largest magma sea,
  crust rafts and temperatures read from the glowing melt (about
  400–1 300 °C).
- Thumbnails are built from the extension's drawing queue instead of
  assuming the main thread.

## [0.13.2] (16) – 2026-12-22

### Fixed
- The Star System view kept a whole CPU core busy (about 85–95 %) for
  systems with moons or pairs, such as Sol with Pluto–Charon: every orbit
  line was recalculated on every frame. PlanetKit 0.18.2 calculates them once;
  on an M1 the same view now uses about 15–30 %.
- Pluto–Charon (and any other pair around the star) now has its own orbit
  ring around the Sun.
- PlanetGen quit when a `.planetsystem` or `.planet` file was dropped on its
  Dock icon or opened from Finder, both while running and at launch. SwiftUI
  routed the file to the single main window and closed it, and the app quits
  with its last window. The app now handles the open request itself and opens
  the file in the existing window.

## [0.13.1] (15) – 2026-12-21

### Fixed
- The whole app was slow and stuttered, often under 10 fps in every view.
  The frame rate readout rebuilt the entire window (sidebar, inspector and
  toolbar) four times a second, which kept the main thread busy and starved
  the 3D view. Now only the readout itself redraws. On an M1, Earth from
  orbit went from about 8–26 fps to 60 fps.

## [0.13.0] (14) – 2026-12-21

### Added
- Places lists the named features stored in a planet: continents,
  mountain ranges and trenches, regions, ice caps and storms, each with its
  note, before the spots PlanetGen finds itself. Pluto shows Sputnik
  Planitia, Cthulhu Macula and Tenzing Montes; Charon shows Mordor Macula.
- File ▸ Open… and Finder open Galaxy Simulator's own system files
  (`data/systems/*.json`). Names, descriptions, spin poles, continents,
  ranges, regions and storms come along, and saving writes the shared
  `.planetsystem` format with nothing lost.

### Changed
- PlanetKit 0.18.0: one file format shared with Galaxy Simulator, and the
  renderer draws stored features (continents, ranges, regions, storms, ice
  caps) and stored band and ring colours.
- Giant storm places come from PlanetKit's own storm list, so markers sit
  on the drawn storms, including storms stored in the file.

### Fixed
- Pluto is bright and Charon dark grey, not the other way round.

### Known issues
- Earth-like planets draw 15–40 % slower than in 0.12.0 at full screen,
  because of the new city detail in PlanetKit (PlanetKit #100).

## [0.12.0] (13) – 2026-12-21

### Added
- Planet: Places in the inspector lists up to ten remarkable spots found
  on the surface (highest summit, deepest trench, great river mouth,
  largest lake, city, forest, desert and ice sheet, hottest and coldest
  land). Click a place, or its marker on the globe, to fly there.
  Gas and ice giants get places in the sky instead: the great storms,
  the auroral ovals and the ring system, placed where they are drawn.
- Planet ▸ Expedition Report… (⇧⌘R) writes a few paragraphs about the
  planet as a survey team would, with links to its places; copy it or
  export it as Markdown. For giants it covers the weather and storms,
  what the atmosphere is made of, which clouds form at the cloud-top
  temperature (cold ammonia, frigid methane, hot silicate and iron) and
  whether the world is a hot Jupiter.
- Help: new pages for the Planet, Star System, Star Close-up and Black
  Holes views, with pictures from each view and short explanations of
  the science behind them (scattering, the habitable zone, resonances,
  variable stars, convection, gravitational lensing).

### Changed
- PlanetKit 0.15.1: gas and ice giants of class Q, R and S no longer look
  like Jupiter. Ice giants get dark spots with bright companion clouds,
  Saturn-like giants a polar hexagon, and only Jupiter-like giants a red
  spot. Storm places in the inspector still line up with the storms.

## [0.11.0] (12) – 2026-12-21

### Added
- Star System: Sol includes the dwarf planet Pluto, its moon Charon and
  their four small moons alongside the eight planets (also in Sol with
  belts).
- File ▸ New System from Star… (⇧⌘N) builds a planetary system from a
  star's temperature, luminosity, mass and id with PlanetKit's PlanetForge;
  the same star gives the same planets as in Galaxy Simulator.
- Double-click a .planetsystem file in Finder, or drop it on the Dock icon,
  to open it in the Star System view; .planet files open in the planet
  editor. Files opened at launch wait for the window.

### Fixed
- The window's edited marker is set only when it changes, so SwiftUI
  updates cannot start the window-title loop that froze 0.8.

## [0.10.0] (11) – 2026-12-20

### Added
- Star Close-up: a Cinematic style (new default) with churning plasma, a
  burning limb, flame tongues and bright erupting loops, and a Realistic
  style for the physical look. Choose it in the inspector; the choice is
  remembered. Prominences are now 3D loops on the rotating surface
  (PlanetKit 0.14.0).
- Star Close-up: a third style, System, draws the star as the Star System
  view does (PlanetKit 0.15.0).
- Star System: binary pairs such as Pluto–Charon have a barycentre row in
  the bodies list; selecting it, or clicking between the pair, holds the
  camera on their common centre of mass.
- Stars have the same colour in every view (PlanetKit 0.14.1): the Sun is
  yellow-white with a warm rim in the System view and in both close-up
  styles, instead of red-orange with grey patches.
- Star System: the bodies list marks planets in the habitable zone with a
  leaf (filled for the conservative zone, outlined for the optimistic
  margin). The green rings around those planets in the view are gone.

### Changed
- One window instead of five. A sidebar switches between Planet, Map, Star
  System, Star Close-up and Black Holes (⌘1–⌘5, also in the View menu), and
  every view has its controls in the inspector on the right (⌥⌘I), like the
  planet editor. The bottom bars are gone.
- Star System inspector: the system file, the star's values with Edit in
  Close-up, a list of the bodies to follow, and speed, orbits, belts and
  habitable zone. The light curve of a variable star sits in the view.
- The Planet menu holds only planet commands (New Seed, Revert to Preset,
  Stand on Surface); the window commands moved to the View menu.
- The star editor is now a section in the Star Close-up inspector instead
  of a dialog. Edit in Close-up in the Star System inspector goes there;
  Apply or Return commits the draft, Revert discards it.

### Fixed
- Eclipsing binaries (Algol): the companion covers the star when it passes
  in front as seen from the camera, and the light curve shows the eclipse
  for the current view instead of a fixed one.
- Pulsating stars (δ Cephei and others): brightness in the view follows
  the light curve, so the brightest moment matches the curve's peak.
- The dot on the light curve moves with the star again; it stood still
  because the curve was not redrawn.

## [0.9.0] (10) – 2026-12-20

### Added
- Black Holes window (Planet ▸ Show Black Holes, ⌥⌘B) with three examples:
  an isolated black hole, a Gaia BH1–like pair with a lensed companion star,
  and a hole with an accretion disk. The view is measured in Schwarzschild
  radii so a hole only tens of kilometres across stays visible. The
  companion's orbit is paused so its lensed arcs stay; Orbit lets it move.
- Surface view: stand on the ground of a solid planet (Planet ▸ Stand on
  Surface, ⌘L, or View ▸ Stand on the surface). The camera flies down to where
  the view is centred; drag to look around, scroll to change eye height
  (1 m–20 km), W A S D or the arrow keys to walk, and Esc or ⌘L to rise back
  to orbit over the spot you walked to. The sun can be set from noon to night.
- System window: Samples menu with Sol with belts, debris disks (Fomalhaut,
  Vega, β Pictoris, ε Eridani) and variable stars (δ Cephei, RR Lyrae, Mira,
  Betelgeuse, Algol); Belts and Habitable zone toggles; hover labels for
  planets, belts and the habitable zone; a light curve for variable stars.
  Belts and variability are kept when saving `.planetsystem` files.
- Star Close-up window (Planet ▸ Show Star Close-up, ⌥⌘K): the System
  window's star with granulation, sunspots, flares, prominences and corona,
  and Algol's eclipsing companion.
- Black Holes: Cygnus X-1 and a Roche-lobe overflow binary with its
  mass-transfer stream and hot spot; Fast quality for smaller GPUs.

### Changed
- Updated PlanetKit to 0.13.0 (black holes, star close-ups, belts, habitable zone, variable stars).

## [0.8.0] (9) – 2026-12-16

### Added
- Toggle camera bloom in the planet view without changing or saving planet parameters.
- Modelled stars use linked physical parameters for main-sequence stars,
  giants and white dwarfs, with derived values and approximation warnings.
- Load the Pluto–Charon sample, including its four small moons, in the System window.
- System documents track unsaved changes, save back to their current file,
  support Save As, and warn before opening another system, resetting or closing.
- Edit the host star's temperature, radius, mass, luminosity and spectral
  class from the System window; changes are stored in system documents.

### Changed
- Updated PlanetKit to 0.8.1 with HDR rendering, occlusion-aware bloom,
  hierarchical system documents and the canonical `Sol` catalogue identity;
  existing documents retain their stored seeds.

### Fixed
- Gas and ice giants no longer show an intense polar point amplified into
  a large glow by bloom.
- Star edits reject invalid and out-of-range values with field-specific
  feedback; renderer failures no longer silently apply system changes.
- Selecting a catalogue body uses its canonical per-body seed instead of
  inheriting the previously edited planet's seed; saved files and reverting
  to a preset retain their existing seeds.

## [0.7.0] (8) – 2026-12-15

### Added
- Open and save versioned `.planetsystem` documents in the System window;
  legacy system JSON remains readable.

### Changed
- Updated PlanetKit to 0.6.1: Sol now has all eight planets, with J2000
  orbital elements, prograde motion and canonical per-body seeds.

### Fixed
- Opening a planet from a system applies its host star's temperature,
  insolation and angular size using PlanetKit's shared rendering pipeline.

## [0.6.0] (7) – 2026-12-15

### Added
- A custom planet-and-orbit document icon for `.planet` files when Finder
  thumbnails are unavailable.

### Changed
- Updated PlanetKit to 0.5.0; the bundled catalogue now contains only Solar
  System bodies and example protoplanets.

### Fixed
- Planet setup runs the global-layer simulation in the background from the
  start, avoiding a synchronous simulation during renderer creation.

### Removed
- Private world-building references from the public help and documentation;
  affected illustrations now use generic FAB presets.

## [0.5.0] – 2026-12-14

### Changed
- PlanGen3 is now **PlanetGen** (bundle ID `se.wannheden.planetgen`),
  developed and released on [GitHub](https://github.com/henriok/PlanetGen).
  It installs next to PlanGen3 rather than replacing it, and updates from its
  own feed; PlanGen3 0.4.0 does not update to PlanetGen by itself.
- The planet engine is the separate package
  [PlanetKit](https://github.com/henriok/PlanetKit) 0.1.0.
- New `.planet` files are written as `planetgen.planet`; files from PlanGen3
  still open.

### Added
- System view (Planet ▸ Show System, ⌥⌘Y): one star with its planets on
  their orbits, Sol as sample. Click a planet to follow it, double-click to
  edit it; add the planet you are editing to the system; save and open
  systems as JSON.
- PlanetKit: `PlanetSummary` (colour map, glow, mean colour, albedo, rings)
  and `SystemRenderer` for the galaxy simulator's system view, with the
  `PlanetSystem` model in PlanetCore.

## [0.4.0] – 2026-12-14

### Added
- Help ▸ PlanGen3 Help (⌘?): a help window with the full FAB system (physical
  type, atmosphere, biology, rules and Sol examples), illustrated with rendered
  planets for every class, plus a short explanation of every inspector control
  and the navigation shortcuts.
- Dark mode button (moon) in the title bar: PlanGen3 in dark mode even when
  the system is light. The choice is remembered.

### Fixed
- The map view now shows maria and bright crater ejecta, like the globe.

## [0.3.1] – 2026-12-14

### Changed
- First release delivered through automatic updates (update path test from 0.3.0).

## [0.3.0] – 2026-12-14

### Added
- Automatic updates: PlanGen3 checks for new versions and offers to install
  them (Check for Updates… in the app menu); Help ▸ Release Notes opens the
  notes for the installed version.

### Changed
- Faster rendering: 47–112 fps at 2560×1600 in the reference views (was
  30–77), with identical images. Surface relief uses an analytic noise
  gradient, and patches are drawn front to back.

## [0.2.0] – 2026-12-13

### Changed
- Horizontal drag now rotates the planet in the direction of the cursor.
- Dragging rotates the planet freely (trackball), including straight over the
  poles; "North up" in the Camera section resets the orientation.

### Added
- Quick Look for `.planet` files: Finder thumbnails and a space-bar preview
  showing the rendered planet with its FAB class and key figures.
- Cloud colour, haze, volcanism and aurora settings (Atmosphere and Terrain).
- Overcast worlds (Venus, Titan) get banded, shaded cloud decks in their own
  tint instead of a uniform ball; Titan has a thick orange haze.
- Puffy cumulus fields between the large weather systems.
- Aurora ovals on the night side of worlds with an active interior and on giants.
- Io in the catalogue: sulphur plains, dark calderas, plume rings and lava
  glowing at night.
- Dry desert worlds (Mars) have flat sand seas with dunes and jagged highlands
  instead of vegetation-like colouring.
- Europa: few craters, a bright ice shell with long reddish lineae and chaos terrain.
- Maria vary in tone between flows, so overlapping basins can be told apart.
- Compact inspector: every control is one line (label, slider, editable
  value), grouped into collapsible sections — Planet, Terrain, Water & life,
  Civilisation, Giant, Atmosphere, Star & axis, Surface colours and View.
  Click a section header to fold it away; the app remembers which sections
  are open. The inspector itself can be hidden from the toolbar.
- Undo and redo for every planet edit (⌘Z / ⇧⌘Z, Edit menu and toolbar). A
  whole slider drag is one step, and the menu names the change ("Undo
  Water", "Undo Load JDC").
- Map window (Planet ▸ Show Map, ⌥⌘M, or the toolbar): a flat map of the
  whole planet with a 30° grid that follows your edits, and Export PNG
  (4096×2048, also under File ▸ Export Map PNG…).
- All planet parameters are now editable: name, seed (typed in hex, or a
  dice button / ⌘R for a new one), radius, sky colour, star temperature and
  axial tilt up to 180°, and ring inner and outer radius for every giant.
  "Revert to preset" puts all sliders back to the FAB values, keeping name
  and seed. Open and Save planet files with ⌘O / ⌘S.
- Catalogue menu: a Protoplanets group with eight examples, from a hot
  planetesimal and Proto-Earth (with its debris ring) to an accreting
  Proto-Jupiter; hovering an entry shows its note.
- Protoplanets, the new FAB classes N and O. N is a young rocky world still
  molten from impacts (Earth just after the Theia collision): glowing magma
  seas and cracks in a thin black crust, still-hot craters, and orange light
  from below on its steam clouds, on the day side and the night side alike.
  O is a young, swollen gas giant that glows from its own formation heat.
  The rules follow the document: N takes a steam or rock-vapour atmosphere
  (E or G, not air-like or H/He, and not patchy terraform air either), O
  always takes A:F, and neither can have life. N in practical vacuum is
  allowed but flagged as unlikely (only a small body fits). An N world can
  optionally get a debris ring from the giant impact — dark grey-brown rock
  and dust in uneven clumps, faintly lit orange by the magma below ("Debris
  ring" in Surface, off by default). NEA and OFA are new quick buttons.
- Civilisation: inhabited worlds are settled where people would actually
  live — mild, watered lowland, coasts, rivers and especially river mouths.
  Settlement clusters in a few heartlands with an empty frontier; a handful
  of large metropolises tower over many small towns; trunk roads join the
  big cities and spurs reach the towns, keeping to easy ground, and farmland lightens the countryside.
  At night cities, roads and villages glow: dim orange on fire-lit worlds,
  bright on electric ones. Cities read as built-up ground, not grey forest:
  lighter concrete tones, and close up a street grid of mixed roofs and parks
  whose orientation changes from district to district. At night the air
  over cities glows, cloud bases above them light up orange, water mirrors
  the lit shore, and up close the light runs along the streets. New Population and Tech level sliders; defaults
  follow the FAB biology letter (none on sterile or microbial worlds).
- Gas and ice giants look distinct per class: calm hazy ice giants with dark
  spots, Saturn-like soft bands with a polar hexagon, Jupiter's belts and red
  spot, busier super-Jupiters, dark glowing hot Jupiters and self-luminous
  brown dwarfs. Bands curl into eddies at their edges.
- Rings cast their ringlet shadow onto the planet.
- Rivers, lakes and the sea now share one water model: rivers are shallow,
  slightly silty water of the same hue as the coast they flow into, lakes
  get depth and a visible bed, and river mud feeds the plume at the mouth.
- Shallow seas are clear looking straight down and turn to water colour at a
  slant, as real water does.
- Global layer: simulated river erosion, climate (temperature and rain from
  latitude, axial tilt, star, winds and rain shadow) and 15 biomes now drive
  terrain colour, snow lines and valleys on Earth-like worlds. Computed in the
  background after each change, so sliders stay responsive.
- Continents show their plates' history: young mountain chains on the leading
  edge, broad lowland shelves on the trailing edge, worn ancient ranges inland.

### Fixed
- "Revert to preset" on a catalogue body (Io, Mars, Europa, ...) restores that
  body instead of a generic planet of the same FAB class.
- The planet's shadow on rings is smooth instead of stepped.
- The map window shows the seed as hex with a `0x` prefix (the default seed
  is `0x5EED`, which read as the word "seed").
- Biome borders no longer show square blocks, and coasts no longer get a
  blurred or dark-blue band from ocean colour bleeding onto land.
- Dry rocky worlds are no longer coloured as ice sheets.
- Optional orientation guides: a subtle equator ring and a spin axis (red
  north, blue south) that follow axial tilt and spin, toggled with
  "Equator and axis" in the Camera section.
- Hover tooltips on the FAB preset buttons and an explanation of the entered code.
- Release script: Developer ID signing with hardened runtime, signature and
  version checks, optional notarisation, stapling and verified zip.
- Headless app self-test with a 30 fps floor, visual regression shots against
  stored baselines, and `scripts/check.sh` running all checks.
- Full FAB rule set: parse errors with reasons (reserved letters N–P, X–Z),
  forbidden combinations as errors, "unlikely but allowed" and conditional
  cases as warnings, checked exhaustively against all 1 120 codes.
- Catalogue of the Sol calibration bodies, with a
  catalogue menu in the editor.
- Versioned `.planet` file format (`docs/PLANET_FORMAT.md`) with Open and Save
  in the editor; missing fields take the FAB preset, newer versions are refused.
- Spec validation: out-of-range values and sliders that contradict the code.

### Performance
- Clouds use their own, coarser patch set (35 % of ground detail): low flight
  at 2560×1600 went from 34 to 26 ms GPU time per frame.
- Patches seen at a grazing angle get less detail (down to 40 % edge-on),
  since they cover fewer pixels: low flight now measures 11–14 ms (72–88 fps)
  at 2560×1600, up from 29 fps.

### Added
- Geomorphing: each terrain vertex also stores the parent patch's shape and
  blends towards it near the split distance, so level switches do not pop.

### Fixed
- Low flight over very high mountains no longer ends up inside the terrain:
  the near clipping plane follows the clearance above the local ground, and
  the ground clamp uses the highest point within 3 km of the camera.
- Sharp height steps at tectonic plate borders and triple junctions when
  zooming in: plate elevation, crust type and convergence are now blended
  continuously over all plates. A GPU test walks random arcs and fails on any
  height jump.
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
