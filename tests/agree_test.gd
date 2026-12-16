# Checks the game's rules agree with the Python rules on the random boards in tests/agree_cases.json
# (written by tools/agree.py). Run from the project folder:
#   python tools/agree.py && godot --headless -s res://tests/agree_test.gd
extends SceneTree

const Rules = preload("res://scripts/rules.gd")


func _initialize() -> void:
	var roster: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/critters.json"))
	var cases: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tests/agree_cases.json"))
	var differ := 0
	for cs in cases:
		var g := Rules.grid_from_rows(cs["rows"])
		for cell in cs["cells"]:
			var s := Rules.status(g, int(cell[0]), int(cell[1]), roster, cs["time"])
			var got := [s["ok"], s["heat"], s["safe_ok"], s["social_ok"]]
			var want := [cell[2], cell[3], cell[4], cell[5]]
			if got != want:
				differ += 1
				if differ <= 10:
					print("FAIL  ", cs["rows"], " ", cs["time"], " at ", cell[0], ",", cell[1], ": game ", got, " python ", want)
	print("%d boards, %d differ" % [cases.size(), differ])
	quit(1 if differ > 0 else 0)
