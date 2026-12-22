extends SceneTree
## Headless test runner: godot --headless --path . -s tests/run_tests.gd

var failures := 0


func _init() -> void:
	print("== TCP tests ==")
	_test_setup()
	_test_bignum()
	_test_economy()
	_test_building()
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
	Data.validate_world(world)
	var e := Economy.new()
	e.setup(world, resources, facilities, planet_types)
	_check(
		"euler ore 1.2/s",
		absf(float(e.system_production(e.systems["euler"]).get("ore", 0.0)) - 1.2) < 1e-9
	)
	_check(
		"dijkstra food 1.5/s",
		absf(float(e.system_production(e.systems["dijkstra"]).get("food", 0.0)) - 1.5) < 1e-9
	)
	_check("starts with credits", e.credits.to_float() > 0.0)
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
	Data.validate_world(world)
	var e := Economy.new()
	e.setup(world, resources, facilities, planet_types)
	return e


func _test_building() -> void:
	print("[Building]")
	var facilities: Dictionary = Data.load_json("res://data/facilities.json")
	var cost := float(facilities["mine"]["cost"])
	# starting_credits (50) is below the mine cost (80), so the success
	# case accrues credits by ticking first: the galaxy only moves while
	# it runs (presence law). No state is mutated from outside.
	var e := _fresh_economy()
	e.tick(400.0)
	_check("accrued credits cover a mine", e.can_afford(BigNum.from(cost)))
	var before: float = e.credits.to_float()
	_check("build mine on euler-c", e.build_facility("euler", "euler-c", "mine"))
	_check(
		"credits drop by exactly the data cost", absf((before - e.credits.to_float()) - cost) < 1e-6
	)
	_check(
		"euler ore rate 1.2 -> 1.6",
		absf(float(e.systems["euler"]["produces"].get("ore", 0.0)) - 1.6) < 1e-9
	)
	_check("second mine on euler-c (slot 2)", e.build_facility("euler", "euler-c", "mine"))
	_check("third mine fails (slots full)", not e.build_facility("euler", "euler-c", "mine"))
	var poor := _fresh_economy()
	_check("fresh credits below cost", not poor.can_afford(BigNum.from(cost)))
	_check("build fails when broke", not poor.build_facility("euler", "euler-c", "mine"))
	_check("unknown planet fails", not poor.build_facility("euler", "euler-z", "mine"))
	_check("unknown facility fails", not poor.build_facility("euler", "euler-c", "reactor"))
