extends SceneTree
## Headless test runner: godot --headless --path . -s tests/run_tests.gd

var failures := 0


func _init() -> void:
	print("== TCP tests ==")
	_test_setup()
	_test_bignum()
	_test_economy()
	_test_contracts()
	_test_contract_generation()
	_test_depot_cap()
	_test_solar()
	_test_projects()
	_test_stall()
	_test_buy_ship()
	_test_network_routes()
	_test_network_delivery()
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
	# Required arguments only exercise the game's default contracts/routes load.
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
	_check("default contract offers generated", e.open_contracts.size() == 3)
	var before: float = e.credits.to_float()
	e.tick(400.0)
	_check("delivery does not pay directly", absf(e.credits.to_float() - before) < 1e-9)
	_check("cargo delivered without payment", e.delivered > 0.0)


func _fresh_economy() -> Economy:
	## Fresh data per economy: setup() mutates the world dictionary
	## (produces, stock, facilities), so sharing one load would leak
	## builds between economies.
	var world: Dictionary = Data.load_json("res://data/systems.json")
	var resources: Dictionary = Data.load_json("res://data/resources.json")
	var facilities: Dictionary = Data.load_json("res://data/facilities.json")
	var planet_types: Dictionary = Data.load_json("res://data/planet_types.json")
	var ship_types: Dictionary = Data.load_json("res://data/ships.json")
	var contract_rules: Dictionary = Data.load_json("res://data/contracts.json")
	var route_rules: Dictionary = Data.load_json("res://data/routes.json")
	Data.validate_world(world)
	Data.validate_ships(ship_types)
	var e := Economy.new()
	e.setup(world, resources, facilities, planet_types, ship_types, contract_rules, route_rules)
	return e


func _planet(e: Economy, system_id: String, planet_id: String) -> Dictionary:
	for p in e.systems[system_id].get("planets", []):
		if String(p.get("id", "")) == planet_id:
			return p
	return {}


func _pending(e: Economy, system_id: String, planet_id: String) -> Dictionary:
	return _planet(e, system_id, planet_id).get("pending", {})


func _deliver(e: Economy, system_id: String, res: String, units: float) -> void:
	## White-box unload arrangement: place cargo on a real ship and invoke
	## the same arrival handler used by tick. Credits and stock are not set
	## directly here; the normal contract/depot path determines the result.
	var ship: Dictionary = e.ships[0]
	ship["from"] = "dijkstra" if system_id == "euler" else "euler"
	ship["to"] = system_id
	ship["cargo_res"] = res
	ship["cargo"] = units
	e._arrive(ship)


func _complete_first_contract(e: Economy) -> bool:
	if e.open_contracts.is_empty():
		return false
	var contract: Dictionary = e.open_contracts[0]
	if not e.accept_contract(String(contract["id"])):
		return false
	_deliver(
		e, String(contract["system_id"]), String(contract["resource"]), float(contract["remaining"])
	)
	return e.active_contracts.is_empty()


func _find_open_contract(e: Economy, system_id: String, res: String) -> Dictionary:
	for contract in e.open_contracts:
		if String(contract["system_id"]) == system_id and String(contract["resource"]) == res:
			return contract
	return {}


func _run_pending(e: Economy, system_id: String, planet_id: String) -> bool:
	var guard := 0
	while not _pending(e, system_id, planet_id).is_empty() and guard < 100:
		e.tick(10.0)
		guard += 1
	return _pending(e, system_id, planet_id).is_empty()


func _test_contracts() -> void:
	print("[Contracts]")
	var e := _fresh_economy()
	var contract: Dictionary = e.open_contracts[0]
	var id := String(contract["id"])
	var system_id := String(contract["system_id"])
	var res := String(contract["resource"])
	var units := float(contract["units"])
	var reward: float = contract["reward"].to_float()
	var before: float = e.credits.to_float()
	_check("accept open contract", e.accept_contract(id))
	_check(
		"open offer moves to active",
		e.active_contracts.size() == 1 and e.open_contracts.size() == 2
	)
	_check("max_active enforced", not e.accept_contract(String(e.open_contracts[0]["id"])))
	_check("active count remains capped", e.active_contracts.size() == 1)
	_deliver(e, system_id, res, units * 0.4)
	var active: Dictionary = e.active_contracts[0]
	_check(
		"partial unload advances remaining", absf(float(active["remaining"]) - units * 0.6) < 1e-9
	)
	_check("contract unload bypasses stock", float(e.systems[system_id]["stock"][res]) == 0.0)
	_check("partial contract pays nothing yet", absf(e.credits.to_float() - before) < 1e-9)
	_deliver(e, system_id, res, float(active["remaining"]))
	_check("completion clears active contract", e.active_contracts.is_empty())
	_check("completion pays exact reward", absf((e.credits.to_float() - before) - reward) < 1e-6)
	_check("completion generates replacement offer", e.open_contracts.size() == 3)


func _test_contract_generation() -> void:
	print("[ContractGeneration]")
	var e := _fresh_economy()
	e.ships.clear()  # Isolate offer regeneration from cargo arrivals.
	var target := int(e.contract_rules["open_contracts"])
	_check("initial open offer count", e.open_contracts.size() == target)
	_check("offers target non-produced resources", _offer_targets_are_valid(e))
	var first_id := String(e.open_contracts[0]["id"])
	_check("accept for regeneration test", e.accept_contract(first_id))
	_check("accept temporarily lowers open count", e.open_contracts.size() == target - 1)
	e.tick(float(e.contract_rules["regen_seconds"]))
	_check("regen restores open offer count", e.open_contracts.size() == target)
	e.tick(float(e.contract_rules["regen_seconds"]))
	_check("regen never exceeds open offer cap", e.open_contracts.size() == target)


func _offer_targets_are_valid(e: Economy) -> bool:
	var valid := true
	for contract in e.open_contracts:
		var system_id := String(contract["system_id"])
		var res := String(contract["resource"])
		if float(e.systems[system_id]["produces"].get(res, 0.0)) > 0.0:
			valid = false
		var units := float(contract["units"])
		var expected := units * float(e.contract_rules["reward_per_unit"])
		var reward: float = contract["reward"].to_float()
		if absf(reward - expected) > 1e-9:
			valid = false
	return valid


func _test_depot_cap() -> void:
	print("[DepotCap]")
	var e := _fresh_economy()
	var cap := float(e.systems["dijkstra"]["depot_cap"])
	var before: float = e.credits.to_float()
	_deliver(e, "dijkstra", "ore", 25.0)
	_check("unmatched unload enters stock", float(e.systems["dijkstra"]["stock"]["ore"]) == 25.0)
	_check("unmatched unload pays nothing", absf(e.credits.to_float() - before) < 1e-9)
	_deliver(e, "dijkstra", "ore", cap * 2.0)
	_check("unload clamps at depot cap", float(e.systems["dijkstra"]["stock"]["ore"]) == cap)
	var production := _fresh_economy()
	production.ships.clear()
	production.systems["euler"]["stock"]["ore"] = cap
	production.systems["euler"]["stock"]["food"] = 25.0
	production.tick(10.0)
	_check("production idles at cap", float(production.systems["euler"]["stock"]["ore"]) == cap)
	_check("no standing stock drain", float(production.systems["euler"]["stock"]["food"]) == 25.0)
	production.systems["euler"]["stock"]["ore"] = cap - 1.0
	production.tick(1.0)
	_check(
		"production never exceeds cap", float(production.systems["euler"]["stock"]["ore"]) == cap
	)


func _test_solar() -> void:
	print("[Solar]")
	var e := _fresh_economy()
	_check("solar test funding contract", _complete_first_contract(e))
	_check("order solar farm on barren", e.start_project("euler", "euler-c", "solar_farm"))
	_check("solar project completes", _run_pending(e, "euler", "euler-c"))
	var built: Array = _planet(e, "euler", "euler-c").get("facilities", [])
	_check("solar facility appended", built.has("solar_farm"))
	var rate := e.system_credit_generation(e.systems["euler"])
	_check("barren solar multiplier x3", absf(rate - 1.5) < 1e-9)
	var before: float = e.credits.to_float()
	e.tick(10.0)
	_check("solar credits flow each tick", absf((e.credits.to_float() - before) - 15.0) < 1e-6)
	var other := _fresh_economy()
	var mineral: Dictionary = _planet(other, "euler", "euler-b")
	mineral["facilities"].append("solar_farm")
	_check(
		"mineral solar multiplier x1",
		absf(other.system_credit_generation(other.systems["euler"]) - 0.5) < 1e-9
	)


func _test_projects() -> void:
	print("[Projects]")
	var facilities: Dictionary = Data.load_json("res://data/facilities.json")
	var cost := float(facilities["mine"]["cost"])
	var e := _fresh_economy()
	_check("project funding contract", _complete_first_contract(e))
	_check("contract credits cover a mine", e.can_afford(BigNum.from(cost)))
	var before: float = e.credits.to_float()
	_check("start project mine on euler-c", e.start_project("euler", "euler-c", "mine"))
	_check("credits drop by exactly the fee", absf((before - e.credits.to_float()) - cost) < 1e-6)
	_check("second order rejected while pending", not e.start_project("euler", "euler-c", "mine"))
	var pend := _pending(e, "euler", "euler-c")
	_check("pending records the requirement", not pend.is_empty() and float(pend["required"]) > 0.0)
	var absorbed0 := float(pend["absorbed"])
	e.tick(10.0)
	pend = _pending(e, "euler", "euler-c")
	_check(
		"site absorbs ore over ticks", not pend.is_empty() and float(pend["absorbed"]) > absorbed0
	)
	_check("project completes with enough stock", _run_pending(e, "euler", "euler-c"))
	var built: Array = _planet(e, "euler", "euler-c").get("facilities", [])
	_check("facility appended on completion", built.size() == 1)
	_check(
		"euler ore rate 1.2 -> 1.6",
		absf(float(e.systems["euler"]["produces"].get("ore", 0.0)) - 1.6) < 1e-9
	)
	_check("second mine on euler-c (slot 2)", e.start_project("euler", "euler-c", "mine"))
	_check("second project completes", _run_pending(e, "euler", "euler-c"))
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
	_check("stall funding contract", _complete_first_contract(e))
	_check("contract credits cover a mine", e.can_afford(BigNum.from(cost)))
	# Arrange a zero-stock depot by hand. White-box arrangement only; the
	# project itself still uses the normal absorption path.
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
	_check("ship funding contract", _complete_first_contract(e))
	var before: float = e.credits.to_float()
	var n := e.ships.size()
	_check("buy ship on euler-dijkstra", e.buy_ship("euler", "dijkstra"))
	_check("ship count +1", e.ships.size() == n + 1)
	_check("credits drop by the data cost", absf((before - e.credits.to_float()) - cost) < 1e-6)
	var start := e.ship_position(e.ships[n])
	var leg := e.leg_seconds("euler", "dijkstra")
	e.tick(1.0)
	_check(
		"new ship progress uses distance leg",
		absf(float(e.ships[n]["progress"]) - 1.0 / leg) < 1e-9
	)
	var moved := start.distance_to(e.ship_position(e.ships[n]))
	_check("ship position moves at data px/s", absf(moved - speed) < 1e-6)
	var poor := _fresh_economy()
	_check("fresh credits below ship cost", not poor.can_afford(BigNum.from(cost)))
	_check("buy fails when broke", not poor.buy_ship("euler", "dijkstra"))
	_check("fleet unchanged when broke", poor.ships.size() == 2)
	_check("unknown system fails", not poor.buy_ship("euler", "zwicky"))


func _test_network_routes() -> void:
	print("[NetworkRoutes]")
	var e := _fresh_economy()
	_check("five systems", e.systems.size() == 5)
	_check(
		"new researcher systems present",
		e.systems.has("knuth") and e.systems.has("turing") and e.systems.has("noether")
	)
	_check(
		"new systems have starter production",
		(
			float(e.systems["knuth"]["produces"].get("ore", 0.0)) > 0.0
			and float(e.systems["turing"]["produces"].get("food", 0.0)) > 0.0
			and float(e.systems["noether"]["produces"].get("ore", 0.0)) > 0.0
		)
	)
	_check(
		"inherited route is undirected",
		e.has_route("euler", "dijkstra") and e.has_route("dijkstra", "euler")
	)
	var distance := e.route_distance("euler", "dijkstra")
	var expected := maxf(
		float(e.route_rules["min_cost"]), float(e.route_rules["cost_per_px"]) * distance
	)
	_check("route cost math", absf(e.route_cost("euler", "dijkstra") - expected) < 1e-9)
	_check(
		"short corridor uses minimum cost",
		absf(e.route_cost("euler", "dijkstra") - float(e.route_rules["min_cost"])) < 1e-9
	)
	var long_distance := e.route_distance("knuth", "noether")
	var long_expected := float(e.route_rules["cost_per_px"]) * long_distance
	_check(
		"long corridor uses per-px cost",
		(
			e.route_cost("knuth", "noether") > float(e.route_rules["min_cost"])
			and absf(e.route_cost("knuth", "noether") - long_expected) < 1e-9
		)
	)
	var before := e.credits.to_float()
	_check("self-route rejected", not e.create_route("euler", "euler"))
	_check("duplicate route rejected", not e.create_route("euler", "dijkstra"))
	_check("reverse duplicate rejected", not e.create_route("dijkstra", "euler"))
	_check("unknown route rejected", not e.create_route("euler", "zwicky"))
	_check("route rejections spend nothing", absf(e.credits.to_float() - before) < 1e-9)
	var near_leg := e.leg_seconds("euler", "knuth")
	var far_leg := e.leg_seconds("euler", "noether")
	_check("far leg takes longer than near leg", far_leg > near_leg)
	var speed := float(e.ship_types["shuttle"]["speed"])
	_check(
		"leg time is distance over speed",
		absf(near_leg - e.route_distance("euler", "knuth") / speed) < 1e-9
	)
	var poor := _fresh_economy()
	var expensive := poor.route_cost("knuth", "noether")
	_check("unaffordable corridor exceeds starting credits", expensive > poor.credits.to_float())
	_check("unaffordable route rejected", not poor.create_route("knuth", "noether"))
	_check("unaffordable route absent", not poor.has_route("knuth", "noether"))
	var funded := _fresh_economy()
	_check("route funding contract", _complete_first_contract(funded))
	var route_fee := funded.route_cost("euler", "turing")
	var credits_before := funded.credits.to_float()
	var ship_count := funded.ships.size()
	_check("create route succeeds", funded.create_route("euler", "turing"))
	_check(
		"created route is undirected",
		funded.has_route("euler", "turing") and funded.has_route("turing", "euler")
	)
	_check(
		"route charges exact survey fee",
		absf((credits_before - funded.credits.to_float()) - route_fee) < 1e-6
	)
	_check("new route carries no ships", funded.ships.size() == ship_count)
	var before_missing := funded.credits.to_float()
	_check("buy ship fails without route", not funded.buy_ship("euler", "noether"))
	_check(
		"missing-route failure spends nothing",
		(
			absf(funded.credits.to_float() - before_missing) < 1e-9
			and funded.ships.size() == ship_count
		)
	)


func _test_network_delivery() -> void:
	print("[NetworkDelivery]")
	var e := _fresh_economy()
	_check("delivery funding contract", _complete_first_contract(e))
	var contract := _find_open_contract(e, "knuth", "food")
	_check("new-system contract offer exists", not contract.is_empty())
	if contract.is_empty():
		return
	var units := float(contract["units"])
	var reward := float(contract["reward"].to_float())
	_check(
		"contract target does not produce the resource",
		float(e.systems["knuth"]["produces"].get("food", 0.0)) == 0.0
	)
	var accepted := e.accept_contract(String(contract["id"]))
	_check("accept new-system contract", accepted)
	if not accepted:
		return
	# Isolate the purchased ship and arrange source stock; all movement,
	# loading, unloading, and payment then use the normal tick/arrival path.
	e.ships.clear()
	e.systems["dijkstra"]["stock"]["food"] = units
	var before := e.credits.to_float()
	var route_fee := e.route_cost("dijkstra", "knuth")
	var created := e.create_route("dijkstra", "knuth")
	_check("create delivery route", created)
	if not created:
		return
	var ship_cost := float(e.ship_types["shuttle"]["cost"])
	var bought := e.buy_ship("dijkstra", "knuth")
	_check("buy ship on new route", bought)
	if not bought:
		return
	_check(
		"new-route ship loads contract cargo",
		e.ships.size() == 1 and String(e.ships[0]["cargo_res"]) == "food"
	)
	var leg := e.leg_seconds("dijkstra", "knuth")
	var guard := 0
	while not e.active_contracts.is_empty() and guard < 12:
		e.tick(leg + 0.01)
		guard += 1
	_check("new-route ship completes contract", e.active_contracts.is_empty())
	var expected := before - route_fee - ship_cost + reward
	_check("new-route delivery pays contract reward", absf(e.credits.to_float() - expected) < 1e-5)
