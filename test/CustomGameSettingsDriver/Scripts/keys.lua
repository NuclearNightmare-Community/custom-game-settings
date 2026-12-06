-- CustomGameSettingsDriver's part for UI design system story 38 (one keyboard map; scenario keys,
-- VM only, the main menu, no match), loaded by main.lua with loadfile. Returns a function that takes main.lua's helpers
-- and adds the steps, with real input read back from the widgets (KEY* lines, judged by check.ps1):
--   KEYTABS      E steps Expedition -> Crew, Q back (no text box typing; game update V8.3.3 story 32: the game's tabs)
--   KEYNOCONFIRM Shift+Delete on Expedition with nothing custom (nothing to reset): no confirm
--   KEYPRINT     the printable X, Y and R with Enemy Damage 40 focused: the value stays, no confirm opens
--   KEYDELETE    Delete on the focused Enemy Damage row: back to Default
--   KEYSHIFTDEL  Shift+Delete: core's reset confirm opens (the same as the pad's X); RESET TAB resets
--   KEYTYPING    Q and E typed into a slider's box step no tab
-- Everything is put back to Default.
return function(X)
    local say, check, sstep, after, req, click, shot = X.say, X.check, X.sstep, X.after, X.req, X.click, X.shot
    local screen, rootOf, prop, try, POP, TB = X.screen, X.rootOf, X.prop, X.try, X.POP, X.TB
    -- a core element (tag POP.TAG .. id) inside a core screen widget, as marks.lua finds the reset confirm's buttons
    -- (main.lua's findIn takes a widget root and a name, not a screen)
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
    local sstate, typeInto, tabIs, sliderW = X.sstate, X.typeInto, X.tabIs, X.sliderW
    local K = {}

    local function key(label, k, settle) req(label, function() return "key " .. k end, settle or 1.2) end
    local function focusBar(label, finder)
        sstep("keys: focus " .. label, function()
            local bar = prop(finder(), "Bar")
            if bar then pcall(function() bar:SetKeyboardFocus() end) end
            return after(0.6), 3
        end)
    end
    -- core's reset confirm over the screen (tag #screen:#reset), as marks.lua finds it.
    local function confirmW()
        for _, s in ipairs(FindAllOf(POP.SCREEN_S) or {}) do
            if X.valid(s) and try(function() return s:IsInViewport() end) and POP.ctag(s) == POP.TAG .. "#screen:#reset" then return s end
        end
        return nil
    end
    local function box(k) local _, b = sstate(k) return b end

    -- 1. E and Q with no text box typing
    key("E", "E", 0.8)
    tabIs("E: crew", "crew", function() K.e = TB.cur() end)
    key("Q", "Q", 0.8)
    tabIs("Q: expedition", "expedition", function() K.q = TB.cur() end)
    sstep("keys: tabs", function()
        check(K.e == "crew" and K.q == "expedition", "KEYTABS E stepped to %s and Q back to %s (no text box typing)", tostring(K.e), tostring(K.q))
    end)
    -- 2. Shift+Delete where nothing can reset (Expedition, nothing custom: core opens no confirm): no confirm
    key("Shift+Delete on expedition", "SHIFTDELETE", 1.5)
    sstep("keys: no confirm", function() check(confirmW() == nil, "KEYNOCONFIRM Shift+Delete on Expedition with nothing custom opened nothing") end)
    -- 3. Enemies: Enemy Damage 40, the printable X, Y, R do nothing, Delete resets
    X.tabClick("to enemies", "enemies")
    tabIs("click: enemies", "enemies")
    typeInto("keys ed 40", "enemyDamage", "40")
    focusBar("Enemy Damage", function() return sliderW("enemyDamage") end)
    key("X", "X", 1.2)
    key("Y", "Y", 1.2)
    key("R", "R", 1.2)
    sstep("keys: printable", function()
        check(box("enemyDamage") == "40" and confirmW() == nil and TB.cur() == "enemies",
            "KEYPRINT the printable X, Y and R did nothing: Enemy Damage box '%s', confirm %s, tab %s", tostring(box("enemyDamage")), tostring(confirmW() ~= nil), tostring(TB.cur()))
    end)
    shot("keys-hints-keyboard")
    key("Delete", "DELETE", 1.2)
    sstep("keys: delete", function()
        check(box("enemyDamage") == "", "KEYDELETE Delete on the focused Enemy Damage row: Default (box '%s')", tostring(box("enemyDamage")))
    end)
    -- 4. Shift+Delete opens the confirm; RESET TAB resets
    typeInto("keys ed 40 (tab)", "enemyDamage", "40")
    focusBar("Enemy Damage (tab)", function() return sliderW("enemyDamage") end)
    key("Shift+Delete", "SHIFTDELETE", 1.5)
    -- the first confirm of the run registers core's window hooks, so it can take a moment to show
    sstep("keys: confirm", function()
        return function() K.confirm = confirmW() ~= nil return K.confirm end, 8, "core's reset confirm over the screen"
    end)
    -- the window shows before its first layout pass: give it a moment so RESET TAB has a rectangle
    sstep("keys: confirm settle", function() return after(1.5), 5 end)
    click("RESET TAB", function() local c = confirmW() return c and findIn(c, "#reset:ok") end)
    sstep("keys: tab reset", function()
        check(K.confirm == true and confirmW() == nil and box("enemyDamage") == "",
            "KEYSHIFTDEL Shift+Delete opened core's reset confirm (%s); RESET TAB: Enemy Damage box '%s'", tostring(K.confirm), tostring(box("enemyDamage")))
    end)
    -- 5. Q and E typed into a slider's box step no tab
    click("Enemy Damage box (typing)", function() return prop(sliderW("enemyDamage"), "Box") end, 0.85, 0.5)
    key("Q in the box", "Q", 0.8)
    key("E in the box", "E", 0.8)
    sstep("keys: typing", function()
        local b = prop(sliderW("enemyDamage"), "Box")
        local focus = b and try(function() return b:HasKeyboardFocus() end)
        check(TB.cur() == "enemies", "KEYTYPING Q and E with the box typing (focus %s) stepped no tab (%s)", tostring(focus), tostring(TB.cur()))
    end)
    key("ENTER", "ENTER", 0.8)
    shot("keys-end")
end
