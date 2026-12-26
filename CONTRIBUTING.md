# contributing

organon is small on purpose. each feature solves one irritation and should look like the game always had it.

## before you open a pull request

- open an issue first. say what bothers you and what you would expect to see.
- one idea per pull request.
- everything is off by default, and every option gets a short description.
- blizzard's own art only: its atlases, fonts, sounds and templates. no custom art.
- no telemetry, and no patching other addons.
- player-facing text goes through `L["..."]`, never straight into the code.
- keep to lua 5.1. the game does not understand newer syntax such as `goto`, and the tests will not always catch it.

## tests

they load the real addon files against stand-ins for the game, from the repo's root:

```bash
for t in tools/tests/*.lua; do case "$t" in */helpers.lua) continue;; esac; luajit "$t" || echo "FAILED: $t"; done
```

passing tests don't prove it looks right. check it in the game too.

## license

by contributing you agree your work is released under gpl-3.0-or-later, like the rest of organon.
