-- Story 21's spike (spec-difficulty-v1 story 21, scenario tabspike; VM only, 1280x720, the main menu, no match). Loaded
-- by main.lua with dofile; returns a function that adds the steps, given the screen scenario's helpers (X). It answers
-- the story's five questions with raw UMG calls of its own, before core's game-screen tabs exist, and logs one
-- "SPIKE S<n> ..." line per question (check.ps1 -Scenario tabspike only requires the five lines and END):
--   S1  a tab's rows taken out of VerticalBox_202 (RemoveChild) and added back with their slot values (a pure detach,
--       nothing else holds them) still work and show the game's own state, across a preset select, Nightmare and back,
--       Disable Playable Enemy (CheckBox_4's handler), save / update / delete, CONFIRM and CONFIGURE, a forced garbage
--       collection, Back and ten opens.
--   S2  the enemy cards re-parented from ENEMYSLOTBOX into two HorizontalBoxes (in a VerticalBox core-made here) still
--       take a real click (the popup opens: CustomGameSettings' takeover), Lua tooltip calls and keyboard focus.
--   S3  each tab's rows, measured at 720p (desktop pixels from core's ModActor helpers) against ScrollBox_54's height,
--       and a 2x7 grid of 84x62 cards.
--   S4  core's native key counts (Nucleus_TabKeysArm / _TabKeysCount) see Q and E with the screen focused; a click in
--       the preset-name EditableText gives it keyboard focus (HasKeyboardFocus, as core's typing rule reads it) and Q
--       is typed there; what Escape does on the screen (CONFIGURE open, then closed): the Back handler hooked.
--   S5  how soon a 33 ms game-thread poll sees Slate keyboard focus move (SetKeyboardFocus, then a real Down key).
-- Every game state the spike changes is put back (Difficulty Normal, Disable Playable Enemy as found, DT21-* presets
-- deleted, the cards back in ENEMYSLOTBOX in their order). Never keeps a UObject between steps: paths only.
return function(X)
    local say, check, step, sstep, after, request = X.say, X.check, X.step, X.sstep, X.after, X.request
    local req, click, shot, screen, vbOf, rootOf, findIn = X.req, X.click, X.shot, X.screen, X.vbOf, X.rootOf, X.findIn
    local prop, try, str, nameOf, classOf, pathOf, valid = X.prop, X.try, X.str, X.nameOf, X.classOf, X.pathOf, X.valid
    local absR, pointOf, presetNames, selectAt, deletePreset, drive = X.absR, X.pointOf, X.presetNames, X.selectAt, X.deletePreset, X.drive
    local configure, liveOf, num, POP, Z, hook = X.configure, X.liveOf, X.num, X.POP, X.Z, X.hook
    local TAG, CS_CLASS, MENU_SHORT, START = X.TAG, X.CS_CLASS, X.MENU_SHORT, X.START
    local H = X.H
    local H_PLAYABLE = "BndEvt__CreateServer_CheckBox_4_K2Node_ComponentBoundEvent_7_OnCheckBoxComponentStateChanged__DelegateSignature"
    local H_UPDATE = "BndEvt__CreateServer_Create_2_K2Node_ComponentBoundEvent_34_OnButtonClickedEvent__DelegateSignature"
    local PREFIX, OPENS = "DT21-", 10

    -- The research's tabs (V8.2.3 names; "r-<key>" is one of CustomGameSettings' rows).
    local ORDER = { "MATCH", "ENEMIES", "SURVIVAL", "WORLD" }
    local GROUPS = {
        MATCH = { "Overlay_28", "Overlay_29", "Overlay_27", "Overlay_32", "Overlay_30", "Overlay_9", "Overlay_11", "Overlay_23", "Overlay_19" },
        ENEMIES = { "Overlay_738", "r-other", "r-enemyDamage", "r-spread", "Overlay_33", "Overlay", "Overlay_12", "Overlay_14" },
        SURVIVAL = { "Overlay_18", "r-revives", "r-classifiedTokens", "r-classifiedTokensMax", "r-cold", "r-frostbite", "Overlay_21", "Overlay_25", "Overlay_13", "Overlay_15" },
        WORLD = { "Overlay_31", "Overlay_36", "Overlay_35", "Overlay_34", "Overlay_16", "Overlay_24", "Overlay_20" },
    }
    local NONE = { "Overlay_10", "Overlay_22", "Overlay_17" }
    local SP = { s1 = { checks = 0, fails = 0 }, path = {}, slot = {}, cur = nil, gcLost = 0, opens = 0 }

    local function s1(cond, fmt, ...)
        SP.s1.checks = SP.s1.checks + 1
        if not cond then SP.s1.fails = SP.s1.fails + 1 end
        return check(cond, "SP1 " .. fmt, ...)
    end
    local function nchild(w) return try(function() return w:GetChildrenCount() end) or 0 end
    local function child(w, i) local c = try(function() return w:GetChildAt(i) end) return valid(c) and c or nil end
    local function keyOf(c)
        local t = try(function() return c.CoreTag:ToString() end)
        if type(t) == "string" and t:sub(1, #TAG) == TAG then return t:sub(#TAG + 1) end
        return nameOf(c)
    end
    local function saveSlot(w)
        local v = {}
        pcall(function() local p = w.Slot.Padding v.pad = { Left = p.Left, Top = p.Top, Right = p.Right, Bottom = p.Bottom } end)
        pcall(function() local z = w.Slot.Size v.size = { SizeRule = z.SizeRule, Value = z.Value } end)
        pcall(function() v.ha = w.Slot.HorizontalAlignment end)
        pcall(function() v.va = w.Slot.VerticalAlignment end)
        return v
    end
    local function restoreSlot(w, v)
        if not v then return end
        pcall(function() if v.pad then w.Slot:SetPadding(v.pad) end end)
        pcall(function() if v.size then w.Slot:SetSize(v.size) end end)
        pcall(function() if v.ha then w.Slot:SetHorizontalAlignment(v.ha) end end)
        pcall(function() if v.va then w.Slot:SetVerticalAlignment(v.va) end end)
    end
    local function pickers(w)
        local out, stack, seen = {}, { w }, 0
        while #stack > 0 and seen < 64 do
            local x = table.remove(stack)
            seen = seen + 1
            if classOf(x) == "MultipleSelectBox_C" then
                local i = try(function() return x:GetSelectedIndex() end)
                if type(i) == "number" and i >= 0 then out[#out + 1] = { w = x, i = i } end
            else
                for k = nchild(x) - 1, 0, -1 do local c = child(x, k) if c then stack[#stack + 1] = c end end
            end
        end
        return out
    end
    -- The widget of a key on the open screen: in the box, else by its remembered path (a detached row).
    local function find(k)
        local p = SP.path[k]
        if not p then return nil end
        local w = StaticFindObject(p)
        return valid(w) and w or nil
    end
    local function names(vb)
        local t = {}
        for i = 0, nchild(vb) - 1 do local c = child(vb, i) t[#t + 1] = c and keyOf(c) or "?" end
        return table.concat(t, ",")
    end
    -- Remembers the open screen's children (paths, slot values) once per open.
    local function learn()
        local vb = vbOf()
        if not vb then return false end
        local sp = pathOf(screen())
        if SP.screen ~= sp then SP.screen, SP.path, SP.slot, SP.cur = sp, {}, {}, nil end
        for i = 0, nchild(vb) - 1 do
            local c = child(vb, i)
            if c then
                local k = keyOf(c)
                if not SP.path[k] then SP.path[k], SP.slot[k] = pathOf(c), saveSlot(c) end
            end
        end
        return true
    end
    -- The box holds only tab's rows, in its order: every child taken out (RemoveChild), the tab's rows added back with
    -- their slot values and their pickers' indices (read just before the add). Returns the keys missing.
    local function switchTo(tab)
        local vb = vbOf()
        if not vb then error("no " .. "VerticalBox_202") end
        learn()
        local cur = {}
        for i = 0, nchild(vb) - 1 do local c = child(vb, i) if c then cur[#cur + 1] = c end end
        for _, c in ipairs(cur) do vb:RemoveChild(c) end
        local missing = {}
        for _, k in ipairs(GROUPS[tab]) do
            local w = find(k)
            if w then
                local pk = pickers(w)
                vb:AddChild(w)
                restoreSlot(w, SP.slot[k])
                for _, p in ipairs(pk) do
                    local now = try(function() return p.w:GetSelectedIndex() end)
                    if now ~= p.i then pcall(function() p.w:SetSelectedOption(p.i) end) end
                end
            else
                missing[#missing + 1] = k
            end
        end
        SP.cur = tab
        local s = screen()
        local sb = s and rootOf(s) and findIn(rootOf(s), "ScrollBox_54")
        if sb then pcall(function() sb:ScrollToStart() end) end
        return missing
    end
    -- All rows back in the game's original order (the spike's way out).
    local function restoreAll()
        local vb = vbOf()
        if not vb or not SP.orig then return end
        local cur = {}
        for i = 0, nchild(vb) - 1 do local c = child(vb, i) if c then cur[#cur + 1] = c end end
        for _, c in ipairs(cur) do vb:RemoveChild(c) end
        for _, k in ipairs(SP.orig) do
            local w = find(k)
            if w then
                local pk = pickers(w)
                vb:AddChild(w)
                restoreSlot(w, SP.slot[k])
                for _, p in ipairs(pk) do if try(function() return p.w:GetSelectedIndex() end) ~= p.i then pcall(function() p.w:SetSelectedOption(p.i) end) end end
            end
        end
        SP.cur = nil
    end
    local function sw(tab, label)
        sstep("spike: switch " .. tab .. " (" .. label .. ")", function()
            local ok, miss = pcall(switchTo, tab)
            local vb = vbOf()
            local got = vb and names(vb) or "?"
            s1(ok and #miss == 0 and got == table.concat(GROUPS[tab], ","), "switch %s (%s): the box holds %s%s", tab, label, got,
                ok and (#miss > 0 and (" missing " .. table.concat(miss, ",")) or "") or (" threw " .. tostring(miss)))
            return after(0.6), 3
        end)
    end
    local function cs() return screen() end
    local function vis(name) local w = find(name) return w and try(function() return w:GetVisibility() end) end
    local function diffShown() local s = cs() return s and str(try(function() return s.MultipleSelectBox_6.SelectedOption end)), s and num(try(function() return s.Diffculty end)) end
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
        sstep("spike: rows attached " .. n, function()
            return function()
                local vb = vbOf()
                if not vb then return false end
                local k = 0
                for i = 0, nchild(vb) - 1 do local c = child(vb, i) if c and keyOf(c):sub(1, 2) == "r-" then k = k + 1 end end
                return k >= 8
            end, 12, "spike open " .. n .. ": CustomGameSettings' rows attached"
        end)
        sstep("spike: settle " .. n, function() return after(1.2), 4 end)
        sstep("spike: learn " .. n, function()
            learn()
            SP.opens = SP.opens + 1
            if not SP.orig then
                SP.orig = {}
                local vb = vbOf()
                for i = 0, nchild(vb) - 1 do local c = child(vb, i) if c then SP.orig[#SP.orig + 1] = keyOf(c) end end
                say("SPIKE order %d children: %s", #SP.orig, table.concat(SP.orig, ","))
            end
        end)
    end
    local function closeScreen(label)
        click("CONFIRM spike " .. label, function() return prop(cs(), "Create_3") end)
        click("Back spike " .. label, function() return prop(cs(), "Back") end)
        sstep("spike: closed " .. label, function() return function() return cs() == nil end, 10, "spike screen closed " .. label end)
    end

    -- ------------------------------------------------------------ open 1: S3 first (the stock layout), then S1
    openScreen(1)
    configure("spike 1")
    sstep("spike: S3 measure", function()
        local s = cs()
        local root = s and rootOf(s)
        local sb = root and findIn(root, "ScrollBox_54")
        local rb = sb and absR(sb)
        local scale = try(function() return StaticFindObject("/Script/UMG.Default__WidgetLayoutLibrary"):GetViewportScale(s) end) or 0
        local vsz = try(function() local v = StaticFindObject("/Script/UMG.Default__WidgetLayoutLibrary"):GetViewportSize(s) return { x = v.X, y = v.Y } end)
        local h = {}
        local vb = vbOf()
        for i = 0, nchild(vb) - 1 do
            local c = child(vb, i)
            local r = c and absR(c)
            if c then h[keyOf(c)] = r and (r.b - r.t) or 0 end
        end
        local parts = {}
        local per = {}
        for _, t in ipairs(ORDER) do
            local sum = 0
            for _, k in ipairs(GROUPS[t]) do sum = sum + (h[k] or 0) end
            per[t] = sum
            parts[#parts + 1] = string.format("%s=%.0f", t, sum)
        end
        -- The 2x7 grid of 84x62 cards (canvas units) with an 8-unit gap, in desktop pixels; and ENEMIES with the grid in
        -- place of the cards' row (Overlay_738) and without the Other enemies row (story 22 removes it).
        local grid = (2 * 62 + 8) * scale
        local enemiesGrid = per.ENEMIES - (h["Overlay_738"] or 0) - (h["r-other"] or 0) + grid
        local box = rb and (rb.b - rb.t) or 0
        local bar = 40 * scale -- the tab bar (theme.tabs: about 40 units with the plate's padding)
        local fits = {}
        for _, t in ipairs(ORDER) do fits[#fits + 1] = string.format("%s:%s", t, per[t] + bar <= box and "fits" or "scrolls") end
        say("SPIKE S3 viewport=%sx%s scale=%.3f box=%.0f bar=%.0f %s grid=%.0f enemies-with-grid=%.0f (%s) %s",
            tostring(vsz and math.floor(vsz.x)), tostring(vsz and math.floor(vsz.y)), scale, box, bar, table.concat(parts, " "),
            grid, enemiesGrid, enemiesGrid + bar <= box and "fits" or "scrolls", table.concat(fits, " "))
        local rows = {}
        for _, k in ipairs(SP.orig or {}) do rows[#rows + 1] = string.format("%s=%.0f", k, h[k] or -1) end
        say("SPIKE S3 rows %s", table.concat(rows, " "))
    end)
    shot("spike-stock")

    -- S1: the four tabs in turn, the game's own state carried across.
    sw("MATCH", "first")
    shot("spike-match")
    click("Difficulty next (re-added)", function() return prop(prop(cs(), "MultipleSelectBox_6"), "Button") end)
    sstep("spike: picker works", function()
        local opt, d = diffShown()
        s1(opt == "Hard" and d == 1, "a real click on the re-added Difficulty picker: %s / %s (want Hard / 1)", tostring(opt), tostring(d))
    end)
    click("Difficulty prev (re-added)", function() return prop(prop(cs(), "MultipleSelectBox_6"), "Button_60") end)
    sw("WORLD", "Nightmare while away")
    setDiff("on WORLD", "Nightmare")
    sw("ENEMIES", "Overlay_12")
    sstep("spike: Nightmare collapses Overlay_12", function()
        local v = vis("Overlay_12")
        s1(v == 1, "Nightmare set while Overlay_12 was detached: the game collapsed it (visibility %s, want 1)", tostring(v))
    end)
    shot("spike-nightmare")
    setDiff("on ENEMIES", "Normal")
    sstep("spike: Normal shows Overlay_12", function()
        local v = vis("Overlay_12")
        s1(v ~= 1 and v ~= 2, "Normal on ENEMIES: Overlay_12 shown again (visibility %s)", tostring(v))
    end)
    sw("MATCH", "Difficulty after")
    sstep("spike: MATCH shows Normal", function()
        local opt, d = diffShown()
        s1(opt == "Normal" and d == 2, "MATCH shows the game's Difficulty after the handler ran while it was detached: %s / %s", tostring(opt), tostring(d))
    end)
    -- Disable Playable Enemy (CheckBox_4, in a row kept out of every tab) set while ENEMIES is away: Overlay_14's
    -- CheckBox_1 is hidden by the game, and shown again after.
    sstep("spike: playable before", function()
        local s = cs()
        SP.never = s and try(function() return s.NeverSpawnPlayableEnemy end)
        SP.cb1 = s and try(function() return s.CheckBox_1:GetVisibility() end)
        say("SPIKE playable NeverSpawnPlayableEnemy=%s CheckBox_1 visibility=%s", tostring(SP.never), tostring(SP.cb1))
        drive("Disable Playable Enemy on (handler, ENEMIES away)", function(x) x[H_PLAYABLE](x, true) end)
        return after(0.6), 3
    end)
    sw("ENEMIES", "Disable Playable Enemy")
    sstep("spike: playable on", function()
        local s = cs()
        local v = s and try(function() return s.CheckBox_1:GetVisibility() end)
        local n = s and try(function() return s.NeverSpawnPlayableEnemy end)
        s1(n == true and v ~= SP.cb1, "Disable Playable Enemy set while Overlay_14 was detached: NeverSpawnPlayableEnemy %s, CheckBox_1 visibility %s (was %s)", tostring(n), tostring(v), tostring(SP.cb1))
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
    sw("WORLD", "presets")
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
        drive("save " .. PREFIX .. "A", function(s)
            local before = #presetNames(s)
            local okN = pcall(function() s.PresetName = PREFIX .. "A" end)
            if not okN or str(s.PresetName) ~= PREFIX .. "A" then s[H.TEXT](s, FText(PREFIX .. "A")) end
            s[H.SAVE](s)
            if #presetNames(s) ~= before + 1 then error("the game's preset count didn't grow") end
        end)
        return after(0.6), 3
    end)
    sstep("spike: None", function() drive("select None", function(s) selectAt(s, 0, "None") end) return after(0.6), 3 end)
    setDiff("after None", "Normal")
    sw("SURVIVAL", "select")
    sstep("spike: select A", function()
        drive("select " .. PREFIX .. "A", function(s)
            local pos
            for i, nm in ipairs(presetNames(s)) do if nm == PREFIX .. "A" then pos = i end end
            if not pos then error("no preset " .. PREFIX .. "A") end
            selectAt(s, pos, PREFIX .. "A")
        end)
        return after(0.6), 3
    end)
    sw("MATCH", "preset shown")
    sstep("spike: MATCH shows the preset", function()
        local opt, d = diffShown()
        s1(opt == "Hard" and d == 1, "a preset selected while MATCH was away: MATCH shows its Difficulty %s / %s (want Hard / 1)", tostring(opt), tostring(d))
    end)
    shot("spike-preset")
    sw("ENEMIES", "update")
    sstep("spike: update", function()
        local n0 = #presetNames(cs() or {})
        local ok = drive("update " .. PREFIX .. "A", function(s) s[H_UPDATE](s) end)
        s1(ok and #presetNames(cs()) == n0, "UPDATE with ENEMIES shown: the game's handler ran, %d presets", #presetNames(cs()))
        return after(0.6), 3
    end)
    sw("WORLD", "delete")
    sstep("spike: delete", function()
        local ok = drive("delete " .. PREFIX .. "A", function(s) if not deletePreset(s, PREFIX .. "A") then error("no preset " .. PREFIX .. "A") end end)
        local left = false
        for _, nm in ipairs(presetNames(cs())) do if nm == PREFIX .. "A" then left = true end end
        s1(ok and not left, "DELETE with WORLD shown: %sA gone", PREFIX)
        return after(0.6), 3
    end)
    setDiff("back to stock", "Normal")
    -- CONFIRM hides the panel; CONFIGURE shows it again with the same tab; a forced garbage collection.
    click("CONFIRM spike S1", function() return prop(cs(), "Create_3") end)
    configure("spike S1 again")
    sstep("spike: after CONFIGURE", function()
        local vb = vbOf()
        s1(vb ~= nil and names(vb) == table.concat(GROUPS.WORLD, ","), "CONFIRM then CONFIGURE: the box still holds WORLD (%s)", vb and names(vb) or "?")
        pcall(function() StaticFindObject("/Script/Engine.Default__KismetSystemLibrary"):CollectGarbage() end)
        return after(1.5), 4
    end)
    sstep("spike: after GC", function()
        local lost = {}
        for _, k in ipairs(SP.orig or {}) do if not find(k) then lost[#lost + 1] = k end end
        SP.gcLost = SP.gcLost + #lost
        s1(#lost == 0, "a forced garbage collection with MATCH, ENEMIES, SURVIVAL and the hidden rows detached: lost %d (%s)", #lost, table.concat(lost, ","))
    end)
    for _, t in ipairs(ORDER) do sw(t, "after GC") end
    sw("MATCH", "picker after GC")
    click("Difficulty next (after GC)", function() return prop(prop(cs(), "MultipleSelectBox_6"), "Button") end)
    sstep("spike: picker after GC", function()
        local opt, d = diffShown()
        s1(opt == "Hard" and d == 1, "a real click on the Difficulty picker after the collection: %s / %s", tostring(opt), tostring(d))
    end)
    click("Difficulty prev (after GC)", function() return prop(prop(cs(), "MultipleSelectBox_6"), "Button_60") end)

    -- ------------------------------------------------------------ S2: the cards in two rows (open 1, ENEMIES)
    sw("ENEMIES", "S2")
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
            for i = 0, nchild(esb) - 1 do local c = child(esb, i) if c then SP.cards[#SP.cards + 1] = { path = pathOf(c), slot = saveSlot(c) } end end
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
        local root = s and rootOf(s)
        local sb = root and findIn(root, "ScrollBox_54")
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
                if valid(c) then esb:AddChild(c) restoreSlot(c, e.slot) end
            end
        end)
        local back = esb and nchild(esb) or 0
        say("SPIKE S2 answer=%s re-parent=%s click=%s focus=%s tooltip=%s hover=%s card=%s put-back=%s (%d cards in ENEMYSLOTBOX)",
            tostring(SP.s2 == "ok" and SP.s2click and SP.s2focus and SP.s2tip == "W_ToolTip_EnemySelect_C" and SP.s2hover),
            tostring(SP.s2), tostring(SP.s2click), tostring(SP.s2focus), tostring(SP.s2tip), tostring(SP.s2hover), tostring(SP.s2size),
            ok and "ok" or tostring(err), back)
        return after(0.6), 3
    end)

    -- ------------------------------------------------------------ S5: how soon a 33 ms poll sees Slate focus move
    sw("MATCH", "S5")
    sstep("spike: S5", function()
        local s = cs()
        local b = s and prop(s, "Create_3")
        local m = POP.card("meek")
        if not b then SP.s5 = "no CONFIRM button" return end
        SP.focusPath = pathOf(b)
        local t0 = os.clock()
        pcall(function() b:SetKeyboardFocus() end)
        local seen, polls = nil, 0
        local h
        local okL, res = pcall(LoopInGameThreadWithDelay, 33, function()
            polls = polls + 1
            local f = try(function() return StaticFindObject(SP.focusPath):HasKeyboardFocus() end)
            if f == true and not seen then seen = os.clock() - t0 end
            if (seen or polls > 30) and h then pcall(CancelDelayedAction, h) h = nil end
        end)
        if okL then h = res end
        SP.s5poll = function() return seen, polls end
        return function() return seen ~= nil or polls > 30 end, 3, "spike: S5 poll"
    end)
    sstep("spike: S5 key", function()
        -- A real Down from CONFIRM: where Slate moves focus, read on the next polls.
        local s = cs()
        SP.s5before = s and try(function() return prop(s, "Create_3"):HasKeyboardFocus() end)
        SP.s5req = request("key DOWN")
        SP.s5t = os.clock()
        return function() return SP.s5req() end, 10, "spike: S5 Down"
    end)
    sstep("spike: S5 after", function()
        local s = cs()
        local still = s and try(function() return prop(s, "Create_3"):HasKeyboardFocus() end)
        local seen, polls
        if SP.s5poll then seen, polls = SP.s5poll() end
        say("SPIKE S5 answer=%s first-seen=%s ms polls=%d (33 ms loop) CONFIRM focus before Down=%s after=%s",
            tostring(seen ~= nil and seen * 1000 <= 100), seen and string.format("%.0f", seen * 1000) or "never", polls or 0,
            tostring(SP.s5before), tostring(still))
    end)

    -- ------------------------------------------------------------ S4: keys and typing on the open screen
    sstep("spike: S4 arm", function()
        local armFn, countFn = _G["Nucleus_TabKeysArm"], _G["Nucleus_TabKeysCount"]
        if type(armFn) ~= "function" or type(countFn) ~= "function" then SP.s4arm = "no natives" return end
        local ok, res, why = pcall(function()
            local s = cs()
            local cls = StaticFindObject("/Script/CommonInput.CommonInputSubsystem")
            local pcon = StaticFindObject("/Script/Engine.Default__GameplayStatics"):GetPlayerController(s:GetWorld(), 0)
            local sub = StaticFindObject("/Script/Engine.Default__SubsystemBlueprintLibrary"):GetLocalPlayerSubsystem(pcon, cls)
            local h = _G["Nucleus_Ref"](sub:GetAddress())
            local a, b = armFn(h)
            pcall(_G["Nucleus_Free"], h)
            return a, b
        end)
        SP.s4arm = ok and tostring(res) .. (why and (" " .. tostring(why)) or "") or tostring(res)
        local p, n = countFn()
        SP.k0 = { tonumber(p) or 0, tonumber(n) or 0 }
        say("SPIKE arm %s (prev %s next %s)", SP.s4arm, tostring(p), tostring(n))
    end)
    click("focus a row (S4)", function() return prop(prop(cs(), "MultipleSelectBox_6"), "Button") end)
    click("Difficulty prev (S4)", function() return prop(prop(cs(), "MultipleSelectBox_6"), "Button_60") end)
    req("Q (S4)", function() return "key Q" end, 0.6)
    req("E (S4)", function() return "key E" end, 0.6)
    req("E again (S4)", function() return "key E" end, 0.6)
    sstep("spike: S4 counts", function()
        local p, n = _G["Nucleus_TabKeysCount"]()
        SP.k1 = { (tonumber(p) or 0) - SP.k0[1], (tonumber(n) or 0) - SP.k0[2] }
        SP.k0 = { tonumber(p) or 0, tonumber(n) or 0 }
    end)
    -- The preset name: a real click gives the EditableText keyboard focus; Q is typed there (and still counted, so
    -- core's typing rule has to drop it).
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
        local p, n = _G["Nucleus_TabKeysCount"]()
        SP.k2 = (tonumber(p) or 0) - SP.k0[1]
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
        SP.esc2 = { open = s ~= nil, backs = SP.backs }
        local function e(x) return x and string.format("screen=%s panel=%s back-handler=%d", x.open and "open" or "closed", tostring(x.panel), x.backs) or "?" end
        say("SPIKE S4 answer=%s arm=%s Q/E counted prev=%d next=%d (want 1, 2) | name box focus=%s (any text box focused: %s) Q typed '%s' counted=%d | Escape with CONFIGURE open (panel %s): %s | Escape with it closed: %s | gamepad B and LB/RB: not in the VM",
            tostring((SP.k1 and SP.k1[1] == 1 and SP.k1[2] == 2 and SP.typingFocus == true) or false), tostring(SP.s4arm),
            SP.k1 and SP.k1[1] or -1, SP.k1 and SP.k1[2] or -1, tostring(SP.typingFocus), tostring(SP.typingAny), tostring(SP.typed),
            SP.k2 or -1, tostring(SP.esc0), e(SP.esc1), e(SP.esc2))
    end)
    -- If Escape didn't close it, the screen closes by its Back button.
    sstep("spike: close open 1", function()
        local s = cs()
        if not s then return end
        drive("Back (handler) after S4", function(x) x[H.BACK](x) end)
        return function() return cs() == nil end, 8, "spike: open 1 closed"
    end)

    -- ------------------------------------------------------------ opens 2..10: a switch through every tab each time
    for n = 2, OPENS do
        openScreen(n)
        configure("spike " .. n)
        for _, t in ipairs(ORDER) do sw(t, "open " .. n) end
        if n == OPENS then
            sw("MATCH", "open 10 picker")
            click("Difficulty next (open 10)", function() return prop(prop(cs(), "MultipleSelectBox_6"), "Button") end)
            sstep("spike: open 10 picker", function()
                local opt, d = diffShown()
                s1(opt == "Hard" and d == 1, "open %d: a real click on the re-added Difficulty picker: %s / %s", n, tostring(opt), tostring(d))
            end)
            click("Difficulty prev (open 10)", function() return prop(prop(cs(), "MultipleSelectBox_6"), "Button_60") end)
        end
        sstep("spike: restore " .. n, function() pcall(restoreAll) end)
        closeScreen(tostring(n))
    end
    sstep("spike: S1", function()
        say("SPIKE S1 answer=%s checks=%d failures=%d opens=%d gc-lost=%d (a pure RemoveChild detach; rows re-found by path)",
            tostring(SP.s1.fails == 0 and SP.s1.checks > 0), SP.s1.checks, SP.s1.fails, SP.opens, SP.gcLost)
    end)
end
