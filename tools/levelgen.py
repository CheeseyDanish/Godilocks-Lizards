"""Warm Spot level tool: the puzzle rules, a solver, a hint writer and a level finder.

The rules match scripts/rules.gd exactly. Run from the project folder:

    python tools/levelgen.py check            every level has one answer and its hints solve it
    python tools/levelgen.py hints ID...      write hints (and solution) for these levels into data/levels.json
    python tools/levelgen.py fill ROWS... [--time dusk|night]   list token sets that give these rows exactly one answer
    python tools/levelgen.py show ID          print a level and its hints

Boards are rows of one-letter tiles: "." open, "#" log, "R" rock, "P" plant, "W" water,
and any critter letter from data/critters.json.
"""
import itertools
import json
import re
import os
import random
import sys
from collections import Counter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LEVELS = os.path.join(ROOT, "data", "levels.json")
CRITTERS = os.path.join(ROOT, "data", "critters.json")
PIECES = "RPW"

ROSTER = json.load(open(CRITTERS, encoding="utf-8"))


# ---------------------------------------------------------------- rules

def band(t):
    return "Hot" if t >= 2 else "Warm" if t == 1 else "Mild" if t == 0 else "Cool"


def light(p):
    return "Sun" if p == 0 else "Dappled" if p == 1 else "Shade"


def nb4(h, w, r, c):
    return [(r + a, c + b) for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)) if 0 <= r + a < h and 0 <= c + b < w]


def nb8(h, w, r, c):
    return [(a, b) for a in range(r - 1, r + 2) for b in range(c - 1, c + 2)
            if (a, b) != (r, c) and 0 <= a < h and 0 <= b < w]


def company_ok(crit, others):
    """others: the critter letters in the eight tiles around."""
    likes = crit.get("likes", "")
    must = crit.get("must", "")
    if any(x not in likes for x in others):
        return False
    if must and not any(x in must for x in others):
        return False
    return True


SIZE_RANK = {"tiny": 0, "small": 1, "medium": 2, "big": 3}

# The time of the level being worked on: "day", "dusk" or "night". Set it with use_time().
TIME = "day"


def use_time(t):
    global TIME
    TIME = t or "day"


class at_time:
    """with at_time("night"): ... runs the rules at that time, then puts the old time back."""
    def __init__(self, t):
        self.t = t

    def __enter__(self):
        self.prev = TIME
        if self.t:
            use_time(self.t)

    def __exit__(self, *exc):
        use_time(self.prev)


def awake(crit, time):
    """Day: everyone is up. Dusk: only the twilight animals. Night: only the night animals."""
    return time == "day" or crit.get("active", "day") == time


def is_prey(pred, prey, letter):
    """pred would eat prey: it is in pred's diet, small enough, and not an animal pred spares."""
    eats = pred.get("eats", "")
    if not eats or not pred.get("prey"):
        return False
    return (SIZE_RANK[prey.get("size", "big")] <= SIZE_RANK[eats]
            and prey.get("type") in pred["prey"].split()
            and letter not in pred.get("spares", ""))


def status(g, r, c, time=None):
    """Status of the animal on (r, c), counted around its whole body (one tile for most animals)."""
    time = time or TIME
    me = kind(g[r][c])
    crit = ROSTER[me]
    cells = body(g, r, c)
    n4 = [g[a][b] for a, b in ring4(g, cells)]
    n8 = [g[a][b] for a, b in ring8(g, cells)]
    up = [kind(x) for x in animals_in(g, ring8(g, cells)) if awake(ROSTER[kind(x)], time)]
    safe = not any(is_prey(ROSTER[x], crit, me) for x in up)
    if not awake(crit, time):
        s = {"heat": "", "light": "", "heat_ok": True, "light_ok": True, "soak_ok": True,
             "social_ok": True, "safe_ok": safe, "asleep": True, "complete": "." not in n8}
        s["ok"] = safe
        return s
    rocks = 0 if time == "night" else n4.count("R")
    heat = band(rocks - n4.count("W"))
    lt = light(n4.count("P"))
    s = {
        "heat": heat, "light": lt,
        "heat_ok": heat == crit["heat"],
        "light_ok": time != "day" or lt == crit["light"],
        "soak_ok": (not crit["soaker"]) or "W" in n8,
        "social_ok": company_ok(crit, up),
        "safe_ok": safe, "asleep": False,
        "complete": "." not in n8,
    }
    s["ok"] = s["heat_ok"] and s["light_ok"] and s["soak_ok"] and s["social_ok"] and safe
    return s


# A tile is a letter (or "#", ".") followed by any digits: "J1" is tile 1 of the caiman kind "J".
# Today's one-letter rows read exactly as before.
TILE = re.compile(r"[A-Za-z#.][0-9]*|.")


def grid(rows):
    return [TILE.findall(r) for r in rows]


def kind(t):
    """The animal (or piece) a tile holds: "J1" -> "J"."""
    return t[:1]


def tiles_of(k):
    return ROSTER[k].get("tiles", 1) if k in ROSTER else 1


def body(g, r, c):
    """Every tile of the animal on (r, c), in reading order. One tile unless it is a big animal."""
    t = g[r][c]
    if tiles_of(kind(t)) == 1 or t == kind(t):
        return [(r, c)]
    return [(a, b) for a in range(len(g)) for b in range(len(g[0])) if g[a][b] == t]


def _ring(g, cells, nb):
    h, w = len(g), len(g[0])
    inside = set(cells)
    out = []
    for r, c in cells:
        for p in nb(h, w, r, c):
            if p not in inside and p not in out:
                out.append(p)
    return sorted(out)


def ring4(g, cells):
    """The tiles touching a side of any of these cells (the cells themselves left out)."""
    return _ring(g, cells, nb4)


def ring8(g, cells):
    """The tiles around these cells, corners included (the cells themselves left out)."""
    return _ring(g, cells, nb8)


def animals_in(g, cells):
    """The distinct animals on these cells: a caiman's two tiles count once."""
    out = []
    for a, b in cells:
        t = g[a][b]
        if kind(t) in ROSTER and t not in out:
            out.append(t)
    return out


def around8(g, r, c):
    """The tiles around the whole animal on (r, c)."""
    return ring8(g, body(g, r, c))


def placements(g, k, r, c):
    """The ways animal k can lie with its first tile on the open tile (r, c): one way for a one-tile
    animal, across (to the right) or up and down (downward) for a 2-tile one."""
    h, w = len(g), len(g[0])
    if g[r][c] != ".":
        return []
    if tiles_of(k) == 1:
        return [((r, c),)]
    out = []
    for dr, dc in ((0, 1), (1, 0)):
        cells = tuple((r + dr * i, c + dc * i) for i in range(tiles_of(k)))
        if all(a < h and b < w and g[a][b] == "." for a, b in cells):
            out.append(cells)
    return out


def next_label(g, k):
    """The tile label for a new animal k: k itself for a one-tile animal, else k plus the lowest number
    not already on the board."""
    if tiles_of(k) == 1:
        return k
    used = {t for line in g for t in line if kind(t) == k}
    n = 1
    while "%s%d" % (k, n) in used:
        n += 1
    return "%s%d" % (k, n)


def put(g, cells, k):
    label = next_label(g, k)
    for a, b in cells:
        g[a][b] = label
    return label


def lift(g, cells):
    for a, b in cells:
        g[a][b] = "."


def lying(cells):
    """How a big animal lies, for hints: "" for one tile."""
    if len(cells) == 1:
        return ""
    return ", lying across" if cells[0][0] == cells[1][0] else ", lying up and down"


def critters_of(rows):
    """One letter per animal on these rows, in reading order: "MMA" for two frogs and a tarantula."""
    g = grid(rows)
    return "".join(kind(g[r][c]) for r, c in critter_cells(g))


def label_errors(rows):
    """Problems with numbered tiles: only big animals carry numbers, and each number marks exactly
    as many tiles as the animal has, in one straight touching line."""
    g = grid(rows)
    errs = []
    seen = {}
    for r, line in enumerate(g):
        for c, t in enumerate(line):
            k = kind(t)
            if k not in ROSTER:
                if t != k:
                    errs.append("%s at %d,%d: only animals carry numbers" % (t, r, c))
                continue
            if tiles_of(k) == 1:
                if t != k:
                    errs.append("%s at %d,%d: %s takes one tile, so it has no number" % (t, r, c, k))
            elif t == k:
                errs.append("%s at %d,%d: a big animal needs a number, like %s1" % (t, r, c, k))
            else:
                seen.setdefault(t, []).append((r, c))
    for t, cells in seen.items():
        n = tiles_of(kind(t))
        rows_ = {a for a, _ in cells}
        cols_ = {b for _, b in cells}
        line = (len(rows_) == 1 and max(cols_) - min(cols_) == n - 1) or \
               (len(cols_) == 1 and max(rows_) - min(rows_) == n - 1)
        if len(cells) != n or not line:
            errs.append("%s: needs %d tiles in a straight touching line, has %s" % (t, n, cells))
    return errs


def rows_of(g):
    return ["".join(x) for x in g]


def critter_cells(g):
    """One cell per animal: its first tile in reading order."""
    out, seen = [], set()
    for r in range(len(g)):
        for c in range(len(g[0])):
            t = g[r][c]
            if kind(t) in ROSTER and t not in seen:
                if tiles_of(kind(t)) > 1 and t != kind(t):
                    seen.add(t)
                out.append((r, c))
    return out


def is_solved(g):
    if any("." in line for line in g):
        return False
    return all(status(g, r, c)["ok"] for r, c in critter_cells(g))


def _check_plan(g, empty):
    """For each step i, the tiles whose 3x3 block is all settled once empty[i] is filled. A pinned critter
    is checked around its whole body; any other tile is checked in case an animal gets placed on it
    (mixed puzzles put animals in the tray). Matches rules.gd's solve."""
    h, w = len(g), len(g[0])
    order = {p: i for i, p in enumerate(empty)}
    plan = {}
    for r in range(h):
        for c in range(w):
            if g[r][c] == "#":
                continue
            pinned = kind(g[r][c]) in ROSTER
            m = max([order.get(q, -1) for q in body(g, r, c)]) if pinned else order.get((r, c), -1)
            for p in (around8(g, r, c) if pinned else nb8(h, w, r, c)):
                if p in order:
                    m = max(m, order[p])
            plan.setdefault(m, []).append((r, c))
    return plan


def ok_at(g, r, c):
    """True unless an animal sits on (r, c) and isn't comfy."""
    return kind(g[r][c]) not in ROSTER or status(g, r, c)["ok"]


def solve(rows, tokens, limit=2, time=None):
    with at_time(time):
        return _solve(rows, tokens, limit)


def _solve(rows, tokens, limit):
    """Fill mode: every open tile gets a piece from tokens. Up to `limit` answers."""
    g = grid(rows)
    empty = [(r, c) for r in range(len(g)) for c in range(len(g[0])) if g[r][c] == "."]
    if len(empty) != len(tokens):
        return []
    sup = Counter(tokens)
    plan = _check_plan(g, empty)
    out = []
    if not all(ok_at(g, r, c) for r, c in plan.get(-1, [])):
        return []

    def rec(i):
        if len(out) >= limit:
            return
        if i == len(empty):
            out.append(rows_of(g))
            return
        r, c = empty[i]
        for k in sorted(sup):
            if sup[k] == 0:
                continue
            sup[k] -= 1
            g[r][c] = k
            if all(ok_at(g, a, b) for a, b in plan.get(i, [])):
                rec(i + 1)
            sup[k] += 1
            g[r][c] = "."
    rec(0)
    return out


def fillings(rows, kinds=PIECES):
    """Every way to fill the open tiles from `kinds` so all critters are comfy, with no supply limit.
    Returns a Counter of token multisets (as sorted strings) -> number of fillings."""
    g = grid(rows)
    empty = [(r, c) for r in range(len(g)) for c in range(len(g[0])) if g[r][c] == "."]
    plan = _check_plan(g, empty)
    if not all(ok_at(g, r, c) for r, c in plan.get(-1, [])):
        return Counter(), {}
    counts = Counter()
    example = {}

    def rec(i, used):
        if i == len(empty):
            key = "".join(sorted(used))
            counts[key] += 1
            if key not in example:
                example[key] = rows_of(g)
            return
        r, c = empty[i]
        for k in kinds:
            g[r][c] = k
            if all(ok_at(g, a, b) for a, b in plan.get(i, [])):
                used.append(k)
                rec(i + 1, used)
                used.pop()
            g[r][c] = "."
    rec(0, [])
    return counts, example


def solved_move(g, tokens, pinned=0):
    """pinned: critters already in the level's rows (they don't come from the tray)."""
    cs = critter_cells(g)
    return len(cs) == len(tokens) + pinned and all(status(g, r, c)["ok"] for r, c in cs)


def terrain_ok(g, r, c):
    s = status(g, r, c)
    return s["heat_ok"] and s["light_ok"] and s["soak_ok"]


def solve_move(rows, tokens, limit=2, time=None):
    with at_time(time):
        return _solve_move(rows, tokens, limit)


def _solve_move(rows, tokens, limit):
    g = grid(rows)
    ts = sorted(tokens)
    opn = [(r, c) for r in range(len(g)) for c in range(len(g[0])) if g[r][c] == "."]
    pinned = len(critter_cells(g))
    out = []

    def rec(i, frm):
        if len(out) >= limit:
            return
        if i == len(ts):
            if solved_move(g, tokens, pinned):
                out.append(rows_of(g))
            return
        start = frm + 1 if i > 0 and ts[i - 1] == ts[i] else 0
        for j in range(start, len(opn)):
            r, c = opn[j]
            for cells in placements(g, ts[i], r, c):
                put(g, cells, ts[i])
                if terrain_ok(g, r, c):
                    rec(i + 1, j)
                lift(g, cells)
    rec(0, -1)
    return out


# ---------------------------------------------------------------- words

HEAT_WORD = {"Hot": "hot", "Warm": "warm", "Mild": "mild", "Cool": "cool"}
LIGHT_WORD = {"Sun": "sunny", "Dappled": "dappled light", "Shade": "shady"}
PIECE_A = {"R": "a rock", "P": "a plant", "W": "water"}
PIECE_N = {"R": "rock", "P": "plant", "W": "water"}
PIECE_PL = {"R": "rocks", "P": "plants", "W": "water"}


def name(k):
    return ROSTER[k]["name"]


def has_needs(k):
    """False for a sleeper nothing awake would eat: it's happy anywhere, so hints never reason from it."""
    c = ROSTER[k]
    return awake(c, TIME) or any(awake(ROSTER[x], TIME) and is_prey(ROSTER[x], c, k) for x in ROSTER)


def wants(k):
    c = ROSTER[k]
    if not awake(c, TIME):
        foes = [ROSTER[x]["name"] for x in ROSTER if awake(ROSTER[x], TIME) and is_prey(ROSTER[x], c, k)]
        if foes:
            return "asleep, so it only needs %s kept away" % " and ".join(foes)
        return "asleep, so it's happy anywhere"
    if TIME == "day":
        s = "%s and %s" % (HEAT_WORD[c["heat"]], LIGHT_WORD[c["light"]])
    else:
        s = HEAT_WORD[c["heat"]]
    extra = []
    if c["soaker"]:
        extra.append("water")
    if c.get("must") and c["must"] != k:
        extra.append(" or ".join("a " + ROSTER[m]["animal"].split()[-1].lower() for m in c["must"]))
    if extra:
        s += ", with " + " and ".join(extra) + " nearby"
    return s


# ---------------------------------------------------------------- hints, fill mode

class Stuck(Exception):
    pass


def fill_hints(level):
    """Work the level out the way a person would and return [r, c, round, text] for every open tile.
    Raises Stuck if plain reasoning can't finish it (the level then needs a different design)."""
    use_time(level.get("time"))
    rows, tokens = level["rows"], level["tokens"]
    sols = solve(rows, tokens, 2)
    if len(sols) != 1:
        raise ValueError("%s has %d answers" % (level.get("id"), len(sols)))
    sol = sols[0]
    sg = grid(sol)
    g = grid(rows)
    h, w = len(g), len(g[0])
    rem = Counter(tokens)
    dom = {}
    for r in range(h):
        for c in range(w):
            if g[r][c] == ".":
                dom[(r, c)] = set(k for k in rem if rem[k] > 0)
    crits = critter_cells(g)
    hints = []
    rnd = [0]

    def place(p, k, text):
        g[p[0]][p[1]] = k
        rem[k] -= 1
        del dom[p]
        hints.append([p[0], p[1], rnd[0], text])
        assert sg[p[0]][p[1]] == k, (level.get("id"), p, k)

    def enum(cells, critters_to_check):
        """All assignments of `cells` from their domains, within supply, that keep the given critters comfy."""
        cells = list(cells)
        found = {p: set() for p in cells}
        used = Counter()
        # check a critter as soon as all its open neighbours are set
        last = {}
        idx = {p: i for i, p in enumerate(cells)}
        for cr in critters_to_check:
            m = -1
            for q in around8(g, *cr):
                if q in idx:
                    m = max(m, idx[q])
            last.setdefault(m, []).append(cr)
        if not all(status(g, *cr)["ok"] for cr in last.get(-1, [])):
            return found, 0
        n = [0]

        def rec(i):
            if i == len(cells):
                n[0] += 1
                for p in cells:
                    found[p].add(g[p[0]][p[1]])
                return
            p = cells[i]
            for k in sorted(dom[p]):
                if used[k] >= rem[k]:
                    continue
                used[k] += 1
                g[p[0]][p[1]] = k
                if all(status(g, *cr)["ok"] for cr in last.get(i, [])):
                    rec(i + 1)
                used[k] -= 1
                g[p[0]][p[1]] = "."
        rec(0)
        return found, n[0]

    def open_around(cr):
        return [q for q in around8(g, *cr) if q in dom]

    def narrow(p, keep, text):
        """Shrink a tile's options; settle it if one is left. Returns True if anything changed."""
        if keep >= dom[p]:
            return False
        dom[p] &= keep
        if not dom[p]:
            raise ValueError("contradiction at %s" % (p,))
        if len(dom[p]) == 1:
            place(p, next(iter(dom[p])), text(next(iter(dom[p]))))
        return True

    guard = 0
    while dom:
        guard += 1
        if guard > 500:
            raise Stuck(level.get("id"))
        rnd[0] += 1
        changed = False
        # 1. one critter on its own
        for cr in crits:
            cells = open_around(cr)
            k = kind(g[cr[0]][cr[1]])
            if not cells or not has_needs(k):
                continue
            found, n = enum(cells, [cr])
            for p in cells:
                if p in dom and narrow(p, found[p], lambda v, k=k: "Look at %s on its own: it needs to be %s. Every way that works around %s puts %s here." % (name(k), wants(k), name(k), PIECE_A[v])):
                    changed = True
        if changed:
            continue
        # 2. counting what's left in the tray
        for k in list(rem):
            if rem[k] == 0:
                for p in list(dom):
                    if k in dom[p]:
                        total = Counter(tokens)[k]
                        if narrow(p, dom[p] - {k}, lambda v, k=k, total=total: "All %d of the %s are already settled, so this tile isn't %s. That leaves %s." % (total, PIECE_PL[k], PIECE_A[k], PIECE_N[v]) if total > 1 else "The only %s is already placed, so this tile isn't %s. That leaves %s." % (PIECE_N[k], PIECE_A[k], PIECE_N[v])):
                            changed = True
                continue
            spots = [p for p in dom if k in dom[p]]
            if len(spots) == rem[k]:
                for p in spots:
                    if p in dom:
                        n = rem[k]
                        text = "You have %d %s left and only %d tile%s where %s won't upset a critter, so this is %s." % (
                            n, PIECE_PL[k] if n > 1 else PIECE_N[k] + (" piece" if k == "W" else ""), n, "s" if n > 1 else "",
                            "one" if n > 1 else "it", PIECE_A[k])
                        place(p, k, text)
                        changed = True
        if changed:
            continue
        # 3. two critters that share a tile
        for a, b in itertools.combinations(crits, 2):
            ca, cb = open_around(a), open_around(b)
            shared = set(ca) & set(cb)
            if not shared:
                continue
            cells = ca + [q for q in cb if q not in ca]
            found, n = enum(cells, [a, b])
            ka, kb = kind(g[a[0]][a[1]]), kind(g[b[0]][b[1]])
            if ka == kb:
                who = "The two %s" % ("frogs" if ROSTER[ka]["type"] == "frog" else name(ka) + "s")
            else:
                who = "%s and %s" % (name(ka), name(kb))
            for p in cells:
                if p not in dom:
                    continue
                gone = dom[p] - found[p]
                if not gone:
                    continue
                bad = sorted(gone)[0]
                if narrow(p, found[p], lambda v, who=who, bad=bad: "%s share this corner of the board. Put %s here and one of them can't be happy, whatever fills the other tiles. So it's %s." % (who, PIECE_A[bad], PIECE_A[v])):
                    changed = True
            if changed:
                break
        if changed:
            continue
        raise Stuck("%s: stuck with %d open tiles" % (level.get("id"), len(dom)))
    return sol, hints


def depth(hints):
    """How hard a level is: the rounds it takes and the hardest reasoning it needs."""
    kinds = set()
    for h in hints:
        t = h[3]
        kinds.add(3 if "share this" in t else 2 if ("settled" in t or "only" in t and "tile" in t) else 1)
    return (max(h[2] for h in hints) if hints else 0), max(kinds) if kinds else 0


# ---------------------------------------------------------------- hints, move-in mode

def ruled_out_text(nm, whys):
    """Why a critter's other spots were ruled out. whys has one entry per ruled-out spot: "eats" (it would
    sit beside its prey), "eaten" (beside a hunter) or "" (only crowded)."""
    prey = [w for w in whys if w]
    end = ", which leaves this one."
    crowded = "crowded by the critters already here"
    if not prey:
        return "%s's other spots are %s%s" % (nm, crowded, end)
    beside = "right beside an animal it would eat" if set(prey) == {"eats"} else \
        "right beside an animal that would eat it" if set(prey) == {"eaten"} else \
        "right beside a hunter or its prey"
    if len(prey) == len(whys):
        return "%s's other spots are %s%s" % (nm, beside, end)
    return "Some of %s's other spots are %s, and the rest are %s%s" % (nm, beside, crowded, end)


def move_hints(level):
    use_time(level.get("time"))
    rows, tokens = level["rows"], level["tokens"]
    sols = solve_move(rows, tokens, 2)
    if len(sols) != 1:
        raise ValueError("%s has %d answers" % (level.get("id"), len(sols)))
    sol = sols[0]
    sg = grid(sol)
    g = grid(rows)
    h, w = len(g), len(g[0])
    left = Counter(tokens)
    hints = []
    rnd = 0

    def spots(k):
        """Every placement (a tuple of cells) where k's heat, light and water needs are met."""
        out = []
        for r in range(h):
            for c in range(w):
                for cells in placements(g, k, r, c):
                    put(g, cells, k)
                    ok = terrain_ok(g, r, c)
                    lift(g, cells)
                    if ok:
                        out.append(cells)
        return out

    def fits_now(k, cells):
        """Could k lie on these cells next to the critters already placed? Returns (ok, why): why is
        "eats" or "eaten" when predator and prey would be side by side."""
        put(g, cells, k)
        crit = ROSTER[k]
        me_up = awake(crit, TIME)
        ok, why = True, ""
        for t in animals_in(g, ring8(g, list(cells))):
            x = kind(t)
            xc = ROSTER[x]
            x_up = awake(xc, TIME)
            if me_up and is_prey(crit, xc, x):
                ok, why = False, "eats"
            elif x_up and is_prey(xc, crit, k):
                ok, why = False, "eaten"
            elif me_up and x_up and (x not in crit.get("likes", "") or k not in xc.get("likes", "")):
                ok = False
        lift(g, cells)
        return ok, why

    def place(k, cells):
        label = put(g, cells, k)
        assert [sg[a][b] for a, b in cells] == [sg[cells[0][0]][cells[0][1]]] * len(cells) \
            and kind(sg[cells[0][0]][cells[0][1]]) == k, (level.get("id"), k, cells)
        assert len(cells) == 1 or body(sg, *cells[0]) == list(cells), (level.get("id"), k, cells)
        left[k] -= 1
        return label

    def apart(cand):
        return len({p for cells in cand for p in cells}) == sum(len(cells) for cells in cand)

    while sum(left.values()) > 0:
        rnd += 1
        todo = [k for k in sorted(left) if left[k] > 0]
        info = {}
        whys = {}
        for k in todo:
            terr = spots(k)
            info[k] = (terr, [p for p in terr if fits_now(k, p)[0]])
            # only the spots that were ruled out explain why this one is left
            whys[k] = [fits_now(k, p)[1] for p in terr if p not in info[k][1]]
        progress = False
        # the critter has exactly as many spots as copies to place (and big ones don't overlap)
        for k in todo:
            terr, cand = info[k]
            if len(cand) != left[k] or not apart(cand):
                continue
            n = len(cand)
            for cells in cand:
                way = lying(cells)
                if len(terr) == n and not has_needs(k):
                    # a sleeper is happy anywhere: it goes where there's room
                    text = ("%s is %s, and this is the only spot left%s." % (name(k), wants(k), way)) if n == 1 else \
                        "%s is %s, and there are exactly %d spots left, so one goes in each%s." % (name(k), wants(k), n, way)
                elif len(terr) == n:
                    text = ("This is the only spot where %s is %s%s." % (name(k), wants(k), way)) if n == 1 else \
                        "There are exactly %d spots where %s is %s, so one goes in each%s." % (n, name(k), wants(k), way)
                else:
                    text = ruled_out_text(name(k), whys[k])
                    if way:
                        text = text[:-1] + way + "."
                hints.append([cells[0][0], cells[0][1], rnd, text])
            for cells in cand:
                place(k, cells)
            progress = True
            break
        if progress:
            continue
        # try each spot and keep the ones that still leave room for everyone
        for k in sorted(todo, key=lambda x: len(info[x][1])):
            cand = info[k][1]
            good = []
            for cells in cand:
                put(g, cells, k)
                rest = Counter(left)
                rest[k] -= 1
                if _move_possible(g, rest):
                    good.append(cells)
                lift(g, cells)
            if len(good) != left[k] or not apart(good):
                continue
            for cells in good:
                place(k, cells)
                if ROSTER[k].get("must"):
                    text = "%s needs company close by, and this is the only spot that leaves room for it." % name(k)
                else:
                    text = "%s fits %d spots, but anywhere else it would leave someone with no room. So it goes here%s." % (
                        name(k), len(cand), lying(cells))
                hints.append([cells[0][0], cells[0][1], rnd, text])
            progress = True
            break
        if not progress:
            raise Stuck(level.get("id"))
    return sol, hints


def _move_possible(g, rest):
    """Can the remaining critters still all be placed, with everyone (placed ones too) comfy?"""
    for _ in _solve_move_with(rows_of(g), "".join(rest.elements())):
        return True
    return False


def _solve_move_with(rows, toks):
    """solve_move on a board that already has some critters placed."""
    g = grid(rows)
    ts = sorted(toks)
    opn = [(r, c) for r in range(len(g)) for c in range(len(g[0])) if g[r][c] == "."]

    def rec(i, frm):
        if i == len(ts):
            if all(status(g, r, c)["ok"] for r, c in critter_cells(g)):
                yield rows_of(g)
            return
        start = frm + 1 if i > 0 and ts[i - 1] == ts[i] else 0
        for j in range(start, len(opn)):
            r, c = opn[j]
            for cells in placements(g, ts[i], r, c):
                put(g, cells, ts[i])
                if terrain_ok(g, r, c):
                    yield from rec(i + 1, j)
                lift(g, cells)
    yield from rec(0, -1)


# ---------------------------------------------------------------- finding levels

def find_fill(rows, kinds=PIECES, top=12, need_kinds=None, time="day"):
    """List the token sets that give these rows exactly one answer, easiest reasoning first."""
    with at_time(time):
        return _find_fill(rows, kinds, top, need_kinds, time)


def _find_fill(rows, kinds, top, need_kinds, time):
    counts, example = fillings(rows, kinds)
    out = []
    for key, n in counts.items():
        if n != 1:
            continue
        if need_kinds and not all(k in key for k in need_kinds):
            continue
        lv = {"id": "?", "rows": rows, "tokens": key, "time": time}
        try:
            sol, hints = fill_hints(lv)
            d = depth(hints)
        except Stuck:
            d = None
        out.append((key, d, example[key]))
    out.sort(key=lambda x: (x[1] is None, x[1] or (99, 99), x[0]))
    return out[:top], sum(counts.values())


def random_move(h, w, tokens, tries=4000, seed=None, mix="RRPPWW#..", keep=8, time="day"):
    """Random habitats where these critters have exactly one way to move in."""
    with at_time(time):
        return _random_move(h, w, tokens, tries, seed, mix, keep, time)


def _random_move(h, w, tokens, tries, seed, mix, keep, time):
    rng = random.Random(seed)
    found = []
    for _ in range(tries):
        rows = ["".join(rng.choice(mix) for _ in range(w)) for _ in range(h)]
        if "".join(rows).count(".") < len(tokens) + 2:
            continue
        sols = solve_move(rows, tokens, 2)
        if len(sols) != 1:
            continue
        try:
            sol, hints = move_hints({"id": "?", "rows": rows, "tokens": tokens, "time": time})
        except (Stuck, AssertionError):
            continue
        found.append((rows, sol, hints))
        if len(found) >= keep:
            break
    return found


# ---------------------------------------------------------------- commands

def load_levels():
    return json.load(open(LEVELS, encoding="utf-8"))


def save_levels(d):
    with open(LEVELS, "w", encoding="utf-8", newline="\n") as f:
        json.dump(d, f, ensure_ascii=False, indent=1)
        f.write("\n")


def cmd_check():
    d = load_levels()
    bad = 0
    for l in d["levels"]:
        use_time(l.get("time"))
        if l.get("mode") == "move":
            sols = solve_move(l["rows"], l["tokens"], 2)
        else:
            sols = solve(l["rows"], l["tokens"], 2)
        ok = len(sols) == 1 and sols[0] == l["solution"] and bool(l.get("tip")) and bool(l.get("nudge"))
        # the hints, played in order, must reach the answer
        g = grid(l["rows"])
        sg = grid(l["solution"])
        for r, c, _, _ in l.get("hints", []):
            for a, b in body(sg, r, c):
                g[a][b] = sg[a][b]
        hints_ok = rows_of(g) == l["solution"]
        errs = label_errors(l["rows"]) + label_errors(l["solution"])
        for e in errs:
            print("      label:", e)
        ok = ok and not errs
        if not ok or not hints_ok:
            bad += 1
        print("%-5s %-8s %-28s %s%s" % ("ok" if ok and hints_ok else "FAIL", l["id"], l["name"], len(sols),
                                         "" if hints_ok else "  hints don't finish it"))
    print("%d levels, %d failed" % (len(d["levels"]), bad))
    return bad


def cmd_hints(ids):
    d = load_levels()
    for l in d["levels"]:
        if l["id"] not in ids:
            continue
        if l.get("mode") == "move":
            sol, hints = move_hints(l)
        else:
            sol, hints = fill_hints(l)
        l["solution"] = sol
        l["hints"] = hints
        l["critters"] = critters_of(sol)
        print(l["id"], "rounds/hardest", depth(hints))
    save_levels(d)


def cmd_show(i):
    d = load_levels()
    for l in d["levels"]:
        if l["id"] == i:
            print(l["name"], l["tokens"])
            print("\n".join(l["rows"]))
            print()
            print("\n".join(l["solution"]))
            for h in l["hints"]:
                print(h)


if __name__ == "__main__":
    a = sys.argv[1:]
    if not a or a[0] == "check":
        sys.exit(1 if cmd_check() else 0)
    elif a[0] == "hints":
        cmd_hints(a[1:])
    elif a[0] == "show":
        cmd_show(a[1])
    elif a[0] == "fill":
        time = "day"
        if "--time" in a:
            i = a.index("--time")
            time = a[i + 1]
            a = a[:i] + a[i + 2:]
        res, total = find_fill(a[1:], time=time)
        print("comfy fillings:", total)
        for key, dd, ex in res:
            print(key, dd, ex)
