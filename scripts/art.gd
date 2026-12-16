# Art (autoload): turns the SVG pictures in art_data.gd into textures, and holds the
# colours, fonts and small widget helpers that every screen shares.
extends Node

const ArtData = preload("res://scripts/art_data.gd")
const ArtWild = preload("res://scripts/art_wild.gd")

const BG := Color("#2c4a38")
const BG_TOP := Color("#3f6d50")
const BG_BOTTOM := Color("#1f3a2b")
const CREAM := Color("#fbf1dc")
const SAND := Color("#ecd6a6")
const SAND2 := Color("#e2c58c")
const WOOD := Color("#8b5a34")
const WOOD2 := Color("#6b4226")
const WOODL := Color("#9b6a3f")
const INK := Color("#2b2118")
const MUTED := Color("#6d5a45")
const CORAL := Color("#ee6a50")
const CORAL2 := Color("#c9503a")
const GO := Color("#5cb85c")
const GO2 := Color("#3e8a3e")
const GOLD := Color("#ffd27a")
const TEAL := Color("#2f8f94")
const GOOD := Color("#3f8f3a")
const BAD := Color("#c84b31")
const LINE := Color("#d9c49a")
const SOFT := Color(0.984, 0.945, 0.863, 0.16)

var font_body: Font
var font_bold: Font
var font_head: Font
var theme: Theme

var _cache := {}
var _size_re := RegEx.new()


func _ready() -> void:
    _size_re.compile('width="([0-9.]+)"')
    var nunito: FontFile = load("res://fonts/Nunito.ttf")
    var fredoka: FontFile = load("res://fonts/Fredoka.ttf")
    font_body = _weight(nunito, 700)
    font_bold = _weight(nunito, 850)
    font_head = _weight(fredoka, 600)
    theme = Theme.new()
    theme.default_font = font_body
    theme.default_font_size = 16
    theme.set_color("font_color", "Label", CREAM)
    theme.set_font("bold_font", "RichTextLabel", font_bold)
    theme.set_font("normal_font", "RichTextLabel", font_body)
    theme.set_color("default_color", "RichTextLabel", INK)
    var empty := StyleBoxEmpty.new()
    for k in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
        theme.set_stylebox(k, "Button", empty)
    theme.set_stylebox("panel", "ScrollContainer", empty)
    theme.set_constant("separation", "VBoxContainer", 8)
    theme.set_constant("separation", "HBoxContainer", 8)


func _weight(f: FontFile, w: int) -> Font:
    var v := FontVariation.new()
    v.base_font = f
    var tag := TextServerManager.get_primary_interface().name_to_tag("wght")
    v.variation_opentype = {tag: w}
    return v


# ---------- pictures ----------

func has(key: String) -> bool:
    return ArtData.SVG.has(key) or ArtWild.SVG.has(key)


# A texture for one picture, drawn `px` pixels wide (cached).
func tex(key: String, px: int = 192) -> Texture2D:
    var ck := key + "@" + str(px)
    if _cache.has(ck):
        return _cache[ck]
    if not has(key):
        push_warning("No picture called " + key)
        return null
    var svg: String = ArtData.SVG[key] if ArtData.SVG.has(key) else ArtWild.SVG[key]
    var base := 256.0
    var m := _size_re.search(svg)
    if m:
        base = float(m.get_string(1))
    var img := Image.new()
    var err := img.load_svg_from_string(svg, float(px) / base)
    if err != OK:
        push_warning("Could not draw " + key)
        return null
    img.generate_mipmaps()
    var t := ImageTexture.create_from_image(img)
    _cache[ck] = t
    return t



func critter(k: String, mood: String = "wait", px: int = 192) -> Texture2D:
    return tex(k + "_" + mood, px)


func piece(k: String, px: int = 192) -> Texture2D:
    return tex("piece_" + ("log" if k == "#" else k), px)


func icon(name: String, px: int = 96) -> Texture2D:
    return tex(name, px)


# ---------- widgets ----------

func box(bg: Color, radius: int = 16, lip: int = 0, lip_col: Color = Color(0, 0, 0, 0.25), pad: int = 0) -> StyleBoxFlat:
    var s := StyleBoxFlat.new()
    s.bg_color = bg
    s.set_corner_radius_all(radius)
    s.corner_detail = 10
    s.anti_aliasing = true
    if lip > 0:
        s.border_width_bottom = lip
        s.border_color = lip_col
    s.set_content_margin_all(pad)
    return s


func ring(bg: Color, radius: int, border: Color, width: int) -> StyleBoxFlat:
    var s := box(bg, radius)
    s.set_border_width_all(width)
    s.border_color = border
    return s


func label(text: String, size: int = 16, col: Color = CREAM, head: bool = false, wrap: bool = false) -> Label:
    var l := Label.new()
    l.text = text
    l.add_theme_font_size_override("font_size", size)
    l.add_theme_color_override("font_color", col)
    l.add_theme_font_override("font", font_head if head else font_body)
    if wrap:
        l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    return l


func bold(text: String, size: int = 16, col: Color = CREAM, wrap: bool = false) -> Label:
    var l := label(text, size, col, false, wrap)
    l.add_theme_font_override("font", font_bold)
    return l


func rich(bb: String, size: int = 15, col: Color = INK) -> RichTextLabel:
    var r := RichTextLabel.new()
    r.bbcode_enabled = true
    r.fit_content = true
    r.scroll_active = false
    r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    r.add_theme_font_size_override("normal_font_size", size)
    r.add_theme_font_size_override("bold_font_size", size)
    r.add_theme_color_override("default_color", col)
    r.mouse_filter = Control.MOUSE_FILTER_IGNORE
    r.text = bb
    return r


# Turns the small HTML used in the level tips into BBCode.
func bb(html: String) -> String:
    return html.replace("<b>", "[color=#c9503a][b]").replace("</b>", "[/b][/color]")


func _style_button(b: Button, normal: StyleBox, pressed: StyleBox, font_col: Color, size: int, head: bool) -> void:
    b.add_theme_stylebox_override("normal", normal)
    b.add_theme_stylebox_override("hover", normal)
    b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
    b.add_theme_stylebox_override("pressed", pressed)
    b.add_theme_stylebox_override("hover_pressed", pressed)
    b.add_theme_stylebox_override("disabled", normal)
    for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color", "font_disabled_color"]:
        b.add_theme_color_override(k, font_col)
    b.add_theme_font_size_override("font_size", size)
    b.add_theme_font_override("font", font_head if head else font_bold)
    b.focus_mode = Control.FOCUS_NONE
    b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


# Big rounded button with a darker lip, like the web version's .big
func big_button(text: String, col: Color = CORAL, lip: Color = CORAL2) -> Button:
    var b := Button.new()
    b.text = text
    b.custom_minimum_size = Vector2(0, 64)
    var n := box(col, 32, 6, lip)
    var p := box(col, 32, 2, lip)
    p.content_margin_top = 4
    _style_button(b, n, p, Color.WHITE, 26, true)
    return b


# Soft pill button for secondary choices.
func soft_button(text: String, on_cream: bool = false, solid: bool = false) -> Button:
    var b := Button.new()
    b.text = text
    b.custom_minimum_size = Vector2(0, 48)
    var bg := Color("#efe0bf") if on_cream else SOFT
    if solid and not on_cream:
        bg = Color("#1f3027").lerp(CREAM, 0.16)
    var n := box(bg, 24)
    n.content_margin_left = 18
    n.content_margin_right = 18
    var p: StyleBoxFlat = n.duplicate()
    p.bg_color = bg.darkened(0.08)
    _style_button(b, n, p, INK if on_cream else CREAM, 16, false)
    return b


# Round cream button with an icon, like the web version's .rb
func round_button(icon_key: String, size: int = 48, tint: Color = INK) -> Button:
    var b := Button.new()
    b.custom_minimum_size = Vector2(size, size)
    var n := box(CREAM, int(size / 2.0), 4, Color(0, 0, 0, 0.25))
    var p := box(CREAM.darkened(0.06), int(size / 2.0), 1, Color(0, 0, 0, 0.25))
    _style_button(b, n, p, INK, 14, false)
    var t := TextureRect.new()
    t.texture = icon(icon_key, 96)
    t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    t.modulate = tint
    t.mouse_filter = Control.MOUSE_FILTER_IGNORE
    t.set_anchors_preset(Control.PRESET_FULL_RECT)
    var pad := size * 0.23
    t.offset_left = pad
    t.offset_top = pad - 1
    t.offset_right = -pad
    t.offset_bottom = -pad - 1
    b.add_child(t)
    return b


func picture(texture: Texture2D, size: float) -> TextureRect:
    var t := TextureRect.new()
    t.texture = texture
    t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    t.custom_minimum_size = Vector2(size, size)
    t.mouse_filter = Control.MOUSE_FILTER_IGNORE
    return t


func panel(style: StyleBox) -> PanelContainer:
    var p := PanelContainer.new()
    p.add_theme_stylebox_override("panel", style)
    return p


# A two-way or three-way switch. on_pick(value) is called with the chosen value.
func segmented(options: Array, current: String, on_pick: Callable, bg: Color = Color("#ead6ad")) -> PanelContainer:
    var wrap := panel(box(bg, 24, 0, Color.TRANSPARENT, 4))
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 4)
    wrap.add_child(row)
    var buttons: Array = []
    for opt in options:
        var b := Button.new()
        b.text = opt[1]
        b.custom_minimum_size = Vector2(0, 44)
        b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        b.set_meta("v", opt[0])
        buttons.append(b)
        row.add_child(b)
    var paint := func(cur: String) -> void:
        for b in buttons:
            var on: bool = b.get_meta("v") == cur
            var st := box(Color.WHITE if on else Color(1, 1, 1, 0), 22)
            st.content_margin_left = 8
            st.content_margin_right = 8
            _style_button(b, st, st, INK if on else MUTED, 14, false)
    paint.call(current)
    for b in buttons:
        b.pressed.connect(func() -> void:
            paint.call(b.get_meta("v"))
            on_pick.call(b.get_meta("v")))
    return wrap


# Ingredient chip for a critter's needs: icon, words, and a tick or cross once known.
func chip(icon_key: String, text: String, state: int) -> PanelContainer:
    # state: 0 unknown, 1 ok, 2 not ok
    var bg := Color("#fffaf0")
    var border := LINE
    if state == 1:
        bg = Color("#e3f2dc")
        border = GOOD
    elif state == 2:
        bg = Color("#fde1d6")
        border = CORAL
    var st := ring(bg, 99, border, 2)
    st.content_margin_left = 4
    st.content_margin_right = 9
    st.content_margin_top = 2
    st.content_margin_bottom = 2
    var p := panel(st)
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 4)
    p.add_child(row)
    row.add_child(picture(icon(icon_key, 64), 22))
    var l := bold(text, 13, INK)
    row.add_child(l)
    if state > 0:
        row.add_child(bold("✓" if state == 1 else "✗", 13, GOOD if state == 1 else BAD))
    p.mouse_filter = Control.MOUSE_FILTER_IGNORE
    return p
