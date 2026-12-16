# Warm Spot: the app shell. Builds every screen in code (title, map, room, critters, play),
# the bottom tabs, and the bottom-sheet dialogs (help, settings, care cards, the win screen).
extends Control

const Rules = preload("res://scripts/rules.gd")
const Texts = preload("res://scripts/texts.gd")
const Play = preload("res://scripts/play.gd")

const MAX_W := 480.0

var app: Control
var screens := {}
var tabs: HBoxContainer
var tab_buttons := {}
var play: Play
var current := ""

var overlay: Control
var _adv_timer: Timer
var _adv_left := 0
var _adv_btn: Button
var _adv_next = null

var _map_scroll: ScrollContainer
var _map_body: VBoxContainer
var _map_prog: Label
var _play_next: Button
var _endless_btn: Button
var _room_body: VBoxContainer
var _room_prog: Label
var _room_scroll: ScrollContainer
var _crit_grid: GridContainer
var _crit_prog: Label
var _breathe: Array = []


func _ready() -> void:
	theme = Art.theme
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := TextureRect.new()
	var grad := Gradient.new()
	grad.set_color(0, Art.BG_TOP)
	grad.set_color(1, Art.BG_BOTTOM)
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 8
	gt.height = 256
	bg.texture = gt
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	app = Control.new()
	add_child(app)
	var col := VBoxContainer.new()
	col.name = "Col"
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.add_theme_constant_override("separation", 0)
	app.add_child(col)
	var holder := Control.new()
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(holder)
	tabs = _build_tabs()
	col.add_child(tabs)

	screens["title"] = _build_title()
	screens["levels"] = _build_map()
	screens["room"] = _build_room()
	screens["critters"] = _build_critters()
	play = Play.new()
	play.main = self
	screens["play"] = play
	for k in screens.keys():
		var s: Control = screens[k]
		s.set_anchors_preset(Control.PRESET_FULL_RECT)
		s.visible = false
		holder.add_child(s)

	overlay = Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.visible = false
	app.add_child(overlay)
	_adv_timer = Timer.new()
	_adv_timer.wait_time = 1.0
	_adv_timer.timeout.connect(_adv_tick)
	add_child(_adv_timer)

	get_viewport().size_changed.connect(_layout)
	_layout()
	play.start_level(Store.data["cur"], true)
	show_screen("title")


# Keep the app at phone width in the middle of a wide window, and clear of notches.
func _layout() -> void:
	var vs := get_viewport_rect().size
	var w := minf(vs.x, MAX_W)
	var top := 0.0
	var bottom := 0.0
	if OS.has_feature("mobile"):
		var safe := DisplayServer.get_display_safe_area()
		var win := DisplayServer.window_get_size()
		if win.y > 0:
			var k := vs.y / float(win.y)
			top = safe.position.y * k
			bottom = maxf(0.0, (win.y - safe.end.y) * k)
	app.position = Vector2((vs.x - w) / 2.0, top)
	app.size = Vector2(w, vs.y - top - bottom)
	if current == "room":
		_render_room()
	if current == "levels":
		_render_map()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if overlay and overlay.visible:
			close_dialog()
		elif current == "play":
			show_screen("levels")
		elif current != "title":
			show_screen("title")
		else:
			Sfx.quit_quietly()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_ESCAPE and overlay.visible:
		close_dialog()
		return
	if current != "play" or overlay.visible:
		return
	if key.keycode == KEY_Z and (key.ctrl_pressed or key.meta_pressed):
		play.do_undo()
		return
	var map := {KEY_R: "R", KEY_P: "P", KEY_W: "W", KEY_E: "erase"}
	if map.has(key.keycode):
		var k: String = map[key.keycode]
		if k == "erase" or String(play.lv["tokens"]).contains(k):
			play.sel = k
			play.render()


# ---------- screens ----------

func show_screen(name_: String) -> void:
	current = name_
	for k in screens.keys():
		screens[k].visible = k == name_
	tabs.visible = name_ in ["levels", "room", "critters"]
	for k in tab_buttons.keys():
		_paint_tab(k, k == name_)
	if name_ == "levels":
		_render_map()
		_scroll_to_current()
	elif name_ == "room":
		_render_room()
	elif name_ == "critters":
		_render_critters()
	elif name_ == "play":
		play.render()


func play_level(id: String, keep: bool = true) -> void:
	close_dialog()
	play.start_level(id, keep)
	show_screen("play")
	# no rule sheet up front: each level's tip teaches one new idea at a time
	if not Store.data.get("seen_help", false):
		Store.data["seen_help"] = true
		Store.persist()


# Endless mode: carry on with the puzzle in progress, or deal the next one.
func play_endless() -> void:
	if not Store.endless_unlocked():
		return
	play_level(Store.endless_current()["id"], true)


func refresh() -> void:
	if current in ["levels", "room", "critters", "play"]:
		show_screen(current)


func _top_bar(title: String, prog: Label, with_logo: bool = false) -> MarginContainer:
	var m := MarginContainer.new()
	_margins(m, 14, 10, 14, 4)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	m.add_child(row)
	if with_logo:
		row.add_child(Art.picture(Art.critter("G", "happy", 128), 46))
	var t := Art.label(title, 26, Art.CREAM, true)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.clip_text = true
	row.add_child(t)
	var pill := Art.panel(Art.box(Art.SOFT, 20, 0, Color.TRANSPARENT, 0))
	pill.custom_minimum_size = Vector2(0, 40)
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var pm := MarginContainer.new()
	_margins(pm, 14, 0, 14, 0)
	pill.add_child(pm)
	var pr := HBoxContainer.new()
	pr.add_theme_constant_override("separation", 6)
	pm.add_child(pr)
	if with_logo:
		pr.add_child(Art.picture(Art.icon("ui_leaf", 64), 22))
	prog.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	prog.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pr.add_child(prog)
	row.add_child(pill)
	var gear := Art.round_button("ui_gear")
	gear.pressed.connect(show_settings)
	row.add_child(gear)
	return m


func _margins(m: MarginContainer, l: int, t: int, r: int, b: int) -> void:
	m.add_theme_constant_override("margin_left", l)
	m.add_theme_constant_override("margin_top", t)
	m.add_theme_constant_override("margin_right", r)
	m.add_theme_constant_override("margin_bottom", b)


func _clear(n: Node) -> void:
	for ch in n.get_children():
		n.remove_child(ch)
		ch.queue_free()


func _scroll(child: Control) -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	child.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(child)
	return sc


# ---------- title ----------

func _build_title() -> Control:
	var root := Control.new()
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 14)
	root.add_child(v)
	var logo := Art.label("Warm Spot", 64, Art.CREAM, true)
	var fredoka: FontFile = load("res://fonts/Fredoka.ttf")
	logo.add_theme_font_override("font", Art._weight(fredoka, 700))
	logo.add_theme_color_override("font_outline_color", Art.WOOD2)
	logo.add_theme_constant_override("outline_size", 14)
	logo.add_theme_color_override("font_shadow_color", Art.WOOD2)
	logo.add_theme_constant_override("shadow_offset_y", 5)
	logo.add_theme_constant_override("shadow_offset_x", 0)
	logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(logo)
	var tag := Art.panel(Art.box(Color(0.42, 0.259, 0.149, 0.85), 99, 0, Color.TRANSPARENT, 6))
	tag.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var tm := MarginContainer.new()
	_margins(tm, 10, 0, 10, 0)
	tag.add_child(tm)
	tm.add_child(Art.bold("A cozy critter logic puzzle", 16))
	v.add_child(tag)
	v.add_child(_hero())
	var acts := VBoxContainer.new()
	acts.add_theme_constant_override("separation", 20)
	acts.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	acts.custom_minimum_size = Vector2(330, 0)
	v.add_child(acts)
	var go := Art.big_button("Play", Art.GO, Art.GO2)
	go.pressed.connect(func() -> void: play_level(Store.next_up()["id"]))
	acts.add_child(go)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 26)
	acts.add_child(row)
	var b1 := Art.round_button("ui_help")
	b1.pressed.connect(show_help)
	row.add_child(b1)
	var b2 := Art.round_button("ui_room")
	b2.pressed.connect(func() -> void: show_screen("room"))
	row.add_child(b2)
	var b3 := Art.round_button("ui_gear")
	b3.pressed.connect(show_settings)
	row.add_child(b3)
	var note := Art.bold("Progress saves on this device", 14, Color(Art.CREAM, 0.8))
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	acts.add_child(note)
	return root


func _hero() -> Control:
	var h := Control.new()
	h.custom_minimum_size = Vector2(330, 250)
	h.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var W := 330.0
	var H := 250.0
	var bed := Art.panel(Art.box(Art.WOODL, 34, 10, Art.WOOD2))
	bed.position = Vector2(W * 0.04, H * 0.52)
	bed.size = Vector2(W * 0.92, H * 0.42)
	h.add_child(bed)
	var sand := Art.panel(Art.box(Art.SAND, 24))
	sand.position = bed.position + Vector2(12, 12)
	sand.size = bed.size - Vector2(24, 24)
	h.add_child(sand)
	# [picture, left %, bottom %, width %]
	var items := [
		[Art.piece("P", 192), 70, 26, 26], [Art.piece("W", 192), 18, 10, 20],
		[Art.critter("D", "happy", 256), 2, 24, 38], [Art.critter("X", "happy", 192), 36, 46, 30],
		[Art.critter("V", "happy", 256), 62, 40, 36], [Art.critter("F", "happy", 192), 38, 10, 28],
		[Art.critter("K", "happy", 192), 64, 10, 30],
	]
	for it in items:
		var s: float = W * it[3] / 100.0
		var t := Art.picture(it[0], s)
		t.size = Vector2(s, s)
		t.position = Vector2(W * it[1] / 100.0, H - H * it[2] / 100.0 - s)
		h.add_child(t)
	return h


# ---------- map ----------

func _build_map() -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	_map_prog = Art.bold("", 16)
	v.add_child(_top_bar("Warm Spot", _map_prog, true))
	_map_body = VBoxContainer.new()
	_map_body.add_theme_constant_override("separation", 0)
	var bm := MarginContainer.new()
	_margins(bm, 16, 0, 16, 100)
	bm.add_child(_map_body)
	_map_scroll = _scroll(bm)
	v.add_child(_map_scroll)
	var pn := MarginContainer.new()
	_margins(pn, 24, 8, 24, 16)
	_play_next = Art.big_button("Play")
	_play_next.pressed.connect(func() -> void: play_level(Store.next_up()["id"]))
	_play_next.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Endless sits beside Play, so it's there wherever the map is scrolled to
	_endless_btn = Art.big_button("Endless", Color("#7a68b0"), Color("#54467f"))
	_endless_btn.pressed.connect(play_endless)
	_endless_btn.custom_minimum_size.x = 200
	_endless_btn.add_theme_font_size_override("font_size", 28)
	var prow := HBoxContainer.new()
	prow.add_theme_constant_override("separation", 10)
	prow.add_child(_play_next)
	prow.add_child(_endless_btn)
	pn.add_child(prow)
	v.add_child(pn)
	return v


func _render_map() -> void:
	for t in _breathe:
		if t and t.is_valid():
			t.kill()
	_breathe = []
	_clear(_map_body)
	_endless_btn.visible = Store.endless_unlocked()
	if not Store.endless_steps.is_empty():
		_map_body.add_child(_endless_card())
	var up := Store.next_up()
	_map_prog.text = "%d / %d" % [Store.solved_count(), Store.levels.size()]
	var xs := [26.0, 72.0, 28.0, 70.0]
	var step := 104.0
	var width := app.size.x - 32.0
	for wi in Store.worlds.size():
		var ls := Store.world_levels(wi)
		var done := 0
		for l in ls:
			if Store.is_solved_id(l["id"]):
				done += 1
		var wild: bool = Store.chapters[wi].get("wild", false)
		var banner := Art.panel(Art.box(Color("#dcebc4") if wild else Art.CREAM, 18, 6, Color("#3c6b3a") if wild else Art.WOOD2, 12))
		var bmargin := MarginContainer.new()
		_margins(bmargin, 0, 14, 0, 0)
		bmargin.add_child(banner)
		_map_body.add_child(bmargin)
		var br := HBoxContainer.new()
		br.add_theme_constant_override("separation", 10)
		banner.add_child(br)
		var ch: Dictionary = Store.chapters[wi]
		if ch.has("star") and Store.roster.has(ch["star"]):
			var met := Store.moved_in().has(ch["star"])
			var face := Art.picture(Art.critter(ch["star"], "happy" if met else "wait", 128), 48)
			face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			if not met and done == 0:
				face.modulate = Color(0, 0, 0, 0.3)
			br.add_child(face)
		var bt := VBoxContainer.new()
		bt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bt.add_theme_constant_override("separation", 0)
		br.add_child(bt)
		bt.add_child(Art.label(Store.worlds[wi], 22, Art.INK, true))
		bt.add_child(Art.bold(String(ch.get("idea", "")), 13, Art.MUTED, true))
		var all := done == ls.size()
		var cnt := Art.panel(Art.box(Art.GOOD if all else Color("#e9d7b0"), 99, 0, Color.TRANSPARENT, 4))
		cnt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var cm := MarginContainer.new()
		_margins(cm, 8, 0, 8, 0)
		cnt.add_child(cm)
		cm.add_child(Art.bold("%d / %d" % [done, ls.size()], 14, Color.WHITE if all else Art.INK))
		br.add_child(cnt)

		var hgt := ls.size() * step + 30.0
		var path := Control.new()
		path.custom_minimum_size = Vector2(0, hgt)
		_map_body.add_child(path)
		var pts: Array = []
		for i in ls.size():
			pts.append(Vector2(width * xs[i % 4] / 100.0, i * step + 44.0))
		path.draw.connect(func() -> void:
			var line: Array = [Vector2(width * 0.5, 0)]
			line.append_array(pts)
			for j in range(line.size() - 1):
				var a: Vector2 = line[j]
				var b: Vector2 = line[j + 1]
				var dist := a.distance_to(b)
				var d := 6.0
				while d < dist:
					path.draw_circle(a.lerp(b, d / dist), 4.0, Color(1, 1, 1, 0.8))
					d += 16.0)
		for i in ls.size():
			var l: Dictionary = ls[i]
			var p: Vector2 = pts[i]
			var cur := l == up
			var ok := Store.is_solved_id(l["id"])
			var sz := 78.0 if cur else 68.0
			var nb := Button.new()
			nb.text = str(i + 1)
			nb.mouse_filter = Control.MOUSE_FILTER_PASS
			nb.custom_minimum_size = Vector2(sz, sz)
			nb.size = Vector2(sz, sz)
			nb.position = p - Vector2(sz / 2.0, sz / 2.0 - 4.0)
			nb.pivot_offset = Vector2(sz / 2.0, sz / 2.0)
			var fill := Art.CREAM
			var shadow := Color("#c9b893")
			var ink := Art.MUTED
			if cur:
				fill = Art.CORAL
				shadow = Art.CORAL2
				ink = Color.WHITE
			elif ok:
				fill = Art.GOLD
				shadow = Color("#b9801f")
				ink = Art.WOOD2
			var st := Art.ring(fill, int(sz / 2.0), Color.WHITE, 4)
			st.shadow_color = shadow
			st.shadow_size = 1
			st.shadow_offset = Vector2(0, 6)
			var stp: StyleBoxFlat = st.duplicate()
			stp.shadow_offset = Vector2(0, 2)
			Art._style_button(nb, st, stp, ink, 28, true)
			var lid: String = l["id"]
			nb.pressed.connect(func() -> void: play_level(lid))
			path.add_child(nb)
			if ok:
				var tick := Art.panel(Art.ring(Art.GOOD, 14, Color.WHITE, 3))
				tick.position = Vector2(sz - 20, -8)
				tick.size = Vector2(28, 28)
				tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
				tick.add_child(Art.picture(Art.icon("ui_check", 48), 16))
				nb.add_child(tick)
			if cur:
				var who := Art.panel(Art.ring(Art.CREAM, 29, Color.WHITE, 3))
				who.size = Vector2(58, 58)
				who.mouse_filter = Control.MOUSE_FILTER_IGNORE
				who.position = Vector2(sz + 6, 10) if p.x <= width / 2.0 else Vector2(-64, 10)
				who.add_child(Art.picture(Art.critter(String(l["critters"])[0], "wait", 128), 52))
				nb.add_child(who)
				var tw := create_tween().bind_node(nb).set_loops()
				tw.tween_property(nb, "scale", Vector2(1.06, 1.06), 0.9).set_trans(Tween.TRANS_SINE)
				tw.tween_property(nb, "scale", Vector2.ONE, 0.9).set_trans(Tween.TRANS_SINE)
				_breathe.append(tw)
			var nl := Art.bold(l["name"], 13, Art.CREAM)
			nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			nl.size = Vector2(150, 20)
			nl.position = Vector2(clampf(p.x - 75.0, 0.0, width - 150.0), p.y + 40.0)
			nl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.35))
			nl.add_theme_constant_override("shadow_offset_y", 2)
			path.add_child(nl)
	var n := Store.levels.find(up) + 1
	_play_next.text = "Play again" if Store.is_solved_id(up["id"]) else "Play level %d" % n


# The Endless card at the top of the map: locked until chapter 1 is done, then the puzzle you're on.
func _endless_card() -> Control:
	var m := MarginContainer.new()
	_margins(m, 0, 14, 0, 0)
	var card := Art.panel(Art.box(Color("#e4dcf5"), 18, 6, Color("#6b5a9a"), 12))
	m.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	card.add_child(v)
	v.add_child(Art.label("Endless", 22, Art.INK, true))
	if not Store.endless_unlocked():
		v.add_child(Art.bold("Puzzles that keep coming and slowly get harder. Finish %s to unlock." % Store.worlds[0], 13, Art.MUTED, true))
		card.modulate = Color(1, 1, 1, 0.7)
		return m
	var best := int(Store.data["endless"]["best"])
	var line := "Puzzle %d · %s" % [Store.endless_done() + 1, Store.endless_steps[Store.endless_step()]["name"]]
	if best > 0:
		line += " · best %d solved" % best
	v.add_child(Art.bold(line, 14, Art.MUTED, true))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var go := Art.big_button("Play endless" if Store.endless_done() == 0 else "Keep going", Art.GO, Art.GO2)
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	go.pressed.connect(play_endless)
	row.add_child(go)
	if Store.endless_done() > 0:
		var again := Art.soft_button("Start over", true)
		again.pressed.connect(func() -> void:
			Store.endless_restart()
			_render_map())
		row.add_child(again)
	v.add_child(row)
	return m


func _scroll_to_current() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var up := Store.next_up()
	var wi: int = up["world"]
	var i := Store.world_levels(wi).find(up)
	# each world block is a banner (about 86) and a path (levels * 104 + 30)
	var y := 0.0
	for w in wi:
		y += 86.0 + Store.world_levels(w).size() * 104.0 + 30.0
	y += 86.0 + i * 104.0
	_map_scroll.scroll_vertical = int(maxf(0.0, y - _map_scroll.size.y / 2.0 + 40.0))


# ---------- room ----------

func _build_room() -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	_room_prog = Art.bold("", 16)
	v.add_child(_top_bar("Habitat room", _room_prog))
	_room_body = VBoxContainer.new()
	var bm := MarginContainer.new()
	_margins(bm, 14, 4, 14, 24)
	bm.add_child(_room_body)
	_room_scroll = _scroll(bm)
	v.add_child(_room_scroll)
	return v


func period() -> String:
	if Store.data["time"] != "auto":
		return Store.data["time"]
	var h: int = Time.get_datetime_dict_from_system()["hour"]
	if h >= 7 and h < 17:
		return "day"
	if h >= 17 and h < 21:
		return "dusk"
	return "night"


func awake(c: Dictionary, p: String) -> bool:
	return c["active"] == "day" if p == "day" else c["active"] != "day"


func _render_room() -> void:
	_clear(_room_body)
	var have := Store.moved_in()
	var p := period()
	var frog_n := 1 if have.has("F") else 0
	var frog_levels := 0
	for l in Store.levels:
		if Store.is_solved_id(l["id"]) and String(l["critters"]).contains("F"):
			frog_levels += 1
	frog_n = mini(4, maxi(frog_n, frog_levels))
	var order := Store.roster_order()
	# fit two homes side by side; the widest homes (tortoises) are 160 cm across
	var width := minf(480.0, app.size.x) - 64.0
	var s := clampf(((width - 14.0) / 2.0 - 8.0) / 160.0, 0.6, 1.5)
	var pets_in := 0
	for k in have.keys():
		if not Store.is_wild(k):
			pets_in += 1
	_room_prog.text = "%d of %d" % [pets_in, Store.pet_count()]
	_room_body.add_child(Art.segmented([["auto", "Now"], ["day", "Day"], ["dusk", "Evening"], ["night", "Night"]], Store.data["time"],
		func(v: String) -> void:
			Store.data["time"] = v
			Store.persist()
			_render_room.call_deferred(), Color("#ead6ad")))

	var wall_col := {"day": Color("#ecd6a6"), "dusk": Color("#d9a083"), "night": Color("#263149")}
	var ink := Color("#f3e8d0") if p == "night" else Art.INK
	var wall := Art.panel(Art.box(wall_col[p], 24, 0, Color.TRANSPARENT, 0))
	var wm := MarginContainer.new()
	_margins(wm, 12, 14, 12, 0)
	wall.add_child(wm)
	var wv := VBoxContainer.new()
	wv.add_theme_constant_override("separation", 6)
	wm.add_child(wv)
	_room_body.add_child(wall)
	var line := "Daytime: the sun-lovers are up."
	if p == "dusk":
		line = "Evening: the dusk and night critters are waking up."
	elif p == "night":
		line = "Night: the night owls of the room are busy."
	wv.add_child(Art.bold(line, 16, ink, true))
	var awake_names: Array = []
	for k in order:
		if have.has(k) and awake(Store.roster[k], p):
			awake_names.append(Store.roster[k]["name"])
	var sub := ("Awake: " + ", ".join(PackedStringArray(awake_names)) + ". ") if not awake_names.is_empty() else ""
	wv.add_child(Art.bold(sub + "Homes are drawn to scale from vet care sheets.", 13, Color(ink, 0.75), true))
	var decor := HFlowContainer.new()
	decor.add_theme_constant_override("h_separation", 6)
	decor.add_theme_constant_override("v_separation", 6)
	wv.add_child(decor)
	for i in Store.chapters.size():
		if not Store.chapters[i].has("decor"):
			continue
		var done := true
		for l in Store.world_levels(i):
			if not Store.is_solved_id(l["id"]):
				done = false
		var d := Art.panel(Art.box(Color(1, 1, 1, 0.18) if p == "night" else Color(0.169, 0.129, 0.094, 0.1), 99, 0, Color.TRANSPARENT, 4))
		var dm := MarginContainer.new()
		_margins(dm, 6, 0, 6, 0)
		d.add_child(dm)
		dm.add_child(Art.bold(Store.chapters[i]["decor"] if done else "Finish " + Store.worlds[i] + " to unlock", 12, ink))
		d.modulate.a = 1.0 if done else 0.45
		decor.add_child(d)

	var shelves := GridContainer.new()
	shelves.columns = 2
	shelves.add_theme_constant_override("h_separation", 14)
	shelves.add_theme_constant_override("v_separation", 22)
	var sm := MarginContainer.new()
	_margins(sm, 0, 16, 0, 0)
	sm.add_child(shelves)
	wv.add_child(sm)
	for k in order:
		if not Store.is_wild(k):
			shelves.add_child(_enclosure(k, s, have.has(k), p, frog_n, ink))

	var scale_row := HBoxContainer.new()
	scale_row.add_theme_constant_override("separation", 12)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 2)
	var ruler := Control.new()
	var rw := roundf(50.0 * s)
	ruler.custom_minimum_size = Vector2(rw, 14)
	ruler.draw.connect(func() -> void:
		ruler.draw_line(Vector2(1, 0), Vector2(1, 14), ink, 2.0)
		ruler.draw_line(Vector2(rw - 1, 0), Vector2(rw - 1, 14), ink, 2.0)
		ruler.draw_line(Vector2(0, 13), Vector2(rw, 13), ink, 2.0)
		for j in range(1, 10):
			ruler.draw_line(Vector2(rw * j / 10.0, 7), Vector2(rw * j / 10.0, 13), ink, 2.0))
	rv.add_child(ruler)
	rv.add_child(Art.bold("50 cm", 12, ink))
	scale_row.add_child(rv)
	scale_row.add_child(Art.bold("Tap a home for its care card. Tortoise sheets ask for “as large an area as possible”.", 12, ink, true))
	var scm := MarginContainer.new()
	_margins(scm, 0, 16, 0, 16)
	scm.add_child(scale_row)
	wv.add_child(scm)
	var floor_ := Art.panel(Art.box(Color("#b58758"), 0))
	floor_.custom_minimum_size = Vector2(0, 24)
	wv.add_child(floor_)
	_room_body.add_child(_wild_card(have, p))


# The wild animals live in the rainforest, not in the room: the small ones get a window onto their
# burrow, and a big one (Specs the caiman) its own river bank, away from the frog it would eat.
func _wild_card(have: Dictionary, p: String) -> Control:
	var burrowers: Array = []
	var bankers: Array = []
	for k in Store.roster_order():
		if Store.is_wild(k) and have.has(k):
			if int(Store.roster[k].get("tiles", 1)) > 1:
				bankers.append(k)
			else:
				burrowers.append(k)
	var m := MarginContainer.new()
	_margins(m, 0, 18, 0, 0)
	var sky := {"day": Color("#cfe6b8"), "dusk": Color("#c9b98a"), "night": Color("#1f3326")}
	var card := Art.panel(Art.box(sky[p], 24, 6, Color("#3c6b3a"), 14))
	m.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	card.add_child(v)
	var ink := Color("#f3e8d0") if p == "night" else Art.INK
	v.add_child(Art.label("Out in the wild", 22, ink, true))
	if burrowers.is_empty() and bankers.is_empty():
		v.add_child(Art.bold("Finish the other chapters to meet the animals that never live in a room.", 13, Color(ink, 0.8), true))
		card.modulate.a = 0.6
		return m
	v.add_child(Art.bold("Wild animals stay in the Amazon rainforest in Peru, so they get no terrarium.", 13, Color(ink, 0.8), true))
	if not burrowers.is_empty():
		v.add_child(Art.bold("A peek into their burrow:", 13, Color(ink, 0.8), true))
		# a burrow cut into the forest floor, with whoever has moved in
		var burrow := Control.new()
		burrow.custom_minimum_size = Vector2(0, 130)
		v.add_child(burrow)
		burrow.draw.connect(func() -> void:
			var w := burrow.size.x
			burrow.draw_rect(Rect2(0, 0, w, 40), Color("#4f8a37"))
			for i in 9:
				var x := w * (0.05 + i * 0.11)
				burrow.draw_circle(Vector2(x, 38), 10.0, Color("#3c6b3a"))
			burrow.draw_rect(Rect2(0, 40, w, 90), Color("#6b4a2c"))
			burrow.draw_circle(Vector2(w * 0.5, 96), 52.0, Color("#3a2716"))
			burrow.draw_rect(Rect2(w * 0.5 - 52, 96, 104, 34), Color("#3a2716")))
		burrow.add_child(_wild_row(burrowers, p, 74, 52))
		v.add_child(Art.bold(_wild_names(burrowers) + ". Tap one for its card.", 13, ink, true))
	if not bankers.is_empty():
		v.add_child(Art.bold("Down on the river, well away from the burrow:", 13, Color(ink, 0.8), true))
		# a muddy bank above a river, with the big animals basking on it
		var bank := Control.new()
		bank.custom_minimum_size = Vector2(0, 110)
		v.add_child(bank)
		bank.draw.connect(func() -> void:
			var w := bank.size.x
			bank.draw_rect(Rect2(0, 0, w, 24), Color("#4f8a37"))
			bank.draw_rect(Rect2(0, 24, w, 46), Color("#8a6a3e"))
			bank.draw_rect(Rect2(0, 70, w, 40), Color("#3f7f8c"))
			for i in 6:
				var x := w * (0.08 + i * 0.17)
				bank.draw_line(Vector2(x, 88), Vector2(x + 26, 88), Color("#7fb8c0"), 2.0))
		bank.add_child(_wild_row(bankers, p, 74, 14, 2.0))
		v.add_child(Art.bold(_wild_names(bankers) + " basks on the bank. Tap for its card.", 13, ink, true))
	return m


# A centred row of wild animals (happy if awake now, else asleep) that open their care cards.
func _wild_row(ks: Array, p: String, h: float, top: float, aspect: float = 1.0) -> Control:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 0)
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_top = top
	for k in ks:
		var up := awake(Store.roster[k], p)
		var b := Button.new()
		b.custom_minimum_size = Vector2(h * aspect, h)
		b.focus_mode = Control.FOCUS_NONE
		var pic := Art.picture(Art.critter(k, "happy" if up else "sleep", 256), h * aspect)
		pic.custom_minimum_size = Vector2(h * aspect, h)
		pic.set_anchors_preset(Control.PRESET_FULL_RECT)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(pic)
		var key: String = k
		b.pressed.connect(func() -> void: show_care(key))
		row.add_child(b)
	return row


func _wild_names(ks: Array) -> String:
	var names: Array = []
	for k in ks:
		names.append(Store.roster[k]["name"] + " the " + String(Store.roster[k]["animal"]).to_lower())
	return " and ".join(PackedStringArray(names))


func _enclosure(k: String, s: float, in_: bool, p: String, frog_n: int, ink: Color) -> Control:
	var c: Dictionary = Store.roster[k]
	var w := roundf(c["home"]["w"] * s)
	var h := roundf(c["home"]["h"] * s)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.size_flags_vertical = Control.SIZE_SHRINK_END
	var home := Button.new()
	home.custom_minimum_size = Vector2(w, h)
	home.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	home.focus_mode = Control.FOCUS_NONE
	home.mouse_filter = Control.MOUSE_FILTER_PASS
	var ht := TextureRect.new()
	ht.texture = Art.tex("home_" + k, int(maxf(w, h) * 2.5) if w >= h else int(w * 2.5))
	ht.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ht.stretch_mode = TextureRect.STRETCH_SCALE
	ht.set_anchors_preset(Control.PRESET_FULL_RECT)
	ht.mouse_filter = Control.MOUSE_FILTER_IGNORE
	home.add_child(ht)
	if in_:
		var up := awake(c, p)
		var m := "happy" if up else "sleep"
		var n := maxi(1, frog_n) if k == "F" else 1
		var top := "VX".contains(k) and up
		for i in n:
			var pw := clampf(w * 0.38, 34.0, 80.0)
			var x := w * 0.30
			if n > 1:
				pw = w * 0.24
				x = w * (0.08 + i * 0.22)
			var pet := Art.picture(Art.critter(k, m, 192), pw)
			pet.size = Vector2(pw, pw)
			var y := h * 0.12 if top else h - h * 0.14 - pw
			pet.position = Vector2(x, y)
			home.add_child(pet)
		home.pressed.connect(func() -> void: show_care(k))
	else:
		home.modulate = Color(0.75, 0.75, 0.75, 0.35)
	v.add_child(home)
	var stand := Art.panel(Art.box(Art.WOOD, 4, 6, Art.WOOD2))
	stand.custom_minimum_size = Vector2(w + 8, 18)
	stand.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(stand)
	var nm: String = c["name"] if in_ else "?"
	if in_ and k == "F" and frog_n > 1:
		nm += " and %d more" % (frog_n - 1)
	var nl := Art.label(nm, 16, ink, true)
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(nl)
	var small: String = (c["animal"] + " · " + String(c["home"]["label"]).split(",")[0]) if in_ else "Meet in " + Store.worlds[c["world"]]
	var sl := Art.bold(small, 12, Color(ink, 0.8), true)
	sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sl.custom_minimum_size = Vector2(maxf(w, 120.0), 0)
	v.add_child(sl)
	return v


# ---------- critters ----------

func _build_critters() -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	_crit_prog = Art.bold("", 16)
	v.add_child(_top_bar("Critters", _crit_prog))
	_crit_grid = GridContainer.new()
	_crit_grid.columns = 3
	_crit_grid.add_theme_constant_override("h_separation", 10)
	_crit_grid.add_theme_constant_override("v_separation", 10)
	var bm := MarginContainer.new()
	_margins(bm, 16, 14, 16, 24)
	bm.add_child(_crit_grid)
	v.add_child(_scroll(bm))
	return v


func _render_critters() -> void:
	_clear(_crit_grid)
	var have := Store.moved_in()
	var ks := Store.roster_order()
	_crit_prog.text = "%d of %d" % [have.size(), ks.size()]
	for k in ks:
		var c: Dictionary = Store.roster[k]
		var in_: bool = have.has(k)
		var card := Button.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(0, 156)
		card.focus_mode = Control.FOCUS_NONE
		card.mouse_filter = Control.MOUSE_FILTER_PASS
		var st := Art.box(Art.CREAM, 18, 4, Color("#d9c49a"))
		for sk in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			card.add_theme_stylebox_override(sk, st)
		var cv := VBoxContainer.new()
		cv.set_anchors_preset(Control.PRESET_FULL_RECT)
		cv.offset_top = 8
		cv.offset_left = 6
		cv.offset_right = -6
		cv.add_theme_constant_override("separation", 2)
		cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(cv)
		var face := Art.picture(Art.critter(k, "happy" if in_ else "wait", 192), 84)
		face.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		if not in_:
			face.modulate = Color(0, 0, 0, 0.25)
		cv.add_child(face)
		var nl := Art.label(c["name"] if in_ else "?", 16, Art.INK, true)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.add_child(nl)
		var sl := Art.bold(c["animal"] if in_ else "Meet in " + Store.worlds[c["world"]], 12, Art.MUTED, true)
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.add_child(sl)
		if in_:
			card.pressed.connect(func() -> void: show_care(k))
		_crit_grid.add_child(card)


# ---------- tabs ----------

func _build_tabs() -> HBoxContainer:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 0)
	var wrap := Art.panel(Art.box(Art.CREAM, 0, 0, Color.TRANSPARENT, 6))
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrap.add_child(row)
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(wrap)
	for t in [["levels", "ui_map", "Map"], ["room", "ui_room", "Room"], ["critters", "ui_paw", "Critters"]]:
		var b := Button.new()
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 60)
		b.focus_mode = Control.FOCUS_NONE
		var v := VBoxContainer.new()
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", 2)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(v)
		var pill := Art.panel(Art.box(Color.TRANSPARENT, 17))
		pill.custom_minimum_size = Vector2(68, 34)
		pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ic := Art.picture(Art.icon(t[1], 96), 28)
		pill.add_child(ic)
		v.add_child(pill)
		var l := Art.bold(t[2], 13, Color("#9b8a72"))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
		var key: String = t[0]
		b.pressed.connect(func() -> void: show_screen(key))
		row.add_child(b)
		tab_buttons[key] = [pill, ic, l]
	return bar


func _paint_tab(k: String, on: bool) -> void:
	var parts: Array = tab_buttons[k]
	var col := Art.CORAL if on else Color("#9b8a72")
	parts[0].add_theme_stylebox_override("panel", Art.box(Color("#fde1d6") if on else Color.TRANSPARENT, 17))
	parts[1].modulate = col
	parts[2].add_theme_color_override("font_color", col)


# ---------- needs chips (used by the play screen and care cards) ----------

# time: on a dusk or night board, light doesn't matter and sleepers only need safety
func need_chips(k: String, st, time: String = "day") -> HFlowContainer:
	var c: Dictionary = Store.roster[k]
	var show: bool = st != null and (Store.data["faces"] == "live" or st["complete"])
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 5)
	f.add_theme_constant_override("v_separation", 5)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var state := func(ok_key: String) -> int:
		if not show:
			return 0
		return 1 if st[ok_key] else 2
	# asleep on the board, or still in the tray on a level where it will be asleep
	if (st != null and st["asleep"]) or (st == null and not Rules.awake(c, time)):
		f.add_child(Art.chip("icon_sleep", "Asleep", 0))
		f.add_child(Art.chip("icon_danger", "No hunter near", state.call("safe_ok")))
		return f
	if st != null and not st["safe_ok"]:
		f.add_child(Art.chip("icon_danger", "No hunter near", 2))
	f.add_child(Art.chip("heat_" + c["heat"], c["heat"], state.call("heat_ok")))
	if time == "day":
		f.add_child(Art.chip("light_" + c["light"], "Full sun" if c["light"] == "Sun" else c["light"], state.call("light_ok")))
	if c["soaker"]:
		f.add_child(Art.chip("icon_soak", "Water near", state.call("soak_ok")))
	var solo: bool = c["social"] == "solo"
	var word: String = Texts.COMPANY_CHIP.get(c["social"], "Alone")
	if c["social"] == "friends" and String(c.get("must", "")) != "":
		word = Store.roster[String(c["must"])[0]]["animal"].split(" ")[-1].capitalize() + " near"
	f.add_child(Art.chip("icon_solo" if solo else "icon_group", word, state.call("social_ok")))
	return f


# ---------- dialogs ----------

func close_dialog() -> void:
	_adv_timer.stop()
	_adv_btn = null
	overlay.visible = false
	_clear(overlay)


func _dim(alpha: float = 0.6, closes: bool = true) -> void:
	_clear(overlay)
	overlay.visible = true
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.08, 0.055, alpha)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	if closes:
		dim.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.is_pressed():
				close_dialog())
	overlay.add_child(dim)


# A bottom sheet. Returns the VBox to fill.
func _sheet() -> VBoxContainer:
	_dim()
	var st := Art.box(Art.CREAM, 28)
	st.corner_radius_bottom_left = 0
	st.corner_radius_bottom_right = 0
	st.content_margin_left = 20
	st.content_margin_right = 20
	st.content_margin_top = 12
	st.content_margin_bottom = 20
	var sheet := Art.panel(st)
	sheet.anchor_left = 0
	sheet.anchor_right = 1
	sheet.anchor_top = 1
	sheet.anchor_bottom = 1
	sheet.grow_vertical = Control.GROW_DIRECTION_BEGIN
	overlay.add_child(sheet)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sheet.add_child(sc)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 8)
	sc.add_child(v)
	var grab := Art.panel(Art.box(LINE_COL, 3))
	grab.custom_minimum_size = Vector2(44, 5)
	grab.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(grab)
	_fit_sheet.call_deferred(sc, v)
	var tw := create_tween().bind_node(sheet)
	sheet.modulate.a = 0.0
	tw.tween_property(sheet, "modulate:a", 1.0, 0.18)
	return v


const LINE_COL := Color("#d9c49a")


func _fit_sheet(sc: ScrollContainer, v: VBoxContainer) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(v):
		return
	var need := v.get_combined_minimum_size().y
	sc.custom_minimum_size.y = minf(need, overlay.size.y * 0.88 - 32.0)


func _h2(v: VBoxContainer, text: String) -> void:
	v.add_child(Art.label(text, 30, Art.INK, true, true))


func _p(v: VBoxContainer, bb: String, col: Color = Art.INK) -> void:
	v.add_child(Art.rich(Art.bb(bb), 16, col))


func _row_buttons(v: VBoxContainer, buttons: Array) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var m := MarginContainer.new()
	_margins(m, 0, 10, 0, 0)
	m.add_child(row)
	for b in buttons:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	v.add_child(m)


func show_help() -> void:
	var v := _sheet()
	_h2(v, "How to play")
	_p(v, "Fill every open tile with the pieces in the tray so each critter feels right. Pick a piece, then tap tiles.")
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 8)
	v.add_child(grid)
	for it in [["R", "<b>Rock</b> adds 1 warmth to critters on its sides."],
			["W", "<b>Water</b> takes 1 warmth away, and counts as water nearby for soakers."],
			["P", "<b>Plant</b> shades: one on a critter’s sides is dappled light, two or more is shade."],
			["#", "<b>Log</b> is scenery and does nothing."]]:
		grid.add_child(Art.picture(Art.piece(it[0], 128), 48))
		var r := Art.rich(Art.bb(it[1]), 15)
		r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		grid.add_child(r)
	_p(v, "<b>Heat</b> counts only the four tiles touching a critter’s sides: rocks minus water. 2 or more is Hot, 1 Warm, 0 Mild, below 0 Cool.")
	_p(v, "<b>Neighbours:</b> every critter has its own home on a shelf, and the eight tiles around it are the homes it can see. Most animals live alone, so no other critter can be that close. Red-foot tortoises may sit with their own kind, frogs need another frog, and soakers need water nearby.")
	_p(v, "<b>Predators</b> eat smaller animals, but only the ones in their real diet. Never put one beside an animal it would eat.")
	_p(v, "<b>Dusk and night:</b> at dusk the rocks are still warm, light no longer matters, and only twilight animals are up. At night the rocks have gone cold. Sleeping animals are tucked in their hides: they only need no hungry predator beside them.")
	_p(v, "Every critter is a real pet reptile or frog, and its needs come from vet care sheets. Each level has exactly one answer, and you never need to guess.", Art.MUTED)
	var ok := Art.big_button("Let’s play", Art.GO, Art.GO2)
	ok.pressed.connect(close_dialog)
	_row_buttons(v, [ok])


func show_settings() -> void:
	var v := _sheet()
	_h2(v, "Settings")
	var add_set := func(title: String, opts: Array, cur: String, cb: Callable, note: String) -> void:
		v.add_child(Art.bold(title, 16, Art.INK))
		v.add_child(Art.segmented(opts, cur, cb, Color("#efe0bf")))
		if note != "":
			v.add_child(Art.bold(note, 13, Art.MUTED, true))
	add_set.call("Critter faces", [["live", "After every tap"], ["delayed", "Once tiles are full"]], Store.data["faces"],
		func(x: String) -> void:
			Store.data["faces"] = x
			Store.persist()
			play.render(), "Faces can react after every tap, or only once all eight tiles around a critter are filled.")
	add_set.call("After a win", [["on", "Go to the next level"], ["off", "Wait for me"]], "on" if Store.data["auto"] else "off",
		func(x: String) -> void:
			Store.data["auto"] = x == "on"
			Store.persist(), "")
	add_set.call("Sound", [["on", "On"], ["off", "Off"]], "on" if Store.data["sound"] else "off",
		func(x: String) -> void:
			Store.data["sound"] = x == "on"
			Store.persist(), "")
	v.add_child(Art.bold("Progress", 16, Art.INK))
	v.add_child(Art.bold("%d of %d levels solved. Saved on this device." % [Store.solved_count(), Store.levels.size()], 13, Art.MUTED, true))
	var wipe := Art.soft_button("Start over", true)
	wipe.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var sure := [false]
	wipe.pressed.connect(func() -> void:
		if sure[0]:
			Store.wipe()
			close_dialog()
			play.start_level(Store.levels[0]["id"], false)
			refresh()
		else:
			sure[0] = true
			wipe.text = "Tap again to erase all progress")
	v.add_child(wipe)
	var ok := Art.big_button("Done")
	ok.pressed.connect(close_dialog)
	_row_buttons(v, [ok])


func show_care(k: String) -> void:
	var c: Dictionary = Store.roster[k]
	var v := _sheet()
	var who := HBoxContainer.new()
	who.add_theme_constant_override("separation", 12)
	who.add_child(Art.picture(Art.critter(k, "happy", 256), 80))
	var wv := VBoxContainer.new()
	wv.alignment = BoxContainer.ALIGNMENT_CENTER
	wv.add_theme_constant_override("separation", 0)
	wv.add_child(Art.label(c["name"], 30, Art.INK, true))
	wv.add_child(Art.bold(c["animal"], 15, Art.MUTED))
	who.add_child(wv)
	v.add_child(who)
	v.add_child(need_chips(k, null))
	var light_line := "a high-UVB animal that basks in the open"
	if c["light"] == "Dappled":
		light_line = "a high-UVB animal that lives among plants or uses shade"
	elif c["light"] == "Shade":
		light_line = "a low-UVB animal that hides by day"
	var habits: String = String(Texts.COMPANY_LINE.get(c["social"], "Lives alone")) + (", soaks in water" if c["soaker"] else "") + ". " + Texts.ACTIVE[c["active"]] + "."
	# who it eats (from its real diet) and who would eat it
	var diet := "Not a predator: it eats plants or small invertebrates like insects and snails, so it's no danger to anyone here."
	if String(c["eats"]) != "":
		diet = "Predator: %s. %s" % [c["eats"], c["diet"]]
	# its own diet source (the care factsheet when it has no separate one), then each hunter's
	var srcs: Array = [String(c["diet_src"]) if String(c["diet_src"]) != "" else String(c["source"])]
	var hunters: Array = []
	for x in Store.roster.keys():
		if Rules.is_prey(Store.roster[x], c, k):
			hunters.append(Store.roster[x]["name"])
			var hs := "%s: %s" % [Store.roster[x]["name"], Store.roster[x]["diet_src"]]
			if not srcs.has(hs):
				srcs.append(hs)
	if not hunters.is_empty():
		var names: String = hunters[-1]
		if hunters.size() > 1:
			names = ", ".join(PackedStringArray(hunters.slice(0, -1))) + " and " + names
		diet += " Keep it away from " + names + ", who would eat it."
	var rows: Array = [["Basking", c["basking"]], ["Light", Texts.LIGHT_WORDS[c["light"]] + ": " + light_line], ["Habits", habits],
			["Size", String(c["size"]).capitalize()], ["Diet", diet]]
	rows.append(["Diet source", "; ".join(PackedStringArray(srcs))])
	rows.append_array([["Home", c["home"]["label"]], ["Did you know", c["fact"]], ["Source", c["source"]]])
	var dl := GridContainer.new()
	dl.columns = 2
	dl.add_theme_constant_override("h_separation", 12)
	dl.add_theme_constant_override("v_separation", 4)
	for row in rows:
		dl.add_child(Art.bold(row[0], 15, Art.INK))
		dl.add_child(Art.label(row[1], 15, Art.INK, false, true))
	var dm := MarginContainer.new()
	_margins(dm, 0, 8, 0, 4)
	dm.add_child(dl)
	v.add_child(dm)
	if Store.is_wild(k):
		v.add_child(Art.bold("A wild animal, not a pet. This pair belongs in the rainforest, so admire them from afar.", 13, Art.MUTED, true))
	else:
		v.add_child(Art.bold("Thinking of keeping one? Talk to an exotics vet first.", 13, Art.MUTED, true))
	var ok := Art.big_button("Close")
	ok.pressed.connect(close_dialog)
	_row_buttons(v, [ok])


# ---------- win ----------

func show_win(lv: Dictionary) -> void:
	if lv.get("endless", false):
		_show_endless_win(lv)
		return
	var before := Store.moved_in()
	var first_time := not Store.is_solved_id(lv["id"])
	Store.data["solved"][lv["id"]] = {"hints": int(lv.get("_hints", 0)), "at": Time.get_unix_time_from_system()}
	lv["_hints"] = 0
	Store.data["boards"].erase(lv["id"])
	Store.persist()
	var after := Store.moved_in()
	var fresh: Array = []
	for k in after.keys():
		if not before.has(k):
			fresh.append(k)
	var world_done := first_time
	for l in Store.world_levels(lv["world"]):
		if not Store.is_solved_id(l["id"]):
			world_done = false
	var frogs: bool = String(lv["critters"]).contains("F") and first_time and before.has("F")
	var next_lv = Store.next_of(lv)
	Sfx.win()
	play.render()

	_dim(0.78, false)
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 20
	col.offset_right = -20
	col.offset_top = 18
	col.offset_bottom = -18
	col.add_theme_constant_override("separation", 10)
	overlay.add_child(col)

	var ribbon := Art.panel(Art.box(Art.CORAL, 14, 6, Art.CORAL2, 14))
	ribbon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var rm := MarginContainer.new()
	_margins(rm, 12, 0, 12, 0)
	ribbon.add_child(rm)
	rm.add_child(Art.label("Everyone’s comfy!", 30, Color.WHITE, true))
	col.add_child(ribbon)
	ribbon.pivot_offset = Vector2(150, 30)
	ribbon.scale = Vector2(0.6, 0.6)
	create_tween().bind_node(ribbon).tween_property(ribbon, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	var fam := HBoxContainer.new()
	fam.alignment = BoxContainer.ALIGNMENT_CENTER
	fam.add_theme_constant_override("separation", 0)
	var seen := {}
	var cs: String = lv["critters"]
	for i in cs.length():
		if seen.has(cs[i]):
			continue
		seen[cs[i]] = true
		var f := Art.picture(Art.critter(cs[i], "happy", 256), 92)
		f.pivot_offset = Vector2(46, 46)
		fam.add_child(f)
		var tw := create_tween().bind_node(f).set_loops(6)
		tw.tween_property(f, "rotation", 0.08, 0.4).set_trans(Tween.TRANS_SINE)
		tw.tween_property(f, "rotation", -0.08, 0.4).set_trans(Tween.TRANS_SINE)
	col.add_child(fam)

	var card := Art.panel(Art.box(Art.CREAM, 26, 0, Color.TRANSPARENT, 16))
	col.add_child(card)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 6)
	card.add_child(cv)
	var idx := Store.world_levels(lv["world"]).find(lv) + 1
	var small := Art.bold(("%s · level %d" % [Store.worlds[lv["world"]], idx]).to_upper(), 12, Art.MUTED)
	small.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(small)
	var title := Art.label(lv["name"], 26, Art.INK, true, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(title)
	if String(lv.get("catch", "")) != "":
		var cp := Art.panel(Art.box(Color("#fde7b8"), 16, 0, Color.TRANSPARENT, 10))
		var cvv := VBoxContainer.new()
		cvv.add_theme_constant_override("separation", 2)
		cp.add_child(cvv)
		cvv.add_child(Art.label("The trick", 15, Art.WOOD2, true))
		cvv.add_child(Art.bold(lv["catch"], 14, Art.INK, true))
		cv.add_child(cp)
	for k in fresh:
		var c: Dictionary = Store.roster[k]
		if Store.is_wild(k):
			cv.add_child(_movein(Art.critter(k, "happy", 128), "You met %s in the wild." % c["name"], "%s. It stays in the rainforest, with no terrarium." % c["animal"]))
		else:
			cv.add_child(_movein(Art.critter(k, "happy", 128), "%s moved into your room." % c["name"], "%s: %s." % [c["animal"], c["home"]["label"]]))
	if frogs:
		cv.add_child(_movein(Art.critter("F", "happy", 128), "Another frog joined the frog tank.", "One 75-litre tank fits up to four."))
	if world_done:
		var ch: Dictionary = Store.chapters[lv["world"]]
		var next_ch := int(lv["world"]) + 1
		var sub := "New for your room: %s." % ch["decor"] if ch.has("decor") else ("Next up: %s." % Store.worlds[next_ch] if next_ch < Store.worlds.size() else "That's every chapter. Thank you for playing!")
		cv.add_child(_movein(null, "%s finished." % Store.worlds[lv["world"]], sub))

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(spacer)
	var more: bool = next_lv != null
	var auto_go: bool = more and Store.data.get("auto", true)
	var secs := 3 + (1 if (not fresh.is_empty() or frogs) else 0) + (1 if world_done else 0)
	if more:
		var nb := Art.big_button("Next level in %d…" % secs if auto_go else "Next level", Art.GO, Art.GO2)
		nb.pressed.connect(func() -> void: play_level(next_lv["id"], false))
		col.add_child(nb)
		if auto_go:
			_adv_btn = nb
			_adv_left = secs
			_adv_next = next_lv
			_adv_timer.start()
	else:
		var mb := Art.big_button("Back to the map", Art.GO, Art.GO2)
		mb.pressed.connect(func() -> void:
			close_dialog()
			show_screen("levels"))
		col.add_child(mb)
	var stay := Art.soft_button("Stay here", false, true)
	stay.pressed.connect(close_dialog)
	var room := Art.soft_button("See the room", false, true)
	room.pressed.connect(func() -> void:
		close_dialog()
		show_screen("room"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	stay.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(stay)
	row.add_child(room)
	col.add_child(row)


# Endless mode's win card: the puzzle count, a step-up note, and straight on to the next puzzle.
func _show_endless_win(lv: Dictionary) -> void:
	Store.endless_solved()
	Sfx.win()
	play.render()
	var done := Store.endless_done()
	var step_now := Store.endless_step()

	_dim(0.78, false)
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 20
	col.offset_right = -20
	col.offset_top = 18
	col.offset_bottom = -18
	col.add_theme_constant_override("separation", 10)
	overlay.add_child(col)
	var ribbon := Art.panel(Art.box(Art.CORAL, 14, 6, Art.CORAL2, 14))
	ribbon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var rm := MarginContainer.new()
	_margins(rm, 12, 0, 12, 0)
	ribbon.add_child(rm)
	rm.add_child(Art.label("Everyone’s comfy!", 30, Color.WHITE, true))
	col.add_child(ribbon)

	var fam := HBoxContainer.new()
	fam.alignment = BoxContainer.ALIGNMENT_CENTER
	var seen := {}
	var cs: String = lv["critters"]
	for i in cs.length():
		if not seen.has(cs[i]):
			seen[cs[i]] = true
			fam.add_child(Art.picture(Art.critter(cs[i], "happy", 256), 92))
	col.add_child(fam)

	var card := Art.panel(Art.box(Art.CREAM, 26, 0, Color.TRANSPARENT, 16))
	col.add_child(card)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 6)
	card.add_child(cv)
	var small := Art.bold(("Endless · %s" % lv["name"]).to_upper(), 12, Art.MUTED)
	small.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(small)
	var title := Art.label("%d solved" % done, 26, Art.INK, true, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(title)
	if done >= int(Store.data["endless"]["best"]) and done > 1:
		var b := Art.bold("Your best run yet!", 14, Art.WOOD2)
		b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cv.add_child(b)
	if step_now > int(lv["step"]):
		cv.add_child(_movein(null, "Step up: %s" % Store.endless_steps[step_now]["name"], "The next puzzles are a little harder."))

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(spacer)
	var auto_go: bool = Store.data.get("auto", true)
	var secs := 3 + (1 if step_now > int(lv["step"]) else 0)
	var nb := Art.big_button("Next puzzle in %d…" % secs if auto_go else "Next puzzle", Art.GO, Art.GO2)
	nb.pressed.connect(play_endless)
	col.add_child(nb)
	if auto_go:
		_adv_btn = nb
		_adv_left = secs
		_adv_next = {"id": "endless"}
		_adv_timer.start()
	var mb := Art.soft_button("Back to the map", false, true)
	mb.pressed.connect(func() -> void:
		close_dialog()
		show_screen("levels"))
	col.add_child(mb)


func _movein(tex: Texture2D, head: String, sub: String) -> PanelContainer:
	var p := Art.panel(Art.box(Color("#e3f2dc"), 16, 0, Color.TRANSPARENT, 8))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	p.add_child(row)
	if tex:
		row.add_child(Art.picture(tex, 50))
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 0)
	v.add_child(Art.bold(head, 14, Art.INK, true))
	v.add_child(Art.bold(sub, 13, Art.MUTED, true))
	row.add_child(v)
	return p


func _adv_tick() -> void:
	_adv_left -= 1
	if _adv_left <= 0 or _adv_btn == null:
		_adv_timer.stop()
		if _adv_next != null and overlay.visible:
			play_level(_adv_next["id"], false)
		return
	_adv_btn.text = ("Next puzzle in %d…" if _adv_next is Dictionary and _adv_next.get("id") == "endless" else "Next level in %d…") % _adv_left
