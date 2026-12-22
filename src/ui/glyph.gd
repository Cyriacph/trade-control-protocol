class_name Glyph
extends Control
## Resource shape glyph for UI rows. Resources are shapes, never colors:
## ore = diamond, food = hexagon (AGENTS.md). On hardware panels the
## glyph is engraved INK; on the map it stays phosphor STATE.

var res := "":
	set(v):
		res = v
		queue_redraw()
var col: Color = Palette.STATE:
	set(v):
		col = v
		queue_redraw()


func _init(p_res: String = "") -> void:
	res = p_res
	custom_minimum_size = Vector2(14.0, 14.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


static func draw_shape(ci: CanvasItem, p_res: String, c: Vector2, r: float, col: Color) -> void:
	match p_res:
		"ore":
			ci.draw_colored_polygon(
				PackedVector2Array(
					[
						c + Vector2(0.0, -r),
						c + Vector2(r, 0.0),
						c + Vector2(0.0, r),
						c + Vector2(-r, 0.0)
					]
				),
				col
			)
		"food":
			var pts := PackedVector2Array()
			for k in 6:
				var ang := TAU * float(k) / 6.0
				pts.append(c + Vector2(cos(ang), sin(ang)) * r)
			ci.draw_colored_polygon(pts, col)


func _draw() -> void:
	draw_shape(self, res, size * 0.5, 5.0, col)
