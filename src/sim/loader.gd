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
		for key in ["id", "name", "pos", "planets"]:
			if not s.has(key):
				push_error("Data: system missing '%s' in %s" % [key, str(s.get("name", s))])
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
