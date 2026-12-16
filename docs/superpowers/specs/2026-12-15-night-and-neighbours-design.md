# Warm Spot: spoiler-free tips, neighbours, and dusk and night levels

Date: 2026-12-15. Builds on the chapter-per-animal version (43 levels, 13 chapters).

## Why

Andrew played the chapter version and liked it. Three things to improve:

1. The tip shown at the start of a level often tells you how to solve it. Players should get the new
   rule, then work out the puzzle themselves.
2. More varied company rules: some animals don't mind neighbours, some can't stand anyone near,
   and some are fine with anyone except the animals that would eat them.
3. Night-time levels, including that leopard geckos come out to warm up on rocks in the twilight.

Everything must stay true to real care advice and the game must never show animals being mistreated.

## Goals, non-goals, anti-goals

- Goal: each level still has exactly one answer, reachable by reasoning, with hints that explain it.
- Goal: every animal fact the game states has a source on its care card.
- Non-goal: a full day-night cycle that runs while you play. Each level has one fixed time.
- Anti-goal: anything that implies different species may share one tank, or that keeping a
  predator beside its prey is fine. Anti-goal: tips that give away the answer.

## Facts this rests on (checked 2026-12-15)

- Leopard geckos are crepuscular: active at dusk and dawn. At dusk the ground still holds the day's
  heat, which is why the twilight suits them. (Reptile Direct; A-Z Animals; RVC leopard gecko sheet:
  basking light on about 12 hours a day and off at night.) **Dusk, not dawn,** is when rocks are warm.
- RVC heating guide: basking lights go off at night; any night heat comes from a heater that gives no
  light, set so the home doesn't drop below the species' minimum.
- Corn snakes: hatchlings and juveniles mostly eat small lizards and tree frogs; adults eat rodents and
  birds. (Smithsonian National Zoo; NC Wildlife; SREL Herpetology.)
- White's tree frogs eat mostly insects, but also smaller frogs. (ZSL London Zoo; Exmoor Zoo.)
- Pamphobeteus tarantulas regularly eat frogs and lizards, but let the dotted humming frog share their
  burrow. (Live Science; National Geographic, 2019.)
- Territorial reptiles, chameleons and bearded dragons especially, are commonly kept out of sight of
  each other, because they treat what they see as rivals. (Keeper and retailer guides; no vet study found.)
- Not found: any source that prey animals are stressed by merely seeing a snake through glass. The game
  will not claim that. The predator rule is framed as "keep it well away from animals it would eat",
  which follows from the diet facts above.

## The design

### 1. Tips teach the rule; nudges help you solve

- A level's `tip` states only the new rule, in one or two sentences, with no advice on where pieces go.
- A new `nudge` field holds the strategy advice the old tips carried. The **first** Hint tap on a level
  shows the nudge in the hint box and places nothing. Later taps place pieces as they do now.
- The win screen keeps "The trick" as the full explanation.
- All 43 existing tips are rewritten to this rule. The strategy halves move to `nudge`.

### 2. Neighbours: the board is a shelf of separate homes

The board now reads as neighbouring homes on a shelf. Each critter has its own home, and the eight
tiles around it are the neighbours it can see. Nothing ever shares a tank. The How to play sheet and
tips say this.

Each critter's neighbour rule comes from how it lives in the wild, not only from who eats whom
(revised after Andrew's feedback). Checked 2026-12-15:

- Tortoises are solitary in the wild. Male Hermann's tortoises ram and bite rivals and harass
  females (Cutuli et al. 2013/2014). Leopard tortoises are solitary and only gather at food and
  mineral licks. Wild red-foots are mostly solitary too, but keepers house them in groups with
  space (PetSmart, PetMD). No wild social data was found for hinge-backs, so they default to loner.
- Bearded dragons and chameleons are territorial and kept out of sight of rivals.
- Crested geckos are solitary in the wild. Leopard geckos are safest housed alone (PangoVet).
- White's tree frogs live in groups.

| Neighbour rule | Meaning | Who |
|---|---|---|
| Loner | No animal in its eight tiles | Sol, Biscuit, Dune, Hazel, Verdi, Ember, Pip, Noodle, Pretzel, Snap |
| Own kind ok | Only its own kind may be nearby | Cherry |
| Group | Needs another of its kind nearby, no other kinds | Moss |
| Wild pair | Need each other nearby | Dot, Velvet |

On top of that, **predator sizes** (Andrew's idea) say who is a danger to whom. Each animal has a
size, and a predator's label says the largest size it eats. It only counts animals that are in its
real diet:

| Predator label | Eats | Who | Source |
|---|---|---|---|
| Predator: tiny | tiny frogs | Moss (White's tree frog eats smaller frogs: Dot) | ZSL; Exmoor Zoo |
| Predator: small | small lizards (not frogs) | Sol (wild dragons eat smaller lizards and rodents) | VCA Hospitals |
| Predator: small | small lizards and frogs | Noodle (young corn snakes eat lizards and tree frogs) | Smithsonian; NC Wildlife |
| Predator: small | small frogs and lizards, never its humming frog | Velvet | Live Science; National Geographic |
| Predator: medium | rodents and birds, so nobody in the game | Pretzel | (care-sheet diet) |
| Not a predator | insects and plants | tortoises, Verdi, geckos, Snap, Dot | |

Sizes: tiny = Dot; small = Ember, Pip, Snap, Moss; medium = Sol, Verdi, Noodle, Velvet;
big = tortoises, Pretzel. There is no "Predator: big", because nothing in the game eats big animals.

Since almost everyone is a loner, predators matter where loners don't apply: Moss's frog group
(no Noodle or Velvet beside the frogs), the wild pair (no Moss beside Dot), and **night and dusk**
levels, where a sleeping animal's only need is that no awake predator of its size sits beside it.
Every care card shows the label and one sourced line about its diet.

A predator next to its prey makes the **prey** unhappy (the badge shows a "keep away" icon). The care
card gives the reason and source in one line ("Corn snakes eat small lizards and frogs").

Consequences: the loner rule stays for almost everyone, so the existing chapters keep working. Every
level is re-checked for exactly one answer.

### 3. Dusk and night levels

A level may have `"time": "dusk"` or `"time": "night"` (default day). The board is tinted to match
(warm orange at dusk, deep blue at night), and asleep critters show their sleeping face.

- **Day:** as now.
- **Dusk:** the basking lamps are off, but rocks still hold the day's heat, so rocks count as usual.
  Light no longer matters to anyone. Only the twilight animals (Ember, Noodle) are awake and need their
  heat, soak and neighbour rules. Everyone else is asleep: they only need no awake predator next to them.
  Night animals wake once it's fully dark. This is where predators matter: Noodle must keep away from
  sleeping Pip, Snap and Moss. Sleeping animals are tucked in their hides, so awake animals don't count
  them as company.
- **Night:** rocks have cooled and give no heat; water still cools. Light doesn't matter. Night animals
  are awake; dusk and day animals are asleep (same safety-only rule).
  Warm-loving night animals (Pretzel, Velvet) are never awake in night levels, since a cold rock
  can't warm them and the game has no light-free heater piece. They can still appear asleep.

Where they go:

- Ember's chapter gains "Ember at dusk": warm rocks after sunset, the leopard gecko's favourite time.
- A new chapter, **Night shift**, comes after Moss's chapter and before Wild friends: about four levels
  mixing dusk and night, introducing sleepers, predators awake at night, and cold rocks.
- No extra Wild friends level: Velvet wants Warm but is only awake at night, when rocks are cold.

### 4. Animal info when you tap it

Tapping any critter (on the board, in the strip above it, or in the tray on move-in levels) always shows
its needs card, closing any tip that is open. (Today a tip can hide the card when you tap a critter on
the board.) (Andrew's sentence was cut off; this is the agreed reading.)

## Approaches considered

- **Neighbours as separate homes (chosen):** the only framing where "doesn't mind other species" is true
  to care sheets, which say never to mix species in one enclosure.
- **One shared tank with mixed species:** rejected; it would teach a harmful practice.
- **Night as a separate mode with a moving clock:** rejected for now; a fixed time per level keeps every
  level to one answer and is simpler to read.

## Calls I made (for Andrew to check)

1. Dusk instead of dawn for the warm-rock gecko levels, because that's what the sources support.
2. Pretzel is "Predator: medium" but threatens nobody in the game, because its diet is rodents and birds.
3. Sleeping animals only need safety from awake predators, not heat or light.
4. Night rocks give no heat; warm-loving night animals only appear asleep after sunset.
5. Tortoises stay loners (wild behaviour), except Cherry, whom keepers house in groups.
6. Sol counts as "Predator: small" because wild bearded dragons eat smaller lizards.

## Left to the builder

Level layouts (found with `tools/levelgen.py`), exact tip and nudge wording within the rules above,
badge icons for "keep away" and "asleep", and the board tint colours.

## Built (2026-12-15)

Built as planned, with these calls made during the build:

- Move-in levels may have pinned critters (sleepers already in their homes); they don't count as tray pieces.
- Hints never reason from a sleeper that nothing awake would eat, since it's happy anywhere.
- At night rocks are drawn without their warm glow. The top bar says "dusk" or "night", and the board is tinted.
- Pet care cards list wild predators too (Velvet), because the facts are about diet, not about meeting.
- `tools/build.py` rebuilds the art and levels and runs every check (Andrew asked for this kind of automation).

