class_name EconomyTabs
extends PanelContainer
## Bottom-right economy bay: 42% viewport width, 190px tall (sized by
## the shell). RESOURCES: 18px rows, one per system x resource (stock,
## +production, -demand). GRAPH: a FIELD-dark, radius-0 scope inset with
## a BRIGHT line and STATE_DIM gridlines — one phosphor element inside
## the dark panel.

const ROW_H := 28.0

var economy: Economy
var font: Font
var graph: CreditsGraph
var _tabs: TabContainer
var _grid: GridContainer
var _rows: Array = []
var _built_key := ""


func _ready() -> void:
	if economy == null:
		return
	Chrome.style_panel(self)
	_tabs = TabContainer.new()
	_tabs.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_tabs.add_theme_font_override("font", font)
	_tabs.add_theme_font_size_override("font_size", 16)
	_tabs.add_theme_color_override("font_selected_color", Palette.STATE)
	_tabs.add_theme_color_override("font_unselected_color", Palette.LABEL)
	_tabs.add_theme_color_override("font_hovered_color", Palette.STATE)
	_tabs.add_theme_stylebox_override("tab_selected", _tab_style(Palette.FIELD, Palette.STATE))
	_tabs.add_theme_stylebox_override(
		"tab_unselected", _tab_style(Palette.PANEL, Palette.STATE_DIM)
	)
	_tabs.add_theme_stylebox_override("tab_hovered", _tab_style(Palette.FIELD, Palette.STATE_DIM))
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
	graph.font = font
	graph_margin.add_child(graph)
	_rebuild_if_needed()


static func _tab_style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.content_margin_left = 10.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 3.0
	sb.content_margin_bottom = 3.0
	return sb


static func _cell(
	text: String, col: Color, font: Font, stop: bool = false, size: int = 18
) -> Label:
	var l := Chrome.label(text, size, col, font, stop)
	l.custom_minimum_size.y = ROW_H
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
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
		_grid.add_child(_cell(h, Palette.LABEL, font, false, 16))
	for id in economy.systems:
		var s: Dictionary = economy.systems[id]
		for res in s["stock"]:
			var res_id := String(res)
			_grid.add_child(_cell(String(s.get("name", id)).to_upper(), Palette.STATE, font))
			var cell := HBoxContainer.new()
			cell.custom_minimum_size.y = ROW_H
			cell.add_theme_constant_override("separation", 4)
			var g := Glyph.new(res_id)
			g.col = Palette.STATE
			cell.add_child(g)
			var nm := _cell(_res_name(res_id), Palette.STATE, font, true)
			Chrome.tip(nm, Tooltips.resource(economy, res_id))
			cell.add_child(nm)
			_grid.add_child(cell)
			var stock_label := _cell("", Palette.STATE, font, true)
			var prod_label := _cell("", Palette.STATE, font)
			var dem_label := _cell("", Palette.STATE, font)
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
		Chrome.tip(stock, Tooltips.resource(economy, res))
