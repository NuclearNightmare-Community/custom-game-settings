-- Unit tests for Scripts/popup.lua (story 16), wired as main.lua wires it: the real presets.lua, rows.lua and cards.lua
-- over fake core.ui, core.fn and a fake create-world screen with cards. The I/O matrix rows that need no game: a click
-- opens the popup for that enemy (over createServer, returnTo the card), its elements declared once and re-filled, the
-- Enabled box (the game's click; a refusal shows the note), damage and Insta-kill through rows.lua's onChange (the
-- ROWS change lines, the tooltips refreshed), no Insta-kill box on the six non-kill enemies, the Other enemies
-- buttons (Leech's Enabled flips DisableLeeches), a preset select refreshing an open popup, the close, and failures.
-- Run from the repo root:  texlua test/unit/popup_test.lua
local ROOT = (arg and arg[0] or ""):match("^(.*)[/\\]test[/\\]unit[/\\][^/\\]+$") or "."
package.path = ROOT .. "/test/unit/?.lua;" .. ROOT .. "/Scripts/?.lua;" .. package.path
local F = require("fakeue")
local H = F.harness("popup_test")
local ok, eq = H.ok, H.eq
local popup = require("popup")
local cards = require("cards")
local rows = require("rows")
local presets = require("presets")
local knobs = require("knobs")
local HDR = "# CustomGameSettings world presets, format 2\n"
local FILE = "C:/nn/copy/_userdir/Saved/SaveGames/CustomGameSettings_WorldPresets.txt"

local W, D, U, Fn, K, P, R, Cd, Pop, S, logs, later
local function setup(o)
    o = o or {}
    W = F.new()
    F.install(W)
    D = F.fs()
    U = F.ui()
    Fn = F.fn()
    logs, later = {}, {}
    local function say(level, fmt, ...) logs[#logs + 1] = (level == "info" and "" or (level:upper() .. " ")) .. string.format(fmt, ...) end
    local said = {}
    local function warnOnce(k, fmt, ...) if not said[k] then said[k] = true say("warn", fmt, ...) end end
    P = presets.new{ say = say, warnOnce = warnOnce, name = "CustomGameSettings", fs = D,
                     onRows = function(d, cm)
                         if R then R:sync(d, cm) end
                         if Pop then Pop:sync(d, cm) end
                         if Cd then Cd:refreshTips() end
                     end }
    Cd = cards.new{ fn = Fn, model = P, say = say, warnOnce = warnOnce, alive = Fn.alive, ref = Fn.ref, deref = Fn.deref, free = Fn.free,
                    onOpen = function(key, card) Pop:open(key, card) end }
    local function changed() Cd:refreshTips() R:refreshOther() end
    R = rows.new{ ui = U, model = P, say = say, warnOnce = warnOnce, levels = presets.levels,
                  onOther = function(key) Pop:open(key, nil) end,
                  onOpened = function(screen) Cd:opened(screen) end, onClosed = function() Cd:closed() end }
    Pop = popup.new{ ui = U, cards = Cd, rowsA = R, model = P, say = say, warnOnce = warnOnce, onChanged = changed,
                     ref = Fn.ref, deref = Fn.deref, free = Fn.free, alive = Fn.alive,
                     later = function(ms, fn) later[#later + 1] = { ms = ms, fn = fn } end }
    R:declare()
    R:watch()
    P:onLoadMap()
    if o.files then D.files[FILE] = o.files end
    -- The create-world screen: Construct (presets), then core's opened (rows, then the cards).
    K = F.cards(Fn)
    S = F.screen(W, o.presets or {})
    S.levels = o.levels or {}
    S:open()
    U.open(K.screen)
end
local function count(pat) local n = 0 for _, l in ipairs(logs) do if l:find(pat) then n = n + 1 end end return n end
local function last(pat) local r for _, l in ipairs(logs) do if l:find(pat) then r = l end end return r end
local function tipOf(t)
    local path = t == "bat" and cards.TIP.bat or cards.TIP.slot
    local target = t == "bat" and K.bat or K.card(t)
    for _, r in pairs(Fn.rules) do if r.fn == path and r.target == target then return r.value end end
end
local function click(t) K.press(t) Fn.deliver() end
local function txt(id) return U.texts[id] end
local function box(id) return U.boxes[id] end
local function row(id) return U.rows[id] end

do -- a real click on the Meek card: no toggle, the popup over createServer with returnTo the card, filled
    setup()
    local avail = K.card(2).Available
    click(2)
    eq(K.card(2).Available, avail, "click: no toggle")
    eq(#U.opens, 1, "one screen.open")
    local o = U.opens[1]
    ok(o.id == "enemy" and o.close == true and o.over == "createServer" and o.returnTo == K.card(2),
        "screen.open{ id = enemy, close = true, over = createServer, returnTo = the card }")
    eq(o.theme, "polar-night", "screen.open{ theme = 'polar-night' } (UI design system story 5: the popup in Create World's theme)")
    ok(Pop:isOpen(), "the popup is open")
    eq(count("^POPUP declared$"), 1, "the elements declared")
    eq(txt("p-title").text, "ENEMY2", "the heading: the game's name")
    eq(txt("p-desc").text, "Game description 2", "the description: the game's")
    eq(txt("p-desc").wrap, popup.WRAP, "the description wraps (core story 47)")
    eq(txt("p-desc").visible, true, "the description shown")
    eq(row("p-r-on").visible, true, "an Enabled row")
    eq(box("p-on").checked, true, "Enabled: ticked (Available)")
    eq(row("p-r-kill").visible, true, "Meek: an Insta-kill row")
    eq(box("p-kill").checked, false, "Insta-kill unticked")
    eq(box("p-kill").tooltip, rows.KILL_TIP["kill.meek"], "Insta-kill's tooltip: the story 14 text")
    local s = U.sliders["p-dmg"]
    ok(s.min == 0 and s.max == 500 and s.step == 5, "the slider: 0-500, step 5 (as the inline row)")
    eq(s.value, nil, "the slider: Default")
    eq(s.default, 100, "the slider's Default 100")
    eq(s.hint, "100", "the slider's hint")
    eq(s.tooltip, rows.HELP["dmg.meek"], "the slider's tooltip: the row's help")
    eq(txt("p-note").visible, false, "no refusal note")
    eq(last("^POPUP open"), "POPUP open meek enabled=true Damage default description=18 bytes", "the open line: the length, never the text")
    for _, l in ipairs(logs) do ok(not l:find("Game description", 1, true), "no description in the log: " .. l) end
    -- a second enemy: the same elements re-filled
    U.screen.close(U.windows.enemy.handle, "close")
    eq(count("^POPUP closed meek %(closed close%)$"), 1, "the close line")
    eq(Pop.desc, nil, "closed: the description forgotten")
    click(7)
    eq(count("^POPUP declared$"), 1, "declared once per Lua state")
    eq(txt("p-title").text, "ENEMY7", "Worm: the heading")
    eq(row("p-r-kill").visible, false, "Worm: no Insta-kill row")
    eq(U.sliders["p-dmg"].tooltip, rows.HELP["dmg.worm"], "Worm: its own help")
    eq(count("^ERROR"), 0, "no ERROR")
end

do -- no Insta-kill box for the six non-kill enemies; one for the eight kill rows; no Enabled for the Dog and Player
    setup()
    for _, key in ipairs(knobs.ROWS) do
        if cards.IS_CARD[key] then
            local t
            for u, k in pairs(cards.TYPE_ROW) do if k == key then t = u end end
            click(key == "bat" and "bat" or t)
        else
            U.press("b-" .. key)
        end
        eq(Pop.key, key, key .. ": the popup is for it")
        eq(row("p-r-kill").visible, knobs.IS_KILL_ROW[key] == true, key .. ": Insta-kill row only on a kill row")
        local hasOn = cards.IS_CARD[key] or key == "leech" or key == "monster"
        eq(row("p-r-on").visible, hasOn == true, key .. ": Enabled row " .. (hasOn and "shown" or "hidden"))
        eq(txt("p-desc").visible, cards.IS_CARD[key] == true, key .. ": a description only for a card")
        if not cards.IS_CARD[key] then
            eq(txt("p-title").text, rows.ENEMY[key]:upper(), key .. ": our label as the heading")
            eq(U.opens[#U.opens].returnTo, nil, key .. ": no returnTo from an Other enemies button")
        end
        U.screen.close(U.windows.enemy.handle, "close")
    end
end

do -- Enabled off and on: the game's click, the card follows, the tooltip says DISABLED; the last enemy is refused
    setup()
    click(2)
    U.click("p-on")
    eq(K.card(2).Available, false, "untick: the card off (the game's click)")
    eq(K.gi[2], false, "untick: the game instance entry off")
    eq(tipOf(2).status, nil, "untick: the tooltip has no STATUS line (story 21)")
    eq(txt("p-note").visible, false, "untick: no note")
    eq(last("^POPUP enabled"), "POPUP enabled meek want=false result=ok now=false", "the enabled line")
    U.click("p-on")
    eq(K.card(2).Available, true, "tick again: on")
    eq(tipOf(2).status, nil, "the tooltip: no STATUS line again (story 21)")
    U.screen.close(U.windows.enemy.handle, "close")
    -- every enemy but Stalker (and the Worm) off, then untick Stalker
    for t = 2, 6 do Cd:setEnabled(cards.TYPE_ROW[t], false) end
    click(0)
    eq(box("p-on").checked, true, "Stalker: ticked")
    U.click("p-on")
    eq(K.card(0).Available, true, "refused: Stalker stays on")
    eq(box("p-on").checked, true, "refused: the box shows the real state")
    eq(txt("p-note").visible, true, "refused: the note shows")
    eq(txt("p-note").text, "At least one enemy besides the Worm must stay enabled.", "the note's text")
    eq(last("^POPUP enabled"), "POPUP enabled stalker want=false result=refused now=true", "refused: logged")
    U.screen.close(U.windows.enemy.handle, "close")
    eq(txt("p-note").visible, false, "the note goes when the popup closes")
    for t = 2, 6 do Cd:setEnabled(cards.TYPE_ROW[t], true) end
end

do -- damage and Insta-kill: rows.lua's onChange (ROWS change lines), the tooltip summary, saved with a preset
    setup{ presets = {} }
    click(2)
    U.input("p-dmg", 150)
    eq(P.rows["dmg.meek"], 150, "drag to 150: the model")
    eq(last("^ROWS change"), "ROWS change dmg.meek=150 rows=dmg.meek=150", "the ROWS change line")
    U.click("p-kill")
    eq(P.rows["kill.meek"], 1, "tick Insta-kill: kill.meek = 1")
    eq(last("^ROWS change"), "ROWS change kill.meek=1 rows=dmg.meek=150;kill.meek=1", "the kill line")
    eq(tipOf(2).text, "Damage 150% \u{B7} Insta-kill\nClick for options", "the tooltip's summary")
    S:save("A")
    eq(last("^PRESETS save"), "PRESETS save index=0 name=A knobs=dmg.meek=150 kill.meek=1", "saved with the preset")
    U.click("p-kill")
    eq(P.rows["kill.meek"], nil, "untick: Default")
    U.input("p-dmg", nil)
    eq(P.rows["dmg.meek"], nil, "cleared: Default")
    eq(tipOf(2).text, "Click for options", "the tooltip back to Default: no summary (story 21)")
end

do -- the four enemy tiles (story 22; the Other enemies row before): Leech's Enabled flips DisableLeeches; the tile's tooltip follows
    setup()
    eq(U.buttons["b-leech"].place.container, "ENEMYSLOTBOX", "the Leech tile in the game's card row")
    U.press("b-leech")
    ok(Pop:isOpen() and Pop.key == "leech", "the Leech's popup")
    eq(box("p-on").checked, false, "Leech: Enabled = not DisableLeeches (true)")
    U.click("p-on")
    eq(K.screen.DisableLeeches, false, "Leech on: DisableLeeches false (the screen's handler)")
    U.click("p-on")
    eq(K.screen.DisableLeeches, true, "Leech off again: restored")
    U.input("p-dmg", 50)
    eq(U.buttons["b-leech"].tooltip, "LEECH\nDamage 50%\nClick for options", "the Leech button's tooltip follows")
    U.screen.close(U.windows.enemy.handle, "close")
    U.press("b-monster")
    eq(box("p-on").checked, true, "Monster: Enabled = not NeverSpawnPlayableEnemy")
    U.click("p-on")
    eq(K.screen.NeverSpawnPlayableEnemy, true, "Monster off: NeverSpawnPlayableEnemy true")
    U.click("p-on")
    U.screen.close(U.windows.enemy.handle, "close")
    U.press("b-infectedDog")
    eq(row("p-r-on").visible, false, "Infected Dog: no Enabled box")
end

do -- a preset select refreshes an open popup and the tooltips; a disabled card says DISABLED
    setup{ presets = { "A" }, files = HDR .. "0\tA\tdmg.mimic=200;kill.mimic=1\n" }
    click(3)
    eq(U.sliders["p-dmg"].value, nil, "Mimic: Default before the select")
    -- the game's preset loader disables the Mimic (GI and the card's Reconstruct), then our hook runs
    K.gi[3] = false
    K.card(3).Available = false
    S:select(1)
    eq(U.sliders["p-dmg"].value, 200, "select A: the open popup shows 200")
    eq(box("p-kill").checked, true, "select A: Insta-kill ticked")
    eq(box("p-on").checked, false, "select A: Enabled shows the game's state (off)")
    eq(tipOf(3).status, nil, "select A: the Mimic tooltip has no STATUS line (story 21)")
    eq(tipOf(3).text, "Damage 200% \u{B7} Insta-kill\nClick for options", "select A: its summary")
end

do -- a cold window class inside a callback: tried once more on the next frame; other failures: one WARN
    setup()
    U.fails["screen.open"] = "nucleus.ui.screen.open: WBP_NucleusScreen_C is not loaded yet and can't be loaded inside a control's callback (onClick, onChange); call screen.open again"
    click(2)
    eq(#later, 1, "a retry scheduled")
    ok(not Pop:isOpen(), "not open yet")
    U.fails["screen.open"] = nil
    later[1].fn()
    ok(Pop:isOpen() and Pop.key == "meek", "the retry opened it")
    eq(U.opens[1].returnTo, K.card(2), "the retry keeps returnTo (through a handle)")
    eq(Fn.live(), 11, "the retry's handle freed (the ten cards and the screen remain)")
    U.screen.close(U.windows.enemy.handle, "close")
    -- the card gone by the retry: no returnTo (never a stale widget or an error string)
    U.fails["screen.open"] = "nucleus.ui.screen.open: ... can't be loaded inside a control's callback ..."
    click(2)
    U.fails["screen.open"] = nil
    K.card(2)._gone = true
    later[#later].fn()
    ok(Pop:isOpen(), "the retry opened it")
    eq(U.opens[#U.opens].returnTo, nil, "a card gone by the retry: no returnTo")
    U.screen.close(U.windows.enemy.handle, "close")
    K.card(2)._gone = nil
    U.gameOpen = false
    click(2)
    eq(count("^WARN POPUP meek could not open: .*not open"), 1, "the screen not open: one WARN")
    ok(not Pop:isOpen(), "not open")
end

do -- the screen closes with the popup open: core closes it (parent); the cards' handles go
    setup()
    click(2)
    K.gone()
    U.open(nil, "closed")
    U.screen.close(U.windows.enemy.handle, "parent")
    eq(count("^POPUP closed meek %(closed parent%)$"), 1, "closed with reason parent")
    eq(Fn.live(), 0, "every handle freed")
    eq(Pop.key, nil, "no enemy")
    eq(count("^ERROR"), 0, "no ERROR")
end

do -- a control callback that raises: one ERROR line each, nothing thrown into core
    setup()
    click(2)
    local saveE, saveC = Pop.enabledChanged, Pop.changed
    Pop.enabledChanged = function() error("boom-enabled", 0) end
    Pop.changed = function() error("boom-changed", 0) end
    ok(pcall(U.click, "p-on"), "Enabled: nothing thrown")
    ok(pcall(U.input, "p-dmg", 150), "damage: nothing thrown")
    ok(pcall(U.click, "p-kill"), "Insta-kill: nothing thrown")
    eq(count("^ERROR POPUP enabled change failed: boom%-enabled$"), 1, "Enabled: one ERROR")
    eq(count("^ERROR POPUP damage change failed: boom%-changed$"), 1, "damage: one ERROR")
    eq(count("^ERROR POPUP insta%-kill change failed: boom%-changed$"), 1, "Insta-kill: one ERROR")
    Pop.enabledChanged, Pop.changed = saveE, saveC
end

do -- elements that fail to declare: one ERROR, nothing thrown
    setup()
    U.fails["slider.create"] = true
    click(2)
    eq(count("^ERROR POPUP its elements could not be declared"), 1, "one ERROR")
    U.fails["slider.create"] = nil
    U.fails["text.set"] = true
    U.screen.close(U.windows.enemy.handle, "close")
    click(2)
    ok(count("^WARN POPUP heading could not be set") == 1, "a failing set: one WARN")
end

do -- story 23: the Damage and Insta-kill rows are marker rows (Enabled has none), a hint bar Y RESET ROW, Y resets
    setup()
    R:declareWorld()
    R:declareGrid()
    click(2) -- Meek (EnemyType 2)
    ok(row("p-r-dmg").marker == true and type(row("p-r-dmg").onReset) == "function", "Damage: a marker row with onReset")
    ok(row("p-r-kill").marker == true and type(row("p-r-kill").onReset) == "function", "Insta-kill: a marker row with onReset")
    ok(row("p-r-on").marker == false and row("p-r-on").onReset == nil, "Enabled: no marker (the game's state)")
    local hb = U.windowHints
    ok(hb and hb.id == "p-hints" and hb.place.screen == U.windows.enemy.handle and hb.back == nil, "the hint bar on the popup's window (core's B BACK)")
    eq(hb and (hb.items[1].key .. " " .. hb.items[1].label), "y RESET ROW", "the hint bar: Y RESET ROW")
    eq(#hb.items, 1, "the hint bar: one item (B BACK is core's)")
    -- UI design system story 39: the Del chip and a click that resets the row that last held focus (on the next tick)
    eq(hb.items[1].kb, "del", "the hint bar: Y shows a Del chip on the keyboard")
    do
        local n0 = #U.resetFocusedCalls
        ok(U.hintClick(hb.items, "y"), "a click on RESET ROW runs its action")
        eq(#U.resetFocusedCalls, n0, "RESET ROW: nothing runs before the next tick")
        W.runLater()
        eq(#U.resetFocusedCalls, n0 + 1, "RESET ROW: core.ui.row.resetFocused(the popup's window) ran")
        ok(U.resetFocusedCalls[#U.resetFocusedCalls] == U.windows.enemy.handle, "RESET ROW: for the popup's window")
    end
    ok(not row("p-r-dmg").dot and not row("p-r-kill").dot, "nothing custom: no dot")
    U.input("p-dmg", 150)
    ok(row("p-r-dmg").dot, "Damage 150: its dot")
    ok(U.gridMarks[3] == true, "Damage 150: Meek's card dot (the grid, rows.lua)")
    eq(tipOf(2).text, "Damage 150%\nClick for options", "Damage 150: the card's tooltip follows")
    U.click("p-kill")
    ok(row("p-r-kill").dot and P.rows["kill.meek"] == 1, "Insta-kill ticked: its dot")
    -- POPMARK: Y on the focused Damage row
    ok(U.reset("p-r-dmg", "keys"), "Y on the Damage row reaches onReset")
    eq(P.rows["dmg.meek"], nil, "POPMARK: dmg.meek back to Default")
    eq(U.sliders["p-dmg"].value, nil, "POPMARK: the slider shows Default")
    ok(not row("p-r-dmg").dot, "POPMARK: the Damage dot gone")
    ok(U.gridMarks[3] == true, "Insta-kill still ticked: Meek's card keeps its dot")
    eq(count("^ROWS change dmg%.meek=default "), 1, "POPMARK: one ROWS change dmg.meek=default line")
    eq(count("^POPUP reset dmg%.meek how=keys$"), 1, "POPMARK: one POPUP reset line")
    U.reset("p-r-kill", "click")
    ok(P.rows["kill.meek"] == nil and U.boxes["p-kill"].checked == false and not row("p-r-kill").dot, "a click on the Insta-kill dot: unticked, no dot")
    ok(not U.gridMarks[3], "nothing custom: Meek's card dot gone")
    eq(tipOf(2).text, cards.CLICK_HINT, "nothing custom: the card's tooltip is Click for options again")
    -- another enemy: the dots show its own state
    R:onChange("dmg.worm", 200)
    U.screen.close(U.windows.enemy.handle, "close")
    click(7) -- Worm
    ok(row("p-r-dmg").dot and not row("p-r-kill").dot, "Worm (custom 200, no Insta-kill box): Damage dot only")
    U.reset("p-r-kill", "keys") -- the row is hidden for the Worm; core would not run it (no dot), nothing changes here
    eq(P.rows["dmg.worm"], 200, "Worm: no Insta-kill reset touches its damage")
    -- a preset select refreshes the open popup's dots
    P.rows = {}
    Pop:sync(2, 2)
    ok(not row("p-r-dmg").dot, "a preset select (sync): the dots follow the model")
    eq(count("^ERROR"), 0, "no ERROR")
end

do -- story 27: bound actions: the boxes and marker rows carry the enemy they were filled for; core refuses a stale click
    setup()
    click(2) -- Meek
    eq(box("p-on").target, "meek", "BOUND: the Enabled box is bound to the enemy key")
    eq(box("p-kill").target, "meek", "BOUND: the Insta-kill box is bound to the enemy key")
    eq(row("p-r-dmg").target, "meek", "BOUND: the Damage row is bound")
    eq(row("p-r-kill").target, "meek", "BOUND: the Insta-kill row is bound")
    ok(type(box("p-on").check) == "function", "BOUND: a check function")
    -- normal: a click while shown for the same enemy acts on it
    U.click("p-kill")
    eq(P.rows["kill.meek"], 1, "BOUND: a click while shown for the same enemy ticks Insta-kill for it")
    eq(U.refused, 0, "BOUND: nothing refused")
    -- the popup refilled for another enemy: the controls follow (a re-create replaces the target)
    local aBox = box("p-kill")
    U.screen.close(U.windows.enemy.handle, "close")
    click(3) -- Mimic (also a kill row)
    eq(box("p-kill").target, "mimic", "BOUND: refilled for Mimic: the box is bound to Mimic")
    eq(row("p-r-kill").target, "mimic", "BOUND: the rows follow")
    ok((U.recreated["p-kill"] or 0) >= 1, "BOUND: the refill re-created the box (same id)")
    -- stale: a binding drawn for Meek is run against the popup showing Mimic: refused, no handler, one refusal
    local chk = aBox.check
    ok(chk("mimic") == true, "BOUND: the check passes for the shown enemy")
    ok(chk("meek") == false, "BOUND: the check fails for another enemy")
    local old = { id = "p-kill", target = "meek", check = chk, onChange = box("p-kill").onChange }
    ok(not U.gate(old), "BOUND: the stale click is refused by the gate")
    eq(P.rows["kill.mimic"], nil, "BOUND: Mimic untouched by the refused click")
    eq(U.refused, 1, "BOUND: one refusal")
    -- a handler run with a stale target (core would not): nothing changes
    box("p-kill").onChange(nil, true, "meek")
    eq(P.rows["kill.mimic"], nil, "BOUND: a handler given another enemy's target does not act")
    box("p-on").onChange(nil, false, "meek")
    eq(K.card(3).Available, true, "BOUND: the Enabled handler given another enemy's target does not act")
    -- closed popup: the check refuses
    U.screen.close(U.windows.enemy.handle, "close")
    ok(chk("mimic") == false, "BOUND: a closed popup: the check is false")
    -- normal Enabled click and Y reset go through with the target
    click(3)
    U.click("p-on")
    eq(K.card(3).Available, false, "BOUND: Enabled unticked through the bound box")
    U.click("p-kill")
    ok(U.reset("p-r-kill", "keys"), "BOUND: Y on the Insta-kill row runs through the gate")
    eq(P.rows["kill.mimic"], nil, "BOUND: the reset cleared it")
    eq(count("^ERROR"), 0, "BOUND: no ERROR")
end

do -- story 27: the slider has no binding: its handler refuses a change while it shows another enemy or the popup is closed
    setup()
    click(2)
    U.input("p-dmg", 150)
    eq(P.rows["dmg.meek"], 150, "SLIDER: a change while shown for the same enemy is written")
    eq(count("^WARN POPUP damage change refused"), 0, "SLIDER: no refusal")
    Pop.sliderKey = "mimic" -- the slider was last filled for another enemy (a failed fill)
    U.input("p-dmg", 200)
    eq(P.rows["dmg.meek"], 150, "SLIDER: refused when the slider shows another enemy")
    eq(count("^WARN POPUP damage change refused"), 1, "SLIDER: one WARN")
    U.screen.close(U.windows.enemy.handle, "close")
    U.sliders["p-dmg"].onChange(U.sliders["p-dmg"], 300)
    eq(P.rows["dmg.meek"], 150, "SLIDER: refused after the close")
    eq(count("^WARN POPUP damage change refused"), 2, "SLIDER: a second WARN")
    click(3)
    eq(Pop.sliderKey, "mimic", "SLIDER: refilled: shown for the new enemy")
    U.input("p-dmg", 50)
    eq(P.rows["dmg.mimic"], 50, "SLIDER: writes for the new enemy")
end

do -- story 27: a re-create that raises during a refill: one WARN, the old binding stays and core's gate refuses its clicks
    setup()
    click(2) -- Meek
    eq(Pop.bound, "meek", "BINDFAIL: bound to Meek")
    U.screen.close(U.windows.enemy.handle, "close")
    U.failRecreate = true
    click(3) -- Mimic: the popup is refilled, the re-create raises
    U.failRecreate = false
    eq(count("^WARN POPUP its controls could not be bound"), 1, "BINDFAIL: one WARN")
    eq(Pop.bound, "meek", "BINDFAIL: bound stays the old key")
    eq(box("p-kill").target, "meek", "BINDFAIL: the box keeps the old target")
    local before = U.refused
    ok(not U.click("p-kill"), "BINDFAIL: a click on the old binding is refused by the gate")
    eq(U.refused, before + 1, "BINDFAIL: one refusal")
    eq(P.rows["kill.meek"], nil, "BINDFAIL: Meek untouched")
    eq(P.rows["kill.mimic"], nil, "BINDFAIL: Mimic untouched")
end

do -- story 27: the Damage row's reset with a stale target does nothing; with the matching target it resets
    setup()
    click(2) -- Meek
    U.screen.close(U.windows.enemy.handle, "close")
    click(3) -- Mimic
    P.rows["dmg.mimic"] = 150
    P.rows["dmg.meek"] = 120
    local r = row("p-r-dmg")
    r.onReset(r, "keys", "meek") -- a stale target (core's gate would refuse it before)
    eq(P.rows["dmg.mimic"], 150, "STALEDMG: a stale target leaves the shown enemy's damage")
    eq(P.rows["dmg.meek"], 120, "STALEDMG: and the other enemy's")
    r.onReset(r, "keys", "mimic")
    eq(P.rows["dmg.mimic"], nil, "STALEDMG: the matching target resets it")
    eq(P.rows["dmg.meek"], 120, "STALEDMG: the other enemy stays")
end

H.done()
