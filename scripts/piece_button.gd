# One button in the piece tray: a picture, its name, and how many are left.
extends Control

signal tapped(key: String)

var key := ""
var tex: Texture2D
var title := ""
var count := -1            # -1 hides the count badge (the Clear button)
var selected := false
var nudge := false

var _shake := -1.0
var _time := 0.0
var _down := false


func setup(k: String, texture: Texture2D, name_text: String, n: int) -> void:
    key = k
    tex = texture
    title = name_text
    count = n
    custom_minimum_size = Vector2(60, 88)
    size_flags_horizontal = Control.SIZE_EXPAND_FILL
    mouse_filter = Control.MOUSE_FILTER_STOP
    mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
    queue_redraw()


func shake() -> void:
    _shake = 0.0
    set_process(true)


func _ready() -> void:
    set_process(nudge)


func _process(delta: float) -> void:
    _time += delta
    if _shake >= 0.0:
        _shake += delta
        if _shake > 0.3:
            _shake = -1.0
    if _shake < 0.0 and not nudge:
        set_process(false)
    queue_redraw()


func _gui_input(event: InputEvent) -> void:
    var mb := event as InputEventMouseButton
    if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
        if mb.pressed:
            _down = true
        elif _down:
            _down = false
            if Rect2(Vector2.ZERO, size).has_point(mb.position):
                tapped.emit(key)
        accept_event()


func _draw() -> void:
    var w := minf(size.x, 80.0)
    var x := (size.x - w) / 2.0
    var lift := -8.0 if selected else 0.0
    if _shake >= 0.0:
        x += sin(_shake / 0.3 * TAU * 3.0) * 6.0 * (1.0 - _shake / 0.3)
    var rect := Rect2(x, 10.0 + lift, w, 76.0)
    var empty := count == 0
    var a := 0.55 if empty else 1.0
    if selected:
        draw_style_box(Art.ring(Color(0, 0, 0, 0), 24, Art.CORAL, 4), rect.grow(4))
        draw_style_box(Art.box(Art.CREAM, 20, 5, Color("#c9b28a")), rect)
    else:
        draw_style_box(Art.box(Color(0.69, 0.478, 0.29, a), 20, 5, Color(0.49, 0.322, 0.196, a)), rect)
    if tex:
        draw_texture_rect(tex, tex_rect(tex, rect), false, Color(1, 1, 1, a))
    var col := Art.INK if selected else Color(Art.CREAM, a)
    var font: Font = Art.font_bold
    var fs := 12
    var tw := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
    draw_string(font, Vector2(rect.get_center().x - tw / 2.0, rect.end.y - 12.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
    if count >= 0:
        var c := Vector2(rect.end.x - 4.0, rect.position.y + 4.0)
        var r := 14.0
        if nudge and count > 0:
            r += sin(_time * TAU) * 2.0
        draw_circle(c, r, Color.WHITE)
        draw_circle(c, r - 3.0, Color("#9b8a72") if empty else Art.CORAL)
        var txt := str(count)
        var nw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
        draw_string(font, Vector2(c.x - nw / 2.0, c.y + 5.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)


# Where the picture goes: fitted into a box 46 high and up to 72 wide near the top, keeping its shape
# (a square picture is 46 by 46; Specs, who is 2:1, gets the extra width).
func tex_rect(tex: Texture2D, rect: Rect2) -> Rect2:
    var box := 46.0
    var ts := tex.get_size()
    var sz := ts * minf(box / ts.y, minf(72.0, rect.size.x - 12.0) / ts.x)
    return Rect2(rect.get_center().x - sz.x / 2.0, rect.position.y + 6.0 + (box - sz.y) / 2.0, sz.x, sz.y)
