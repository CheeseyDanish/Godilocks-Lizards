# Store (autoload): level and critter data, plus saved progress.
# Progress is kept in user://warmspot.json, in the same shape as the web version's save.
extends Node

const Rules = preload("res://scripts/rules.gd")
const SAVE_PATH := "user://warmspot.json"

var worlds: Array = []       # chapter names
var chapters: Array = []     # chapter details: name, idea, star critter, decor, wild
var levels: Array = []
var by_id := {}
var roster := {}
var data := {}
var endless_steps: Array = []   # endless mode: steps of puzzles, easiest first
var endless_per_step := 3       # puzzles solved before the next step


func _ready() -> void:
    _load_data()
    _load_save()


func _read_json(path: String) -> Variant:
    var f := FileAccess.open(path, FileAccess.READ)
    if f:
        return JSON.parse_string(f.get_as_text())
    var res = load(path)
    if res is JSON:
        return res.data
    push_error("Could not read " + path)
    return null


func _load_data() -> void:
    var lv: Dictionary = _read_json("res://data/levels.json")
    var cr: Dictionary = _read_json("res://data/critters.json")
    chapters = []
    worlds = []
    for w in lv["worlds"]:
        var ch: Dictionary = w if w is Dictionary else {"name": String(w), "idea": ""}
        chapters.append(ch)
        worlds.append(String(ch["name"]))
    levels = []
    for l in lv["levels"]:
        var d := _tidy(l)
        levels.append(d)
        by_id[d["id"]] = d
    endless_steps = []
    if FileAccess.file_exists("res://data/endless.json") or ResourceLoader.exists("res://data/endless.json"):
        var en: Dictionary = _read_json("res://data/endless.json")
        endless_per_step = int(en.get("per_step", 3))
        for st in en["steps"]:
            var ls: Array = []
            for l in st["levels"]:
                ls.append(_tidy(l))
            endless_steps.append({"name": String(st["name"]), "levels": ls})
    roster = {}
    for k in cr.keys():
        var c: Dictionary = cr[k]
        c["world"] = int(c["world"])
        # an animal whose chapter isn't in the game yet isn't listed anywhere
        if c["world"] >= worlds.size():
            continue
        c["home"]["w"] = float(c["home"]["w"])
        c["home"]["h"] = float(c["home"]["h"])
        for key in ["likes", "must", "size", "eats", "prey", "spares", "diet", "diet_src"]:
            if not c.has(key):
                c[key] = "big" if key == "size" else ""
        c["tiles"] = int(c.get("tiles", 1))
        roster[k] = c


# Numbers read from JSON come back as floats: make the level's whole numbers whole again.
func _tidy(l: Dictionary) -> Dictionary:
    var d: Dictionary = l
    d["world"] = int(d.get("world", -1))
    if d.has("step"):
        d["step"] = int(d["step"])
    var hints: Array = []
    for h in d.get("hints", []):
        hints.append([int(h[0]), int(h[1]), int(h[2]), String(h[3]) if h.size() > 3 else ""])
    d["hints"] = hints
    return d


func blank() -> Dictionary:
    return {
        "v": 2, "solved": {}, "boards": {}, "cur": levels[0]["id"], "faces": "live",
        "sound": true, "seen_help": false, "time": "auto", "auto": true, "hints_used": 0,
        "endless": {"done": 0, "best": 0, "recent": [], "lv": null},
    }


func _load_save() -> void:
    data = blank()
    if not FileAccess.file_exists(SAVE_PATH):
        return
    var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
    if not f:
        return
    var s = JSON.parse_string(f.get_as_text())
    if s is Dictionary and int(s.get("v", 0)) == 2:
        for k in s.keys():
            data[k] = s[k]
    if not data["endless"] is Dictionary or not data["endless"].has("done"):
        data["endless"] = blank()["endless"]
    by_id.erase("endless")
    if data["endless"]["lv"] is Dictionary:
        by_id["endless"] = _tidy(data["endless"]["lv"])
    # forget levels that no longer exist
    for id in data["solved"].keys():
        if not by_id.has(id):
            data["solved"].erase(id)
    for id in data["boards"].keys():
        if not by_id.has(id):
            data["boards"].erase(id)
    if not by_id.has(data["cur"]):
        data["cur"] = levels[0]["id"]


func persist() -> void:
    var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
    if f:
        f.store_string(JSON.stringify(data))


func wipe() -> void:
    var keep := {"faces": data["faces"], "sound": data["sound"], "auto": data["auto"]}
    data = blank()
    for k in keep.keys():
        data[k] = keep[k]
    data["seen_help"] = true
    by_id.erase("endless")
    persist()


func is_solved_id(id: String) -> bool:
    return data["solved"].has(id)


func solved_count() -> int:
    return data["solved"].size()


func world_levels(w: int) -> Array:
    var out: Array = []
    for l in levels:
        if int(l["world"]) == w:
            out.append(l)
    return out


func next_of(l: Dictionary):
    var i := levels.find(l)
    var n = levels[i + 1] if i + 1 < levels.size() else null
    if n == null:
        for x in levels:
            if not is_solved_id(x["id"]):
                n = x
                break
    if n == null or n == l:
        return null
    return n


func next_up() -> Dictionary:
    for l in levels:
        if not is_solved_id(l["id"]) and l["id"] == data["cur"]:
            return l
    for l in levels:
        if not is_solved_id(l["id"]):
            return l
    return by_id.get(data["cur"], levels[0])


# Critters that have moved into the room: every critter of every solved level.
func moved_in(ids = null) -> Dictionary:
    var src: Array = ids if ids is Array else data["solved"].keys()
    var s := {}
    for id in src:
        if by_id.has(id):
            var cs: String = by_id[id]["critters"]
            for i in cs.length():
                s[cs[i]] = true
    return s


func is_wild(k: String) -> bool:
    return bool(roster[k].get("wild", false))


# Pets only: the critters that get a home in the habitat room.
func pet_count() -> int:
    var n := 0
    for k in roster.keys():
        if not is_wild(k):
            n += 1
    return n


func roster_order() -> Array:
    var keys: Array = roster.keys()
    var tmp: Array = []
    for i in keys.size():
        tmp.append([int(roster[keys[i]]["world"]), i, keys[i]])
    tmp.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
    var out: Array = []
    for t in tmp:
        out.append(t[2])
    return out


# ---------- endless mode ----------

func endless_unlocked() -> bool:
    if endless_steps.is_empty():
        return false
    for l in world_levels(0):
        if not is_solved_id(l["id"]):
            return false
    return true


func endless_done() -> int:
    return int(data["endless"]["done"])


func endless_step() -> int:
    return mini(floori(float(endless_done()) / endless_per_step), endless_steps.size() - 1)


# The puzzle in progress, or a fresh one from the current step.
func endless_current() -> Dictionary:
    if by_id.has("endless") and data["endless"]["lv"] is Dictionary:
        return by_id["endless"]
    return endless_new()


func endless_new() -> Dictionary:
    var e: Dictionary = data["endless"]
    var si := endless_step()
    var pool: Array = endless_steps[si]["levels"]
    var recent: Array = e["recent"]
    var fresh: Array = []
    for l in pool:
        if not recent.has(l["id"]):
            fresh.append(l)
    if fresh.is_empty():
        fresh = pool
    var src: Dictionary = fresh[randi() % fresh.size()]
    var lv: Dictionary = src.duplicate(true)
    lv["from"] = src["id"]
    lv["id"] = "endless"
    lv["endless"] = true
    lv["name"] = "Puzzle %d" % (endless_done() + 1)
    recent.append(src["id"])
    while recent.size() > 12:
        recent.pop_front()
    e["lv"] = lv
    data["boards"].erase("endless")
    by_id["endless"] = lv
    persist()
    return lv


# A puzzle was solved: count it, and deal the next one.
func endless_solved() -> void:
    var e: Dictionary = data["endless"]
    e["done"] = endless_done() + 1
    e["best"] = maxi(int(e["best"]), endless_done())
    e["lv"] = null
    data["boards"].erase("endless")
    endless_new()


func endless_restart() -> void:
    data["endless"]["done"] = 0
    data["endless"]["lv"] = null
    data["boards"].erase("endless")
    by_id.erase("endless")
    persist()
