class_name Sidebar
extends Control
## Left menu rail and submenu flyout (layout v4, decisions #044):
## Stellaris-style structure under the greybox law. The rail holds the
## submenu buttons, including a disabled NEW ROUTE placeholder because
## the economy has no route-creation API. The flyout reuses the existing
## SYSTEMS, FLEET, and ECONOMY content. Default engine theme only; the
## shell owns position and height, while this control fits its own width
## and flyout height. Reads the economy; selection and purchases are
## emitted upward, never applied here.

signal system_selected(system_id: String)
signal ship_buy_requested(from_id: String, to_id: String)

const RAIL_W := 112.0
const FLYOUT_W := 280.0
const ROW_H := 30.0
const TABLE_ROW_H := 28.0
const MAX_VIEWPORT_RATIO := 0.55
const GAP := 8.0
const TAB_NAMES := ["SYSTEMS", "FLEET", "ECONOMY"]

var economy: Economy
var graph: CreditsGraph
var delivered_label: Label
var rail: PanelContainer
var flyout: PanelContainer
var _tabs: TabContainer
var _flyout_title: Label
var _rail_buttons: Array = []
var _system_rows: Dictionary = {}
var _route_rows: Dictionary = {}
var _systems_box: VBoxContainer
var _fleet_box: VBoxContainer
var _economy_box: VBoxContainer
var _grid: GridContainer
var _table_rows: Array = []
var _built_key := ""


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
	extends HBoxContainer
	## One route in the FLEET flyout: route name, ship count, and an
	## ADD SHIP button. Default theme only; the button's cost and tooltip
	## come from data/ships.json via the economy.
	signal add_ship_pressed(from_id: String, to_id: String)

	var from_id := ""
	var to_id := ""
	var _count_label: Label
	var _add_button: Button

	func _init(p_from: String, p_to: String, route_text: String) -> void:
		from_id = p_from
		to_id = p_to
		custom_minimum_size.y = ROW_H
		add_theme_constant_override("separation", 6)
		var route_label := Label.new()
		route_label.text = route_text
		route_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		route_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(route_label)
		_count_label = Label.new()
		_count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_count_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_count_label)
		_add_button = Button.new()
		_add_button.pressed.connect(func() -> void: add_ship_pressed.emit(from_id, to_id))
		add_child(_add_button)

	func update_row(economy: Economy, count: int) -> void:
		_count_label.text = "x%d" % count
		tooltip_text = Tooltips.route(economy, from_id, to_id, count)
		var type_id := economy.default_ship_type()
		var sd: Dictionary = economy.ship_types.get(type_id, {})
		var cost := BigNum.from(float(sd.get("cost", 0.0)))
		_add_button.text = "ADD SHIP CR %s" % Tooltips.num(float(sd.get("cost", 0.0)))
		_add_button.tooltip_text = Tooltips.ship_type(economy, type_id)
		_add_button.disabled = type_id == "" or not economy.can_afford(cost)


func _ready() -> void:
	if economy == null:
		return
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_rail()
	_build_flyout()
	_build_systems_tab()
	_build_fleet_tab()
	_build_economy_tab()
	_tabs.tab_changed.connect(_on_tab_changed)
	_tabs.set_current_tab(0)
	flyout.visible = false
	_sync_rail_buttons()


func _build_rail() -> void:
	rail = PanelContainer.new()
	rail.name = "MenuRail"
	add_child(rail)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	rail.add_child(col)
	_add_rail_button("SYSTEMS", "SYSTEMS. Select a system to open its management popup.", 0)
	_add_rail_button("FLEET", "FLEET. Routes, ships, and additional hulls.", 1)
	_add_rail_button("ECONOMY", "ECONOMY. Depot custody, credits history, and deliveries.", 2)
	var route_button := Button.new()
	route_button.name = "NewRouteButton"
	route_button.text = "NEW ROUTE"
	route_button.disabled = true
	route_button.tooltip_text = "NEW ROUTE. Route drawing is not commissioned."
	col.add_child(route_button)


func _add_rail_button(text: String, tip: String, tab_index: int) -> void:
	var button := Button.new()
	button.text = text
	button.tooltip_text = tip
	button.toggle_mode = true
	button.pressed.connect(_on_rail_button.bind(tab_index))
	rail.get_child(0).add_child(button)
	_rail_buttons.append(button)


func _build_flyout() -> void:
	flyout = PanelContainer.new()
	flyout.name = "SubmenuFlyout"
	add_child(flyout)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	flyout.add_child(col)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	col.add_child(header)
	_flyout_title = Label.new()
	_flyout_title.text = TAB_NAMES[0]
	_flyout_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_flyout_title)
	var close_button := Button.new()
	close_button.text = "CLOSE"
	close_button.tooltip_text = "CLOSE. The map remains open."
	close_button.pressed.connect(_close_flyout)
	header.add_child(close_button)
	_tabs = TabContainer.new()
	_tabs.tabs_visible = false
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_tabs)


func _build_systems_tab() -> void:
	var scroll := ScrollContainer.new()
	scroll.name = "SYSTEMS"
	# Horizontal scrolling stays enabled on every tab: wide content must
	# not push the flyout past its shell metric.
	_tabs.add_child(scroll)
	_systems_box = VBoxContainer.new()
	_systems_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_systems_box.add_theme_constant_override("separation", 2)
	scroll.add_child(_systems_box)
	for id in economy.systems:
		var s: Dictionary = economy.systems[id]
		var row := SystemRow.new(String(id), String(s.get("name", id)), Tooltips.system(economy, s))
		row.pressed.connect(func(sid: String) -> void: system_selected.emit(sid))
		_systems_box.add_child(row)
		_system_rows[String(id)] = row


func _build_fleet_tab() -> void:
	var scroll := ScrollContainer.new()
	scroll.name = "FLEET"
	_tabs.add_child(scroll)
	_fleet_box = VBoxContainer.new()
	_fleet_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fleet_box.add_theme_constant_override("separation", 2)
	scroll.add_child(_fleet_box)
	_rebuild_fleet(_group_ships())


func _build_economy_tab() -> void:
	var scroll := ScrollContainer.new()
	scroll.name = "ECONOMY"
	_tabs.add_child(scroll)
	_economy_box = VBoxContainer.new()
	_economy_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_economy_box.add_theme_constant_override("separation", 6)
	scroll.add_child(_economy_box)
	delivered_label = Label.new()
	delivered_label.tooltip_text = "DELIVERED. Lifetime custody converted to credits."
	_economy_box.add_child(delivered_label)
	_grid = GridContainer.new()
	_grid.columns = 5
	_grid.add_theme_constant_override("h_separation", 14)
	_grid.add_theme_constant_override("v_separation", 0)
	_economy_box.add_child(_grid)
	graph = CreditsGraph.new()
	graph.economy = economy
	# No horizontal fill: the resources grid forces the shared scroll
	# content wider than the flyout, and a filling graph would stretch
	# with it. At minimum width the graph stays fully visible.
	graph.size_flags_horizontal = 0
	_economy_box.add_child(graph)
	_rebuild_table_if_needed()


func _on_rail_button(tab_index: int) -> void:
	if flyout.visible and _tabs.get_current_tab() == tab_index:
		flyout.visible = false
	else:
		_tabs.set_current_tab(tab_index)
		flyout.visible = true
		_flyout_title.text = TAB_NAMES[tab_index]
	_sync_rail_buttons()
	fit_layout()


func _on_tab_changed(tab_index: int) -> void:
	_flyout_title.text = TAB_NAMES[tab_index]
	_sync_rail_buttons()
	fit_layout()


func _close_flyout() -> void:
	flyout.visible = false
	_sync_rail_buttons()
	fit_layout()


func _sync_rail_buttons() -> void:
	for i in _rail_buttons.size():
		var active := flyout.visible and _tabs.get_current_tab() == i
		_rail_buttons[i].set_pressed_no_signal(active)


func preferred_width() -> float:
	## Width occupied by the rail and, when open, its flyout.
	if flyout != null and flyout.visible:
		return RAIL_W + GAP + FLYOUT_W
	return RAIL_W


func fit_layout() -> void:
	## Fit the rail to the shell-provided height and the flyout to its
	## current content, capped so the map remains dominant.
	if rail == null or flyout == null:
		return
	size.x = preferred_width()
	rail.position = Vector2.ZERO
	rail.size = Vector2(RAIL_W, size.y)
	flyout.position = Vector2(RAIL_W + GAP, 0.0)
	var content := _current_content_height()
	var chrome := flyout.get_combined_minimum_size().y
	var cap := maxf(120.0, size.y * MAX_VIEWPORT_RATIO)
	var target := clampf(chrome + content, 120.0, cap)
	flyout.size = Vector2(FLYOUT_W, target)


func _current_content_height() -> float:
	var content := 0.0
	var tab := _tabs.get_current_tab_control()
	if tab != null:
		for c in tab.get_children():
			if c is Control:
				content = maxf(content, (c as Control).get_combined_minimum_size().y)
	return content


func _process(_delta: float) -> void:
	if economy == null:
		return
	var groups := _group_ships()
	if not _same_groups(groups, _route_rows):
		_rebuild_fleet(groups)
	for key in _route_rows:
		var row: RouteRow = _route_rows[key]
		row.update_row(economy, int(groups[key]["count"]))
	_rebuild_table_if_needed()
	_update_table_values()
	delivered_label.text = "DELIVERED %.1f" % economy.delivered
	fit_layout()


func set_selected(id: String) -> void:
	for rid in _system_rows:
		_system_rows[rid].set_selected(String(rid) == id)


func _group_ships() -> Dictionary:
	## Ships swap from/to on every arrival, so a route's identity is the
	## undirected pair (sorted ids); display orientation is first-seen.
	var groups := {}
	for s in economy.ships:
		var a := String(s["from"])
		var b := String(s["to"])
		var key := "%s|%s" % [a, b] if a < b else "%s|%s" % [b, a]
		if not groups.has(key):
			groups[key] = {"from": a, "to": b, "count": 0}
		groups[key]["count"] = int(groups[key]["count"]) + 1
	return groups


func _same_groups(a: Dictionary, b: Dictionary) -> bool:
	if a.size() != b.size():
		return false
	for k in a:
		if not b.has(k):
			return false
	return true


func _rebuild_fleet(groups: Dictionary) -> void:
	for c in _fleet_box.get_children():
		_fleet_box.remove_child(c)
		c.queue_free()
	_route_rows.clear()
	for key in groups:
		var g: Dictionary = groups[key]
		var from_id := String(g["from"])
		var to_id := String(g["to"])
		var from_name := String(economy.systems.get(from_id, {}).get("name", from_id))
		var to_name := String(economy.systems.get(to_id, {}).get("name", to_id))
		var label := "%s <-> %s" % [from_name.to_upper(), to_name.to_upper()]
		var row := RouteRow.new(from_id, to_id, label)
		row.add_ship_pressed.connect(_on_add_ship)
		_fleet_box.add_child(row)
		_route_rows[key] = row
		row.update_row(economy, int(g["count"]))


func _on_add_ship(from_id: String, to_id: String) -> void:
	ship_buy_requested.emit(from_id, to_id)


static func _cell(text: String, stop: bool = false) -> Label:
	## Default-theme table cell; 28px row metric kept as layout.
	var l := Label.new()
	l.text = text
	l.custom_minimum_size.y = TABLE_ROW_H
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if stop:
		l.mouse_filter = Control.MOUSE_FILTER_STOP
	return l


func _rows_key() -> String:
	var parts := []
	for id in economy.systems:
		var s: Dictionary = economy.systems[id]
		for res in s["stock"]:
			parts.append("%s/%s" % [id, res])
	return ",".join(parts)


func _rebuild_table_if_needed() -> void:
	var key := _rows_key()
	if key == _built_key:
		return
	_built_key = key
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()
	_table_rows.clear()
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
				_table_rows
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


func _res_name(res: String) -> String:
	return String(economy.resources.get(res, {}).get("name", res)).to_upper()


func _update_table_values() -> void:
	for row in _table_rows:
		if not economy.systems.has(row["system_id"]):
			continue
		var s: Dictionary = economy.systems[row["system_id"]]
		var res: String = row["res"]
		var stock: Label = row["stock"]
		var prod: Label = row["prod"]
		var dem: Label = row["dem"]
		if not s["stock"].has(res):
			continue
		stock.text = "%.1f" % float(s["stock"][res])
		var pr := float(s["produces"].get(res, 0.0))
		var dr := float(s.get("demand", {}).get(res, 0.0))
		if pr > 0.0:
			prod.text = "+%.1f" % pr
		else:
			prod.text = "-"
		if dr > 0.0:
			dem.text = "-%.1f" % dr
		else:
			dem.text = "-"
		stock.tooltip_text = Tooltips.resource(economy, res)
