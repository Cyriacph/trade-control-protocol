class_name TopBar
extends PanelContainer
## Owned-only dashboard strip (greybox law, decisions #038): default
## engine theme — no custom styleboxes, fonts, or colors. Structure and
## metrics kept (60px full width, sized by the shell): MENU, CR value
## with trailing rate, FLEET, FACILITIES, DELIVERED. Commodities are
## never owned (design.md "The Corporate Ledger"), so they never appear
## here. Reads the economy once per frame; never mutates it.

signal menu_pressed

const SAMPLE_PERIOD := 0.5
const WINDOW_SECONDS := 10.0

var economy: Economy
var credits_label: Label
var income_label: Label
var fleet_label: Label
var facilities_label: Label
var delivered_label: Label
var _samples: Array = []
var _next_sample := 0.0


func _ready() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	add_child(row)
	var menu_button := Button.new()
	menu_button.text = "MENU"
	menu_button.tooltip_text = "MENU. Options live here. The galaxy does not pause."
	menu_button.pressed.connect(func() -> void: menu_pressed.emit())
	row.add_child(menu_button)
	credits_label = _label("")
	credits_label.tooltip_text = "CREDITS. The only global number. Earned by demand."
	row.add_child(credits_label)
	income_label = _label("")
	income_label.tooltip_text = "INCOME ESTIMATE. Trailing 10 s credit flow. Not a promise."
	row.add_child(income_label)
	fleet_label = _label("")
	fleet_label.tooltip_text = "FLEET. Ships owned. You own what moves."
	row.add_child(fleet_label)
	facilities_label = _label("")
	facilities_label.tooltip_text = "FACILITIES. Built assets. You own what makes."
	row.add_child(facilities_label)
	delivered_label = _label("")
	delivered_label.tooltip_text = "DELIVERED. Lifetime custody converted to credits."
	row.add_child(delivered_label)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(spacer)


func _label(text: String) -> Label:
	## Default-theme label, vertically centered in the strip; every top
	## bar label carries a native tooltip, so it takes mouse input.
	var l := Label.new()
	l.text = text
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_STOP
	return l


func _process(_delta: float) -> void:
	if economy == null:
		return
	credits_label.text = "CR %s" % economy.credits.to_string_compact()
	fleet_label.text = "FLEET %d" % economy.ships.size()
	facilities_label.text = "FACILITIES %d" % _facility_count()
	delivered_label.text = "DELIVERED %.1f" % economy.delivered
	if economy.time >= _next_sample:
		_next_sample = economy.time + SAMPLE_PERIOD
		_samples.append({"t": economy.time, "cr": economy.credits.to_float()})
		while _samples.size() > 2 and economy.time - float(_samples[0]["t"]) > WINDOW_SECONDS:
			_samples.pop_front()
		_update_income()


func _facility_count() -> int:
	## Owned assets: every facility on every planet, derived from
	## economy state. Read-only.
	var n := 0
	for id in economy.systems:
		for p in economy.systems[id].get("planets", []):
			n += p.get("facilities", []).size()
	return n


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
