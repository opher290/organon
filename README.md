<p align="center"><img src="assets/logo.png" width="128" alt="organon"></p>

<h1 align="center">organon</h1>
<p align="center"><em>an instrument of intuition.</em></p>

---

organon is an addon for world of warcraft: forever. it is built from blizzard's own atlas, fonts, sounds and
templates, so it sits in the interface as if it had always been there. it changes a few things the way they
probably should have gone in the first place, and then it gets out of the way.

wow forever stuff made with claude. built from the source, made to look native.

## the name

*organon* (/ˈɔːr.ɡə.nɒn/ · or-guh-non), from the ancient greek ὄργανον, órganon: "instrument," "tool,"
"organ of sense." it is the old title given to aristotle's treatises on logic. not a doctrine, only the apparatus
you reach for when you want to think clearly.

this is an apparatus too. it doesn't ask for attention. it sits in the interface, and the interface gets a
little closer to what it was meant to be.

## what's in it

everything is off until you turn it on. `/organon` opens the settings.

### settings

a window in the manner of blizzard's own settings: brown category headers, a list of pages, the page beside it.
when flareui is loaded it takes on flareui's look instead, drawn from the same blizzard textures. flareui is
never required. every option carries a small preview of what it changes, and a line saying what it needs and
what it defaults to.

### looking for group

filters for the stock group browser. no second list, no new art. the browser stays the browser.

- the gear menu gains a playstyle filter, a reset, and two toggles for the buttons below. it sits under
  `show all level ranges`, where you would look for it.
- a filter button in the `groups` header: role available, has a tank, has a healer, no bosses defeated.
  the header keeps count of what is on.
- a filter button in the `players` header: tank, healer, damage, and which classes to show.

### junk

a small window for the cheapest junk in your bags. it can stay hidden until the bags are nearly full.

- ctrl + click deletes a stack.
- a white or marked item turns red on the first click and goes on the second.
- middle click hides an item for good.
- grey items only by default. green and better are never listed. quest items and equipment sets are left alone.
- if auctionator is loaded it can price by the last scan instead of the vendor.
- move it in edit mode.

## on principle

no telemetry. nothing leaves your machine. no custom art: if blizzard drew it, we use it. no patching of other
addons. its own saved variables, and its own settings.

## install

copy the `Organon` folder into your wow forever `Interface\AddOns\` folder, then `/reload`.

## license

gpl-3.0-or-later. see `LICENSE`.
