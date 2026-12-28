class_name SystemPanel
extends PanelContainer
## Scene component: the right-side system bay (greybox, #038/#039/#040).
## Skeleton from system_panel.tscn (Scroll > %Content), produced by
## generate_components.gd; all content is built here from economy state.
## Shows the selected system's PRODUCES / DEMANDS / STOCK, then NEW ROUTE
## buttons (one per resource, each in its route color — information, not
## styling). Draw mode is modal: the panel lists the growing stop list,
## system clicks append stops (consecutive duplicates skipped), DONE
## commissions the route (free), ESC cancels (wired in main.gd).

signal route_create_requested(resource: String, stops: Array)
signal draw_changed

@export var system_id: String = "":
	set(v):
		system_id = v
		if is_node_ready():
			_rebuild()

var economy: Economy
var drawing := false
var draft_resource := ""
var draft_stops: Array = []
var _stock_rows: Array = []

@onready var _content: VBoxContainer = %Content


func _ready() -> void:
	visible = false
	if system_id != "":
		_rebuild()


func show_system(id: String) -> void:
	## Selection entry point used by the shell. Ignored mid-draw: draw
	## mode is modal and keeps the panel on the draft.
	if drawing:
		return
	visible = id != "" and economy != null and economy.systems.has(id)
	system_id = id if visible else ""


func start_draw(resource: String) -> void:
	if system_id == "" or not economy.resources.has(resource):
		return
	drawing = true
	draft_resource = resource
	draft_stops = [system_id]
	_rebuild()
	draw_changed.emit()


func append_stop(id: String) -> void:
	if not drawing or not economy.systems.has(id):
		return
	if draft_stops.size() >= Economy.MAX_ROUTE_STOPS:
		return
	if String(draft_stops[draft_stops.size() - 1]) == id:
		return  # consecutive duplicates are skipped, never appended
	draft_stops.append(id)
	_rebuild()
	draw_changed.emit()


func cancel_draw() -> void:
	if not drawing:
		return
	drawing = false
	draft_resource = ""
	draft_stops = []
	_rebuild()
	draw_changed.emit()


func finish_draw() -> void:
	## Called by the shell after the economy handled the route request.
	cancel_draw()


func _on_done() -> void:
	if draft_stops.size() < Economy.MIN_ROUTE_STOPS:
		return
	route_create_requested.emit(draft_resource, draft_stops.duplicate())


func _process(_delta: float) -> void:
	if not visible or drawing or economy == null:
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
	if drawing:
		_rebuild_draw()
		return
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
	_content.add_child(_label("NEW ROUTE:"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_content.add_child(row)
	for res in economy.resources:
		var res_id := String(res)
		var b := Button.new()
		b.text = _res_name(res_id)
		# Resource hue on the button: color is information (one per resource).
		b.add_theme_color_override("font_color", _route_color(res_id))
		b.tooltip_text = (
			"%s Free to draw. Ships are billed separately." % Tooltips.resource(economy, res_id)
		)
		b.pressed.connect(_on_new_route.bind(res_id))
		row.add_child(b)


func _rebuild_draw() -> void:
	_content.add_child(_label("DRAWING %s LINE" % _res_name(draft_resource)))
	_content.add_child(_label("STOPS %d / %d" % [draft_stops.size(), Economy.MAX_ROUTE_STOPS]))
	for id in draft_stops:
		var s: Dictionary = economy.systems.get(String(id), {})
		_content.add_child(_label("> %s" % String(s.get("name", id)).to_upper()))
	_content.add_child(_label("CLICK SYSTEMS ON THE MAP TO APPEND."))
	_content.add_child(_label("ESC CANCELS. NOTHING IS CHARGED."))
	var done := Button.new()
	done.text = "DONE"
	done.disabled = draft_stops.size() < Economy.MIN_ROUTE_STOPS
	done.tooltip_text = "COMMISSION ROUTE. Free. Ships are billed separately."
	done.pressed.connect(_on_done)
	_content.add_child(done)


func _on_new_route(resource: String) -> void:
	start_draw(resource)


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
