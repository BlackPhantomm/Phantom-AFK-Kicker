-- Phantom AFK settings. Edit, then `restart phantomafk` in the server console.
-- Created by BlckPhantom

Config = {
	-- Turn the kicker on or off.
	enabled = true,

	-- Minutes without any activity before a player is kicked. At least 1.
	afk_minutes = 15,

	-- Warn the player this many minutes before the kick. Add or remove numbers as you like.
	-- Numbers that are not below afk_minutes are skipped.
	warn_minutes = { 5, 1 },

	-- How often the server looks at every player, in seconds (1 to 60).
	check_seconds = 5,

	-- What counts as activity and resets the timer:
	-- moving farther than this many metres (small wiggles don't count),
	afk_radius = 2,
	-- turning the character by at least this many degrees (0 = turning doesn't count),
	turn_degrees = 45,
	-- and keys or buttons pressed in their game (walking, typing, talking on push-to-talk, menus).
	-- This last one is their game's word: a modded game could fake it to dodge the kicker, never
	-- to get someone else kicked. Set false to count only what the server sees itself.
	count_input = true,

	-- Someone who is down or dead (waiting for a medic) is not counted as idle meanwhile.
	pause_when_down = true,

	-- Only kick while at least this many players are on the server. 0 = always.
	min_players = 0,

	-- Reason shown when a player is kicked.
	kick_message = "Kicked for being AFK. Created by BlckPhantom",

	-- Admins are never kicked.
	exempt_admins = true,

	-- Tell the whole server when someone is kicked for being AFK.
	announce_kicks = true,

	-- "phantom" = smoked-glass warning pill with a countdown (falls back to text if the page can't run).
	-- "text" = a plain text line. "off" = chat notices only.
	ui_style = "phantom",
}
