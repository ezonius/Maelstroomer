-- Pure helpers for MonstrousHunt. No game hooks or state here, so this module can be hot-reloaded.

local MonstrousHunt = {}

local function _copy_shallow(source)
	local copy = {}

	if type(source) == "table" then
		for key, value in pairs(source) do
			copy[key] = value
		end
	end

	return copy
end

-- Picks the most recently started missions that match the requested difficulty
-- and modifier and are still inside their joinable lifetime, newest first.
-- `data` can be either the raw OtwakO payload ({ missions = { ... } }) or an
-- array of board missions.
MonstrousHunt.select_latest_many = function (data, now_ms, options, limit)
	local missions = data

	if type(data) == "table" and type(data.missions) == "table" then
		missions = data.missions
	end

	if type(missions) ~= "table" then
		return {}
	end

	local lifetime_ms = options.lifetime_ms
	local matches = {}
	local seen = {}

	for i = 1, #missions do
		local mission = missions[i]

		if type(mission) == "table" and type(mission.id) == "string" and not seen[mission.id] then
			local start = tonumber(mission.start)
			local challenge = tonumber(mission.challenge)
			local resistance = tonumber(mission.resistance)

			if
				start
				and start <= now_ms
				and now_ms < start + lifetime_ms
				and challenge == options.challenge
				and resistance == options.resistance
				and (not options.is_valid or options.is_valid(mission))
				and (not options.matches_modifier or options.matches_modifier(mission.circumstance))
			then
				seen[mission.id] = true
				matches[#matches + 1] = mission
			end
		end
	end

	table.sort(matches, function (a, b)
		local a_start = tonumber(a.start) or 0
		local b_start = tonumber(b.start) or 0

		if a_start ~= b_start then
			return a_start > b_start
		end

		return tostring(a.id) < tostring(b.id)
	end)

	local result = {}
	local count = math.min(limit or #matches, #matches)

	for i = 1, count do
		result[i] = matches[i]
	end

	return result
end

MonstrousHunt.select_latest = function (data, now_ms, options)
	local matches = MonstrousHunt.select_latest_many(data, now_ms, options, 1)

	return matches[1]
end

-- Collects every valid mission from the fetched list and the live board, deduplicated by id.
-- Board missions win when the same id exists in both sources because they already have the
-- board's game-time fields filled in.
MonstrousHunt.collect_missions = function (fetched_missions, board_missions, now_ms, options)
	local by_id = {}

	local function consider(mission)
		if type(mission) ~= "table" or type(mission.id) ~= "string" then
			return
		end

		if options and options.is_valid and not options.is_valid(mission) then
			return
		end

		by_id[mission.id] = mission
	end

	if type(fetched_missions) == "table" then
		if type(fetched_missions.missions) == "table" then
			fetched_missions = fetched_missions.missions
		end

		for i = 1, #fetched_missions do
			consider(fetched_missions[i])
		end
	end

	if type(board_missions) == "table" then
		for i = 1, #board_missions do
			consider(board_missions[i])
		end
	end

	local result = {}

	for _, mission in pairs(by_id) do
		result[#result + 1] = mission
	end

	return result
end

-- Converts an OtwakO mission record into the shape the mission board view expects.
-- The board only lists the mission until its short rotation expiry; the backend keeps
-- it joinable for roughly 190 minutes, so the extended expiry is used for the tile.
MonstrousHunt.to_board_mission = function (raw, server_time_ms, game_t, lifetime_ms, campaign_from_flags)
	local start = tonumber(raw.start)

	if not start then
		return nil
	end

	local expiry = start + lifetime_ms
	local flags = _copy_shallow(raw.flags)
	local required_level = raw.requiredLevel or raw.required_level
	local side_mission = raw.sideMission or raw.side_mission
	local xp = raw.xp or raw.mission_xp
	local credits = raw.credits or raw.mission_reward

	flags.happening_mission = flags.event and flags.altered

	local mission = {
		id = raw.id,
		map = raw.map,
		category = raw.category or "common",
		circumstance = raw.circumstance,
		challenge = tonumber(raw.challenge),
		resistance = tonumber(raw.resistance),
		start = start,
		expiry = expiry,
		start_server_time = start,
		expiry_server_time = expiry,
		duration = (expiry - start) / 1000,
		start_game_time = (start - server_time_ms) / 1000 + game_t,
		expiry_game_time = (expiry - server_time_ms) / 1000 + game_t,
		requiredLevel = required_level,
		required_level = required_level,
		sideMission = side_mission,
		side_mission = side_mission,
		xp = xp,
		mission_xp = xp,
		credits = credits,
		mission_reward = credits,
		extraRewards = _copy_shallow(raw.extraRewards),
		displayIndex = raw.displayIndex,
		missionGiver = raw.missionGiver,
		missionSize = raw.missionSize,
		flags = flags,
	}

	if campaign_from_flags then
		mission.campaign = campaign_from_flags(flags)
	else
		mission.campaign = raw.campaign
	end

	return mission
end

-- Extends a mission already present in the board data so its tile stays alive past
-- the short rotation expiry, up to the backend's joinable lifetime.
MonstrousHunt.extend_mission = function (mission, start, server_time_ms, game_t, lifetime_ms)
	start = tonumber(start) or mission.start_server_time or mission.start

	if not start then
		return
	end

	local expiry = start + lifetime_ms

	mission.start = start
	mission.expiry = expiry
	mission.start_server_time = start
	mission.expiry_server_time = expiry
	mission.duration = lifetime_ms / 1000
	mission.start_game_time = (start - server_time_ms) / 1000 + game_t
	mission.expiry_game_time = (expiry - server_time_ms) / 1000 + game_t
end

return MonstrousHunt
