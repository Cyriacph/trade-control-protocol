class_name CreditsGraph
extends Control
## Line chart of credits over game time: one sample every 5 s of game
## time, last 120 samples kept. STATE line on VOID, faint MONEY gridlines.
## Custom _draw; reads the economy, never mutates it.

const SAMPLE_PERIOD := 5.0
const MAX_SAMPLES := 120

var economy: Economy
var font: Font
var samples: Array = []
var _next_sample := 0.0


func _init() -> void:
	custom_minimum_size = Vector2(360.0, 160.0)
	tooltip_text = (
		"CREDITS OVER TIME. One sample every 5 s of game time; the last 120 "
		+ "are kept. Downward steps are purchases."
	)


func _process(_delta: float) -> void:
	if economy == null:
		return
	if economy.time >= _next_sample:
		_next_sample = economy.time + SAMPLE_PERIOD
		samples.append(economy.credits.to_float())
		while samples.size() > MAX_SAMPLES:
			samples.pop_front()
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Palette.VOID, true)
	var grid := Color(Palette.MONEY, 0.12)
	for i in 5:
		var y := size.y * float(i) / 4.0
		draw_line(Vector2(0.0, y), Vector2(size.x, y), grid, 1.0)
	if samples.size() < 2:
		return
	var lo: float = samples.min()
	var hi: float = samples.max()
	if hi - lo < 1e-9:
		hi = lo + 1.0
	var pts := PackedVector2Array()
	for i in samples.size():
		var x := size.x * float(i) / float(samples.size() - 1)
		var y := size.y - (float(samples[i]) - lo) / (hi - lo) * size.y
		pts.append(Vector2(x, y))
	draw_polyline(pts, Palette.STATE, 1.5, true)
	if font != null:
		draw_string(
			font, Vector2(4.0, 14.0), _fmt(hi), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Palette.LABEL
		)
		draw_string(
			font,
			Vector2(4.0, size.y - 4.0),
			_fmt(lo),
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			10,
			Palette.LABEL
		)


func _fmt(v: float) -> String:
	return BigNum.from(v).to_string_compact()
