class_name SystemPanel
extends PanelContainer
## Scene component: the right-side system bay (greybox, #038/#039/#040/#041).
## Skeleton from system_panel.tscn (Scroll > %Content), produced by
## generate_components.gd; all content is built here from economy state.
## Shows the selected system's PRODUCES / DEMANDS / STOCK, then NEW LINE
## buttons (one per resource, each in its route color — information, not
## styling). Clicking a button ARMS line drawing for that resource: the
## armed button stays highlighted (default-theme toggle), and the map
## switches to drag-create. ESC or re-clicking the button disarms.
## Line creation itself is the map's drag mechanic (decisions #041).

signal armed_changed

@export var system_id: String = "":
	set(v):
		system_id = v
		if is_node_ready():
			_rebuild()

var economy: Economy
var armed_resource := ""
var _stock_rows: Array = []
var _line_buttons: Dictionary = {}

@onready var _content: VBoxContainer = %Content


func _ready() -> void:
	visible = false
	if system_id != "":
		_rebuild()


func show_system(id: String) -> void:
	## Selection entry point used by the shell.
	visible = id != "" and economy != null and economy.systems.has(id)
	system_id = id if visible else ""


func arm(resource: String) -> void:
	if not economy.resources.has(resource):
		return
	armed_resource = resource
	_update_line_buttons()
	armed_changed.emit()


func disarm() -> void:
	if armed_resource == "":
		return
	armed_resource = ""
	_update_line_buttons()
	armed_changed.emit()


func _on_line_button(resource: String) -> void:
	## Re-clicking the armed button disarms; any other arms that resource.
	if armed_resource == resource:
		disarm()
	else:
		arm(resource)


func _update_line_buttons() -> void:
	for res_id in _line_buttons:
		var b: Button = _line_buttons[res_id]
		b.set_pressed_no_signal(String(res_id) == armed_resource)


func _process(_delta: float) -> void:
	if not visible or economy == null:
		return
	if not economy.systems.has(system_id):
		return
	var stock: Dictionary = economy.systems[system_id]["stock"]
	for entry in _stock_rows:
		var res: String = entry["res"]
		if stock.has(res):
			var line: Label = entry["label"]
			line.text = _stock_text(res, float(stock[res]))


func _rebuild() -> void:
	if not is_node_ready() or economy == null:
		return
	for c in _content.get_children():
		_content.remove_child(c)
		c.queue_free()
	_stock_rows.clear()
	_line_buttons.clear()
	if not economy.systems.has(system_id):
		return
	var s: Dictionary = economy.systems[system_id]
	_content.add_child(_label(String(s.get("name", system_id)).to_upper()))
	_content.add_child(_label("PRODUCES:"))
	var prod: Dictionary = s["produces"]
	if prod.is_empty():
		_content.add_child(_label("NOTHING. A CONSUMER."))
	for res in prod:
		_content.add_child(_label("%s +%.1f/s" % [_res_name(String(res)), float(prod[res])]))
	_content.add_child(_label("DEMANDS:"))
	var dem: Dictionary = s["demands"]
	if dem.is_empty():
		_content.add_child(_label("NONE. A GIVER."))
	for res in dem:
		_content.add_child(_label("%s -%.1f/s" % [_res_name(String(res)), float(dem[res])]))
	_content.add_child(_label("STOCK:"))
	for res in s["stock"]:
		var line := _label(_stock_text(String(res), float(s["stock"][res])))
		_tip(line, Tooltips.resource(economy, String(res)))
		_content.add_child(line)
		_stock_rows.append({"res": String(res), "label": line})
	_content.add_child(_label("NEW LINE:"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_content.add_child(row)
	for res in economy.resources:
		var res_id := String(res)
		var b := Button.new()
		b.text = _res_name(res_id)
		b.toggle_mode = true
		# Resource hue on the button: color is information (one per resource).
		b.add_theme_color_override("font_color", _route_color(res_id))
		b.tooltip_text = (
			"%s Arm, then drag ring to ring on the map. ESC disarms."
			% Tooltips.resource(economy, res_id)
		)
		b.pressed.connect(_on_line_button.bind(res_id))
		row.add_child(b)
		_line_buttons[res_id] = b
	_update_line_buttons()


func _stock_text(res: String, amount: float) -> String:
	return "%s %.1f / %d" % [_res_name(res), amount, int(economy.depot_cap)]


func _route_color(res: String) -> Color:
	return Color(String(economy.resources.get(res, {}).get("route_color", "#ffffff")))


func _label(text: String) -> Label:
	## Default-theme label.
	var l := Label.new()
	l.text = text
	return l


func _tip(l: Label, text: String) -> void:
	## Native tooltip (default theme) carrying the deadpan voice.
	l.mouse_filter = Control.MOUSE_FILTER_STOP
	l.tooltip_text = text


func _res_name(res: String) -> String:
	return String(economy.resources.get(res, {}).get("name", res)).to_upper()
