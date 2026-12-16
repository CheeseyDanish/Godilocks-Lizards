"""Writes tests/agree_cases.json: random boards (some with caimans) and the Python rules' verdict on
every animal. tests/agree_test.gd then checks the game's rules give the same answers.

    python tools/agree.py [count]
"""
import json
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import levelgen as L  # noqa: E402

OUT = os.path.join(L.ROOT, "tests", "agree_cases.json")
SMALL = [k for k in L.ROSTER if L.tiles_of(k) == 1]
BIG = [k for k in L.ROSTER if L.tiles_of(k) > 1]


def board(rng):
    h, w = rng.randint(3, 4), rng.randint(4, 5)
    pool = list(".....RRPPWW#") + SMALL
    g = [[rng.choice(pool) for _ in range(w)] for _ in range(h)]
    n = 1
    for _ in range(rng.choice([0, 1, 1, 2])):
        k = rng.choice(BIG)
        r, c = rng.randrange(h), rng.randrange(w)
        across = rng.random() < 0.5
        r2, c2 = (r, c + 1) if across else (r + 1, c)
        if r2 >= h or c2 >= w or g[r][c][1:] or g[r2][c2][1:]:
            continue
        g[r][c] = g[r2][c2] = "%s%d" % (k, n)
        n += 1
    return L.rows_of(g)


def main():
    count = int(sys.argv[1]) if len(sys.argv) > 1 else 3000
    rng = random.Random(1)
    cases = []
    while len(cases) < count:
        rows = board(rng)
        if L.label_errors(rows):
            continue
        time = rng.choice(["day", "day", "dusk", "night"])
        g = L.grid(rows)
        cells = []
        for r in range(len(g)):
            for c in range(len(g[0])):
                if L.kind(g[r][c]) in L.ROSTER:
                    s = L.status(g, r, c, time)
                    cells.append([r, c, s["ok"], s["heat"], s["safe_ok"], s["social_ok"]])
        cases.append({"rows": rows, "time": time, "cells": cells})
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        json.dump(cases, f)
    big = sum(1 for cs in cases if any(L.kind(t) in BIG for row in L.grid(cs["rows"]) for t in row if t[1:]))
    print("wrote %d boards (%d with a big animal)" % (len(cases), big))


if __name__ == "__main__":
    main()
