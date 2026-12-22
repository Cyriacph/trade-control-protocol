class_name UIShell
extends CanvasLayer
## Military-amber interface shell. Layer 120, above the CRT overlay
## (100): the phosphor effect applies to the world only. Flat dark
## panels float on the void — no bezel frame. Paradox/Stellaris-like
## proportions at 1280x720: top bar 60px full width (30px CR value),
## outliner 280px, system panel 380px, economy panel 48% width x 270px,
## panel gaps 8px, edge margins 10px. Type scale: values 30px, titles
## 24px, data 18px, captions 16px — never below 13px. Explicit rects
## re-fit on resize (#021). The sim never pauses for any of this.

signal system_selected(system_id: String)
signal crt_toggled(on: bool)
signal fullscreen_toggled(on: bool)
signal quit_pressed
signal menu_opened

const TOP_BAR_H := 60.0
const OUTLINER_W := 280.0
const SYSTEM_PANEL_W := 380.0
const TABS_H := 270.0
const TABS_W_RATIO := 0.48
const EDGE := 10.0
const GAP := 8.0
const TOP_Y := 68.0  # top bar 60 + gap 8

var economy: Economy
var font: Font
var root: Control
var tips: TooltipLayer
var top_bar: TopBar
var outliner: Outliner
var system_panel: SystemPanel
var economy_tabs: EconomyTabs
var menu: MenuPopup


func _ready() -> void:
	layer = 120
	font = Chrome.make_font()
	root = Control.new()
	root.name = "UIShellRoot"
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	tips = TooltipLayer.new()
	tips.font = font
	tips.font_size = 16
	tips.plate_col = Chrome.TIP_BODY
	tips.text_col = Palette.STATE
	tips.border_col = Palette.STATE
	Chrome.tips = tips
	_build()
	root.add_child(tips)  # last child: tooltips draw above every panel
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
	tips.position = Vector2.ZERO
	tips.size = vp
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
