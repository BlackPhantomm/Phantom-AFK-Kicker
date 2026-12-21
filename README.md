# Phantom AFK

Created by BlckPhantom

AFK kicker for FasterMP servers. A player who does nothing for 15 minutes (config) is warned at 5 minutes and 1 minute
before the kick, with a small Phantom pill top right counting down, then kicked. Walking, turning, getting in or out of a
car and pressing keys all reset the timer. Someone downed or dead waiting for a medic isn't kicked for it. Admins are
exempt.

Free (MIT). Needs FasterMP build 197 or newer.

## How it works

- **The server decides.** Every 5 seconds (config) it looks at each player's position, facing and car itself.
  Moving more than 2 metres, turning 45 degrees or more, changing zone, or getting in or out of a car counts as activity.
- **Keys count too** (`count_input`). The player's game says "a key was pressed" at most once in 10 seconds. A key has
  to go down: one held down by a weight doesn't count. This is the game's word, so it can only keep that one player in,
  never get anyone else kicked.
- **Down or dead pauses the timer**, for one full AFK limit at most. Nobody is kicked while waiting for a medic, and
  nobody can dodge the kicker by lying there forever.
- **Warnings** come once per idle stretch, at each `warn_minutes` value. Doing anything takes the warning away.
- **The kick** happens only when at least `min_players` are online. Kicks are counted and shown in `/afkcheck`.

## Install

1. Copy the `phantomafk` folder into your server's `resources/`.
2. In the server console: `refresh`, then `start phantomafk`.
3. Tune `phantomafk/config.luau`, then `restart phantomafk`.

## Commands

- `/afk` - mark yourself AFK and see your idle timer. Doing anything clears the mark.
- `/afkcheck` - players and idle times, longest first, with who is down or exempt (admin).
- `/afkpause` - pause or resume the kicker for events (admin). Timers reset on resume so nobody is kicked at once.
- `/afkhelp` - help panel.
- `/afkclose` - hide the panel.

## Config

- `enabled` - turn the kicker on or off.
- `afk_minutes` - idle minutes before the kick (default 15, at least 1).
- `warn_minutes` - warn at these minutes before the kick (default 5 and 1). Values not below `afk_minutes` are ignored.
- `check_seconds` - how often the server looks (default 5, 1 to 60).
- `afk_radius` - metres of movement that count (default 2).
- `turn_degrees` - turning this much counts (default 45; 0 turns it off).
- `count_input` - key and controller presses count (default true).
- `pause_when_down` - down or dead pauses the timer (default true).
- `min_players` - only kick with at least this many online (default 0, always).
- `kick_message` - reason shown on the kick.
- `exempt_admins` - admins are never kicked (default true).
- `announce_kicks` - tell everyone else about AFK kicks.
- `ui_style` - `"phantom"` pill (text if the page can't run), `"text"`, or `"off"` for notices only.

## Exports

For other server resources:

```lua
local seconds = call("phantomafk", "idle_seconds", id) -- nil for nobody
local afk = call("phantomafk", "is_afk", id)           -- marked with /afk, or idle half the limit
```

## Runner notes

Runs on FasterMP whatever the runner (Vodka, LarpCity or another). No runner-specific setup. If something looks off,
report your runner and version. Created by BlckPhantom

## Testing

Tested on a private FasterMP build 197 server with scripted players: a still player is warned at the right time and
kicked with the message, and the others are told. Walking, turning, key presses, being down and being admin keep
players in. The down pause ends after one limit, `min_players` holds kicks until enough are online, `/afkpause` works
for admins only, and the exports answer. The warning page was checked in a browser. Not yet seen in the real game:
the pill on screen and real key presses. If anything errors, screenshot the console or F9 and send it to BlckPhantom.

## Changes

- **2.0.0**: rebuilt. Fixed the warning pill, which never showed. Turning, cars, zones and key presses now count.
  Down or dead pauses the timer. Warnings are sorted and fire once. New settings `turn_degrees`, `count_input`,
  `pause_when_down` and `min_players`. Bad config values are kept in range.
- **1.0.0**: first release.

## License

MIT. Copyright 2026 Zach Insco.
