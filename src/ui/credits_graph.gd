class_name CreditsGraph
extends Control
## Credits-over-time chart (greybox law, decisions #038): sampling and
## structure kept — one sample every 5 s of game time, last 120 kept.
## Drawing uses only default-theme values: the theme's own font, font
## size, and font color (gridlines are that color at low alpha). No
## custom styleboxes, fonts, or colors; the scoped-inset look is
## art-backlog work (docs/art_backlog.md). Reads the economy, never
## mutates it.

const SAMPLE_PERIOD := 5.0
const MAX_SAMPLES := 120
const PAD := 10.0

var economy: Economy
var samples: Array = []
var _next_sample := 0.0


func _init() -> void:
	# Layout v3 (#043): the graph lives in the sidebar's ECONOMY tab
	# (280px) — minimum 260x150, was 480x200 in the old bottom-right bay.
	# Sampling unchanged (5 s / 120 samples).
	custom_minimum_size = Vector2(260.0, 150.0)
	tooltip_text = "CREDITS OVER TIME. 5 s samples, last 120 kept. Down steps are purchases."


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
	var fg := get_theme_color("font_color", "Label")
	var font := get_theme_default_font()
	var font_size := get_theme_default_font_size()
	var inner := Rect2(Vector2(PAD, PAD), size - Vector2(PAD * 2.0, PAD * 2.0))
	if inner.size.x <= 0.0 or inner.size.y <= 0.0:
		return
	var grid := Color(fg, 0.25)
	for i in 5:
		var y := inner.position.y + inner.size.y * float(i) / 4.0
		draw_line(Vector2(inner.position.x, y), Vector2(inner.end.x, y), grid, 1.0)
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
	draw_polyline(pts, fg, 1.5, true)
	draw_string(
		font,
		inner.position + Vector2(2.0, float(font_size)),
		_fmt(hi),
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		font_size,
		fg
	)
	draw_string(
		font,
		Vector2(inner.position.x + 2.0, inner.end.y - 4.0),
		_fmt(lo),
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		font_size,
		fg
	)


func _fmt(v: float) -> String:
	return BigNum.from(v).to_string_compact()
