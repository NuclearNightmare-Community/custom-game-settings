-- Story 21's spike (spec-difficulty-v1 story 21, scenario tabspike; VM only, 1280x720, the main menu, no match). Loaded
-- by main.lua with loadfile; returns a function that adds the steps, given the screen scenario's helpers (X). It answered
-- the story's five questions against core's own tabs (CustomGameSettings 0.3.0 on core's ui.game.tabs, its stash box);
-- game update V8.3.3 story 32 re-baselined it on the game's own World Settings tabs (Expedition, Crew, Enemies, Supplies:
-- UNNWorldSettingsBar, each tab's rows in its own group, ours placed there by core's worldTabs), so the same questions now
-- ask about the game's bar. It logs one "SPIKE S<n> answer=<true|false> ..." line per question (check.ps1 -Scenario tabspike
-- requires the five lines and END):
--   S1  the game's own rows and ours, each in its tab's group, still work and show the game's own state across tab switches:
--       a real click on the Difficulty picker, Nightmare set on another tab and back, Disable Playable Enemy (CheckBox_4's
--       handler), save / update / delete on other tabs, CONFIRM and CONFIGURE, a forced garbage collection, Back and ten
--       opens (each switching through every tab by real E presses).
--   S2  the enemy cards in core's grid (story 22: re-parented by core into two rows in ENEMYSLOTBOX) still take a real
--       click (the popup opens: CustomGameSettings' takeover), the tooltip call, keyboard focus and a hover.
--   S3  each tab's rows and the bar, measured at 720p (desktop pixels from core's ModActor helpers) against
--       ScrollBox_54's height.
--   S4  core's native key counts (<Core>_TabKeysCount, armed by core) see real Q and E with the screen focused and the
--       tabs follow; a click in the preset-name EditableText gives it keyboard focus (HasKeyboardFocus, as core's typing
--       rule reads it), Q is typed there and no tab switches; what Escape does on the screen (CONFIGURE open, then
--       closed; the Back handler hooked).
--   S5  how soon a 33 ms game-thread poll sees Slate keyboard focus move (SetKeyboardFocus on CONFIRM).
-- Every game state the spike changes is put back (Difficulty Normal, Disable Playable Enemy as found, DT21-* presets
-- deleted). Never keeps a UObject between steps: paths only.
return function(X)
    local say, check, sstep, after, request = X.say, X.check, X.sstep, X.after, X.request
    local req, click, shot, screen, vbOf, rootOf, findIn = X.req, X.click, X.shot, X.screen, X.vbOf, X.rootOf, X.findIn
    local prop, try, str, nameOf, pathOf, valid = X.prop, X.try, X.str, X.nameOf, X.pathOf, X.valid
    local absR, pointOf, presetNames, selectAt, deletePreset, drive = X.absR, X.pointOf, X.presetNames, X.selectAt, X.deletePreset, X.drive
    local configure, liveOf, num, POP, hook, listOf, sstate = X.configure, X.liveOf, X.num, X.POP, X.hook, X.listOf, X.sstate
    local CS_CLASS, MENU_SHORT, START, CORE = X.CS_CLASS, X.MENU_SHORT, X.START, X.CORE
    local TB, H = X.TB, X.H
    local H_PLAYABLE = "BndEvt__CreateServer_CheckBox_4_K2Node_ComponentBoundEvent_7_OnCheckBoxComponentStateChanged__DelegateSignature"
    local H_UPDATE = "BndEvt__CreateServer_Create_2_K2Node_ComponentBoundEvent_34_OnButtonClickedEvent__DelegateSignature"
    local PREFIX, OPENS = "DT21-", 10
    local ORDER = TB.TABS -- expedition, crew, enemies, supplies
    local NEXT = {}
    for i, t in ipairs(ORDER) do NEXT[t] = ORDER[i % #ORDER + 1] end
    local FIRST = ORDER[1]
    local COUNT_FN = CORE .. "_TabKeysCount"
    local SP = { s1 = { checks = 0, fails = 0 }, gcLost = 0, opens = 0, switches = 0 }

    local function s1(cond, fmt, ...)
        SP.s1.checks = SP.s1.checks + 1
        if not cond then SP.s1.fails = SP.s1.fails + 1 end
        return check(cond, "SP1 " .. fmt, ...)
    end
    local function cs() return screen() end
    -- Every name in the box or a group (game rows by widget name, ours by id): name -> widget.
    local function everywhere()
        local t = {}
        local boxes = { vbOf() or false }
        for _, g in pairs(TB.groups()) do boxes[#boxes + 1] = g end
        for _, box in ipairs(boxes) do
            if box then for _, e in ipairs(listOf(box)) do t[e.name] = e.w end end
        end
        return t
    end
    local function allNames()
        local t = {}
        for _, n in ipairs(TB.GAME_ROWS) do t[#t + 1] = n end
        for _, tab in ipairs(ORDER) do for n in TB.OURS[tab]:gmatch("[^,]+") do t[#t + 1] = n end end
        return t
    end
    local function vis(name) local w = everywhere()[name] return w and try(function() return w:GetVisibility() end) end
    local function diffShown() local s = cs() return s and str(try(function() return s.MultipleSelectBox_6.SelectedOption end)), s and num(try(function() return s.Diffculty end)) end
    local function counts()
        local fn = _G[COUNT_FN]
        if type(fn) ~= "function" then return nil end
        local p, n, armed = fn()
        return tonumber(p) or 0, tonumber(n) or 0, armed
    end
    -- Waits until tab is shown (nil: whatever the game shows), then checks the game's bar and the tab's rows of ours in its
    -- group; the scroll is logged (the game's bar decides it; story 21's core bar scrolled to the top).
    local function expect(tab, label)
        sstep("spike: on " .. tostring(tab) .. " (" .. label .. ")", function()
            local t0 = os.clock()
            return function()
                if tab and TB.cur() ~= tab and os.clock() - t0 < 3 then return false end
                local cur = TB.cur()
                local got = TB.ours(cur)
                SP.switches = SP.switches + 1
                s1(cur ~= nil and (tab == nil or cur == tab) and TB.bar() ~= nil and got == TB.OURS[cur],
                    "%s (%s): %s shown, the game's bar, the group's rows of ours [%s], the scroll %s", tostring(tab), label, tostring(cur), got, tostring(TB.scroll()))
                return true
            end, 6, "spike: " .. tostring(tab) .. " (" .. label .. ")"
        end)
    end
    local function to(tab, label)
        click("tab " .. tab .. " (" .. label .. ")", function() return TB.tabW(tab) end)
        expect(tab, label)
        TB.top(tab .. " (" .. label .. ")") -- the game's rows start at the top (the picker, the cards)
    end
    local function key(k, tab, label)
        req("key " .. k .. " (" .. label .. ")", function() return "key " .. k end, 0.8)
        expect(tab, label)
    end
    local function setDiff(label, want)
        sstep("spike: difficulty " .. want .. " (" .. label .. ")", function()
            drive("Difficulty " .. want .. " (handler) " .. label, function(s)
                local msb = s.MultipleSelectBox_6
                local idx
                local items = msb.Items
                for i = 1, math.min(items:GetArrayNum(), 16) do if str(items[i]) == want then idx = i - 1 end end
                if not idx then error("no " .. want .. " option") end
                msb:SetSelectedOption(idx)
                s[H.DIFF](s, want, idx)
            end)
            return after(0.6), 3
        end)
    end
    local function openScreen(n)
        click("START GAME spike " .. n, function() return prop(liveOf(MENU_SHORT), START) end)
        sstep("spike: bar and rows " .. n, function()
            return function()
                if not TB.bar() then return false end
                local k = 0
                for nm in pairs(everywhere()) do if nm:sub(1, 2) == "r-" then k = k + 1 end end
                return k >= 7
            end, 12, "spike open " .. n .. ": the game's bar and CustomGameSettings' 7 rows"
        end)
        sstep("spike: settle " .. n, function() return after(1.2), 4 end)
        sstep("spike: open " .. n, function() SP.opens = SP.opens + 1 end)
    end
    local function closeScreen(label)
        click("CONFIRM spike " .. label, function() return prop(cs(), "Create_3") end)
        click("Back spike " .. label, function() return prop(cs(), "Back") end)
        sstep("spike: closed " .. label, function() return function() return cs() == nil end, 10, "spike screen closed " .. label end)
    end
    local function gridOk(label)
        sstep("spike: every row in its group (" .. label .. ")", function()
            local here, lost = everywhere(), {}
            for _, n in ipairs(allNames()) do if not valid(here[n]) then lost[#lost + 1] = n end end
            SP.gcLost = SP.gcLost + #lost
            s1(#lost == 0, "%s: every game row and every row of ours in a group of the game's bar, lost %d (%s)", label, #lost, table.concat(lost, ","))
        end)
    end

    -- ------------------------------------------------------------ open 1: CONFIGURE opens on the first tab
    openScreen(1)
    configure("spike 1")
    expect(FIRST, "opened")
    shot("spike-expedition")

    -- ------------------------------------------------------------ S3: each tab measured (real clicks)
    local S3 = {}
    for _, t in ipairs(ORDER) do
        if t ~= FIRST then to(t, "S3") end
        sstep("spike: S3 " .. t, function()
            local s = cs()
            local sb = s and rootOf(s) and findIn(rootOf(s), "ScrollBox_54")
            local rb = sb and absR(sb)
            S3.box = rb and (rb.b - rb.t) or 0
            S3.scale = try(function() return StaticFindObject("/Script/UMG.Default__WidgetLayoutLibrary"):GetViewportScale(s) end) or 0
            local br = TB.bar() and absR(TB.bar())
            S3.bar = br and (br.b - br.t) or 0
            local sum = 0
            local g = TB.group(t)
            for _, e in ipairs(g and listOf(g) or {}) do
                local r = TB.drawn(e.w) and absR(e.w)
                sum = sum + (r and (r.b - r.t) or 0)
            end
            S3[t] = { sum = sum }
        end)
    end
    sstep("spike: S3", function()
        local parts, all = {}, true
        for _, t in ipairs(ORDER) do
            local fits = S3[t] and S3[t].sum > 0 and S3[t].sum <= S3.box + 1
            if t ~= "enemies" and not fits then all = false end
            parts[#parts + 1] = string.format("%s=%.0f(%s)", t, S3[t] and S3[t].sum or -1, fits and "fits" or "scrolls")
        end
        say("SPIKE S3 answer=%s viewport-scale=%.3f box=%.0f bar=%.0f (the game's, outside the box) %s",
            tostring(all), S3.scale, S3.box, S3.bar or -1, table.concat(parts, " "))
    end)

    -- ------------------------------------------------------------ S1: the game's own state across switches
    to(FIRST, "picker")
    click("Difficulty next", function() return prop(prop(cs(), "MultipleSelectBox_6"), "Button") end)
    sstep("spike: picker works", function()
        local opt, d = diffShown()
        s1(opt == "Hard" and d == 1, "a real click on the Difficulty picker: %s / %s (want Hard / 1)", tostring(opt), tostring(d))
    end)
    click("Difficulty prev", function() return prop(prop(cs(), "MultipleSelectBox_6"), "Button_60") end)
    to("supplies", "Nightmare while away")
    setDiff("on supplies", "Nightmare")
    to("enemies", "Overlay_12")
    sstep("spike: Nightmare collapses Overlay_12", function()
        local v = vis("Overlay_12")
        s1(v == 1, "Nightmare set while Expedition was not shown: the game collapsed Overlay_12 (visibility %s, want 1)", tostring(v))
    end)
    shot("spike-nightmare")
    setDiff("on enemies", "Normal")
    sstep("spike: Normal shows Overlay_12", function()
        local v = vis("Overlay_12")
        s1(v ~= nil and v ~= 1 and v ~= 2, "Normal on Enemies: Overlay_12 shown again (visibility %s)", tostring(v))
    end)
    to(FIRST, "Difficulty after")
    sstep("spike: the picker shows Normal", function()
        local opt, d = diffShown()
        s1(opt == "Normal" and d == 2, "Expedition shows the game's Difficulty after the handler ran while it was not shown: %s / %s", tostring(opt), tostring(d))
    end)
    -- Disable Playable Enemy set while another tab is shown: Overlay_14's CheckBox_1 is hidden by the game, shown again after.
    sstep("spike: playable before", function()
        local s = cs()
        SP.never = s and try(function() return s.NeverSpawnPlayableEnemy end)
        SP.cb1 = s and try(function() return s.CheckBox_1:GetVisibility() end)
        say("SPIKE playable NeverSpawnPlayableEnemy=%s CheckBox_1 visibility=%s", tostring(SP.never), tostring(SP.cb1))
        drive("Disable Playable Enemy on (handler, Enemies not shown)", function(x) x[H_PLAYABLE](x, true) end)
        return after(0.6), 3
    end)
    to("enemies", "Disable Playable Enemy")
    sstep("spike: playable on", function()
        local s = cs()
        local v = s and try(function() return s.CheckBox_1:GetVisibility() end)
        local n = s and try(function() return s.NeverSpawnPlayableEnemy end)
        s1(n == true and v ~= SP.cb1, "Disable Playable Enemy set while Enemies was not shown: NeverSpawnPlayableEnemy %s, CheckBox_1 visibility %s (was %s)", tostring(n), tostring(v), tostring(SP.cb1))
        drive("Disable Playable Enemy back (handler)", function(x) x[H_PLAYABLE](x, SP.never == true) end)
        return after(0.6), 3
    end)
    sstep("spike: playable back", function()
        local s = cs()
        local v = s and try(function() return s.CheckBox_1:GetVisibility() end)
        s1(v == SP.cb1, "Disable Playable Enemy put back: CheckBox_1 visibility %s (was %s)", tostring(v), tostring(SP.cb1))
    end)
    -- Presets: Hard saved as DT21-A on Supplies; None and Normal; DT21-A selected on Crew; Expedition shows Hard; update on
    -- Enemies; delete on Supplies.
    to("supplies", "presets")
    sstep("spike: delete leftovers", function()
        drive("delete leftover " .. PREFIX .. " presets", function(s)
            for _ = 1, 20 do
                local left
                for _, nm in ipairs(presetNames(s)) do if nm:sub(1, #PREFIX) == PREFIX then left = nm break end end
                if not left or not deletePreset(s, left) then break end
            end
        end)
        return after(0.6), 3
    end)
    setDiff("for the preset", "Hard")
    sstep("spike: save", function()
        local ok = drive("save " .. PREFIX .. "A", function(s)
            local before = #presetNames(s)
            local okN = pcall(function() s.PresetName = PREFIX .. "A" end)
            if not okN or str(s.PresetName) ~= PREFIX .. "A" then s[H.TEXT](s, FText(PREFIX .. "A")) end
            s[H.SAVE](s)
            if #presetNames(s) ~= before + 1 then error("the game's preset count didn't grow") end
        end)
        s1(ok, "SAVE with Supplies shown: %sA saved", PREFIX)
        return after(0.6), 3
    end)
    sstep("spike: None", function() drive("select None", function(s) selectAt(s, 0, "None") end) return after(0.6), 3 end)
    setDiff("after None", "Normal")
    to("crew", "select")
    sstep("spike: select A", function()
        drive("select " .. PREFIX .. "A", function(s)
            local pos
            for i, nm in ipairs(presetNames(s)) do if nm == PREFIX .. "A" then pos = i end end
            if not pos then error("no preset " .. PREFIX .. "A") end
            selectAt(s, pos, PREFIX .. "A")
        end)
        return after(0.6), 3
    end)
    to(FIRST, "preset shown")
    sstep("spike: Expedition shows the preset", function()
        local opt, d = diffShown()
        s1(opt == "Hard" and d == 1, "a preset selected while Expedition was not shown: Expedition shows its Difficulty %s / %s (want Hard / 1)", tostring(opt), tostring(d))
    end)
    shot("spike-preset")
    to("enemies", "update")
    sstep("spike: update", function()
        local n0 = #presetNames(cs() or {})
        local ok = drive("update " .. PREFIX .. "A", function(s) s[H_UPDATE](s) end)
        s1(ok and #presetNames(cs()) == n0, "UPDATE with Enemies shown: the game's handler ran, %d presets", #presetNames(cs()))
        return after(0.6), 3
    end)
    to("supplies", "delete")
    sstep("spike: delete", function()
        local ok = drive("delete " .. PREFIX .. "A", function(s) if not deletePreset(s, PREFIX .. "A") then error("no preset " .. PREFIX .. "A") end end)
        local left = false
        for _, nm in ipairs(presetNames(cs())) do if nm == PREFIX .. "A" then left = true end end
        s1(ok and not left, "DELETE with Supplies shown: %sA gone", PREFIX)
        return after(0.6), 3
    end)
    setDiff("back to stock", "Normal")
    -- CONFIRM hides the panel; CONFIGURE shows it again (the tab is the game's choice); a forced collection.
    click("CONFIRM spike S1", function() return prop(cs(), "Create_3") end)
    configure("spike S1 again")
    expect(nil, "CONFIRM then CONFIGURE")
    sstep("spike: GC", function()
        pcall(function() StaticFindObject("/Script/Engine.Default__KismetSystemLibrary"):CollectGarbage() end)
        return after(1.5), 4
    end)
    gridOk("after a forced garbage collection")
    for _, t in ipairs(ORDER) do to(t, "after GC") end
    sstep("spike: our row after GC", function()
        local _, box, hint = sstate("enemyDamage")
        s1(hint == "25", "after the collection: Enemy Damage's row (in Enemies' group) has a live slider (box '%s', hint %s, want 25)", tostring(box), tostring(hint))
    end)
    to(FIRST, "picker after GC")
    click("Difficulty next (after GC)", function() return prop(prop(cs(), "MultipleSelectBox_6"), "Button") end)
    sstep("spike: picker after GC", function()
        local opt, d = diffShown()
        s1(opt == "Hard" and d == 1, "a real click on the Difficulty picker after the collection: %s / %s", tostring(opt), tostring(d))
    end)
    click("Difficulty prev (after GC)", function() return prop(prop(cs(), "MultipleSelectBox_6"), "Button_60") end)

    -- ------------------------------------------------------------ S2: the cards in core's grid (Enemies)
    to("enemies", "S2")
    sstep("spike: S2 grid", function()
        local okG, gs = TB.gridOk()
        SP.s2 = okG and "ok" or tostring(gs)
        say("SPIKE S2 core's grid: %s", tostring(gs))
        return after(0.5), 3
    end)
    shot("spike-grid")
    sstep("spike: S2 scroll", function()
        local s = cs()
        local sb = s and rootOf(s) and findIn(rootOf(s), "ScrollBox_54")
        local m = POP.card("meek")
        if sb and m then pcall(function() sb:ScrollWidgetIntoView(m, false, 2, 0) end) end
        return after(1), 3
    end)
    click("Meek card (in core's grid)", function() return POP.card("meek") end)
    sstep("spike: S2 click", function()
        return function() return POP.isFor("meek") end, 4, "spike: the popup for the Meek card"
    end)
    sstep("spike: S2 clicked", function() SP.s2click = POP.isFor("meek") end)
    req("Escape (S2)", function() return "key ESCAPE" end, 1)
    sstep("spike: S2 focus and tip", function()
        local m = POP.card("meek")
        local b = m and prop(m, "Button_48")
        SP.s2focus = b and try(function() return b:HasKeyboardFocus() end) == true
        local t = POP.tip("meek") or {}
        SP.s2tip = t.class
        local r = m and absR(m)
        SP.s2size = r and string.format("%.0fx%.0f", r.r - r.l, r.b - r.t) or "?"
    end)
    req("hover Meek (S2)", function() local x, y = pointOf(POP.card("meek"), 0.5, 0.5) if x then return string.format("move %d %d", x, y) end end, 2)
    sstep("spike: S2 hover", function()
        local m = POP.card("meek")
        local b = m and prop(m, "Button_48")
        SP.s2hover = b and try(function() return b:IsHovered() end) == true
    end)
    shot("spike-grid-tip")
    sstep("spike: S2 answer", function()
        say("SPIKE S2 answer=%s grid=%s click=%s focus=%s tooltip=%s hover=%s card=%s",
            tostring(SP.s2 == "ok" and SP.s2click == true and SP.s2focus == true and SP.s2tip == "W_ToolTip_EnemySelect_C" and SP.s2hover == true),
            tostring(SP.s2), tostring(SP.s2click), tostring(SP.s2focus), tostring(SP.s2tip), tostring(SP.s2hover), tostring(SP.s2size))
    end)

    -- ------------------------------------------------------------ S5: how soon a 33 ms poll sees Slate focus move
    to(FIRST, "S5")
    sstep("spike: S5", function()
        local s = cs()
        local b = s and prop(s, "Create_3")
        if not b then SP.s5 = "no CONFIRM button" return end
        SP.focusPath = pathOf(b)
        local o = { seen = nil, polls = 0, h = nil, t0 = os.clock() }
        SP.s5 = o
        pcall(function() b:SetKeyboardFocus() end)
        local okL, res = pcall(LoopInGameThreadWithDelay, 33, function()
            o.polls = o.polls + 1
            local f = try(function() return StaticFindObject(SP.focusPath):HasKeyboardFocus() end)
            if f == true and not o.seen then o.seen = os.clock() - o.t0 end
            if (o.seen or o.polls > 30) and o.h then pcall(CancelDelayedAction, o.h) o.h = nil end
        end)
        if okL then o.h = res end
        return function() return o.seen ~= nil or o.polls > 30 end, 3, "spike: S5 poll"
    end)
    sstep("spike: S5 after", function()
        local o = type(SP.s5) == "table" and SP.s5 or {}
        say("SPIKE S5 answer=%s first-seen=%s ms polls=%d (33 ms loop on the game thread)",
            tostring(o.seen ~= nil and o.seen * 1000 <= 100), o.seen and string.format("%.0f", o.seen * 1000) or "never", o.polls or 0)
    end)

    -- ------------------------------------------------------------ S4: keys and typing on the open screen
    click("focus a row (S4)", function() return prop(prop(cs(), "MultipleSelectBox_6"), "Button") end)
    click("Difficulty prev (S4)", function() return prop(prop(cs(), "MultipleSelectBox_6"), "Button_60") end)
    sstep("spike: S4 counts before", function()
        local p, n, armed = counts()
        SP.k0, SP.armed = { p or 0, n or 0 }, armed
    end)
    key("Q", "supplies", "S4 Q from a row")
    key("E", FIRST, "S4 E")
    key("E", "crew", "S4 E again")
    sstep("spike: S4 counts", function()
        local p, n = counts()
        SP.k1 = { (p or 0) - SP.k0[1], (n or 0) - SP.k0[2] }
        SP.keysTab = TB.cur()
        SP.k0 = { p or 0, n or 0 }
    end)
    to(FIRST, "S4 name box")
    -- The preset name: a real click gives the EditableText keyboard focus; Q is typed there, counted by the native
    -- preprocessor (so core's typing rule has to drop it), and no tab switches.
    sstep("spike: S4 None for the name box", function() drive("select None (name box)", function(s) selectAt(s, 0, "None") end) return after(0.6), 3 end)
    click("preset name (S4)", function() return prop(cs(), "EditableText") end)
    sstep("spike: S4 typing focus", function()
        local s = cs()
        local et = s and prop(s, "EditableText")
        SP.typingFocus = et and try(function() return et:HasKeyboardFocus() end)
        local any = false
        for _, cls in ipairs({ "EditableText", "EditableTextBox" }) do
            for _, w in ipairs(FindAllOf(cls) or {}) do if valid(w) and try(function() return w:HasKeyboardFocus() end) == true then any = nameOf(w) end end
        end
        SP.typingAny = any
    end)
    req("Q typed (S4)", function() return "key Q" end, 0.8)
    sstep("spike: S4 typed", function()
        local s = cs()
        local et = s and prop(s, "EditableText")
        SP.typed = et and str(try(function() return et:GetText() end)) or "?"
        local p = counts()
        SP.k2 = (p or 0) - SP.k0[1]
        SP.typeTab = TB.cur()
    end)
    req("Backspace (S4)", function() return "key BACK" end, 0.6)
    click("leave the name box (S4)", function() return prop(prop(cs(), "MultipleSelectBox_6"), "Button") end)
    click("Difficulty back (S4)", function() return prop(prop(cs(), "MultipleSelectBox_6"), "Button_60") end)
    -- Escape with CONFIGURE open, then with it closed: what runs (the Back handler hooked).
    sstep("spike: S4 hook Back", function()
        SP.backs = 0
        hook(CS_CLASS .. ":" .. H.BACK, function() SP.backs = SP.backs + 1 end)
        SP.esc0 = try(function() return prop(cs(), "Overlay_0"):GetVisibility() end)
    end)
    req("Escape, CONFIGURE open (S4)", function() return "key ESCAPE" end, 1.5)
    sstep("spike: S4 escape 1", function()
        local s = cs()
        SP.esc1 = { open = s ~= nil, panel = s and try(function() return prop(s, "Overlay_0"):GetVisibility() end), backs = SP.backs }
    end)
    -- CONFIRM (a real click) only when the screen and its panel are still open.
    sstep("spike: S4 CONFIRM", function()
        local s = cs()
        if not (s and SP.esc1.panel ~= 1 and SP.esc1.panel ~= 2) then return end
        local x, y = pointOf(prop(s, "Create_3"), 0.5, 0.5)
        if not x then return end
        return request(string.format("click %d %d", x, y)), 40, "spike: CONFIRM before Escape 2"
    end)
    sstep("spike: S4 settle", function() return after(1.2), 4 end)
    sstep("spike: S4 Escape 2", function()
        if not cs() then return end
        return request("key ESCAPE"), 40, "spike: Escape 2"
    end)
    sstep("spike: S4 settle 2", function() return after(1.5), 4 end)
    sstep("spike: S4 escape 2", function()
        local s = cs()
        SP.esc2 = { open = s ~= nil, panel = s and try(function() return prop(s, "Overlay_0"):GetVisibility() end), backs = SP.backs }
        local function e(x) return x and string.format("screen=%s panel=%s back-handler=%d", x.open and "open" or "closed", tostring(x.panel), x.backs) or "?" end
        local keysOk = SP.k1 and SP.k1[1] == 1 and SP.k1[2] == 2 and SP.keysTab == "crew"
        local typeOk = SP.typingFocus == true and type(SP.typed) == "string" and SP.typed:lower():find("q", 1, true) ~= nil and SP.typeTab == FIRST
        say("SPIKE S4 answer=%s armed=%s Q/E counted prev=%d next=%d (want 1, 2) tabs followed=%s | name box focus=%s (text box focused: %s) Q typed '%s' counted=%d tab after=%s | Escape with CONFIGURE open (panel %s): %s | Escape with it closed: %s | gamepad B and LB/RB: not in the VM",
            tostring(keysOk and typeOk), tostring(SP.armed), SP.k1 and SP.k1[1] or -1, SP.k1 and SP.k1[2] or -1, tostring(SP.keysTab),
            tostring(SP.typingFocus), tostring(SP.typingAny), tostring(SP.typed), SP.k2 or -1, tostring(SP.typeTab),
            tostring(SP.esc0), e(SP.esc1), e(SP.esc2))
    end)
    -- The screen closes by its Back handler (Escape didn't close it).
    sstep("spike: close open 1", function()
        local s = cs()
        if not s then return end
        drive("Back (handler) after S4", function(x) x[H.BACK](x) end)
        return function() return cs() == nil end, 8, "spike: open 1 closed"
    end)

    -- ------------------------------------------------------------ opens 2..10: every tab by real E presses each time
    for n = 2, OPENS do
        openScreen(n)
        configure("spike " .. n)
        expect(FIRST, "open " .. n)
        local t = FIRST
        for _ = 1, #ORDER do
            t = NEXT[t]
            key("E", t, "open " .. n)
        end
        if n == OPENS then
            gridOk("open " .. n)
            TB.top("open 10 picker")
            click("Difficulty next (open 10)", function() return prop(prop(cs(), "MultipleSelectBox_6"), "Button") end)
            sstep("spike: open 10 picker", function()
                local opt, d = diffShown()
                s1(opt == "Hard" and d == 1, "open %d: a real click on the Difficulty picker: %s / %s", n, tostring(opt), tostring(d))
            end)
            click("Difficulty prev (open 10)", function() return prop(prop(cs(), "MultipleSelectBox_6"), "Button_60") end)
        end
        closeScreen(tostring(n))
    end
    sstep("spike: S1", function()
        say("SPIKE S1 answer=%s checks=%d failures=%d opens=%d switches=%d lost=%d (the game's rows and ours in the game's groups; nothing of the game's moved)",
            tostring(SP.s1.fails == 0 and SP.s1.checks > 0), SP.s1.checks, SP.s1.fails, SP.opens, SP.switches, SP.gcLost)
    end)
end
