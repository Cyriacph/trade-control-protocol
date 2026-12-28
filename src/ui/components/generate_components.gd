extends SceneTree
## Headless generator for the UI scene components (greybox pilot, #038).
## Run: godot --headless --path . -s src/ui/components/generate_components.gd
##
## Builds the component node trees in code and saves them as .tscn text
## via PackedScene.pack() + ResourceSaver.save() — .tscn files are never
## hand-written. Re-run after changing component structure. Default
## theme only: no styleboxes, fonts, or colors here either. Each written
## scene is reloaded and instantiated to verify it is valid.

const FACILITY_SLOT_SCRIPT := "res://src/ui/components/facility_slot.gd"
const SYSTEM_PANEL_SCRIPT := "res://src/ui/components/system_panel.gd"
const FACILITY_SLOT_SCENE := "res://src/ui/components/facility_slot.tscn"
const SYSTEM_PANEL_SCENE := "res://src/ui/components/system_panel.tscn"


func _initialize() -> void:
	var ok := _gen_facility_slot() and _gen_system_panel()
	print("generator: ", "OK" if ok else "FAILED")
	quit(0 if ok else 1)


func _gen_facility_slot() -> bool:
	var root := Button.new()
	root.name = "FacilitySlot"
	root.set_script(load(FACILITY_SLOT_SCRIPT) as Script)
	return _save(root, FACILITY_SLOT_SCENE)


func _gen_system_panel() -> bool:
	var root := PanelContainer.new()
	root.name = "SystemPanel"
	root.set_script(load(SYSTEM_PANEL_SCRIPT) as Script)
	var layout := VBoxContainer.new()
	layout.name = "Layout"
	root.add_child(layout)
	layout.owner = root
	var header := HBoxContainer.new()
	header.name = "Header"
	header.unique_name_in_owner = true
	layout.add_child(header)
	header.owner = root
	var tabs := TabContainer.new()
	tabs.name = "Tabs"
	tabs.unique_name_in_owner = true
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(tabs)
	tabs.owner = root
	_add_panel_tab(tabs, root, "STOCK", "StockContent")
	_add_panel_tab(tabs, root, "PRODUCTION", "ProductionContent")
	_add_panel_tab(tabs, root, "PROJECTS", "ProjectsContent")
	_add_panel_tab(tabs, root, "CONNECT", "ConnectContent")
	tabs.current_tab = 1  # PRODUCTION is the default tab.
	return _save(root, SYSTEM_PANEL_SCENE)


func _add_panel_tab(tabs: TabContainer, root: Node, tab_name: String, content_name: String) -> void:
	var scroll := ScrollContainer.new()
	scroll.name = tab_name
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(scroll)
	scroll.owner = root
	var content := VBoxContainer.new()
	content.name = content_name
	content.unique_name_in_owner = true
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(content)
	content.owner = root


func _save(root: Node, path: String) -> bool:
	var packed := PackedScene.new()
	var err := packed.pack(root)
	if err != OK:
		push_error("generator: pack failed for %s: %s" % [path, error_string(err)])
		root.free()
		return false
	err = ResourceSaver.save(packed, path)
	root.free()
	if err != OK:
		push_error("generator: save failed for %s: %s" % [path, error_string(err)])
		return false
	print("generator: wrote ", path)
	var loaded = load(path)
	if loaded == null:
		push_error("generator: reload failed for %s" % path)
		return false
	var inst = loaded.instantiate()
	var ok: bool = inst != null and inst.get_script() != null
	if inst != null:
		inst.free()
	if not ok:
		push_error("generator: instantiate/verify failed for %s" % path)
		return false
	print("generator: verified ", path)
	return true
