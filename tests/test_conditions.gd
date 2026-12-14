extends TestCase
## Condition expressions, evaluated against a standalone GameStateData (not the autoload).

var state: GameStateData


func before_each() -> void:
	state = GameStateData.new()
	state.day = 2
	state.balance = 15
	state.public_attention = 40
	state.set_flag("seen", true)
	state.set_flag("choice", "frag_a")
	state.uploaded.append("frag_x")


func after_each() -> void:
	state.free()


func test_empty_and_null_are_true() -> void:
	assert_true(Conditions.evaluate({}, state))
	assert_true(Conditions.evaluate(null, state))


func test_flag() -> void:
	assert_true(Conditions.evaluate({"flag": "seen"}, state))
	assert_false(Conditions.evaluate({"flag": "missing"}, state))


func test_flag_eq() -> void:
	assert_true(Conditions.evaluate({"flag_eq": ["choice", "frag_a"]}, state))
	assert_false(Conditions.evaluate({"flag_eq": ["choice", "frag_b"]}, state))


func test_numbers() -> void:
	assert_true(Conditions.evaluate({"balance_gt": 10}, state))
	assert_false(Conditions.evaluate({"balance_gt": 15}, state))
	assert_true(Conditions.evaluate({"attention_lt": 50}, state))
	assert_true(Conditions.evaluate({"day_gte": 2, "day_lte": 2}, state))
	assert_false(Conditions.evaluate({"day_gte": 3}, state))


func test_json_floats_work_like_ints() -> void:
	# JSON.parse turns every number into a float.
	assert_true(Conditions.evaluate({"day_gte": 2.0}, state))


func test_all_any_not() -> void:
	assert_true(Conditions.evaluate({"all": [{"flag": "seen"}, {"balance_gt": 10}]}, state))
	assert_false(Conditions.evaluate({"all": [{"flag": "seen"}, {"flag": "missing"}]}, state))
	assert_true(Conditions.evaluate({"any": [{"flag": "missing"}, {"uploaded": "frag_x"}]}, state))
	assert_false(Conditions.evaluate({"any": []}, state))
	assert_true(Conditions.evaluate({"not": {"flag": "missing"}}, state))
	assert_true(Conditions.evaluate([{"flag": "seen"}, {"day_gte": 1}], state), "array = all")


func test_validate_catches_bad_expressions() -> void:
	assert_eq(Conditions.validate({"all": [{"flag": "x"}, {"day_gte": 2}]}, "t").size(), 0)
	assert_eq(Conditions.validate({"flg": "x"}, "t").size(), 1, "typo in key")
	assert_eq(Conditions.validate({"day_gte": "two"}, "t").size(), 1, "string instead of number")
	assert_eq(Conditions.validate({"any": {"flag": "x"}}, "t").size(), 1, "any without array")
	assert_eq(Conditions.validate({"flag_eq": "x"}, "t").size(), 1)


func test_collect_references() -> void:
	var refs: Dictionary = Conditions.collect_references(
		{"all": [{"flag": "a"}, {"not": {"uploaded": "frag_1"}}, {"flag_eq": ["b", 1]}]})
	assert_eq(refs["flag"], ["a", "b"])
	assert_eq(refs["uploaded"], ["frag_1"])
