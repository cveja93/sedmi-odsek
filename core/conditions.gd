class_name Conditions
extends RefCounted
## Evaluates the small JSON condition expressions used everywhere in case data.
##
##   {}  or null                      -> true
##   {"all": [expr, ...]}             -> every expr is true
##   {"any": [expr, ...]}             -> at least one expr is true
##   {"not": expr}
##   {"flag": "name"}                 -> flag is set and truthy
##   {"flag_eq": ["name", value]}     -> flag equals value
##   {"uploaded": "frag_id"}          -> fragment was uploaded
##   {"source_unlocked": "src_id"}
##   {"event_fired": "evt_id"}
##   {"balance_gt": n} {"balance_lt": n} {"attention_gt": n} {"attention_lt": n}
##   {"day_gte": n} {"day_lte": n}
##
## A dict with several keys means all of them must hold: {"flag": "x", "day_gte": 2}.
## An array is the same as {"all": array}.

const KEYS: Array[String] = [
	"all", "any", "not", "flag", "flag_eq", "uploaded", "source_unlocked", "event_fired",
	"balance_gt", "balance_lt", "attention_gt", "attention_lt", "day_gte", "day_lte",
]
const NUMBER_KEYS: Array[String] = [
	"balance_gt", "balance_lt", "attention_gt", "attention_lt", "day_gte", "day_lte",
]
const STRING_KEYS: Array[String] = ["flag", "uploaded", "source_unlocked", "event_fired"]


static func evaluate(expr: Variant, state: GameStateData) -> bool:
	if expr == null:
		return true
	if expr is Array:
		for sub: Variant in expr:
			if not evaluate(sub, state):
				return false
		return true
	if not expr is Dictionary:
		push_error("Condition must be a dict or array, got: %s" % [expr])
		return false
	var dict: Dictionary = expr
	for key: String in dict:
		if not _evaluate_key(key, dict[key], state):
			return false
	return true


static func _evaluate_key(key: String, value: Variant, state: GameStateData) -> bool:
	match key:
		"all":
			return evaluate(value as Array, state)
		"any":
			for sub: Variant in value:
				if evaluate(sub, state):
					return true
			return false
		"not":
			return not evaluate(value, state)
		"flag":
			return state.has_flag(str(value))
		"flag_eq":
			var pair: Array = value
			return state.get_flag(str(pair[0])) == pair[1]
		"uploaded":
			return state.uploaded.has(str(value))
		"source_unlocked":
			return state.unlocked_sources.has(str(value))
		"event_fired":
			return state.fired_events.has(str(value))
		"balance_gt":
			return state.balance > int(value)
		"balance_lt":
			return state.balance < int(value)
		"attention_gt":
			return state.public_attention > int(value)
		"attention_lt":
			return state.public_attention < int(value)
		"day_gte":
			return state.day >= int(value)
		"day_lte":
			return state.day <= int(value)
	push_error("Unknown condition key: '%s'" % key)
	return false


## Checks the shape of an expression. Returns human-readable errors (empty if valid).
static func validate(expr: Variant, where: String) -> Array[String]:
	var errors: Array[String] = []
	if expr == null:
		return errors
	if expr is Array:
		for sub: Variant in expr:
			errors.append_array(validate(sub, where))
		return errors
	if not expr is Dictionary:
		errors.append("%s: condition must be a dict or array" % where)
		return errors
	var dict: Dictionary = expr
	for key: String in dict:
		var value: Variant = dict[key]
		if not KEYS.has(key):
			errors.append("%s: unknown condition key '%s'" % [where, key])
		elif key == "all" or key == "any":
			if not value is Array:
				errors.append("%s: '%s' needs an array" % [where, key])
			else:
				errors.append_array(validate(value, where))
		elif key == "not":
			errors.append_array(validate(value, where))
		elif key == "flag_eq":
			if not (value is Array and (value as Array).size() == 2 and (value as Array)[0] is String):
				errors.append("%s: 'flag_eq' needs [\"flag_name\", value]" % where)
		elif NUMBER_KEYS.has(key):
			if not (value is int or value is float):
				errors.append("%s: '%s' needs a number" % [where, key])
		elif STRING_KEYS.has(key):
			if not value is String or (value as String).is_empty():
				errors.append("%s: '%s' needs a non-empty string" % [where, key])
	return errors


## Collects every id an expression refers to: {"flag": [...], "uploaded": [...],
## "source_unlocked": [...], "event_fired": [...]}. Used by the case validator.
static func collect_references(expr: Variant, into: Dictionary = {}) -> Dictionary:
	for key: String in STRING_KEYS:
		if not into.has(key):
			into[key] = []
	if expr is Array:
		for sub: Variant in expr:
			collect_references(sub, into)
	elif expr is Dictionary:
		var dict: Dictionary = expr
		for key: String in dict:
			var value: Variant = dict[key]
			if STRING_KEYS.has(key):
				(into[key] as Array).append(str(value))
			elif key == "flag_eq" and value is Array and not (value as Array).is_empty():
				(into["flag"] as Array).append(str((value as Array)[0]))
			elif key == "all" or key == "any" or key == "not":
				collect_references(value, into)
	return into
