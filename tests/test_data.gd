extends TestCase
## Every case in data/cases must load and pass the validator without errors.


func test_all_cases_are_valid() -> void:
	var cases: Array[String] = CaseDB.list_cases()
	assert_true(not cases.is_empty(), "at least one case exists")
	for case_id: String in cases:
		var db: CaseDB = CaseDB.new()
		db.load_case(case_id)
		var errors: Array = CaseValidator.validate(db)["errors"]
		db.free()
		assert_eq(errors.size(), 0, "case '%s' errors: %s" % [case_id, errors])


func test_sample_fragments_indexed() -> void:
	var db: CaseDB = CaseDB.new()
	db.load_case("sample")
	assert_eq(db.fragment_order.size(), 7)
	assert_eq(db.get_fragment("frag_sample_006").get("source"), "src_sample_cctv_01")
	assert_eq(db.contradictions_for("frag_sample_003"), ["contra_sample_01"] as Array[String])
	db.free()


func test_validator_catches_broken_data() -> void:
	var db: CaseDB = CaseDB.new()
	db.load_case("sample")
	(db.get_fragment("frag_sample_001") as Dictionary)["target"] = "person_typo"
	(db.events[0]["when"] as Dictionary)["uploaded"] = "frag_typo"
	db.events[1]["when"] = {"flag": "never_set_anywhere"}
	var errors: Array = CaseValidator.validate(db)["errors"]
	db.free()
	assert_eq(errors.size(), 3, str(errors))
