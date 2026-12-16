# Warm Spot to-do

## Done (2026-12-16): mixed puzzles in endless

Critters and pieces in one tray, every open tile filled (`"mode": "mixed"`). Three new endless steps:
Mix and match (4x4, at least "count" reasoning), Sharing a room (4x5) and Tangled up (5x5), both needing
if-then reasoning. `tools/mixlab.py` grades puzzles (scan, count, if-then, deeper) and writes the hints.
Design log: [docs/design-consult/](docs/design-consult/). Next: a chapter that introduces mixed puzzles,
a reasoning floor for the move-in steps, and a count of unhappy critters instead of faces in hard steps.

## Done (2026-12-16): endless mode

Design: [docs/superpowers/specs/2026-12-16-endless-design.md](docs/superpowers/specs/2026-12-16-endless-design.md).
Seven steps of pre-made, checked puzzles (`tools/endless.py` -> `data/endless.json`), a card on the map,
and a win card that steps up every 3 puzzles.

## Done (2026-12-16): Specs the caiman, the first big animal

Design: [docs/superpowers/specs/2026-12-16-caiman-design.md](docs/superpowers/specs/2026-12-16-caiman-design.md),
plan: [docs/superpowers/plans/2026-12-16-caiman.md](docs/superpowers/plans/2026-12-16-caiman.md).

- Specs the spectacled caiman: wild only, two tiles long, a big predator that hunts at dusk, with its own
  River bank chapter (six levels) after Wild friends.
- Numbered tiles: a big animal's tiles share a letter and number (`J1 J1`, a second caiman is `J2 J2`),
  so every existing level reads exactly as before.
- Heat, light, water and neighbours count around the whole body; the solvers and hint writers place it
  lying across or up and down; on the board you tap to place it and tap its head to turn it.
- `tools/agree.py` and `tests/agree_test.gd` check the Python and game rules give the same answer on
  3,000 random boards; the build parses every script first, so a script error fails fast instead of hanging.
- Still open: crocodiles and alligators (3 tiles?) and big pieces, below.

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

### Big pieces you can place

Pieces that cover more than one tile, like:

- a **pond** (2x1 or 2x2 water) that cools and wets everything around it,
- a **long log** or **rock slab** (2x1) that warms both tiles' neighbours,
- a **plant clump** that shades a wider area.

The board, solvers, hint writer and drawing already handle 2-tile animals (numbered tiles, turning,
whole-body status) since the caiman, so big pieces can reuse that: a piece would take a number like
an animal does, and the tray would need a way to turn it.

### Feeding the terrarium animals

Andrew's idea (2026-12-16): an option to feed the animals in your terrariums, with accurate diets.

- Each animal gets only what it really eats, from a source: greens and flowers for most tortoises, live insects
  for leopard geckos, fruit mix plus insects for crested geckos, rodents for snakes, and so on.
- How often matters as much as what: adult corn snakes and royal pythons eat only every week or two, while
  tortoises graze daily. The game must never reward overfeeding, in line with the "no animal mistreated" rule.
- Wild friends aren't fed by the player: they find their own food.
- Open questions: where it lives (the room screen?), whether it ties into the puzzles, and what it gives back.
