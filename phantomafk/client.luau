-- Phantom AFK client: warning pill with countdown, panels.
-- Created by BlckPhantom
-- Idle tracking is server-side. This only draws the warning.

local ui_style = "phantom"
local remaining = 0
local nui_shown = false
local last_text = nil

local function nui_ready()
    if type(SendNUIMessage) ~= "function" then return false end
    if type(IsNuiReady) == "function" then
        local ok, ready = pcall(IsNuiReady)
        if not ok or not ready then return false end
    end
    return true
end

local function hide_all()
    if nui_shown then
        if type(SendNUIMessage) == "function" then
            pcall(SendNUIMessage, { action = "afk", visible = false })
        end
        if type(SetNuiVisible) == "function" then
            pcall(SetNuiVisible, false)
        end
        nui_shown = false
    end
    if last_text then
        pcall(ui.hide, "hud")
        last_text = nil
    end
end

local function draw()
    if remaining <= 0 or ui_style == "off" then
        hide_all()
        return
    end
    local mins = math.floor(remaining / 60)
    local secs = remaining % 60
    local clock = string.format("%d:%02d", mins, secs)
    if ui_style == "phantom" and nui_ready() then
        if type(SetNuiRect) == "function" then
            pcall(SetNuiRect, 0.855, 0.195, 0.13, 0.085, true)
        end
        if type(SetNuiPersistent) == "function" then
            pcall(SetNuiPersistent, true)
        end
        if type(SetNuiVisible) == "function" then
            pcall(SetNuiVisible, true)
        end
        local ok = pcall(SendNUIMessage, {
            action = "afk", visible = true,
            clock = clock, remaining = remaining,
        })
        if ok then
            nui_shown = true
            if last_text then
                pcall(ui.hide, "hud")
                last_text = nil
            end
            return
        end
    end
    -- Text fallback.
    if nui_shown then hide_all() end
    local text = "AFK kick in " .. clock .. " - move!"
    if text == last_text then return end
    last_text = text
    local color = remaining <= 60 and "red" or "warn"
    pcall(ui.show, "hud", 26, {
        { spans = { { 0, text, color } } },
    })
end

-- Local 1s countdown between server updates.
set_interval(1000, function()
    if remaining > 0 then
        remaining = remaining - 1
        draw()
    end
end)

net.on("phantomafk:warn", function(data)
    if type(data) ~= "table" then return end
    if data.ui_style then ui_style = data.ui_style end
    remaining = math.max(0, math.floor(data.remaining or 0))
    draw()
end)

net.on("phantomafk:panel", function(title, lines, seconds)
    local rows = { { band = "title", spans = { { 0, title, "heading" } } } }
    for _, line in ipairs(lines or {}) do
        rows[#rows + 1] = { spans = { { 0, line, "text" } } }
    end
    pcall(ui.show, "left", 52, rows)
    if seconds then
        set_timeout(seconds * 1000, function()
            pcall(ui.hide, "left")
        end)
    end
end)

net.on("phantomafk:close", function()
    pcall(ui.hide, "left")
end)

on("nui_ready", function()
    nui_shown = false
    draw()
end)

on("resource_stopping", function()
    remaining = 0
    hide_all()
    pcall(ui.hide, "left")
end)
