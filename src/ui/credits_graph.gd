class_name CreditsGraph
extends Control
## The scope inset: FIELD-dark, corner radius 0, 1px STATE_DIM frame,
## BRIGHT line, STATE_DIM gridlines. One sample every 5 s of game time,
## last 120 samples kept. Custom _draw; reads the economy, never
## mutates it.

const SAMPLE_PERIOD := 5.0
const MAX_SAMPLES := 120
const PAD := 10.0

var economy: Economy
var font: Font
var samples: Array = []
var _next_sample := 0.0
var _scope: StyleBoxFlat


func _init() -> void:
	custom_minimum_size = Vector2(480.0, 200.0)
	_scope = StyleBoxFlat.new()
	_scope.bg_color = Palette.FIELD
	_scope.set_border_width_all(1)
	_scope.border_color = Palette.STATE_DIM
	Chrome.tip(
		self,
		(
			"CREDITS OVER TIME. One sample every 5 s of game time; the last 120 are kept. "
			+ "Downward steps are purchases."
		)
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
	draw_style_box(_scope, Rect2(Vector2.ZERO, size))
	var inner := Rect2(Vector2(PAD, PAD), size - Vector2(PAD * 2.0, PAD * 2.0))
	if inner.size.x <= 0.0 or inner.size.y <= 0.0:
		return
	for i in 5:
		var y := inner.position.y + inner.size.y * float(i) / 4.0
		draw_line(Vector2(inner.position.x, y), Vector2(inner.end.x, y), Palette.STATE_DIM, 1.0)
	if samples.size() < 2:
		return
	var lo: float = samples.min()
	var hi: float = samples.max()
	if hi - lo < 1e-9:
		hi = lo + 1.0
	var pts := PackedVector2Array()
	for i in samples.size():
		var x := inner.position.x + inner.size.x * float(i) / float(samples.size() - 1)
		var y := inner.end.y - (float(samples[i]) - lo) / (hi - lo) * inner.size.y
		pts.append(Vector2(x, y))
	draw_polyline(pts, Palette.BRIGHT, 1.5, true)
	if font != null:
		draw_string(
			font,
			inner.position + Vector2(2.0, 12.0),
			_fmt(hi),
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			16,
			Palette.LABEL
		)
		draw_string(
			font,
			Vector2(inner.position.x + 2.0, inner.end.y - 4.0),
			_fmt(lo),
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			16,
			Palette.LABEL
		)


func _fmt(v: float) -> String:
	return BigNum.from(v).to_string_compact()
