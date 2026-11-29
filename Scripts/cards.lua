-- CustomGameSettings: the enemy cards on the create-world screen (spec-difficulty-v1 story 16), taken over through core's
-- function interception (core.fn, core stories 43 and 48). Two parts:
--   * pure data and functions, unit-tested without the game: TYPE_ROW (a card's EnemyType -> its row key), BAT,
--     CARDS (the ten card keys in screen order), OTHER (the four enemies without a card, with their Enabled source or
--     none), summary(rows, key) (the line the cards' tooltips and the enemy tiles show);
--   * the adapter (new): on every opened of the screen, an `any` skip rule on both cards' click paths (onCall opens
--     the popup for that card's enemy) and, per card, a `replace` rule on GetToolTipWidget whose value is core's
--     game-look enemy tooltip (the game's name and threat, the card's Available, our summary and "Click for options");
--     describe(key) (the game's own name and description, read through runOriginal), setEnabled(key, want) and
--     enabled(key) (the card's own click through runOriginal, or the screen's own checkbox handler for the Leech and
--     the Playable Enemy).
-- Story 21 (core 0.38.0): the tooltip shows no STATUS line (core's enemyTooltip without a status); its text is the
-- summary only when something is custom, then "Click for options"; the game's difficulty word stays (its own binding).
-- Holds no UObject between callbacks: the cards and the screen are core.ref handles, dereferenced and checked with the
-- KismetSystemLibrary:IsValid UFunction at each use, freed on closed/lost. The game's texts (names, descriptions) are
-- kept in memory only and never logged (lengths only). Every callback runs under pcall with one log line per failure.
local knobs = require("knobs")

local M = {}
M.ES = "/Game/Graphics/MainMenu/EnemySelect/EnemySlot_Button.EnemySlot_Button_C"
M.BS = "/Game/Graphics/MainMenu/EnemySelect/BatSlot_Button1.BatSlot_Button1_C"
M.CLICK_FN = "BndEvt__EnemySlot_Button_Button_48_K2Node_ComponentBoundEvent_0_OnButtonClickedEvent__DelegateSignature"
M.CLICK = { slot = M.ES .. ":" .. M.CLICK_FN, bat = M.BS .. ":" .. M.CLICK_FN }
M.TIP = { slot = M.ES .. ":GetToolTipWidget", bat = M.BS .. ":GetToolTipWidget" }

-- EEnemyType (a card's EnemyType) -> the row key (knobs.ROWS). The Bat card's EnemyType is unused (0): it is BAT.
M.TYPE_ROW = { [0] = "stalker", [1] = "slugQueen", [2] = "meek", [3] = "mimic", [4] = "psycho", [5] = "husk",
               [6] = "watcher", [7] = "worm", [8] = "apex" }
M.BAT = "bat"
-- The ten cards in the screen's order (EnemyType 0..8, then the Bat).
M.CARDS = {}
for t = 0, 8 do M.CARDS[#M.CARDS + 1] = M.TYPE_ROW[t] end
M.CARDS[#M.CARDS + 1] = M.BAT
M.IS_CARD = {}
for _, k in ipairs(M.CARDS) do M.IS_CARD[k] = true end
-- The four enemies without a card (story 22: their tiles at the end of the card row), in that order.
M.OTHER = { "leech", "infectedDog", "infectedPlayer", "monster" }
-- Their Enabled: the screen's own checkbox handler, called with "disable?" (not enabled), as the game's checkbox does;
-- the property it writes is read back. Infected Dog and Infected Player have none (the game has no on/off for them).
M.SCREEN_ENABLED = {
    leech = { prop = "DisableLeeches",
              handler = "BndEvt__CreateServer_CheckBox_11_K2Node_ComponentBoundEvent_23_OnCheckBoxComponentStateChanged__DelegateSignature" },
    monster = { prop = "NeverSpawnPlayableEnemy",
                handler = "BndEvt__CreateServer_CheckBox_4_K2Node_ComponentBoundEvent_7_OnCheckBoxComponentStateChanged__DelegateSignature" },
}
M.CLICK_HINT = "Click for options"
M.DOT = " \u{B7} " -- " · "
M.MAX_GAME_TEXT = 1024 -- bytes of a game name or description kept (core's wrapped text holds 1,024 characters)
M.MAX_NAME = 128       -- bytes of a name passed to core's enemy tooltip
-- UI design system story 20 (user test pass 2026-11-28, item 6): the game's own cards draw their border as the Border
-- brush of the card's Button_48 WidgetStyle.Normal (the worn strip); it is set to no drawing on every open, under both
-- themes (the card is the game's, its frame is not part of either theme's look). Hovered and Pressed keep their
-- brushes, so a hovered or focused card still shows where it is. ESlateBrushDrawType NoDrawType = 0.
M.CARD_BUTTON, M.NO_DRAW = "Button_48", 0

local function num(v) return (string.format("%.2f", v):gsub("%.?0+$", "")) end

-- summary(rows, key): "Damage 150%", "Damage default", plus " · Insta-kill" when a kill row's box is ticked.
function M.summary(rows, key)
    rows = type(rows) == "table" and rows or {}
    local v = rows["dmg." .. key]
    local s = (type(v) == "number" and v == v) and ("Damage " .. num(v) .. "%") or "Damage default"
    if knobs.IS_KILL_ROW[key] and rows["kill." .. key] == 1 then s = s .. M.DOT .. "Insta-kill" end
    return s
end
-- Story 21: whether an enemy has a custom value (its damage, or a ticked Insta-kill box).
function M.custom(rows, key)
    rows = type(rows) == "table" and rows or {}
    local v = rows["dmg." .. key]
    if type(v) == "number" and v == v then return true end
    return knobs.IS_KILL_ROW[key] == true and rows["kill." .. key] == 1
end
-- The tooltip's text (where the game shows the description): story 21: the summary only when something is custom,
-- then "Click for options".
function M.tipText(rows, key)
    if M.custom(rows, key) then return M.summary(rows, key) .. "\n" .. M.CLICK_HINT end
    return M.CLICK_HINT
end
-- Story 21: an enemy tile's tooltip (story 22; an Other enemies button's before): the card tooltip's text without
-- the difficulty line (the game has none for these): the name (upper case, as the cards show it), then tipText.
function M.otherTip(rows, key, label)
    return string.upper(tostring(label or key)) .. "\n" .. M.tipText(rows, key)
end

-- A key the popup knows: a card or one of the four others.
function M.known(key)
    if M.IS_CARD[key] then return true end
    for _, k in ipairs(M.OTHER) do if k == key then return true end end
    return false
end

-- The click and tooltip paths of a card key.
function M.clickPath(key) return key == M.BAT and M.CLICK.bat or M.CLICK.slot end
function M.tipPath(key) return key == M.BAT and M.TIP.bat or M.TIP.slot end

-- ---------------------------------------------------------------- reading the game (during the call only)
local function try(f) local ok, r = pcall(f) if ok then return r end return nil end
local function text(v)
    if type(v) == "string" then return v end
    if v == nil then return nil end
    local s = try(function() return v:ToString() end)
    return type(s) == "string" and s or nil
end
local function cut(s, n) if type(s) == "string" and #s > n then return s:sub(1, n) end return s end
local function int(v)
    if type(v) ~= "number" then v = tonumber(tostring(v)) end
    if v == nil or v ~= math.floor(v) then return nil end
    return math.tointeger(v)
end
M.int = int
local function bool(v) if v == true or v == false then return v end return nil end

-- ---------------------------------------------------------------- the adapter
local A = {}
A.__index = A

-- opts: fn (core.fn: intercept, release, runOriginal, enemyTooltip), ref/deref/free (core's handles), alive(obj)
-- (Unreal's IsValid UFunction), model (presets' adapter: model.rows), say(level, fmt, ...), warnOnce(key, fmt, ...),
-- onOpen(key, card) (a card's click: open the popup; the card is valid during the call only), quiet (true: no WARN of
-- its own when core.fn is missing, the caller has logged it).
function M.new(opts)
    return setmetatable({ o = opts, fn = opts.fn, cards = {}, tips = {}, clickId = {}, screenH = nil, opens = 0 }, A)
end

function A:say(level, fmt, ...) self.o.say(level, fmt, ...) end

-- Whether core.fn can take the cards over (core 0.31.0: intercept, runOriginal, enemyTooltip).
function A:usable()
    local f = self.fn
    return type(f) == "table" and type(f.intercept) == "function" and type(f.runOriginal) == "function"
        and type(f.enemyTooltip) == "function"
end

local function release(self, h) if h ~= nil and self.o.free then pcall(self.o.free, h) end end

-- Frees every card and screen handle (closed, lost, and before each opened), and releases the cards' tooltip rules:
-- core drops a rule only once its target is gone, and a closed screen's cards live on until a GC, so their rules would
-- still count toward core's 16 per mod at the next open (seen in the VM, 2026-11-22). The click rules stay.
function A:forget()
    for key, c in pairs(self.cards) do
        if c.tipId ~= nil and self.fn and type(self.fn.release) == "function" then
            local ok, err = pcall(self.fn.release, c.tipId)
            if not ok then self.o.warnOnce("cards-release-" .. key, "CARDS the %s tooltip rule could not be released: %s", key, tostring(err)) end
        end
        release(self, c.h)
    end
    self.cards = {}
    release(self, self.screenH)
    self.screenH = nil
end

-- A live card or screen from its handle, else nil.
function A:live(h)
    if h == nil or not self.o.deref then return nil end
    local ok, o = pcall(self.o.deref, h)
    if not ok or o == nil then return nil end
    if self.o.alive and not self.o.alive(o) then return nil end
    return o
end
function A:card(key) local c = self.cards[key] return c and self:live(c.h) or nil end
function A:screen() return self:live(self.screenH) end

-- The screen's cards: { key = card } (EnemySlotButtons by EnemyType, then BatSlot), and the problems seen.
local function cardsOf(screen, alive)
    local out, problems = {}, {}
    local arr = try(function() return screen.EnemySlotButtons end)
    local n = arr and int(try(function() return arr:GetArrayNum() end)) or 0
    for i = 1, math.min(n or 0, 32) do
        local c = try(function() return arr[i] end)
        local t = c and int(try(function() return c.EnemyType end))
        local key = t and M.TYPE_ROW[t]
        if not key then problems[#problems + 1] = ("card %d has EnemyType %s"):format(i, tostring(t))
        elseif out[key] then problems[#problems + 1] = ("two cards for %s"):format(key)
        else out[key] = c end
    end
    local b = try(function() return screen.BatSlot end)
    if b ~= nil and alive and alive(b) then out[M.BAT] = b else problems[#problems + 1] = "no Bat card" end
    return out, problems
end

-- The game's own tooltip panel of a card (its name, threat and description), read only for the strings. id: the
-- card's tooltip rule (nil: none yet, the original runs anyway).
function A:original(card, id)
    local function call() return card:GetToolTipWidget() end
    local okW, w
    if id ~= nil then okW, w = pcall(self.fn.runOriginal, id, call) else okW, w = pcall(call) end
    if not okW or w == nil then return nil, okW and "no widget" or tostring(w) end
    return { name = cut(text(try(function() return w.Name end)), M.MAX_GAME_TEXT),
             threat = int(try(function() return w.Diffculty end)),
             description = cut(text(try(function() return w.Description end)), M.MAX_GAME_TEXT) }
end

-- The tooltip values of a card key now (the game's name and threat as read at opened).
function A:tipValues(key, card)
    local c = self.cards[key] or {}
    local threat = c.threat
    if threat == nil or threat < 0 or threat > 3 then threat = 2 end
    -- story 21: no status (core 0.38.0 then shows no STATUS line)
    return { name = cut(c.name or "", M.MAX_NAME), threat = threat, text = M.tipText(self.o.model.rows, key) }
end

-- unframe(card) -> true | false: the card's resting border off (see M.CARD_BUTTON). A card without that brush stays as it
-- is (false, one WARN per Lua state).
function A:unframe(card)
    local ok, err = pcall(function() card[M.CARD_BUTTON].WidgetStyle.Normal.DrawAs = M.NO_DRAW end)
    if not ok then self.o.warnOnce("cards-unframe", "CARDS a card's border could not be removed (%s); it keeps the game's", tostring(err)) end
    return ok
end

-- opened(screen): the handles, the game's names and threats, then the click and tooltip rules (installed again on
-- every open: the same key keeps its id; the tooltip rules end with their cards). Returns the number of cards taken
-- over (0 when core.fn can't, with one WARN per Lua state).
function A:opened(screen)
    self:forget()
    self.opens = self.opens + 1
    local okS, h = pcall(self.o.ref, screen)
    if okS then self.screenH = h end
    if not self:usable() then
        -- opts.quiet: the caller (main.lua) has already said why, in its one WARN for this core
        if self.o.quiet then return 0 end
        self.o.warnOnce("cards-fn","CARDS core.fn (intercept, runOriginal, enemyTooltip) is not available; the enemy cards stay stock")
        return 0
    end
    local found, problems = cardsOf(screen, self.o.alive)
    for _, p in ipairs(problems) do self.o.warnOnce("cards-" .. p, "CARDS %s; that card stays stock", p) end
    for _, key in ipairs(M.CARDS) do
        local c = found[key]
        if c ~= nil then
            self:unframe(c)
            local okR, ch = pcall(self.o.ref, c)
            if okR and ch ~= nil then
                -- The game's name and threat, read once per Lua state (each read makes a throwaway game panel).
                local known = self.names and self.names[key]
                if not known then
                    local g = self:original(c, nil)
                    if g then known = { name = g.name, threat = g.threat } end
                    if g and g.name and g.threat ~= nil then -- an incomplete read: used now, read again next open
                        self.names = self.names or {}
                        self.names[key] = known
                    end
                end
                self.cards[key] = { h = ch, name = known and known.name, threat = known and known.threat }
            end
        end
    end
    -- The click: one any rule per card class; onCall opens the popup for that card's enemy.
    for _, which in ipairs({ "slot", "bat" }) do
        local ok, id = pcall(self.fn.intercept, { fn = M.CLICK[which], action = "skip", onCall = function(card)
            local okC, errC = pcall(self.clicked, self, which, card)
            if not okC then self:say("error", "CARDS click failed: %s", tostring(errC)) end
        end })
        if ok then self.clickId[which] = id
        else
            self.clickId[which] = nil
            self:say("warn", "CARDS the %s click could not be taken over (%s); %s stock", which, tostring(id),
                which == "bat" and "the Bat card stays" or "the enemy cards stay")
        end
    end
    -- The tooltips: one exact replace rule per card, its value core's enemy tooltip (a tip kept per key).
    local n = 0
    for _, key in ipairs(M.CARDS) do
        local c = self.cards[key]
        local card = c and self:live(c.h)
        if card then
            local ok, err = pcall(function()
                local v = self:tipValues(key, card)
                local tip = self.tips[key]
                if tip then tip:set(v) else tip = self.fn.enemyTooltip(v) self.tips[key] = tip end
                c.tipId = self.fn.intercept{ fn = M.tipPath(key), target = card, action = "replace", value = tip }
            end)
            if ok then n = n + 1
            else self:say("warn", "CARDS the %s tooltip could not be taken over (%s); its tooltip stays stock", key, tostring(err)) end
        end
    end
    self:say("info", "CARDS opened cards=%d tips=%d click=%s bat=%s", (function() local k = 0 for _ in pairs(self.cards) do k = k + 1 end return k end)(),
        n, tostring(self.clickId.slot), tostring(self.clickId.bat))
    return n
end

-- onCall of a click rule (the next frame after a skipped click): the popup for that card's enemy.
function A:clicked(which, card)
    local key
    if which == "bat" then key = M.BAT
    else
        local t = int(try(function() return card.EnemyType end))
        key = t and M.TYPE_ROW[t]
    end
    if not key then self:say("warn", "CARDS a click on an unknown card; nothing opened") return end
    self:say("info", "CARDS click %s", key)
    if self.o.onOpen then self.o.onOpen(key, card) end
end

-- Every tooltip shows the model and its card's Available now (after an Enabled change, a preset select, an open and a
-- popup change). A card whose tip can't be set keeps its last values (one WARN per key).
function A:refreshTips()
    for _, key in ipairs(M.CARDS) do
        local tip = self.tips[key]
        local card = self.cards[key] and self:card(key)
        if tip and card then
            local ok, err = pcall(function() tip:set(self:tipValues(key, card)) end)
            if not ok then self.o.warnOnce("cards-tip-" .. key, "CARDS the %s tooltip could not be updated: %s", key, tostring(err)) end
        end
    end
end

-- describe(key) -> name, description (the game's, in the player's language) or nil: through the card's tooltip rule
-- (runOriginal), so the game's own panel is made once and only its strings are kept. Cardless enemies: nil.
function A:describe(key)
    if not M.IS_CARD[key] then return nil end
    local card = self:card(key)
    if not card then return nil end
    local g, why = self:original(card, self.cards[key].tipId)
    if not g then self.o.warnOnce("cards-describe", "CARDS the game's description could not be read (%s)", tostring(why)) return nil end
    self:say("debug", "CARDS describe %s name=%d bytes description=%d bytes", key, #(g.name or ""), #(g.description or ""))
    return g.name, g.description
end

-- enabled(key) -> true | false | nil: a card's Available, the screen's property for the Leech and the Playable
-- Monster, nil for the Infected Dog and the Infected Player (and anything gone).
function A:enabled(key)
    if M.IS_CARD[key] then
        local card = self:card(key)
        if not card then return nil end
        return bool(try(function() return card.Available end))
    end
    local s = M.SCREEN_ENABLED[key]
    if not s then return nil end
    local screen = self:screen()
    if not screen then return nil end
    local v = bool(try(function() return screen[s.prop] end))
    if v == nil then return nil end
    return not v
end

-- setEnabled(key, want) -> "ok" | "refused" | "gone". A card: only when want differs from Available, its own click
-- event through runOriginal (the game's SafetyCheck, game-instance write and redraw), then Available read back
-- (unchanged: the game refused, the last enemy besides the Worm). The Leech and the Playable Enemy: the screen's own
-- checkbox handler with "disable?", then the property read back.
function A:setEnabled(key, want)
    want = want == true
    if M.IS_CARD[key] then
        local card = self:card(key)
        if not card then return "gone" end
        local cur = bool(try(function() return card.Available end))
        if cur == nil then return "gone" end -- unreadable: never click blind
        if cur == want then return "ok" end
        local id = self.clickId[key == M.BAT and "bat" or "slot"]
        local function click() card[M.CLICK_FN](card) end
        local ok, err
        if id ~= nil then ok, err = pcall(self.fn.runOriginal, id, click) else ok, err = pcall(click) end
        if not ok then self:say("warn", "CARDS %s Enabled could not be set: %s", key, tostring(err)) return "gone" end
        local now = bool(try(function() return card.Available end))
        self:say("info", "CARDS enabled %s want=%s now=%s", key, tostring(want), tostring(now))
        if now == want then return "ok" end
        if now == cur then return "refused" end -- unchanged: the game's SafetyCheck refused
        return "gone" -- unreadable afterwards: nothing to say it refused
    end
    local s = M.SCREEN_ENABLED[key]
    if not s then return "gone" end
    local screen = self:screen()
    if not screen then return "gone" end
    local ok, err = pcall(function() screen[s.handler](screen, not want) end)
    if not ok then self:say("warn", "CARDS %s Enabled could not be set: %s", key, tostring(err)) return "gone" end
    local now = self:enabled(key)
    self:say("info", "CARDS enabled %s want=%s now=%s (%s=%s)", key, tostring(want), tostring(now), s.prop, tostring(now == nil and "?" or not now))
    if now == want then return "ok" end
    return "gone"
end

-- Story 21: whether the card takeover is installed (the click rule on the cards): rows.lua keeps the two duplicate rows
-- out of the tabs only then.
function A:installed() return self:usable() and self.clickId.slot ~= nil end

-- The click rule ids (the driver-free tests and the popup's logging).
function A:rules() return self.clickId.slot, self.clickId.bat end

-- closed / lost: the handles go and the tooltip rules are released (the click rules stay for the next open).
function A:closed() self:forget() end

return M
