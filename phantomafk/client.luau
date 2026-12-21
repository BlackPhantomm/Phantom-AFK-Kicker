-- Phantom AFK client: the warning with its countdown, the panels, and telling the server about key presses.
-- Created by BlckPhantom
--
-- The server decides who is idle and kicks. This only draws, and says "a key was pressed" at most
-- once in 10 seconds, which the server takes only for this player (Config.count_input).

local style = "phantom"
local count_input = true
local remaining = 0
local page_on = false -- the page shows the pill
local text_on = nil -- the text the hud fallback shows

---------------------------------------------------------------------------
-- The warning
---------------------------------------------------------------------------

local function page_works(): boolean
	if type(SendNUIMessage) ~= "function" then
		return false
	end
	if type(IsNuiReady) == "function" then
		local ok, ready = pcall(IsNuiReady)
		return ok and ready == true
	end
	return true
end

local function hide_page()
	if page_on then
		page_on = false
		pcall(SendNUIMessage, { action = "afk", visible = false })
		if type(SetNuiVisible) == "function" then
			pcall(SetNuiVisible, false)
		end
	end
end

local function hide_text()
	if text_on then
		text_on = nil
		pcall(ui.hide, "hud")
	end
end

local function draw()
	if remaining <= 0 or style == "off" then
		hide_page()
		hide_text()
		return
	end
	local clock = string.format("%d:%02d", remaining // 60, remaining % 60)
	if style == "phantom" and page_works() then
		if not page_on then
			if type(SetNuiRect) == "function" then
				pcall(SetNuiRect, 0.84, 0.18, 0.15, 0.09, true)
			end
			if type(SetNuiVisible) == "function" then
				pcall(SetNuiVisible, true)
			end
		end
		-- SendNUIMessage answers false when it could not send: only then fall back to text.
		local ok, sent = pcall(SendNUIMessage, { action = "afk", visible = true, clock = clock, remaining = remaining })
		if ok and sent ~= false then
			page_on = true
			hide_text()
			return
		end
	end
	hide_page()
	local text = "AFK kick in " .. clock .. " - move!"
	if text ~= text_on then
		text_on = text
		pcall(ui.show, "hud", 26, { { spans = { { 0, text, remaining <= 60 and "red" or "warn" } } } })
	end
end

net.on("phantomafk:warn", function(data)
	if type(data) ~= "table" then
		return
	end
	if data.ui_style == "phantom" or data.ui_style == "text" or data.ui_style == "off" then
		style = data.ui_style
	end
	remaining = math.max(0, math.floor(tonumber(data.remaining) or 0))
	draw()
end)

net.on("phantomafk:style", function(s, input)
	if s == "phantom" or s == "text" or s == "off" then
		style = s
	end
	count_input = input ~= false
end)

on("nui_ready", function()
	page_on = false
	draw()
end)

---------------------------------------------------------------------------
-- Key presses: a key going down counts, not one held down (a weight on W doesn't count).
---------------------------------------------------------------------------

local KEYS = {
	"w", "a", "s", "d", "space", "shift", "ctrl", "alt", "e", "f", "q", "r", "g", "x", "c", "v", "t", "y",
	"tab", "enter", "up", "down", "left", "right", "1", "2", "3", "4", "5",
}
local PADS = { "a", "b", "x", "y", "lb", "rb", "ls", "rs", "up", "down", "left", "right" }
local valid = {}
for _, k in KEYS do
	local ok, yes = pcall(input.has_key, k)
	if ok and yes then
		table.insert(valid, k)
	end
end

local held = {}
local pending = false
local clock = 0 -- ms since start
local sent_at = -60000
local STEP = 250
local GAP = 10500 -- the server hears one in 10 s; a little more so none is dropped

set_interval(STEP, function()
	clock += STEP
	if not count_input then
		return
	end
	if not pending then
		for _, k in valid do
			local ok, down = pcall(input.down, k)
			down = ok and down == true
			if down and not held[k] then
				pending = true
			end
			held[k] = down
		end
		if not pending then
			for _, b in PADS do
				local ok, pressed = pcall(input.pad_pressed, b)
				if ok and pressed then
					pending = true
					break
				end
			end
		end
	end
	if pending and clock - sent_at >= GAP then
		pending = false
		sent_at = clock
		held = {} -- a key kept down after this is not news
		net.emit("phantomafk:active")
	end
end)

-- The countdown between the server's updates.
set_interval(1000, function()
	if remaining > 0 then
		remaining -= 1
		draw()
	end
end)

---------------------------------------------------------------------------
-- Panels
---------------------------------------------------------------------------

local panel_timer = nil

net.on("phantomafk:panel", function(title, lines, seconds)
	if type(title) ~= "string" or type(lines) ~= "table" then
		return
	end
	local rows = { { band = "title", spans = { { 0, title, "heading" } } } }
	for i, line in lines do
		if i > 38 then
			break
		end
		table.insert(rows, { spans = { { 0, tostring(line), "text" } } })
	end
	pcall(ui.show, "left", 52, rows)
	if panel_timer then
		pcall(clear_timer, panel_timer)
		panel_timer = nil
	end
	local s = tonumber(seconds)
	if s and s > 0 then
		panel_timer = set_timeout(math.floor(s * 1000), function()
			panel_timer = nil
			pcall(ui.hide, "left")
		end)
	end
end)

net.on("phantomafk:close", function()
	pcall(ui.hide, "left")
end)

on("resource_stopping", function()
	remaining = 0
	hide_page()
	hide_text()
	pcall(ui.hide, "left")
end)

net.emit("phantomafk:hello")
