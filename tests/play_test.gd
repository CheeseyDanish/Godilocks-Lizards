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

	if kept != "":
		var f := FileAccess.open(store.SAVE_PATH, FileAccess.WRITE)
		f.store_string(kept)
		f.close()
	else:
		DirAccess.remove_absolute(store.SAVE_PATH)
	print("%d failed" % fails)
	root.get_node("Sfx").quit_quietly(1 if fails > 0 else 0)
