# Words shared by the screens. Same text as the web version (web/src/app.js).
extends RefCounted

const LIGHT_WORDS := {"Sun": "Full sun", "Dappled": "Dappled", "Shade": "Shade"}
const ACTIVE := {"day": "Awake by day", "dusk": "Wakes at dusk", "night": "Awake at night"}
# What each kind of company rule is called on chips and care cards.
const COMPANY_CHIP := {"solo": "Alone", "group": "Frog friend", "herd": "Own kind ok", "friends": "Burrow mate"}
const COMPANY_LINE := {
    "solo": "Lives alone",
    "group": "Lives in a small group of its own kind",
    "herd": "Can share a big home with its own kind, never other species",
    "friends": "In the wild it shares a burrow with its partner species",
}
const PIECE_NAME := {"R": "rock", "P": "plant", "W": "water", "#": "log", ".": "empty"}


static func cap(s: String) -> String:
    return s.substr(0, 1).to_upper() + s.substr(1)


static func plural(n: int, one: String, many: String) -> String:
    return one if n == 1 else many
