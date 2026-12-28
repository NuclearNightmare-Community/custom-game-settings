-- CustomGameSettingsDriver's part for story 23 (custom-value dots and reset on the create-world screen), loaded by
-- main.lua's screen scenario with loadfile (main.lua's screen block is near Lua's 200-locals limit). Returns a function
-- that takes main.lua's helpers and adds the steps. Real input only (clicks, keys Delete and Shift+Delete, typing), read back from the
-- widgets (a knob row's Dot, a grid item's dot box in core's marker overlay, a game tab's label, core's #reset confirm).
-- Game update V8.3.3 story 32: the game's tabs (Expedition: Cold, Frostbite; Crew: the tokens; Enemies: Enemy Damage, Damage Spread,
-- the cards; Supplies: nothing of ours); a tab carries no dot (release-15-polish 19; TB.badge reads one if it is there).
--   MARKROW (Enemy Damage 40: its dot, no tab dot), MARKCLICK (a click on that dot: Default, no dot), MARKCARD
--   (Meek 150% in its popup: Meek's card dot), POPMARK (Delete on the popup's focused Damage row: Default, its
--   dot and the card's dot gone), MARKTILE (Leech 50%: the Leech tile's dot), MARKBADGE (custom values on
--   Expedition, Crew and Enemies, their row dots and Meek's card dot shown, and no tab with a dot), shot screen-marks (Enemies
--   with a row dot and a card dot), shot screen-marks-crew (Crew with a row dot, the tab bar bare), TABRESET (Shift+Delete on Enemies with Enemy Damage 40 + Meek 150%: "2 custom values ...", RESET TAB: both
--   Default), TABCOUNT (Cold 50 and Enemy Damage 40, Shift+Delete on Expedition: the confirm says 1), TABCANCEL (a click
--   outside: closed, Cold kept), MARKY (Delete on Cold's focused slider: Default, its dot gone), TABRESET0 (Shift+Delete on
--   Supplies and on Crew with nothing custom: no confirm), HINTTAB (4 items on every tab, and again after CONFIRM and
--   CONFIGURE), MARKPRESET (a preset saved with Cold 50, selected: Cold's dot). Everything is put back to
--   Default; the preset is deleted.
return function(X)
    local say, check, sstep, after, request, req, click, shot = X.say, X.check, X.sstep, X.after, X.request, X.req, X.click, X.shot
    local screen, prop, try, str, POP, TB, Z = X.screen, X.prop, X.try, X.str, X.POP, X.TB, X.Z
    local sstate, typeInto, tabClick, tabIs, configure, pointOf = X.sstate, X.typeInto, X.tabClick, X.tabIs, X.configure, X.pointOf
    local rowW, otherW, sliderW = X.rowW, X.otherW, X.sliderW
    local NAME = X.PREFIX .. "M"
    local M = {}

    local function shown(w) local v = w and try(function() return w:GetVisibility() end) return v ~= nil and v ~= 1 and v ~= 2 end
    -- A knob row's dot (core 59's Dot image in WBP_<Core>Row).
    local function rowDot(key) return shown(prop(rowW(key), "Dot")) end
    -- A popup row's dot (p-r-dmg, p-r-kill).
    local function popDot(rid) return shown(prop(POP.el(rid), "Dot")) end
    -- A game tab's badge ("" when none shows): whether core's worldTabs.setMarker dot sits by the game's label.
    local function badge(id) return TB.badge(id) end
    -- The grid item of an enemy key (a card's key, a tile's "b-<enemy>") and whether its dot shows.
    local function cardDot(key)
        for _, row in ipairs(TB.grid() or {}) do
            for _, it in ipairs(row) do if it.key == key then return it.dot ~= nil and shown(it.dot), it end end
        end
        return nil
    end
    local function marked()
        local t = {}
        for _, row in ipairs(TB.grid() or {}) do for _, it in ipairs(row) do if it.dot and shown(it.dot) then t[#t + 1] = it.key end end end
        return table.concat(t, ",")
    end
    -- The hint bar's items (distinct item numbers of its "#hint:hints:<i>:<slot>" tags; B BACK not counted).
    local function hintCount()
        local seen, n = {}, 0
        for _, t in ipairs(TB.hints() or {}) do
            local i = t:match("^#hint:hints:(%d+):%d+$")
            if i and not seen[i] then seen[i] = true n = n + 1 end
        end
        return n
    end
    -- core's reset confirm over the screen (a window this mod's core state opened: tag #screen:#reset), its texts.
    local function confirmW()
        for _, s in ipairs(FindAllOf(POP.SCREEN_S) or {}) do
            if X.notDefault(s) and try(function() return s:IsInViewport() end) and POP.ctag(s) == POP.TAG .. "#screen:#reset" then return s end
        end
        return nil
    end
    local function findIn(s, id)
        local t = s and prop(s, "WidgetTree")
        local root = t and prop(t, "RootWidget")
        if not root then return nil end
        local want = POP.TAG .. id
        local stack, seen = { root }, 0
        while #stack > 0 and seen < 2048 do
            local w = table.remove(stack)
            seen = seen + 1
            if POP.ctag(w) == want then return w end
            local n = try(function() return w:GetChildrenCount() end) or 0
            for i = n - 1, 0, -1 do local c = try(function() return w:GetChildAt(i) end) if X.valid(c) then stack[#stack + 1] = c end end
            -- a core row (a UserWidget: no GetChildAt) holds its children in its HBox
            local hb = n == 0 and prop(w, "HBox") or nil
            if hb then stack[#stack + 1] = hb end
        end
        return nil
    end
    local function confirmText(id)
        local w = findIn(confirmW(), id)
        return w and try(function() return w.Text:GetText():ToString() end) or nil
    end
    local function key(label, k, settle) req(label, function() return "key " .. k end, settle or 1.2) end
    -- Keyboard focus on a slider's bar (no typing: Delete and Shift+Delete are not dropped), set from Lua.
    local function focusBar(label, finder)
        sstep("mk: focus " .. label, function()
            local bar = prop(finder(), "Bar")
            if bar then pcall(function() bar:SetKeyboardFocus() end) end
            return after(0.6), 3
        end)
    end
    local function waitStep(label, pred, sec)
        sstep("mk: " .. label, function() return function() local ok, v = pcall(pred) return ok and v end, sec or 5, label end)
    end
    local function popOpen(label, k)
        sstep("mk: open " .. label, function()
            pcall(POP.luaClick, k)
            return function() return POP.isFor(k) end, 5, "the popup for " .. k
        end)
    end
    local function popClose(label)
        click("BACK " .. label, function() return POP.backW() end)
        waitStep(label .. " closed", function() return not POP.isOpen() end, 5)
    end
    local function scrollTop()
        sstep("mk: scroll top", function()
            local s = screen()
            local sb = s and X.rootOf(s) and X.findIn(X.rootOf(s), "ScrollBox_54")
            if sb then pcall(function() sb:ScrollToStart() end) end
            return after(0.5), 3
        end)
    end

    configure("marks")
    sstep("mk: hints on the first tab", function() M.hFirst, M.first = hintCount(), TB.cur() end)
    tabClick("marks: to enemies", "enemies")
    tabIs("marks: enemies", "enemies", function() M.hEnemies = hintCount() end)
    -- MARKROW, MARKCLICK
    typeInto("mk ed 40", "enemyDamage", "40")
    sstep("mk: row dot", function()
        local _, box = sstate("enemyDamage")
        check(box == "40" and rowDot("enemyDamage") and badge("enemies") == "" and badge("expedition") == "",
            "MARKROW Enemy Damage 40 (box '%s'): its dot %s, Enemies tab dot '%s', Expedition '%s'", tostring(box), tostring(rowDot("enemyDamage")),
            badge("enemies"), badge("expedition"))
    end)
    click("Enemy Damage's dot", function() return prop(rowW("enemyDamage"), "MarkBtn") end)
    sstep("mk: dot click", function()
        local _, box, hint = sstate("enemyDamage")
        check(box == "" and hint == "25" and not rowDot("enemyDamage") and badge("enemies") == "",
            "MARKCLICK a click on Enemy Damage's dot: Default (box '%s', hint %s), the dot %s, Enemies tab dot '%s'", tostring(box), tostring(hint),
            rowDot("enemyDamage") and "shown" or "gone", badge("enemies"))
    end)
    -- MARKCARD, POPMARK (Meek), MARKTILE (Leech)
    popOpen("Meek 150", "meek")
    typeInto("mk meek 150", "dmg.meek", "150")
    sstep("mk: popup dot", function() M.popDot150 = popDot("p-r-dmg") end)
    popClose("Meek 150")
    sstep("mk: card dot", function()
        local on = cardDot("meek")
        check(on == true and badge("enemies") == "" and marked() == "meek",
            "MARKCARD Meek 150%% in its popup: Meek's card dot %s (dots on: %s), Enemies tab dot '%s'", tostring(on), marked(), badge("enemies"))
        M.badgeCard = badge("enemies") == "" and badge("expedition") == "" and badge("crew") == "" and badge("supplies") == ""
    end)
    popOpen("Meek Y", "meek")
    focusBar("the popup's Damage", function() return POP.get("p-dmg") end)
    sstep("mk: popup focus", function()
        local r = POP.el("p-r-dmg")
        M.popFocus = r and try(function() return r:HasFocusedDescendants() end)
    end)
    key("Delete in the popup", "DELETE", 1.2)
    sstep("mk: popup y", function()
        local _, box = POP.slider()
        M.popY = { box = box, dot = popDot("p-r-dmg") }
    end)
    popClose("Meek Y")
    sstep("mk: popmark", function()
        local on = cardDot("meek")
        check(M.popDot150 == true and M.popY and M.popY.box == "" and M.popY.dot == false and on == false,
            "POPMARK Meek 150 (the popup's dot %s), Delete on its focused Damage row (focus %s): Default (box '%s'), its dot %s, the card's dot %s",
            tostring(M.popDot150), tostring(M.popFocus), tostring(M.popY and M.popY.box), tostring(M.popY and M.popY.dot), tostring(on))
    end)
    scrollTop() -- the grid sits at the top of Enemies' group
    click("the Leech tile", function() return otherW("leech") end)
    waitStep("Leech popup", function() return POP.isFor("leech") end, 5)
    typeInto("mk leech 50", "dmg.leech", "50")
    popClose("Leech 50")
    sstep("mk: tile dot", function()
        local on = cardDot("b-leech")
        check(on == true and badge("enemies") == "", "MARKTILE Leech 50%%: the Leech tile's dot %s (dots on: %s), Enemies tab dot '%s'", tostring(on), marked(), badge("enemies"))
    end)
    click("the Leech tile again", function() return otherW("leech") end)
    waitStep("Leech popup again", function() return POP.isFor("leech") end, 5)
    click("the popup's Damage dot", function() return prop(POP.el("p-r-dmg"), "MarkBtn") end)
    sstep("mk: popup dot click", function()
        local _, box = POP.slider()
        say("NOTE MARKPOPCLICK a click on the Leech popup's Damage dot: box '%s', the dot %s", tostring(box), tostring(popDot("p-r-dmg")))
    end)
    popClose("Leech reset")
    -- TABRESET: Enemy Damage 40 + Meek 150%, Shift+Delete, RESET TAB
    popOpen("Meek 150 again", "meek")
    typeInto("mk meek 150 again", "dmg.meek", "150")
    popClose("Meek 150 again")
    scrollTop()
    typeInto("mk ed 40 again", "enemyDamage", "40")
    sstep("mk: before the shot", function()
        M.shotState = ("row %s, cards %s, Enemies '%s'"):format(tostring(rowDot("enemyDamage")), marked(), badge("enemies"))
        say("MARKSHOT %s", M.shotState)
    end)
    shot("screen-marks")
    -- release-15-polish 19: with a custom value on Expedition, Crew and Enemies at once no tab carries a dot; the row and card dots do
    tabClick("marks: to expedition (all)", "expedition")
    tabIs("marks: expedition (all)", "expedition")
    typeInto("mk cold 50 (all)", "cold", "50")
    tabClick("marks: to crew (all)", "crew")
    tabIs("marks: crew (all)", "crew")
    typeInto("mk revives 3 (all)", "revives", "3")
    sstep("mk: all settle", function() return after(1.0), 3 end)
    shot("screen-marks-crew")
    sstep("mk: badges", function()
        check(M.badgeCard == true and rowDot("cold") and rowDot("revives") and rowDot("enemyDamage") and marked() == "meek"
            and badge("expedition") == "" and badge("crew") == "" and badge("enemies") == "" and badge("supplies") == "",
            "MARKBADGE custom Cold, Reinforcement Tokens, Enemy Damage (row dots %s %s %s, card dots '%s', card alone %s): tab dots Expedition '%s', Crew '%s', Enemies '%s', Supplies '%s'",
            tostring(rowDot("cold")), tostring(rowDot("revives")), tostring(rowDot("enemyDamage")), marked(), tostring(M.badgeCard),
            badge("expedition"), badge("crew"), badge("enemies"), badge("supplies"))
    end)
    TB.inView("Tokens' dot (all)", function() return rowW("revives") end)
    click("Tokens' dot (all)", function() return prop(rowW("revives"), "MarkBtn") end)
    tabClick("marks: to expedition (all back)", "expedition")
    tabIs("marks: expedition (all back)", "expedition")
    TB.inView("Cold's dot (all)", function() return rowW("cold") end)
    click("Cold's dot (all)", function() return prop(rowW("cold"), "MarkBtn") end)
    sstep("mk: all back", function()
        check(not rowDot("cold") and not rowDot("revives"), "MARKALLBACK a click on Cold's and on Reinforcement Tokens' dot: Default (dots %s %s)",
            tostring(rowDot("cold")), tostring(rowDot("revives")))
    end)
    tabClick("marks: back to enemies", "enemies")
    tabIs("marks: enemies (back)", "enemies")
    TB.inView("Enemy Damage (back)", function() return rowW("enemyDamage") end)
    focusBar("Enemy Damage", function() return sliderW("enemyDamage") end)
    key("Shift+Delete on enemies", "SHIFTDELETE", 1.5)
    sstep("mk: confirm", function()
        return function() return confirmW() ~= nil end, 8, "core's reset confirm over the screen"
    end)
    sstep("mk: confirm read", function()
        M.title, M.body = confirmText("#reset:title"), confirmText("#reset:body")
        say("CONFIRM %s / %s", tostring(M.title), tostring(M.body))
        return after(1.5), 5 -- the window shows before its first layout pass: RESET TAB needs a rectangle
    end)
    click("RESET TAB", function() return findIn(confirmW(), "#reset:ok") end)
    sstep("mk: tab reset", function()
        local _, box = sstate("enemyDamage")
        check(M.title and M.title:upper() == "RESET EVERY ENEMIES SETTING TO DEFAULT?" and M.body == "2 custom values in this tab go back to default."
            and confirmW() == nil and box == "" and not rowDot("enemyDamage") and marked() == "" and badge("enemies") == "",
            "TABRESET Shift+Delete on Enemies (Enemy Damage 40 + Meek 150%%): '%s' / '%s'; RESET TAB: Enemy Damage box '%s', its dot %s, card dots '%s', Enemies '%s'",
            tostring(M.title), tostring(M.body), tostring(box), tostring(rowDot("enemyDamage")), marked(), badge("enemies"))
    end)
    -- TABCOUNT, TABCANCEL, MARKY on Expedition (Enemy Damage 40 waits on Enemies)
    typeInto("mk ed 40 (count)", "enemyDamage", "40")
    tabClick("marks: to expedition", "expedition")
    tabIs("marks: expedition", "expedition", function() M.hExpedition = hintCount() end)
    typeInto("mk cold 50", "cold", "50")
    focusBar("Cold", function() return sliderW("cold") end)
    key("Shift+Delete on expedition", "SHIFTDELETE", 1.5)
    sstep("mk: count wait", function()
        return function() return confirmW() ~= nil end, 8, "core's reset confirm over the screen"
    end)
    sstep("mk: count", function()
        local body = confirmText("#reset:body")
        check(confirmW() ~= nil and body == "1 custom value in this tab goes back to default.",
            "TABCOUNT Cold 50 and Enemy Damage 40 (another tab's), Shift+Delete on Expedition: '%s'", tostring(body))
        return after(1.0), 4
    end)
    req("outside the confirm", function()
        local x, y = pointOf(screen(), 0.03, 0.97)
        if x then return string.format("click %d %d", x, y) end
    end, 1.2)
    sstep("mk: cancel", function()
        local _, box = sstate("cold")
        check(confirmW() == nil and box == "50" and rowDot("cold") and badge("expedition") == "",
            "TABCANCEL a click outside the confirm: closed (%s), Cold kept (box '%s', dot %s, Expedition '%s')",
            tostring(confirmW() == nil), tostring(box), tostring(rowDot("cold")), badge("expedition"))
    end)
    focusBar("Cold for Y", function() return sliderW("cold") end)
    sstep("mk: cold focus", function()
        local r = rowW("cold")
        M.coldFocus = r and try(function() return r:HasFocusedDescendants() end)
    end)
    key("Delete on Cold", "DELETE", 1.2)
    sstep("mk: y", function()
        local _, box = sstate("cold")
        check(box == "" and not rowDot("cold") and badge("expedition") == "",
            "MARKY Delete on Cold's focused slider (focus %s): Default (box '%s'), its dot %s, Expedition '%s'", tostring(M.coldFocus), tostring(box),
            tostring(rowDot("cold")), badge("expedition"))
    end)
    -- TABRESET0: Shift+Delete on Supplies (no keys of ours) and on Crew (nothing custom there) opens nothing; HINTTAB
    tabClick("marks: to supplies", "supplies")
    tabIs("marks: supplies", "supplies", function() M.hSupplies = hintCount() end)
    key("Shift+Delete on supplies", "SHIFTDELETE", 1.5)
    sstep("mk: x supplies", function() M.x0Supplies = confirmW() == nil end)
    tabClick("marks: to crew", "crew")
    tabIs("marks: crew", "crew", function() M.hCrew = hintCount() end)
    key("Shift+Delete on crew", "SHIFTDELETE", 1.5)
    sstep("mk: x crew", function()
        check(M.x0Supplies == true and confirmW() == nil, "TABRESET0 Shift+Delete on Supplies (%s) and on Crew with nothing custom (%s): no confirm",
            tostring(M.x0Supplies), tostring(confirmW() == nil))
    end)
    -- MARKPRESET: a preset saved with Cold 50, Cold back to Default, the preset selected
    tabClick("marks: to expedition (preset)", "expedition")
    tabIs("marks: expedition (preset)", "expedition")
    typeInto("mk cold 50 (preset)", "cold", "50")
    sstep("mk: save", function()
        X.drive("save " .. NAME, function(cs)
            local before = #X.presetNames(cs)
            local okN = pcall(function() cs.PresetName = NAME end)
            if not okN or str(cs.PresetName) ~= NAME then cs[X.H.TEXT](cs, FText(NAME)) end
            cs[X.H.SAVE](cs)
            if #X.presetNames(cs) ~= before + 1 then error("the game's preset count didn't grow") end
        end)
        return after(1), 3
    end)
    click("Cold's dot (preset)", function() return prop(rowW("cold"), "MarkBtn") end)
    sstep("mk: preset select", function()
        M.coldBefore = rowDot("cold")
        X.drive("select " .. NAME, function(cs)
            local pos
            for i, n in ipairs(X.presetNames(cs)) do if n == NAME then pos = i end end
            if not pos then error("no preset " .. NAME) end
            X.selectAt(cs, pos, NAME)
        end)
        return after(1), 3
    end)
    sstep("mk: preset check", function()
        local _, box = sstate("cold")
        check(M.coldBefore == false and box == "50" and rowDot("cold") and badge("expedition") == "",
            "MARKPRESET %s selected (Cold reset before: dot %s): Cold box '%s', its dot %s, Expedition '%s'", NAME, tostring(M.coldBefore),
            tostring(box), tostring(rowDot("cold")), badge("expedition"))
    end)
    sstep("mk: delete preset", function()
        X.drive("delete " .. NAME, function(cs) if not X.deletePreset(cs, NAME) then error("no preset " .. NAME) end end)
        return after(1), 3
    end)
    TB.inView("Cold's dot (cleanup)", function() return rowW("cold") end)
    click("Cold's dot (cleanup)", function() return prop(rowW("cold"), "MarkBtn") end)
    -- HINTTAB: CONFIRM WORLD SETTINGS (the game's own button: the panel closes), CONFIGURE again: the shown tab's hints
    click("CONFIRM (marks)", function() return prop(screen(), "Create_3") end)
    configure("marks reopen")
    sstep("mk: hints", function()
        local hRe = hintCount()
        check(M.hFirst == 4 and M.hEnemies == 4 and M.hExpedition == 4 and M.hSupplies == 4 and M.hCrew == 4 and hRe == 4,
            "HINTTAB items: the first tab (%s) %s, Enemies %s, Expedition %s, Supplies %s, Crew %s, %s again after CONFIGURE %s (want 4 each)",
            tostring(M.first), tostring(M.hFirst), tostring(M.hEnemies), tostring(M.hExpedition), tostring(M.hSupplies), tostring(M.hCrew),
            tostring(TB.cur()), tostring(hRe))
    end)
    -- Enemy Damage 40 is still set (on Enemies): back to Default
    tabClick("marks: to enemies (cleanup)", "enemies")
    tabIs("marks: enemies (cleanup)", "enemies")
    TB.inView("Enemy Damage's dot (cleanup)", function() return rowW("enemyDamage") end)
    click("Enemy Damage's dot (cleanup)", function() return prop(rowW("enemyDamage"), "MarkBtn") end)
    sstep("mk: left as found", function()
        local _, eb = sstate("enemyDamage")
        local _, cb = sstate("cold")
        check(eb == "" and cb == "" and marked() == "" and badge("enemies") == "" and badge("expedition") == "",
            "MARKLEFT every value Default again (Enemy Damage '%s', Cold '%s', card dots '%s', badges '%s' '%s')", tostring(eb), tostring(cb),
            marked(), badge("enemies"), badge("expedition"))
        Z.marksDone = true
    end)
end
