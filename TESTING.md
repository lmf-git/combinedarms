# Test scenes and checks

Everything here runs from the command line. Game options go after a bare `--`:

```
godot --path . -- <options>                # windowed: to watch
godot --headless --path . -- <options>     # no window: checks that print and quit
```

### On a Mac

Godot.app does not put a `godot` command on the path, so `godot ...` gives
`zsh: command not found: godot`. Either call the app's binary directly, from
the project folder:

```
/Applications/Godot.app/Contents/MacOS/Godot --path . -- --preset=cqb:foot --cqbtown=1 --towershow
```

or make `godot` work once and for all, then every command in this file runs
as written:

```
echo 'alias godot="/Applications/Godot.app/Contents/MacOS/Godot"' >> ~/.zshrc
source ~/.zshrc
```

(If Godot.app is somewhere other than `/Applications`, use that path.)

`--preset=MODE:VEHICLE` starts a mode straight away, skipping the hangar
(`MODE` is a mode id from the menu: `cqb`, `ground`, `zombies`, `free`,
`ramp`, `range`, `race`, `police`, `strike`, `starship`, `dock`, ...;
`VEHICLE` is a jet id, `foot`, `veh:KIND` or `sea:KIND`).

Most checks print lines tagged with their name (`[tower] ...`) and end with
a `RESULT: PASS` / `FAIL` line, then quit. Flags marked *windowed* take
pictures and need a window; `DIR` is where the pictures go.

A check starts with the sound off, whatever the volume is set to; add `--loud`
to hear one. (`--audio-driver Dummy` before the bare `--` keeps any run silent,
a scene to watch as well.)

### Keeping checks away from your own game

They use the same settings and caches as the game itself (not your survivor: a check starts a
new life and keeps nothing of it, `SurvivalSave.kept`). On a Mac only a different `HOME` gives
them their own:

```
HOME=/tmp/ca_checks /Applications/Godot.app/Contents/MacOS/Godot --headless --path . -- --preset=cqb --covertest
```

(The first run there builds its caches again, which takes a minute or two.) A windowed
one comes to the front and takes the keyboard; started like this it does neither, and
still draws its pictures:

```
open -g -j -n -W -a /Applications/Godot.app --env HOME=/tmp/ca_checks --args --audio-driver Dummy --path "$PWD" -- <options>
```

Run no more than two at a time, and one alone if it measures frame times.

---

## Scenes to watch

| Scene | Command |
|---|---|
| Skyscraper brought down (a storey at a time, over onto its neighbour, bursting along the street; runs until closed) | `godot --path . -- --preset=cqb:foot --cqbtown=1 --towershow` |
| Space approach: starship 2.4 km off the carrier, land in her hangar | `godot --path . -- --preset=dock:f22` |
| Starship on the pad (gear, ramp, walk-about) | `godot --path . -- --preset=starship:f22` |
| A street fight (CQB) in a given town | `godot --path . -- --preset=cqb:foot --cqbtown=1` |
| Armour in the streets | `godot --path . -- --preset=ground:veh:m1a2` |
| Wrecks and their smoke on the other machine; the parked cars burnt and dented, whose `[cars]` lists are to be the same on both | `--headless ... --preset=conquest:f16 --smokenet=host` | `--headless ... --preset=conquest:f16 --smokenet=join` |
| The street's cars on both machines: tankers holed, lit and gone up, cars run over, shot, driven off and left, before and after the join (`[cars]` lists the same on both, but for a wall crushed before the join); then each leaves and plays alone | `--headless ... --preset=free:f16 --carnet=host` | `--headless ... --preset=free:f16 --carnet=join` |
| Zombie survival | `godot --path . -- --preset=zombies:foot` |
| Firing range | `godot --path . -- --preset=range:f16` |
| Night in town, a lamp shot out | `godot --path . -- --preset=cqb:foot --cqbtown=1 --hour=22.5` |

Useful with any of them:

| Option | What it does |
|---|---|
| `--shot=PATH` | save a screenshot after the scene settles, then quit |
| `--hour=H` | time of day (0-24) |
| `--weather=NAME` | weather preset |
| `--cqbtown=N` | which town a street fight is in (1 is the big city with the towers) |
| `--teams=8v12` | how many a side in a street fight |
| `--points[=N]` | a street fight for three points to hold instead of for kills, and to how many (200 if not said) |
| `--cqbkit=GUN,GUN` / `--cqbclass=N` | loadout / class, skipping the deploy screen |
| `--jet=ID` | the vehicle, for modes that take one |
| `--fixed-fps 60` | run as fast as the machine can (Godot option, before `--`) |

---

## Buildings and towns

| Check | Command |
|---|---|
| Tower: built up as climbed, blown out, falls, slabs, doors gone, nothing left floating or unowned | `--preset=cqb:foot --cqbtown=1 --towertest` |
| Who a falling tower kills (the player too); a tanker's blast against the player; nothing left drawn of a building that is down, however it came down | `--preset=cqb:foot --cqbtown=1 --crushtest` · `--fuelkill` · `--cqbtown=2 --floortest[=DIR]` (windowed for pictures) |
| A fallen tower stays down (every slab that moves after it lands is listed); the same building drawn far off and built up close, a picture of each | `--preset=cqb:foot --cqbtown=1 --refall` · `--cqbtown=2 --loadshots=DIR` (windowed; `--office` with it: glass office blocks only) |
| What a bomb, a rocket, a tank shell and a cannon burst do to buildings nobody is near, and a bombed tower falling (`=5000`: a town at least that many metres off) | `--preset=free:f16 --farblast[=METRES]` |
| A holed tower brought down onto a building beside it: its holes go with it, it breaks into lengths, it leaves its slabs and its heap, and nothing is shown coming down twice (with `=DIR`, windowed, pictures) | `--preset=cqb:foot --cqbtown=1 --fallshow[=DIR]` |
| The heap and the slabs a skyscraper leaves, blown away by grenades and missiles (with `=DIR`, windowed, pictures) | `--preset=cqb:foot --cqbtown=1 --rubbletest[=DIR]` |
| A skyscraper against 140 grenades and a missile (stands), then C4 on its columns (falls); a scaffold coming down with its building | `--preset=cqb:foot --cqbtown=1 --supporttest` |
| Petrol stations and the launch base: the plan, rounds past a pump and into one, a roof without its columns, a blast at a stop nobody is near, propellant going up, the tower going over | `--jet=foot --preset=ramp --waytest` |
| What stands in a city's streets seen from 2000 and 700 m, photographed, with what a frame costs (windowed) | `--preset=free:f16 --farprops=DIR` |
| The underside of a falling tower, photographed as it goes over (windowed) | `--preset=cqb:foot --cqbtown=1 --towershow=DIR` |
| Parked car and grenades: dented, crippled, burnt out | `--preset=cqb:foot --cqbtown=1 --carstagetest` |
| Rocks standing on any airfield, in any town or on a road (with `=DIR`, windowed, the home field and nearest town from above) | `--preset=free:f16 --rockclear[=DIR]` |
| The aircraft blown up where it is, for what the engine says about it (windowed) | `--preset=free:ANY --wrecktest` |
| Crags: how many round him, then a stacked cliff blown till it and the one on it are down | `--preset=ground:foot --cragtest` |
| The same, with a picture before and after (`PATH_before.png`, `PATH_after.png`; not headless) | `--preset=ground:foot --cragshot=PATH` |
| Woodcutting and mining: a tree chopped down, stone broken off a crag | `--preset=ground:foot --gathertest` |
| The older weapons (bolt actions, Vietnam, Cold War, bow) side by side, photographed (windowed) | `--preset=cqb:foot --gunlineup=PATH.png` |
| Bolt rifles reloaded from empty, photographed through his eyes and from the side (windowed) | `--preset=cqb:foot --boltshot=DIR` |
| The cloud ahead at every height from under the deck to over it: pictures (windowed) | `--preset=free:f16 --skyshot=climb:DIR` |
| The legs and doors down, half way and up from below, and flat nozzles hard over each way: pictures (windowed) | `--cockpitshots=gear:DIR,ID...` |
| The pilot's own view, controls worked with the real keys, a picture of each and how far his hands and feet miss (windowed) | `--preset=free:ANY --cockpitfly=DIR` |
| Hands on a weapon at the hip, aimed, firing and let go, from his eyes and from the side (windowed) | `--preset=cqb:foot --handshot=DIR[,GUN…]` |
| Walking aboard an airliner and into the seat | `--preset=takeoff:a320 --boardwalk` |
| Sat in the seat and not through the skin | `--preset=takeoff:f16 --seattest` |
| The orbit autopilot holding its height for 50 s, fly-by-wire switched off | `--preset=free:ANY --orbittest` |
| Every cockpit: the view from the seat and the nose from outside, photographed (windowed; `,ID,ID` for some) | `--preset=cqb:foot --cockpitshots=DIR` |
| Boarding each of these aircraft by its own way in, photographed to the seat (windowed; `ID+` starts aboard) | `--preset=takeoff:f16 --boardshots=DIR,ID,ID` |
| Only some weapons fired at a mark (ids comma-separated) | `--preset=cqb:foot --armstest=mosin,bow,m79` |
| New gun voices and incoming sounds not silent; a rocket coming down is heard; Mosin, bow and M79 reloads | `--preset=cqb:foot --soundtest` |
| Gunship rounds into a block: holes, then brought down | `--preset=cqb:foot --cqbtown=1 --shelltest` |
| Rounds chipping walls | `--preset=cqb:foot --cqbtown=1 --chiptest` |
| What a collapse costs in frame time | `--preset=cqb:foot --cqbtown=1 --collapseprof` |
| Facades | `--preset=cqb:foot --cqbtown=1 --facadetest` (`--facadeshot=DIR`, windowed) |
| Holes in walls | `--preset=cqb:foot --holetest` (`--holeshot=DIR`, windowed) |
| Craters under buildings | `--preset=cqb:foot --cqbtown=1 --cratertest` (`--cratershot=DIR`) |
| Towns mended between matches | `--preset=cqb:foot --cqbtown=1 --mendtest` |
| Furniture, photographed | `--preset=cqb:foot --cqbtown=1 --furnishshot=DIR` (windowed) |
| Rounds through a room's furniture, by what it is made of | `--preset=cqb:foot --cqbtown=1 --furntest` |
| Windows shot out (cars, lorries, upstairs), or gone with the wall they were set in, and none upstairs with a wall or furniture across it | `--preset=cqb:foot --cqbtown=1 --glasstest` |
| What opening a building up costs as someone walks to it, step by step; `=whole`: built in one go instead -- each building's `[openb]` line must be the same | `--preset=cqb:foot --cqbtown=1 --openbench[=whole]` |
| Doors in the town's buildings: opened, barged, shot, blown in, each of the four kinds (`DoorLook`) | `--preset=cqb:foot --cqbtown=1 --doortest` |
| Ladders left against nothing | `--preset=cqb:foot --ladderfall` |
| Ruins: rounds through what is left | `--preset=ground:foot --ruintest` |
| Ruins: nothing hanging in the air | `--preset=ground:foot --hangtest` |
| A rocket into a scaffold; three at a crane's mast and how soon it lies still; a tower brought down onto one (`--rigshot=DIR`, windowed, for pictures) | `--preset=cqb:foot --cqbtown=1 --rigtest` |
| Whether a town has its crane | `--preset=cqb:foot --cqbtown=N --craneprobe` |
| Building sites, photographed | `--preset=cqb:foot --siteshot=DIR` |
| The street fight end to end (arena, buildings, routes, soldiers) | `--preset=cqb --cqbtest` |

## On foot

| Check | Command |
|---|---|
| Cover | `--preset=cqb --covertest` |
| How the men fight: somebody behind something, three in plain view, an empty rifle, an empty pistol, a rifle on the ground, a sentry, a dog | `--preset=cqb:foot --cqbtown=1 --aitest` |
| What the AI carry: a flashbang and in after it, blinded men, a man in the middle of a fire, a claymore, a mine, C4 on armour, a claymore of theirs shot; a car whose driver is dead | `--preset=cqb:foot --cqbtown=1 --equiptest` (and `--cqbtown=2`) |
| What he does to himself: falls, walls under a canopy, his own explosives | `--preset=cqb:foot --cqbtown=1 --harmtest` |
| A medic bag, an ammo box, a beacon, a repair tool: who they see to and who not, a hurt man going to one, a medic putting one down | `--preset=cqb:foot --cqbtown=1 --kittest` |
| The recon drone: flown, up against a wall, who it sees and who not, his own eyes back, home again, one of theirs, shot down | `--preset=cqb:foot --cqbtown=1 --quadtest` |
| A flare: how high, how long, two at a time, the AI's at night | `--preset=cqb:foot --cqbtown=1 --flaretest` |
| The service record: rounds, hits, a kill and its distance, a death, the end of a match, what is kept, wiping it | `--preset=cqb:foot --cqbtown=1 --recordtest` |
| The AI's killstreaks: what counts towards one, every one of them called in by either side in a fight that is going on, a gunship shot down (every other test runs without them) | `--preset=cqb:foot --cqbtown=1 --teams=16v16 --aistreaktest` |
| A campaign mission walked through by itself, every wait short and everything cleared as it is asked for (N from 0 to 16) | `--preset=campaign:foot --campaign=N --campaignauto` |
| Pointing out a place and a man, sending the fire team and calling it back | `--preset=cqb:foot --cqbtown=1 --marktest` |
| A street fight for points: where the three are, how one changes hands, both sides taking them, the match ending on them | `--preset=cqb:foot --cqbtown=1 --points=6 --pointstest` |
| Smoke and fire, one of the AI throwing over a wall, one running from a grenade | `--preset=cqb:foot --cqbtown=1 --lobtest` (and `--cqbtown=2`) |
| The Javelin over the top and straight in, smoke against both, a vehicle's two panels, its radar, an older survival kit (the straight shot at 520 m still fails) | `--preset=free:f16 --javelintest` |
| Benches in the street | `--preset=cqb --benchtest` |
| Rifle rested on something | `--preset=cqb:foot --resttest` |
| Arms rig on every gun | `--preset=cqb:foot --armstest` |
| Hitboxes | `--preset=cqb:foot --hitboxtest` |
| Ragdoll | `--preset=cqb:foot --dolltest` (`--dollshot=DIR`) |
| Rounds and blasts into somebody lying dead: how much they move him, how soon he is still again | `--preset=cqb:foot --cqbtown=1 --ragshot` |
| Cars, bodies and boxes put on top of the dead: nobody is thrown up | `--preset=cqb:foot --cqbtown=1 --ragpop` |
| A dozen men killed every way, four of them upstairs, then shot into and blown about: no limb whirls, none goes into the floor, all come to rest | `--preset=cqb:foot --cqbtown=1 --ragstress` |
| What comes off a man | `--preset=cqb:foot --gibtest` |
| Run over | `--jet=veh:car_saloon --preset=free --runovertest` |
| Dying to a heavy round | `--preset=cqb:foot --cqbdie` (windowed) |
| Kill feed through walls | `--preset=cqb --feedtest` |
| Mortar | `--preset=cqb:foot --mortartest` |
| Sentry gun | `--preset=cqb:foot --sentrytest` |
| Heavy machine gun | `--preset=cqb:foot --hmgtest` |
| Grenade | `--preset=cqb:foot --grenadeshot` |
| Slow motion | `--preset=cqb:foot --slowtest` |
| Scope sharpness | `--preset=cqb:foot --scopesharp` (windowed) |
| Prone with a scope | `--preset=cqb:foot --pronescope=DIR` (windowed) |
| First-person arms; the revolver throws out what was fired and no more; his own insides not before his eyes | `--preset=cqb:foot --cqbtown=1 --fparms=DIR` (pictures too, windowed) |
| The MGL: a tube a shot, the fired cases and no others out, loading broken off, put away half loaded and taken up again | `--preset=cqb:foot --cqbtown=1 --mgltest=DIR` (pictures too, windowed) |
| How he carries his weight, stepping aside and stopping, and takes a knock | `res://scenes/body_lab.tscn -- --bodylab=DIR` (pictures too, windowed) |
| Guns, photographed | `--preset=cqb:foot --gunshots=DIR` (windowed) |
| Bodies at range | `--preset=cqb:foot --farbody=DIR` (windowed) |
| Air drop | `--preset=cqb:foot --droptest` |
| Killstreak helicopter | `--preset=ground:foot --helistreak` |
| Range: zeroing, steadiness, scoring | `--preset=range:f16 --zerotest` · `--steadytest` · `--rangetest` |
| Range, photographed | `--preset=range:f16 --rangecam=DIR` · `--rangebodies=DIR` |
| Range bodies shot down by bursts (head/chest/leg, three calibres): how high any limb goes, how far its floor gets into it | `--preset=range:f16 --rangepop` |

## Zombies, bodies and wounds

| Check | Command |
|---|---|
| Survival end to end | `--headless ... --preset=zombies:foot --zombietest` |
| Bodies / skin / cloth / gore, photographed | `--preset=zombies:foot --bodyshot=DIR` · `--skinshot=DIR` · `--clothshot=DIR` · `--goreshot=DIR` · `--organshot=DIR` (windowed) |
| Skinning cost | `--preset=zombies:foot --skinperf=N` |
| Cars: wrecks, parts, sync, driving | `--preset=zombies:foot --carwreck=DIR` · `--carparts=DIR` · `--carsync=DIR` · `--driveshot=DIR` (windowed) |
| Shots: pistol, shotgun, scope, muzzle flash | `--preset=zombies:foot --pistolshot=DIR` · `--shotshot=DIR` · `--scopehit=DIR` · `--flashshot=DIR` (windowed) |
| Charges | `--preset=zombies:foot --chargetest=DIR` (windowed) |

## Vehicles, roads and races

| Check | Command |
|---|---|
| Race course | `--preset=race --racetest` |
| Bridge rails | `--preset=race --railtest` |
| Car into a house front | `--preset=race --crashtest` |
| Handling: turning circle by speed; lean, brakes and handbrake turns | `--headless ... --jet=veh:car_saloon --preset=free --drivetest --turntest` · `--slidetest` |
| Smoke columns off wrecks (`=DIR` saves pictures, windowed) | `--jet=veh:car_saloon --preset=free --smoketest` |
| Aircraft in pieces: wings and all lie on the ground; smoke off wings, ground targets, a rocket | `--jet=veh:car_saloon --preset=free --piecetest` (`=DIR` for pictures, windowed) |
| Fuel tanker: leaks, trail, fire, going up (`=DIR` saves pictures, windowed) | `--jet=veh:car_tanker --preset=free --tankertest` |
| Fuel tanker parked in a town: rounds, a grenade, lighting the pool and the stream | `--headless ... --preset=cqb:foot --cqbtown=2 --drivetest --tankertest` |
| Shooting from a car | `--preset=race --cargunstest` |
| Police chase / stop | `--preset=police --policetest` · `--busttest` |
| Tank vs aircraft | `--preset=ground:veh:m1a2 --tankair[=kind]` |
| The keys and the trigger from a tank's seat | `--jet=veh:m1a2 --preset=free --keytest=mbt` |
| Wheels after cars are blown up | `--preset=cqb --wheeltest` |
| Roads: driving, junctions, bridges | `--preset=free:f16 --navdrive` · `--junctions` · `--bridgedrive` · `--bridgeprobe` · `--bridgefall` |
| Road clearance | `--preset=free:f16 --roadclear` · `--propclear` · `--rampground` |
| Scatter / density | `--preset=free:f16 --densetest` · `--jet=foot --preset=ramp --scattertest` |

## Aircraft and ships

| Check | Command |
|---|---|
| Landing | `--preset=takeoff --jet=NAME --landtest[=18\|=close\|=final]` |
| Ground handling | `--preset=takeoff:c130 --groundtest=taxi` · `--preset=free:c130 --groundtest=belly` |
| Navigation | `--preset=free:f16 --navtest` · `--navfly` |
| Wing strikes / head-on | `--preset=free:c130 --wingstrike` |
| Small arms against aircraft | `--preset=ramp:c130 --smallarms[=KIT]` |
| C-130 hold: walking, grenades, car, firing, copilot | `--preset=free:c130 --holdcar` · `--holdnade` · `--holdfire` · `--nadetest` · `--copilottest` |
| C-17 seats / hold scan | `--preset=free:c17 --seatwalk` · `--holdscan` |
| Ramp | `--preset=ramp:c130 --ramptest` |
| Getting out | `--preset=takeoff:f16 --uexit` |
| AC-130 rate of fire | `--preset=free:ac130 --rofltest` |
| Helicopter deck | `--preset=free:ah64 --helideck` |
| ICBM | `--preset=free --icbmtest=KIND,KM` |
| Strike: lock on, MIRV | `--jet=veh:KIND --preset=strike --maplocktest` · `--jet=veh:tel_oreshnik --preset=strike --mirvlocktest` |
| Artillery fire map | `--jet=veh:m109 --preset=ramp --firemaptest` |
| Ship stairs | `--jet=sea:amphib --preset=free --stairshot=DIR` (windowed) |
| Starship: walking about inside | `--preset=starship --shipwalk=DIR` (windowed) |

---

## Multiplayer

Two copies, the host first. Each pair is one check:

| Check | Host | Join |
|---|---|---|
| Ground match | `--preset=ground:foot --mptest=host` | `--preset=ground:foot --mptest=join` |
| Loadouts | `--preset=free:f16 --mploadout=host` | `--preset=free:f16 --mploadout=join` |
| Starship between two machines | `--preset=starship --shipnet=host` | `--preset=starship --shipnet=join` |
| C-130 hold | `--preset=free:c130 --holdnet=host` | `--preset=free:c130 --holdnet=join` |
| Zombie survival | `--headless ... --preset=zombies:foot --zombienet=host` | `--headless ... --preset=zombies:foot --zombienet=join` |

`tools/holdnet.sh` and `tools/shipnet.sh` start the C-130 and starship pairs.

A plain session: `--host` on one machine, `--join=ADDRESS` on the other.

---

## Static checks

```
python3 tools/lint_gd.py                         # a second; catches what a headless run misses
godot --headless --editor --quit --path .        # the authoritative load: script errors
```
