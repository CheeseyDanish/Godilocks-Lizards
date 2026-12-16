"""Endless mode: a pool of puzzles in steps that get harder, written to data/endless.json.

    python tools/endless.py            regenerate data/endless.json (seeded, so the same every time)
    python tools/endless.py "Mix and match" ...   regenerate only the named steps; keep the rest as they are
    python tools/endless.py check      every puzzle has one answer, its hints finish it, every step is full

Every puzzle uses the same rules, solver and hint writer as the chapters (levelgen.py). Endless mode may use
any animal, including ones the player hasn't met yet. Boards are never flipped: some hints name positions.
"""
import json
import os
import random
import sys
import time as clock

import levelgen as L
import mixlab as M

OUT = os.path.join(L.ROOT, "data", "endless.json")
PER_STEP = 40
SEED = 2026

DAY = "DTLVKH"           # day animals: heat and light
MILD = "CXGSY"           # cool and shady animals, soakers
NIGHT = "GCXSYFMA"       # animals awake at dusk or night
ALL = "DTLVKHGCXSYFMAJ"

# Each step: name, mode, (rows, columns), how many animals, which animals, times of day, the mix of tiles.
# fill steps: the animals are already on the board, the player places rocks, plants and water.
# mixed steps: animals and pieces share the tray and every open tile gets filled, so each animal's spot
# changes what the others feel. "floor" is the least reasoning a puzzle must need (mixlab's grade:
# 1 scan, 2 count, 3 if-then); "open" is how many pieces around the animals start in the tray.
STEPS = [
    {"name": "Settling in", "mode": "move", "size": (3, 4), "n": (1, 1), "pool": DAY, "times": ["day"]},
    {"name": "Two at once", "mode": "move", "size": (3, 5), "n": (2, 2), "pool": DAY + "CX", "times": ["day"]},
    {"name": "Building homes", "mode": "fill", "size": (3, 4), "n": (1, 2), "pool": DAY + "CX", "times": ["day"], "open": (4, 6)},
    {"name": "A busy room", "mode": "move", "size": (4, 5), "n": (3, 3), "pool": DAY + MILD, "times": ["day"], "kinds": 2},
    {"name": "Clashing needs", "mode": "fill", "size": (4, 5), "n": (2, 3), "pool": DAY + MILD, "times": ["day"], "open": (6, 8), "kinds": 2},
    {"name": "Mix and match", "mode": "mixed", "size": (4, 4), "n": (2, 2), "pool": DAY + "CXGSY", "times": ["day"], "kinds": 2, "open": 4, "floor": 2},
    {"name": "After dark", "mode": "move", "size": (4, 5), "n": (3, 3), "pool": NIGHT + "J", "times": ["dusk", "night"], "kinds": 2},
    {"name": "Full house", "mode": "move", "size": (5, 5), "n": (4, 4), "pool": ALL, "times": ["day", "day", "dusk", "night"], "kinds": 3},
    {"name": "Sharing a room", "mode": "mixed", "size": (4, 5), "n": (3, 3), "pool": DAY + "CXGSY", "times": ["day"], "kinds": 2, "open": 6, "floor": 3},
    {"name": "Tangled up", "mode": "mixed", "size": (5, 5), "n": (3, 3), "pool": DAY + "CXGSY", "times": ["day"], "kinds": 3, "open": 8, "floor": 3},
]

TERRAIN = "RRPPWW#.."


def tip(level):
    ks = []
    for ch in level["critters"]:
        if ch not in ks:
            ks.append(ch)
    names = [L.name(k) for k in ks]
    who = names[0] if len(names) == 1 else ", ".join(names[:-1]) + " and " + names[-1]
    when = {"dusk": " It's dusk: only the twilight animals are awake.", "night": " It's night: rocks have cooled, and only the night animals are awake."}.get(level.get("time", "day"), "")
    if level.get("mode") == "move":
        return "Find a comfy spot for %s.%s Tap an animal to see what it needs." % (who, when)
    if level.get("mode") == "mixed":
        crowd = ", ".join(names) + " and the pieces"
        return "%s share the tray, and every open tile gets filled. Where each one goes changes how the others feel." % crowd
    return "Make %s comfy with the pieces in the tray.%s Tap an animal to see what it needs." % (who, when)


def _animals(rng, step):
    lo, hi = step["n"]
    n = rng.randint(lo, hi)
    pool = step["pool"]
    want = step.get("kinds", 1)
    for _ in range(50):
        kinds = rng.sample(pool, min(want, len(pool)))
        picks = kinds + [rng.choice(kinds) for _ in range(n - len(kinds))]
        if sum(L.tiles_of(k) for k in picks) <= n + 1:      # at most one caiman a board
            rng.shuffle(picks)
            return picks
    return list(pool[:n])


def _board(rng, h, w, mix):
    return [[rng.choice(mix) for _ in range(w)] for _ in range(h)]


def _place(rng, g, k):
    """Put one-tile animal k on a free tile of g (fill steps have no caiman); False if none is free."""
    spots = [(r, c) for r in range(len(g)) for c in range(len(g[0])) if g[r][c] != "#" and L.kind(g[r][c]) not in L.ROSTER]
    if not spots:
        return False
    r, c = rng.choice(spots)
    g[r][c] = k
    return True


def try_move(rng, step, t):
    h, w = step["size"]
    toks = "".join(sorted(_animals(rng, step)))
    rows = ["".join(r) for r in _board(rng, h, w, TERRAIN)]
    if "".join(rows).count(".") < len(toks) + 3:
        return None
    lv = {"id": "?", "mode": "move", "rows": rows, "tokens": toks, "time": t}
    with L.at_time(t):
        if len(L.solve_move(rows, toks, 2)) != 1:
            return None
    sol, hints = L.move_hints(lv)
    return lv, sol, hints


def try_fill(rng, step, t):
    h, w = step["size"]
    g = _board(rng, h, w, "RRPPWW#")
    for k in _animals(rng, step):
        if not _place(rng, g, k):
            return None
    lo, hi = step["open"]
    free = [(r, c) for r in range(h) for c in range(w) if g[r][c] in "RPW"]
    rng.shuffle(free)
    for r, c in free[:rng.randint(lo, hi)]:
        g[r][c] = "."
    rows = L.rows_of(g)
    if L.label_errors(rows):
        return None
    with L.at_time(t):
        found, _ = L.find_fill(rows, top=6, time=t)
    # a tray of only one kind of piece is no puzzle
    found = [f for f in found if f[1] is not None and len(set(f[0])) >= 2]
    if not found:
        return None
    toks = found[0][0]
    lv = {"id": "?", "rows": rows, "tokens": toks, "time": t}
    sol, hints = L.fill_hints(lv)
    return lv, sol, hints


def try_mixed(rng, step, t):
    h, w = step["size"]
    lv = M.make_mixed(rng, h, w, step["n"][0], step["kinds"], step["open"], t, tries=20, pool=step["pool"])
    if not lv:
        return None
    p = M.Puzzle(lv["rows"], lv["tokens"], t)
    grade, rounds = p.grade()
    if grade < step["floor"] or p.answer != lv["solution"]:
        return None
    out = {"id": "?", "mode": "mixed", "rows": lv["rows"], "tokens": lv["tokens"], "time": t}
    return out, lv["solution"], p.hints, (grade, rounds)


def make_step(si, step, rng, per=PER_STEP, budget=400.0):
    out = []
    seen = set()
    start = clock.time()
    tries = 0
    while len(out) < per and clock.time() - start < budget:
        tries += 1
        t = rng.choice(step["times"])
        try:
            got = {"move": try_move, "fill": try_fill, "mixed": try_mixed}[step["mode"]](rng, step, t)
        except (L.Stuck, AssertionError, ValueError, KeyError):
            got = None
        if not got:
            continue
        lv, sol, hints = got[:3]
        key = tuple(lv["rows"]) + (lv["tokens"],)
        if key in seen:
            continue
        # sleepers only make sense at dusk or night when someone is asleep; a board where everyone is
        # asleep has nothing to think about
        if t != "day" and all(not L.awake(L.ROSTER[k], t) for k in L.critters_of(sol)):
            continue
        seen.add(key)
        lv["solution"] = sol
        lv["hints"] = hints
        lv["critters"] = L.critters_of(sol)
        lv["depth"] = list(got[3] if len(got) > 3 else L.depth(hints))
        if any(L.ROSTER[k].get("wild") for k in lv["critters"]):
            lv["wild"] = True
        lv["tip"] = tip(lv)
        lv["nudge"] = ("Look for a tile that only one thing can fill: a corner where no animal could be comfy, or the last piece of a kind."
                       if step["mode"] == "mixed" else "Start with the animal that has the fewest comfy spots.")
        if t == "day":
            del lv["time"]
        out.append(lv)
    out.sort(key=lambda l: (l["depth"], len(l["tokens"])))
    for i, lv in enumerate(out):
        lv["id"] = "e%d-%d" % (si + 1, i + 1)
        lv["step"] = si
        del lv["depth"]
    print("step %d %-15s %2d puzzles from %d tries (%.0fs)" % (si + 1, step["name"], len(out), tries, clock.time() - start))
    return out


def build(per=PER_STEP, only=None):
    old = {}
    if only and os.path.exists(OUT):
        old = {s["name"]: s["levels"] for s in json.load(open(OUT, encoding="utf-8"))["steps"]}
    steps = []
    for si, step in enumerate(STEPS):
        if only and step["name"] not in only and step["name"] in old:
            levels = old[step["name"]]
            for i, lv in enumerate(levels):
                lv["id"] = "e%d-%d" % (si + 1, i + 1)
                lv["step"] = si
        else:
            # each step has its own dice, so regenerating one leaves the others alone
            levels = make_step(si, step, random.Random("%d %s" % (SEED, step["name"])), per)
        steps.append({"name": step["name"], "levels": levels})
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        json.dump({"per_step": 3, "steps": steps}, f, ensure_ascii=False, indent=1)
        f.write("\n")
    print("wrote", sum(len(s["levels"]) for s in steps), "endless puzzles in", len(steps), "steps")


def check():
    d = json.load(open(OUT, encoding="utf-8"))
    bad = 0
    n = 0
    for s in d["steps"]:
        if len(s["levels"]) < 8:
            print("FAIL step %s has only %d puzzles" % (s["name"], len(s["levels"])))
            bad += 1
        for l in s["levels"]:
            n += 1
            t = l.get("time")
            with L.at_time(t):
                sols = (L.solve_move if l.get("mode") == "move" else L.solve)(l["rows"], l["tokens"], 2)
            if l.get("mode") == "mixed":
                # the reasoning floor still holds
                floor = next(st["floor"] for st in STEPS if st["name"] == s["name"])
                if M.Puzzle(l["rows"], l["tokens"], t).grade()[0] < floor:
                    print("FAIL %s is easier than its step" % l["id"])
                    bad += 1
            g = L.grid(l["rows"])
            sg = L.grid(l["solution"])
            for r, c, _, _ in l["hints"]:
                for a, b in L.body(sg, r, c):
                    g[a][b] = sg[a][b]
            ok = (len(sols) == 1 and sols[0] == l["solution"] and L.rows_of(g) == l["solution"]
                  and l.get("tip") and l.get("nudge") and not L.label_errors(l["rows"]))
            if not ok:
                bad += 1
                print("FAIL", l["id"])
    print("%d endless puzzles, %d failed" % (n, bad))
    return bad


if __name__ == "__main__":
    if sys.argv[1:2] == ["check"]:
        sys.exit(1 if check() else 0)
    build(only=sys.argv[1:] or None)
