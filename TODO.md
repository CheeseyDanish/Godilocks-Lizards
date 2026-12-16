# Warm Spot to-do

## Done (2026-12-15): spoiler-free tips, neighbours, dusk and night

Design: [docs/superpowers/specs/2026-12-15-night-and-neighbours-design.md](docs/superpowers/specs/2026-12-15-night-and-neighbours-design.md),
plan: [docs/superpowers/plans/2026-12-15-night-and-neighbours.md](docs/superpowers/plans/2026-12-15-night-and-neighbours.md).
Run `python tools/build.py` after any change to rebuild and check everything.

## Ideas

### Big animals that take up several tiles

A caiman, alligator or crocodile that covers more than one tile (for example 2x1, or 3x1 for a big
crocodile).

- Fits best in **Wild friends** (or its own wild chapter), not as a pet. Crocodilians aren't suitable
  pets, so the game should show them in the wild only. Check this against a source before building,
  in line with the "accurate, and no animal mistreated" rule.
- Candidate: the spectacled caiman (South America, so it could share the rainforest setting with Dot
  and Velvet). Check its real habits: basking, water, and what it eats.
- It would be the game's first **Predator: big**, eating small and medium animals. Predator sizes now
  exist (`size`, `eats`, `prey`, `spares` in `data/critters.json`), so this is a data entry plus art. Every small animal
  would need to stay clear of it.
- Rules to work out:
  - Its "sides" become every tile touching its body, so heat and shade add up along its whole length.
  - It needs water, and probably a pond tile, with part of its body in or beside the water.
  - Move-in levels need a way to place and rotate a long piece.
- Engine work: the board, the solver (`scripts/rules.gd` and `tools/levelgen.py`), the hint writer and
  the drawing all assume one critter per tile today.

### Big pieces you can place

Pieces that cover more than one tile, like:

- a **pond** (2x1 or 2x2 water) that cools and wets everything around it,
- a **long log** or **rock slab** (2x1) that warms both tiles' neighbours,
- a **plant clump** that shades a wider area.

These need the same multi-tile support as big animals, plus a way to rotate them in the tray, so it
makes sense to build both together.
