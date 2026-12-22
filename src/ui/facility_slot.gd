class_name FacilitySlot
extends Control
## One planet slot in the system panel: a hollow square when empty,
## the facility's resource glyph inside a square when filled.

var facility := "":
	set(v):
		facility = v
		queue_redraw()
var res := "":
	set(v):
		res = v
		queue_redraw()


func _init() -> void:
	custom_minimum_size = Vector2(18.0, 18.0)
	tooltip_text = "EMPTY SLOT. Capacity, unmonetized."


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	if facility == "":
		draw_rect(r, Palette.DIM, false, 1.0)
		return
	draw_rect(r, Palette.STATE, false, 1.0)
	Glyph.draw_shape(self, res, size * 0.5, 5.0, Palette.STATE)
