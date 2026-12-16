# Warm Spot to-do

## Done (2026-12-15): spoiler-free tips, neighbours, dusk and night

Design: [docs/superpowers/specs/2026-12-15-night-and-neighbours-design.md](docs/superpowers/specs/2026-12-15-night-and-neighbours-design.md),
plan: [docs/superpowers/plans/2026-12-15-night-and-neighbours.md](docs/superpowers/plans/2026-12-15-night-and-neighbours.md).
Run `python tools/build.py` after any change to rebuild and check everything.

Follow-up polish (2026-12-16), from the final review:

- Move-in hints only blame a hunter or its prey when that's really why the other spots were ruled out.
- A critter waiting in the tray on a dusk or night level shows "Asleep" if it will be asleep once placed.
- With delayed faces, a sleeper's card says it's asleep instead of "Fill the eight tiles...".
- Every care card cites a diet source, and prey cards also cite the diet sources of the animals that would eat them.
- Removed the unused moon and dusk icons.
- Memory: `tests/leak_test.gd` plays everything five times and checks nothing piles up; the game stops its
  sounds before quitting so Godot reports no leaks at exit.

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

### Feeding the terrarium animals

Andrew's idea (2026-12-16): an option to feed the animals in your terrariums, with accurate diets.

- Each animal gets only what it really eats, from a source: greens and flowers for most tortoises, live insects
  for leopard geckos, fruit mix plus insects for crested geckos, rodents for snakes, and so on.
- How often matters as much as what: adult corn snakes and royal pythons eat only every week or two, while
  tortoises graze daily. The game must never reward overfeeding, in line with the "no animal mistreated" rule.
- Wild friends aren't fed by the player: they find their own food.
- Open questions: where it lives (the room screen?), whether it ties into the puzzles, and what it gives back.
