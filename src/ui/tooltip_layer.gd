class_name TooltipLayer
extends Control
## Code-styled tooltips (not OS default): #0e0e0e body, 1px STATE
## border, 11px mono STATE text. One shared layer above every panel;
## controls register through Chrome.tip(). Colors, font, and size are
## injected by the shell so this file stays dependency-free.

var font: Font
var font_size := 16
var plate_col: Color = Color(0.05, 0.05, 0.05)
var text_col: Color = Color(1.0, 0.70, 0.0)
var border_col: Color = Color(1.0, 0.70, 0.0)

var _panel: PanelContainer
var _label: Label
var _timer: Timer
var _target: Control = null
var _texts: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = plate_col
	sb.border_color = border_col
	sb.set_border_width_all(1)
	sb.set_content_margin_all(6.0)
	_panel.add_theme_stylebox_override("panel", sb)
	_label = Label.new()
	_label.add_theme_font_override("font", font)
	_label.add_theme_font_size_override("font_size", font_size)
	_label.add_theme_color_override("font_color", text_col)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_label)
	add_child(_panel)
	_panel.visible = false
	_timer = Timer.new()
	_timer.one_shot = true
	_timer.wait_time = 0.35
	_timer.timeout.connect(_show)
	add_child(_timer)


func register(c: Control, text: String) -> void:
	_texts[c] = text
	if _texts.size() > 32:
		for k in _texts.keys():
			if not is_instance_valid(k):
				_texts.erase(k)
	if not c.has_meta("tt_wired"):
		c.set_meta("tt_wired", true)
		c.mouse_entered.connect(_on_enter.bind(c))
		c.mouse_exited.connect(_on_exit.bind(c))
	if _target == c and _panel != null and _panel.visible:
		_show()


func _process(_delta: float) -> void:
	if _panel != null and _panel.visible:
		if _target == null or not is_instance_valid(_target):
			_panel.visible = false
			_target = null


func _on_enter(c: Control) -> void:
	_target = c
	if _timer != null:
		_timer.start()


func _on_exit(c: Control) -> void:
	if _target == c:
		_target = null
		if _timer != null:
			_timer.stop()
		if _panel != null:
			_panel.visible = false


func _show() -> void:
	if _target == null or not is_instance_valid(_target) or _panel == null:
		return
	var text: String = _texts.get(_target, "")
	if text == "":
		return
	var f := _label.get_theme_font("font")
	# Manual word-wrap: autowrap labels report a chicken-and-egg minimum
	# height, so measure and break lines ourselves; the plate then fits
	# exactly via reset_size().
	_label.text = _wrap(text, f, 420.0)
	_panel.reset_size()
	var mp := get_viewport().get_mouse_position()
	var pos := mp + Vector2(18.0, 14.0)
	pos.x = clampf(pos.x, 4.0, maxf(4.0, size.x - _panel.size.x - 4.0))
	pos.y = clampf(pos.y, 4.0, maxf(4.0, size.y - _panel.size.y - 4.0))
	_panel.position = pos
	_panel.visible = true


func _wrap(text: String, f: Font, max_w: float) -> String:
	var lines := []
	var cur := ""
	for word in text.split(" ", false):
		var trial := word if cur == "" else cur + " " + word
		if (
			cur != ""
			and f.get_string_size(trial, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > max_w
		):
			lines.append(cur)
			cur = word
		else:
			cur = trial
	if cur != "":
		lines.append(cur)
	return "\n".join(lines)
