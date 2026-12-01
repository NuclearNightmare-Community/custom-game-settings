-- CustomGameSettingsDriver's part for story 23 (custom-value dots and reset on the create-world screen), loaded by
-- main.lua's screen scenario with loadfile (main.lua's screen block is near Lua's 200-locals limit). Returns a function
-- that takes main.lua's helpers and adds the steps. Real input only (clicks, keys Delete and Shift+Delete, typing), read back from the
-- widgets (a knob row's Dot, a grid item's dot box in core's marker overlay, a tab's Badge, core's #reset confirm):
--   MARKROW (Enemy Damage 40: its dot, ENEMIES •), MARKCLICK (a click on that dot: Default, no dot, no •), MARKCARD
--   (Meek 150% in its popup: Meek's card dot, ENEMIES •), POPMARK (Y on the popup's focused Damage row: Default, its
--   dot and the card's dot gone), MARKTILE (Leech 50%: the Leech tile's dot), MARKBADGE (the badges per tab: ENEMIES •
--   with a custom card only, SURVIVAL none, MATCH and WORLD never), shot screen-marks (ENEMIES with a row dot, a card dot
--   and ENEMIES •), TABRESET (X on ENEMIES with Enemy Damage 40 + Meek 150%: "2 CUSTOM VALUES ...", RESET TAB: both
--   Default), TABCOUNT (Cold 50 and Enemy Damage 40, X on SURVIVAL: the confirm says 1), TABCANCEL (a click outside:
--   closed, Cold kept), MARKY (Y on Cold's focused slider: Default, SURVIVAL • gone), TABRESET0 (X on MATCH and WORLD:
--   no confirm), HINTTAB (4 items on every tab, MATCH's 4 again after B BACK and CONFIGURE), MARKPRESET (a
--   preset saved with Cold 50, selected: Cold's dot and SURVIVAL •). Everything is put back to Default; the preset is
--   deleted.
return function(X)
    local say, check, sstep, after, request, req, click, shot = X.say, X.check, X.sstep, X.after, X.request, X.req, X.click, X.shot
    local screen, prop, try, str, POP, TB, Z = X.screen, X.prop, X.try, X.str, X.POP, X.TB, X.Z
    local sstate, typeInto, tabClick, tabIs, configure, pointOf = X.sstate, X.typeInto, X.tabClick, X.tabIs, X.configure, X.pointOf
    local rowW, otherW, sliderW = X.rowW, X.otherW, X.sliderW
    local BULLET = "\u{2022}"
    local NAME = X.PREFIX .. "M"
    local M = {}

    local function shown(w) local v = w and try(function() return w:GetVisibility() end) return v ~= nil and v ~= 1 and v ~= 2 end
    -- A knob row's dot (core 59's Dot image in WBP_<Core>Row).
    local function rowDot(key) return shown(prop(rowW(key), "Dot")) end
    -- A popup row's dot (p-r-dmg, p-r-kill).
    local function popDot(rid) return shown(prop(POP.el(rid), "Dot")) end
    -- A tab's badge text ("" when none shows).
    local function badge(id)
        local t = TB.tabW(id)
        local b = t and prop(t, "Badge")
        if not (b and shown(b)) then return "" end
        return str(try(function() return b:GetText() end)) or "?"
    end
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
    sstep("mk: hints on MATCH", function() M.hMatch = hintCount() M.bMatch0 = badge("MATCH") end)
    tabClick("marks: to ENEMIES", "ENEMIES")
    tabIs("marks: ENEMIES", "ENEMIES", function() M.hEnemies = hintCount() end)
    -- MARKROW, MARKCLICK
    typeInto("mk ed 40", "enemyDamage", "40")
    sstep("mk: row dot", function()
        local _, box = sstate("enemyDamage")
        check(box == "40" and rowDot("enemyDamage") and badge("ENEMIES") == BULLET and badge("SURVIVAL") == "",
            "MARKROW Enemy Damage 40 (box '%s'): its dot %s, ENEMIES badge '%s', SURVIVAL '%s'", tostring(box), tostring(rowDot("enemyDamage")),
            badge("ENEMIES"), badge("SURVIVAL"))
    end)
    click("Enemy Damage's dot", function() return prop(rowW("enemyDamage"), "MarkBtn") end)
    sstep("mk: dot click", function()
        local _, box, hint = sstate("enemyDamage")
        check(box == "" and hint == "25" and not rowDot("enemyDamage") and badge("ENEMIES") == "",
            "MARKCLICK a click on Enemy Damage's dot: Default (box '%s', hint %s), the dot %s, ENEMIES badge '%s'", tostring(box), tostring(hint),
            rowDot("enemyDamage") and "shown" or "gone", badge("ENEMIES"))
    end)
    -- MARKCARD, POPMARK (Meek), MARKTILE (Leech)
    popOpen("Meek 150", "meek")
    typeInto("mk meek 150", "dmg.meek", "150")
    sstep("mk: popup dot", function() M.popDot150 = popDot("p-r-dmg") end)
    popClose("Meek 150")
    sstep("mk: card dot", function()
        local on = cardDot("meek")
        check(on == true and badge("ENEMIES") == BULLET and marked() == "meek",
            "MARKCARD Meek 150%% in its popup: Meek's card dot %s (dots on: %s), ENEMIES badge '%s'", tostring(on), marked(), badge("ENEMIES"))
        M.badgeCard = badge("ENEMIES") == BULLET and badge("SURVIVAL") == "" and badge("MATCH") == "" and badge("WORLD") == ""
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
    click("the Leech tile", function() return otherW("leech") end)
    waitStep("Leech popup", function() return POP.isFor("leech") end, 5)
    typeInto("mk leech 50", "dmg.leech", "50")
    popClose("Leech 50")
    sstep("mk: tile dot", function()
        local on = cardDot("b-leech")
        check(on == true and badge("ENEMIES") == BULLET, "MARKTILE Leech 50%%: the Leech tile's dot %s (dots on: %s), ENEMIES badge '%s'", tostring(on), marked(), badge("ENEMIES"))
    end)
    click("the Leech tile again", function() return otherW("leech") end)
    waitStep("Leech popup again", function() return POP.isFor("leech") end, 5)
    click("the popup's Damage dot", function() return prop(POP.el("p-r-dmg"), "MarkBtn") end)
    sstep("mk: popup dot click", function()
        local _, box = POP.slider()
        say("NOTE MARKPOPCLICK a click on the Leech popup's Damage dot: box '%s', the dot %s", tostring(box), tostring(popDot("p-r-dmg")))
    end)
    popClose("Leech reset")
    -- TABRESET: Enemy Damage 40 + Meek 150%, X, RESET TAB
    popOpen("Meek 150 again", "meek")
    typeInto("mk meek 150 again", "dmg.meek", "150")
    popClose("Meek 150 again")
    scrollTop()
    typeInto("mk ed 40 again", "enemyDamage", "40")
    sstep("mk: before the shot", function()
        M.shotState = ("row %s, cards %s, ENEMIES '%s'"):format(tostring(rowDot("enemyDamage")), marked(), badge("ENEMIES"))
        say("MARKSHOT %s", M.shotState)
    end)
    shot("screen-marks")
    sstep("mk: badges", function()
        check(M.badgeCard == true and badge("ENEMIES") == BULLET and badge("SURVIVAL") == "" and badge("MATCH") == "" and badge("WORLD") == "",
            "MARKBADGE ENEMIES '%s' with a custom card alone (%s) and now; SURVIVAL '%s', MATCH '%s', WORLD '%s'",
            badge("ENEMIES"), tostring(M.badgeCard), badge("SURVIVAL"), badge("MATCH"), badge("WORLD"))
    end)
    focusBar("Enemy Damage", function() return sliderW("enemyDamage") end)
    key("Shift+Delete on ENEMIES", "SHIFT+DELETE", 1.5)
    sstep("mk: confirm", function()
        M.title, M.body = confirmText("#reset:title"), confirmText("#reset:body")
        say("CONFIRM %s / %s", tostring(M.title), tostring(M.body))
    end)
    click("RESET TAB", function() return findIn(confirmW(), "#reset:ok") end)
    sstep("mk: tab reset", function()
        local _, box = sstate("enemyDamage")
        check(M.title == "RESET EVERY ENEMIES SETTING TO DEFAULT?" and M.body == "2 custom values in this tab go back to default."
            and confirmW() == nil and box == "" and not rowDot("enemyDamage") and marked() == "" and badge("ENEMIES") == "",
            "TABRESET Shift+Delete on ENEMIES (Enemy Damage 40 + Meek 150%%): '%s' / '%s'; RESET TAB: Enemy Damage box '%s', its dot %s, card dots '%s', ENEMIES '%s'",
            tostring(M.title), tostring(M.body), tostring(box), tostring(rowDot("enemyDamage")), marked(), badge("ENEMIES"))
    end)
    -- TABCOUNT, TABCANCEL, MARKY on SURVIVAL (Enemy Damage 40 waits in core's stash)
    typeInto("mk ed 40 (count)", "enemyDamage", "40")
    tabClick("marks: to SURVIVAL", "SURVIVAL")
    tabIs("marks: SURVIVAL", "SURVIVAL", function() M.hSurvival = hintCount() end)
    typeInto("mk cold 50", "cold", "50")
    focusBar("Cold", function() return sliderW("cold") end)
    key("Shift+Delete on SURVIVAL", "SHIFT+DELETE", 1.5)
    sstep("mk: count", function()
        local body = confirmText("#reset:body")
        check(confirmW() ~= nil and body == "1 custom value in this tab goes back to default.",
            "TABCOUNT Cold 50 and Enemy Damage 40 (another tab's), Shift+Delete on SURVIVAL: '%s'", tostring(body))
    end)
    req("outside the confirm", function()
        local x, y = pointOf(screen(), 0.03, 0.97)
        if x then return string.format("click %d %d", x, y) end
    end, 1.2)
    sstep("mk: cancel", function()
        local _, box = sstate("cold")
        check(confirmW() == nil and box == "50" and rowDot("cold") and badge("SURVIVAL") == BULLET,
            "TABCANCEL a click outside the confirm: closed (%s), Cold kept (box '%s', dot %s, SURVIVAL '%s')",
            tostring(confirmW() == nil), tostring(box), tostring(rowDot("cold")), badge("SURVIVAL"))
    end)
    focusBar("Cold for Y", function() return sliderW("cold") end)
    sstep("mk: cold focus", function()
        local r = rowW("cold")
        M.coldFocus = r and try(function() return r:HasFocusedDescendants() end)
    end)
    key("Delete on Cold", "DELETE", 1.2)
    sstep("mk: y", function()
        local _, box = sstate("cold")
        check(box == "" and not rowDot("cold") and badge("SURVIVAL") == "",
            "MARKY Delete on Cold's focused slider (focus %s): Default (box '%s'), its dot %s, SURVIVAL '%s'", tostring(M.coldFocus), tostring(box),
            tostring(rowDot("cold")), badge("SURVIVAL"))
    end)
    -- TABRESET0: X on WORLD and MATCH opens nothing; HINTTAB
    tabClick("marks: to WORLD", "WORLD")
    tabIs("marks: WORLD", "WORLD", function() M.hWorld = hintCount() end)
    key("Shift+Delete on WORLD", "SHIFT+DELETE", 1.5)
    sstep("mk: x world", function() M.x0World = confirmW() == nil end)
    tabClick("marks: to MATCH", "MATCH")
    tabIs("marks: MATCH", "MATCH")
    key("Shift+Delete on MATCH", "SHIFT+DELETE", 1.5)
    sstep("mk: x match", function()
        check(M.x0World == true and confirmW() == nil, "TABRESET0 Shift+Delete on WORLD (%s) and on MATCH (%s): no confirm", tostring(M.x0World), tostring(confirmW() == nil))
    end)
    -- MARKPRESET: a preset saved with Cold 50, Cold back to Default, the preset selected
    tabClick("marks: to SURVIVAL (preset)", "SURVIVAL")
    tabIs("marks: SURVIVAL (preset)", "SURVIVAL")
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
        check(M.coldBefore == false and box == "50" and rowDot("cold") and badge("SURVIVAL") == BULLET,
            "MARKPRESET %s selected (Cold reset before: dot %s): Cold box '%s', its dot %s, SURVIVAL '%s'", NAME, tostring(M.coldBefore),
            tostring(box), tostring(rowDot("cold")), badge("SURVIVAL"))
    end)
    sstep("mk: delete preset", function()
        X.drive("delete " .. NAME, function(cs) if not X.deletePreset(cs, NAME) then error("no preset " .. NAME) end end)
        return after(1), 3
    end)
    click("Cold's dot (cleanup)", function() return prop(rowW("cold"), "MarkBtn") end)
    -- HINTTAB: CONFIRM WORLD SETTINGS (the game's own button: the panel closes), CONFIGURE again: MATCH's hints
    click("CONFIRM (marks)", function() return prop(screen(), "Create_3") end)
    configure("marks reopen")
    sstep("mk: hints", function()
        local hRe = hintCount()
        check(M.hMatch == 4 and M.hEnemies == 4 and M.hSurvival == 4 and M.hWorld == 4 and hRe == 4,
            "HINTTAB items: MATCH %s, ENEMIES %s, SURVIVAL %s, WORLD %s, MATCH again after CONFIGURE %s (want 4 each)",
            tostring(M.hMatch), tostring(M.hEnemies), tostring(M.hSurvival), tostring(M.hWorld), tostring(hRe))
    end)
    -- Enemy Damage 40 is still set (on ENEMIES): back to Default
    tabClick("marks: to ENEMIES (cleanup)", "ENEMIES")
    tabIs("marks: ENEMIES (cleanup)", "ENEMIES")
    click("Enemy Damage's dot (cleanup)", function() return prop(rowW("enemyDamage"), "MarkBtn") end)
    sstep("mk: left as found", function()
        local _, eb = sstate("enemyDamage")
        local _, cb = sstate("cold")
        check(eb == "" and cb == "" and marked() == "" and badge("ENEMIES") == "" and badge("SURVIVAL") == "",
            "MARKLEFT every value Default again (Enemy Damage '%s', Cold '%s', card dots '%s', badges '%s' '%s')", tostring(eb), tostring(cb),
            marked(), badge("ENEMIES"), badge("SURVIVAL"))
        Z.marksDone = true
    end)
end
