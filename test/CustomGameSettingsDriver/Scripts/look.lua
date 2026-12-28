-- CustomGameSettingsDriver's part for UI design system story 5 (Create World in the nucleus look, Nucleus 0.41.0),
-- loaded by main.lua's screen scenario with loadfile (main.lua's screen block is near Lua's 200-locals limit). Returns a
-- function that takes main.lua's helpers and returns { onScreen, themes }, each adding steps. Read back from the live
-- widgets (core's widgets by name and tag, the game's by their widget names):
--   onScreen() on the open CONFIGURE panel (Supplies shown), leaving Supplies shown (game update V8.3.3 story 32: the game's
--     tabs; story 5's TABCENTRE and TABRULE judged core's own bar, which V8.3.3 replaced):
--     FOOTRULE core's rule above the key-hint footer's hints; ROWLOOK a game row in the nucleus look (Item Spawn Probability
--     on Supplies: its title SemiBold, its worn strip off, its picker's arrows in the idle colour), the pointer on a shown
--     arrow (the accent) and off it (idle), keyboard focus on a game row's box on Crew (the band on) and on the tabs (off);
--     on Enemies:
--     GRIDCENTRE the enemy grid's left and right margins within the rows' box equal (within 2 units); TILEFRAME the four
--     text tiles carry no frame; FOCUSLAST keyboard focus on Enemies' last row (ours: Damage Spread's slider) scrolls it
--     into view, wholly inside the body, the body clear of SAVE WORLD PRESET; CARDIMG (UI design system story 31) every
--     game card's image (Image_168) has its brush texture set and is drawn (visible, opacity above 0, a size, not
--     NoDrawType), on Enemies and again in each theme of themes(), with a shot of the tab per theme
--     (sp-screen-theme-enemies-<theme>.png).
--   themes() after the screen closed: CWTHEME, for the player's Theme setting (core's shared variable <core>.ui.theme)
--     nightmare, nucleus and auto in turn, a real START GAME and CONFIGURE, then the game row's title face, the panel's
--     worn background and one of this mod's rows' title face: nightmare the game's look (Medium, the worn panel, the
--     mod's row as the game's), nucleus the nucleus look (SemiBold, flat, the mod's row SemiBold too), auto the game's look since
--     V8.3.3 (story 32: the mod names no theme to core's worldTabs); a shot each; then CONFIRM and Back. The setting is put back.
--   mm() after themes(), on the title menu (UI design system story 6, the combined run): Mod Manager's window opened
--     once from its MANAGE MODS entry, a shot (sp-screen-mm.png) and ESC; MMSHOT lines, or one SKIP MMSHOT line without
--     the entry.
-- CWRESTORE (the owner unloading with the screen open) is not driven here: a hot reload restarts this driver too. Nucleus's
-- unit tests (game_look_test) cover the record and restore.
return function(X)
    local say, check, sstep, after, req, click, shot = X.say, X.check, X.sstep, X.after, X.req, X.click, X.shot
    local screen, rootOf, findIn, prop, try, valid, absR = X.screen, X.rootOf, X.findIn, X.prop, X.try, X.valid, X.absR
    local child, nchild, nameOf, tagOf, TB, Z = X.child, X.nchild, X.nameOf, X.tagOf, X.TB, X.Z
    local CORE, TAG = X.CORE, X.TAG
    local THEME_KEY = CORE:lower() .. ".ui.theme"
    local L = {}

    local function named(n) local s = screen() local r = s and rootOf(s) return r and findIn(r, n) or nil end
    -- canvas units per desktop pixel's inverse: the viewport scale (1080-tall canvas)
    local function scale()
        local s = screen()
        local v = s and try(function() return StaticFindObject("/Script/UMG.Default__WidgetLayoutLibrary"):GetViewportScale(s) end)
        v = tonumber(v)
        return (v and v > 0) and v or 1
    end
    local function face(tb)
        local n = tb and try(function() return tb.Font.FontObject:GetFName():ToString() end)
        return type(n) == "string" and (n:match("^AlumniSans%-(%a+)_Font$") or n) or "?"
    end
    local function res(img) return img and valid(try(function() return img.Brush.ResourceObject end)) or false end
    local function alphaOf(img) return img and tonumber(try(function() return img.ColorAndOpacity.A end)) or -1 end
    local function bgOf(b)
        local c = b and try(function() local x = b.BackgroundColor return { r = x.R, g = x.G, b = x.B, a = x.A } end)
        return c
    end
    local function rect(w) local r = w and absR(w) return (r and r.r > r.l and r.b > r.t) and r or nil end
    local function rs(r) return r and string.format("%.0f,%.0f-%.0f,%.0f", r.l, r.t, r.r, r.b) or "none" end
    local function ruleIn(vb)
        for i = 0, (vb and nchild(vb) or 0) - 1 do
            local c = child(vb, i)
            if c and nameOf(c):find("^" .. CORE .. "GameRule_") then return c end
        end
        return nil
    end
    local function bar() return X.TB.bar() end -- the game's bar (game update V8.3.3 story 32), above the ScrollBox
    local function hintBar()
        local vb1 = named("VerticalBox_1")
        local n = vb1 and nchild(vb1) or 0
        local last = n > 0 and child(vb1, n - 1) or nil
        return last and tagOf(last) == TAG .. "hints" and last or nil
    end
    -- One of the picker's parts (a user widget: walked from its own tree).
    local part
    function part(picker, name)
        local t = picker and prop(picker, "WidgetTree")
        local r = t and prop(t, "RootWidget")
        return r and findIn(r, name) or nil
    end

    -- A drawn arrow of a picker shown on Supplies (the game collapses a picker's arrow at its first and last option), and
    -- its rectangle; nil when none has one.
    local function shownArrow()
        for _, pn in ipairs({ "MultipleSelectBox_2", "MultipleSelectBox_10", "MultipleSelectBox_9", "MultipleSelectBox_8" }) do
            for _, an in ipairs({ "Button", "Button_60" }) do
                local b = part(named(pn), an)
                local r = rect(b)
                if r then return b, r, pn .. "/" .. an end
            end
        end
        return nil
    end

    -- UI design system story 31: every game card keeps its image (Image_168): a brush texture set, drawn (a visible
    -- widget, opacity above 0, a size, not NoDrawType) and no frame on its button. label: the theme or tab in the line.
    function L.cardImages(rows, label)
        local cards, noImg = 0, {}
        for _, row in ipairs(rows or {}) do
            for _, it in ipairs(row) do
                if it.key and not it.key:find("^b%-") then
                    cards = cards + 1
                    local img = prop(it.w, "Image_168")
                    local vis = img and try(function() return img:GetVisibility() end)
                    local a = img and tonumber(try(function() return img.ColorAndOpacity.A end)) or -1
                    local ro = img and tonumber(try(function() return img:GetRenderOpacity() end)) or -1
                    local r = img and rect(img)
                    local draw = img and try(function() return img.Brush.DrawAs end)
                    local sz = r and ((r.r - r.l) * (r.b - r.t)) or 0
                    -- story 36: nothing filled may be drawn over the icon (and the brush must be readable): the card button's resting brush is none (0) or a frame (2, the
    -- game's own Border); a Box, Image or RoundedBox (1, 3, 4) is a fill (Nucleus's flat button style did that)
                    local normal = try(function() return prop(it.w, "Button_48").WidgetStyle.Normal.DrawAs end)
                    -- story 41: the Bat card's own hover handler copies its Hovered brush into Normal while the pointer is on it, so a
                    -- Normal that is the outline-only frame (a RoundedBox with a fully transparent tint) is no fill
                    local normalA = tonumber(try(function() return prop(it.w, "Button_48").WidgetStyle.Normal.TintColor.SpecifiedColor.A end))
                    local filled = normal == nil or normal == 1 or normal == 3 or (normal == 4 and not (normalA ~= nil and normalA == 0)) -- an unreadable brush fails too
                    local ok = img ~= nil and res(img) and vis ~= nil and vis ~= 1 and vis ~= 2 and a > 0 and ro > 0 and sz > 0 and draw ~= 0 and not filled
                    say("CARDIMG %s %s resource=%s vis=%s alpha=%.2f opacity=%.2f drawAs=%s rect=%s normalDrawAs=%s", label, it.key,
                        tostring(img and res(img)), tostring(vis), a, ro, tostring(draw), rs(r),
                        tostring(try(function() return prop(it.w, "Button_48").WidgetStyle.Normal.DrawAs end)))
                    if not ok then noImg[#noImg + 1] = it.key end
                end
            end
        end
        check(cards == 10 and #noImg == 0, "CARDIMG %s: every game card's image brush is set, visible and not covered by a filled button brush (%d cards)%s", label, cards,
            #noImg > 0 and (": missing on " .. table.concat(noImg, " ")) or "")
    end

    -- UI design system story 41: the enemy cards' hover look. Read from each card button's (Button_48) Hovered and Pressed
    -- brushes. mode "polar-night": an outline-only accent frame (RoundedBox, tint alpha 0, outline the Nucleus accent, 2 units);
    -- "nightmare": the game's own brushes (NoDrawType, story 31's stock) and, once a nightmare open has recorded them
    -- (Z.cardStock), equal to those after a live change back (mode "nightmare" again, label live-back).
    local function lin8(h) local c = h / 255 if c <= 0.04045 then return c / 12.92 end return ((c + 0.055) / 1.055) ^ 2.4 end
    -- core's Polar Night accent: N_ACCENT = srgb("#6dd5ed") in Nucleus lua/pkg/ui/theme.lua (not reachable from this Lua state), linear
    local ACCENT = { r = lin8(0x6d), g = lin8(0xd5), b = lin8(0xed) }
    local function brushOf(w, state)
        return try(function()
            local br = prop(w, "Button_48").WidgetStyle[state]
            local t, c = br.TintColor.SpecifiedColor, br.OutlineSettings.Color.SpecifiedColor
            return { draw = tonumber(br.DrawAs), ta = tonumber(t.A), cr = tonumber(c.R), cg = tonumber(c.G), cb = tonumber(c.B), ca = tonumber(c.A),
                width = tonumber(br.OutlineSettings.Width), rt = tonumber(br.OutlineSettings.RoundingType), rx = tonumber(br.OutlineSettings.CornerRadii.X) }
        end)
    end
    local function near(a, b) return a ~= nil and b ~= nil and math.abs(a - b) < 0.01 end
    local function brushStr(b) return b and string.format("draw=%s tintA=%.2f outline=%.3f,%.3f,%.3f,%.2f width=%s rounding=%s radius=%s", tostring(b.draw), b.ta, b.cr, b.cg, b.cb, b.ca, tostring(b.width), tostring(b.rt), tostring(b.rx)) or "unreadable" end
    function L.cardHover(rows, label, mode)
        Z.cardStock = Z.cardStock or {}
        local cards, bad = 0, {}
        for _, row in ipairs(rows or {}) do
            for _, it in ipairs(row) do
                if it.key and not it.key:find("^b%-") then
                    cards = cards + 1
                    local hv, pr = brushOf(it.w, "Hovered"), brushOf(it.w, "Pressed")
                    say("CARDHOV %s %s mode=%s hovered: %s | pressed: %s", label, it.key, mode, brushStr(hv), brushStr(pr))
                    local good = hv ~= nil and pr ~= nil
                    if good and mode == "polar-night" then
                        for _, b in ipairs({ hv, pr }) do
                            good = good and b.draw == 4 and b.ta == 0 and b.width == 2 and near(b.cr, ACCENT.r) and near(b.cg, ACCENT.g) and near(b.cb, ACCENT.b) and b.ca > 0.99 and b.rt == 0 and b.rx == 3 -- FixedRadius, radius 3
                        end
                    elseif good then -- nightmare: the stock brushes, and the same after a restore
                        -- the game's own hover draws a Border (2) on the card under the pointer (the Bat card, where the pointer rests)
                        local own = it.key == "bat" and hv.draw == 2 and pr.draw == 2
                        good = (hv.draw == 0 and pr.draw == 0) or own
                        local was = Z.cardStock[it.key]
                        if label:find("live%-back") then
                            good = good and (own or (was ~= nil and brushStr(was.hv) == brushStr(hv) and brushStr(was.pr) == brushStr(pr)))
                        elseif was == nil and not own then
                            Z.cardStock[it.key] = { hv = hv, pr = pr }
                        end
                    end
                    if not good then bad[#bad + 1] = it.key end
                end
            end
        end
        check(cards == 10 and #bad == 0, "CARDHOV %s: every card's Hovered and Pressed brush is %s (%d cards)%s", label,
            mode == "polar-night" and "the outline-only accent frame (RoundedBox, fill alpha 0, 2 units)" or "the game's own (NoDrawType; equal to the first open's after a live change)",
            cards, #bad > 0 and (": wrong on " .. table.concat(bad, " ")) or "")
    end

    -- UI design system story 36: the cards' images survive the game's garbage collection (the user's host check
    -- 2026-11-30: right when built, grey about a minute later, black after that, back after a theme change). On the
    -- open Enemies tab: CARDIMG, a forced collection (KismetSystemLibrary:CollectGarbage, as `obj gc`), a wait past the
    -- game's own collection interval with a second forced collection, then CARDIMG again and a shot per point.
    L.GC_WAIT = 75
    local function collect()
        return (pcall(function() StaticFindObject("/Script/Engine.Default__KismetSystemLibrary"):CollectGarbage() end))
    end
    -- Real hover on each of the ten cards (the game builds its tooltip on hover; ours replaces it), one shot on the last.
    function L.hover(label)
        for i = 1, 10 do
            req("gc: hover card " .. i .. " " .. label, function()
                local n = 0
                for _, row in ipairs(TB.grid() or {}) do
                    for _, it in ipairs(row) do
                        if it.key and not it.key:find("^b%-") then
                            n = n + 1
                            if n == i then
                                local x, y = X.pointOf(it.w, 0.5, 0.5)
                                if x then return string.format("move %d %d", x, y) end
                            end
                        end
                    end
                end
            end, 1.8)
        end
        shot("screen-cards-" .. label .. "-hover")
    end

    function L.afterGc(label, mode)
        sstep("gc: before " .. label, function()
            L.cardImages(TB.grid(), label .. " before-gc")
            L.cardHover(TB.grid(), label .. " before-gc", mode)
        end)
        shot("screen-cards-" .. label .. "-before-gc")
        L.hover(label)
        sstep("gc: collect " .. label, function()
            check(collect(), "CARDGC %s: the forced collection ran (KismetSystemLibrary:CollectGarbage), waiting %d s", label, L.GC_WAIT)
            return after(L.GC_WAIT), L.GC_WAIT + 15
        end)
        sstep("gc: collect again " .. label, function() collect() return after(2), 6 end)
        sstep("gc: after " .. label, function()
            L.cardImages(TB.grid(), label .. " after-gc")
            L.cardHover(TB.grid(), label .. " after-gc", mode)
        end)
        shot("screen-cards-" .. label .. "-after-gc")
    end

    -- Scenario cardgc (story 36's reproduction): for each Theme setting a real open, CONFIGURE, Enemies, then afterGc; then
    -- one live change of the setting on the open screen (nightmare to nucleus), then afterGc again.
    function L.cardgc()
        local function toEnemies(tag)
            X.configure("cardgc " .. tag)
            X.tabClick("cardgc: to enemies " .. tag, "enemies")
            X.tabIs("cardgc: enemies " .. tag, "enemies", nil)
            sstep("cardgc: settle " .. tag, function() return after(1.5), 4 end)
        end
        local function close(tag)
            click("cardgc CONFIRM " .. tag, function() return prop(screen(), "Create_3") end)
            click("cardgc Back " .. tag, function() return prop(screen(), "Back") end)
            sstep("cardgc: closed " .. tag, function() return function() return screen() == nil end, 10, "screen closed " .. tag end)
        end
        local function setTheme(v)
            sstep("cardgc: theme " .. v, function() ModRef:SetSharedVariable(THEME_KEY, v) say("CWTHEME set %s", v) end)
        end
        sstep("cardgc: read the setting", function() Z.themeWas = try(function() return ModRef:GetSharedVariable(THEME_KEY) end) end)
        for _, v in ipairs({ "auto", "polar-night", "nightmare" }) do
            setTheme(v)
            X.openOnce(1)
            toEnemies(v)
            L.afterGc(v, v == "nightmare" and "nightmare" or "polar-night") -- auto is this mod's choice: the nucleus look
            close(v)
        end
        setTheme("nightmare")
        X.openOnce(2)
        toEnemies("live")
        setTheme("polar-night")
        sstep("cardgc: live settle", function() return after(2), 5 end)
        L.afterGc("live-polar-night", "polar-night")
        setTheme("nightmare")
        sstep("cardgc: live settle back", function() return after(2), 5 end)
        sstep("cardgc: live-back", function()
            L.cardImages(TB.grid(), "live-back")
            L.cardHover(TB.grid(), "live-back", "nightmare")
        end)
        close("live")
        sstep("cardgc: put back", function() ModRef:SetSharedVariable(THEME_KEY, Z.themeWas == nil and "auto" or Z.themeWas) end)
    end

    -- Game update V8.3.3 story 32: the tab bar is the game's (core's worldTabs draws none), so story 5's TABCENTRE and TABRULE
    -- (core's own bar centred, its rule) are gone. The game rows sit in their tab's group: Item Spawn Probability on Supplies,
    -- Start With Radios? on Crew; onScreen starts and ends on Supplies.
    function L.onScreen()
        sstep("look: frame", function()
            local hbar = hintBar()
            local hh, hv = hbar and prop(hbar, "HBox"), hbar and prop(hbar, "VBox")
            local fr, fh = rect(ruleIn(hv)), rect(hh)
            check(fr ~= nil and fh ~= nil and fr.b <= fh.t + 1 and (fr.r - fr.l) >= (fh.r - fh.l) - 2,
                "FOOTRULE a rule above the key-hint footer's hints (rule %s, hints %s)", rs(fr), rs(fh))
            local bg = named("Image_264")
            local title, strip = named("TextBlock_10"), named("Image_26")
            local msb = named("MultipleSelectBox_2")
            local value, arrow = part(msb, "TextBlock_55"), part(msb, "Button")
            local ac = bgOf(arrow)
            Z.lookArrowIdle = ac
            check(not res(bg) and face(title) == "SemiBold" and alphaOf(strip) < 0.01 and face(value) == "Medium" and ac ~= nil and ac.g > 0.5,
                "ROWLOOK Item Spawn Probability in the nucleus look: the panel flat (worn material %s), its title %s, its strip alpha %.2f, its value %s, its arrow %s",
                tostring(res(bg)), face(title), alphaOf(strip), face(value), ac and string.format("%.2f,%.2f,%.2f", ac.r, ac.g, ac.b) or "?")
        end)
        -- the arrows: a real pointer over a shown picker arrow on Supplies (the accent), then away (idle)
        req("look: hover an arrow", function()
            local _, r, which = shownArrow()
            Z.lookArrow = which
            if r then return string.format("move %d %d", math.floor((r.l + r.r) / 2 + 0.5), math.floor((r.t + r.b) / 2 + 0.5)) end
        end, 1)
        sstep("look: arrow check", function()
            local pn, an = tostring(Z.lookArrow):match("^([^/]+)/(.+)$")
            local arrow = pn and part(named(pn), an)
            local ac = bgOf(arrow)
            local hov = arrow and try(function() return arrow:IsHovered() end)
            check(ac ~= nil and ac.r > 0.4 and ac.g < 0.2,
                "ROWLOOK the pointer on a picker arrow (%s): the arrow in the accent (%s, hovered %s)", tostring(Z.lookArrow),
                ac and string.format("%.2f,%.2f,%.2f", ac.r, ac.g, ac.b) or "?", tostring(hov))
        end)
        req("look: hover away", function()
            local r = rect(named("TextBlock_10"))
            if r then return string.format("move %d %d", math.floor((r.l + r.r) / 2 + 0.5), math.floor((r.t + r.b) / 2 + 0.5)) end
        end, 1)
        sstep("look: arrow idle", function()
            local pn, an = tostring(Z.lookArrow):match("^([^/]+)/(.+)$")
            local ac = pn and bgOf(part(named(pn), an))
            check(ac ~= nil and ac.g > 0.5, "ROWLOOK the pointer moved on: the arrow idle again (%s)", ac and string.format("%.2f,%.2f,%.2f", ac.r, ac.g, ac.b) or "?")
        end)
        -- the band: keyboard focus on a game row's control (Start With Radios?, CheckBox_10 in Overlay_16, on Crew)
        X.tabClick("look: to crew", "crew")
        X.tabIs("look: crew", "crew", nil)
        X.TB.inView("Start With Radios?", function() return named("CheckBox_10") end)
        sstep("look: focus a row", function()
            local cb = named("CheckBox_10")
            pcall(function() cb:SetKeyboardFocus() end)
            return after(0.8), 3
        end)
        sstep("look: band check", function()
            local cb = named("CheckBox_10")
            local strip = named("Image_11")
            local focused = try(function() return cb:HasKeyboardFocus() end)
            check(focused == true and alphaOf(strip) > 0.99,
                "ROWLOOK keyboard focus on Start With Radios?'s box: the row's band on (strip alpha %.2f, focused %s)", alphaOf(strip), tostring(focused))
            local tw = TB.tabW("crew") -- the game's tab button (a UButton)
            if tw then pcall(function() tw:SetKeyboardFocus() end) end
            return after(0.8), 3
        end)
        sstep("look: band off", function()
            local strip = named("Image_11")
            check(alphaOf(strip) < 0.01, "ROWLOOK focus moved to the tabs: the band off (strip alpha %.2f)", alphaOf(strip))
        end)
        X.tabClick("look: to enemies", "enemies")
        X.TB.top("look: enemies")
        X.tabIs("look: enemies", "enemies", function()
            local rows, why, _, g = TB.grid()
            local gr, vr = rect(g), rect(X.vbOf())
            local sc = scale()
            local ml, mr = (gr and vr) and (gr.l - vr.l) / sc or -1, (gr and vr) and (vr.r - gr.r) / sc or -1
            check(gr ~= nil and vr ~= nil and ml > 2 and math.abs(ml - mr) <= 2,
                "GRIDCENTRE the enemy grid centred within the rows' width: margins %.1f and %.1f units (grid %s, rows %s)%s", ml, mr, rs(gr), rs(vr),
                why and (" " .. why) or "")
            -- the first card's frame and size
            local first, tiles, bad = nil, 0, {}
            for _, row in ipairs(rows or {}) do
                for _, it in ipairs(row) do
                    if not first and it.key and not it.key:find("^b%-") then first = it end
                end
            end
            local cardBtn = first and prop(first.w, "Button_48")
            local cardRes = cardBtn and try(function() return cardBtn.WidgetStyle.Normal.ResourceObject:GetFName():ToString() end)
            local cr = first and rect(first.w)
            for _, row in ipairs(rows or {}) do
                for _, it in ipairs(row) do
                    if it.key and it.key:find("^b%-") then
                        tiles = tiles + 1
                        -- story 17: the text tiles carry no frame (no card Border)
                        if it.card then bad[#bad + 1] = string.format("%s(framed)", it.key) end
                    end
                end
            end
            check(tiles == 4 and #bad == 0,
                "TILEFRAME the %d text tiles carry no frame (card brush %s, card size %s)%s", tiles, tostring(cardRes), rs(cr),
                #bad > 0 and (": " .. table.concat(bad, " ")) or "")
            L.cardImages(rows, "enemies")
            -- the last row: keyboard focus there scrolls it into view (story 32: Enemies' last row is ours, Damage Spread)
            local b = prop(X.sliderW("spread"), "Bar")
            if b then pcall(function() b:SetKeyboardFocus() end) end
            Z.lastBar = b ~= nil
        end)
        sstep("look: last row in view", function() return after(1.2), 4 end)
        sstep("look: last row check", function()
            -- story 32: Slate scrolls the focused widget (the slider's bar) into view, not its row: our row's padding below the bar
            -- may stay a few pixels past the body's edge (VM, V8.3.3: row 614-647 in a body ending at 645), so the bar is judged;
            -- the preset area with SAVE WORLD PRESET sits above the game's bar since V8.3.3, so the body is clear of it either way
            local row = X.rowW("spread")
            local bar = prop(X.sliderW("spread"), "Bar")
            local sb = named("ScrollBox_54")
            local rr, fr, br = rect(row), rect(bar), rect(sb)
            local save = named("Create_1")
            local sr = save and rect(try(function() return save:GetParent() end))
            local off = sb and tonumber(try(function() return sb:GetScrollOffset() end)) or -1
            local clear = br ~= nil and sr ~= nil and (br.b <= sr.t + 1 or br.t >= sr.b - 1)
            check(Z.lastBar and fr ~= nil and br ~= nil and fr.t >= br.t - 1 and fr.b <= br.b + 1 and clear,
                "FOCUSLAST keyboard focus on Enemies' last row (Damage Spread's slider) scrolls it into view: its bar %s inside the body %s (row %s, offset %s), the body clear of SAVE WORLD PRESET %s",
                rs(fr), rs(br), rs(rr), tostring(off), rs(sr))
            TB.fit("enemies-focused")
            if sb then pcall(function() sb:ScrollToStart() end) end
            return after(0.8), 3
        end)
        shot("screen-grid-focus")
        X.tabClick("look: back to supplies", "supplies")
        X.tabIs("look: supplies again", "supplies", nil)
    end

    -- CWTHEME: the player's Theme setting reaches Create World at each open.
    -- Auto: the game's look since game update V8.3.3 story 7 (CHANGELOG [Unreleased]: "Still gone: Create World's Nucleus look on
    -- Auto"; the mod names no theme to core's worldTabs), so Auto reads as nightmare; the Theme setting polar-night still restyles it.
    local WANT = { nightmare = { face = "Medium", flat = false }, ["polar-night"] = { face = "SemiBold", flat = true }, auto = { face = "Medium", flat = false } }
    function L.themes()
        sstep("theme: read the setting", function()
            Z.themeWas = try(function() return ModRef:GetSharedVariable(THEME_KEY) end)
            say("CWTHEME the setting was %s", tostring(Z.themeWas))
        end)
        for _, v in ipairs({ "nightmare", "polar-night", "auto" }) do
            sstep("theme: set " .. v, function()
                ModRef:SetSharedVariable(THEME_KEY, v)
                say("CWTHEME set %s", v)
            end)
            click("theme START GAME " .. v, function() return prop(X.liveOf(X.MENU_SHORT), X.START) end)
            sstep("theme: open " .. v, function()
                return function() local n = 0 for _ in pairs((TB.homes())) do n = n + 1 end return bar() ~= nil and n >= 6 end, 12, "theme " .. v .. ": the game's bar and our six rows"
            end)
            X.configure("theme " .. v)
            sstep("theme: settle " .. v, function() return after(1.5), 4 end)
            sstep("theme: check " .. v, function()
                local w = WANT[v]
                local title = named("TextBlock_8")
                local bg = named("Image_264")
                local row = X.rowW("enemyDamage")
                local hb = row and prop(row, "HBox")
                local lbl = hb and child(hb, 0)
                local okT = face(title) == w.face and res(bg) == (not w.flat) and face(lbl) == w.face
                check(okT, "CWTHEME %s: the game row's title %s, the panel %s, this mod's row title %s (want %s, %s)",
                    v, face(title), res(bg) and "worn" or "flat", face(lbl), w.face, w.flat and "flat" or "worn")
            end)
            shot("screen-theme-" .. v)
            X.tabClick("theme: to enemies " .. v, "enemies")
            X.tabIs("theme: enemies " .. v, "enemies", function()
                local rows = TB.grid()
                L.cardImages(rows, v)
            end)
            sstep("theme: enemies settle " .. v, function() return after(1.0), 3 end)
            shot("screen-theme-enemies-" .. v)
            -- release 15 polish stories 4 and 19: in each theme, with a custom value on Expedition, Crew and Enemies (no tab may carry
            -- a dot), the described row focused with the help line over the hint bar, and Supplies (next to the selected Enemies)
            -- hovered, one shot each.
            if v ~= "auto" then -- the ticket names Nightmare and Polar Night; auto reads as nightmare here
                X.tabClick("theme: to expedition " .. v, "expedition")
                X.tabIs("theme: expedition " .. v, "expedition")
                X.typeInto("theme cold 50 " .. v, "cold", "50")
                X.tabClick("theme: to crew " .. v, "crew")
                X.tabIs("theme: crew " .. v, "crew")
                X.typeInto("theme revives 3 " .. v, "revives", "3")
                X.tabClick("theme: back to enemies " .. v, "enemies")
                X.tabIs("theme: enemies again " .. v, "enemies")
            end
            X.typeInto("theme ed 40 " .. v, "enemyDamage", "40")
            sstep("theme: focus " .. v, function()
                local b = prop(X.sliderW("enemyDamage"), "Box")
                if b then pcall(function() b:SetKeyboardFocus() end) end
                return after(1.3), 4
            end)
            shot("screen-theme-focus-" .. v)
            if v ~= "auto" then -- the ticket names Nightmare and Polar Night; auto reads as nightmare here
                sstep("theme: no tab dot " .. v, function()
                    local e, c, n, s = TB.badge("expedition"), TB.badge("crew"), TB.badge("enemies"), TB.badge("supplies")
                    check(e == "" and c == "" and n == "" and s == "",
                        "TABNODOT %s: custom Cold, Reinforcement Tokens and Enemy Damage, tab dots Expedition '%s', Crew '%s', Enemies '%s', Supplies '%s'", v, e, c, n, s)
                end)
            end
            sstep("theme: tab hover " .. v, function()
                local x, y = X.pointOf(TB.tabW("supplies"), 0.5, 0.5)
                if not x then say("THEMEDIAG %s: no point on the Supplies tab", v) return end
                return X.request(string.format("move %d %d", x, y)), 40, "pointer on Supplies " .. v
            end)
            sstep("theme: tab hover settle " .. v, function() return after(1.2), 4 end)
            shot("screen-theme-tabhover-" .. v)
            X.typeInto("theme ed back " .. v, "enemyDamage", "")
            if v ~= "auto" then -- the ticket names Nightmare and Polar Night; auto reads as nightmare here
                X.tabClick("theme: to expedition back " .. v, "expedition")
                X.tabIs("theme: expedition back " .. v, "expedition")
                X.typeInto("theme cold back " .. v, "cold", "")
                X.tabClick("theme: to crew back " .. v, "crew")
                X.tabIs("theme: crew back " .. v, "crew")
                X.typeInto("theme revives back " .. v, "revives", "")
                X.tabClick("theme: to enemies back " .. v, "enemies")
                X.tabIs("theme: enemies back " .. v, "enemies")
            end
            -- story 36: the cards keep their images through a hover and a collection (polar-night: the theme whose restyler once drew over them)
            if v == "polar-night" then X.TB.top("theme: before gc " .. v) L.afterGc("theme-polar-night", "polar-night") end
            click("theme CONFIRM " .. v, function() return prop(screen(), "Create_3") end)
            click("theme Back " .. v, function() return prop(screen(), "Back") end)
            sstep("theme: closed " .. v, function() return function() return screen() == nil end, 10, "screen closed theme " .. v end)
        end
        sstep("theme: put back", function()
            ModRef:SetSharedVariable(THEME_KEY, Z.themeWas == nil and "auto" or Z.themeWas)
            say("CWTHEME the setting back to %s", tostring(Z.themeWas))
        end)
    end

    -- UI design system story 6 (the combined run): with Mod Manager installed, its window opened once from the title
    -- menu's MANAGE MODS entry for a shot next to Create World's (sp-screen-mm.png), then ESC; without the entry one
    -- SKIP line (not a failure). The entry is found again in each step (no widget kept across steps).
    local MM_LABEL = "MANAGE MODS"
    local function mmEntry()
        local mm = X.liveOf(X.MENU_SHORT)
        local vb = mm and prop(mm, "VerticalBox_104")
        for i = 0, (vb and nchild(vb) or 0) - 1 do
            local c = child(vb, i)
            local t = c and try(function() return c.ButtonText:GetText():ToString() end)
            if t == MM_LABEL then return c end
        end
        return nil
    end
    function L.mm()
        sstep("mm: the entry", function()
            Z.mmShot = mmEntry() ~= nil
            if not Z.mmShot then say("SKIP MMSHOT the title menu has no %s entry (Mod Manager not installed?); no sp-screen-mm.png", MM_LABEL) end
        end)
        sstep("mm: open", function()
            if not Z.mmShot then return end
            local r = rect(mmEntry())
            if not r then Z.mmShot = false say("SKIP MMSHOT the %s entry has no box on screen", MM_LABEL) return end
            say("MMSHOT opening Mod Manager from %s", MM_LABEL)
            return X.request(string.format("click %d %d", math.floor((r.l + r.r) / 2 + 0.5), math.floor((r.t + r.b) / 2 + 0.5))), 40, "click " .. MM_LABEL
        end)
        sstep("mm: settle", function() if Z.mmShot then return after(2.5), 6 end end)
        sstep("mm: shot", function() if Z.mmShot then return X.request("shot screen-mm"), 30, "screenshot screen-mm" end end)
        sstep("mm: close", function() if Z.mmShot then return X.request("key ESCAPE"), 40, "ESC on Mod Manager" end end)
        sstep("mm: closed", function() if Z.mmShot then return after(1.5), 4 end end)
        sstep("mm: done", function()
            if Z.mmShot then say("MMSHOT sp-screen-mm.png taken; ESC sent (the window back to the menu: %s)", tostring(mmEntry() ~= nil)) end
        end)
    end
    return L
end
