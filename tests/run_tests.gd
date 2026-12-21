extends SceneTree
## Headless test runner: godot --headless --path . -s tests/run_tests.gd

var failures := 0


func _init() -> void:
	print("== TCP tests ==")
	_test_setup()
	_test_bignum()
	_test_economy()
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
