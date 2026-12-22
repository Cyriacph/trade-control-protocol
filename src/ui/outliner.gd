class_name Outliner
extends PanelContainer
## Left column, 210px wide: SYSTEMS (one 22px row per system, a status
## LED plus caps name, click selects) and FLEET (one row per ship:
## route, cargo glyph, amount). 10px inner padding. Data rows 18px in
## STATE (selected BRIGHT); captions LABEL only. Reads the economy;
## selection is emitted upward, never applied here.

signal system_selected(system_id: String)

const ROW_H := 30.0

var economy: Economy
var font: Font
var _system_rows: Dictionary = {}
var _fleet_rows: Array = []
var _fleet_box: VBoxContainer


class SystemRow:
	extends HBoxContainer
	signal pressed(id: String)

	var id := ""
	var _dot
	var _name_label: Label
	var _selected := false

	func _init(p_id: String, p_name: String, p_font: Font, tip: String) -> void:
		id = p_id
		custom_minimum_size.y = ROW_H
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		Chrome.tip(self, tip)
		add_theme_constant_override("separation", 6)
		_dot = Chrome.led(false, "status")
		add_child(_dot)
		_name_label = Chrome.label(p_name.to_upper(), 18, Palette.STATE, p_font)
		_name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		add_child(_name_label)
		mouse_entered.connect(_on_hover.bind(true))
		mouse_exited.connect(_on_hover.bind(false))
		gui_input.connect(_on_gui_input)

	func set_selected(on: bool) -> void:
		_selected = on
		_dot.set_on(on)
		_apply_color(Palette.BRIGHT if on else Palette.STATE)

	func _apply_color(c: Color) -> void:
		_name_label.add_theme_color_override("font_color", c)

	func _on_hover(inside: bool) -> void:
		if not _selected:
			_apply_color(Palette.BRIGHT if inside else Palette.STATE)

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
		custom_minimum_size.y = ROW_H
		mouse_filter = Control.MOUSE_FILTER_STOP
		add_theme_constant_override("separation", 6)
		_route_label = Chrome.label("", 18, Palette.STATE, p_font)
		_route_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		add_child(_route_label)
		_glyph = Glyph.new()
		_glyph.col = Palette.STATE
		add_child(_glyph)
		_amount_label = Chrome.label("", 18, Palette.STATE, p_font)
		_amount_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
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
		Chrome.tip(self, Tooltips.ship(economy, s))


func _ready() -> void:
	if economy == null:
		return
	Chrome.style_panel(self, 10.0)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 6)
	scroll.add_child(col)
	col.add_child(Chrome.header("Systems", font))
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
	col.add_child(Chrome.header("Fleet", font))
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
