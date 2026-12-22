<p align="center"><img src="assets/logo.png" width="128" alt="organon"></p>

<h1 align="center">organon</h1>
<p align="center"><em>an instrument of intuition.</em></p>

---

organon is an addon for world of warcraft: forever. it is built exclusively from blizzard's own ui atlas, so
it looks and feels as though it were part of the game, and it tweaks things in the ways they should have been.

wow forever stuff made with claude. built from the source, made to look native.

## the name

*organon* (/ˈɔːr.ɡə.nɒn/ · or-guh-non), from the ancient greek ὄργανον, órganon: "instrument," "tool,"
"organ of sense." it is the traditional title of aristotle's treatises on logic and method. in philosophy it was
never a doctrine so much as the apparatus used to think clearly.

here it is a native-feeling addon, refining the interface along the lines it was always meant to follow. it
doesn't ask for attention. our motto is the same as the name's quiet claim: *an instrument of intuition.*

## what's in it

everything is off until you turn it on. `/organon` opens the settings.

### settings

a window in the manner of blizzard's own settings, or flareui's when flareui is loaded. flareui is never required.

### looking for group

filters for the stock group browser. no second list, no new art. the browser stays the browser.

- the gear menu gains a playstyle filter, a reset, and two toggles for the buttons below. it sits under
  `show all level ranges`, where you would look for it.
- a filter button in the `groups` header: role available, has a tank, has a healer, no bosses defeated.
  the header keeps count of what is on.
- a filter button in the `players` header: tank, healer, damage, and which classes to show.

### bags & looting

a small window for the cheapest junk in your bags. it can stay hidden until the bags are nearly full. scale,
spacing and the rest are in edit mode.

- ctrl + click deletes a stack.
- a white or marked item turns red on the first click and goes on the second.
- middle click hides an item for good.
- grey items only by default. green and better are never listed. quest items and equipment sets are left alone.
- if auctionator is loaded it can price by the last scan instead of the vendor.

marking is a key click on an item in your bags, loot or a chat link: once for junk, twice to keep, a third time
clears it. with flareui's bags there is also a small coin button for it.

the incinerator destroys an item on purpose, always after a confirmation, and can remember what should be
destroyed the moment it reaches your bags. it lives in the bag's portrait menu, or beside the sort button.

### quality of life

edit mode nudge: a `position` section in the edit mode settings of blizzard's and flareui's frames. x and y
boxes with a minus and plus on each side, a step of 1, 10 or 0.1 pixel, and a button to centre sideways.
an option, turned on in quality of life > convenience.

## on principle

no telemetry. nothing leaves your machine. no custom art: if blizzard drew it, we use it. no patching of other
addons. its own saved variables, and its own settings.

## install

copy the `Organon` folder into your wow forever `Interface\AddOns\` folder, then `/reload`.

## license

gpl-3.0-or-later. see `LICENSE`.
