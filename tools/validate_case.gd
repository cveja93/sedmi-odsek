extends SceneTree
## Checks case data for broken ids, typos in flags and bad conditions.
##   godot --headless --path . -s res://tools/validate_case.gd             (all cases)
##   godot --headless --path . -s res://tools/validate_case.gd -- sample   (one case)
## Exit code 0 = no errors (warnings are allowed).


func _initialize() -> void:
	var case_ids: Array[String] = []
	case_ids.assign(OS.get_cmdline_user_args())
	if case_ids.is_empty():
		case_ids = CaseDB.list_cases()
	var error_count: int = 0
	for case_id: String in case_ids:
		var db: CaseDB = CaseDB.new()
		db.load_case(case_id)
		var report: Dictionary = CaseValidator.validate(db)
		db.free()
		var errors: Array = report["errors"]
		var warnings: Array = report["warnings"]
		print("== %s: %d errors, %d warnings" % [case_id, errors.size(), warnings.size()])
		for message: String in errors:
			print("  ERROR    " + message)
		for message: String in warnings:
			print("  warning  " + message)
		error_count += errors.size()
	quit(1 if error_count > 0 else 0)
