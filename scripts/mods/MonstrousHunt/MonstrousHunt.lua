local mod = get_mod("MonstrousHunt")
local MonstrousHunt = mod:io_dofile("MonstrousHunt/scripts/mods/MonstrousHunt/monstrous_hunt")

local CircumstanceTemplates = require("scripts/settings/circumstance/circumstance_templates")
local DangerSettings = require("scripts/settings/difficulty/danger_settings")
local MissionTemplates = require("scripts/settings/mission/mission_templates")
local MissionBoard = require("scripts/backend/mission_board")
local MissionBoardViewSettings = require("scripts/ui/views/mission_board_view/mission_board_view_settings")

local MISSION_LIFETIME_MS = 190 * 60 * 1000
local MAX_MISSIONS = 2
local DEFAULT_MISSION_COUNT = 2
local DEFAULT_MISSION_SPACING = 115
local DEFAULT_TILE_WIDTH = 72
local FETCH_INTERVAL = 120
local FETCH_RETRY_INTERVAL = 30
local FETCH_TIMEOUT = 25
local FETCH_URL = "https://darktide-mission.otwako.dev/raw_missions"
local DEFAULT_MISSION_X = 1000
local DEFAULT_MISSION_Y = 350
local DEFAULT_LABEL_OFFSET_X = 15
local DEFAULT_LABEL_OFFSET_Y = -80
local DEFAULT_MISSION_SCALE = 1
local DEFAULT_LABEL_SCALE = 2
local LABEL_WIDGET_PREFIX = "monstrous_hunt_label_"
local LABEL_FONT_SIZE = 14

local ModsLua = rawget(_G, "Mods") and Mods.lua or {}
local io_lib = ModsLua.io or rawget(_G, "io")
local os_lib = ModsLua.os or rawget(_G, "os")
local json_lib = rawget(_G, "cjson")

local PROFILES = {
	{
		key = "monstrous",
		setting_prefix = "",
		mutator = "mutator_monster_specials",
		label_text = "Monstrous",
		defaults = {
			mission_count = 2,
			mission_spacing = 115,
			mission_scale = 1,
			mission_grow_left = true,
			mission_x = 1000,
			mission_y = 350,
			label_offset_x = 15,
			label_offset_y = -80,
			label_scale = 2,
		},
		raw_candidates = {},
	},
	{
		key = "scab",
		setting_prefix = "scab_",
		mutator = "mutator_only_traitor_guard_faction",
		label_text = "Scab Only",
		defaults = {
			mission_count = 2,
			mission_spacing = 115,
			mission_scale = 1,
			mission_grow_left = true,
			mission_x = 1000,
			mission_y = 570,
			label_offset_x = 15,
			label_offset_y = -80,
			label_scale = 2,
		},
		raw_candidates = {},
	},
}

local state = {
	injected = {},
	applied_signature = nil,
	last_view = nil,
	owner_scale_by_id = {},
	fetch_in_flight = false,
	fetch_started_at = 0,
	last_fetch_at = -math.huge,
	last_poll_at = 0,
	fetch_error = false,
}

local function _normalize_dir(path)
	if not path or path == "" then
		return "."
	end

	return string.gsub(path, "[\\/]+$", "")
end

local function _fetch_path()
	local temp_dir = os_lib and os_lib.getenv and (os_lib.getenv("TEMP") or os_lib.getenv("TMP"))

	return _normalize_dir(temp_dir) .. "/MonstrousHunt_missions.json"
end

local FETCH_PATH = _fetch_path()

local function _game_time()
	return Managers.time and Managers.time:time("main") or 0
end

local function _server_time_ms(game_t)
	if Managers.backend and Managers.backend.get_server_time then
		return Managers.backend:get_server_time(game_t)
	end

	return (os_lib and os_lib.time and os_lib.time() or 0) * 1000
end

local function _auric_options()
	local challenge, resistance = 5, 5

	for _, difficulty in ipairs(DangerSettings.danger_levels or {}) do
		if difficulty.name == "auric" then
			challenge = difficulty.challenge
			resistance = difficulty.resistance

			break
		end
	end

	return {
		challenge = challenge,
		resistance = resistance,
		lifetime_ms = MISSION_LIFETIME_MS,
	}
end

local function _has_mutator(circumstance_code, mutator_name)
	if type(circumstance_code) ~= "string" then
		return false
	end

	local template = CircumstanceTemplates[circumstance_code]

	if type(template) ~= "table" or type(template.mutators) ~= "table" then
		return false
	end

	for _, mutator in pairs(template.mutators) do
		if mutator == mutator_name then
			return true
		end
	end

	return false
end

local function _select_options(profile)
	local options = _auric_options()

	options.matches_modifier = function (circumstance_code)
		return _has_mutator(circumstance_code, profile.mutator)
	end
	options.is_valid = function (mission)
		return type(mission.map) == "string"
			and MissionTemplates[mission.map] ~= nil
			and mission.category == "maelstrom"
	end

	return options
end

local function _profile_setting(profile, name)
	local value = mod:get(profile.setting_prefix .. name)

	if value == nil and profile.defaults then
		return profile.defaults[name]
	end

	return value
end

local function _mission_count(profile)
	local count = tonumber(_profile_setting(profile, "mission_count")) or DEFAULT_MISSION_COUNT
	count = math.floor(count)

	if count < 1 then
		return 1
	end

	if count > MAX_MISSIONS then
		return MAX_MISSIONS
	end

	return count
end

local function _mission_offset(profile)
	local x = tonumber(_profile_setting(profile, "mission_x")) or DEFAULT_MISSION_X
	local y = tonumber(_profile_setting(profile, "mission_y")) or DEFAULT_MISSION_Y

	return x, y
end

local function _mission_spacing(profile)
	local spacing = tonumber(_profile_setting(profile, "mission_spacing")) or DEFAULT_MISSION_SPACING

	if spacing < 0 then
		return 0
	end

	return spacing
end

local function _mission_grow_left(profile)
	local grow_left = _profile_setting(profile, "mission_grow_left")

	if grow_left == nil then
		return true
	end

	return grow_left and true or false
end

local function _label_offset(profile)
	local x = tonumber(_profile_setting(profile, "label_offset_x")) or DEFAULT_LABEL_OFFSET_X
	local y = tonumber(_profile_setting(profile, "label_offset_y")) or DEFAULT_LABEL_OFFSET_Y

	return x, y
end

local function _mission_scale(profile)
	local scale = tonumber(_profile_setting(profile, "mission_scale")) or DEFAULT_MISSION_SCALE

	if scale <= 0 then
		return DEFAULT_MISSION_SCALE
	end

	return scale
end

local function _label_scale(profile)
	local scale = tonumber(_profile_setting(profile, "label_scale")) or DEFAULT_LABEL_SCALE

	if scale <= 0 then
		return DEFAULT_LABEL_SCALE
	end

	return scale
end

local function _label_widget_name(profile)
	return LABEL_WIDGET_PREFIX .. profile.key
end

local function _label_widget_definition(profile)
	local UIWidget = require("scripts/managers/ui/ui_widget")

	return UIWidget.create_definition({
		{
			pass_type = "text",
			style_id = "label",
			value = profile.label_text,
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

local function _ensure_label_widget(view, profile)
	local widgets_by_name = view and view._widgets_by_name
	local widgets = view and view._widgets

	if type(widgets_by_name) ~= "table" or type(widgets) ~= "table" then
		return nil
	end

	local widget_name = _label_widget_name(profile)
	local widget = widgets_by_name[widget_name]

	if widget then
		return widget
	end

	if type(view._create_widget) ~= "function" then
		return nil
	end

	local ok, created = pcall(view._create_widget, view, widget_name, _label_widget_definition(profile))

	if not ok or not created then
		return nil
	end

	created.content.visible = false
	widgets[#widgets + 1] = created

	return created
end

local function _hide_label_widgets(view)
	local widgets_by_name = view and view._widgets_by_name

	if type(widgets_by_name) ~= "table" then
		return
	end

	for _, profile in ipairs(PROFILES) do
		local widget = widgets_by_name[_label_widget_name(profile)]

		if widget and widget.content then
			widget.content.visible = false
		end
	end
end

local function _update_label(view, profile, profile_index, candidates, owner)
	local label_widget = _ensure_label_widget(view, profile)

	if not label_widget then
		return
	end

	local first_owned_candidate = nil

	for _, candidate in ipairs(candidates) do
		if owner[candidate.id] == profile_index then
			first_owned_candidate = candidate

			break
		end
	end

	local first_owned_widget = first_owned_candidate and view._widgets_by_name[first_owned_candidate.id]
	local visible = first_owned_widget ~= nil

	label_widget.content.visible = visible

	if not visible or not label_widget.offset then
		return
	end

	local base_x, base_y = _mission_offset(profile)
	local offset_x, offset_y = _label_offset(profile)
	local label_scale = _label_scale(profile)
	local font_size = LABEL_FONT_SIZE * label_scale
	local label_style = label_widget.style and label_widget.style.label

	if label_style and label_style.font_size ~= font_size then
		label_style.font_size = font_size
	end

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

local function _remove_stale_injected(logic, desired_ids)
	local remove_ids = {}

	for mission_id in pairs(state.injected) do
		if not (desired_ids and desired_ids[mission_id]) then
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

local function _prune_raw_candidates(profile, now_ms)
	local kept = {}
	local changed = false

	for _, candidate in ipairs(profile.raw_candidates) do
		local start = tonumber(candidate.start)

		if start and now_ms < start + MISSION_LIFETIME_MS then
			kept[#kept + 1] = candidate
		else
			changed = true
		end
	end

	if changed then
		profile.raw_candidates = kept
	end
end

local function _sort_candidates(a, b)
	local a_start = tonumber(a.start) or 0
	local b_start = tonumber(b.start) or 0

	if a_start ~= b_start then
		return a_start > b_start
	end

	return tostring(a.id) < tostring(b.id)
end

local function _effective_candidates(logic, now_ms, profile)
	_prune_raw_candidates(profile, now_ms)

	local by_id = {}

	for _, candidate in ipairs(profile.raw_candidates) do
		by_id[candidate.id] = candidate
	end

	-- The fetched list can lag the live board; include board missions too and keep
	-- the newest matches from both sources.
	if logic and type(logic._mission_data) == "table" then
		local options = _select_options(profile)
		local board_matches = MonstrousHunt.select_latest_many(logic._mission_data, now_ms, options, MAX_MISSIONS)

		for _, candidate in ipairs(board_matches) do
			by_id[candidate.id] = candidate
		end
	end

	local merged = {}

	for _, candidate in pairs(by_id) do
		merged[#merged + 1] = candidate
	end

	table.sort(merged, _sort_candidates)

	local result = {}
	local count = math.min(_mission_count(profile), #merged)

	for i = 1, count do
		result[i] = merged[i]
	end

	return result
end

local function _candidate_signature(candidates)
	local parts = {}

	for i = 1, #candidates do
		parts[i] = tostring(candidates[i].id)
	end

	return table.concat(parts, ",")
end

local function _all_profiles_signature(logic, now_ms)
	local parts = {}

	for _, profile in ipairs(PROFILES) do
		local candidates = _effective_candidates(logic, now_ms, profile)

		parts[#parts + 1] = profile.key .. ":" .. _candidate_signature(candidates) .. ":" .. tostring(_mission_count(profile))
	end

	return table.concat(parts, ";")
end

local function _page_matches_mission(logic, mission)
	if not logic or not logic.get_current_page then
		return false
	end

	local page = logic:get_current_page()
	local filter = page and page.filter

	if not filter then
		return false
	end

	if filter.challenge ~= mission.challenge or filter.resistance ~= mission.resistance then
		return false
	end

	if filter.category_whitelist then
		for _, category in ipairs(filter.category_whitelist) do
			if category == mission.category then
				return true
			end
		end

		return false
	end

	return true
end

local function _ensure_mission_for_logic(logic, candidate, game_t)
	local mission_data = logic and logic._mission_data

	if not candidate or type(mission_data) ~= "table" then
		return nil
	end

	local server_time_ms = _server_time_ms(game_t)
	local mission = _find_mission_data(logic, candidate.id)

	if mission then
		MonstrousHunt.extend_mission(mission, candidate.start, server_time_ms, game_t, MISSION_LIFETIME_MS)

		if state.injected[candidate.id] and state.injected[candidate.id] ~= mission then
			state.injected[candidate.id] = nil
		end
	else
		mission = MonstrousHunt.to_board_mission(candidate, server_time_ms, game_t, MISSION_LIFETIME_MS, MissionBoard.campaign_from_flags)

		if not mission then
			return nil
		end

		mission_data[#mission_data + 1] = mission
		state.injected[mission.id] = mission
	end

	if _page_matches_mission(logic, mission) then
		local filtered = logic._filtered_missions

		if type(filtered) == "table" then
			filtered[mission.id] = mission
		end
	end

	return mission
end

local function _request_fetch(game_t)
	if state.fetch_in_flight then
		return
	end

	if not (io_lib and io_lib.open and os_lib and os_lib.execute and json_lib and json_lib.decode) then
		state.fetch_error = true
		state.last_fetch_at = game_t

		return
	end

	pcall(os_lib.remove, FETCH_PATH)

	local command = string.format('start "" /b curl.exe -s -L -f --max-time 20 -o "%s" "%s"', FETCH_PATH, FETCH_URL)
	local ok = pcall(os_lib.execute, command)

	if not ok then
		state.fetch_error = true
		state.last_fetch_at = game_t

		return
	end

	state.fetch_in_flight = true
	state.fetch_started_at = game_t
	state.last_poll_at = 0
	state.last_fetch_at = game_t
end

local function _finish_fetch(content, game_t)
	local ok, decoded = pcall(json_lib.decode, content)

	if not ok or type(decoded) ~= "table" then
		return false
	end

	local now_ms = _server_time_ms(game_t)

	for _, profile in ipairs(PROFILES) do
		profile.raw_candidates = MonstrousHunt.select_latest_many(decoded, now_ms, _select_options(profile), MAX_MISSIONS)
	end

	state.fetch_error = false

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
		pcall(os_lib.remove, FETCH_PATH)
	end
end

local function _mission_scale_for_id(logic, mission_id)
	local mapped = state.owner_scale_by_id[mission_id]

	if mapped then
		return mapped
	end

	local scale = DEFAULT_MISSION_SCALE

	if logic then
		local now_ms = _server_time_ms(_game_time())

		for _, profile in ipairs(PROFILES) do
			local candidates = _effective_candidates(logic, now_ms, profile)

			for _, candidate in ipairs(candidates) do
				if candidate.id == mission_id then
					scale = _mission_scale(profile)

					break
				end
			end
		end
	end

	return scale
end

local function _sync_mission_scale(view, profile, candidates, owner, profile_index)
	local scale = _mission_scale(profile)

	for _, candidate in ipairs(candidates) do
		if owner[candidate.id] == profile_index then
			local widget = view._widgets_by_name[candidate.id]

			if widget then
				local current_scale = widget._monstrous_hunt_scale

				if current_scale == nil and scale == DEFAULT_MISSION_SCALE then
					widget._monstrous_hunt_scale = scale
				elseif current_scale ~= scale then
					local replaced = false

					if type(view._replace_mission_widget) == "function" and widget.content and widget.content.mission then
						local ok, result = pcall(view._replace_mission_widget, view, widget, widget.content.mission)
						replaced = ok and result
					end

					local new_widget = view._widgets_by_name[candidate.id]

					if replaced and new_widget then
						new_widget._monstrous_hunt_scale = scale
					else
						widget._monstrous_hunt_scale = scale
					end
				end
			end
		end
	end
end

local function _apply_candidate_offsets(view, profile, candidates, owner, profile_index)
	if not view or type(view._widgets_by_name) ~= "table" then
		return
	end

	local base_x, base_y = _mission_offset(profile)
	local spacing = _mission_spacing(profile)
	local grow_left = _mission_grow_left(profile)
	local mission_scale = _mission_scale(profile)
	local slot_index = 0

	for _, candidate in ipairs(candidates) do
		if owner[candidate.id] == profile_index then
			local widget = view._widgets_by_name[candidate.id]
			local tile_width = widget and widget.content and widget.content.size and widget.content.size[1] or (DEFAULT_TILE_WIDTH * mission_scale)
			local step = slot_index * (tile_width + spacing)
			local x = grow_left and (base_x - step) or (base_x + step)
			local y = base_y

			slot_index = slot_index + 1

			if widget and widget.offset then
				if widget.offset[1] ~= x or widget.offset[2] ~= y then
					widget.offset[1] = x
					widget.offset[2] = y
				end
			end
		end
	end
end

local function _clear_active_view()
	local view = _active_mission_board_view()
	local logic = view and view._mission_board_logic

	_hide_label_widgets(view)
	_remove_stale_injected(logic, {})
	state.last_view = nil
	state.applied_signature = nil
end

mod:hook("MissionBoardView", "_widget_from_blueprint", function (func, self, widget_id, blueprint_setting_name, mission_data, creation_context, ...)
	if not mod:is_enabled() or type(mission_data) ~= "table" or mission_data.category ~= "maelstrom" then
		return func(self, widget_id, blueprint_setting_name, mission_data, creation_context, ...)
	end

	local scale = _mission_scale_for_id(self._mission_board_logic, mission_data.id)
	local multipliers = MissionBoardViewSettings and MissionBoardViewSettings.mission_widgets_size_multipliers
	local widget, width, height

	if scale ~= DEFAULT_MISSION_SCALE and multipliers then
		local previous = multipliers.maelstrom

		multipliers.maelstrom = scale

		local ok, result_widget, result_width, result_height = pcall(func, self, widget_id, blueprint_setting_name, mission_data, creation_context, ...)

		multipliers.maelstrom = previous

		if not ok then
			error(result_widget)
		end

		widget, width, height = result_widget, result_width, result_height
	else
		widget, width, height = func(self, widget_id, blueprint_setting_name, mission_data, creation_context, ...)
	end

	if widget then
		widget._monstrous_hunt_scale = scale

		local content = widget.content

		if scale ~= DEFAULT_MISSION_SCALE and content and type(content.size) == "table" then
			content.size[1] = content.size[1] * scale
			content.size[2] = content.size[2] * scale
		end
	end

	return widget, width, height
end)

mod:hook("MissionBoardViewLogic", "refresh_filtered_missions", function (func, self)
	if not mod:is_enabled() then
		return func(self)
	end

	local game_t = _game_time()
	local now_ms = _server_time_ms(game_t)

	local result = func(self)
	local desired_ids = {}
	local all_candidates = {}

	for _, profile in ipairs(PROFILES) do
		local candidates = _effective_candidates(self, now_ms, profile)

		for _, candidate in ipairs(candidates) do
			desired_ids[candidate.id] = true
			all_candidates[#all_candidates + 1] = candidate
		end
	end

	_remove_stale_injected(self, desired_ids)

	if type(self._mission_data) == "table" then
		for _, candidate in ipairs(all_candidates) do
			_ensure_mission_for_logic(self, candidate, game_t)
		end
	end

	return result
end)

mod.update = function (dt)
	if not mod:is_enabled() then
		return
	end

	local game_t = _game_time()
	local now_ms = _server_time_ms(game_t)

	_poll_fetch(game_t)

	local view = _active_mission_board_view()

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

	if
		logic
		and not state.fetch_in_flight
		and (game_t - state.last_fetch_at) >= (state.fetch_error and FETCH_RETRY_INTERVAL or FETCH_INTERVAL)
	then
		_request_fetch(game_t)
	end

	local signature = _all_profiles_signature(logic, now_ms)

	if logic and state.applied_signature ~= signature then
		state.applied_signature = signature
		logic:refresh_filtered_missions()
	end

	local candidates_by_profile = {}
	local owner = {}
	local owner_scale_by_id = {}

	for profile_index, profile in ipairs(PROFILES) do
		local candidates = _effective_candidates(logic, now_ms, profile)

		candidates_by_profile[profile_index] = candidates

		-- A mission can carry both modifiers. Give each tile a single owner so the
		-- profile that does not own it does not leave a gap in its own row.
		for _, candidate in ipairs(candidates) do
			owner[candidate.id] = profile_index
		end
	end

	for profile_index, profile in ipairs(PROFILES) do
		local scale = _mission_scale(profile)

		for _, candidate in ipairs(candidates_by_profile[profile_index]) do
			if owner[candidate.id] == profile_index then
				owner_scale_by_id[candidate.id] = scale
			end
		end
	end

	state.owner_scale_by_id = owner_scale_by_id

	for profile_index, profile in ipairs(PROFILES) do
		local candidates = candidates_by_profile[profile_index]

		_sync_mission_scale(view, profile, candidates, owner, profile_index)
		_apply_candidate_offsets(view, profile, candidates, owner, profile_index)
		_update_label(view, profile, profile_index, candidates, owner)
	end
end

mod.on_enabled = function ()
	state.applied_signature = nil
end

mod.on_disabled = function ()
	_clear_active_view()
end

