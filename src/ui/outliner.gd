class_name Outliner
extends PanelContainer
## Left column (greybox law, decisions #038): default engine theme.
## Structure and metrics kept (280px wide, 30px rows, sized by the
## shell): SYSTEMS (one row per system, click selects) and FLEET (one
## row per ship: route, cargo resource + amount as text — glyph art is
## suspended until the art pass, docs/art_backlog.md). Selection shows
## as a default-theme checkbox indicator, plus the system panel and the
## map ring. Reads the economy; selection is emitted upward, never
## applied here.

signal system_selected(system_id: String)

const ROW_H := 30.0

var economy: Economy
var _system_rows: Dictionary = {}
var _fleet_rows: Array = []
var _fleet_box: VBoxContainer


class SystemRow:
	extends HBoxContainer
	signal pressed(id: String)

	var id := ""
	var _check: CheckBox
	var _name_label: Label

	func _init(p_id: String, p_name: String, tip: String) -> void:
		id = p_id
		custom_minimum_size.y = ROW_H
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tooltip_text = tip
		add_theme_constant_override("separation", 6)
		# Default-theme selection indicator: a checkbox that never takes
		# input itself — the row owns clicks.
		_check = CheckBox.new()
		_check.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_check.focus_mode = Control.FOCUS_NONE
		add_child(_check)
		_name_label = Label.new()
		_name_label.text = p_name.to_upper()
		_name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_name_label)
		gui_input.connect(_on_gui_input)

	func set_selected(on: bool) -> void:
		_check.button_pressed = on

	func _on_gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_LEFT:
				pressed.emit(id)


class FleetRow:
	extends HBoxContainer
	var _route_label: Label
	var _cargo_label: Label

	func _init() -> void:
		custom_minimum_size.y = ROW_H
		mouse_filter = Control.MOUSE_FILTER_STOP
		add_theme_constant_override("separation", 6)
		_route_label = Label.new()
		_route_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_route_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_route_label)
		_cargo_label = Label.new()
		_cargo_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_cargo_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_cargo_label)

	func update_ship(economy: Economy, s: Dictionary) -> void:
		var from_name := String(economy.systems[s["from"]].get("name", s["from"]))
		var to_name := String(economy.systems[s["to"]].get("name", s["to"]))
		_route_label.text = "%s > %s" % [from_name.to_upper(), to_name.to_upper()]
		var res := String(s["cargo_res"])
		if res != "":
			var res_name := String(economy.resources.get(res, {}).get("name", res))
			_cargo_label.text = "%s %.1f" % [res_name.to_upper(), float(s["cargo"])]
		else:
			_cargo_label.text = "EMPTY"
		tooltip_text = Tooltips.ship(economy, s)


func _ready() -> void:
	if economy == null:
		return
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 6)
	scroll.add_child(col)
	col.add_child(_header("Systems"))
	var systems_box := VBoxContainer.new()
	systems_box.add_theme_constant_override("separation", 2)
	col.add_child(systems_box)
	for id in economy.systems:
		var s: Dictionary = economy.systems[id]
		var row := SystemRow.new(String(id), String(s.get("name", id)), Tooltips.system(economy, s))
		row.pressed.connect(func(sid: String) -> void: system_selected.emit(sid))
		systems_box.add_child(row)
		_system_rows[String(id)] = row
	col.add_child(_header("Fleet"))
	_fleet_box = VBoxContainer.new()
	_fleet_box.add_theme_constant_override("separation", 2)
	col.add_child(_fleet_box)
	_rebuild_fleet()


func _header(text: String) -> Label:
	## Section header — structure kept, default-theme label.
	var l := Label.new()
	l.text = text.to_upper()
	return l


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
		var row := FleetRow.new()
		_fleet_box.add_child(row)
		_fleet_rows.append(row)


func set_selected(id: String) -> void:
	for rid in _system_rows:
		_system_rows[rid].set_selected(String(rid) == id)
