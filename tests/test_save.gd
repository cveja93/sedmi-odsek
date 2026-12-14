extends TestCase
## Save/load round trip through a real JSON file.

const SLOT: String = "_test_slot"


func before_each() -> void:
	CaseRunner.start_case("sample")


func after_each() -> void:
	SaveSystem.delete_save(SLOT)


func test_round_trip() -> void:
	CaseRunner.assign_fragment("frag_sample_001", "person_sample_unknown", "movements")
	CaseRunner.upload()
	CaseRunner.assign_fragment("frag_sample_002", "person_sample_marija", "movements")
	var before: Dictionary = GameState.to_dict()
	assert_eq(SaveSystem.save_game(SLOT), OK)

	CaseRunner.start_case("sample")  # wipe progress
	assert_eq(GameState.uploaded.size(), 0)

	assert_eq(SaveSystem.load_game(SLOT), OK)
	assert_eq(GameState.to_dict(), before)
	assert_eq(GameState.day, 1, "ints stay ints after JSON")
	assert_eq(typeof(GameState.scheduled_events["evt_sample_team_ada"]), TYPE_INT)


func test_play_continues_after_load() -> void:
	CaseRunner.assign_fragment("frag_sample_001", "person_sample_unknown", "movements")
	CaseRunner.upload()
	SaveSystem.save_game(SLOT)
	CaseRunner.start_case("sample")
	SaveSystem.load_game(SLOT)
	CaseRunner.advance_day()
	assert_has(GameState.fired_events, "evt_sample_team_ada", "scheduled event survives the save")


func test_missing_save() -> void:
	assert_eq(SaveSystem.load_game("_does_not_exist"), ERR_FILE_NOT_FOUND)
