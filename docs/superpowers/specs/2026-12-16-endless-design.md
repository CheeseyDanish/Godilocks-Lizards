# Endless mode

**Why:** players who finish (or want a break from) the chapters get puzzles that keep coming and slowly get harder.

## What the player sees
- An **Endless** card at the top of the map. It unlocks once chapter 1 is finished; before that it says so.
- The card shows the puzzle you're on and your best (the farthest puzzle reached). "Play" continues, "Start over" goes back to puzzle 1.
- Puzzles come one after another. Every 3 solved puzzles the difficulty steps up, through 7 steps; past the last step it stays at the hardest.
- No timer and no lives. Hints work as everywhere else.
- Endless puzzles don't move animals into the room and don't count towards the chapter progress.
- Endless mode may use any animal, including ones the player hasn't met yet (the user's call: "endless mode can spoil"). Tapping an animal shows its needs as usual.

## The difficulty steps
1. Small move-in boards (3x4), one animal.
2. 3x5 boards, two animals.
3. Fill boards: pieces around one or two animals already there.
4. 4x5 move-in, three animals of different kinds.
5. 4x5 fill boards with several animals whose needs clash.
6. Dusk and night boards: sleepers, hunters and night animals.
7. The biggest boards (5x5), four animals, any time of day.

## How it's made
- `tools/endless.py` writes `data/endless.json` (seeded, so it is reproducible) from the same rules, solver and hint writer as the chapters. Every puzzle has exactly one answer and hints that finish it.
- The game picks a random puzzle from the current step, avoiding the last few played. No board flipping: some hints name positions ("the left one").
- `tools/build.py` checks endless.json like the chapter levels; the GDScript rules must agree with every endless answer.

## Approaches considered
- **Pre-made pool (picked):** reuses the checked solver and hint writer; the game stays simple.
- Generating in the game: no hints (the hint writer is Python-only) and slow solving on big boards.
- Flipping boards for variety: breaks hints that name positions.

## Rules that stay
Animal needs come from data/critters.json, the same facts as the chapters; no puzzle puts an animal somewhere it's uncomfortable or next to something that eats it.
