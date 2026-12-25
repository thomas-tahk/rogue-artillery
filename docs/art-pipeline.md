# Art pipeline: from idea to animated game asset

Status: on trial with the first hero, Biscuit (started 2026-12-20). Not proven yet. Current step: see `docs/chief/STATE.md`.

| # | Who | What happens | Result |
|---|---|---|---|
| 1 | Claude | Writes the image prompt | Prompt in `docs/chief/heroes-draft.md` |
| 2 | Thomas | Pastes it into ChatGPT, saves the images | Concept art in `art/inbox/` (not used in the game) |
| 3 | Thomas | Picks a favourite, or "none" → back to 1 | One chosen design |
| 4 | Thomas | Uploads it to Meshy or Tripo (websites, AI does the modelling), downloads the file | 3D model |
| 5 | Claude | Cleans it up in Blender by script and splits it into hull, turret, barrel, treads | Game-ready model |
| 6 | Claude | Puts it in Godot: animation, lighting, effects, HUD; records a clip off-screen | Short clip of it firing |
| 7 | Thomas | Watches the clip. Pass = doesn't call it cheap | Keep the pipeline, or rethink |

## Good to know
- **Animation** comes from moving the model's parts in Godot (aim, recoil, drive, bounce, blow apart). ChatGPT never draws animation frames.
- **Shells, explosions, smoke** are made in Godot, not by this pipeline.
- **Thomas doesn't need to learn Blender.** Claude runs it by script with no window. It's free but not installed yet; ask him before installing.
- **Scripts can't hand-sculpt.** A badly misshapen model gets regenerated, not repaired.

## Risks the trial should answer
- The 3D tool may fuse everything into one lump. Then: cut it apart in Blender, or generate the parts separately.
- Keeping every hero in one style. One vehicle won't prove this.

## Before selling the game
- Check the 3D tool's current terms. As of Dec 2026, comparison guides said Meshy's free models need credit and Tripo's free models can't be used commercially; paid plans were about $20/month.
- Steam requires disclosing AI-made art that ships in the game.

## If the trial passes
Repeat per hero and enemy, and look at automating steps 2 and 4.
