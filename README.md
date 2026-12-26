<p align="center"><img src="assets/logo.png" width="128" alt="organon"></p>

<h1 align="center">organon</h1>
<p align="center"><em>an instrument of intuition.</em></p>

---

open source, built from the source, forever. made with claude.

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
- remember playstyle: create listing's playstyle dropdown gains a remember my choice box, so your pick is there next
  time.

### bags & looting

two things that sit close together: the make room overlay, and the lists that feed it.

**the make room overlay** is for a full bag, so you needn't sift through it. a small window lists your cheapest
junk: grey items, and anything on the marked for vendor list. with the bags full, a loot click first destroys the
cheapest of it, only if it is worth less than the loot. it never touches the marked for keepsake list.

- ctrl + click deletes a stack. a white item, or one marked for vendor, turns red on the first click and goes
  on the second.
- middle click puts an item on marked for keepsake.
- an incinerate button sits above the overlay when something is marked for destroy. each click destroys one
  stack at once. you are asked only when you put an item on the list. the game allows one delete per click, so it
  can't be faster than that.
- scale, icon size, spacing, growth, fading and the rest are in edit mode, in the overlay's own settings.
- grey items only by default. green and better are never listed. quest items and equipment sets are left alone.
- if auctionator is loaded it can price by the last scan instead of the vendor.
- off until you turn it on. while it is on it switches off the junk deleting of flareui, polestar and
  ellesmereui, so only one of them is at work. turning it off puts them back.

**lists** is where you say what each item is, in three ways:

- marked for destroy: destroyed with the overlay's incinerate button.
- marked for vendor: listed in the overlay and sold by auto-vendor.
- marked for keepsake: never offered by the overlay, never destroyed, never auto-vendored.

an item goes on a list with a key click in your bags, loot or a chat link, or with flareui's small coin button,
onto the list chosen in a dropdown. clicking it again takes it off. you can also drop an item on the box in the
list, and take one off with its red cross.

**auto-vendor** (off by default) sells everything marked for vendor when you open a vendor, up to 12 stacks per
visit, which is what the game's buyback holds. hold shift to skip it. flareui's own auto-sell still handles grey
items.

### tooltips

both need auctionator, and both are off until you turn them on.

- waylaid crate prices: hover a crate and a favor line shows the cheapest item that fills it, priced from
  auctionator's last scan. an option lets shift list everything the crate takes, cheapest first.
- craftsman's writs: hover a writ and a line shows auctionator's price for the item it asks for.

### quality of life

edit mode nudge: positioning controls for the frame you select in edit mode, on blizzard's and flareui's frames.
x and y in pixels from the centre of the screen, arrow keys (1 pixel, shift 10), and undo. three extras, each its
own option: show gaps between frames (the free space to the next frame), centering buttons (center h and center
v) and a mirror button. an option, turned on in quality of life > convenience.

## commands

- `/organon` opens the settings.
- `/organon about` opens the about card.
- `/organon version` prints the version.
- `/organon junk reset` puts the junk window back where it started.
- `/organon help` lists them.

## good to know

- the language filter in looking for group isn't built. the game's search sends no language to filter on.
- the game blocks addons from deleting items on their own, so the incinerate button destroys one stack per click.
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
