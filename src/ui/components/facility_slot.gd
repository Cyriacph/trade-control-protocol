class_name FacilitySlot
extends Button
## Scene component: one planet facility slot (greybox pilot, #038).
## Greybox law: default engine theme, no custom styling — with ONE
## exception (decisions #042): a pending site custom-draws its resource
## glyph as a HOLLOW outline plus a 2px progress bar in this slot's own
## _draw, neutral gray, ALERT red only while stalled. Everything else
## stays default-theme. Scene file facility_slot.tscn is produced by
## generate_components.gd — never hand-edited.

signal build_requested(facility_name: String)

enum SlotState { EMPTY, BUILDING, BUILT }

const MIN_SIZE := Vector2(96.0, 40.0)
const STALL_AFTER := 2.0  # seconds of frozen progress on an empty depot
const GLYPH_R := 9.0
const BAR_H := 2.0

@export var facility_name: String = "":
	set(v):
		facility_name = v
		_refresh()
		queue_redraw()
@export var state: SlotState = SlotState.EMPTY:
	set(v):
		state = v
		# Pending sites shed the button chrome: the custom draw is the
		# whole visual, and the slot is inert while building anyway.
		flat = v == SlotState.BUILDING
		_refresh()
		queue_redraw()
@export var progress: float = 0.0:
	set(v):
		progress = v
		_refresh()
		queue_redraw()
@export var build_resource: String = "":
	set(v):
		build_resource = v
		queue_redraw()

var stock_empty := false  # written by the system panel each frame
var _stalled := false
var _stall_time := 0.0
var _last_progress := 0.0


func _ready() -> void:
	custom_minimum_size = MIN_SIZE
	pressed.connect(_on_pressed)
	_refresh()


func _process(delta: float) -> void:
	## Stall detection: no depot stock AND frozen progress for over
	## STALL_AFTER seconds turns the progress bar ALERT red.
	if state != SlotState.BUILDING:
		_stall_time = 0.0
		_last_progress = progress
		_set_stalled(false)
		return
	var frozen := progress == _last_progress
	_last_progress = progress
	if stock_empty and frozen:
		_stall_time += delta
	else:
		_stall_time = 0.0
	_set_stalled(_stall_time > STALL_AFTER)


func _set_stalled(on: bool) -> void:
	if _stalled != on:
		_stalled = on
		queue_redraw()


func _on_pressed() -> void:
	## Clicking an empty slot requests its facility; pending and built
	## slots are inert.
	if state == SlotState.EMPTY and facility_name != "":
		build_requested.emit(facility_name)


func _refresh() -> void:
	if not is_node_ready():
		return
	match state:
		SlotState.EMPTY:
			if facility_name == "":
				text = "EMPTY"
			else:
				text = "BUILD %s" % facility_name.to_upper()
		SlotState.BUILDING:
			# The custom draw carries the pending visual (hollow glyph +
			# progress bar); the text stays clear so they never overlap.
			text = ""
		SlotState.BUILT:
			text = facility_name.to_upper()


func _draw() -> void:
	## Greybox exception (#042): pending sites only. Hollow resource
	## glyph with a 2px progress bar underneath, width = absorbed /
	## required. Neutral gray; ALERT red only while stalled.
	if state != SlotState.BUILDING:
		return
	var col: Color = Palette.ALERT if _stalled else Palette.NEUTRAL
	var center := Vector2(size.x * 0.5, size.y * 0.5 - 6.0)
	var pts := _glyph_points(center)
	if pts.size() > 1:
		var closed := pts.duplicate()
		closed.append(pts[0])
		draw_polyline(closed, col, 1.5, true)
	var bar_w := (size.x - 12.0) * clampf(progress, 0.0, 1.0)
	if bar_w > 0.0:
		draw_rect(Rect2(Vector2(6.0, size.y - 8.0), Vector2(bar_w, BAR_H)), col)


func _glyph_points(center: Vector2) -> PackedVector2Array:
	## Same shapes as the map (ore = diamond, food = hexagon), hollow.
	var pts := PackedVector2Array()
	if build_resource == "ore":
		pts = PackedVector2Array(
			[
				center + Vector2(0.0, -GLYPH_R),
				center + Vector2(GLYPH_R * 0.9, 0.0),
				center + Vector2(0.0, GLYPH_R),
				center + Vector2(-GLYPH_R * 0.9, 0.0),
			]
		)
	elif build_resource == "food":
		for k in 6:
			var ang := TAU * float(k) / 6.0
			pts.append(center + Vector2(cos(ang), sin(ang)) * GLYPH_R)
	return pts
