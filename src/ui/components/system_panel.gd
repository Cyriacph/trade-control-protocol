class_name SystemPanel
extends PanelContainer
## Scene component: the right-side system bay (greybox pilot, #038).
## Greybox law: default engine theme — structure and behavior only, no
## custom styleboxes, fonts, or colors. Instantiated from
## system_panel.tscn by ui_shell; the scene holds the static skeleton
## (Scroll > %Content), this script populates it from economy state.
## Both scene files are produced by generate_components.gd.
##
## Build flow: slots and BUILD buttons emit build_requested upward; the
## shell wires that to economy.build_facility — the existing API, no sim
## change (decisions #038). The UI never mutates economy state.

signal build_requested(planet_id: String, facility_name: String)

const SLOT_SCENE_PATH := "res://src/ui/components/facility_slot.tscn"

@export var system_id: String = "":
	set(v):
		system_id = v
		if is_node_ready():
			_rebuild()

var economy: Economy
var _slot_scene: PackedScene
var _slots: Array = []
var _build_buttons: Array = []

@onready var _content: VBoxContainer = %Content


func _ready() -> void:
	visible = false
	if system_id != "":
		_rebuild()


func show_system(id: String) -> void:
	## Selection entry point used by the shell.
	visible = id != "" and economy != null and economy.systems.has(id)
	system_id = id if visible else ""


func refresh() -> void:
	## Re-read economy state after an external change (a build the shell
	## just wired through).
	if visible:
		_rebuild()


func _process(_delta: float) -> void:
	if visible:
		_refresh_buttons()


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
	for c in _content.get_children():
		_content.remove_child(c)
		c.queue_free()
	_slots.clear()
	_build_buttons.clear()
	var s: Dictionary = economy.systems[system_id]
	_content.add_child(_label(String(s.get("name", system_id)).to_upper()))
	_content.add_child(_label("DEMAND:"))
	var dem: Dictionary = s.get("demand", {})
	if dem.is_empty():
		_content.add_child(_label("NONE. A GIVER."))
	for res in dem:
		var line := _label("%s %.1f/s" % [_res_name(String(res)), float(dem[res])])
		_tip(line, Tooltips.resource(economy, String(res)))
		_content.add_child(line)
	for p in s.get("planets", []):
		_build_planet_block(p)
	_refresh_buttons()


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
	_content.add_child(box)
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
	# Slots: one FacilitySlot scene instance per planet slot.
	var slots_row := HBoxContainer.new()
	slots_row.add_theme_constant_override("separation", 6)
	box.add_child(slots_row)
	var facs: Array = p.get("facilities", [])
	for i in int(p.get("slots", 0)):
		var slot = _load_slot_scene().instantiate()
		if i < facs.size():
			slot.facility_name = String(facs[i])
			slot.state = FacilitySlot.SlotState.BUILT
			slot.tooltip_text = Tooltips.facility(economy, String(facs[i]), p)
		else:
			slot.facility_name = _first_facility()
			slot.state = FacilitySlot.SlotState.EMPTY
			slot.tooltip_text = "EMPTY SLOT. Capacity, unmonetized."
		slot.build_requested.connect(_on_slot_build.bind(planet_id))
		slots_row.add_child(slot)
		_slots.append({"slot": slot, "planet_id": planet_id, "index": i})
	# BUILD buttons: one per facility type in data/facilities.json.
	var build_row := HBoxContainer.new()
	build_row.add_theme_constant_override("separation", 6)
	box.add_child(build_row)
	for fac_id in economy.facilities:
		var fd: Dictionary = economy.facilities[fac_id]
		var cost := BigNum.from(float(fd.get("cost", 0.0))).to_string_compact()
		var b := Button.new()
		b.text = "%s CR %s" % [String(fac_id).to_upper(), cost]
		b.tooltip_text = Tooltips.facility(economy, String(fac_id), p)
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
	for entry in _build_buttons:
		var p := _find_planet(s, String(entry["planet_id"]))
		if p.is_empty():
			continue
		var full: bool = p.get("facilities", []).size() >= int(p.get("slots", 0))
		var fd: Dictionary = economy.facilities.get(String(entry["fac_id"]), {})
		var cost := BigNum.from(float(fd.get("cost", 0.0)))
		var b: Button = entry["button"]
		b.disabled = full or not economy.can_afford(cost)
	# Slot states follow the planet facilities arrays.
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
		else:
			slot.state = FacilitySlot.SlotState.EMPTY


func _find_planet(s: Dictionary, planet_id: String) -> Dictionary:
	for p in s.get("planets", []):
		if String(p.get("id", "")) == planet_id:
			return p
	return {}
