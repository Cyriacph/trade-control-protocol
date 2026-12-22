class_name Economy
extends RefCounted
## Headless macro economy. Systems are the graph nodes; planets are facility
## slots inside them. Pure state + tick(): no rendering, no Nodes.
## Ships loop on 2-stop routes: load what the origin produces and the
## destination demands, deliver, take the back-haul, repeat.

const SHIP_SPEED := 0.08
const SHIP_CAPACITY := 10.0

var credits: BigNum
var systems: Dictionary = {}
var resources: Dictionary = {}
var facilities: Dictionary = {}
var planet_types: Dictionary = {}
var routes: Array = []
var ships: Array = []
var delivered := 0.0
var time := 0.0


func setup(
	world: Dictionary, res_data: Dictionary, fac_data: Dictionary, ptype_data: Dictionary
) -> void:
	resources = res_data
	facilities = fac_data
	planet_types = ptype_data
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


func add_ship(from_id: String, to_id: String) -> void:
	var s := {"from": from_id, "to": to_id, "progress": 0.0, "cargo": 0.0, "cargo_res": ""}
	_load(s, from_id, to_id)
	ships.append(s)


func tick(delta: float) -> void:
	time += delta
	for id in systems:
		var s: Dictionary = systems[id]
		for res in s["produces"]:
			s["stock"][res] = float(s["stock"][res]) + float(s["produces"][res]) * delta
		for res in s.get("demand", {}):
			s["stock"][res] = maxf(0.0, float(s["stock"][res]) - float(s["demand"][res]) * delta)
	for s in ships:
		s["progress"] += SHIP_SPEED * delta
		while s["progress"] >= 1.0:
			s["progress"] -= 1.0
			_arrive(s)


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
			var take := minf(SHIP_CAPACITY, float(at["stock"][res]))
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


func build_facility(system_id: String, planet_id: String, facility: String) -> bool:
	## Buys a facility into a planet slot. The only way facilities change;
	## the UI calls this and never mutates state directly. Fails loudly:
	## returns false + push_error on unknown planet, full slots, unknown
	## facility, or insufficient credits.
	if not systems.has(system_id):
		push_error("Economy: build_facility unknown system '%s'" % system_id)
		return false
	var s: Dictionary = systems[system_id]
	var planet := {}
	for p in s.get("planets", []):
		if String(p.get("id", "")) == planet_id:
			planet = p
			break
	if planet.is_empty():
		push_error("Economy: build_facility unknown planet '%s' in '%s'" % [planet_id, system_id])
		return false
	var facs: Array = planet.get("facilities", [])
	if facs.size() >= int(planet.get("slots", 0)):
		push_error("Economy: build_facility planet '%s' slots full" % planet_id)
		return false
	if not facilities.has(facility):
		push_error("Economy: build_facility unknown facility '%s'" % facility)
		return false
	var cost := BigNum.from(float(facilities[facility].get("cost", 0.0)))
	if not can_afford(cost):
		push_error(
			(
				"Economy: build_facility cannot afford '%s' (cost CR %s, have CR %s)"
				% [facility, cost.to_string_compact(), credits.to_string_compact()]
			)
		)
		return false
	_spend(cost)
	facs.append(facility)
	s["produces"] = system_production(s)
	for res in s["produces"]:
		if not s["stock"].has(res):
			s["stock"][res] = 0.0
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
