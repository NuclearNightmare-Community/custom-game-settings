-- Unit tests for Scripts/rows.lua (story 7): the pure data (labels and ranges against mod.json and knobs.lua, the
-- tooltips' line and byte limits, the defaults per difficulty and an unknown index), and every row of the story's I/O
-- matrix on a fake core.ui wired to the real presets.lua over a fake CreateServer_C (open, drag or type, clear,
-- Difficulty and Classified changes, preset select, None, reopen, a throwing callback), plus core calls that fail.
-- Story 22: the four enemy tiles in ENEMYSLOTBOX and the grid over it; no Other enemies row.
-- Run from the repo root:  texlua test/unit/rows_test.lua
local ROOT = (arg and arg[0] or ""):match("^(.*)[/\\]test[/\\]unit[/\\][^/\\]+$") or "."
package.path = ROOT .. "/test/unit/?.lua;" .. ROOT .. "/Scripts/?.lua;" .. package.path
local F = require("fakeue")
local J = require("json")
local H = F.harness("rows_test")
local ok, eq = H.ok, H.eq
local rows = require("rows")
local knobs = require("knobs")
local presets = require("presets")
local HDR = "# CustomGameSettings world presets, format 2\n"
local FILE = "C:/nn/copy/_userdir/Saved/SaveGames/CustomGameSettings_WorldPresets.txt"
local ENEMY = {}
for _, r in ipairs(knobs.ROWS) do ENEMY[#ENEMY + 1] = "dmg." .. r end

-- ---------------------------------------------------------------- pure data
do
    -- Story 16: the seven knob rows only (the per-enemy rows moved into the popup); story 22: no Other enemies row.
    eq(#rows.ORDER, 7, "7 slider rows")
    eq(table.concat(rows.ORDER, ","), "enemyDamage,spread,revives,classifiedTokens,classifiedTokensMax,cold,frostbite", "the knob rows, in the screen's order (story 12's two right after Reinforcement Tokens)")
    eq(rows.ROWS_DECLARED, 7, "7 rows declared: the knob rows (story 22: no Other enemies row)")
    local f = assert(io.open(ROOT .. "/mod.json", "r"))
    local m = J.decode(f:read("a"))
    f:close()
    local slidersOnly, kills = {}, {}
    for _, k in ipairs(m.settings.__keys) do
        if k:match("^kill%.") then kills[#kills + 1] = k else slidersOnly[#slidersOnly + 1] = k end
    end
    local ALLKEYS = {}
    for _, k in ipairs(rows.ORDER) do ALLKEYS[#ALLKEYS + 1] = k end
    for _, k in ipairs(ENEMY) do ALLKEYS[#ALLKEYS + 1] = k end
    eq(table.concat(slidersOnly, ","), table.concat(ALLKEYS, ","), "mod.json's settings order: the knob rows, then the per-enemy damage (boxes aside)")
    -- story 22: the tile labels: 1 to 64 bytes, at most one line break, upper case like the game's card names
    for key, l in pairs(rows.TILE_LABEL) do
        local _, nl = l:gsub("\n", "")
        ok(#l >= 1 and #l <= 64 and nl <= 1 and l == l:upper() and not l:find("[\0-\9\11-\31]"), key .. ": tile label 1..64 bytes, at most one line break", l)
    end
    eq(table.concat(kills, ","), table.concat(rows.KILL_KEYS, ","), "the boxes are mod.json's kill.* settings, in order")
    for _, key in ipairs(rows.KILL_KEYS) do
        eq(rows.LABELS[key], m.settings[key].label, key .. ": label = mod.json's")
        local tip = rows.KILL_TIP[key]
        ok(type(tip) == "string" and #tip <= 512 and not tip:find("[\0-\9\11-\31]"), key .. ": tooltip 1..512 bytes of plain text")
        local e = rows.ENEMY[key:match("^kill%.(.+)$")]
        ok(tip:find("Ticked: every " .. e .. " ", 1, true), key .. ": tooltip names the enemy", tip)
    end
    eq(rows.KILL_TIP["kill.meek"], "Ticked: every Meek grab kills (the game's execution), whatever Enemy Damage, this row's % and Health.\nUnticked: Custom Game Settings' rules; a grab still kills when its hit would.", "the grab tooltip text")
    eq(rows.KILL_TIP["kill.slugQueen"], "Ticked: every Slug Queen finisher grab kills, whatever Enemy Damage, this row's % and Health.\nUnticked: the grab takes the scaled hit and kills only when that hit does.", "the boss tooltip text")
    for _, key in ipairs(ALLKEYS) do -- the popup reuses the per-enemy help (story 16)
        local s, k = m.settings[key], knobs.BY_KEY[key]
        eq(rows.LABELS[key], s.label, key .. ": label = mod.json's")
        ok(k and k.min == s.min and k.max == s.max and k.step == s.step, key .. ": knobs.lua's range and step = mod.json's")
        local help = rows.HELP[key]
        ok(type(help) == "string" and #help >= 1 and #help <= rows.MAX_HELP_BYTES, key .. ": help 1..512 bytes", #help)
        local _, nl = help:gsub("\n", "")
        ok(nl + 1 <= rows.MAX_HELP_LINES, key .. ": help at most 8 lines", nl + 1)
        ok(not help:find("[\0-\9\11-\31]"), key .. ": help is plain text (newline the only control byte)")
        ok(#rows.LABELS[key] <= rows.MAX_LABEL, key .. ": label at most 64 bytes")
        local range = ("Range %s-%s"):format(rows.num(k.min), rows.num(k.max))
        ok(help:find(range, 1, true), key .. ": help names the range " .. range, help)
        if key:match("^dmg%.") then
            ok(help:find("Empty = 100.", 1, true), key .. ": help says Empty = 100")
        elseif key == "classifiedTokens" then
            ok(help:find("Default: 0 on every difficulty.", 1, true) and help:find("Empty = 0 (the game gives none).", 1, true), key .. ": help says Default 0 and Empty = 0", help)
        elseif key == "classifiedTokensMax" then
            ok(help:find("Default: no cap.", 1, true) and help:find("Empty = no cap.", 1, true), key .. ": help says Default no cap and Empty = no cap", help)
        elseif key == "revives" then
            ok(help:find("Empty = follow Classified Minimum.", 1, true) and not help:find("follow Difficulty", 1, true), key .. ": help says Empty = follow Classified Minimum")
        else
            ok(help:find("Empty = follow Difficulty.", 1, true), key .. ": help says Empty = follow Difficulty")
        end
    end
    ok(rows.HELP.frostbite:find("in steps of 0.5", 1, true), "frostbite: the 0.5 step named")
    ok(rows.HELP.enemyDamage:find("Nightmare 100, Hard 50, Normal 25, Easy 17", 1, true), "enemyDamage: defaults per difficulty")
    ok(rows.HELP.cold:find("Nightmare 200, Hard 133, Normal 100, Easy 50", 1, true), "cold: defaults per difficulty")
    ok(rows.HELP.revives:find("Nightmare 2, Hard 4, Normal 6, Easy 8", 1, true), "revives: defaults per Classified Minimum")
    ok(rows.HELP["dmg.meek"]:find("execution 100", 1, true) and rows.HELP["dmg.stalker"]:find("execution 100", 1, true), "Meek and Stalker: execution 100")
    ok(rows.HELP["dmg.leech"]:find("25 on every", 1, true) and rows.HELP["dmg.monster"]:find("45 on every", 1, true), "Leech 25, Playable Enemy 45")
    for _, r in ipairs(knobs.ROWS) do
        local has = rows.HELP["dmg." .. r]:find("Insta-kill box: unticked on every difficulty.", 1, true) ~= nil
        eq(has, knobs.IS_KILL_ROW[r] == true, "dmg." .. r .. ": the Insta-kill help line only in a row with a box")
    end
    for _, key in ipairs(rows.ORDER) do ok(not key:lower():find("infection"), "no Infection Chance row: " .. key) end
end
do -- the defaults per difficulty (EDiffculty 0..3 = Nightmare, Hard, Normal, Easy)
    local WANT = { [0] = { 100, 200, 2 }, [1] = { 50, 133, 4 }, [2] = { 25, 100, 6 }, [3] = { 17, 50, 8 } }
    for i = 0, 3 do
        local d, problems = rows.defaults(i, i)
        eq(#problems, 0, "index " .. i .. ": no problem")
        eq(d.enemyDamage, WANT[i][1], "index " .. i .. ": enemyDamage")
        eq(d.cold, WANT[i][2], "index " .. i .. ": cold = round(200 / divisor)")
        eq(d.revives, WANT[i][3], "index " .. i .. ": revives by Classified Minimum")
        eq(d.spread, 0, "index " .. i .. ": spread 0")
        eq(d.frostbite, 1, "index " .. i .. ": frostbite 1")
        eq(d.classifiedTokens, 0, "index " .. i .. ": classifiedTokens 0")
        eq(d.classifiedTokensMax, 40, "index " .. i .. ": classifiedTokensMax sits at 40 (no cap)")
        for _, k in ipairs(ENEMY) do eq(d[k], 100, "index " .. i .. ": " .. k .. " 100") end
    end
    local d = rows.defaults(0, 3)
    ok(d.enemyDamage == 100 and d.revives == 8, "Difficulty and Classified Minimum are independent")
    for _, bad in ipairs({ 4, -1, 1.5, "2", nil }) do
        local u, problems = rows.defaults(bad, 2)
        ok(u.enemyDamage == 25 and u.cold == 100 and #problems == 1, "unknown Difficulty " .. tostring(bad) .. ": Normal, one problem")
        u, problems = rows.defaults(2, bad)
        ok(u.revives == 6 and #problems == 1, "unknown Classified " .. tostring(bad) .. ": Normal, one problem")
    end
end

-- ---------------------------------------------------------------- the adapter on presets.lua and a fake screen
local W, D, U, P, R, logs, others
local function setup(o)
    o = o or {}
    W = F.new()
    F.install(W)
    D = F.fs()
    U = F.ui()
    logs = {}
    local function say(level, fmt, ...) logs[#logs + 1] = (level == "info" and "" or (level:upper() .. " ")) .. string.format(fmt, ...) end
    local said = {}
    local function warnOnce(k, fmt, ...) if not said[k] then said[k] = true say("warn", fmt, ...) end end
    P = presets.new{ say = say, warnOnce = warnOnce, name = "CustomGameSettings", fs = D,
                     onRows = function(d, cm) if R then R:sync(d, cm) end end }
    others = {}
    R = rows.new{ ui = U, model = P, say = say, warnOnce = warnOnce, levels = presets.levels,
                  onOther = function(key) others[#others + 1] = key end }
    ok(R:watch(), "watch registers")
    P:onLoadMap()
    return R
end
local function count(pat) local n = 0 for _, l in ipairs(logs) do if l:find(pat) then n = n + 1 end end return n end
local function last(pat) local r for _, l in ipairs(logs) do if l:find(pat) then r = l end end return r end
local function sl(key) return U.sliders["s-" .. key] end
local function hints()
    local t = {}
    for _, key in ipairs(rows.ORDER) do t[#t + 1] = tostring(sl(key).hint) end
    return table.concat(t, " ")
end
local function values()
    local t = {}
    for _, key in ipairs(rows.ORDER) do t[#t + 1] = tostring(sl(key).value) end
    return table.concat(t, " ")
end
local ALL_NIL = ("nil "):rep(7):sub(1, -2)
local NORMAL_HINTS = "25 0 6 0 no cap 100 1"
local function writes() local n = 0 for _, l in ipairs(D.log) do if l:find("^write ") then n = n + 1 end end return n end

do -- declare: 7 knob rows with sliders and (story 22) the four enemy tiles in ENEMYSLOTBOX, once
    setup()
    ok(R:declare(), "declare returns true")
    eq(#U.order, 7, "7 rows declared")
    for i, key in ipairs(rows.ORDER) do
        local rh = U.rows["r-" .. key]
        eq(U.order[i], "r-" .. key, "row " .. i .. " is " .. key .. " (creation order = screen order)")
        local o = rh.opts
        eq(o.like, "Overlay_28", key .. ": like the Difficulty row")
        eq(o.label, rows.LABELS[key], key .. ": label")
        eq(o.help, rows.HELP[key], key .. ": help")
        eq(o.place.container, "VerticalBox_202", key .. ": in the settings list")
        eq(o.place.at, "end", key .. ": at the end of the list, after the game's groups (V8.3.3 story 7)")
        local s, k = sl(key), knobs.BY_KEY[key]
        ok(s and s.row == rh, key .. ": its slider sits in its row")
        ok(s.min == k.min and s.max == k.max and s.step == k.step, key .. ": the slider's range and step are knobs.lua's")
        eq(s.value, nil, key .. ": Default at declare")
    end
    for _, r in ipairs(ENEMY) do eq(U.rows["r-" .. r], nil, r .. ": no inline row (story 16: the popup)") end
    eq(next(U.boxes), nil, "no inline Insta-kill box (story 16: the popup)")
    eq(U.rows["r-other"], nil, "story 22: no Other enemies row")
    local want = { leech = "LEECH", infectedDog = "INFECTED\nDOG", infectedPlayer = "INFECTED\nPLAYER", monster = "PLAYABLE\nENEMY" }
    local order = {}
    for _, c in ipairs(U.calls) do if c == "button.create" then order[#order + 1] = c end end
    eq(#order, 4, "four tiles created")
    for _, key in ipairs({ "leech", "infectedDog", "infectedPlayer", "monster" }) do
        local b = U.buttons["b-" .. key]
        ok(b and b.row == nil and b.place.host == "createServer" and b.place.container == "ENEMYSLOTBOX" and b.place.at == "end",
            key .. ": a tile at the end of the game's card row (ENEMYSLOTBOX)")
        eq(b.label, want[key], key .. ": its tile label")
        eq(b.tooltip, string.upper(rows.ENEMY[key]) .. "\nClick for options", key .. ": its tooltip is the name and Click for options (story 21: nothing custom, no summary)")
    end
    eq(hints(), NORMAL_HINTS, "declare: the hints are Normal's")
    eq(count("^ROWS declared 7$"), 1, "one ROWS declared 7 line")
    eq(U.shown("s-classifiedTokens"), 0, "Tokens per Classified: Default sits at 0")
    eq(U.shown("s-classifiedTokensMax"), 40, "Max Classified Tokens: Default sits at the max (40)")
    eq(sl("classifiedTokensMax").hint, "no cap", "Max Classified Tokens: the hint says no cap")
    local n = #U.calls
    ok(R:declare(), "declare again: true")
    eq(#U.calls, n, "declare again: no core call")
end

do -- story 16 (story 22: the tiles): the four enemies' buttons open the popup (onOther) and their tooltips follow the model
    setup()
    R:declare()
    U.press("b-leech")
    U.press("b-monster")
    eq(table.concat(others, ","), "leech,monster", "a click: onOther(key)")
    P.rows["dmg.leech"] = 150
    local before = #U.calls
    R:refreshOther()
    eq(U.buttons["b-leech"].tooltip, "LEECH\nDamage 150%\nClick for options", "refreshOther: the Leech's name, summary and Click for options")
    eq(#U.calls, before + 1, "refreshOther: only the changed tooltip is set")
    local S = F.screen(W, { "A" })
    D.files[FILE] = HDR .. "0\tA\tdmg.monster=200\n"
    S:open()
    S:select(1)
    eq(U.buttons["b-monster"].tooltip, "PLAYABLE ENEMY\nDamage 200%\nClick for options", "a preset select: the buttons' tooltips follow")
    eq(U.buttons["b-leech"].tooltip, "LEECH\nClick for options", "a preset select: the Leech back to Default (no summary)")
    R.o.onOther = function() error("popup broke") end
    U.press("b-leech")
    eq(count("^ERROR ROWS leech button failed: .*popup broke"), 1, "a throwing onOther: one ERROR")
    U.fails["button.setTooltip"] = true
    P.rows["dmg.leech"] = 50
    R:refreshOther()
    R:refreshOther()
    eq(count("^WARN ROWS the leech button's tooltip could not be set"), 1, "setTooltip fails: one WARN")
    setup()
    U.fails["button.create"] = true
    eq(R:declare(), false, "button.create fails: declare false")
    eq(count("^ERROR ROWS the enemy tiles could not be declared"), 1, "button.create fails: one ERROR")
end

do -- story 16: opened and closed reach the cards (onOpened, onClosed); a throwing one is one ERROR
    setup()
    R:declare()
    local seen = {}
    R.o.onOpened = function(s) seen[#seen + 1] = "opened" end
    R.o.onClosed = function(ev) seen[#seen + 1] = ev end
    U.open(F.tree({ "Overlay_28", "Overlay_738" }))
    U.open(nil, "closed")
    U.open(nil, "lost")
    eq(table.concat(seen, ","), "opened,closed,lost", "opened, closed and lost reach the cards")
    R.o.onOpened = function() error("cards broke") end
    U.open(F.tree({ "Overlay_28", "Overlay_738" }))
    eq(count("^ERROR CARDS opened failed: .*cards broke"), 1, "a throwing onOpened: one ERROR")
end

do -- the matrix: open, drag or type, clear, CustomGameSettings, Classified, preset select, None, reopen
    setup()
    R:declare()
    D.files[FILE] = HDR .. "0\tA\tenemyDamage=17\n"
    local S = F.screen(W, { "A" })
    S.levels[1] = { 1, 1 } -- preset A was saved on Hard, Classified Hard
    S:open()
    U.open(F.tree({ "Overlay_10", "Overlay_28", "Overlay_738", "Overlay_33" }))
    eq(values(), ALL_NIL, "open: every box empty")
    eq(hints(), NORMAL_HINTS, "open on Normal: hints 25 / 0 / 6 / 0 / no cap / 100 / 1")
    ok(count("^WARN") == 0, "open: no WARN", table.concat(logs, " | "))
    local w0 = writes()

    U.input("s-enemyDamage", 61.6) -- a drag
    eq(P.rows.enemyDamage, 62, "drag: the model at the dragged value")
    U.input("s-enemyDamage", 57) -- typed 57 + Enter
    eq(P.rows.enemyDamage, 57, "type 57: P.rows.enemyDamage = 57")
    eq(last("^ROWS change"), "ROWS change enemyDamage=57 rows=enemyDamage=57", "type 57: the log line names the model")
    S:capture()
    eq(P:sessionText(), "enemyDamage=57", "a capture now encodes enemyDamage=57")
    U.input("s-enemyDamage", 999)
    eq(P.rows.enemyDamage, 200, "type 999: clamped to 200")
    U.input("s-enemyDamage", nil)
    eq(P.rows.enemyDamage, nil, "clear: Default")
    eq(last("^ROWS change"), "ROWS change enemyDamage=default rows=", "clear: logged as default")
    eq(writes(), w0, "slider changes never write the sidecar")

    U.input("s-cold", 150)
    S:pick(0) -- Nightmare
    eq(sl("enemyDamage").hint, "100", "Nightmare: Default Enemy Damage hint 100")
    eq(U.shown("s-enemyDamage"), 100, "Nightmare: its slider sits at 100")
    eq(sl("cold").hint, "200", "Nightmare: Cold's hint 200")
    eq(sl("cold").value, 150, "Nightmare: the custom Cold keeps its value")
    eq(P.rows.cold, 150, "Nightmare: the model keeps cold=150")
    eq(sl("revives").hint, "6", "Nightmare: tokens still follow Classified Minimum (Normal)")
    eq(last("^ROWS follow"), "ROWS follow difficulty=0 classified=2 enemyDamage=100 cold=200 revives=6", "the follow line")
    S:pickClassified(3)
    eq(sl("revives").hint, "8", "Classified Easy: Default tokens hint 8")
    eq(sl("enemyDamage").hint, "100", "Classified change: Enemy Damage still Nightmare's")

    S:select(1) -- preset A: enemyDamage=17, saved on Hard
    eq(sl("enemyDamage").value, 17, "select A: the slider shows 17")
    eq(sl("cold").value, nil, "select A: Cold back to Default (the preset's value)")
    eq(sl("cold").hint, "133", "select A: the Default rows follow the preset's Difficulty (Hard)")
    eq(U.shown("s-cold"), 133, "select A: Cold sits at Hard's 133")
    eq(sl("revives").hint, "4", "select A: tokens follow the preset's Classified Minimum")
    local before = values()
    S:select(0)
    eq(values(), before, "select None: the rows unchanged")
    eq(P.rows.enemyDamage, 17, "select None: the model unchanged")

    S:open() -- Back, then open again
    eq(values(), ALL_NIL, "reopen: every row Default")
    eq(hints(), NORMAL_HINTS, "reopen: Normal's hints (the class defaults)")
    U.open(F.tree({ "Overlay_28", "Overlay_738" }))
    eq(hints(), NORMAL_HINTS, "reopen opened: still Normal's")
    eq(count("^WARN"), 0, "the matrix: no WARN")
    eq(count("^ERROR"), 0, "the matrix: no ERROR")
    eq(#U.placed, 0, "an open re-places nothing")
end

do -- a callback that throws: value not written, one log line
    setup()
    R:declare()
    local S = F.screen(W, {})
    S:open()
    P.rows = setmetatable({}, { __newindex = function() error("rows locked") end })
    U.input("s-enemyDamage", 57)
    eq(rawget(P.rows, "enemyDamage"), nil, "throwing body: the value is not written")
    eq(count("^ERROR ROWS enemyDamage change failed: .*rows locked; not written$"), 1, "throwing body: one ERROR line")
    eq(count("^ROWS change"), 0, "throwing body: no change line")
    P.rows = {}
    R:onChange("enemyDamage", 999)
    eq(P.rows.enemyDamage, nil, "out of range from core: not written")
    R:onChange("enemyDamage", "x")
    eq(count("^ERROR ROWS enemyDamage change failed"), 3, "each bad call: one line")
end

do -- unknown difficulty index on the screen: Normal, one WARN
    setup()
    R:declare()
    local S = F.screen(W, {})
    S:open()
    S:pick(7)
    eq(sl("enemyDamage").hint, "25", "Diffculty 7: Normal's hint")
    S:pick(9)
    S.Diffculty = "garbage"
    S:pickClassified(1)
    eq(count("^WARN ROWS Difficulty"), 1, "unknown index: one WARN per Lua state")
    S:pick(2)
    S:pickClassified(7)
    eq(sl("revives").hint, "6", "Minium Classified 7: Normal's tokens hint")
    S:pickClassified(9)
    eq(count("^WARN ROWS Classified Minimum"), 1, "unknown Classified index: its own WARN, once")
end

do -- core calls that fail: logged, never thrown
    setup()
    U.fails["slider.create"] = true
    eq(R:declare(), false, "slider.create fails: declare false")
    eq(count("^ERROR ROWS enemyDamage could not be declared"), 1, "slider.create fails: one ERROR")
    setup()
    R:declare()
    U.fails["slider.setDefault"], U.fails["slider.set"] = true, true
    local S = F.screen(W, {})
    S:open()
    S:pick(0)
    U.open(F.tree({ "Overlay_28" }))
    eq(count("^WARN ROWS enemyDamage default could not be set"), 1, "setDefault fails: one WARN per row")
    eq(count("^WARN ROWS enemyDamage could not be set"), 1, "set fails: one WARN per row")
    eq(count("^ERROR"), 0, "no ERROR (the hooks never see a throw)")
    setup()
    -- onRows itself throwing: presets logs one line per hook call
    P.o.onRows = function() error("rows broke") end
    local S2 = F.screen(W, {})
    S2:open()
    eq(count("^ERROR PRESETS rows update failed: .*rows broke"), 1, "onRows throws: one ERROR from presets")
    -- watch: once per Lua state; a failing watch is one ERROR; a closed or lost event is ignored
    setup()
    ok(R:watch(), "watch again: true")
    eq(#U.watchers, 1, "watch again: still one watcher")
    R:declare()
    S2 = F.screen(W, {})
    S2:open()
    S2:pick(0)
    U.open(nil, "closed")
    eq(sl("enemyDamage").hint, "100", "closed: nothing follows")
    U.opened = nil
    local U2 = F.ui()
    U2.fails["game.watch"] = true
    local R2 = rows.new{ ui = U2, model = P, say = function(l, f, ...) logs[#logs + 1] = l:upper() .. " " .. string.format(f, ...) end,
                         warnOnce = function() end, levels = presets.levels }
    eq(R2:watch(), false, "watch fails: false")
    eq(count("^ERROR ROWS could not watch the create%-world screen"), 1, "watch fails: one ERROR")
    local R3 = rows.new{ ui = {}, model = P, say = function(l, f, ...) logs[#logs + 1] = l:upper() .. " " .. string.format(f, ...) end,
                         warnOnce = function() end, levels = presets.levels }
    eq(R3:watch(), false, "no ui.game: false, no throw")
    -- opened itself throwing (levels broken): one ERROR from the watcher
    setup()
    R.o.levels = function() error("levels broke") end
    U.open(F.tree({ "Overlay_738" }))
    eq(count("^ERROR ROWS opened failed: .*levels broke"), 1, "opened throws: one ERROR")
end

do -- game update V8.3.3 story 31: the game's tabs through core's worldTabs: each knob row placed in its tab's group, the key hints
    eq(table.concat(rows.WORLD_TABS, ","), "expedition,crew,enemies,supplies", "the game's four tabs, in the bar's order")
    local per = {}
    for _, key in ipairs(rows.ORDER) do per[rows.ROW_TAB[key]] = (per[rows.ROW_TAB[key]] or "") .. key .. "," end
    eq(per.expedition, "cold,frostbite,", "Expedition: Cold Exposure and Frostbite Damage")
    eq(per.crew, "revives,classifiedTokens,classifiedTokensMax,", "Crew: the three token rows")
    eq(per.enemies, "enemyDamage,spread,", "Enemies: Enemy Damage and Damage Spread")
    eq(per.supplies, nil, "Supplies: none of ours")
    -- the follower and the tree walk are gone
    eq(rows.readTab, nil, "no readTab: no walk for the game's bar")
    eq(rows.WALK_SKIP, nil, "no WALK_SKIP")
    eq(rows.FOLLOW_MS, nil, "no follower interval")
    eq(R.followTab, nil, "no followTab")
    eq(R.startFollow, nil, "no startFollow")
    eq(R.showTab, nil, "no showTab (core shows a row on its tab)")
    -- every row is placed in its game tab's group (place.tab), at the end of VerticalBox_202
    setup()
    R:declare()
    for _, key in ipairs(rows.ORDER) do
        local pl = U.rows["r-" .. key].place
        ok(pl.host == "createServer" and pl.container == "VerticalBox_202" and pl.at == "end" and pl.tab == rows.ROW_TAB[key],
            key .. ": placed { host, container VerticalBox_202, at end, tab = " .. rows.ROW_TAB[key] .. " }")
    end
    ok(U.worldTabs == nil, "declare creates no tab bar (declareWorld does)")
    -- declareWorld: one worldTabs bar and the hint bar at the end of VerticalBox_1, no core game.tabs bar
    ok(R:declareWorld(), "declareWorld: true")
    eq(U.gameTabs, nil, "no core game tab bar is created (the game's own bar is used)")
    ok(U.worldTabs and U.worldTabs.id == "tabs" and type(U.worldTabs.onSelect) == "function" and type(U.worldTabs.onReset) == "function",
        "game.worldTabs.create{ id = 'tabs', onSelect, onReset }")
    eq(U.worldTabsCreates, 1, "one worldTabs create")
    ok(U.rows["r-enemyDamage"].opts.labelAlign == "left" and U.rows["r-cold"].opts.labelAlign == "left", "story 19: the knob rows' labels are left-aligned")
    local hb = U.hintBar
    eq(hb and hb.place.container, "VerticalBox_1", "hints: in VerticalBox_1")
    eq(hb and hb.place.at, "end", "hints: at its end")
    eq(hb and (hb.items[1].key .. " " .. hb.items[1].label), "a SELECT", "hints: A SELECT (B BACK is core's)")
    eq(#(hb and hb.items or {}), 2, "hints: A SELECT and LB/RB TABS before a tab is known")
    eq(count("^TABS declared 4 game tabs hints=true$"), 1, "one TABS declared line")
    ok(R:declareWorld(), "declareWorld again: once per Lua state")
    eq(count("^TABS declared "), 1, "declareWorld again: no second line")
    eq(U.worldTabsCreates, 1, "declareWorld again: no second create")
    -- an open shows the first tab's hints; onSelect follows the player's tabs and never polls
    local screen = F.tree({ "Overlay_28" })
    R:opened(screen)
    eq(count("^TABS select expedition how=open$"), 1, "open: one select line for the first tab")
    eq(R.tab, "expedition", "open: the first tab")
    U.select("crew", "click")
    eq(count("^TABS select crew how=click$"), 1, "a click on Crew: one select line")
    U.select("enemies", "keys")
    eq(count("^TABS select enemies how=keys$"), 1, "Q/E or LB/RB to Enemies: one select line")
    U.select("enemies", "keys")
    eq(count("^TABS select enemies"), 1, "the same tab again: no second line")
    U.select("supplies", "click")
    eq(count("^TABS select supplies how=click$"), 1, "Supplies: one select line")
    eq(R.tab, "supplies", "Supplies shown")
    -- an open reads the tab the game opens on (worldTabs.selected); a failing or unknown read falls back to the first tab
    U.worldSelected = "crew"
    R:opened(screen)
    eq(R.tab, "crew", "open on Crew: the tab read from worldTabs.selected")
    eq(count("^TABS select crew how=open$"), 1, "open on Crew: one select line with the tab read")
    U.fails["game.worldTabs.selected"] = true
    R:opened(screen)
    eq(R.tab, "expedition", "selected fails: the first tab")
    U.fails["game.worldTabs.selected"] = nil
    U.worldSelected = "nonsense"
    R:opened(screen)
    eq(R.tab, "expedition", "selected unknown: the first tab")
    U.worldSelected = nil
    -- a failing worldTabs create: one ERROR, the hint bar still declared
    setup()
    R:declare()
    U.fails["game.worldTabs.create"] = true
    ok(R:declareWorld(), "a failing worldTabs create: the hint bar is still declared")
    eq(count("^ERROR TABS could not be declared: "), 1, "a failing worldTabs create: one ERROR")
    ok(R.tabsH == nil, "a failing worldTabs create: no handle")
    ok(pcall(R.refreshMarks, R), "no handle: refreshMarks does not raise")
    -- a core without game.worldTabs: one ERROR
    setup()
    R:declare()
    U.game.worldTabs = nil
    ok(R:declareWorld(), "no game.worldTabs: the hint bar is still declared")
    eq(count("^ERROR TABS could not be declared: this core has no game.worldTabs$"), 1, "no game.worldTabs: one ERROR naming it")
    -- BACK presses CONFIRM WORLD SETTINGS' own button (Create_3.OnClicked:Broadcast) on the live screen (story 47)
    setup()
    R:declare()
    R:declareWorld()
    local ran = 0
    local handlerRan = 0
    R.o.screen = function() return { [rows.BACK_FN] = function() handlerRan = handlerRan + 1 end,
        Create_3 = { OnClicked = { Broadcast = function() ran = ran + 1 end } } } end
    U.hintBar.back()
    eq(ran, 1, "BACK: CONFIRM WORLD SETTINGS' button click (OnClicked broadcast) ran once")
    eq(handlerRan, 0, "BACK: the Blueprint handler is not called directly (it leaves the START GAME page collapsed)")
    eq(count("^HINTS back$"), 1, "BACK: one HINTS back line")
    R.o.screen = function() return nil end
    U.hintBar.back()
    eq(count("^WARN HINTS BACK failed: the screen is not open$"), 1, "BACK without the screen: one WARN, no throw")
    setup()
    R:declare()
    R:declareWorld()
    R.o.screen = function() return {} end
    U.hintBar.back()
    eq(count("^WARN HINTS BACK failed: CONFIRM WORLD SETTINGS %(Create_3%) not found$"), 1, "BACK without the button: one WARN (warn-once), no throw")
    setup()
    R:declare()
    R:declareWorld()
    R.o.screen = function() return { Create_3 = { OnClicked = { Broadcast = function() error("boom", 0) end } } } end
    ok(pcall(U.hintBar.back), "BACK with a failing broadcast: no throw")
    eq(count("^WARN HINTS BACK failed: boom$"), 1, "BACK with a failing broadcast: one WARN naming the error")
    eq(count("^HINTS back$"), 0, "BACK with a failing broadcast: no HINTS back line")
    -- a core without hint bars: one WARN, false
    setup()
    R:declare()
    U.hints = nil
    eq(R:declareWorld(), false, "no hint bars: false")
    eq(count("^WARN TABS this core has no hint bars; no key hints$"), 1, "no hint bars: one WARN")
    -- a failing hint create: one ERROR
    setup()
    R:declare()
    U.fails["hints.create"] = true
    eq(R:declareWorld(), false, "a failing create: false")
    eq(count("^ERROR HINTS could not be declared: "), 1, "a failing create: one ERROR")
end


do -- story 22: the grid over ENEMYSLOTBOX (2 rows), declared once after the tabs; a core without it, a failing create
    setup()
    R:declare()
    R:declareWorld()
    ok(R:declareGrid(), "declareGrid: true")
    local g = U.gameGrid
    ok(g and g.id == "grid" and g.host == "createServer" and g.container == "ENEMYSLOTBOX" and g.rows == 2 and g.gap == 2,
        "game.grid.create{ id = 'grid', host = 'createServer', container = 'ENEMYSLOTBOX', rows = 2, gap = 2 }")
    ok(g and g.align == "center" and g.frame == false, "game.grid.create{ align = 'center', frame = false } (story 17: centred, the tiles unframed)")
    eq(count("^GRID declared rows=2 container=ENEMYSLOTBOX align=center frame=false$"), 1, "one GRID declared line")
    ok(R:declareGrid(), "declareGrid again: true")
    eq(U.gameGridCreates, 1, "declareGrid again: no second create")
    setup()
    R:declare()
    U.game.grid = nil
    eq(R:declareGrid(), false, "no game grid: false")
    eq(count("^ERROR GRID could not be declared: this core has no game grid; the enemy tiles stay at the end of the card row$"), 1, "no game grid: one ERROR")
    ok(U.buttons["b-leech"].place.container == "ENEMYSLOTBOX", "no game grid: the tiles still in the card row")
    U.press("b-leech")
    eq(others[#others], "leech", "no game grid: a tile still opens the popup")
    setup()
    R:declare()
    U.fails["game.grid.create"] = true
    eq(R:declareGrid(), false, "a failing grid create: false")
    eq(count("^ERROR GRID could not be declared: "), 1, "a failing grid create: one ERROR")
end

do -- story 23: the pure parts: the keys per game tab, the grid's position map, the hints per tab, what is custom
    local cards = require("cards")
    local en = rows.TAB_KEYS.enemies
    eq(table.concat(en, ",", 1, 2), "enemyDamage,spread", "TAB_KEYS enemies: Enemy Damage and Damage Spread first")
    eq(#en, 2 + #knobs.ROWS + #knobs.KILL_ROWS, "TAB_KEYS enemies: plus every dmg.* and every kill.*")
    local seen = {}
    for _, k in ipairs(en) do seen[k] = true end
    local all = true
    for _, r in ipairs(knobs.ROWS) do if not seen["dmg." .. r] then all = false end end
    for _, r in ipairs(knobs.KILL_ROWS) do if not seen["kill." .. r] then all = false end end
    ok(all, "TAB_KEYS enemies: every dmg.<enemy> and kill.<enemy>")
    eq(table.concat(rows.TAB_KEYS.expedition, ","), "cold,frostbite", "TAB_KEYS expedition: its two knobs")
    eq(table.concat(rows.TAB_KEYS.crew, ","), "revives,classifiedTokens,classifiedTokensMax", "TAB_KEYS crew: its three knobs")
    eq(rows.TAB_KEYS.supplies, nil, "TAB_KEYS: nothing for Supplies (the game's own rows)")
    eq(#rows.GRID_KEYS, 14, "GRID_KEYS: 14 positions")
    for i = 1, 10 do eq(rows.GRID_KEYS[i], cards.CARDS[i], "GRID_KEYS[" .. i .. "] is cards.CARDS[" .. i .. "]") end
    for i = 11, 14 do eq(rows.GRID_KEYS[i], cards.OTHER[i - 10], "GRID_KEYS[" .. i .. "] is cards.OTHER[" .. (i - 10) .. "]") end
    eq(rows.GRID_KEYS[3], "meek", "GRID_KEYS: Meek's card is position 3 (EnemyType 2)")
    eq(rows.GRID_KEYS[11], "leech", "GRID_KEYS: the Leech tile is position 11")
    local function keys(items) local t = {} for _, it in ipairs(items) do t[#t + 1] = it.key .. " " .. it.label end return table.concat(t, ", ") end
    for _, tab in ipairs({ "expedition", "crew", "enemies", "supplies" }) do
        eq(keys(rows.hintsFor(tab)), "a SELECT, y RESET ROW, x RESET TAB, lbrb TABS", "hints: " .. tab .. ": the same bar")
    end
    local function off(items) local t = {} for _, it in ipairs(items) do t[#t + 1] = it.key .. "=" .. tostring(it.disabled == true) end return table.concat(t, ",") end
    eq(off(rows.hintsFor("enemies")), "a=false,y=false,x=false,lbrb=false", "story 19 hints: Enemies enabled")
    eq(off(rows.hintsFor("expedition")), "a=false,y=false,x=false,lbrb=false", "story 19 hints: Expedition enabled")
    eq(off(rows.hintsFor("crew")), "a=false,y=false,x=false,lbrb=false", "story 19 hints: Crew enabled")
    eq(off(rows.hintsFor("supplies")), "a=false,y=true,x=true,lbrb=false", "story 19 hints: Supplies has RESET ROW and RESET TAB disabled")
    -- story 31: the badge shows on a tab while a key on it is custom
    ok(rows.tabCustom({ cold = 0 }, "expedition") and not rows.tabCustom({}, "expedition") and rows.tabCustom({ ["kill.meek"] = 1 }, "enemies")
        and not rows.tabCustom({ cold = 0 }, "crew") and not rows.tabCustom({ cold = 0 }, "supplies"), "tabCustom: a tab's own keys only; Supplies never")
    eq(table.concat(rows.BADGE_TABS, ","), "expedition,crew,enemies", "BADGE_TABS: the tabs that have keys")
    ok(rows.isCustom({ cold = 0 }, "cold") and not rows.isCustom({}, "cold") and rows.isCustom({ ["kill.meek"] = 1 }, "kill.meek")
        and not rows.isCustom({ ["kill.meek"] = 0 }, "kill.meek"), "isCustom: a set number (0 too), a ticked box; not Default, not 0 on a box")
end

do -- story 23: dots, reset (rows), hints per game tab, on the fake core
    setup()
    local modelCalls = 0
    R.o.onModel = function() modelCalls = modelCalls + 1 end
    R:declare()
    R:declareWorld()
    R:declareGrid()
    for _, key in ipairs(rows.ORDER) do
        local rh = U.rows["r-" .. key]
        ok(rh.marker == true and type(rh.onReset) == "function", key .. ": a marker row with onReset")
    end
    ok(U.gameGrid.marker == true, "the grid is created with marker = true")
    local S = F.screen(W, {})
    S:open()
    U.open(F.tree({ "Overlay_10", "Overlay_28", "Overlay_738", "Overlay_33" }))
    local function dot(key) return U.rows["r-" .. key].dot end
    ok(not dot("enemyDamage"), "open: nothing custom, no dot")
    -- Row dot
    U.input("s-enemyDamage", 40)
    ok(dot("enemyDamage"), "MARKROW: Enemy Damage 40: its dot")
    eq(last("^MARKS"), "MARKS rows=enemyDamage cards=- badges=enemies", "MARKS: one line naming the state")
    eq(U.badges.enemies, "\u{2022}", "MARKBADGE: Enemy Damage 40: the dot after ENEMIES (core's worldTabs.setBadge)")
    ok(U.badges.expedition == nil and U.badges.crew == nil and U.badges.supplies == nil, "MARKBADGE: no other tab has one")
    -- Dot click
    ok(U.reset("r-enemyDamage", "click"), "a click on the shown dot reaches onReset")
    eq(P.rows.enemyDamage, nil, "MARKCLICK: enemyDamage back to Default (nil)")
    eq(sl("enemyDamage").value, nil, "MARKCLICK: the slider shows Default")
    ok(not dot("enemyDamage"), "MARKCLICK: the dot gone")
    eq(count("^ROWS change enemyDamage=default "), 1, "MARKCLICK: one ROWS change enemyDamage=default line")
    eq(count("^ROWS reset enemyDamage how=click$"), 1, "MARKCLICK: one ROWS reset line")
    ok(not U.reset("r-enemyDamage", "click"), "a click with the dot hidden does nothing (core)")
    -- Y on row
    U.input("s-cold", 50)
    ok(dot("cold"), "Cold 50: its dot")
    U.reset("r-cold", "keys")
    ok(P.rows.cold == nil and not dot("cold"), "MARKY: Y resets Cold")
    -- Card and tile dots (the popup writes the model through onChange)
    R:onChange("dmg.meek", 150)
    ok(U.gridMarks[3] == true, "MARKCARD: Meek 150%: Meek's card (position 3) shows a dot")
    R:onChange("dmg.leech", 50)
    ok(U.gridMarks[11] == true, "MARKTILE: Leech 50%: the Leech tile (position 11) shows a dot")
    R:onChange("kill.stalker", 1)
    ok(U.gridMarks[1] == true, "a ticked Insta-kill marks its card (Stalker, position 1)")
    local others0 = 0
    for pos = 1, 14 do if U.gridMarks[pos] and pos ~= 1 and pos ~= 3 and pos ~= 11 then others0 = others0 + 1 end end
    eq(others0, 0, "no other card or tile shows a dot")
    -- hints per game tab: an open shows the first tab's, a switch shows the tab's, the panel closing the first's again
    local function n() return U.hintItems and #U.hintItems or -1 end
    local function shape(items) local t = {} for _, x in ipairs(items) do t[#t + 1] = x.key .. ":" .. tostring(x.kb) .. ":" .. tostring(x.disabled == true) .. ":" .. tostring(x.onClick ~= nil) end return table.concat(t, ",") end
    U.select("enemies", "click")
    eq(n(), 4, "HINTTAB: Enemies shows 4 items")
    eq(shape(U.hintItems), "a:nil:false:false,y:del:false:true,x:shiftdel:false:true,lbrb:nil:false:false", "HINTCLICK Enemies: the Del and Shift+Del chips, RESET ROW and RESET TAB clickable, LB/RB TABS")
    U.select("supplies", "click")
    eq(shape(U.hintItems), "a:nil:false:false,y:del:true:false,x:shiftdel:true:false,lbrb:nil:false:false", "HINTCLICK Supplies: RESET ROW and RESET TAB greyed, still there, no action")
    ok(not U.hintClick(U.hintItems, "y") and not U.hintClick(U.hintItems, "x"), "HINTCLICK Supplies: a click on a greyed item runs nothing")
    U.select("enemies", "click")
    -- a click on RESET ROW resets the row that last held focus, on the next tick
    P.rows.enemyDamage = 150
    R:refreshMarks()
    U.focusedRow = "r-enemyDamage"
    local nRows = #U.resetFocusedCalls
    ok(U.hintClick(U.hintItems, "y"), "HINTCLICK: a click on RESET ROW runs its action")
    eq(#U.resetFocusedCalls, nRows, "HINTCLICK: nothing runs before the next tick")
    W.runLater()
    eq(#U.resetFocusedCalls, nRows + 1, "HINTCLICK: core.ui.row.resetFocused('createServer') ran on the next tick")
    eq(P.rows.enemyDamage, nil, "HINTCLICK: the focused row is back to Default")
    -- a fault in the action: one WARN, no throw
    local keep = U.row.resetFocused
    U.row.resetFocused = function() error("boom") end
    ok(pcall(function() U.hintClick(U.hintItems, "y") W.runLater() end), "HINTCLICK: a throwing action does not escape")
    ok(count("^WARN HINTS a click on RESET ROW failed: ") == 1, "HINTCLICK: one WARN")
    U.row.resetFocused = keep
    local sets = #U.hintSets.hints
    U.select("enemies", "click")
    eq(#U.hintSets.hints, sets, "the same tab again sets nothing")
    -- CONFIRM WORLD SETTINGS' handler (the game's button or BACK) fires presets' confirm hook: onPanelClosed
    local closed = 0
    P.o.onPanelClosed = function() closed = closed + 1 R:panelClosed() end
    U.select("crew", "click")
    ok(presets.PATHS.confirm:find("Create_3_K2Node_ComponentBoundEvent_10_OnButtonClickedEvent", 1, true)
        and presets.PATHS.confirm:sub(-#rows.BACK_FN) == rows.BACK_FN, "presets' confirm hook is CONFIRM WORLD SETTINGS' handler (BACK's)")
    eq(W.count(presets.PATHS.confirm), 1, "the confirm hook registered once")
    W.fire(presets.PATHS.confirm, W.p({}))
    ok(closed == 1 and n() == 4 and R.tab == nil, "the panel closed: onPanelClosed ran, the tab read again for the next CONFIGURE")
    -- Preset: a select brings Cold 50 (presets' onRows -> sync)
    P.rows = { cold = 50 }
    R:sync(2, 2)
    ok(dot("cold"), "MARKPRESET: a preset with Cold 50: its dot")
    -- a failing setMarker: one WARN, no throw
    U.fails["row.setMarker"] = true
    U.input("s-spread", 5)
    eq(count("^WARN MARKS spread's dot could not be set: "), 1, "a failing setMarker: one WARN")
    U.fails["row.setMarker"] = nil
end

do -- game update V8.3.3 story 31: RESET TAB (askReset, onReset), the tab badge, the tab keys on the fake worldTabs
    setup()
    R.o.onModel = function() end
    R:declare()
    R:declareWorld()
    R:declareGrid()
    U.open(F.tree({ "Overlay_28" }))
    -- X on the tab (the hint's click): core's confirm for the shown tab, on the next tick
    U.select("enemies", "keys")
    local asks = #U.askResetCalls
    ok(U.hintClick(U.hintItems, "x"), "TABRESET: a click on RESET TAB runs its action")
    eq(#U.askResetCalls, asks, "TABRESET: nothing runs before the next tick")
    W.runLater()
    eq(#U.askResetCalls, asks + 1, "TABRESET: core.ui.game.worldTabs.askReset ran on the next tick")
    eq(U.askResetCalls[#U.askResetCalls].kind, "worldtabs", "TABRESET: asked on the worldTabs handle")
    -- custom values on Enemies and Crew: both tabs carry the badge, Expedition and Supplies not
    P.rows = { enemyDamage = 40, spread = 5, ["dmg.meek"] = 150, ["kill.stalker"] = 1, revives = 3 }
    R:refreshMarks()
    ok(U.badges.enemies == "\u{2022}" and U.badges.crew == "\u{2022}" and U.badges.expedition == nil, "MARKBADGE: ENEMIES and CREW carry the dot, EXPEDITION not")
    -- core's confirm accepted: RESET TAB on Enemies resets exactly that tab's keys
    U.worldReset("enemies")
    eq(count("^TABS reset enemies n=4$"), 1, "TABRESET: one line naming the four custom keys on Enemies")
    ok(P.rows.enemyDamage == nil and P.rows.spread == nil and P.rows["dmg.meek"] == nil and P.rows["kill.stalker"] == nil, "TABRESET: Enemies' keys back to Default")
    eq(P.rows.revives, 3, "TABRESET: Crew's key untouched")
    ok(U.badges.enemies == nil and U.badges.crew == "\u{2022}", "MARKBADGE: ENEMIES' dot gone, CREW's stays")
    eq(sl("enemyDamage").value, nil, "TABRESET: the slider shows Default")
    -- Supplies and a tab with nothing custom: nothing to reset
    U.worldReset("supplies")
    eq(count("^TABS reset supplies n=0 %(no keys%)$"), 1, "TABRESET0: Supplies has no keys of ours")
    U.worldReset("expedition")
    eq(count("^TABS reset expedition n=0$"), 1, "TABRESET0: nothing custom on Expedition, n=0")
    -- a failing setBadge: one WARN, no throw
    U.fails["game.worldTabs.setBadge"] = true
    ok(pcall(function() U.input("s-cold", 50) end), "a failing setBadge does not escape")
    eq(count("^WARN MARKS the expedition badge could not be set: "), 1, "a failing setBadge: one WARN")
    U.fails["game.worldTabs.setBadge"] = nil
end

H.done()
