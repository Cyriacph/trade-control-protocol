class_name UIShell
extends CanvasLayer
## Paradox-style UI shell, built in code (one-scene law, decisions #002).
## Layer 50: below the CRT overlay (100). Panel law: VOID background, 1px
## STATE border, mono SystemFont, uppercase headers, MONEY only for costs
## and things that pay. Layout uses explicit rectangles re-fit on resize:
## anchors do not resolve reliably under a CanvasLayer parent (#021).
## Designed for 1280x720; the sim never pauses for any of this.

signal system_selected(system_id: String)
signal crt_toggled(on: bool)
signal fullscreen_toggled(on: bool)
signal quit_pressed
signal menu_opened

const TOP_BAR_H := 48.0
const OUTLINER_W := 250.0
const SYSTEM_PANEL_W := 340.0
const TABS_W := 440.0
const TABS_H := 250.0
const MARGIN := 8.0

var economy: Economy
var font: Font
var root: Control
var top_bar: TopBar
var outliner: Outliner
var system_panel: SystemPanel
var economy_tabs: EconomyTabs
var menu: MenuPopup


func _ready() -> void:
	layer = 50
	font = UIKit.make_font()
	root = Control.new()
	root.name = "UIShellRoot"
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_fit()
	get_tree().root.size_changed.connect(_fit)
	_build()
	_layout()


func _fit() -> void:
	root.position = Vector2.ZERO
	root.size = get_viewport().get_visible_rect().size
	if top_bar != null:
		_layout()


func _build() -> void:
	top_bar = TopBar.new()
	top_bar.economy = economy
	top_bar.font = font
	root.add_child(top_bar)
	top_bar.menu_pressed.connect(_on_menu_pressed)
	outliner = Outliner.new()
	outliner.economy = economy
	outliner.font = font
	root.add_child(outliner)
	outliner.system_selected.connect(func(id: String) -> void: system_selected.emit(id))
	system_panel = SystemPanel.new()
	system_panel.economy = economy
	system_panel.font = font
	root.add_child(system_panel)
	economy_tabs = EconomyTabs.new()
	economy_tabs.economy = economy
	economy_tabs.font = font
	root.add_child(economy_tabs)
	menu = MenuPopup.new()
	menu.font = font
	root.add_child(menu)
	menu.crt_toggled.connect(func(on: bool) -> void: crt_toggled.emit(on))
	menu.fullscreen_toggled.connect(func(on: bool) -> void: fullscreen_toggled.emit(on))
	menu.quit_pressed.connect(func() -> void: quit_pressed.emit())


func _layout() -> void:
	var vp := root.size
	top_bar.position = Vector2.ZERO
	top_bar.size = Vector2(vp.x, TOP_BAR_H)
	outliner.position = Vector2(0.0, TOP_BAR_H)
	outliner.size = Vector2(OUTLINER_W, vp.y - TOP_BAR_H)
	economy_tabs.size = Vector2(TABS_W, TABS_H)
	economy_tabs.position = Vector2(vp.x - TABS_W - MARGIN, vp.y - TABS_H - MARGIN)
	system_panel.position = Vector2(vp.x - SYSTEM_PANEL_W - MARGIN, TOP_BAR_H + MARGIN)
	system_panel.size = Vector2(SYSTEM_PANEL_W, vp.y - TOP_BAR_H - TABS_H - 3.0 * MARGIN)
	menu.position = Vector2(MARGIN, TOP_BAR_H)
	menu.size = Vector2(280.0, 170.0)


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
