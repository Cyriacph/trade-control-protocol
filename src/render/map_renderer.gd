class_name MapRenderer
extends Node2D
## Draws the macro map from economy state. Retro terminal: stroked rings,
## shape glyphs for resources, heading-triangle ships. Pure view: reads,
## never mutates.

const BG := Color("020403")
const GREEN := Color("2eff6b")
const DIM := Color("1a5c33")
const AMBER := Color("ffb000")
const LABEL := Color("5ade8d")
const NODE_RADIUS := 14.0

var economy: Economy
var font: SystemFont


func _ready() -> void:
	position = Vector2(640.0, 360.0)
	font = SystemFont.new()
	font.font_names = PackedStringArray(["Cascadia Mono", "Consolas", "Menlo", "monospace"])


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if economy == null:
		return
	draw_rect(Rect2(-4000.0, -4000.0, 8000.0, 8000.0), BG)
	for r in economy.routes:
		var a: Vector2 = economy.systems[r[0]]["pos"]
		var b: Vector2 = economy.systems[r[1]]["pos"]
		draw_line(a, b, DIM, 1.5, true)
	for id in economy.systems:
		_draw_system(economy.systems[id])
	for s in economy.ships:
		_draw_ship(s)


func _draw_system(s: Dictionary) -> void:
	var pos: Vector2 = s["pos"]
	draw_arc(pos, NODE_RADIUS, 0.0, TAU, 48, GREEN, 1.5, true)
	draw_circle(pos, 2.5, GREEN)
	var i := 0
	for res in s["produces"]:
		_draw_glyph(String(res), pos + Vector2(-NODE_RADIUS - 8.0 - i * 12.0, 0.0))
		i += 1
	draw_string(
		font,
		pos + Vector2(-100.0, NODE_RADIUS + 18.0),
		String(s["name"]).to_upper(),
		HORIZONTAL_ALIGNMENT_CENTER,
		200.0,
		14,
		LABEL
	)


func _draw_glyph(res: String, at: Vector2) -> void:
	var pts := PackedVector2Array()
	if res == "ore":
		pts = PackedVector2Array([
			at + Vector2(0.0, -4.0), at + Vector2(3.5, 0.0),
			at + Vector2(0.0, 4.0), at + Vector2(-3.5, 0.0)
		])
	elif res == "food":
		for k in 6:
			var ang := TAU * float(k) / 6.0
			pts.append(at + Vector2(cos(ang), sin(ang)) * 4.0)
	else:
		return
	draw_colored_polygon(pts, DIM)


func _draw_ship(s: Dictionary) -> void:
	var a: Vector2 = economy.systems[s["from"]]["pos"]
	var b: Vector2 = economy.systems[s["to"]]["pos"]
	var dir := (b - a).normalized()
	if dir == Vector2.ZERO:
		return
	var at: Vector2 = economy.ship_position(s)
	var angle := dir.angle()
	var pts := PackedVector2Array([
		at + Vector2(7.0, 0.0).rotated(angle),
		at + Vector2(-5.0, 4.5).rotated(angle),
		at + Vector2(-5.0, -4.5).rotated(angle)
	])
	draw_colored_polygon(pts, AMBER)
