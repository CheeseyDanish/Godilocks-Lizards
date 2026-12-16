# Warm Spot rules (v2), the same as web/src/rules.js and critter-puzzle/v2/v2.py.
# A board is an Array of rows; each row is an Array of tile Strings:
# "." open, "#" log, "R" rock, "P" plant, "W" water, any roster letter = critter.
# A big animal's tiles carry its letter and a number: "J1" "J1" is one 2-tile caiman, "J2" "J2" another.
extends RefCounted


static func band(t: int) -> String:
	if t >= 2:
		return "Hot"
	if t == 1:
		return "Warm"
	if t == 0:
		return "Mild"
	return "Cool"


static func light(p: int) -> String:
	if p == 0:
		return "Sun"
	if p == 1:
		return "Dappled"
	return "Shade"


static func nb4(h: int, w: int, r: int, c: int) -> Array:
	var out: Array = []
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var a: int = r + d.x
		var b: int = c + d.y
		if a >= 0 and a < h and b >= 0 and b < w:
			out.append(Vector2i(a, b))
	return out


static func nb8(h: int, w: int, r: int, c: int) -> Array:
	var out: Array = []
	for a in range(r - 1, r + 2):
		for b in range(c - 1, c + 2):
			if (a != r or b != c) and a >= 0 and a < h and b >= 0 and b < w:
				out.append(Vector2i(a, b))
	return out


# A tile is one character, plus any digits right after it: "J1J1.R" -> "J1", "J1", ".", "R".
static func grid_from_rows(rows: Array) -> Array:
	var g: Array = []
	for row in rows:
		var s := String(row)
		var line: Array = []
		var i := 0
		while i < s.length():
			var j := i + 1
			while j < s.length() and s[j] >= "0" and s[j] <= "9":
				j += 1
			line.append(s.substr(i, j - i))
			i = j
		g.append(line)
	return g


# The animal (or piece) a tile holds: "J1" -> "J".
static func kind(t: String) -> String:
	return t.substr(0, 1)


static func tiles_of(k: String, roster: Dictionary) -> int:
	return int(roster[k].get("tiles", 1)) if roster.has(k) else 1


# Every tile of the animal on (r, c), in reading order. One tile unless it is a big animal.
static func body(g: Array, r: int, c: int, roster: Dictionary) -> Array:
	var t: String = g[r][c]
	if tiles_of(kind(t), roster) == 1 or t == kind(t):
		return [Vector2i(r, c)]
	var out: Array = []
	for a in g.size():
		for b in g[a].size():
			if g[a][b] == t:
				out.append(Vector2i(a, b))
	return out


static func _ring(g: Array, cells: Array, eight: bool) -> Array:
	var h := g.size()
	var w: int = g[0].size()
	var out: Array = []
	for p in cells:
		for q in (nb8(h, w, p.x, p.y) if eight else nb4(h, w, p.x, p.y)):
			if not cells.has(q) and not out.has(q):
				out.append(q)
	out.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x < b.x or (a.x == b.x and a.y < b.y))
	return out


# The tiles touching a side of any of these cells (the cells themselves left out).
static func ring4(g: Array, cells: Array) -> Array:
	return _ring(g, cells, false)


# The tiles around these cells, corners included (the cells themselves left out).
static func ring8(g: Array, cells: Array) -> Array:
	return _ring(g, cells, true)


# The distinct animals on these cells: a caiman's two tiles count once.
static func animals_in(g: Array, cells: Array, roster: Dictionary = {}) -> Array:
	var out: Array = []
	for p in cells:
		var t: String = g[p.x][p.y]
		var k := kind(t)
		var is_animal: bool = roster.has(k) if not roster.is_empty() else (k != "." and k != "#" and k != "R" and k != "P" and k != "W")
		if is_animal and not out.has(t):
			out.append(t)
	return out


# The tiles around the whole animal on (r, c).
static func around8(g: Array, r: int, c: int, roster: Dictionary) -> Array:
	return ring8(g, body(g, r, c, roster))


# The ways animal k can lie with its first tile on the open tile (r, c): one way for a one-tile animal,
# across (to the right) or up and down (downward) for a 2-tile one. Each way is an Array of cells.
static func placements(g: Array, k: String, r: int, c: int, roster: Dictionary) -> Array:
	if g[r][c] != ".":
		return []
	var n := tiles_of(k, roster)
	if n == 1:
		return [[Vector2i(r, c)]]
	var out: Array = []
	for d in [Vector2i(0, 1), Vector2i(1, 0)]:
		var cells: Array = []
		var fits := true
		for i in n:
			var q: Vector2i = Vector2i(r, c) + d * i
			if q.x >= g.size() or q.y >= g[0].size() or g[q.x][q.y] != ".":
				fits = false
				break
			cells.append(q)
		if fits:
			out.append(cells)
	return out


# The tile label for a new animal k: k itself for a one-tile animal, else k plus the lowest number
# not already on the board.
static func next_label(g: Array, k: String, roster: Dictionary) -> String:
	if tiles_of(k, roster) == 1:
		return k
	var n := 1
	while true:
		var label := "%s%d" % [k, n]
		var used := false
		for line in g:
			if line.has(label):
				used = true
				break
		if not used:
			return label
		n += 1
	return k


static func put(g: Array, cells: Array, k: String, roster: Dictionary) -> String:
	var label := next_label(g, k, roster)
	for q in cells:
		g[q.x][q.y] = label
	return label


static func lift(g: Array, cells: Array) -> void:
	for q in cells:
		g[q.x][q.y] = "."


# True when sol has the same thing on (r, c) as g: the same kind and, for a big animal, its other
# tiles in the same places (the numbers may differ).
static func same_at(g: Array, sol: Array, r: int, c: int, roster: Dictionary) -> bool:
	if kind(g[r][c]) != kind(sol[r][c]):
		return false
	if tiles_of(kind(sol[r][c]), roster) == 1:
		return g[r][c] == sol[r][c]
	return body(g, r, c, roster) == body(sol, r, c, roster)


# Problems with numbered tiles: only big animals carry numbers, and each number marks exactly as many
# tiles as the animal has, in one straight touching line. Empty when the rows are fine.
static func label_errors(rows: Array, roster: Dictionary) -> Array:
	var g := grid_from_rows(rows)
	var errs: Array = []
	var seen := {}
	for r in g.size():
		for c in g[r].size():
			var t: String = g[r][c]
			var k := kind(t)
			if not roster.has(k):
				if t != k:
					errs.append("%s at %d,%d: only animals carry numbers" % [t, r, c])
				continue
			if tiles_of(k, roster) == 1:
				if t != k:
					errs.append("%s at %d,%d: %s takes one tile, so it has no number" % [t, r, c, k])
			elif t == k:
				errs.append("%s at %d,%d: a big animal needs a number" % [t, r, c])
			else:
				if not seen.has(t):
					seen[t] = []
				seen[t].append(Vector2i(r, c))
	for t in seen.keys():
		var cells: Array = seen[t]
		var n := tiles_of(kind(t), roster)
		var r0: int = cells[0].x
		var c0: int = cells[0].y
		var across := true
		var down := true
		for i in cells.size():
			if cells[i] != Vector2i(r0, c0 + i):
				across = false
			if cells[i] != Vector2i(r0 + i, c0):
				down = false
		if cells.size() != n or not (across or down):
			errs.append("%s: needs %d tiles in a straight touching line" % [t, n])
	return errs


static func rows_from_grid(g: Array) -> Array:
	var rows: Array = []
	for line in g:
		rows.append("".join(PackedStringArray(line)))
	return rows


static func _count(arr: Array, x: String) -> int:
	var n := 0
	for v in arr:
		if v == x:
			n += 1
	return n


const SIZE_RANK := {"tiny": 0, "small": 1, "medium": 2, "big": 3}


# Day: everyone is up. Dusk: only the twilight animals. Night: only the night animals.
static func awake(crit: Dictionary, time: String) -> bool:
	return time == "day" or String(crit.get("active", "day")) == time


# pred would eat prey: it is in pred's diet, small enough, and not an animal pred spares.
static func is_prey(pred: Dictionary, prey: Dictionary, letter: String) -> bool:
	var eats: String = pred.get("eats", "")
	var kinds: String = pred.get("prey", "")
	if eats == "" or kinds == "":
		return false
	return int(SIZE_RANK[prey.get("size", "big")]) <= int(SIZE_RANK[eats]) \
		and Array(kinds.split(" ")).has(prey.get("type", "")) \
		and not String(pred.get("spares", "")).contains(letter)


# Status of the critter at (r, c) at this time of day.
# complete = every tile around it is filled (for the "delayed faces" setting).
static func status(g: Array, r: int, c: int, roster: Dictionary, time: String = "day") -> Dictionary:
	var me := kind(g[r][c])
	var crit: Dictionary = roster[me]
	# everything is counted around the whole body (one tile for most animals)
	var cells := body(g, r, c, roster)
	var around := ring8(g, cells)
	var n4: Array = []
	for p in ring4(g, cells):
		n4.append(g[p.x][p.y])
	var n8: Array = []
	for p in around:
		n8.append(g[p.x][p.y])
	# awake neighbours: sleepers are tucked in their hides, so they aren't company and don't hunt
	var up: Array = []
	for t in animals_in(g, around, roster):
		var x := kind(t)
		if awake(roster[x], time):
			up.append(x)
	var safe := true
	for x in up:
		if is_prey(roster[x], crit, me):
			safe = false
	if not awake(crit, time):
		return {"heat": "", "light": "", "heat_ok": true, "light_ok": true, "soak_ok": true,
			"social_ok": true, "safe_ok": safe, "asleep": true, "complete": not n8.has("."), "ok": safe}
	var rocks := 0 if time == "night" else _count(n4, "R")
	var heat := band(rocks - _count(n4, "W"))
	var lt := light(_count(n4, "P"))
	# company: every awake neighbour must be a kind it likes, and if it needs company, one must be there
	var likes: String = crit.get("likes", "")
	var must: String = crit.get("must", "")
	var social_ok := true
	var has_must := must == ""
	for x in up:
		if not likes.contains(x):
			social_ok = false
		if must.contains(x):
			has_must = true
	social_ok = social_ok and has_must
	var s := {
		"heat": heat,
		"light": lt,
		"heat_ok": heat == crit["heat"],
		"light_ok": time != "day" or lt == crit["light"],
		"soak_ok": (not crit["soaker"]) or n8.has("W"),
		"social_ok": social_ok,
		"safe_ok": safe,
		"asleep": false,
		"complete": not n8.has("."),
	}
	s["ok"] = s["heat_ok"] and s["light_ok"] and s["soak_ok"] and s["social_ok"] and safe
	return s


# One cell per animal: its first tile in reading order.
static func critter_cells(g: Array, roster: Dictionary) -> Array:
	var out: Array = []
	var seen := {}
	for r in g.size():
		for c in g[r].size():
			var t: String = g[r][c]
			if roster.has(kind(t)) and not seen.has(t):
				if t != kind(t):
					seen[t] = true
				out.append(Vector2i(r, c))
	return out


static func is_solved(g: Array, roster: Dictionary, time: String = "day") -> bool:
	for line in g:
		if line.has("."):
			return false
	for p in critter_cells(g, roster):
		if not status(g, p.x, p.y, roster, time)["ok"]:
			return false
	return true


# Backtracking solver: up to `limit` solutions, each an Array of row Strings.
static func solve(rows: Array, tokens: String, roster: Dictionary, limit: int = 2, time: String = "day") -> Array:
	var g := grid_from_rows(rows)
	var h := g.size()
	var w: int = g[0].size()
	var empty: Array = []
	for r in h:
		for c in w:
			if g[r][c] == ".":
				empty.append(Vector2i(r, c))
	var sup := {}
	for i in tokens.length():
		var t := tokens[i]
		sup[t] = int(sup.get(t, 0)) + 1
	var order := {}
	for i in empty.size():
		order[empty[i]] = i
	var check_at := {}
	for r in h:
		for c in w:
			if g[r][c] == "#":
				continue
			var m: int = order.get(Vector2i(r, c), -1)
			# a big animal pinned on the board is checked once everything around its whole body is set
			var near: Array = nb8(h, w, r, c)
			if roster.has(kind(g[r][c])):
				near = around8(g, r, c, roster)
			for p in near:
				if order.has(p):
					m = max(m, order[p])
			if not check_at.has(m):
				check_at[m] = []
			check_at[m].append(Vector2i(r, c))
	var st := {"g": g, "empty": empty, "sup": sup, "check_at": check_at, "roster": roster, "limit": limit, "time": time, "out": []}
	for p in check_at.get(-1, []):
		if not _cell_ok(st, p):
			return []
	_rec(st, 0)
	return st["out"]


static func _cell_ok(st: Dictionary, p: Vector2i) -> bool:
	var g: Array = st["g"]
	if not st["roster"].has(kind(g[p.x][p.y])):
		return true
	return status(g, p.x, p.y, st["roster"], st["time"])["ok"]


static func _rec(st: Dictionary, i: int) -> void:
	var out: Array = st["out"]
	if out.size() >= int(st["limit"]):
		return
	var empty: Array = st["empty"]
	var g: Array = st["g"]
	if i == empty.size():
		out.append(rows_from_grid(g))
		return
	var p: Vector2i = empty[i]
	var sup: Dictionary = st["sup"]
	for k in sup.keys():
		if int(sup[k]) == 0:
			continue
		sup[k] = int(sup[k]) - 1
		g[p.x][p.y] = k
		var ok := true
		for q in st["check_at"].get(i, []):
			if not _cell_ok(st, q):
				ok = false
				break
		if ok:
			_rec(st, i + 1)
		sup[k] = int(sup[k]) + 1
		g[p.x][p.y] = "."


# Move-in levels: the habitat is fixed and the player places the critters.
# Empty ground may stay empty. Solved when every token is placed and every critter is comfy.
# pinned: critters already in the level's rows (they don't come from the tray).
static func solved_move(g: Array, roster: Dictionary, tokens: String, time: String = "day", pinned: int = 0) -> bool:
	var cs := critter_cells(g, roster)
	if cs.size() != tokens.length() + pinned:
		return false
	for p in cs:
		if not status(g, p.x, p.y, roster, time)["ok"]:
			return false
	return true


static func solve_move(rows: Array, tokens: String, roster: Dictionary, limit: int = 2, time: String = "day") -> Array:
	var g := grid_from_rows(rows)
	var ts: Array = []
	for i in tokens.length():
		ts.append(tokens[i])
	ts.sort()
	var open: Array = []
	for r in g.size():
		for c in g[r].size():
			if g[r][c] == ".":
				open.append(Vector2i(r, c))
	var st := {"g": g, "ts": ts, "open": open, "roster": roster, "tokens": tokens, "limit": limit, "time": time, "pinned": critter_cells(g, roster).size(), "out": []}
	_rec_move(st, 0, -1)
	return st["out"]


static func _rec_move(st: Dictionary, i: int, from: int) -> void:
	var out: Array = st["out"]
	if out.size() >= int(st["limit"]):
		return
	var g: Array = st["g"]
	var ts: Array = st["ts"]
	if i == ts.size():
		if solved_move(g, st["roster"], st["tokens"], st["time"], st["pinned"]):
			out.append(rows_from_grid(g))
		return
	var open: Array = st["open"]
	var start := 0
	if i > 0 and ts[i - 1] == ts[i]:
		start = from + 1
	for j in range(start, open.size()):
		var p: Vector2i = open[j]
		for cells in placements(g, ts[i], p.x, p.y, st["roster"]):
			put(g, cells, ts[i], st["roster"])
			var s := status(g, p.x, p.y, st["roster"], st["time"])
			# heat, light and water come from the fixed terrain, so check them now; company is checked at the end
			if s["heat_ok"] and s["light_ok"] and s["soak_ok"]:
				_rec_move(st, i + 1, j)
			lift(g, cells)
