-- CustomGameSettings: the per-enemy popup (spec-difficulty-v1 story 16): one core window, id "enemy", opened over the
-- create-world screen (core story 46: screen.open{ over = "createServer", returnTo = <the card that opened it> }) for one
-- enemy at a time. Its elements are declared once per Lua state, at the first open, and re-filled for each enemy:
--   the heading (the game's name for a card, our label otherwise), the game's description wrapped (core story 47; cards
--   only), an Enabled box (cards, the Leech and the Playable Enemy; cards.lua sets it the game's own way), the
--   damage slider (the same model key, range, step, hint and tooltip as the old inline row: "dmg.<enemy>"), the
--   Insta-kill box (the eight kill rows only: "kill.<enemy>"), and the refusal note (after the game refused to disable
--   the last enemy besides the Worm, until the popup closes or the state changes).
-- The slider and the boxes write the model through rows.lua's own onChange (the same ROWS change lines), then
-- opts.onChanged() refreshes the cards' tooltips and the enemy tiles. sync(diff, cm) refreshes an open popup
-- (presets' onRows: an open, a preset select, a picker change). Holds no UObject: the card that opened it goes to core
-- as returnTo (core keeps a weak handle); the game's description is kept as a string while the popup is open and never
-- logged (its length only). Every callback runs under pcall with one log line per failure.
-- Story 23 (core 0.37.0's row markers): the Damage and Insta-kill rows are marker rows: a dot while dmg.<enemy> is set
-- or kill.<enemy> ticked; Y on the focused row or a click on its dot resets it to Default (nil) through the model. The
-- Enabled row has none (it is the game's state). A hint bar in the window: Y RESET ROW, with core's B BACK.
local knobs = require("knobs")
local rows = require("rows")
local cards = require("cards")

local M = {}
M.ID = "enemy"
M.HOST = "createServer"
M.THEME = rows.THEME -- UI design system story 5: the popup in Create World's theme
M.WRAP = 560        -- the description's wrap width (canvas units)
M.LABEL_W = 180     -- the labels' minimum width, so the controls line up
M.ENABLED_TEXT, M.DAMAGE_TEXT = "Enabled", "Damage"
M.REFUSED = "At least one enemy besides the Worm must stay enabled."
M.RETRY_MS = 100    -- a window class still cold inside a callback: one more try on the next frame
M.HINTS_ID = "p-hints"
-- Story 23 (B BACK is core's, at the right). UI design system story 32: Delete on the keyboard (kb), and a click resets the
-- row that last held focus (core.ui.row.resetFocused on this window).
M.HINTS = { { key = "y", kb = "del", label = "RESET ROW" } }

local DMG = knobs.BY_KEY["dmg.meek"] -- every dmg.* slider has the same range and step (knobs.lua)
M.MIN, M.MAX, M.STEP = DMG.min, DMG.max, DMG.step

-- Whether an enemy's popup has an Enabled box (cards and the two screen checkboxes), and an Insta-kill box.
function M.hasEnabled(key) return cards.IS_CARD[key] == true or cards.SCREEN_ENABLED[key] ~= nil end
function M.hasKill(key) return knobs.IS_KILL_ROW[key] == true end

local A = {}
A.__index = A

-- opts: ui (core.ui), cards (cards.lua's adapter), rowsA (rows.lua's adapter: its onChange writes the model and logs),
-- model (presets' adapter: model.rows), say(level, fmt, ...), warnOnce(key, fmt, ...), onChanged() (after any change),
-- later(ms, fn) (ExecuteInGameThreadWithDelay by default), ref/deref/free (core's handles, for a retried open),
-- alive(obj) (Unreal's IsValid UFunction: a retried open passes returnTo only while it is live).
function M.new(opts)
    local self = setmetatable({ o = opts, ui = opts.ui, el = nil, win = nil, key = nil, desc = nil, noteShown = false,
                                watching = false, diff = nil, cm = nil, bound = nil, sliderKey = nil }, A)
    -- Story 27: the bound actions' check: the popup is still open for the enemy the control was filled for.
    self.checkStill = function(key) return self.key == key and self:isOpen() end
    return self
end

function A:say(level, fmt, ...) self.o.say(level, fmt, ...) end

-- A control's callback under pcall: one ERROR line per failure, nothing thrown into core.
function A:guard(what, f, ...)
    local ok, err = pcall(f, ...)
    if not ok then self:say("error", "POPUP %s change failed: %s", what, tostring(err)) end
end

function A:isOpen()
    if not self.win then return false end
    local ok, v = pcall(self.ui.screen.isOpen, self.win)
    return ok and v == true
end

-- The elements, once (the window must be open: they are placed on it). A failure is one ERROR line; the popup then
-- shows what was declared.
function A:declare(key)
    if self.el then return true end
    local U, win = self.ui, self.win
    local el = {}
    self.el = el
    local function at(gap) return { screen = win, corner = "top-left", gap = gap or "normal" } end
    local function label(id, text, rh) return U.text.create{ id = id, text = text, place = { row = rh }, style = { font = "body", minWidth = M.LABEL_W } } end
    local ok, err = pcall(function()
        el.title = U.text.create{ id = "p-title", text = "", place = at(), style = { font = "heading" } }
        el.desc = U.text.create{ id = "p-desc", text = "", place = at("tight"), style = { font = "small" }, wrap = M.WRAP }
        el.onRow = U.row.create{ id = "p-r-on", place = at() }
        el.onText = label("p-on-t", M.ENABLED_TEXT, el.onRow)
        -- Story 27 (bound actions): the boxes and the marker rows carry the enemy they were filled for (bindFor) and
        -- core refuses a click that no longer matches (checkStill); the handlers act on that enemy, not on self.key.
        self.fOn = function(_, c, key) self:guard("enabled", self.enabledChanged, self, c == true, key) end
        self.fDmgReset = function(_, how, key) self:guard("damage reset", self.resetRow, self, "dmg", how, key) end
        self.fKill = function(_, c, key) self:guard("insta-kill", self.changed, self, "kill", c == true and 1 or nil, key) end
        self.fKillReset = function(_, how, key) self:guard("insta-kill reset", self.resetRow, self, "kill", how, key) end
        self.at = at
        el.on = U.checkbox.create{ id = "p-on", checked = false, place = { row = el.onRow }, onChange = self.fOn,
            target = key, check = self.checkStill }
        el.dmgRow = U.row.create{ id = "p-r-dmg", place = at(), marker = true, onReset = self.fDmgReset,
            target = key, check = self.checkStill }
        el.dmgText = label("p-dmg-t", M.DAMAGE_TEXT, el.dmgRow)
        el.dmg = U.slider.create{ id = "p-dmg", min = M.MIN, max = M.MAX, step = M.STEP, value = nil, defaultValue = 100,
            hint = rows.hint("dmg.meek", 100), place = { row = el.dmgRow },
            onChange = function(_, v) self:guard("damage", self.sliderChanged, self, v) end }
        el.killRow = U.row.create{ id = "p-r-kill", place = at(), marker = true, onReset = self.fKillReset,
            target = key, check = self.checkStill }
        el.killText = label("p-kill-t", rows.KILL_TEXT, el.killRow)
        el.kill = U.checkbox.create{ id = "p-kill", checked = false, place = { row = el.killRow }, onChange = self.fKill,
            target = key, check = self.checkStill }
        el.note = U.text.create{ id = "p-note", text = M.REFUSED, place = at(), style = { font = "small" }, wrap = M.WRAP }
        U.text.setVisible(el.note, false)
    end)
    if not ok then self:say("error", "POPUP its elements could not be declared: %s", tostring(err)) return false end
    -- story 23: the hint bar (a failure leaves the popup without hints; Y and B still work)
    local okH, errH = pcall(function()
        local items = { { key = "y", kb = "del", label = M.HINTS[1].label, onClick = function() self:resetFocused() end } }
        el.hints = U.hints.create{ id = M.HINTS_ID, items = items, place = { screen = win } }
    end)
    if not okH then self:say("error", "POPUP its hint bar could not be declared: %s", tostring(errH)) end
    self.bound = key
    self:say("info", "POPUP declared")
    return true
end

-- UI design system story 32: a click on RESET ROW: the row that last held focus in the popup (the Damage or the Insta-kill
-- row) back to Default, as Delete does. Never raises.
function A:resetFocused()
    local f = self.ui.row and self.ui.row.resetFocused
    if type(f) ~= "function" or not self.win then return false end
    local ok, r = pcall(f, self.win)
    if not ok then self.o.warnOnce("popup-reset-click", "POPUP RESET ROW's click failed: %s", tostring(r)) return false end
    self:say("info", "POPUP reset row by click ran=%s", tostring(r))
    return r == true
end

-- Story 27: binds the boxes and the marker rows to key (core's target): creating the same ids again replaces target and
-- check (nothing else changes: the callers set the state, tooltips and visibility after). A failure leaves the old
-- target, so a click on the old enemy's binding is refused by checkStill (the popup is for another enemy now).
function A:bind(key)
    local el = self.el
    if not el or self.bound == key then return end
    local U = self.ui
    local ok, err = pcall(function()
        U.checkbox.create{ id = "p-on", checked = false, place = { row = el.onRow }, onChange = self.fOn, target = key, check = self.checkStill }
        U.row.create{ id = "p-r-dmg", place = self.at(), marker = true, onReset = self.fDmgReset, target = key, check = self.checkStill }
        U.row.create{ id = "p-r-kill", place = self.at(), marker = true, onReset = self.fKillReset, target = key, check = self.checkStill }
        U.checkbox.create{ id = "p-kill", checked = false, place = { row = el.killRow }, onChange = self.fKill, target = key, check = self.checkStill }
    end)
    if ok then self.bound = key
    else self.o.warnOnce("popup-bind", "POPUP its controls could not be bound to %s: %s", tostring(key), tostring(err)) end
end

local function set(self, what, f, ...)
    local ok, err = pcall(f, ...)
    if not ok then self.o.warnOnce("popup-set-" .. what, "POPUP %s could not be set: %s", what, tostring(err)) end
    return ok
end

function A:showNote(on)
    if not self.el or not self.el.note then return end
    if set(self, "note", self.ui.text.setVisible, self.el.note, on) then self.noteShown = on end
end

-- The Enabled box shows the game's state now (cards.enabled); false when it can't be read.
function A:fillEnabled()
    local el, key = self.el, self.key
    if not (el and key) then return end
    if el.onRow then set(self, "enabled row", self.ui.row.setVisible, el.onRow, M.hasEnabled(key)) end
    if el.on and M.hasEnabled(key) then set(self, "enabled", self.ui.checkbox.set, el.on, self.o.cards:enabled(key) == true) end
end

-- The slider and the Insta-kill box show the model; the slider's Default follows the screen's difficulty.
function A:fillModel(diff, cm)
    local el, key = self.el, self.key
    if not (el and key) then return end
    local U, rowsM = self.ui, self.o.model.rows
    local dk = "dmg." .. key
    local defs = rows.defaults(diff or self.diff or rows.NORMAL, cm or self.cm or rows.NORMAL)
    if el.dmg then
        local v = rowsM[dk]
        if not rows.acceptable(dk, v) then v = nil end
        if set(self, "damage", U.slider.set, el.dmg, v) then self.sliderKey = key end
        set(self, "damage default", U.slider.setDefault, el.dmg, defs[dk], rows.hint(dk, defs[dk]))
    end
    if el.killRow then set(self, "insta-kill row", U.row.setVisible, el.killRow, M.hasKill(key)) end
    if el.kill and M.hasKill(key) then set(self, "insta-kill", U.checkbox.set, el.kill, rowsM["kill." .. key] == 1) end
    self:fillMarks()
end

-- Story 23: the Damage and Insta-kill rows' dots show the model (custom: set, or ticked).
function A:fillMarks()
    local el, key = self.el, self.key
    if not (el and key) then return end
    local U, rowsM = self.ui, self.o.model.rows
    if el.dmgRow then set(self, "damage dot", U.row.setMarker, el.dmgRow, rows.isCustom(rowsM, "dmg." .. key)) end
    if el.killRow then set(self, "insta-kill dot", U.row.setMarker, el.killRow, M.hasKill(key) and rows.isCustom(rowsM, "kill." .. key)) end
end

-- Story 23: Y on the Damage ("dmg") or Insta-kill ("kill") row, or a click on its dot: that value back to Default (nil)
-- through rows.lua's onChange (its ROWS change line), the control showing Default, the dots and the cards following.
function A:resetRow(what, how, bound)
    local key, el = self.key, self.el
    if not (key and el) or (bound ~= nil and bound ~= key) then return end
    if what == "kill" and not M.hasKill(key) then return end
    local mk = (what == "kill" and "kill." or "dmg.") .. key
    self:say("info", "POPUP reset %s how=%s", mk, tostring(how))
    if self.o.model.rows[mk] ~= nil then self.o.rowsA:onChange(mk, nil) end
    if what == "kill" then set(self, "insta-kill", self.ui.checkbox.set, el.kill, false)
    else set(self, "damage", self.ui.slider.set, el.dmg, nil) end
    self:fillMarks()
    self:notify()
end

-- Re-fills every element for key (the heading, the description, the tooltips, the boxes and the slider).
function A:fill(key)
    local U, el = self.ui, self.el
    self.key = key
    self.sliderKey = nil -- story 27: shown again once the slider is filled for key
    self:bind(key)
    local name, desc = self.o.cards:describe(key)
    self.desc = desc
    local heading = (type(name) == "string" and name ~= "") and name or rows.ENEMY[key]:upper()
    set(self, "heading", U.text.set, el.title, heading)
    local hasDesc = type(desc) == "string" and desc ~= ""
    if hasDesc then set(self, "description", U.text.set, el.desc, desc) end
    set(self, "description", U.text.setVisible, el.desc, hasDesc)
    set(self, "damage tooltip", U.slider.setTooltip, el.dmg, rows.HELP["dmg." .. key])
    if M.hasKill(key) then set(self, "insta-kill tooltip", U.checkbox.setTooltip, el.kill, rows.KILL_TIP["kill." .. key]) end
    self:showNote(false)
    self:fillEnabled()
    self:fillModel()
    self:say("info", "POPUP open %s enabled=%s %s description=%d bytes", key, tostring(self.o.cards:enabled(key)),
        cards.summary(self.o.model.rows, key), hasDesc and #desc or 0)
end

-- Watches this mod's windows once: the popup's closed or lost forgets its enemy and its strings.
function A:watch()
    if self.watching then return true end
    local ok, err = pcall(self.ui.screen.watch, function(_, info)
        if type(info) ~= "table" or info.id ~= M.ID then return end
        if info.event == "closed" or info.event == "lost" then
            local okC, errC = pcall(self.onClosed, self, info.event, info.reason)
            if not okC then self:say("error", "POPUP close failed: %s", tostring(errC)) end
        end
    end)
    if not ok then self:say("warn", "POPUP could not watch its window: %s", tostring(err)) return false end
    self.watching = true
    return true
end

function A:onClosed(event, reason)
    local key = self.key
    self.key, self.desc, self.sliderKey = nil, nil, nil
    if self.noteShown then self:showNote(false) end
    self:say("info", "POPUP closed %s (%s%s)", tostring(key), tostring(event), reason and (" " .. tostring(reason)) or "")
end

-- open(key, returnTo): the popup for key over the create-world screen; returnTo (a widget, valid during the call: the
-- card that opened it, or nil) gets keyboard focus back when it closes. Returns true when it opened. A window class
-- still cold inside a callback is tried once more on the next frame.
function A:open(key, returnTo, retried)
    if not cards.known(key) then self:say("warn", "POPUP unknown enemy %s", tostring(key)) return false end
    self:watch()
    -- Story 21 (core 0.36.0's dismiss): a click outside the popup closes it as B does (a slider box in edit commits first).
    -- UI design system story 5: the popup in Create World's theme (rows.lua M.THEME; the player's Theme setting wins)
    local ok, win = pcall(self.ui.screen.open, { id = M.ID, close = true, over = M.HOST, returnTo = returnTo, dismiss = "outside",
        theme = M.THEME })
    if not ok then
        local msg = tostring(win)
        if not retried and msg:find("callback", 1, true) then
            local h
            if returnTo ~= nil and self.o.ref then local okR, r = pcall(self.o.ref, returnTo) if okR then h = r end end
            local later = self.o.later or ExecuteInGameThreadWithDelay
            local okL = pcall(later, M.RETRY_MS, function()
                -- returnTo only when it is still live a frame later (Unreal's IsValid UFunction); else nil
                local w
                if h and self.o.deref then
                    local okD, o = pcall(self.o.deref, h)
                    if okD and o ~= nil and self.o.alive then
                        local okA, live = pcall(self.o.alive, o)
                        if okA and live then w = o end
                    end
                end
                local okO, errO = pcall(self.open, self, key, w, true)
                if h and self.o.free then pcall(self.o.free, h) end
                if not okO then self:say("error", "POPUP open failed: %s", tostring(errO)) end
            end)
            if okL then return false end
            if h and self.o.free then pcall(self.o.free, h) end
        end
        self:say("warn", "POPUP %s could not open: %s", key, msg)
        return false
    end
    self.win = win
    if not self:declare(key) and not self.el then return false end
    self:fill(key)
    return true
end

-- The Enabled box changed (a real click or Accept): the game's own way (cards.setEnabled), then the box shows what the
-- game did; a refusal shows the note.
function A:enabledChanged(want, bound)
    local key, el = self.key, self.el
    if not (key and el) or (bound ~= nil and bound ~= key) then return end
    local r = self.o.cards:setEnabled(key, want)
    local now = self.o.cards:enabled(key)
    if r ~= "ok" or now ~= want then set(self, "enabled", self.ui.checkbox.set, el.on, now == true) end
    self:showNote(r == "refused")
    self:say("info", "POPUP enabled %s want=%s result=%s now=%s", key, tostring(want), r, tostring(now))
    self:notify()
end

-- The slider ("dmg") or the Insta-kill box ("kill") changed: the model through rows.lua's onChange.
function A:changed(what, v, bound)
    local key = self.key
    if not key or (bound ~= nil and bound ~= key) then return end
    local mk = (what == "kill" and "kill." or "dmg.") .. key
    if what == "kill" and not M.hasKill(key) then return end
    self.o.rowsA:onChange(mk, v)
    self:fillMarks() -- story 23
    self:notify()
end

-- Story 27: the slider has no bound action in core 0.52.0, so its handler checks the stamp itself: the enemy the slider
-- was last filled for (sliderKey) must be the popup's enemy, and the popup open. A refused change logs one WARN.
function A:sliderChanged(v)
    local key = self.key
    if not key or self.sliderKey ~= key or not self:isOpen() then
        self:say("warn", "POPUP damage change refused: the slider is not showing %s (shown for %s)", tostring(key), tostring(self.sliderKey))
        return
    end
    self:changed("dmg", v, key)
end

function A:notify()
    if not self.o.onChanged then return end
    local ok, err = pcall(self.o.onChanged)
    if not ok then self:say("error", "POPUP refresh failed: %s", tostring(err)) end
end

-- presets' onRows (an open, a preset select, a picker change): an open popup shows the model and the game's state;
-- the note goes (the state changed).
function A:sync(diff, cm)
    self.diff, self.cm = diff, cm
    if not self.key or not self.el then return end
    if not self:isOpen() then return end
    self:showNote(false)
    self:fillEnabled()
    self:fillModel(diff, cm)
end

return M
