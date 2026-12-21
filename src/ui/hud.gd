class_name HUD
extends CanvasLayer
## Minimal HUD, built in code. Reads economy state once per frame.

var economy: Economy
var credits_label: Label
var stock_label: Label
var font: SystemFont


func _ready() -> void:
	font = SystemFont.new()
	font.font_names = PackedStringArray(["Cascadia Mono", "Consolas", "Menlo", "monospace"])
	credits_label = _label(Vector2(16.0, 12.0), 20, Palette.MONEY)
	stock_label = _label(Vector2(16.0, 44.0), 13, Palette.LABEL)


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
		lines.append("%s: %s" % [String(s["name"]), ", ".join(stocks)])
	stock_label.text = "\n".join(lines)


func _label(pos: Vector2, size: int, col: Color) -> Label:
	var l := Label.new()
	l.position = pos
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	add_child(l)
	return l
