import SwiftUI

/// Planet and Map views, standing on the surface, places and reports.
struct HelpPlanetViewPage: View {
    var body: some View {
        HelpHeading(text: "Planet and map")
        HelpParagraph(text: "Planet (⌘1) is the editor: drag to turn the globe, scroll or pinch to zoom from orbit to treetop height. The inspector on the right changes the planet; every change can be undone (⌘Z). Map (⌘2) shows the same planet as a flat equirectangular map that follows your edits; Export PNG… saves it at 4096 × 2048.")
        HStack(alignment: .top, spacing: 14) {
            HelpViewImage(id: "places", caption: "A visited place: the highest summit, marked on the globe.", width: 380)
            HelpViewImage(id: "map", caption: "The same planet as a map: oceans, biomes and ice.", width: 380)
        }
        HelpScience(title: "How the planet is built",
                    text: "Tectonic plates decide where continents and mountain belts lie. A coarse global layer then erodes the terrain, routes water downhill into rivers and lakes, and works out a climate from latitude, axial tilt, altitude and the star's light. Biomes follow from temperature and rainfall in a Whittaker diagram: hot and wet gives rainforest, cold and dry tundra. Fine detail is fractal noise added on demand as you zoom, so the same seed always gives the same world at every scale.")

        HelpParagraph(text: "Rotate planet turns the globe on its real day length; Time sets how fast (1 h/s by default), and the clouds and storms move with it. Faster from afar in the View section skips roads and city lights on distant parts of the surface, which helps on slower Macs; close views are unchanged. It is on by default. Every view also lowers its render resolution by itself when frames run long, and restores it when there is headroom.")
        HelpScience(title: "Weather and glint",
                    text: "Cyclones form, drift west in the tropics and east and polewards beyond, and fade after about twelve days. Sunlight glints off the oceans: a tight, bright spot where the sea is calm and a broad, soft one where the wind roughens it (the Cox–Munk wave-slope model).")

        HelpSubheading(text: "Places")
        HelpParagraph(text: "Places in the inspector lists up to ten remarkable spots that PlanetGen finds on the surface: the highest summit, the deepest trench, the mouth of the river that drains the most land, the largest lake, city, forest, desert and ice sheet, and the hottest and coldest land. Click a place, or its marker on the globe, to fly there; the planet stops rotating so the place stays in view. Markers on the planet turns the markers on and off. Gas and ice giants have no surface, so their places are in the sky: the great storms (a red storm on Jupiter-like giants, white ovals, dark spots on ice giants), the auroral ovals around both poles and the ring system.")
        HelpScience(title: "Why the numbers look the way they do",
                    text: "Places are found on the global layer, a grid of about 220 000 cells, so areas are estimates good to a few per cent. Heights are measured from sea level, or from the median surface on a dry world. A summit can rise above the Mountains slider: the slider sets the typical relief of a mountain belt, and where belts meet or volcanoes sit on top, peaks add up.")

        HelpScience(title: "What a giant is made of",
                    text: "Giants are mostly hydrogen and helium. What you see are the cloud tops, and which clouds form depends on the temperature (Sudarsky's classes): below about 90 K methane ice, which with methane gas makes ice giants blue; around 100–180 K ammonia ice over ammonium hydrosulphide and water, the cream and brown bands of Jupiter and Saturn; around 1 000 K and above, hot Jupiters have clouds of silicate rock and iron, and the hottest have titanium and vanadium oxides that heat their upper air. The report gives the cloud-top temperature from the star's flux when the planet is in a system, and a typical value for its class otherwise.")
        HelpSubheading(text: "Expedition report")
        HelpParagraph(text: "Planet ▸ Expedition Report… (⇧⌘R), or Report… in the inspector, writes a few paragraphs as if a survey team had visited: the approach from orbit, the surface, the air and sky, life, and the places worth visiting. The places in the report are links that fly there. Copy puts the text on the clipboard; Export… saves it as Markdown. The report is written from the planet's settings and survey, so it changes as you edit and the same planet always gives the same report.")
        HelpScience(title: "Gravity",
                    text: "Surface gravity is g = GM/r². For a fixed density, mass grows with r³, so gravity grows in proportion to radius: a rocky world twice Earth's width pulls about twice as hard. Icy and small worlds are less dense; giants are quoted at their cloud tops.")

        HelpSubheading(text: "Standing on the surface")
        HStack(alignment: .top, spacing: 14) {
            HelpViewImage(id: "surface", caption: "Sunset seen from two metres above the ground.", width: 380)
            VStack(alignment: .leading, spacing: 8) {
                HelpParagraph(text: "Stand on the surface (⌘L) lands where the view is centred and turns to the horizon. Drag to look around, scroll to change the eye height from 1 m to 20 km, and walk with W A S D or the arrow keys. Sun altitude in the View section sets noon, sunset or night. Esc or ⌘L rises back to orbit.")
                HelpScience(title: "Blue sky, red sunset",
                            text: "Air scatters short (blue) wavelengths far more than long ones (Rayleigh scattering, ∝ 1/λ⁴). At noon the light crosses little air and the sky is blue; at sunset it crosses forty times as much, the blue is scattered away and the sun turns orange and red.")
            }
        }
    }
}

/// Star System view: orbits, belts, the habitable zone and variable stars.
struct HelpSystemViewPage: View {
    var body: some View {
        HelpHeading(text: "Star systems")
        HelpViewImage(id: "system", caption: "Sol with the asteroid and Kuiper belts and the habitable zone.", width: 760)
        HelpParagraph(text: "Star System (⌘3) shows a star with its planets, moons and belts. Sol shows the eight planets with their largest moons, and the dwarf planet Pluto with Charon and their four small moons. Click a body to follow it; double-click it to open it in the planet editor, lit by its own star. Samples in the toolbar loads other systems; New System from Star… (⇧⌘N) builds one from a star with PlanetKit's PlanetForge. The same star id gives the same planets as in Galaxy Simulator. Adding or replacing a body, editing the star and loading a sample can all be undone (⌘Z), also from Star Close-up.")
        HelpParagraph(text: "Time in the Display section sets how much simulated time passes per second, from 1 min/s to 1 year/s. Moons need slow rates (the Moon circles Earth in 27 days), outer planets fast ones; Elapsed shows how much time has passed.")
        HelpParagraph(text: "Open System… (⌘O) and Save System (⌘S) read and write .planetsystem files with the star, every body's seed and orbit, belts and variability. Double-click a .planetsystem file in Finder, or drop it on the window, to open it here; a .planet file opens in the planet editor. File ▸ Open Recent lists both. When you quit, PlanetGen asks about unsaved system changes and then remembers the planet and system you were working on.")
        HelpScience(title: "Orbits and scale",
                    text: "Bodies move on Kepler ellipses: the period grows as a^1.5 (Kepler's third law), so Neptune takes 165 years to Earth's one. True distances would leave every planet smaller than a pixel, so the view compresses distances; the bodies list and hover labels give the real values in AU.")
        HelpScience(title: "The habitable zone",
                    text: "Habitable zone shows where a planet like Earth could keep liquid water on its surface (Kopparapu et al. 2014). Its distance scales with the square root of the star's luminosity: a star four times brighter has its zone twice as far out. The inner edge is where water vapour runs away into a greenhouse, the outer edge where CO₂ can no longer keep the surface warm. A filled leaf in the bodies list marks the conservative zone, an outlined leaf the optimistic margin.")
        HelpScience(title: "Belts and resonances",
                    text: "The main belt has gaps, the Kirkwood gaps, at orbits where an asteroid would go round the Sun a whole number of times for a whole number of Jupiter orbits: 3 to 1, 5 to 2, 7 to 3 and 2 to 1. The repeated pull at the same point clears those orbits. Debris disks around Fomalhaut, Vega and β Pictoris are dust from colliding bodies, seen in infrared.")
        HStack(alignment: .top, spacing: 14) {
            HelpViewImage(id: "comets", caption: "Sol with comets: Halley, Hale–Bopp and a sungrazer.", width: 380)
            VStack(alignment: .leading, spacing: 8) {
                HelpParagraph(text: "Sol with comets adds 1P/Halley, Hale–Bopp and a Kreutz sungrazer on their eccentric, tilted orbits. Further samples show supergiants and Wolf-Rayet stars (Betelgeuse, Antares, Rigel, WR 124, WR 104, Eta Carinae) and the pulsar PSR B1257+12 with its three planets.")
                HelpScience(title: "Two tails",
                            text: "Near the Sun a comet's ice turns to gas and frees dust. Sunlight and the solar wind push the gas into a straight blue ion tail that points directly away from the Sun; the heavier dust lags behind along the orbit in a curved, yellowish tail. Both grow towards perihelion and fade far out.")
            }
        }
        HelpScience(title: "Massive stars",
                    text: "Red supergiants like Betelgeuse are so large that a few convection cells cover the whole surface, which makes the edge lumpy, and they shed dust. Wolf-Rayet stars blow winds so dense that the star itself is hidden in them. WR 104 is a pair whose colliding winds wind dust into a turning pinwheel. Eta Carinae, a luminous blue variable, threw off the Homunculus nebula in an eruption in the 1840s.")
        HelpScience(title: "Variable stars",
                    text: "δ Cephei pulsates: its outer layers swell and shrink because helium traps and releases heat (the κ mechanism). Its period gives its true brightness, which made Cepheids the first yardstick to other galaxies. Algol is an eclipsing pair: it dims only when the companion passes in front, so the light curve depends on where you look from: deep dips edge-on, none from above.")
    }
}

/// Star close-up.
struct HelpStarViewPage: View {
    var body: some View {
        HelpHeading(text: "Star close-up")
        HStack(alignment: .top, spacing: 10) {
            HelpViewImage(id: "star-cinematic", caption: "Cinematic", width: 245)
            HelpViewImage(id: "star-realistic", caption: "Realistic", width: 245)
            HelpViewImage(id: "star-system", caption: "System", width: 245)
        }
        HelpParagraph(text: "Star Close-up (⌘4) shows the star of the Star System view from a few radii away. Style switches between Cinematic (the default, with churning plasma and erupting loops), Realistic (a physical reference) and System (the smooth disc of the Star System view). Activity sets how spotted and flaring the star is. Supergiants show their lumpy limb and dust, and Wolf-Rayet stars their wind.")
        HelpParagraph(text: "Edit Star changes the star itself. Temperature sets the colour, radius the size, luminosity how much light the planets get, and mass the orbital periods. Stage chooses main sequence, giant, supergiant or white dwarf. Catalogue mode keeps the values you enter and reports inconsistencies. Modelled mode links them through PlanetKit's stellar models; derived values and warnings appear below. Apply (or Return) updates the star; Revert discards the draft. Planet seeds and stored body parameters are kept.")
        HelpScience(title: "Colour and temperature",
                    text: "A star glows roughly like a black body: hotter means bluer and far brighter (luminosity ∝ R² T⁴). The Sun at 5 772 K is yellow-white; red dwarfs at 3 000 K are orange-red; Vega at 9 600 K is blue-white.")
        HelpScience(title: "Granulation, spots and limb darkening",
                    text: "In stars like the Sun, heat rises by convection: each bright granule is a column of hot gas about 1 000 km across. Spots are cooler regions where magnetic fields block convection; they come and go in an eleven-year cycle, starting at mid-latitudes and drifting to the equator. The edge looks darker because there you see higher, cooler layers. Stars of type A and hotter carry heat by radiation near the surface, so they have no granules or spots.")
    }
}

/// Black holes.
struct HelpBlackHoleViewPage: View {
    var body: some View {
        HelpHeading(text: "Black holes")
        HStack(alignment: .top, spacing: 10) {
            HelpViewImage(id: "bh-accretionDisk", caption: "Accretion disk", width: 245)
            HelpViewImage(id: "bh-companion", caption: "Lensed companion star", width: 245)
            HelpViewImage(id: "bh-rocheOverflow", caption: "Gas stream from a companion", width: 245)
        }
        HelpParagraph(text: "Black Holes (⌘5) shows five examples, chosen in the inspector: an isolated hole, a Gaia BH1–like pair with a Sun-like companion, a hole with a thin accretion disk, Cygnus X-1 and an X-ray binary feeding its disk through a gas stream. In the companion example the orbit is paused so the lensed arcs stay; tick Orbit to let the star move.")
        HelpScience(title: "Light on curved paths",
                    text: "Light is traced along curved paths through the hole's gravity, so nothing is painted on: the dark shadow, the thin photon ring around it and the distorted stars behind follow from general relativity. The shadow is about 2.6 times wider than the event horizon, because light that passes too close falls in.")
        HelpScience(title: "Why the disk is lopsided",
                    text: "Gas in the disk orbits at a large fraction of the speed of light. The side moving towards you is brighter and bluer (relativistic beaming and Doppler shift), the receding side dimmer and redder. The far side of the disk is bent up and over the shadow, which is why it seems to wrap around the hole.")
        HelpScience(title: "Scale",
                    text: "The event horizon of a 10 M☉ hole is only about 30 km across (Schwarzschild radius Rs = 2GM/c²). The view is therefore measured in Rs and starts a few dozen Rs away; companion stars are scaled for display.")
    }
}

/// Stellar Objects: neutron stars, close binaries, nebulae and young stars.
struct HelpStellarObjectsPage: View {
    var body: some View {
        HelpHeading(text: "Stellar objects")
        HStack(alignment: .top, spacing: 10) {
            HelpViewImage(id: "so-pulsar", caption: "Vela pulsar", width: 180)
            HelpViewImage(id: "so-binary", caption: "β Lyrae", width: 180)
            HelpViewImage(id: "so-nebula", caption: "Ring Nebula", width: 180)
            HelpViewImage(id: "so-disk", caption: "HL Tauri", width: 180)
        }
        HelpParagraph(text: "Stellar Objects (⌘6) shows close-ups of objects that do not fit in an ordinary star system: neutron stars, close binaries, nebulae and young stars in their disks. Choose an example in the inspector; drag to turn it, scroll or pinch to zoom. Open in Star System loads the same system in the Star System view (⌘3), where PSR B1257+12's planets orbit their pulsar.")
        HelpParagraph(text: "Spin and Orbit pause a pulsar or a close pair. For nebulae, Fast renders the gas at half resolution, about four times faster; turn it off for full detail.")
        HelpScience(title: "Neutron stars and pulsars",
                    text: "A neutron star is the collapsed core of a massive star: about 1.4 M☉ in a ball some 25 km across, spinning up to hundreds of times a second. Beams from its magnetic poles sweep the sky like a lighthouse; when one crosses us we see a pulse. Gravity bends the light so strongly that more than half of the surface is visible at once. Magnetars have fields a thousand times stronger still and flare violently.")
        HelpScience(title: "Close binaries and Roche lobes",
                    text: "Around two stars in a tight orbit, gravity and the orbit's spin define a figure-eight surface, the Roche lobes. A star that fills its lobe becomes drop-shaped and loses gas through the point between the stars; in a contact binary like W Ursae Majoris both stars overflow and share one envelope. Their light changes as the stretched stars turn and eclipse each other, and the light curve in the corner is computed from those shapes.")
        HelpScience(title: "Nebulae",
                    text: "A planetary nebula is the outer layers of a Sun-like star, blown off as it becomes a white dwarf. The hot core makes the gas glow in single colours: oxygen teal, hydrogen and nitrogen red. A supernova remnant is the debris of an exploded massive star; in the Crab a pulsar fills it with blue-white synchrotron light.")
        HelpScience(title: "Young stars and planet formation",
                    text: "Stars form inside rotating disks of gas and dust. The rings and dark gaps in HL Tauri's disk are thought to be cleared by planets forming in it, less than a million years after the star was born. The young star flickers as gas falls onto it, and jets carry material away from its poles.")
    }
}
