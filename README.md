# Organon

Organon is a testbed for [FlareUI](https://github.com/malkkav/FlareUI), the WoW: Forever addon by Malkkav.
We build and try features here, and the ones that work are offered upstream to FlareUI. It isn't part of
FlareUI and isn't made by its author.

Organon is its own addon. It loads beside FlareUI, never changes FlareUI's files or saved settings, and
can be deleted at any time to leave FlareUI exactly as it was.

## Install

Copy this folder into `World of Warcraft\_classic_beta_\Interface\AddOns\Organon` (the folder must be
called `Organon`), next to `FlareUI`. Restart the game fully the first time.

## Options

Every option starts off. Type `/organon` to see them, and `/organon <option>` to switch one.

| Option | Command | What it does |
|---|---|---|
| **Hide While Mounted** (Off) | `/organon mounted` | Hides the Cooldown Manager while you ride, fly or travel in a travel form. |
| **Hide Out of Combat** (Off) | `/organon outofcombat` | Shows the Cooldown Manager only while you're in a fight. |

Both hide Blizzard's Cooldown Manager viewers (Essential, Utility, Tracked Buffs and Tracked Bars), with or
without FlareUI's Cooldown Manager look. Edit Mode always shows them, so you can still move them.

## Layout

Files sit where they would in FlareUI, so a feature can be lifted upstream file by file:

- `Core.lua`: saved settings (`Organon_DB.profile`, keyed like FlareUI's `ns.db.profile`) and module start-up
- `Modules/`: one file per feature, in FlareUI's module shape
- `Settings/`: the `/organon` command, until Organon has a panel
- `Locales/`: player-facing text, through `L["..."]`
- `tools/tests/`: offline tests with WoW API doubles (`tools/tests/fixtures/wow.lua`)

## Tests

```bash
for t in tools/tests/*.lua; do luajit "$t" || echo "FAILED: $t"; done
luacheck --config tools/.luacheckrc .
```

CI runs both on every pull request and asks for at least 80% Lua line coverage, as FlareUI's does.
Combat lockdown, taint and how things look can only be checked in game.

## Licence

Organon reuses a few lines of FlareUI (MIT, see [`LICENSES/FlareUI-MIT.txt`](LICENSES/FlareUI-MIT.txt)).
