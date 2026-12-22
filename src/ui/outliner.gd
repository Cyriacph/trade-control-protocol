class_name Outliner
extends PanelContainer
## Left column: SYSTEMS (one row per system, click selects) and FLEET
## (one row per ship: route, cargo glyph, amount). Reads the economy;
## selection is emitted upward, never applied here.

signal system_selected(system_id: String)

var economy: Economy
var font: Font
var _system_rows: Dictionary = {}
var _fleet_rows: Array = []
var _fleet_box: VBoxContainer


class SystemRow:
	extends HBoxContainer
	signal pressed(id: String)

	var id := ""
	var _dot: RingDot
	var _name_label: Label
	var _selected := false

	func _init(p_id: String, p_name: String, p_font: Font, tip: String) -> void:
		id = p_id
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tooltip_text = tip
		add_theme_constant_override("separation", 8)
		_dot = RingDot.new()
		add_child(_dot)
		_name_label = UIKit.label(p_name.to_upper(), 13, Palette.LABEL, p_font)
		add_child(_name_label)
		mouse_entered.connect(_on_hover.bind(true))
		mouse_exited.connect(_on_hover.bind(false))
		gui_input.connect(_on_gui_input)

	func set_selected(on: bool) -> void:
		_selected = on
		_apply_color(Palette.STATE if on else Palette.LABEL)
		_dot.col = Palette.STATE if on else Palette.DIM

	func _apply_color(c: Color) -> void:
		_name_label.add_theme_color_override("font_color", c)

	func _on_hover(inside: bool) -> void:
		if not _selected:
			_apply_color(Palette.STATE if inside else Palette.LABEL)

	func _on_gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_LEFT:
				pressed.emit(id)


class FleetRow:
	extends HBoxContainer
	var _route_label: Label
	var _glyph: Glyph
	var _amount_label: Label

	func _init(p_font: Font) -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		add_theme_constant_override("separation", 6)
		_route_label = UIKit.label("", 12, Palette.LABEL, p_font)
		add_child(_route_label)
		_glyph = Glyph.new()
		add_child(_glyph)
		_amount_label = UIKit.label("", 12, Palette.STATE, p_font)
		add_child(_amount_label)

	func update_ship(economy: Economy, s: Dictionary) -> void:
		var from_name := String(economy.systems[s["from"]].get("name", s["from"]))
		var to_name := String(economy.systems[s["to"]].get("name", s["to"]))
		_route_label.text = "%s > %s" % [from_name.to_upper(), to_name.to_upper()]
		var res := String(s["cargo_res"])
		_glyph.res = res
		_glyph.visible = res != ""
		if res != "":
			_amount_label.text = "%.1f" % float(s["cargo"])
		else:
			_amount_label.text = ""
		tooltip_text = Tooltips.ship(economy, s)


func _ready() -> void:
	if economy == null:
		return
	UIKit.style_panel(self)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 6)
	scroll.add_child(col)
	col.add_child(UIKit.header("Systems", font))
	var systems_box := VBoxContainer.new()
	systems_box.add_theme_constant_override("separation", 2)
	col.add_child(systems_box)
	for id in economy.systems:
		var s: Dictionary = economy.systems[id]
		var row := SystemRow.new(
			String(id), String(s.get("name", id)), font, Tooltips.system(economy, s)
		)
		row.pressed.connect(func(sid: String) -> void: system_selected.emit(sid))
		systems_box.add_child(row)
		_system_rows[String(id)] = row
	col.add_child(UIKit.header("Fleet", font))
	_fleet_box = VBoxContainer.new()
	_fleet_box.add_theme_constant_override("separation", 2)
	col.add_child(_fleet_box)
	_rebuild_fleet()


func _process(_delta: float) -> void:
	if economy == null:
		return
	if _fleet_rows.size() != economy.ships.size():
		_rebuild_fleet()
	for i in _fleet_rows.size():
		_fleet_rows[i].update_ship(economy, economy.ships[i])


func _rebuild_fleet() -> void:
	for c in _fleet_box.get_children():
		_fleet_box.remove_child(c)
		c.queue_free()
	_fleet_rows.clear()
	for s in economy.ships:
		var row := FleetRow.new(font)
		_fleet_box.add_child(row)
		_fleet_rows.append(row)


func set_selected(id: String) -> void:
	for rid in _system_rows:
		_system_rows[rid].set_selected(String(rid) == id)
