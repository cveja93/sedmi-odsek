extends TestCase
## Plays the "sample" case through CaseRunner: dossier, contradictions, upload, days, events.

const CHAT: String = "src_sample_chat_01"
const CALL: String = "src_sample_call_01"
const CCTV: String = "src_sample_cctv_01"
const ARTICLE: String = "src_sample_article_01"
const UNKNOWN: String = "person_sample_unknown"
const MARIJA: String = "person_sample_marija"


func before_each() -> void:
	assert_true(CaseRunner.start_case("sample"), "sample case starts")


func test_start_state() -> void:
	assert_eq(GameState.day, 1)
	assert_eq(GameState.public_attention, 10)
	assert_true(GameState.has_flag("case_started"))
	assert_has(GameState.unlocked_sources, CHAT)
	assert_has(GameState.unlocked_sources, CALL)
	assert_not_has(GameState.unlocked_sources, CCTV, "CCTV needs an upload first")


func test_assign_checks_target() -> void:
	assert_eq(CaseRunner.assign_fragment("frag_sample_001", MARIJA, "movements"), CaseRunner.ASSIGN_WRONG_TARGET)
	assert_eq(CaseRunner.assign_fragment("frag_sample_001", UNKNOWN, "address"), CaseRunner.ASSIGN_WRONG_TARGET)
	assert_eq(CaseRunner.assign_fragment("nope", UNKNOWN, "movements"), CaseRunner.ASSIGN_UNKNOWN)
	assert_eq(CaseRunner.assign_fragment("frag_sample_001", UNKNOWN, "movements"), CaseRunner.ASSIGN_OK)
	assert_eq(GameState.get_field_fragments(UNKNOWN, "movements"), ["frag_sample_001"] as Array[String])


func test_contradiction_blocks_then_resolves() -> void:
	CaseRunner.assign_fragment("frag_sample_001", UNKNOWN, "movements")
	assert_eq(CaseRunner.assign_fragment("frag_sample_003", UNKNOWN, "movements"), CaseRunner.ASSIGN_CONFLICT)
	assert_eq(CaseRunner.blocking_contradictions("frag_sample_003"), ["contra_sample_01"] as Array[String])
	assert_true(CaseRunner.resolve_contradiction("contra_sample_01", "frag_sample_003"))
	assert_false(GameState.is_fragment_assigned("frag_sample_001"), "loser removed")
	assert_true(GameState.is_fragment_assigned("frag_sample_003"))
	assert_eq(GameState.get_flag("contra_sample_01"), "frag_sample_003")


func test_uploaded_side_of_contradiction_is_final() -> void:
	CaseRunner.assign_fragment("frag_sample_001", UNKNOWN, "movements")
	CaseRunner.upload()
	assert_false(CaseRunner.resolve_contradiction("contra_sample_01", "frag_sample_003"))
	assert_false(CaseRunner.unassign_fragment("frag_sample_001"), "uploaded can't be removed")


func test_upload_unlocks_and_delays_event() -> void:
	CaseRunner.assign_fragment("frag_sample_001", UNKNOWN, "movements")
	assert_eq(CaseRunner.pending_upload(), ["frag_sample_001"] as Array[String])
	CaseRunner.upload()
	assert_true(GameState.has_flag("uploaded_frag_sample_001"))
	assert_has(GameState.unlocked_sources, CCTV, "unlocked right away")
	assert_eq(GameState.scheduled_events.get("evt_sample_team_ada"), 2, "scheduled for day 2")
	assert_not_has(GameState.unlocked_sources, ARTICLE, "article comes after the team goes")
	assert_true(CaseRunner.advance_day())
	assert_has(GameState.fired_events, "evt_sample_team_ada")
	assert_has(GameState.unlocked_sources, ARTICLE)
	assert_eq(GameState.public_attention, 15)


func test_wrong_upload_has_consequences() -> void:
	CaseRunner.assign_fragment("frag_sample_003", UNKNOWN, "movements")
	CaseRunner.upload()
	CaseRunner.advance_day()
	assert_true(GameState.has_flag("innocent_arrested"))
	assert_eq(GameState.balance, -10)
	assert_eq(GameState.public_attention, 25)


func test_immediate_event_and_good_ending() -> void:
	CaseRunner.assign_fragment("frag_sample_001", UNKNOWN, "movements")
	CaseRunner.upload()
	CaseRunner.assign_fragment("frag_sample_006", UNKNOWN, "notes")
	CaseRunner.upload()
	assert_has(GameState.fired_events, "evt_sample_glamour_noted", "delay 0 fires at once")
	assert_eq(GameState.balance, 5)
	CaseRunner.advance_day()
	CaseRunner.advance_day()
	assert_eq(GameState.ending, "ending_sample_good")
	assert_false(CaseRunner.advance_day(), "no days after the last one")


func test_media_pressure_when_ignored() -> void:
	CaseRunner.advance_day()
	CaseRunner.advance_day()
	assert_has(GameState.fired_events, "evt_sample_media_pressure")
	assert_eq(GameState.public_attention, 20)
	assert_eq(GameState.ending, "", "no ending without evidence")


func test_signals_are_emitted() -> void:
	var seen: Array[String] = []
	var on_unlock: Callable = func(id: String) -> void: seen.append("unlock:" + id)
	var on_event: Callable = func(id: String) -> void: seen.append("event:" + id)
	EventBus.source_unlocked.connect(on_unlock)
	EventBus.event_fired.connect(on_event)
	CaseRunner.assign_fragment("frag_sample_001", UNKNOWN, "movements")
	CaseRunner.upload()
	CaseRunner.advance_day()
	EventBus.source_unlocked.disconnect(on_unlock)
	EventBus.event_fired.disconnect(on_event)
	assert_has(seen, "unlock:" + CCTV)
	assert_has(seen, "event:evt_sample_team_ada")
