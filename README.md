# Ashveil

An isometric, turn-based dungeon crawler built with LÖVE and Lunaria.
Reach the stairs on floor 20 to complete the descent at Heart Below.
Press Enter there to continue into Beyond the Veil, or Esc to return to the title.

## Play

Install [LÖVE 11.5](https://love2d.org/) and run `love .` from the repository,
or download `Ashveil-<version>.love` from GitHub Releases and open it with LÖVE.
The minimum window size is 800×600.

| Context | Controls |
| --- | --- |
| Title | Enter begins or continues a descent. N starts a fresh run. Esc quits. |
| Explore | WASD or arrows move. A successful step advances enemies. Blocked steps and browsing are free. |
| Discoveries | Tab cycles nearby targets. F inspects. E interacts. Esc backs out when Leave is available. |
| Supplies | 1 uses a bandage; 2 uses a ration; 3 Clarity; 4 Veil Salt while the Wound is active. At full Vitality you keep the item. |
| Combat | A attacks, B braces, S scouts, F flees. Brace improves the next Scout. Fleeing leaves world enemies alive, but your next step can pass through the retreating foe. Both health bars use one block per point. |
| Character | C opens the character screen. Tab or left/right selects Overview, Stances or Details. Enter adopts a stance. |
| Inventory | I opens supplies and keepsakes. Up/down browses; Enter uses the selected supply. |
| Equipment | G opens carried gear. E equips and U unequips immediately. |
| Preparation | P opens the loadout preview once you have gear. Up/down selects a slot, left/right changes it. Enter applies everything; Esc discards changes. |
| Journal | J opens field notes once something is recorded. M opens the surveyed map. Left/right changes sections; up/down browses. On the map, R traces a surveyed route and P pins a location. |
| Narrative | Enter, Space or left click continues. Temporary notices need no input. |
| Display | F2 toggles reduced motion, F3 diagnostics, F11 fullscreen. |

Pages unlock as they gain content: Inventory with your first supply, keepsake or
currency, Equipment with your first item, Preparation from gear, and Journal
sections as they record something. Character and the surveyed map are always
available. C, I and G switch between sibling pages without leaving the run.

On the map, use up/down to select discovered stairs or unfinished finds.
The ring marks the selected target. Grid offsets show displacement, not a
safe path. R traces a route over surveyed terrain only, ignoring moving
enemies, and P drops or clears a pin for a spot you want to revisit.

### Checkpoints and seeds

While exploring, press **Esc then S** to save. Wait for “Run saved.” before
returning to the title with Q twice. Saving is manual. A new run shares the
same checkpoint history; starting it does not overwrite a save until you save again.
After defeat, R starts a fresh run and Esc returns to the title.

The game alternates `run-a.sav` and `run-b.sav` in LÖVE's `ashveil` save
directory. Continue uses the newest valid checkpoint. The title reports
unreadable checkpoints. Tests use the separate `ashveil-tests` identity.

For a reproducible start, run `love . --seed 177` (integer 1–2147483646).
The pause screen and F3 show the seed. Include the build, seed and actions
when reporting an issue: decisions affect later floors, so a seed alone
doesn't reproduce an entire run.

## Verify and package

Run from the repository root:

```sh
love tests
ASHVEIL_TEST_SEEDS=64 love tests
love tests --profile
love tests --balance
love tests --screens
```

The extended sweep checks 1,344 populated floors. The suite also drives a
keyboard descent to floor 20, checks save recovery, and renders screens from
800×600 to 2560×1080. Profiling measures fixed scenes at 800×600 without vsync;
compare runs on the same renderer. For headless SDL setups that support it,
prefix the LÖVE commands with `SDL_VIDEODRIVER=offscreen SDL_AUDIODRIVER=dummy`.
`--balance` plays scripted campaign styles over several seeds
(`ASHVEIL_BALANCE_SEEDS` controls the count) and reports clears, victories,
retreats and discoveries. `--screens` writes native PNG captures of every major
screen at 100% and 200% interface scale to LÖVE's save directory.

Build a local candidate from **committed HEAD** and run it in isolation:

```sh
set -e
out=$(mktemp -d)
echo "$out"
git archive --format=zip --output="$out/Ashveil-v0.9.0.love" HEAD \
  main.lua conf.lua engine core input render systems world
(
  cd "$out" || exit 1
  unzip -tq Ashveil-v0.9.0.love
  love Ashveil-v0.9.0.love --smoke-test
  sha256sum Ashveil-v0.9.0.love > SHA256SUMS.txt
  sha256sum -c SHA256SUMS.txt
)
```

CI builds and smoke-tests the `.love` package for branch pushes and pull requests.
Pushing a new `vMAJOR.MINOR.PATCH` tag publishes the verified package and its
SHA-256 checksum as a GitHub release after verification succeeds.
