-- CustomGameSettings: the knob rows on the create-world screen (spec-difficulty-v1 story 7; presets-and-ui.md "Our rows").
-- Two parts:
--   * pure data and functions, unit-tested without the game: LABELS and HELP per knob key (the labels are mod.json's,
--     the ranges and steps knobs.lua's), ORDER (the screen's order) and defaults(diff, cm), the value each knob has
--     on a difficulty (EDiffculty 0..3 = Nightmare, Hard, Normal, Easy; tokens follow Classified Minimum instead);
--   * the adapter (new): seven game-style knob rows, each holding a slider with a number box, declared once per Lua
--     state through core's public UI (core.ui.row, core.ui.slider, core.ui.place; core 0.15.0). Story 16: the
--     fourteen per-enemy rows and their Insta-kill boxes moved into the popup (popup.lua, which writes the model through
--     onChange below). Story 22 (core 0.39.0): the four enemies without a card (Leech, Infected Dog, Infected Player,
--     Playable Enemy) are text tiles at the end of the game's card row (ENEMYSLOTBOX), each opening the popup, its
--     tooltip that enemy's summary; core.ui.game.grid lays the cards and the tiles out as 2 rows of 7. Core rebuilds
--     the rows on every open of the screen.
--   * V8.3.3 story 7 (was story 21's own four tabs over core's game.tabs): the CONFIGURE panel's tabs are the game's own
--     (Expedition, Crew, Enemies, Supplies, UNNWorldSettingsBar); each knob row is shown on its game tab only (M.ROW_TAB,
--     followed by A:followTab), and a key-hint bar (A SELECT, Y RESET ROW, B BACK) sits at the end of VerticalBox_1; BACK runs
--     CONFIRM WORLD SETTINGS' own handler (the panel's way out: the game's B and Escape do nothing on this screen, story 21's spike).
--   * story 23 (core 0.41.0: core.ui.game.tabs' onReset, core.ui.game.grid's marker; core 0.37.0's row markers): a dot
--     marks what differs from Default: a knob row's (left of its label), an enemy card's or tile's (top-right; the
--     grid's position i is cards.CARDS[i], then cards.OTHER (refreshMarks, after every model change). Y on a focused knob row
--     or a click on its dot resets that row (resetRow). The game's own values (Enabled, Difficulty) are never reset. The hint
--     bar follows the tab: a tab with knob rows shows RESET ROW enabled, Supplies disabled (B BACK always). V8.3.3: the badges on
--     the tab labels and X RESET TAB were core's own tab bar's and are gone (a Nucleus story is proposed).
-- The presets model (presets.lua, model.rows) is the only truth: a slider's onChange writes it (and the popup's, a
-- ticked box being "kill.<row>" = 1, an unticked one Default), refresh() pushes it back into the sliders (after an
-- open or a preset select), follow(diff, cm) moves every Default slider (and its hint)
-- to the screen's own Difficulty and Classified Minimum. Holds no UObject: opened(screen) reads the screen only
-- during the call. Every callback runs under pcall with one log line per failure.
local knobs = require("knobs")
local env = require("env")
local tokens = require("tokens")
local cards = require("cards")

local M = {}
M.HOST, M.BOX, M.LIKE = "createServer", "VerticalBox_202", "Overlay_28"
M.ENEMY_BOX = "ENEMYSLOTBOX"  -- story 22: the game's card row; the four tiles at its end, the grid over it
M.NORMAL = 2                  -- an unknown difficulty index uses Normal
M.MAX_HELP_LINES, M.MAX_HELP_BYTES, M.MAX_LABEL = 8, 512, 64
M.NO_CAP, M.NO_CAP_AT = "no cap", 40 -- Max Classified Tokens' Default: its hint, and where its slider sits

M.KNOB_KEYS = { "enemyDamage", "spread", "revives", "classifiedTokens", "classifiedTokensMax", "cold", "frostbite" }
-- Every slider row in the screen's order: the seven knob rows. Story 16: the fourteen per-enemy rows (and their
-- Insta-kill boxes) moved into the popup (popup.lua), opened from the enemy cards and (story 22) the enemy tiles.
M.ORDER = {}
for _, k in ipairs(M.KNOB_KEYS) do M.ORDER[#M.ORDER + 1] = k end
M.IS_KNOB = {}
for _, k in ipairs(M.KNOB_KEYS) do M.IS_KNOB[k] = true end
-- Story 14: the Insta-kill settings, one per kill row ("kill.<row>", knobs.KILL_ROWS order); story 16 shows them in the
-- popup.
M.KILL_KEYS = {}
for _, r in ipairs(knobs.KILL_ROWS) do M.KILL_KEYS[#M.KILL_KEYS + 1] = "kill." .. r end
M.KILL_TEXT = "Insta-Kill" -- a setting label: Title Case (story 18)
M.BOSS = { slugQueen = true, apex = true }
-- Story 22: the four enemies without a card, one text tile each at the end of the game's card row (two lines where
-- the name has two words; the game has no image for them), laid out with the cards by core's grid: 2 rows of 7.
M.TILE_LABEL = { leech = "LEECH", infectedDog = "INFECTED\nDOG", infectedPlayer = "INFECTED\nPLAYER", monster = "PLAYABLE\nENEMY" }
-- gap 2 (about 1.3 px at 720p): with gap 0 neighbouring cards overlap by a rounded pixel, and Slate's navigation then
-- skips the next card (VM, story 22: Right moved two cards); with core's default 4 the last ENEMIES row ends a pixel
-- below ScrollBox_54's 404 px at 720p (VM TABSPAN, story 22: bottom 668, the box's 667).
M.GRID_ID, M.GRID_ROWS, M.GRID_GAP = "grid", 2, 2
-- UI design system story 5: the grid block centred within the rows' width, and the four text tiles in the cards' own
-- frame at the cards' size (core's game.grid align and frame).
M.GRID_ALIGN, M.GRID_FRAME = "center", false -- UI design system story 17: the text tiles carry no frame (user 2026-11-28)
-- UI design system story 5: Create World's theme. Custom Game Settings owns the screen (its game tab bar), so it names
-- the look the player's Theme setting gives on Auto: nucleus, the clean flat look of Mod Manager. Core restyles the
-- game's own widgets from its host table; this mod names no game widget for it.
M.THEME = "nucleus"
M.ROWS_DECLARED = #M.ORDER -- the knob rows

-- Game update V8.3.3 story 7: the game's own World Settings tabs (UNNWorldSettingsBar "NNWorldSettingsTabs", outside the
-- scrolling body): Expedition, Crew, Enemies, Supplies are NNWorldTab0..3, and the bar's Groups 1..4 (VerticalBoxes inside
-- VerticalBox_202; their names change at every open) are shown one at a time (the others Collapsed). The rows of this mod sit at
-- the end of VerticalBox_202 after the groups and are shown only on their tab, so they appear under that tab's game rows;
-- nothing of the game's is moved, hidden or changed (core's own tab bar over the box is no longer used: its groups would
-- have to name the game's group boxes, which have no stable names).
M.WORLD_TABS = { "expedition", "crew", "enemies", "supplies" }
M.BAR, M.FOLLOW_MS, M.HINTS_ID, M.HINT_BOX, M.FIRST = "NNWorldSettingsTabs", 100, "hints", "VerticalBox_1", "expedition"
M.WALK_SKIP = 20 -- passes (2 s) before another tree walk after one that found no bar
-- Which tab each of the seven knob rows is shown on (the research's grouping, mapped onto the game's: cold and frostbite with the
-- Expedition's weather and clock, the tokens with the Crew's reinforcements, the damage rows with the Enemies).
M.ROW_TAB = { cold = "expedition", frostbite = "expedition", revives = "crew", classifiedTokens = "crew", classifiedTokensMax = "crew",
              enemyDamage = "enemies", spread = "enemies" }
-- The hint bar's items (B BACK is core's, at the right) and CONFIRM WORLD SETTINGS' handler, which BACK runs. The game's tabs
-- take no LB/RB item here: core's tab keys were core's own (V8.3.3 story 7: not verified on the game's bar).
M.HINTS = { { key = "a", label = "SELECT" } }
-- Story 23: the tabs with custom values to reset (Y on a row) show this instead.
-- UI design system story 39 (core 0.56.0): kb is the key a keyboard shows as a chip (Del) in place of the pad's glyph.
M.HINTS_RESET = { { key = "a", label = "SELECT" }, { key = "y", kb = "del", label = "RESET ROW" } }
-- Story 19: the same bar with RESET ROW disabled (core 0.50.0's hint item flag), for tabs with nothing to reset.
M.HINTS_NO_RESET = { { key = "a", label = "SELECT" }, { key = "y", kb = "del", label = "RESET ROW", disabled = true } }
M.BACK_FN = "BndEvt__CreateServer_Create_3_K2Node_ComponentBoundEvent_10_OnButtonClickedEvent__DelegateSignature"

-- The labels (mod.json's settings labels; modjson_test checks they agree).
M.ENEMY = { meek = "Meek", mimic = "Mimic", psycho = "Psycho", husk = "Husk", watcher = "Watcher", stalker = "Stalker",
            slugQueen = "Slug Queen", apex = "Apex Predator", worm = "Worm", leech = "Leech", bat = "Bat",
            infectedDog = "Infected Dog", infectedPlayer = "Infected Player", monster = "Playable Enemy" }
M.LABELS = { enemyDamage = "Enemy Damage", spread = "Damage Spread", revives = "Reinforcement Tokens",
             classifiedTokens = "Tokens per Classified", classifiedTokensMax = "Max Classified Tokens",
             cold = "Cold Exposure", frostbite = "Frostbite Damage" }
for _, r in ipairs(knobs.ROWS) do M.LABELS["dmg." .. r] = "Damage: " .. M.ENEMY[r] end
for _, r in ipairs(knobs.KILL_ROWS) do M.LABELS["kill." .. r] = "Insta-Kill: " .. M.ENEMY[r] end

-- A number as text: at most two decimals, no trailing zeros ("17", "0.5").
local function num(v) return (string.format("%.2f", v):gsub("%.?0+$", "")) end
M.num = num
local function range(key)
    local k = knobs.BY_KEY[key]
    local s = "Range " .. num(k.min) .. "-" .. num(k.max)
    if k.step ~= 1 then s = s .. ", in steps of " .. num(k.step) end
    return s .. "."
end

-- The stock hit of each enemy (knob-mechanics.md; presets-and-ui.md "Our rows").
local STOCK = {
    scaled = "Stock hit: Nightmare 100, Hard 50, Normal 25, Easy 17.",
    exec = "Stock hit: Nightmare 100, Hard 50, Normal 25, Easy 17; execution 100.",
    hundred = "Stock hit: 100 on every difficulty.",
    leech = "Stock hit: 25 on every difficulty.",
    monster = "Stock hit: 45 on every difficulty.",
    seen = "Stock hit: 100 on Nightmare.",
}
local ENEMY_STOCK = { meek = "exec", mimic = "scaled", psycho = "scaled", husk = "scaled", watcher = "scaled",
                      stalker = "exec", slugQueen = "hundred", apex = "hundred", worm = "hundred",
                      infectedPlayer = "hundred", leech = "leech", monster = "monster", bat = "seen", infectedDog = "seen" }

local FOLLOW = "Empty = follow Difficulty."
M.HELP = {
    enemyDamage = table.concat({ "HP taken from a standard enemy hit. Other enemies scale by the same ratio.",
        "Default: Nightmare 100, Hard 50, Normal 25, Easy 17.", range("enemyDamage"), FOLLOW }, "\n"),
    spread = table.concat({ "Random spread of every enemy hit: the width of a bell curve, in % of the hit.",
        "Default: 0 on every difficulty.", range("spread"), FOLLOW }, "\n"),
    revives = table.concat({ "Reinforcement tokens the team can use in a match.",
        "Default follows Classified Minimum: Nightmare 2, Hard 4, Normal 6, Easy 8.", range("revives"),
        "Empty = follow Classified Minimum." }, "\n"),
    classifiedTokens = table.concat({ "Reinforcement tokens given back per completed classified objective.",
        "Default: 0 on every difficulty.", range("classifiedTokens"), "Empty = 0 (the game gives none)." }, "\n"),
    classifiedTokensMax = table.concat({ "The most tokens Tokens per Classified gives back in a match.",
        "Does nothing unless Tokens per Classified is above 0.",
        "Default: no cap.", range("classifiedTokensMax"), "Empty = no cap." }, "\n"),
    cold = table.concat({ "How fast players freeze, in % of Normal's rate. 0 = never freezes.",
        "Default: Nightmare 200, Hard 133, Normal 100, Easy 50.", range("cold"), FOLLOW }, "\n"),
    frostbite = table.concat({ "HP lost per second at a full freeze meter.",
        "Default: 1 on every difficulty.", range("frostbite"), FOLLOW }, "\n"),
}
M.KILL_HELP = "Insta-kill box: unticked on every difficulty."
for _, r in ipairs(knobs.ROWS) do
    local lines = { "Damage of the " .. M.ENEMY[r] .. "'s hits, in % after Enemy Damage.",
        STOCK[ENEMY_STOCK[r]], range("dmg." .. r), "Empty = 100." }
    if knobs.IS_KILL_ROW[r] then lines[#lines + 1] = M.KILL_HELP end
    M.HELP["dmg." .. r] = table.concat(lines, "\n")
end
-- Story 14: the Insta-kill box's tooltip (grab enemies, and the two bosses' finisher grabs).
M.KILL_TIP = {}
for _, r in ipairs(knobs.KILL_ROWS) do
    local e = M.ENEMY[r]
    if M.BOSS[r] then
        M.KILL_TIP["kill." .. r] = "Ticked: every " .. e .. " finisher grab kills, whatever Enemy Damage, this row's % and Health.\n"
            .. "Unticked: the grab takes the scaled hit and kills only when that hit does."
    else
        M.KILL_TIP["kill." .. r] = "Ticked: every " .. e .. " grab kills (the game's execution), whatever Enemy Damage, this row's % and Health.\n"
            .. "Unticked: Custom Game Settings' rules; a grab still kills when its hit would."
    end
end

-- ---------------------------------------------------------------- story 23: custom values, dots, tab reset
-- The keys each game tab's rows hold (hints: RESET ROW is enabled only where a tab has keys). Supplies holds only the game's own rows.
M.TAB_KEYS = {
    expedition = { "cold", "frostbite" },
    crew = { "revives", "classifiedTokens", "classifiedTokensMax" },
    enemies = { "enemyDamage", "spread" },
}
for _, r in ipairs(knobs.ROWS) do table.insert(M.TAB_KEYS.enemies, "dmg." .. r) end
for _, r in ipairs(knobs.KILL_ROWS) do table.insert(M.TAB_KEYS.enemies, "kill." .. r) end
-- The enemy grid's positions (core.ui.game.grid: the game's cards in their order, then the four tiles in creation
-- order): position i -> the enemy key.
M.GRID_KEYS = {}
for _, k in ipairs(cards.CARDS) do M.GRID_KEYS[#M.GRID_KEYS + 1] = k end
for _, k in ipairs(cards.OTHER) do M.GRID_KEYS[#M.GRID_KEYS + 1] = k end

-- Whether a model value is custom (differs from Default): a kill box only when ticked (1), anything else when set.
function M.isCustom(rowsM, key)
    local v = type(rowsM) == "table" and rowsM[key] or nil
    if key:sub(1, 5) == "kill." then return v == 1 end
    return type(v) == "number" and v == v
end
-- The hint items for a tab.
-- UI design system stories 17 and 19: the same bar on every tab; a tab with nothing of ours to reset shows RESET ROW disabled
-- (dimmed, not clickable) and Y does nothing there (resetRow skips the game's own rows).
function M.hintsFor(tab) return M.TAB_KEYS[tab] and M.HINTS_RESET or M.HINTS_NO_RESET end

-- The game's tab bar on a screen: its property when the screen has one, else (the bar is a plain widget of the screen's tree)
-- the widget walked for by name once and then held by core's weak handle (st.h, with st.ref and st.deref, kept by the caller;
-- never an object across ticks).
local function findBar(screen, st)
    local okP, bar = pcall(function() return screen[M.BAR] end)
    if okP and bar ~= nil and bar:IsValid() then return bar end
    if st and st.h and st.deref then
        local o = st.deref(st.h)
        if o ~= nil and o:IsValid() then return o end
    end
    if st and (st.skip or 0) > 0 then st.skip = st.skip - 1 return nil end -- a walk that missed waits M.WALK_SKIP passes
    local tree = screen.WidgetTree
    local root = tree and tree.RootWidget
    if root == nil then return nil end
    local stack, seen = { root }, 0
    while #stack > 0 and seen < 4096 do
        local w = table.remove(stack)
        seen = seen + 1
        if w:GetFName():ToString() == M.BAR then
            if st and st.ref then st.h = st.ref(w) end
            return w
        end
        local okN, n = pcall(function() return w:GetChildrenCount() end)
        if okN and type(n) == "number" then
            for i = n - 1, 0, -1 do
                local okC, c = pcall(function() return w:GetChildAt(i) end)
                if okC and c ~= nil then stack[#stack + 1] = c end
            end
        end
    end
    if st then st.skip = M.WALK_SKIP end
    return nil
end

-- The game tab shown now, or nil: the first of the bar's four groups that isn't Collapsed or Hidden (ESlateVisibility 1 and 2).
-- Reads the bar on the screen it is handed, under pcall; the screen is valid only during the call. A second result says why not.
function M.readTab(screen, st)
    local ok, tab, why = pcall(function()
        local bar = findBar(screen, st)
        if bar == nil then return nil, "no tab bar " .. M.BAR end
        local groups = bar.Groups
        for i, id in ipairs(M.WORLD_TABS) do
            local g = groups[i]
            if g ~= nil then
                local v = g:GetVisibility()
                if v ~= 1 and v ~= 2 then return id end
            end
        end
        return nil, "no group shown"
    end)
    if not ok then return nil, tostring(tab) end
    return tab, why
end

-- An index 0..3, or nil.
local function index(v)
    if math.type(v) == "integer" then return (v >= 0 and v <= 3) and v or nil end
    if type(v) == "number" and v == math.floor(v) and v >= 0 and v <= 3 then return math.tointeger(v) end
    return nil
end
M.index = index

-- defaults(diff, cm) -> { key = value } for every row, and a list of problems (an index that isn't 0..3 uses Normal).
-- diff and cm are the screen's Diffculty and Minium Classified (EDiffculty 0..3 = Nightmare, Hard, Normal, Easy).
function M.defaults(diff, cm)
    local problems = {}
    local d, c = index(diff), index(cm)
    if d == nil then d = M.NORMAL problems[#problems + 1] = ("Difficulty %s is not 0..3; Normal used"):format(tostring(diff)) end
    if c == nil then c = M.NORMAL problems[#problems + 1] = ("Classified Minimum %s is not 0..3; Normal used"):format(tostring(cm)) end
    local t = {
        enemyDamage = knobs.STANDARD[d],
        cold = math.floor(200 / env.DIVISOR[d] + 0.5),
        revives = tokens.LIMIT[c],
        spread = 0,
        frostbite = 1,
        classifiedTokens = 0,
        classifiedTokensMax = M.NO_CAP_AT, -- no cap: a Default slider sits at the max (its hint says "no cap")
    }
    for _, r in ipairs(knobs.ROWS) do t["dmg." .. r] = 100 end
    return t, problems
end

-- hint(key, v): the text a Default box shows for the default v ("no cap" for Max Classified Tokens).
function M.hint(key, v)
    if key == "classifiedTokensMax" then return M.NO_CAP end
    return num(v)
end

-- A slider value the model accepts: nil (Default) or a finite number inside the knob's range.
local function acceptable(key, v)
    if v == nil then return true end
    local k = knobs.BY_KEY[key]
    return type(v) == "number" and v == v and v >= k.min and v <= k.max
end
M.acceptable = acceptable

-- ---------------------------------------------------------------- the adapter
local A = {}
A.__index = A

-- opts: ui (core.ui), model (presets' adapter: model.rows is read and written at each call), say(level, fmt, ...),
-- warnOnce(key, fmt, ...), levels (screen -> diff, cm; presets.levels), onOther(key) (story 16: one of the four
-- enemies without a card was clicked, story 22: its tile; opens the popup),
-- onOpened(screen) (story 16: after each opened, for the cards), screen() (story 21: the live create-world screen or
-- nil, valid during the call; BACK's handler runs on it), onModel() (story 23: after a reset changed the model, for
-- the cards' tooltips and the popup).
function M.new(opts)
    return setmetatable({ o = opts, ui = opts.ui, model = opts.model, rowH = {}, sliderH = {}, otherH = {}, otherTip = {},
                          declared = false, diff = nil, cm = nil,
                          -- story 23: what each dot, card dot and badge shows now (nil: not set yet), the hint bar's tab
                          markRow = {}, markCard = {}, hintsTab = nil }, A)
end

function A:say(level, fmt, ...) self.o.say(level, fmt, ...) end

-- The knob rows go at the end of VerticalBox_202, after the game's four groups (V8.3.3 story 7).
local function intent() return { host = M.HOST, container = M.BOX, at = "end" } end

-- The slider's onChange: the model's value for key (nil = Default). Logged so the driver (another Lua state) can read
-- the model and the text a capture would encode.
function A:onChange(key, v)
    local ok, err = pcall(function()
        if not acceptable(key, v) then error(("value %s is not nil or a number in %s's range"):format(tostring(v), key), 0) end
        self.model.rows[key] = v
    end)
    if not ok then self:say("error", "ROWS %s change failed: %s; not written", key, tostring(err)) return end
    self:say("info", "ROWS change %s=%s rows=%s", key, v == nil and "default" or num(v), knobs.encode(self.model.rows))
    self:refreshMarks() -- story 23: every dot, card dot and badge follows the model
end

-- Declares the seven knob rows and sliders once per Lua state (core rebuilds them on every open), then story 22's four
-- tiles in the game's card row. Returns true when all were declared; a failure is one ERROR line and the
-- rows declared so far stay.
function A:declare()
    if self.declared then return true end
    self.declared = true
    local U = self.ui
    local defs = M.defaults(M.NORMAL, M.NORMAL)
    for _, key in ipairs(M.ORDER) do
        local k = knobs.BY_KEY[key]
        local ok, err = pcall(function()
            -- story 23: a marker row; Y on it or a click on its dot resets it
            local rh = U.row.create{ id = "r-" .. key, like = M.LIKE, label = M.LABELS[key], labelAlign = "left", help = M.HELP[key],
                                     place = intent(), marker = true,
                                     onReset = function(_, how) self:resetRow(key, how) end }
            self.rowH[key] = rh
            self.sliderH[key] = U.slider.create{ id = "s-" .. key, min = k.min, max = k.max, step = k.step,
                value = self.model.rows[key], defaultValue = defs[key], hint = M.hint(key, defs[key]),
                onChange = function(_, v) self:onChange(key, v) end, place = { row = rh } }
        end)
        if not ok then self:say("error", "ROWS %s could not be declared: %s", key, tostring(err)) return false end
    end
    if not self:declareOther() then return false end
    self:say("info", "ROWS declared %d", M.ROWS_DECLARED)
    return true
end

-- Story 22: one text tile per enemy without a card, at the end of the game's card row (ENEMYSLOTBOX), each opening the
-- popup (opts.onOther) and showing that enemy's summary as its tooltip. Without the grid they still sit there, after
-- the cards (core's insert pass).
function A:declareOther()
    local U = self.ui
    local ok, err = pcall(function()
        for _, key in ipairs(cards.OTHER) do
            local tip = cards.otherTip(self.model.rows, key, M.ENEMY[key])
            self.otherH[key] = U.button.create{ id = "b-" .. key, label = M.TILE_LABEL[key], tooltip = tip,
                place = { host = M.HOST, container = M.ENEMY_BOX, at = "end" },
                onClick = function()
                    local okC, errC = pcall(function() if self.o.onOther then self.o.onOther(key) end end)
                    if not okC then self:say("error", "ROWS %s button failed: %s", key, tostring(errC)) end
                end }
            self.otherTip[key] = tip
        end
    end)
    if not ok then self:say("error", "ROWS the enemy tiles could not be declared: %s", tostring(err)) return false end
    return true
end

-- Story 16: each of the four tiles' tooltip shows its enemy's summary now (only a changed one is set). Story 21:
-- the card tooltip's text without the difficulty line (the game has none for them): the name, the summary only when
-- something is custom, then "Click for options".
function A:refreshOther()
    for _, key in ipairs(cards.OTHER) do
        local h = self.otherH[key]
        local tip = cards.otherTip(self.model.rows, key, M.ENEMY[key])
        if h and tip ~= self.otherTip[key] then
            local ok, err = pcall(self.ui.button.setTooltip, h, tip)
            if ok then self.otherTip[key] = tip
            else self.o.warnOnce("rows-other-" .. key, "ROWS the %s button's tooltip could not be set: %s", key, tostring(err)) end
        end
    end
end

-- V8.3.3 story 7: the key-hint bar (at the end of VerticalBox_1) and the follower that shows each knob row only on its game tab,
-- declared once per Lua state after the rows. Returns true when the hint bar was declared; a failure is one ERROR line (the rows
-- still follow the tabs).
function A:declareWorld()
    if self.worldDeclared then return self.hintsH ~= nil end
    self.worldDeclared = true
    local U = self.ui
    if type(U.hints) ~= "table" then
        self.o.warnOnce("rows-tabs-core", "TABS this core has no hint bars; no key hints")
        return false
    end
    local okH, errH = pcall(function()
        self.hintsH = U.hints.create{ id = M.HINTS_ID, items = M.HINTS, back = function() self:back() end,
                                      place = { host = M.HOST, container = M.HINT_BOX, at = "end" } }
    end)
    if not okH then self:say("error", "HINTS could not be declared: %s", tostring(errH)) end
    if okH then self.hintsTab, self.hintsItems = M.FIRST, M.HINTS end
    self:say("info", "TABS declared %d game tabs hints=%s", #M.WORLD_TABS, tostring(okH))
    self:refreshMarks()
    return okH
end

-- Each knob row is shown on its game tab only (a change of a row's state is the only call). Never raises.
function A:showTab(tab)
    self.shown = self.shown or {}
    for _, key in ipairs(M.ORDER) do
        local rh = self.rowH[key]
        local on = M.ROW_TAB[key] == tab
        if rh and self.shown[key] ~= on then
            local ok, err = pcall(self.ui.row.setVisible, rh, on)
            if ok then self.shown[key] = on
            else self.o.warnOnce("rows-show-" .. key, "TABS %s could not be %s: %s", key, on and "shown" or "hidden", tostring(err)) end
        end
    end
    self:setHints(tab)
end

-- One follower pass: the game's selected tab (M.readTab) shows its rows and hints. Returns false once the screen is gone (the
-- loop then ends), true otherwise. Never raises.
function A:followTab()
    local s = self.o.screen and self.o.screen()
    if s == nil then return false end
    self.barSt = self.barSt or { ref = self.o.ref, deref = self.o.deref }
    local tab, why = M.readTab(s, self.barSt)
    if tab == nil and why then self.o.warnOnce("rows-readtab", "TABS the game's tab could not be read: %s; the rows keep their last tab", why) end
    if tab ~= nil then
        if tab ~= self.tab then
            self.tab = tab
            self:say("info", "TABS select %s", tab)
        end
        self:showTab(tab) -- only a row whose state differs is called, so a failed setVisible is tried again on the next pass
    end
    return true
end

-- Starts the follower while the screen is open: M.FOLLOW_MS apart on the game thread, ended by the first pass that finds no screen.
function A:startFollow()
    if self.following then return end
    self.following = true
    local function tick()
        local ok, alive = pcall(self.followTab, self)
        if not ok then self.o.warnOnce("rows-follow", "TABS the follower failed: %s", tostring(alive)) end
        if ok and alive then return false end
        self.following = false
        return true
    end
    self.tickFn = tick
    if type(LoopInGameThreadWithDelay) == "function" then
        local ok, err = pcall(LoopInGameThreadWithDelay, M.FOLLOW_MS, tick)
        if not ok then self.following = false self.o.warnOnce("rows-follow-start", "TABS the follower could not start: %s", tostring(err)) end
    else
        self.following = false
        self.o.warnOnce("rows-follow-start", "TABS the follower could not start: no LoopInGameThreadWithDelay")
    end
end

-- Story 22: the cards and the four tiles in ENEMYSLOTBOX as 2 rows of 7 (core.ui.game.grid), declared once per Lua
-- state after the tabs. Returns true when declared; a failure is one ERROR line, and the tiles stay at the end of the
-- card row (still opening the popup).
function A:declareGrid()
    if self.gridDeclared then return self.gridH ~= nil end
    self.gridDeclared = true
    local U = self.ui
    local ok, err = pcall(function()
        if not (type(U.game) == "table" and type(U.game.grid) == "table") then error("this core has no game grid", 0) end
        self.gridH = U.game.grid.create{ id = M.GRID_ID, host = M.HOST, container = M.ENEMY_BOX, rows = M.GRID_ROWS, gap = M.GRID_GAP,
                                         marker = true, -- story 23: the cards' and tiles' dots
                                         align = M.GRID_ALIGN, frame = M.GRID_FRAME } -- UI design system story 5
    end)
    if not ok then
        self:say("error", "GRID could not be declared: %s; the enemy tiles stay at the end of the card row", tostring(err))
        return false
    end
    self:say("info", "GRID declared rows=%d container=%s align=%s frame=%s", M.GRID_ROWS, M.ENEMY_BOX, M.GRID_ALIGN, tostring(M.GRID_FRAME))
    self:refreshMarks()
    return true
end

-- Story 21: B BACK on the hint bar: CONFIRM WORLD SETTINGS' own handler on the live screen (the panel closes, the
-- values stay). Never raises.
function A:back()
    local ok, err = pcall(function()
        local s = self.o.screen and self.o.screen()
        if s == nil then error("the screen is not open", 0) end
        s[M.BACK_FN](s)
    end)
    if ok then self:say("info", "HINTS back") else self.o.warnOnce("rows-back", "HINTS BACK failed: %s", tostring(err)) end
end

-- ---------------------------------------------------------------- story 23: dots, badges, hints, reset

-- UI design system story 39: what a click on RESET ROW or RESET TAB does, run on the next game-thread tick (a hint's click runs in
-- core's hook: the work waits, as Mod Manager's hints do). Never raises: a fault is one WARN.
local function nextTick(fn)
    if type(ExecuteInGameThreadWithDelay) == "function" and pcall(ExecuteInGameThreadWithDelay, 1, fn) then return end
    fn()
end
function A:hintClick(what, fn)
    nextTick(function()
        local ok, err = pcall(fn)
        if not ok then self.o.warnOnce("rows-hint-" .. what, "HINTS a click on %s failed: %s", what, tostring(err)) end
    end)
end
-- UI design system story 39: the tab's hint items with their actions (a copy of hintsFor's, kept per list so an unchanged tab sets
-- nothing): an enabled RESET ROW resets the row that last held focus (core.ui.row.resetFocused), a disabled item has no action (greyed, never hidden).
function A:hintItemsFor(tab)
    local base = M.hintsFor(tab)
    self.hintCache = self.hintCache or {}
    local out = self.hintCache[base]
    if out then return out end
    out = {}
    for i, it in ipairs(base) do
        local x = { key = it.key, label = it.label, kb = it.kb, disabled = it.disabled }
        if not it.disabled and it.key == "y" then
            x.onClick = function() self:hintClick("RESET ROW", function() self.ui.row.resetFocused(M.HOST) end) end
        end
        out[i] = x
    end
    self.hintCache[base] = out
    return out
end

-- The hint bar shows tab's items (only a change of the items is set). Never raises.
function A:setHints(tab)
    if not self.hintsH then return end
    local items = self:hintItemsFor(tab)
    if items == self.hintsItems then self.hintsTab = tab return end
    local ok, err = pcall(self.ui.hints.set, self.hintsH, items)
    if ok then
        self.hintsTab, self.hintsItems = tab, items
        self:say("info", "HINTS tab %s items=%d", tostring(tab), #items)
    else self.o.warnOnce("rows-hints-set", "HINTS could not follow the tab: %s", tostring(err)) end
end

-- CONFIRM WORLD SETTINGS closed the panel (its handler ran, from the game's button or BACK): the next CONFIGURE shows
-- the first tab (the follower reads it again), so the hints are its.
function A:panelClosed() self.tab = nil self:setHints(M.FIRST) end

-- Every dot, card dot and badge shows the model's state (only a change is set; one MARKS line per change).
function A:refreshMarks()
    local U, rowsM = self.ui, self.model.rows
    local changed = false
    for _, key in ipairs(M.ORDER) do
        local rh = self.rowH[key]
        local on = M.isCustom(rowsM, key)
        if rh and self.markRow[key] ~= on then
            local ok, err = pcall(U.row.setMarker, rh, on)
            if ok then self.markRow[key] = on changed = true
            else self.o.warnOnce("rows-mark-" .. key, "MARKS %s's dot could not be set: %s", key, tostring(err)) end
        end
    end
    if self.gridH and type(U.game) == "table" and type(U.game.grid) == "table" then
        for pos, ek in ipairs(M.GRID_KEYS) do
            local on = cards.custom(rowsM, ek)
            if self.markCard[pos] ~= on then
                local ok, err = pcall(U.game.grid.setMarker, self.gridH, pos, on)
                if ok then self.markCard[pos] = on changed = true
                else self.o.warnOnce("rows-mark-card", "MARKS the enemy dots could not be set: %s", tostring(err)) end
            end
        end
    end
    if changed then
        local r, c = {}, {}
        for _, key in ipairs(M.ORDER) do if self.markRow[key] then r[#r + 1] = key end end
        for pos, ek in ipairs(M.GRID_KEYS) do if self.markCard[pos] then c[#c + 1] = ek end end
        self:say("info", "MARKS rows=%s cards=%s", #r > 0 and table.concat(r, ",") or "-", #c > 0 and table.concat(c, ",") or "-")
    end
end

-- After a reset changed the model: the slider shows Default, the tiles' tooltips, and the caller's cards and popup.
function A:afterReset()
    self:refresh()
    self:refreshOther()
    self:refreshMarks()
    if self.o.onModel then
        local ok, err = pcall(self.o.onModel)
        if not ok then self:say("error", "ROWS refresh after a reset failed: %s", tostring(err)) end
    end
end

-- Y on a knob row or a click on its dot: that knob back to Default (through the model, as a slider change).
function A:resetRow(key, how)
    if not M.IS_KNOB[key] then return end
    self:say("info", "ROWS reset %s how=%s", key, tostring(how))
    if self.model.rows[key] ~= nil then self:onChange(key, nil) end
    self:afterReset()
end

-- Every slider shows the model's value (nil: Default).
function A:refresh()
    for _, key in ipairs(M.ORDER) do
        local h = self.sliderH[key]
        if h then
            local v = self.model.rows[key]
            if not acceptable(key, v) then v = nil end
            local ok, err = pcall(self.ui.slider.set, h, v)
            if not ok then self.o.warnOnce("rows-set-" .. key, "ROWS %s could not be set: %s", key, tostring(err)) end
        end
    end
end

-- Every slider's default and hint follow diff and cm (core moves only the Default ones).
function A:follow(diff, cm)
    local defs, problems = M.defaults(diff, cm)
    for _, p in ipairs(problems) do self.o.warnOnce(p:match("^Difficulty") and "rows-index-diff" or "rows-index-cm", "ROWS %s", p) end
    for _, key in ipairs(M.ORDER) do
        local h = self.sliderH[key]
        if h then
            local ok, err = pcall(self.ui.slider.setDefault, h, defs[key], M.hint(key, defs[key]))
            if not ok then self.o.warnOnce("rows-default-" .. key, "ROWS %s default could not be set: %s", key, tostring(err)) end
        end
    end
    if diff ~= self.diff or cm ~= self.cm then
        self.diff, self.cm = diff, cm
        self:say("info", "ROWS follow difficulty=%s classified=%s enemyDamage=%s cold=%s revives=%s", tostring(diff), tostring(cm),
            num(defs.enemyDamage), num(defs.cold), num(defs.revives))
    end
end

-- presets' onRows: after an open, a preset select (index > 0) and a picker change.
function A:sync(diff, cm)
    self:refresh()
    self:follow(diff, cm)
    self:refreshOther()
    self:refreshMarks() -- story 23
end

-- The game.watch callback's opened: every Default slider follows the screen's Difficulty and Classified Minimum.
function A:opened(screen)
    local diff, cm = self.o.levels(screen)
    self:follow(diff, cm)
    -- V8.3.3 story 7: an open shows the game's first tab: its rows and hints now, then the follower tracks the game's tabs
    self.hintsItems, self.shown, self.tab = nil, {}, nil
    self.barSt = { ref = self.o.ref, deref = self.o.deref } -- the bar is a new widget at every open
    self:showTab(M.readTab(screen, self.barSt) or M.FIRST)
    self:startFollow()
    self:refreshMarks()
end

-- Watches the create-world screen (once per Lua state): each opened runs opened(screen) under pcall, then story 16's
-- opts.onOpened(screen) (the cards); closed and lost go to opts.onClosed(event). Returns true when the watcher is
-- registered; a failure is one ERROR line.
function A:watch()
    if self.watching then return true end
    local ok, err = pcall(function() return self.ui.game.watch(M.HOST, function(screen, info)
        if type(info) ~= "table" then return end
        if info.event == "opened" then
            local okO, errO = pcall(self.opened, self, screen)
            if not okO then self:say("error", "ROWS opened failed: %s", tostring(errO)) end
            if self.o.onOpened then
                local okC, errC = pcall(self.o.onOpened, screen)
                if not okC then self:say("error", "CARDS opened failed: %s", tostring(errC)) end
            end
        elseif (info.event == "closed" or info.event == "lost") and self.o.onClosed then
            local okC, errC = pcall(self.o.onClosed, info.event)
            if not okC then self:say("error", "CARDS %s failed: %s", tostring(info.event), tostring(errC)) end
        end
    end) end)
    if not ok then
        self:say("error", "ROWS could not watch the create-world screen: %s; the rows don't follow its first state", tostring(err))
        return false
    end
    self.watching = true
    return true
end

return M
