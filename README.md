# Phantom AFK

Created by BlckPhantom

AFK kicker for FasterMP servers. Players who don't move for
15 minutes (config) get warned at 5 minutes and 1 minute before
the kick, with a small Phantom warning pill top-right counting
down. Any real movement resets the timer. Admins are exempt.

Free (MIT).

## How it works

The server checks each player's position itself every 10 seconds,
so idle time can't be faked by a client. Moving more than 2 metres
(config) counts as activity and resets the timer. Small wiggles
don't. When the timer runs out the player is kicked with the
config message, and the server is told (config).

## Install

1. Copy the `phantomafk` folder into your server's `resources/`.
2. In the server console: `refresh`, then `start phantomafk`.
3. Tune `phantomafk/config.luau`, then `restart phantomafk`.

## Commands

- `/afk` - mark yourself AFK and see your idle timer. Moving
  clears the mark.
- `/afkcheck` - list players and idle times (admin).
- `/afkpause` - pause or resume the kicker for events (admin).
  Timers reset on resume so nobody is kicked instantly.
- `/afkhelp` - help panel.
- `/afkclose` - hide the panel.

## Config

- `enabled` - turn the kicker on or off.
- `afk_minutes` - idle minutes before kick (default 15).
- `warn_minutes` - warn at these minutes before kick
  (default 5 and 1).
- `check_seconds` - how often positions are checked (default 10).
- `afk_radius` - metres of movement that resets the timer
  (default 2).
- `kick_message` - reason shown on kick.
- `exempt_admins` - admins are never kicked (default true).
- `announce_kicks` - tell the server about AFK kicks.
- `ui_style` - "phantom" warning pill (falls back to text if the
  web page can't run), "text", or "off" for notices only.

## Exports

Other resources can call `idle_seconds` (player id -> idle
seconds or nil) and `is_afk` (player id -> true/false) through
the usual provide/call pattern.

## Runner notes

Runs on FasterMP regardless of runner (Vodka, LarpCity, or
another one). No runner-specific setup. If something looks off,
report your runner and version. Created by BlckPhantom

## Testing

Syntax-checked, mock-tested, and loaded clean on a real private
FasterMP build 195 server (banner, console commands, restart).
The warning pill on screen and an actual idle kick still need one
human tester in game. If anything errors, screenshot the console
or F9 and send it to BlckPhantom.

## License

MIT. Copyright 2026 Zach Insco.
