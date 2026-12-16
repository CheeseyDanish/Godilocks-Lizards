# Checks every level with the Godot rules: exactly one answer, the stored answer, and hints that lead to it.
# Run from the project folder:  godot --headless -s res://tests/run_tests.gd
extends SceneTree

const Rules = preload("res://scripts/rules.gd")


func _initialize() -> void:
    var lv = JSON.parse_string(FileAccess.get_file_as_string("res://data/levels.json"))
    var roster: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/critters.json"))
    var fails := 0
    var all: Array = lv["levels"].duplicate()
    # endless mode's puzzles get the same checks
    if FileAccess.file_exists("res://data/endless.json"):
        var en = JSON.parse_string(FileAccess.get_file_as_string("res://data/endless.json"))
        for st in en["steps"]:
            for l in st["levels"]:
                l["name"] = "endless " + String(st["name"])
                all.append(l)
    for l in all:
        var move: bool = l.get("mode", "") == "move"
        var t: String = l.get("time", "day")
        var sols: Array = Rules.solve_move(l["rows"], l["tokens"], roster, 2, t) if move else Rules.solve(l["rows"], l["tokens"], roster, 2, t)
        var problems: Array = []
        if sols.size() != 1:
            problems.append("%d answers" % sols.size())
        elif sols[0] != l["solution"]:
            problems.append("answer differs from the stored one")
        var g := Rules.grid_from_rows(l["solution"])
        var solved: bool = Rules.solved_move(g, roster, l["tokens"], t, Rules.critter_cells(Rules.grid_from_rows(l["rows"]), roster).size()) if move else Rules.is_solved(g, roster, t)
        if not solved:
            problems.append("stored answer is not solved by the rules")
        for h in l["hints"]:
            if g[int(h[0])][int(h[1])] == ".":
                problems.append("hint points at an empty tile")
        if problems.is_empty():
            print("ok    ", l["id"], "  ", l["name"])
        else:
            fails += 1
            print("FAIL  ", l["id"], "  ", ", ".join(PackedStringArray(problems)))
    print("%d levels checked, %d failed" % [all.size(), fails])
    quit(1 if fails > 0 else 0)
