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
	print("%d failed" % fails)
	quit(1 if fails > 0 else 0)
