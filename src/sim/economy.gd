class_name Economy
extends RefCounted
## Headless macro economy (CORE RESET, decisions #040). Systems are the
## graph nodes and produce/demand resources directly. Pure state +
## tick(): no rendering, no Nodes.
## Routes are free multi-stop single-resource lines. Ships are bought per
## route and shuttle its stops (reversing at the termini, Mini Metro
## style): UNLOAD first (paid only where the stop demands the resource),
## then LOAD (only where the stop produces it). One line, one resource.
## Ship legs are ID-based (from_id -> to_id), so route edits never reset
## a ship: its current leg survives untouched and its remaining stop
## sequence is recomputed at each arrival from the route's current stops.

const MAX_ROUTE_STOPS := 6
const MIN_ROUTE_STOPS := 2

var credits: BigNum
var systems: Dictionary = {}
var resources: Dictionary = {}
var ship_types: Dictionary = {}
var depot_cap := 200.0
var routes: Array = []
var ships: Array = []
var delivered := 0.0
var time := 0.0
var _route_seq := 0


func setup(world: Dictionary, res_data: Dictionary, ship_data: Dictionary) -> void:
	resources = res_data
	ship_types = ship_data
	credits = BigNum.from(float(world.get("starting_credits", 0.0)))
	depot_cap = float(world.get("depot_cap", 200.0))
	systems.clear()
	for s in world.get("systems", []):
		var stock := {}
		for res in s.get("produces", {}):
			stock[res] = 0.0
		for res in s.get("demands", {}):
			stock[res] = 0.0
		s["stock"] = stock
		s["pos"] = Vector2(s["pos"][0], s["pos"][1])
		systems[s["id"]] = s
	# Starting fleet: EMPTY. Starting routes: NONE. The first act of the
	# game is the player's: draw a free line, buy a ship.
	routes.clear()
	ships.clear()
	_route_seq = 0
	delivered = 0.0
	time = 0.0


func tick(delta: float) -> void:
	time += delta
	for id in systems:
		var s: Dictionary = systems[id]
		for res in s["produces"]:
			# Production fills the depot and idles at the cap.
			s["stock"][res] = minf(
				depot_cap, float(s["stock"][res]) + float(s["produces"][res]) * delta
			)
		for res in s["demands"]:
			# Demand drains stock continuously and UNPAID: the system's own
			# consumption. Urgency, not income.
			s["stock"][res] = maxf(0.0, float(s["stock"][res]) - float(s["demands"][res]) * delta)
	for s in ships:
		_advance_ship(s, delta)


func create_route(resource: String, stops: Array) -> int:
	## Free. Shape validation only: known resource, 2..6 stops, known
	## systems, no consecutive repeats. No cost, no affordability check, no
	## duplicate-route rejection. Returns the new route id, or -1 (loud).
	if not resources.has(resource):
		push_error("Economy: create_route unknown resource '%s'" % resource)
		return -1
	if stops.size() < MIN_ROUTE_STOPS:
		push_error("Economy: create_route needs >= %d stops" % MIN_ROUTE_STOPS)
		return -1
	if stops.size() > MAX_ROUTE_STOPS:
		push_error("Economy: create_route max %d stops" % MAX_ROUTE_STOPS)
		return -1
	var clean: Array = []
	for i in stops.size():
		var id := String(stops[i])
		if not systems.has(id):
			push_error("Economy: create_route unknown system '%s'" % id)
			return -1
		if i > 0 and String(stops[i - 1]) == id:
			push_error("Economy: create_route consecutive duplicate stop '%s'" % id)
			return -1
		clean.append(id)
	_route_seq += 1
	routes.append({"id": _route_seq, "resource": resource, "stops": clean})
	return _route_seq


func _edit_error(route_id: int, r: Dictionary, stop: String, action: String) -> String:
	## Shared loud validation for route stop edits; "" means proceed.
	if r.is_empty():
		return "Economy: %s unknown route %d" % [action, route_id]
	if not systems.has(stop):
		return "Economy: %s unknown system '%s'" % [action, stop]
	if r["stops"].size() >= MAX_ROUTE_STOPS:
		return "Economy: %s max %d stops" % [action, MAX_ROUTE_STOPS]
	return ""


func extend_route(route_id: int, stop: String, at_end: int) -> bool:
	## Append a stop to end 0 (new first stop) or 1 (new last stop). Free.
	## Consecutive duplicates are rejected SILENTLY (false, no error);
	## unknown route/stop and the 6-stop cap fail loudly. Ships adapt
	## live — id-based legs mean nothing here touches them.
	var r := route_by_id(route_id)
	var err := _edit_error(route_id, r, stop, "extend_route")
	if err != "":
		push_error(err)
		return false
	var stops: Array = r["stops"]
	var terminal := String(stops[0]) if at_end == 0 else String(stops[stops.size() - 1])
	if terminal == stop:
		return false  # consecutive duplicate, silent
	if at_end == 0:
		stops.push_front(stop)
	else:
		stops.append(stop)
	return true


func insert_stop(route_id: int, index: int, stop: String) -> bool:
	## Insert a stop at position index (0..size), preserving order. Free.
	## Consecutive duplicates are rejected silently (the route shape law
	## forbids them); unknown route/stop, bad index, and the 6-stop cap
	## fail loudly. Ships adapt live — id-based legs, untouched here.
	var r := route_by_id(route_id)
	var err := _edit_error(route_id, r, stop, "insert_stop")
	if err != "":
		push_error(err)
		return false
	var stops: Array = r["stops"]
	if index < 0 or index > stops.size():
		push_error("Economy: insert_stop index %d out of range" % index)
		return false
	if index > 0 and String(stops[index - 1]) == stop:
		return false  # consecutive duplicate, silent
	if index < stops.size() and String(stops[index]) == stop:
		return false  # consecutive duplicate, silent
	stops.insert(index, stop)
	return true


func remove_route(route_id: int) -> float:
	## Free. Ships on the route are sold back at half cost — ASSET
	## RECOVERY. Returns the total credits recovered (0.0 on unknown id,
	## loud).
	var idx := -1
	for i in routes.size():
		if int(routes[i]["id"]) == route_id:
			idx = i
			break
	if idx < 0:
		push_error("Economy: remove_route unknown route %d" % route_id)
		return 0.0
	var recovered := 0.0
	var kept: Array = []
	for s in ships:
		if int(s["route_id"]) == route_id:
			recovered += float(ship_types.get(String(s["type"]), {}).get("cost", 0.0)) * 0.5
		else:
			kept.append(s)
	ships = kept
	routes.remove_at(idx)
	if recovered > 0.0:
		credits = credits.add(BigNum.from(recovered))
	return recovered


func buy_ship(route_id: int, type_id: String = "") -> bool:
	## Buys a hull onto an existing route; it shuttles the route's stops.
	## Fails loudly on unknown route, unknown type, or insufficient credits.
	var r := route_by_id(route_id)
	if r.is_empty():
		push_error("Economy: buy_ship unknown route %d" % route_id)
		return false
	var tid := type_id if type_id != "" else default_ship_type()
	if tid == "" or not ship_types.has(tid):
		push_error("Economy: buy_ship unknown ship type '%s'" % tid)
		return false
	var cost := BigNum.from(float(ship_types[tid].get("cost", 0.0)))
	if not can_afford(cost):
		push_error(
			(
				"Economy: buy_ship cannot afford '%s' (cost CR %s, have CR %s)"
				% [tid, cost.to_string_compact(), credits.to_string_compact()]
			)
		)
		return false
	_spend(cost)
	var stops: Array = r["stops"]
	var s := {
		"route_id": route_id,
		"type": tid,
		"from_id": String(stops[0]),
		"to_id": String(stops[1]),
		"dir": 1,
		"progress": 0.0,
		"cargo": 0.0,
	}
	ships.append(s)
	# Spawn at the first stop and run the stop routine once, so a producer
	# origin loads immediately (same courtesy the old starter fleet had).
	_service_stop(s, r, String(stops[0]))
	return true


func route_by_id(route_id: int) -> Dictionary:
	for r in routes:
		if int(r["id"]) == route_id:
			return r
	return {}


func default_ship_type() -> String:
	for tid in ship_types:
		return String(tid)
	return ""


func route_distance(a_id: String, b_id: String) -> float:
	## Derived px length; unknown ids have no measurable corridor.
	if not systems.has(a_id) or not systems.has(b_id):
		return 0.0
	var a: Vector2 = systems[a_id]["pos"]
	var b: Vector2 = systems[b_id]["pos"]
	return a.distance_to(b)


func leg_seconds(a_id: String, b_id: String, type_id: String = "") -> float:
	## One-way leg time in seconds: px distance / hull speed (px/s).
	var tid := type_id if type_id != "" else default_ship_type()
	var speed := float(ship_types.get(tid, {}).get("speed", 0.0))
	if speed <= 0.0:
		return 0.0
	return route_distance(a_id, b_id) / speed


func ship_leg_endpoints(s: Dictionary) -> Array:
	## [from, to] system positions for the ship's current leg. Legs are
	## id-based, so they survive route edits untouched. Unknown ids yield
	## [ZERO, ZERO].
	var from_id := String(s["from_id"])
	var to_id := String(s["to_id"])
	if not systems.has(from_id) or not systems.has(to_id):
		return [Vector2.ZERO, Vector2.ZERO]
	return [systems[from_id]["pos"], systems[to_id]["pos"]]


func ship_position(s: Dictionary) -> Vector2:
	var ends := ship_leg_endpoints(s)
	return (ends[0] as Vector2).lerp(ends[1] as Vector2, float(s["progress"]))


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


func _advance_ship(s: Dictionary, delta: float) -> void:
	var r := route_by_id(int(s["route_id"]))
	if r.is_empty():
		return
	var leg := leg_seconds(String(s["from_id"]), String(s["to_id"]), String(s["type"]))
	if leg <= 0.0:
		push_error("Economy: ship leg must have positive distance and speed")
		return
	s["progress"] = float(s["progress"]) + delta / leg
	while float(s["progress"]) >= 1.0:
		s["progress"] = float(s["progress"]) - 1.0
		_arrive(s, r)


func _arrive(s: Dictionary, r: Dictionary) -> void:
	## Service the arrived stop, then pick the next leg from the route's
	## CURRENT stop list — this is where live adaptation happens: the
	## remaining sequence is recomputed from where the ship actually is.
	var stops: Array = r["stops"]
	var n := stops.size()
	var arrived := String(s["to_id"])
	_service_stop(s, r, arrived)
	var idx := stops.find(arrived)
	if idx < 0:
		push_error("Economy: ship arrived at a stop no longer on the route")
		return
	if idx == 0 or idx == n - 1:
		s["dir"] = -int(s["dir"])  # reverse at the termini (ping-pong)
	var next_idx := idx + int(s["dir"])
	if next_idx < 0 or next_idx > n - 1:
		s["dir"] = -int(s["dir"])
		next_idx = idx + int(s["dir"])
	s["from_id"] = arrived
	s["to_id"] = String(stops[next_idx])


func _service_stop(s: Dictionary, r: Dictionary, stop_id: String) -> void:
	## UNLOAD first, then LOAD. Ships carry only their route's resource.
	var res := String(r["resource"])
	var stop: Dictionary = systems[stop_id]
	var cargo := float(s["cargo"])
	if cargo > 0.0 and stop["demands"].has(res):
		stop["stock"][res] = float(stop["stock"].get(res, 0.0)) + cargo
		credits = credits.add(BigNum.from(cargo * price(res)))
		delivered += cargo
		s["cargo"] = 0.0
		cargo = 0.0
	if stop["produces"].has(res):
		var capacity := float(ship_types.get(String(s["type"]), {}).get("capacity", 0.0))
		var take := minf(capacity - cargo, float(stop["stock"].get(res, 0.0)))
		if take > 0.0:
			stop["stock"][res] = float(stop["stock"][res]) - take
			s["cargo"] = cargo + take


func _spend(amount: BigNum) -> void:
	## Subtract as BigNum: negate the mantissa and add. No float state.
	var neg := BigNum.new()
	neg.mantissa = -amount.mantissa
	neg.exponent = amount.exponent
	credits = credits.add(neg)
