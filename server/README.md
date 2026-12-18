# Dedicated server

Runs the world for other people with no window and nobody playing on this
machine.

```
server/run.sh                 # macOS / Linux
server\run.cmd                # Windows
GODOT=/path/to/godot server/run.sh --wipe
```

Players join with **JOIN** in the hangar, or `godot --path . -- --join=HOST:27015`.

- **Settings**: `server.cfg` (port, player cap, autosave, admins, loot respawn,
  build limit, interest radius, shards).
- **Saves**: `saves/`. One file per player under `players/`, and one world file
  per shard (`world_main.json`) holding the zombie squares, each town's loot
  and every build. Delete the folder, run with `--wipe`, type `wipe` in the
  server terminal, or use `/wipe` in chat as an admin to start over. In the game,
  Settings → SAVED DATA → CLEAR ALL SAVED DATA clears this computer's saves,
  including this folder.
- **Console**: type `status`, `players`, `save`, `wipe`, `kick NAME` or `quit`.
  `quit` saves first. Killing the process loses at most `autosave_sec`.
- **Admins**: put a player's token (`identity.cfg` in their Godot user folder)
  in `admins`. In chat: `/players`, `/mytag`, and for admins `/save`, `/wipe`,
  `/kick NAME`.

## Scaling out

Each player only gets what is within `interest_radius` of them: men, cars, the
dead, loot and builds. That is what lets one server carry more than a hosted
game. To go past one machine, split the map into shards. Give each server an
`id` and a `region`, point all of them at the same `save_dir` (a shared
folder), and list the others under `neighbours`. A player who walks out of one
region into another is saved and handed to that server, keeping their kit.

Limits as built: players on either side of a shard border can't see each
other, and a build is kept by the shard whose region it stands in.

## Building a server binary

Export from the editor: **Project → Export → Linux**, with **Export Mode:
Dedicated Server**. Put `server.cfg` beside the binary; saves go in `saves/`
next to it. The native extension (`native/`) has to be built for the server's
platform.
