class_name RingDot
extends Control
## Small stroked ring: the system marker in outliner rows.

var col: Color = Palette.STATE:
	set(v):
		col = v
		queue_redraw()


func _init() -> void:
	custom_minimum_size = Vector2(12.0, 12.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	draw_arc(size * 0.5, 4.0, 0.0, TAU, 20, col, 1.5, true)
