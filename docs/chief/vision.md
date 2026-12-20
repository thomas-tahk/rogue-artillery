# Vision — Rogue Artillery

Source of truth for design detail: [`docs/GDD.md`](../GDD.md). This file is the chief's summary of intent plus the defaults chosen without a Shape session (owner asked for shape-by-default, 2026-11-04). Disagree with any line → say so on the milestone PR.

## Intent
A single-player, turn-based artillery roguelite: Gunbound's "fight the physics" shot-making inside a Slay-the-Spire-style run (battle → reward → choice → next battle, permadeath, meta unlocks). A roster of hero vehicles, each a character with its own look and unique shots/abilities (like Slay the Spire's characters, not a War Thunder garage); the chosen hero is built up during the run. Variety comes from enemies and biome weather/hazards, not cards.

## Goals
- Satisfying, readable shots: angle + power + wind, arcing projectiles, destructible terrain that matters (craters, ring-outs).
- One run = one long act (not StS's 3 acts), dense with fights, shops and events. Exact length open.
- Learnable enemy personalities instead of telegraphed intents.
- Playable on PC; the build also runs in a browser so the owner can test from anywhere.

## Non-goals (for now)
- Multiplayer, mobile port, final art/audio, 2.5D.
- Deckbuilding of any kind (GDD: "not a deckbuilder").

## Anti-goals
- Timing-based power (GDD rules out the hold-and-release power bar).
- Enemy intent telegraphs.
- Random-per-turn weather noise (weather belongs to the biome) — per-turn *wind* is allowed.

## Project done-gate
"In a browser, I start a run, fight through a branching map of battles, shops and events in one biome, spend scrap on upgrades between battles, and either beat the final boss or die and start a new run."

## Milestones
| # | Name | Done-gate |
|---|---|---|
| M1 | First real battle | "In a browser, I trade shots with an enemy tank in turns (move, aim, set power, fire, wind matters), one of us dies or falls off the map, a You Win / You Lose screen appears, and R starts a fresh battle on new terrain." |
| M2 | Battle feel | Explosion particles, screen shake, camera follows the shell, trajectory feel tuned; mouse click-drag aiming (GDD controls). |
| M3 | Run skeleton | A node map of 3–4 battles + mini-boss; scrap earned; one shop with the four upgrade paths; permadeath → new run. |
| M4 | Enemy variety | 3+ enemy types with distinct, learnable behaviour; a mini-boss. |
| M5 | First biome | Grasslands weather/hazards; pixel-bitmap terrain (replacing tiles) with dirt/stone/metal. |

## Shape notes from him (2026-11-12)
- **Close-range extreme is a real strategy.** A build can drive into melee range and ram, or fire short-range weapons (blast, spread). This is the Defense/Melee path's identity. It needs mobility, armour and close-range shots to work together.
- **Look:** stylized and timeless, like his main inspiration's art, never retro for its own sake. Stand-in art must look like a finished demo. Compare several rendered looks before picking one. Setting and lore come after, to match the look.
- **Look round 1 verdict (2026-11-12, #10):** none great. B Cartoon is closest to what he imagined but flat: no light or shading, no depth, tanks without personality, generic clip-art feel, "and then some". E Hi-bit pixel is his favourite overall. Round 2: B's cartoon style with E's lighting and depth, plus one mockup made with real CC0 art packs.
- **Idea (his, 2026-11-12): silhouette map.** Look A's silhouettes as a special map or weather where vision is obscured: the art pushes to an extreme silhouette version of the main style. Fits the GDD's weather/visibility system (low visibility favours mobile builds). Likely a lighting/shader layer over the main style, not separate art. Park until the look and the map design are settled.
- **Look round 2 verdict (2026-11-17, #10):** F "cartoon-lit" is the direction; not perfect. Polish it. Close-up framing is a feature (max in-game zoom, e.g. a ramming moment), not the default view.
- **Shape round 1 answers (2026-11-17, #9):**
  - Q1 find the fun first: ok.
  - Q2 battles: A, skill shots. Missing is part of the fun; hits and unintuitive trick shots are the reward. Likely grows into C (a limited extra action per turn) later; avoid the word "jump". Limited actions settled in a later round.
  - Q3 free power (W/S): keep, but it makes shots more predictable than Gunbound; playtest that it's a good departure.
  - Q4 enemy count varies per battle, 1 to many (StS-style). Swarms you blast out of or mow down with an overpowered build are wanted moments. Some bosses have adds. No cap of 3.
  - Q5 length: short, exact numbers open. No forced countdown timers in single player. Build and test 1 full act before designing more acts.
  - Q6: plays in browser / Windows PC when a build is ready.

- **Look round 3 verdict (2026-12-15):** polished F is "still cheap, mobile game lacking substance". Code-drawn cartoon has hit its ceiling. Next: 2–3 rendered directions aimed at weight/substance.
- **Shape round 2 answers (2026-12-15, #11):**
  - Q1 turn: start simple — limited movement, commit to a position, aim, shoot (skipping the shot allowed, niche). Extra actions are earned during the run. Starting kit open to tuning.
  - Q2 shots: each hero vehicle has its own unique-looking, unique-feeling attacks. Heroes are characters, not garage loadouts. *Default (mine):* each hero has its own upgrade pool plus a shared pool; build and test with 1 hero first.
  - Q3 upgrades: both stats and abilities. Must be able to scale to absurd power-fantasy ("evil laughter") — but earned, late in a good run.
  - Q4: pick-1-of-3 after battles + currency spent in shops. "Scrap" is a working name only.
  - Q5 map: no 3-act structure; one long act is fine, filled with more shops, events and fights. 8 stops for the first test build; the real run is longer.
- **Look round 4 verdict (2026-12-19):** "not sure I like these a whole lot better"; J (stylized 3D) is best of H/I/J. Wanted: a happy medium between F and J, with more room for whimsy and silliness. Move away from realistic-looking tanks/vehicles for the most part, even though combat stays grounded in physics until modifiers escalate it. He is considering an AI-assisted asset pipeline before settling the look; undecided.

## Assumptions (unverified; Research queue)
- **Assumption:** the discrete-action-per-turn question in `docs/TODO_research.md` can wait until M3; M1 uses classic move-then-shoot turns. *(open)*
- **Assumption:** tile-based terrain (16 px tiles) is good enough until M5; the GDD's pixel-bitmap terrain is a later swap behind the same `Terrain` API. *(open)*
- **Assumption:** setting power with keys (not a timing bar) satisfies the GDD's "no timing-based power mechanic". *(open — owner call, see docs/questions/M1.md)*
- **Assumption:** Godot 4.3 web export (no threads, Compatibility renderer) runs the game well enough in a work browser. *(verified locally in headless Chromium, 2026-11-04)*
