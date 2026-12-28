class_name Tooltips
extends RefCounted
## Player-facing tooltip text, generated from data/*.json via the economy.
## Deadpan corporate voice; values come from data, only sentence shapes
## live here. CORE RESET (#040): systems produce and demand directly;
## routes carry one resource each.


static func _res_name(economy: Economy, res: String) -> String:
	return String(economy.resources.get(res, {}).get("name", res)).to_upper()


static func resource(economy: Economy, res: String) -> String:
	var makers := []
	var buyers := []
	for id in economy.systems:
		var s: Dictionary = economy.systems[id]
		if s["produces"].has(res):
			makers.append(String(s.get("name", id)).to_upper())
		if s["demands"].has(res):
			buyers.append(String(s.get("name", id)).to_upper())
	var by := "NOTHING DISCLOSED" if makers.is_empty() else ", ".join(makers)
	var who := "NO ONE. YET." if buyers.is_empty() else ", ".join(buyers)
	return "%s. Produced by %s. Consumed by %s." % [_res_name(economy, res), by, who]


static func system(economy: Economy, s: Dictionary) -> String:
	var parts := ["%s." % String(s.get("name", "")).to_upper()]
	var prod: Dictionary = s.get("produces", {})
	if prod.is_empty():
		parts.append("Produces nothing. A pure consumer.")
	else:
		for res in prod:
			parts.append(
				"Produces %s %.1f/s." % [_res_name(economy, String(res)), float(prod[res])]
			)
	var dem: Dictionary = s.get("demands", {})
	if dem.is_empty():
		parts.append("No demand. A pure source.")
	else:
		for res in dem:
			parts.append("Demands %s %.1f/s." % [_res_name(economy, String(res)), float(dem[res])])
	return " ".join(parts)


static func ship_type(economy: Economy, type_id: String) -> String:
	var sd: Dictionary = economy.ship_types.get(type_id, {})
	return (
		"%s. Cost CR %s. Capacity %.0f. Speed %.0f px/s. The fleet is the commitment."
		% [
			String(type_id).to_upper(),
			BigNum.from(float(sd.get("cost", 0.0))).to_string_compact(),
			float(sd.get("capacity", 0.0)),
			float(sd.get("speed", 0.0)),
		]
	)


static func route(economy: Economy, r: Dictionary) -> String:
	var names := []
	for id in r.get("stops", []):
		names.append(String(economy.systems.get(String(id), {}).get("name", id)).to_upper())
	return (
		"%s LINE. %s."
		% [
			_res_name(economy, String(r.get("resource", ""))),
			" > ".join(names),
		]
	)
