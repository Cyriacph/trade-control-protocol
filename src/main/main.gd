extends Node2D
## Wires the pure economy to its views. The only scene in the game.

var economy: Economy
var crt_overlay: CRTOverlay


func _ready() -> void:
	var world: Dictionary = Data.load_json("res://data/systems.json")
	var resources: Dictionary = Data.load_json("res://data/resources.json")
	var facilities: Dictionary = Data.load_json("res://data/facilities.json")
	var planet_types: Dictionary = Data.load_json("res://data/planet_types.json")
	Data.validate_world(world)
	economy = Economy.new()
	economy.setup(world, resources, facilities, planet_types)
	var map_view := MapRenderer.new()
	map_view.economy = economy
	add_child(map_view)
	var hud := HUD.new()
	hud.economy = economy
	add_child(hud)
	crt_overlay = CRTOverlay.new()
	add_child(crt_overlay)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_crt"):
		crt_overlay.visible = not crt_overlay.visible


func _process(delta: float) -> void:
	# Presence rule: never advance the sim more than 5 s per frame,
	# so sleeping machines and hitches do not create phantom progress.
	var step := minf(delta, 5.0)
	economy.tick(step)
