# Night and Neighbours Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Spoiler-free tips with a first-tap nudge, predator sizes, dusk and night levels with sleeping animals, and tap-to-see animal info.

**Architecture:** The puzzle rules live twice, in `tools/levelgen.py` (solver, hint writer, level finder) and `scripts/rules.gd` (the game), and must match exactly. Both gain a `time` argument ("day", "dusk", "night") and a predator check. Levels are still built from `tools/chapters.py`, which gains a `time` and a `nudge` per level.

**Tech Stack:** Godot 4.8 (GDScript, UI built in code), Python 3 tools, JSON data.

**Spec:** `docs/superpowers/specs/2026-12-15-night-and-neighbours-design.md`

## Global Constraints

- The Python and GDScript rules give identical results for every board, time and roster.
- Every level has exactly one answer under its own `time`, and its stored hints lead to it.
- Day levels behave exactly as now: all 43 existing levels keep their answers.
- Never say different species share a tank; never present a predator beside its prey as fine.
- Every fact shown on a care card has a source; no claim that prey are stressed by the sight of a snake.
- Tips state only the rule (1–2 sentences, no placement advice). Advice goes in `nudge`.
- Warm-loving night animals (Pretzel, Velvet) are never awake in a night level.
- Warm Spot isn't its own git repo, so there are no commits. Before Task 1, refresh the backup zip in Downloads (`warm-spot-godot.zip`).

## Two calls made while planning (also written into the design doc)

1. **Sleeping animals don't count as company.** An asleep animal is tucked in its hide, so awake loners ignore it. Without this, the predator rule never matters, because an awake loner already forbids every neighbour.
2. **At dusk only the twilight animals are awake** (Ember, Noodle); night animals wake once it's fully dark. Otherwise no small animal is ever asleep beside an awake predator and the predator rule never matters. Dusk is where it bites: Noodle must stay away from sleeping Pip, Snap and Moss.
3. **No extra Wild friends level.** Velvet wants Warm but is only awake at night, when rocks are cold, so a dusk or night level for the pair can't work.

## The rule, exactly (both languages)

```
SIZE_RANK = {tiny: 0, small: 1, medium: 2, big: 3}
awake(crit, time): day -> true; dusk -> crit.active == dusk; night -> crit.active == night
is_prey(pred, prey, prey_letter): pred.eats != "" and SIZE_RANK[prey.size] <= SIZE_RANK[pred.eats]
    and prey.type in pred.prey.split(" ") and prey_letter not in pred.spares
status(g, r, c, time="day"):
    awake_others = critter letters in the 8 tiles whose critter is awake(time)
    safe_ok = no x in awake_others with is_prey(roster[x], crit, g[r][c])
    if not awake(crit, time):
        heat_ok = light_ok = soak_ok = social_ok = true; asleep = true; ok = safe_ok
    else:
        rocks = count R on 4 sides, or 0 when time == night
        heat = band(rocks - count W on 4 sides)
        light_ok = time != day or light == crit.light
        soak_ok as now; social_ok = company_ok(crit, awake_others)
        asleep = false; ok = heat_ok and light_ok and soak_ok and social_ok and safe_ok
    the dict also carries "safe_ok" and "asleep"
```

Critter data (`data/critters.json`, new keys on every critter, default `""` for eats/prey/spares):

| Letter | size | eats | prey | spares | diet line (shown on card) and source |
|---|---|---|---|---|---|
| D Sol | medium | small | gecko crested skink | | Wild bearded dragons eat insects, plants and smaller lizards. VCA Hospitals |
| C Noodle | medium | small | gecko crested skink frog | | Young corn snakes eat small lizards and tree frogs. Smithsonian National Zoo |
| A Velvet | medium | small | gecko crested skink frog | M | Eats frogs and lizards, but never its humming frog lodger. Live Science |
| F Moss | small | tiny | frog | | Eats insects, and sometimes smaller frogs. ZSL London Zoo |
| Y Pretzel | big | medium | | | Eats rodents and birds, so nobody here is at risk. (no prey types) |
| M Dot | tiny | | | | |
| G X S | small | | | | |
| V | medium | | | | |
| T L K H | big | | | | |

---

### Task 1: Time-aware rules and predators in the Python tool

**Files:**
- Modify: `data/critters.json` (keys from the table above: `size`, `eats`, `prey`, `spares`, `diet`, `diet_src`)
- Modify: `tools/levelgen.py`
- Create: `tools/test_rules.py` (plain asserts, run with `python tools/test_rules.py`)

**Interfaces:**
- Produces: `awake(crit, time) -> bool`, `is_prey(pred, prey, letter) -> bool`, `status(g, r, c, time="day") -> dict` (adds `safe_ok`, `asleep`), and `time` passed through `is_solved(g, time)`, `solve(rows, tokens, limit, time)`, `solved_move(g, tokens, time)`, `terrain_ok(g, r, c, time)`, `solve_move(rows, tokens, limit, time)`. Level-driven functions read `level.get("time", "day")`.

- [ ] **Step 1: Write the failing tests** in `tools/test_rules.py`:
  - `test_day_unchanged`: for every level in levels.json, `status` on its solution with time "day" gives ok for every critter.
  - `test_night_rocks_cold`: `["RRR","RXR","RRR"]` night: Pip status heat == "Mild"; `["...","WX.","..."]` night: heat == "Cool" and ok is True.
  - `test_dusk_rocks_warm_light_free`: `[".R.","PGP",".P."]` dusk: Ember heat "Warm", light_ok True, ok True; same board day: ok False.
  - `test_sleeper_safe`: `["CX"]` dusk: Pip asleep, safe_ok False, ok False; Noodle social_ok True (a sleeper isn't company). `["C.X"]` dusk: Pip ok True. `["GX"]` night: Ember asleep, Pip social_ok True.
  - `test_spares`: `is_prey(A, M, "M")` False; `is_prey(A, F, "F")` True; `is_prey(F, M, "M")` True; `is_prey(Y, X, "X")` False; `is_prey(D, M, "M")` False (frog not in Sol's prey).
- [ ] **Step 2: Run** `python tools/test_rules.py`. Expected: fails (no `time` argument / no `is_prey`).
- [ ] **Step 3: Implement** the rule above and the data keys; thread `time` through every function listed.
- [ ] **Step 4: Run** `python tools/test_rules.py` then `python tools/levelgen.py check`. Expected: all pass; "43 levels, 0 failed".

### Task 2: The same rules in the game

**Files:**
- Modify: `scripts/rules.gd` (`status`, `is_solved`, `solve`, `solved_move`, `solve_move` gain `time: String = "day"` as the last argument; add `static func awake(crit: Dictionary, time: String) -> bool` and `static func is_prey(pred: Dictionary, prey: Dictionary, letter: String) -> bool`)
- Modify: `scripts/store.gd` (default `size`, `eats`, `prey`, `spares`, `diet`, `diet_src` to "")
- Modify: `tests/run_tests.gd`, `tests/smoke_test.gd` (pass `l.get("time", "day")`)
- Create: `tests/rules_test.gd` (the five Task 1 cases, same boards and expectations)

**Interfaces:**
- Consumes: the rule and data from Task 1.
- Produces: `Rules.status(g, r, c, roster, time)` with keys `heat`, `light`, `heat_ok`, `light_ok`, `soak_ok`, `social_ok`, `safe_ok`, `asleep`, `complete`, `ok`.

- [ ] **Step 1:** Write `tests/rules_test.gd` with the five cases. Run `godot --headless -s res://tests/rules_test.gd`; expected: fails.
- [ ] **Step 2:** Implement. In `_rec_move`, the early check stays `heat_ok and light_ok and soak_ok` (true for sleepers).
- [ ] **Step 3:** Run `rules_test.gd`, `run_tests.gd` and `smoke_test.gd`. Expected: all pass, "43 levels checked, 0 failed".

### Task 3: Tips become rules, advice becomes nudges

**Files:**
- Modify: `tools/chapters.py` (each level gets `tip` = rule only and `nudge` = the old advice; levels may set `time`; tuple becomes `(id, name, mode, rows, tokens, tip, nudge, catch[, time])`, existing ids `(id, tip, nudge)`)
- Modify: `tools/levelgen.py` `wants(k, time)`: at dusk and night drop the light words and add "after sunset"; for an asleep critter return "asleep, so just keep it away from <awake predators of it>".
- Modify: `scripts/play.gd`: `var nudged := false`, reset in `start_level`; `do_hint()` shows `lv["nudge"]` in the hint box and returns the first time if the level has one; `tap()` on a base critter also sets `show_tip = false` and `hint_text = ""`.

- [ ] **Step 1:** Rewrite all 43 tips. Check rule: a tip may name pieces and needs, never tiles, counts of placements, or where something goes. Example: sol-1 tip "Rocks on Sol's four sides warm it. Two rocks make it hot, which bearded dragons love." nudge "Only one spot has two rocks on its sides."
- [ ] **Step 2:** Run `python tools/chapters.py` then `python tools/levelgen.py check`. Expected: 43 levels, 0 failed; every level has non-empty `tip` and `nudge` (add that assertion to `cmd_check`).
- [ ] **Step 3:** In Godot, start sol-1, tap Hint once: hint box shows the nudge and the board is unchanged; tap again: a piece is placed. Tap the pinned critter in sol-2 while the tip shows: its needs card appears. (Check with the scratchpad capture script.)

### Task 4: Dusk and night levels

**Files:**
- Modify: `tools/chapters.py`: add "Ember at dusk" (time dusk) to Ember's chapter, and a new chapter "Night shift" (star "X", idea "After sunset, rocks cool and day animals sleep") after Moss's chapter with four levels. The Wild friends chapter moves to index 13; set `world` 13 for M and A in `critters.json`.
- Night shift levels, in order: (1) night move-in, Pip and a sleeping tortoise: cold rocks, water cools; (2) night fill with Snap: water on a corner keeps it mild; (3) dusk move-in with Noodle awake and Pip asleep: keep the predator off the sleeper; (4) dusk fill with Ember, Noodle and a sleeping Snap.
- Use `explore.py` helpers (scratchpad) or `find_fill` / `random_move` with the `time` argument to find layouts with exactly one answer. Night fill levels use only one neutral piece kind (R or P, not both), because at night they act the same and would swap.

- [ ] **Step 1:** Find and add the five levels with tips, nudges and catches.
- [ ] **Step 2:** Run `python tools/chapters.py`, `python tools/levelgen.py check` and Godot `run_tests.gd`. Expected: 48 levels, 0 failed.

### Task 5: The play screen shows time, sleep and danger

**Files:**
- Modify: `tools/wild_art.py` → regenerate `scripts/art_wild.gd` with three icons: `icon_danger` (a paw with a red bar: "keep away"), `icon_moon`, `icon_dusk`.
- Modify: `scripts/play.gd`: `stat`, `solved_now` pass `lv.get("time","day")`; `mood` returns "sleep" for an asleep critter that is ok; `problem` returns "icon_danger" when `safe_ok` is false (checked first); pass `"time"` to `board.show_state`; the needs card for an asleep critter says "Asleep: keep animals that eat it away."
- Modify: `scripts/board.gd`: `time` in state; dusk tints the bed warm orange (`Color(1.0, 0.78, 0.55)` multiply) and night deep blue (`Color(0.55, 0.62, 0.95)`); the top bar shows the moon or dusk icon.

- [ ] **Step 1:** Implement, then screenshot a dusk and a night level with the capture script. Expected: tint visible, sleeping faces on sleepers, danger badge when a sleeper is placed next to Noodle.
- [ ] **Step 2:** Run `smoke_test.gd`. Expected: 48 levels played, 0 failed.

### Task 6: Care cards, help and map

**Files:**
- Modify: `scripts/main.gd` care card: a line "Predator: small" (or tiny, medium) or "Not a predator", then `diet` and "Source: `diet_src`"; How to play gains "Neighbours are separate homes on a shelf: the eight tiles around a critter are the homes it can see." and "At dusk rocks are still warm and light doesn't matter. At night rocks go cold. Sleeping animals only need no hungry predator beside them."
- Modify: `scripts/texts.gd` if the card lines live there.

- [ ] **Step 1:** Implement, screenshot the care cards for Noodle, Pretzel and Biscuit and the help sheet. Expected: labels and sources read correctly; Night shift banner on the map.

### Task 7: Finish

- [ ] Update `README.md` (night, dusk, predators), `TODO.md` (tick the three answered items), the design doc (the two planning calls).
- [ ] Run everything: `python tools/test_rules.py`, `python tools/levelgen.py check`, Godot `rules_test.gd`, `run_tests.gd`, `smoke_test.gd`. Expected: all pass with 48 levels.
- [ ] Launch the game for Andrew.

## Review Focus

- A saved board from the old version for a level whose rules changed: it should load, and the level stays solvable (no stale "solved" mark lost).
- Undo after the nudge: the nudge takes no undo step, so Undo should undo the last real move, not "un-nudge".
- A night move-in where the player puts a day animal on rocks: it sleeps happily, with no heat complaint.
- Restarting a level resets `nudged`, so the first Hint tap shows the nudge again.
- Delayed-faces setting with a sleeper: an asleep, safe critter shows its sleeping face, not "wait".
