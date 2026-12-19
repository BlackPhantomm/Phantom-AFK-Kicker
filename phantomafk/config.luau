-- Phantom AFK configuration. Edit, then `restart phantomafk`
-- in the server console.
-- Created by BlckPhantom
Config = {
    -- Turn the kicker on or off.
    enabled = true,
    -- Minutes without moving before a player is kicked.
    afk_minutes = 15,
    -- Warn the player this many minutes before the kick.
    -- Add or remove numbers as you like.
    warn_minutes = { 5, 1 },
    -- How often the server checks positions (seconds).
    check_seconds = 10,
    -- Moving farther than this (metres) counts as activity
    -- and resets the timer. Small wiggles don't.
    afk_radius = 2,
    -- Reason shown when a player is kicked.
    kick_message = "Kicked for being AFK. Created by BlckPhantom",
    -- Admins are never kicked.
    exempt_admins = true,
    -- Tell the whole server when someone is kicked for AFK.
    announce_kicks = true,
    -- "phantom" = smoked-glass warning pill with countdown
    -- (falls back to text if the web page can't run).
    -- "text" = plain text warning. "off" = notices only.
    ui_style = "phantom",
}
