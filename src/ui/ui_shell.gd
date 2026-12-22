class_name UIShell
extends CanvasLayer
## Interface shell (greybox law, decisions #038): default engine theme
## everywhere — no custom styleboxes, fonts, colors, or custom tooltips
## (native tooltips carry the deadpan voice). Structure, metrics, and
## wiring kept: layer 120 above the CRT overlay (100); top bar 60px full
## width; outliner 280px; system panel 380px — now instantiated from the
## system_panel.tscn scene component; economy panel 48% width x 270px.
## Explicit rects re-fit on resize (#021); the map center is derived
## from these metrics (#037). The sim never pauses for any of this.

signal system_selected(system_id: String)
signal crt_toggled(on: bool)
signal fullscreen_toggled(on: bool)
signal quit_pressed
signal menu_opened
signal layout_refit

const TOP_BAR_H := 60.0
const OUTLINER_W := 280.0
const SYSTEM_PANEL_W := 380.0
const TABS_H := 270.0
const TABS_W_RATIO := 0.48
const EDGE := 10.0
const GAP := 8.0
const TOP_Y := 68.0  # top bar 60 + gap 8

const SYSTEM_PANEL_SCENE_PATH := "res://src/ui/components/system_panel.tscn"

var economy: Economy
var root: Control
var top_bar: TopBar
var outliner: Outliner
var system_panel: SystemPanel
var economy_tabs: EconomyTabs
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
	outliner = Outliner.new()
	outliner.economy = economy
	root.add_child(outliner)
	outliner.system_selected.connect(func(id: String) -> void: system_selected.emit(id))
	# Scene component pilot (#038): the system panel comes from its
	# .tscn (produced by components/generate_components.gd), not from
	# code-built nodes.
	system_panel = _load_panel_scene().instantiate() as SystemPanel
	system_panel.economy = economy
	root.add_child(system_panel)
	system_panel.build_requested.connect(_on_build_requested)
	economy_tabs = EconomyTabs.new()
	economy_tabs.economy = economy
	root.add_child(economy_tabs)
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


func _on_build_requested(planet_id: String, facility_name: String) -> void:
	## Components emit upward; the shell wires to the economy's existing
	## build API (decisions #038). The UI never mutates economy state.
	if system_panel.system_id == "":
		return
	if economy.build_facility(system_panel.system_id, planet_id, facility_name):
		system_panel.refresh()


func _layout() -> void:
	var vp := root.size
	top_bar.position = Vector2.ZERO
	top_bar.size = Vector2(vp.x, TOP_BAR_H)
	outliner.position = Vector2(EDGE, TOP_Y)
	outliner.size = Vector2(OUTLINER_W, maxf(120.0, vp.y - TOP_Y - EDGE))
	var tabs_w := roundf(vp.x * TABS_W_RATIO)
	economy_tabs.size = Vector2(tabs_w, TABS_H)
	economy_tabs.position = Vector2(vp.x - EDGE - tabs_w, vp.y - EDGE - TABS_H)
	system_panel.position = Vector2(vp.x - EDGE - SYSTEM_PANEL_W, TOP_Y)
	system_panel.size = Vector2(SYSTEM_PANEL_W, maxf(120.0, vp.y - EDGE - TABS_H - GAP - TOP_Y))
	menu.position = Vector2(EDGE, TOP_BAR_H + 4.0)
	menu.size = Vector2(340.0, 230.0)
	layout_refit.emit()


func map_center() -> Vector2:
	## Center of the free horizontal band between the outliner and the
	## system panel — derived from this shell's own layout metrics, never
	## a hardcoded vector, so panel-width changes move the map automatically.
	## The constrained case (panel visible) is used whether or not the
	## panel is shown, so the map never jumps on selection. Vertical:
	## viewport center. main.gd assigns this to MapRenderer.position —
	## the map is a component defined by its center.
	var vp := root.size
	var left := EDGE + OUTLINER_W + GAP
	var right := vp.x - EDGE - SYSTEM_PANEL_W - GAP
	return Vector2((left + right) * 0.5, vp.y * 0.5)


func _on_menu_pressed() -> void:
	menu.visible = not menu.visible
	if menu.visible:
		menu_opened.emit()


func show_system(id: String) -> void:
	outliner.set_selected(id)
	system_panel.show_system(id)


func set_crt_state(on: bool) -> void:
	menu.set_crt_state(on)


func set_fullscreen_state(on: bool) -> void:
	menu.set_fullscreen_state(on)
