"""Checks the dusk, night and predator rules. Run from the project folder:  python tools/test_rules.py"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import levelgen as L  # noqa: E402

R = L.ROSTER


def st(rows, r, c, time):
    return L.status(L.grid(rows), r, c, time)


def test_day_unchanged():
    for l in L.load_levels()["levels"]:
        g = L.grid(l["solution"])
        for r, c in L.critter_cells(g):
            assert L.status(g, r, c, l.get("time", "day"))["ok"], l["id"]


def test_night_rocks_cold():
    s = st(["RRR", "RXR", "RRR"], 1, 1, "night")
    assert s["heat"] == "Mild"
    s = st(["...", "WX.", "..."], 1, 1, "night")
    assert s["heat"] == "Cool" and s["ok"]


def test_dusk_rocks_warm_light_free():
    s = st([".R.", ".G.", "..."], 1, 1, "dusk")
    assert s["heat"] == "Warm" and s["light_ok"] and s["ok"]
    assert not st([".R.", ".G.", "..."], 1, 1, "day")["ok"]


def test_sleeper_safe():
    s = st(["CX"], 0, 1, "dusk")
    assert s["asleep"] and not s["safe_ok"] and not s["ok"]
    assert st(["CX"], 0, 0, "dusk")["social_ok"]
    assert st(["C.X"], 0, 2, "dusk")["ok"]
    assert st(["GX"], 0, 1, "night")["social_ok"]
    assert st(["GX"], 0, 0, "night")["asleep"]


def test_spares():
    assert not L.is_prey(R["A"], R["M"], "M")
    assert L.is_prey(R["A"], R["F"], "F")
    assert L.is_prey(R["F"], R["M"], "M")
    assert not L.is_prey(R["Y"], R["X"], "X")
    assert not L.is_prey(R["D"], R["M"], "M")


def test_finders_keep_time():
    found, _ = L.find_fill(["...X", "T...", ".S.."], "PW", time="night")
    assert any(key == "PPPWWWWWW" for key, d, ex in found)
    for rows, sol, hints in L.random_move(3, 4, "X", tries=300, seed=2, keep=3, time="night"):
        assert L.solve_move(rows, "X", 2, time="night") == [sol]
    assert L.TIME == "day"


def test_ruled_out_wording():
    eats = "Noodle's other spots are right beside an animal it would eat, which leaves this one."
    assert L.ruled_out_text("Noodle", ["eats", "eats"]) == eats
    assert L.ruled_out_text("Pip", ["eaten"]) == "Pip's other spots are right beside an animal that would eat it, which leaves this one."
    assert L.ruled_out_text("Pip", ["", ""]) == "Pip's other spots are crowded by the critters already here, which leaves this one."
    mixed = L.ruled_out_text("Noodle", ["eats", ""])
    assert mixed == ("Some of Noodle's other spots are right beside an animal it would eat, and the rest are "
                     "crowded by the critters already here, which leaves this one."), mixed


def test_labels_read_write():
    assert L.grid(["J1J1.R"]) == [["J1", "J1", ".", "R"]]
    assert L.rows_of(L.grid(["#.J10J10"])) == ["#.J10J10"]
    for lv in L.load_levels()["levels"]:
        # levels without numbers read one character per tile, as before; every level reads back unchanged
        if not any(ch.isdigit() for r in lv["rows"] for ch in r):
            assert L.grid(lv["rows"]) == [list(r) for r in lv["rows"]], lv["id"]
        assert L.rows_of(L.grid(lv["rows"])) == lv["rows"] and not L.label_errors(lv["rows"]), lv["id"]


def test_body_and_rings():
    g = L.grid(["....", "RJ1J1.", "W..."])
    assert L.kind("J1") == "J" and L.kind("R") == "R"
    assert L.body(g, 1, 2) == [(1, 1), (1, 2)]
    assert len(L.ring8(g, L.body(g, 1, 1))) == 10
    assert len(L.ring4(g, L.body(g, 1, 1))) == 6
    assert L.critter_cells(g) == [(1, 1)]


def test_caiman_status_whole_body():
    g = L.grid(["W...", "RJ1J1.", "...."])        # rock on a side, water on a corner
    a, b = L.status(g, 1, 1, "day"), L.status(g, 1, 2, "day")
    assert a == b and a["heat"] == "Warm" and a["soak_ok"] and a["light_ok"] and a["ok"], a
    g = L.grid(["....", "RJ1J1.", "..W."])        # water on a side cancels the rock
    assert L.status(g, 1, 1, "day")["heat"] == "Mild"


def test_neighbours_count_caiman_once():
    g = L.grid([".M..", "RJ1J1.", "W..."])
    assert L.animals_in(g, L.ring8(g, [(0, 1)])) == ["J1"]


def test_dusk_hunter():
    g = L.grid(["MA..", "RJ1J1.", "W..."])
    assert L.status(g, 1, 1, "dusk")["ok"]                 # sleepers aren't company
    assert not L.status(g, 0, 0, "dusk")["safe_ok"]        # Dot asleep in its reach
    assert L.status(g, 0, 1, "dusk")["safe_ok"]            # Velvet isn't prey
    assert not L.status(g, 0, 0, "day")["ok"]              # by day the loner rule already fails


def test_caiman_prey():
    for k in "MFGXSDVC":
        assert L.is_prey(L.ROSTER["J"], L.ROSTER[k], k), k
    for k in "AYTLKH":
        assert not L.is_prey(L.ROSTER["J"], L.ROSTER[k], k), k


def test_label_errors():
    assert L.label_errors(["J1J1", "J2J2"]) == []
    assert L.label_errors(["J1..", "J1.."]) == []
    assert L.label_errors(["D1.."]) != []          # digits after a one-tile animal
    assert L.label_errors(["J1.J1"]) != []         # not touching
    assert L.label_errors(["J1J1J1"]) != []        # three tiles
    assert L.label_errors(["J..."]) != []          # a big animal without a number


CAIMAN_ROWS = ["#WP.", "....", ".RWW"]    # one spot: up and down in the left column


def test_caiman_moves_in():
    sols = L.solve_move(CAIMAN_ROWS, "J", 2, time="day")
    assert sols == [["#WP.", "J1...", "J1RWW"]], sols
    sol, hints = L.move_hints({"id": "t", "rows": CAIMAN_ROWS, "tokens": "J"})
    assert len(hints) == 1 and hints[0][:2] == [1, 0], hints
    assert "up and down" in hints[0][3], hints


def test_fill_with_pinned_caiman():
    # the fill solver, which checks a critter once all its surroundings are set, must count exactly
    # the fillings a brute-force search finds around a pinned caiman
    import itertools
    for rows in (["J1J1.", "..."], ["#J1#", ".J1.", "..."]):
        g = L.grid(rows)
        empty = [(r, c) for r in range(len(g)) for c in range(len(g[0])) if g[r][c] == "."]
        brute = 0
        for fill in itertools.product("RPW", repeat=len(empty)):
            for (r, c), k in zip(empty, fill):
                g[r][c] = k
            brute += all(L.status(g, r, c, "day")["ok"] for r, c in L.critter_cells(g))
        counts, _ = L.fillings(rows, "RPW")
        assert sum(counts.values()) == brute > 0, (rows, sum(counts.values()), brute)
    assert len(L.solve(["J1J1.", "..."], "RRRW", 10, time="day")) == 3


def test_random_move_with_caiman():
    got = list(L.random_move(3, 4, "J", tries=400, seed=3, keep=2))
    assert got
    for rows, sol, hints in got:
        assert L.solve_move(rows, "J", 2) == [sol]
        assert sum(t == "J1" for row in L.grid(sol) for t in row) == 2, sol



def test_fill_hints_with_pinned_caiman():
    # the fill hint writer reasons from each pinned animal by its kind, so a caiman's "J1" tiles work
    lv = {"id": "t", "rows": ["J1J1RW.", ".RRPR", "..AMP", "RW..W"], "tokens": "PPPPPW", "time": "day", "wild": True}
    sol, hints = L.fill_hints(lv)
    assert sol == ["J1J1RWP", "WRRPR", "PPAMP", "RWPPW"], sol
    assert any("Specs" in h[3] for h in hints), hints



def test_sleeper_hint_wording():
    # a sleeper isn't placed for its needs: the hint says it's the last spot left
    sol, hints = L.move_hints({"id": "t", "rows": ["WPRWR", "J1J1R#W", "R.#.."], "tokens": "AMM", "time": "dusk"})
    texts = [h[3] for h in hints]
    assert "Velvet is asleep, so it's happy anywhere, and this is the only spot left." in texts, texts
    assert not any("only spot where Velvet" in t for t in texts), texts


if __name__ == "__main__":
    fails = 0
    for n, f in list(globals().items()):
        if n.startswith("test_"):
            try:
                f()
                print("ok   ", n)
            except Exception as e:  # noqa: BLE001
                fails += 1
                print("FAIL ", n, type(e).__name__, e)
    print("%d failed" % fails)
    sys.exit(1 if fails else 0)
