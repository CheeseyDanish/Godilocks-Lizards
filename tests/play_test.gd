# Play-screen behaviour: the comfy counter, the nudge after Restart, and tapping a critter.
# Run from the project folder:  godot --headless -s res://tests/play_test.gd
extends SceneTree

var fails := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("ok    " if ok else "FAIL  ", what)
	if not ok:
		fails += 1


# Every bit of text shown under a node (labels and rich text), joined together.
func texts(n: Node) -> String:
	var out := ""
	if n is Label or n is RichTextLabel:
		out += n.text + " | "
	for ch in n.get_children():
		out += texts(ch)
	return out


# The text on a tray critter's need chips. The chips are built off-screen, so free them after.
func chip_texts(main, k: String, time: String) -> String:
	var chips: Node = main.need_chips(k, null, time)
	var out := texts(chips)
	chips.free()
	return out


# How many tiles on the board belong to a caiman.
func caiman_tiles(play) -> int:
	var n := 0
	for line in play.g:
		for t in line:
			if String(t).begins_with("J"):
				n += 1
	return n


# The text on every button under a node.
func button_texts(n: Node) -> String:
	var out := ""
	if n is Button:
		out += n.text + " | "
	for ch in n.get_children():
		out += button_texts(ch)
	return out


# Solve whatever is on the play screen by laying down its stored answer.
func solve_here(play) -> void:
	play.g = play.Rules.grid_from_rows(play.lv["solution"])
	play.after()


# Endless mode: locked until chapter 1 is done, steps up every 3 puzzles, never touches chapter progress.
func _endless(store, main, play) -> void:
	store.data = store.blank()
	store.data["seen_help"] = true
	store.data["auto"] = false
	check(store.endless_steps.size() == 10, "endless has 10 steps (got %d)" % store.endless_steps.size())
	for s in store.endless_steps:
		check(s["levels"].size() >= 8, "endless step %s has puzzles" % s["name"])
	check(not store.endless_unlocked(), "endless is locked on a new save")
	main.show_screen("levels")
	check(texts(main._map_body).contains("Finish"), "the map says how to unlock endless")
	for l in store.world_levels(0):
		store.data["solved"][l["id"]] = {"hints": 0, "at": 0}
	check(not main._endless_btn.visible, "no Endless button beside Play while locked")
	check(store.endless_unlocked(), "endless unlocks once chapter 1 is done")
	main.show_screen("levels")
	check(main._endless_btn.visible, "the Endless button shows beside Play once unlocked")
	var cur_before: String = store.data["cur"]
	var solved_before: int = store.solved_count()

	main.play_endless()
	check(play.lv.get("endless", false) and play.lv["id"] == "endless", "Endless starts an endless puzzle")
	check(int(play.lv["step"]) == 0, "the first puzzle is from step 1")
	check(play._sub.text.contains("ENDLESS") and play._sub.text.contains("PUZZLE 1"), "the header says endless, puzzle 1 (got %s)" % play._sub.text)
	check(store.data["cur"] == cur_before, "endless doesn't move the chapter bookmark")

	solve_here(play)
	check(store.endless_done() == 1, "one endless puzzle solved (got %d)" % store.endless_done())
	check(store.solved_count() == solved_before, "endless puzzles don't count as chapter levels")
	check(button_texts(main.overlay).contains("Next puzzle"), "the win card offers the next puzzle")
	check(not store.data["boards"].has("endless"), "a solved endless board isn't kept")

	# the next puzzle is ready, and it is saved, so it comes back after a restart
	main.play_endless()
	check(play._sub.text.contains("PUZZLE 2"), "the next one is puzzle 2 (got %s)" % play._sub.text)
	var saved_rows: Array = play.lv["rows"]
	play.after()
	store.persist()
	store._load_save()
	check(store.by_id.has("endless") and store.by_id["endless"]["rows"] == saved_rows, "the puzzle in progress survives a restart")
	check(store.data["boards"].has("endless"), "its board survives too")

	# every 3 puzzles the step goes up
	solve_here(play)
	main.play_endless()
	solve_here(play)
	main.play_endless()
	check(int(play.lv["step"]) == 1, "puzzle 4 is from step 2 (got %d)" % int(play.lv["step"]))
	store.data["endless"]["done"] = 500
	store.data["endless"]["lv"] = null
	main.play_endless()
	check(int(play.lv["step"]) == store.endless_steps.size() - 1, "far along, it stays at the hardest step")
	check(typeof(play.lv["hints"][0][0]) == TYPE_INT, "hints are whole numbers after a save")
	_mixed(store, play)

	# the map card shows progress, and Start over goes back to puzzle 1 but keeps the best
	main.close_dialog()
	main.show_screen("levels")
	var mt := texts(main._map_body)
	check(mt.contains("Endless") and mt.contains("501"), "the map card shows the puzzle you're on (got %s)" % mt.substr(0, 200))
	var best_before := int(store.data["endless"]["best"])
	store.endless_restart()
	check(store.endless_done() == 0 and best_before >= 3 and int(store.data["endless"]["best"]) == best_before, "Start over resets the run but keeps the best")
	main.play_endless()
	check(int(play.lv["step"]) == 0, "after Start over it's step 1 again")
	main.close_dialog()


# A mixed puzzle: critters and pieces share the tray and every open tile gets filled.
func _mixed(store, play) -> void:
	check(play.is_mixed(), "the hardest step is mixed")
	var ks: Array = play.kinds()
	var crit := ""
	var piece := ""
	for k in ks:
		if store.roster.has(k) and crit == "":
			crit = k
		elif "RPW".contains(k) and piece == "":
			piece = k
	check(crit != "" and piece != "", "the tray holds a critter and a piece (got %s)" % str(ks))
	var sol: Array = play.Rules.grid_from_rows(play.lv["solution"])
	var at := Vector2i(-1, -1)
	for r in sol.size():
		for c in sol[r].size():
			if at.x < 0 and play.base_at(r, c) == "." and sol[r][c] == crit:
				at = Vector2i(r, c)
	play._pick(crit)
	play.tap(at.x, at.y)
	check(play.g[at.x][at.y] == crit, "a critter from the tray moves onto an open tile")
	play._pick(piece)
	var before: Array = play.rows_of()
	play.tap(at.x, at.y)
	check(play.rows_of() == before and play.sel_crit == at, "with a piece picked, tapping that critter shows it instead of covering it")
	play._pick("erase")
	play.tap(at.x, at.y)
	check(play.g[at.x][at.y] == ".", "Clear takes the critter back to the tray")
	play.nudged = true
	play.do_hint()
	var filled := 0
	for row in play.rows_of():
		filled += String(row).count(".")
	check(play.hint_text != "" and filled < String("".join(play.lv["rows"])).count("."), "a hint fills a tile and says why")
	solve_here(play)
	check(play.solved_now(), "a filled board with everyone comfy is solved")


func _run() -> void:
	await process_frame
	var store = root.get_node("Store")
	var kept := FileAccess.get_file_as_string(store.SAVE_PATH) if FileAccess.file_exists(store.SAVE_PATH) else ""
	store.data = store.blank()
	store.data["seen_help"] = true
	store.data["auto"] = false
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var play = main.play

	# only animals with a chapter in the game are listed (one waiting for its chapter isn't)
	var homeless: Array = []
	for k in store.roster.keys():
		if int(store.roster[k]["world"]) >= store.worlds.size():
			homeless.append(k)
	check(homeless.is_empty(), "every listed animal has a chapter (got %s)" % [homeless])

	# pinned sleepers don't count toward a move-in's comfy counter
	main.play_level("ns-1", false)
	check(play._comfy.text == "0 of 1 comfy", "ns-1 starts at 0 of 1 comfy (got %s)" % play._comfy.text)
	play.sel = "X"
	play.tap(1, 2)
	check(play._comfy.text == "1 of 1 comfy", "ns-1 solved reads 1 of 1 comfy (got %s)" % play._comfy.text)
	main.close_dialog()

	# a tap on a critter shows its card even while a status message is up
	main.play_level("ns-1", false)
	play.show_tip = false
	play.render()
	check(play.ibox_shows == "text", "ns-1 opens with a message")
	play.tap(0, 3)
	check(play.ibox_shows == "card", "tapping sleeping Biscuit shows its card")

	# a day animal in the tray at night shows it will sleep, not its daytime needs
	var tray: String = chip_texts(main, "T", "night")
	check(tray.contains("Asleep") and not tray.contains("Sun"), "Biscuit in the tray at night reads Asleep (got %s)" % tray)
	var day: String = chip_texts(main, "T", "day")
	check(not day.contains("Asleep"), "Biscuit in the tray by day shows its needs (got %s)" % day)

	# with delayed faces, a sleeper's card still says it's asleep
	store.data["faces"] = "delayed"
	main.play_level("ns-2", false)
	play.show_tip = false
	play.tap(1, 0)
	var card: String = texts(play._ibox_body)
	check(card.contains("Asleep") and not card.contains("Fill the eight"), "delayed faces: sleeping Biscuit's card on Night pond reads Asleep (got %s)" % card)
	store.data["faces"] = "live"

	# every care card names a source for its diet line, and prey cite the hunters' sources too
	main.show_care("G")
	var ember: String = texts(main.overlay)
	check(ember.contains("Diet source") and ember.contains("RVC factsheet, leopard gecko"), "Ember's card cites a diet source")
	main.show_care("X")
	var pip: String = texts(main.overlay)
	check(pip.contains("Keep it away from") and pip.contains("Smithsonian") and pip.contains("VCA"), "Pip's card cites the sources for who would eat it")
	main.close_dialog()

	# Specs the caiman: art for every mood, and a sourced, wild care card. Until his chapter is in the
	# game he isn't listed, so the test adds him for these checks and takes him out again.
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/critters.json"))
	var had_j: bool = store.roster.has("J")
	if not had_j:
		store.roster["J"] = raw["J"]
		store.roster["J"]["world"] = int(raw["J"]["world"])
		store.roster["J"]["tiles"] = int(raw["J"]["tiles"])
	var art = root.get_node("Art")
	for m in ["happy", "wait", "sad", "sleep"]:
		check(art.has("J_" + m), "Specs has a %s picture" % m)
	main.show_care("J")
	var specs: String = texts(main.overlay)
	check(specs.contains("Spectacled caiman") and specs.contains("Animal Diversity Web") and specs.contains("A wild animal, not a pet") and specs.contains("Big"),
		"Specs's care card: animal, source, wild note and size")
	main.show_care("M")
	check(texts(main.overlay).contains("Specs"), "Dot's card says to keep it away from Specs")
	main.close_dialog()

	# Specs on the play screen: placing, turning, erasing, undo, labels, saving and hints
	var tests: Array = [
		{"id": "t-caiman", "world": 13, "name": "Test caiman", "mode": "move", "wild": true, "rows": ["#WP.", "....", ".RWW"], "tokens": "J",
			"solution": ["#WP.", "J1...", "J1RWW"], "hints": [[1, 0, 1, "Only spot."]], "nudge": "Look left.", "critters": "J"},
		{"id": "t-caiman2", "world": 13, "name": "Two caimans", "mode": "move", "wild": true, "rows": ["....", "....", "...."], "tokens": "JJ",
			"solution": ["....", "....", "...."], "hints": [], "nudge": "", "critters": "J"},
		{"id": "t-frogs", "world": 13, "name": "Two frogs", "mode": "move", "wild": true, "rows": ["....", "....", "...."], "tokens": "MM",
			"solution": ["....", "....", "...."], "hints": [], "nudge": "", "critters": "M"},
		{"id": "t-caiman3", "world": 13, "name": "Pinned caiman", "wild": true, "rows": ["J1J1.", "..."], "tokens": "RRRW",
			"solution": ["J1J1R", "RRW"], "hints": [], "nudge": "", "critters": "J"},
	]
	for t in tests:
		store.levels.append(t)
		store.by_id[t["id"]] = t
	main.play_level("t-caiman", false)
	play.sel = "J"
	play.tap(1, 0)
	check(play.g[1][0] == "J1" and play.g[1][1] == "J1" and caiman_tiles(play) == 2, "a caiman goes in lying across (got %s)" % [play.rows_of()])
	play.tap(1, 0)
	check(play.g[1][0] == "J1" and play.g[2][0] == "J1" and play.g[1][1] == ".", "tapping its head again turns it up and down (got %s)" % [play.rows_of()])
	play.tap(1, 0)
	check(play.g[1][1] == "J1" and play.g[2][0] == ".", "and back across (got %s)" % [play.rows_of()])
	play.do_reset()
	play.tap(1, 1)
	var held: Array = play.rows_of()
	play.tap(1, 1)
	check(play.rows_of() == held and caiman_tiles(play) == 2, "a caiman with no room to turn stays as it is (got %s)" % [play.rows_of()])
	play.do_reset()
	play.tap(0, 3)
	check(play.g[0][3] == "J1" and play.g[1][3] == "J1", "at the right edge it goes in up and down (got %s)" % [play.rows_of()])
	play.sel = "erase"
	play.tap(1, 3)
	check(caiman_tiles(play) == 0, "Erase on its tail takes the whole caiman away (got %s)" % [play.rows_of()])
	play.sel = "J"
	play.tap(1, 0)
	play.do_undo()
	check(caiman_tiles(play) == 0, "Undo takes the whole caiman back (got %s)" % [play.rows_of()])
	play.tap(1, 0)
	play.do_reset()
	check(caiman_tiles(play) == 0, "Restart takes the whole caiman away (got %s)" % [play.rows_of()])
	play.tap(1, 1)
	main.play_level("t-caiman", true)
	check(play.g[1][1] == "J1" and play.g[1][2] == "J1", "leaving and coming back keeps the caiman (got %s)" % [play.rows_of()])
	for i in 4:
		play.do_hint()
	check(play.solved_now() and caiman_tiles(play) == 2 and play.g[1][0] == "J1" and play.g[2][0] == "J1",
		"Hint takes a misplaced caiman back and puts it right (got %s)" % [play.rows_of()])
	check(play._comfy.text == "1 of 1 comfy", "a solved caiman counts once (got %s)" % play._comfy.text)
	main.close_dialog()

	main.play_level("t-caiman2", false)
	play.sel = "J"
	play.tap(0, 0)
	play.tap(2, 0)
	play.tap(1, 2)
	check(caiman_tiles(play) == 4, "no third caiman from a tray of two (got %s)" % [play.rows_of()])
	play.sel = "erase"
	play.tap(0, 1)
	play.sel = "J"
	play.tap(0, 2)
	var labels := {}
	for line in play.g:
		for t in line:
			if String(t).begins_with("J"):
				labels[t] = int(labels.get(t, 0)) + 1
	check(labels == {"J1": 2, "J2": 2} and play.g[0][2] == "J1", "a new caiman takes the lowest free number (got %s)" % [play.rows_of()])

	main.play_level("t-caiman3", false)
	play.tap(0, 1)
	check(play.sel_crit == Vector2i(0, 0), "tapping a pinned caiman's tail picks the caiman (got %s)" % [play.sel_crit])
	play.sel = "R"
	play.tap(1, 0)
	check(play.supply().get("R", 0) == 2, "pieces still count one per tile (got %s)" % [play.supply()])

	# the tray button keeps a picture's shape: Specs is twice as wide as tall, not squashed square
	main.play_level("rb-1", false)
	var tray_j = play._piece_buttons["J"]
	var tr: Rect2 = tray_j.tex_rect(root.get_node("Art").critter("J", "wait", 128), Rect2(0, 0, 90, 90))
	check(is_equal_approx(tr.size.x, tr.size.y * 2.0), "the tray shows Specs at his own shape (got %s)" % [tr.size])
	var tr_r: Rect2 = tray_j.tex_rect(root.get_node("Art").piece("R", 128), Rect2(0, 0, 90, 90))
	check(is_equal_approx(tr_r.size.x, 46.0) and is_equal_approx(tr_r.size.y, 46.0), "a square picture stays 46 by 46 (got %s)" % [tr_r.size])

	# erasing one frog leaves another frog picked
	main.play_level("t-frogs", false)
	play.sel = "M"
	play.tap(0, 0)
	play.tap(0, 3)
	play.sel = "erase"
	play.tap(0, 0)
	check(play.sel_crit == Vector2i(0, 3), "erasing one frog keeps the other one picked (got %s)" % [play.sel_crit])

	# out in the wild: Specs basks on the river bank, not in the frog's burrow
	var wild_card: Control = main._wild_card({"A": true, "M": true, "J": true}, "day")
	var wt := texts(wild_card)
	check(wt.contains("river") and not wt.contains("and Specs"), "the wild card keeps Specs out of the burrow (got %s)" % wt)
	wild_card.free()

	for t in tests:
		store.levels.erase(t)
		store.by_id.erase(t["id"])
	if not had_j:
		store.roster.erase("J")

	# Restart brings the nudge back
	main.play_level("sol-1", false)
	play.do_hint()
	play.do_hint()
	play.do_reset()
	var before: Array = play.rows_of()
	play.do_hint()
	check(play.rows_of() == before and play.hint_text == play.lv["nudge"], "first Hint after Restart is the nudge")

	await _endless(store, main, play)

	if kept != "":
		var f := FileAccess.open(store.SAVE_PATH, FileAccess.WRITE)
		f.store_string(kept)
		f.close()
	else:
		DirAccess.remove_absolute(store.SAVE_PATH)
	print("%d failed" % fails)
	root.get_node("Sfx").quit_quietly(1 if fails > 0 else 0)
