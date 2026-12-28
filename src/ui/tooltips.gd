class_name Tooltips
extends RefCounted
## Player-facing tooltip text, generated from data/*.json via the economy.
## Deadpan corporate voice; values come from data, only sentence shapes
## live here. No invented fields: facility display names are the uppercased
## facility id (facilities.json keys carry no separate name field).


static func _res_name(economy: Economy, res: String) -> String:
	return String(economy.resources.get(res, {}).get("name", res)).to_upper()


static func num(v: float) -> String:
	## Integral values print without decimals: CR 80, not CR 80.00.
	if v == float(int(v)):
		return "%d" % int(v)
	return "%.1f" % v


static func _type_name(economy: Economy, ptype: String) -> String:
	var info: Dictionary = economy.planet_types.get(ptype, {})
	return String(info.get("name", ptype)).to_upper()


static func resource(economy: Economy, res: String) -> String:
	var makers := []
	for fac_id in economy.facilities:
		if String(economy.facilities[fac_id].get("produces", "")) == res:
			makers.append(String(fac_id).to_upper())
	var destinations := {}
	for contract in economy.open_contracts + economy.active_contracts:
		if String(contract["resource"]) != res:
			continue
		var system_id := String(contract["system_id"])
		destinations[system_id] = (
			String(economy.systems.get(system_id, {}).get("name", system_id)).to_upper()
		)
	var buyers := destinations.values()
	var by := "NOTHING DISCLOSED" if makers.is_empty() else ", ".join(makers)
	var who := "NO OPEN CONTRACTS" if buyers.is_empty() else ", ".join(buyers)
	return "%s. Extracted by %s. Contract destinations: %s." % [_res_name(economy, res), by, who]


static func system(_economy: Economy, s: Dictionary) -> String:
	var parts := ["%s." % String(s.get("name", "")).to_upper()]
	parts.append("Depot cap %s per resource." % num(float(s.get("depot_cap", 0.0))))
	parts.append("Planets %d." % s.get("planets", []).size())
	return " ".join(parts)


static func planet(economy: Economy, p: Dictionary) -> String:
	var ptype := String(p.get("type", ""))
	var parts := ["%s. %s." % [String(p.get("name", "")).to_upper(), _type_name(economy, ptype)]]
	var mods: Dictionary = economy.planet_types.get(ptype, {}).get("modifiers", {})
	if mods.is_empty():
		parts.append("No output modifiers.")
	else:
		for fac_id in mods:
			parts.append("%s output x%.1f." % [String(fac_id).capitalize(), float(mods[fac_id])])
	parts.append("Slots %d." % int(p.get("slots", 0)))
	return " ".join(parts)


static func facility(economy: Economy, fac_id: String, p: Dictionary) -> String:
	var fd: Dictionary = economy.facilities.get(fac_id, {})
	var cost := BigNum.from(float(fd.get("cost", 0.0))).to_string_compact()
	var res := String(fd.get("produces", ""))
	var ptype := String(p.get("type", ""))
	var mods: Dictionary = economy.planet_types.get(ptype, {}).get("modifiers", {})
	var mod_txt := "no modifier on %s" % _type_name(economy, ptype)
	if mods.has(fac_id):
		mod_txt = "x%.1f on %s" % [float(mods[fac_id]), _type_name(economy, ptype)]
	if fd.has("credit_rate"):
		return (
			"%s. Cost CR %s. Generation %s CR/s (%s)."
			% [
				String(fac_id).to_upper(),
				cost,
				num(float(fd["credit_rate"])),
				mod_txt,
			]
		)
	return (
		"%s. Cost CR %s. Output %.1f %s/s (%s)."
		% [
			String(fac_id).to_upper(),
			cost,
			float(fd.get("base", 0.0)),
			_res_name(economy, res),
			mod_txt
		]
	)


static func build_order(economy: Economy, fac_id: String) -> String:
	## BUILD button tooltip: the fee AND the physical requirement.
	var fd: Dictionary = economy.facilities.get(fac_id, {})
	var parts := ["%s. Fee CR %s." % [fac_id.to_upper(), num(float(fd.get("cost", 0.0)))]]
	var req: Dictionary = fd.get("build_requires", {})
	for res in req:
		parts.append(
			(
				"Site absorbs %s %s from depot."
				% [num(float(req[res])), _res_name(economy, String(res))]
			)
		)
	return " ".join(parts)


static func pending(
	economy: Economy, fac_id: String, pend: Dictionary, stock_empty: bool
) -> String:
	## Pending slot tooltip: live absorption state of a construction site.
	var res := String(pend.get("resource", ""))
	var required := maxf(float(pend.get("required", 1.0)), 0.000001)
	var pct := int(100.0 * float(pend.get("absorbed", 0.0)) / required)
	var txt := (
		"%s. Site absorbs %s from depot. %d%% absorbed."
		% [fac_id.to_upper(), _res_name(economy, res), pct]
	)
	if stock_empty:
		txt += " Depot empty. Site stalled."
	return txt


static func ship_type(economy: Economy, type_id: String) -> String:
	var sd: Dictionary = economy.ship_types.get(type_id, {})
	return (
		"%s. CR %s. Hauls %s units."
		% [
			type_id.to_upper(),
			num(float(sd.get("cost", 0.0))),
			num(float(sd.get("capacity", 0.0))),
		]
	)


static func route(economy: Economy, from_id: String, to_id: String, count: int) -> String:
	var a := String(economy.systems.get(from_id, {}).get("name", from_id)).to_upper()
	var b := String(economy.systems.get(to_id, {}).get("name", to_id)).to_upper()
	var distance := economy.route_distance(from_id, to_id)
	return "%s <-> %s. Length %s px. %d ships assigned." % [a, b, num(distance), count]


static func ship(economy: Economy, s: Dictionary) -> String:
	var from_name := String(economy.systems[s["from"]].get("name", s["from"])).to_upper()
	var to_name := String(economy.systems[s["to"]].get("name", s["to"])).to_upper()
	var cargo := "EMPTY. Deadhead leg."
	if String(s["cargo_res"]) != "":
		cargo = "%s %.1f" % [String(s["cargo_res"]).to_upper(), float(s["cargo"])]
	return "%s -> %s. Cargo: %s." % [from_name, to_name, cargo]
