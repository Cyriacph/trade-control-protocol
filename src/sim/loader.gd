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
		for key in ["id", "name", "pos", "produces", "demands"]:
			if not s.has(key):
				push_error("Data: system missing '%s' in %s" % [key, str(s.get("name", s))])
		if s.get("pos", []).size() != 2:
			push_error("Data: system pos must be [x, y]: %s" % str(s.get("name", s)))


static func validate_resources(data: Dictionary) -> void:
	if data.is_empty():
		push_error("Data: no resources defined")
	for res in data:
		for key in ["name", "shape", "route_color", "price"]:
			if not data[res].has(key):
				push_error("Data: resource '%s' missing '%s'" % [res, key])
		if float(data[res].get("price", 0.0)) <= 0.0:
			push_error("Data: resource '%s' price must be positive" % res)


static func validate_ships(data: Dictionary) -> void:
	if data.is_empty():
		push_error("Data: no ship types defined")
	for tid in data:
		for key in ["cost", "capacity", "speed"]:
			if not data[tid].has(key):
				push_error("Data: ship '%s' missing '%s'" % [tid, key])
		for key in ["cost", "capacity", "speed"]:
			if float(data[tid].get(key, 0.0)) <= 0.0:
				push_error("Data: ship '%s' '%s' must be positive" % [tid, key])
