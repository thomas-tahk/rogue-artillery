# painterly (look G)

Hand-painted concept-art direction. Everything is code: thousands of tapered brush dabs (colour picked by form and light direction), no sprites. Low golden-hour sun behind the explosion gives the value structure: near-black foreground, bright focal point.

- `art.gd`: sky/clouds/ridges/terrain/tanks/explosion/shell/HUD as dab strokes; rim light on edges facing the sun, dark contour only on the shadow side (no uniform outline).
- `paint.gdshader`: screen pass with directional brush smear, wobbling edges, canvas weave and paper grain, warm/cool grade, vignette.
- Biscuit: faded olive, cream hand-painted stripe and roundel, bedroll, jerry can, red scrap on the antenna, warm headlamp. Brute: brick-red slab armour, hand-painted fangs, twin exhaust stacks, smouldering hit on the turret.
- HUD: riveted brass-framed painted-metal plates, leather turn banner, brass angle dial, power trough. Font: Kenney KenVector Future (CC0).

Capture: `tools/capture/capture.sh mockups/painterly` (shot.png), add `--capture --closeup` for shot2.png.

## What's weak

- Tanks are busy at close range: stroke texture reads as fur/crates in places, and rust is only subtle. Forms are blocky; barrels and muzzle brakes look odd.
- Biscuit's green is still the least "premium" colour; it fights the warm scene.
- Explosion fireball shows banding (stacked blob layers); smoke is one blobby pillar, not billowing.
- Terrain is muddy mid-brown with little detail; glazes are blotchy. Foreground rock is nearly invisible.
- Shell is tiny; trail is faint.
- HUD font is a techy sans, not matching the brass/leather material language; HUD also goes through the brush shader (slight softening).
- Closeup: barrels of the two tanks overlap. Sun is a flat disc there.
- All procedural: an actual painter's variation and hand-made shapes are missing. Real asset production would need a painter or a proper pipeline.
