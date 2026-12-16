# Warm Spot: the caiman, the game's first big animal

Date: 2026-12-16. Builds on night and neighbours (48 levels, 14 chapters) and its follow-up polish.
Read with [2026-12-15-night-and-neighbours-design.md](2026-12-15-night-and-neighbours-design.md), whose
rules (shelf of homes, neighbour rules, predator sizes, dusk and night) all still hold.

## Why

Andrew wants a crocodilian that covers more than one tile: something big that makes a new kind of
puzzle, planned around a shape rather than single tiles. It is also the game's first "Predator: big".
Big placeable pieces (pond, long log, plant clump) come in a later sprint on the same support
("one thing at a time").

## Goals, non-goals, anti-goals

- Goal: a 2-tile caiman with its own chapter, following the pattern of every other animal (Andrew):
  1. a move-in level where you place it yourself,
  2. levels about its needs,
  3. levels where it already lies on the board and you keep everyone happy around it,
  4. afterwards it can appear in later levels alongside the others.
- Goal: every level still has exactly one answer, reachable by reasoning, with hints that explain it.
  Tips state only the rule; the first Hint tap gives a nudge.
- Goal: every fact about the caiman on its care card has a source.
- Non-goal: big placeable pieces (pond, log, plant clump), 3-tile animals, shapes other than a
  straight 2x1. The new support should not rule them out, but builds none of them.
- Non-goal: feeding (a separate idea in TODO.md).
- Anti-goal: a caiman as a pet. It is wild only, shown in the rainforest like Dot and Velvet, and the
  care card says so. Anti-goal (from the earlier design): anything implying a predator beside its prey
  is fine. Anti-goal: a caiman that is "half comfy": it is one animal with one set of needs.

## Facts this rests on (checked 2026-12-16)

- Spectacled caiman, *Caiman crocodilus*, lives in the Amazon basin, including the Peruvian Amazon,
  so it shares the Wild friends' rainforest setting. (Animal Diversity Web; Wikipedia.)
- Size: most adults 1.1 to 2.6 m, 7 to 40 kg. Bigger than every other animal in the game. (Wikipedia.)
- It feeds mainly at night, and is also active at twilight (crepuscular). (Animal Diversity Web.)
- It spends much of the day basking on mudflats and in sunlit streams, usually resting on shore or
  partly in water. (Animal Diversity Web; Wikipedia.)
- Diet: over 105 prey types recorded: snails, crabs and fish, plus amphibians, reptiles, birds and
  mammals; young ones mostly eat land invertebrates. (Wikipedia; Animal Diversity Web.)
- Social: wild caimans overlap in range without holding territory, but keep their distance in the
  water, rank each other by size, and turn territorial in the breeding season. (Drews 1990,
  Herpetological Journal; Wikipedia.) No source says they seek company, so it is a **Loner**.
- Not found: any source that it eats tarantulas. So Velvet is **not** its prey. Dot (a frog) is.

## The design

### 1. The caiman

| Field | Value |
|---|---|
| Letter | `J` (from *jacaretinga*, its Brazilian name; `C` is Noodle) |
| Name | Specs (a nod to "spectacled"; Andrew can rename) |
| Animal | Spectacled caiman |
| Shape | 2 tiles in a straight line, lying across or up and down |
| Heat | Warm |
| Light | Sun (it basks by day) |
| Water | Soaker: needs water next to its body |
| Neighbours | Loner |
| Active | Dusk (Andrew agreed 2026-12-16). By day everyone is awake, as for every animal; at night it is asleep in game terms. The care card says it hunts from dusk into the night. |
| Size | Big (most adults 7 to 40 kg, far heavier than anything else in the game; Andrew had pictured caimans as medium and crocodiles as big, and agreed big fits these numbers) |
| Predator | Eats up to medium; prey: amphibians and reptiles, as its sources say. In game terms every frog, lizard and snake up to medium: Dot, Moss, Ember, Pip, Snap, Sol, Verdi and Noodle. Not Velvet (no source). (Design call after the builder check: the source says "reptiles", not only geckos and skinks.) |
| Wild | Yes; world 15 (a new wild chapter after Wild friends) |

Its care card follows the wild pattern ("A wild animal, not a pet...") with Size, Diet and Diet source.

### 2. Big animals on the board

- **Numbered tiles (Andrew's idea).** A tile may hold a letter followed by a number: `J1`. Both tiles
  of one caiman carry the same label, so `J1 J1` is one caiman and `J2 J2` another. Level rows stay
  strings: a row like `"J1J1.R"` reads as the tiles `J1`, `J1`, `.`, `R`. A letter not followed by a
  digit is a one-tile thing, as now, so every existing level and saved board reads unchanged.
- Only animals marked big in the data (`tiles: 2`) use labels. One-tile animals never do.
- **One animal, one set of needs.** Everything is counted around its whole body:
  - heat and light: the tiles touching any side of its body (its own tiles excluded),
  - water, company and danger: the tiles in the ring around its whole body (the 10 tiles around a
    2x1 shape, fewer at the board's edge),
  - it is comfy only if all its needs are met; both tiles always show the same face.
- **Other animals see it from their own tile as before.** A one-tile animal next to either tile of a
  caiman has the caiman as a neighbour (counted once, however many of its tiles touch).
- Pieces (rock, water, plant) next to its body count once each for it, however many of its tiles
  they touch.

### 2b. Keeping the internal logic intact (audit, 2026-12-16)

Andrew asked that numbered tiles break none of the game's internal logic. An audit of the code found
these places that assume one letter per tile; each gets a rule:

1. **One reader per language.** Rows are split into tiles only by `grid_from_rows` (game) and `grid`
   (tools): a letter (or `#`, `.`) followed by any digits is one tile. Nothing else reads a row string
   by character. Two places do today and must switch to the reader: `base_at` in `scripts/play.gd`
   (indexes `lv["rows"][r][c]`, which would shift columns) and the `critters` list in `tools/chapters.py`.
   A scratch check of the reader on all 48 levels: all 163 rows read exactly as before and write back
   unchanged; no existing row contains a digit; `J` is unused.
2. **The letter is the kind.** A tile `J1` is the animal `J`. Every lookup of a tile in the critter
   list (about 46 places across rules, play, board, main and levelgen), and every likes, must, spares and
   prey check, goes through one helper, `kind(tile)`. Without it a `J1` tile is silently invisible to the
   rules: the caiman would never be checked and a level could count as solved with it unhappy.
3. **Count animals, not tiles.** `critter_cells` (and Python's equivalent) returns one entry per animal,
   so a caiman counts once in the move-in count check (`solved_move`), the comfy counter, the "moved in"
   list and the hint writer.
4. **One status per body.** The status of either tile of a caiman is the status of the whole animal.
5. **Caimans come from the tray only on move-in levels.** Fill levels may start with a caiman already
   lying on the board, but never have one in the tray, so the fill solver keeps placing one tile per
   token. (Design call: it keeps the fill solver unchanged and matches the chapter plan.)
6. **The level check rejects bad labels:** digits after a one-tile letter, a label whose tiles aren't
   exactly 2 in a straight line, or two caimans sharing a number.
7. **Proof nothing old changed:** before any caiman exists, the build must pass unchanged (every level
   one answer, the same hints, smoke and leak tests), and the Python and game rules must agree on random
   boards that include labelled caimans, as was checked for night and neighbours.

### 3. Placing it (move-in levels)

- The tray shows one caiman token per caiman to place.
- Pick the caiman, then tap a tile: it lies across from that tile, to the right, if there is room;
  tap it again to turn it up and down (from the same tile, downward); tap again to turn it back.
  If only one direction fits, it takes that one. If neither fits, nothing happens (the same as tapping a
  blocked tile today).
- Tapping a placed caiman when it's not selected in the tray shows its card, as for any animal.
- Erase removes the whole caiman. Undo and Restart treat it as one move.
- The game gives each placed caiman the lowest free number.

### 4. The chapter: "River bank" (after Wild friends)

About six levels, on the forest-floor board (wild), introducing one idea per level:

1. **Move-in:** place Specs where it's warm, sunny and beside water. Teaches placing and turning.
2. **Needs:** its whole body counts: water touching either end is enough, heat adds up along it.
3. **Needs:** it's a loner: no animal in the ring around it.
4. **New friend:** by day, Specs already lies on the board; place Dot and Velvet. By day everyone is
   awake, so Specs's loner rule keeps both out of its ring.
5. **Dusk:** Specs is awake and hunting; Dot and Velvet are asleep in their burrows. Sleepers aren't
   company, so the loner rule no longer keeps them away: only the predator rule keeps Dot's burrow out
   of Specs's ring, while Velvet may sleep right beside it. This is the puzzle only a big predator makes.
6. **Two caimans** (`J1`, `J2`), or a harder mix, if one exists with exactly one answer.

The exact boards come from the level finder; any idea with no one-answer board is dropped, not forced.
After this chapter the caiman may appear in later levels (none exist yet; this is the last chapter).

### 5. Tools and checks

- Python (`tools/levelgen.py`) and the game (`scripts/rules.gd`) change identically: reading and
  writing labelled rows, finding an animal's tiles, status over a whole body, the solver placing a 2-tile
  animal in both directions, the hint writer explaining a 2-tile placement, and the level finder.
- Every new rule gets tests in both languages (`tools/test_rules.py`, `tests/rules_test.gd`), and the
  play screen's placing and turning gets cases in `tests/play_test.gd`. `python tools/build.py` must pass,
  including the leak test.
- Art: Specs drawn in `tools/wild_art.py` in the same style as Dot and Velvet, with the four faces
  (happy, sad, wait, sleep), drawn across two tiles and turned for up and down.

### 6. Docs

- README: the caiman chapter, the numbered tiles, and fix the out-of-date "unzip warm-spot-godot.zip"
  instructions (the game is now the GitHub repo CheeseyDanish/Godilocks-Lizards).
- TODO.md: mark done; keep the big-pieces idea for the next sprint.

## Why dusk, not night (builder check, 2026-12-16)

A reviewer found that a Warm animal awake at night can never be comfy, because rocks give no heat at
night and nothing else does. And by day the caiman's loner ring is the same set of tiles as its reach,
so the predator rule would never decide a level. At dusk the rocks are still warm and night animals are
asleep, so both problems go away, and twilight activity is in its sources.

## Approaches considered

- **A. Head and body letters**: two different letters for the two tiles. Rows stay one letter per
  tile, but two caimans side by side are ambiguous. Superseded by Andrew's numbered tiles.
- **B. A separate list of big things over the board** (position and direction). Most general, but
  changes level files, saves, drawing and every rule: about double the work, for pieces postponed.
- **C. Two linked one-tile animals**: each half has its own needs, so a caiman could be half comfy.
  Wrong for the game and the animal. Dropped.
- **Chosen: A with numbered tiles** (Andrew): a letter plus a number per tile. Existing levels and
  saves unchanged; any number of caimans; the same labels can later carry a 2x1 log.

## Left to the builder

- How the caiman is drawn across two tiles (one picture stretched over both, or head and tail halves).
- The exact wording of tips, nudges and hint sentences, within the rules above.
- Which of the chapter's level ideas survive the one-answer check.
