# Maelstroomer

Maelstroomer adds a **Maelstrom** difficulty page to the Darktide mission board, after Auric. It
lists the current Auric Maelstrom missions fetched from
[OtwakO's mission feed](https://darktide-mission.otwako.dev/), lets you sort and filter
them by modifier combination, and replaces the page's Quickplay tile with a probe loop that finds a
live joinable game.

## Requirements

- Warhammer 40,000: Darktide on PC
- Darktide Mod Loader (DML)
- Darktide Mod Framework (DMF)
- Optional: MissionGrid is detected automatically when installed

## Installation

1. Install Darktide Mod Loader and Darktide Mod Framework.
2. Extract the `Maelstroomer` folder from the archive into your game's `mods` folder:

   ```text
   <game>/mods/Maelstroomer/Maelstroomer.mod
   <game>/mods/Maelstroomer/info.json
   <game>/mods/Maelstroomer/scripts/...
   ```

3. Enable `Maelstroomer` through Darktide Mod Loader / your mod manager and start the game.

## Features

- **Maelstrom page**: shows active Auric Maelstrom missions on a dedicated mission-board page.
- **Per-combination difficulty**: order the 19 Maelstrom modifier combinations by preference, one
  difficulty rank per combination. The hardest ranked mission is used first for probing.
- **Mission Visibility**: hide combinations you do not want to see on the Maelstrom page; hidden
  combinations are also skipped by probing.
- **Active probing**: the Quickplay tile queues for enabled missions in priority order, preserves the
  vanilla quickplay flow, and cancels the attempt if no live game answers within the timeout.
- **Probe failure fallback**: five configurable fallback stages with retry counts (0 skips a stage,
  -1 retries indefinitely, 1-20 retries then advances), including keep-probing, restart-probing,
  regular matchmaking queue, and vanilla Maelstrom queue fallbacks. Fallback use can be announced
  with a notification showing the stage, action, and attempt count (toggleable in Quickplay settings).
- **Multi-region probing** (optional, off by default): check the same missions in additional
  matchmaking regions. The currently selected matchmaking region is always probed first.
- **Mission board integration**: optional layout, scaling, labels, timer sync, and MissionGrid
  support.
- **Settings button and keybind**: a **Maelstroomer Settings** entry is added to the Mission Board's
  input legend (can be hidden in settings), and a DMF keybind setting can open the same menu, with
  no default key assigned.
- **Cached mission feed**: fetched missions are cached locally and refreshed when the Maelstrom
  rotation changes. The cache path is `%APPDATA%\Fatshark\Darktide\Maelstroomer_missions.db` on
  Windows; on Linux it uses `$XDG_DATA_HOME/Fatshark/Darktide/Maelstroomer_missions.db` or
  `~/.local/share/Fatshark/Darktide/Maelstroomer_missions.db`, falling back to the temp directory.
- **Background mission board updates**: enabled by default. Queries the mission board in the
  background while the game is running, including during missions, so new Maelstrom rotations are
  detected and fetched without opening the mission board. Can be disabled in settings.

## Settings

Open **Maelstroomer Settings** from the Mission Board input legend, through the DMF mod options
menu, or bind the **Maelstroomer Settings Keybind** setting in the mod's Other tab.

Settings include:

- **Quickplay**: probe timeout, fallback notifications, fallback stages, and retry counts
- **Mission Board**: tile position, scaling, and labels
- **Mission Sorting**: per-combination difficulty ranks and grid sort direction
- **Quickplay Toggle**: enable or disable probing per combination; defaults to the Monstrous and Melee Only combinations
- **Regions**: additional matchmaking regions to probe
- **Mission Visibility**: hide selected combinations from the page
- **Other**: Maelstroomer settings keybind, hide Mission Board settings button, background mission
  board updates, and debug mode

## Notes

- Maelstrom missions are kept available on the custom page for their 190-minute joinable lifetime.
- The vanilla Auric Maelstrom timer is left untouched.
- Probing does not wait for a new solo session: it assumes Fatshark keeps you queued for roughly
  30+ seconds before allocating a solo game session, while matching an existing live game or
  another player takes only a few seconds. Reaching a game session within the timeout (default
  5 s, max 15 s) is treated as a successful match with at least one other player. The default
  leaves time for other players queueing for the same Maelstrom mission to match. The probe cancels
  at the timeout, and if a game session still starts after the timeout, it leaves the party to
  abort it before loading.
- Cancelling matchmaking yourself stops the probe loop.
- Changing settings while the mission board is open may require reopening the board.

## License

MIT — see [LICENSE](LICENSE).

## Credits

Mission feed by [OtwakO](https://darktide-mission.otwako.dev/).
