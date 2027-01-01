extends Node2D
## Wires the pure economy to its views. The only scene in the game.
## Selection hub: map clicks and sidebar clicks both route through
## _on_selection_changed. Line drawing is the map's Mini Metro drag
## mechanic (decisions #041): the map emits drag requests, main forwards
## them to the shell, and only the shell calls the economy. While a
## resource is armed the map swallows drags for create; ESC disarms and
## cancels any drag. The CRT toggle stays consistent between F1 and the
## menu checkbox; menus never pause the sim (presence law).

var economy: Economy
var crt_overlay: CRTOverlay
var map_view: MapRenderer
var shell: UIShell


func _ready() -> void:
	var world: Dictionary = Data.load_json("res://data/systems.json")
	var resources: Dictionary = Data.load_json("res://data/resources.json")
	var ship_types: Dictionary = Data.load_json("res://data/ships.json")
	Data.validate_world(world)
	Data.validate_resources(resources)
	Data.validate_ships(ship_types)
	economy = Economy.new()
	economy.setup(world, resources, ship_types)
	shell = UIShell.new()
	shell.economy = economy
	add_child(shell)
	map_view = MapRenderer.new()
	map_view.economy = economy
	# The map is a component defined by its center: assign the center of
	# the UI free band, derived from the shell's layout metrics.
	map_view.position = shell.map_center()
	add_child(map_view)
	crt_overlay = CRTOverlay.new()
	add_child(crt_overlay)
	# Greybox law (decisions #038): CRT default OFF at startup; F1 and
	# the menu checkbox toggle it exactly as before.
	crt_overlay.visible = false
	shell.layout_refit.connect(_center_map)
	map_view.selection_changed.connect(_on_selection_changed)
	map_view.route_create_requested.connect(_on_map_route_create)
	map_view.route_extend_requested.connect(_on_map_route_extend)
	map_view.route_insert_requested.connect(_on_map_route_insert)
	shell.system_selected.connect(_on_selection_changed)
	shell.armed_changed.connect(_sync_armed)
	shell.crt_toggled.connect(_on_crt_toggled)
	shell.fullscreen_toggled.connect(_on_fullscreen_toggled)
	shell.quit_pressed.connect(_on_quit_pressed)
	shell.menu_opened.connect(_sync_menu_state)


func _on_selection_changed(system_id: String) -> void:
	map_view.selected_system = system_id
	shell.show_system(system_id)


func _sync_armed() -> void:
	## Armed state lives in the system panel; the map reads it for input.
	map_view.armed_resource = shell.armed_resource()


func _on_map_route_create(resource: String, stops: Array) -> void:
	shell.create_line(resource, stops)


func _on_map_route_extend(route_id: int, stop: String, at_end: int) -> void:
	shell.extend_line(route_id, stop, at_end)


func _on_map_route_insert(route_id: int, index: int, stop: String) -> void:
	shell.insert_line_stop(route_id, index, stop)


func _center_map() -> void:
	## The shell re-fit (window resize) moved the free band, so re-derive
	## the map center from the shell's current metrics.
	map_view.position = shell.map_center()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_crt"):
		_set_crt(not crt_overlay.visible)
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		if shell.is_armed() or map_view.is_dragging():
			map_view.cancel_drag()
			shell.disarm()
			get_viewport().set_input_as_handled()


func _on_crt_toggled(on: bool) -> void:
	_set_crt(on)


func _set_crt(on: bool) -> void:
	crt_overlay.visible = on
	shell.set_crt_state(on)


func _on_fullscreen_toggled(on: bool) -> void:
	DisplayServer.window_set_mode(
		DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED
	)


func _on_quit_pressed() -> void:
	get_tree().quit()


func _sync_menu_state() -> void:
	shell.set_crt_state(crt_overlay.visible)
	shell.set_fullscreen_state(
		DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	)


func _process(delta: float) -> void:
	# Presence rule: never advance the sim more than 5 s per frame,
	# so sleeping machines and hitches do not create phantom progress.
	var step := minf(delta, 5.0)
	economy.tick(step)
