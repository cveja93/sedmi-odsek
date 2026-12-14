# Sedmi odsek (working title) — project guide for Claude

## What this is
A narrative investigation game inspired by the gameplay of "Orwell", with a light strategy layer.
The player is a new analyst in "Sedmi odsek" (Seventh Section), a secret department of the Serbian
security service that officially does not exist. Setting: present-day Belgrade and Novi Sad.

Hidden world: centuries ago a pact was made between two supernatural factions from Serbian folklore:
- **Zduhaći** — "light" guardians, protective but fanatical.
- **Nečisti** — "dark" (vampires, karakondžule, witches), pragmatic, rich, well connected.
Neither side is purely good. The Section's job is to keep the **balance**; if one side grows too strong,
the pact breaks. Foreign services (CIA, SVR/KGB legacy, MI6, Mossad, MSS) have occult departments
of their own and want the Others as weapons.

The player never goes into the field. They read intercepts, extract information and decide what
goes into dossiers. Field agents act ONLY on what the player submits. Consequences are delayed.

Original setting: do not copy names, terms or text from "Night Watch" or "Orwell".
Real public figures never appear; all characters are fictional.

The developer (Marko) is an embedded engineer, comfortable with C/Python, new to Godot,
and NOT a designer. Visual design (mockups, style) comes from Gemini; Claude implements it in Godot
(theme, layout, scaling) and fills any gaps the mockups don't cover.

## Tech
- Godot 4.8 (standard build, binary `~/.local/bin/godot`), GDScript with static typing everywhere
  (`var x: int`, typed returns). Project setting warns on untyped declarations.
- Renderer: GL Compatibility (2D UI game, runs on older Windows PCs). Base resolution 1280x720,
  stretch `canvas_items` + aspect `expand`.
- Developed on Ubuntu. Export targets: Windows + Linux.
- No external addons unless asked. Tests use a tiny built-in runner (no GUT).
- Check for parse/runtime errors after changes: `godot --headless --path . --quit`
  After adding new assets (fonts, images) run `godot --headless --path . --import` first.
- Run tests: `godot --headless --path . -s res://tests/framework/run_tests.gd` (add `-- <name>` to filter files).
  Tests are `tests/test_*.gd` extending `TestCase`; every `test_*` method runs. Exit code 1 on failure.
- Validate case data: `godot --headless --path . -s res://tools/validate_case.gd [-- <case_id>]`.
- `--check-only --script` reports false "Identifier not found" errors for autoloads; use the commands above instead.
- Game text is in Serbian (Latin script) first; keep all strings in data files so translation is possible later.

## Game structure
Two layers:

### 1. Desk (~70% of play) — fake operating system on the analyst's terminal
- **Sources** (each opens as a window): phone call transcripts, SMS/chat logs, social media profiles,
  police reports, CCTV logs (stills + timestamps), news articles, archives (church registers,
  folklore records, old service files), dream reports from Zduhać informants.
- **Fragments**: highlighted pieces of text inside a source. The player drags a fragment into a
  person's **dossier** (fields: name, address, connections, movements, notes, suspected nature).
- **Contradictions**: two fragments that claim opposite things. Only one may be in the dossier;
  the player must choose. The choice sets flags that affect later events.
- **Masking**: some data about the Others is false (glamour). The player exposes it with tests,
  e.g. a person absent from CCTV where a witness places them, a phone active only at night,
  the same person in a church register from 1847.
- **Upload**: the player submits dossier entries to the Section. Submissions trigger story events
  and field actions, sometimes immediately, often later (next day or next case).
- New sources unlock as a result of uploaded fragments (like Orwell).

### 2. City map (~30% of play) — between days/cases
- Map of Belgrade and Novi Sad by municipality, showing anomalies and faction activity.
- Resources: 4–5 field agents, budget, **public attention** (too high → government shuts the Section down).
- **Balance meter**: Zduhaći ↔ Nečisti, range -100..100. Extremes break the pact (game over / bad ending).
- Foreign services offer deals ("give us X, we erase your scandal").
- Map actions are few and simple: assign agent to watch a location, accept/refuse a deal, approve an operation.

### Campaign
Episodic cases, each 1–2 hours, split into in-game days. Branching endings depend on balance,
public attention and key flags.
1. "Krv na Adi" — tutorial case (MVP)
2. "Tunel ispod Tašmajdana"
3. "Gost iz Moskve"
4. "Krtica"
5. "Noć pakta" — finale

## Folder structure
```
res://
  autoload/        # GameState, EventBus, DataDB, CaseRunner, SaveSystem
  core/            # non-autoload logic: Conditions, CaseValidator (pure, static, testable)
  desk/            # terminal OS: window manager, source viewers, dossier, upload
    viewers/       # one scene per source type (chat, call, cctv, article, archive...)
  map/             # city map scene, municipality polygons, map actions
  ui/
    theme/         # desk_theme.tres, fonts, UI textures
    widgets/       # reusable controls (window frame, fragment label, dossier field)
  data/
    cases/<case_id>/   # case.json, sources/*.json, people.json, events.json
    common/            # factions, agents, foreign services
  assets/          # portraits, photos, map art, audio
  tests/           # test_*.gd + framework/ (TestCase base, run_tests.gd)
  tools/           # headless command-line tools (validate_case.gd)
  docs/            # ROADMAP.md, data_format.md, ui/ (Gemini mockups)
```

## Architecture rules
- Logic is separate from UI. `GameState` holds all state as plain data; UI reads it and listens to `EventBus`.
- All content lives in `data/` JSON. No story text, flags or numbers hardcoded in scripts.
- Everything has a string `id` (`"person_marija_k"`, `"src_ada_sms_01"`, `"frag_ada_003"`).
- Story logic is driven by **flags** (`Dictionary[String, Variant]` in `GameState`) and **conditions**.
  Conditions are small JSON expressions evaluated by one function, e.g.
  `{"all": [{"flag": "uploaded_frag_ada_003"}, {"balance_gt": 10}]}`.
- `CaseRunner` advances days, unlocks sources, fires events when conditions match. It is the only
  thing that mutates `GameState` during play (plus `SaveSystem` on load) and emits the `EventBus` signals.
- Autoload scripts have class names for typing and tests: `GameStateData` (GameState), `CaseDB` (DataDB).
  `Conditions.evaluate(expr, state)` takes the state explicitly, so tests can use a fresh `GameStateData`.
- `data/cases/sample/` is a dev case the tests depend on; change it only together with the tests.
- Full data format: `docs/data_format.md`. Keep it updated when the format changes.
- Save/load = serialize `GameState` to JSON. No node references in state.

## Data examples
Source with fragments:
```json
{
  "id": "src_ada_sms_01",
  "type": "chat",
  "title": "SMS: Marija K. ↔ nepoznat broj",
  "unlock": {"flag": "case_started"},
  "messages": [
    {"from": "Marija", "time": "02:14", "text": "Video sam ga na Adi. Bio je bled kao kreč.",
     "fragments": [{"id": "frag_ada_003", "target": "person_unknown_01", "field": "movements",
                    "value": "Ada Ciganlija, 02:00"}]}
  ]
}
```
Contradiction:
```json
{"id": "contra_ada_01", "fragments": ["frag_ada_003", "frag_ada_007"],
 "prompt": "Gde je osumnjičeni bio u 02:00?"}
```
Event:
```json
{"id": "evt_raid_wrong_flat", "when": {"flag": "uploaded_frag_ada_007"}, "delay_days": 1,
 "effects": [{"public_attention": 15}, {"balance": -10}, {"set_flag": "innocent_arrested"}],
 "text": "Tim je upao u stan na Banovom brdu. Pogrešan čovek."}
```

## UI rules
### Design workflow (Gemini designs, Claude implements)
- Visual design (mockups, style references, the "UI bible") is made with Gemini and saved in `docs/ui/`
  (images + `docs/ui/UI_BIBLE.md` with notes). These are the reference for how things should look.
- Claude translates mockups into Godot: `desk_theme.tres`, Container layouts, widgets, shaders, scaling.
- Mockups are reference, not pixel-exact specs: keep Container-based layout and 720p–4K scaling even if
  a mockup implies fixed positions.
- If a mockup conflicts with the rules below (palette, fonts, readability), point it out and ask; don't silently pick.
- If no mockup exists for a screen yet, Claude builds a clean placeholder following these rules,
  so work is never blocked on design.

### Style rules
- The desk looks like an old, slightly outdated government OS: dark grey desktop, beige document windows,
  monospace text, a subtle CRT/scanline overlay (toggleable). Occult hints appear subtly
  (flickering text, strange symbols in corrupted files).
- One global Theme: `ui/theme/desk_theme.tres`. Style everything through it.
- Palette:
  - desktop `#16191e`, window `#232830`, paper `#e8e0cc`, ink `#2b2620`
  - highlight / selectable fragment `#d9a441`, danger / stamp `#b3362b`, verified `#5f8f5a`
  - occult accent (rare, special moments) `#6c4fa3`
- Fonts (free, from Google Fonts, licenses next to the files in `ui/theme/fonts/`): "IBM Plex Mono" (OFL)
  for documents and terminal, "IBM Plex Sans" (OFL, variable) for UI, "Special Elite" (Apache 2.0)
  for stamps and case titles. All cover Serbian Latin (č ć š ž đ).
- Theme type variations in `desk_theme.tres` (use via `theme_type_variation`, don't override per node):
  `Desktop` (Panel), `Taskbar`, `PaperPanel` (PanelContainer), `DocLabel`, `TerminalLabel`,
  `StampLabel`, `TitleLabel` (Label). Add new variations to the theme rather than local overrides.
- Windows: draggable, closable, z-ordered by a simple window manager. Layout inside with Containers only.
- Fragments are visibly highlighted text the player drags onto a dossier field; a valid drop target glows.
- Must work from 1280x720 to 4K.
- Placeholder art (rectangles, text) is fine until real portraits/photos exist in `assets/`.

## MVP (current goal)
Case 1 "Krv na Adi" only, ~1 hour of play:
- Desk with window manager and 4 source types: chat, call transcript, CCTV log, news article.
- Dossier with drag-and-drop fragments for 3–4 people.
- One contradiction, one masking test (CCTV absence).
- Upload → delayed consequences over 3 in-game days.
- Two endings + a **debrief screen** showing the hidden chain of events and what the player missed.
- City map and foreign services come AFTER the MVP proves the desk is fun.

## How to work with me
- One focused task per session. Keep changes small and scoped to the task.
- Don't refactor unrelated code without asking.
- When adding a system, add sample data in `data/` so it can be tested in-game.
- After a change, briefly list which files changed and how to test it in the editor.
- When writing case content, check clue consistency: every true conclusion must be reachable,
  and every false lead must be disprovable from in-game evidence.
- Keep this file updated when architecture or structure changes.

## Status
- [x] Project skeleton + autoloads (Phase 0: autoloads are empty stubs, logic comes in Phase 1)
- [ ] Desk window manager
- [ ] Source viewers (chat, call, cctv, article)
- [ ] Fragments + dossier drag-and-drop
- [ ] Contradictions
- [~] Upload + flags + delayed events (CaseRunner): logic + tests done (Phase 1), UI in Phase 6
- [ ] Case 1 content
- [ ] Debrief screen
- [~] Save/load: SaveSystem + tests done (Phase 1), menu UI in Phase 9
