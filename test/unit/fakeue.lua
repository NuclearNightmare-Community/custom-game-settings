-- A fake UE4SS for CustomGameSettings' unit tests: worlds, a player controller, KismetSystemLibrary (IsServer, IsStandalone,
-- IsValid as a UFunction) and the globals main.lua, world.lua and hits.lua use (StaticFindObject, FindFirstOf,
-- FindAllOf, RegisterLoadMapPostHook, RegisterHook / UnregisterHook, ExecuteInGameThreadWithDelay,
-- LoopInGameThreadWithDelay, print). Plus a tiny test harness.
-- RegisterHook keeps every registration in W.hooks[path] (a list of { pre, post, id }); W.fire(path, ...) calls the
-- live pre callbacks, W.firePost(path, ...) the post ones. A path listed in W.missing fails to register (an unloaded
-- class). W.later holds the delayed game-thread callbacks; W.runLater() runs them.
local F = {}

local function fstrW(s) return { ToString = function() return s end } end
local Obj = {}
Obj.__index = Obj
function Obj:IsValid() return not self._gone end
function Obj:GetFullName() if self._badName then error("GetFullName: boom") end return self._full end
function Obj:GetWorld() return self._world end

function F.new()
    local W = { byPath = {}, printed = {}, loadMapHooks = {}, kslCalls = 0, hooks = {}, missing = {}, all = {},
                later = {}, unregistered = 0, nextId = 0 }
    -- A world: role = "standalone" (the menu), "host" (listen server) or "client".
    function W.world(path, role)
        local w = setmetatable({ _full = "World " .. path, _role = role or "standalone" }, Obj)
        return w
    end
    -- What the LoadMap post-hook receives: a RemoteUnrealParam (world:get()).
    function W.param(w) return { get = function() return w end } end
    W.menu = W.world("/Game/Maps/NewMainMenu.NewMainMenu", "standalone")
    W.match = W.world("/Game/Maps/SmallLoweIsland/SmallMap.SmallMap", "host")
    W.pc = setmetatable({ _full = "BP_NNFirstPersonPlayerController_C /Game/Maps/NewMainMenu.NewMainMenu:PersistentLevel.PC_1", _world = W.menu }, Obj)

    local K = setmetatable({ _full = "KismetSystemLibrary /Script/Engine.Default__KismetSystemLibrary" }, Obj)
    function K:IsServer(w)
        W.kslCalls = W.kslCalls + 1
        if W.serverFails then error("IsServer: boom") end
        return w._role ~= "client"
    end
    function K:IsStandalone(w)
        W.kslCalls = W.kslCalls + 1
        if W.standaloneFails then error("IsStandalone: boom") end
        return w._role == "standalone"
    end
    W.ksl = K
    W.byPath["/Script/Engine.Default__KismetSystemLibrary"] = K
    -- Story 6: ProjectSavedDir (W.savedDir; under -userdir in a dev copy).
    W.savedDir = "C:/nn/copy/_userdir/Saved/"
    W.byPath["/Script/Engine.Default__BlueprintPathsLibrary"] = setmetatable({ _full = "BlueprintPathsLibrary /Script/Engine.Default__BlueprintPathsLibrary" }, {
        __index = function(t, k)
            if k == "ProjectSavedDir" then return function() if W.savedDirFails then error("ProjectSavedDir: boom") end return fstrW(W.savedDir) end end
            return Obj[k]
        end })
    W.byPath["/Script/Engine.KismetSystemLibrary:IsValid"] = setmetatable({}, {
        __call = function(_, cdo, o) return not (o._gone or o._garbage) end,
        __index = { IsValid = function() return true end } })

    W.env = {
        StaticFindObject = function(p)
            local o = W.byPath[p]
            if o then return o end
            return setmetatable({ _gone = true, _full = "None" }, Obj)
        end,
        FindFirstOf = function(short) if short == "PlayerController" then return W.pc end return nil end,
        RegisterLoadMapPostHook = function(fn) W.loadMapHooks[#W.loadMapHooks + 1] = fn end,
        FindAllOf = function(short) return W.all[short] end,
        RegisterHook = function(path, pre, post)
            if W.missing[path] then error("Tried to register a hook with Lua function 'RegisterHook' but no UFunction with the specified name was found.") end
            W.nextId = W.nextId + 1
            local list = W.hooks[path] or {}
            W.hooks[path] = list
            list[#list + 1] = { pre = pre, post = post, id = W.nextId }
            return W.nextId, W.nextId + 100000
        end,
        UnregisterHook = function(path, pre)
            local list = W.hooks[path] or {}
            for i = #list, 1, -1 do if list[i].id == pre then table.remove(list, i) W.unregistered = W.unregistered + 1 end end
        end,
        ExecuteInGameThreadWithDelay = function(ms, fn) W.later[#W.later + 1] = { ms = ms, fn = fn } end,
        LoopInGameThreadWithDelay = function(ms, fn) W.later[#W.later + 1] = { ms = ms, fn = fn, loop = true } return #W.later end,
        CancelDelayedAction = function() end,
    }
    -- A UE4SS hook parameter (RemoteUnrealParam).
    function W.p(v) return { get = function() return v end } end
    function W.fire(path, ...)
        local n = 0
        for _, h in ipairs(W.hooks[path] or {}) do n = n + 1 h.pre(...) end
        return n
    end
    function W.firePost(path, ...) for _, h in ipairs(W.hooks[path] or {}) do if h.post then h.post(...) end end end
    function W.count(path) return #(W.hooks[path] or {}) end
    function W.runLater()
        local l = W.later
        W.later = {}
        for _, e in ipairs(l) do e.fn() end
        return #l
    end
    return W
end

-- Installs W's globals into _G. UE4SS's async helpers fail loudly: CustomGameSettings must not use them.
function F.install(W)
    for k, v in pairs(W.env) do _G[k] = v end
    _G.LoopAsync = function() error("CustomGameSettings must not use LoopAsync") end
    _G.ExecuteInGameThread = function() error("CustomGameSettings must not use ExecuteInGameThread") end
    _G.print = function(s) W.printed[#W.printed + 1] = (tostring(s):gsub("\n$", "")) end
end

-- A fake core.net (core stories 22 and 23) and core.has for story 5. N.values: full key -> int (what the host
-- published, as a client reads it); N.status: a reason every read returns ("no-state", "version"); N.compat: PlayerState
-- object -> true or a reason (what compatible() answers on the host, default "absent"); N.role: what publish sees
-- ("host", "standalone", "client"). versionsCompatible applies core's netCompat rule (net/presence.lua).
function F.net(o)
    o = o or {}
    local N = { values = o.values or {}, status = o.status, compat = o.compat or {}, role = o.role or "host",
                published = {}, reads = 0, compatCalls = {}, features = o.features }
    local function parse(v)
        if type(v) ~= "string" then return nil end
        local a, b, c = v:match("^(%d+)%.(%d+)%.(%d+)$")
        if not a then return nil end
        return { tonumber(a), tonumber(b), tonumber(c) }
    end
    local function cmp(x, y) for i = 1, 3 do if x[i] ~= y[i] then return x[i] < y[i] and -1 or 1 end end return 0 end
    local function eff(v, nc) if nc then return parse(nc) end local p = parse(v) return p[1] == 0 and { 0, p[2], 0 } or { p[1], 0, 0 } end
    function N.publish(key, v)
        if N.role == "client" then error("nucleus.net.publish: only the host publishes (this machine is a client)", 0) end
        if N.role == "standalone" then return false, "standalone" end
        if type(key) ~= "string" or not key:match("^.+%.[A-Za-z0-9_]+$") or math.tointeger(v) == nil then error("nucleus.net.publish: bad key or value", 0) end
        N.published[#N.published + 1] = { key, v }
        N.values[key] = v
        return true
    end
    function N.read(key, lo, hi)
        N.reads = N.reads + 1
        if N.status then return nil, N.status end
        local v = N.values[key]
        if v == nil then return nil, "absent" end
        if v < lo or v > hi then return nil, "out-of-bounds" end
        return v
    end
    function N.compatible(ps, modId)
        if N.role == "client" then error("nucleus.net.compatible: only the host knows presence (this machine is a client)", 0) end
        N.compatCalls[#N.compatCalls + 1] = modId
        local r = N.compat[ps]
        if r == true then return true end
        return false, r or "absent"
    end
    function N.versionsCompatible(aV, aNC, bV, bNC)
        local a, b = parse(aV), parse(bV)
        if not a or not b or (aNC and not parse(aNC)) or (bNC and not parse(bNC)) then error("nucleus.net.versionsCompatible: not x.y.z", 0) end
        if (aNC and cmp(parse(aNC), a) > 0) or (bNC and cmp(parse(bNC), b) > 0) then error("nucleus.net.versionsCompatible: netCompat above version", 0) end
        return cmp(a, eff(bV, bNC)) >= 0 and cmp(b, eff(aV, aNC)) >= 0
    end
    function N.has(name)
        if N.features then return N.features[name] == true end
        return name:match("^net%.") ~= nil
    end
    return N
end

-- Story 6: a fake create-world screen (CreateServer_C) whose handlers behave like the game's (CreateServer_C.cpp,
-- V8.2.3). FString values are tables with ToString; a TArray has GetArrayNum and 1-based [i]. Fields:
-- S.names (the game's presets), S.selected (the selector's SelectedOption), S.PresetName. Handlers, each followed by
-- the hook callbacks (UE4SS hooks on Blueprint functions run after the body): S:open(), S:select(i) (SetSelectedOption
-- (i), then OnSelectionChanged), S:save(name), S:update(), S:delete(); S:setOption(i) changes the selection without
-- the handler (as SetSelectedOption alone does).
local function fstr(s) return { ToString = function() return s end } end
F.fstr = fstr
function F.screen(W, names)
    local P = require("presets")
    local S = { names = {}, selected = "None", PresetName = fstr("") }
    for i, n in ipairs(names or {}) do S.names[i] = n end
    local function items()
        local list = { "None" }
        for _, n in ipairs(S.names) do list[#list + 1] = n end
        -- S.itemsDelta = 1 adds an item, -1 drops the last (the selector out of step with Presets); S.badItem = i
        -- makes item i non-text.
        if S.itemsDelta == 1 then list[#list + 1] = "Extra" elseif S.itemsDelta == -1 then list[#list] = nil end
        local arr = { GetArrayNum = function() return #list end }
        return setmetatable(arr, { __index = function(_, i)
            if i == S.badItem and list[i] then return {} end
            return list[i] and fstr(list[i]) or nil
        end })
    end
    local box = {}
    setmetatable(box, { __index = function(_, k)
        if k == "Items" then return items() end
        if k == "GetSelectedIndex" then
            return function()
                if S.selectFails then error("GetSelectedIndex: boom") end
                if S.selected == "None" then return 0 end
                for i, n in ipairs(S.names) do if n == S.selected then return i end end -- first match, as Array_Find
                return -1
            end
        end
    end })
    S.MultipleSelectBox_11 = box
    S.PresetsSavObj = setmetatable({}, { __index = function(_, k)
        if k == "Presets" then
            if S.countFails then error("Presets: boom") end
            return { GetArrayNum = function() return #S.names end }
        end
    end })
    local ctx = W.p(S)
    local function fire(key) W.fire(P.PATHS[key], ctx, W.p(nil)) end
    -- Story 7: Diffculty and Minium Classified (class defaults Normal = 2); S.levels[i] = { d, cm } is what preset i
    -- copies into the screen on select; S:pick(d) and S:pickClassified(cm) are the two pickers' handlers.
    S.Diffculty, S["Minium Classified"], S.levels = 2, 2, {}
    function S:open() S.selected = "None" S.Diffculty, S["Minium Classified"] = 2, 2 fire("construct") end
    function S:setOption(i) S.selected = i == 0 and "None" or S.names[i] end
    function S:select(i)
        S:setOption(i)
        local l = i > 0 and S.levels[i]
        if l then S.Diffculty, S["Minium Classified"] = l[1], l[2] end
        fire("select")
    end
    function S:pick(d) S.Diffculty = d fire("difficulty") end
    function S:pickClassified(cm) S["Minium Classified"] = cm fire("classified") end
    function S:save(name)
        if name ~= nil then S.PresetName = fstr(name) end
        local n = S.PresetName:ToString()
        if n ~= "" then S.names[#S.names + 1] = n S.selected = n end -- Presets.Add, ReloadPresets(PresetName)
        fire("save")
    end
    function S:update() fire("update") end
    function S:delete()
        local i = box.GetSelectedIndex()
        if i > 0 then table.remove(S.names, i) end -- Presets.Remove(idx - 1) (a no-op at -1)
        S.selected = "None" -- ResetToDefault
        fire("delete")
    end
    -- V8.3 story 9: S:capture(gi, args) fires the capture hook with the game instance gi (a table of its properties)
    -- and CreateSteamSession's 37 arguments (args[i], each a RemoteUnrealParam; nil reads nil). With neither, an
    -- empty game instance and one nil argument, as before.
    function S:capture(gi, args)
        if gi == nil and args == nil then W.fire(P.PATHS.capture, W.p({}), W.p(nil)) return end
        local params = {}
        for i = 1, 37 do params[i] = W.p((args or {})[i]) end
        W.fire(P.PATHS.capture, W.p(gi or {}), table.unpack(params, 1, 37))
    end
    return S
end

-- V8.3 story 9: a committed CreateSteamSession: the game instance gi holds every mapped argument (presets.COMMIT), as
-- the body stores them. over[prop] = value changes the game instance only (a gated call: the old value kept).
function F.session(over)
    local P = require("presets")
    local args = { "My server", false, true, false, true }
    local vals = { FriendlyFire = true, ["Team Spawn"] = false, Diffculty = 1, DayNightCycle = 1, Frequency = 2,
                   ["Nuke Timer"] = 1, LobbyMins = 5, ["Enemy Frequency"] = 4, BossEnemyLimit = 2, GamemodeType = 0,
                   WhiteoutFrequency = 1, ["Minium Classified"] = 2, ["Snowmobile Freq"] = 0, ["Snowcat Freq"] = 1,
                   ["Heli Freq"] = 2 } -- the rest are bools, false
    local gi = {}
    for _, e in ipairs(P.COMMIT) do
        local v = vals[e[2]]
        if v == nil then v = false end
        args[e[1]] = v
        gi[e[2]] = v
    end
    for k, v in pairs(over or {}) do gi[k] = v end
    return gi, args
end

-- Story 6: an in-memory file system in presets.lua's fs shape. D.files: path -> text. D.fail[op] = path pattern
-- (Lua) whose calls fail. D.log: the calls in order ("write <path>", "rename <a> <b>", ...).
function F.fs()
    local D = { files = {}, fail = {}, log = {} }
    local function failing(op, p) local pat = D.fail[op] return pat ~= nil and tostring(p):find(pat) ~= nil end
    D.read = function(p, max)
        D.log[#D.log + 1] = "read " .. p
        if failing("read", p) then return nil, p .. ": Permission denied" end
        local t = D.files[p]
        if t == nil then return nil, p .. ": No such file or directory" end
        return t:sub(1, max)
    end
    D.write = function(p, text)
        D.log[#D.log + 1] = "write " .. p
        if failing("write", p) then return nil, p .. ": Permission denied" end
        D.files[p] = text
        return true
    end
    D.exists = function(p) return D.files[p] ~= nil end
    D.rename = function(a, b)
        D.log[#D.log + 1] = "rename " .. a .. " " .. b
        if failing("rename", a) or D.files[a] == nil then return nil, a .. ": rename failed" end
        D.files[b], D.files[a] = D.files[a], nil
        return true
    end
    D.remove = function(p)
        D.log[#D.log + 1] = "remove " .. p
        if D.files[p] == nil then return nil, "no file" end
        D.files[p] = nil
        return true
    end
    return D
end

-- Story 7: a fake core.ui (core 0.15.0) with what rows.lua uses: row.create, slider.create / get / set / setDefault,
-- place and game.watch. Handles are tables; U.rows and U.sliders keep them by id in creation order (U.order). Like
-- core, set and setDefault never call onChange, setDefault moves only a Default slider, and values are clamped and
-- snapped to the step. U.input(id, v) is a real drag or commit: the value clamped and snapped, then onChange(h, v)
-- once when it changed. U.open(screen) is the watcher's opened. U.fails[name] = true makes that function raise.
-- Story 14: text.create and checkbox.create / get / set in a row (U.texts, U.boxes by id); set never calls onChange,
-- U.click(id) is a real click (toggle, then onChange(h, checked) once).
-- Story 16: button.create / setTooltip (U.buttons; U.press(id) is a real click), row.setVisible, text.set /
-- setVisible, the controls' setVisible / setTooltip, and screen.open / isOpen / close / watch (U.windows by id; open
-- needs U.gameOpen, as core needs the createServer screen open, and records each open's options in U.opens; U.fails
-- ["screen.open"] can be a string, the error's text). Elements on a window (place = { screen = ... }) are allowed.
-- Story 23: row.create's marker / onReset with row.setMarker / marker (U.reset(id, how) is Y or a click on a shown dot),
-- game.tabs.setBadge (U.badges by tab), the game tabs' onReset (U.tabReset(tab) is RESET TAB), game.grid.setMarker /
-- marker (U.gridMarks by position), hints.set (U.hintSets: every items list set, per bar id), hints.create on a window.
function F.ui()
    local U = { rows = {}, sliders = {}, texts = {}, boxes = {}, buttons = {}, order = {}, calls = {}, watchers = {}, fails = {},
                placed = {}, windows = {}, opens = {}, screenWatchers = {}, gameOpen = true }
    local function call(name, ...)
        U.calls[#U.calls + 1] = name
        local f = U.fails[name]
        if f then error(type(f) == "string" and f or ("nucleus.ui." .. name .. ": boom"), 0) end
    end
    local function snap(s, v)
        if v == nil then return nil end
        if v < s.min then v = s.min elseif v > s.max then v = s.max end
        local k = math.floor((v - s.min) / s.step + 0.5)
        return tonumber(string.format("%.10g", s.min + k * s.step))
    end
    local function onScreen(o) return o.place and o.place.screen ~= nil end
    local function inRow(o) return o.place and o.place.row and o.place.row.kind == "row" end
    U.row = {
        create = function(o)
            call("row.create", o)
            assert(type(o.id) == "string" and o.place and ((o.like and o.place.host == "createServer") or (not o.like and onScreen(o))),
                "row.create: id, like and place on createServer, or place on a window")
            assert(o.marker == nil or type(o.marker) == "boolean", "row.create: marker is a boolean")
            assert(o.onReset == nil or (type(o.onReset) == "function" and o.marker == true), "row.create: onReset needs marker")
            -- Story 27: target / check as core 0.52.0 validates them; the same id again replaces them (a marker row only)
            assert(o.target == nil or (o.onReset ~= nil and (type(o.target) == "string" or math.type(o.target) == "integer")), "row.create: target needs onReset")
            assert(o.check == nil or (o.target ~= nil and type(o.check) == "function"), "row.create: check needs target")
            local old = U.rows[o.id]
            if old then
                if U.failRecreate then error("fake: re-create failed") end -- story 27: a test makes a refill's re-create raise
                old.onReset, old.target, old.check, old.opts, old.place = o.onReset, o.target, o.check, o, o.place
                U.recreated[o.id] = (U.recreated[o.id] or 0) + 1
                return old
            end
            local h = { kind = "row", id = o.id, opts = o, place = o.place, visible = true, marker = o.marker == true, dot = false, onReset = o.onReset,
                        target = o.target, check = o.check }
            U.rows[o.id] = h
            U.order[#U.order + 1] = o.id
            return h
        end,
        setVisible = function(h, v) call("row.setVisible") assert(type(v) == "boolean", "row.setVisible: a boolean") h.visible = v end,
        setMarker = function(h, v)
            call("row.setMarker")
            assert(h.marker, "row.setMarker: a row made without marker")
            assert(type(v) == "boolean", "row.setMarker: a boolean")
            h.dot = v
        end,
        marker = function(h) call("row.marker") assert(h.marker, "row.marker: a row made without marker") return h.dot end,
        -- UI design system story 39 (core 0.56.0): core.ui.row.resetFocused(where): the row that last held focus resets. The fake
        -- remembers it (U.focusedRow, set by a test) and runs its onReset when its dot shows.
        resetFocused = function(where)
            call("row.resetFocused")
            assert(where == "createServer" or type(where) == "table", "row.resetFocused: a window handle or a game screen name")
            U.resetFocusedCalls[#U.resetFocusedCalls + 1] = where
            local h = U.focusedRow and U.rows[U.focusedRow]
            if not (h and h.marker and h.dot and h.onReset) then return false end
            return U.reset(U.focusedRow, "keys")
        end,
    }
    U.resetFocusedCalls, U.askResetCalls = {}, {}
    -- Y on a row or a click on its dot: onReset(h, how) when its dot shows and it has onReset (core 59).
    function U.reset(id, how)
        local h = U.rows[id]
        if not (h and h.marker and h.dot and h.onReset) then return false end
        if not U.gate(h) then return false end
        if h.target ~= nil then h.onReset(h, how or "keys", h.target) else h.onReset(h, how or "keys") end
        return true
    end
    U.badges, U.gridMarks, U.hintSets = {}, {}, {}
    U.slider = {
        create = function(o)
            call("slider.create", o)
            assert(type(o.onChange) == "function" and inRow(o), "slider.create: onChange, place = { row }")
            assert(U.sliders[o.id] == nil, "slider.create: one declare per id")
            local h = { kind = "slider", id = o.id, min = o.min, max = o.max, step = o.step, default = o.defaultValue,
                        hint = o.hint, onChange = o.onChange, row = o.place.row, fill = o.place.fill, tooltip = o.tooltip }
            h.value = snap(h, o.value)
            U.sliders[o.id] = h
            return h
        end,
        get = function(h) call("slider.get") return h.value end,
        set = function(h, v) call("slider.set") h.value = snap(h, v) end,
        setDefault = function(h, d, hint) call("slider.setDefault") h.default, h.hint = snap(h, d), hint end,
        setTooltip = function(h, t) call("slider.setTooltip") h.tooltip = t end,
    }
    U.text = {
        create = function(o)
            call("text.create", o)
            assert(type(o.id) == "string" and (inRow(o) or onScreen(o)), "text.create: id, place = { row } or on a window")
            assert(U.texts[o.id] == nil, "text.create: one declare per id")
            local h = { kind = "text", id = o.id, text = o.text, row = o.place.row, fill = o.place.fill, wrap = o.wrap,
                        style = o.style, visible = true }
            U.texts[o.id] = h
            return h
        end,
        set = function(h, t) call("text.set") h.text = t end,
        setVisible = function(h, v) call("text.setVisible") assert(type(v) == "boolean", "text.setVisible: a boolean") h.visible = v end,
    }
    U.checkbox = {
        create = function(o)
            call("checkbox.create", o)
            assert(type(o.onChange) == "function" and inRow(o), "checkbox.create: onChange, place = { row }")
            assert(o.checked == nil or type(o.checked) == "boolean", "checkbox.create: checked is a boolean")
            assert(o.target == nil or type(o.target) == "string" or math.type(o.target) == "integer", "checkbox.create: target")
            assert(o.check == nil or (o.target ~= nil and type(o.check) == "function"), "checkbox.create: check needs target")
            local old = U.boxes[o.id]
            if old and U.failRecreate then error("fake: re-create failed") end -- story 27 (see row.create)
            if old then -- core: the same id again replaces state, callback, tooltip and binding; visibility stays
                old.checked, old.tooltip, old.onChange, old.target, old.check, old.row, old.fill = o.checked == true, o.tooltip, o.onChange, o.target, o.check, o.place.row, o.place.fill
                U.recreated[o.id] = (U.recreated[o.id] or 0) + 1
                return old
            end
            local h = { kind = "checkbox", id = o.id, checked = o.checked == true, tooltip = o.tooltip, onChange = o.onChange,
                        row = o.place.row, fill = o.place.fill, visible = true, target = o.target, check = o.check }
            U.boxes[o.id] = h
            return h
        end,
        get = function(h) call("checkbox.get") return h.checked end,
        set = function(h, c) call("checkbox.set") assert(type(c) == "boolean", "checkbox.set: a boolean") h.checked = c end,
        setTooltip = function(h, t) call("checkbox.setTooltip") h.tooltip = t end,
        setVisible = function(h, v) call("checkbox.setVisible") h.visible = v end,
    }
    U.button = {
        create = function(o)
            call("button.create", o)
            assert(type(o.onClick) == "function" and o.place, "button.create: onClick, place")
            assert(U.buttons[o.id] == nil, "button.create: one declare per id")
            local h = { kind = "button", id = o.id, label = o.label, tooltip = o.tooltip, onClick = o.onClick, row = o.place.row, place = o.place }
            U.buttons[o.id] = h
            return h
        end,
        setTooltip = function(h, t) call("button.setTooltip") h.tooltip = t end,
    }
    function U.press(id) local h = U.buttons[id] h.onClick(h) end
    U.screen = {
        open = function(o)
            call("screen.open", o)
            assert(type(o) == "table" and type(o.id) == "string", "screen.open: { id }")
            assert(o.theme == nil or o.theme == "nightmare" or o.theme == "polar-night", "screen.open: theme nightmare, polar-night or nil")
            if o.over and not U.gameOpen then error("nucleus.ui.screen.open: the " .. o.over .. " screen is not open (a window over it opens only while it is)", 0) end
            U.opens[#U.opens + 1] = o
            local w = U.windows[o.id]
            if w and w.open then return w.handle end
            if not w then w = { handle = { kind = "window", id = o.id } } U.windows[o.id] = w end
            w.open = true
            for _, s in ipairs(U.screenWatchers) do s(w.handle, { event = "opened", id = o.id, reason = "screen.open" }) end
            return w.handle
        end,
        isOpen = function(h) local w = U.windows[h.id] return w ~= nil and w.open == true end,
        close = function(h, reason)
            local w = U.windows[h.id]
            if not (w and w.open) then return end
            w.open = false
            for _, s in ipairs(U.screenWatchers) do s(w.handle, { event = "closed", id = h.id, reason = reason or "api" }) end
        end,
        watch = function(fn) call("screen.watch") U.screenWatchers[#U.screenWatchers + 1] = fn return #U.screenWatchers end,
    }
    -- Story 27: core's click gate. check(target) false, raising or non-boolean: the handler does not run, one WARN
    -- (U.refused counts them; U.refusals keeps the element ids).
    U.refused, U.refusals, U.recreated = 0, {}, {}
    function U.gate(h)
        if h.target == nil or h.check == nil then return true end
        local ok, res = pcall(h.check, h.target)
        if ok and res == true then return true end
        U.refused = U.refused + 1
        U.refusals[#U.refusals + 1] = h.id
        return false
    end
    function U.click(id)
        local h = U.boxes[id]
        if not U.gate(h) then return false end -- a refused click leaves the box as it was
        h.checked = not h.checked
        if h.target ~= nil then h.onChange(h, h.checked, h.target) else h.onChange(h, h.checked) end
        return true
    end
    U.place = function(h, intent) call("place") h.place = intent U.placed[#U.placed + 1] = h.id end
    function U.select(id, how) U.worldTabs.onSelect(id, how or "click") end
    function U.worldReset(tab) U.worldTabs.onReset(U.worldTabsH, tab) end
    U.game = {
        watch = function(host, fn) call("game.watch") U.watchers[#U.watchers + 1] = { host = host, fn = fn } return #U.watchers end,
        -- Story 21: core.ui.game.tabs (the groups kept as given; one bar per id, a create again replaces them)
        tabs = {
            create = function(o)
                call("game.tabs.create", o)
                assert(type(o.id) == "string" and o.host == "createServer" and type(o.container) == "string" and type(o.groups) == "table"
                    and type(o.onSelect) == "function", "game.tabs.create: id, host, container, groups, onSelect")
                assert(o.onReset == nil or type(o.onReset) == "function", "game.tabs.create: onReset a function")
                -- UI design system story 5: theme, as core validates it
                assert(o.theme == nil or o.theme == "nightmare" or o.theme == "polar-night", "game.tabs.create: theme nightmare, polar-night or nil")
                U.gameTabs = o
                U.gameTabsCreates = (U.gameTabsCreates or 0) + 1
                U.badges = {} -- core: a create again builds the tabs from tabs (no badges)
                U.gameTabsH = U.gameTabsH or { kind = "gametabs", id = o.id }
                return U.gameTabsH
            end,
            -- UI design system story 39: askReset(handle) opens the reset confirm (the fake counts the asks)
            askReset = function(h)
                call("game.tabs.askReset")
                assert(h and h.kind == "gametabs", "game.tabs.askReset: a game tab bar handle")
                U.askResetCalls[#U.askResetCalls + 1] = h
                return true
            end,
            setBadge = function(h, tab, text)
                call("game.tabs.setBadge")
                assert(h and h.kind == "gametabs", "game.tabs.setBadge: a game tab bar handle")
                assert(type(tab) == "string" and (text == nil or type(text) == "string"), "game.tabs.setBadge: tab, text or nil")
                U.badges[tab] = text
            end,
        },
        -- Game update V8.3.3 story 31 (core 0.59.1): core.ui.game.worldTabs over the game's own bar. create keeps the options (one bar per
        -- Lua state, a create again replaces them), setMarker keeps U.badges by tab id, askReset counts the asks (U.askResetCalls) and
        -- U.select(id, how) is the player changing tab (onSelect(id, how)), U.worldReset(tab) is RESET TAB after the confirm (onReset(h, tab)).
        worldTabs = {
            create = function(o)
                call("game.worldTabs.create", o)
                assert(type(o) == "table" and type(o.id) == "string", "game.worldTabs.create: id")
                for k in pairs(o) do
                    assert(k == "id" or k == "onSelect" or k == "onReset" or k == "keys" or k == "theme" or k == "othersTab",
                        "game.worldTabs.create: unknown key " .. tostring(k))
                end
                assert(o.onSelect == nil or type(o.onSelect) == "function", "game.worldTabs.create: onSelect a function")
                assert(o.onReset == nil or type(o.onReset) == "function", "game.worldTabs.create: onReset a function")
                U.worldTabs = o
                U.worldTabsCreates = (U.worldTabsCreates or 0) + 1
                U.worldTabsH = U.worldTabsH or { kind = "worldtabs", id = o.id }
                return U.worldTabsH
            end,
            -- selected(h): the tab the game shows (U.worldSelected, expedition unless a test sets it)
            selected = function(h)
                call("game.worldTabs.selected")
                assert(h and h.kind == "worldtabs", "game.worldTabs.selected: a world tab bar handle")
                return U.worldSelected or "expedition"
            end,
            askReset = function(h)
                call("game.worldTabs.askReset")
                assert(h and h.kind == "worldtabs", "game.worldTabs.askReset: a world tab bar handle")
                U.askResetCalls[#U.askResetCalls + 1] = h
                return true
            end,
            -- release 15 polish story 4: setMarker(h, tab, on) keeps U.badges[tab] = true while the tab's changed marker shows
            setMarker = function(h, tab, on)
                call("game.worldTabs.setMarker")
                assert(h and h.kind == "worldtabs", "game.worldTabs.setMarker: a world tab bar handle")
                assert(tab == "expedition" or tab == "crew" or tab == "enemies" or tab == "supplies", "game.worldTabs.setMarker: a tab id")
                assert(type(on) == "boolean", "game.worldTabs.setMarker: on a boolean")
                U.badges[tab] = on or nil
            end,
        },
        -- Story 22: core.ui.game.grid (the options kept as given)
        grid = {
            create = function(o)
                call("game.grid.create", o)
                assert(type(o.id) == "string" and o.host == "createServer" and type(o.container) == "string" and math.type(o.rows) == "integer",
                    "game.grid.create: id, host, container, rows")
                -- UI design system story 5: align and frame, as core validates them
                assert(o.align == nil or o.align == "left" or o.align == "center", "game.grid.create: align left, center or nil")
                assert(o.frame == nil or type(o.frame) == "boolean", "game.grid.create: frame a boolean or nil")
                U.gameGrid = o
                U.gameGridCreates = (U.gameGridCreates or 0) + 1
                return { kind = "gamegrid", id = o.id }
            end,
            setMarker = function(h, pos, on)
                call("game.grid.setMarker")
                assert(h and h.kind == "gamegrid" and U.gameGrid and U.gameGrid.marker == true, "game.grid.setMarker: a grid made with marker")
                assert(math.type(pos) == "integer" and pos >= 1 and pos <= 64 and type(on) == "boolean", "game.grid.setMarker: pos 1..64, a boolean")
                U.gridMarks[pos] = on
            end,
        },
    }
    -- Story 21: core.ui.hints (a hint bar in a game container)
    -- UI design system story 39: core 0.56.0's item rules: kb is one of the five keyboard keys, onClick a function, disabled a boolean.
    local KB = { del = true, shiftdel = true, ctrlf = true, f1 = true, f2 = true }
    function U.checkHintItems(items)
        for _, x in ipairs(items or {}) do
            assert(type(x.key) == "string" and type(x.label) == "string", "hints: an item has a key and a label")
            assert(x.kb == nil or KB[x.kb], "hints: kb " .. tostring(x.kb))
            assert(x.onClick == nil or type(x.onClick) == "function", "hints: onClick a function")
            assert(x.disabled == nil or type(x.disabled) == "boolean", "hints: disabled a boolean")
        end
    end
    -- A click on item i of a bar's current items: runs onClick unless the item is disabled (core's rule); returns whether it ran.
    function U.hintClick(items, key)
        for _, x in ipairs(items or {}) do
            if x.key == key then
                if x.disabled or not x.onClick then return false end
                x.onClick()
                return true
            end
        end
        return false
    end
    U.hints = {
        create = function(o)
            call("hints.create", o)
            local onWindow = type(o.place) == "table" and o.place.screen ~= nil and o.back == nil -- story 23: the popup's
            assert(type(o.id) == "string" and (onWindow or ((type(o.back) == "function" or (type(o.back) == "table" and type(o.back.gameButton) == "string")) and type(o.place) == "table" and o.place.container ~= nil)),
                "hints.create: id, back, place = { host, container, at } (or place = { screen } on a window)")
            U.checkHintItems(o.items)
            if onWindow then U.windowHints = o else U.hintBar = o end
            return { kind = "hints", id = o.id }
        end,
        set = function(h, items)
            call("hints.set")
            assert(h and h.kind == "hints" and type(items) == "table", "hints.set: a hint bar handle, items")
            U.checkHintItems(items)
            U.hintSets[h.id] = U.hintSets[h.id] or {}
            table.insert(U.hintSets[h.id], items)
            U.hintItems = items
        end,
    }
    function U.input(id, v)
        local h = U.sliders[id]
        local nv = snap(h, v)
        if nv == h.value then return end
        h.value = nv
        h.onChange(h, nv)
    end
    -- What a slider shows: its value, or (Default) its default.
    function U.shown(id) local h = U.sliders[id] if h.value ~= nil then return h.value end return h.default end
    function U.open(screen, event)
        for _, w in ipairs(U.watchers) do w.fn(screen, { event = event or "opened", host = w.host }) end
    end
    return U
end

-- Story 7: a fake opened screen for rows.lua: a widget tree whose settings box has the named children, and the
-- screen's Diffculty and Minium Classified (d, cm; Normal = 2 by default).
function F.tree(names, d, cm)
    local function w(n, kids)
        return { GetFName = function() return { ToString = function() return n end } end, IsValid = function() return true end,
                 GetChildrenCount = function() return #(kids or {}) end, GetChildAt = function(_, i) return kids[i + 1] end }
    end
    local kids = {}
    for i, n in ipairs(names) do kids[i] = w(n) end
    local box = w("VerticalBox_202", kids)
    return { WidgetTree = { RootWidget = w("CanvasPanel_21", { w("Overlay_0", { box }) }) }, Diffculty = d or 2, ["Minium Classified"] = cm or 2 }
end

-- Story 16: a fake core.fn (core stories 43 and 48) and core's handles. Fn.rules[id] = { fn, target, action, value,
-- onCall, suspended, applied }; the same (fn, target) keeps its id. runOriginal suspends the rule around f. enemyTooltip
-- returns a tip (a table with the four fields, set and free). Fn.skip(path, obj) and Fn.replace(path, obj) are what a
-- card asks before it runs (an applied skip queues onCall in Fn.queued; Fn.deliver() runs them, as the next frame).
-- Fn.fails[op] = true makes that op raise. Handles: Fn.ref(obj) -> { obj }, Fn.deref(h) (nil once the object is
-- _gone or the handle freed), Fn.free(h) (counted in Fn.freed), Fn.alive(obj).
function F.fn()
    local Fn = { rules = {}, nextId = 0, queued = {}, freed = 0, refs = 0, tips = {}, fails = {} }
    local function fail(op) if Fn.fails[op] then error("fn." .. op .. ": boom", 0) end end
    function Fn.intercept(o)
        fail("intercept")
        assert(type(o) == "table" and type(o.fn) == "string" and (o.action == "skip" or o.action == "replace"), "intercept: fn, action")
        if o.target ~= nil then assert(not o.target._gone, "fn.intercept: target is not a live object") end
        for id, r in pairs(Fn.rules) do
            if r.fn == o.fn and r.target == o.target then
                r.action, r.value, r.onCall = o.action, o.value, o.onCall
                return id
            end
        end
        -- core's cap: 16 rules per mod; a rule on a target ends only once the target is gone (core prunes at install)
        local n = 0
        for id, r in pairs(Fn.rules) do
            if r.target ~= nil and r.target._gc then Fn.rules[id] = nil else n = n + 1 end
        end
        if n >= 16 then error("fn.intercept: CustomGameSettings has too many rules (16 per mod); release some with Nucleus_FnRelease", 0) end
        Fn.nextId = Fn.nextId + 1
        Fn.rules[Fn.nextId] = { fn = o.fn, target = o.target, action = o.action, value = o.value, onCall = o.onCall, applied = 0 }
        return Fn.nextId
    end
    function Fn.release(id) local had = Fn.rules[id] ~= nil Fn.rules[id] = nil return had end
    function Fn.runOriginal(id, f, ...)
        fail("runOriginal")
        local r = Fn.rules[id]
        if not r then error("fn.runOriginal: no rule " .. tostring(id), 0) end
        r.suspended = true
        local res = table.pack(pcall(f, ...))
        r.suspended = false
        if not res[1] then error(res[2], 0) end
        return table.unpack(res, 2, res.n)
    end
    local function ruleFor(path, obj)
        local any
        for _, r in pairs(Fn.rules) do
            if r.fn == path then
                if r.target == obj then return r end
                if r.target == nil then any = r end
            end
        end
        return any
    end
    function Fn.skip(path, obj)
        local r = ruleFor(path, obj)
        if not r or r.suspended or r.action ~= "skip" then return false end
        r.applied = r.applied + 1
        if r.onCall then Fn.queued[#Fn.queued + 1] = { fn = r.onCall, obj = obj } end
        return true
    end
    function Fn.replace(path, obj)
        local r = ruleFor(path, obj)
        if not r or r.suspended or r.action ~= "replace" then return nil end
        r.applied = r.applied + 1
        return r.value
    end
    function Fn.deliver()
        local q = Fn.queued
        Fn.queued = {}
        for _, e in ipairs(q) do if not e.obj._gone then e.fn(e.obj) end end
        return #q
    end
    function Fn.enemyTooltip(v)
        fail("enemyTooltip")
        local tip = { name = "", threat = 2, status = nil, text = "" } -- story 21: core 0.38.0, no status = no STATUS line
        function tip:set(t)
            fail("set")
            if self.freed then error("fn.set: tip is a freed tip", 0) end
            for k, x in pairs(t) do self[k] = x end
        end
        function tip:free() self.freed = true end
        tip:set(v or {})
        Fn.tips[#Fn.tips + 1] = tip
        return tip
    end
    function Fn.ref(obj)
        fail("ref")
        assert(type(obj) == "table", "ref: an object")
        Fn.refs = Fn.refs + 1
        return { obj = obj }
    end
    function Fn.deref(h) if h == nil or h.freed or h.obj._gone then return nil end return h.obj end
    function Fn.free(h) if h and not h.freed then h.freed = true Fn.freed = Fn.freed + 1 end end
    function Fn.alive(obj) return obj ~= nil and not obj._gone end
    -- Handles not yet freed.
    function Fn.live() return Fn.refs - Fn.freed end
    return Fn
end

-- Story 16: the create-world screen's cards (CreateServer_C.EnemySlotButtons by EnemyType 0..8, then BatSlot) and its
-- Leech and Playable Enemy checkboxes, behaving like the game's (EnemySlot_Button_C.cpp, BatSlot_Button1_C.cpp,
-- V8.2.3): a card's click toggles Available (and the game instance's entry, K.gi), refused for the last enabled enemy
-- besides the Worm; the Bat toggles DisableBats with no refusal. Fn (F.fn()) intercepts the click and the tooltip like
-- core does. Each card's tooltip panel has the game's Name, Diffculty, Description and Status (test strings only).
-- K.available = { [type] = bool } (default: the game instance's defaults, Slug Queen and Apex off), K.order: the
-- EnemyType of each array entry (default 0..8). Returns K with K.screen (the fake CreateServer_C), K.card(type), K.bat,
-- K.clicks (the click events that ran) and K.gi ({ [type] = bool }, disableBats).
function F.cards(Fn, o)
    o = o or {}
    local CLICK = "BndEvt__EnemySlot_Button_Button_48_K2Node_ComponentBoundEvent_0_OnButtonClickedEvent__DelegateSignature"
    local ES = "/Game/Graphics/MainMenu/EnemySelect/EnemySlot_Button.EnemySlot_Button_C"
    local BS = "/Game/Graphics/MainMenu/EnemySelect/BatSlot_Button1.BatSlot_Button1_C"
    local K = { gi = {}, disableBats = true, clicks = 0, tipCalls = 0, byType = {} }
    local defaults = { [0] = true, [1] = false, [2] = true, [3] = true, [4] = true, [5] = true, [6] = true, [7] = true, [8] = false }
    for t = 0, 8 do K.gi[t] = (o.available and o.available[t] ~= nil) and o.available[t] or defaults[t] end
    local function tipOf(name, threat, desc, status)
        return { Name = fstr(name), Diffculty = threat, Description = fstr(desc), Status = status }
    end
    local function newCard(t)
        local c = { EnemyType = t, Available = K.gi[t], Button_48 = { WidgetStyle = { Normal = { DrawAs = 2 }, Hovered = { DrawAs = 2 } } } }
        c.IsValid = function() return not c._gone end
        c[CLICK] = function(self)
            if Fn.skip(ES .. ":" .. CLICK, self) then return end
            K.clicks = K.clicks + 1
            if self.Available then
                local other = false
                for u = 0, 8 do if u ~= self.EnemyType and u ~= 7 and K.gi[u] then other = true end end
                if not other then return end -- SafetyCheck: the last enemy besides the Worm stays
            end
            K.gi[self.EnemyType] = not K.gi[self.EnemyType]
            self.Available = K.gi[self.EnemyType]
        end
        c.GetToolTipWidget = function(self)
            local v = Fn.replace(ES .. ":GetToolTipWidget", self)
            if v ~= nil then return v end
            K.tipCalls = K.tipCalls + 1
            return tipOf("ENEMY" .. self.EnemyType, self.EnemyType % 4, "Game description " .. self.EnemyType, self.Available)
        end
        return c
    end
    local list = {}
    for _, t in ipairs(o.order or { 0, 1, 2, 3, 4, 5, 6, 7, 8 }) do
        local c = newCard(t)
        list[#list + 1] = c
        K.byType[t] = c
    end
    local bat = { EnemyType = 0, Available = not K.disableBats, Button_48 = { WidgetStyle = { Normal = { DrawAs = 2 }, Hovered = { DrawAs = 2 } } } }
    bat.IsValid = function() return not bat._gone end
    bat[CLICK] = function(self)
        if Fn.skip(BS .. ":" .. CLICK, self) then return end
        K.clicks = K.clicks + 1
        K.disableBats = not K.disableBats
        self.Available = not K.disableBats
    end
    bat.GetToolTipWidget = function(self)
        local v = Fn.replace(BS .. ":GetToolTipWidget", self)
        if v ~= nil then return v end
        K.tipCalls = K.tipCalls + 1
        return tipOf("THE BAT", 1, "Game description bat", self.Available)
    end
    K.bat = bat
    function K.card(t) return K.byType[t] end
    local arr = setmetatable({ GetArrayNum = function() return #list end }, { __index = function(_, i) return list[i] end })
    local S = { EnemySlotButtons = arr, BatSlot = not o.noBat and bat or nil, DisableLeeches = true, NeverSpawnPlayableEnemy = false,
                Diffculty = 2, ["Minium Classified"] = 2 }
    S.IsValid = function() return not S._gone end
    S.BndEvt__CreateServer_CheckBox_11_K2Node_ComponentBoundEvent_23_OnCheckBoxComponentStateChanged__DelegateSignature = function(self, checked)
        self.DisableLeeches = checked
    end
    S.BndEvt__CreateServer_CheckBox_4_K2Node_ComponentBoundEvent_7_OnCheckBoxComponentStateChanged__DelegateSignature = function(self, checked)
        self.NeverSpawnPlayableEnemy = checked
    end
    S.WidgetTree = F.tree({ "Overlay_28", "Overlay_738" }).WidgetTree
    K.screen = S
    -- A real click on a card: the button's OnClicked broadcast reaches the card's click event (core.fn may skip it).
    function K.press(t) local c = t == "bat" and bat or K.byType[t] c[CLICK](c) end
    -- The screen closed: every card and the screen gone.
    function K.gone() for _, c in ipairs(list) do c._gone = true end bat._gone = true S._gone = true end
    return K
end

function F.harness(name)
    local H = { passed = 0, failed = 0 }
    function H.ok(cond, what, detail)
        if cond then H.passed = H.passed + 1 else H.failed = H.failed + 1; io.stdout:write("FAIL " .. what .. (detail ~= nil and (" -- " .. tostring(detail)) or "") .. "\n") end
    end
    function H.eq(got, want, what) H.ok(got == want, what, "got " .. tostring(got) .. ", want " .. tostring(want)) end
    function H.done()
        io.stdout:write(("%s: %d passed, %d failed\n"):format(name, H.passed, H.failed))
        os.exit(H.failed == 0 and 0 or 1)
    end
    return H
end

return F
