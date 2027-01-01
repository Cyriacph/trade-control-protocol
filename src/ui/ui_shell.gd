class_name UIShell
extends CanvasLayer
## Interface shell (greybox law, decisions #038/#040/#041): default engine
## theme everywhere — no custom styleboxes, fonts, or colors (native
## tooltips carry the deadpan voice; resource hues on route tags and
## NEW LINE buttons are information, not styling). Structure: layer 120
## above the CRT overlay (100); top bar 60px full width; left sidebar
## 280px (SYSTEMS / FLEET / ECONOMY tabs); system panel 380px from its
## .tscn scene component. Explicit rects re-fit on resize; the map center
## derives from these metrics. The sim never pauses for any of this.

signal system_selected(system_id: String)
signal crt_toggled(on: bool)
signal fullscreen_toggled(on: bool)
signal quit_pressed
signal menu_opened
signal layout_refit
signal armed_changed

const TOP_BAR_H := 60.0
const SIDEBAR_W := 280.0
const SYSTEM_PANEL_W := 380.0
const EDGE := 10.0
const GAP := 8.0
const TOP_Y := 68.0  # top bar 60 + gap 8

const SYSTEM_PANEL_SCENE_PATH := "res://src/ui/components/system_panel.tscn"

var economy: Economy
var root: Control
var top_bar: TopBar
var sidebar: Sidebar
var system_panel: SystemPanel
var menu: MenuPopup
var _panel_scene: PackedScene


func _ready() -> void:
	layer = 120
	root = Control.new()
	root.name = "UIShellRoot"
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_build()
	_fit()
	get_tree().root.size_changed.connect(_fit)


func _fit() -> void:
	root.position = Vector2.ZERO
	root.size = get_viewport().get_visible_rect().size
	if top_bar != null:
		_layout()


func _build() -> void:
	top_bar = TopBar.new()
	top_bar.economy = economy
	root.add_child(top_bar)
	top_bar.menu_pressed.connect(_on_menu_pressed)
	sidebar = Sidebar.new()
	sidebar.economy = economy
	root.add_child(sidebar)
	sidebar.system_selected.connect(func(id: String) -> void: system_selected.emit(id))
	sidebar.ship_buy_requested.connect(_on_ship_buy_requested)
	sidebar.route_remove_requested.connect(_on_route_remove_requested)
	# Scene component pilot (#038): the system panel comes from its
	# .tscn (produced by components/generate_components.gd), not from
	# code-built nodes.
	system_panel = _load_panel_scene().instantiate() as SystemPanel
	system_panel.economy = economy
	root.add_child(system_panel)
	system_panel.armed_changed.connect(func() -> void: armed_changed.emit())
	menu = MenuPopup.new()
	root.add_child(menu)
	menu.crt_toggled.connect(func(on: bool) -> void: crt_toggled.emit(on))
	menu.fullscreen_toggled.connect(func(on: bool) -> void: fullscreen_toggled.emit(on))
	menu.quit_pressed.connect(func() -> void: quit_pressed.emit())


func _load_panel_scene() -> PackedScene:
	## Lazy load: the .tscn is produced by components/generate_components.gd,
	## so a preload here would break import order on a fresh checkout.
	if _panel_scene == null:
		_panel_scene = load(SYSTEM_PANEL_SCENE_PATH) as PackedScene
	return _panel_scene


func _on_ship_buy_requested(route_id: int) -> void:
	## Components emit upward; the shell wires to the economy's API.
	## The UI never mutates economy state.
	economy.buy_ship(route_id)


func _on_route_remove_requested(route_id: int) -> void:
	economy.remove_route(route_id)


func create_line(resource: String, stops: Array) -> void:
	## Map drag-create lands here (main.gd forwards the map's signal);
	## the sim validates. A created line disarms the panel.
	if economy.create_route(resource, stops) >= 0:
		system_panel.disarm()


func extend_line(route_id: int, stop: String, at_end: int) -> void:
	economy.extend_route(route_id, stop, at_end)


func insert_line_stop(route_id: int, index: int, stop: String) -> void:
	economy.insert_stop(route_id, index, stop)


func _layout() -> void:
	var vp := root.size
	top_bar.position = Vector2.ZERO
	top_bar.size = Vector2(vp.x, TOP_BAR_H)
	sidebar.position = Vector2(EDGE, TOP_Y)
	sidebar.size = Vector2(SIDEBAR_W, maxf(120.0, vp.y - TOP_Y - EDGE))
	system_panel.position = Vector2(vp.x - EDGE - SYSTEM_PANEL_W, TOP_Y)
	system_panel.size = Vector2(SYSTEM_PANEL_W, maxf(120.0, vp.y - TOP_Y - EDGE))
	menu.position = Vector2(EDGE, TOP_BAR_H + 4.0)
	menu.size = Vector2(340.0, 230.0)
	layout_refit.emit()


func map_center() -> Vector2:
	## Center of the free horizontal band between the sidebar and the
	## system panel — derived from this shell's own layout metrics, never
	## a hardcoded vector, so panel-width changes move the map automatically.
	## The constrained case (panel visible) is used whether or not the
	## panel is shown, so the map never jumps on selection. Vertical:
	## viewport center. main.gd assigns this to MapRenderer.position —
	## the map is a component defined by its center.
	var vp := root.size
	var left := EDGE + SIDEBAR_W + GAP
	var right := vp.x - EDGE - SYSTEM_PANEL_W - GAP
	return Vector2((left + right) * 0.5, vp.y * 0.5)


func _on_menu_pressed() -> void:
	menu.visible = not menu.visible
	if menu.visible:
		menu_opened.emit()


func show_system(id: String) -> void:
	sidebar.set_selected(id)
	system_panel.show_system(id)


func is_armed() -> bool:
	return system_panel.armed_resource != ""


func armed_resource() -> String:
	return system_panel.armed_resource


func disarm() -> void:
	system_panel.disarm()


func set_crt_state(on: bool) -> void:
	menu.set_crt_state(on)


func set_fullscreen_state(on: bool) -> void:
	menu.set_fullscreen_state(on)
