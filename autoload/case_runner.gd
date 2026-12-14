extends Node
## Runs a case: dossier assignments, uploads, day changes, source unlocks and events.
## The only place (besides SaveSystem) that changes GameState during play.
##
## After every change, _tick() re-checks all conditions until nothing more happens:
##   1. sources whose "unlock" condition is now true get unlocked,
##   2. events whose "when" is now true get scheduled for day + delay_days,
##   3. scheduled events that are due fire and apply their effects.

## Safety net against effects that keep re-triggering each other.
const MAX_TICK_PASSES: int = 32

## Result codes of assign_fragment().
const ASSIGN_OK: String = "ok"
const ASSIGN_UNKNOWN: String = "unknown"         # fragment/person/field doesn't exist
const ASSIGN_WRONG_TARGET: String = "wrong_target" # fragment doesn't belong in that field
const ASSIGN_LOCKED: String = "locked"           # fragment already uploaded, can't move
const ASSIGN_CONFLICT: String = "conflict"       # contradicts a fragment already in a dossier


## Loads a case and resets the game state to its start. Returns false if the case failed to load.
func start_case(case_id: String) -> bool:
	if not DataDB.load_case(case_id):
		push_error("Can't start case '%s': %s" % [case_id, DataDB.load_errors])
		return false
	GameState.reset()
	GameState.case_id = case_id
	GameState.day = 1
	var start: Dictionary = DataDB.case_info.get("start", {})
	GameState.balance = int(start.get("balance", 0))
	GameState.public_attention = int(start.get("public_attention", 0))
	for flag_name: Variant in start.get("flags", []):
		GameState.set_flag(str(flag_name))
	EventBus.case_started.emit(case_id)
	EventBus.stats_changed.emit(GameState.balance, GameState.public_attention)
	_tick()
	return true


func is_last_day() -> bool:
	return GameState.day >= int(DataDB.case_info.get("days", 1))


## Moves to the next day and fires events that became due. Returns false on the last day.
func advance_day() -> bool:
	if is_last_day() or not GameState.ending.is_empty():
		return false
	GameState.day += 1
	EventBus.day_advanced.emit(GameState.day)
	_tick()
	return true


# --- dossier -------------------------------------------------------------------

## Checks whether a fragment may go into this person's field (ignores contradictions).
func check_target(fragment_id: String, person_id: String, field_id: String) -> String:
	var fragment: Dictionary = DataDB.get_fragment(fragment_id)
	if fragment.is_empty() or DataDB.get_person(person_id).is_empty() or not DataDB.has_field(field_id):
		return ASSIGN_UNKNOWN
	if fragment.get("target") != person_id or fragment.get("field") != field_id:
		return ASSIGN_WRONG_TARGET
	if GameState.uploaded.has(fragment_id):
		return ASSIGN_LOCKED
	return ASSIGN_OK


## Contradictions that block this fragment: ids of contradictions where another
## member fragment is already in a dossier.
func blocking_contradictions(fragment_id: String) -> Array[String]:
	var result: Array[String] = []
	for contradiction_id: String in DataDB.contradictions_for(fragment_id):
		var members: Array = DataDB.get_contradiction(contradiction_id).get("fragments", [])
		for other: Variant in members:
			if other != fragment_id and GameState.is_fragment_assigned(str(other)):
				result.append(contradiction_id)
				break
	return result


## Puts a fragment into a dossier field. Returns one of the ASSIGN_* codes.
## On ASSIGN_CONFLICT nothing changes: the UI should ask the player to choose
## (see blocking_contradictions() and resolve_contradiction()).
func assign_fragment(fragment_id: String, person_id: String, field_id: String) -> String:
	var result: String = check_target(fragment_id, person_id, field_id)
	if result != ASSIGN_OK:
		return result
	if not blocking_contradictions(fragment_id).is_empty():
		return ASSIGN_CONFLICT
	GameState.remove_from_dossier(fragment_id)
	GameState.add_to_dossier(person_id, field_id, fragment_id)
	EventBus.fragment_assigned.emit(fragment_id, person_id, field_id)
	return ASSIGN_OK


## Takes a fragment out of the dossier. Uploaded fragments can't be removed.
func unassign_fragment(fragment_id: String) -> bool:
	if GameState.uploaded.has(fragment_id) or not GameState.is_fragment_assigned(fragment_id):
		return false
	GameState.remove_from_dossier(fragment_id)
	EventBus.fragment_unassigned.emit(fragment_id)
	return true


## The player picked one side of a contradiction: the chosen fragment goes into its
## dossier field, the other members are removed, and flag "<contradiction_id>" is set
## to the chosen fragment id (use {"flag_eq": [...]} in conditions).
## Fails if a competing fragment was already uploaded (that choice is final).
func resolve_contradiction(contradiction_id: String, chosen_fragment_id: String) -> bool:
	var members: Array = DataDB.get_contradiction(contradiction_id).get("fragments", [])
	if not members.has(chosen_fragment_id):
		return false
	for other: Variant in members:
		if other != chosen_fragment_id and GameState.uploaded.has(str(other)):
			return false
	var fragment: Dictionary = DataDB.get_fragment(chosen_fragment_id)
	var target: String = str(fragment.get("target", ""))
	var field: String = str(fragment.get("field", ""))
	if check_target(chosen_fragment_id, target, field) != ASSIGN_OK:
		return false
	for other: Variant in members:
		if other != chosen_fragment_id:
			unassign_fragment(str(other))
	GameState.remove_from_dossier(chosen_fragment_id)
	GameState.add_to_dossier(target, field, chosen_fragment_id)
	EventBus.fragment_assigned.emit(chosen_fragment_id, target, field)
	_set_flag(contradiction_id, chosen_fragment_id)
	EventBus.contradiction_resolved.emit(contradiction_id, chosen_fragment_id)
	return true


# --- upload --------------------------------------------------------------------

## Fragments that are in a dossier but not uploaded yet, in data order.
func pending_upload() -> Array[String]:
	var result: Array[String] = []
	for fragment_id: String in DataDB.fragment_order:
		if GameState.is_fragment_assigned(fragment_id) and not GameState.uploaded.has(fragment_id):
			result.append(fragment_id)
	return result


## Sends dossier entries to the Section. Sets flag "uploaded_<fragment_id>" for each.
## With no argument, uploads everything pending.
func upload(fragment_ids: Array[String] = []) -> Array[String]:
	var to_upload: Array[String] = pending_upload() if fragment_ids.is_empty() else fragment_ids
	var done: Array[String] = []
	for fragment_id: String in to_upload:
		if GameState.uploaded.has(fragment_id) or not GameState.is_fragment_assigned(fragment_id):
			continue
		GameState.uploaded.append(fragment_id)
		_set_flag("uploaded_" + fragment_id, true)
		done.append(fragment_id)
	if not done.is_empty():
		EventBus.fragments_uploaded.emit(done)
		_tick()
	return done


# --- events --------------------------------------------------------------------

func _tick() -> void:
	for _pass: int in MAX_TICK_PASSES:
		var changed: bool = false
		for source_id: String in DataDB.source_order:
			if not GameState.unlocked_sources.has(source_id):
				var unlock: Variant = DataDB.get_source(source_id).get("unlock", {})
				if Conditions.evaluate(unlock, GameState):
					_unlock_source(source_id)
					changed = true
		for event: Dictionary in DataDB.events:
			var event_id: String = str(event["id"])
			if GameState.scheduled_events.has(event_id) or GameState.fired_events.has(event_id):
				continue
			if Conditions.evaluate(event.get("when", {}), GameState):
				GameState.scheduled_events[event_id] = GameState.day + int(event.get("delay_days", 0))
				changed = true
		for event: Dictionary in DataDB.events:
			var event_id: String = str(event["id"])
			if GameState.scheduled_events.has(event_id) and int(GameState.scheduled_events[event_id]) <= GameState.day:
				_fire_event(event)
				changed = true
		if not changed:
			return
	push_error("CaseRunner: events still triggering after %d passes, check events.json for loops" % MAX_TICK_PASSES)


func _fire_event(event: Dictionary) -> void:
	var event_id: String = str(event["id"])
	GameState.scheduled_events.erase(event_id)
	GameState.fired_events[event_id] = GameState.day
	apply_effects(event.get("effects", []))
	EventBus.event_fired.emit(event_id)


## Applies a list of effects. Each effect is a dict; several keys in one dict all apply.
##   {"balance": n} {"public_attention": n}   add n (clamped to limits in rules.json)
##   {"set_flag": "name"} or {"set_flag": {"name": "x", "value": v}}
##   {"clear_flag": "name"}
##   {"unlock_source": "src_id"}
##   {"end_case": "ending_id"}
func apply_effects(effects: Array) -> void:
	var stats_changed: bool = false
	for effect: Variant in effects:
		var dict: Dictionary = effect
		for key: String in dict:
			var value: Variant = dict[key]
			match key:
				"balance":
					GameState.balance = clampi(GameState.balance + int(value),
						int(DataDB.rule("balance_min", -100)), int(DataDB.rule("balance_max", 100)))
					stats_changed = true
				"public_attention":
					GameState.public_attention = clampi(GameState.public_attention + int(value),
						int(DataDB.rule("attention_min", 0)), int(DataDB.rule("attention_max", 100)))
					stats_changed = true
				"set_flag":
					if value is Dictionary:
						_set_flag(str((value as Dictionary).get("name")), (value as Dictionary).get("value", true))
					else:
						_set_flag(str(value), true)
				"clear_flag":
					GameState.clear_flag(str(value))
					EventBus.flag_changed.emit(str(value), null)
				"unlock_source":
					if not GameState.unlocked_sources.has(str(value)):
						_unlock_source(str(value))
				"end_case":
					GameState.ending = str(value)
					EventBus.case_ended.emit(GameState.ending)
				_:
					push_error("Unknown effect '%s'" % key)
	if stats_changed:
		EventBus.stats_changed.emit(GameState.balance, GameState.public_attention)


func _unlock_source(source_id: String) -> void:
	GameState.unlocked_sources.append(source_id)
	EventBus.source_unlocked.emit(source_id)


func _set_flag(flag_name: String, value: Variant) -> void:
	GameState.set_flag(flag_name, value)
	EventBus.flag_changed.emit(flag_name, value)
