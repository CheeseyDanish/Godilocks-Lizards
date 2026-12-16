# The terrarium board: a wooden tray of tiles, drawn by hand so it can animate.
# The play screen hands it the board state with show_state(); taps come back as tile_tapped.
extends Control

signal tile_tapped(r: int, c: int)

const Rules = preload("res://scripts/rules.gd")
const GAP := 6.0
const FRAME := 16.0
const MAX_TILE := 112.0
const TEX_PX := 256

var g: Array = []            # current board, Array of Arrays of one-letter Strings
var base: Array = []         # the level's starting rows, same shape
var is_move := false
var wild := false            # the wild friends chapter: a rainforest floor instead of a wooden tray
var time := "day"            # "dusk" tints the board warm orange, "night" deep blue
var hinted := {}             # "r,c" -> true
var sel_crit = null          # Vector2i or null
var moods := {}              # "r,c" -> "happy" | "wait" | "sad" | "sleep"
var badges := {}             # "r,c" -> icon key shown on an unhappy critter

var _anim := {}              # "r,c" -> {"kind": "pop" | "happy", "t": seconds}
var _pulse := -1.0
var _press = null


func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_STOP
    size_flags_horizontal = Control.SIZE_EXPAND_FILL
    size_flags_vertical = Control.SIZE_EXPAND_FILL
    resized.connect(queue_redraw)


func show_state(state: Dictionary) -> void:
    g = state["g"]
    base = state["base"]
    is_move = state["is_move"]
    wild = state.get("wild", false)
    time = state.get("time", "day")
    hinted = state["hinted"]
    sel_crit = state["sel_crit"]
    moods = state["moods"]
    badges = state["badges"]
    var pop = state.get("pop", null)
    if pop != null:
        _anim[str(pop.x) + "," + str(pop.y)] = {"kind": "pop", "t": 0.0}
    for key in state.get("fresh", []):
        _anim[key] = {"kind": "happy", "t": 0.0}
    set_process(true)
    queue_redraw()


func pulse() -> void:
    _pulse = 0.0
    set_process(true)


func _process(delta: float) -> void:
    var busy := false
    for key in _anim.keys():
        _anim[key]["t"] += delta
        var limit := 0.24 if _anim[key]["kind"] == "pop" else 0.6
        if _anim[key]["t"] >= limit:
            _anim.erase(key)
        else:
            busy = true
    if _pulse >= 0.0:
        _pulse += delta
        if _pulse > 0.7:
            _pulse = -1.0
        else:
            busy = true
    queue_redraw()
    if not busy:
        set_process(false)


# ---------- layout ----------

func rows() -> int:
    return g.size()


func cols() -> int:
    return g[0].size() if g.size() > 0 else 0


func tile_size() -> float:
    if g.is_empty():
        return 72.0
    var w := size.x - FRAME * 2 - GAP * (cols() - 1)
    var h := size.y - FRAME * 2 - GAP * (rows() - 1)
    return max(40.0, floor(min(w / cols(), h / rows(), MAX_TILE)))


func _origin(t: float) -> Vector2:
    var bw := cols() * t + (cols() - 1) * GAP + FRAME * 2
    var bh := rows() * t + (rows() - 1) * GAP + FRAME * 2
    return Vector2((size.x - bw) / 2.0, (size.y - bh) / 2.0)


func cell_rect(r: int, c: int) -> Rect2:
    var t := tile_size()
    var o := _origin(t) + Vector2(FRAME, FRAME)
    return Rect2(o + Vector2(c * (t + GAP), r * (t + GAP)), Vector2(t, t))


func cell_at(p: Vector2):
    for r in rows():
        for c in cols():
            if cell_rect(r, c).grow(GAP / 2.0).has_point(p):
                return Vector2i(r, c)
    return null


func _gui_input(event: InputEvent) -> void:
    var mb := event as InputEventMouseButton
    if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
        if mb.pressed:
            _press = cell_at(mb.position)
        else:
            var at = cell_at(mb.position)
            if at != null and at == _press:
                tile_tapped.emit(at.x, at.y)
            _press = null
        accept_event()


# ---------- drawing ----------

func _draw() -> void:
    if g.is_empty():
        return
    var t := tile_size()
    var o := _origin(t)
    var bw := cols() * t + (cols() - 1) * GAP + FRAME * 2
    var bh := rows() * t + (rows() - 1) * GAP + FRAME * 2
    var grow := 0.0
    if _pulse >= 0.0:
        grow = sin(_pulse / 0.7 * PI) * 8.0
    var tray := Rect2(o, Vector2(bw, bh)).grow(grow)
    # soft drop shadow, wooden tray with a lip, then the darker board bed
    draw_style_box(Art.box(Color(0, 0, 0, 0.22), 28), Rect2(tray.position + Vector2(0, 14), tray.size))
    if wild:
        # mossy forest floor with leaves around the edge
        draw_style_box(Art.box(_tint(Color("#4f8a37")), 24, 8, _tint(Color("#2f5a2a"))), tray)
        draw_style_box(Art.box(_tint(Color("#5b3d24")), 16), Rect2(o + Vector2(10, 10), Vector2(bw - 20, bh - 20)))
        var rng := RandomNumberGenerator.new()
        rng.seed = 7
        for i in 26:
            var t2 := rng.randf()
            var edge_p: Vector2
            if i % 2 == 0:
                edge_p = Vector2(tray.position.x + t2 * tray.size.x, tray.position.y + (4.0 if i % 4 == 0 else tray.size.y - 4.0))
            else:
                edge_p = Vector2(tray.position.x + (4.0 if i % 4 == 1 else tray.size.x - 4.0), tray.position.y + t2 * tray.size.y)
            draw_circle(edge_p, rng.randf_range(5.0, 9.0), Color("#3c6b3a") if i % 3 else Color("#79c257"))
    else:
        draw_style_box(Art.box(_tint(Color("#a8744a")), 24, 8, _tint(Art.WOOD2)), tray)
        draw_style_box(Art.box(_tint(Color("#c79a62")), 16), Rect2(o + Vector2(10, 10), Vector2(bw - 20, bh - 20)))

    # rings around the picked animal's whole body: the side tiles, then the corners
    var edge := {}
    var corner := {}
    if sel_crit != null:
        var cells: Array = Rules.body(g, sel_crit.x, sel_crit.y, Store.roster)
        for p in Rules.ring4(g, cells):
            edge[str(p.x) + "," + str(p.y)] = true
        for p in Rules.ring8(g, cells):
            if not edge.has(str(p.x) + "," + str(p.y)):
                corner[str(p.x) + "," + str(p.y)] = true

    for r in rows():
        for c in cols():
            _draw_tile(r, c, t, edge, corner)
    # big animals go on top, one picture over their whole body
    for p in Rules.critter_cells(g, Store.roster):
        var cells: Array = Rules.body(g, p.x, p.y, Store.roster)
        if cells.size() > 1:
            _draw_big(cells, t)


# board colours at dusk and night (critters and pieces keep their own colours)
func _tint(col: Color) -> Color:
    if time == "dusk":
        return col.lerp(Color("#e0703a"), 0.36)
    if time == "night":
        return col.lerp(Color("#2b3f9e"), 0.4)
    return col


func _draw_tile(r: int, c: int, t: float, edge: Dictionary, corner: Dictionary) -> void:
    var key := str(r) + "," + str(c)
    var rect := cell_rect(r, c)
    var k: String = g[r][c]
    var b: String = base[r][c]
    var given := b != "." and "RPW".contains(b) and not is_move
    var bg := Art.SAND
    var lip := Art.SAND2
    if wild:
        bg = Color("#c9a878")
        lip = Color("#9c7a4e")
    if given:
        bg = Color("#b8955f") if wild else Color("#e2c896")
    elif k == "#":
        bg = Color("#b8955f") if wild else Color("#d7bc88")
    draw_style_box(Art.box(_tint(bg), 12, 4, _tint(lip)), rect)

    # rings: the four side tiles (they set heat and light) and the corners (they count for company and water)
    var ring_col = null
    var ring_w := 3.0
    if sel_crit != null and sel_crit.x == r and sel_crit.y == c and Rules.body(g, r, c, Store.roster).size() == 1:
        ring_col = Art.CREAM
        ring_w = 4.0
    elif edge.has(key):
        ring_col = Color("#ffb347")
    elif corner.has(key):
        ring_col = Color(0.278, 0.667, 0.69, 0.9)
    if ring_col != null:
        var st := Art.ring(Color(0, 0, 0, 0), 14, ring_col, int(ring_w))
        draw_style_box(st, rect.grow(ring_w))

    if k == ".":
        _dashed_rect(rect.grow(-t * 0.22), Color("#c8a46a"), 2.0)
    else:
        var tex: Texture2D
        var scale_k := 0.92
        if Store.roster.has(Rules.kind(k)) and Rules.tiles_of(Rules.kind(k), Store.roster) > 1:
            return    # drawn whole, with its marks, by _draw_big
        if Store.roster.has(k):
            tex = Art.critter(k, moods.get(key, "wait"), TEX_PX)
            scale_k = 0.96
        elif k == "R" and time == "night":
            tex = Art.tex("piece_R_cold", TEX_PX)
        else:
            tex = Art.piece(k, TEX_PX)
        var s := 1.0
        var rot := 0.0
        if _anim.has(key):
            var a: Dictionary = _anim[key]
            if a["kind"] == "pop":
                var p: float = a["t"] / 0.24
                s = 0.6 + 0.4 * (1.0 - pow(1.0 - p, 3)) + 0.08 * sin(p * PI)
            else:
                var p: float = a["t"] / 0.6
                rot = sin(p * TAU * 2.0) * 0.12 * (1.0 - p)
                s = 1.0 + 0.1 * sin(p * PI)
        if tex:
            var sz := rect.size * scale_k
            draw_set_transform(rect.get_center(), rot, Vector2(s, s))
            draw_texture_rect(tex, Rect2(-sz / 2.0, sz), false)
            draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

    if given:
        var p := rect.position + Vector2(9.5, 9.5)
        draw_circle(p, 6.5, Color("#f5e3c0"))
        draw_circle(p, 4.5, Color("#7a4a24"))
    _draw_marks(key, rect, t)


func _dashed_rect(r: Rect2, col: Color, w: float) -> void:
    var pts := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]
    for i in 4:
        var a: Vector2 = pts[i]
        var b: Vector2 = pts[i + 1]
        var length := a.distance_to(b)
        var dir := (b - a) / length
        var d := 0.0
        while d < length:
            draw_line(a + dir * d, a + dir * min(d + 5.0, length), col, w, true)
            d += 9.0


# The hint dot and the problem badge for the tile (or big animal) with this key and rect.
func _draw_marks(key: String, rect: Rect2, t: float) -> void:
    if hinted.has(key):
        var p := rect.position + Vector2(rect.size.x - 9, 9)
        draw_circle(p, 7.0, Color.WHITE)
        draw_circle(p, 5.0, Art.GOLD)
    if badges.has(key):
        var d := t * 0.42
        var center := rect.position + Vector2(rect.size.x + 6 - d / 2.0, -6 + d / 2.0)
        draw_circle(center, d / 2.0 + 2.0, Art.INK)
        draw_circle(center, d / 2.0, Color("#fffaf0"))
        var it := Art.icon(badges[key], 96)
        if it:
            var isz := Vector2(d, d) * 0.78
            draw_texture_rect(it, Rect2(center - isz / 2.0, isz), false)


# A big animal: one picture across its whole body (turned a quarter when it lies up and down), the
# pin mark when it was given, then its hint dot and badge. Moods, marks and animations use its first tile.
func _draw_big(cells: Array, t: float) -> void:
    var first: Vector2i = cells[0]
    var key := str(first.x) + "," + str(first.y)
    var rect := cell_rect(first.x, first.y)
    for q in cells:
        rect = rect.merge(cell_rect(q.x, q.y))
    var across: bool = cells[1].x == first.x
    if sel_crit != null and sel_crit == first:
        draw_style_box(Art.ring(Color(0, 0, 0, 0), 14, Art.CREAM, 4), rect.grow(4.0))
    var tex := Art.critter(Rules.kind(g[first.x][first.y]), moods.get(key, "wait"), TEX_PX * cells.size())
    var s := 1.0
    var rot := 0.0 if across else PI / 2.0
    if _anim.has(key):
        var a: Dictionary = _anim[key]
        if a["kind"] == "pop":
            var p: float = a["t"] / 0.24
            s = 0.6 + 0.4 * (1.0 - pow(1.0 - p, 3)) + 0.08 * sin(p * PI)
        else:
            var p: float = a["t"] / 0.6
            rot += sin(p * TAU * 2.0) * 0.06 * (1.0 - p)
            s = 1.0 + 0.05 * sin(p * PI)
    if tex:
        var sz := (rect.size if across else Vector2(rect.size.y, rect.size.x)) * 0.96
        draw_set_transform(rect.get_center(), rot, Vector2(s, s))
        draw_texture_rect(tex, Rect2(-sz / 2.0, sz), false)
        draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
    var b: String = base[first.x][first.y]
    if b != "." and not is_move:
        var p := rect.position + Vector2(9.5, 9.5)
        draw_circle(p, 6.5, Color("#f5e3c0"))
        draw_circle(p, 4.5, Color("#7a4a24"))
    _draw_marks(key, rect, t)
