-- CustomGameSettingsDriver's part for UI design system story 32 (one keyboard map and clickable hints; scenario keys,
-- VM only, the main menu, no match), loaded by main.lua with loadfile. Returns a function that takes main.lua's helpers
-- and adds the steps, with real input read back from the widgets (KEY* lines, judged by check.ps1):
--   KEYTABS      E steps MATCH -> ENEMIES, Q back (no text box typing)
--   KEYNOCONFIRM Shift+Delete on MATCH (nothing to reset there): no confirm
--   KEYPRINT     the printable X, Y and R with Enemy Damage 40 focused: the value stays, no confirm opens
--   KEYDELETE    Delete on the focused Enemy Damage row: back to Default
--   KEYSHIFTDEL  Shift+Delete: core's reset confirm opens (the same as the pad's X); RESET TAB resets
--   KEYHINT      the hint bar's RESET ROW is a button: a click resets the focused row; with nothing to reset the item stays
--                (never hidden) and a click does nothing
--   KEYTYPING    Q and E typed into a slider's box step no tab
-- Everything is put back to Default.
return function(X)
    local say, check, sstep, after, req, click, shot = X.say, X.check, X.sstep, X.after, X.req, X.click, X.shot
    local screen, rootOf, findIn, prop, try, POP, TB = X.screen, X.rootOf, X.findIn, X.prop, X.try, X.POP, X.TB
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
    local function hintW(i) local s = screen() return s and rootOf(s) and findIn(rootOf(s), "#hint:hints:" .. i .. ":1") end

    -- 1. E and Q with no text box typing
    key("E", "E", 0.8)
    tabIs("E: ENEMIES", "ENEMIES", function() K.e = TB.cur() end)
    key("Q", "Q", 0.8)
    tabIs("Q: MATCH", "MATCH", function() K.q = TB.cur() end)
    sstep("keys: tabs", function()
        check(K.e == "ENEMIES" and K.q == "MATCH", "KEYTABS E stepped to %s and Q back to %s (no text box typing)", tostring(K.e), tostring(K.q))
    end)
    -- 2. Shift+Delete where nothing can reset (MATCH has no reset rows): no confirm
    key("Shift+Delete on MATCH", "SHIFTDELETE", 1.5)
    sstep("keys: no confirm", function() check(confirmW() == nil, "KEYNOCONFIRM Shift+Delete on MATCH opened nothing") end)
    -- 3. ENEMIES: Enemy Damage 40, the printable X, Y, R do nothing, Delete resets
    key("E (to ENEMIES)", "E", 0.8)
    tabIs("E: ENEMIES (2)", "ENEMIES")
    typeInto("keys ed 40", "enemyDamage", "40")
    focusBar("Enemy Damage", function() return sliderW("enemyDamage") end)
    key("X", "X", 1.2)
    key("Y", "Y", 1.2)
    key("R", "R", 1.2)
    sstep("keys: printable", function()
        check(box("enemyDamage") == "40" and confirmW() == nil and TB.cur() == "ENEMIES",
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
    click("RESET TAB", function() local c = confirmW() return c and findIn(c, "#reset:ok") end)
    sstep("keys: tab reset", function()
        check(K.confirm == true and confirmW() == nil and box("enemyDamage") == "",
            "KEYSHIFTDEL Shift+Delete opened core's reset confirm (%s); RESET TAB: Enemy Damage box '%s'", tostring(K.confirm), tostring(box("enemyDamage")))
    end)
    -- 5. Hints: RESET ROW is a button. With a value set and its row focused, a click resets; with nothing it does nothing
    typeInto("keys ed 40 (hint)", "enemyDamage", "40")
    focusBar("Enemy Damage (hint)", function() return sliderW("enemyDamage") end)
    click("the hint RESET ROW", function() return hintW(2) end)
    sstep("keys: hint click", function()
        K.after = box("enemyDamage")
        K.hints = 0
        for i = 1, 6 do if hintW(i) then K.hints = K.hints + 1 end end
    end)
    click("the hint RESET ROW (greyed)", function() return hintW(2) end)
    sstep("keys: hint greyed", function()
        check(K.after == "" and box("enemyDamage") == "" and K.hints >= 4 and confirmW() == nil,
            "KEYHINT a click on the RESET ROW hint reset the focused row (box '%s'); with nothing to reset the item stays (%d hints) and a click does nothing (box '%s')",
            tostring(K.after), K.hints, tostring(box("enemyDamage")))
    end)
    -- 6. Q and E typed into a slider's box step no tab
    click("Enemy Damage box (typing)", function() return prop(sliderW("enemyDamage"), "Box") end, 0.85, 0.5)
    key("Q in the box", "Q", 0.8)
    key("E in the box", "E", 0.8)
    sstep("keys: typing", function()
        local b = prop(sliderW("enemyDamage"), "Box")
        local focus = b and try(function() return b:HasKeyboardFocus() end)
        check(TB.cur() == "ENEMIES", "KEYTYPING Q and E with the box typing (focus %s) stepped no tab (%s)", tostring(focus), tostring(TB.cur()))
    end)
    key("ENTER", "ENTER", 0.8)
    shot("keys-end")
end
