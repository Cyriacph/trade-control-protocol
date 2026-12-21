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


func ship_position(s: Dictionary) -> Vector2:
	var a: Vector2 = systems[s["from"]]["pos"]
	var b: Vector2 = systems[s["to"]]["pos"]
	return a.lerp(b, float(s["progress"]))
