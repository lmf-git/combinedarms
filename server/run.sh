#!/bin/sh
# The dedicated server: the world, the session and the saves, with no window
# and nobody playing on this machine. Settings in server/server.cfg; anything
# after the script's name is passed on (--wipe, --netport=N, --savedir=DIR,
# --shard=ID, --maxplayers=N, --noconsole).
#
#   server/run.sh
#   GODOT=/path/to/godot server/run.sh --wipe
#
# Type status, players, save, wipe, kick NAME or quit into this terminal.
cd "$(dirname "$0")/.."
if [ -z "$GODOT" ]; then
	GODOT="$(command -v godot 2>/dev/null)"
	[ -z "$GODOT" ] && GODOT=/Applications/Godot.app/Contents/MacOS/Godot
fi
exec "$GODOT" --headless --path . -- --server "$@"
