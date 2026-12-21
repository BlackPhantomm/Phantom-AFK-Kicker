-- Phantom AFK server: who is idle, warnings, kicks.
-- Created by BlckPhantom
--
-- The server decides. It watches each player's position and facing itself; their game may also
-- say that keys were pressed (Config.count_input), which can only keep that one player in, never
-- get anyone out. Being down or dead pauses the timer.

local VERSION = "2.0.0"
local cfg = Config or {}

---------------------------------------------------------------------------
-- Settings, read once and kept within sense
---------------------------------------------------------------------------

local function number(value, default: number, low: number, high: number): number
	local n = tonumber(value)
	if not n or n ~= n then
		return default
	end
	return math.clamp(n, low, high)
end

local LIMIT = math.floor(number(cfg.afk_minutes, 15, 1, 24 * 60) * 60) -- seconds
local CHECK = number(cfg.check_seconds, 5, 1, 60)
local RADIUS = number(cfg.afk_radius, 2, 0.1, 1000)
local TURN = number(cfg.turn_degrees, 45, 0, 180)
local MIN_PLAYERS = math.floor(number(cfg.min_players, 0, 0, 1024))
local STYLE = (cfg.ui_style == "text" or cfg.ui_style == "off") and cfg.ui_style or "phantom"
local MESSAGE = type(cfg.kick_message) == "string" and cfg.kick_message ~= "" and cfg.kick_message:sub(1, 200)
	or "Kicked for being AFK. Created by BlckPhantom"

-- Seconds before the kick at which to warn, largest first, each below the limit.
local WARN = {}
do
	local seen = {}
	for _, m in (type(cfg.warn_minutes) == "table" and cfg.warn_minutes or { 5, 1 }) do
		local s = math.floor(number(m, 0, 0, 24 * 60) * 60)
		if s > 0 and s < LIMIT and not seen[s] then
			seen[s] = true
			table.insert(WARN, s)
		end
	end
	table.sort(WARN, function(a, b) return a > b end)
end
local FIRST_WARN = WARN[1] or 0

---------------------------------------------------------------------------
-- Tracking
---------------------------------------------------------------------------

local paused = false
-- id -> {since, x, y, z, zone, heading, car, warned = {[seconds] = true}, marked, dead, shown, down_since, idle_at_down}
-- since: when they last did something. While they are down, it moves along with the clock.
local tracked = {}

local function fresh(): any
	return { since = now(), warned = {}, marked = false, dead = false, shown = false }
end

local function entry(id: number)
	local t = tracked[id]
	if not t then
		t = fresh()
		tracked[id] = t
	end
	return t
end

local function idle_of(id: number): number
	local t = tracked[id]
	return t and math.max(0, now() - t.since) or 0
end

local function fmt(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	if seconds < 60 then
		return seconds .. "s"
	end
	local m, s = seconds // 60, seconds % 60
	return s == 0 and (m .. "m") or (m .. "m " .. s .. "s")
end

local function exempt(id: number): boolean
	return cfg.exempt_admins ~= false and is_admin(id) == true
end

local function down(id: number, t): boolean
	if cfg.pause_when_down == false then
		return false
	end
	if t.dead then
		return true
	end
	if type(is_down) == "function" then
		local ok, yes = pcall(is_down, id)
		if ok and yes then
			return true
		end
	end
	return false
end

-- Turning, the short way round, in degrees.
local function turned(a: number?, b: number?): number
	if not a or not b then
		return 0
	end
	local d = math.abs(a - b) % 360
	return d > 180 and 360 - d or d
end

---------------------------------------------------------------------------
-- What the player sees
---------------------------------------------------------------------------

local function show(id: number, t, remaining: number)
	t.shown = true
	net.emit(id, "phantomafk:warn", { remaining = math.ceil(remaining), ui_style = STYLE })
end

local function clear(id: number, t)
	if t.shown then
		t.shown = false
		net.emit(id, "phantomafk:warn", { remaining = 0 })
	end
end

local function warn(id: number, t, remaining: number)
	local text
	if remaining <= 60 then
		text = "AFK warning: move now or you will be kicked in " .. math.ceil(remaining) .. " seconds."
	else
		text = "AFK warning: move or you will be kicked in " .. math.ceil(remaining / 60) .. " minutes."
	end
	notice(id, text)
	if STYLE ~= "off" then
		show(id, t, remaining)
	end
end

-- Something they did: the timer starts again, and any warning goes.
local function active(id: number, t)
	t.since = now()
	t.marked = false
	if next(t.warned) then
		t.warned = {}
	end
	clear(id, t)
end

local function panel(id: number, title: string, lines)
	if id == 0 then
		print(title)
		for _, line in lines do
			print(line)
		end
	else
		net.emit(id, "phantomafk:panel", title, lines, 25)
	end
end

local function reply(id: number, text: string)
	if id == 0 then
		print(text)
	else
		notice(id, text)
	end
end

---------------------------------------------------------------------------
-- The kick
---------------------------------------------------------------------------

local function kick_now(p)
	local name = p.name or ("player " .. p.id)
	local ok = kick(p.id, MESSAGE)
	if not ok then
		print("Could not kick " .. name .. " (#" .. p.id .. ").")
		return
	end
	tracked[p.id] = nil
	pcall(store.set, "kicks", (tonumber(store.get("kicks")) or 0) + 1)
	print("Kicked " .. name .. " (#" .. p.id .. ") after " .. fmt(LIMIT) .. " idle.")
	if cfg.announce_kicks ~= false then
		for _, other in players() do
			if other.id ~= p.id then
				notice(other.id, name .. " was kicked for being AFK.")
			end
		end
	end
end

---------------------------------------------------------------------------
-- The look, every CHECK seconds
---------------------------------------------------------------------------

local function look(p, t, clock: number): boolean
	local pos = p.pos
	local x = type(pos) == "table" and tonumber(pos.x or pos[1])
	local y = type(pos) == "table" and tonumber(pos.y or pos[2])
	local z = type(pos) == "table" and (tonumber(pos.z or pos[3]) or 0)
	if x and y then
		if t.x == nil then
			-- Their first position: where they start from, not a move.
			t.x, t.y, t.z, t.zone, t.heading = x, y, z, p.zone, tonumber(p.heading)
		else
			local dx, dy, dz = x - t.x, y - t.y, z - t.z
			local moved = math.sqrt(dx * dx + dy * dy + dz * dz) > RADIUS or p.zone ~= t.zone
			local heading = tonumber(p.heading)
			local turn = TURN > 0 and turned(heading, t.heading) >= TURN
			if moved or turn then
				t.x, t.y, t.z, t.zone, t.heading = x, y, z, p.zone, heading
				active(p.id, t)
			end
		end
	end
	-- A car of their own changed (in, out, the wheel taken).
	local car = type(p.car) == "table" and (tostring(p.car.object) .. (p.car.driver and "d" or "")) or false
	if t.car ~= nil and car ~= t.car then
		active(p.id, t)
	end
	t.car = car
	-- Down or dead: the clock doesn't count for them, for one AFK limit at most (no dodging by lying there).
	if down(p.id, t) then
		t.down_since = t.down_since or clock
		if clock - t.down_since <= LIMIT then
			t.since = math.max(t.since, clock - (t.idle_at_down or 0))
			return true
		end
	else
		t.down_since = nil
	end
	t.idle_at_down = clock - t.since
	return false
end

local function check()
	if cfg.enabled == false or paused then
		return
	end
	local clock = now()
	local list = players()
	local seen = {}
	local busy = #list >= MIN_PLAYERS
	for _, p in list do
		seen[p.id] = true
		local t = entry(p.id)
		local resting = look(p, t, clock)
		if resting or exempt(p.id) then
			clear(p.id, t)
			continue
		end
		local remaining = LIMIT - (clock - t.since)
		if remaining <= 0 then
			if busy then
				kick_now(p)
			end
		else
			local due = false
			for _, s in WARN do
				if remaining <= s and not t.warned[s] then
					t.warned[s] = true
					due = true
				end
			end
			if due then
				warn(p.id, t, remaining)
			elseif t.shown and remaining <= FIRST_WARN then
				show(p.id, t, remaining) -- keeps the countdown true between warnings
			end
		end
	end
	for id in tracked do
		if not seen[id] then
			tracked[id] = nil
		end
	end
end

set_interval(math.floor(CHECK * 1000), check)

---------------------------------------------------------------------------
-- What else counts
---------------------------------------------------------------------------

on("player_joined", function(p)
	tracked[p.id] = fresh()
end)

on("player_left", function(p)
	tracked[p.id] = nil
end)

on("player_died", function(p)
	if tracked[p.id] then
		tracked[p.id].dead = true
	end
end)

on("player_respawned", function(p)
	local t = tracked[p.id]
	if t then
		t.dead = false
		active(p.id, t)
	end
end)

-- Keys pressed in their game. Once in 10 seconds at most is heard; more is dropped by the platform.
pcall(net.limit, "phantomafk:active", 1, 10000)
net.on("phantomafk:active", function(id)
	if cfg.count_input == false or type(id) ~= "number" then
		return
	end
	local t = tracked[id]
	if t then
		active(id, t)
	end
end)

-- Their game asks for the style once its script runs, so a restart of this resource needs nothing from them.
net.on("phantomafk:hello", function(id)
	if type(id) == "number" then
		net.emit(id, "phantomafk:style", STYLE, cfg.count_input ~= false)
	end
end)

---------------------------------------------------------------------------
-- Commands
---------------------------------------------------------------------------

register_command("afk", function(source)
	if source == 0 then
		return reply(0, "Use /afkcheck from the console.")
	end
	local t = entry(source)
	t.marked = not t.marked
	if t.marked then
		reply(source, "You are marked AFK. Idle " .. fmt(idle_of(source)) .. ", kick at " .. fmt(LIMIT) .. ". Doing anything clears it.")
	else
		reply(source, "AFK mark cleared. Idle " .. fmt(idle_of(source)) .. " of " .. fmt(LIMIT) .. ".")
	end
end, { help = "Mark yourself AFK and see your idle timer" })

register_command("afkcheck", function(source)
	local lines = {}
	if cfg.enabled == false then
		table.insert(lines, "Kicker is OFF (enabled = false in config.luau).")
	elseif paused then
		table.insert(lines, "Kicker is PAUSED (/afkpause to resume).")
	end
	local rows = {}
	for _, p in players() do
		local t = tracked[p.id]
		table.insert(rows, {
			name = p.name or ("player " .. p.id),
			id = p.id,
			idle = idle_of(p.id),
			marked = t ~= nil and t.marked,
			exempt = exempt(p.id),
			down = t ~= nil and down(p.id, t),
		})
	end
	table.sort(rows, function(a, b) return a.idle > b.idle end)
	if #rows == 0 then
		table.insert(lines, "No players online.")
	end
	for i, r in rows do
		if i > 30 then
			table.insert(lines, "... and " .. (#rows - 30) .. " more.")
			break
		end
		local tags = (r.marked and " [AFK]" or "") .. (r.down and " [down]" or "") .. (r.exempt and " [admin, exempt]" or "")
		table.insert(lines, "#" .. r.id .. " " .. r.name .. " - idle " .. fmt(r.idle) .. " / " .. fmt(LIMIT) .. tags)
	end
	if MIN_PLAYERS > 0 then
		table.insert(lines, "Kicks only with " .. MIN_PLAYERS .. "+ players online.")
	end
	table.insert(lines, "Total AFK kicks: " .. (tonumber(store.get("kicks")) or 0))
	panel(source, "Phantom AFK - idle times", lines)
end, { help = "List players and idle times (admin)", restricted = true })

register_command("afkpause", function(source)
	paused = not paused
	if paused then
		for id, t in tracked do
			clear(id, t)
		end
		reply(source, "AFK kicker paused. Timers reset on resume.")
	else
		-- Fresh timers, so nobody is kicked the moment it comes back.
		local clock = now()
		for _, t in tracked do
			t.since = clock
			t.warned = {}
		end
		reply(source, "AFK kicker resumed. All idle timers reset.")
	end
end, { help = "Pause or resume the AFK kicker for events (admin)", restricted = true })

register_command("afkhelp", function(source)
	panel(source, "Phantom AFK commands", {
		"/afk - mark yourself AFK, see your idle timer",
		"/afkcheck - player idle times (admin)",
		"/afkpause - pause/resume the kicker for events (admin)",
		"/afkhelp - this panel",
		"/afkclose - hide this panel",
		"Idle " .. fmt(LIMIT) .. " = kick. Moving, turning or pressing keys resets it.",
		"Created by BlckPhantom",
	})
end, { help = "Phantom AFK help" })

register_command("afkclose", function(source)
	if source ~= 0 then
		net.emit(source, "phantomafk:close")
	end
end, { help = "Hide the Phantom AFK panel" })

---------------------------------------------------------------------------
-- For other resources: call("phantomafk", "idle_seconds", id), call("phantomafk", "is_afk", id)
---------------------------------------------------------------------------

provide("idle_seconds", function(id)
	if type(id) ~= "number" or not tracked[id] then
		return nil
	end
	return math.floor(idle_of(id))
end)

provide("is_afk", function(id)
	local t = type(id) == "number" and tracked[id]
	if not t then
		return false
	end
	return t.marked == true or idle_of(id) >= LIMIT / 2
end)

-- Everyone already on, after a restart of this resource, starts with a fresh timer.
for _, p in players() do
	tracked[p.id] = fresh()
end

print("Phantom AFK v" .. VERSION .. " ready. Created by BlckPhantom. Kick after " .. fmt(LIMIT) .. " idle"
	.. (#WARN > 0 and ", warnings at " .. table.concat((function()
		local out = {}
		for _, s in WARN do
			table.insert(out, fmt(s))
		end
		return out
	end)(), ", ") .. " left" or "") .. ".")
