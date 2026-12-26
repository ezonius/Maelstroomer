local mod = get_mod("MonstrousHunt")
local MonstrousHunt = mod:io_dofile("MonstrousHunt/scripts/mods/MonstrousHunt/monstrous_hunt")

local CircumstanceTemplates = require("scripts/settings/circumstance/circumstance_templates")
local DangerSettings = require("scripts/settings/difficulty/danger_settings")
local MissionTemplates = require("scripts/settings/mission/mission_templates")
local MissionBoard = require("scripts/backend/mission_board")
local UIWidget = require("scripts/managers/ui/ui_widget")

local MISSION_LIFETIME_MS = 190 * 60 * 1000
local FETCH_INTERVAL = 120
local FETCH_RETRY_INTERVAL = 30
local FETCH_TIMEOUT = 25
local FETCH_URL = "https://darktide-mission.otwako.dev/raw_missions"
local STATUS_WIDGET_NAME = "monstrous_hunt_status"
local DEFAULT_MISSION_X = 950
local DEFAULT_MISSION_Y = 450
local DEFAULT_STATUS_X = 0
local DEFAULT_STATUS_Y = 872

local ModsLua = rawget(_G, "Mods") and Mods.lua or {}
local io_lib = ModsLua.io or rawget(_G, "io")
local os_lib = ModsLua.os or rawget(_G, "os")
local json_lib = rawget(_G, "cjson")

local state = {
	raw_candidate = nil,
	candidate_rev = 0,
	applied_rev = -1,
	injected_ref = nil,
	injected_id = nil,
	fetch_in_flight = false,
	fetch_started_at = 0,
	last_fetch_at = -math.huge,
	last_poll_at = 0,
	parsed_once = false,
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

local function _is_monstrous_circumstance(code)
	if type(code) ~= "string" then
		return false
	end

	local template = CircumstanceTemplates[code]

	if type(template) ~= "table" or type(template.mutators) ~= "table" then
		return false
	end

	for _, mutator in pairs(template.mutators) do
		if mutator == "mutator_monster_specials" then
			return true
		end
	end

	return false
end

local function _select_options()
	local options = _auric_options()

	options.is_monstrous = _is_monstrous_circumstance
	options.is_valid = function (mission)
		return type(mission.map) == "string" and MissionTemplates[mission.map] ~= nil
	end

	return options
end

local function _active_mission_board_view()
	local ui = Managers.ui
	local view_handler = ui and ui._view_handler
	local active_views = view_handler and view_handler._active_views_data
	local entry = active_views and active_views.mission_board_view

	return entry and entry.instance
end

local function _remove_stale_injected(logic)
	local injected = state.injected_ref

	if injected and logic and type(logic._mission_data) == "table" then
		local mission_data = logic._mission_data

		for i = #mission_data, 1, -1 do
			if mission_data[i] == injected then
				table.remove(mission_data, i)
			end
		end
	end

	if injected and logic and type(logic._filtered_missions) == "table" then
		logic._filtered_missions[state.injected_id] = nil
	end

	state.injected_ref = nil
	state.injected_id = nil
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

local function _effective_candidate(logic, now_ms)
	local raw = state.raw_candidate

	if raw then
		local start = tonumber(raw.start)

		if not start or now_ms >= start + MISSION_LIFETIME_MS then
			state.raw_candidate = nil
			raw = nil
			state.candidate_rev = state.candidate_rev + 1
		end
	end

	-- Prefer whichever is newer: the fetched list can lag the live board by up to
	-- one backend poll, and keeping the older tile around on top of the new board
	-- mission is misleading.
	local board_best

	if logic and type(logic._mission_data) == "table" then
		board_best = MonstrousHunt.select_latest(logic._mission_data, now_ms, _select_options())
	end

	if raw and board_best then
		local raw_start = tonumber(raw.start) or 0
		local board_start = tonumber(board_best.start) or 0

		if board_start >= raw_start then
			return board_best
		end

		return raw
	elseif raw then
		return raw
	else
		return board_best
	end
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
	else
		mission = MonstrousHunt.to_board_mission(candidate, server_time_ms, game_t, MISSION_LIFETIME_MS, MissionBoard.campaign_from_flags)

		if not mission then
			return nil
		end

		mission_data[#mission_data + 1] = mission
		state.injected_ref = mission
		state.injected_id = mission.id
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
		state.parsed_once = true
		state.fetch_error = true
		state.last_fetch_at = game_t

		return
	end

	pcall(os_lib.remove, FETCH_PATH)

	local command = string.format('start "" /b curl.exe -s -L -f --max-time 20 -o "%s" "%s"', FETCH_PATH, FETCH_URL)
	local ok = pcall(os_lib.execute, command)

	if not ok then
		state.parsed_once = true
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
	local best = MonstrousHunt.select_latest(decoded, now_ms, _select_options())
	local previous = state.raw_candidate
	local previous_id = previous and previous.id
	local previous_start = previous and tonumber(previous.start)
	local best_id = best and best.id
	local best_start = best and tonumber(best.start)

	state.raw_candidate = best
	state.parsed_once = true
	state.fetch_error = false

	if previous_id ~= best_id or previous_start ~= best_start then
		state.candidate_rev = state.candidate_rev + 1
	end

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
		state.parsed_once = true
		state.fetch_error = true
		pcall(os_lib.remove, FETCH_PATH)
	end
end

local function _ensure_status_widget(view)
	if not view or type(view._widgets_by_name) ~= "table" then
		return nil
	end

	local existing = view._widgets_by_name[STATUS_WIDGET_NAME]

	if existing then
		return existing
	end

	local definition = UIWidget.create_definition({
		{
			pass_type = "text",
			value_id = "text",
			style_id = "text",
			value = "",
			style = {
				font_type = "proxima_nova_bold",
				font_size = 20,
				text_color = { 255, 238, 196, 200 },
				drop_shadow = true,
				text_horizontal_alignment = "center",
				text_vertical_alignment = "center",
			},
		},
	}, "mission_area", nil, { 1317, 36 })

	local widget = view:_create_widget(STATUS_WIDGET_NAME, definition, view._widgets_by_name)

	widget.offset = { 0, 872, 900 }
	widget.visible = true

	local widgets = view._widgets

	if type(widgets) == "table" then
		widgets[#widgets + 1] = widget
	end

	return widget
end

local function _mission_offset()
	local x = tonumber(mod:get("mission_x")) or DEFAULT_MISSION_X
	local y = tonumber(mod:get("mission_y")) or DEFAULT_MISSION_Y

	return x, y
end

local function _apply_injected_mission_offset(view)
	local mission_id = state.injected_id

	if not mission_id or not view or type(view._widgets_by_name) ~= "table" then
		return
	end

	local widget = view._widgets_by_name[mission_id]

	if not widget or not widget.offset then
		return
	end

	local x, y = _mission_offset()

	if widget.offset[1] ~= x or widget.offset[2] ~= y then
		widget.offset[1] = x
		widget.offset[2] = y
	end
end

local function _status_offset()
	local x = tonumber(mod:get("status_x")) or DEFAULT_STATUS_X
	local y = tonumber(mod:get("status_y")) or DEFAULT_STATUS_Y

	return x, y
end

local function _update_status_widget(view, candidate, now_ms)
	if mod:get("show_status") == false then
		local hidden_widget = view and view._widgets_by_name and view._widgets_by_name[STATUS_WIDGET_NAME]

		if hidden_widget then
			hidden_widget.visible = false
		end

		return
	end

	local widget = _ensure_status_widget(view)

	if not widget then
		return
	end

	widget.visible = true

	local status_x, status_y = _status_offset()

	if widget.offset[1] ~= status_x or widget.offset[2] ~= status_y then
		widget.offset[1] = status_x
		widget.offset[2] = status_y
	end

	local text

	if candidate then
		local map_template = MissionTemplates[candidate.map]
		local map_name = map_template and map_template.mission_name and Localize(map_template.mission_name) or tostring(candidate.map)
		local start = tonumber(candidate.start) or now_ms
		local minutes = math.max(0, math.floor((now_ms - start) / 60000))

		text = mod:localize("status_available", map_name, minutes)
	elseif state.fetch_error then
		text = mod:localize("status_error")
	elseif state.fetch_in_flight or not state.parsed_once then
		text = mod:localize("status_loading")
	else
		text = mod:localize("status_none")
	end

	if widget.content.text ~= text then
		widget.content.text = text
	end
end

local function _remove_status_widget(view)
	if not view or type(view._widgets_by_name) ~= "table" then
		return
	end

	local widget = view._widgets_by_name[STATUS_WIDGET_NAME]

	if not widget then
		return
	end

	view._widgets_by_name[STATUS_WIDGET_NAME] = nil

	if type(view._widgets) == "table" then
		for i = #view._widgets, 1, -1 do
			if view._widgets[i] == widget then
				table.remove(view._widgets, i)
			end
		end
	end
end

local function _clear_active_view()
	local view = _active_mission_board_view()
	local logic = view and view._mission_board_logic

	_remove_stale_injected(logic)
	_remove_status_widget(view)
end

mod:hook("MissionBoardViewLogic", "refresh_filtered_missions", function (func, self)
	if not mod:is_enabled() then
		return func(self)
	end

	local game_t = _game_time()
	local now_ms = _server_time_ms(game_t)

	local result = func(self)
	local candidate = _effective_candidate(self, now_ms)

	if state.injected_ref and (not candidate or candidate.id ~= state.injected_id) then
		_remove_stale_injected(self)
	end

	if candidate and type(self._mission_data) == "table" then
		_ensure_mission_for_logic(self, candidate, game_t)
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
		return
	end

	local logic = view._mission_board_logic

	if
		logic
		and not state.fetch_in_flight
		and (game_t - state.last_fetch_at) >= (state.fetch_error and FETCH_RETRY_INTERVAL or FETCH_INTERVAL)
	then
		_request_fetch(game_t)
	end

	if logic and state.applied_rev ~= state.candidate_rev then
		state.applied_rev = state.candidate_rev
		logic:refresh_filtered_missions()
	end

	local candidate = _effective_candidate(logic, now_ms)

	_apply_injected_mission_offset(view)
	_update_status_widget(view, candidate, now_ms)
end

mod.on_enabled = function ()
	state.applied_rev = -1
end

mod.on_disabled = function ()
	_clear_active_view()
end

mod.on_unload = function (is_game_exit)
	if not is_game_exit then
		_clear_active_view()
	end
end
