# Plays every level, screen and dialog several times over and checks that nothing piles up:
# after the first round fills the caches, later rounds must not leave more objects behind.
# Run from the project folder:  godot --headless -s res://tests/leak_test.gd
extends SceneTree

const ROUNDS := 5
# Nodes and resources must not grow at all. The object count drifts by one or two between rounds
# (Godot's own short-lived helpers), while a real leak adds hundreds a round, so allow a little.
const OBJECT_SLACK := 3
const COUNTERS := {
    "objects": Performance.OBJECT_COUNT,
    "nodes": Performance.OBJECT_NODE_COUNT,
    "orphan nodes": Performance.OBJECT_ORPHAN_NODE_COUNT,
    "resources": Performance.OBJECT_RESOURCE_COUNT,
}


func _initialize() -> void:
    _run.call_deferred()


func _settle() -> void:
    # queue_free() only frees at the end of a frame, and dialogs fade out over a few
    for i in 90:
        await process_frame
    # a sound that happens to be playing is one more object, so count in silence
    root.get_node("Sfx").stop_all()
    await process_frame


func _count() -> Dictionary:
    var out := {}
    for k in COUNTERS:
        out[k] = int(Performance.get_monitor(COUNTERS[k]))
    return out


func _round(main, store) -> void:
    store.data = store.blank()
    store.data["seen_help"] = true
    for l in store.levels:
        var id: String = l["id"]
        main.play_level(id, false)
        await process_frame
        var taps := 0
        while not store.is_solved_id(id) and taps < 80:
            main.play.do_hint()
            taps += 1
        main.play.do_undo()
        main.play.do_reset()
        await process_frame
        main.close_dialog()
    for s in ["title", "levels", "room", "critters", "play"]:
        main.show_screen(s)
        await process_frame
    main.show_help()
    await process_frame
    main.show_settings()
    await process_frame
    for k in store.roster.keys():
        main.show_care(k)
        await process_frame
    main.show_win(store.levels[0])
    await process_frame
    main.close_dialog()
    for sz in [Vector2i(700, 1000), Vector2i(1280, 720), Vector2i(1152, 648)]:
        root.size = sz
        await process_frame


func _run() -> void:
    await process_frame
    var store = root.get_node("Store")
    var kept := FileAccess.get_file_as_string(store.SAVE_PATH) if FileAccess.file_exists(store.SAVE_PATH) else ""
    var main = load("res://main.tscn").instantiate()
    root.add_child(main)
    await process_frame
    var seen: Array = []
    for i in ROUNDS:
        await _round(main, store)
        await _settle()
        var c := _count()
        seen.append(c)
        print("round %d  %s" % [i + 1, c])
    # round 1 warms the picture and sound caches, so compare round 2 with the last round
    var fails := 0
    for k in COUNTERS:
        var grew: int = seen[ROUNDS - 1][k] - seen[1][k]
        if grew > (OBJECT_SLACK if k == "objects" else 0):
            fails += 1
            print("FAIL  %s grew by %d between round 2 and round %d" % [k, grew, ROUNDS])
        else:
            print("ok    %s steady" % k)
    if seen[ROUNDS - 1]["orphan nodes"] > 0:
        fails += 1
        print("FAIL  %d nodes left outside the tree" % seen[ROUNDS - 1]["orphan nodes"])
    main.queue_free()
    await _settle()
    if kept != "":
        var f := FileAccess.open(store.SAVE_PATH, FileAccess.WRITE)
        f.store_string(kept)
        f.close()
    else:
        DirAccess.remove_absolute(store.SAVE_PATH)
    print("%d failed" % fails)
    root.get_node("Sfx").quit_quietly(1 if fails > 0 else 0)
