# stylized-3d (look G)

Gameplay plane is 2D side-on; the world is real Godot 3D (Compatibility renderer). Capture: `tools/capture/capture.sh mockups/stylized-3d` (shot.png), add `"--capture --closeup"` for shot2.png.

## What it is
- Tanks: primitives (hull, glacis wedge, road wheels, rivets, turret dome, barrel, stowage). Biscuit: sand paint, big cartoon eye, pennant. Brute: dark oxblood paint, glowing slit, spikes, thicker barrel, 1.5x scale.
- Shaders (all code): worn-paint metal (chips to bare steel, scratches, rust from the bottom, oil streaks, mud splash) with a soft 2-step toon ramp; terrain slab with cut-face strata (topsoil, clay, ochre, gravel, bedrock), stones, grass lip, scorch at the crater; lit noise smoke with darker undersides; additive fireball volumes.
- Real sun with shadows, cool ambient, rim light, orange explosion omni light, distance fog over four backdrop ridges, streak clouds, vignette.
- HUD: steel plates, segmented HP, turn banner, wind arrow, angle dial, power ticks.
- Shell angle (48) matches the barrel and the arc.

## What is weak
- Still reads somewhat toy: primitive tanks, uniform noise wear, no real bevels/edge wear (needs baked curvature or a modelled mesh).
- Biscuit's eye is Cars-like; Brute's glow slit is barely visible at game zoom.
- Strata still look like stacked noise bands; stones are flat discs. Pines are plain flat-shaded cones.
- Explosion and smoke are spheres with noise alpha: volumetric but blobby, fireball too clean. Static meshes, not a real particle system.
- No SSAO in Compatibility: contact shadows rely on the sun shadow only; tanks do not sit into the ground convincingly.
- Closeup: glacis wedge reads like a skirt plank; HUD overlaps the tanks.
- Glow/bloom did not visibly render in the software GL capture.
- Camera is static; slab depth is only ~5 units.
