class_name MapRenderer
extends Node2D
## Draws the macro map from economy state: static seeded starfield, stroked
## rings, shape glyphs for resources, heading-triangle ships, ring-trimmed
## route lines. Pure view: reads, never mutates.
## Color is information: stars are monochrome amber-gray (STAR_DIM/
## STAR_BRIGHT only); only game objects (nodes, glyphs, ships) are colored.
## Click within ~30 px of a system center selects it (second BRIGHT ring);
## clicking empty space deselects. UI clicks never reach here: Controls
## consume them before unhandled input.

signal selection_changed(system_id: String)

const NODE_RADIUS := 16.0
const SELECT_RADIUS := 30.0
const STAR_COUNT := 400
const KEEPOUT_NODE := 90.0
const KEEPOUT_ROUTE := 28.0
const HUD_BLOCK := Vector2(340.0, 110.0)  # top-left viewport block, px

var economy: Economy
var font: SystemFont
var stars: Array = []
var selected_system := ""


func _ready() -> void:
	## position — the map center — is assigned by main.gd BEFORE add_child:
	## the center of the UI free band, derived from the shell's layout
	## metrics (UIShell.map_center()), never a hardcoded constant.
	## Star bounds derive from it below.
	font = SystemFont.new()
	font.font_names = PackedStringArray(["Cascadia Mono", "Consolas", "Menlo", "monospace"])
	_make_stars()


func _make_stars() -> void:
	## Static starfield, generated once with a fixed seed: identical every
	## run, never flickers. Reference points for the player, not a screensaver.
	## Keep-out zones (system nodes, route lines, HUD block) are computed from
	## live economy state and rejection-sampled; the fixed seed keeps the
	## resampling deterministic (same seed -> same starfield every run).
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	# Sample in local coords covering the whole viewport, whatever the
	# map center or window size: lo/hi are the viewport corners in local
	# space.
	var lo := -position
	var hi := lo + get_viewport().get_visible_rect().size
	var hud_rect := Rect2(lo, HUD_BLOCK)
	for i in STAR_COUNT:
		stars.append(_sample_star(rng, hud_rect, lo, hi))


func _sample_star(
	rng: RandomNumberGenerator, hud_rect: Rect2, lo: Vector2, hi: Vector2
) -> Dictionary:
	var pos := Vector2.ZERO
	for attempt in 100:
		pos = Vector2(rng.randf_range(lo.x, hi.x), rng.randf_range(lo.y, hi.y))
		if hud_rect.has_point(pos):
			continue
		if _in_node_keepout(pos) or _in_route_keepout(pos):
			continue
		break
	var roll := rng.randf()
	var col := Palette.STAR_DIM
	var size := 1.0
	if roll >= 0.70:
		col = Palette.STAR_BRIGHT
		size = 1.5
	return {"pos": pos, "color": col, "size": size}


func _in_node_keepout(p: Vector2) -> bool:
	if economy == null:
		return false
	for id in economy.systems:
		if p.distance_to(economy.systems[id]["pos"]) < KEEPOUT_NODE:
			return true
	return false


func _in_route_keepout(p: Vector2) -> bool:
	if economy == null:
		return false
	for r in economy.routes:
		var a: Vector2 = economy.systems[r[0]]["pos"]
		var b: Vector2 = economy.systems[r[1]]["pos"]
		if _point_segment_dist(p, a, b) < KEEPOUT_ROUTE:
			return true
	return false


func _point_segment_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	if ab.length_squared() == 0.0:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(a + ab * t)


func _process(_delta: float) -> void:
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if economy == null:
		return
	if not (event is InputEventMouseButton and event.pressed):
		return
	if event.button_index != MOUSE_BUTTON_LEFT:
		return
	var local := to_local(event.position)
	var hit := ""
	for id in economy.systems:
		if local.distance_to(economy.systems[id]["pos"]) <= SELECT_RADIUS:
			hit = String(id)
			break
	if hit != selected_system:
		selected_system = hit
		selection_changed.emit(selected_system)
		queue_redraw()


func _draw() -> void:
	if economy == null:
		return
	draw_rect(Rect2(-4000.0, -4000.0, 8000.0, 8000.0), Palette.VOID)
	for st in stars:
		draw_circle(st["pos"], st["size"] * 0.5, st["color"])
	for id in economy.systems:
		_draw_system(economy.systems[id])
	# Route lines trimmed to the ring edges: they touch the rings, never pierce them.
	for r in economy.routes:
		var a: Vector2 = economy.systems[r[0]]["pos"]
		var b: Vector2 = economy.systems[r[1]]["pos"]
		var dir := (b - a).normalized()
		draw_line(a + dir * NODE_RADIUS, b - dir * NODE_RADIUS, Palette.STATE_DIM, 1.5, true)
	# Core dots on top of everything node-related.
	for id in economy.systems:
		draw_circle(economy.systems[id]["pos"], 3.0, Palette.BRIGHT)
	# Selection: a second BRIGHT ring just outside the normal STATE ring.
	if selected_system != "" and economy.systems.has(selected_system):
		draw_arc(
			economy.systems[selected_system]["pos"],
			NODE_RADIUS + 5.0,
			0.0,
			TAU,
			48,
			Palette.BRIGHT,
			1.5,
			true
		)
	for s in economy.ships:
		_draw_ship(s)


func _draw_system(s: Dictionary) -> void:
	var pos: Vector2 = s["pos"]
	draw_arc(pos, NODE_RADIUS, 0.0, TAU, 48, Palette.STATE, 1.5, true)
	var i := 0
	for res in s["produces"]:
		_draw_glyph(String(res), pos + Vector2(-34.0 - i * 16.0, -14.0))
		i += 1
	draw_string(
		font,
		pos + Vector2(-100.0, NODE_RADIUS + 24.0),
		String(s["name"]).to_upper(),
		HORIZONTAL_ALIGNMENT_CENTER,
		200.0,
		18,
		Palette.STATE
	)


func _draw_glyph(res: String, at: Vector2) -> void:
	## Unmistakable shapes only: ore = diamond, food = hexagon.
	var pts := PackedVector2Array()
	if res == "ore":
		pts = PackedVector2Array(
			[
				at + Vector2(0.0, -5.5),
				at + Vector2(5.0, 0.0),
				at + Vector2(0.0, 5.5),
				at + Vector2(-5.0, 0.0)
			]
		)
	elif res == "food":
		for k in 6:
			var ang := TAU * float(k) / 6.0
			pts.append(at + Vector2(cos(ang), sin(ang)) * 5.5)
	else:
		return
	draw_colored_polygon(pts, Palette.STATE)


func _draw_ship(s: Dictionary) -> void:
	## Heading triangle only: tip forward along the travel vector. No other markers.
	var a: Vector2 = economy.systems[s["from"]]["pos"]
	var b: Vector2 = economy.systems[s["to"]]["pos"]
	var dir := (b - a).normalized()
	if dir == Vector2.ZERO:
		return
	var at: Vector2 = economy.ship_position(s)
	var angle := dir.angle()
	var pts := PackedVector2Array(
		[
			at + Vector2(7.0, 0.0).rotated(angle),
			at + Vector2(-5.0, 4.5).rotated(angle),
			at + Vector2(-5.0, -4.5).rotated(angle)
		]
	)
	draw_colored_polygon(pts, Palette.BRIGHT)
