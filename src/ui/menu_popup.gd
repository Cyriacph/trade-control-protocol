class_name MenuPopup
extends PanelContainer
## The MENU popup (greybox law, decisions #038): default engine theme.
## Structure kept: OPTIONS header, CheckButtons for CRT OVERLAY and
## FULLSCREEN, plus QUIT — all native controls with native tooltips
## carrying the deadpan voice. No pause anywhere: menus never stop the
## sim (presence law, decisions #005). State sync flows through main.gd
## via signals.

signal crt_toggled(on: bool)
signal fullscreen_toggled(on: bool)
signal quit_pressed

var crt_check: CheckButton
var fullscreen_check: CheckButton


func _ready() -> void:
	visible = false
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	add_child(col)
	var header := Label.new()
	header.text = "OPTIONS"
	col.add_child(header)
	crt_check = CheckButton.new()
	crt_check.text = "CRT OVERLAY"
	crt_check.tooltip_text = "CRT OVERLAY. Phosphor on the world only. F1 toggles too."
	crt_check.toggled.connect(func(on: bool) -> void: crt_toggled.emit(on))
	col.add_child(crt_check)
	fullscreen_check = CheckButton.new()
	fullscreen_check.text = "FULLSCREEN"
	fullscreen_check.tooltip_text = "FULLSCREEN. More void per pixel."
	fullscreen_check.toggled.connect(func(on: bool) -> void: fullscreen_toggled.emit(on))
	col.add_child(fullscreen_check)
	var quit_button := Button.new()
	quit_button.text = "QUIT"
	quit_button.tooltip_text = "QUIT. Progress is not saved. Presence was the save file."
	quit_button.pressed.connect(func() -> void: quit_pressed.emit())
	col.add_child(quit_button)


func set_crt_state(on: bool) -> void:
	crt_check.set_pressed_no_signal(on)


func set_fullscreen_state(on: bool) -> void:
	fullscreen_check.set_pressed_no_signal(on)
