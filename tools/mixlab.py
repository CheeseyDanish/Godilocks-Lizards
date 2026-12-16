"""Prototype: puzzles where animals AND pieces share the tray, plus one difficulty grader for every kind of puzzle.

    python tools/mixlab.py grade         grade today's chapter and endless puzzles
    python tools/mixlab.py mixed [N]     generate N mixed puzzles (default 50) and grade them

Every open tile holds one token: a piece (R P W), an animal letter, or "." for "stays empty" (move-in
puzzles leave tiles empty; fill and mixed puzzles fill them all). One-tile animals only (no caiman yet).

The grader solves the way a person would and reports the hardest step it needed:
  1 scan       a tile or animal has only one option once you check each animal on its own
  2 count      what's left in the tray decides it (the last 2 plants have only 2 homes)
  3 if-then    try an option, follow the scans and counts, and hit a contradiction
  0 deeper     none of those finish it (needs two animals at once, or what-ifs inside what-ifs)
"""
import itertools
import json
import os
import random
import sys
import time as clock
from collections import Counter

import levelgen as L

EMPTY = "_"        # a tile the answer leaves empty ("." means not decided yet)
CAP = 7000          # largest local search a "scan" may do (bigger blocks wait until more is known)


def is_animal(v):
    return v in L.ROSTER


class Puzzle:
    rec = False

    def __init__(self, rows, tokens, time="day", fill_all=True):
        self.time = time or "day"
        self.g = L.grid(rows)
        self.h, self.w = len(self.g), len(self.g[0])
        self.open = [(r, c) for r in range(self.h) for c in range(self.w) if self.g[r][c] == "."]
        self.supply = Counter(tokens)
        if not fill_all:
            self.supply[EMPTY] = len(self.open) - len(tokens)
        assert sum(self.supply.values()) == len(self.open), "tokens must fill the open tiles"
        self.block = {}
        for r in range(self.h):
            for c in range(self.w):
                self.block[(r, c)] = [(r, c)] + L.nb8(self.h, self.w, r, c)

    # ---- the rules: an animal on q is checked only when its 3x3 block holds no open tile
    def ok_at(self, g, q):
        v = g[q[0]][q[1]]
        if not is_animal(v):
            return True
        if any(g[a][b] == "." for a, b in self.block[q]):
            return True
        return L.status(g, q[0], q[1], self.time)["ok"]

    def all_ok(self, g):
        return all(self.ok_at(g, (r, c)) for r in range(self.h) for c in range(self.w))

    # ---- brute force: up to `limit` answers
    def solve(self, limit=2):
        g = [row[:] for row in self.g]
        order = {p: i for i, p in enumerate(self.open)}
        due = {}
        for q in self.block:
            m = max([order.get(p, -1) for p in self.block[q]])
            due.setdefault(m, []).append(q)
        out = []
        sup = Counter(self.supply)
        with L.at_time(self.time):
            if not all(self.ok_at(g, q) for q in due.get(-1, [])):
                return []

            def rec(i):
                if len(out) >= limit:
                    return
                if i == len(self.open):
                    out.append([r.replace(EMPTY, ".") for r in L.rows_of(g)])
                    return
                r, c = self.open[i]
                for v in sorted(sup):
                    if sup[v] == 0:
                        continue
                    sup[v] -= 1
                    g[r][c] = v
                    if all(self.ok_at(g, q) for q in due.get(i, [])):
                        rec(i + 1)
                    g[r][c] = "."
                    sup[v] += 1
            rec(0)
        return out

    # ---- the grader
    def grade(self):
        """(hardest step 1-3, or 0 if stuck; number of rounds)."""
        with L.at_time(self.time):
            dom = {p: set(v for v in self.supply if self.supply[v] > 0) for p in self.open}
            g = [row[:] for row in self.g]
            hardest, rounds = 0, 0
            self.rec, self.why, self.hints, self.done = True, {}, [], set()
            while not self._settled(g, dom):
                rounds += 1
                self.round = rounds
                step = self._propagate(g, dom)
                if step is None:
                    return 0, rounds          # contradiction: shouldn't happen on a good puzzle
                if self._settled(g, dom):
                    hardest = max(hardest, step)
                    break
                if step:
                    hardest = max(hardest, step)
                    continue
                if self._if_then(g, dom):
                    hardest = 3
                    continue
                return 0, rounds
            self._commit(g, dom)
            self.answer = [r.replace(EMPTY, ".") for r in L.rows_of(g)]
            return max(hardest, 1), rounds

    def _who(self, g, boom):
        """Who runs out of comfy options in a contradiction: animal letters, or [] if it isn't clear."""
        if not boom:
            return []
        if boom[0] == "count":
            return [boom[1]] if is_animal(boom[1]) else []
        q = boom[1]
        return sorted(set(g[a][b] for a, b in self.block[q] if is_animal(g[a][b])))

    # ---- hints in words: why the tile p holds v, from the last thing that narrowed it
    def say(self, g, p, v):
        why = self.why.get(p)
        it = thing(v)
        if why and why[0] == "count":
            n = why[2]
            if n == 1:
                return "You have 1 %s left and only 1 tile where it fits without upsetting anyone, so this is %s." % (one(v), it)
            return "You have %d %s left and exactly %d tiles where they fit without upsetting anyone, so this is %s." % (n, many(v), n, it)
        if why and why[0] == "none":
            return "All the %s are already placed, so this tile isn't %s. That leaves %s." % (many(why[1]), thing(why[1]), it)
        if why and why[0] == "if":
            who = why[2]
            if who:
                return "Suppose this were %s and follow it through: %s would end up with no comfy spot. So it's %s." % (thing(why[1]), names(who), it)
            return "Suppose this were %s and follow it through: you'd run out of %s before every tile is filled. So it's %s." % (thing(why[1]), "room", it)
        if why and why[0] == "scan":
            q, gone = why[1], why[2]
            k = g[q[0]][q[1]]
            if q != p and is_animal(k):
                if L.has_needs(k):
                    return "Look at %s: it needs to be %s. Every way that works around %s puts %s here." % (L.name(k), L.wants(k), L.name(k), it)
                return "Look at %s: it's %s. Every way that works around %s puts %s here." % (L.name(k), L.wants(k), L.name(k), it)
            beasts = sorted(x for x in gone if is_animal(x))
            if q == p and beasts:
                who = names(beasts)
                return "%s can't be comfy on this tile, whatever goes around %s. That leaves %s." % (who, "it" if len(beasts) == 1 else "them", it)
            near = sorted(set(g[a][b] for a, b in self.block[p] if (a, b) != p and is_animal(g[a][b])))
            if near:
                return "Put anything else here and %s can't be comfy, whatever fills the tiles nearby. So it's %s." % (names(near), it)
        return "Nothing else fits here without upsetting someone, so it's %s." % it

    def _settled(self, g, dom):
        return all(len(d) == 1 for d in dom.values())

    def _commit(self, g, dom):
        for p, d in dom.items():
            if len(d) == 1:
                g[p[0]][p[1]] = next(iter(d))
                if self.rec and p not in self.done:
                    self.done.add(p)
                    self.hints.append([p[0], p[1], self.round, self.say(g, p, next(iter(d)))])

    def _propagate(self, g, dom):
        """Scans until nothing changes, then counts. Returns the hardest step used (0 if nothing changed),
        or None on a contradiction."""
        used = 0
        while True:
            ch = self._scan(g, dom)
            if ch is None:
                return None
            if ch:
                used = max(used, 1)
                continue
            ch = self._count(g, dom)
            if ch is None:
                return None
            if ch:
                used = max(used, 2)
                continue
            return used

    def _scan(self, g, dom):
        """For every cell whose block holds (or may hold) an animal, keep only the values that appear in some
        comfy way to fill that block. True if something narrowed, None on a contradiction."""
        self._commit(g, dom)
        changed = False
        for q in self.block:
            v = g[q[0]][q[1]]
            if not (is_animal(v) or (q in dom and any(is_animal(x) for x in dom[q]))):
                continue
            cells = [p for p in self.block[q] if p in dom and len(dom[p]) > 1]
            if not cells:
                continue
            size = 1
            for p in cells:
                size *= len(dom[p])
            if size > CAP:
                continue
            seen = {p: set() for p in cells}
            left = self._left(g, dom, cells)
            for combo in itertools.product(*[sorted(dom[p]) for p in cells]):
                if any(combo.count(x) > left[x] for x in set(combo)):
                    continue
                for p, x in zip(cells, combo):
                    g[p[0]][p[1]] = x
                # every animal inside this block whose own block is now complete must be comfy
                if all(self.ok_at(g, s) for s in self.block[q]):
                    for p, x in zip(cells, combo):
                        seen[p].add(x)
                for p in cells:
                    g[p[0]][p[1]] = "."
            for p in cells:
                if not seen[p]:
                    self.boom = ("block", q)
                    return None
                if seen[p] < dom[p]:
                    if self.rec:
                        self.why[p] = ("scan", q, dom[p] - seen[p])
                    dom[p] = seen[p]
                    changed = True
            self._commit(g, dom)
        return changed

    def _left(self, g, dom, cells):
        """How many of each token are free for `cells`: supply minus what's settled outside them."""
        left = Counter(self.supply)
        for p, d in dom.items():
            if p not in cells and len(d) == 1:
                left[next(iter(d))] -= 1
        return left

    def _count(self, g, dom):
        changed = False
        settled = Counter(next(iter(d)) for d in dom.values() if len(d) == 1)
        for v in self.supply:
            free = self.supply[v] - settled[v]
            homes = [p for p, d in dom.items() if len(d) > 1 and v in d]
            if free < 0:
                self.boom = ("count", v)
                return None
            if free == 0 and homes:
                for p in homes:
                    if self.rec:
                        self.why[p] = ("none", v)
                    dom[p] = dom[p] - {v}
                    if not dom[p]:
                        return None
                changed = True
            elif free > 0 and len(homes) == free:
                for p in homes:
                    if self.rec:
                        self.why[p] = ("count", v, free)
                    dom[p] = {v}
                changed = True
            elif free > len(homes):
                self.boom = ("count", v)
                return None
        if changed:
            self._commit(g, dom)
        return changed

    def _if_then(self, g, dom):
        """Try each option of each undecided tile; if scans and counts then break, rule the option out."""
        for p in sorted(dom, key=lambda p: len(dom[p])):
            if len(dom[p]) < 2:
                continue
            for v in sorted(dom[p]):
                g2 = [row[:] for row in g]
                d2 = {k: set(s) for k, s in dom.items()}
                d2[p] = {v}
                self.rec = False
                self.boom = None
                broke = self._propagate(g2, d2) is None
                self.rec = True
                if broke:
                    self.why[p] = ("if", v, self._who(g2, self.boom))
                    dom[p] = dom[p] - {v}
                    self._commit(g, dom)
                    return True
        return False


def thing(v):
    if is_animal(v):
        return L.name(v)
    return {"R": "a rock", "P": "a plant", "W": "water", EMPTY: "left empty"}[v]


def one(v):
    return L.name(v) if is_animal(v) else {"R": "rock", "P": "plant", "W": "water piece", EMPTY: "empty tile"}[v]


def many(v):
    if is_animal(v):
        return "%ss" % L.name(v)
    return {"R": "rocks", "P": "plants", "W": "water pieces", EMPTY: "empty tiles"}[v]


def names(ks):
    ns = [L.name(k) for k in dict.fromkeys(ks)]
    return ns[0] if len(ns) == 1 else ", ".join(ns[:-1]) + " and " + ns[-1]


# ---------------------------------------------------------------- grading today's puzzles

def grade_level(l):
    move = l.get("mode") == "move"
    rows = l["rows"]
    if any(len(t) > 1 for r in rows for t in L.grid([r])[0]) or "J" in l["tokens"]:
        return None                    # caiman levels: not in the prototype
    p = Puzzle(rows, l["tokens"], l.get("time"), fill_all=not move)
    gr = p.grade()
    if gr[0] and p.answer != l["solution"]:
        print("GRADER WRONG on", l["id"], p.answer, l["solution"])
    return gr


def cmd_grade():
    d = json.load(open(L.LEVELS, encoding="utf-8"))
    tally = Counter()
    for l in d["levels"]:
        g = grade_level(l)
        if g:
            tally[("chapters " + ("move" if l.get("mode") == "move" else "fill"), g[0])] += 1
    e = json.load(open(os.path.join(L.ROOT, "data", "endless.json"), encoding="utf-8"))
    for s in e["steps"]:
        for l in s["levels"]:
            g = grade_level(l)
            if g:
                tally[("endless " + s["name"], g[0])] += 1
    show(tally)


def show(tally):
    names = {1: "scan", 2: "count", 3: "if-then", 0: "deeper"}
    groups = sorted(set(k for k, _ in tally))
    for gname in groups:
        n = sum(v for (k, _), v in tally.items() if k == gname)
        parts = ["%s %d%%" % (names[s], round(100 * tally[(gname, s)] / n)) for s in (1, 2, 3, 0) if tally[(gname, s)]]
        print("%-28s %3d puzzles   %s" % (gname, n, ", ".join(parts)))


# ---------------------------------------------------------------- mixed puzzles

POOL = "DTLVKHCXGSY"


def comfy_board(rng, h, w, kinds, n_animals, time):
    """A full board of pieces with n_animals animals on it, every one comfy. None if the dice don't allow."""
    with L.at_time(time):
        for _ in range(200):
            g = [[rng.choice("RRPPWW#") for _ in range(w)] for _ in range(h)]
            cells = [(r, c) for r in range(h) for c in range(w) if g[r][c] != "#"]
            rng.shuffle(cells)
            placed = []
            for k in kinds * n_animals:
                if len(placed) == n_animals:
                    break
                for r, c in cells:
                    if L.kind(g[r][c]) in L.ROSTER or (r, c) in placed:
                        continue
                    old = g[r][c]
                    g[r][c] = k
                    if all(L.status(g, a, b)["ok"] for a, b in placed + [(r, c)]):
                        placed.append((r, c))
                        break
                    g[r][c] = old
            if len(placed) == n_animals:
                return g, placed
    return None, None


def make_mixed(rng, h, w, n_animals, n_kinds, open_pieces, time="day", tries=200, pool=POOL):
    """A mixed puzzle: the animals and some of the pieces around them are in the tray."""
    for _ in range(tries):
        kinds = rng.sample(pool, n_kinds)
        g, animals = comfy_board(rng, h, w, kinds, n_animals, time)
        if not g:
            continue
        pieces = [(r, c) for r in range(h) for c in range(w) if g[r][c] in "RPW"]
        # open the pieces nearest the animals first: that's where the choices are
        near = [p for p in pieces if any(abs(p[0] - a[0]) <= 1 and abs(p[1] - a[1]) <= 1 for a in animals)]
        rng.shuffle(near)
        opened = animals + near[:open_pieces]
        tokens = "".join(sorted(g[r][c] for r, c in opened))
        rows_g = [row[:] for row in g]
        for r, c in opened:
            rows_g[r][c] = "."
        rows = L.rows_of(rows_g)
        p = Puzzle(rows, tokens, time)
        if len(p.solve(2)) == 1:
            return {"rows": rows, "tokens": tokens, "time": time, "solution": L.rows_of(g)}
    return None


def cmd_mixed(n=50):
    rng = random.Random(7)
    recipes = [  # rows, cols, animals, kinds, open pieces
        (4, 4, 2, 2, 4), (4, 5, 2, 2, 6), (4, 5, 3, 2, 6), (5, 5, 3, 3, 8),
    ]
    tally = Counter()
    made = []
    start = clock.time()
    while len(made) < n and clock.time() - start < 900:
        rec = recipes[len(made) % len(recipes)]
        lv = make_mixed(rng, *rec)
        if not lv:
            continue
        grade = Puzzle(lv["rows"], lv["tokens"], lv["time"]).grade()
        lv["grade"] = grade
        made.append(lv)
        tally[("mixed %dx%d %d animals" % (rec[0], rec[1], rec[2]), grade[0])] += 1
    show(tally)
    out = os.path.join(L.ROOT, "tools", "mixlab_out.json")
    json.dump(made, open(out, "w", encoding="utf-8"), indent=1)
    print("%d mixed puzzles in %.0fs, saved to %s" % (len(made), clock.time() - start, out))


if __name__ == "__main__":
    a = sys.argv[1:]
    if not a or a[0] == "grade":
        cmd_grade()
    elif a[0] == "mixed":
        cmd_mixed(int(a[1]) if len(a) > 1 else 50)
