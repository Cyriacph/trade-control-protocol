class_name UIShell
extends CanvasLayer
## Interface shell (greybox law, decisions #038; layout v4, #044):
## default engine theme everywhere — no custom styleboxes, fonts,
## colors, or custom tooltips (native tooltips carry the deadpan voice).
## Stellaris-style structure: full-width 40px resource bar; left menu
## rail with submenu flyouts; floating, closable system management popup
## on selection; persistent issue log 380x160 bottom-right. Temporary
## menus overlay the map instead of reserving map space. Layer 120 above
## the CRT overlay (100). Explicit rects re-fit on resize (#021); the map
## center is derived from the permanent shell metrics (#037). The sim
## never pauses for any of this.

signal system_selected(system_id: String)
signal crt_toggled(on: bool)
signal fullscreen_toggled(on: bool)
signal quit_pressed
signal menu_opened
signal layout_refit

const TOP_BAR_H := 40.0
const SIDEBAR_X := 8.0
const SIDEBAR_Y := 48.0
const SYSTEM_PANEL_W := 380.0
const SYSTEM_PANEL_Y := 72.0
const RIGHT_X_MARGIN := 388.0  # right column x = viewport width - 388
const ISSUE_LOG_W := 380.0
const ISSUE_LOG_H := 160.0
const EDGE := 8.0
const GAP := 8.0

const SYSTEM_PANEL_SCENE_PATH := "res://src/ui/components/system_panel.tscn"

var economy: Economy
var root: Control
var top_bar: TopBar
var sidebar: Sidebar
var system_panel: SystemPanel
var issue_log: IssueLog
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
	# Scene component pilot (#038): the system popup comes from its
	# .tscn (produced by components/generate_components.gd), not from
	# code-built nodes.
	system_panel = _load_panel_scene().instantiate() as SystemPanel
	system_panel.economy = economy
	root.add_child(system_panel)
	system_panel.build_requested.connect(_on_build_requested)
	system_panel.close_requested.connect(_on_system_close)
	issue_log = IssueLog.new()
	issue_log.economy = economy
	root.add_child(issue_log)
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
	## Components emit upward; the shell wires to the economy's project
	## API (decisions #040): credits are the order fee, the site absorbs
	## depot stock over time. The UI never mutates economy state. An
	## unaffordable attempt leaves no state trace, so the issue log is
	## told here, at the moment of the attempt.
	if system_panel.system_id == "":
		return
	var fd: Dictionary = economy.facilities.get(facility_name, {})
	var cost := BigNum.from(float(fd.get("cost", 0.0)))
	if not economy.can_afford(cost):
		issue_log.log_insufficient_credits("BUILD ORDER DECLINED. INSUFFICIENT CREDITS.")
	if economy.start_project(system_panel.system_id, planet_id, facility_name):
		system_panel.refresh()
		_layout()


func _on_ship_buy_requested(from_id: String, to_id: String) -> void:
	## ADD SHIP rows emit upward; the shell wires to the economy. The
	## sidebar re-reads fleet state on its own frame tick. Unaffordable
	## attempts are reported to the issue log at the moment of attempt.
	var type_id := economy.default_ship_type()
	var sd: Dictionary = economy.ship_types.get(type_id, {})
	var cost := BigNum.from(float(sd.get("cost", 0.0)))
	if type_id != "" and not economy.can_afford(cost):
		issue_log.log_insufficient_credits("SHIP ORDER DECLINED. INSUFFICIENT CREDITS.")
	economy.buy_ship(from_id, to_id)


func _layout() -> void:
	var vp := root.size
	top_bar.position = Vector2.ZERO
	top_bar.size = Vector2(vp.x, TOP_BAR_H)
	# Permanent menu rail plus optional submenu flyout. The flyout
	# overlays the map; it does not move the map center.
	sidebar.position = Vector2(SIDEBAR_X, SIDEBAR_Y)
	sidebar.size = Vector2(sidebar.preferred_width(), maxf(120.0, vp.y - SIDEBAR_Y - EDGE))
	sidebar.fit_layout()
	# Floating system management popup, capped above the persistent log.
	system_panel.position = Vector2(vp.x - RIGHT_X_MARGIN, SYSTEM_PANEL_Y)
	var panel_cap := vp.y - EDGE - ISSUE_LOG_H - GAP - SYSTEM_PANEL_Y
	var panel_h := system_panel.get_combined_minimum_size().y + system_panel.content_height()
	system_panel.size = Vector2(SYSTEM_PANEL_W, clampf(panel_h, 120.0, maxf(panel_cap, 120.0)))
	issue_log.position = Vector2(vp.x - RIGHT_X_MARGIN, vp.y - EDGE - ISSUE_LOG_H)
	issue_log.size = Vector2(ISSUE_LOG_W, ISSUE_LOG_H)
	menu.position = Vector2(EDGE, TOP_BAR_H + 4.0)
	menu.size = Vector2(340.0, 230.0)
	layout_refit.emit()


func map_center() -> Vector2:
	## Center of the map's permanent free area. Only the top bar and
	## menu rail constrain it: submenu flyouts and the system popup are
	## temporary overlays, so opening them never moves the map. main.gd
	## assigns this to MapRenderer.position — the map is a component
	## defined by its center.
	var vp := root.size
	var left := SIDEBAR_X + Sidebar.RAIL_W + GAP
	var right := vp.x - EDGE
	return Vector2((left + right) * 0.5, (TOP_BAR_H + vp.y) * 0.5)


func _on_menu_pressed() -> void:
	menu.visible = not menu.visible
	if menu.visible:
		menu_opened.emit()


func _on_system_close() -> void:
	## Close is a selection action: hide locally, then route the empty
	## selection through main.gd so the map highlight clears as well.
	show_system("")
	system_selected.emit("")


func show_system(id: String) -> void:
	sidebar.set_selected(id)
	system_panel.show_system(id)
	_layout()


func set_crt_state(on: bool) -> void:
	menu.set_crt_state(on)


func set_fullscreen_state(on: bool) -> void:
	menu.set_fullscreen_state(on)
