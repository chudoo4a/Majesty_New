# Goblin King (prototype)

Top-down indirect-control strategy prototype (Majesty-like vibe).
Goal: goblins must carry the fat goblin king on a stretcher across a procedurally generated map to the finish.

## Current prototype status (steps 1-3)
- [x] Godot 4 project skeleton
- [x] Procedural map generation (cellular automata + guaranteed start→finish corridor) with AStarGrid2D pathing
- [x] King on stretcher: RMB sets target marker, stretcher moves only when enough carriers are attached
- [ ] Real goblin carriers with Utility AI (next)
- [ ] Stimuli (gold/food/flag/drum/fear)
- [ ] Enemies + combat
- [ ] Progression/equipment

## Run
1. Open the folder in **Godot 4.x** (4.2+).
2. Run the main scene (`scenes/Main.tscn`).

## Controls
- **RMB**: set target marker for the stretcher (where goblins should carry the king)
- **WASD**: pan camera
- **Mouse wheel**: zoom
- **C / X**: (prototype debug) attach / release a dummy carrier
- **Space**: toggle debug drawing (grid/path)
- **R**: regenerate map

## Prototype rule (variant A)
The player does **not** drag the king directly. The player sets a destination marker; the stretcher moves only when goblins are carrying it (>=2 carriers to start moving, speed scales up to 6).

## Structure
- `scenes/Main.tscn` — entry scene
- `scripts/main.gd` — wiring, camera, HUD, input
- `scripts/map_generator.gd` — procedural map + AStar pathfinding
- `scripts/king_stretcher.gd` — king payload, target/path, carrier logic
- `art/concepts/` — concept prompts/references for the king

## Art notes
King concept: fat goblin in a crown, sitting on a pile of pillows, on a wooden stretcher that 6 goblins can carry (with/without carriers). See `art/concepts/PROMPTS.md`.
