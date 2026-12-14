# Data format

All game content is JSON under `res://data/`. Every item has a string `id` that is unique within the case.
Working example: `data/cases/sample/` (a small dev case with every feature; tests depend on it).

Check a case after every edit:
```
godot --headless --path . -s res://tools/validate_case.gd -- <case_id>
```

## data/common/
- `rules.json`: limits (`balance_min/max`, `attention_min/max`) and allowed `source_types`.
- `dossier_fields.json`: ordered dossier fields `[{"id": "movements", "label": "Kretanje"}, ...]`.

## data/cases/<case_id>/
| File | Contents |
|---|---|
| `case.json` | `id` (= folder name), `title`, `description`, `days`, `start`, `contradictions` |
| `people.json` | `[{"id", "display_name"}]` |
| `sources/*.json` | one source per file, loaded in file-name order (prefix with `01_`, `02_` ...) |
| `events.json` | ordered list of events (order = firing order on the same day) |

### case.json
```json
{"id": "sample", "title": "Probni slučaj", "days": 3,
 "start": {"balance": 0, "public_attention": 10, "flags": ["case_started"]},
 "contradictions": [{"id": "contra_sample_01", "fragments": ["frag_a", "frag_b"],
                     "prompt": "Gde je nepoznati bio oko 02:00?"}]}
```

### Sources
Common keys: `id`, `type`, `title`, `unlock` (condition; missing = open from the start).
Type-specific layout (the viewers in Phase 3 read these):

| type | keys | line item |
|---|---|---|
| `chat` | `participants`, `date`, `messages` | `{"from", "time", "text", "fragments"}` |
| `call` | `caller`, `callee`, `date`, `duration`, `lines` | `{"speaker", "text", "fragments"}` |
| `cctv` | `camera`, `location`, `date`, `entries` | `{"time", "image", "text", "fragments"}` |
| `article` | `outlet`, `date`, `headline`, `paragraphs` | `{"text", "fragments"}` |

### Fragments
Live inside any line item's `fragments` array:
```json
{"id": "frag_sample_001", "text": "Videla sam ga na Adi",
 "target": "person_sample_unknown", "field": "movements", "value": "Ada Ciganlija, oko 02:00"}
```
- `text`: the exact words highlighted in that line (validator checks they exist).
- `target` + `field`: the only dossier slot this fragment fits.
- `value`: what is written into the dossier.

Uploading sets flag `uploaded_<fragment_id>` (and the `uploaded` condition becomes true).
Resolving a contradiction sets flag `<contradiction_id>` = chosen fragment id.

### Conditions (`unlock`, `when`)
```
{}                                  always true
{"all": [...]} {"any": [...]} {"not": {...}}
{"flag": "name"}                    flag set and truthy
{"flag_eq": ["name", value]}
{"uploaded": "frag_id"}  {"source_unlocked": "src_id"}  {"event_fired": "evt_id"}
{"balance_gt": n} {"balance_lt": n} {"attention_gt": n} {"attention_lt": n}
{"day_gte": n} {"day_lte": n}
```
Several keys in one dict = all must hold. The validator reports any flag that nothing ever sets.

### Events
```json
{"id": "evt_sample_team_ada", "when": {"uploaded": "frag_sample_001"}, "delay_days": 1,
 "effects": [{"set_flag": "ada_searched"}, {"public_attention": 5}],
 "text": "Terenski tim je obišao obalu..."}
```
- When `when` becomes true the event is scheduled for `current day + delay_days`; `0` fires immediately.
- Each event fires once.
- Effects: `{"balance": n}`, `{"public_attention": n}` (deltas, clamped), `{"set_flag": "x"}` or
  `{"set_flag": {"name": "x", "value": v}}`, `{"clear_flag": "x"}`, `{"unlock_source": "src_id"}`,
  `{"end_case": "ending_id"}`.
- `text` is the field report shown to the player.
