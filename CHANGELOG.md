# Changelog

All notable changes to Custom Game Settings are recorded here. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow [Semantic Versioning](https://semver.org/).

## [Unreleased]

## [0.10.0] - 2026-12-30

### Changed

- Release 15 polish ticket 19: the World Settings tabs carry no dot (user 2026-12-28); Custom Game Settings no longer calls `core.ui.game.worldTabs.setMarker`. Row dots, enemy popup and card dots, and RESET TAB with its count are unchanged.
  For players: the coloured dot beside the EXPEDITION, CREW and ENEMIES tabs is gone. Changed settings are still marked on their rows and enemy cards.

## [0.9.0] - 2026-12-27

### Changed

- Release 15 polish story 4: a tab that holds a changed row (Expedition, Crew, Enemies) shows Nucleus's changed marker, a dot in the `custom` colour left of its label (DESIGN C25, `core.ui.game.worldTabs.setMarker`), instead of a grey "•" added after the label. Needs Nucleus 0.57.0 (`dependsOn` `^0.57.0`). The test driver reads the marker's dot instead of the label's suffix.
  For players: a tab with a changed setting now shows the same coloured dot as a changed row, to the left of its name.
- UI design system story 51: each row's help (what the knob does, its defaults per difficulty, its range) shows in Nucleus's help line above the hint bar on Create World's World Settings, and the "?" buttons at the rows' ends are gone. The line follows the row under keyboard or pad focus, else under the pointer. Needs Nucleus 0.56.1, which carries core story 71's fix for a help line that went missing after repeated opens (`dependsOn` ^0.56.1).
  For players: hover or tab to a Custom Game Settings row and its explanation appears in a line at the bottom of the screen, instead of in a popup from a "?" button.

### Fixed

- Docs and comments name where the workspace keeps its planning files since 2026-12-22 (BMad v7 migration entry 13). No behaviour change.

## [0.8.1] - 2026-12-18

### Verified

- Re-verified on V8.3.8 (build 27470737, 2026-12-18; game update V8.3.8 story 3): in the VM on Tower Island against Nucleus main b0b85f3 (`default` 3 checks 0 failures). `mod.json` `game` names V8.3.8 and 27470737. For players: none.

## [0.8.0] - 2026-12-17

### Changed

- Design language story 37: follows Nucleus 0.55.0's rename of the `nucleus` theme to `polar-night` (no alias). Create World's theme (`rows.lua` `M.THEME`, used by the popup too) is `polar-night`, and `dependsOn` Nucleus is `^0.55.0`. The Theme setting itself (auto, nightmare, polar-night) belongs to Nucleus and this mod never stores it, so there is no saved value here to map: what Nucleus does with a value saved as `nucleus` is Nucleus's. The test driver sets `polar-night`; its labels (`CWTHEME polar-night`, `CARDIMG polar-night`, `theme-polar-night`), `check.ps1` and the unit tests follow, and the enemy-card hover check expects core's cyan accent #6dd5ed instead of the old red.
  For players: Create World's Polar Night look has Nucleus's cyan accent instead of red (for example the frame round a hovered enemy card); nothing to do.

### Removed

- Game update V8.3.6 story 16: the **Max Classified Tokens** row (`classifiedTokensMax`) is gone from Create World's Crew tab, with its help text, its `mod.json` setting and the cap in the token refund. Tokens per Classified now refunds k per completed classified objective, never capped (k 2 and three classifieds refund 6). A `classifiedTokensMax` left in a saved preset or in knob text is ignored silently (no WARN) and dropped the next time the preset is saved. The `TOKENS classified` line no longer prints `cap=`, and the `+0 ... capped at` line is gone.
  For players: the Crew tab shows only Reinforcement Tokens and Tokens per Classified. The cap only limited the bonus Tokens per Classified gives, and a match has few classified objectives, so it almost never applied; a preset that had one still loads.

### Verified

- Re-verified on V8.3.7 (build 27332074, 2026-12-13; game update V8.3.7 story 3): the default scenario in the VM; Tower Island. `mod.json` `game` names V8.3.7 and 27332074. For players: none.

## [0.7.0] - 2026-12-11

### Verified

- Re-verified on V8.3.6 (build 27286658, 2026-12-10; game update V8.3.6 story 3): the default scenario on the host, Tower Island, all checks passed (`READY version=0.6.0 Nucleus=0.54.0`). `mod.json` `game` names V8.3.6 and 27286658. For players: none.

### Fixed

- The READY line said version 0.5.4: the `VERSION` literal in `Scripts/main.lua` was left at 0.5.4 by the 0.6.0 release; it says 0.6.0 now. For players: none.

### Changed

- Tests: the version comes from `mod.json` and the game fields are checked for their shape, not pinned (6 checks had gone stale). For players: none.

## [0.6.0] - 2026-12-10

Game: Nuclear Nightmare V8.3.5 (build 27253792). UE4SS: v3.0.1-1181-g83330635. Needs Nucleus 0.59.1 or newer (`^0.59.1`, read as a minimum).

### Changed

- `mod.json` `game.unverified` is `allow`: the mod keeps running on game builds it hasn't been verified on yet (V8.3.6, build 27286658, came out 2026-12-10) instead of being held back. For players: the mod keeps working right after a game update, before it has been re-checked.

- Game update V8.3.3 story 51 (story 48's fix story 2, Nucleus main `334d0d2`, feature `ui.hints.gameButton`): the World Settings hint bar's B BACK is `back = { gameButton = "Create_3" }`: core presses CONFIRM WORLD SETTINGS' own button on the live screen (proves it alive and drawn, broadcasts `OnClicked` under pcall, one WARN per bar if it can't) instead of this mod's own broadcast, so `A:back` and its `HINTS back` log line are gone (core's debug line `hint bar 'hints' back: pressed the game's button` replaces it, and `check.ps1` now fails on core's WARN that it could not press). Same behaviour as story 47: the panel closes, the values stay, the START GAME page shows again. `dependsOn` and `Scripts/need.lua` stay at `^0.59.1`, read as a minimum: this needs a Nucleus that has `ui.hints.gameButton` (main `334d0d2`, the next Nucleus release; the dev build stamps it); on a core without it the bar is refused and the hint bar is missing, one ERROR (`HINTS could not be declared`). `CWESC` already says what Escape does (the game closes the panel, story 47).
- For players: nothing you see changes; B BACK on the World Settings panel still returns to START GAME with CONFIGURE working. Needs the next Nucleus release.

- Game update V8.3.3 story 47 (TABREOPEN, from story 46): the hint bar's B BACK on the World Settings panel now presses the game's own CONFIRM WORLD SETTINGS button (`Create_3.OnClicked:Broadcast()`, in pcall, one WARN if it fails) instead of calling the Blueprint handler alone. That handler only hides the panel (`Overlay_0`); the button's click path also shows the START GAME page (`Overlay_2`) again, so the old back left Create World blank and CONFIGURE dead. The game's CONFIRM does nothing else we bind: the only other listener is our own `confirm` hook (`presets.lua`, `onPanelClosed`), which a button click still reaches. Escape closes the panel through the game's own handling and never ran this back (story 46), so the `CWESC` check now says so.
- For players: clicking B BACK on the World Settings panel no longer leaves Create World blank with CONFIGURE dead; it closes the panel and the START GAME page comes back with CONFIGURE working, exactly as after CONFIRM.

- Game update V8.3.3 story 31 (Nucleus 0.59.1, `core.ui.game.worldTabs`, Nucleus main `ab3b4c7`): the rows go through core's adoption of the game's own World Settings tab bar. `rows.lua` creates one worldTabs bar (`declareWorld`) and places each knob row in its game tab's group with `place.tab` (`ROW_TAB`), so core shows it there, after the game's rows, and on that tab only; the 100 ms follower (`readTab`, `findBar`, `followTab`, `startFollow`, `showTab`, `WALK_SKIP`) is deleted and this mod writes no game widget. X RESET TAB comes back (core's confirm lists the count, `onReset` resets the shown tab's keys: `TABS reset <tab> n=<count>`), so does the dot after the tab label while a key on it is custom (`setBadge`, Expedition, Crew and Enemies) and LB / RB (Q / E) for the tabs; the hint bar shows `A SELECT`, `Y RESET ROW`, `X RESET TAB`, `LB/RB TABS` (RESET ROW and RESET TAB greyed on Supplies). `dependsOn` is `^0.59.1`, and `Scripts/need.lua` (generated from it by `tools/release/need.ps1`, shipped, never edited) replaces the `NEED` literal in `main.lua`.
- For players: on Create World's tabs your Custom Game Settings rows sit under the game's rows of the tab they belong to, as before, and the three things the V8.3.3 update took away are back: X (RESET TAB, with core's confirm that says how many custom values the tab holds), the dot after the EXPEDITION, CREW or ENEMIES label while one of its values is custom, and LB / RB (Q / E) to change tab. Needs Nucleus 0.59.1 (Nucleus main `ab3b4c7`) or newer.

- Game update V8.3.3 story 7 (F1): Create World's World Settings is the game's own four tabs now (Expedition, Crew, Enemies, Supplies; `UNNWorldSettingsBar`, its tab bar outside the scrolling rows), so this mod's own tab bar (MATCH / ENEMIES / SURVIVAL / WORLD, Nucleus's `game.tabs`) is gone and each of its rows shows on one game tab, under that tab's game rows: Cold Exposure and Frostbite Damage on Expedition, Reinforcement Tokens, Tokens per Classified and Max Classified Tokens on Crew, Enemy Damage and Damage Spread on Enemies (the enemy cards and tiles stay in the Forms of the Virus grid, their popup unchanged). Story 31 (below) moved the showing of each row to Nucleus's `game.worldTabs`, so there is no follower of ours; nothing of the game's is moved, hidden or written by this mod. The presets (save, update, delete, select) work from any tab: they sit above the bar.
- The key-hint bar shows A SELECT and Y RESET ROW (greyed on Supplies, which holds none of this mod's rows) and B BACK. The two game rows "Disable Leeches?" and "Disable Playable Enemy?" are no longer hidden (they sit in Enemies, beside the popup's Enabled box).
- Verified on V8.3.3 (build 27145386, 2026-12-05): `presets` and `screen-opens` pass (VM), `mod.json` `game` names V8.3.3 and 27145386. `default` ended NOT SHOWN in four runs (see below), so the damage-at-Default check of V8.3.3 is not proven.
- For players: the World Settings tabs are the game's; this mod's rows sit under the game's rows of the same tab. Three things from the old tab bar were gone for this change and came back with story 31 (below): X (RESET TAB), the dots after the tab labels, and LB / RB (Q / E) for the tabs. Still gone: Create World's Nucleus look on Auto (it shows the game's look; the Theme setting still restyles it).

- Release scripts story 2: `build.ps1` and `deploy.ps1` regenerate `Scripts/need.lua` from `mod.json` `dependsOn` with the workspace's `tools/release/need.ps1` (`Update-NeedLua` in `deploy-lib.ps1`; a clone without the workspace leaves the file as it is and fails if it is missing), and `deploy_test` checks the file against the generator.

### Removed

- `rows.lua` `M.TABS`, `layout`, `GAME_CHILDREN`, `HIDDEN`, the old tabs' `TAB_KEYS` (now the game tabs'), the follower (`readTab`, `findBar`, `followTab`, `startFollow`, `showTab`, `WALK_SKIP`, story 31); `declareTabs` and `setTakeover` are `declareWorld` (hint bar; story 31: the worldTabs bar, no follower). The log lines `TABS declared 4 tabs takeover=...` and `TABS takeover=...` became `TABS declared 4 game tabs hints=...`; story 31 brings `TABS select <tab> how=<open|click|keys>`, `TABS reset <tab> n=<count>` and `TAB_KEYS`, the badge (`BADGE`, `tabCustom`) and `resetTab` back, and `MARKS` prints `badges=<tabs>` where it printed `enemies=` and `survival=`.

### Tests

- Game update V8.3.3 story 47: `rows_test` (BACK broadcasts Create_3.OnClicked, never the handler directly; a missing button and a failing broadcast: one WARN, no throw), the driver's `TABBACK` (Overlay_2 shown, CONFIGURE's parent chain shown, via `chainShown`), `SCCONFIG` (Overlay_0's parents shown, a dead click recorded) and `TABREOPEN` (fails after a dead click), `CWESC` reworded to what Escape does (the game closes the panel; no `HINTS back` line, so `check.ps1` now expects exactly one). Story 32's re-baselined screen checks (branch `gu32-rebaseline`) are merged in because `screen-tabs` needs them to pass on V8.3.3.
- Game update V8.3.3 story 31: `rows_test` (place.tab per row, the one worldTabs create, `onSelect`, RESET TAB, the badge, the hint items), `fakeue.lua` (a fake `game.worldTabs`), `main_test` and `deploy_test` (need.lua), and the driver's `tree` (`TREEHOME`: every row in its own tab's group; `TREEROWS` counts a row shown only when its group is) and `opens` (`SCTABS`, `SCSTOCK`, `SCONE`, `SCSHOWN` read the rows inside the groups). `tree` also drives the restored features against the real core: Cold Exposure 50 typed on Expedition (`MARKS rows=cold cards=- badges=expedition`), a real Shift+Delete that must open core's confirm, a click on its RESET TAB (`TABS reset expedition n=1`, then `MARKS rows=- cards=- badges=-`), `check.ps1` requires those lines and `check_test.ps1` mirrors them (the X key is the same Shift+Delete path as the pad's X; the pad's X itself is not driven). In `tree`, core logs one WARN of its own when the reset confirm opens over World Settings (`window '#reset': returnTo did not take focus; focus went to the createServer screen`, `screen.lua` warnOnce; focus ends on the createServer screen, where it belongs): a core observation, not a defect of this mod, so `check.ps1` allows exactly that text for `tree` only. An open reads the tab the game shows with `worldTabs.selected` (`TABS select <tab> how=open`), tested with a fake. VM runs of `tree`, `presets` and `screen-opens` are the parent's, after the review.
- Driver: the new VM scenario `tree` (clicks each game tab, logs `SNAP` lines for the groups, the Forms grid and which of this mod's rows are visible, takes a shot per tab, presses E), the `opens` part's checks rewritten for the groups (`SCTABS`, `SCSTOCK`, `SCONE`, `SCSHOWN`), and a `grounded` step in the match scenarios (the V8.3.3 match starts on the cargo plane, about 40 s cruise and 20 s descent; the step waits for the real landing, z under 10000, and then 5 s of steady height, giving up after 170 s). The `screen` parts `tabs`, `rows`, `enemies`, `marks` and `theme` and the scenarios `keys`, `hints` and `tabspike` still drive the old tab bar and are not re-baselined for V8.3.3 (a story is proposed in the spec's result).
- Driver waits for the real landing (game update V8.3.3 story 23): the `grounded` step passed during the cargo plane's cruise (z steady about 38000 for 5 s), so the Meek spawned 700 units away on the plane and `default` ended NOTSHOWN. The step now also requires z under 10000. VM (V8.3.3): `default`, `flip`, `per-enemy`, `clash` and `scaled` pass, with `GROUNDED still z=` between -368 and 181 (about 75 to 93 s). Two earlier runs landed far from the usual spot (flip z=2725, clash z=-549) and ended NOTSHOWN with a real landing, so the Meek not hitting there has another cause (unproven; the same scenarios passed on rerun).

### Added

- UI design system story 39 (clickable hints that show the keyboard keys, from Nucleus 0.56.0). The key-hint bar on Create World and the enemy popup's bar are buttons: a click on **RESET ROW** resets the row that last held focus (`core.ui.row.resetFocused`; the popup's for its window), a click on **RESET TAB** opens core's reset confirm for the tab bar (`core.ui.game.tabs.askReset`), both on the next game-thread tick. On MATCH and WORLD both stay in the bar, greyed, and a click runs nothing. While the keyboard is the current device the two items show the chips **Del** and **Shift+Del**; while the pad is current they show the pad's Y and X glyphs as before. A fault in either action is one WARN. Needs Nucleus 0.56.0, so `dependsOn` is `^0.56.0`; the version stays 0.5.x, so a lobby with 0.5.5 players keeps its net compatibility (no wire change).
- Tests: `rows_test` (the chips, an enabled click on the next tick, a greyed click, a throwing action), `popup_test` (the popup's Del chip and click), the driver's scenario `hints` (VM only: a click on each enabled hint, a click on a greyed one, screenshots of the bar with the keyboard and the pad current).

For players: Hints can be clicked and show their keyboard key.

- UI design system story 40 (no shipped code change): the driver's screen scenario (about 24 minutes in the VM) also runs as six smaller VM-only scenarios by area, screen-opens, screen-tabs, screen-rows, screen-enemies, screen-marks and screen-theme, which together do exactly its checks (screen is still the whole flow in one launch); scenarios.psd1 is now the one table of scenario names, VM-only reasons and limits; README table: which scenario covers which checks and shots. check.ps1 -ShowExpected prints a scenario's required lines.
- UI design system story 38 (one keyboard map, from Nucleus 0.54.0). On Create World and in the enemy popup the keyboard resets a row with **Delete** (the focused row, when its dot shows) and a tab with **Shift+Delete** (core's confirm), tabs are **Q / E** (they type while a slider's box types); the printable X and Y no longer reset anything (the pad's X and Y do as before). The mod's code needed no change: core's key loop and window map do this; the version and the minimum core move. The key hints' chips and clicks are story 39.
- Tests: the driver's scenario `keys` (VM only: Q / E, Shift+Delete with nothing to reset, the printable X, Y and R doing nothing, Delete, Shift+Delete and its confirm, Q / E typed into a slider's box), and the marks scenario's keys now Delete and Shift+Delete.

For players: UI design system story 40 (no shipped code change): the driver's screen scenario (about 24 minutes in the VM) also runs as six smaller VM-only scenarios by a...

### Verified

- Re-verified on V8.3.5 (build 27253792, 2026-12-10; game-update V8.3.5 story 3): the default, presets and screen-opens scenarios in the VM (presets passed on the second run after one menu-open timeout on the first: 53 of 53); Tower Island. `mod.json` `game` names V8.3.5 and 27253792. For players: none.
- Re-verified on V8.3.4 (build 27195472, 2026-12-08; game-update V8.3.4 story 3): default, presets (host-lock VM runs) and screen-opens in the VM; Tower Island. `mod.json` `game` names V8.3.4 and 27195472. For players: none.

## [0.5.4] - 2026-11-29

Game: Nuclear Nightmare V8.3 (build 26967657). UE4SS: v3.0.1-1181-g83330635. Needs Nucleus 0.52.0 or newer (`^0.52.0`, read as a minimum).

### Changed

- UI design system story 27 (bound actions, CAP-3; needs Nucleus 0.52.0): the enemy popup's Enabled and Insta-kill boxes and its Damage and Insta-kill marker rows are bound to the enemy they were filled for (`target` = the enemy key, `check` = the popup is still open for it), and their handlers act on that key instead of reading the popup's current enemy at click time. A click on a control that no longer matches is refused by core with one WARN. The Damage slider has no binding in core 0.52.0, so its handler refuses each change (one WARN per refused change) while the slider is not showing the popup's enemy or the popup is closed. Behaviour with a matching click is unchanged.

- UI design system story 31 (no shipped code change): the screen scenario gains CARDIMG, which asserts that every game enemy card keeps its image (the `Image_168` brush texture is set and the widget is drawn: visible, opacity above 0, a size, not NoDrawType), on ENEMIES and again under each Theme setting, with a shot of the tab per theme. On V8.3 in VM NNB (Nucleus 0.52.3, this mod 0.5.4) all ten cards pass in all three themes; the images the 2026-11-30 test pass reported lost were not reproduced there.

- UI design system story 36 (no shipped code change): the cards' images went dark about a minute after ENEMIES opened under the Nucleus theme. Cause: Nucleus's general restyler (0.52.0 to 0.52.3) gave each card button its filled flat style (the button's resting brush still names the worn strip; this mod only sets its draw type to none), which draws over the icon; fixed in Nucleus 0.52.4 (the card classes are on the restyler's keep list), not here. Tests: CARDIMG now also fails on a filled resting brush (Box, Image, RoundedBox), the new `cardgc` scenario (VM only) hovers each card and forces a garbage collection in each theme and after a live theme change (CARDIMG `<theme> before-gc` and `after-gc`), and the screen scenario keeps the check for the Nucleus theme (`theme-nucleus`). `run.ps1` takes `-CoreRepo <Nucleus checkout>` to stage a core build other than the workspace's.

## [0.5.3] - not released on its own (ships with 0.5.4)

Game: Nuclear Nightmare V8.3 (build 26967657). UE4SS: v3.0.1-1181-g83330635. Needs Nucleus 0.50.0 or newer (`^0.50.0`, read as a minimum). 0.5.2 and 0.5.3 were not released on their own (they ship with 0.5.4).

### Changed

- UI design system story 20 (user test pass 2026-11-28, item 6 corrected; version 0.5.3): the game's own enemy cards on ENEMIES (the nine and the Bat) draw no border at rest, under both themes: each open sets the resting brush of the card's `Button_48` style to no drawing. Hovered and pressed keep their brushes, so a hovered or focused card still shows where it is. A card without that brush keeps the game's look (one WARN). Story 17's unframed text tiles stay as they are.

- UI design system story 19 (user test pass 2026-11-28, items 5 and 8; needs Nucleus 0.50.0, version 0.5.2): the knob rows' labels are left-aligned (`labelAlign = "left"`; they copied the game row's justification before), and on MATCH and WORLD, where nothing resets, the hint bar's RESET ROW and RESET TAB show disabled (dimmed, not clickable; Y and X still do nothing there). ENEMIES and SURVIVAL show them enabled. Replaces story 17's note that the items could not be dimmed.

- UI design system story 18 (one capitalization rule, `docs/ui-style.md` in the workspace): the eight Insta-kill setting labels are Title Case (`Insta-Kill: Meek`, ...; keys `kill.<enemy>` unchanged), as is the popup's Insta-Kill box label; the enemy cards' tooltip summary is sentence case (`Damage default`, was `Damage Default`; `Damage 150% · Insta-kill` as before). Buttons, hints and tabs were already CAPS and the other setting labels already Title Case.

- UI design system story 17 (user test pass 2026-11-28): the four text tiles in the enemy grid carry no frame
  (`GRID_FRAME = false`), and the hint bar is the same on every tab: A SELECT, Y RESET ROW, X RESET TAB, LB/RB TABS.
  MATCH and WORLD have nothing to reset, so Y and X do nothing there. Known gaps: core has no disabled look for a hint
  item yet, so those two show as on the other tabs; and the row labels' justification is copied from the game's row by
  core (`row.create` has no option for it), so left-aligned labels need a core change.

## [0.5.1] - 2026-11-27

Game: Nuclear Nightmare V8.3 (build 26967657). UE4SS: v3.0.1-1181-g83330635. Needs Nucleus 0.41.0 or newer (`^0.41.0`, read as a minimum).

### Added

- `build.ps1`: stages the release package (`build/package/Mods/CustomGameSettings/{mod.json, Scripts/}`) that
  `tools/release/release.ps1` zips; 0.5.0 had none, so the tester release could not build it. The shipped Lua files
  are listed once, as `$ModScripts` in `deploy-lib.ps1`, which `deploy.ps1` now uses too. No change in game.

## [0.5.0] - 2026-11-27

Game: Nuclear Nightmare V8.3 (build 26967657). UE4SS: v3.0.1-1181-g83330635. Needs Nucleus 0.41.0 or newer (`^0.41.0`, read as a minimum).

### Added

- Story 23: custom-value dots and reset on the create-world screen (core 0.41.0's `core.ui.game.tabs` `onReset` and
  `core.ui.game.grid` `marker`, core 0.37.0's row markers).
  - A dot left of each knob row's label while its value isn't Default; **Y** on the focused row or a click on the dot
    resets it to Default.
  - A dot at an enemy card's or tile's top-right corner while that enemy's Damage or Insta-kill is custom (it only
    marks: the card's click still opens the popup).
  - In the popup, the Damage and Insta-kill rows show a dot and reset with Y or a click on the dot; a hint bar
    `Y RESET ROW` with B BACK (it replaces the window's own BACK button).
  - `•` after ENEMIES and SURVIVAL while anything on them is custom; **X** on either opens core's confirm and RESET TAB
    sets every value of that tab back to Default. MATCH and WORLD (the game's own rows) never change.
  - The key hints follow the tab: ENEMIES and SURVIVAL add `Y RESET ROW` and `X RESET TAB`; every open and every
    CONFIGURE shows MATCH's (a post-hook on CONFIRM WORLD SETTINGS' handler).
  - Log lines `ROWS reset`, `POPUP reset`, `TABS reset`, `MARKS`, `HINTS tab`.
- UI design system story 5 (Nucleus 0.41.0): Create World in the Nucleus look. This mod names the screen's theme,
  `nucleus` (`game.tabs.create{ theme }`); Nucleus restyles the game's screen in place (centred tabs with a line under
  them, a line above the key hints, a flat panel, titles and values on one type scale, flat rows with a focus band).
  Nucleus's Theme setting wins (Nightmare gives the game's own look). The enemy popup opens in the same theme. The
  enemy grid is centred within the rows' width and the four text tiles carry the cards' frame at the cards' size
  (`game.grid.create{ align = "center", frame = true }`). ENEMIES scrolls instead of running under SAVE WORLD PRESET.
- UI design system story 5's driver: `look.lua` (`TABCENTRE`, `TABRULE`, `FOOTRULE`, `ROWLOOK`, `GRIDCENTRE`,
  `TILEFRAME`, `FOCUSLAST`, `CWTHEME`); `TABFIT` adds `clear=` and `scrolls=`; the grid reader sees through core's card
  frame; `check.ps1` judges the `cw-*` audits (faults=0, the game's texts counted) instead of only logging them.
- Story 23's driver: `marks.lua` (the `MARK*`, `TAB*`, `HINTTAB` and `POPMARK` checks); the grid reader sees through
  core's marker overlays; the popup closes with its hint bar's B BACK.
- UI design system story 6 (tests only): `run.ps1 -WithModManager` (VM) installs the Mod Manager in the stage too, and
  the screen scenario then opens its window once from the title menu for `sp-screen-mm.png` (`MMSHOT`; without the
  entry one `SKIP MMSHOT` line; a soft check). Create World's look is now applied and restored by Nucleus's own state
  (Nucleus story 6); this mod only names its theme, with no change here.

### Changed
- UI design system story 18 (one capitalization rule, `docs/ui-style.md` in the workspace): the eight Insta-kill setting labels are Title Case (`Insta-Kill: Meek`, ...; keys `kill.<enemy>` unchanged), as is the popup's Insta-Kill box label; the enemy cards' tooltip summary is sentence case (`Damage default`, was `Damage Default`; `Damage 150% · Insta-kill` as before). Buttons, hints and tabs were already CAPS and the other setting labels already Title Case.

- Needs Nucleus `^0.41.0`.
- UI design system story 5: the log line `GRID declared` adds `align=center frame=true`.

### Fixed

- Game update V8.3 story 9: a session the game didn't commit no longer replaces the captured values. On V8.3
  `CreateSteamSession` returns before storing the lobby settings unless the game's `CanCommitHostSettings` allows it,
  and the mod's post-hook still runs after that return. The capture now compares the call's arguments with what the
  game instance stored; a difference means the game returned early, so the previous capture is kept and the log says
  `PRESETS capture skipped: the game didn't commit the session (<property>=<stored>, argument <value>)`. When a value
  can't be compared the capture goes ahead as before, with one debug line per run.
- The `signal` scenario's driver (tests only) clicks the ENEMIES and SURVIVAL tabs (the list scrolled to its start first) before
  typing or dragging on their rows, and MATCH again before CONFIRM; since difficulty story 21 those rows weren't on
  screen and launch 1 failed at `SCPOINT type enemyDamage focus`.

## [0.4.0] - not released on its own (ships with 0.5.0)

### Changed
- UI design system story 18 (one capitalization rule, `docs/ui-style.md` in the workspace): the eight Insta-kill setting labels are Title Case (`Insta-Kill: Meek`, ...; keys `kill.<enemy>` unchanged), as is the popup's Insta-Kill box label; the enemy cards' tooltip summary is sentence case (`Damage default`, was `Damage Default`; `Damage 150% · Insta-kill` as before). Buttons, hints and tabs were already CAPS and the other setting labels already Title Case.

- Story 22: the four enemies without a card (Leech, Infected Dog, Infected Player, Playable Enemy) are text tiles at
  the end of the game's enemy card row, and core 0.39.0's `core.ui.game.grid` lays the ten cards and the four tiles
  out as 2 rows of 7 (each tile a card's size; the D-pad stops at a row's ends and moves between rows). The Other
  enemies row is gone, so ENEMIES fits at 1280x720 without scrolling. The grid has a gap of 2 between the cards and
  the rows: without one neighbouring cards overlap by a pixel and the D-pad skips one; core's default 4 would push
  the last ENEMIES row a pixel past the panel at 720p. Without the grid
  the tiles sit after the cards.
- Story 22's driver: `TABFIT` now measures the rows' span with their paddings and requires every row inside the scroll
  box (the sum of the heights alone missed 4 px on ENEMIES).
- Needs Nucleus `^0.39.0`.

## [0.3.0] - not released on its own (ships with 0.5.0)

### Added

- Story 21: the CONFIGURE panel in four tabs, MATCH / ENEMIES / SURVIVAL / WORLD (core 0.38.0's
  `core.ui.game.tabs` over the game's own rows: a click, or LB / RB and Q / E with wrap; CONFIGURE opens on MATCH), and
  a key-hint bar at the panel's end (`A SELECT`, `LB/RB TABS`, `B BACK`; BACK runs CONFIRM WORLD SETTINGS). New
  driver scenario `tabspike` (VM only; story 21's spike, it only logs).
- Story 21: the enemy popup closes on a click outside it (core 0.36.0's `dismiss = "outside"`).

### Changed
- UI design system story 18 (one capitalization rule, `docs/ui-style.md` in the workspace): the eight Insta-kill setting labels are Title Case (`Insta-Kill: Meek`, ...; keys `kill.<enemy>` unchanged), as is the popup's Insta-Kill box label; the enemy cards' tooltip summary is sentence case (`Damage default`, was `Damage Default`; `Damage 150% · Insta-kill` as before). Buttons, hints and tabs were already CAPS and the other setting labels already Title Case.

- Story 21: "Disable Leeches?" and "Disable Playable Enemy?" are on no tab while the card takeover holds (the popup's
  Enabled box does their job); they stay in ENEMIES if the takeover fails.
- Story 21: the card tooltip shows no STATUS line, and our summary only when something is custom; the Other enemies
  buttons show the name, the summary when custom and "Click for options".
- Story 21: "Playable Monster" is called "Playable Enemy", as in the game (labels, help, README). The settings keys
  stay (`dmg.monster`), so sidecars and presets keep working.
- Needs Nucleus `^0.38.0`.

## [0.2.0] - not released on its own (ships with 0.5.0)

Earlier work is described in `README.md`.

### Changed
- UI design system story 18 (one capitalization rule, `docs/ui-style.md` in the workspace): the eight Insta-kill setting labels are Title Case (`Insta-Kill: Meek`, ...; keys `kill.<enemy>` unchanged), as is the popup's Insta-Kill box label; the enemy cards' tooltip summary is sentence case (`Damage default`, was `Damage Default`; `Damage 150% · Insta-kill` as before). Buttons, hints and tabs were already CAPS and the other setting labels already Title Case.

- Id `nuclearnightmare-community.custom-game-settings`, folder `Mods/CustomGameSettings`, `mods.txt` line
  `CustomGameSettings : 1`, log tag `[CustomGameSettings]`, `displayName` "Custom Game Settings", presets sidecar
  `SaveGames/CustomGameSettings_WorldPresets.txt`. The test driver is `CustomGameSettingsDriver`; `run.ps1` keeps logs in
  `dumps/<copy>/custom-game-settings/`.
- MIT license (`LICENSE`, `mod.json` `license`).
- Scope `host-plus` (distribution story 14; was `all`, which the release tools now refuse): the host needs it, clients
  who have it get the full experience, unmodded clients can still play. The 13 survivable-grab settings' `scope` is
  `both` (was `all`; core 0.19.0's settings schema takes `client | host | both`).

### Added

- Story 6: the knob values are kept with the game's own world presets, in the sidecar file
  `<ProjectSavedDir>SaveGames/CustomGameSettings_WorldPresets.txt` (format 2, bounded, parsed as data, written atomically),
  synced by hooks on the create-world screen's open, select, save, update and delete. `CreateSteamSession` captures
  the rows, and a match starts with `dev.lua`'s knobs, else the captured values, else Default. Until story 7 adds the
  rows, the mod writes only Default values. New `presets` scenario (`run.ps1`, the main menu only, in the VM).
- Story 7: 21 rows on the create-world screen show and edit the knob values (`Scripts/rows.lua`, through core
  0.15.0's game-style rows and sliders only): the seven knob rows (story 12's two included) right after Difficulty, the fourteen per-enemy rows
  right after the enemy slots (after the knob rows, with one WARN, if the slots' row is missing). An empty box is
  Default; its hint and slider follow the screen's Difficulty and Classified Minimum (post-hooks on both pickers'
  handlers, a preset select, the screen's first state). A slider change writes the presets model
  (`ROWS change ... rows=...`), never the sidecar; an open or a preset select pushes the model back into the sliders.
  Each row's "?" shows what the knob does, its defaults per difficulty and its range. New `screen` scenario
  (`run.ps1 -Target vm` only: real clicks, a drag and typing).
- Story 8 (tests only, no change to the mod): new `run.ps1` scenarios `spread` (200 rolled Meek hits: mean, sample
  standard deviation and range of CustomGameSettings' `rolled` values), `spread-grab` (20 survivable grabs at Health 26, each
  leaving at least 1 HP), `signal` (VM only, two launches: the epic's success signal with values set on the screen by
  real input, saved as a preset, selected after a restart and captured into a friends-only solo match; no `dev.lua`),
  and `no-core` / `old-core` through `run.ps1 -Target vm` (`old-core` from an older core package already on disk, exit 3
  when there is none). Pair scenario `d8-tokens` (Reinforcement Tokens across machines: CustomGameSettings, not the driver,
  closes an unmodded client's computer after N). README: "The user's check", the success signal as steps.
- Story 13 (tests only, no change to the mod): new `run.ps1` scenarios `boss` (the Slug Queen's and the Apex
  Predator's finisher grabs at Enemy Damage 25: `CommitLethalDamage`'s Health in and out, the presentation and the
  player's state 0, 6 and 12 s after it) and `boss-default` (the stock control: the grab kills, an expected death).
- Story 12: two host-scope knobs, **Tokens per Classified** (`classifiedTokens`, 0-4, Default 0) and **Max Classified
  Tokens** (`classifiedTokensMax`, 0-40, Default no cap), rows 4 and 5 right after Reinforcement Tokens, saved with the
  presets. On the host, each completed classified objective (a rise of the game state's `ClassifiedDynamicValue`,
  seen in the `UpdateClassifieds` callback or the 250 ms poll, deduplicated) gives k reinforcement tokens back, up to
  the cap per match; with Reinforcement Tokens set the bonus raises N and reopens a `Disable Reinforcement` CustomGameSettings
  wrote. Clients' computers may show a stale count (nothing is published). New `tokens-classified` scenario;
  `tokens-more`, `tokens-fewer` and `screen` check that nothing changed with the knobs Default (`ROWS declared 21`).
- Story 14: an **Insta-kill** checkbox (`kill.<enemy>`, a `bool` setting, unticked on every difficulty) with a text
  `Insta-kill` in the rows of the Meek, Mimic, Psycho, Husk, Watcher, Stalker, Slug Queen and Apex Predator, saved
  with the presets (`kill.<enemy>=1`; sidecar format 2 unchanged). Ticked, that enemy's grab is the execution
  whatever Enemy Damage, its row's % and Health (flipped to 0.01 where the game's own test would spare), and the
  execution, or a boss's `CommitLethalDamage`, applies at least Health; unticked changes nothing. The spare rule and
  the dodge are unchanged. GRAB lines end with ` kill=yes` when ticked. Modded clients get the six grab boxes as one
  published key, `kills` (a bitmask 0..63, published only when a box is ticked). New `run.ps1` scenarios
  `insta-kill` and `insta-kill-boss`; `screen` and `presets` tick Meek's box; pair scenario `d14-kill-modded`.
- Story 15 (tests only, no change to the mod): pair scenario `d15-boss-pair`, the Slug Queen's and the Apex
  Predator's finisher grabs on a remote client at Enemy Damage 25 (`boss.txt` for `host-spawn` and `client-watch`):
  the host's `CommitLethalDamage` on B, and B's state 0, 6 and 12 s after it on both machines.
- Story 17 (tests only, no change to the mod): pair scenario `d17-frost` (Frostbite 3 on an unmodded client's
  character, decided by CustomGameSettings on the host); `dp-revive` judged by a report (B's terminal must revive the host by
  itself; B's driver now checks it, and its own revive); the solo probe checks V8.2's `CallFrostbiteDamageEvent`;
  `presets` and `screen` read Meek's Insta-kill box back from its widget (`KILLBOX`); the unit tests' fake core
  applies core's minimum-version rule.
- Story 16: the **enemy popup**. The create-world screen's enemy cards are taken over through core's function
  interception (`Scripts/cards.lua`): hovering a card shows the game's own enemy tooltip panel with the game's name,
  threat and ENABLED/DISABLED and our summary (`Damage 150%`, `Damage Default`, ` · Insta-kill`) plus `Click for
  options`; clicking a card (mouse, or Enter / A on a focused card) opens a popup for that enemy instead of the game's
  toggle (`Scripts/popup.lua`, a core window over the screen): the game's description (wrapped, read at open, never
  stored or logged), **Enabled** (the card's own click event, so the game's safety check, game-instance write and
  redraw run; a refused last enemy shows a note), **Damage** and **Insta-kill** (the same `dmg.<enemy>` and
  `kill.<enemy>` keys, presets and sidecar as before). The four enemies without a card (Leech, Infected Dog, Infected
  Player, Playable Monster) get an **Other enemies** row with a button each; the Leech's and the Playable Monster's
  Enabled drive the screen's own checkbox handlers, the Infected Dog and Infected Player have none. Escape, B or BACK
  close the popup and give keyboard focus back to the card. A core without these features keeps the cards stock (one
  WARN). `screen` checks it all by real input (POP lines); `presets` and `signal` use the popup for Meek's box and
  Stalker's damage.

### Changed
- UI design system story 18 (one capitalization rule, `docs/ui-style.md` in the workspace): the eight Insta-kill setting labels are Title Case (`Insta-Kill: Meek`, ...; keys `kill.<enemy>` unchanged), as is the popup's Insta-Kill box label; the enemy cards' tooltip summary is sentence case (`Damage default`, was `Damage Default`; `Damage 150% · Insta-kill` as before). Buttons, hints and tabs were already CAPS and the other setting labels already Title Case.

- Story 16: the fourteen per-enemy rows and their Insta-kill boxes left the settings list (now the popup's); the list
  has the seven knob rows and the Other enemies row (`ROWS declared 8`). `dependsOn` names Nucleus `^0.31.0` (core
  stories 46-48: windows over a game screen, wrapped text, the game's enemy tooltip as a replacement value), and
  `main.lua`'s `NEED` is 0.31.0.
- `dependsOn` names Nucleus `^0.15.0` (was `^0.12.0`), and `main.lua`'s `NEED` is 0.15.0: story 7's rows need core's
  game-style rows (core story 33).
- The mod id is the namespaced `nuclearnightmare-community.custom-game-settings`, and `dependsOn` names Nucleus as `nuclearnightmare-community.nucleus` (distribution story 13, `mod-ids.md`): the namespaced ids every released mod takes before the first public release. `deploy.ps1` finds core's entry by the new id, so a dev copy needs a Nucleus deployed with the new id (Nucleus 0.12.0).

### Fixed

- An update of a world preset that can't be synced to the sidecar now names the real reason in its WARN (for example
  `sidecar: the selector has 4 items for 2 presets; update not synced`); it said "no preset count" for every reason
  (DW-139, Difficulty story 19).
