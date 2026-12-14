extends Node
## Global signal hub. UI and systems talk through these signals instead of
## holding references to each other. Only CaseRunner and SaveSystem emit them.

signal case_started(case_id: String)
signal day_advanced(day: int)
signal source_unlocked(source_id: String)
signal fragment_assigned(fragment_id: String, person_id: String, field_id: String)
signal fragment_unassigned(fragment_id: String)
signal fragments_uploaded(fragment_ids: Array[String])
signal contradiction_resolved(contradiction_id: String, chosen_fragment_id: String)
signal event_fired(event_id: String)
signal flag_changed(flag_name: String, value: Variant)
signal stats_changed(balance: int, public_attention: int)
signal case_ended(ending_id: String)
## Emitted after a save is loaded, so the UI can rebuild itself from GameState.
signal state_loaded()
