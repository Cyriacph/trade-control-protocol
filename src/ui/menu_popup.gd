class_name MenuPopup
extends PanelContainer
## The MENU popup on a flat dark panel: OPTIONS strip, CheckButtons for
## CRT OVERLAY and FULLSCREEN, plus a QUIT key. No pause anywhere:
## menus never stop the sim (presence law, decisions #005). State sync
## flows through main.gd via signals.

signal crt_toggled(on: bool)
signal fullscreen_toggled(on: bool)
signal quit_pressed

var font: Font
var crt_check: CheckButton
var fullscreen_check: CheckButton


func _ready() -> void:
	Chrome.style_panel(self)
	visible = false
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	add_child(col)
	col.add_child(Chrome.header("Options", font))
	crt_check = CheckButton.new()
	crt_check.text = "CRT OVERLAY"
	_style_check(crt_check)
	Chrome.tip(
		crt_check,
		"CRT OVERLAY. Scanlines, curvature, vignette — on the world only. F1 toggles too."
	)
	crt_check.toggled.connect(func(on: bool) -> void: crt_toggled.emit(on))
	col.add_child(crt_check)
	fullscreen_check = CheckButton.new()
	fullscreen_check.text = "FULLSCREEN"
	_style_check(fullscreen_check)
	Chrome.tip(fullscreen_check, "FULLSCREEN. More void per pixel.")
	fullscreen_check.toggled.connect(func(on: bool) -> void: fullscreen_toggled.emit(on))
	col.add_child(fullscreen_check)
	var quit_button := Chrome.button("QUIT", font)
	Chrome.tip(quit_button, "QUIT. Progress is not saved. Presence was the save file.")
	quit_button.pressed.connect(func() -> void: quit_pressed.emit())
	col.add_child(quit_button)


static func _plate(border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Palette.FIELD
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_content_margin_all(4.0)
	return sb


func _style_check(c: CheckButton) -> void:
	c.add_theme_font_override("font", font)
	c.add_theme_font_size_override("font_size", 16)
	c.add_theme_color_override("font_color", Palette.STATE)
	c.add_theme_color_override("font_hover_color", Palette.STATE)
	c.add_theme_color_override("font_pressed_color", Palette.STATE)
	c.add_theme_color_override("font_hover_pressed_color", Palette.STATE)
	c.add_theme_stylebox_override("normal", _plate(Palette.STATE_DIM))
	c.add_theme_stylebox_override("hover", _plate(Palette.STATE))
	c.add_theme_stylebox_override("pressed", _plate(Palette.STATE))
	c.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func set_crt_state(on: bool) -> void:
	crt_check.set_pressed_no_signal(on)


func set_fullscreen_state(on: bool) -> void:
	fullscreen_check.set_pressed_no_signal(on)
