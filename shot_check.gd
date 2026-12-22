extends SceneTree
## TEMPORARY verification harness — deleted after use.
## Proves the derived map center: prints MapRenderer.position vs
## UIShell.map_center() at 1280x720, then resizes the window to
## 1600x900 and prints again — the center must track the layout.

var main: Node
var frame := 0


func _initialize() -> void:
	var scene: PackedScene = load("res://src/main/main.tscn")
	main = scene.instantiate()
	root.add_child(main)


func _process(_delta: float) -> bool:
	frame += 1
	if frame == 20:
		print(
			"AT 1280x720: map.position=", main.map_view.position,
			" shell.map_center()=", main.shell.map_center()
		)
		_capture("res://ctr_before.png")
	elif frame == 30:
		DisplayServer.window_set_size(Vector2i(1600, 900))
	elif frame == 70:
		print(
			"AT 1600x900: map.position=", main.map_view.position,
			" shell.map_center()=", main.shell.map_center()
		)
		_capture("res://ctr_after.png")
		return true
	return false


func _capture(path: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png(path)
	print("saved ", path, " ", img.get_size())
