class_name Economy
extends RefCounted
## Headless macro economy. Systems are the graph nodes; planets are facility
## slots inside them. Pure state + tick(): no rendering, no Nodes.
## Ships loop on 2-stop routes: load what the origin produces and the
## destination demands, deliver, take the back-haul, repeat. Hull stats
## (cost, capacity, speed) come from data/ships.json, never from code.
## Construction runs as projects: start_project charges the order fee in
## credits, then the site absorbs build resources from the system depot
## each tick until the facility completes. A depot run dry stalls the
## site — a state, not an error.

var credits: BigNum
var systems: Dictionary = {}
var resources: Dictionary = {}
var facilities: Dictionary = {}
var planet_types: Dictionary = {}
var ship_types: Dictionary = {}
var routes: Array = []
var ships: Array = []
var delivered := 0.0
var time := 0.0
var _project_seq := 0


func setup(
	world: Dictionary,
	res_data: Dictionary,
	fac_data: Dictionary,
	ptype_data: Dictionary,
	ship_data: Dictionary
) -> void:
	resources = res_data
	facilities = fac_data
	planet_types = ptype_data
	ship_types = ship_data
	if ship_types.is_empty():
		push_error("Economy: setup found no ship types in data/ships.json")
	credits = BigNum.from(float(world.get("starting_credits", 50.0)))
	for s in world.get("systems", []):
		s["produces"] = system_production(s)
		var stock := {}
		for res in s["produces"]:
			stock[res] = 0.0
		for res in s.get("demand", {}):
			stock[res] = 0.0
		s["stock"] = stock
		s["pos"] = Vector2(s["pos"][0], s["pos"][1])
		systems[s["id"]] = s
	for r in world.get("routes", []):
		routes.append([String(r[0]), String(r[1])])
		add_ship(String(r[0]), String(r[1]))
		add_ship(String(r[1]), String(r[0]))


func system_production(s: Dictionary) -> Dictionary:
	## Aggregated output per resource: each facility's base rate times the
	## host planet type's modifier for that facility, summed over all planets.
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


func default_ship_type() -> String:
	## The hull buy_ship purchases and the starter fleet flies (v1 data
	## holds exactly one ship type).
	for t in ship_types:
		return String(t)
	return ""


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


func _ship_speed(s: Dictionary) -> float:
	## Hull speed from data/ships.json — no balance numbers in code.
	return float(ship_types.get(String(s.get("type", "")), {}).get("speed", 0.0))


func _ship_capacity(s: Dictionary) -> float:
	return float(ship_types.get(String(s.get("type", "")), {}).get("capacity", 0.0))


func tick(delta: float) -> void:
	time += delta
	for id in systems:
		var s: Dictionary = systems[id]
		for res in s["produces"]:
			s["stock"][res] = float(s["stock"][res]) + float(s["produces"][res]) * delta
		for res in s.get("demand", {}):
			s["stock"][res] = maxf(0.0, float(s["stock"][res]) - float(s["demand"][res]) * delta)
	_absorb_projects(delta)
	for s in ships:
		s["progress"] += _ship_speed(s) * delta
		while s["progress"] >= 1.0:
			s["progress"] -= 1.0
			_arrive(s)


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
	## Site finished: the facility joins the planet, production and stock
	## keys recompute, the pending marker clears.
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
	var res: String = s["cargo_res"]
	if res != "" and dest.get("demand", {}).has(res):
		var units: float = s["cargo"]
		dest["stock"][res] = float(dest["stock"][res]) + units
		credits = credits.add(BigNum.from(units * price(res)))
		delivered += units
		s["cargo"] = 0.0
		s["cargo_res"] = ""
	_load(s, s["to"], s["from"])
	var swap: String = s["from"]
	s["from"] = s["to"]
	s["to"] = swap


func _load(s: Dictionary, at_id: String, toward_id: String) -> void:
	var at: Dictionary = systems[at_id]
	var toward: Dictionary = systems[toward_id]
	for res in at["produces"]:
		if toward.get("demand", {}).has(res):
			var take := minf(_ship_capacity(s), float(at["stock"][res]))
			at["stock"][res] = float(at["stock"][res]) - take
			s["cargo"] = take
			s["cargo_res"] = String(res)
			return
	s["cargo"] = 0.0
	s["cargo_res"] = ""


func price(res: String) -> float:
	return float(resources.get(res, {}).get("price", 1.0))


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


func buy_ship(from_id: String, to_id: String) -> bool:
	## Buys a hull of the default data type onto a route; it flies the
	## same loop as the starter ships. The starter fleet stays free.
	## Fails loudly on unknown systems or insufficient credits.
	if not systems.has(from_id) or not systems.has(to_id):
		push_error("Economy: buy_ship unknown system '%s' -> '%s'" % [from_id, to_id])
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
