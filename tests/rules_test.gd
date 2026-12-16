# The dusk, night and predator rules, the same cases as tools/test_rules.py.
# Run from the project folder:  godot --headless -s res://tests/rules_test.gd
extends SceneTree

const Rules = preload("res://scripts/rules.gd")

var roster: Dictionary
var fails := 0


func st(rows: Array, r: int, c: int, time: String) -> Dictionary:
	return Rules.status(Rules.grid_from_rows(rows), r, c, roster, time)


func check(ok: bool, what: String) -> void:
	if ok:
		print("ok    ", what)
	else:
		fails += 1
		print("FAIL  ", what)


func _initialize() -> void:
	roster = JSON.parse_string(FileAccess.get_file_as_string("res://data/critters.json"))
	var s := st(["RRR", "RXR", "RRR"], 1, 1, "night")
	check(s["heat"] == "Mild", "night rocks give no heat")
	s = st(["...", "WX.", "..."], 1, 1, "night")
	check(s["heat"] == "Cool" and s["ok"], "night water still cools")
	s = st([".R.", ".G.", "..."], 1, 1, "dusk")
	check(s["heat"] == "Warm" and s["light_ok"] and s["ok"], "dusk rocks warm, light free")
	check(not st([".R.", ".G.", "..."], 1, 1, "day")["ok"], "same spot is too sunny by day")
	s = st(["CX"], 0, 1, "dusk")
	check(s["asleep"] and not s["safe_ok"] and not s["ok"], "sleeping Pip beside awake Noodle")
	check(st(["CX"], 0, 0, "dusk")["social_ok"], "a sleeper isn't company")
	check(st(["C.X"], 0, 2, "dusk")["ok"], "one tile away is safe")
	check(st(["GX"], 0, 1, "night")["social_ok"], "night: sleeping Ember isn't company")
	check(st(["GX"], 0, 0, "night")["asleep"], "night: Ember sleeps")
	check(not Rules.is_prey(roster["A"], roster["M"], "M"), "Velvet spares Dot")
	check(Rules.is_prey(roster["A"], roster["F"], "F"), "Velvet eats Moss")
	check(Rules.is_prey(roster["F"], roster["M"], "M"), "Moss eats Dot")
	check(not Rules.is_prey(roster["Y"], roster["X"], "X"), "Pretzel eats nobody here")
	check(not Rules.is_prey(roster["D"], roster["M"], "M"), "Sol doesn't eat frogs")
	caiman_cases()
	print("%d failed" % fails)
	quit(1 if fails > 0 else 0)


# Numbered tiles and the 2-tile caiman: the same cases as tools/test_rules.py.
func caiman_cases() -> void:
	var g := Rules.grid_from_rows(["J1J1.R"])
	check(g == [["J1", "J1", ".", "R"]], "J1J1.R reads as four tiles")
	check(Rules.rows_from_grid(Rules.grid_from_rows(["#.J10J10"])) == ["#.J10J10"], "labelled rows write back unchanged")
	var levels: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/levels.json"))
	var same := true
	for lv in levels["levels"]:
		# levels without numbers read one character per tile, as before; every level reads back unchanged
		for row in lv["rows"]:
			var old: Array = []
			var numbered := false
			for i in String(row).length():
				old.append(String(row)[i])
				numbered = numbered or String(row)[i].is_valid_int()
			if not numbered and Rules.grid_from_rows([row])[0] != old:
				same = false
		if Rules.rows_from_grid(Rules.grid_from_rows(lv["rows"])) != lv["rows"] or not Rules.label_errors(lv["rows"], roster).is_empty():
			same = false
	check(same, "every level reads as before and writes back unchanged")
	g = Rules.grid_from_rows(["....", "RJ1J1.", "W..."])
	check(Rules.kind("J1") == "J" and Rules.kind("R") == "R", "kind of a labelled tile")
	check(Rules.body(g, 1, 2, roster) == [Vector2i(1, 1), Vector2i(1, 2)], "a caiman's body is both tiles")
	check(Rules.ring8(g, Rules.body(g, 1, 1, roster)).size() == 10, "ten tiles around a 2x1 body")
	check(Rules.ring4(g, Rules.body(g, 1, 1, roster)).size() == 6, "six tiles touch its sides")
	check(Rules.critter_cells(g, roster) == [Vector2i(1, 1)], "a caiman counts as one animal")
	var a := st(["W...", "RJ1J1.", "...."], 1, 1, "day")
	var b := st(["W...", "RJ1J1.", "...."], 1, 2, "day")
	check(a == b and a["heat"] == "Warm" and a["soak_ok"] and a["light_ok"] and a["ok"], "whole-body status, same from either tile")
	check(st(["....", "RJ1J1.", "..W."], 1, 1, "day")["heat"] == "Mild", "water on a side cancels the rock")
	g = Rules.grid_from_rows([".M..", "RJ1J1.", "W..."])
	check(Rules.animals_in(g, Rules.ring8(g, [Vector2i(0, 1)])) == ["J1"], "a neighbouring caiman counts once")
	check(st(["MA..", "RJ1J1.", "W..."], 1, 1, "dusk")["ok"], "dusk: sleepers aren't the caiman's company")
	check(not st(["MA..", "RJ1J1.", "W..."], 0, 0, "dusk")["safe_ok"], "dusk: sleeping Dot in the caiman's reach")
	check(st(["MA..", "RJ1J1.", "W..."], 0, 1, "dusk")["safe_ok"], "dusk: Velvet isn't caiman prey")
	check(not st(["MA..", "RJ1J1.", "W..."], 0, 0, "day")["ok"], "day: the loner rule already fails")
	for k in "MFGXSDVC":
		check(Rules.is_prey(roster["J"], roster[k], k), "the caiman eats " + k)
	for k in "AYTLKH":
		check(not Rules.is_prey(roster["J"], roster[k], k), "the caiman doesn't eat " + k)
	check(Rules.label_errors(["J1J1", "J2J2"], roster).is_empty(), "two caimans are fine")
	check(Rules.label_errors(["J1..", "J1.."], roster).is_empty(), "up and down is fine")
	check(not Rules.label_errors(["D1.."], roster).is_empty(), "no number on a one-tile animal")
	check(not Rules.label_errors(["J1.J1"], roster).is_empty(), "a split caiman is rejected")
	check(not Rules.label_errors(["J1J1J1"], roster).is_empty(), "a three-tile caiman is rejected")
	check(not Rules.label_errors(["J..."], roster).is_empty(), "a caiman needs a number")
	check(Rules.same_at(Rules.grid_from_rows(["J1J1"]), Rules.grid_from_rows(["J2J2"]), 0, 0, roster), "same place, different number, is the same")
	var sols := Rules.solve_move(["#WP.", "....", ".RWW"], "J", roster, 2, "day")
	check(sols == [["#WP.", "J1...", "J1RWW"]], "the caiman moves into its one spot (got %s)" % [sols])
	check(Rules.solve(["J1J1.", "..."], "RRRW", roster, 10, "day").size() == 3, "three fillings around a pinned caiman, as in Python")
	check(not Rules.same_at(Rules.grid_from_rows(["J1J1."]), Rules.grid_from_rows([".J1J1"]), 0, 1, roster), "a shifted caiman isn't the same")
