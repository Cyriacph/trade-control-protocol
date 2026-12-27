extends SceneTree
## Headless test runner: godot --headless --path . -s tests/run_tests.gd

var failures := 0


func _init() -> void:
	print("== TCP tests ==")
	_test_setup()
	_test_bignum()
	_test_economy()
	_test_projects()
	_test_stall()
	_test_buy_ship()
	print("== %d failure(s) ==" % failures)
	quit(1 if failures > 0 else 0)


func _check(name: String, cond: bool) -> void:
	if cond:
		print("  pass %s" % name)
	else:
		failures += 1
		print("  FAIL %s" % name)


func _test_setup() -> void:
	print("[Setup]")
	_check("toggle_crt action mapped", InputMap.has_action("toggle_crt"))
	var has_f1 := false
	for ev in InputMap.action_get_events("toggle_crt"):
		if ev is InputEventKey and ev.physical_keycode == KEY_F1:
			has_f1 = true
	_check("toggle_crt bound to F1", has_f1)


func _test_bignum() -> void:
	print("[BigNum]")
	_check("compact 1.50K", BigNum.from(1500.0).to_string_compact() == "1.50K")
	_check("compact small", BigNum.from(50.0).to_string_compact() == "50.00")
	_check("zero", BigNum.from(0.0).to_string_compact() == "0.00")
	_check("add big", BigNum.from(2.0e20).add(BigNum.from(3.0e20)).to_float() > 4.9e20)
	_check("mul", absf(BigNum.from(6.0).mul(BigNum.from(7.0)).to_float() - 42.0) < 1e-9)
	_check("add dominant", BigNum.from(1.0e20).add(BigNum.from(1.0)).to_float() >= 1.0e20)


func _test_economy() -> void:
	print("[Economy]")
	var world: Dictionary = Data.load_json("res://data/systems.json")
	var resources: Dictionary = Data.load_json("res://data/resources.json")
	var facilities: Dictionary = Data.load_json("res://data/facilities.json")
	var planet_types: Dictionary = Data.load_json("res://data/planet_types.json")
	var ship_types: Dictionary = Data.load_json("res://data/ships.json")
	Data.validate_world(world)
	Data.validate_ships(ship_types)
	var e := Economy.new()
	e.setup(world, resources, facilities, planet_types, ship_types)
	_check(
		"euler ore 1.2/s",
		absf(float(e.system_production(e.systems["euler"]).get("ore", 0.0)) - 1.2) < 1e-9
	)
	_check(
		"dijkstra food 1.5/s",
		absf(float(e.system_production(e.systems["dijkstra"]).get("food", 0.0)) - 1.5) < 1e-9
	)
	_check("starts with credits", e.credits.to_float() > 0.0)
	_check("starter fleet of two (inherited, free)", e.ships.size() == 2)
	var before: float = e.credits.to_float()
	e.tick(400.0)
	_check("credits grow", e.credits.to_float() > before)
	_check("cargo delivered", e.delivered > 0.0)


func _fresh_economy() -> Economy:
	## Fresh data per economy: setup() mutates the world dictionary
	## (produces, stock, facilities), so sharing one load would leak
	## builds between economies.
	var world: Dictionary = Data.load_json("res://data/systems.json")
	var resources: Dictionary = Data.load_json("res://data/resources.json")
	var facilities: Dictionary = Data.load_json("res://data/facilities.json")
	var planet_types: Dictionary = Data.load_json("res://data/planet_types.json")
	var ship_types: Dictionary = Data.load_json("res://data/ships.json")
	Data.validate_world(world)
	Data.validate_ships(ship_types)
	var e := Economy.new()
	e.setup(world, resources, facilities, planet_types, ship_types)
	return e


func _planet(e: Economy, system_id: String, planet_id: String) -> Dictionary:
	for p in e.systems[system_id].get("planets", []):
		if String(p.get("id", "")) == planet_id:
			return p
	return {}


func _pending(e: Economy, system_id: String, planet_id: String) -> Dictionary:
	return _planet(e, system_id, planet_id).get("pending", {})


func _test_projects() -> void:
	print("[Projects]")
	var facilities: Dictionary = Data.load_json("res://data/facilities.json")
	var cost := float(facilities["mine"]["cost"])
	# starting_credits (50) is below the mine fee (80), so the success
	# case accrues credits by ticking first: the galaxy only moves while
	# it runs (presence law). No state is mutated from outside.
	var e := _fresh_economy()
	e.tick(400.0)
	_check("accrued credits cover a mine", e.can_afford(BigNum.from(cost)))
	var before: float = e.credits.to_float()
	_check("start project mine on euler-c", e.start_project("euler", "euler-c", "mine"))
	_check(
		"credits drop by exactly the fee", absf((before - e.credits.to_float()) - cost) < 1e-6
	)
	_check("second order rejected while pending", not e.start_project("euler", "euler-c", "mine"))
	var pend := _pending(e, "euler", "euler-c")
	_check("pending records the requirement", not pend.is_empty() and float(pend["required"]) > 0.0)
	var absorbed0 := float(pend["absorbed"])
	e.tick(10.0)
	pend = _pending(e, "euler", "euler-c")
	_check("site absorbs ore over ticks", not pend.is_empty() and float(pend["absorbed"]) > absorbed0)
	# Euler's depot is plentiful: run the site to completion.
	var guard := 0
	while not _pending(e, "euler", "euler-c").is_empty() and guard < 100:
		e.tick(10.0)
		guard += 1
	_check("project completes with enough stock", _pending(e, "euler", "euler-c").is_empty())
	var built: Array = _planet(e, "euler", "euler-c").get("facilities", [])
	_check("facility appended on completion", built.size() == 1)
	_check(
		"euler ore rate 1.2 -> 1.6",
		absf(float(e.systems["euler"]["produces"].get("ore", 0.0)) - 1.6) < 1e-9
	)
	# Slot 2 is orderable again once the first site completed.
	_check("second mine on euler-c (slot 2)", e.start_project("euler", "euler-c", "mine"))
	guard = 0
	while not _pending(e, "euler", "euler-c").is_empty() and guard < 100:
		e.tick(10.0)
		guard += 1
	_check("second project completes", _pending(e, "euler", "euler-c").is_empty())
	_check("third order fails (slots full)", not e.start_project("euler", "euler-c", "mine"))
	var poor := _fresh_economy()
	_check("fresh credits below fee", not poor.can_afford(BigNum.from(cost)))
	_check("project fails when broke", not poor.start_project("euler", "euler-c", "mine"))
	_check("unknown system fails", not poor.start_project("euler-z", "euler-c", "mine"))
	_check("unknown planet fails", not poor.start_project("euler", "euler-z", "mine"))
	_check("unknown facility fails", not poor.start_project("euler", "euler-c", "reactor"))


func _test_stall() -> void:
	print("[Stall]")
	var facilities: Dictionary = Data.load_json("res://data/facilities.json")
	var cost := float(facilities["mine"]["cost"])
	var e := _fresh_economy()
	e.tick(400.0)
	_check("accrued credits cover a mine", e.can_afford(BigNum.from(cost)))
	# Arrange a zero-stock depot: dijkstra's ore custody is emptied by
	# hand. White-box arrangement — no public API drains a depot on
	# demand; the sim itself never mutates state from outside.
	e.systems["dijkstra"]["stock"]["ore"] = 0.0
	_check("start project on dijkstra-c", e.start_project("dijkstra", "dijkstra-c", "mine"))
	e.tick(10.0)
	var pend := _pending(e, "dijkstra", "dijkstra-c")
	_check("stalled site still pending", not pend.is_empty())
	var absorbed := float(pend.get("absorbed", -1.0))
	_check("stalled site absorbs 0 over tick(10.0)", absorbed == 0.0)


func _test_buy_ship() -> void:
	print("[BuyShip]")
	var ship_types: Dictionary = Data.load_json("res://data/ships.json")
	var cost := float(ship_types["shuttle"]["cost"])
	var speed := float(ship_types["shuttle"]["speed"])
	var e := _fresh_economy()
	e.tick(400.0)
	var before: float = e.credits.to_float()
	var n := e.ships.size()
	_check("buy ship on euler-dijkstra", e.buy_ship("euler", "dijkstra"))
	_check("ship count +1", e.ships.size() == n + 1)
	_check("credits drop by the data cost", absf((before - e.credits.to_float()) - cost) < 1e-6)
	e.tick(1.0)
	_check("new ship moves at data speed", absf(float(e.ships[n]["progress"]) - speed) < 1e-9)
	var poor := _fresh_economy()
	_check("fresh credits below ship cost", not poor.can_afford(BigNum.from(cost)))
	_check("buy fails when broke", not poor.buy_ship("euler", "dijkstra"))
	_check("fleet unchanged when broke", poor.ships.size() == 2)
	_check("unknown system fails", not poor.buy_ship("euler", "zwicky"))
