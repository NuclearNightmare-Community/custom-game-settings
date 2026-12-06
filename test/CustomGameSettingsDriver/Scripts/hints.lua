-- CustomGameSettingsDriver's part for UI design system story 39 (clickable hints that show the keyboard keys; scenario
-- hints, VM only, the main menu, no match), loaded by main.lua with loadfile. Returns a function that takes main.lua's
-- helpers and adds the steps, with real clicks and input read back from the widgets (HINT* lines, judged by check.ps1):
--   HINTSUPPLIES  Supplies (nothing to reset) with the keyboard current: [Del] RESET ROW and [Shift+Del] RESET TAB, both greyed
--   HINTGREYCLICK a click on the greyed RESET TAB opens nothing; the item stays
--   HINTENEMIES   Enemies: both items are buttons, the chips unchanged
--   HINTCLICKROW  a click on RESET ROW resets the Enemy Damage row that last held focus
--   HINTCLICKTAB  a click on RESET TAB opens core's confirm; RESET TAB resets the tab
--   HINTPAD       the pad current (the driver's device request): no chips, the same two items
--   HINTREGREY    Supplies again: both greyed again, still shown
--   HINTPOPKB     the enemy popup's bar reads [Del] RESET ROW
--   HINTPOPCLICK  a click on the popup's RESET ROW resets its focused Damage row
-- Screenshots: hints-supplies-kb, hints-enemies-kb, hints-enemies-pad, hints-popup-kb, hints-popup-pad.
return function(X)
    local say, check, sstep, after, req, click, shot = X.say, X.check, X.sstep, X.after, X.req, X.click, X.shot
    local prop, try, POP, TB = X.prop, X.try, X.POP, X.TB
    local sstate, typeInto, tabClick, tabIs, sliderW = X.sstate, X.typeInto, X.tabClick, X.tabIs, X.sliderW
    local MOD, HTI = "CustomGameSettings", 3
    local H = {}
    local devSeq = 0

    local function device(dev)
        sstep("hints: device " .. dev, function()
            devSeq = devSeq + 1
            local val = string.format("%d %s %s", devSeq, dev, MOD)
            say("DEVICEREQ %s", val)
            ModRef:SetSharedVariable("nucleus.ui.devicetest", val)
            return after(1.5), 6
        end)
    end
    local function lab(w) local l = prop(w, "Label") return l and try(function() return l:GetText():ToString() end) end
    local function vis(w) return w and try(function() return w:GetVisibility() end) end
    -- The bar's item whose label holds text (item i, slot 1 or 2), and all the labels as one line.
    local function hintOf(text)
        for i = 1, 6 do
            for slot = 1, 2 do
                local w = TB.hintW(i .. ":" .. slot)
                local l = w and lab(w)
                if l and l ~= "" and l:find(text, 1, true) then return w, l end
            end
        end
        return nil
    end
    local function labels()
        local t = {}
        for i = 1, 6 do
            for slot = 1, 2 do
                local w = TB.hintW(i .. ":" .. slot)
                local l = w and lab(w)
                if l and l ~= "" then t[#t + 1] = l end
            end
        end
        return table.concat(t, "|")
    end
    local function key(label, k, settle) req(label, function() return "key " .. k end, settle or 1.2) end
    local function focusBar(label, finder)
        sstep("hints: focus " .. label, function()
            local bar = prop(finder(), "Bar")
            if bar then pcall(function() bar:SetKeyboardFocus() end) end
            return after(0.6), 3
        end)
    end
    local function confirmW()
        for _, s in ipairs(FindAllOf(POP.SCREEN_S) or {}) do
            if X.valid(s) and try(function() return s:IsInViewport() end) and POP.ctag(s) == POP.TAG .. "#screen:#reset" then return s end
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
            local hb = n == 0 and prop(w, "HBox") or nil
            if hb then stack[#stack + 1] = hb end
        end
        return nil
    end
    local function box(k) local _, b = sstate(k) return b end

    device("none")
    -- 1. Supplies (game update V8.3.3 story 32: the one game tab with nothing to reset): the chips, both reset items greyed
    tabClick("hints: to supplies", "supplies")
    tabIs("hints: supplies", "supplies")
    sstep("hints: supplies bar", function()
        local row, lr = hintOf("RESET ROW")
        local tab, lt = hintOf("RESET TAB")
        say("HINTBAR supplies %s", labels())
        check(row and tab and lr == "[Del] RESET ROW" and lt == "[Shift+Del] RESET TAB" and vis(row) == HTI and vis(tab) == HTI,
            "HINTSUPPLIES Supplies shows [Del] RESET ROW and [Shift+Del] RESET TAB, both greyed (%s; vis %s, %s)", labels(), tostring(vis(row)), tostring(vis(tab)))
    end)
    shot("hints-supplies-kb")
    click("the greyed RESET TAB hint", function() return (hintOf("RESET TAB")) end)
    sstep("hints: greyed click", function()
        check(confirmW() == nil and hintOf("RESET TAB") ~= nil, "HINTGREYCLICK a click on the greyed RESET TAB opened nothing, the item stays")
    end)
    -- 2. Enemies: both are buttons; a click on RESET ROW resets the focused Enemy Damage row
    tabClick("hints: to enemies", "enemies")
    tabIs("hints: enemies", "enemies")
    typeInto("hints ed 40", "enemyDamage", "40")
    focusBar("Enemy Damage", function() return sliderW("enemyDamage") end)
    sstep("hints: enemies bar", function()
        local row, lr = hintOf("RESET ROW")
        local tab, lt = hintOf("RESET TAB")
        check(row and tab and lr == "[Del] RESET ROW" and lt == "[Shift+Del] RESET TAB" and vis(row) ~= HTI and vis(tab) ~= HTI,
            "HINTENEMIES Enemies: both items are buttons with the chips (%s; vis %s, %s)", labels(), tostring(vis(row)), tostring(vis(tab)))
    end)
    shot("hints-enemies-kb")
    click("the RESET ROW hint", function() return (hintOf("RESET ROW")) end)
    sstep("hints: reset row", function() return after(1.0), 3 end)
    sstep("hints: row reset", function()
        check(box("enemyDamage") == "", "HINTCLICKROW a click on RESET ROW: Enemy Damage back to Default (box '%s')", tostring(box("enemyDamage")))
    end)
    -- 3. RESET TAB opens core's confirm; its RESET TAB resets the tab
    typeInto("hints ed 40 (tab)", "enemyDamage", "40")
    click("the RESET TAB hint", function() return (hintOf("RESET TAB")) end)
    sstep("hints: confirm", function()
        return function() H.confirm = confirmW() ~= nil return H.confirm end, 8, "core's reset confirm over the screen"
    end)
    sstep("hints: confirm settle", function() return after(1.5), 5 end)
    click("RESET TAB (the confirm)", function() local c = confirmW() return c and findIn(c, "#reset:ok") end)
    sstep("hints: tab reset", function()
        check(H.confirm == true and confirmW() == nil and box("enemyDamage") == "",
            "HINTCLICKTAB a click on RESET TAB opened core's confirm (%s); its RESET TAB: Enemy Damage box '%s'", tostring(H.confirm), tostring(box("enemyDamage")))
    end)
    -- 4. the pad current: no chips, the same two items
    typeInto("hints ed 40 (pad)", "enemyDamage", "40")
    device("gamepad")
    sstep("hints: pad bar", function()
        local l = labels()
        say("HINTBAR pad %s", l)
        check(hintOf("RESET ROW") ~= nil and hintOf("RESET TAB") ~= nil and not l:find("[", 1, true),
            "HINTPAD the pad current: RESET ROW and RESET TAB without chips (%s)", l)
    end)
    shot("hints-enemies-pad")
    device("none")
    focusBar("Enemy Damage (back)", function() return sliderW("enemyDamage") end)
    key("Delete", "DELETE", 1.2)
    -- 5. Supplies again: both greyed again, still there
    tabClick("hints: to supplies again", "supplies")
    tabIs("hints: supplies again", "supplies")
    sstep("hints: supplies again bar", function()
        local row, tab = hintOf("RESET ROW"), hintOf("RESET TAB")
        check(row and tab and vis(row) == HTI and vis(tab) == HTI, "HINTREGREY Supplies again: both reset items greyed and still shown (vis %s, %s)", tostring(vis(row)), tostring(vis(tab)))
    end)
    tabClick("hints: to enemies again", "enemies")
    tabIs("hints: enemies again", "enemies")
    -- 6. the enemy popup: [Del] RESET ROW, a click resets the focused Damage row
    sstep("hints: open Meek", function()
        pcall(POP.luaClick, "meek")
        return function() return POP.isFor("meek") end, 5, "the popup for meek"
    end)
    typeInto("hints meek 150", "dmg.meek", "150")
    focusBar("the popup's Damage", function() return POP.get("p-dmg") end)
    sstep("hints: popup bar", function()
        local w = POP.find("#hint:p-hints:1:1")
        local l = w and lab(w)
        check(l == "[Del] RESET ROW" and vis(w) ~= HTI, "HINTPOPKB the popup's bar reads '%s' (a button)", tostring(l))
    end)
    shot("hints-popup-kb")
    click("the popup's RESET ROW hint", function() return POP.find("#hint:p-hints:1:1") end)
    sstep("hints: popup reset", function() return after(1.0), 3 end)
    sstep("hints: popup reset read", function()
        local _, b = POP.slider()
        check(b == "", "HINTPOPCLICK a click on the popup's RESET ROW: Damage back to Default (box '%s')", tostring(b))
    end)
    device("gamepad")
    sstep("hints: popup pad", function()
        local w = POP.find("#hint:p-hints:1:1")
        local l = w and lab(w)
        check(l == "RESET ROW", "HINTPOPPAD the pad current: the popup's item reads '%s' (no chip)", tostring(l))
    end)
    shot("hints-popup-pad")
    device("none")
    click("BACK (the popup)", function() return POP.backW() end)
    sstep("hints: popup closed", function() return function() return not POP.isOpen() end, 5, "the popup closed" end)
    shot("hints-end")
end
