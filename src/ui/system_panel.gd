class_name SystemPanel
extends PanelContainer
## Right-side bay for the selected system, 300px wide: name strip,
## DEMAND lines, then compact planet rows — name+type on one line,
## a slots row of 14px squares with 4px gaps (empty = dim dot, built =
## resource glyph in STATE — shape carries meaning, not color), and one
## BUILD key per facility type in data/facilities.json. Keys disable
## when credits are short or slots are full. Clicking an enabled key
## calls economy.build_facility; this panel never mutates state directly.

signal changed

var economy: Economy
var font: Font
var system_id := ""
var _content: VBoxContainer
var _build_buttons: Array = []


func _ready() -> void:
	Chrome.style_panel(self)
	visible = false
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 6)
	scroll.add_child(_content)


func show_system(id: String) -> void:
	system_id = id
	visible = id != "" and economy != null and economy.systems.has(id)
	if visible:
		_rebuild()


func _process(_delta: float) -> void:
	if visible:
		_refresh_buttons()


func _rebuild() -> void:
	for c in _content.get_children():
		_content.remove_child(c)
		c.queue_free()
	_build_buttons.clear()
	var s: Dictionary = economy.systems[system_id]
	_content.add_child(Chrome.header(String(s.get("name", system_id)), font))
	_content.add_child(Chrome.label("DEMAND:", 16, Palette.LABEL, font))
	var dem: Dictionary = s.get("demand", {})
	if dem.is_empty():
		_content.add_child(Chrome.label("NONE. A GIVER.", 18, Palette.STATE, font))
	for res in dem:
		var line := Chrome.label(
			"%s %.1f/s" % [_res_name(String(res)), float(dem[res])], 18, Palette.STATE, font, true
		)
		Chrome.tip(line, Tooltips.resource(economy, String(res)))
		_content.add_child(line)
	for p in s.get("planets", []):
		_build_planet_block(p)
	_refresh_buttons()


func _res_name(res: String) -> String:
	return String(economy.resources.get(res, {}).get("name", res)).to_upper()


func _build_planet_block(p: Dictionary) -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	_content.add_child(box)
	var tip := Tooltips.planet(economy, p)
	# Compact planet row: name + type on one line.
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	box.add_child(head)
	var pname := Chrome.label(String(p.get("name", "")).to_upper(), 18, Palette.STATE, font, true)
	Chrome.tip(pname, tip)
	head.add_child(pname)
	var ptype := String(p.get("type", ""))
	var tname := String(economy.planet_types.get(ptype, {}).get("name", ptype)).to_upper()
	var type_label := Chrome.label("[%s]" % tname, 16, Palette.LABEL, font, true)
	Chrome.tip(type_label, tip)
	head.add_child(type_label)
	var slots_row := HBoxContainer.new()
	slots_row.add_theme_constant_override("separation", 6)
	box.add_child(slots_row)
	var facs: Array = p.get("facilities", [])
	for i in int(p.get("slots", 0)):
		var slot := FacilitySlot.new()
		if i < facs.size():
			var fac_id := String(facs[i])
			slot.facility = fac_id
			slot.res = String(economy.facilities.get(fac_id, {}).get("produces", ""))
			Chrome.tip(slot, Tooltips.facility(economy, fac_id, p))
		else:
			Chrome.tip(slot, "EMPTY SLOT. Capacity, unmonetized.")
		slots_row.add_child(slot)
	var build_row := HBoxContainer.new()
	build_row.add_theme_constant_override("separation", 6)
	box.add_child(build_row)
	for fac_id in economy.facilities:
		var fd: Dictionary = economy.facilities[fac_id]
		var cost := BigNum.from(float(fd.get("cost", 0.0))).to_string_compact()
		var b := Chrome.button("%s CR %s" % [String(fac_id).to_upper(), cost], font)
		Chrome.tip(b, Tooltips.facility(economy, String(fac_id), p))
		b.pressed.connect(_on_build.bind(String(p.get("id", "")), String(fac_id)))
		build_row.add_child(b)
		_build_buttons.append(
			{"button": b, "planet_id": String(p.get("id", "")), "fac_id": String(fac_id)}
		)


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


func _find_planet(s: Dictionary, planet_id: String) -> Dictionary:
	for p in s.get("planets", []):
		if String(p.get("id", "")) == planet_id:
			return p
	return {}


func _on_build(planet_id: String, fac_id: String) -> void:
	if system_id == "":
		return
	if economy.build_facility(system_id, planet_id, fac_id):
		_rebuild()
		changed.emit()
