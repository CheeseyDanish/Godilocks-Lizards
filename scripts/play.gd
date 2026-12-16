# The play screen: top bar, critter strip, board, tip or needs card, actions and the piece tray.
# Game logic follows web/src/app.js so both versions play the same.
extends VBoxContainer

const Rules = preload("res://scripts/rules.gd")
const Texts = preload("res://scripts/texts.gd")
const Board = preload("res://scripts/board.gd")
const PieceButton = preload("res://scripts/piece_button.gd")

var main   # main.gd, for dialogs and screen changes

var lv: Dictionary = {}
var g: Array = []
var base: Array = []    # the level's starting tiles
var sol_g: Array = []   # the level's answer, as tiles
var undo_stack: Array = []
var sel := "R"
var sel_crit = null
var hinted := {}
var prev_happy := {}
var show_tip := false
var hint_text := ""
var nudged := false
var picked := false          # the player tapped a critter: show its card over any status message
var ibox_shows := ""         # "card" or "text": what the box under the board shows (for tests)

var board: Board
var _sub: Label
var _name: Label
var _roster: HBoxContainer
var _comfy: Label
var _ibox: PanelContainer
var _ibox_body: HBoxContainer
var _pieces: HBoxContainer
var _undo: Button
var _undo_box: Control
var _piece_buttons := {}


func _ready() -> void:
    add_theme_constant_override("separation", 6)
    # top bar
    var top_m := MarginContainer.new()
    _margins(top_m, 14, 10, 14, 2)
    add_child(top_m)
    var top := HBoxContainer.new()
    top.add_theme_constant_override("separation", 10)
    top_m.add_child(top)
    var back := Art.round_button("ui_back")
    back.pressed.connect(func() -> void: main.show_screen("levels"))
    top.add_child(back)
    var ttl := VBoxContainer.new()
    ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    ttl.add_theme_constant_override("separation", 0)
    top.add_child(ttl)
    _sub = Art.bold("", 12, Color("#cfe3c0"))
    _sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    _sub.clip_text = true
    ttl.add_child(_sub)
    _name = Art.label("", 24, Art.CREAM, true)
    _name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    _name.clip_text = true
    ttl.add_child(_name)
    var help := Art.round_button("ui_help")
    help.pressed.connect(func() -> void: main.show_help())
    top.add_child(help)

    # critter strip
    var strip_m := MarginContainer.new()
    _margins(strip_m, 14, 0, 14, 0)
    add_child(strip_m)
    var strip := HBoxContainer.new()
    strip_m.add_child(strip)
    var sc := ScrollContainer.new()
    sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    sc.custom_minimum_size = Vector2(0, 64)
    strip.add_child(sc)
    _roster = HBoxContainer.new()
    _roster.add_theme_constant_override("separation", 8)
    sc.add_child(_roster)
    var comfy_p := Art.panel(Art.box(Art.SOFT, 99, 0, Color.TRANSPARENT, 7))
    comfy_p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    strip.add_child(comfy_p)
    _comfy = Art.bold("", 14)
    comfy_p.add_child(_comfy)

    # board
    board = Board.new()
    board.custom_minimum_size = Vector2(0, 160)
    board.tile_tapped.connect(tap)
    add_child(board)

    # tip or needs card
    var ib_m := MarginContainer.new()
    _margins(ib_m, 14, 0, 14, 0)
    add_child(ib_m)
    var ibs := Art.box(Art.CREAM, 20)
    ibs.content_margin_left = 12
    ibs.content_margin_right = 12
    ibs.content_margin_top = 8
    ibs.content_margin_bottom = 8
    _ibox = Art.panel(ibs)
    _ibox.custom_minimum_size = Vector2(0, 78)
    ib_m.add_child(_ibox)
    _ibox_body = HBoxContainer.new()
    _ibox_body.add_theme_constant_override("separation", 10)
    _ibox.add_child(_ibox_body)

    # undo, restart, hint
    var acts := HBoxContainer.new()
    acts.alignment = BoxContainer.ALIGNMENT_CENTER
    acts.add_theme_constant_override("separation", 40)
    add_child(acts)
    var u := _act("ui_undo", "Undo", do_undo)
    _undo = u[0]
    _undo_box = u[1]
    acts.add_child(_undo_box)
    acts.add_child(_act("ui_reset", "Restart", do_reset)[1])
    var h := _act("ui_bulb", "Hint", do_hint)
    acts.add_child(h[1])

    # piece tray
    var pm := MarginContainer.new()
    _margins(pm, 12, 2, 12, 14)
    add_child(pm)
    _pieces = HBoxContainer.new()
    _pieces.alignment = BoxContainer.ALIGNMENT_CENTER
    _pieces.add_theme_constant_override("separation", 8)
    _pieces.custom_minimum_size = Vector2(0, 92)
    pm.add_child(_pieces)


func _margins(m: MarginContainer, l: int, t: int, r: int, b: int) -> void:
    m.add_theme_constant_override("margin_left", l)
    m.add_theme_constant_override("margin_top", t)
    m.add_theme_constant_override("margin_right", r)
    m.add_theme_constant_override("margin_bottom", b)


func _act(icon_key: String, text: String, cb: Callable) -> Array:
    var v := VBoxContainer.new()
    v.add_theme_constant_override("separation", 4)
    var b := Art.round_button(icon_key, 52, Art.INK if icon_key != "ui_bulb" else Color.WHITE)
    b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    b.pressed.connect(cb)
    v.add_child(b)
    var l := Art.bold(text, 12)
    l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    v.add_child(l)
    return [b, v]


# ---------- state helpers ----------

func H() -> int:
    return g.size()


func W() -> int:
    return g[0].size()


func rows_of() -> Array:
    return Rules.rows_from_grid(g)


func time() -> String:
    return String(lv.get("time", "day"))


func is_move() -> bool:
    return lv.get("mode", "") == "move"


# Mixed puzzles: critters and pieces share the tray, and every open tile gets filled.
func is_mixed() -> bool:
    return lv.get("mode", "") == "mixed"


func base_at(r: int, c: int) -> String:
    return base[r][c]


# The animal (or piece) kind on a tile: "J" for a caiman's "J1" tiles.
func kind_at(r: int, c: int) -> String:
    return Rules.kind(g[r][c])


# True for a tile of an animal that covers more than one tile.
func is_big(t: String) -> bool:
    return Store.roster.has(Rules.kind(t)) and Rules.tiles_of(Rules.kind(t), Store.roster) > 1


func body(r: int, c: int) -> Array:
    return Rules.body(g, r, c, Store.roster)


# Clear a tile; a big animal goes as a whole.
func clear_at(r: int, c: int) -> void:
    for q in body(r, c):
        g[q.x][q.y] = "."
        hinted.erase(_key(q.x, q.y))


func supply() -> Dictionary:
    var s := {}
    var toks: String = lv["tokens"]
    for i in toks.length():
        s[toks[i]] = int(s.get(toks[i], 0)) + 1
    var seen := {}
    for r in H():
        for c in W():
            var t: String = g[r][c]
            if base_at(r, c) == "." and t != "." and not seen.has(t):
                if is_big(t):
                    seen[t] = true
                var k := Rules.kind(t)
                s[k] = int(s.get(k, 0)) - 1
    return s


func _rank(k: String) -> int:
    var i := "RPW".find(k)
    return i if i >= 0 else 9


func kinds() -> Array:
    var seen := {}
    var out: Array = []
    var toks: String = lv["tokens"]
    for i in toks.length():
        if not seen.has(toks[i]):
            seen[toks[i]] = true
            out.append(toks[i])
    var tmp: Array = []
    for i in out.size():
        tmp.append([_rank(out[i]), i, out[i]])
    tmp.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
    var res: Array = []
    for t in tmp:
        res.append(t[2])
    return res


func critters() -> Array:
    return Rules.critter_cells(g, Store.roster)


func stat(r: int, c: int) -> Dictionary:
    var st := Rules.status(g, r, c, Store.roster, time())
    if is_move():
        st["complete"] = true
    return st


func solved_now() -> bool:
    if is_move():
        return Rules.solved_move(g, Store.roster, lv["tokens"], time(), Rules.critter_cells(Rules.grid_from_rows(lv["rows"]), Store.roster).size())
    return Rules.is_solved(g, Store.roster, time())


# "happy", "sad", "wait" (delayed faces), or "sleep" for a sleeper that's safe
func mood(r: int, c: int) -> String:
    var st := stat(r, c)
    if st["asleep"] and st["ok"]:
        return "sleep"
    if Store.data["faces"] == "delayed" and not st["complete"]:
        return "wait"
    return "happy" if st["ok"] else "sad"


func problem(r: int, c: int) -> String:
    var st := stat(r, c)
    var crit: Dictionary = Store.roster[kind_at(r, c)]
    if not st["safe_ok"]:
        return "icon_danger"
    if not st["heat_ok"]:
        return "heat_" + st["heat"]
    if not st["light_ok"]:
        return "light_" + st["light"]
    if not st["soak_ok"]:
        return "icon_soak"
    if not st["social_ok"]:
        # crowded by the wrong company, or missing the company it needs
        var must: String = crit.get("must", "")
        if must != "":
            for p in Rules.nb8(H(), W(), r, c):
                if must.contains(g[p.x][p.y]):
                    return "icon_solo"
            return "icon_group"
        return "icon_solo"
    return ""


func comfy(m: String) -> bool:
    return m == "happy" or m == "sleep"


func _key(r: int, c: int) -> String:
    return str(r) + "," + str(c)


func _happy_set() -> Dictionary:
    var s := {}
    for p in critters():
        if comfy(mood(p.x, p.y)):
            s[_key(p.x, p.y)] = true
    return s


# ---------- flow ----------

func start_level(id: String, keep: bool = true) -> void:
    lv = Store.by_id.get(id, Store.levels[0])
    if not lv.get("endless", false):
        Store.data["cur"] = lv["id"]
    base = Rules.grid_from_rows(lv["rows"])
    sol_g = Rules.grid_from_rows(lv["solution"]) if lv.has("solution") else []
    var saved = Store.data["boards"].get(lv["id"], null) if keep else null
    var src: Array = saved if saved is Array and saved.size() == lv["rows"].size() else lv["rows"]
    g = Rules.grid_from_rows(src)
    undo_stack = []
    hinted = {}
    hint_text = ""
    nudged = false
    picked = false
    Sfx.reset_streak()
    show_tip = String(lv.get("tip", "")) != ""
    var ks := kinds()
    sel = ks[0]
    for k in ks:
        if "RPW".contains(k):
            sel = k
            break
    sel_crit = null
    for r in H():
        for c in W():
            if sel_crit == null and Store.roster.has(Rules.kind(base_at(r, c))):
                sel_crit = Vector2i(r, c)
    prev_happy = _happy_set()
    Store.persist()
    render()


func tap(r: int, c: int) -> void:
    var b := base_at(r, c)
    if b != ".":
        if Store.roster.has(Rules.kind(b)):
            sel_crit = body(r, c)[0]
            show_tip = false
            hint_text = ""
            picked = true
            render()
        return
    var cur: String = g[r][c]
    var cur_k := Rules.kind(cur)
    if is_mixed() and Store.roster.has(cur_k) and not Store.roster.has(sel) and sel != "erase":
        # with a piece picked, tapping a critter you moved in shows how it feels instead of covering it
        sel_crit = Vector2i(r, c)
        show_tip = false
        hint_text = ""
        picked = true
        render()
        return
    var before := rows_of()
    var h_before := hinted.duplicate()
    var placed = null
    if sel == "erase" or (cur_k == sel and not (is_big(cur) and body(r, c)[0] == Vector2i(r, c))):
        # erase, or tap a piece (or a big animal's tail) of the selected kind: it comes off
        if cur == ".":
            return
        clear_at(r, c)
    elif cur_k == sel:
        # a big animal's head: turn it, if the tile it would turn onto is open
        if not _turn(r, c):
            if _piece_buttons.has(sel):
                _piece_buttons[sel].shake()
            return
        placed = Vector2i(r, c)
    elif int(supply().get(sel, 0)) > 0:
        if cur != ".":
            clear_at(r, c)
        var ways := Rules.placements(g, sel, r, c, Store.roster)
        if ways.is_empty():
            g = Rules.grid_from_rows(before)
            hinted = h_before
            if _piece_buttons.has(sel):
                _piece_buttons[sel].shake()
            return
        Rules.put(g, ways[0], sel, Store.roster)
        placed = Vector2i(r, c)
    else:
        if _piece_buttons.has(sel):
            _piece_buttons[sel].shake()
        return
    undo_stack.append({"g": before, "h": h_before})
    picked = false
    hinted.erase(_key(r, c))
    hint_text = ""
    show_tip = false
    if placed != null and Store.roster.has(sel):
        sel_crit = placed
    elif sel_crit != null and Store.roster.has(cur_k) and (body_has(before, cur, sel_crit) if is_big(cur) else sel_crit == Vector2i(r, c)):
        # the picked animal was the one taken off (one-tile animals of a kind share a letter, so go by tile)
        sel_crit = null
    if is_move() and sel == "erase" and Store.roster.has(cur_k):
        sel = cur_k
    Sfx.tap()
    after(Vector2i(r, c))


# Was cell p part of tile label t on the board as it was (rows)?
func body_has(rows: Array, t: String, p: Vector2i) -> bool:
    var old := Rules.grid_from_rows(rows)
    return p.x < old.size() and p.y < old[p.x].size() and old[p.x][p.y] == t


# Turn the big animal whose head is on (r, c) between lying across and up and down.
# Returns false (and changes nothing) when the tile it would turn onto isn't open.
func _turn(r: int, c: int) -> bool:
    var cells := body(r, c)
    var across: bool = cells[1].x == cells[0].x
    var d := Vector2i(1, 0) if across else Vector2i(0, 1)
    var t: String = g[r][c]
    var want: Array = []
    for i in cells.size():
        var q: Vector2i = Vector2i(r, c) + d * i
        if q.x >= H() or q.y >= W() or (g[q.x][q.y] != "." and g[q.x][q.y] != t):
            return false
        want.append(q)
    for q in cells:
        g[q.x][q.y] = "."
        hinted.erase(_key(q.x, q.y))
    for q in want:
        g[q.x][q.y] = t
    return true


func after(pop = null) -> void:
    # a finished endless puzzle left on screen isn't the one in progress: don't save over it
    if not lv.get("endless", false) or Store.by_id.get("endless") == lv:
        Store.data["boards"][lv["id"]] = rows_of()
    Store.persist()
    var now := _happy_set()
    var fresh: Array = []
    for k in now.keys():
        if not prev_happy.has(k):
            fresh.append(k)
    prev_happy = now
    render(pop, fresh)
    if solved_now():
        win()
    elif not fresh.is_empty():
        Sfx.happy()


func do_undo() -> void:
    if undo_stack.is_empty():
        return
    var u: Dictionary = undo_stack.pop_back()
    g = Rules.grid_from_rows(u["g"])
    hinted = u["h"]
    picked = false
    after()


func do_reset() -> void:
    if lv["rows"] == rows_of():
        return
    undo_stack.append({"g": rows_of(), "h": hinted.duplicate()})
    g = Rules.grid_from_rows(lv["rows"])
    hinted = {}
    nudged = false
    picked = false
    after()


func do_hint() -> void:
    if solved_now():
        return
    # the first tap gives a nudge in words and places nothing
    if not nudged and String(lv.get("nudge", "")) != "":
        nudged = true
        show_tip = false
        hint_text = lv["nudge"]
        render()
        return
    var next = null
    for h in lv["hints"]:
        if not Rules.same_at(g, sol_g, h[0], h[1], Store.roster):
            next = h
            break
    if next == null:
        return
    var r: int = next[0]
    var c: int = next[1]
    var v := Rules.kind(sol_g[r][c])
    var cells := Rules.body(sol_g, r, c, Store.roster)
    hint_text = next[3]
    picked = false
    undo_stack.append({"g": rows_of(), "h": hinted.duplicate()})
    # clear the tiles it goes on (a big animal in the way goes as a whole)
    for q in cells:
        if g[q.x][q.y] != ".":
            clear_at(q.x, q.y)
    if int(supply().get(v, 0)) <= 0:
        # take that piece back from a tile where it doesn't belong
        var wrong: Array = []
        for p in _placed_of(v):
            if not Rules.same_at(g, sol_g, p.x, p.y, Store.roster):
                wrong.append(p)
        var pick = null
        for p in wrong:
            if not hinted.has(_key(p.x, p.y)):
                pick = p
                break
        if pick == null and not wrong.is_empty():
            pick = wrong[0]
        if pick != null:
            clear_at(pick.x, pick.y)
    Rules.put(g, cells, v, Store.roster)
    hinted[_key(r, c)] = true
    Store.data["hints_used"] = int(Store.data.get("hints_used", 0)) + 1
    lv["_hints"] = int(lv.get("_hints", 0)) + 1
    after(Vector2i(r, c))


# The placed (not given) pieces or animals of kind k: one cell per animal, every tile for a piece.
func _placed_of(k: String) -> Array:
    var out: Array = []
    var seen := {}
    for a in H():
        for b in W():
            var t: String = g[a][b]
            if base_at(a, b) == "." and Rules.kind(t) == k and not seen.has(t):
                if is_big(t):
                    seen[t] = true
                out.append(Vector2i(a, b))
    return out


func win() -> void:
    hint_text = ""
    board.pulse()
    main.show_win(lv)


# ---------- drawing the screen ----------

func render(pop = null, fresh: Array = []) -> void:
    if lv.is_empty():
        return
    _name.text = lv["name"]
    var when: String = {"dusk": " · dusk", "night": " · night"}.get(time(), "")
    if lv.get("endless", false):
        _sub.text = ("Endless · %s · %s%s" % [lv["name"], Store.endless_steps[int(lv["step"])]["name"], when]).to_upper()
    else:
        var wl := Store.world_levels(lv["world"])
        var idx := wl.find(lv) + 1
        _sub.text = ("%s · %d of %d%s%s" % [Store.worlds[lv["world"]], idx, wl.size(), when, " · solved" if Store.is_solved_id(lv["id"]) else ""]).to_upper()

    if sel_crit != null and not Store.roster.has(kind_at(sel_crit.x, sel_crit.y)):
        sel_crit = null
    elif sel_crit != null:
        sel_crit = body(sel_crit.x, sel_crit.y)[0]
    var moods := {}
    var badges := {}
    for p in critters():
        var key := _key(p.x, p.y)
        var m := mood(p.x, p.y)
        moods[key] = m
        if m == "sad" and (Store.data["faces"] == "live" or stat(p.x, p.y)["complete"]):
            badges[key] = problem(p.x, p.y)
    board.show_state({"g": g, "base": base, "is_move": is_move(), "wild": lv.get("wild", false), "time": time(), "hinted": hinted, "sel_crit": sel_crit,
        "moods": moods, "badges": badges, "pop": pop, "fresh": fresh})

    # where the level stands: solved, everyone comfy with pieces left, or a full board that isn't right yet
    var s := supply()
    var cs := critters()
    var ok_n := 0
    var placed_ok := 0
    for p in cs:
        if comfy(moods[_key(p.x, p.y)]):
            ok_n += 1
            if base_at(p.x, p.y) == ".":
                placed_ok += 1
    var left := 0
    for k in s.keys():
        left += max(0, int(s[k]))
    var done := solved_now()
    var state := ""
    if done:
        state = "solved"
    elif left > 0 and ok_n == cs.size() and Store.data["faces"] == "live":
        state = "left"
    elif left == 0:
        state = "full"
    _render_pieces(s, done, state)
    _render_ibox(state, left, cs.size(), ok_n)
    var tokens_n: int = String(lv["tokens"]).length()
    if is_move():
        _comfy.text = "%d of %d comfy" % [placed_ok, tokens_n]
    elif is_mixed():
        var want := 0
        for i in tokens_n:
            if Store.roster.has(String(lv["tokens"])[i]):
                want += 1
        _comfy.text = "%d of %d comfy" % [ok_n, want]
    elif state == "left":
        _comfy.text = "All comfy · %d left" % left
    else:
        _comfy.text = "%d of %d comfy" % [ok_n, cs.size()]
    _undo.disabled = undo_stack.is_empty()
    _undo_box.modulate.a = 0.45 if undo_stack.is_empty() else 1.0
    _render_roster(moods)


func _clear(n: Node) -> void:
    for ch in n.get_children():
        n.remove_child(ch)
        ch.queue_free()


func _render_pieces(s: Dictionary, done: bool, state: String) -> void:
    _clear(_pieces)
    _piece_buttons = {}
    if done:
        var endless: bool = lv.get("endless", false)
        var nx = null if endless else Store.next_of(lv)
        var b := Art.big_button("Next puzzle" if endless else "Next level" if nx != null else "Back to the map", Art.GO, Art.GO2)
        b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
        b.pressed.connect(func() -> void:
            if endless:
                main.play_endless()
            elif nx != null:
                main.play_level(nx["id"], false)
            else:
                main.show_screen("levels"))
        _pieces.add_child(b)
        return
    for k in kinds():
        var pb := PieceButton.new()
        var is_crit: bool = Store.roster.has(k)
        var nm: String = Store.roster[k]["name"] if is_crit else Texts.PIECE_NAME[k]
        pb.setup(k, Art.critter(k, "wait", 128) if is_crit else Art.piece(k, 128), Texts.cap(nm), int(s.get(k, 0)))
        pb.selected = sel == k
        pb.nudge = state == "left" and int(s.get(k, 0)) > 0
        pb.tapped.connect(_pick)
        _pieces.add_child(pb)
        _piece_buttons[k] = pb
    var er := PieceButton.new()
    er.setup("erase", Art.icon("icon_erase", 128), "Clear", -1)
    er.selected = sel == "erase"
    er.tapped.connect(_pick)
    _pieces.add_child(er)


func _pick(k: String) -> void:
    sel = k
    if (is_move() or is_mixed()) and Store.roster.has(sel):
        sel_crit = null
        show_tip = false
        hint_text = ""
    render()


func _render_ibox(state: String, left: int, crit_n: int, ok_n: int) -> void:
    _clear(_ibox_body)
    var bad := crit_n - ok_n
    var msg := ""
    if state == "solved":
        msg = "<b>Solved!</b> Everyone’s comfy here."
    elif state == "left" and is_move():
        if crit_n > 0:
            msg = "<b>Everyone so far is comfy, and %d critter%s a home.</b> Pick %s below." % [left, " still needs" if left == 1 else "s still need", "it" if left == 1 else "one"]
    elif state == "left" and is_mixed():
        if crit_n > 0:
            msg = "<b>Everyone’s comfy, but %d thing%s still in the tray.</b> Every critter and piece goes on the board, so find spots that keep them all comfy." % [left, " is" if left == 1 else "s are"]
    elif state == "left":
        msg = "<b>Everyone’s comfy, but %d piece%s still in the tray.</b> Every piece has to go on the board, so find spots that keep them comfy." % [left, " is" if left == 1 else "s are"]
    elif state == "full" and is_move():
        msg = "<b>Everyone’s moved in, but %d critter%s comfy yet.</b> Tap one to see what it needs." % [bad, " isn’t" if bad == 1 else "s aren’t"]
    elif state == "full":
        msg = "<b>The board is full, but %d critter%s comfy yet.</b> Tap one to see what it needs." % [bad, " isn’t" if bad == 1 else "s aren’t"]
    if picked and sel_crit != null and state != "solved":
        msg = ""
    var tray_info := (is_move() or is_mixed()) and sel_crit == null and Store.roster.has(sel)
    var tip_on := hint_text != "" or msg != "" or show_tip or (sel_crit == null and not tray_info)
    ibox_shows = "text" if tip_on else "card"
    if tip_on:
        var text := ""
        var ok_btn := ""
        if hint_text != "":
            text = "<b>Hint:</b> " + hint_text
            ok_btn = "OK"
        elif msg != "":
            text = msg
        elif show_tip:
            text = lv["tip"]
            ok_btn = "Got it"
        elif is_move():
            text = "Pick a critter below, then tap a spot to move it in. Tap a critter on the board to see how it feels."
        elif is_mixed():
            text = "Pick a critter or a piece below, then tap open tiles. Every tile gets filled, and each critter changes what its neighbours feel."
        else:
            text = "Pick a piece below, then tap open tiles. Tap a critter to see what it needs."
        var r := Art.rich(Art.bb(text), 15)
        r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
        _ibox_body.add_child(r)
        if ok_btn != "":
            var b := Art.soft_button(ok_btn, true)
            b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
            b.pressed.connect(func() -> void:
                show_tip = false
                hint_text = ""
                render())
            _ibox_body.add_child(b)
        return
    var k := ""
    var st = null
    if sel_crit != null:
        k = kind_at(sel_crit.x, sel_crit.y)
        st = stat(sel_crit.x, sel_crit.y)
    else:
        k = sel
    var crit: Dictionary = Store.roster[k]
    var face := Art.picture(Art.critter(k, mood(sel_crit.x, sel_crit.y) if sel_crit != null else "wait", 160), 56)
    face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    _ibox_body.add_child(face)
    var col := VBoxContainer.new()
    col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    col.add_theme_constant_override("separation", 4)
    _ibox_body.add_child(col)
    var head := HBoxContainer.new()
    head.add_theme_constant_override("separation", 6)
    col.add_child(head)
    head.add_child(Art.label(crit["name"], 18, Art.INK, true))
    var small := Art.bold(crit["animal"] if st != null else "wants", 13, Art.MUTED)
    small.size_flags_vertical = Control.SIZE_SHRINK_END
    head.add_child(small)
    if st != null and Store.data["faces"] == "delayed" and not st["complete"] and not st["asleep"]:
        col.add_child(Art.bold("Fill the eight tiles around it to see how it feels.", 13, Art.MUTED, true))
    else:
        col.add_child(main.need_chips(k, st, time()))
    var more := Art.round_button("ui_help", 40)
    more.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    more.pressed.connect(func() -> void: main.show_care(k))
    _ibox_body.add_child(more)


func _render_roster(moods: Dictionary) -> void:
    _clear(_roster)
    for p in critters():
        var key := _key(p.x, p.y)
        var k := kind_at(p.x, p.y)
        var m: String = moods[key]
        var on: bool = sel_crit != null and sel_crit == p
        var b := Button.new()
        b.custom_minimum_size = Vector2(56, 56)
        var border := Color("#ff8a6b")
        if comfy(m):
            border = Color("#7ed36d")
        elif m == "wait":
            border = Color(0.984, 0.945, 0.863, 0.5)
        var st := Art.ring(Art.CREAM if on else Art.SOFT, 28, border, 4 if on else 3)
        for sk in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
            b.add_theme_stylebox_override(sk, st)
        b.focus_mode = Control.FOCUS_NONE
        var face := Art.picture(Art.critter(k, m, 128), 50)
        face.set_anchors_preset(Control.PRESET_FULL_RECT)
        face.offset_left = 3
        face.offset_top = 3
        face.offset_right = -3
        face.offset_bottom = -3
        b.add_child(face)
        if comfy(m):
            var tick := Art.panel(Art.ring(Art.GOOD, 10, Color.WHITE, 2))
            tick.custom_minimum_size = Vector2(20, 20)
            tick.position = Vector2(40, -4)
            tick.size = Vector2(20, 20)
            tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
            var ti := Art.picture(Art.icon("ui_check", 48), 14)
            tick.add_child(ti)
            b.add_child(tick)
        var pos: Vector2i = p
        b.pressed.connect(func() -> void:
            sel_crit = pos
            show_tip = false
            hint_text = ""
            picked = true
            render())
        _roster.add_child(b)
