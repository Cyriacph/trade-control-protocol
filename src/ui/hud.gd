class_name HUD
extends CanvasLayer
## Minimal HUD, built in code. Reads economy state once per frame.

var economy: Economy
var credits_label: Label
var stock_label: Label


func _ready() -> void:
	credits_label = _label(Vector2(16.0, 12.0), 20)
	stock_label = _label(Vector2(16.0, 44.0), 13)


func _process(_delta: float) -> void:
	if economy == null:
		return
	credits_label.text = "CR %s" % economy.credits.to_string_compact()
	var lines := []
	for id in economy.planets:
		var p: Dictionary = economy.planets[id]
		if String(p.get("kind", "planet")) == "star":
			continue
		var stocks := []
		for res in p["stock"]:
			stocks.append("%s %.1f" % [String(res), float(p["stock"][res])])
		lines.append("%s: %s" % [String(p["name"]), ", ".join(stocks)])
	stock_label.text = "\n".join(lines)


func _label(pos: Vector2, size: int) -> Label:
	var l := Label.new()
	l.position = pos
	l.add_theme_font_size_override("font_size", size)
	add_child(l)
	return l
