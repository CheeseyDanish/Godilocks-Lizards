"""The chapter plan: one chapter per animal, opened by a move-in level that introduces it.

Running this rebuilds data/levels.json from the plan below. Levels that already exist keep their
board, answer and hand-written hints; new levels get their answer and hints from levelgen.py.

    python tools/chapters.py
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import levelgen as L  # noqa: E402

# Each chapter: name, the idea it teaches, its star critter, an optional room decoration, and its levels.
# A level is either an existing id or a new one, each with a tip (the rule only, never where pieces go)
# and a nudge (the first Hint tap shows it):
#   (id, tip, nudge)
#   (id, name, mode, rows, tokens, tip, nudge, catch[, time])   time: "dusk" or "night", default day
CHAPTERS = [
    {"name": "Sol's sunny rock", "idea": "Rocks warm a critter, two make it hot", "star": "D", "levels": [
        ("sol-1", "Sol moves in", "move", ["R.R", "...", ".R."], "D",
         "Rocks on a critter's four sides warm it: one rock makes it warm, two make it hot. Sol the bearded dragon loves it hot and sunny.",
         "Count the rocks on each open spot's four sides. Corners don't count.",
         "Only one spot has two rocks on its sides. Every other spot has just one."),
        ("sol-2", "Four warm rocks", "fill", ["#.#", ".D.", "#.#"], "RRRR",
         "Now you build the home: pick a piece in the tray, then tap an empty tile. Every piece must be placed, and logs never warm anything.",
         "Four rocks, four tiles.",
         "Every piece in the tray has to go on the board. Here that's easy: four rocks, four tiles."),
        ("w1-1",
         "Water on a critter's four sides cools it, cancelling one rock each. Corners don't count.",
         "Look for tiles where water touches no critter's sides."),
        ("sol-4", "A pinned splash", "fill", ["#...", ".WD.", "R#.."], "RRRWWWW",
         "Pieces with a pin were placed for you and can't move.",
         "The pinned splash cancels one of Sol's rocks, so Sol needs one more rock than usual.",
         "One water on Sol's side cancels one rock, so every other side of Sol needs a rock."),
    ]},
    {"name": "Biscuit needs space", "idea": "Every critter needs its own space", "star": "T", "levels": [
        ("bis-1", "Two Biscuits", "move", [".R.R", "R.RW", "..WR"], "TT",
         "Biscuit the tortoise wants it hot and sunny. Tortoises live alone in the wild, so no other animal may be in the eight tiles around it.",
         "Find every hot spot first, then check which ones touch.",
         "There are three hot spots, but the middle one touches both of the others. The Biscuits take the two outer spots."),
        ("w1-2",
         "A rock can sit on the sides of two critters at once and warm both.",
         "Eight rocks for four hot critters is only enough if some rocks are shared."),
        ("w1-4",
         "Every piece in the tray must go on the board, even the water.",
         "There's more water than safe corners, so some will touch Sol. Sol then needs extra rocks."),
    ]},
    {"name": "Dune and the plants", "idea": "Plants shade, and sun lovers want none", "star": "L", "decor": "Sunny window shelf", "levels": [
        ("dune-1", "Dune moves in", "move", ["P.R.", "PP.R", "RPPR"], "L",
         "Plants on a critter's sides make shade. Sun lovers like Dune want no plants on their sides.",
         "Look for a hot spot with no plant beside it.",
         "Most warm spots here have a plant beside them. Only one is hot with no plant at all."),
        ("dune-2", "Park the plants", "fill", ["#L..", "....", "..T."], "PPPPRRRRR",
         "Every plant still has to go on the board, even when sun lovers want none.",
         "Find the tiles that touch neither tortoise's sides.",
         "The plants fill the edge tiles that touch neither tortoise's sides, and the rocks go in between."),
        ("w1-3",
         "Two sun lovers each want two rocks and no plants.",
         "Only one rock is left in the tray, and both want it."),
    ]},
    {"name": "Verdi's dappled light", "idea": "One plant on its sides makes dappled light", "star": "V", "levels": [
        ("ver-1", "Verdi moves in", "move", [".RR.", "RWRR", "PP.R"], "V",
         "Verdi the chameleon wants dappled light: exactly one plant on its sides. None is too bright, and two is too shady.",
         "Several spots are hot. Count the plants beside each one.",
         "Several spots are hot, but only one has exactly one plant beside it."),
        ("ver-2", "One is plenty", "fill", ["..VP", "....", ".#.D"], "PPPPRRRR",
         "Pinned pieces count toward a critter's needs, just like the ones you place.",
         "Verdi's pinned plant is all the shade it wants.",
         "Verdi's pinned plant is all the shade it wants, so rocks go on its other sides and the plants go far away."),
        ("ver-3", "A rock to share", "fill", ["#..#.", "#T.VR", "....."], "PRRRWWWWW",
         "Chameleons are territorial and tortoises live alone, so neither wants another animal in its eight tiles.",
         "There are only three rocks for two heat lovers.",
         "With only three rocks for two heat lovers, the tile between them has to be a rock."),
    ]},
    {"name": "Cherry's herd", "idea": "Red-foot tortoises may live together", "star": "K", "decor": "Welcome mat", "levels": [
        ("che-1", "Side by side", "move", ["RR..", "WR.R", "R.PR"], "KK",
         "Red-foot tortoises are kept in small groups, so two Cherrys may sit side by side. Any other animal nearby is still too much.",
         "Find the hot spots with exactly one plant beside them.",
         "There are exactly two spots for Cherry, and they touch. That's fine for a herd of red-foots."),
        ("w2-1",
         "Cherry wants it hot, with dappled light from one plant on its sides.",
         "One plant can shade two critters at once."),
        ("w2-2",
         "A plant on a sun lover's side is too much shade for it.",
         "Each Cherry needs a plant of its own, and Dune wants none."),
    ]},
    {"name": "Hazel keeps it warm", "idea": "Warm is one rock, not two", "star": "H", "levels": [
        ("haz-1", "Hazel moves in", "move", ["PP..", "RR.R", ".R.P"], "H",
         "Hazel the hinge-back wants it warm, not hot: exactly one rock's worth of heat, plus dappled light.",
         "Skip any spot with two rocks around it.",
         "Some spots have two rocks around them. Hazel takes the one with a single rock and a single plant."),
        ("haz-2", "Half and half", "fill", ["H.K..", "...#P", "...##"], "PRRRWWWWW",
         "Warm means one more rock than water. Hot means two or more.",
         "Hazel and Cherry can share a plant, but Cherry needs one more rock than Hazel.",
         "The one plant goes between them for both their dappled light, and Cherry takes the extra rock."),
        ("m-3",
         "When several critters move in, each one still needs its own space.",
         "The Biscuits are loners. Place them first."),
    ]},
    {"name": "Ember in the shade", "idea": "Two plants make shade. Ember can't take much heat", "star": "G", "decor": "Hanging ferns", "levels": [
        ("m-1",
         "Two or more plants on a critter's sides make shade. Ember the leopard gecko wants shade and just one rock of heat.",
         "Look for spots with exactly one rock and at least two plants."),
        ("w2-3",
         "A shared rock warms every critter it touches.",
         "That rock is plenty for Ember, but Cherry needs a second one."),
        ("m-2",
         "Sol, Ember and Hazel each need their own space.",
         "Place the critter with the fewest possible spots first."),
        ("emb-4", "Don't cook Ember", "fill", [".D.G.", "...P.", "#...T"], "PRRRRRWWWW",
         "Too much heat is as bad as too little: Ember wants exactly one rock.",
         "Ember sits right beside Sol. Share one rock with Ember and keep the rest away from it.",
         "The rock between Sol and Ember is all the heat Ember can take, so its other sides get plants."),
        ("w2-4",
         "Every critter here wants something different.",
         "Start with whoever has the fewest choices."),
        ("emb-dusk", "Ember at dusk", "move", [".P##", "PW.W", "R..R"], "G",
         "At dusk the basking lamps go off, but rocks still hold the day's heat. Leopard geckos come out to warm up on them, and light no longer matters.",
         "Ember wants exactly one rock's worth of heat. Shade doesn't matter now.",
         "The only warm spot has no plants at all. By day it would be far too bright for Ember, but after sunset that doesn't matter.",
         "dusk"),
    ]},
    {"name": "Noodle likes it mild", "idea": "Mild means rocks and water cancel out", "star": "C", "levels": [
        ("noo-1", "Noodle moves in", "move", [".PWW", "PW..", "RRWP"], "C",
         "Noodle the corn snake likes it mild: rocks and water on its sides cancel out, or there are none.",
         "Look for a shady spot with no rocks or water beside it.",
         "Only one spot is shady with no rocks or water on its sides."),
        ("noo-2", "Not too close", "fill", ["..D.", "....", "#C.#"], "PPRRRWWW",
         "A rock on two critters' sides warms both, wanted or not.",
         "Keep Sol's rocks off Noodle's sides.",
         "Noodle's two open sides both need plants, so Sol's rocks go up top."),
        ("noo-3", "Shared shade", "fill", ["...##", ".....", ".C.K."], "PPPRRWWWWWW",
         "Shade takes two plants. Dappled light takes exactly one.",
         "Noodle and Cherry can share a plant between them.",
         "The plant between them gives Cherry its dappled light and Noodle part of its shade."),
    ]},
    {"name": "Pip keeps cool", "idea": "Cool means more water than rocks", "star": "X", "levels": [
        ("pip-1", "Pip moves in", "move", ["WPWW", "PP.W", "..P."], "X",
         "Pip the crested gecko likes it cool and shady: more water than rocks on its sides.",
         "Find a spot with water and plants beside it, and no rock.",
         "Only one spot has water and plants on its sides with no rock to warm it."),
        ("pip-2", "Cool next door", "fill", [".....", "X.T.P", ".#..."], "PPRRRWWWWWW",
         "Water on two critters' sides cools both.",
         "Water between Pip and Biscuit cools them both. Biscuit can cope with three rocks.",
         "The water between them keeps Pip cool, so Biscuit takes a rock on every other side."),
        ("pip-3", "One water, two jobs", "fill", ["....", "RC.X", "..#."], "PPPPRRRW",
         "Pinned rocks warm whoever they touch, like any other rock.",
         "One water can do two jobs if it sits between Noodle and Pip.",
         "The one water goes between them: it cancels Noodle's rock and cools Pip."),
    ]},
    {"name": "Pretzel's soak", "idea": "Soakers need water in any of their eight tiles", "star": "Y", "levels": [
        ("pre-1", "Pretzel moves in", "move", ["R.PP", "PPWR", ".R.W"], "Y",
         "Pretzel the royal python soaks, so it needs water in any of its eight tiles, corners too. Water on a corner wets it without cooling it.",
         "Find a warm, shady spot with water on a corner.",
         "Only one warm, shady spot has water on its corner."),
        ("pre-2", "Corner pool", "fill", [".Y..", "W...", ".D.."], "PPRRRWWWW",
         "Soakers count water in all eight tiles, but only water on the four sides cools.",
         "Keep the water on Pretzel's corners, not its sides.",
         "The rock below Pretzel warms both it and Sol, and the pinned water on the corner gives Pretzel its soak."),
        ("pre-3", "One of each", "fill", ["##...", ".#..W", "H.Y.."], "PPPPPPPRW",
         "Sometimes the tray holds just one of a piece.",
         "Hazel and Pretzel both want to be warm, and there's one rock.",
         "The only rock sits between Hazel and Pretzel, so it warms them both."),
    ]},
    {"name": "Snap's pool", "idea": "A soaker that likes it mild", "star": "S", "levels": [
        ("m-4",
         "Snap the crocodile skink soaks and likes it mild, with dappled light.",
         "Pip and Noodle move in too. Place the fussiest critter first."),
        ("w3-1",
         "Two soakers can share one water if it's in both their eight tiles.",
         "There's only one free water, so it has to touch both soakers' tiles."),
        ("w3-2",
         "Water on a side cools a critter, and a rock can balance it.",
         "Hazel needs one more rock than water."),
    ]},
    {"name": "Moss and the frogs", "idea": "Tree frogs live in groups", "star": "F", "decor": "Pebble bath rug", "levels": [
        ("m-5",
         "White's tree frogs live in groups: each needs another frog in its eight tiles, and no other kind of animal.",
         "Find spots where two frogs can sit together."),
        ("w3-3",
         "Frogs want it mild: a rock and a water on their sides cancel out.",
         "A rock between two frogs works for both."),
        ("w3-4",
         "Pip must stay cool, while the frogs want it mild.",
         "No rock can touch Pip."),
    ]},
    {"name": "Night shift", "idea": "After sunset, rocks cool and day animals sleep", "star": "X", "levels": [
        ("ns-1", "Lights out", "move", ["PRRT", "RW..", "RRR."], "X",
         "At night the rocks have cooled and give no heat, but water still cools. Day animals like Biscuit are asleep in their hides, and nothing here would eat a tortoise.",
         "Ignore the rocks. Pip wants it cool.",
         "Two rocks touch Pip's spot, which would make it warm by day. At night they're cold, so the water alone makes it cool.",
         "night"),
        ("ns-2", "Night pond", "fill", ["...X", "T...", ".S.."], "PPPWWWWWW",
         "At night, any water on a critter's sides makes it cool. Soakers still need water somewhere in their eight tiles.",
         "Snap wants it mild, so its water has to be on a corner.",
         "Snap's sides get plants and its water sits on a corner. Pip gets water on its sides to stay cool.",
         "night"),
        ("ns-3", "Snake at sunset", "move", ["P..X", "..S.", "PW.W", "#.WW"], "C",
         "At dusk Noodle the corn snake wakes up hungry, while night animals like Pip and Snap still sleep. Young corn snakes eat small lizards, so Noodle must not be in the eight tiles of a sleeper it would eat.",
         "Find Noodle's mild spots, then cross out any beside a sleeper.",
         "Noodle has more than one mild spot, but only one is out of reach of sleeping Pip and Snap.",
         "dusk"),
        ("ns-4", "Twilight shift", "fill", [".#C..", ".....", "..#GS"], "PPRWWWWWWW",
         "Sleepers are tucked away in their hides, so awake animals don't count them as neighbours. Ember may sit right beside sleeping Snap.",
         "There's just one rock, and Ember wants it.",
         "The only rock warms Ember. Everything around Noodle stays mild, and Snap sleeps soundly beside Ember.",
         "dusk"),
    ]},
    {"name": "Wild friends", "idea": "In the rainforest, a tiny frog lives with a tarantula", "star": "A", "wild": True, "levels": [
        ("wild-1", "Burrow mates", "move", [".P.P", "W.RR", ".P.W"], "AM",
         "In the rainforest, Dot the humming frog shares a burrow with Velvet the tarantula. Each needs the other in its eight tiles.",
         "Velvet has very few warm, shady spots. Start there.",
         "Velvet has just one warm, shady spot, and Dot's only spot is right beside it."),
        ("wild-2", "Build a burrow", "fill", ["..A.", ".M..", ".W.."], "PPRRWWWWW",
         "Velvet wants it warm and shady. Dot wants it mild and damp.",
         "Plants between them shade both.",
         "The plants between them shade both. One rock warms Velvet, and the pinned water cancels the rock beside Dot."),
        ("wild-3", "Two lodgers", "move", ["RRWP", ".R.P", "..PW", "PP.P"], "AMM",
         "Two humming frogs can share one tarantula. Tarantulas never share with each other.",
         "Velvet has only one spot. Look at the tiles around it.",
         "Velvet has one spot. Two frog spots sit on either side of it, so both frogs can move in."),
        ("wild-4", "Two burrows", "fill", ["..A.", ".M..", ".MP.", "..A."], "PPPPPRRRRWW",
         "Two burrows sit side by side, and the tarantulas must stay apart.",
         "The frogs can keep each other company in the middle.",
         "The frogs keep each other company in the middle, and each tarantula gets a warm rock on its far side."),
    ]},
    {"name": "River bank", "idea": "A caiman takes up two tiles, and hunts at dusk", "star": "J", "wild": True, "levels": [
        ("rb-1", "Specs moves in", "move", ["R.#.", "W...", ".R#W"], "J",
         "Specs the spectacled caiman is two tiles long and wants it warm and sunny, with water nearby. Tap to lay it across; tap its head again to turn it.",
         "Try each open tile both ways: across and up and down.",
         "Up and down in the second column, two rocks and one water add up to warm, and no plant shades it."),
        ("rb-2", "Water at one end", "move", [".WRRP", "RW...", "...#."], "J",
         "Specs counts the tiles around its whole body: rocks along both sides add up, and water by either end is enough.",
         "Count the rocks and water along both of its tiles together.",
         "Under the two rocks, the water by its head cools it to warm, and it's close enough for a soak."),
        ("rb-3", "A loner", "move", ["RRR.W", ".WPP.", "..MAR", "RRPP."], "J",
         "Specs lives alone: no other animal may be in the tiles around it. And Dot the frog is on its menu.",
         "Find the warm, sunny spots first, then check who is next door.",
         "Lying across the third row is warm and sunny too, but it puts Specs right beside Dot. Up and down in the left column keeps them apart."),
        ("rb-4", "Good neighbours", "fill", ["J1J1RW.", ".RRPR", "..AMP", "RW..W"], "PPPPPW",
         "Specs, Dot and Velvet share this riverbank. Make all three comfy.",
         "Start with Specs: count the rocks already touching it.",
         "Two rocks would make Specs too hot, so water goes beside it, and plants shade Dot and Velvet."),
        ("rb-5", "Sleeping beside a hunter", "move", ["WPRWR", "J1J1R#W", "R.#.."], "AMM",
         "At dusk Specs wakes up to hunt while Dot and Velvet sleep. Sleepers aren't company, but a sleeping frog still can't be next to a hunter.",
         "Which sleeper is safe beside Specs?",
         "Caimans don't eat tarantulas, so Velvet sleeps right beside Specs, and the frogs sleep at the far end.",
         "dusk"),
        ("rb-6", "Two caimans", "move", ["W##W", "..WW", "..R.", ".#R."], "JJ",
         "Caimans keep apart too: neither may be in the tiles around the other.",
         "Find every warm, sunny spot with water nearby.",
         "There are just two: one lying across and one up and down, and they're far enough apart."),
    ]},
]


def build():
    old = L.load_levels()
    by_id = {l["id"]: l for l in old["levels"]}
    worlds = []
    levels = []
    for wi, ch in enumerate(CHAPTERS):
        w = {k: ch[k] for k in ("name", "idea", "star") }
        for k in ("decor", "wild"):
            if k in ch:
                w[k] = ch[k]
        worlds.append(w)
        for item in ch["levels"]:
            if len(item) == 3:
                lid, tip, nudge = item
                l = dict(by_id[lid])
                l["world"] = wi
                l["tip"] = tip
                l["nudge"] = nudge
                if lid in ("m-1",):
                    l["name"] = "Ember moves in"
                if lid == "m-4":
                    l["name"] = "Snap moves in"
                if lid == "m-5":
                    l["name"] = "Moss moves in"
                levels.append(l)
                continue
            lid, name, mode, rows, tokens, tip, nudge, catch = item[:8]
            l = {"id": lid, "world": wi, "name": name}
            if mode == "move":
                l["mode"] = "move"
            if len(item) > 8:
                l["time"] = item[8]
            l.update({"rows": rows, "tokens": tokens, "tip": tip, "nudge": nudge, "catch": catch})
            if ch.get("wild"):
                l["wild"] = True
            sol, hints = (L.move_hints if mode == "move" else L.fill_hints)(l)
            l["solution"] = sol
            l["critters"] = L.critters_of(sol)
            l["hints"] = hints
            levels.append(l)
    L.save_levels({"worlds": worlds, "levels": levels})
    print(len(worlds), "chapters,", len(levels), "levels")


if __name__ == "__main__":
    build()
