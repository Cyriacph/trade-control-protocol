class_name HUD
extends CanvasLayer
## Minimal HUD, built in code. Reads economy state once per frame.

const AMBER := Color("ffb000")
const GREEN := Color("2eff6b")

var economy: Economy
var credits_label: Label
var stock_label: Label
var ships_label: Label
var font: SystemFont


func _ready() -> void:
	font = SystemFont.new()
	font.font_names = PackedStringArray(["Cascadia Mono", "Consolas", "Menlo", "monospace"])
	credits_label = _label(Vector2(16.0, 12.0), 20, AMBER)
	stock_label = _label(Vector2(16.0, 44.0), 13, GREEN)
	ships_label = _label(Vector2(16.0, 690.0), 13, GREEN)


func _process(_delta: float) -> void:
	if economy == null:
		return
	credits_label.text = "CR %s" % economy.credits.to_string_compact()
	var lines := []
	for id in economy.systems:
		var s: Dictionary = economy.systems[id]
		var stocks := []
		for res in s["stock"]:
			stocks.append("%s %.1f" % [String(res), float(s["stock"][res])])
		lines.append("%s: %s" % [String(s["name"]).to_upper(), ", ".join(stocks)])
	stock_label.text = "\n".join(lines)
	ships_label.text = "SHIPS %d" % economy.ships.size()


func _label(pos: Vector2, size: int, col: Color) -> Label:
	var l := Label.new()
	l.position = pos
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	add_child(l)
	return l
