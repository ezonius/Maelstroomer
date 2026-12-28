local mod = get_mod("Maelstroomer")
local Maelstroomer = mod:io_dofile("Maelstroomer/scripts/mods/Maelstroomer/maelstroomer_helpers")

local CircumstanceTemplates = require("scripts/settings/circumstance/circumstance_templates")
local DangerSettings = require("scripts/settings/difficulty/danger_settings")
local MissionTemplates = require("scripts/settings/mission/mission_templates")
local MissionBoard = require("scripts/backend/mission_board")
local MissionBoardViewSettings = require("scripts/ui/views/mission_board_view/mission_board_view_settings")
local UISoundEvents = require("scripts/settings/ui/ui_sound_events")

local MISSION_LIFETIME_MS = 190 * 60 * 1000
local DEFAULT_MISSION_SPACING = 115
local DEFAULT_TILE_WIDTH = 72
local FETCH_RETRY_INTERVAL = 300
local FETCH_TIMEOUT = 25
local BACKGROUND_BOARD_POLL_INITIAL_DELAY = 5
local BACKGROUND_BOARD_POLL_RETRY_INTERVAL = 60
local BACKGROUND_BOARD_POLL_MIN_DELAY = 30
local BACKGROUND_BOARD_POLL_TIMEOUT = 30
local BACKGROUND_BOARD_POLL_SLACK = 3
local CACHE_ROTATION_TOLERANCE_MS = 60 * 1000
local DEFAULT_ROTATION_MS = 30 * 60 * 1000
local FETCH_URL = "https://darktide-mission.otwako.dev/raw_missions"
local DEFAULT_MISSION_X = 1000
local DEFAULT_MISSION_Y = 350
local DEFAULT_LABEL_OFFSET_X = 15
local DEFAULT_LABEL_OFFSET_Y = -80
local DEFAULT_MISSION_SCALE = 1
local DEFAULT_LABEL_SCALE = 2
local DEFAULT_PROBE_TIMEOUT = 7
local MIN_PROBE_TIMEOUT = 1
local MAX_PROBE_TIMEOUT = 15
local FALLBACK_STAGE_COUNT = 5
local FALLBACK_MAX_RETRIES = 20
local LABEL_WIDGET_NAME = "maelstroomer_label_maelstrom"
local LABEL_FONT_SIZE = 14
local PAGE_NAME = "maelstrom"
local PAGE_LOC_KEY = "loc_maelstroomer_maelstrom_difficulty"
local LABEL_LOC_KEY = "loc_maelstroomer_maelstrom_hardest_label"
local QUICKPLAY_HEADER_KEY = "loc_maelstroomer_maelstrom_quickplay_header"
local QUICKPLAY_SUBHEADER_KEY = "loc_maelstroomer_maelstrom_quickplay_subheader"
local QUICKPLAY_ZONE_KEY = "loc_maelstroomer_maelstrom_quickplay_zone"
local QUICKPLAY_PANEL_TITLE_KEY = "loc_maelstroomer_maelstrom_quickplay_panel_title"
local QUICKPLAY_DESCRIPTION_KEY = "loc_maelstroomer_maelstrom_quickplay_description"
local PROBE_EMPTY_KEY = "loc_maelstroomer_probe_empty"
local PROBE_EMPTY_ENABLED_KEY = "loc_maelstroomer_probe_empty_enabled"
local PROBE_NONE_KEY = "loc_maelstroomer_probe_none_found"
local DEBUG_FETCH_KEY = "loc_maelstroomer_debug_fetch"

local COMBOS = {
	{ number = 1, id = "I-II", default_rank = 5 },
	{ number = 2, id = "I-E", default_rank = 17 },
	{ number = 3, id = "I-III", default_rank = 16 },
	{ number = 4, id = "I-E-F", default_rank = 14 },
	{ number = 5, id = "A-I-II", default_rank = 2 },
	{ number = 6, id = "B-I-IV", default_rank = 15 },
	{ number = 7, id = "C-I-VI", default_rank = 6 },
	{ number = 8, id = "I-III-VII-F", default_rank = 11 },
	{ number = 9, id = "B-VIII-V-F", default_rank = 7 },
	{ number = 10, id = "I-II-V-E-G", default_rank = 1 },
	{ number = 11, id = "D-I-IV-IX-G", default_rank = 13 },
	{ number = 12, id = "D-III-VII-IX-G", default_rank = 12 },
	{ number = 13, id = "I-IX-E-F", default_rank = 10 },
	{ number = 14, id = "X-XI-XII-G-H", default_rank = 19 },
	{ number = 15, id = "E-I", default_rank = 18 },
	{ number = 16, id = "E-I-III-VII", default_rank = 8 },
	{ number = 17, id = "E-H-I-XIV-XV", default_rank = 9 },
	{ number = 18, id = "J-I-II-IV", default_rank = 3 },
	{ number = 19, id = "J-I-II-VI", default_rank = 4 },
}

local COMBOS_BY_NUMBER = {}

for _, combo in ipairs(COMBOS) do
	COMBOS_BY_NUMBER[combo.number] = combo
end

local PROBE_REGIONS = {
	{ id = "afr-south", setting_id = "probe_region_afr_south", loc_key = "region_afr_south" },
	{ id = "ap-central", setting_id = "probe_region_ap_central", loc_key = "region_ap_central" },
	{ id = "ap-north", setting_id = "probe_region_ap_north", loc_key = "region_ap_north" },
	{ id = "ap-south", setting_id = "probe_region_ap_south", loc_key = "region_ap_south" },
	{ id = "eu", setting_id = "probe_region_eu", loc_key = "region_eu" },
	{ id = "hk", setting_id = "probe_region_hk", loc_key = "region_hk" },
	{ id = "mei", setting_id = "probe_region_mei", loc_key = "region_mei" },
	{ id = "sa", setting_id = "probe_region_sa", loc_key = "region_sa" },
	{ id = "us-east", setting_id = "probe_region_us_east", loc_key = "region_us_east" },
	{ id = "us-west", setting_id = "probe_region_us_west", loc_key = "region_us_west" },
}

local ModsLua = rawget(_G, "Mods") and Mods.lua or {}
local io_lib = ModsLua.io or rawget(_G, "io")
local os_lib = ModsLua.os or rawget(_G, "os")
local json_lib = rawget(_G, "cjson")

local state = {
	injected = {},
	applied_signature = nil,
	last_view = nil,
	available_ids = {},
	raw_missions = {},
	fetch_in_flight = false,
	fetch_started_at = 0,
	last_fetch_at = -math.huge,
	last_poll_at = 0,
	fetch_error = false,
	needs_fetch = false,
	needs_fetch_reason_key = nil,
	next_fetch_at = nil,
	board_signature = nil,
	cache_loaded = false,
	cache_fetched_at_ms = nil,
	last_seen_board_wall_ms = nil,
	cache_vanilla_id = nil,
	cache_vanilla_expiry_ms = nil,
	vanilla_maelstrom_expiry_ms = nil,
	vanilla_maelstrom_expiry_game_time = nil,
	probe = nil,
	background_poll_initialized = false,
	background_poll_in_flight = false,
	background_poll_started_at = nil,
	background_poll_next_at = nil,
	background_poll_request_id = 0,
}

local _show_notice
local OPEN_SETTINGS_ACTION = "maelstroomer_open_settings"
local OPEN_SETTINGS_ALIAS_ROW = {
	bindable = true,
	description = "loc_maelstroomer_open_settings",
	group = "input_group_interface",
	sort_order = 9000,
}

local function _ensure_keybind_settings_entry(alias)
	local ok, keybind_settings = pcall(require, "scripts/settings/options/keybind_settings")

	if not ok or type(keybind_settings) ~= "table" or type(keybind_settings.settings) ~= "table" then
		return
	end

	local settings = keybind_settings.settings

	for _, entry in ipairs(settings) do
		if entry.alias_name == OPEN_SETTINGS_ACTION and entry.service_type == "View" then
			return
		end
	end

	local devices = { "keyboard", "mouse" }
	local entry = {
		widget_type = "keybind",
		alias = alias,
		alias_name = OPEN_SETTINGS_ACTION,
		service_type = "View",
		display_name = OPEN_SETTINGS_ALIAS_ROW.description,
		group_name = OPEN_SETTINGS_ALIAS_ROW.group,
		sort_order = OPEN_SETTINGS_ALIAS_ROW.sort_order,
		devices = devices,
		on_activated = function (new_value)
			alias:set_keys_for_alias(OPEN_SETTINGS_ACTION, devices, new_value)
			Managers.input:apply_alias_changes("View")
			Managers.input:save_key_mappings("View")

			return true
		end,
		get_function = function ()
			local key_info = alias:get_keys_for_alias(OPEN_SETTINGS_ACTION, devices)

			return key_info
		end,
	}

	local group_header_index = nil

	for i, existing in ipairs(settings) do
		if existing.widget_type == "group_header" and existing.group_name == OPEN_SETTINGS_ALIAS_ROW.group then
			group_header_index = i

			break
		end
	end

	local insert_index = #settings + 1

	if group_header_index then
		for i = group_header_index + 1, #settings do
			local existing = settings[i]

			if existing.widget_type == "group_header" then
				insert_index = i

				break
			end

			local existing_sort_order = existing.sort_order or math.huge

			if OPEN_SETTINGS_ALIAS_ROW.sort_order < existing_sort_order then
				insert_index = i

				break
			end
		end
	end

	table.insert(settings, insert_index, entry)
end

local function _register_view_input_alias()
	local ok, default_settings = pcall(require, "scripts/settings/input/default_view_input_settings")

	if not ok or type(default_settings) ~= "table" then
		return
	end

	local aliases = default_settings.aliases
	local actions = default_settings.settings

	if type(aliases) == "table" and aliases[OPEN_SETTINGS_ACTION] == nil then
		aliases[OPEN_SETTINGS_ACTION] = OPEN_SETTINGS_ALIAS_ROW
	end

	if type(actions) == "table" and actions[OPEN_SETTINGS_ACTION] == nil then
		actions[OPEN_SETTINGS_ACTION] = {
			key_alias = OPEN_SETTINGS_ACTION,
			type = "pressed",
		}
	end

	local input_manager = Managers and Managers.input

	if not input_manager then
		return
	end

	local alias = input_manager.alias_object and input_manager:alias_object("View")

	if alias then
		local alias_table = alias.alias_table and alias:alias_table()

		if type(alias_table) == "table" and alias_table[OPEN_SETTINGS_ACTION] == nil then
			alias_table[OPEN_SETTINGS_ACTION] = aliases and aliases[OPEN_SETTINGS_ACTION] or OPEN_SETTINGS_ALIAS_ROW
		end

		_ensure_keybind_settings_entry(alias)
	end

	local input_settings = input_manager._input_settings and input_manager._input_settings.View

	if input_settings and type(input_settings.raw) == "table" and input_settings.raw[OPEN_SETTINGS_ACTION] == nil then
		input_settings.raw[OPEN_SETTINGS_ACTION] = {
			key_alias = OPEN_SETTINGS_ACTION,
			type = "pressed",
		}
	end

	if input_manager._input_services and input_manager._input_services.View then
		pcall(input_manager.apply_alias_changes, input_manager, "View")
	end
end

_register_view_input_alias()

local function _normalize_dir(path)
	if not path or path == "" then
		return "."
	end

	return string.gsub(path, "[\\/]+$", "")
end

local function _env(name)
	local value = os_lib and os_lib.getenv and os_lib.getenv(name)

	if value and value ~= "" then
		return value
	end
end

local function _temp_dir()
	return _env("TEMP") or _env("TMP") or _env("TMPDIR") or _env("HOME") or "."
end

local function _fetch_path()
	return _normalize_dir(_temp_dir()) .. "/Maelstroomer_missions.json"
end

local FETCH_PATH = _fetch_path()

local function _cache_dir()
	local appdata_dir = _env("APPDATA")

	if appdata_dir then
		return _normalize_dir(appdata_dir) .. "/Fatshark/Darktide"
	end

	local xdg_data_dir = _env("XDG_DATA_HOME")

	if xdg_data_dir then
		return _normalize_dir(xdg_data_dir) .. "/Fatshark/Darktide"
	end

	local home_dir = _env("HOME")

	if home_dir then
		return _normalize_dir(home_dir) .. "/.local/share/Fatshark/Darktide"
	end

	return _normalize_dir(_temp_dir())
end

local CACHE_DIR = _cache_dir()
local CACHE_PATH = CACHE_DIR .. "/Maelstroomer_missions.db"

local function _ensure_directory(dir)
	if not (dir and dir ~= "" and dir ~= ".") then
		return
	end

	local is_windows = package and type(package.config) == "string" and string.sub(package.config, 1, 1) == "\\"

	if is_windows then
		pcall(os_lib.execute, string.format('mkdir "%s" > nul 2>&1', dir))
	else
		pcall(os_lib.execute, string.format('mkdir -p "%s" > /dev/null 2>&1', dir))
	end
end

local function _game_time()
	return Managers.time and Managers.time:time("main") or 0
end

local function _server_time_ms(game_t)
	if Managers.backend and Managers.backend.get_server_time then
		return Managers.backend:get_server_time(game_t)
	end

	return (os_lib and os_lib.time and os_lib.time() or 0) * 1000
end

local function _now_wall_ms()
	return (os_lib and os_lib.time and os_lib.time() or 0) * 1000
end

local function _setting(name, fallback)
	local value = mod:get(name)

	if value == nil then
		return fallback
	end

	return value
end

local function _auric_difficulty()
	for _, difficulty in ipairs(DangerSettings.danger_levels or {}) do
		if difficulty.name == "auric" then
			return difficulty
		end
	end

	return nil
end

local function _auric_options()
	local difficulty = _auric_difficulty()
	local challenge = difficulty and difficulty.challenge or 5
	local resistance = difficulty and difficulty.resistance or 5

	return {
		challenge = challenge,
		resistance = resistance,
		lifetime_ms = MISSION_LIFETIME_MS,
	}
end

local function _mission_offset()
	local x = tonumber(_setting("mission_x", DEFAULT_MISSION_X)) or DEFAULT_MISSION_X
	local y = tonumber(_setting("mission_y", DEFAULT_MISSION_Y)) or DEFAULT_MISSION_Y

	return x, y
end

local function _mission_spacing()
	local spacing = tonumber(_setting("mission_spacing", DEFAULT_MISSION_SPACING)) or DEFAULT_MISSION_SPACING

	if spacing < 0 then
		return 0
	end

	return spacing
end

local function _mission_grow_left()
	local grow_left = _setting("mission_grow_left", true)

	return grow_left and true or false
end

local function _label_offset()
	local x = tonumber(_setting("label_offset_x", DEFAULT_LABEL_OFFSET_X)) or DEFAULT_LABEL_OFFSET_X
	local y = tonumber(_setting("label_offset_y", DEFAULT_LABEL_OFFSET_Y)) or DEFAULT_LABEL_OFFSET_Y

	return x, y
end

local function _mission_scale()
	local scale = tonumber(_setting("mission_scale", DEFAULT_MISSION_SCALE)) or DEFAULT_MISSION_SCALE

	if scale <= 0 then
		return DEFAULT_MISSION_SCALE
	end

	return scale
end

local function _label_scale()
	local scale = tonumber(_setting("label_scale", DEFAULT_LABEL_SCALE)) or DEFAULT_LABEL_SCALE

	if scale <= 0 then
		return DEFAULT_LABEL_SCALE
	end

	return scale
end

local function _combo_number_for_mission(mission)
	local circumstance = type(mission) == "table" and mission.circumstance

	if type(circumstance) ~= "string" then
		return nil
	end

	local number = tonumber(string.match(circumstance, "flash_mission_(%d+)$"))

	if number and COMBOS_BY_NUMBER[number] then
		return number
	end

	return nil
end

local function _combo_setting_id(prefix, number)
	return string.format("%s_%02d", prefix, number)
end

local function _mission_difficulty_rank(mission)
	local number = _combo_number_for_mission(mission)

	if not number then
		return #COMBOS + 1
	end

	local combo = COMBOS_BY_NUMBER[number]
	local stored = mod:get(_combo_setting_id("difficulty_combo", number))

	if stored == nil then
		return combo.default_rank
	end

	stored = tonumber(stored)

	if not stored then
		return combo.default_rank
	end

	-- DMF dropdown stores the zero-based option id; option 0 is difficulty 1.
	return math.clamp(stored + 1, 1, #COMBOS)
end

local function _is_probe_combo_enabled(mission)
	local number = _combo_number_for_mission(mission)

	if not number then
		return true
	end

	local value = mod:get(_combo_setting_id("probe_combo", number))

	if value == nil then
		return true
	end

	return value and true or false
end

local function _mission_designator(mission)
	local number = _combo_number_for_mission(mission)
	local combo = number and COMBOS_BY_NUMBER[number]

	return combo and combo.id or nil
end

local function _is_combo_visible(mission)
	local number = _combo_number_for_mission(mission)

	if not number then
		return true
	end

	local value = mod:get(_combo_setting_id("show_combo", number))

	if value == nil then
		return true
	end

	return value and true or false
end

local function _probe_timeout()
	local timeout = tonumber(_setting("probe_timeout", DEFAULT_PROBE_TIMEOUT)) or DEFAULT_PROBE_TIMEOUT

	return math.max(MIN_PROBE_TIMEOUT, math.min(MAX_PROBE_TIMEOUT, timeout))
end

local function _preferred_mission_region()
	local data_service = Managers and Managers.data_service
	local region_latency = data_service and data_service.region_latency

	if region_latency and region_latency.get_prefered_mission_region then
		local ok, region = pcall(region_latency.get_prefered_mission_region, region_latency)

		if ok and region and region ~= "" then
			return region
		end
	end

	return nil
end

local function _region_arg(region)
	if region and region ~= "" then
		return region
	end

	return nil
end

local function _probe_regions()
	local selected = _preferred_mission_region()
	local regions = {}

	if selected then
		regions[#regions + 1] = selected
	end

	for _, region in ipairs(PROBE_REGIONS) do
		if region.id ~= selected and _setting(region.setting_id, false) then
			regions[#regions + 1] = region.id
		end
	end

	if #regions == 0 then
		regions[1] = ""
	end

	return regions
end

local function _grid_sort_direction()
	return _setting("sort_direction", "asc") == "desc" and "desc" or "asc"
end

local function _valid_fallback_mode(mode)
	return mode == "probe_best_match" or mode == "none" or mode == "solo_hardest" or mode == "vanilla_maelstrom" or mode == "restart_probe"
end

local function _fallback_stage_mode(stage)
	local mode = _setting(string.format("fallback_%d_mode", stage), stage == 1 and "probe_best_match" or "none")

	if _valid_fallback_mode(mode) then
		return mode
	end

	return "none"
end

local function _fallback_stage_retries(stage)
	local retries = tonumber(_setting(string.format("fallback_%d_retries", stage), stage == 1 and -1 or 0))

	if not retries then
		return 0
	end

	retries = math.floor(retries)

	if retries < -1 then
		return -1
	end

	if retries > FALLBACK_MAX_RETRIES then
		return FALLBACK_MAX_RETRIES
	end

	return retries
end

local function _is_maelstrom_page(logic)
	if not logic or not logic.get_current_page then
		return false
	end

	local page = logic:get_current_page()

	return page ~= nil and page.name == PAGE_NAME
end

local function _ensure_maelstrom_page(logic)
	if not logic or type(logic._page_settings) ~= "table" then
		return nil
	end

	local pages = logic._page_settings

	for i = 1, #pages do
		if pages[i].name == PAGE_NAME then
			pages[i].is_maelstrom_page = true

			return pages[i]
		end
	end

	local auric_index
	local auric_page

	for i = 1, #pages do
		if pages[i].name == "auric" then
			auric_index = i
			auric_page = pages[i]

			break
		end
	end

	local auric = _auric_difficulty()
	local options = _auric_options()
	local page = {
		name = PAGE_NAME,
		loc_name = PAGE_LOC_KEY,
		ui_theme = "auric",
		is_unlocked = auric_page and auric_page.is_unlocked ~= false or true,
		filter = {
			challenge = options.challenge,
			resistance = options.resistance,
			category_whitelist = {
				"maelstrom",
			},
		},
		qp = {
			challenge = options.challenge,
			resistance = options.resistance,
		},
		icon = auric and auric.digital_icon or nil,
		color = auric and auric.color or { 255, 255, 83, 44 },
		is_maelstrom_page = true,
	}

	table.insert(pages, (auric_index or #pages) + 1, page)

	if logic._annotate_pages then
		logic:_annotate_pages()
	end

	return page
end

local function _is_valid_available_mission(mission, now_ms, options)
	if type(mission) ~= "table" or type(mission.id) ~= "string" then
		return false
	end

	local start = tonumber(mission.start)

	if not start or start > now_ms or now_ms >= start + options.lifetime_ms then
		return false
	end

	if tonumber(mission.challenge) ~= options.challenge or tonumber(mission.resistance) ~= options.resistance then
		return false
	end

	if mission.category ~= "maelstrom" then
		return false
	end

	if type(mission.map) ~= "string" or MissionTemplates[mission.map] == nil then
		return false
	end

	if mission.circumstance and CircumstanceTemplates[mission.circumstance] == nil then
		return false
	end

	return true
end

local function _prune_raw_missions(now_ms)
	local kept = {}
	local changed = false

	for _, mission in ipairs(state.raw_missions) do
		local start = type(mission) == "table" and tonumber(mission.start)

		if start and now_ms < start + MISSION_LIFETIME_MS then
			kept[#kept + 1] = mission
		else
			changed = true
		end
	end

	if changed then
		state.raw_missions = kept
	end
end

local function _mission_short_expiry_ms(mission)
	if type(mission) ~= "table" then
		return nil
	end

	return tonumber(mission.expiry_server_time) or tonumber(mission.expiry)
end

local function _cache_validity(now_server_ms, vanilla_mission)
	local latest_start = nil
	local latest_mission = nil

	for _, mission in ipairs(state.raw_missions) do
		local start = type(mission) == "table" and (tonumber(mission.start) or tonumber(mission.start_server_time))

		if start and (not latest_start or start > latest_start) then
			latest_start = start
			latest_mission = mission
		end
	end

	if not latest_mission or not latest_start then
		return false, "loc_maelstroomer_debug_fetch_no_cache"
	end

	local latest_expiry = _mission_short_expiry_ms(latest_mission) or (latest_start + DEFAULT_ROTATION_MS)

	if type(vanilla_mission) ~= "table" then
		if now_server_ms <= latest_expiry + CACHE_ROTATION_TOLERANCE_MS then
			return true, nil
		end

		return false, "loc_maelstroomer_debug_fetch_rotation_ended"
	end

	local live_id = vanilla_mission.id

	for _, mission in ipairs(state.raw_missions) do
		if type(mission) == "table" and live_id and mission.id == live_id then
			return true, nil
		end
	end

	local live_start = tonumber(vanilla_mission.start_server_time) or tonumber(vanilla_mission.start)

	if not live_start then
		return false, "loc_maelstroomer_debug_fetch_invalid_time"
	end

	if live_start <= latest_expiry + CACHE_ROTATION_TOLERANCE_MS then
		return true, nil
	end

	return false, "loc_maelstroomer_debug_fetch_missed_rotation"
end

local function _available_missions(logic, now_ms)
	_prune_raw_missions(now_ms)

	local options = _auric_options()
	local board_missions = logic and logic._mission_data
	local available = Maelstroomer.collect_missions(state.raw_missions, board_missions, now_ms, {
		is_valid = function (mission)
			return _is_valid_available_mission(mission, now_ms, options) and _is_combo_visible(mission)
		end,
	})
	local rank_by_id = {}

	for _, mission in ipairs(available) do
		rank_by_id[mission.id] = _mission_difficulty_rank(mission)
	end

	table.sort(available, function (a, b)
		local rank_a = rank_by_id[a.id] or (#COMBOS + 1)
		local rank_b = rank_by_id[b.id] or (#COMBOS + 1)

		if rank_a ~= rank_b then
			return rank_a < rank_b
		end

		local start_a = tonumber(a.start) or 0
		local start_b = tonumber(b.start) or 0

		if start_a ~= start_b then
			return start_a > start_b
		end

		return tostring(a.id) < tostring(b.id)
	end)

	return available, rank_by_id
end

local function _available_signature(available)
	local parts = {}

	for i = 1, #available do
		parts[i] = tostring(available[i].id) .. ":" .. tostring(available[i].start)
	end

	return table.concat(parts, ",")
end

local function _label_widget_definition()
	local UIWidget = require("scripts/managers/ui/ui_widget")

	return UIWidget.create_definition({
		{
			pass_type = "text",
			style_id = "label",
			value = Localize(LABEL_LOC_KEY),
			value_id = "label",
			style = {
				drop_shadow = true,
				font_size = LABEL_FONT_SIZE,
				font_type = "proxima_nova_bold",
				horizontal_alignment = "left",
				vertical_alignment = "top",
				text_horizontal_alignment = "left",
				text_vertical_alignment = "top",
				text_color = {
					255,
					167,
					190,
					151,
				},
				offset = { 0, 0, 3 },
			},
		},
	}, "mission_area", {
		visible = false,
	})
end

local function _ensure_label_widget(view)
	local widgets_by_name = view and view._widgets_by_name
	local widgets = view and view._widgets

	if type(widgets_by_name) ~= "table" or type(widgets) ~= "table" then
		return nil
	end

	local widget = widgets_by_name[LABEL_WIDGET_NAME]

	if widget then
		return widget
	end

	if type(view._create_widget) ~= "function" then
		return nil
	end

	local ok, created = pcall(view._create_widget, view, LABEL_WIDGET_NAME, _label_widget_definition())

	if not ok or not created then
		return nil
	end

	created.content.visible = false
	widgets[#widgets + 1] = created

	return created
end

local function _hide_label_widget(view)
	local widgets_by_name = view and view._widgets_by_name

	if type(widgets_by_name) ~= "table" then
		return
	end

	local widget = widgets_by_name[LABEL_WIDGET_NAME]

	if widget and widget.content then
		widget.content.visible = false
	end
end

local function _update_label(view, first_widget)
	local label_widget = _ensure_label_widget(view)

	if not label_widget then
		return
	end

	local visible = first_widget ~= nil

	label_widget.content.visible = visible

	if not visible or not label_widget.offset then
		return
	end

	local offset_x, offset_y = _label_offset()
	local label_scale = _label_scale()
	local font_size = LABEL_FONT_SIZE * label_scale
	local label_style = label_widget.style and label_widget.style.label

	if label_style and label_style.font_size ~= font_size then
		label_style.font_size = font_size
	end

	local default_x, default_y = _mission_offset()
	local base_x = first_widget.offset and first_widget.offset[1] or default_x
	local base_y = first_widget.offset and first_widget.offset[2] or default_y
	local x = base_x + offset_x
	-- Keep the bottom edge fixed as the font scales so the label grows upward.
	local y = base_y + offset_y - (font_size - LABEL_FONT_SIZE)

	if label_widget.offset[1] ~= x or label_widget.offset[2] ~= y then
		label_widget.offset[1] = x
		label_widget.offset[2] = y
	end
end

local function _active_mission_board_view()
	local ui = Managers.ui
	local view_handler = ui and ui._view_handler
	local active_views = view_handler and view_handler._active_views_data
	local entry = active_views and active_views.mission_board_view

	return entry and entry.instance
end

local function _find_mission_data(logic, mission_id)
	local mission_data = logic and logic._mission_data

	if type(mission_data) ~= "table" then
		return nil, nil
	end

	for i = 1, #mission_data do
		if mission_data[i].id == mission_id then
			return mission_data[i], i
		end
	end

	return nil, nil
end

local function _remove_stale_injected(logic, desired_ids)
	local remove_ids = {}

	for mission_id, mission_ref in pairs(state.injected) do
		local keep = desired_ids and desired_ids[mission_id]
		local still_present = false

		if keep and logic and type(logic._mission_data) == "table" then
			local mission = _find_mission_data(logic, mission_id)

			still_present = mission == mission_ref
		end

		if not keep or not still_present then
			remove_ids[#remove_ids + 1] = mission_id
		end
	end

	for _, mission_id in ipairs(remove_ids) do
		local mission_ref = state.injected[mission_id]

		if logic and type(logic._mission_data) == "table" then
			local mission_data = logic._mission_data

			for i = #mission_data, 1, -1 do
				if mission_data[i] == mission_ref then
					table.remove(mission_data, i)
				end
			end
		end

		if logic and type(logic._filtered_missions) == "table" then
			logic._filtered_missions[mission_id] = nil
		end

		state.injected[mission_id] = nil
	end
end

local function _clone_mission(mission)
	local clone = {}

	for key, value in pairs(mission) do
		clone[key] = value
	end

	return clone
end

local function _ensure_mission_data(logic, available, game_t)
	local desired_ids = {}

	for _, candidate in ipairs(available) do
		desired_ids[candidate.id] = true
	end

	_remove_stale_injected(logic, desired_ids)

	local server_time_ms = _server_time_ms(game_t)
	local missions_by_id = {}

	for _, candidate in ipairs(available) do
		local mission = _find_mission_data(logic, candidate.id)
		local maelstrom_mission

		if mission then
			if state.injected[candidate.id] == mission then
				-- Historical mission injected for the Maelstrom page only.
				maelstrom_mission = mission
			else
				-- Live vanilla board mission: leave its original 30-minute timer intact
				-- and give the Maelstrom page its own 190-minute view of it.
				if state.injected[candidate.id] and state.injected[candidate.id] ~= mission then
					state.injected[candidate.id] = nil
				end

				maelstrom_mission = _clone_mission(mission)
				Maelstroomer.extend_mission(maelstrom_mission, candidate.start, server_time_ms, game_t, MISSION_LIFETIME_MS)
			end
		else
			maelstrom_mission = Maelstroomer.to_board_mission(candidate, server_time_ms, game_t, MISSION_LIFETIME_MS, MissionBoard.campaign_from_flags)

			if maelstrom_mission and logic and type(logic._mission_data) == "table" then
				logic._mission_data[#logic._mission_data + 1] = maelstrom_mission
				state.injected[maelstrom_mission.id] = maelstrom_mission
			end
		end

		if maelstrom_mission then
			missions_by_id[candidate.id] = maelstrom_mission
		end
	end

	return missions_by_id
end

local function _request_fetch(game_t, reason_key)
	if state.fetch_in_flight then
		return
	end

	if not (io_lib and io_lib.open and os_lib and os_lib.execute and json_lib and json_lib.decode) then
		state.fetch_error = true
		state.last_fetch_at = game_t
		state.next_fetch_at = game_t + FETCH_RETRY_INTERVAL

		return
	end

	pcall(os_lib.remove, FETCH_PATH)

	local command = string.format('start "" /b curl.exe -s -L -f --max-time 20 -o "%s" "%s"', FETCH_PATH, FETCH_URL)
	local ok = pcall(os_lib.execute, command)

	if not ok then
		state.fetch_error = true
		state.last_fetch_at = game_t
		state.next_fetch_at = game_t + FETCH_RETRY_INTERVAL

		return
	end

	state.fetch_in_flight = true
	state.fetch_started_at = game_t
	state.last_poll_at = 0
	state.last_fetch_at = game_t

	if _setting("debug_mode", false) then
		_show_notice(DEBUG_FETCH_KEY, reason_key)
	end
end

local function _maybe_request_fetch(game_t)
	if state.fetch_in_flight then
		return false
	end

	if state.fetch_error and (game_t - state.last_fetch_at) < FETCH_RETRY_INTERVAL then
		return false
	end

	local reason_key = nil

	if state.needs_fetch then
		reason_key = state.needs_fetch_reason_key or "loc_maelstroomer_debug_fetch_missed_rotation"
	elseif state.next_fetch_at and game_t >= state.next_fetch_at then
		state.next_fetch_at = nil

		if state.fetch_error then
			reason_key = "loc_maelstroomer_debug_fetch_retry"
		else
			reason_key = "loc_maelstroomer_debug_fetch_due"
		end
	end

	if not reason_key then
		return false
	end

	state.needs_fetch = false
	_request_fetch(game_t, reason_key)

	return true
end

local function _sql_escape(value)
	return string.gsub(tostring(value), "'", "''")
end

local function _run_sql(sql)
	_ensure_directory(CACHE_DIR)

	local sql_path = CACHE_PATH .. ".sql"
	local file = io_lib and io_lib.open and io_lib.open(sql_path, "wb")

	if not file then
		return false
	end

	file:write(sql)
	file:close()

	local ok = pcall(os_lib.execute, string.format('sqlite3 "%s" < "%s" > nul 2>&1', CACHE_PATH, sql_path))

	pcall(os_lib.remove, sql_path)

	return ok
end

local function _query_sql_lines(query)
	_ensure_directory(CACHE_DIR)

	local out_path = CACHE_PATH .. ".out"

	pcall(os_lib.execute, string.format('sqlite3 "%s" "%s" > "%s" 2>&1', CACHE_PATH, query, out_path))

	local file = io_lib and io_lib.open and io_lib.open(out_path, "rb")

	if not file then
		return ""
	end

	local content = file:read("*a") or ""

	file:close()
	pcall(os_lib.remove, out_path)

	return content
end

local function _read_key_value_table(table_name)
	local content = _query_sql_lines(string.format("SELECT key || char(9) || value FROM %s;", table_name))
	local entries = {}

	for line in string.gmatch(content, "[^\r\n]+") do
		local key, value = string.match(line, "^([^\t]+)\t(.*)$")

		if key then
			entries[key] = value
		end
	end

	return entries
end

local function _read_mission_rows()
	local content = _query_sql_lines("SELECT payload FROM missions;")
	local missions = {}

	if not (json_lib and json_lib.decode) then
		return missions
	end

	for line in string.gmatch(content, "[^\r\n]+") do
		local ok, decoded = pcall(json_lib.decode, line)

		if ok and type(decoded) == "table" and type(decoded.id) == "string" then
			missions[#missions + 1] = decoded
		end
	end

	return missions
end

local function _is_cache_relevant_mission(mission, now_ms)
	if type(mission) ~= "table" or type(mission.id) ~= "string" then
		return false
	end

	local options = _auric_options()

	if
		mission.category ~= "maelstrom"
		or tonumber(mission.challenge) ~= options.challenge
		or tonumber(mission.resistance) ~= options.resistance
	then
		return false
	end

	local start = tonumber(mission.start) or tonumber(mission.start_server_time)

	if not start then
		return false
	end

	if now_ms and now_ms >= start + options.lifetime_ms then
		return false
	end

	return true
end

local _current_cache_meta
local _write_db_cache

local function _ensure_cache_loaded()
	if state.cache_loaded then
		return
	end

	state.cache_loaded = true

	local meta = _read_key_value_table("meta")
	local missions = _read_mission_rows()
	local legacy = _read_key_value_table("cache")
	local legacy_missions = {}
	local raw_json = legacy.raw_missions

	if raw_json and json_lib and json_lib.decode then
		local ok, decoded = pcall(json_lib.decode, raw_json)

		if ok and type(decoded) == "table" then
			local decoded_missions = decoded.missions or decoded

			if type(decoded_missions) == "table" then
				legacy_missions = decoded_missions
			end
		end
	end

	if not meta.fetched_at_ms then
		meta = legacy
	end

	local now_server_ms = _server_time_ms(_game_time())
	local by_id = {}

	for _, mission in ipairs(legacy_missions) do
		if _is_cache_relevant_mission(mission, now_server_ms) then
			by_id[mission.id] = mission
		end
	end

	for _, mission in ipairs(missions) do
		if _is_cache_relevant_mission(mission, now_server_ms) then
			by_id[mission.id] = mission
		end
	end

	local merged = {}

	for _, mission in pairs(by_id) do
		merged[#merged + 1] = mission
	end

	state.raw_missions = merged
	state.cache_fetched_at_ms = tonumber(meta.fetched_at_ms)
	state.last_seen_board_wall_ms = tonumber(meta.last_seen_board_wall_ms)

	if meta.fetched_vanilla_id and meta.fetched_vanilla_id ~= "" then
		state.cache_vanilla_id = meta.fetched_vanilla_id
	end

	state.cache_vanilla_expiry_ms = tonumber(meta.fetched_vanilla_expiry_ms)

	local row_ids = {}

	for _, mission in ipairs(missions) do
		if type(mission) == "table" and type(mission.id) == "string" then
			row_ids[mission.id] = true
		end
	end

	local needs_backfill = false

	for id in pairs(by_id) do
		if not row_ids[id] then
			needs_backfill = true

			break
		end
	end

	if needs_backfill and #merged > 0 then
		local wrote = _write_db_cache(merged, _current_cache_meta(), now_server_ms)

		if wrote and raw_json then
			_run_sql("DROP TABLE IF EXISTS cache;\n")
		end
	elseif raw_json then
		_run_sql("DROP TABLE IF EXISTS cache;\n")
	end
end

_current_cache_meta = function ()
	return {
		fetched_at_ms = state.cache_fetched_at_ms and string.format("%d", math.floor(state.cache_fetched_at_ms)) or nil,
		last_seen_board_wall_ms = state.last_seen_board_wall_ms and string.format("%d", math.floor(state.last_seen_board_wall_ms)) or nil,
		fetched_vanilla_id = state.cache_vanilla_id or "",
		fetched_vanilla_expiry_ms = state.cache_vanilla_expiry_ms and string.format("%d", math.floor(state.cache_vanilla_expiry_ms)) or "",
	}
end

local function _mission_insert_sql(mission, updated_at_ms)
	if type(mission) ~= "table" or type(mission.id) ~= "string" then
		return nil
	end

	local start = tonumber(mission.start) or tonumber(mission.start_server_time)

	if not start then
		return nil
	end

	local payload = json_lib and json_lib.encode and json_lib.encode(mission)

	if type(payload) ~= "string" then
		return nil
	end

	payload = string.gsub(payload, "[\r\n\t]", " ")

	local expiry = start + MISSION_LIFETIME_MS

	return string.format("INSERT OR REPLACE INTO missions (id, start, expiry, payload, updated_at_ms) VALUES ('%s', %d, %d, '%s', %d);\n", _sql_escape(mission.id), math.floor(start), math.floor(expiry), _sql_escape(payload), math.floor(updated_at_ms))
end

_write_db_cache = function (missions_to_upsert, meta_entries, prune_before_ms)
	local parts = {
		"CREATE TABLE IF NOT EXISTS missions (id TEXT PRIMARY KEY, start INTEGER, expiry INTEGER, payload TEXT NOT NULL, updated_at_ms INTEGER);\n",
		"CREATE TABLE IF NOT EXISTS meta (key TEXT PRIMARY KEY, value TEXT, updated_at_ms INTEGER);\n",
	}

	if prune_before_ms then
		parts[#parts + 1] = string.format("DELETE FROM missions WHERE expiry <= %d;\n", math.floor(prune_before_ms))
	end

	local now_wall_ms = _now_wall_ms()

	if missions_to_upsert then
		for _, mission in ipairs(missions_to_upsert) do
			local statement = _mission_insert_sql(mission, now_wall_ms)

			if statement then
				parts[#parts + 1] = statement
			end
		end
	end

	if meta_entries then
		local updated_at_ms = math.floor(now_wall_ms)

		for key, value in pairs(meta_entries) do
			if value ~= nil then
				parts[#parts + 1] = string.format("INSERT OR REPLACE INTO meta (key, value, updated_at_ms) VALUES ('%s', '%s', %d);\n", _sql_escape(key), _sql_escape(value), updated_at_ms)
			end
		end
	end

	return _run_sql(table.concat(parts))
end

local function _merge_raw_mission(mission)
	if type(mission) ~= "table" or type(mission.id) ~= "string" then
		return
	end

	for i, existing in ipairs(state.raw_missions) do
		if type(existing) == "table" and existing.id == mission.id then
			state.raw_missions[i] = mission

			return
		end
	end

	state.raw_missions[#state.raw_missions + 1] = mission
end

local function _finish_fetch(content, game_t)
	local ok, decoded = pcall(json_lib.decode, content)

	if not ok or type(decoded) ~= "table" then
		return false
	end

	local missions = decoded.missions or decoded

	if type(missions) ~= "table" then
		return false
	end

	local now_ms = _server_time_ms(game_t)
	local by_id = {}

	local function consider(mission)
		if _is_cache_relevant_mission(mission, now_ms) then
			by_id[mission.id] = mission
		end
	end

	for _, mission in ipairs(state.raw_missions) do
		consider(mission)
	end

	for _, mission in ipairs(missions) do
		consider(mission)
	end

	local merged = {}

	for _, mission in pairs(by_id) do
		merged[#merged + 1] = mission
	end

	state.raw_missions = merged
	state.fetch_error = false
	state.cache_fetched_at_ms = _now_wall_ms()
	state.last_seen_board_wall_ms = _now_wall_ms()
	state.cache_vanilla_id = state.vanilla_maelstrom_id or state.cache_vanilla_id
	state.cache_vanilla_expiry_ms = state.vanilla_maelstrom_expiry_ms or state.cache_vanilla_expiry_ms
	state.next_fetch_at = nil

	_write_db_cache(state.raw_missions, _current_cache_meta(), now_ms)

	return true
end

local function _poll_fetch(game_t)
	if not state.fetch_in_flight then
		return
	end

	if game_t - state.last_poll_at < 0.2 then
		return
	end

	state.last_poll_at = game_t

	local file = io_lib.open(FETCH_PATH, "rb")

	if file then
		local content = file:read("*a")
		file:close()

		if content and #content > 0 and _finish_fetch(content, game_t) then
			pcall(os_lib.remove, FETCH_PATH)
			state.fetch_in_flight = false

			return
		end
	end

	if game_t - state.fetch_started_at > FETCH_TIMEOUT then
		state.fetch_in_flight = false
		state.fetch_error = true
		state.next_fetch_at = game_t + FETCH_RETRY_INTERVAL
		pcall(os_lib.remove, FETCH_PATH)
	end
end

local function _mission_grid_enabled()
	if not get_mod then
		return false
	end

	local mission_grid = get_mod("MissionGrid")

	if not mission_grid then
		return false
	end

	if mission_grid.is_enabled then
		local ok, enabled = pcall(function ()
			return mission_grid:is_enabled()
		end)

		if ok and not enabled then
			return false
		end
	end

	return true
end

local function _mission_grid_slots(view)
	if not _mission_grid_enabled() then
		return nil
	end

	local ok, theme = pcall(function ()
		return view:_get_ui_theme()
	end)
	local slots = ok and theme and theme.slots

	if slots and slots.mg_maelstrom and type(slots.mg_maelstrom.position) == "table" then
		return slots
	end

	return nil
end

local function _sync_mission_scale(view, available)
	local scale = _mission_scale()

	for _, candidate in ipairs(available) do
		local widget = view._widgets_by_name[candidate.id]

		if widget then
			local current_scale = widget._maelstroomer_scale

			if current_scale == nil and scale == DEFAULT_MISSION_SCALE then
				widget._maelstroomer_scale = scale
			elseif current_scale ~= scale then
				local replaced = false

				if type(view._replace_mission_widget) == "function" and widget.content and widget.content.mission then
					local ok, result = pcall(view._replace_mission_widget, view, widget, widget.content.mission)
					replaced = ok and result
				end

				local new_widget = view._widgets_by_name[candidate.id]

				if replaced and new_widget then
					new_widget._maelstroomer_scale = scale
				else
					widget._maelstroomer_scale = scale
				end
			end
		end
	end
end

local function _display_missions(available)
	if _grid_sort_direction() ~= "desc" or #available < 2 then
		return available
	end

	-- Index 1 always stays in mg_maelstrom (the current hardest); reverse only the rest.
	local ordered = { available[1] }

	for i = #available, 2, -1 do
		ordered[#ordered + 1] = available[i]
	end

	return ordered
end

local function _apply_mission_layout(view, available, hardest_id)
	if not view or type(view._widgets_by_name) ~= "table" then
		return
	end

	local slots = _mission_grid_slots(view)
	local base_x, base_y = _mission_offset()
	local spacing = _mission_spacing()
	local grow_left = _mission_grow_left()
	local scale = _mission_scale()
	local hardest_widget

	for index, candidate in ipairs(available) do
		local widget = view._widgets_by_name[candidate.id]

		if widget then
			if candidate.id == hardest_id then
				hardest_widget = widget
			elseif not hardest_widget then
				hardest_widget = widget
			end

			local x, y

			if slots then
				local slot = index == 1 and slots.mg_maelstrom or slots.small[index - 1]

				if slot and type(slot.position) == "table" then
					x = slot.position[1]
					y = slot.position[2]
				end
			end

			if not x then
				local tile_width = widget.content and widget.content.size and widget.content.size[1] or (DEFAULT_TILE_WIDTH * scale)
				local step = (index - 1) * (tile_width + spacing)

				x = grow_left and (base_x - step) or (base_x + step)
				y = base_y
			end

			if widget.offset and (widget.offset[1] ~= x or widget.offset[2] ~= y) then
				widget.offset[1] = x
				widget.offset[2] = y
			end
		end
	end

	_update_label(view, hardest_widget)
end

local function _set_quickplay_tile_text(widget, header, subheader)
	local content = widget.content

	content.header_text = header
	content.static_header_text = header
	content.sub_header_text = subheader
	content.static_sub_header_text = subheader

	local style = widget.style
	local sub_style = style and style.static_sub_header_text

	if sub_style then
		sub_style.visible = subheader ~= nil
	end
end

local function _update_quickplay_widget_text(view)
	local widget = view and view._widgets_by_name and view._widgets_by_name.qp_mission_widget

	if not widget or not widget.content then
		return
	end

	local logic = view._mission_board_logic

	if _is_maelstrom_page(logic) then
		_set_quickplay_tile_text(widget, Localize(QUICKPLAY_HEADER_KEY), Localize(QUICKPLAY_SUBHEADER_KEY))

		return
	end

	local header = Localize("loc_mission_board_quickplay_header")
	local bonus_low, bonus_high

	if logic then
		bonus_low, bonus_high = logic:get_bonus_range("quickplay")
	end

	local subheader

	if bonus_low and bonus_high then
		local internal_bonus_text = bonus_low == bonus_high and tostring(bonus_low) or string.format("+%s%% - %s%%", bonus_low, bonus_high)

		subheader = Localize("loc_mission_board_card_bonus_text", true, {
			bonus_text = internal_bonus_text,
		})
	end

	_set_quickplay_tile_text(widget, header, subheader)
end

local function _element_view_is_maelstrom_page(element)
	local parent = element and element.parent

	if type(parent) ~= "function" then
		return false
	end

	local ok, view = pcall(parent, element)

	return ok and view ~= nil and _is_maelstrom_page(view._mission_board_logic)
end

local function _add_open_settings_legend_entry(view)
	local input_legend = view and view._element and view:_element("input_legend")

	if not input_legend or input_legend._maelstroomer_settings_entry_id then
		return
	end

	local entry_id = input_legend:add_entry("loc_maelstroomer_open_settings", OPEN_SETTINGS_ACTION, function (parent)
		return parent._mission_board_options == nil and not parent._is_loading
	end, function ()
		local dmf_mod = get_mod("DMF") or get_mod("dmf")

		if dmf_mod then
			pcall(function ()
				dmf_mod:set("options_menu_last_selected", "Maelstroomer")
			end)
		end

		Managers.ui:open_view("dmf_options_view", nil, nil, nil, nil, {
			can_exit = true,
		})
	end, "right_alignment")

	input_legend._maelstroomer_settings_entry_id = entry_id
end

local function _update_campaign_widget_visibility(view)
	local widget = view and view._widgets_by_name and view._widgets_by_name.campaign_playlist_upsell

	if widget then
		widget.visible = not _is_maelstrom_page(view._mission_board_logic)
	end
end

local function _restore_maelstrom_positions(view)
	if not view or type(view._mission_widgets) ~= "table" then
		return
	end

	local slots = _mission_grid_slots(view)
	local grid_slot = slots and slots.mg_maelstrom

	for _, widget in ipairs(view._mission_widgets) do
		local content = widget.content
		local mission = content and content.mission

		if type(mission) == "table" and mission.category == "maelstrom" and widget.offset then
			local position = grid_slot and grid_slot.position

			if type(position) ~= "table" then
				local slot = content.slot
				position = slot and slot.position
			end

			if type(position) == "table" then
				if widget.offset[1] ~= position[1] or widget.offset[2] ~= position[2] then
					widget.offset[1] = position[1]
					widget.offset[2] = position[2]
				end
			end
		end
	end
end

local function _capture_vanilla_maelstrom(logic)
	if not logic or type(logic._mission_data) ~= "table" then
		return
	end

	local options = _auric_options()

	for _, mission in ipairs(logic._mission_data) do
		if
			type(mission) == "table"
			and mission.category == "maelstrom"
			and tonumber(mission.challenge) == options.challenge
			and tonumber(mission.resistance) == options.resistance
			and state.injected[mission.id] ~= mission
		then
			state.vanilla_maelstrom_id = mission.id

			return
		end
	end
end

local function _refresh_probe_candidates(game_t)
	_maybe_request_fetch(game_t)

	local view = _active_mission_board_view()
	local logic = view and view._mission_board_logic
	local now_ms = _server_time_ms(game_t)
	local available = _available_missions(logic, now_ms)
	local candidates = {}

	for _, mission in ipairs(available) do
		if _is_probe_combo_enabled(mission) then
			candidates[#candidates + 1] = mission
		end
	end

	return candidates
end

local function _run_probe_fallback(probe)
	local game_t = _game_time()
	local candidates = _refresh_probe_candidates(game_t)
	local best = candidates[1]
	local stage_index
	local tries_so_far

	if probe and probe.fallback_stage then
		local previous_stage = probe.fallback_stage
		local previous_tries = probe.fallback_tries or 0
		local previous_mode = _fallback_stage_mode(previous_stage)
		local previous_limit = _fallback_stage_retries(previous_stage)

		if
			(previous_mode == "probe_best_match" or previous_mode == "restart_probe")
			and (previous_limit == -1 or previous_tries < previous_limit)
		then
			stage_index = previous_stage
			tries_so_far = previous_tries
		else
			stage_index = previous_stage + 1
			tries_so_far = 0
		end
	else
		stage_index = 1
		tries_so_far = 0
	end

	local queue_region = _preferred_mission_region() or (probe and probe.region)
	local party_manager = Managers.party_immaterium

	while stage_index <= FALLBACK_STAGE_COUNT do
		local mode = _fallback_stage_mode(stage_index)
		local retries = _fallback_stage_retries(stage_index)

		if retries == 0 then
			stage_index = stage_index + 1
			tries_so_far = 0
		else
			tries_so_far = tries_so_far + 1

			if mode == "none" then
				_show_notice(PROBE_NONE_KEY)

				return
			elseif mode == "probe_best_match" or mode == "restart_probe" then
				local restart_candidates

				if mode == "probe_best_match" then
					if best then
						restart_candidates = { best }
					end
				elseif #candidates > 0 then
					restart_candidates = candidates
				end

				if restart_candidates then
					local regions = _probe_regions()

					state.probe = {
						active = true,
						candidates = restart_candidates,
						index = 1,
						regions = regions,
						region_index = 1,
						region = regions[1],
						timeout = _probe_timeout(),
						phase = "idle",
						started_at = game_t,
						fallback_stage = stage_index,
						fallback_tries = tries_so_far,
					}

					return
				end

				stage_index = stage_index + 1
				tries_so_far = 0
			else
				local mission_id
				local private_match = false

				if mode == "solo_hardest" then
					if best then
						mission_id = best.id
						private_match = false
					end
				elseif mode == "vanilla_maelstrom" then
					mission_id = state.vanilla_maelstrom_id
				end

				if party_manager and mission_id then
					local ok = pcall(function ()
						party_manager:wanted_mission_selected(mission_id, private_match, _region_arg(queue_region))
					end)

					if ok then
						return
					end
				end

				stage_index = stage_index + 1
				tries_so_far = 0
			end
		end
	end

	_show_notice(PROBE_NONE_KEY)
end

_show_notice = function (localization_key, format_arg_key)
	local text

	if format_arg_key then
		text = Localize(localization_key, Localize(format_arg_key))
	else
		text = Localize(localization_key)
	end

	Managers.event:trigger("event_add_notification_message", "default", text, nil, UISoundEvents.notification_matchmaking_failed)
end

local function _stop_probe(notice_key)
	if not state.probe then
		return
	end

	state.probe = nil

	if notice_key then
		_show_notice(notice_key)
	end
end

mod:hook("PartyImmateriumManager", "cancel_matchmaking", function (func, self, ...)
	local probe = state.probe

	if probe and probe.active and not probe.timeout_triggered then
		_stop_probe(nil)
	end

	return func(self, ...)
end)

local function _advance_probe(game_t)
	local probe = state.probe

	if not probe then
		return
	end

	local regions = probe.regions or {}
	local region_count = #regions
	local region_index = probe.region_index or 1

	if region_count > 0 and region_index < region_count then
		probe.region_index = region_index + 1
		probe.region = regions[probe.region_index]
	else
		probe.region_index = 1
		probe.region = regions[1] or ""
		probe.index = probe.index + 1
	end

	probe.current_id = nil
	probe.phase = "idle"
	probe.started_at = game_t
	probe.timeout_triggered = false
	probe.cancel_started_at = nil
	probe.abort_started_at = nil
	probe.clear_started_at = nil
end

local function _start_current_probe_candidate(game_t)
	local probe = state.probe

	if not probe or not probe.active then
		return
	end

	local candidate = probe.candidates[probe.index]

	if not candidate then
		local failed_probe = state.probe
		_stop_probe(nil)
		_run_probe_fallback(failed_probe)

		return
	end

	local party_manager = Managers.party_immaterium

	if not party_manager then
		_stop_probe(PROBE_NONE_KEY)

		return
	end

	local party_state = party_manager:current_state()
	local game_state = party_manager:party_game_state() or {}
	local status = game_state.status

	if party_state ~= "none" or (status and status ~= "") then
		probe.phase = "waiting_clear_before_start"
		probe.clear_started_at = game_t

		return
	end

	local vote_state = party_manager:party_vote_state() or {}

	if vote_state.state == "ONGOING" then
		probe.phase = "waiting_clear_before_start"
		probe.clear_started_at = game_t

		return
	end

	local ok = pcall(function ()
		party_manager:wanted_mission_selected(candidate.id, false, _region_arg(probe.region))
	end)

	if not ok then
		_advance_probe(game_t)

		return
	end

	probe.current_id = candidate.id
	probe.started_at = game_t
	probe.timeout_triggered = false
	probe.phase = "starting"
end

local function _start_probe_loop(view)
	if state.probe and state.probe.active then
		return true
	end

	local logic = view and view._mission_board_logic
	local now_ms = _server_time_ms(_game_time())
	local available = _available_missions(logic, now_ms)

	if #available == 0 then
		_show_notice(PROBE_EMPTY_KEY)

		return false
	end

	local probe_candidates = {}

	for _, mission in ipairs(available) do
		if _is_probe_combo_enabled(mission) then
			probe_candidates[#probe_candidates + 1] = mission
		end
	end

	if #probe_candidates == 0 then
		_show_notice(PROBE_EMPTY_ENABLED_KEY)

		return false
	end

	local game_t = _game_time()
	local regions = _probe_regions()

	state.probe = {
		active = true,
		candidates = probe_candidates,
		index = 1,
		regions = regions,
		region_index = 1,
		region = regions[1],
		timeout = _probe_timeout(),
		phase = "idle",
		started_at = game_t,
	}

	_start_current_probe_candidate(game_t)

	return true
end

local function _update_probe(game_t)
	local probe = state.probe

	if not probe or not probe.active then
		return
	end

	local party_manager = Managers.party_immaterium

	if not party_manager then
		_stop_probe(PROBE_NONE_KEY)

		return
	end

	local game_state = party_manager:party_game_state() or {}
	local status = game_state.status or ""
	local matchmaking = game_state.matchmaking or {}
	local party_state = party_manager:current_state()
	local phase = probe.phase

	if phase == "idle" then
		_start_current_probe_candidate(game_t)

		return
	end

	if phase == "waiting_clear_before_start" then
		if party_state == "none" and status == "" and (party_manager:party_vote_state() or {}).state ~= "ONGOING" then
			probe.phase = "idle"
			_start_current_probe_candidate(game_t)
		elseif game_t - (probe.clear_started_at or game_t) > 2 then
			probe.phase = "aborting"
			probe.abort_started_at = game_t
			pcall(function ()
				party_manager:leave_party()
			end)
		end

		return
	end

	if phase == "starting" or phase == "waiting" then
		if status == "GAME_SESSION_IN_PROGRESS" then
			local elapsed = game_t - probe.started_at

			if probe.timeout_triggered or elapsed >= probe.timeout then
				probe.timeout_triggered = true
				probe.phase = "aborting"
				probe.abort_started_at = game_t
				pcall(function ()
					party_manager:leave_party()
				end)
			else
				-- Matched within the probe window: this is a live/joinable game or another player;
				-- let normal mission boot proceed.
				state.probe = nil
			end

			return
		end

		if phase == "starting" then
			if party_state == "matchmaking" or status == "MATCHMAKING_IN_PROGRESS" then
				probe.phase = "waiting"
			elseif game_t - probe.started_at >= 0.5 and party_state == "none" and status == "" then
				_advance_probe(game_t)

				return
			end
		elseif phase == "waiting" then
			if matchmaking.matchmaking_status == "FAILED" or status == "" then
				if party_state == "none" and status == "" then
					_advance_probe(game_t)

					return
				end

				probe.phase = "waiting_clear_after_fail"
				probe.clear_started_at = game_t

				return
			end
		end

		if game_t - probe.started_at >= probe.timeout and not probe.timeout_triggered then
			probe.timeout_triggered = true
			probe.phase = "cancelling"
			probe.cancel_started_at = game_t

			pcall(function ()
				party_manager:cancel_matchmaking()
			end)
		end

		return
	end

	if phase == "cancelling" then
		if status == "GAME_SESSION_IN_PROGRESS" then
			probe.phase = "aborting"
			probe.abort_started_at = game_t
			pcall(function ()
				party_manager:leave_party()
			end)
		elseif party_state == "none" and status == "" then
			_advance_probe(game_t)
		elseif game_t - (probe.cancel_started_at or game_t) > 2 then
			probe.phase = "aborting"
			probe.abort_started_at = game_t
			pcall(function ()
				party_manager:leave_party()
			end)
		end

		return
	end

	if phase == "waiting_clear_after_fail" then
		if party_state == "none" and status == "" then
			_advance_probe(game_t)
		elseif game_t - (probe.clear_started_at or game_t) > 2 then
			probe.phase = "aborting"
			probe.abort_started_at = game_t
			pcall(function ()
				party_manager:leave_party()
			end)
		end

		return
	end

	if phase == "aborting" then
		if party_state == "none" and status == "" then
			_advance_probe(game_t)
		elseif game_t - (probe.abort_started_at or game_t) > 4 then
			local failed_probe = state.probe
			_stop_probe(nil)
			_run_probe_fallback(failed_probe)
		end

		return
	end
end

local function _clear_active_view()
	local view = _active_mission_board_view()
	local logic = view and view._mission_board_logic

	_hide_label_widget(view)
	_remove_stale_injected(logic, {})
	state.last_view = nil
	state.applied_signature = nil
	state.available_ids = {}
end

mod:hook("MissionBoardView", "_create_mission_widget_from_mission", function (func, self, mission, blueprint_name, ...)
	local widget = func(self, mission, blueprint_name, ...)

	if mod:is_enabled() and widget and type(mission) == "table" and mission.category == "maelstrom" then
		local designator = _mission_designator(mission)

		if designator then
			local content = widget.content
			local style = widget.style

			if content then
				if content.mission_type_banner_text ~= nil then
					content.mission_type_banner_text = designator
				end

				if content.banner_text ~= nil then
					content.banner_text = designator
				end
			end

			local banner_text_style = style and style.mission_type_banner_text

			if banner_text_style then
				local ok, width = pcall(function ()
					local Text = require("scripts/utilities/ui/text")

					return Text.text_size(self._ui_renderer, designator, banner_text_style, { 1000, 2000 })
				end)

				if ok and width then
					banner_text_style.size = banner_text_style.size or {}
					banner_text_style.size[1] = width + 26

					local banner_style = style.mission_type_banner

					if banner_style then
						banner_style.size = banner_style.size or {}
						banner_style.size[1] = width + 46
					end
				end
			end
		end
	end

	return widget
end)

mod:hook("MissionBoardView", "_update_mission_widgets", function (func, self, t, ...)
	if mod:is_enabled() and type(self._mission_widgets) == "table" and type(self._filtered_missions) == "table" then
		for _, widget in ipairs(self._mission_widgets) do
			local content = widget.content
			local mission_id = content and content.mission_id
			local mission = mission_id and self._filtered_missions[mission_id]

			if mission and content.mission ~= mission then
				content.mission = mission
				content.start_game_time = mission.start_game_time
				content.expiry_game_time = mission.expiry_game_time
			end
		end
	end

	return func(self, t, ...)
end)

mod:hook("MissionBoardView", "_widget_from_blueprint", function (func, self, widget_id, blueprint_setting_name, mission_data, creation_context, ...)
	if not mod:is_enabled() or type(mission_data) ~= "table" or mission_data.category ~= "maelstrom" then
		return func(self, widget_id, blueprint_setting_name, mission_data, creation_context, ...)
	end

	local logic = self._mission_board_logic

	if not _is_maelstrom_page(logic) or not state.available_ids[mission_data.id] then
		return func(self, widget_id, blueprint_setting_name, mission_data, creation_context, ...)
	end

	local scale = _mission_scale()

	if scale == DEFAULT_MISSION_SCALE then
		local widget, width, height = func(self, widget_id, blueprint_setting_name, mission_data, creation_context, ...)

		if widget then
			widget._maelstroomer_scale = scale
		end

		return widget, width, height
	end

	local multipliers = MissionBoardViewSettings and MissionBoardViewSettings.mission_widgets_size_multipliers

	if not multipliers then
		return func(self, widget_id, blueprint_setting_name, mission_data, creation_context, ...)
	end

	local previous = multipliers.maelstrom

	multipliers.maelstrom = scale

	local ok, widget, width, height = pcall(func, self, widget_id, blueprint_setting_name, mission_data, creation_context, ...)

	multipliers.maelstrom = previous

	if not ok then
		error(widget)
	end

	if widget then
		widget._maelstroomer_scale = scale

		local content = widget.content

		if content and type(content.size) == "table" then
			content.size[1] = content.size[1] * scale
			content.size[2] = content.size[2] * scale
		end
	end

	return widget, width, height
end)

local function _mission_is_in_data(logic, mission)
	local mission_data = logic and logic._mission_data

	if type(mission_data) ~= "table" then
		return false
	end

	for _, data_mission in ipairs(mission_data) do
		if data_mission == mission then
			return true
		end
	end

	return false
end

mod:hook("MissionBoardViewLogic", "refresh_filtered_missions", function (func, self)
	if not mod:is_enabled() then
		return func(self)
	end

	_ensure_maelstrom_page(self)

	local game_t = _game_time()
	local now_ms = _server_time_ms(game_t)
	local is_maelstrom_page = _is_maelstrom_page(self)
	local filtered = self._filtered_missions

	if not is_maelstrom_page and type(filtered) == "table" then
		for mission_id, mission in pairs(filtered) do
			if state.injected[mission_id] or not _mission_is_in_data(self, mission) then
				filtered[mission_id] = nil
			end
		end
	end

	local result = func(self)
	local available = _available_missions(self, now_ms)
	local missions_by_id = _ensure_mission_data(self, available, game_t)
	_capture_vanilla_maelstrom(self)
	local available_ids = {}

	for _, candidate in ipairs(available) do
		available_ids[candidate.id] = true
	end

	state.available_ids = available_ids

	if type(filtered) == "table" then
		if is_maelstrom_page then
			table.clear(filtered)

			for _, candidate in ipairs(available) do
				local mission = missions_by_id[candidate.id]

				if mission then
					filtered[mission.id] = mission
				end
			end
		else
			for mission_id in pairs(state.injected) do
				filtered[mission_id] = nil
			end
		end
	end

	return result
end)

local function _process_board_missions(missions, game_t)
	_ensure_cache_loaded()

	local options = _auric_options()
	local vanilla_id = nil
	local vanilla_mission = nil
	local vanilla_expiry_server = nil
	local vanilla_expiry_game = nil
	local vanilla_start = nil

	if type(missions) == "table" then
		for _, mission in ipairs(missions) do
			if
				type(mission) == "table"
				and mission.category == "maelstrom"
				and tonumber(mission.challenge) == options.challenge
				and tonumber(mission.resistance) == options.resistance
			then
				local expiry = tonumber(mission.expiry_game_time)
				local start = tonumber(mission.start_server_time) or tonumber(mission.start) or 0

				if not vanilla_start or start >= vanilla_start then
					vanilla_start = start
					vanilla_id = mission.id
					vanilla_mission = mission
					vanilla_expiry_server = tonumber(mission.expiry_server_time) or tonumber(mission.expiry)
					vanilla_expiry_game = expiry
				end
			end
		end
	end

	if vanilla_id then
		state.vanilla_maelstrom_id = vanilla_id
		state.vanilla_maelstrom_expiry_ms = vanilla_expiry_server
		state.vanilla_maelstrom_expiry_game_time = vanilla_expiry_game
	end

	local now_wall_ms = _now_wall_ms()
	local now_server_ms = _server_time_ms(game_t)

	_prune_raw_missions(now_server_ms)

	local cache_valid, fetch_reason_key = _cache_validity(now_server_ms, vanilla_mission)

	state.needs_fetch = not cache_valid
	state.needs_fetch_reason_key = fetch_reason_key

	if cache_valid then
		if vanilla_mission then
			_merge_raw_mission(vanilla_mission)
		end

		if vanilla_id then
			state.cache_vanilla_id = vanilla_id
			state.cache_vanilla_expiry_ms = vanilla_expiry_server
		end

		state.last_seen_board_wall_ms = now_wall_ms
		_write_db_cache(vanilla_mission and { vanilla_mission } or nil, _current_cache_meta(), now_server_ms)
	end
end

mod:hook("MissionBoardViewLogic", "_on_missions_data_fetch_success", function (func, self, results)
	local previous_page_index = self._page_index
	local previous_requested_page_index = self._requested_page_index

	-- Capture the vanilla board state and its short rotation timer before
	-- refresh_filtered_missions extends mission expiry to 190 minutes.
	if mod:is_enabled() then
		local results_first = type(results) == "table" and results[1]
		local missions = type(results_first) == "table" and results_first.missions or nil

		_process_board_missions(missions, _game_time())
	end

	local result = func(self, results)

	if mod:is_enabled() then
		_ensure_maelstrom_page(self)

		local pages = self._page_settings
		local target = previous_requested_page_index or previous_page_index

		if target and pages and pages[target] and pages[target].name == PAGE_NAME and self:page_is_unlocked(target) then
			self._page_index = target
			self._requested_page_index = nil
		end

		self:refresh_filtered_missions()
	end

	return result
end)

mod:hook("MissionBoardView", "_setup_view_elements", function (func, self, ...)
	local result = func(self, ...)

	if mod:is_enabled() then
		_add_open_settings_legend_entry(self)
	end

	return result
end)

mod:hook("MissionBoardView", "_set_quickplay_widget", function (func, self, ...)
	local widget = func(self, ...)

	if mod:is_enabled() then
		_update_quickplay_widget_text(self)
	end

	return widget
end)

mod:hook("MissionBoardView", "_open_current_page", function (func, self, ...)
	local result = func(self, ...)

	if mod:is_enabled() then
		_update_quickplay_widget_text(self)
		_update_campaign_widget_visibility(self)
	end

	return result
end)

mod:hook("ViewElementMissionBoardMissionLocation", "_update_mission_location", function (func, self, mission, ...)
	local result = func(self, mission, ...)

	if mod:is_enabled() then
		local ok, parent = pcall(self.parent, self)
		local logic = ok and parent and parent._mission_board_logic

		if _is_maelstrom_page(logic) and type(mission) == "table" and mission.category == "maelstrom" then
			local filtered_missions = parent._filtered_missions
			local filtered = filtered_missions and filtered_missions[mission.id]

			if filtered then
				local timer_bar = self._widgets_by_name and self._widgets_by_name.large_timer_bar

				if timer_bar and timer_bar.content then
					timer_bar.content.start_game_time = filtered.start_game_time
					timer_bar.content.expiry_game_time = filtered.expiry_game_time
				end
			end
		end

		if mission == "qp_mission_widget" and _element_view_is_maelstrom_page(self) then
			local widget = self._widgets_by_name and self._widgets_by_name.mission_area_info

			if widget and widget.content then
				widget.content.mission_title = Localize(QUICKPLAY_HEADER_KEY)
				widget.content.mission_sub_title = Localize(QUICKPLAY_ZONE_KEY)
			end
		end
	end

	return result
end)

mod:hook("ViewElementMissionBoardObjectivesInfo", "_update_mission_objective_info_panel", function (func, self, mission, ...)
	local result = func(self, mission, ...)

	if mod:is_enabled() and mission == "qp_mission_widget" and _element_view_is_maelstrom_page(self) then
		for _, widget in ipairs(self._objectives_tabs or {}) do
			local content = widget.content

			if content and content.tab_id == "main_objective" then
				content.objectives_panel_title = Localize(QUICKPLAY_PANEL_TITLE_KEY)
				content.objectives_panel_sub_title = Localize(QUICKPLAY_ZONE_KEY)
			end
		end
	end

	return result
end)

mod:hook("ViewElementMissionBoardObjectivesInfo", "_update_mission_objective_info", function (func, self, mission, ...)
	local result = func(self, mission, ...)

	if mod:is_enabled() and mission == "qp_mission_widget" and _element_view_is_maelstrom_page(self) then
		if type(self._reward_widgets) == "table" then
			table.clear(self._reward_widgets)
		end

		local info = self._widgets_by_name and self._widgets_by_name.mission_objective_info

		if info and info.content then
			info.content.objective_description = Localize(QUICKPLAY_DESCRIPTION_KEY)
			info.content.is_quickplay_mission = true
		end
	end

	return result
end)

mod:hook("MissionBoardViewLogic", "get_threat_level_progress", function (func, self, ...)
	local result = func(self, ...)

	if result and mod:is_enabled() and _is_maelstrom_page(self) then
		result.progress = 1
	end

	return result
end)

mod:hook("MissionBoardView", "_callback_start_selected_mission", function (func, self, ...)
	if mod:is_enabled() and self._selected_mission_id == "qp_mission_widget" and _is_maelstrom_page(self._mission_board_logic) then
		if _start_probe_loop(self) then
			if Managers.narrative and Managers.narrative.complete_event and Managers.narrative.EVENTS then
				pcall(function ()
					if Managers.narrative:complete_event(Managers.narrative.EVENTS.mission_board) and PlayerVOStoryStage then
						PlayerVOStoryStage.refresh_hub_story_stage()
					end
				end)
			end

			self:_play_sound(UISoundEvents.mission_board_start_mission)
			Managers.ui:close_view(self.view_name)
		end

		return
	end

	return func(self, ...)
end)

mod:hook("PartyImmateriumManager", "_mission_matchmaking_aborted", function (func, self, reason)
	if state.probe and state.probe.active then
		return
	end

	return func(self, reason)
end)

local function _background_board_poll_enabled()
	return _setting("background_board_polling", true)
end

local function _update_background_board_poll(game_t)
	if not _background_board_poll_enabled() then
		state.background_poll_initialized = false
		state.background_poll_next_at = nil

		return
	end

	if not state.background_poll_initialized then
		state.background_poll_initialized = true
		state.background_poll_next_at = game_t + BACKGROUND_BOARD_POLL_INITIAL_DELAY
	end

	if state.background_poll_in_flight then
		if state.background_poll_started_at and game_t - state.background_poll_started_at > BACKGROUND_BOARD_POLL_TIMEOUT then
			state.background_poll_request_id = state.background_poll_request_id + 1
			state.background_poll_in_flight = false
			state.background_poll_started_at = nil
			state.background_poll_next_at = game_t + BACKGROUND_BOARD_POLL_RETRY_INTERVAL
		end

		return
	end

	if not state.background_poll_next_at or game_t < state.background_poll_next_at then
		return
	end

	local data_service = Managers.data_service
	local mission_board = data_service and data_service.mission_board

	if not mission_board or type(mission_board.fetch) ~= "function" then
		state.background_poll_next_at = game_t + BACKGROUND_BOARD_POLL_RETRY_INTERVAL

		return
	end

	state.background_poll_request_id = state.background_poll_request_id + 1
	local request_id = state.background_poll_request_id

	state.background_poll_in_flight = true
	state.background_poll_started_at = game_t
	state.background_poll_next_at = nil

	local ok = pcall(function ()
		mission_board:fetch(nil, 1):next(function (data)
			if state.background_poll_request_id ~= request_id then
				return
			end

			state.background_poll_in_flight = false
			state.background_poll_started_at = nil

			if not mod:is_enabled() or not _background_board_poll_enabled() then
				return
			end

			local now_t = _game_time()

			if type(data) ~= "table" then
				state.background_poll_next_at = now_t + BACKGROUND_BOARD_POLL_RETRY_INTERVAL

				return
			end

			_process_board_missions(data.missions, now_t)

			local delay = BACKGROUND_BOARD_POLL_RETRY_INTERVAL
			local refresh_at = tonumber(data.refreshAt)

			if refresh_at then
				delay = (refresh_at - _server_time_ms(now_t)) / 1000 + BACKGROUND_BOARD_POLL_SLACK
			else
				local expiry_game_time = tonumber(data.expiry_game_time)

				if expiry_game_time then
					delay = expiry_game_time - now_t + BACKGROUND_BOARD_POLL_SLACK
				end
			end

			state.background_poll_next_at = now_t + math.max(BACKGROUND_BOARD_POLL_MIN_DELAY, delay)
		end):catch(function ()
			if state.background_poll_request_id ~= request_id then
				return
			end

			state.background_poll_in_flight = false
			state.background_poll_started_at = nil
			state.background_poll_next_at = _game_time() + BACKGROUND_BOARD_POLL_RETRY_INTERVAL
		end)
	end)

	if not ok then
		state.background_poll_in_flight = false
		state.background_poll_started_at = nil
		state.background_poll_next_at = game_t + BACKGROUND_BOARD_POLL_RETRY_INTERVAL
	end
end

mod.update = function (dt)
	if not mod:is_enabled() then
		return
	end

	local game_t = _game_time()
	local now_ms = _server_time_ms(game_t)

	_ensure_cache_loaded()
	_poll_fetch(game_t)
	_update_background_board_poll(game_t)

	if state.probe and state.probe.active then
		_update_probe(game_t)
	end

	local view = _active_mission_board_view()

	if view or (state.probe and state.probe.active) or _background_board_poll_enabled() then
		_maybe_request_fetch(game_t)
	end

	if not view then
		state.last_view = nil
		state.applied_signature = nil

		return
	end

	if state.last_view ~= view then
		state.last_view = view
		state.applied_signature = nil
	end

	local logic = view._mission_board_logic

	if logic then
		_ensure_maelstrom_page(logic)
		_capture_vanilla_maelstrom(logic)
	end

	local available = _available_missions(logic, now_ms)
	local signature = _available_signature(available)

	if logic and state.applied_signature ~= signature then
		state.applied_signature = signature
		logic:refresh_filtered_missions()
		available = _available_missions(logic, now_ms)
	end

	_update_quickplay_widget_text(view)
	_update_campaign_widget_visibility(view)

	if not _is_maelstrom_page(logic) then
		_hide_label_widget(view)
		_restore_maelstrom_positions(view)

		return
	end

	local available_ids = {}

	for _, candidate in ipairs(available) do
		available_ids[candidate.id] = true
	end

	state.available_ids = available_ids

	_sync_mission_scale(view, available)
	local hardest_id = available[1] and available[1].id
	_apply_mission_layout(view, _display_missions(available), hardest_id)
end

mod.on_enabled = function ()
	state.applied_signature = nil
end

mod.on_disabled = function ()
	_stop_probe(nil)
	_clear_active_view()
end
