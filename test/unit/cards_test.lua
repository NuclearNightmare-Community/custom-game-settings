-- Unit tests for Scripts/cards.lua (story 16): the pure data (the type map, the ten cards, the four without a card,
-- the summary line) and the adapter over a fake core.fn and fake cards behaving like the game's: the rules installed
-- on every open (two click rules, ten tooltip rules, the same ids again), a click skipped and turned into the popup's
-- open, the tooltips refreshed, the game's description read through runOriginal, Enabled set the game's way (ok,
-- refused for the last enemy besides the Worm, gone), the Leech and Playable Enemy handlers' arguments, handles
-- freed on closed, and a core without core.fn.
-- Run from the repo root:  texlua test/unit/cards_test.lua
local ROOT = (arg and arg[0] or ""):match("^(.*)[/\\]test[/\\]unit[/\\][^/\\]+$") or "."
package.path = ROOT .. "/test/unit/?.lua;" .. ROOT .. "/Scripts/?.lua;" .. package.path
local F = require("fakeue")
local H = F.harness("cards_test")
local ok, eq = H.ok, H.eq
local cards = require("cards")
local knobs = require("knobs")

-- ---------------------------------------------------------------- pure data
do
    local want = { [0] = "stalker", "slugQueen", "meek", "mimic", "psycho", "husk", "watcher", "worm", "apex" }
    for t = 0, 8 do eq(cards.TYPE_ROW[t], want[t], "EnemyType " .. t .. " -> " .. want[t]) end
    eq(cards.TYPE_ROW[9], nil, "EnemyType 9: no card")
    eq(table.concat(cards.CARDS, ","), "stalker,slugQueen,meek,mimic,psycho,husk,watcher,worm,apex,bat", "ten cards, the Bat last")
    eq(table.concat(cards.OTHER, ","), "leech,infectedDog,infectedPlayer,monster", "the four without a card (the Worm has one)")
    ok(cards.IS_CARD.worm and not cards.IS_CARD.leech, "the Worm has a card, the Leech doesn't")
    -- every row key is a card or one of the other four, once
    local seen = {}
    for _, k in ipairs(cards.CARDS) do seen[k] = (seen[k] or 0) + 1 end
    for _, k in ipairs(cards.OTHER) do seen[k] = (seen[k] or 0) + 1 end
    for _, r in ipairs(knobs.ROWS) do eq(seen[r], 1, r .. ": a card or an enemy tile, once") end
    ok(cards.SCREEN_ENABLED.leech.prop == "DisableLeeches" and cards.SCREEN_ENABLED.monster.prop == "NeverSpawnPlayableEnemy", "the Leech and Monster properties")
    ok(cards.SCREEN_ENABLED.infectedDog == nil and cards.SCREEN_ENABLED.infectedPlayer == nil, "no Enabled source for the Infected Dog and Player")
    eq(cards.clickPath("bat"), cards.CLICK.bat, "the Bat's click path")
    eq(cards.clickPath("meek"), cards.CLICK.slot, "a card's click path")
    eq(cards.tipPath("bat"), cards.TIP.bat, "the Bat's tooltip path")
    ok(cards.known("leech") and cards.known("bat") and not cards.known("nobody"), "known keys")
    -- the summary line
    eq(cards.summary({}, "meek"), "Damage default", "summary: Default")
    eq(cards.summary({ ["dmg.meek"] = 150 }, "meek"), "Damage 150%", "summary: 150%")
    eq(cards.summary({ ["dmg.meek"] = 150, ["kill.meek"] = 1 }, "meek"), "Damage 150% \u{B7} Insta-kill", "summary: with Insta-kill")
    eq(cards.summary({ ["kill.meek"] = 1 }, "meek"), "Damage default \u{B7} Insta-kill", "summary: Default with Insta-kill")
    eq(cards.summary({ ["dmg.worm"] = 0, ["kill.worm"] = 1 }, "worm"), "Damage 0%", "summary: no Insta-kill on a non-kill row")
    eq(cards.summary(nil, "bat"), "Damage default", "summary: no model")
    eq(cards.tipText({ ["dmg.husk"] = 25 }, "husk"), "Damage 25%\nClick for options", "the tooltip text: summary, then Click for options")
    -- Story 21: the summary only when something is custom; the enemy tiles (story 22) add the name, no difficulty line
    eq(cards.tipText({ ["dmg.meek"] = 150 }, "meek"), "Damage 150%\nClick for options", "tooltip: Meek with Damage 150%: the summary, then Click for options")
    eq(cards.tipText({ ["dmg.meek"] = 150 }, "stalker"), "Click for options", "tooltip: Stalker with nothing custom: Click for options only")
    eq(cards.tipText({ ["kill.meek"] = 1 }, "meek"), "Damage default \u{B7} Insta-kill\nClick for options", "tooltip: a ticked Insta-kill alone is custom")
    eq(cards.tipText({ ["kill.worm"] = 1 }, "worm"), "Click for options", "tooltip: a kill key on a non-kill row is not custom")
    eq(cards.tipText({ ["dmg.bat"] = 0 }, "bat"), "Damage 0%\nClick for options", "tooltip: 0% is custom")
    ok(cards.custom({ ["dmg.leech"] = 100 }, "leech") and not cards.custom({}, "leech") and not cards.custom(nil, "leech"), "custom: a set value (even 100), not Default")
    eq(cards.otherTip({ ["dmg.leech"] = 50 }, "leech", "Leech"), "LEECH\nDamage 50%\nClick for options", "an enemy tile: the name, the summary, Click for options")
    eq(cards.otherTip({}, "monster", "Playable Enemy"), "PLAYABLE ENEMY\nClick for options", "an enemy tile: nothing custom (the rename: Playable Enemy)")
end

-- ---------------------------------------------------------------- the adapter
local Fn, K, C, logs, model, opened
local function setup(o)
    o = o or {}
    Fn = F.fn()
    K = F.cards(Fn, o)
    logs, opened = {}, {}
    model = { rows = {} }
    local function say(level, fmt, ...) logs[#logs + 1] = (level == "info" and "" or (level:upper() .. " ")) .. string.format(fmt, ...) end
    local said = {}
    local function warnOnce(k, fmt, ...) if not said[k] then said[k] = true say("warn", fmt, ...) end end
    C = cards.new{ fn = (not o.noFn) and Fn or nil, quiet = o.quiet, model = model, say = say, warnOnce = warnOnce, alive = Fn.alive,
                   ref = Fn.ref, deref = Fn.deref, free = Fn.free,
                   onOpen = function(key, card) opened[#opened + 1] = { key = key, card = card } end }
end
local function count(pat) local n = 0 for _, l in ipairs(logs) do if l:find(pat) then n = n + 1 end end return n end
local function nrules() local n = 0 for _ in pairs(Fn.rules) do n = n + 1 end return n end
local function ruleOf(path, target) for id, r in pairs(Fn.rules) do if r.fn == path and r.target == target then return id, r end end end

do -- opened: two click rules (any), ten tooltip rules (exact), the names and threats read from the game
    setup()
    eq(C:opened(K.screen), 10, "opened: ten tooltips taken over")
    eq(nrules(), 12, "2 click + 10 tooltip rules = 12 (core allows 16 per mod)")
    local idS, rS = ruleOf(cards.CLICK.slot, nil)
    local idB, rB = ruleOf(cards.CLICK.bat, nil)
    ok(idS and rS.action == "skip" and type(rS.onCall) == "function", "the cards' click: an any skip with onCall")
    ok(idB and rB.action == "skip", "the Bat's click: an any skip")
    for t = 0, 8 do
        local _, r = ruleOf(cards.TIP.slot, K.card(t))
        ok(r and r.action == "replace" and type(r.value) == "table", "card " .. t .. ": an exact tooltip rule with a tip")
    end
    local _, rb = ruleOf(cards.TIP.bat, K.bat)
    ok(rb and rb.action == "replace", "the Bat: an exact tooltip rule")
    local tipMeek = select(2, ruleOf(cards.TIP.slot, K.card(2))).value
    eq(tipMeek.name, "ENEMY2", "Meek's tip: the game's name")
    eq(tipMeek.threat, 2, "Meek's tip: the game's threat")
    eq(tipMeek.text, "Click for options", "Meek's tip (story 21): nothing custom, so only Click for options")
    eq(tipMeek.status, nil, "Meek's tip (story 21): no status (no STATUS line)")
    eq(select(2, ruleOf(cards.TIP.slot, K.card(1))).value.status, nil, "Slug Queen (off by default): no status either (story 21)")
    eq(K.card(2):GetToolTipWidget(), tipMeek, "a hover now gets our tip")
    eq(count("^CARDS opened cards=10 tips=10"), 1, "one CARDS opened line")
    -- a second open (new cards, the same click ids; the old tooltip rules end with their cards in core)
    local K1 = K
    K1.gone()
    C:closed()
    eq(Fn.live(), 0, "closed: every handle freed")
    K = F.cards(Fn)
    C:opened(K.screen)
    eq(select(1, ruleOf(cards.CLICK.slot, nil)), idS, "reopen: the same click rule id")
    eq(select(2, ruleOf(cards.TIP.slot, K.card(2))).value, tipMeek, "reopen: the same tip kept per enemy")
    eq(#Fn.tips, 10, "reopen: no new tip made")
    -- the old screen's cards live on until a GC (core keeps their rules until then): closed releases them, so any
    -- number of opens stays at 12 rules, within core's 16 per mod (VM 2026-11-22: the fourth open hit the cap)
    for i = 1, 5 do
        K.gone()
        C:closed()
        eq(nrules(), 2, "closed " .. i .. ": only the two click rules left")
        K = F.cards(Fn)
        eq(C:opened(K.screen), 10, "open " .. (i + 2) .. ": ten tooltips again")
        eq(nrules(), 12, "open " .. (i + 2) .. ": 12 rules")
    end
    eq(count("^WARN"), 0, "many opens: no WARN")
end

do -- story 20: the cards' resting border off, hover kept; a card without the brush stays stock with one WARN
    setup()
    C:opened(K.screen)
    for t = 0, 8 do eq(K.card(t).Button_48.WidgetStyle.Normal.DrawAs, 0, "card " .. t .. ": no resting border") end
    eq(K.bat.Button_48.WidgetStyle.Normal.DrawAs, 0, "the Bat: no resting border")
    eq(K.card(2).Button_48.WidgetStyle.Hovered.DrawAs, 2, "Hovered keeps its border brush")
    eq(count("^WARN"), 0, "no WARN")
    setup()
    K.card(3).Button_48 = nil
    K.card(4).Button_48 = nil
    eq(C:opened(K.screen), 10, "a card without Button_48: still taken over")
    eq(K.card(2).Button_48.WidgetStyle.Normal.DrawAs, 0, "the others are unframed")
    eq(count("^WARN CARDS a card's border"), 1, "one WARN for two cards")
end

do -- a click: skipped (no toggle), the popup opened for that card's enemy, on the next frame
    setup()
    C:opened(K.screen)
    local gi = K.gi[2]
    K.press(2)
    eq(K.card(2).Available, true, "real click on Meek: no toggle")
    eq(K.gi[2], gi, "real click: the game instance unchanged")
    eq(#opened, 0, "the popup isn't opened inside the click")
    eq(Fn.deliver(), 1, "onCall the next frame")
    eq(#opened, 1, "the popup opened once")
    eq(opened[1].key, "meek", "for Meek")
    eq(opened[1].card, K.card(2), "with the card (returnTo)")
    K.press("bat")
    Fn.deliver()
    eq(opened[2].key, "bat", "the Bat card: bat (its EnemyType is unused)")
    eq(K.disableBats, true, "the Bat: DisableBats unchanged")
    K.press(7)
    Fn.deliver()
    eq(opened[3].key, "worm", "the Worm has a card")
    eq(K.clicks, 0, "no click event ran")
end

do -- describe: through runOriginal (the original tooltip), strings only, never logged
    setup()
    C:opened(K.screen)
    local before = K.tipCalls
    local name, desc = C:describe("meek")
    eq(name, "ENEMY2", "describe: the game's name")
    eq(desc, "Game description 2", "describe: the game's description")
    eq(K.tipCalls, before + 1, "describe: the original ran once (through runOriginal)")
    eq(K.card(2):GetToolTipWidget(), select(2, ruleOf(cards.TIP.slot, K.card(2))).value, "after describe: the rule applies again")
    eq(C:describe("leech"), nil, "describe: no description without a card")
    for _, l in ipairs(logs) do ok(not l:find("Game description", 1, true) and not l:find("ENEMY2", 1, true), "no game text in the log: " .. l) end
end

do -- Enabled: ok, unchanged, refused for the last enemy besides the Worm, the Bat, gone
    setup()
    C:opened(K.screen)
    eq(C:enabled("meek"), true, "Meek enabled")
    eq(C:setEnabled("meek", false), "ok", "untick Meek: ok")
    eq(K.card(2).Available, false, "Meek's card: Available false (the game's click ran)")
    eq(K.gi[2], false, "the game instance entry off")
    eq(K.clicks, 1, "the click event ran once (through runOriginal)")
    eq(select(2, ruleOf(cards.TIP.slot, K.card(2))).value.status, nil, "the tip waits for refreshTips (no status either way)")
    C:refreshTips()
    eq(select(2, ruleOf(cards.TIP.slot, K.card(2))).value.status, nil, "refreshTips: Meek off, still no status (story 21)")
    eq(C:setEnabled("meek", false), "ok", "already off: ok")
    eq(K.clicks, 1, "already off: no click")
    eq(C:setEnabled("meek", true), "ok", "tick again: ok")
    eq(K.card(2).Available, true, "Meek back on")
    K.press(2)
    Fn.deliver()
    eq(K.card(2).Available, true, "a real click after runOriginal is skipped again")
    -- the last enemy besides the Worm: every other off, then Stalker
    for t = 2, 6 do C:setEnabled(cards.TYPE_ROW[t], false) end
    eq(C:setEnabled("stalker", false), "refused", "the last enemy besides the Worm: refused")
    eq(C:enabled("stalker"), true, "refused: Stalker still on")
    eq(C:enabled("worm"), true, "the Worm untouched")
    for t = 2, 6 do C:setEnabled(cards.TYPE_ROW[t], true) end
    eq(C:setEnabled("bat", true), "ok", "the Bat: on (no refusal)")
    eq(K.disableBats, false, "the Bat: DisableBats false")
    eq(C:setEnabled("bat", false), "ok", "the Bat: back off")
    eq(K.disableBats, true, "DisableBats restored")
    K.gone()
    eq(C:setEnabled("meek", false), "gone", "the screen gone: gone")
    eq(C:enabled("meek"), nil, "the screen gone: enabled nil")
end

do -- the Leech and the Playable Enemy: the screen's own handlers with "disable?"; the Dog and Player: none
    setup()
    C:opened(K.screen)
    eq(C:enabled("leech"), false, "Leech: DisableLeeches true -> not enabled")
    eq(C:setEnabled("leech", true), "ok", "Leech on: ok")
    eq(K.screen.DisableLeeches, false, "Leech on: the handler got false (DisableLeeches false)")
    eq(C:setEnabled("leech", false), "ok", "Leech off: ok")
    eq(K.screen.DisableLeeches, true, "Leech off: DisableLeeches true")
    eq(C:enabled("monster"), true, "Monster: NeverSpawnPlayableEnemy false -> enabled")
    eq(C:setEnabled("monster", false), "ok", "Monster off")
    eq(K.screen.NeverSpawnPlayableEnemy, true, "Monster off: NeverSpawnPlayableEnemy true")
    C:setEnabled("monster", true)
    eq(C:enabled("infectedDog"), nil, "Infected Dog: no Enabled")
    eq(C:enabled("infectedPlayer"), nil, "Infected Player: no Enabled")
    eq(C:setEnabled("infectedDog", true), "gone", "Infected Dog: nothing to set")
    K.screen.BndEvt__CreateServer_CheckBox_11_K2Node_ComponentBoundEvent_23_OnCheckBoxComponentStateChanged__DelegateSignature = function() error("boom") end
    eq(C:setEnabled("leech", true), "gone", "a throwing handler: gone, one WARN")
    eq(count("^WARN CARDS leech Enabled could not be set"), 1, "one WARN line")
end

do -- the tooltips follow the model
    setup()
    C:opened(K.screen)
    model.rows["dmg.meek"], model.rows["kill.meek"] = 150, 1
    C:refreshTips()
    eq(select(2, ruleOf(cards.TIP.slot, K.card(2))).value.text, "Damage 150% \u{B7} Insta-kill\nClick for options", "refreshTips: the summary")
    Fn.fails.set = true
    C:refreshTips()
    C:refreshTips()
    eq(count("^WARN CARDS the stalker tooltip could not be updated"), 1, "a failing set: one WARN per enemy")
end

do -- opened again on a new screen with no closed/lost between: the first open's rules and handles go, 12 rules
    setup()
    C:opened(K.screen)
    local live1 = Fn.live()
    local K1 = K
    K = F.cards(Fn) -- the old screen's cards stay live (no GC yet), as in the game
    eq(C:opened(K.screen), 10, "second opened without closed: ten tooltips")
    eq(nrules(), 12, "second opened without closed: still 12 rules")
    eq(Fn.live(), live1, "the first screen's handles freed (only the new screen's 11 remain)")
    for t = 0, 8 do
        local _, r = ruleOf(cards.TIP.slot, K1.card(t))
        ok(r == nil, "card " .. t .. ": the old screen's tooltip rule released")
    end
    eq(count("^WARN"), 0, "second opened without closed: no WARN")
end

do -- Enabled with an unreadable Available: never clicked blind; an unreadable readback is not a refusal
    setup()
    C:opened(K.screen)
    local c = K.card(2)
    c.Available = nil
    eq(C:setEnabled("meek", false), "gone", "Available unreadable before: gone")
    eq(K.clicks, 0, "Available unreadable before: no click")
    c.Available = true
    local click = c[cards.CLICK_FN]
    c[cards.CLICK_FN] = function(self) click(self) self.Available = nil end
    eq(C:setEnabled("meek", false), "gone", "Available unreadable after the click: gone, not refused")
end

do -- a name read without a threat: used for this open, read again at the next
    setup()
    local c = K.card(3)
    local orig = c.GetToolTipWidget
    c.GetToolTipWidget = function(self) local w = orig(self) w.Diffculty = nil return w end
    C:opened(K.screen)
    local tip = select(2, ruleOf(cards.TIP.slot, K.card(3))).value
    eq(tip.name, "ENEMY3", "incomplete read: the name used this open")
    eq(tip.threat, 2, "incomplete read: the threat falls back to 2 this open")
    c.GetToolTipWidget = orig
    local before = K.tipCalls
    C:opened(K.screen)
    ok(K.tipCalls > before, "next open: read again (not cached)")
    before = K.tipCalls
    C:opened(K.screen)
    eq(K.tipCalls, before, "a complete read is cached: not read again")
end

do -- no core.fn: the cards stay stock, one WARN; no rule
    setup{ noFn = true }
    eq(C:opened(K.screen), 0, "no core.fn: nothing taken over")
    eq(count("^WARN CARDS core.fn"), 1, "no core.fn: one WARN")
    C:opened(K.screen)
    eq(count("^WARN CARDS core.fn"), 1, "still one WARN per Lua state")
    K.press(2)
    eq(K.card(2).Available, false, "the card stays stock (the game's toggle)")
    eq(C:enabled("leech"), false, "the screen's handlers still work for the popup")
    -- quiet (main.lua already logged its one WARN for this core): no WARN of its own
    setup{ noFn = true, quiet = true }
    eq(C:opened(K.screen), 0, "quiet, no core.fn: nothing taken over")
    eq(count("^WARN"), 0, "quiet: no WARN from cards.lua")
end

do -- a failing install: that card stays stock (WARN), the rest work; a failing click rule: WARN
    setup()
    Fn.fails.enemyTooltip = true
    eq(C:opened(K.screen), 0, "enemyTooltip fails: no tooltip")
    eq(count("^WARN CARDS the meek tooltip could not be taken over"), 1, "one WARN per card")
    ok(select(1, ruleOf(cards.CLICK.slot, nil)) ~= nil, "the click rules still installed")
    setup()
    Fn.fails.intercept = true
    C:opened(K.screen)
    eq(count("^WARN CARDS the slot click could not be taken over"), 1, "the click rule fails: one WARN")
    K.press(2)
    eq(K.card(2).Available, false, "the card toggles (stock)")
end

do -- odd screens: no Bat, a duplicate or unknown EnemyType
    setup{ noBat = true, order = { 0, 2, 2, 9 } }
    C:opened(K.screen)
    eq(count("^WARN CARDS no Bat card"), 1, "no Bat: one WARN")
    eq(count("^WARN CARDS two cards for meek"), 1, "a duplicate: one WARN")
    eq(count("^WARN CARDS card 4 has EnemyType 9"), 1, "an unknown type: one WARN")
end

H.done()
