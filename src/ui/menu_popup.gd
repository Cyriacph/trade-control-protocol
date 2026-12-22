class_name MenuPopup
extends PanelContainer
## The MENU popup: OPTIONS. CheckButtons for CRT OVERLAY and FULLSCREEN,
## plus QUIT. No pause anywhere: menus never stop the sim (presence law,
## decisions #005). State sync flows through main.gd via signals.

signal crt_toggled(on: bool)
signal fullscreen_toggled(on: bool)
signal quit_pressed

var font: Font
var crt_check: CheckButton
var fullscreen_check: CheckButton


func _ready() -> void:
	UIKit.style_panel(self)
	visible = false
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	add_child(col)
	col.add_child(UIKit.header("Options", font))
	crt_check = CheckButton.new()
	crt_check.text = "CRT OVERLAY"
	_style_check(crt_check)
	crt_check.tooltip_text = (
		"CRT OVERLAY. Scanlines, curvature, vignette. F1 toggles too. " + "No pause, ever."
	)
	crt_check.toggled.connect(func(on: bool) -> void: crt_toggled.emit(on))
	col.add_child(crt_check)
	fullscreen_check = CheckButton.new()
	fullscreen_check.text = "FULLSCREEN"
	_style_check(fullscreen_check)
	fullscreen_check.tooltip_text = "FULLSCREEN. More void per pixel."
	fullscreen_check.toggled.connect(func(on: bool) -> void: fullscreen_toggled.emit(on))
	col.add_child(fullscreen_check)
	var quit_button := Button.new()
	quit_button.text = "QUIT"
	UIKit.style_button(quit_button, font)
	quit_button.tooltip_text = "QUIT. Progress is not saved. Presence was the save file."
	quit_button.pressed.connect(func() -> void: quit_pressed.emit())
	col.add_child(quit_button)


func _style_check(c: CheckButton) -> void:
	c.add_theme_font_override("font", font)
	c.add_theme_font_size_override("font_size", 13)
	c.add_theme_color_override("font_color", Palette.STATE)
	c.add_theme_color_override("font_hover_color", Palette.STATE)
	c.add_theme_color_override("font_pressed_color", Palette.STATE)
	c.add_theme_color_override("font_hover_pressed_color", Palette.STATE)
	c.add_theme_stylebox_override("normal", UIKit.panel_style(Palette.DIM, 4.0))
	c.add_theme_stylebox_override("hover", UIKit.panel_style(Palette.LABEL, 4.0))
	c.add_theme_stylebox_override("pressed", UIKit.panel_style(Palette.STATE, 4.0))
	c.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func set_crt_state(on: bool) -> void:
	crt_check.set_pressed_no_signal(on)


func set_fullscreen_state(on: bool) -> void:
	fullscreen_check.set_pressed_no_signal(on)
