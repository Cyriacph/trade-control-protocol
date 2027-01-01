extends Node

var label: Label

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	label = Label.new()
	label.text = "TCP - blank canvas. F5 runs"
	label.position = Vector2(24, 24)
	add_child(label)


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
