extends SceneTree
## Headless test runner: godot --headless --path . -s tests/run_tests.gd
## CORE RESET model (decisions #040): systems produce/demand directly,
## routes are free multi-stop single-resource lines, ships are bought per
## route and shuttle its stops, deliveries pay units x price.

var failures := 0


func _init() -> void:
	print("== TCP tests ==")
	_test_setup()
	_test_bignum()
	_test_starting_state()
	_test_production_and_demand()
	_test_route_shape()
	_test_leg_times()
	_test_buy_and_remove()
	_test_delivery()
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


func _fresh_economy() -> Economy:
	## Fresh data per economy: setup() mutates the world dictionary
	## (stock, pos), so sharing one load would leak state between economies.
	var world: Dictionary = Data.load_json("res://data/systems.json")
	var resources: Dictionary = Data.load_json("res://data/resources.json")
	var ship_types: Dictionary = Data.load_json("res://data/ships.json")
	Data.validate_world(world)
	Data.validate_resources(resources)
	Data.validate_ships(ship_types)
	var e := Economy.new()
	e.setup(world, resources, ship_types)
	return e


func _test_starting_state() -> void:
	print("[StartingState]")
	var e := _fresh_economy()
	_check("four systems", e.systems.size() == 4)
	_check("starting credits 300", absf(e.credits.to_float() - 300.0) < 1e-9)
	_check("starting fleet empty", e.ships.size() == 0)
	_check("starting routes none", e.routes.size() == 0)


func _test_production_and_demand() -> void:
	print("[ProductionDemand]")
	var e := _fresh_economy()
	e.tick(50.0)
	_check("production fills stock", absf(float(e.systems["euler"]["stock"]["ore"]) - 50.0) < 1e-9)
	e.tick(1000.0)
	_check(
		"stock idles at depot cap",
		absf(float(e.systems["euler"]["stock"]["ore"]) - e.depot_cap) < 1e-9
	)
	e.tick(100.0)
	_check(
		"production stays idle at cap",
		absf(float(e.systems["euler"]["stock"]["ore"]) - e.depot_cap) < 1e-9
	)
	var d := _fresh_economy()
	# Arrange stock directly; the drain itself is the behavior under test.
	d.systems["dijkstra"]["stock"]["ore"] = 10.0
	var before := d.credits.to_float()
	d.tick(4.0)
	_check("demand drains stock", absf(float(d.systems["dijkstra"]["stock"]["ore"]) - 8.0) < 1e-9)
	_check("demand is unpaid", absf(d.credits.to_float() - before) < 1e-9)


func _test_route_shape() -> void:
	print("[RouteShape]")
	var e := _fresh_economy()
	_check("one stop rejected", e.create_route("ore", ["euler"]) == -1)
	_check("zero stops rejected", e.create_route("ore", []) == -1)
	_check(
		"consecutive duplicate rejected",
		e.create_route("ore", ["euler", "euler", "dijkstra"]) == -1
	)
	_check(
		"seven stops rejected",
		(
			e.create_route(
				"ore", ["euler", "dijkstra", "euler", "dijkstra", "euler", "dijkstra", "euler"]
			)
			== -1
		)
	)
	_check("unknown resource rejected", e.create_route("unobtainium", ["euler", "dijkstra"]) == -1)
	_check("unknown system rejected", e.create_route("ore", ["euler", "zwicky"]) == -1)
	var before := e.credits.to_float()
	var rid := e.create_route("ore", ["euler", "dijkstra"])
	_check("two-stop route accepted", rid >= 0)
	_check("routes are free", absf(e.credits.to_float() - before) < 1e-9)
	_check(
		"six stops accepted (non-consecutive repeats allowed)",
		e.create_route("ore", ["euler", "dijkstra", "euler", "dijkstra", "euler", "dijkstra"]) >= 0
	)


func _test_leg_times() -> void:
	print("[LegTimes]")
	var e := _fresh_economy()
	var speed := float(e.ship_types["shuttle"]["speed"])
	var far := e.leg_seconds("euler", "dijkstra")
	var near := e.leg_seconds("euler", "turing")
	_check("far leg takes longer than near leg", far > near)
	_check(
		"leg time is distance over speed",
		absf(far - e.route_distance("euler", "dijkstra") / speed) < 1e-9
	)


func _test_buy_and_remove() -> void:
	print("[BuyRemove]")
	var e := _fresh_economy()
	var rid := e.create_route("ore", ["euler", "dijkstra"])
	var cost := float(e.ship_types["shuttle"]["cost"])
	var before := e.credits.to_float()
	_check("buy ship succeeds", e.buy_ship(rid, "shuttle"))
	_check("fleet count +1", e.ships.size() == 1)
	_check("credits drop by the data cost", absf((before - e.credits.to_float()) - cost) < 1e-6)
	_check(
		"buy ship defaults to the data type",
		e.buy_ship(rid) and String(e.ships[1]["type"]) == "shuttle"
	)
	_check("third ship unaffordable", not e.buy_ship(rid, "shuttle"))
	_check("fleet unchanged when broke", e.ships.size() == 2)
	_check("unknown route rejected", not e.buy_ship(999, "shuttle"))
	# Two ships aboard: recovery is half cost per ship, so cost total.
	var recovered := e.remove_route(rid)
	_check("remove returns half cost per ship", absf(recovered - cost) < 1e-9)
	_check("recovery paid into credits", absf(e.credits.to_float() - cost) < 1e-6)
	_check("ships sold with the route", e.ships.size() == 0)
	_check("route deleted", e.routes.size() == 0)
	_check("unknown route removal returns 0", absf(e.remove_route(999)) < 1e-9)


func _test_delivery() -> void:
	print("[Delivery]")
	var e := _fresh_economy()
	e.tick(10.0)  # let Euler's ore depot fill to 10 units
	var rid := e.create_route("ore", ["euler", "dijkstra", "turing"])
	_check("three-stop route accepted", rid >= 0)
	_check("buy ship on the route", e.buy_ship(rid, "shuttle"))
	var after_buy := e.credits.to_float()
	_check("ship loads at the producer", absf(float(e.ships[0]["cargo"]) - 10.0) < 1e-9)
	var leg := e.leg_seconds("euler", "dijkstra")
	e.tick(leg + 0.01)
	_check("ship unloads at the demander", absf(float(e.ships[0]["cargo"])) < 1e-9)
	_check(
		"delivery pays units x price",
		absf(e.credits.to_float() - (after_buy + 10.0 * e.price("ore"))) < 1e-5
	)
	_check("delivered counter increments", absf(e.delivered - 10.0) < 1e-9)
	_check(
		"cargo lands in depot stock",
		absf(float(e.systems["dijkstra"]["stock"]["ore"]) - 10.0) < 1e-6
	)
