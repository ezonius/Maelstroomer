# Maelstroomer — development notes

Working notes for this mod. The commit history is the changelog; this file holds findings and
verification status.

## What it does

Adds a custom `Maelstrom` difficulty page after Auric on the mission board. That page shows all
available Auric Maelstrom missions fetched from OtwakO plus matching live-board entries, ordered by
configurable per-combination difficulty (default puts Monstrous and Scab Enemies Only combinations
first, newest first on ties). The page's Quickplay tile is replaced by a probe loop that queues for
enabled mission ids in that difficulty order and cancels after `probe_timeout` seconds unless a live
game matches quickly.

When MissionGrid is enabled, the hardest mission is highlighted in MissionGrid's `mg_maelstrom`
slot and the remaining missions use its `small` grid slots. On non-Maelstrom pages,
`_restore_maelstrom_positions` returns shared maelstrom widgets to `mg_maelstrom` (MissionGrid)
or their `content.slot.position`, so the Auric page's maelstrom does not keep the custom
Maelstrom-page offset. Without MissionGrid, the existing
row-position/scaling/label settings are used. Settings now live in one `Maelstrom` tab (replacing
the old Monstrous/Scab tabs); old `scab_*` saved values are left unused.

## New direction notes (Maelstrom page / active probe)

- Page injection: `_ensure_maelstrom_page` appends a page named `maelstrom` after `auric` on
  `MissionBoardViewLogic._page_settings`, with filter `challenge=5`, `resistance=5`,
  `category_whitelist={"maelstrom"}`, and `qp` settings so the vanilla quickplay tile is created.
  `_on_missions_data_fetch_success` restores a saved Maelstrom page index after the vanilla page
  rebuild resets page indices.
- The Maelstrom page's filtered list is rebuilt from all active fetched/live-board Auric Maelstrom
  missions; old difficulty pages keep their normal mission lists. Fetched missions are still added
  to `logic._mission_data` so click/selection (`get_mission_data_by_id`) works.
- Quickplay replacement: the Maelstrom page keeps the `qp_mission_widget` tile (header/subheader
  customized to `Join Any Active Maelstrom`) and `_callback_start_selected_mission` is hooked to
  start the probe loop instead of vanilla quickplay. Other difficulty pages retain vanilla
  quickplay text/callback; `_open_current_page` updates the tile text when switching pages.
- Combination settings: the 19 `flash_mission_01`..`19` / `high_flash_mission_01`..`19` combinations
  are mapped by trailing number to their in-game identifiers (for example `I-II`, `I-E`, `I-II-V-E-G`).
  `Maelstrom Difficulty` tab has one 1..19 dropdown per combination (`difficulty_combo_01`..`19`;
  DMF stores the dropdown option id zero-based, so main adds 1 to get the 1..19 rank). Defaults put
  Monstrous/Scab combinations first: ranks 1..7 are `I-II-V-E-G`, `A-I-II`, `J-I-II-IV`,
  `J-I-II-VI`, `I-II`, `C-I-VI`, `B-VIII-V-F`. `Mission Matchmaking` tab has `probe_combo_01`..`19`
  checkboxes (default all on); unchecked combinations remain visible on the board but are skipped
  by the probe. Both settings lists are ordered by the combination's current difficulty rank when
  mod data is initialized (default order is rank 1..19). Tooltips show the terse modifier list.
- Probe loop: candidates are sorted by configured combination difficulty (1 highest first) then
  newest start first. Each
  candidate is queued with `wanted_mission_selected(id, false, region)`. A match completed before
  `probe_timeout` (default 7 s, max 15 s) is accepted as a live/joinable game and the probe stops; if still
  `WAITING` at timeout, `cancel_matchmaking()` is called, the loop waits for party state `none`,
  then tries the next id. If the match completes after timeout or a new session is detected while
  aborting, `leave_party()` is called to abort before boot. When all ids fail, a notification is
  shown and no mission is started. Abort notifications from `_mission_matchmaking_aborted` are
  suppressed while the probe is active.
- Live timing basis for the probe (2026-12-26): fast match was ~2.28 s; a newly allocated session
  completed at ~30.8 s. `game_session.can_be_hot_joined=false` appeared in both cases, so timing is
  the discriminator, not that field. `party_game_state().status == "GAME_SESSION_IN_PROGRESS"`
  before the timeout is treated as matching an existing game / another player; a new solo session
  is assumed to take ~30+ s, well beyond the default 7 s (max 15 s) timeout, leaving time for
  players queueing for the same Maelstrom mission to match each other. The timeout is checked before
  accepting that status, so a session that appears at or after the deadline is aborted with
  `leave_party()`. There is no explicit player-count check.
- `private_session` cannot be forced while solo: live dt-cli queue via
  `wanted_mission_selected(auric_maelstrom_id, true, "eu")` from the hub produced vote params with
  `private_session=true`, but the backend still matched the player into a public game. Private
  sessions need a strike team of at least 2. The regular-queue fallback therefore uses
  `private_match=false` and relies on normal public matchmaking (which becomes a solo run only when
  nobody else is queueing for that mission).
- Not yet live-verified after the rewrite: page rendering/difficulty selector, MissionGrid slot
  placement, probe cancel loop, and old-page quickplay text restoration. Lua syntax passes `luac
  -p`; launch fresh (do not reload while the mission board is open).

## Data source and selection

- Mission source: `https://darktide-mission.otwako.dev/raw_missions` (the OtwakO darktide-mission
  backend). Its `mission_fetcher.py` polls Fatshark `/mission-board` and keeps entries for
  `11400 * 1000` ms (190 minutes) from `start`, deduplicating and pruning expired entries.
- The game's own board refresh only keeps each mission for its short rotation expiry (in the live
  test, `expiry - start` was 30 minutes). The backend `/mission-board/{id}` endpoint still returns
  the mission after rotation, which is why queueing by mission id works for the 190 minute window
  (same mechanism as ManyMoreTry).
- Auric is read from `DangerSettings.danger_levels` (`name == "auric"`; currently challenge 5,
  resistance 5) rather than hardcoding the numbers.
- Modifiers are detected from the game's `CircumstanceTemplates[code].mutators`, not from
  OtwakO's display strings:
  - Monstrous: `mutator_monster_specials` (current codes `flash_mission_{01,05,10,18}` and
    their `high_` variants).
  - Scab Enemies Only: `mutator_only_traitor_guard_faction` (e.g. `flash_mission_10` and
    `high_flash_mission_10`).
- A circumstance can carry both mutators (flash_mission_10 does), so a mission can be a candidate
  for both profiles. Mission data is deduplicated by id, so the board only gets one tile for it;
  the later profile in `PROFILES` (Scab) wins the tile position if both profiles move the same id.
- "Latest" is the highest `start` that has already started and satisfies
  `now < start + 190 * 60 * 1000`, has a locally known map template, and is an Auric mission with
  that profile's modifier. `mission_count` (default 1, range 1-2) selects the newest N per profile.

## Fetching from Lua

- The global `Http` table only exposes `get_uri` and `url_encode`; there is no HTTP GET.
- `Mods.lua.os.execute` is available. The mod launches a detached `curl.exe` via
  `start "" /b curl.exe ... -o "<TEMP>/Maelstroomer_missions.json"` and polls that file from
  `mod.update`, parsing with global `cjson.decode`. Polling only deletes the file after a successful
  parse so a half-written download can be retried. 25 s timeout. Cache validity is based on the
  cached missions' start times and short vanilla expiry: the cache stays valid while the live
  board's Auric Maelstrom mission is already cached, or is the immediate next rotation
  (`live_start <= cached_newest_end + 60 s`). The live mission is merged into the cache, so board
  observations just shy of 60 minutes apart can still be valid. A fetch is triggered only on the
  first mission-board sync with no cached rows, when the live mission starts after the cached
  newest mission's rotation end plus tolerance, or when the cached rotation has ended without a
  live mission. Failures retry after 5 minutes.
- Fetch cache: `%APPDATA%/Fatshark/Darktide/Maelstroomer_missions.db` on Windows, or
  `$XDG_DATA_HOME/Fatshark/Darktide/Maelstroomer_missions.db` /
  `$HOME/.local/share/Fatshark/Darktide/Maelstroomer_missions.db` on Linux, falling back to the
  temp directory (SQLite via `sqlite3`). It stores one row per mission in `missions` (`id`, `start`, `expiry`, JSON `payload`,
  `updated_at_ms`) and metadata in `meta` (fetch time, last board observation time, current
  vanilla Auric Maelstrom mission id and server expiry). On a valid board sync, the live vanilla
  mission is upserted as a row, the cached vanilla metadata/last-seen time is refreshed, and no
  OtwakO request is made. Rows are kept until `start + 190 min`; expired rows are deleted on
  writes. Old `cache` rows from the single-blob format are imported when the `missions` table is
  empty.
- Background board polling (toggle `background_board_polling`, default on): calls
  `Managers.data_service.mission_board:fetch(nil, 1)` directly from `mod.update`, reusing the same
  `_process_board_missions` path as the Mission Board view hook. It is not tied to a view, so it
  runs in menus and matches while the game is running. The next poll is scheduled from the
  response's `refreshAt` (server ms) plus 3 s slack, with a 30 s minimum retry; fetch failure/timeout
  retries after 60 s, and the toggle is checked every frame. Verified `mission_board:fetch` returns
  formatted missions from the main menu via dt-cli; in-mission execution has not yet been
  live-verified.
- Do not use blocking `io.popen`/synchronous curl on the main Lua thread; detached `start` returns
  immediately (measured 0.0000 game-time seconds).

## Mission board injection

- Hook `MissionBoardViewLogic.refresh_filtered_missions` (registered around vanilla). Before the
  hook installs, the class may not exist yet; DMF defers the `MissionBoardViewLogic` hook.
- A fetched mission is converted to the board mission shape (formatted `*_game_time` fields,
  `flags.happening_mission`, `campaign`) and appended to `logic._mission_data`. It is also inserted
  directly into `logic._filtered_missions` when the current page's `challenge`/`resistance` and
  category whitelist match, bypassing unlock-data checks for maelstrom maps.
- Live vanilla board mission objects are left untouched so the vanilla Auric page keeps their
  original ~30-minute timer. For the Maelstrom page, a shallow clone is extended to `start + 190 min`
  and used in that page's `filtered_missions`; historical missions missing from the live board are
  injected with the 190-minute expiry and excluded from every non-Maelstrom page.
- Selection and queueing need no custom path: the tile's normal callback selects the id from
  `_mission_data`, and starting goes through `wanted_mission_selected`. Verified live on the Auric
  page: mission unlocked, `selectable = true`, tile widget present.
- Fallback when the external list is unavailable: scan the current `_mission_data` for an Auric
  Monstrous mission so the status line and expiry extension still work for a mission already on the
  board.
- Candidate selection compares the fetched list with `logic._mission_data` and picks whichever
  matching mission has the later `start`. The OtwakO list can lag the live board by up to its poll
  interval; without this comparison the older extended tile stayed on top of the newly rotated-in
  Maelstrom mission.
- Displayed candidate tiles are positioned per profile from the mod options
  (`Maelstroomer_data.lua`): `mission_count` (default 1, range 1-2), `mission_spacing` (default
  40, range 0-300), `mission_x`/`mission_y` (defaults `950, 450`). The Scab tab uses the same
  widgets with `scab_`-prefixed setting ids (`scab_mission_count`, etc.) so saved Monstrous values
  are preserved. Tiles are laid out at the same y, stepping by tile width (72 px measured live)
  plus spacing. `mission_grow_left` (checkbox, default `true`) controls direction: when enabled the
  first tile stays at `base_x` and later tiles step left (`base_x - step`); disabled grows right
  (`base_x + step`). With 2 missions and default spacing the second tile is 112 px from the first.
- Each profile also shows a small text label just above its first owned mission (`Monstrous` or
  `Scab Only`). The label is a runtime text widget appended to `MissionBoardView._widgets` on the
  `mission_area` scenegraph node. Its position is relative to the first mission position via
  `label_offset_x` (default 0) and `label_offset_y` (default -20, negative is above), and
  `label_scale` (default 1) scales the font size while keeping the label's bottom edge fixed so it
  grows upward. The label is only visible when that profile actually owns a displayed mission
  widget.
- `mission_scale` (default 1, range 0.5-2) scales the mission tiles. Mission tile blueprints read
  `MissionBoardViewSettings.mission_widgets_size_multipliers[category]`, so the `_widget_from_blueprint`
  hook temporarily sets the `maelstrom` multiplier to the owning profile's scale while the tile is
  created, then restores it. The returned widget's `content.size` is also multiplied so the tile
  stays top-left anchored at `mission_x/mission_y` rather than scaling around the vanilla slot
  centre. Row spacing uses the scaled `content.size[1]`. Changing the scale live replaces the
  profile's existing tiles through `view:_replace_mission_widget`.
- All candidate tiles are positioned, including a native current-board Maelstrom tile; otherwise
  the latest-2 line would split between the mod's position and the board's default maelstrom slot.
  The board normally places every maelstrom-category mission in one shared slot (`950, 250` with
  MissionGrid's default `maelstrom 95/25`).

## Settings tabs

- DMF options treat top-level groups (`depth == 0` with focusable descendants) as tab candidates.
  `Maelstroomer_data.lua` therefore has two top-level groups, `Monstrous` and `Scab Enemies Only`,
  each containing the same widgets (count, spacing, mission scale, grow-left checkbox, x, y,
  label X/Y offsets, label scale). Setting ids for the Scab tab are prefixed `scab_`. Defaults match
  the current tuned configuration: both tabs use count 2, spacing 115, scale 1, grow-left true,
  label offsets 15/-80 and label scale 2; Monstrous sits at x 1000/y 350 and Scab at x 1000/y 570.
- The old status line widget and its `show_status`/`status_x`/`status_y` settings were removed.
- Mission Board input legend action `maelstroomer_open_settings` is added to the `View` input alias
  table at mod load for the clickable legend entry, but marked `bindable = false` and
  `hide_in_keybindings_menu = true` so it does not appear in the game's Interface keybinds. The
  user-facing bind lives in the mod's own DMF settings instead (`open_settings_keybind`,
  `type = "keybind"`, `function_call` -> `mod.open_settings_from_keybind`).

## DMF traps found

- DMF lifecycle events are called without `self`: `mod.update = function (dt)`,
  `mod.on_enabled = function (initial_call)`, `mod.on_unload = function (exit_game)`. Using
  `function (self, dt)` makes `self` the dt number and throws inside `mod:is_enabled()`.
- `DMF.request_mod_reload()` picks up a newly junctioned mod folder and reloads it; `dt-cli` pipe
  may be briefly unavailable for a few seconds during the reload.
- Crash seen when reloading mods while the mission board was open:
  `mission_board_view.lua:482: attempt to index a nil value` in vanilla `_release_slot`, called
  from `_remove_mission_widget` after a mission exit animation completed. Cause: MissionGrid hooks
  `_claim_slot` to return its `mg_maelstrom` slot (which has no `group`/`index`) and hooks
  `_release_slot` to guard it, but DMF's reload unloads all mod hooks for a window; any Maelstrom
  tile whose exit animation finishes in that window hits unguarded vanilla `_release_slot`. Our
  `on_unload` was also removing injected tiles / starting exit animations at that moment, so it was
  removed, but reload-on-open-board still crashed once without it (likely a board refresh/rotation
  exit during the hook gap). Treat reloading on an open mission board as unsafe with MissionGrid:
  iterate on the main script by launching fresh.
- Selection must also require `mission.category == "maelstrom"`. Story missions can carry
  `mutator_only_traitor_guard_faction` as a campaign faction mutator, which made the Scab profile
  pick a story mission and inject it onto the Auric page. The modifier detection alone is not
  enough; the Maelstrom category filter removes campaign/story entries.
- The pure helper module `maelstroomer.lua` registers no hooks and can be hot reloaded with
  `tools\dt-reload-module.ps1`; the main script registers the hook and needs a full mod reload.

## Verification status

Verified live via dt-cli on the open mission board:
- Mod loads cleanly with no errors after DMF reload.
- Status text reports `Maelstroomer: Dark Communion - Auric Monstrous, started 23 min ago`.
- After deleting the mission from `logic._mission_data` and clearing it from `_filtered_missions`,
  calling `refresh_filtered_missions()` re-injected it from the fetched candidate, restored the
  tile widget, and kept it on the Auric page with `locked = false`, `selectable = true`;
  `expiry_game_time` had ~10000 s remaining (~2.8 h from start).
- Injected tile at default settings lands at offset `950, 450`; changing `mission_x`/`mission_y` to
  `800`/`520` moved the live widget to `800, 520` on the next update, and resetting the values
  moved it back. Defaults were restored after the test.
- With `mission_count = 2`, the two live Monstrous tiles (`b38435bc` and `bd969912`) appeared at
  `950, 450` and `1022, 450` respectively; setting the option back to 1 removed the second tile
  and left one tile at `950, 450`.
- `Managers.data_service.mission_board:fetch_mission(<monstrous id>)` returned live mission data.
- Not yet verified in game: actually pressing Play to queue the injected tile after rotation, and
  the "none available" UI state with a real empty mission list.
- Status position/visibility settings, `mission_spacing`, and the Scab profile/options-tab
  refactor were added when the live game was not available; Lua syntax was checked with `luac -p`
  and the pure selection module was tested with `lua`. Those parts have not been exercised live.
  The multi-tile layout itself was verified at spacing 0 (two tiles at `950, 450` and
  `1022, 450`) before the spacing option was added.
- Fresh-launch verified after the crash fix: no errors; `status` widget is gone; DMF options data
  has two depth-0 groups titled `Monstrous` and `Scab Enemies Only` with identical numeric
  sub-widgets. The current live board had `a09e50a8` (`high_flash_mission_10`, both Monstrous and
  Scab) and `b38435bc` (`high_flash_mission_05`, Monstrous only); no story mission was injected.
- Live setting changes without reload: setting `scab_mission_count=2`, `x=700`, `y=650`,
  `spacing=60` moved `a09e50a8` to `700,650`; restoring defaults moved it back to `950,450`.
- Shared-mission alignment: `a09e50a8` is in both profiles, so the later profile (Scab) owns its
  tile. The Monstrous profile must skip non-owned candidates when assigning row slots, otherwise
  its remaining tile kept index 2 and appeared shifted right (observed `992,550` while both tabs had
  `x=820`). After skipping non-owned candidates, fresh-launch verification showed `a09e50a8` at
  `820,350` (Scab) and `b38435bc` at `820,550` (Monstrous), aligned on the same X.

## Quickplay / "Join Any Active Maelstrom" investigation

- Vanilla quickplay is just matchmaking with a qp mission id. `MissionBoardViewLogic.start_quickplay_matchmaking`
  (`mission_board_view_logic.lua:523`) builds a `qp:` string with `QPCode.encode` from the current page's
  `qp` table (`challenge` + `resistance`) and calls the same `wanted_mission_selected` path as a
  selected mission; the voting template passes that qp string to `Matchmaker.fetch_queue_ticket_mission`
  as `missionId`. `QPCode` accepts `challenge`, `resistance`, `auric`, `category`
  (`scripts/utilities/qp_code.lua`).
- On the Auric page `challenge=5`, `resistance=5`; a custom "any active Maelstrom" queue can send
  `qp:challenge=5|resistance=5|category=maelstrom`. The client path needs no new backend API.
- The ticket endpoint (`/matchmaker/queueticket`) returns a ticket for `category=maelstrom`, but also
  for an intentionally bogus category, so ticket creation does not prove server-side category support.
  Actual matchmaking with that qp string was tested in the hub on 2026-12-26: it entered
  `matchmaking` and failed almost immediately (~17 ms) with
  `FAILED_QUICK_PLAY_NO_MATCHING_MISSIONS` (`ImmateriumMissionMatchmakingError`), returning to the
  hub. This means the backend did not match the `category=maelstrom` quickplay ticket; either
  `maelstrom` is not a supported quickplay category or no eligible active Maelstrom sessions were
  available. Treat approach 1 as not working without further server-side evidence.
- Active missions are joinable server-side in principle: `GameplaySession.update` sends
  `backfillWanted` for running mission servers (`scripts/backend/gameplay_session.lua:112`), and
  ordinary party joins use `fetch_queue_ticket_mission_hotjoin` only for direct party hotjoin. Quickplay
  matching into an in-progress backfill session is controlled by the backend matchmaker; the client
  cannot list active gameplay sessions.
- Fallback if the backend does not honour `category=maelstrom`: select a random currently active
  maelstrom mission id from the retrieved list/board and call `wanted_mission_selected(id)` (the same
  path already used by mission tiles), which will join an existing session for that mission or create
  one. This loses the generic quickplay queue/filter and its quickplay bonus compared with a qp string.
- There is no client API to check whether a mission id already has a live/in-progress game session.
  `fetch_queue_ticket_mission(mission_id)` returns only an opaque `ticket`; the mission-board endpoint
  returns mission metadata only; `GET /gameplay/sessions/{mission_id}` returns 404 because gameplay
  sessions are keyed by `game_session_id`, not mission id; `GET /gameplay/sessions` is only a HAL
  links object (not a list); `/matchmaker/sessions/{id}` is not a list and rejects bogus ids with 403.
  Hotjoin tickets require the `game_session_id` supplied by the matchmaker/party, not a mission id.
  Therefore probing a mission id requires actually entering matchmaking; the client cannot tell in
  advance whether that will join a backfillable live game or start/create a new session for the mission.
- Live probe of approach 2 in the hub (2026-12-26):
  - Queued oldest Auric Maelstrom `a09e50a8...`: entered `matchmaking` at +0.15 s,
    `MATCHMAKING_IN_PROGRESS/WAITING` at +0.34 s, and completed into
    `GAME_SESSION_IN_PROGRESS` at +2.28 s (`game_session.can_be_hot_joined=false`). It then loaded the
    mission normally (StateLoading started ~5.5 s after the match, spawn ~38 s after queue start).
  - Queued next oldest `86cf14a0...`: stayed `MATCHMAKING_IN_PROGRESS/WAITING` for ~30.8 s, then
    completed into a new `GAME_SESSION_IN_PROGRESS` (`can_be_hot_joined=false`). Hooking the party
    state update detected the match at +30.828 s and immediately called
    `Managers.party_immaterium:leave_party()`, returning to `party=none`, `mechanism=hub/in_hub`
    without any `StateLoading`. This is the abort path and it works before mission boot.
  - Timing separates the two cases in this sample: existing/quick match ~2 s vs new session ~30 s.
    `can_be_hot_joined=false` was not a useful discriminator (both showed false). A practical probe
    can cancel and try the next mission id when it is still in `WAITING` after a few seconds, or wait
    for the ~30 s completion and abort on `GAME_SESSION_IN_PROGRESS`.

## Nexus Mods release workflow (verified 2026-12-28)

- The official `Nexus-Mods/upload-action` only creates a new version of an existing file and cannot
  create a new mod file or edit the mod page. The workflow now runs
  `.github/scripts/nexus_release.py` against the Nexus Mods v3 API instead.
- A mod page URL number (`.../mods/<number>`) is the game-scoped mod ID, not a file ID. The current
  repository secret `NEXUSMODS_FILE_ID` contains that page number; the workflow uses it as the mod
  reference when `NEXUSMODS_MOD_ID` is unset, resolves the internal mod ID via
  `GET /v3/games/warhammer40kdarktide/mods/{page-id}`, and finds the active file via
  `GET /v3/mods/{internal-id}/files` (currently file 8734218). An explicit file ID can still be set
  through the `NEXUSMODS_FILE_ID` Actions variable or manual input.
- `GET /v3/mods/{page-id}` returns 404; `/v3/mods/{id}` needs the internal `id` field returned by
  the game-scoped lookup. `CreateModFileRequest.mod_id` needs the game-scoped page ID.
- The release step creates a multipart/single-part upload, finalises it, creates a file version with
  `update_mod_version: true`, patches the mod summary/full BBCode description from `info.json` and
  `NEXUS_DESCRIPTION.bbcode`, and optionally appends a changelog entry. It never publishes the mod.
- Tested with workflow run 52288616666: uploaded version 1.0.1 to file 8734218, archived 1.0.0,
  set Nexus mod version to 1.0.1, updated the description, and the mod remained `not_published`.
  The local repo was bumped to 1.0.1 to match.

## Nexus-facing copy

- Do not put "for Warhammer 40,000: Darktide" or standalone game-title credits in Nexus-facing
  text (description, file version descriptions, release metadata). The game is implied by the mod
  page. Dependency names (`Darktide Mod Loader`, `Darktide Mod Framework`) and literal file paths
  containing `Darktide` stay as-is. GitHub-only docs such as `README.md` may keep the game title.
- `NEXUS_DESCRIPTION.bbcode` and the v3 file version description generated by
  `.github/scripts/nexus_release.py` follow this rule.
