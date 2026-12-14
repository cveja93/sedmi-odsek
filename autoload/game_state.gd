class_name GameStateData
extends Node
## All game state as plain data. No node references: everything must serialize to JSON.
## UI reads this and listens to EventBus. Only CaseRunner and SaveSystem change it.

const SAVE_FORMAT_VERSION: int = 1

var case_id: String = ""
var day: int = 0
var balance: int = 0
var public_attention: int = 0
## flag name -> value (usually true). A missing flag counts as false.
var flags: Dictionary = {}
var unlocked_sources: Array[String] = []
## person_id -> { field_id -> Array of fragment ids }
var dossiers: Dictionary = {}
var uploaded: Array[String] = []
## event_id -> day on which it fires
var scheduled_events: Dictionary = {}
## event_id -> day on which it fired
var fired_events: Dictionary = {}
var ending: String = ""


func reset() -> void:
	case_id = ""
	day = 0
	balance = 0
	public_attention = 0
	flags = {}
	unlocked_sources = []
	dossiers = {}
	uploaded = []
	scheduled_events = {}
	fired_events = {}
	ending = ""


# --- flags -------------------------------------------------------------------

func has_flag(flag_name: String) -> bool:
	var value: Variant = flags.get(flag_name, false)
	if value:
		return true
	return false


func get_flag(flag_name: String, default: Variant = null) -> Variant:
	return flags.get(flag_name, default)


func set_flag(flag_name: String, value: Variant = true) -> void:
	flags[flag_name] = value


func clear_flag(flag_name: String) -> void:
	flags.erase(flag_name)


# --- dossiers ----------------------------------------------------------------

func get_field_fragments(person_id: String, field_id: String) -> Array[String]:
	var result: Array[String] = []
	var person: Dictionary = dossiers.get(person_id, {})
	result.assign(person.get(field_id, []))
	return result


## Returns {"person": id, "field": id} for an assigned fragment, or {} if it is not in any dossier.
func find_fragment(fragment_id: String) -> Dictionary:
	for person_id: String in dossiers:
		var person: Dictionary = dossiers[person_id]
		for field_id: String in person:
			if (person[field_id] as Array).has(fragment_id):
				return {"person": person_id, "field": field_id}
	return {}


func is_fragment_assigned(fragment_id: String) -> bool:
	return not find_fragment(fragment_id).is_empty()


func add_to_dossier(person_id: String, field_id: String, fragment_id: String) -> void:
	if not dossiers.has(person_id):
		dossiers[person_id] = {}
	var person: Dictionary = dossiers[person_id]
	if not person.has(field_id):
		person[field_id] = []
	var field: Array = person[field_id]
	if not field.has(fragment_id):
		field.append(fragment_id)


func remove_from_dossier(fragment_id: String) -> void:
	for person_id: String in dossiers:
		var person: Dictionary = dossiers[person_id]
		for field_id: String in person:
			(person[field_id] as Array).erase(fragment_id)


# --- serialization -----------------------------------------------------------

func to_dict() -> Dictionary:
	return {
		"version": SAVE_FORMAT_VERSION,
		"case_id": case_id,
		"day": day,
		"balance": balance,
		"public_attention": public_attention,
		"flags": flags.duplicate(true),
		"unlocked_sources": unlocked_sources.duplicate(),
		"dossiers": dossiers.duplicate(true),
		"uploaded": uploaded.duplicate(),
		"scheduled_events": scheduled_events.duplicate(),
		"fired_events": fired_events.duplicate(),
		"ending": ending,
	}


## Restores state from a dict made by to_dict() (possibly after a JSON round trip,
## which turns every number into a float, hence the int() conversions).
func from_dict(data: Dictionary) -> void:
	reset()
	case_id = str(data.get("case_id", ""))
	day = int(data.get("day", 0))
	balance = int(data.get("balance", 0))
	public_attention = int(data.get("public_attention", 0))
	flags = (data.get("flags", {}) as Dictionary).duplicate(true)
	unlocked_sources.assign(data.get("unlocked_sources", []))
	uploaded.assign(data.get("uploaded", []))
	ending = str(data.get("ending", ""))
	var saved_dossiers: Dictionary = data.get("dossiers", {})
	for person_id: String in saved_dossiers:
		var person: Dictionary = saved_dossiers[person_id]
		for field_id: String in person:
			for fragment_id: Variant in person[field_id]:
				add_to_dossier(person_id, field_id, str(fragment_id))
	var saved_scheduled: Dictionary = data.get("scheduled_events", {})
	for event_id: String in saved_scheduled:
		scheduled_events[event_id] = int(saved_scheduled[event_id])
	var saved_fired: Dictionary = data.get("fired_events", {})
	for event_id: String in saved_fired:
		fired_events[event_id] = int(saved_fired[event_id])
