class_name Chrome
extends RefCounted
## Interface kit — military-amber phosphor. Every panel in src/ui/ is
## built through these helpers. Flat, dark, sharp, dense: PANEL bodies,
## 1px STATE borders, corner radius 0, no shadows, no bevels, no
## textures. The repo stays text-pure.
##
## Restraint law: suggest the instrument, never cosplay it. Brightness
## hierarchy carries roles (STATE_DIM / STATE / BRIGHT); hardware is a
## dark matte material, color stays information.
##
## Type scale (Paradox/Stellaris-like proportions at 1280x720):
## top bar values 30px, panel titles 24px, data rows/body 18px,
## captions 16px, buttons 18px, tooltips 16px. Never below 13px.

const HOVER_BODY := Color("2a2200")
const DISABLED_BORDER := Color("4a3a00")
const DISABLED_TEXT := Color("6b5b2a")
const TIP_BODY := Color("0e0e0e")

const FONT_NAMES := ["Cascadia Mono", "Consolas", "Menlo", "monospace"]

## Set by the shell before any panel is built; Chrome.tip() registers
## controls with it. Untyped on purpose: this file stays dependency-free.
static var tips = null


static func make_font() -> SystemFont:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(FONT_NAMES)
	return f


static func label(text: String, size: int, col: Color, font: Font, stop: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_STOP if stop else Control.MOUSE_FILTER_IGNORE
	return l


static func panel() -> PanelContainer:
	## Flat matte chassis: PANEL body, 1px STATE border, radius 0,
	## no shadow, no bevel.
	var p := PanelContainer.new()
	style_panel(p)
	return p


static func style_panel(c: Control, margin: float = 10.0) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Palette.PANEL
	sb.border_color = Palette.STATE
	sb.set_border_width_all(1)
	sb.set_content_margin_all(margin)
	c.add_theme_stylebox_override("panel", sb)


static func header(text: String, font: Font) -> Control:
	## Bordered strip across the panel top: panel title, 24px caps mono,
	## STATE text on a FIELD strip with a 1px STATE_DIM border.
	var plate := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Palette.FIELD
	sb.border_color = Palette.STATE_DIM
	sb.set_border_width_all(1)
	sb.set_content_margin_all(3.0)
	sb.content_margin_left = 8.0
	sb.content_margin_right = 8.0
	plate.add_theme_stylebox_override("panel", sb)
	plate.custom_minimum_size.y = 40.0
	plate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	plate.add_child(label(text.to_upper(), 24, Palette.STATE, font))
	return plate


static func button(text: String, font: Font, enabled: bool = true, chunky: bool = false) -> Button:
	## Flat key: FIELD body, 1px STATE border, 18px caps STATE text
	## (body scale). Hover: #2a2200 body. Disabled: #4a3a00 border,
	## #6b5b2a text.
	var b := Button.new()
	b.text = text.to_upper()
	b.disabled = not enabled
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", 18)
	b.add_theme_color_override("font_color", Palette.STATE)
	b.add_theme_color_override("font_hover_color", Palette.STATE)
	b.add_theme_color_override("font_pressed_color", Palette.STATE)
	b.add_theme_color_override("font_disabled_color", DISABLED_TEXT)
	var pad := 8.0 if chunky else 5.0
	b.add_theme_stylebox_override("normal", _key(Palette.FIELD, Palette.STATE, pad))
	b.add_theme_stylebox_override("hover", _key(HOVER_BODY, Palette.STATE, pad))
	b.add_theme_stylebox_override("pressed", _key(HOVER_BODY, Palette.STATE, pad))
	b.add_theme_stylebox_override("disabled", _key(Palette.FIELD, DISABLED_BORDER, pad))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return b


static func _key(bg: Color, border: Color, pad: float) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.content_margin_left = pad * 2.0
	sb.content_margin_right = pad * 2.0
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	return sb


static func led(on: bool, kind: String = "status") -> Control:
	## 4px dot, steady only. kind "status": LED_GREEN when on (hardware
	## status LEDs only); kind "money": BRIGHT when on (money/motion
	## role). Off is always STATE_DIM.
	var on_col := Palette.LED_GREEN
	if kind == "money":
		on_col = Palette.BRIGHT
	return Led.new(on, on_col, Palette.STATE_DIM)


static func tip(c: Control, text: String) -> void:
	## Code-styled tooltip (not OS default): #0e0e0e body, 1px STATE
	## border, 16px mono STATE text. Colors and size are
	## injected by the shell.
	if tips != null:
		tips.register(c, text)


class Led:
	extends Control
	## Steady indicator dot. Never pulses, ever.

	var on := false
	var on_col: Color = Color(1.0, 1.0, 1.0)
	var off_col: Color = Color(0.5, 0.5, 0.5)

	func _init(p_on: bool, p_on_col: Color, p_off_col: Color) -> void:
		on = p_on
		on_col = p_on_col
		off_col = p_off_col
		custom_minimum_size = Vector2(14.0, 14.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_on(v: bool) -> void:
		if on != v:
			on = v
			queue_redraw()

	func _draw() -> void:
		draw_circle(size * 0.5, 4.0, on_col if on else off_col)
