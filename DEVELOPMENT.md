# MonstrousHunt — development notes

Working notes for this mod. The commit history is the changelog; this file holds findings and
verification status.

## What it does

Finds the latest Auric mission carrying the Monstrous modifier and keeps it selectable on the
mission board for its full ~190 minute joinable lifetime. A short status line on the mission board
shows the chosen mission or that none is available.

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
- Monstrous is detected from the game's `CircumstanceTemplates[code].mutators` containing
  `mutator_monster_specials`, not from OtwakO's display strings. The current codes are
  `flash_mission_{01,05,10,18}` and their `high_` variants.
- "Latest" is the highest `start` that has already started and satisfies
  `now < start + 190 * 60 * 1000`, has a locally known map template, and is an Auric + Monstrous
  mission.

## Fetching from Lua

- The global `Http` table only exposes `get_uri` and `url_encode`; there is no HTTP GET.
- `Mods.lua.os.execute` is available. The mod launches a detached `curl.exe` via
  `start "" /b curl.exe ... -o "<TEMP>/MonstrousHunt_missions.json"` and polls that file from
  `mod.update`, parsing with global `cjson.decode`. Polling only deletes the file after a successful
  parse so a half-written download can be retried. 25 s timeout, 120 s refresh while the board is
  open, 30 s retry after failure.
- Do not use blocking `io.popen`/synchronous curl on the main Lua thread; detached `start` returns
  immediately (measured 0.0000 game-time seconds).

## Mission board injection

- Hook `MissionBoardViewLogic.refresh_filtered_missions` (registered around vanilla). Before the
  hook installs, the class may not exist yet; DMF defers the `MissionBoardViewLogic` hook.
- A fetched mission is converted to the board mission shape (formatted `*_game_time` fields,
  `flags.happening_mission`, `campaign`) and appended to `logic._mission_data`. It is also inserted
  directly into `logic._filtered_missions` when the current page's `challenge`/`resistance` and
  category whitelist match, bypassing unlock-data checks for maelstrom maps.
- Existing board mission data for the same id is extended in place by rewriting
  `expiry`/`expiry_server_time`/`expiry_game_time` to `start + 190 min`, so its current tile stays
  alive past the short rotation expiry.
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
- Displayed candidate tiles are positioned from the mod options (`MonstrousHunt_data.lua`):
  `mission_x`/`mission_y` (defaults `950, 450`), `mission_count` (default 1, range 1-2), and
  `mission_spacing` (default 40, range 0-300). Tiles are laid out left-to-right at the same y,
  stepping by tile width (72 px measured live) plus `mission_spacing`, so with 2 and default
  spacing the offsets are `base_x, base_y` and `base_x + 112, base_y`.
- All candidate tiles are positioned, including a native current-board Maelstrom tile; otherwise
  the latest-2 line would split between the mod's position and the board's default maelstrom slot.
  The board normally places every maelstrom-category mission in one shared slot (`950, 250` with
  MissionGrid's default `maelstrom 95/25`).

## Status line

- Custom text widget `monstrous_hunt_status` parented to the `mission_area` scenegraph node
  (1317x920), created lazily from `mod.update` and appended to `view._widgets`.
- Position is controlled by `status_x` / `status_y` (defaults `0, 872`); `show_status` (default
  true) hides/shows the widget. The offset is reapplied every update so option changes take effect
  without a board reopen.
- States: available (map name + minutes since start), searching, could-not-fetch, none available.
- `mod:localize` already runs `string.format` on the localized string, so pass format arguments
  directly (`mod:localize("status_available", map_name, minutes)`); calling `string.format` around
  it breaks because the string still contains `%s`.

## DMF traps found

- DMF lifecycle events are called without `self`: `mod.update = function (dt)`,
  `mod.on_enabled = function (initial_call)`, `mod.on_unload = function (exit_game)`. Using
  `function (self, dt)` makes `self` the dt number and throws inside `mod:is_enabled()`.
- `DMF.request_mod_reload()` picks up a newly junctioned mod folder and reloads it; `dt-cli` pipe
  may be briefly unavailable for a few seconds during the reload.
- The pure helper module `monstrous_hunt.lua` registers no hooks and can be hot reloaded with
  `tools\dt-reload-module.ps1`; the main script registers the hook and needs a full mod reload.

## Verification status

Verified live via dt-cli on the open mission board:
- Mod loads cleanly with no errors after DMF reload.
- Status text reports `Monstrous Hunt: Dark Communion - Auric Monstrous, started 23 min ago`.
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
- Status position/visibility settings and the `mission_spacing` gap setting were added when the
  live game was not available; Lua syntax was checked with `luac -p`, but those settings have not
  been exercised live yet. The multi-tile layout itself was verified at spacing 0 (two tiles at
  `950, 450` and `1022, 450`) before the spacing option was added.
