<p align="center"><img src="assets/logo.png" width="128" alt="organon"></p>

<h1 align="center">organon</h1>
<p align="center"><em>an instrument of intuition.</em></p>

---

wow forever stuff made with claude. built from the source, made to look native.

## what it is

organon is an addon for world of warcraft: forever. it is built exclusively from blizzard's own ui atlas, so
it looks and feels as though it were part of the game, and it tweaks things in the ways they should have been.

## true north

a quiet set of corrections to the interface. each one starts as a single small irritation, worked over until the
fix looks like something the game always had. if it still looks added, it isn't finished.

## status

a prototype. it works in the game today, it moves quickly, and there are no releases yet. the version stays at
0.1.0 while it settles. needs world of warcraft: forever (interface 16001).

## the name

*organon* (/ˈɔːr.ɡə.nɒn/ · or-guh-non), from the ancient greek ὄργανον, órganon: "instrument," "tool,"
"organ of sense." it is the traditional title of aristotle's treatises on logic and method. in philosophy it was
never a doctrine so much as the apparatus used to think clearly.

here it is a native-feeling addon, refining the interface along the lines it was always meant to follow. it
doesn't ask for attention. our motto is the same as the name's quiet claim: *an instrument of intuition.*

## what's in it

everything is off until you turn it on. `/organon` opens the settings.

### settings

a window in the manner of blizzard's own settings, or flareui's when flareui is loaded. flareui is never required. sections fold shut.

### looking for group

filters for the stock group browser. no second list, no new art. the browser stays the browser.

- gear menu filters: a playstyle filter and a reset, under `show all level ranges`, where you would look for it.
- inline filter: a filter button in the toolbar beside the activity dropdown. its menu holds groups (role
  available, has a tank, has a healer, no bosses defeated), players (tank, healer, damage, and which classes
  to show) and playstyle.

### bags & looting

three separate things that sit close together. junk is for vendoring. the incinerator is for destroying. make room
is for full bags.

**junk** is a small window for the cheapest junk in your bags, the things you mean to sell. scale, icon size,
spacing, growth, fading and the rest are in edit mode, in the window's own settings.

- ctrl + click deletes a stack.
- a white or marked item turns red on the first click and goes on the second.
- middle click hides an item for good.
- grey items only by default. green and better are never listed. quest items and equipment sets are left alone.
- if auctionator is loaded it can price by the last scan instead of the vendor.

marking is a key click on an item in your bags, loot or a chat link: once for junk, twice to keep, a third time
clears it. with flareui's bags there is also a small coin button for it.

**the incinerator** is for the items you don't think are worth carrying at all, not even to a vendor. you list
them, and it destroys them, always after a confirmation. it lives in the bag's portrait menu, or beside the sort
button. the game won't let an addon delete on its own, so listed items go on your next click.

**make room** is for when your bags are full. a loot click destroys your cheapest junk first (marked or grey, and
only if it is worth less than the loot), so you can loot without sifting through the bags. it uses your junk marks, so marked
items are fair game, but it works without the incinerator and without the junk window showing. turning it on switches off the junk deleting of flareui, polestar
and ellesmereui, so only one of them is at work. the incinerator and make room are separate options, both off
until you turn them on.

**lists** keeps it all in one place: auto-incinerate, marked as junk, marked to keep, hidden from the window.
drop an item on the box to add it, take one off with its red cross.

### tooltips

waylaid crates: hover a crate and a favor line shows the cheapest way to fill it, priced from auctionator's last
scan. hold shift to list everything it takes, cheapest first. needs auctionator.

### quality of life

edit mode nudge: positioning controls for the frame you select in edit mode, on blizzard's and flareui's frames.
x and y in pixels from the centre of the screen, arrow keys (1 pixel, shift 10), and undo. a few extras, each
its own option: distance between (the free space to the next frame), center h and center v, and a mirror
helper. an option, turned on in quality of life > convenience.

## commands

- `/organon` opens the settings.
- `/organon version` prints the version.
- `/organon junk reset` puts the junk window back where it started.
- `/organon help` lists them.

## good to know

- the language filter in looking for group isn't built. the game's search sends no language to filter on.
- the game blocks addons from deleting items on their own, so the incinerator always waits for a click.
- settings are saved in `OrganonDB`, in your own saved variables. delete that file to start over.

## on principle

no telemetry. nothing leaves your machine. no custom art: if blizzard drew it, we use it. no patching of other
addons. its own saved variables, and its own settings.

## install

copy the `Organon` folder into your wow forever `Interface\AddOns\` folder (the `_forever_` one), then `/reload`
in game. `/organon` opens the settings.

it stands alone. two optional pairings: flareui, for the matching look and its edit mode frames, and auctionator,
for junk and waylaid crate prices.

## feedback

bugs and ideas are welcome as [issues](https://github.com/opher290/organon/issues). see
[`CONTRIBUTING.md`](CONTRIBUTING.md) before sending code.

## credits

[LibEditMode](https://github.com/p3lim-wow/LibEditMode) by p3lim is bundled unmodified, under its own license
(`Organon/Libs/LibEditMode/LICENSE.txt`). the look is borrowed with affection from flareui, which organon only
checks for and never uses.

## license

gpl-3.0-or-later. see `LICENSE`.
