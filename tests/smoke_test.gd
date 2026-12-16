# Opens the real game, solves every level with the Hint button, and visits every screen and dialog.
# Run from the project folder:  godot --headless -s res://tests/smoke_test.gd
extends SceneTree


func _initialize() -> void:
    _run.call_deferred()


func _run() -> void:
    await process_frame
    var store = root.get_node("Store")
    # keep the player's own progress safe while the test plays
    var kept := FileAccess.get_file_as_string(store.SAVE_PATH) if FileAccess.file_exists(store.SAVE_PATH) else ""
    store.data = store.blank()
    store.data["seen_help"] = true
    var main = load("res://main.tscn").instantiate()
    root.add_child(main)
    await process_frame
    await process_frame
    var fails := 0
    for l in store.levels:
        var id: String = l["id"]
        main.play_level(id, false)
        await process_frame
        var taps := 0
        while not store.is_solved_id(id) and taps < 80:
            main.play.do_hint()
            taps += 1
        if store.is_solved_id(id):
            print("ok    ", id, " solved with ", taps, " hints")
        else:
            fails += 1
            print("FAIL  ", id, " not solved after ", taps, " hints")
        await process_frame
        main.close_dialog()
    for s in ["title", "levels", "room", "critters", "play"]:
        main.show_screen(s)
        await process_frame
        print("ok    screen ", s)
    main.show_help()
    await process_frame
    main.show_settings()
    await process_frame
    for k in store.roster.keys():
        main.show_care(k)
        await process_frame
    main.close_dialog()
    print("ok    dialogs")
    # a tap on every tile of the first level, with every piece, must not break anything
    main.play_level(store.levels[0]["id"], false)
    for k in ["R", "W", "erase"]:
        main.play.sel = k
        for r in main.play.g.size():
            for c in main.play.g[0].size():
                main.play.tap(r, c)
    main.play.do_undo()
    main.play.do_reset()
    print("ok    taps, undo and restart")
    print("%d levels played, %d failed" % [store.levels.size(), fails])
    if kept != "":
        var f := FileAccess.open(store.SAVE_PATH, FileAccess.WRITE)
        f.store_string(kept)
        f.close()
    else:
        DirAccess.remove_absolute(store.SAVE_PATH)
    root.get_node("Sfx").quit_quietly(1 if fails > 0 else 0)
