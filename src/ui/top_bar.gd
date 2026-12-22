class_name TopBar
extends PanelContainer
## Always-visible full-width top bar: MENU, credits, a trailing income
## estimate, ship count, total delivered. Reads the economy once per frame;
## never mutates it. The income estimate is a 10 s window of credit flow
## (deliveries pay, builds spend — both read as weather).

signal menu_pressed

const SAMPLE_PERIOD := 0.5
const WINDOW_SECONDS := 10.0

var economy: Economy
var font: Font
var credits_label: Label
var income_label: Label
var ships_label: Label
var delivered_label: Label
var _samples: Array = []
var _next_sample := 0.0


func _ready() -> void:
	UIKit.style_panel(self)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	add_child(row)
	var menu_button := Button.new()
	menu_button.text = "MENU"
	UIKit.style_button(menu_button, font)
	menu_button.tooltip_text = "MENU. Options live here. The galaxy does not pause."
	menu_button.pressed.connect(func() -> void: menu_pressed.emit())
	row.add_child(menu_button)
	credits_label = UIKit.label("", 16, Palette.MONEY, font)
	credits_label.tooltip_text = "CREDITS. BigNum-backed; the compact display rounds."
	row.add_child(credits_label)
	income_label = UIKit.label("", 13, Palette.MONEY, font)
	income_label.tooltip_text = (
		"INCOME ESTIMATE. Trailing credit flow, last 10 s of game time. "
		+ "An estimate, not a promise."
	)
	row.add_child(income_label)
	ships_label = UIKit.label("", 13, Palette.LABEL, font)
	ships_label.tooltip_text = "SHIPS. Fleet headcount. They do not rest."
	row.add_child(ships_label)
	delivered_label = UIKit.label("", 13, Palette.LABEL, font)
	delivered_label.tooltip_text = "DELIVERED. Lifetime cargo units moved. Telemetry."
	row.add_child(delivered_label)


func _process(_delta: float) -> void:
	if economy == null:
		return
	credits_label.text = "CR %s" % economy.credits.to_string_compact()
	ships_label.text = "SHIPS %d" % economy.ships.size()
	delivered_label.text = "DELIVERED %.1f" % economy.delivered
	if economy.time >= _next_sample:
		_next_sample = economy.time + SAMPLE_PERIOD
		_samples.append({"t": economy.time, "cr": economy.credits.to_float()})
		while _samples.size() > 2 and economy.time - float(_samples[0]["t"]) > WINDOW_SECONDS:
			_samples.pop_front()
		_update_income()


func _update_income() -> void:
	if _samples.size() < 2:
		income_label.text = ""
		return
	var first: Dictionary = _samples[0]
	var last: Dictionary = _samples[_samples.size() - 1]
	var span := float(last["t"]) - float(first["t"])
	if span <= 0.0:
		return
	var rate := (float(last["cr"]) - float(first["cr"])) / span
	income_label.text = "%+.2f/s" % rate
