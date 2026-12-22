class_name EconomyTabs
extends TabContainer
## Bottom-right tabbed container. RESOURCES: one row per system x resource
## (stock, +production, -demand). GRAPH: credits over time (CreditsGraph).
## Reads the economy once per frame; never mutates it.

var economy: Economy
var font: Font
var graph: CreditsGraph
var _grid: GridContainer
var _rows: Array = []
var _built_key := ""


func _ready() -> void:
	if economy == null:
		return
	var res_tab := ScrollContainer.new()
	res_tab.name = "RESOURCES"
	res_tab.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(res_tab)
	_grid = GridContainer.new()
	_grid.columns = 5
	_grid.add_theme_constant_override("h_separation", 14)
	_grid.add_theme_constant_override("v_separation", 2)
	res_tab.add_child(_grid)
	graph = CreditsGraph.new()
	graph.name = "GRAPH"
	graph.economy = economy
	graph.font = font
	add_child(graph)
	add_theme_stylebox_override("panel", UIKit.panel_style())
	add_theme_font_override("font", font)
	add_theme_font_size_override("font_size", 12)
	add_theme_color_override("font_selected_color", Palette.STATE)
	add_theme_color_override("font_unselected_color", Palette.LABEL)
	add_theme_stylebox_override("tab_selected", UIKit.panel_style(Palette.STATE, 4.0))
	add_theme_stylebox_override("tab_unselected", UIKit.panel_style(Palette.DIM, 4.0))
	add_theme_stylebox_override("tab_hovered", UIKit.panel_style(Palette.LABEL, 4.0))
	_rebuild_if_needed()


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
		_grid.add_child(UIKit.label(h, 11, Palette.STATE, font))
	for id in economy.systems:
		var s: Dictionary = economy.systems[id]
		for res in s["stock"]:
			var res_id := String(res)
			_grid.add_child(
				UIKit.label(String(s.get("name", id)).to_upper(), 11, Palette.LABEL, font)
			)
			var cell := HBoxContainer.new()
			cell.add_theme_constant_override("separation", 4)
			cell.add_child(Glyph.new(res_id))
			var nm := UIKit.label(_res_name(res_id), 11, Palette.LABEL, font)
			nm.tooltip_text = Tooltips.resource(economy, res_id)
			cell.add_child(nm)
			_grid.add_child(cell)
			var stock_label := UIKit.label("", 11, Palette.STATE, font)
			var prod_label := UIKit.label("", 11, Palette.LABEL, font)
			var dem_label := UIKit.label("", 11, Palette.LABEL, font)
			_grid.add_child(stock_label)
			_grid.add_child(prod_label)
			_grid.add_child(dem_label)
			_rows.append(
				{
					"system_id": String(id),
					"res": res_id,
					"stock": stock_label,
					"prod": prod_label,
					"dem": dem_label
				}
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
