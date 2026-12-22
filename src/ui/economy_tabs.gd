class_name EconomyTabs
extends PanelContainer
## Bottom-right economy bay (greybox law, decisions #038): default
## engine theme. Structure and metrics kept (48% viewport width x 270px,
## sized by the shell): RESOURCES table (28px rows, one per system x
## resource: stock, +production, -demand; resource names as text —
## glyph art suspended) and GRAPH (credits over time). Reads the economy
## once per frame; never mutates it.

const ROW_H := 28.0

var economy: Economy
var graph: CreditsGraph
var _tabs: TabContainer
var _grid: GridContainer
var _rows: Array = []
var _built_key := ""


func _ready() -> void:
	if economy == null:
		return
	_tabs = TabContainer.new()
	add_child(_tabs)
	var res_tab := ScrollContainer.new()
	res_tab.name = "RESOURCES"
	res_tab.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tabs.add_child(res_tab)
	_grid = GridContainer.new()
	_grid.columns = 5
	_grid.add_theme_constant_override("h_separation", 14)
	_grid.add_theme_constant_override("v_separation", 0)
	res_tab.add_child(_grid)
	var graph_margin := MarginContainer.new()
	graph_margin.name = "GRAPH"
	graph_margin.add_theme_constant_override("margin_left", 10)
	graph_margin.add_theme_constant_override("margin_right", 10)
	graph_margin.add_theme_constant_override("margin_top", 10)
	graph_margin.add_theme_constant_override("margin_bottom", 10)
	_tabs.add_child(graph_margin)
	graph = CreditsGraph.new()
	graph.economy = economy
	graph_margin.add_child(graph)
	_rebuild_if_needed()


static func _cell(text: String, stop: bool = false) -> Label:
	## Default-theme table cell; 28px row metric kept as layout.
	var l := Label.new()
	l.text = text
	l.custom_minimum_size.y = ROW_H
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if stop:
		l.mouse_filter = Control.MOUSE_FILTER_STOP
	return l


func _process(_delta: float) -> void:
	if economy == null:
		return
	_rebuild_if_needed()
	_update_values()


func _rows_key() -> String:
	var parts := []
	for id in economy.systems:
		var s: Dictionary = economy.systems[id]
		for res in s["stock"]:
			parts.append("%s/%s" % [id, res])
	return ",".join(parts)


func _rebuild_if_needed() -> void:
	var key := _rows_key()
	if key == _built_key:
		return
	_built_key = key
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()
	_rows.clear()
	for h in ["SYSTEM", "RESOURCE", "STOCK", "+PROD", "-DEMAND"]:
		_grid.add_child(_cell(h))
	for id in economy.systems:
		var s: Dictionary = economy.systems[id]
		for res in s["stock"]:
			var res_id := String(res)
			_grid.add_child(_cell(String(s.get("name", id)).to_upper()))
			var nm := _cell(_res_name(res_id), true)
			nm.tooltip_text = Tooltips.resource(economy, res_id)
			_grid.add_child(nm)
			var stock_label := _cell("", true)
			var prod_label := _cell("")
			var dem_label := _cell("")
			_grid.add_child(stock_label)
			_grid.add_child(prod_label)
			_grid.add_child(dem_label)
			(
				_rows
				. append(
					{
						"system_id": String(id),
						"res": res_id,
						"stock": stock_label,
						"prod": prod_label,
						"dem": dem_label,
					}
				)
			)


func _res_name(res: String) -> String:
	return String(economy.resources.get(res, {}).get("name", res)).to_upper()


func _update_values() -> void:
	for row in _rows:
		if not economy.systems.has(row["system_id"]):
			continue
		var s: Dictionary = economy.systems[row["system_id"]]
		var res: String = row["res"]
		var stock: Label = row["stock"]
		var prod: Label = row["prod"]
		var dem: Label = row["dem"]
		if not s["stock"].has(res):
			continue
		stock.text = "%.1f" % float(s["stock"][res])
		var pr := float(s["produces"].get(res, 0.0))
		var dr := float(s.get("demand", {}).get(res, 0.0))
		if pr > 0.0:
			prod.text = "+%.1f" % pr
		else:
			prod.text = "-"
		if dr > 0.0:
			dem.text = "-%.1f" % dr
		else:
			dem.text = "-"
		stock.tooltip_text = Tooltips.resource(economy, res)
