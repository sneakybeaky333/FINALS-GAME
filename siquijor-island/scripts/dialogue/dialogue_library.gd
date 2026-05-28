extends RefCounted

static func load_sequences(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_warning("Dialogue data not found: %s" % path)
		return {}
	var text := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		push_warning("Dialogue data is not a dictionary: %s" % path)
		return {}
	return parsed

static func sequence(data: Dictionary, key: String, replacements := {}) -> Array:
	var raw: Variant = data.get(key, [])
	if not (raw is Array):
		return []
	var result: Array = []
	for item in raw:
		if not (item is Dictionary):
			continue
		var line := (item as Dictionary).duplicate(true)
		if line.has("text"):
			line["text"] = apply_replacements(String(line["text"]), replacements)
		if line.has("speaker"):
			line["speaker"] = apply_replacements(String(line["speaker"]), replacements)
		result.append(line)
	return result

static func apply_replacements(text: String, replacements: Dictionary) -> String:
	for key in replacements.keys():
		text = text.replace("{%s}" % str(key), str(replacements[key]))
	return text
