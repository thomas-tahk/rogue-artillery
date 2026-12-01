# cartoon-lit (look direction, round 2)

Idea: bold outlined cartoon shapes (round-1 B) lit like a golden-hour diorama. Low sun top-right, warm lit sides, teal/violet shadow sides, rim light, cast shadows, hazy layered mesas, glowing relics buried in plum-orange dirt.

Pack vs code: only the HUD font (Kenney KenVector Future, CC0) is a pack. All art is drawn in code: cel-shading via polygon clipping (shadow and rim crescents), layered depth (sky, far mesas, mid mesas, hills, terrain, foreground silhouettes), real CPUParticles2D for explosion/smoke/sparks/debris/shell trail/dust/pollen/leaves.

Final art in this style would need: hand-drawn tank sheets with animation (eye look, recoil, damage states), tileable terrain textures with painted edge lighting, a painted parallax set, a real particle sprite set, HUD frames as 9-slice art.

## Round 3 polish (what changed)
- Haze: reserved for far mesas. Mid mesas and hills are deeper and more saturated; god-ray and ambient-haze particles cut way back. `grade.gdshader` boosts saturation/contrast progressively toward the bottom of the frame, adds cool shadows / warm highlights and a vignette. It also removes the faint horizontal banding the old strip-based grade left on the dirt.
- Dirt: `terrain.gdshader`. Warped strata that follow the surface then flatten with depth, a dark seam plus lit lip under each layer, grain noise, embedded shaded pebbles, AO under the grass, deep-earth darkening, scorched crater. Slope lighting is pre-smoothed over ~29 px so the vertical seam at the crater walls is gone.
- Explosion: code-drawn keyframe (`draw_boom`, `draw_flash`). Layered fireball (red, orange, yellow, white core) with shaded scalloped outlines, flame tongues, thin impact rays, a ground shockwave ring, shaded smoke puffs (sun-lit rim, shadow side, orange underglow from the fire), dirt chunks on ballistic arcs with motion streaks, sparks. Fire sits above the rim so the crater bowl (inked lip, ember glow) stays visible.
- Foreground: two big dark rises frame the lower corners (low in the middle for the HUD), with a planted cannon-barrel wreck, half-buried cog, big rocks with warm rim light and curved leaf-blade grass. Near shapes get a soft halo (stacked offset polygons) for an out-of-focus edge.
- HUD text: soft drop shadow under the outline; hand-drawn degree sign (inked gold ring) after the angle number.
- Gauge: restyled as part of the HUD: inked dark-violet plate with light rim and teal inner accent line, 5-degree segments like the health-bar notches, gold filled segments with highlight, gold knob, 0/30/60/90 ticks, readout in the same `panel()` badge as the other HUD boxes.
- Dev capture arg `--boomup` zooms on the impact for review (writes shot.png, so recapture the normal shot afterwards).

## Still falls short
- Font is still KenVector Future (sci-fi). Searched CC0: Kenney's pack is all pixel/futuristic; GGBotNet CC0 pack (OpenGameArt) fonts rendered as solid blocks in Godot here; Boxy Bold is pixel-blocky. No rounded CC0 face found. A rounded font is the biggest remaining upgrade.
- The explosion is one static keyframe; in-game it needs an animated flipbook or particles built from these shapes.
- Near-layer blur is a faked halo, not real depth of field; foreground is still modest in the frame.
- Dirt pebbles are somewhat uniform; the crater is partly hidden under the fire in this frame.
- Tank art unchanged.

## Palette
- Ink outline `#2a1838`, cream `#fff0d0`
- Sky: `#241f5e` `#5a3590` `#c2508f` `#ff7f6e` `#ffb56e` `#ffdc98`
- Mesas/hills: `#c0689a` `#7e4390` `#3a7a78`, haze `#ffb78a`
- Dirt: `#ffb040` `#ee8040` `#c0504a` `#6a2e66` `#26143f`
- Grass: shadow `#2c8a72`, lit `#bfe04a`
- Player (Biscuit): teal `#30d3c1`, goggle/accents `#ff9d2e` `#ffc23a`
- Enemy (Brute): crimson `#d92f52`, eye `#ffe23a`, bone `#f0dcc0`
- Glow crystals `#52f2dc`

## Capture
`tools/capture/capture.sh mockups/cartoon-lit` writes shot.png; pass `"--capture --closeup"` for shot2.png.
