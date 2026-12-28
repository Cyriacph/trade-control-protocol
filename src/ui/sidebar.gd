class_name Sidebar
extends PanelContainer
## Left tabbed sidebar (greybox law, decisions #038/#040): default engine
## theme. Tabs: SYSTEMS (one row per system, click selects), FLEET (one
## row per route — resource tag in its route color, stop names, ship
## count, ADD SHIP disabled when unaffordable, REMOVE with half-cost
## ASSET RECOVERY), ECONOMY (resources table + credits graph, sampling
## unchanged). The only color in the panel is the resource hue on route
## tags: color is information, one hue per resource. Reads the economy;
## emits requests upward, never mutates sim state.

signal system_selected(system_id: String)
signal ship_buy_requested(route_id: int)
signal route_remove_requested(route_id: int)

const ROW_H := 30.0

var economy: Economy
var graph: CreditsGraph
var _tabs: TabContainer
var _system_rows: Dictionary = {}
var _fleet_box: VBoxContainer
var _fleet_rows: Array = []
var _fleet_key := ""
var _grid: GridContainer
var _econ_rows: Array = []
var _econ_key := ""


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


class RouteRow:
	extends VBoxContainer
	## One runtime route in FLEET: resource tag in its color, stop names,
	## ship count, ADD SHIP, REMOVE. Default theme except the tag hue.
	signal add_ship_pressed(route_id: int)
	signal remove_pressed(route_id: int)

	var route_id := 0
	var _ships_label: Label
	var _add_button: Button

	func _init(r: Dictionary, economy: Economy) -> void:
		route_id = int(r["id"])
		add_theme_constant_override("separation", 2)
		var res := String(r["resource"])
		var res_info: Dictionary = economy.resources.get(res, {})
		var line1 := HBoxContainer.new()
		line1.add_theme_constant_override("separation", 6)
		add_child(line1)
		var tag := Label.new()
		tag.text = String(res_info.get("name", res)).to_upper()
		# The one color exemption: the route's resource hue (information).
		tag.add_theme_color_override(
			"font_color", Color(String(res_info.get("route_color", "#ffffff")))
		)
		tag.tooltip_text = Tooltips.resource(economy, res)
		tag.mouse_filter = Control.MOUSE_FILTER_STOP
		line1.add_child(tag)
		var stops_label := Label.new()
		var names := []
		for id in r["stops"]:
			names.append(String(economy.systems.get(String(id), {}).get("name", id)).to_upper())
		stops_label.text = " > ".join(names)
		stops_label.tooltip_text = Tooltips.route(economy, r)
		stops_label.mouse_filter = Control.MOUSE_FILTER_STOP
		line1.add_child(stops_label)
		var line2 := HBoxContainer.new()
		line2.add_theme_constant_override("separation", 6)
		add_child(line2)
		_ships_label = Label.new()
		_ships_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_ships_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line2.add_child(_ships_label)
		_add_button = Button.new()
		_add_button.pressed.connect(func() -> void: add_ship_pressed.emit(route_id))
		line2.add_child(_add_button)
		var remove_button := Button.new()
		remove_button.text = "REMOVE"
		remove_button.tooltip_text = "ASSET RECOVERY. Ships sold at half cost. Route deleted."
		remove_button.pressed.connect(func() -> void: remove_pressed.emit(route_id))
		line2.add_child(remove_button)

	func update_row(economy: Economy, count: int) -> void:
		_ships_label.text = "SHIPS %d" % count
		var tid := economy.default_ship_type()
		var sd: Dictionary = economy.ship_types.get(tid, {})
		var cost := BigNum.from(float(sd.get("cost", 0.0)))
		_add_button.text = "ADD SHIP CR %d" % int(round(float(sd.get("cost", 0.0))))
		_add_button.tooltip_text = Tooltips.ship_type(economy, tid)
		_add_button.disabled = tid == "" or not economy.can_afford(cost)


func _ready() -> void:
	if economy == null:
		return
	_tabs = TabContainer.new()
	add_child(_tabs)
	_build_systems_tab()
	_build_fleet_tab()
	_build_economy_tab()


func _build_systems_tab() -> void:
	var scroll := ScrollContainer.new()
	scroll.name = "SYSTEMS"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tabs.add_child(scroll)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 2)
	scroll.add_child(col)
	for id in economy.systems:
		var s: Dictionary = economy.systems[id]
		var row := SystemRow.new(String(id), String(s.get("name", id)), Tooltips.system(economy, s))
		row.pressed.connect(func(sid: String) -> void: system_selected.emit(sid))
		col.add_child(row)
		_system_rows[String(id)] = row


func _build_fleet_tab() -> void:
	var scroll := ScrollContainer.new()
	scroll.name = "FLEET"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_tabs.add_child(scroll)
	_fleet_box = VBoxContainer.new()
	_fleet_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fleet_box.add_theme_constant_override("separation", 6)
	scroll.add_child(_fleet_box)
	_rebuild_fleet()


func _build_economy_tab() -> void:
	var scroll := ScrollContainer.new()
	scroll.name = "ECONOMY"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_tabs.add_child(scroll)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 6)
	scroll.add_child(col)
	_grid = GridContainer.new()
	_grid.columns = 5
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 0)
	col.add_child(_grid)
	graph = CreditsGraph.new()
	graph.economy = economy
	graph.custom_minimum_size = Vector2(240.0, 160.0)
	col.add_child(graph)
	_rebuild_econ()


func _process(_delta: float) -> void:
	if economy == null:
		return
	_update_fleet()
	_update_econ()


func set_selected(id: String) -> void:
	for rid in _system_rows:
		_system_rows[rid].set_selected(String(rid) == id)


func _fleet_key_now() -> String:
	var parts := []
	for r in economy.routes:
		parts.append("%d:%s:%s" % [int(r["id"]), String(r["resource"]), ",".join(r["stops"])])
	return ";".join(parts)


func _update_fleet() -> void:
	var key := _fleet_key_now()
	if key != _fleet_key:
		_fleet_key = key
		_rebuild_fleet()
	var counts := {}
	for s in economy.ships:
		var rid := int(s["route_id"])
		counts[rid] = int(counts.get(rid, 0)) + 1
	for entry in _fleet_rows:
		var row: RouteRow = entry["row"]
		row.update_row(economy, int(counts.get(int(entry["route_id"]), 0)))


func _rebuild_fleet() -> void:
	for c in _fleet_box.get_children():
		_fleet_box.remove_child(c)
		c.queue_free()
	_fleet_rows.clear()
	for r in economy.routes:
		var row := RouteRow.new(r, economy)
		row.add_ship_pressed.connect(func(rid: int) -> void: ship_buy_requested.emit(rid))
		row.remove_pressed.connect(func(rid: int) -> void: route_remove_requested.emit(rid))
		_fleet_box.add_child(row)
		_fleet_rows.append({"route_id": int(r["id"]), "row": row})
	if _fleet_rows.is_empty():
		var empty := Label.new()
		empty.text = "NO ROUTES. DRAW ONE FROM A SYSTEM PANEL."
		_fleet_box.add_child(empty)


static func _cell(text: String, stop: bool = false) -> Label:
	## Default-theme table cell; 30px row metric kept as layout.
	var l := Label.new()
	l.text = text
	l.custom_minimum_size.y = ROW_H
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if stop:
		l.mouse_filter = Control.MOUSE_FILTER_STOP
	return l


func _res_name(res: String) -> String:
	return String(economy.resources.get(res, {}).get("name", res)).to_upper()


func _econ_key_now() -> String:
	var parts := []
	for id in economy.systems:
		var s: Dictionary = economy.systems[id]
		for res in s["stock"]:
			parts.append("%s/%s" % [id, res])
	return ",".join(parts)


func _update_econ() -> void:
	var key := _econ_key_now()
	if key != _econ_key:
		_econ_key = key
		_rebuild_econ()
	else:
		_update_econ_values()


func _rebuild_econ() -> void:
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()
	_econ_rows.clear()
	for h in ["SYSTEM", "RESOURCE", "STOCK", "+PROD", "-DEMAND"]:
		_grid.add_child(_cell(h))
	for id in economy.systems:
		var s: Dictionary = economy.systems[id]
		for res in s["stock"]:
			var res_id := String(res)
			_grid.add_child(_cell(String(s.get("name", id)).to_upper()))
			var nm := _cell(_res_name(res_id), true)
			nm.tooltip_text = Tooltips.resource(economy, res_id)
			_grid.add_child(nm)
			var stock_label := _cell("", true)
			var prod_label := _cell("")
			var dem_label := _cell("")
			_grid.add_child(stock_label)
			_grid.add_child(prod_label)
			_grid.add_child(dem_label)
			(
				_econ_rows
				. append(
					{
						"system_id": String(id),
						"res": res_id,
						"stock": stock_label,
						"prod": prod_label,
						"dem": dem_label,
					}
				)
			)
	_update_econ_values()


func _update_econ_values() -> void:
	for row in _econ_rows:
		if not economy.systems.has(row["system_id"]):
			continue
		var s: Dictionary = economy.systems[row["system_id"]]
		var res: String = row["res"]
		if not s["stock"].has(res):
			continue
		var stock: Label = row["stock"]
		var prod: Label = row["prod"]
		var dem: Label = row["dem"]
		stock.text = "%.1f" % float(s["stock"][res])
		var pr := float(s["produces"].get(res, 0.0))
		var dr := float(s["demands"].get(res, 0.0))
		prod.text = "+%.1f" % pr if pr > 0.0 else "-"
		dem.text = "-%.1f" % dr if dr > 0.0 else "-"
		stock.tooltip_text = Tooltips.resource(economy, res)
