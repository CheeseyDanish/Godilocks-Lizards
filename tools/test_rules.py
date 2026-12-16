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
