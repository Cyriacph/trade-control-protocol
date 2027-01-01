class_name MapRenderer
extends Node2D
## Draws the macro map from economy state: static seeded starfield, stroked
## rings, names, route polylines in their resource colors, endpoint handles,
## heading-triangle ships. Pure view: reads, never mutates — drags emit
## requests upward (main.gd -> shell -> economy).
## Color is information: stars are monochrome amber-gray (STAR_DIM/
## STAR_BRIGHT only); route lines, endpoint handles, and ghost lines carry
## their resource's hue from data/resources.json; ships stay BRIGHT.
## Lines render above rings, below the UI layer (CanvasLayer 120).
##
## Input layering — Mini Metro drag mechanics (decisions #041), layered
## over the original click-select without breaking it:
##   armed        press on a ring starts a create-drag; everything else is
##                swallowed; click-select is suspended while armed.
##   unarmed      press on an endpoint handle (<= HANDLE_R of a terminal
##                stop) starts an extend-drag; press on a route segment
##                (<= INSERT_SNAP px, but only further than SELECT_RADIUS
##                from any ring, so ring clicks always win) starts an
##                insert-drag; any other press click-selects on press,
##                exactly as before. A handle/segment press that releases
##                within DRAG_CLICK_SLOP px falls back to click-select on
##                release — plain clicks behave exactly as before.

signal selection_changed(system_id: String)
signal route_create_requested(resource: String, stops: Array)
signal route_extend_requested(route_id: int, stop: String, at_end: int)
signal route_insert_requested(route_id: int, index: int, stop: String)

const NODE_RADIUS := 16.0
const SELECT_RADIUS := 30.0
const STAR_COUNT := 400
const KEEPOUT_NODE := 90.0
const HUD_BLOCK := Vector2(340.0, 110.0)  # top-left viewport block, px
const ROUTE_W := 2.0
const HANDLE_R := 10.0  # endpoint-handle hit radius
const HANDLE_VIS := 5.0  # endpoint-handle drawn radius
const INSERT_SNAP := 8.0  # press distance from a segment for insert
const DRAG_CLICK_SLOP := 6.0  # release movement below this = a click
const GHOST_ALPHA := 0.5

var economy: Economy
var font: SystemFont
var stars: Array = []
var selected_system := ""
var armed_resource := ""
var drag: Dictionary = {}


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
	## starfield every run).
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


func is_dragging() -> bool:
	return not drag.is_empty()


func cancel_drag() -> void:
	drag = {}


func _unhandled_input(event: InputEvent) -> void:
	if economy == null:
		return
	if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if event.pressed:
		_on_press(to_local(event.position))
	else:
		_on_release(to_local(event.position))


func _on_press(local: Vector2) -> void:
	if armed_resource != "":
		# Armed: press on a ring starts a create-drag; all else swallowed.
		var hit := _system_at(local)
		drag = {"type": "create", "from": hit} if hit != "" else {"type": "swallow"}
		return
	var handle := _handle_at(local)
	if not handle.is_empty():
		drag = {
			"type": "extend",
			"route_id": handle["route_id"],
			"at_end": handle["at_end"],
			"press": local,
		}
		return
	var seg := _segment_at(local)
	if not seg.is_empty():
		drag = {
			"type": "insert",
			"route_id": seg["route_id"],
			"index": seg["index"],
			"press": local,
		}
		return
	drag = {}
	_click_select(local)


func _on_release(local: Vector2) -> void:
	if drag.is_empty():
		return
	var d := drag
	drag = {}
	match String(d["type"]):
		"create":
			var hit := _system_at(local)
			# Release on another ring creates [A, B]; same ring or empty
			# space creates nothing and the mode stays armed.
			if hit != "" and hit != String(d["from"]):
				route_create_requested.emit(armed_resource, [String(d["from"]), hit])
		"extend", "insert":
			if local.distance_to(d["press"]) <= DRAG_CLICK_SLOP:
				_click_select(local)  # a click, not a drag
				return
			var hit := _system_at(local)
			if hit == "":
				return  # released on empty space: nothing
			if String(d["type"]) == "extend":
				route_extend_requested.emit(int(d["route_id"]), hit, int(d["at_end"]))
			else:
				# Segment i lies between stops i and i+1: insert at i+1.
				route_insert_requested.emit(int(d["route_id"]), int(d["index"]) + 1, hit)
		_:
			pass  # swallow: stays armed, nothing


func _click_select(local: Vector2) -> void:
	## Original click-to-select, unchanged: ring within SELECT_RADIUS
	## selects, empty space deselects.
	var hit := _system_at(local)
	if hit != selected_system:
		selected_system = hit
		selection_changed.emit(selected_system)
		queue_redraw()


func _system_at(local: Vector2) -> String:
	for id in economy.systems:
		if local.distance_to(economy.systems[id]["pos"]) <= SELECT_RADIUS:
			return String(id)
	return ""


func _handle_at(local: Vector2) -> Dictionary:
	## Endpoint handles sit on the terminal stops of every route.
	for r in economy.routes:
		var stops: Array = r["stops"]
		var terminals := [[String(stops[0]), 0], [String(stops[stops.size() - 1]), 1]]
		for t in terminals:
			var pos: Vector2 = economy.systems[String(t[0])]["pos"]
			if local.distance_to(pos) <= HANDLE_R:
				return {"route_id": int(r["id"]), "at_end": int(t[1])}
	return {}


func _segment_at(local: Vector2) -> Dictionary:
	## Segment presses only count away from rings, so click-select on a
	## stop always wins inside SELECT_RADIUS.
	if _system_at(local) != "":
		return {}
	for r in economy.routes:
		var stops: Array = r["stops"]
		for i in stops.size() - 1:
			var a: Vector2 = economy.systems[String(stops[i])]["pos"]
			var b: Vector2 = economy.systems[String(stops[i + 1])]["pos"]
			if _point_segment_dist(local, a, b) <= INSERT_SNAP:
				return {"route_id": int(r["id"]), "index": i}
	return {}


func _point_segment_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	if ab.length_squared() == 0.0:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(a + ab * t)


func _draw() -> void:
	if economy == null:
		return
	draw_rect(Rect2(-4000.0, -4000.0, 8000.0, 8000.0), Palette.VOID)
	for st in stars:
		draw_circle(st["pos"], st["size"] * 0.5, st["color"])
	for id in economy.systems:
		_draw_system(economy.systems[id])
	# Lines above rings, below the UI layer.
	for r in economy.routes:
		_draw_route(r["stops"], _resource_color(String(r["resource"])), ROUTE_W)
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
	for r in economy.routes:
		_draw_handles(r, _resource_color(String(r["resource"])))
	for s in economy.ships:
		_draw_ship(s)
	_draw_ghost()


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


func _draw_handles(r: Dictionary, color: Color) -> void:
	## Small circular endpoint handle at each terminal stop, in the
	## route's resource color: the grab point for extend-drags.
	var stops: Array = r["stops"]
	for stop_id in [String(stops[0]), String(stops[stops.size() - 1])]:
		var pos: Vector2 = economy.systems[stop_id]["pos"]
		draw_circle(pos, HANDLE_VIS, color)
		draw_arc(pos, HANDLE_VIS + 2.0, 0.0, TAU, 24, color, 1.0, true)


func _draw_ghost() -> void:
	## Ghost line at 50% alpha while dragging: create from the pressed
	## ring, extend from the terminal stop, insert from the press point.
	if drag.is_empty():
		return
	var mouse := get_local_mouse_position()
	var from := mouse
	var color := Color(1.0, 1.0, 1.0, GHOST_ALPHA)
	var trim := false
	match String(drag["type"]):
		"create":
			color = _resource_color(armed_resource)
			from = economy.systems[String(drag["from"])]["pos"]
			trim = true
		"extend":
			var r := economy.route_by_id(int(drag["route_id"]))
			if r.is_empty():
				return
			color = _resource_color(String(r["resource"]))
			var stops: Array = r["stops"]
			var terminal := (
				String(stops[0]) if int(drag["at_end"]) == 0 else String(stops[stops.size() - 1])
			)
			from = economy.systems[terminal]["pos"]
			trim = true
		"insert":
			var r := economy.route_by_id(int(drag["route_id"]))
			if r.is_empty():
				return
			color = _resource_color(String(r["resource"]))
			from = drag["press"]
		_:
			return  # swallow: no ghost
	color.a = GHOST_ALPHA
	if trim:
		var dir := (mouse - from).normalized()
		if dir == Vector2.ZERO:
			return
		from += dir * NODE_RADIUS
	draw_line(from, mouse, color, ROUTE_W, true)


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
