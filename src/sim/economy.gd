class_name Economy
extends RefCounted
## Headless home-system economy. Pure state + tick(): no rendering, no Nodes.
## Ships loop on 2-stop routes: load what the origin produces and the
## destination consumes, deliver, take the back-haul, repeat.

const SHIP_SPEED := 0.08
const SHIP_CAPACITY := 10.0

var credits: BigNum
var planets: Dictionary = {}
var resources: Dictionary = {}
var routes: Array = []
var ships: Array = []
var delivered := 0.0
var time := 0.0


func setup(data: Dictionary, res_data: Dictionary) -> void:
	resources = res_data
	credits = BigNum.from(float(data.get("starting_credits", 50.0)))
	for p in data.get("planets", []):
		var stock := {}
		for res in p.get("produces", {}):
			stock[res] = 0.0
		for res in p.get("consumes", {}):
			stock[res] = 0.0
		p["stock"] = stock
		p["pos"] = Vector2(p["pos"][0], p["pos"][1])
		planets[p["id"]] = p
	for r in data.get("routes", []):
		routes.append([String(r[0]), String(r[1])])
		add_ship(String(r[0]), String(r[1]))
		add_ship(String(r[1]), String(r[0]))


func add_ship(from_id: String, to_id: String) -> void:
	var s := {"from": from_id, "to": to_id, "progress": 0.0, "cargo": 0.0, "cargo_res": ""}
	_load(s, from_id, to_id)
	ships.append(s)


func tick(delta: float) -> void:
	time += delta
	for id in planets:
		var p: Dictionary = planets[id]
		for res in p.get("produces", {}):
			p["stock"][res] = float(p["stock"][res]) + float(p["produces"][res]) * delta
		for res in p.get("consumes", {}):
			p["stock"][res] = maxf(0.0, float(p["stock"][res]) - float(p["consumes"][res]) * delta)
	for s in ships:
		s["progress"] += SHIP_SPEED * delta
		if s["progress"] >= 1.0:
			s["progress"] = 0.0
			_arrive(s)


func _arrive(s: Dictionary) -> void:
	var dest: Dictionary = planets[s["to"]]
	var res: String = s["cargo_res"]
	if res != "" and dest.get("consumes", {}).has(res):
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
	var at: Dictionary = planets[at_id]
	var toward: Dictionary = planets[toward_id]
	for res in at.get("produces", {}):
		if toward.get("consumes", {}).has(res):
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
	var a: Vector2 = planets[s["from"]]["pos"]
	var b: Vector2 = planets[s["to"]]["pos"]
	return a.lerp(b, float(s["progress"]))
