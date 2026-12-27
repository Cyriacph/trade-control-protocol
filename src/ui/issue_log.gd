class_name IssueLog
extends PanelContainer
## Persistent issue log (layout v3, decisions #043): bottom-right,
## always visible, 380x160 sized by the shell. Greybox law: default
## engine theme. Entries newest-first, capped at 20, one line each:
## a T+mm:ss game-time stamp plus a deadpan corporate message.
##
## v1 events are detected UI-side by watching economy state
## frame-to-frame — no sim changes. Five events are pure state diffs
## (ship purchased, order placed, construction complete, site stalled,
## site resumed). The insufficient-credits attempt leaves no state
## trace (a failed order changes nothing), so the shell's request
## handlers report it here at the moment of the attempt, using the
## existing economy state (can_afford) — still no sim change.

const MAX_ENTRIES := 20

var economy: Economy
var _entries: Array = []  # newest first, formatted lines
var _list: VBoxContainer
var _inited := false
var _ship_count := 0
var _pending: Dictionary = {}  # planet key -> watch state
var _facility_counts: Dictionary = {}  # planet key -> built count


func _ready() -> void:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	add_child(col)
	var header := Label.new()
	header.text = "ISSUE LOG"
	col.add_child(header)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 2)
	scroll.add_child(_list)


func log_insufficient_credits(message: String) -> void:
	## Entry point for the shell's request handlers: the one v1 event
	## that cannot be seen by watching state, reported at the attempt.
	if economy == null:
		return
	_add_entry(message)


func _process(_delta: float) -> void:
	if economy == null:
		return
	if not _inited:
		_init_watch()
		return
	_watch_ships()
	_watch_projects()


func _init_watch() -> void:
	## Baseline: pre-existing state raises no events.
	_inited = true
	_ship_count = economy.ships.size()
	for id in economy.systems:
		var s: Dictionary = economy.systems[id]
		for p in s.get("planets", []):
			var key := _planet_key(String(id), String(p.get("id", "")))
			_facility_counts[key] = p.get("facilities", []).size()
			if p.has("pending"):
				_pending[key] = _pend_state(String(id), String(p.get("id", "")), p["pending"])


func _watch_ships() -> void:
	var n := economy.ships.size()
	if n > _ship_count:
		_add_entry("SHIP PURCHASED. FLEET NOW %d." % n)
	_ship_count = n


func _watch_projects() -> void:
	for id in economy.systems:
		_watch_system(String(id), economy.systems[id])


func _watch_system(sys_id: String, s: Dictionary) -> void:
	for p in s.get("planets", []):
		var planet_id := String(p.get("id", ""))
		var key := _planet_key(sys_id, planet_id)
		var facs: Array = p.get("facilities", [])
		if p.has("pending"):
			_watch_pending(sys_id, s, p, key, planet_id)
		else:
			_watch_cleared(key, facs)


func _watch_pending(
	sys_id: String, s: Dictionary, p: Dictionary, key: String, planet_id: String
) -> void:
	var pend: Dictionary = p["pending"]
	var absorbed := float(pend.get("absorbed", 0.0))
	if not _pending.has(key):
		# Order placed: baseline the site; stall evaluation starts next
		# frame so a depot that is already empty logs STALLED after, not
		# instead of, the order.
		_pending[key] = _pend_state(sys_id, planet_id, pend)
		_facility_counts[key] = p.get("facilities", []).size()
		_add_entry("FACILITY ORDER PLACED. SITE %s QUEUED." % planet_id.to_upper())
		return
	var st: Dictionary = _pending[key]
	var res := String(pend.get("resource", ""))
	var stock := float(s["stock"].get(res, 0.0))
	var frozen := absorbed == float(st["absorbed"])
	st["absorbed"] = absorbed
	var stalled_now := frozen and stock <= 0.0
	if stalled_now and not bool(st["stalled"]):
		st["stalled"] = true
		_add_entry("SITE %s STALLED. DEPOT EMPTY." % planet_id.to_upper())
	elif not stalled_now and bool(st["stalled"]):
		st["stalled"] = false
		_add_entry("SITE %s RESUMED. DEPOT REPLENISHED." % planet_id.to_upper())


func _watch_cleared(key: String, facs: Array) -> void:
	## Pending marker gone: in v1 the only exit is completion. Confirm
	## the facilities array grew before logging it.
	if not _pending.has(key):
		_facility_counts[key] = facs.size()
		return
	var st: Dictionary = _pending[key]
	_pending.erase(key)
	var grew := facs.size() > int(_facility_counts.get(key, 0))
	_facility_counts[key] = facs.size()
	if grew:
		_add_entry("CONSTRUCTION COMPLETE. %s OPERATIONAL." % String(st["facility"]).to_upper())


func _pend_state(sys_id: String, planet_id: String, pend: Dictionary) -> Dictionary:
	return {
		"system_id": sys_id,
		"planet_id": planet_id,
		"facility": String(pend.get("facility", "")),
		"absorbed": float(pend.get("absorbed", 0.0)),
		"stalled": false,
	}


func _planet_key(sys_id: String, planet_id: String) -> String:
	return "%s/%s" % [sys_id, planet_id]


func _add_entry(message: String) -> void:
	_entries.push_front("%s %s" % [_stamp(), message])
	while _entries.size() > MAX_ENTRIES:
		_entries.pop_back()
	_rebuild_labels()


func _rebuild_labels() -> void:
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	for line in _entries:
		var l := Label.new()
		l.text = line
		# One line each: clip at the panel edge; the native tooltip
		# carries the full text (greybox law, default theme).
		l.clip_text = true
		l.tooltip_text = line
		l.mouse_filter = Control.MOUSE_FILTER_STOP
		_list.add_child(l)


func _stamp() -> String:
	var total := int(economy.time)
	var minutes := floori(float(total) / 60.0)
	var seconds := total % 60
	return "T+%02d:%02d" % [minutes, seconds]
