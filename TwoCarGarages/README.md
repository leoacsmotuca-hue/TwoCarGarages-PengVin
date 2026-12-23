# Two-Car Garages

You can easily squeeze two cars into those 1-car garages they sell, so why don't we do that and almost double the
number of vehicles we can register?

This GTA VI story-mode mod turns 11 one-car garages into real two-car garages: every garage sold in the Vice City
Real Estate app, except the small storage unit from the Halifax mission, which really is too small. The game handles
both cars itself: the door opens for the second car, both cars are registered, they come back on their own spots after
you die or reload, and ScooterBros sees them like any other parked car.

It changes two pieces of the game's data (which garage size each property gets, and where each car parks) and
upgrades the garages you already own in your saves. No game files are included: the installer builds the edit from
your own copy.

**Version 1.1.0.** Made for GTA VI 1.0.2.1 (Xbox Series build) running on PC under a compatibility
layer (VIctory, darner, larp and its forks such as VODKA). Story mode only. Not affiliated with Rockstar Games or
Take-Two.

## Quick install

1. Close the game.
2. Unzip this folder anywhere.
3. Double-click **Install Two-Car Garages.bat**. If Windows warns about a file from the internet, choose **Run**
   (or **More info > Run anyway**).
4. It lists the folders it found, each labelled with its launcher. **Press Enter, type Y**, and wait a few minutes.
   Then play as usual.

Details, options and uninstalling are below.

## The garages

- 7th Ave Garage
- Atlantic Court Garage
- Bonita Court Garage
- Del Rio Boulevard Garage
- Mitchel Auto Center
- Paradise Garage (its indoor part; its outdoor spot is unchanged)
- Persistence Road Garage
- Port Gellhorn Station Garage
- Shore Court Garage (its indoor part; its outdoor spot is unchanged)
- Vela Rota Drive Garage
- Wyatt Motors

Each one has two parking spots recorded in the game: car 1's spot moves to one side and car 2 gets the other side.
Story garages that are already two-car, houses, the small store-and-bolt garage and GTA+ garages are not changed.

## What you need

- GTA VI 1.0.2.1 running under a PC layer, and the game closed while you install.
- About **10 MB** per launcher. (1.0.x needed a 20 GB archive copy; 1.1.0 removes it.)
- Windows 10 or 11 and an internet connection for the first install.

## Install

1. Back up your saves yourself too, if you like (the installer also does).
2. Close the game.
3. Unzip this folder anywhere and double-click **Install Two-Car Garages.bat**.
4. It shows the mods folders and saves folders it found, each labelled with its launcher (larp / LarpCity, VODKA,
   larp-more-better, VIctory, darner), and where your saves get backed up. Most people just press Enter. Only if one
   of your launchers keeps its mods or saves somewhere custom (a launch script that sets `LARP_DATA_DIR` or
   `LARP_MODS_DIR`, or a portable install), paste that folder when it asks.
5. Type **Y**. It takes a minute or two.
6. Start the game through your launcher as usual.

What the installer does, in order:

1. Finds the game folder (the one with `game_scarlett_master.exe`), your launchers' mods folders and your saves.
2. Downloads its tools into `%LOCALAPPDATA%\TwoCarGarages\tools`, each from its official release and checked:
   [vicerpf](https://github.com/0x000NULL/vicerpf) v0.5.0 and the mod loader
   [vicerpf-modloader](https://github.com/0x000NULL/vicerpf-modloader) v0.2.1 (both SHA-256 pinned) and, if you don't have Node.js 18 or
   newer, [Node.js](https://nodejs.org) v24.20.0 (checked against nodejs.org's SHASUMS256).
3. Takes the two small archives that hold the garage data out of your game (`catalog_sp.rpf` and `script_data.rpf`
   in the story pack), applies the garage changes, rebuilds just those two with vicerpf (about 9 MB) and checks that
   they read back with exactly those changes.
4. Puts them in each mods folder as loose files (`mods\loose\twocar-garages\story000\...`), which the mod loader
   gives the game in place of its own. Nothing of the game is rebuilt. It adds the loader where there is none, updates
   an older official one to 0.2.1, and removes 1.0.x's 20 GB archive copy (or its shared link) if it finds it.
5. Copies each saves folder to `%LOCALAPPDATA%\TwoCarGarages\save-backups`, then upgrades the garages from the list
   that each save owns. For that it uses the save core of the
   [GTA VI save editor](https://github.com/0x000NULL/gta6-save-editor) (MIT), downloaded from its official page. In
   each save it changes one value per garage (the garage item `garage_01` becomes `garage_02`), and only after
   rebuilding the save and checking that it reads back with nothing else changed. A save it can't check is left alone.

Options for the command line (`scripts\install.ps1`): `-DryRun` (build and check everything, change nothing),
`-GameDir`, `-ModsFolder a,b`, `-SavesFolder a,b`, `-NoAutoDetect`, `-SkipSaves`, `-Yes`.

## Known issue: larp-more-better

The mod installs into larp-more-better, but the official mod loader (vicerpf-modloader, 0.2.1 included) doesn't hook
there yet, so its garages stay one-car. A fix is waiting to be merged:
[vicerpf-modloader#1](https://github.com/0x000NULL/vicerpf-modloader/pull/1) (tested with 1.1.0's loose files in
larp-more-better). Once it's in a loader release, a new version of this mod will use it. larp / LarpCity, VODKA,
VIctory and darner work now.

## Uninstall

Close the game and double-click **Uninstall Two-Car Garages.bat**. It removes the mod from every folder it was
installed into (and the mod loader, if the installer added it and nothing else uses it).

Your saves aren't changed. A garage that holds two cars will show only one without the mod, but the second car is
**not lost**: it stays registered, and when you take it out it becomes your personal car like any other. If you want
it parked somewhere specific, drive it out before uninstalling.

## Questions

**How big is it?** About 9 MB in each mods folder. Version 1.0.x wrote an edited copy of the game's 20 GB story
archive, because the mod loader could only swap whole archives then; since vicerpf-modloader 0.2 it can read loose
files, so 1.1.0 ships just the two small archives that hold the garage data. Installing 1.1.0 over 1.0.x removes the
20 GB copy.

**Do I need to re-run it after copying saves between launchers?** The garage upgrade lives in the save, so it travels
with it. The mod itself has to be in each launcher's mods folder: run the installer again and add that launcher's
folder.

**Garages I buy later?** Garages from the list that you buy after installing should come as two-car garages
straight away (not tested yet, since our test saves already owned them all).

**Other mods?** Plugin mods (ViceHook, Kerosene, Homestead...) don't touch archives and are fine as far as we know.
Other vicerpf mods keep working. If another mod also replaces `catalog_sp.rpf` or `script_data.rpf`, only one of
them can win (for loose files, the mod whose folder name comes first).

**Something went wrong with a save?** Copy the folder from `%LOCALAPPDATA%\TwoCarGarages\save-backups` back over your
saves folder (game closed).

## Tested

On VODKA and larp (larp forks), GTA VI 1.0.2.1. Port Gellhorn Station Garage held two cars, kept them through a reload
and a death, and the door opened for the second car. Uninstalling with two cars inside: the garage went back to one
visible car, and the second car stayed registered. The other garages were spot-checked on larp the same way (the second
car goes in, both fit, both come back after a reload).

1.1.0's loose files: installed by the installer on VODKA with the official vicerpf-modloader 0.2.1, the game read both
small archives from the loose folder, reached the world and closed normally, with no failed read. The same in
larp-more-better with the loader fix from vicerpf-modloader#1 (Kerosene loaded beside it). The two archives the
installer builds are byte for byte the ones 1.0.x's rebuilt 20 GB archive held. Upgrading a 1.0.x install (three
launchers sharing one 20 GB copy) removed the copy and freed the space.

## How it works

GTA VI decides how many cars a garage holds by the **garage item** the property gets: `garage_01` has one spot,
`garage_02` two (the item catalog, `pack/story000/story000.rpf/data/itemdatabase/catalog_sp.rpf/catalog_sp.zmt`, gives
each property a contents template: property > garage container > `garage_0N`). Where each car parks is in the
real-estate data (`.../levels/americas/script_data.rpf/realestate_data.zmt`): every garage lists points, and a point named
`slotid_vehicle_N` is spot N's position and heading. One-car garages only have spot 0.

For each of the 11 garages the mod:

1. switches its catalog template's indoor `garage_01` to `garage_02`;
2. moves spot 0 to one side and adds spot 1 on the other, both recorded in the game with a real car (and both at the
   floor height of the game's own spot);
3. upgrades the garages you already own in your saves (the catalog only applies when a garage is first given to you):
   the one `garage_01` value of that garage becomes `garage_02`.

The installer does all three from your own files. Both data files sit in small archives inside the 20 GB story
archive (`catalog_sp.rpf` about 6 MB, `script_data.rpf` about 3.5 MB); the installer rebuilds just those two and
vicerpf-modloader 0.2 serves them to the game as loose files under the story pack's mount (`story000`).
`data/garages.json` holds the garages and their recorded spots.

## Contributing: more garages

`dev/recorder` is the ViceHook Lua mod the spots were recorded with (ViceHook 0.9.1 or newer; copy its `mod` folder to
`scripts\twocar` next to `ViceMenu.asi`). In a garage, park a car where car 1 should go and use **Record car #1 spot**,
then where car 2 should go and **Record car #2 spot**; it checks the gap and writes `spots.txt`. Offline tests:
`lua tools/test.lua` inside `dev/recorder` (Lua 5.4). `dev/research` has the scripts used to read the catalog, the
real-estate data and saves; `dev/spots-recorded.txt` is the raw recording.

## Changes

- **1.1.0:** no more 20 GB: the two small archives are installed as loose files (about 9 MB), which
  vicerpf-modloader 0.2 serves in place of the game's. Installing over 1.0.x removes the 20 GB copy. vicerpf 0.5.0.
- **1.0.1:** two launcher folders that are really one folder (a junction or link, for example a VIctory folder that
  points to darner's) are installed into once; 1.0.0 gave the second name its own 20 GB copy.
- **1.0.0:** first release.

## Credits

- **vicerpf** and **vicerpf-modloader** by 0x000NULL (MIT): reading, rebuilding and loading game archives.
- **GTA VI save editor** by 0x000NULL (MIT): its save core (decrypting, rebuilding and signing saves) is downloaded
  and used by the installer.
- **Save Garage** by NotHGM (GPL-3.0): its notes on how saves store garages (`garage_0N` has N spots) made the save
  step possible. No code from it is used.
- **ViceHook** by 0x000NULL (MIT): the spots were recorded in game with a ViceHook Lua mod.
- **Kerosene's research wiki** (kerosene.gg/research): the item catalog and RPF9 write-ups.

## License

MIT for this package's scripts and data (see LICENSE). The tools it downloads keep their own licences.
