# Roadmap — Sedmi odsek

Every phase ends with something you can **run and check**. One phase = one or more focused sessions
(one task per session, see CLAUDE.md). Don't start a phase until the previous one has passed its "Done when" check.

---

## Phase 0 — Setup ✅
- Install Godot 4 (standard build, not .NET), git repo, `.gitignore`.
- `project.godot`, folder structure from CLAUDE.md, empty autoloads registered.
- Fonts (IBM Plex Mono/Sans, Special Elite) in `ui/theme/fonts/`, basic `desk_theme.tres`.
- Window: 1280x720 base, stretch mode `canvas_items`, aspect `expand`.

**Done when:** `godot --headless --path . --quit` gives no errors and F5 opens an empty dark desktop.

## Phase 1 — Core logic, no UI ✅
Most of the "engine" is plain data and logic, so it can be tested without any UI.
- `GameState`: flags, day, balance, public attention, dossiers, uploaded fragments → `to_dict()/from_dict()`.
- `EventBus`: signals (`fragment_assigned`, `uploaded`, `day_advanced`, `source_unlocked`, ...).
- `DataDB`: loads `data/common` + `data/cases/<id>/*.json`, checks ids.
- `Conditions.eval(expr) -> bool`: `all/any/not/flag/balance_gt/day_gte/...`.
- `CaseRunner`: unlock sources, event queue with `delay_days`, effects.
- `SaveSystem`: GameState ↔ JSON file.
- Built-in test runner (no GUT) + tests for conditions, events, save/load and data.
- **Case data validator** (`tools/validate_case.py` or GDScript): broken ids, fragments with no target,
  contradictions pointing at missing fragments, events that can never fire.

**Done when:** a test "plays" a mini case in code: upload → advance day → event fired → flag set.

## Phase 1b — Case 1 on paper (can run in parallel with 1–2)
Systems should serve the case, so design the case before building too much UI.
- Story bible for "Krv na Adi": what actually happened (the hidden chain), 3–4 people, timeline.
- **Clue graph**: every true conclusion → which fragments prove it; every false lead → what disproves it.
- Contradiction + masking test (CCTV absence) designed precisely.
- 3 days: what unlocks when, which uploads trigger what. Two endings.

**Done when:** `docs/case1_design.md` exists and the clue graph has no holes.

## Phase 2 — Desk: desktop + window manager
- Desktop, icons/list of sources, taskbar with day and clock.
- `WindowFrame` widget: drag, close, focus → z-order, clamped to screen.
- Theme: dark desktop, beige "paper" windows, the palette from CLAUDE.md.
- **Debug panel** (F12): flags, day, balance, attention, "advance day", "unlock everything". Saves hours of testing.

**Done when:** several windows can be opened, dragged, closed and overlapped correctly; works at 720p and 4K.

## Phase 3 — Source viewers
In order: `chat` → `call` (transcript) → `article` → `cctv` (stills + timestamps, placeholder rectangles).
- Every viewer reads JSON only, and fragments are highlighted (`#d9a441`).
- Sources unlock through `CaseRunner` (a "new source" notification).

**Done when:** all 4 types open from sample data.

## Phase 4 — Fragments + dossier
- Dossier window: list of people, fields (name, address, connections, movements, notes, nature).
- Drag & drop a fragment → field; a valid target glows, an invalid one rejects.
- Fragment already used → visually marked.

**Done when:** a fragment can be dragged from the chat into the correct field of the correct person; state is in GameState.

## Phase 5 — Contradictions + masking
- Contradiction: dropping a fragment that conflicts with an existing one → choice dialog with the `prompt`.
- Masking test: comparing CCTV and a witness statement → "glamour" exposed, new fragment / flag.
- Occult hint (`#6c4fa3`, flicker) the first time.

**Done when:** both mechanics work on sample data and set flags.

## Phase 6 — Upload + days
- "Upload" button: confirmation, stamp (Special Elite, `#b3362b`), flags `uploaded_<frag>`.
- End of day → report screen (what the field team did) → next day.
- Delayed consequences visible through new sources/news.

**Done when:** the 3-day sample cycle runs from start to finish.

## Phase 7 — Case 1 content
- Enter all the content from Phase 1b into JSON. Run the validator.
- Playtest it yourself, fix the clues.

**Done when:** the case can be played from start to both endings without the debug panel.

## Phase 8 — Endings + debrief
- Two endings based on flags/balance.
- Debrief: the hidden chain of events, what you found / what you missed, which wrong decision led where.

## Phase 9 — Polish + export (end of MVP)
- CRT/scanline shader (toggleable), sound (keyboard, notifications, ambience).
- Settings (CRT, volume, fullscreen), save/load from the menu, main menu.
- Export Windows + Linux. Export presets must include `*.json` (non-resource files) or data won't load.

**MVP gate:** give the game to 2–3 people. Is the desk fun? If not, fix the desk before adding the map.

---

## After the MVP
10. City map (municipalities, agents, budget, attention, balance meter).
11. Foreign services and deals.
12. Cases 2–5 (with the validator, each case is mostly content work).
13. Localization (English), more art/portraits.

## Notes on working with AI
- **A clean session for each task** (the main lesson from the reference video): one phase or sub-step = one session.
- **UI bible** (counterpart of the video's "color bible"): one document/mockup of the visual style
  (palette, fonts, window, fragment, stamp, desktop). If mockups come from another tool (e.g. Gemini),
  save them to `docs/ui/` and implement them through `desk_theme.tres`.
- Debug/control panel early (like the video's lighting control panel): testing narrative state
  without a panel is slow.
