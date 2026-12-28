class_name Sidebar
extends Control
## Left menu rail and submenu flyout (layout v4, decisions #044/#046):
## Stellaris-style structure under the greybox law. The rail holds the
## submenu buttons; NEW ROUTE opens the selected system's CONNECT tab.
## SYSTEMS and FLEET show macro
## graph content; ECONOMY shows credit metrics only. Commodity stock and
## production stay in the selected system popup, not in macro ownership
## views. Default engine theme only; the shell owns position and height,
## while this control fits its own width and flyout height. Reads the
## economy; selection and purchases are emitted upward, never applied here.

signal system_selected(system_id: String)
signal ship_buy_requested(from_id: String, to_id: String)
signal contract_accept_requested(contract_id: String)
signal connect_requested(system_id: String)

const RAIL_W := 112.0
const FLYOUT_W := 280.0
const ROW_H := 30.0
const MAX_VIEWPORT_RATIO := 0.55
const GAP := 8.0
const TAB_NAMES := ["SYSTEMS", "FLEET", "ECONOMY", "CONTRACTS"]

var economy: Economy
var graph: CreditsGraph
var delivered_label: Label
var rail: PanelContainer
var flyout: PanelContainer
var new_route_button: Button
var _selected_system := ""
var _tabs: TabContainer
var _flyout_title: Label
var _rail_buttons: Array = []
var _system_rows: Dictionary = {}
var _route_rows: Dictionary = {}
var _systems_box: VBoxContainer
var _fleet_box: VBoxContainer
var _economy_box: VBoxContainer
var _contracts_box: VBoxContainer
var _contracts_key := "unset"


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
	## One runtime route in FLEET, including zero-ship corridors: name,
	## px length, ship count, and ADD SHIP. Default theme only.
	signal add_ship_pressed(from_id: String, to_id: String)

	var from_id := ""
	var to_id := ""
	var _details_label: Label
	var _add_button: Button

	func _init(p_from: String, p_to: String, route_text: String) -> void:
		from_id = p_from
		to_id = p_to
		custom_minimum_size.y = ROW_H * 3.0
		add_theme_constant_override("separation", 4)
		var route_label := Label.new()
		route_label.text = route_text
		route_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(route_label)
		_details_label = Label.new()
		_details_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_details_label)
		_add_button = Button.new()
		_add_button.pressed.connect(func() -> void: add_ship_pressed.emit(from_id, to_id))
		add_child(_add_button)

	func update_row(economy: Economy, count: int) -> void:
		var distance := economy.route_distance(from_id, to_id)
		_details_label.text = "LENGTH %s PX / SHIPS %d" % [Tooltips.num(distance), count]
		tooltip_text = Tooltips.route(economy, from_id, to_id, count)
		var type_id := economy.default_ship_type()
		var sd: Dictionary = economy.ship_types.get(type_id, {})
		var cost := BigNum.from(float(sd.get("cost", 0.0)))
		_add_button.text = "ADD SHIP CR %s" % Tooltips.num(float(sd.get("cost", 0.0)))
		_add_button.tooltip_text = Tooltips.ship_type(economy, type_id)
		_add_button.disabled = (
			type_id == "" or not economy.has_route(from_id, to_id) or not economy.can_afford(cost)
		)


func _ready() -> void:
	if economy == null:
		return
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_rail()
	_build_flyout()
	_build_systems_tab()
	_build_fleet_tab()
	_build_economy_tab()
	_build_contracts_tab()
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
	_add_rail_button(
		"ECONOMY", "ECONOMY. Credits history and deliveries. Local stock lives in system popups.", 2
	)
	_add_rail_button("CONTRACTS", "CONTRACTS. The Client's paperwork. Delivery optional.", 3)
	new_route_button = Button.new()
	new_route_button.name = "NewRouteButton"
	new_route_button.text = "NEW ROUTE"
	new_route_button.disabled = true
	new_route_button.tooltip_text = "NEW ROUTE. Select a system first."
	new_route_button.pressed.connect(_on_new_route)
	col.add_child(new_route_button)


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
	_rebuild_fleet(_fleet_groups())


func _build_economy_tab() -> void:
	## Macro ownership view: credit metrics only. Commodity stock and
	## production are local details in the system popup.
	var scroll := ScrollContainer.new()
	scroll.name = "ECONOMY"
	_tabs.add_child(scroll)
	_economy_box = VBoxContainer.new()
	_economy_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_economy_box.add_theme_constant_override("separation", 6)
	scroll.add_child(_economy_box)
	delivered_label = Label.new()
	delivered_label.tooltip_text = "DELIVERED. Lifetime units unloaded at destination systems."
	_economy_box.add_child(delivered_label)
	graph = CreditsGraph.new()
	graph.economy = economy
	# Keep the graph at its 260px minimum, left-aligned in the flyout.
	graph.size_flags_horizontal = 0
	_economy_box.add_child(graph)


func _build_contracts_tab() -> void:
	var scroll := ScrollContainer.new()
	scroll.name = "CONTRACTS"
	_tabs.add_child(scroll)
	_contracts_box = VBoxContainer.new()
	_contracts_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_contracts_box.add_theme_constant_override("separation", 6)
	scroll.add_child(_contracts_box)
	_rebuild_contracts_if_needed()


func _rebuild_contracts_if_needed() -> void:
	var key := _contracts_state_key()
	if key == _contracts_key:
		return
	_contracts_key = key
	for child in _contracts_box.get_children():
		_contracts_box.remove_child(child)
		child.queue_free()
	_contracts_box.add_child(_contract_label("OPEN CONTRACTS"))
	if economy.open_contracts.is_empty():
		_contracts_box.add_child(_contract_label("NO OPEN OFFERS. THE CLIENT IS REVISING."))
	for contract in economy.open_contracts:
		_add_open_contract(contract)
	_contracts_box.add_child(_contract_label("ACTIVE CONTRACTS"))
	if economy.active_contracts.is_empty():
		_contracts_box.add_child(_contract_label("NO ACTIVE CONTRACT. NO OBLIGATION. YET."))
	for contract in economy.active_contracts:
		_add_active_contract(contract)


func _contracts_state_key() -> String:
	var parts: Array = []
	for contract in economy.open_contracts:
		parts.append("open:%s" % String(contract["id"]))
	for contract in economy.active_contracts:
		parts.append("active:%s:%s" % [String(contract["id"]), str(float(contract["remaining"]))])
	return ",".join(parts)


func _add_open_contract(contract: Dictionary) -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	_contracts_box.add_child(box)
	box.add_child(_contract_label(_open_contract_text(contract)))
	var accept := Button.new()
	accept.text = "ACCEPT"
	var max_active := int(economy.contract_rules.get("max_active", 0))
	accept.disabled = economy.active_contracts.size() >= max_active
	accept.tooltip_text = (
		"ACTIVE SLOT OCCUPIED. THE CLIENT HAS ENOUGH PAPERWORK."
		if accept.disabled
		else "ACCEPT. Delivery becomes obligation."
	)
	accept.pressed.connect(_on_accept_contract.bind(String(contract["id"])))
	box.add_child(accept)


func _add_active_contract(contract: Dictionary) -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	_contracts_box.add_child(box)
	box.add_child(_contract_label(_active_contract_text(contract)))
	var total := float(contract["units"])
	var remaining := maxf(float(contract["remaining"]), 0.0)
	var bar := ProgressBar.new()
	bar.max_value = total
	bar.value = clampf(total - remaining, 0.0, total)
	bar.show_percentage = false
	bar.custom_minimum_size.y = 12.0
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.tooltip_text = "CONTRACT PROGRESS. Paperwork advances only on delivery."
	box.add_child(bar)


func _open_contract_text(contract: Dictionary) -> String:
	var reward: BigNum = contract["reward"]
	return (
		"%s %s WANTED AT %s. %s CR ON COMPLETION. THE CLIENT THANKS YOU IN ADVANCE."
		% [
			_contract_resource(contract),
			Tooltips.num(float(contract["units"])),
			_contract_destination(contract),
			Tooltips.num(reward.to_float()),
		]
	)


func _active_contract_text(contract: Dictionary) -> String:
	return (
		"%s AT %s. REMAINING %s / %s UNITS. THE CLIENT IS WATCHING."
		% [
			_contract_resource(contract),
			_contract_destination(contract),
			Tooltips.num(maxf(float(contract["remaining"]), 0.0)),
			Tooltips.num(float(contract["units"])),
		]
	)


func _contract_resource(contract: Dictionary) -> String:
	var res := String(contract["resource"])
	return String(economy.resources.get(res, {}).get("name", res)).to_upper()


func _contract_destination(contract: Dictionary) -> String:
	var system_id := String(contract["system_id"])
	return String(economy.systems.get(system_id, {}).get("name", system_id)).to_upper()


func _contract_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label


func _on_accept_contract(contract_id: String) -> void:
	contract_accept_requested.emit(contract_id)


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
	var groups := _fleet_groups()
	if not _same_groups(groups, _route_rows):
		_rebuild_fleet(groups)
	for key in _route_rows:
		var row: RouteRow = _route_rows[key]
		row.update_row(economy, int(groups[key]["count"]))
	delivered_label.text = "DELIVERED %.1f" % economy.delivered
	_rebuild_contracts_if_needed()
	fit_layout()


func set_selected(id: String) -> void:
	_selected_system = id
	for rid in _system_rows:
		_system_rows[rid].set_selected(String(rid) == id)
	new_route_button.disabled = id == ""
	new_route_button.tooltip_text = (
		"NEW ROUTE. Open corridor surveys for %s." % id.to_upper()
		if id != ""
		else "NEW ROUTE. Select a system first."
	)


func _on_new_route() -> void:
	if _selected_system != "":
		connect_requested.emit(_selected_system)


func _fleet_groups() -> Dictionary:
	## Every runtime route gets a row, even with zero ships. Ships swap
	## from/to on arrival, so route identity is the sorted undirected pair.
	var groups := {}
	for r in economy.routes:
		var a := String(r[0])
		var b := String(r[1])
		var key := "%s|%s" % [a, b] if a < b else "%s|%s" % [b, a]
		if not groups.has(key):
			groups[key] = {"from": a, "to": b, "count": 0}
	for s in economy.ships:
		var a := String(s["from"])
		var b := String(s["to"])
		var key := "%s|%s" % [a, b] if a < b else "%s|%s" % [b, a]
		if groups.has(key):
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
