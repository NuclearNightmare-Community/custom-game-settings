-- Story 21's spike (spec-difficulty-v1 story 21, scenario tabspike; VM only, 1280x720, the main menu, no match). Loaded
-- by main.lua with loadfile; returns a function that adds the steps, given the screen scenario's helpers (X). It answers
-- the story's five questions against the shipped tabs (CustomGameSettings 0.3.0 on core's ui.game.tabs: the rows of
-- the tabs not shown sit in core's collapsed stash box, never written Visibility), and logs one
-- "SPIKE S<n> answer=<true|false> ..." line per question (check.ps1 -Scenario tabspike requires the five lines and END):
--   S1  a tab's rows taken out of VerticalBox_202 (RemoveChild) and added back with their slot values by a tab switch
--       still work and show the game's own state, across a real click on a re-added picker, Nightmare and back,
--       Disable Playable Enemy (CheckBox_4's handler), save / update / delete, CONFIRM and CONFIGURE, a forced garbage
--       collection, Back and ten opens (each switching through every tab by real E presses).
--       (The first attempt's pure detach, with nothing holding the rows, lost core's 8 row widgets to a forced GC:
--       tabspike.story21.vm.log, "gc-lost". That is why core keeps them in the stash; this run checks the stash.)
--   S2  the enemy cards re-parented from ENEMYSLOTBOX into two HorizontalBoxes (in a VerticalBox made here) still take
--       a real click (the popup opens: CustomGameSettings' takeover), the tooltip call, keyboard focus and a hover.
--   S3  each tab's rows and the bar, measured at 720p (desktop pixels from core's ModActor helpers) against
--       ScrollBox_54's height, and a 2x7 grid of 84x62 cards in place of the cards' row and the Other enemies row.
--   S4  core's native key counts (<Core>_TabKeysCount, armed by core) see real Q and E with the screen focused and the
--       tabs follow; a click in the preset-name EditableText gives it keyboard focus (HasKeyboardFocus, as core's typing
--       rule reads it), Q is typed there and no tab switches; what Escape does on the screen (CONFIGURE open, then
--       closed; the Back handler hooked).
--   S5  how soon a 33 ms game-thread poll sees Slate keyboard focus move (SetKeyboardFocus on CONFIRM).
-- Every game state the spike changes is put back (Difficulty Normal, Disable Playable Enemy as found, DT21-* presets
-- deleted, the cards back in ENEMYSLOTBOX in their order). Never keeps a UObject between steps: paths only.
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
    local ORDER = { "MATCH", "ENEMIES", "SURVIVAL", "WORLD" }
    local NEXT = { MATCH = "ENEMIES", ENEMIES = "SURVIVAL", SURVIVAL = "WORLD", WORLD = "MATCH" }
    local COUNT_FN = CORE .. "_TabKeysCount"
    local SP = { s1 = { checks = 0, fails = 0 }, gcLost = 0, opens = 0, switches = 0 }

    local function s1(cond, fmt, ...)
        SP.s1.checks = SP.s1.checks + 1
        if not cond then SP.s1.fails = SP.s1.fails + 1 end
        return check(cond, "SP1 " .. fmt, ...)
    end
    local function nchild(w) return try(function() return w:GetChildrenCount() end) or 0 end
    local function child(w, i) local c = try(function() return w:GetChildAt(i) end) return valid(c) and c or nil end
    local function cs() return screen() end
    -- Every name in the box or core's stash (game rows by widget name, ours by id): name -> widget.
    local function everywhere()
        local t = {}
        for _, box in ipairs({ vbOf() or false, TB.stash() or false }) do
            if box then for _, e in ipairs(listOf(box)) do t[e.name] = e.w end end
        end
        return t
    end
    local function allNames()
        local t = { "Overlay_10" }
        for _, tab in ipairs(ORDER) do for n in TB.ROWS[tab]:gmatch("[^,]+") do t[#t + 1] = n end end
        for _, n in ipairs(TB.HIDDEN) do t[#t + 1] = n end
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
    -- Waits until tab is selected, then checks the box: the bar first, then the tab's rows in order, the scroll at 0.
    local function expect(tab, label)
        sstep("spike: on " .. tab .. " (" .. label .. ")", function()
            local t0 = os.clock()
            return function()
                if TB.cur() ~= tab and os.clock() - t0 < 3 then return false end
                local got, first = TB.rows()
                local sc = TB.scroll()
                SP.switches = SP.switches + 1
                s1(TB.cur() == tab and first == "tabs" and got == TB.ROWS[tab] and sc == 0,
                    "%s (%s): the box holds the bar and %s, the scroll %s", tab, label, got, tostring(sc))
                return true
            end, 6, "spike: " .. tab .. " (" .. label .. ")"
        end)
    end
    local function to(tab, label)
        click("tab " .. tab .. " (" .. label .. ")", function() return TB.tabW(tab) end)
        expect(tab, label)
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
                local vb = vbOf()
                local l = vb and listOf(vb) or {}
                if not (l[1] and l[1].name == "tabs") then return false end
                local k = 0
                for nm in pairs(everywhere()) do if nm:sub(1, 2) == "r-" then k = k + 1 end end
                return k >= 8
            end, 12, "spike open " .. n .. ": the tab bar and CustomGameSettings' 8 rows"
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
        sstep("spike: every row in the box or the stash (" .. label .. ")", function()
            local here, lost = everywhere(), {}
            for _, n in ipairs(allNames()) do if not valid(here[n]) then lost[#lost + 1] = n end end
            SP.gcLost = SP.gcLost + #lost
            s1(#lost == 0, "%s: every game row and every row of ours in the box or core's stash, lost %d (%s)", label, #lost, table.concat(lost, ","))
        end)
    end

    -- ------------------------------------------------------------ open 1: CONFIGURE opens on MATCH
    openScreen(1)
    configure("spike 1")
    expect("MATCH", "opened")
    shot("spike-match")

    -- ------------------------------------------------------------ S3: each tab measured (real clicks)
    local S3 = {}
    for _, t in ipairs(ORDER) do
        if t ~= "MATCH" then to(t, "S3") end
        sstep("spike: S3 " .. t, function()
            local s = cs()
            local sb = s and rootOf(s) and findIn(rootOf(s), "ScrollBox_54")
            local rb = sb and absR(sb)
            S3.box = rb and (rb.b - rb.t) or 0
            S3.scale = try(function() return StaticFindObject("/Script/UMG.Default__WidgetLayoutLibrary"):GetViewportScale(s) end) or 0
            local sum, h = 0, {}
            for _, e in ipairs(listOf(vbOf()) or {}) do
                local r = absR(e.w)
                local hh = r and (r.b - r.t) or 0
                h[e.name] = hh
                sum = sum + hh
            end
            S3[t] = { sum = sum, bar = h.tabs or 0, h = h }
        end)
    end
    sstep("spike: S3", function()
        local parts, all = {}, true
        for _, t in ipairs(ORDER) do
            local fits = S3[t] and S3[t].sum > 0 and S3[t].sum <= S3.box + 1
            if t ~= "ENEMIES" and not fits then all = false end
            parts[#parts + 1] = string.format("%s=%.0f(%s)", t, S3[t] and S3[t].sum or -1, fits and "fits" or "scrolls")
        end
        -- The 2x7 grid of 84x62 cards (canvas units) with an 8-unit gap, in desktop pixels; ENEMIES with the grid in
        -- place of the cards' row (Overlay_738) and without the Other enemies row (story 22 removes it).
        local e = S3.ENEMIES or { sum = 0, h = {} }
        local grid = (2 * 62 + 8) * S3.scale
        local eg = e.sum - (e.h["Overlay_738"] or 0) - (e.h["r-other"] or 0) + grid
        local rowH = (S3.MATCH and S3.MATCH.h["Overlay_28"]) or 0
        say("SPIKE S3 answer=%s viewport-scale=%.3f box=%.0f bar=%.0f row=%.0f (bar included) %s cards-row=%.0f grid-2x7=%.0f enemies-with-grid=%.0f (%s)",
            tostring(all and eg <= S3.box + 1), S3.scale, S3.box, S3.MATCH and S3.MATCH.bar or -1, rowH, table.concat(parts, " "),
            e.h["Overlay_738"] or -1, grid, eg, eg <= S3.box + 1 and "fits" or "scrolls")
    end)

    -- ------------------------------------------------------------ S1: the game's own state across switches
    to("MATCH", "picker")
    click("Difficulty next (re-added)", function() return prop(prop(cs(), "MultipleSelectBox_6"), "Button") end)
    sstep("spike: picker works", function()
        local opt, d = diffShown()
        s1(opt == "Hard" and d == 1, "a real click on the re-added Difficulty picker: %s / %s (want Hard / 1)", tostring(opt), tostring(d))
    end)
    click("Difficulty prev (re-added)", function() return prop(prop(cs(), "MultipleSelectBox_6"), "Button_60") end)
    to("WORLD", "Nightmare while away")
    setDiff("on WORLD", "Nightmare")
    to("ENEMIES", "Overlay_12")
    sstep("spike: Nightmare collapses Overlay_12", function()
        local v = vis("Overlay_12")
        s1(v == 1, "Nightmare set while Overlay_12 was in the stash: the game collapsed it (visibility %s, want 1)", tostring(v))
    end)
    shot("spike-nightmare")
    setDiff("on ENEMIES", "Normal")
    sstep("spike: Normal shows Overlay_12", function()
        local v = vis("Overlay_12")
        s1(v ~= nil and v ~= 1 and v ~= 2, "Normal on ENEMIES: Overlay_12 shown again (visibility %s)", tostring(v))
    end)
    to("MATCH", "Difficulty after")
    sstep("spike: MATCH shows Normal", function()
        local opt, d = diffShown()
        s1(opt == "Normal" and d == 2, "MATCH shows the game's Difficulty after the handler ran while it was in the stash: %s / %s", tostring(opt), tostring(d))
    end)
    -- Disable Playable Enemy set while ENEMIES is away: Overlay_14's CheckBox_1 is hidden by the game, shown again after.
    sstep("spike: playable before", function()
        local s = cs()
        SP.never = s and try(function() return s.NeverSpawnPlayableEnemy end)
        SP.cb1 = s and try(function() return s.CheckBox_1:GetVisibility() end)
        say("SPIKE playable NeverSpawnPlayableEnemy=%s CheckBox_1 visibility=%s", tostring(SP.never), tostring(SP.cb1))
        drive("Disable Playable Enemy on (handler, ENEMIES away)", function(x) x[H_PLAYABLE](x, true) end)
        return after(0.6), 3
    end)
    to("ENEMIES", "Disable Playable Enemy")
    sstep("spike: playable on", function()
        local s = cs()
        local v = s and try(function() return s.CheckBox_1:GetVisibility() end)
        local n = s and try(function() return s.NeverSpawnPlayableEnemy end)
        s1(n == true and v ~= SP.cb1, "Disable Playable Enemy set while Overlay_14 was in the stash: NeverSpawnPlayableEnemy %s, CheckBox_1 visibility %s (was %s)", tostring(n), tostring(v), tostring(SP.cb1))
        drive("Disable Playable Enemy back (handler)", function(x) x[H_PLAYABLE](x, SP.never == true) end)
        return after(0.6), 3
    end)
    sstep("spike: playable back", function()
        local s = cs()
        local v = s and try(function() return s.CheckBox_1:GetVisibility() end)
        s1(v == SP.cb1, "Disable Playable Enemy put back: CheckBox_1 visibility %s (was %s)", tostring(v), tostring(SP.cb1))
    end)
    -- Presets: Hard saved as DT21-A on WORLD; None and Normal; DT21-A selected on SURVIVAL; MATCH shows Hard; update on
    -- ENEMIES; delete on WORLD.
    to("WORLD", "presets")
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
        s1(ok, "SAVE with WORLD shown: %sA saved", PREFIX)
        return after(0.6), 3
    end)
    sstep("spike: None", function() drive("select None", function(s) selectAt(s, 0, "None") end) return after(0.6), 3 end)
    setDiff("after None", "Normal")
    to("SURVIVAL", "select")
    sstep("spike: select A", function()
        drive("select " .. PREFIX .. "A", function(s)
            local pos
            for i, nm in ipairs(presetNames(s)) do if nm == PREFIX .. "A" then pos = i end end
            if not pos then error("no preset " .. PREFIX .. "A") end
            selectAt(s, pos, PREFIX .. "A")
        end)
        return after(0.6), 3
    end)
    to("MATCH", "preset shown")
    sstep("spike: MATCH shows the preset", function()
        local opt, d = diffShown()
        s1(opt == "Hard" and d == 1, "a preset selected while MATCH was away: MATCH shows its Difficulty %s / %s (want Hard / 1)", tostring(opt), tostring(d))
    end)
    shot("spike-preset")
    to("ENEMIES", "update")
    sstep("spike: update", function()
        local n0 = #presetNames(cs() or {})
        local ok = drive("update " .. PREFIX .. "A", function(s) s[H_UPDATE](s) end)
        s1(ok and #presetNames(cs()) == n0, "UPDATE with ENEMIES shown: the game's handler ran, %d presets", #presetNames(cs()))
        return after(0.6), 3
    end)
    to("WORLD", "delete")
    sstep("spike: delete", function()
        local ok = drive("delete " .. PREFIX .. "A", function(s) if not deletePreset(s, PREFIX .. "A") then error("no preset " .. PREFIX .. "A") end end)
        local left = false
        for _, nm in ipairs(presetNames(cs())) do if nm == PREFIX .. "A" then left = true end end
        s1(ok and not left, "DELETE with WORLD shown: %sA gone", PREFIX)
        return after(0.6), 3
    end)
    setDiff("back to stock", "Normal")
    -- CONFIRM hides the panel; CONFIGURE shows it again on MATCH (the selected tab on every open); a forced collection.
    click("CONFIRM spike S1", function() return prop(cs(), "Create_3") end)
    configure("spike S1 again")
    expect("MATCH", "CONFIRM then CONFIGURE")
    sstep("spike: GC", function()
        pcall(function() StaticFindObject("/Script/Engine.Default__KismetSystemLibrary"):CollectGarbage() end)
        return after(1.5), 4
    end)
    gridOk("after a forced garbage collection")
    for _, t in ipairs(ORDER) do if t ~= "MATCH" then to(t, "after GC") end end
    sstep("spike: our row after GC", function()
        local _, box, hint = sstate("enemyDamage")
        s1(hint == "25", "after the collection: Enemy Damage's row (in the stash) has a live slider (box '%s', hint %s, want 25)", tostring(box), tostring(hint))
    end)
    to("MATCH", "picker after GC")
    click("Difficulty next (after GC)", function() return prop(prop(cs(), "MultipleSelectBox_6"), "Button") end)
    sstep("spike: picker after GC", function()
        local opt, d = diffShown()
        s1(opt == "Hard" and d == 1, "a real click on the Difficulty picker after the collection: %s / %s", tostring(opt), tostring(d))
    end)
    click("Difficulty prev (after GC)", function() return prop(prop(cs(), "MultipleSelectBox_6"), "Button_60") end)

    -- ------------------------------------------------------------ S2: the cards in two rows (ENEMIES)
    to("ENEMIES", "S2")
    sstep("spike: S2 re-parent", function()
        local s = cs()
        local esb = s and findIn(rootOf(s), "ENEMYSLOTBOX")
        if not esb then SP.s2 = "no ENEMYSLOTBOX" return end
        local ok, err = pcall(function()
            local tree = s.WidgetTree
            local vcls, hcls = StaticFindObject("/Script/UMG.VerticalBox"), StaticFindObject("/Script/UMG.HorizontalBox")
            local grid = StaticConstructObject(vcls, tree, FName("SpikeGrid"))
            local r1 = StaticConstructObject(hcls, tree, FName("SpikeRow1"))
            local r2 = StaticConstructObject(hcls, tree, FName("SpikeRow2"))
            grid:AddChild(r1)
            grid:AddChild(r2)
            SP.cards = {}
            for i = 0, nchild(esb) - 1 do local c = child(esb, i) if c then SP.cards[#SP.cards + 1] = { path = pathOf(c) } end end
            for _, e in ipairs(SP.cards) do esb:RemoveChild(StaticFindObject(e.path)) end
            for i, e in ipairs(SP.cards) do (i <= 5 and r1 or r2):AddChild(StaticFindObject(e.path)) end
            esb:AddChild(grid)
            SP.gridPath = pathOf(grid)
        end)
        SP.s2 = ok and "ok" or tostring(err)
        say("SPIKE S2 re-parent %d cards: %s", SP.cards and #SP.cards or 0, SP.s2)
        return after(1), 3
    end)
    shot("spike-grid")
    sstep("spike: S2 scroll", function()
        local s = cs()
        local sb = s and rootOf(s) and findIn(rootOf(s), "ScrollBox_54")
        local m = POP.card("meek")
        if sb and m then pcall(function() sb:ScrollWidgetIntoView(m, false, 2, 0) end) end
        return after(1), 3
    end)
    click("Meek card (re-parented)", function() return POP.card("meek") end)
    sstep("spike: S2 click", function()
        return function() return POP.isFor("meek") end, 4, "spike: the popup for the re-parented Meek card"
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
    sstep("spike: S2 put back", function()
        local s = cs()
        local esb = s and findIn(rootOf(s), "ENEMYSLOTBOX")
        local ok, err = pcall(function()
            local grid = StaticFindObject(SP.gridPath)
            for _, e in ipairs(SP.cards or {}) do local c = StaticFindObject(e.path) if valid(c) then c:RemoveFromParent() end end
            if valid(grid) then grid:RemoveFromParent() end
            for _, e in ipairs(SP.cards or {}) do
                local c = StaticFindObject(e.path)
                if valid(c) then esb:AddChild(c) end
            end
        end)
        local back = esb and nchild(esb) or 0
        say("SPIKE S2 answer=%s re-parent=%s click=%s focus=%s tooltip=%s hover=%s card=%s put-back=%s (%d cards in ENEMYSLOTBOX)",
            tostring(SP.s2 == "ok" and SP.s2click == true and SP.s2focus == true and SP.s2tip == "W_ToolTip_EnemySelect_C" and SP.s2hover == true),
            tostring(SP.s2), tostring(SP.s2click), tostring(SP.s2focus), tostring(SP.s2tip), tostring(SP.s2hover), tostring(SP.s2size),
            ok and "ok" or tostring(err), back)
        return after(0.6), 3
    end)

    -- ------------------------------------------------------------ S5: how soon a 33 ms poll sees Slate focus move
    to("MATCH", "S5")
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
    key("Q", "WORLD", "S4 Q from a row")
    key("E", "MATCH", "S4 E")
    key("E", "ENEMIES", "S4 E again")
    sstep("spike: S4 counts", function()
        local p, n = counts()
        SP.k1 = { (p or 0) - SP.k0[1], (n or 0) - SP.k0[2] }
        SP.keysTab = TB.cur()
        SP.k0 = { p or 0, n or 0 }
    end)
    to("MATCH", "S4 name box")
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
        local keysOk = SP.k1 and SP.k1[1] == 1 and SP.k1[2] == 2 and SP.keysTab == "ENEMIES"
        local typeOk = SP.typingFocus == true and type(SP.typed) == "string" and SP.typed:lower():find("q", 1, true) ~= nil and SP.typeTab == "MATCH"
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
        expect("MATCH", "open " .. n)
        local t = "MATCH"
        for _ = 1, #ORDER do
            t = NEXT[t]
            key("E", t, "open " .. n)
        end
        if n == OPENS then
            gridOk("open " .. n)
            click("Difficulty next (open 10)", function() return prop(prop(cs(), "MultipleSelectBox_6"), "Button") end)
            sstep("spike: open 10 picker", function()
                local opt, d = diffShown()
                s1(opt == "Hard" and d == 1, "open %d: a real click on the re-added Difficulty picker: %s / %s", n, tostring(opt), tostring(d))
            end)
            click("Difficulty prev (open 10)", function() return prop(prop(cs(), "MultipleSelectBox_6"), "Button_60") end)
        end
        closeScreen(tostring(n))
    end
    sstep("spike: S1", function()
        say("SPIKE S1 answer=%s checks=%d failures=%d opens=%d switches=%d lost=%d (rows of the tabs not shown in core's stash; game rows' Visibility never written)",
            tostring(SP.s1.fails == 0 and SP.s1.checks > 0), SP.s1.checks, SP.s1.fails, SP.opens, SP.switches, SP.gcLost)
    end)
end
