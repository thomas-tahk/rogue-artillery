# pixel-premium (look G): premium hi-bit pixel art

Whole battle scene is generated in code into one 640x360 buffer (gen.gd), shown at exactly 2x with nearest filtering (SubViewport + TextureRect), so every art pixel is a crisp 2x2 block. HUD (hud.gd) is drawn in the same 640x360 space with Kenney's CC0 pixel fonts.

Capture: `tools/capture/capture.sh mockups/pixel-premium` (shot.png); add `"--capture --closeup"` for shot2.png (camera zoom 2 = 4 screen px per art px, tanks only, no HUD/FX). Generation takes about a minute in the container (per-pixel GDScript). Note: the capture script hides script parse errors; run `godot --headless --import` in the container to see them.

## What it is
- Golden-hour sky: dithered banded gradient, two cloud layers lit on the sun side, low sun behind the right ridge. Three parallax ridges plus pines, colour-shifted by distance (no haze wash).
- Terrain: soil horizons (grass, humus, clay, rust band, sand, rock, deep shale) as hard-edged beds that follow the hill, sun-lit bed tops, shaded undersides, pebbles, grass blades, scorched bowl crater.
- Tanks: built from shaded primitives (bevelled polygons, spheres, barrel cylinders) with per-pixel normals, 5-tone hue-shifted ramps, rim light on the sun side, selective dark outline, rivets, panel seams, chipped paint, rust, mud, ground shadow stretched away from the sun. Biscuit: sand-ochre, roundel, goggled commander in the hatch, pennant, jerrycan. Brute: backlit gunmetal, spiked skirts, skull, glowing eye slit under an angry brow, smoke stack, red middle plate.
- FX: pixel-fire fireball (noise-warped radial ramp, dithered), shaded smoke plume lit from below and by the sun, debris with hot rims, shell with trail and halo.
- HUD: riveted dark steel plates, amber type, segmented HP and power, angle dial, wind chevrons, turn banner.

## What is weak
- Lighting is baked in code (normals, rim, glow), not live Godot 2D lights; it will not react to moving objects.
- Tanks sit on levelled pads (no slope tilt), shadows are fake smears, tank detail is modest at 1x. Reads "nicely drawn", not yet painterly-premium.
- Rust and dither speckle on Biscuit is busy; Brute's skirt plates look alike.
- Crater is a shallow notch partly hidden by the fireball; the explosion is a single frame with no shockwave or motion.
- Smoke uses ordered-dither transparency (a bit retro); clouds are heavy flat bands with a harsh bright rim.
- Deep rock layers are noisy; the HUD angle dial is small; fonts are generic Kenney.
- Per-pixel GDScript is slow (about a minute); a real game would need sprites and shaders.
