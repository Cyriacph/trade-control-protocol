class_name Economy
extends RefCounted
## Headless macro economy. Systems are graph nodes; planets are facility
## slots inside them. Pure state + tick(): no rendering, no Nodes.
## Contracts are the only commodity-to-credit path. Ships load for active
## contracts first, then for stock useful to a destination that does not
## produce that resource. Unmatched unload enters capped destination stock.
## Solar facilities add owned credit generation every tick. Construction
## absorbs depot stock freely; production idles while that stock is capped.
## Routes are player-bought undirected pairs. Ship legs use px distance / speed.

var credits: BigNum
var systems: Dictionary = {}
var resources: Dictionary = {}
var facilities: Dictionary = {}
var planet_types: Dictionary = {}
var ship_types: Dictionary = {}
var contract_rules: Dictionary = {}
var route_rules: Dictionary = {}
var open_contracts: Array = []
var active_contracts: Array = []
var routes: Array = []
var ships: Array = []
var delivered := 0.0
var time := 0.0
var _project_seq := 0
var _contract_seq := 0
var _contract_regen_elapsed := 0.0
var _contracts_enabled := false
var _routes_enabled := false


func setup(
	world: Dictionary,
	res_data: Dictionary,
	fac_data: Dictionary,
	ptype_data: Dictionary,
	ship_data: Dictionary,
	contract_data: Dictionary = {},
	route_data: Dictionary = {}
) -> void:
	resources = res_data
	facilities = fac_data
	planet_types = ptype_data
	ship_types = ship_data
	contract_rules = contract_data
	if contract_rules.is_empty():
		# main.gd intentionally keeps its existing setup call. Tests may
		# inject rules explicitly; the game reads the same data files here.
		contract_rules = Data.load_json("res://data/contracts.json")
	_contracts_enabled = Data.validate_contracts(contract_rules)
	route_rules = route_data
	if route_rules.is_empty():
		route_rules = Data.load_json("res://data/routes.json")
	_routes_enabled = Data.validate_routes(route_rules)
	open_contracts.clear()
	active_contracts.clear()
	_contract_seq = 0
	_contract_regen_elapsed = 0.0
	if ship_types.is_empty():
		push_error("Economy: setup found no ship types in data/ships.json")
	credits = BigNum.from(float(world.get("starting_credits", 50.0)))
	for s in world.get("systems", []):
		s["produces"] = system_production(s)
		var stock := {}
		# Every resource has a depot row, including resources this system
		# does not produce and may receive by ship or contract.
		for res in resources:
			stock[String(res)] = 0.0
		s["stock"] = stock
		s["pos"] = Vector2(s["pos"][0], s["pos"][1])
		systems[s["id"]] = s
	for r in world.get("routes", []):
		routes.append([String(r[0]), String(r[1])])
		add_ship(String(r[0]), String(r[1]))
		add_ship(String(r[1]), String(r[0]))
	_refill_open_contracts()


func system_production(s: Dictionary) -> Dictionary:
	## Aggregated commodity output: each facility's base rate times the
	## host planet type's modifier, summed over all planets. Credit-only
	## facilities such as solar farms do not enter this commodity table.
	var out := {}
	for p in s.get("planets", []):
		var mods: Dictionary = planet_types.get(String(p.get("type", "")), {}).get("modifiers", {})
		for fac in p.get("facilities", []):
			var fd: Dictionary = facilities.get(String(fac), {})
			var res := String(fd.get("produces", ""))
			if res == "":
				continue
			var mult := float(mods.get(String(fac), 1.0))
			out[res] = float(out.get(res, 0.0)) + float(fd.get("base", 0.0)) * mult
	return out


func system_credit_generation(s: Dictionary) -> float:
	## Owned passive generation in CR/s, with the same planet-type
	## modifier language as commodity production.
	var total := 0.0
	for p in s.get("planets", []):
		var mods: Dictionary = planet_types.get(String(p.get("type", "")), {}).get("modifiers", {})
		for fac in p.get("facilities", []):
			var fd: Dictionary = facilities.get(String(fac), {})
			var rate := float(fd.get("credit_rate", 0.0))
			if rate <= 0.0:
				continue
			total += rate * float(mods.get(String(fac), 1.0))
	return total


func default_ship_type() -> String:
	## The hull buy_ship purchases and the starter fleet flies (v1 data
	## holds exactly one ship type).
	for t in ship_types:
		return String(t)
	return ""


func has_route(from_id: String, to_id: String) -> bool:
	## Route identity is undirected: either orientation finds the same edge.
	for r in routes:
		var a := String(r[0])
		var b := String(r[1])
		if (a == from_id and b == to_id) or (a == to_id and b == from_id):
			return true
	return false


func route_distance(from_id: String, to_id: String) -> float:
	## Derived px length; unknown ids have no measurable corridor.
	if not systems.has(from_id) or not systems.has(to_id):
		return 0.0
	var a: Vector2 = systems[from_id]["pos"]
	var b: Vector2 = systems[to_id]["pos"]
	return a.distance_to(b)


func route_cost(from_id: String, to_id: String) -> float:
	## Survey fee from data/routes.json: max(min_cost, cost_per_px * px).
	var per_px := float(route_rules.get("cost_per_px", 0.0))
	var minimum := float(route_rules.get("min_cost", 0.0))
	return maxf(minimum, per_px * route_distance(from_id, to_id))


func leg_seconds(from_id: String, to_id: String, type_id: String = "") -> float:
	## One-way leg time in seconds. Hull speed is px/s, so normalized ship
	## progress advances by delta / leg_seconds rather than by speed alone.
	var hull := type_id if type_id != "" else default_ship_type()
	var speed := float(ship_types.get(hull, {}).get("speed", 0.0))
	if speed <= 0.0:
		return 0.0
	return route_distance(from_id, to_id) / speed


func add_ship(from_id: String, to_id: String) -> void:
	## Free hull: the inherited starter fleet. Purchased ships go through
	## buy_ship; both spawn with the same loop behavior.
	_spawn_ship(from_id, to_id, default_ship_type())


func _spawn_ship(from_id: String, to_id: String, type_id: String) -> void:
	var s := {
		"type": type_id,
		"from": from_id,
		"to": to_id,
		"progress": 0.0,
		"cargo": 0.0,
		"cargo_res": "",
	}
	_load(s, from_id, to_id)
	ships.append(s)


func _ship_leg_seconds(s: Dictionary) -> float:
	## Current orientation has the same undirected length as its reverse.
	return leg_seconds(String(s["from"]), String(s["to"]), String(s.get("type", "")))


func _ship_capacity(s: Dictionary) -> float:
	## Hull capacity from data/ships.json — no balance numbers in code.
	return float(ship_types.get(String(s.get("type", "")), {}).get("capacity", 0.0))


func tick(delta: float) -> void:
	time += delta
	_add_passive_credits(delta)
	for id in systems:
		var s: Dictionary = systems[id]
		var cap := float(s["depot_cap"])
		for res in s["produces"]:
			var current := float(s["stock"].get(res, 0.0))
			if current >= cap:
				continue
			var produced := float(s["produces"][res]) * delta
			s["stock"][res] = minf(cap, current + produced)
	_absorb_projects(delta)
	_regenerate_contracts(delta)
	for s in ships:
		var leg := _ship_leg_seconds(s)
		if leg <= 0.0:
			push_error("Economy: ship leg must have positive distance and speed")
			continue
		s["progress"] += delta / leg
		while s["progress"] >= 1.0:
			s["progress"] -= 1.0
			_arrive(s)


func _add_passive_credits(delta: float) -> void:
	## Aggregate first, then cross into BigNum once per tick. Credits are
	## never stored as float state.
	var rate := 0.0
	for id in systems:
		rate += system_credit_generation(systems[id])
	if rate > 0.0:
		credits = credits.add(BigNum.from(rate * delta))


func _regenerate_contracts(delta: float) -> void:
	## Open offers replenish on the data-driven regeneration cadence.
	## Completion also creates an offer immediately (see below).
	if not _contracts_enabled:
		return
	var regen := float(contract_rules.get("regen_seconds", 0.0))
	if regen <= 0.0:
		return
	_contract_regen_elapsed += delta
	while _contract_regen_elapsed >= regen:
		_contract_regen_elapsed -= regen
		_refill_open_contracts()


func _refill_open_contracts() -> void:
	if not _contracts_enabled:
		return
	var target := int(contract_rules.get("open_contracts", 0))
	while open_contracts.size() < target:
		if not _generate_contract():
			break


func _generate_contract() -> bool:
	## Deterministic targeting from data alone: cycle through resource /
	## destination pairs where the destination does not produce the resource.
	## Units use base_units exactly; no undocumented variance is invented.
	if not _contracts_enabled:
		return false
	if open_contracts.size() >= int(contract_rules.get("open_contracts", 0)):
		return false
	var candidates := _contract_candidates()
	if candidates.is_empty():
		return false
	_contract_seq += 1
	var pick: Dictionary = candidates[_contract_seq % candidates.size()]
	var units := float(contract_rules["base_units"])
	var reward := BigNum.from(units * float(contract_rules["reward_per_unit"]))
	(
		open_contracts
		. append(
			{
				"id": "contract-%d" % _contract_seq,
				"resource": String(pick["resource"]),
				"system_id": String(pick["system_id"]),
				"units": units,
				"remaining": units,
				"reward": reward,
			}
		)
	)
	return true


func _contract_candidates() -> Array:
	var candidates: Array = []
	for id in systems:
		var s: Dictionary = systems[id]
		for res in resources:
			var res_id := String(res)
			if float(s["produces"].get(res_id, 0.0)) > 0.0:
				continue
			candidates.append({"system_id": String(id), "resource": res_id})
	return candidates


func accept_contract(id: String) -> bool:
	## Move one open offer to active paperwork. Open offers replenish on
	## the regeneration cadence; active slots are capped by data.
	if not _contracts_enabled:
		return false
	if active_contracts.size() >= int(contract_rules.get("max_active", 0)):
		return false
	for i in open_contracts.size():
		if String(open_contracts[i]["id"]) != id:
			continue
		var contract: Dictionary = open_contracts[i]
		open_contracts.remove_at(i)
		active_contracts.append(contract)
		return true
	return false


func _matching_contract(system_id: String, res: String) -> Dictionary:
	for contract in active_contracts:
		if String(contract["system_id"]) == system_id and String(contract["resource"]) == res:
			return contract
	return {}


func _complete_contract(contract: Dictionary) -> void:
	var reward: BigNum = contract["reward"]
	credits = credits.add(reward)
	for i in active_contracts.size():
		if String(active_contracts[i]["id"]) == String(contract["id"]):
			active_contracts.remove_at(i)
			break
	# Completion generates a replacement immediately when below the offer cap.
	_generate_contract()


func _absorb_projects(delta: float) -> void:
	## Every pending site drinks from its system depot. Within one depot
	## the absorption order is strict creation order (seq): the site
	## ordered first absorbs first each tick. Depleted stock freezes a
	## site's progress — stalling is a state, not a bug: no push_error.
	for id in systems:
		var s: Dictionary = systems[id]
		var queue: Array = []
		for p in s.get("planets", []):
			if p.has("pending"):
				queue.append(p)
		if queue.is_empty():
			continue
		queue.sort_custom(
			func(a: Dictionary, b: Dictionary) -> bool:
				return int(a["pending"]["seq"]) < int(b["pending"]["seq"])
		)
		for p in queue:
			_absorb_one(s, p, delta)


func _absorb_one(s: Dictionary, p: Dictionary, delta: float) -> void:
	var pend: Dictionary = p["pending"]
	var fd: Dictionary = facilities.get(String(pend["facility"]), {})
	var rate := float(fd.get("build_rate", 0.0))
	var res := String(pend["resource"])
	var required := float(pend["required"])
	var absorbed := float(pend["absorbed"])
	var remaining := required - absorbed
	var stock := float(s["stock"].get(res, 0.0))
	var take := minf(rate * delta, minf(remaining, stock))
	if take > 0.0:
		s["stock"][res] = stock - take
		if take >= remaining:
			pend["absorbed"] = required  # snap: land exactly on completion
		else:
			pend["absorbed"] = absorbed + take
	if float(pend["absorbed"]) >= required:
		_complete_project(s, p)


func _complete_project(s: Dictionary, p: Dictionary) -> void:
	## Site finished: the facility joins the planet, production recomputes,
	## and the pending marker clears.
	var pend: Dictionary = p["pending"]
	var facs: Array = p.get("facilities", [])
	facs.append(String(pend["facility"]))
	p["facilities"] = facs
	p.erase("pending")
	s["produces"] = system_production(s)
	for res in s["produces"]:
		if not s["stock"].has(res):
			s["stock"][res] = 0.0


func _arrive(s: Dictionary) -> void:
	var dest: Dictionary = systems[s["to"]]
	var res := String(s["cargo_res"])
	if res != "":
		var units := maxf(float(s["cargo"]), 0.0)
		if units > 0.0:
			delivered += units
			var contract := _matching_contract(String(s["to"]), res)
			if not contract.is_empty():
				# All units in a matching unload belong to the contract;
				# overfill is not diverted into stock.
				contract["remaining"] = float(contract["remaining"]) - units
				if float(contract["remaining"]) <= 0.0:
					_complete_contract(contract)
			else:
				var cap := float(dest["depot_cap"])
				var current := float(dest["stock"].get(res, 0.0))
				dest["stock"][res] = minf(cap, current + units)
		s["cargo"] = 0.0
		s["cargo_res"] = ""
	_load(s, s["to"], s["from"])
	var swap: String = s["from"]
	s["from"] = s["to"]
	s["to"] = swap


func _load(s: Dictionary, at_id: String, toward_id: String) -> void:
	## Active contract cargo has priority. Otherwise haul produced stock
	## to a destination that does not produce that resource itself.
	var at: Dictionary = systems[at_id]
	var toward: Dictionary = systems[toward_id]
	for contract in active_contracts:
		if String(contract["system_id"]) != toward_id:
			continue
		var res := String(contract["resource"])
		if at["produces"].has(res) and _take_cargo(s, at, res):
			return
	for res in at["produces"]:
		if float(toward["produces"].get(String(res), 0.0)) > 0.0:
			continue
		if _take_cargo(s, at, String(res)):
			return
	s["cargo"] = 0.0
	s["cargo_res"] = ""


func _take_cargo(s: Dictionary, at: Dictionary, res: String) -> bool:
	var available := float(at["stock"].get(res, 0.0))
	var take := minf(_ship_capacity(s), available)
	if take <= 0.0:
		return false
	at["stock"][res] = available - take
	s["cargo"] = take
	s["cargo_res"] = res
	return true


func can_afford(amount: BigNum) -> bool:
	## Exact BigNum comparison: credits >= amount, no float conversion.
	## BigNum keeps mantissa in [1, 10) for non-zero values, so comparing
	## exponent then mantissa is exact.
	if amount.mantissa == 0.0:
		return true
	if credits.mantissa == 0.0:
		return false
	if credits.exponent != amount.exponent:
		return credits.exponent > amount.exponent
	return credits.mantissa >= amount.mantissa


func start_project(system_id: String, planet_id: String, facility: String) -> bool:
	## Orders a facility into a planet slot as a construction project.
	## Credits are the order fee; the site then absorbs build resources
	## from the system depot over time (see _absorb_projects). This is
	## the only way facilities change; the UI calls it and never mutates
	## state directly. Fails loudly: returns false + push_error on
	## unknown ids, an occupied slot, a pending project on that planet,
	## missing build data, or insufficient credits.
	var err := _order_error(system_id, planet_id, facility)
	if err != "":
		push_error(err)
		return false
	var fd: Dictionary = facilities[facility]
	if fd.get("build_requires", {}).is_empty() or not fd.has("build_rate"):
		push_error(
			"Economy: start_project facility '%s' lacks build_requires/build_rate" % facility
		)
		return false
	var cost := BigNum.from(float(fd.get("cost", 0.0)))
	if not can_afford(cost):
		push_error(
			(
				"Economy: start_project cannot afford '%s' (fee CR %s, have CR %s)"
				% [facility, cost.to_string_compact(), credits.to_string_compact()]
			)
		)
		return false
	_spend(cost)
	var planet := _find_planet(systems[system_id], planet_id)
	# v1: one build commodity per facility (the first build_requires
	# entry); proper construction commodities arrive with the refinery era.
	var req: Dictionary = fd.get("build_requires", {})
	var res := String(req.keys()[0])
	_project_seq += 1
	planet["pending"] = {
		"facility": facility,
		"resource": res,
		"required": float(req[res]),
		"absorbed": 0.0,
		"seq": _project_seq,
	}
	return true


func _order_error(system_id: String, planet_id: String, facility: String) -> String:
	## "" when the order targets a valid facility on a free slot;
	## otherwise the loud failure message (start_project pushes it).
	## Returns the message instead of pushing here so both functions
	## stay under the max-returns lint rule.
	if not systems.has(system_id):
		return "Economy: start_project unknown system '%s'" % system_id
	var planet := _find_planet(systems[system_id], planet_id)
	if planet.is_empty():
		return "Economy: start_project unknown planet '%s' in '%s'" % [planet_id, system_id]
	if not facilities.has(facility):
		return "Economy: start_project unknown facility '%s'" % facility
	if planet.has("pending"):
		return "Economy: start_project planet '%s' already has a pending project" % planet_id
	if planet.get("facilities", []).size() >= int(planet.get("slots", 0)):
		return "Economy: start_project planet '%s' slots full" % planet_id
	return ""


func _find_planet(s: Dictionary, planet_id: String) -> Dictionary:
	for p in s.get("planets", []):
		if String(p.get("id", "")) == planet_id:
			return p
	return {}


func create_route(from_id: String, to_id: String) -> bool:
	## Buy a player-authored undirected corridor. New routes carry no ships
	## until buy_ship succeeds. Every rejection is loud and spends nothing.
	var err := _route_error(from_id, to_id)
	if err != "":
		push_error(err)
		return false
	var cost := BigNum.from(route_cost(from_id, to_id))
	if not can_afford(cost):
		push_error(
			(
				"Economy: create_route cannot afford '%s' -> '%s' (cost CR %s, have CR %s)"
				% [from_id, to_id, cost.to_string_compact(), credits.to_string_compact()]
			)
		)
		return false
	_spend(cost)
	routes.append([from_id, to_id])
	return true


func _route_error(from_id: String, to_id: String) -> String:
	## Validation message only; create_route owns the loud failure path.
	if not _routes_enabled:
		return "Economy: create_route found invalid data/routes.json"
	if not systems.has(from_id) or not systems.has(to_id):
		return "Economy: create_route unknown system '%s' -> '%s'" % [from_id, to_id]
	if from_id == to_id:
		return "Economy: create_route rejects self-route '%s'" % from_id
	if has_route(from_id, to_id):
		return "Economy: create_route duplicate '%s' -> '%s'" % [from_id, to_id]
	if route_distance(from_id, to_id) <= 0.0:
		return "Economy: create_route rejects zero-length '%s' -> '%s'" % [from_id, to_id]
	return ""


func buy_ship(from_id: String, to_id: String) -> bool:
	## Buys a hull of the default data type onto an existing route; it flies
	## the same loop as the starter ships. The starter fleet stays free.
	## Fails loudly on unknown systems, a missing route, or insufficient credits.
	if not systems.has(from_id) or not systems.has(to_id):
		push_error("Economy: buy_ship unknown system '%s' -> '%s'" % [from_id, to_id])
		return false
	if not has_route(from_id, to_id):
		push_error("Economy: buy_ship requires a route '%s' -> '%s'" % [from_id, to_id])
		return false
	var type_id := default_ship_type()
	if type_id == "":
		push_error("Economy: buy_ship found no ship types in data/ships.json")
		return false
	var cost := BigNum.from(float(ship_types[type_id].get("cost", 0.0)))
	if not can_afford(cost):
		push_error(
			(
				"Economy: buy_ship cannot afford '%s' (cost CR %s, have CR %s)"
				% [type_id, cost.to_string_compact(), credits.to_string_compact()]
			)
		)
		return false
	_spend(cost)
	_spawn_ship(from_id, to_id, type_id)
	return true


func _spend(amount: BigNum) -> void:
	## Subtract as BigNum: negate the mantissa and add. No float state.
	var neg := BigNum.new()
	neg.mantissa = -amount.mantissa
	neg.exponent = amount.exponent
	credits = credits.add(neg)


func ship_position(s: Dictionary) -> Vector2:
	var a: Vector2 = systems[s["from"]]["pos"]
	var b: Vector2 = systems[s["to"]]["pos"]
	return a.lerp(b, float(s["progress"]))
