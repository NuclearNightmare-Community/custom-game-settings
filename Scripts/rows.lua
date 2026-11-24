-- CustomGameSettings: the knob rows on the create-world screen (spec-difficulty-v1 story 7; presets-and-ui.md "Our rows").
-- Two parts:
--   * pure data and functions, unit-tested without the game: LABELS and HELP per knob key (the labels are mod.json's,
--     the ranges and steps knobs.lua's), ORDER (the screen's order) and defaults(diff, cm), the value each knob has
--     on a difficulty (EDiffculty 0..3 = Nightmare, Hard, Normal, Easy; tokens follow Classified Minimum instead);
--   * the adapter (new): seven game-style knob rows, each holding a slider with a number box, declared once per Lua
--     state through core's public UI (core.ui.row, core.ui.slider, core.ui.place; core 0.15.0). Story 16: the
--     fourteen per-enemy rows and their Insta-kill boxes moved into the popup (popup.lua, which writes the model through
--     onChange below); in their place one Other enemies row with a button per enemy without a card (Leech, Infected
--     Dog, Infected Player, Playable Enemy), each opening the popup, its tooltip that enemy's summary. Core rebuilds
--     the rows on every open of the screen.
--   * story 21 (core 0.38.0): the CONFIGURE panel in four tabs, MATCH / ENEMIES / SURVIVAL / WORLD (core.ui.game.tabs
--     over VerticalBox_202; the research's groups, layout(takeover) below), with "Disable Leeches?" and "Disable
--     Playable Enemy?" kept out of every tab while the card takeover is installed (the popup's Enabled box does their
--     job), and a key-hint bar (A SELECT, LB/RB TABS, B BACK) at the end of VerticalBox_1; BACK runs CONFIRM WORLD
--     SETTINGS' own handler (the panel's way out: the game's B and Escape do nothing on this screen, story 21's spike).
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
M.KNOB_AFTER = "Overlay_28"   -- the Difficulty row: the seven knob rows go right after it
M.ENEMY_AFTER = "Overlay_738" -- the enemy slots: the Other enemies row goes right after them (story 16)
M.NORMAL = 2                  -- an unknown difficulty index uses Normal
M.MAX_HELP_LINES, M.MAX_HELP_BYTES, M.MAX_LABEL = 8, 512, 64
M.NO_CAP, M.NO_CAP_AT = "no cap", 40 -- Max Classified Tokens' Default: its hint, and where its slider sits
M.WALK_MAX, M.WALK_DEPTH = 1024, 16 -- the bounded walk for the enemy-slot anchor (about 263 widgets on V8.2.3)

M.KNOB_KEYS = { "enemyDamage", "spread", "revives", "classifiedTokens", "classifiedTokensMax", "cold", "frostbite" }
-- Every slider row in the screen's order: the seven knob rows. Story 16: the fourteen per-enemy rows (and their
-- Insta-kill boxes) moved into the popup (popup.lua), opened from the enemy cards and the Other enemies row.
M.ORDER = {}
for _, k in ipairs(M.KNOB_KEYS) do M.ORDER[#M.ORDER + 1] = k end
M.IS_KNOB = {}
for _, k in ipairs(M.KNOB_KEYS) do M.IS_KNOB[k] = true end
-- Story 14: the Insta-kill settings, one per kill row ("kill.<row>", knobs.KILL_ROWS order); story 16 shows them in the
-- popup.
M.KILL_KEYS = {}
for _, r in ipairs(knobs.KILL_ROWS) do M.KILL_KEYS[#M.KILL_KEYS + 1] = "kill." .. r end
M.KILL_TEXT = "Insta-kill"
M.BOSS = { slugQueen = true, apex = true }
-- Story 16: the Other enemies row (the four enemies without a card), one button each, right after the enemy slots.
M.OTHER_ID, M.OTHER_LABEL = "r-other", "Other enemies"
M.OTHER_HELP = table.concat({ "The enemies without a card above.",
    "Click one for its options: its damage and, for the Leech and the Playable Enemy, whether it spawns.",
    "Click a card above for that enemy's options." }, "\n")
M.ROWS_DECLARED = #M.ORDER + 1 -- the knob rows and the Other enemies row

-- Story 21: the tabs (research "ui-organization-research-2026-11-23.md" section 3: most consequential first). Each group
-- lists the game's rows by widget name (CreateServer.json V8.2.3) and this mod's rows by "r-<key>" (their handles at
-- create). layout(takeover) -> { [tab id] = { entries }, none = { entries } }.
M.TABS = { { id = "match", label = "MATCH" }, { id = "enemies", label = "ENEMIES" }, { id = "survival", label = "SURVIVAL" },
           { id = "world", label = "WORLD" } }
M.TAB_ID, M.HINTS_ID, M.HINT_BOX, M.FALLBACK, M.FIRST = "tabs", "hints", "VerticalBox_1", "match", "match"
-- "Disable Leeches?" and "Disable Playable Enemy?": the popup's Enabled box does their job while the takeover holds.
M.HIDDEN = { "Overlay_22", "Overlay_17" }
-- The 29 children of VerticalBox_202 on V8.2.3 (the header, 27 rows and the enemy cards), in the game's order.
M.GAME_CHILDREN = { "Overlay_10", "Overlay_28", "Overlay_27", "Overlay_29", "Overlay_30", "Overlay_32", "Overlay_9", "Overlay_11",
    "Overlay_12", "Overlay_13", "Overlay_738", "Overlay_33", "Overlay", "Overlay_14", "Overlay_21", "Overlay_25", "Overlay_17",
    "Overlay_15", "Overlay_22", "Overlay_16", "Overlay_18", "Overlay_19", "Overlay_20", "Overlay_23", "Overlay_24", "Overlay_31",
    "Overlay_34", "Overlay_35", "Overlay_36" }
function M.layout(takeover)
    local L = {
        match = { "Overlay_28", "Overlay_29", "Overlay_27", "Overlay_32", "Overlay_30", "Overlay_9", "Overlay_11", "Overlay_23", "Overlay_19" },
        enemies = { "Overlay_738", M.OTHER_ID, "r-enemyDamage", "r-spread", "Overlay_33", "Overlay", "Overlay_12", "Overlay_14" },
        survival = { "Overlay_18", "r-revives", "r-classifiedTokens", "r-classifiedTokensMax", "r-cold", "r-frostbite", "Overlay_21",
                     "Overlay_25", "Overlay_13", "Overlay_15" },
        world = { "Overlay_31", "Overlay_36", "Overlay_35", "Overlay_34", "Overlay_16", "Overlay_24", "Overlay_20" },
        none = { "Overlay_10" },
    }
    -- The takeover failed: the two game rows stay, in ENEMIES after Overlay_14 (no other way to switch those enemies).
    local into = takeover and L.none or L.enemies
    for _, n in ipairs(M.HIDDEN) do into[#into + 1] = n end
    return L
end
-- The hint bar's items (B BACK is core's, at the right) and CONFIRM WORLD SETTINGS' handler, which BACK runs.
M.HINTS = { { key = "a", label = "SELECT" }, { key = "lbrb", label = "TABS" } }
M.BACK_FN = "BndEvt__CreateServer_Create_3_K2Node_ComponentBoundEvent_10_OnButtonClickedEvent__DelegateSignature"

-- The labels (mod.json's settings labels; modjson_test checks they agree).
M.ENEMY = { meek = "Meek", mimic = "Mimic", psycho = "Psycho", husk = "Husk", watcher = "Watcher", stalker = "Stalker",
            slugQueen = "Slug Queen", apex = "Apex Predator", worm = "Worm", leech = "Leech", bat = "Bat",
            infectedDog = "Infected Dog", infectedPlayer = "Infected Player", monster = "Playable Enemy" }
M.LABELS = { enemyDamage = "Enemy Damage", spread = "Damage Spread", revives = "Reinforcement Tokens",
             classifiedTokens = "Tokens per Classified", classifiedTokensMax = "Max Classified Tokens",
             cold = "Cold Exposure", frostbite = "Frostbite Damage" }
for _, r in ipairs(knobs.ROWS) do M.LABELS["dmg." .. r] = "Damage: " .. M.ENEMY[r] end
for _, r in ipairs(knobs.KILL_ROWS) do M.LABELS["kill." .. r] = "Insta-kill: " .. M.ENEMY[r] end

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
-- warnOnce(key, fmt, ...), levels (screen -> diff, cm; presets.levels), hasAnchor (screen, name -> true | false | nil;
-- the bounded walk below by default), onOther(key) (story 16: an Other enemies button was clicked; opens the popup),
-- onOpened(screen) (story 16: after each opened, for the cards), screen() (story 21: the live create-world screen or
-- nil, valid during the call; BACK's handler runs on it).
function M.new(opts)
    return setmetatable({ o = opts, ui = opts.ui, model = opts.model, rowH = {}, sliderH = {}, otherH = {}, otherTip = {},
                          declared = false, enemyAt = M.ENEMY_AFTER, diff = nil, cm = nil }, A)
end

function A:say(level, fmt, ...) self.o.say(level, fmt, ...) end

local function intent(after) return { host = M.HOST, container = M.BOX, after = after } end

-- The slider's onChange: the model's value for key (nil = Default). Logged so the driver (another Lua state) can read
-- the model and the text a capture would encode.
function A:onChange(key, v)
    local ok, err = pcall(function()
        if not acceptable(key, v) then error(("value %s is not nil or a number in %s's range"):format(tostring(v), key), 0) end
        self.model.rows[key] = v
    end)
    if not ok then self:say("error", "ROWS %s change failed: %s; not written", key, tostring(err)) return end
    self:say("info", "ROWS change %s=%s rows=%s", key, v == nil and "default" or num(v), knobs.encode(self.model.rows))
end

-- Declares the seven knob rows and sliders once per Lua state (core rebuilds them on every open), then story 16's
-- Other enemies row with its four buttons. Returns true when all were declared; a failure is one ERROR line and the
-- rows declared so far stay.
function A:declare()
    if self.declared then return true end
    self.declared = true
    local U = self.ui
    local defs = M.defaults(M.NORMAL, M.NORMAL)
    for _, key in ipairs(M.ORDER) do
        local k = knobs.BY_KEY[key]
        local ok, err = pcall(function()
            local rh = U.row.create{ id = "r-" .. key, like = M.LIKE, label = M.LABELS[key], help = M.HELP[key],
                                     place = intent(M.KNOB_AFTER) }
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

-- Story 16: the Other enemies row (a game-style row right after the enemy slots) and one button per enemy without a
-- card, each opening the popup (opts.onOther) and showing that enemy's summary as its tooltip.
function A:declareOther()
    local U = self.ui
    local ok, err = pcall(function()
        local rh = U.row.create{ id = M.OTHER_ID, like = M.LIKE, label = M.OTHER_LABEL, help = M.OTHER_HELP,
                                 place = intent(self.enemyAt) }
        self.rowH.other = rh
        for _, key in ipairs(cards.OTHER) do
            local tip = cards.otherTip(self.model.rows, key, M.ENEMY[key])
            self.otherH[key] = U.button.create{ id = "b-" .. key, label = M.ENEMY[key], tooltip = tip, place = { row = rh },
                onClick = function()
                    local okC, errC = pcall(function() if self.o.onOther then self.o.onOther(key) end end)
                    if not okC then self:say("error", "ROWS %s button failed: %s", key, tostring(errC)) end
                end }
            self.otherTip[key] = tip
        end
    end)
    if not ok then self:say("error", "ROWS %s could not be declared: %s", M.OTHER_ID, tostring(err)) return false end
    return true
end

-- Story 16: each Other enemies button's tooltip shows its enemy's summary now (only a changed one is set). Story 21:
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

-- Story 21: the groups for core.ui.game.tabs: layout(takeover) with this mod's rows as their handles (a row that could
-- not be declared is left out).
function A:groups(takeover)
    local out = {}
    for k, list in pairs(M.layout(takeover)) do
        local g = {}
        for _, e in ipairs(list) do
            if e:sub(1, 2) == "r-" then
                local key = e == M.OTHER_ID and "other" or e:sub(3)
                local h = self.rowH[key]
                if h then g[#g + 1] = h end
            else
                g[#g + 1] = e
            end
        end
        out[k] = g
    end
    return out
end

local function tabsCreate(self, takeover)
    self.tabsH = self.ui.game.tabs.create{ id = M.TAB_ID, host = M.HOST, container = M.BOX, tabs = M.TABS,
        groups = self:groups(takeover), fallback = M.FALLBACK, selected = M.FIRST,
        onSelect = function(id, how) self:say("info", "TABS select %s how=%s", tostring(id), tostring(how)) end }
    self.takeover = takeover
end

-- Story 21: the tab bar over the CONFIGURE rows and the key-hint bar, declared once per Lua state after the rows.
-- takeover: whether the card takeover is installed (the two duplicate rows go out of every tab). Returns true when
-- both were declared; a failure is one ERROR line, and the rows stay one list (the anchors above).
function A:declareTabs(takeover)
    if self.tabsDeclared then return true end
    self.tabsDeclared = true
    local U = self.ui
    if not (type(U.game) == "table" and type(U.game.tabs) == "table" and type(U.hints) == "table") then
        self.o.warnOnce("rows-tabs-core", "TABS this core has no game tabs or hint bars; the rows stay one list")
        return false
    end
    local ok, err = pcall(tabsCreate, self, takeover == true)
    if not ok then self:say("error", "TABS could not be declared: %s; the rows stay one list", tostring(err)) return false end
    local okH, errH = pcall(function()
        self.hintsH = U.hints.create{ id = M.HINTS_ID, items = M.HINTS, back = function() self:back() end,
                                      place = { host = M.HOST, container = M.HINT_BOX, at = "end" } }
    end)
    if not okH then self:say("error", "HINTS could not be declared: %s", tostring(errH)) end
    self:say("info", "TABS declared %d tabs takeover=%s hints=%s", #M.TABS, tostring(self.takeover), tostring(okH))
    return okH
end

-- Story 21: the card takeover's state at an open (cards.lua's install result): a change puts the two duplicate rows
-- in or out of ENEMIES (the tab bar declared again with the other groups; core keeps its id).
function A:setTakeover(on)
    on = on == true
    if not self.tabsH or on == self.takeover then return end
    local ok, err = pcall(tabsCreate, self, on)
    if ok then self:say("info", "TABS takeover=%s", tostring(on))
    else self.o.warnOnce("rows-tabs-takeover", "TABS the tabs could not follow the card takeover: %s", tostring(err)) end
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
end

-- ---------------------------------------------------------------- the screen (read during the call only)
local function nameOf(w)
    local ok, n = pcall(function() return w:GetFName():ToString() end)
    return ok and type(n) == "string" and n or nil
end
local function childCount(w)
    local ok, n = pcall(function() return w:GetChildrenCount() end)
    n = ok and tonumber(n) or 0
    return n
end
local function childAt(w, i)
    local ok, c = pcall(function() return w:GetChildAt(i) end)
    if ok and c ~= nil then
        local okV, v = pcall(function() return c:IsValid() end)
        if okV and v then return c end
    end
    return nil
end

-- Whether the open screen's widget tree has a widget named name: a bounded depth-first walk from the root (at most
-- WALK_MAX widgets looked at or waiting, WALK_DEPTH levels). nil when the tree can't be read or the budget ran out
-- before the walk was done (unknown, never "missing").
function M.hasNamed(screen, name)
    local ok, root = pcall(function() return screen.WidgetTree.RootWidget end)
    if not ok or root == nil then return nil end
    local ws, ds, seen, cut = { root }, { 0 }, 0, false
    while #ws > 0 do
        if seen >= M.WALK_MAX then return nil end
        local w, d = ws[#ws], ds[#ds]
        ws[#ws], ds[#ds] = nil, nil
        seen = seen + 1
        if nameOf(w) == name then return true end
        if d < M.WALK_DEPTH then
            for i = childCount(w) - 1, 0, -1 do
                if #ws >= M.WALK_MAX then cut = true break end
                local c = childAt(w, i)
                if c then ws[#ws + 1], ds[#ds + 1] = c, d + 1 end
            end
        end
    end
    if cut then return nil end
    return false
end

-- The game.watch callback's opened: the enemy-slot anchor checked (missing: the Other enemies row follows the knob
-- rows, one WARN per Lua state), then every Default slider follows the screen's Difficulty and Classified Minimum.
function A:opened(screen)
    local has = self.o.hasAnchor or M.hasNamed
    local okA, found = pcall(has, screen, M.ENEMY_AFTER)
    if okA and found ~= nil then
        local want = found and M.ENEMY_AFTER or M.KNOB_AFTER
        if not found then
            self.o.warnOnce("rows-anchor", "ROWS %s is missing from the create-world screen; the Other enemies row follows the knob rows", M.ENEMY_AFTER)
        end
        if want ~= self.enemyAt then
            local h = self.rowH.other
            if h then
                local ok, err = pcall(self.ui.place, h, intent(want))
                if not ok then self.o.warnOnce("rows-place", "ROWS the Other enemies row could not be moved: %s", tostring(err)) end
            end
            self.enemyAt = want
        end
    elseif not okA then
        self.o.warnOnce("rows-anchor-read", "ROWS the screen's tree could not be read: %s", tostring(found))
    end
    local diff, cm = self.o.levels(screen)
    self:follow(diff, cm)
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
