class_name FacilitySlot
extends Control
## One planet slot: a 20px square with a 1px STATE_DIM frame.
## Empty = dim dot; built = the facility's resource glyph in STATE —
## shape carries meaning, not color.

var facility := "":
	set(v):
		facility = v
		queue_redraw()
var res := "":
	set(v):
		res = v
		queue_redraw()


func _init() -> void:
	custom_minimum_size = Vector2(20.0, 20.0)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Palette.STATE_DIM, false, 1.0)
	var c := size * 0.5
	if facility == "":
		draw_circle(c, 3.0, Palette.STATE_DIM)
	else:
		Glyph.draw_shape(self, res, c, 6.0, Palette.STATE)
