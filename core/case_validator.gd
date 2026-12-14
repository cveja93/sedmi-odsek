class_name CaseValidator
extends RefCounted
## Consistency checks for one loaded case. Run it from the terminal:
##   godot --headless --path . -s res://tools/validate_case.gd -- <case_id>
## and it also runs in the test suite for every case in data/cases.
##
## Errors break the game (missing ids, typos in flags, bad conditions).
## Warnings are suspicious but allowed (e.g. a fragment no event cares about).

const EFFECT_KEYS: Array[String] = [
	"balance", "public_attention", "set_flag", "clear_flag", "unlock_source", "end_case",
]


## Returns {"errors": Array[String], "warnings": Array[String]}.
static func validate(db: CaseDB) -> Dictionary:
	var errors: Array[String] = []
	var warnings: Array[String] = []
	errors.append_array(db.load_errors)

	_check_case_info(db, errors)
	_check_people(db, errors)
	_check_sources(db, errors)
	_check_fragments(db, errors)
	_check_contradictions(db, errors)
	_check_events(db, errors)
	_check_references(db, errors, warnings)
	return {"errors": errors, "warnings": warnings}


static func _check_case_info(db: CaseDB, errors: Array[String]) -> void:
	var info: Dictionary = db.case_info
	if str(info.get("id", "")) != db.case_id:
		errors.append("case.json: 'id' must match the folder name '%s'" % db.case_id)
	if str(info.get("title", "")).is_empty():
		errors.append("case.json: missing 'title'")
	if int(info.get("days", 0)) < 1:
		errors.append("case.json: 'days' must be a number >= 1")
	if db.dossier_fields.is_empty():
		errors.append("data/common/dossier_fields.json: no dossier fields defined")


static func _check_people(db: CaseDB, errors: Array[String]) -> void:
	if db.people.is_empty():
		errors.append("people.json: no people defined")
	for id: String in db.people_order:
		if str((db.people[id] as Dictionary).get("display_name", "")).is_empty():
			errors.append("person %s: missing 'display_name'" % id)


static func _check_sources(db: CaseDB, errors: Array[String]) -> void:
	var types: Array = db.rule("source_types", [])
	for id: String in db.source_order:
		var source: Dictionary = db.sources[id]
		if not types.has(source.get("type")):
			errors.append("source %s: unknown type '%s' (see rules.json source_types)" % [id, source.get("type")])
		if str(source.get("title", "")).is_empty():
			errors.append("source %s: missing 'title'" % id)
		errors.append_array(Conditions.validate(source.get("unlock", {}), "source %s unlock" % id))


static func _check_fragments(db: CaseDB, errors: Array[String]) -> void:
	for id: String in db.fragment_order:
		var fragment: Dictionary = db.fragments[id]
		var where: String = "fragment %s (in %s)" % [id, fragment.get("source")]
		if not db.people.has(str(fragment.get("target", ""))):
			errors.append("%s: target '%s' is not in people.json" % [where, fragment.get("target")])
		if not db.has_field(str(fragment.get("field", ""))):
			errors.append("%s: field '%s' is not a dossier field" % [where, fragment.get("field")])
		if str(fragment.get("value", "")).is_empty():
			errors.append("%s: missing 'value' (what goes into the dossier)" % where)
		var quote: String = str(fragment.get("text", ""))
		if quote.is_empty():
			errors.append("%s: missing 'text' (the highlighted words)" % where)
		elif not str(fragment.get("context", "")).contains(quote):
			errors.append("%s: text '%s' not found in its line '%s'" % [where, quote, fragment.get("context")])


static func _check_contradictions(db: CaseDB, errors: Array[String]) -> void:
	for id: String in db.contradictions:
		var contradiction: Dictionary = db.contradictions[id]
		var members: Array = contradiction.get("fragments", [])
		if members.size() < 2:
			errors.append("contradiction %s: needs at least 2 fragments" % id)
		for fragment_id: Variant in members:
			if not db.fragments.has(str(fragment_id)):
				errors.append("contradiction %s: unknown fragment '%s'" % [id, fragment_id])
		if str(contradiction.get("prompt", "")).is_empty():
			errors.append("contradiction %s: missing 'prompt'" % id)


static func _check_events(db: CaseDB, errors: Array[String]) -> void:
	for event: Dictionary in db.events:
		var id: String = str(event["id"])
		errors.append_array(Conditions.validate(event.get("when", {}), "event %s when" % id))
		var delay: Variant = event.get("delay_days", 0)
		if not (delay is float or delay is int) or int(delay) < 0:
			errors.append("event %s: 'delay_days' must be a number >= 0" % id)
		if str(event.get("text", "")).is_empty():
			errors.append("event %s: missing 'text' (the field report)" % id)
		for effect: Variant in event.get("effects", []):
			if not effect is Dictionary:
				errors.append("event %s: effect must be a dict" % id)
				continue
			for key: String in effect:
				var value: Variant = (effect as Dictionary)[key]
				if not EFFECT_KEYS.has(key):
					errors.append("event %s: unknown effect '%s'" % [id, key])
				elif key == "unlock_source" and not db.sources.has(str(value)):
					errors.append("event %s: unlock_source '%s' does not exist" % [id, value])
				elif (key == "balance" or key == "public_attention") and not (value is float or value is int):
					errors.append("event %s: '%s' needs a number" % [id, key])


## Every flag a condition reads must be settable somewhere, and every referenced
## fragment / source / event must exist. Catches typos that would silently never fire.
static func _check_references(db: CaseDB, errors: Array[String], warnings: Array[String]) -> void:
	var settable: Dictionary = {}
	for flag_name: Variant in (db.case_info.get("start", {}) as Dictionary).get("flags", []):
		settable[str(flag_name)] = true
	for fragment_id: String in db.fragment_order:
		settable["uploaded_" + fragment_id] = true
	for contradiction_id: String in db.contradictions:
		settable[contradiction_id] = true
	for event: Dictionary in db.events:
		for effect: Variant in event.get("effects", []):
			if effect is Dictionary and (effect as Dictionary).has("set_flag"):
				var value: Variant = (effect as Dictionary)["set_flag"]
				settable[str((value as Dictionary).get("name")) if value is Dictionary else str(value)] = true

	var conditions: Dictionary = {}  # where -> expression
	for id: String in db.source_order:
		conditions["source %s unlock" % id] = (db.sources[id] as Dictionary).get("unlock", {})
	for event: Dictionary in db.events:
		conditions["event %s when" % event["id"]] = event.get("when", {})

	var used_fragments: Dictionary = {}
	for where: String in conditions:
		var refs: Dictionary = Conditions.collect_references(conditions[where])
		for flag_name: String in refs["flag"]:
			if not settable.has(flag_name):
				errors.append("%s: flag '%s' is never set by anything" % [where, flag_name])
			if flag_name.begins_with("uploaded_"):
				used_fragments[flag_name.trim_prefix("uploaded_")] = true
		for fragment_id: String in refs["uploaded"]:
			if not db.fragments.has(fragment_id):
				errors.append("%s: uploaded '%s' is not a fragment" % [where, fragment_id])
			used_fragments[fragment_id] = true
		for source_id: String in refs["source_unlocked"]:
			if not db.sources.has(source_id):
				errors.append("%s: source '%s' does not exist" % [where, source_id])
		for event_id: String in refs["event_fired"]:
			if not db.events_by_id.has(event_id):
				errors.append("%s: event '%s' does not exist" % [where, event_id])

	for fragment_id: String in db.fragment_order:
		if not used_fragments.has(fragment_id):
			warnings.append("fragment %s: uploading it triggers nothing" % fragment_id)
	for id: String in db.source_order:
		var unlock: Variant = (db.sources[id] as Dictionary).get("unlock", {})
		var unlocked_by_effect: bool = false
		for event: Dictionary in db.events:
			for effect: Variant in event.get("effects", []):
				if effect is Dictionary and (effect as Dictionary).get("unlock_source") == id:
					unlocked_by_effect = true
		if unlock is Dictionary and (unlock as Dictionary).is_empty() and not unlocked_by_effect:
			warnings.append("source %s: no 'unlock' condition, it is open from the start" % id)
