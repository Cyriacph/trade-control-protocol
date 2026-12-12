class_name MapRenderer
extends Node2D
## Draws the system from economy state. Pure view: reads, never mutates.

var economy: Economy

const BG := Color("07090f")
const ROUTE := Color("39445a")
const LABEL := Color("c9d4e4")
const SHIP := Color("e8eef7")


func _ready() -> void:
	position = Vector2(640.0, 360.0)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if economy == null:
		return
	draw_rect(Rect2(-4000.0, -4000.0, 8000.0, 8000.0), BG)
	for r in economy.routes:
		var a: Vector2 = economy.planets[r[0]]["pos"]
		var b: Vector2 = economy.planets[r[1]]["pos"]
		draw_line(a, b, ROUTE, 2.0, true)
	for id in economy.planets:
		var p: Dictionary = economy.planets[id]
		var pos: Vector2 = p["pos"]
		var radius := 26.0 if String(p.get("kind", "planet")) == "star" else 10.0
		var col := Color(String(p["color"]))
		draw_circle(pos, radius + 4.0, col.darkened(0.65))
		draw_circle(pos, radius, col)
		draw_string(
			ThemeDB.fallback_font,
			pos + Vector2(-20.0, radius + 24.0),
			String(p["name"]),
			HORIZONTAL_ALIGNMENT_CENTER,
			-1.0,
			14,
			LABEL
		)
	for s in economy.ships:
		draw_circle(economy.ship_position(s), 3.5, SHIP)
