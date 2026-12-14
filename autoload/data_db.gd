class_name CaseDB
extends Node
## Read-only content loaded from res://data: common files + one case at a time.
## Everything is indexed by its string id. Format: docs/data_format.md.

const CASES_DIR: String = "res://data/cases/"
const COMMON_DIR: String = "res://data/common/"

var case_id: String = ""
## Contents of case.json.
var case_info: Dictionary = {}
## Contents of data/common/rules.json (limits, source types...).
var rules: Dictionary = {}
## Ordered list of {"id", "label"} from data/common/dossier_fields.json.
var dossier_fields: Array[Dictionary] = []

var people: Dictionary = {}           # id -> person dict
var people_order: Array[String] = []
var sources: Dictionary = {}          # id -> source dict
var source_order: Array[String] = []
## id -> fragment dict, plus "source" (source id) and "context" (text of the line it sits in).
var fragments: Dictionary = {}
var fragment_order: Array[String] = []
var events: Array[Dictionary] = []    # in file order (that is also firing order)
var events_by_id: Dictionary = {}
var contradictions: Dictionary = {}   # id -> contradiction dict

## Problems found while loading (bad JSON, duplicate ids). CaseValidator reports them too.
var load_errors: Array[String] = []


static func list_cases() -> Array[String]:
	var result: Array[String] = []
	result.assign(DirAccess.get_directories_at(CASES_DIR))
	result.sort()
	return result


func clear() -> void:
	case_id = ""
	case_info = {}
	rules = {}
	dossier_fields = []
	people = {}
	people_order = []
	sources = {}
	source_order = []
	fragments = {}
	fragment_order = []
	events = []
	events_by_id = {}
	contradictions = {}
	load_errors = []


## Loads common data and the given case. Returns false if the case can't be used.
func load_case(new_case_id: String) -> bool:
	clear()
	var dir: String = CASES_DIR + new_case_id + "/"
	if not DirAccess.dir_exists_absolute(dir):
		load_errors.append("Case folder not found: %s" % dir)
		return false
	case_id = new_case_id

	rules = _read_json(COMMON_DIR + "rules.json", {})
	dossier_fields.assign(_read_json(COMMON_DIR + "dossier_fields.json", []))
	case_info = _read_json(dir + "case.json", {})

	for person: Variant in _read_json(dir + "people.json", []):
		_add_by_id(person, people, people_order, "people.json")

	var source_dir: String = dir + "sources/"
	var source_files: PackedStringArray = DirAccess.get_files_at(source_dir)
	source_files.sort()
	for file_name: String in source_files:
		if not file_name.ends_with(".json"):
			continue
		var source: Variant = _read_json(source_dir + file_name, {})
		if _add_by_id(source, sources, source_order, file_name):
			_collect_fragments(source, str((source as Dictionary)["id"]), "")

	var event_list: Array = _read_json(dir + "events.json", [])
	for event: Variant in event_list:
		if _add_by_id(event, events_by_id, [] as Array[String], "events.json"):
			events.append(event as Dictionary)

	for contradiction: Variant in case_info.get("contradictions", []):
		_add_by_id(contradiction, contradictions, [] as Array[String], "case.json contradictions")

	return not case_info.is_empty()


func get_person(id: String) -> Dictionary:
	return people.get(id, {})


func get_source(id: String) -> Dictionary:
	return sources.get(id, {})


func get_fragment(id: String) -> Dictionary:
	return fragments.get(id, {})


func get_event(id: String) -> Dictionary:
	return events_by_id.get(id, {})


func get_contradiction(id: String) -> Dictionary:
	return contradictions.get(id, {})


func has_field(field_id: String) -> bool:
	for field: Dictionary in dossier_fields:
		if field.get("id") == field_id:
			return true
	return false


## Ids of all contradictions a fragment takes part in.
func contradictions_for(fragment_id: String) -> Array[String]:
	var result: Array[String] = []
	for id: String in contradictions:
		var members: Array = (contradictions[id] as Dictionary).get("fragments", [])
		if members.has(fragment_id):
			result.append(id)
	return result


func rule(rule_name: String, default: Variant = null) -> Variant:
	return rules.get(rule_name, default)


# --- loading helpers -----------------------------------------------------------

func _read_json(path: String, default: Variant) -> Variant:
	if not FileAccess.file_exists(path):
		load_errors.append("Missing file: %s" % path)
		return default
	var json: JSON = JSON.new()
	var err: Error = json.parse(FileAccess.get_file_as_string(path))
	if err != OK:
		load_errors.append("%s:%d: %s" % [path, json.get_error_line(), json.get_error_message()])
		return default
	if typeof(json.data) != typeof(default):
		load_errors.append("%s: expected %s at top level" % [path, type_string(typeof(default))])
		return default
	return json.data


func _add_by_id(item: Variant, index: Dictionary, order: Array[String], where: String) -> bool:
	if not item is Dictionary or not (item as Dictionary).has("id"):
		load_errors.append("%s: entry without an 'id'" % where)
		return false
	var id: String = str((item as Dictionary)["id"])
	if index.has(id):
		load_errors.append("%s: duplicate id '%s'" % [where, id])
		return false
	index[id] = item
	order.append(id)
	return true


## Walks any source structure and registers every entry of a "fragments" array.
## The "text" of the dict holding the fragments is kept as the fragment's context,
## so viewers can highlight it and the validator can check the quote.
func _collect_fragments(node: Variant, source_id: String, context: String) -> void:
	if node is Array:
		for item: Variant in node:
			_collect_fragments(item, source_id, context)
		return
	if not node is Dictionary:
		return
	var dict: Dictionary = node
	var own_text: String = str(dict.get("text", context))
	for key: String in dict:
		if key == "fragments" and dict[key] is Array:
			for fragment: Variant in dict[key]:
				if _add_by_id(fragment, fragments, fragment_order, "source %s fragments" % source_id):
					var frag: Dictionary = fragment
					frag["source"] = source_id
					frag["context"] = own_text
		else:
			_collect_fragments(dict[key], source_id, own_text)
