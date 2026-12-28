class_name MapRenderer
extends Node2D
## Draws the macro map from economy state: static seeded starfield, stroked
## rings, names, route polylines in their resource colors, heading-triangle
## ships. Pure view: reads, never mutates.
## Color is information: stars are monochrome amber-gray (STAR_DIM/
## STAR_BRIGHT only); route lines carry their resource's hue (one hue per
## resource, from data/resources.json — the map's one color exemption);
## ships stay BRIGHT. The floating glyph row above nodes is gone: the
## system panel reports production now.
## Click within ~30 px of a system center selects it (second BRIGHT ring);
## clicking empty space deselects. In draw mode (modal, set by main.gd)
## node clicks emit selection_changed without moving the selection —
## main.gd routes them to the draft route instead. UI clicks never reach
## here: Controls consume them before unhandled input.

signal selection_changed(system_id: String)

const NODE_RADIUS := 16.0
const SELECT_RADIUS := 30.0
const STAR_COUNT := 400
const KEEPOUT_NODE := 90.0
const HUD_BLOCK := Vector2(340.0, 110.0)  # top-left viewport block, px
const ROUTE_W := 2.0

var economy: Economy
var font: SystemFont
var stars: Array = []
var selected_system := ""
var draw_mode := false
var draft_resource := ""
var draft_stops: Array = []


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
	## Keep-out zones (system nodes, HUD block) are rejection-sampled; the
	## fixed seed keeps the resampling deterministic (same seed -> same
	## starfield every run). Route keep-outs were simplified away with the
	## glyph row: routes are thin colored polylines, stars may sit near them.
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
		if _in_node_keepout(pos):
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
	if draw_mode:
		# Modal draw: node clicks go to the draft route (via main.gd);
		# the selection ring and empty-space deselect are suspended.
		if hit != "":
			selection_changed.emit(hit)
		return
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
	for r in economy.routes:
		_draw_route(r["stops"], _resource_color(String(r["resource"])), ROUTE_W)
	if draw_mode and not draft_stops.is_empty():
		_draw_draft()
	for id in economy.systems:
		_draw_system(economy.systems[id])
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


func _resource_color(res: String) -> Color:
	## Route hue from data/resources.json — the map's one color exemption.
	return Color(String(economy.resources.get(res, {}).get("route_color", "#ffffff")))


func _draw_route(stops: Array, color: Color, width: float) -> void:
	## Polyline through the stops; each segment trimmed to the ring edges:
	## lines touch the rings, never pierce them.
	for i in stops.size() - 1:
		var a: Vector2 = economy.systems[String(stops[i])]["pos"]
		var b: Vector2 = economy.systems[String(stops[i + 1])]["pos"]
		var dir := (b - a).normalized()
		if dir == Vector2.ZERO:
			continue
		draw_line(a + dir * NODE_RADIUS, b - dir * NODE_RADIUS, color, width, true)


func _draw_draft() -> void:
	## Live preview while drawing: the committed segments plus a thin
	## segment from the last stop to the cursor.
	var color := _resource_color(draft_resource)
	_draw_route(draft_stops, color, ROUTE_W)
	var last: Vector2 = economy.systems[String(draft_stops[draft_stops.size() - 1])]["pos"]
	var mouse := get_local_mouse_position()
	var dir := (mouse - last).normalized()
	if dir != Vector2.ZERO:
		draw_line(last + dir * NODE_RADIUS, mouse, color, 1.0, true)


func _draw_system(s: Dictionary) -> void:
	var pos: Vector2 = s["pos"]
	draw_arc(pos, NODE_RADIUS, 0.0, TAU, 48, Palette.STATE, 1.5, true)
	draw_string(
		font,
		pos + Vector2(-100.0, NODE_RADIUS + 24.0),
		String(s["name"]).to_upper(),
		HORIZONTAL_ALIGNMENT_CENTER,
		200.0,
		18,
		Palette.STATE
	)


func _draw_ship(s: Dictionary) -> void:
	## Heading triangle only: tip forward along the travel vector. No other markers.
	var ends := economy.ship_leg_endpoints(s)
	var a: Vector2 = ends[0]
	var b: Vector2 = ends[1]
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
