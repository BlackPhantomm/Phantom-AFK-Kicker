-- Phantom AFK server: idle tracking, warnings, kicks.
-- Created by BlckPhantom
-- The server polls each player's position itself, so idle
-- time can't be faked by a client. Moving beyond the
-- config radius resets the timer.

local cfg = Config or {}
local paused = false
local tracked = {} -- id -> {x,y,z, since, warned={}, marked}

local function reply(id, text)
    if id == 0 then
        print("[phantomafk] " .. text)
    else
        notice(id, text)
    end
end

local function panel(id, title, lines)
    if id == 0 then
        print("[phantomafk] " .. title)
        for _, line in ipairs(lines) do
            print("[phantomafk] " .. line)
        end
    else
        net.emit(id, "phantomafk:panel", title, lines, 25)
    end
end

local function xyz(pos)
    if type(pos) ~= "table" then return nil end
    local x = pos.x or pos[1]
    local y = pos.y or pos[2]
    local z = pos.z or pos[3] or 0
    if type(x) ~= "number" or type(y) ~= "number" then return nil end
    return x, y, z
end

local function limit_seconds()
    return math.max(60, (cfg.afk_minutes or 15) * 60)
end

local function idle_of(id)
    local t = tracked[id]
    if not t then return 0 end
    return math.max(0, now() - t.since)
end

local function fmt_time(seconds)
    seconds = math.floor(seconds)
    if seconds < 60 then return seconds .. "s" end
    local m = math.floor(seconds / 60)
    local s = seconds % 60
    if s == 0 then return m .. "m" end
    return m .. "m " .. s .. "s"
end

local function exempt(id)
    return cfg.exempt_admins ~= false and is_admin(id)
end

local function warn(id, remaining)
    local mins = math.ceil(remaining / 60)
    local text
    if remaining <= 60 then
        text = "AFK warning: move now or you will be kicked in "
            .. math.ceil(remaining) .. " seconds."
    else
        text = "AFK warning: move or you will be kicked in "
            .. mins .. " minutes."
    end
    notice(id, text)
    net.emit(id, "phantomafk:warn", {
        remaining = math.ceil(remaining),
        ui_style = cfg.ui_style or "phantom",
    })
end

local function clear_warning(id)
    net.emit(id, "phantomafk:warn", { remaining = 0 })
end

local function do_kick(p)
    local name = p.name or ("player " .. p.id)
    local ok = false
    if type(kick) == "function" then
        ok = kick(p.id, cfg.kick_message
            or "Kicked for being AFK. Created by BlckPhantom")
    end
    tracked[p.id] = nil
    if ok then
        local kicks = (store.get("kicks") or 0) + 1
        pcall(store.set, "kicks", kicks)
        print("[phantomafk] Kicked " .. name .. " for being AFK.")
        if cfg.announce_kicks then
            for _, other in ipairs(players()) do
                if other.id ~= p.id then
                    notice(other.id, name .. " was kicked for being AFK.")
                end
            end
        end
    end
    return ok
end

local function check()
    if cfg.enabled == false or paused then return end
    local tnow = now()
    local limit = limit_seconds()
    local radius = cfg.afk_radius or 2
    local seen = {}
    for _, p in ipairs(players()) do
        seen[p.id] = true
        local x, y, z = xyz(p.pos)
        local t = tracked[p.id]
        if not t then
            t = { x = x, y = y, z = z, since = tnow,
                  warned = {}, marked = false }
            tracked[p.id] = t
        elseif x and t.x then
            local dx, dy, dz = x - t.x, y - t.y, (z or 0) - (t.z or 0)
            if math.sqrt(dx * dx + dy * dy + dz * dz) > radius then
                local was_warned = next(t.warned) ~= nil
                t.x, t.y, t.z = x, y, z
                t.since = tnow
                t.warned = {}
                t.marked = false
                if was_warned then clear_warning(p.id) end
            end
        elseif x and not t.x then
            t.x, t.y, t.z = x, y, z
            t.since = tnow
        end
        if not exempt(p.id) then
            local idle = tnow - t.since
            local remaining = limit - idle
            if remaining <= 0 then
                do_kick(p)
            else
                for _, w in ipairs(cfg.warn_minutes or { 5, 1 }) do
                    local wsec = w * 60
                    if remaining <= wsec and not t.warned[w] then
                        t.warned[w] = true
                        warn(p.id, remaining)
                    end
                end
                -- Keep the countdown pill honest between warnings.
                local max_warn = 0
                for _, w in ipairs(cfg.warn_minutes or {}) do
                    if w * 60 > max_warn then max_warn = w * 60 end
                end
                if remaining <= max_warn and next(t.warned) ~= nil then
                    net.emit(p.id, "phantomafk:warn", {
                        remaining = math.ceil(remaining),
                        ui_style = cfg.ui_style or "phantom",
                        quiet = true,
                    })
                end
            end
        end
    end
    for id in pairs(tracked) do
        if not seen[id] then tracked[id] = nil end
    end
end

on("player_joined", function(p)
    tracked[p.id] = { since = now(), warned = {}, marked = false }
end)

on("player_left", function(p)
    tracked[p.id] = nil
end)

set_interval(math.max(1, cfg.check_seconds or 10) * 1000, check)

----------------------------------------------------------------------
-- Commands
----------------------------------------------------------------------

register_command("afk", function(source)
    if source == 0 then
        reply(0, "Use /afkcheck from the console.")
        return
    end
    local t = tracked[source]
    if not t then
        t = { since = now(), warned = {}, marked = false }
        tracked[source] = t
    end
    t.marked = not t.marked
    if t.marked then
        reply(source, "You are marked AFK. Idle "
            .. fmt_time(idle_of(source)) .. ", kick at "
            .. fmt_time(limit_seconds()) .. ". Move to clear it.")
    else
        reply(source, "AFK mark cleared. Idle "
            .. fmt_time(idle_of(source)) .. " of "
            .. fmt_time(limit_seconds()) .. ".")
    end
end, { help = "Mark yourself AFK and see your idle timer" })

register_command("afkcheck", function(source)
    local lines = {}
    if paused then
        lines[#lines + 1] = "Kicker is PAUSED (/afkpause to resume)."
    end
    local rows = {}
    for _, p in ipairs(players()) do
        local t = tracked[p.id]
        rows[#rows + 1] = {
            name = p.name or ("player " .. p.id),
            idle = idle_of(p.id),
            marked = t and t.marked or false,
            exempt = exempt(p.id),
        }
    end
    table.sort(rows, function(a, b) return a.idle > b.idle end)
    if #rows == 0 then
        lines[#lines + 1] = "No players online."
    end
    for _, r in ipairs(rows) do
        local tags = ""
        if r.marked then tags = tags .. " [AFK]" end
        if r.exempt then tags = tags .. " [admin, exempt]" end
        lines[#lines + 1] = r.name .. " - idle "
            .. fmt_time(r.idle) .. " / " .. fmt_time(limit_seconds())
            .. tags
    end
    lines[#lines + 1] = "Total AFK kicks: " .. (store.get("kicks") or 0)
    panel(source, "Phantom AFK - idle times", lines)
end, { help = "List players and idle times (admin)",
       restricted = true })

register_command("afkpause", function(source)
    paused = not paused
    if paused then
        -- Fresh timers on resume so nobody is kicked instantly.
        reply(source, "AFK kicker paused. Timers reset on resume.")
    else
        local tnow = now()
        for _, t in pairs(tracked) do
            t.since = tnow
            t.warned = {}
        end
        reply(source, "AFK kicker resumed. All idle timers reset.")
    end
end, { help = "Pause or resume the AFK kicker (admin)",
       restricted = true })

register_command("afkhelp", function(source)
    panel(source, "Phantom AFK commands", {
        "/afk - mark yourself AFK, see your idle timer",
        "/afkcheck - player idle times (admin)",
        "/afkpause - pause/resume kicker for events (admin)",
        "/afkhelp - this panel",
        "/afkclose - hide this panel",
        "Idle " .. fmt_time(limit_seconds())
            .. " without moving = kick. Moving resets it.",
        "Created by BlckPhantom",
    })
end, { help = "Phantom AFK help" })

register_command("afkclose", function(source)
    if source ~= 0 then net.emit(source, "phantomafk:close") end
end, { help = "Hide the Phantom AFK panel" })

----------------------------------------------------------------------
-- Exports for other resources
----------------------------------------------------------------------

provide("idle_seconds", function(id)
    if not tracked[id] then return nil end
    return math.floor(idle_of(id))
end)

provide("is_afk", function(id)
    local t = tracked[id]
    if not t then return false end
    return t.marked == true
        or idle_of(id) >= limit_seconds() / 2
end)

print("[phantomafk] Phantom AFK v1.0.0 ready. Created by BlckPhantom. "
    .. "Kick after " .. fmt_time(limit_seconds()) .. " idle.")
