class_name Data
extends RefCounted
## Loads and validates data/*.json. Missing files or fields fail loudly:
## a data bug should kill the boot, not corrupt an hour of play.


static func load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("Data: cannot open %s" % path)
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Data: invalid JSON in %s" % path)
		return {}
	return parsed


static func validate_world(data: Dictionary) -> void:
	for s in data.get("systems", []):
		for key in ["id", "name", "pos", "planets", "depot_cap"]:
			if not s.has(key):
				push_error("Data: system missing '%s' in %s" % [key, str(s.get("name", s))])
		if s.has("demand"):
			push_error(
				"Data: standing demand was removed; use contracts: %s" % str(s.get("name", s))
			)
		if float(s.get("depot_cap", 0.0)) <= 0.0:
			push_error("Data: system depot_cap must be positive: %s" % str(s.get("name", s)))
		if s.get("pos", []).size() != 2:
			push_error("Data: system pos must be [x, y]: %s" % str(s.get("name", s)))
		for p in s.get("planets", []):
			for key in ["id", "name", "type", "slots", "facilities"]:
				if not p.has(key):
					push_error("Data: planet missing '%s' in %s" % [key, str(p.get("name", p))])
	for r in data.get("routes", []):
		if r.size() != 2:
			push_error("Data: route must have exactly 2 stops: %s" % str(r))


static func validate_ships(data: Dictionary) -> void:
	for type_id in data:
		for key in ["cost", "capacity", "speed"]:
			if not data[type_id].has(key):
				push_error("Data: ship type '%s' missing '%s'" % [type_id, key])


static func validate_contracts(data: Dictionary) -> bool:
	## Contract rules are content, not code defaults. Invalid data disables
	## generation after a loud error instead of inventing balance values.
	var valid := true
	for key in ["reward_per_unit", "base_units", "open_contracts", "regen_seconds", "max_active"]:
		if not data.has(key):
			push_error("Data: contracts missing '%s'" % key)
			valid = false
	if not valid:
		return false
	for key in ["reward_per_unit", "base_units", "regen_seconds"]:
		if float(data[key]) <= 0.0:
			push_error("Data: contracts '%s' must be positive" % key)
			valid = false
	for key in ["open_contracts", "max_active"]:
		if int(data[key]) <= 0:
			push_error("Data: contracts '%s' must be positive" % key)
			valid = false
	return valid


static func validate_routes(data: Dictionary) -> bool:
	## Route prices are content too. Invalid rules disable player route
	## creation after a loud error; inherited corridors remain readable.
	var valid := true
	for key in ["cost_per_px", "min_cost"]:
		if not data.has(key):
			push_error("Data: routes missing '%s'" % key)
			valid = false
	if not valid:
		return false
	if float(data["cost_per_px"]) <= 0.0:
		push_error("Data: routes 'cost_per_px' must be positive")
		valid = false
	if float(data["min_cost"]) < 0.0:
		push_error("Data: routes 'min_cost' must not be negative")
		valid = false
	return valid
