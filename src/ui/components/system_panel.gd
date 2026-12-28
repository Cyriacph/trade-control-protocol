class_name SystemPanel
extends PanelContainer
## Scene component: tabbed floating system info panel (greybox law).
## STOCK shows local depot rows, PRODUCTION keeps the existing planet
## slots and build buttons, PROJECTS shows live construction sites, and
## CONNECT lists player-bought corridors to every other system.
## PRODUCTION is the default tab. The scene skeleton is produced only by
## generate_components.gd; dynamic content is built here from sim state.
## FacilitySlot wiring is unchanged: slot -> panel -> shell -> economy.

signal build_requested(planet_id: String, facility_name: String)
signal route_create_requested(from_id: String, to_id: String)
signal close_requested
signal layout_changed

const SLOT_SCENE_PATH := "res://src/ui/components/facility_slot.tscn"
const PRODUCTION_TAB := 1
const CONNECT_TAB := 3

@export var system_id: String = "":
	set(v):
		system_id = v
		if is_node_ready():
			_rebuild()

var economy: Economy
var _slot_scene: PackedScene
var _slots: Array = []
var _build_buttons: Array = []
var _usage_labels: Array = []
var _stock_rows: Array = []
var _project_rows: Array = []
var _connect_rows: Array = []
var _projects_key := ""

@onready var _header: HBoxContainer = %Header
@onready var _tabs: TabContainer = %Tabs
@onready var _stock_content: VBoxContainer = %StockContent
@onready var _production_content: VBoxContainer = %ProductionContent
@onready var _projects_content: VBoxContainer = %ProjectsContent
@onready var _connect_content: VBoxContainer = %ConnectContent


func _ready() -> void:
	visible = false
	_tabs.current_tab = PRODUCTION_TAB
	_tabs.tab_changed.connect(func(_index: int) -> void: layout_changed.emit())
	if system_id != "":
		_rebuild()


func show_system(id: String) -> void:
	## Selection entry point used by the shell. Every newly opened system
	## starts on PRODUCTION; subsequent tab choices remain until closed.
	visible = id != "" and economy != null and economy.systems.has(id)
	if visible:
		_tabs.current_tab = PRODUCTION_TAB
	system_id = id if visible else ""


func show_connect() -> void:
	## NEW ROUTE in the sidebar opens the selected system's corridor surveys.
	if not visible or system_id == "":
		return
	_tabs.current_tab = CONNECT_TAB
	layout_changed.emit()


func refresh() -> void:
	## Re-read economy state after an external change (a build the shell
	## just wired through).
	if visible:
		_rebuild()


func content_height() -> float:
	## The shell fits the tallest tab so switching tabs never jumps the
	## panel. Scroll containers report ~zero minimum height themselves.
	if not is_node_ready():
		return 0.0
	var height := 0.0
	for content in [_stock_content, _production_content, _projects_content, _connect_content]:
		height = maxf(height, content.get_combined_minimum_size().y)
	return height


func _process(_delta: float) -> void:
	if not visible or not economy.systems.has(system_id):
		return
	_refresh_stock()
	_refresh_buttons()
	_refresh_projects()
	_refresh_connect()


func _load_slot_scene() -> PackedScene:
	## Lazy load: the .tscn is produced by generate_components.gd, so a
	## preload here would break import order on a fresh checkout.
	if _slot_scene == null:
		_slot_scene = load(SLOT_SCENE_PATH) as PackedScene
	return _slot_scene


func _rebuild() -> void:
	if not is_node_ready() or economy == null:
		return
	if not economy.systems.has(system_id):
		return
	var s: Dictionary = economy.systems[system_id]
	_clear(_header)
	_clear(_stock_content)
	_clear(_production_content)
	_clear(_projects_content)
	_clear(_connect_content)
	_slots.clear()
	_build_buttons.clear()
	_usage_labels.clear()
	_stock_rows.clear()
	_project_rows.clear()
	_connect_rows.clear()
	_build_header(s)
	_rebuild_stock(s)
	_production_content.add_child(_label("PLANETS / FACILITY SLOTS:"))
	for p in s.get("planets", []):
		_build_planet_block(p)
	_projects_key = _projects_key_for(s)
	_rebuild_projects(s)
	_rebuild_connect()
	_refresh_stock()
	_refresh_buttons()
	_refresh_projects()
	_refresh_connect()


func _clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()


func _build_header(s: Dictionary) -> void:
	_header.add_theme_constant_override("separation", 8)
	var title := _label(String(s.get("name", system_id)).to_upper())
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header.add_child(title)
	var close_button := Button.new()
	close_button.text = "CLOSE"
	close_button.tooltip_text = "CLOSE. Deselection is not deletion."
	close_button.pressed.connect(func() -> void: close_requested.emit())
	_header.add_child(close_button)


func _rebuild_stock(s: Dictionary) -> void:
	_stock_content.add_child(_label("DEPOT CAP %.1f PER RESOURCE." % float(s["depot_cap"])))
	for res in s.get("stock", {}):
		var res_id := String(res)
		var line := _label("")
		_tip(line, Tooltips.resource(economy, res_id))
		_stock_content.add_child(line)
		_stock_rows.append({"res": res_id, "label": line})


func _refresh_stock() -> void:
	## Stock, production, and cap only. Standing demand has no display.
	var s: Dictionary = economy.systems[system_id]
	var cap := float(s["depot_cap"])
	for row in _stock_rows:
		var res := String(row["res"])
		var rate := float(s["produces"].get(res, 0.0))
		var production := "+%.1f/s" % rate if rate > 0.0 else "-"
		var line: Label = row["label"]
		line.text = (
			"%s  STOCK %.1f / %.1f  PROD %s"
			% [_res_name(res), float(s["stock"].get(res, 0.0)), cap, production]
		)


func _label(text: String) -> Label:
	## Default-theme label.
	var l := Label.new()
	l.text = text
	return l


func _tip(l: Label, text: String) -> void:
	## Native tooltip (default theme) carrying the deadpan voice.
	l.mouse_filter = Control.MOUSE_FILTER_STOP
	l.tooltip_text = text


func _res_name(res: String) -> String:
	return String(economy.resources.get(res, {}).get("name", res)).to_upper()


func _build_planet_block(p: Dictionary) -> void:
	var planet_id := String(p.get("id", ""))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	_production_content.add_child(box)
	var tip := Tooltips.planet(economy, p)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	box.add_child(head)
	var pname := _label(String(p.get("name", "")).to_upper())
	_tip(pname, tip)
	head.add_child(pname)
	var ptype := String(p.get("type", ""))
	var tname := String(economy.planet_types.get(ptype, {}).get("name", ptype)).to_upper()
	var type_label := _label("[%s]" % tname)
	_tip(type_label, tip)
	head.add_child(type_label)
	var facilities: Array = p.get("facilities", [])
	var usage := _label("FACILITIES %d/%d" % [facilities.size(), int(p.get("slots", 0))])
	_tip(usage, tip)
	box.add_child(usage)
	_usage_labels.append({"planet_id": planet_id, "label": usage})
	# Slots: one FacilitySlot scene instance per planet slot. The scene
	# path, signal name, and bind order are identical to the pre-tab panel.
	var slots_row := HBoxContainer.new()
	slots_row.add_theme_constant_override("separation", 6)
	box.add_child(slots_row)
	for i in int(p.get("slots", 0)):
		var slot = _load_slot_scene().instantiate()
		slot.build_requested.connect(_on_slot_build.bind(planet_id))
		slots_row.add_child(slot)
		_slots.append({"slot": slot, "planet_id": planet_id, "index": i})
	# BUILD buttons: one per facility type in data/facilities.json,
	# including SOLAR FARM when present in data.
	var build_row := HBoxContainer.new()
	build_row.add_theme_constant_override("separation", 6)
	box.add_child(build_row)
	for fac_id in economy.facilities:
		var fd: Dictionary = economy.facilities[fac_id]
		var cost := BigNum.from(float(fd.get("cost", 0.0))).to_string_compact()
		var b := Button.new()
		b.text = "%s CR %s" % [String(fac_id).to_upper(), cost]
		b.tooltip_text = Tooltips.build_order(economy, String(fac_id))
		b.pressed.connect(_on_build_button.bind(planet_id, String(fac_id)))
		build_row.add_child(b)
		_build_buttons.append({"button": b, "planet_id": planet_id, "fac_id": String(fac_id)})


func _first_facility() -> String:
	## Click target for empty slots: the first facility type in data.
	for fac_id in economy.facilities:
		return String(fac_id)
	return ""


func _on_slot_build(facility_name: String, planet_id: String) -> void:
	build_requested.emit(planet_id, facility_name)


func _on_build_button(planet_id: String, fac_id: String) -> void:
	build_requested.emit(planet_id, fac_id)


func _refresh_buttons() -> void:
	if not economy.systems.has(system_id):
		return
	var s: Dictionary = economy.systems[system_id]
	for entry in _usage_labels:
		var p := _find_planet(s, String(entry["planet_id"]))
		if p.is_empty():
			continue
		var label: Label = entry["label"]
		label.text = "FACILITIES %d/%d" % [p.get("facilities", []).size(), int(p.get("slots", 0))]
	for entry in _build_buttons:
		var p := _find_planet(s, String(entry["planet_id"]))
		if p.is_empty():
			continue
		var full: bool = p.get("facilities", []).size() >= int(p.get("slots", 0))
		var busy: bool = p.has("pending")
		var fd: Dictionary = economy.facilities.get(String(entry["fac_id"]), {})
		var cost := BigNum.from(float(fd.get("cost", 0.0)))
		var b: Button = entry["button"]
		b.disabled = full or busy or not economy.can_afford(cost)
	# Slot states follow the planet facilities arrays plus any pending
	# project: the next free slot shows the site (hollow glyph + bar).
	for entry in _slots:
		var p := _find_planet(s, String(entry["planet_id"]))
		if p.is_empty():
			continue
		var facs: Array = p.get("facilities", [])
		var i: int = entry["index"]
		var slot = entry["slot"]
		if i < facs.size():
			slot.facility_name = String(facs[i])
			slot.state = FacilitySlot.SlotState.BUILT
			slot.tooltip_text = Tooltips.facility(economy, String(facs[i]), p)
		elif p.has("pending") and i == facs.size():
			var pend: Dictionary = p["pending"]
			var fac_id := String(pend["facility"])
			var required := maxf(float(pend["required"]), 0.000001)
			var empty_stock := float(s["stock"].get(String(pend["resource"]), 0.0)) <= 0.0
			slot.facility_name = fac_id
			slot.state = FacilitySlot.SlotState.BUILDING
			slot.progress = clampf(float(pend["absorbed"]) / required, 0.0, 1.0)
			slot.build_resource = _glyph_resource(fac_id)
			slot.stock_empty = empty_stock
			slot.tooltip_text = Tooltips.pending(economy, fac_id, pend, empty_stock)
		else:
			slot.facility_name = _first_facility()
			slot.state = FacilitySlot.SlotState.EMPTY
			slot.tooltip_text = "EMPTY SLOT. Capacity, unmonetized."


func _glyph_resource(fac_id: String) -> String:
	## Resource shapes remain panel language, not map decoration.
	return String(economy.facilities.get(fac_id, {}).get("produces", ""))


func _projects_key_for(s: Dictionary) -> String:
	var parts: Array = []
	for p in s.get("planets", []):
		if not p.has("pending"):
			continue
		var pend: Dictionary = p["pending"]
		parts.append(
			"%s:%s:%s" % [String(p.get("id", "")), String(pend["facility"]), str(pend["seq"])]
		)
	return ",".join(parts)


func _rebuild_projects(s: Dictionary) -> void:
	_project_rows.clear()
	_projects_content.add_child(_label("CONSTRUCTION PROJECTS:"))
	var any := false
	for p in s.get("planets", []):
		if not p.has("pending"):
			continue
		any = true
		var pend: Dictionary = p["pending"]
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 4)
		_projects_content.add_child(box)
		var title := _label("")
		box.add_child(title)
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.custom_minimum_size.y = 12.0
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_child(bar)
		var status := _label("")
		box.add_child(status)
		(
			_project_rows
			. append(
				{
					"planet_id": String(p.get("id", "")),
					"facility": String(pend["facility"]),
					"title": title,
					"bar": bar,
					"status": status,
				}
			)
		)
	if not any:
		_projects_content.add_child(_label("NO ACTIVE SITES. CAPACITY REMAINS UNMONETIZED."))


func _refresh_projects() -> void:
	var s: Dictionary = economy.systems[system_id]
	var key := _projects_key_for(s)
	if key != _projects_key:
		_projects_key = key
		_clear(_projects_content)
		_rebuild_projects(s)
		layout_changed.emit()
	for entry in _project_rows:
		_update_project_row(entry, s)


func _update_project_row(entry: Dictionary, s: Dictionary) -> void:
	var p := _find_planet(s, String(entry["planet_id"]))
	if p.is_empty() or not p.has("pending"):
		return
	var pend: Dictionary = p["pending"]
	var required := maxf(float(pend["required"]), 0.000001)
	var absorbed := clampf(float(pend["absorbed"]), 0.0, required)
	var percent := int(100.0 * absorbed / required)
	var title: Label = entry["title"]
	title.text = (
		"%s / %s. %d%% ABSORBED."
		% [
			String(p.get("name", entry["planet_id"])).to_upper(),
			String(entry["facility"]).to_upper(),
			percent,
		]
	)
	var bar: ProgressBar = entry["bar"]
	bar.max_value = required
	bar.value = absorbed
	var empty_stock := float(s["stock"].get(String(pend["resource"]), 0.0)) <= 0.0
	var status: Label = entry["status"]
	status.text = "STALLED. DEPOT EMPTY." if empty_stock else "ABSORBING FROM DEPOT."


func _rebuild_connect() -> void:
	_connect_content.add_child(_label("CORRIDOR SURVEYS:"))
	for id in economy.systems:
		var to_id := String(id)
		if to_id == system_id:
			continue
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 4)
		_connect_content.add_child(box)
		var line := _label("")
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_child(line)
		var button := Button.new()
		button.pressed.connect(_on_route_create.bind(to_id))
		box.add_child(button)
		_connect_rows.append({"to_id": to_id, "label": line, "button": button})


func _refresh_connect() -> void:
	for entry in _connect_rows:
		var to_id := String(entry["to_id"])
		var target := String(economy.systems.get(to_id, {}).get("name", to_id)).to_upper()
		var distance := economy.route_distance(system_id, to_id)
		var fee := economy.route_cost(system_id, to_id)
		var exists := economy.has_route(system_id, to_id)
		var line: Label = entry["label"]
		line.text = (
			"CORRIDOR TO %s. LENGTH %s PX. SURVEY FEE %s CR."
			% [target, Tooltips.num(distance), Tooltips.num(fee)]
		)
		var button: Button = entry["button"]
		button.disabled = exists or not economy.can_afford(BigNum.from(fee))
		button.text = "ROUTE EXISTS" if exists else "CREATE ROUTE"
		if exists:
			button.tooltip_text = "CORRIDOR ALREADY COMMISSIONED."
		elif button.disabled:
			button.tooltip_text = "SURVEY FEE UNPAID. CREDITS INSUFFICIENT."
		else:
			button.tooltip_text = "BUY CORRIDOR. SHIPS ARE BILLED SEPARATELY."


func _on_route_create(to_id: String) -> void:
	route_create_requested.emit(system_id, to_id)


func _find_planet(s: Dictionary, planet_id: String) -> Dictionary:
	for p in s.get("planets", []):
		if String(p.get("id", "")) == planet_id:
			return p
	return {}
