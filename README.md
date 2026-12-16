# Warm Spot (Godot 4)

A cozy critter logic puzzle. Opens in Godot 4.2 or newer; tested in Godot 4.2.2 and 4.8.

## Open it
1. Clone the repository: `git clone https://github.com/CheeseyDanish/Godilocks-Lizards.git`
   (or download it from GitHub as a zip and unzip it).
2. In the Godot project manager, choose **Import**, pick `project.godot` in that folder, then **Import & Edit**.
3. Press **F5** (or the Play button, top right) to run it. The window is phone shaped.

## What's in it
- 54 levels in 15 chapters, one per animal plus a Night shift chapter. Each chapter opens with a move-in level that
  introduces its animal, then puzzles built around what makes that animal different
  (Ember the leopard gecko can't take much heat, Pretzel the python soaks but must stay warm, and so on).
  Every new idea gets a tip of one or two sentences on the level where it first matters. Tips state
  the rule only; the first Hint tap gives a nudge in words, and later taps place pieces.
- 12 pet critters plus the Wild friends chapter: Dot the dotted humming frog and Velvet the tarantula,
  who share burrows in the Peruvian rainforest. They need each other close by, live on a forest-floor
  board, and appear in the room as a peek into their burrow rather than a terrarium.
- The River bank chapter: Specs the spectacled caiman, the first big animal. It's two tiles long (tap
  to place it, tap its head to turn it), counts heat, light and water around its whole body, lives
  alone, and hunts frogs and lizards at dusk. Wild only: caimans aren't pets.
- Endless mode: the card at the top of the map, unlocked once the first chapter is done. Puzzles keep
  coming, and every 3 solved the difficulty steps up, through 10 steps from one animal on a small board to
  mixed puzzles, where critters and pieces share the tray and every open tile gets filled, so where each
  critter goes changes what the others feel. Mixed steps only use puzzles that need real reasoning
  (`tools/mixlab.py` grades every puzzle by the hardest step it needs). Any animal can turn up, met or not. Endless puzzles don't
  count towards chapters or move animals into the room. "Start over" goes back to puzzle 1 and keeps your best.
- Numbered tiles: in `levels.json` a big animal's tiles share a letter and number, so `J1J1` is one
  caiman lying across and a second caiman would be `J2`. One-tile animals and pieces stay one letter.
- Neighbour rules follow the care research. Each critter has its own home on a shelf, and the eight
  tiles around it are the homes it can see: most animals live alone, red-foot tortoises may share with
  their own kind, tree frogs need other frogs, and the wild pair need each other.
- Predators by size, from each animal's real diet: a predator must never sit beside an animal it
  would eat (corn snakes eat small lizards and frogs, White's tree frogs eat smaller frogs, and so on).
  Care cards show each animal's size, diet and source.
- Dusk and night levels. At dusk the rocks still hold the day's heat, light no longer matters, and only
  twilight animals (Ember, Noodle) are up. At night the rocks have gone cold. Sleeping animals show their
  sleeping face and only need no hungry predator beside them.
- Map, board, piece tray, hints, undo and restart, the win screen with auto-advance,
  the habitat room (homes to scale, day, evening and night), the critter book, care cards and settings.
- Progress saves to the player's device (`user://warmspot.json`).

## Folders
- `scripts/rules.gd`: the puzzle rules and the solver (same as the web version).
- `scripts/play.gd`, `board.gd`, `piece_button.gd`: the play screen.
- `scripts/main.gd`: every other screen and the dialogs.
- `scripts/store.gd`, `art.gd`, `sfx.gd`: data and saving, pictures and styles, sounds (made in code, no audio files).
- `scripts/art_data.gd`: every picture as SVG text. It's generated from the web version by
  `web/tools/export_godot.js`, so change the art there and export again rather than editing it by hand.
- `data/`: levels and critters. Each chapter in `levels.json` has a name, the idea it teaches,
  its star critter, and an optional room decoration; each level has a `tip`.
- `tools/levelgen.py`: the rules in Python, a solver, a hint writer and a level finder.
  `python tools/levelgen.py check` confirms every level has exactly one answer and its hints reach it.
- `tools/endless.py`: writes the endless puzzles to `data/endless.json` (seeded, several minutes:
  `python tools/build.py --endless`); `python tools/endless.py check` confirms each has one answer.
- `tools/chapters.py`: the chapter plan. Change it and run it to rebuild `data/levels.json`.
- `tools/wild_art.py`: draws the wild animals (Dot, Velvet and Specs), the dusk, night and predator
  icons, and the cold night rock into `scripts/art_wild.gd`.
- `tools/build.py`: rebuilds everything generated and runs every check below in one go
  (`--check` to only check, `--play` to open the game afterwards).
- `fonts/`: Fredoka and Nunito, free under the SIL Open Font License (see `fonts/OFL.txt`).

## Checks
`python tools/build.py` runs all of these, after parsing every script on its own so a script error
fails at once instead of hanging a test. One at a time, from this folder, with Godot on your PATH:
- `python tools/test_rules.py` checks the dusk, night and predator rules in Python;
  `godot --headless -s res://tests/rules_test.gd` checks the same cases in the game.
- `python tools/agree.py` writes 3,000 random boards (some with caimans) and
  `godot --headless -s res://tests/agree_test.gd` checks the game's rules agree with Python's on every one.
- `godot --headless -s res://tests/play_test.gd` checks the comfy counter, the nudge after Restart, tapping a
  critter, placing, turning, erasing and hinting a caiman, and endless mode (unlocking, stepping up, saving).
- `godot --headless -s res://tests/leak_test.gd` plays every level, screen and dialog five times and checks nothing piles up in memory.
- `godot --headless -s res://tests/run_tests.gd` checks that every level and endless puzzle has exactly one answer.
- `godot --headless -s res://tests/smoke_test.gd` opens the game, solves every level with hints,
  and opens every screen and dialog. It puts your own saved progress back afterwards.

## Keys (on a computer)
R, P, W pick rock, plant or water. E picks Clear. Ctrl+Z undoes. Esc closes a dialog.
