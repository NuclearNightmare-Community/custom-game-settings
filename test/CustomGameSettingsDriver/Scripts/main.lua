-- CustomGameSettingsDriver: CustomGameSettings' in-game test driver for story 3 (spec-difficulty-v1, enemy damage and survivable
-- grabs). Installed only by deploy.ps1 -Test -Scenario, never shipped; CustomGameSettings carries no test code. Plain UE4SS
-- Lua (no core); the spawn and match code is adapted from test/DifficultyProbe. It can't reach CustomGameSettings' Lua state,
-- so it judges CustomGameSettings by the world: the local player's Health after each enemy hit (refilled to 100 before every
-- case, test-only and logged), the grab montage and whether the player moves again. check.ps1 reads both CustomGameSettings'
-- lines (HIT, GRAB, RESTORE, WARN clash) and these.
--
-- mods.txt order (deploy.ps1): Nucleus, CustomGameSettingsDriver, CustomGameSettings. Scenario (Scripts/scenario.txt, one per
-- launch; the knobs are deploy.ps1's, in CustomGameSettings' dev.lua):
--   scaled     Hard, Enemy Damage 17: a Meek hit at 100 HP takes 17.
--   flip       Nightmare, Enemy Damage 25: a Meek grab at 100 HP plays the survivable montage, takes 25 (about 75 HP
--              left), and the player moves again within 6 s.
--   per-enemy  Normal, Stalker 200%: a Stalker hit takes 50, a Meek hit 25.
--   default    Hard, no knobs: a Meek hit takes the game's 50 (CustomGameSettings logs no HIT line).
--   clash      Hard, Enemy Damage 17, and this driver's own CallDamageEvent pre-hook adds 5 HP to every hit: the
--              first hit takes 12 (17 - 5; CustomGameSettings logs one WARN and backs off), the next one the stock 45 (50 - 5).
-- Story 4 (cold, frostbite, reinforcement tokens; no enemy cases, natural enemies cleared every 2 s):
--   cold            Nightmare, Cold Exposure 50: Temperature set to 0 once (a lowering: a raise would be scaled like
--                   cooling), then 60 s outdoors; the rise must be a quarter of Nightmare's stock range (60 s / 600..310
--                   per s, +-10%). CustomGameSettings' COLD line has the exact ratio (check.ps1).
--   cold-zero       Cold Exposure 0: Temperature stays at its start (0) outdoors for 60 s.
--   frostbite       Frostbite 3, cold Default: Temperature held at 1.5 (raising it is fine: cold is Default); Health
--                   loss over 20 s = 60 +-10%.
--   frostbite-zero  Frostbite 0: no Health loss over 20 s while frozen.
--   cold-whiteout   (opt-in, never in a default list) Nightmare, Cold Exposure 50, White Outs on: the driver calls
--                   NNBlizzardController:RequestBlizzard() and samples 60 s outdoors while the storm phase runs. The
--                   rise must be above a quarter of Nightmare's stock range (the knob scales the storm's cold too);
--                   the storm never reached, or a rise inside that range, is NOTSHOWN.
--   tokens-more     Classified Minium 0 (limit 2), N 4: the computer's text shows 4; four reinforcements accepted,
--                   then Disable Reinforcement set (and not before).
--   tokens-fewer    Classified Minium 3 (limit 8), N 2: after two, Disable set and the text shows 0.
--   tokens-classified  (story 12) Classified Minium 3, N 2, Tokens per Classified 2: two
--                   reinforcements, Disable set; a classified objective completed on the host (a real intel pickup's
--                   PrimaryInteraction, else the game state's UpdateClassifieds(value + 1); CLASSIFIED says which):
--                   count 6, Disable cleared, the text 2; a second one: +2 again (no cap), the text 4; four more
--                   reinforcements, then Disable at used 6 and the text 0.
--   A reinforcement goes through V8.2's native terminal first (RadioTerminal:OpenTerminal(radio, pawn), then
--   OnReinforcement(), closed with CloseTerminal() whenever it is open at the end). check.ps1 requires only that the
--   terminal opened (TERMINAL open active=true). A living solo host has nobody queued, so OnReinforcement() moves
--   nothing: after 15 s the driver logs "TERMINAL reinforce #i moved=false" and "TERMINAL OnReinforcement needs a
--   queued player", and that and every later reinforcement use the fallbacks. (A count that doesn't move past the
--   stock limit after the terminal had worked is a FAIL; solo never gets there.) The terminal route past the stock
--   limit is proven by the pair run's dp-revive s3. The fallbacks, each logged: the synthetic revive (the game state's UpdateRespawnQue + the radio's
--   ReinforceSpecficPlayer on the living host, as test/MarkersDriver did on V8.1.2) and, if the count doesn't move in
--   15 s, the radio's SpawnReinforcmentSpectator() (which has no gate), destroying the orphan character it spawns.
--   The token text is read from a NukeComputer_UI_C widget made with WidgetBlueprintLibrary:Create and never added
--   to the viewport.
-- Story 6 (menu only, no match):
--   presets         opens the create-world screen (WidgetBlueprintLibrary:Create + AddToViewport), deletes leftover
--                   DT6-* presets, saves DT6-A and DT6-B (PresetName, then the Create_1 handler), selects A
--                   (SetSelectedOption, then the OnSelectionChanged handler), updates A, selects None, deletes A,
--                   removes the screen, appends a stale line "99<tab>DT6-gone<tab>cold=50" to the sidecar, reopens,
--                   deletes B. After each step it reads CustomGameSettings' sidecar: the DT6 entries by index and name, all
--                   Default, the baseline entries unchanged. A handler that can't be driven is NOTSHOWN.
--                   Story 14: after B, Meek's Insta-kill box is clicked through its button's click function (core's
--                   checkbox), DT6-K saved (its entry kill.meek=1), the box clicked again (unticked); after the reopen
--                   DT6-K is selected (CustomGameSettings' PRESETS select line has kill.meek=1) and deleted at the end.
--                   Story 16: Enter first (core windows open over the title menu only); the box is the popup's
--                   (Meek's card clicked from Lua, which core.fn turns into the popup), opened again after the reopen.
-- Story 7 (menu only, no match; VM only: real clicks, a drag and typing through run.ps1 -Target vm):
--   screen          ten opens of the create-world screen by real clicks on START GAME and Back: the 21 rows in
--                   VerticalBox_202 (knob rows at children 2-8 after Overlay_28, per-enemy rows right after
--                   Overlay_738, the game rows in the order read at Construct, one widget each), and on each open the
--                   Difficulty picker's arrows clicked for real (next, then back); an eleventh open with CONFIGURE: a
--                   drag on Enemy Damage, 57 / 999 / empty typed, Cold 150, Frostbite 2.3 (2.5), Nightmare through the
--                   Difficulty picker's handler (Default hints follow, Cold kept), a real click on that picker's arrow
--                   and on the Classified Minimum picker's (tokens hint follows), Cold cleared, a preset DT7-A with
--                   Enemy Damage 17 saved on Hard, None (rows kept), the screen on Easy, DT7-A (17, Default rows follow
--                   its Hard), DT7-A deleted; one more open starts Default on Normal. Screenshots screen-rows,
--                   screen-nightmare, screen-preset. Story 14: a real click on Meek's box (CustomGameSettings' ROWS change
--                   kill.meek=1 is check.ps1's; DT7-A is then saved with it). Story 16 (the popup, POP* lines): before
--                   the preset part, a real hover on the Meek card (screenshot screen-tip), a real click (no toggle, the
--                   popup, focus on Enabled; screen-popup), Enabled off and on, a drag and 150 typed, Insta-kill, Escape
--                   / Enter / BACK with focus on the card, the refusal through Lua clicks (screen-refused, all put back),
--                   the Leech's button and its Enabled, the Bat card scrolled into view; Mimic off for DT7-A, checked
--                   with Meek's popup open at the select (POPPRESET); at the end Back with the popup open (POPPARENT).
-- Story 21 (the tabs; VM only), game update V8.3.3 story 32 (the game's own World Settings tabs since V8.3.3: Expedition, Crew,
-- Enemies, Supplies; each row of ours in its tab's group through core's worldTabs):
--   screen          each open checks the game's bar, its four groups and every row once in its tab's group (SCTABS,
--                   SCSTOCK, SCONE, SCSHOWN); the eleventh open adds TABOPEN, TABKEY (real E, E, E, Q, a click on Crew),
--                   TABWRAP (E on Supplies), TABTYPE, TABNIGHTMARE, TABPOPUP, DISMISS (a real click outside the popup), TIP,
--                   RENAME and TABPRESET, TABFIT per tab, and shots screen-tab-{expedition,crew,enemies,supplies}; a row on
--                   another tab is switched to (and scrolled into view) before real input.
--   tabspike        story 21's spike (spike.lua next to this file): S1..S5 against the game's tabs, one SPIKE line each.
-- Story 22 (the enemy grid; VM only):
--   screen          the game's 10 cards and CustomGameSettings' four enemy tiles in ENEMYSLOTBOX as core's grid, 2 rows
--                   of 7: every open checks it (GRIDREOPEN, also unchanged across a tab move); the eleventh open adds
--                   GRIDOPEN (order, the tiles in frames of a card's size), shot screen-grid, GRIDTIP (a real hover on a
--                   card in row 2), GRIDCLICK (real clicks on that card and the Leech tile), GRIDNAV (real arrow keys:
--                   the row ends stop, Down and Up move between the rows), NOOTHERROW, and TABFIT enemies.
-- Story 8 (the epic's success checks):
--   spread          Normal, Damage Spread 20: 200 Meek standard hits at full Health (refilled between hits), straight
--                   through the hooked static NNEnemyAttackContext:ApplyLockedDamage(<an idle spawned Meek>, 25) after
--                   TryBeginAttack locks the player (one probe call first: when it doesn't lower Health, real attacks
--                   instead, with the scenario's longer time limit). check.ps1 judges CustomGameSettings' rolled values.
--   spread-grab     Nightmare, Enemy Damage 25, Spread 50: 20 Meek grabs, Health set to 26 before each (test only):
--                   each survivable, each leaving Health >= 1 (at most 25 taken).
--   signal-a        (VM, real input; launch 1 of signal) the create-world screen: Nightmare by real clicks on the
--                   Difficulty picker, Enemy Damage 25, Damage Spread 20, Stalker 200, Tokens per Classified 2 typed, Cold Exposure 0 and
--                   Frostbite Damage 0 dragged to the slider's start, Reinforcement Tokens 8 dragged (typed if the drag
--                   lands elsewhere); saved as preset DT8-SIGNAL (leftover DT8-* deleted first). No dev.lua.
--   signal-b        (VM; launch 2, saves kept) DT8-SIGNAL selected, every row checked, a friends-only solo match
--                   hosted with the screen's Create button (real click): a Meek grab at full Health (15..35 taken), a
--                   Stalker grab (30..70), 60 s outdoors without the meter rising, the computer's text 8 tokens; then
--                   back to the menu, DT8-SIGNAL deleted. No dev.lua.
--   no-core, old-core  (menu only) waits for the menu world and 20 s, so the run reaches the menu; CustomGameSettings' one
--                   line is check.ps1's.
-- Story 13 (difficulty v1; the bosses' finisher grabs, observed, no fix):
--   boss            Nightmare, Enemy Damage 25: the Slug Queen, then the Apex Predator, spawned near the player and
--                   made to grab (ladder: the player teleported about 100 uu in front of the boss and the boss nudged
--                   every 2 s, the Queen with SeePlayerServer(player), the Apex with HeardNoise(playerLocation, 1.0);
--                   after 20 s without CommitLethalDamage, the player teleported in front again and AttackServer(player)
--                   every 5 s; 60 s without one is NOTSHOWN, extended by up to 20 s while a grab is under way). Logs
--                   CommitLethalDamage's Health in/out and return (BOSSCLD), StartWatching, WatchFinisherPresentation
--                   and AttackMulti (BOSSHOOK), and the player at 0, 6 and 12 s (BOSSSTATE). Verdicts per boss: alive
--                   at 12 s with Health >= 1, and moving at 12 s (PlayingMontage false, movement 1).
--   boss-default    the same with no knobs (the control): OK when the stock grab kills (alive=false by 12 s). That
--                   death is expected: BOSSDEATH <boss> expected (stock), never DEATH, and the run ends there (a
--                   remaining Apex is "NOTSHOWN Apex: the control player is dead", not counted).
-- Story 14 (difficulty v1; the Insta-kill boxes):
--   insta-kill      Normal, kill.meek=1: a Stalker grab at 100 HP takes the stock 25 and the player moves again 8 s
--                   after the hit (an unticked enemy is unchanged); then a Meek grab at 100 HP plays the execution
--                   (StabAndDump: CustomGameSettings flips the game's survivable test) and its hit leaves Health <= 0. That
--                   death is expected: INSTAKILL <case> death expected (the pawn gone, or Health <= 0 for 12 s), never
--                   DEATH, and the run ends there.
--   insta-kill-boss Nightmare, Enemy Damage 25, kill.slugQueen=1: as boss, the Apex first (alive at 12 s with 75 HP,
--                   moving), then the Slug Queen: the stock presentation and the player dead at 12 s (BOSSDEATH Slug
--                   Queen expected (insta-kill)); the run ends there.
-- White Outs: every scenario sets the game instance's DisableWhiteOuts before the match (cold-whiteout clears it) and
-- logs one WHITEOUT line after the start; check.ps1 requires disabled=true, or disabled=false for cold-whiteout.
-- Lines: OK / FAIL <check>; NOTSHOWN <case> (the driver couldn't make the case happen: not a pass);
-- END result=PASS|FAIL|NOTSHOWN.
-- Keys it can't press itself (Enter for touchdown) go to run.ps1 through request.txt / done.txt next to this file.
-- Never keeps a UObject across steps: paths only, re-found each step.
local ME = "CustomGameSettingsDriver"
local scriptDir = debug.getinfo(1, "S").source:gsub("^@", ""):match("^(.*)[/\\]")
local function say(fmt, ...) print("[" .. ME .. "] " .. string.format(fmt, ...) .. "\n") end

local SCENARIO
do
    local f = io.open(scriptDir .. "\\scenario.txt", "r")
    if f then SCENARIO = (f:read("*a") or ""):match("^%s*([%a%-]+)") f:close() end
end
local MEEK = { name = "Meek", path = "/Game/AI/SCP_AI.SCP_AI_C" }
local STALKER = { name = "Stalker", path = "/Game/AI/Stalker_AI.Stalker_AI_C" }
-- Per scenario: the match difficulty and the cases, each with the HP the first hit should take (want) and the
-- tolerance (tol).
local SCENARIOS = {
    ["scaled"] = { diff = 1, cases = { { enemy = MEEK, want = 17, tol = 0.05 } } },
    ["flip"] = { diff = 0, cases = { { enemy = MEEK, want = 25, tol = 0.05, survivable = "StabStomach", moves = true } } },
    ["per-enemy"] = { diff = 2, cases = { { enemy = STALKER, want = 50, tol = 0.05 }, { enemy = MEEK, want = 25, tol = 0.05 } } },
    ["default"] = { diff = 1, cases = { { enemy = MEEK, want = 50, tol = 0.05 } } },
    ["clash"] = { diff = 1, clash = 5, cases = { { enemy = MEEK, want = 12, tol = 0.05 }, { enemy = MEEK, want = 45, tol = 0.05 } } },
    -- Story 4: one special phase each (cases stay empty).
    ["cold"] = { diff = 0, special = "cold", factor = 0.25, cases = {} },
    ["cold-zero"] = { diff = 0, special = "cold", factor = 0, cases = {} },
    ["cold-whiteout"] = { diff = 0, special = "cold", factor = 0.25, whiteouts = true, cases = {} }, -- opt-in
    ["frostbite"] = { diff = 2, special = "frost", want = 60, tol = 6, cases = {} },
    ["frostbite-zero"] = { diff = 2, special = "frost", want = 0, tol = 0.05, cases = {} },
    ["tokens-more"] = { diff = 2, special = "tokens", cm = 0, limit = 2, n = 4, cases = {} },
    ["tokens-fewer"] = { diff = 2, special = "tokens", cm = 3, limit = 8, n = 2, cases = {} },
    -- Story 12: revives=2 classifiedTokens=2 (deploy.ps1): two objectives give +2 each (story 16: no cap).
    ["tokens-classified"] = { diff = 2, special = "tokens", cm = 3, limit = 8, n = 2, classified = { adds = { 2, 2 } }, cases = {} },
    -- Story 6: the main menu only (no match, no WHITEOUT line).
    ["presets"] = { diff = 2, special = "presets", cases = {} },
    -- Story 7: the rows on the create-world screen (the main menu only; real input, VM only).
    ["screen"] = { diff = 2, special = "screen", cases = {} }, -- every part, in one launch
    -- UI design system story 40: the same flow in parts (scenarios.psd1 and check.ps1 carry the same lists): opens (ten
    -- opens), tabs (the eleventh open's tab chrome), rows (the settings rows and the preset), enemies (the cards, the
    -- grid and the popup), marks (marks.lua), theme (look.lua's themes and mm). A part that needs state another part
    -- leaves sets it up itself and judges nothing of it.
    ["screen-opens"] = { diff = 2, special = "screen", parts = { "opens" }, cases = {} },
    ["screen-tabs"] = { diff = 2, special = "screen", parts = { "tabs" }, cases = {} },
    ["screen-rows"] = { diff = 2, special = "screen", parts = { "rows" }, cases = {} },
    ["screen-enemies"] = { diff = 2, special = "screen", parts = { "enemies" }, cases = {} },
    ["screen-marks"] = { diff = 2, special = "screen", parts = { "marks" }, cases = {} },
    ["screen-theme"] = { diff = 2, special = "screen", parts = { "theme" }, cases = {} },
    -- Story 21: the spike for the create-world tabs (the main menu only; real input, VM only; spike.lua).
    ["tabspike"] = { diff = 2, special = "tabspike", cases = {} },
    -- UI design system story 36: the enemy cards' images across a garbage collection (look.lua cardgc; VM only).
    ["cardgc"] = { diff = 2, special = "cardgc", cases = {} },
    -- UI design system story 38: one keyboard map (the main menu only; real input, VM only; keys.lua).
    ["keys"] = { diff = 2, special = "keys", cases = {} },
    -- UI design system story 39: clickable hints that show the keyboard keys (the main menu only; real clicks, VM only; hints.lua).
    ["hints"] = { diff = 2, special = "hints", cases = {} },
    -- Game update V8.3.3 story 7: the game's World Settings tabs, clicked one by one (measurement; VM only).
    ["tree"] = { diff = 2, special = "tree", cases = {} },
    -- Story 8.
    ["spread"] = { diff = 2, special = "spread", n = 200, cases = {} },
    ["spread-grab"] = { diff = 0, cases = {} }, -- 20 grab cases, below
    ["signal-a"] = { diff = 2, special = "signal-a", cases = {} },
    ["signal-b"] = { diff = 0, special = "signal-b", cases = {
        { enemy = MEEK, lo = 15, hi = 35, grab = true }, -- Enemy Damage 25, Spread 20: 25 +- 2 sigma
        { enemy = STALKER, lo = 30, hi = 70 },           -- Stalker 200 %: 50 +- 2 sigma
    } },
    ["no-core"] = { diff = 2, special = "menu", cases = {} },
    ["old-core"] = { diff = 2, special = "menu", cases = {} },
    -- Story 13: the bosses' finisher grabs (Nightmare; boss Enemy Damage 25, boss-default the stock control).
    ["boss"] = { diff = 0, special = "boss", cases = {} },
    ["boss-default"] = { diff = 0, special = "boss", control = true, cases = {} },
    -- Story 14: the Insta-kill boxes (insta-kill: kill.meek=1 on Normal; insta-kill-boss: Enemy Damage 25 and
    -- kill.slugQueen=1 on Nightmare, the Apex first).
    ["insta-kill"] = { diff = 2, cases = {
        { enemy = STALKER, want = 25, tol = 0.05, moves = true, moveAfterHit = true, moveDelay = 8 }, -- unticked: stock
        { enemy = MEEK, kills = true, execution = "StabAndDump" },                                     -- ticked: killed
    } },
    ["insta-kill-boss"] = { diff = 0, special = "boss", kill = "SlugQueen_AI_C", order = { "Apex", "Slug Queen" }, apexHp = 75, cases = {} },
}
-- spread-grab: 20 Meek grabs, each at Health 26 (E 25: survivable; the hit takes at most 25).
for _ = 1, 20 do
    local t = SCENARIOS["spread-grab"].cases
    t[#t + 1] = { enemy = MEEK, base = 26, maxLoss = 25, grab = true }
end
local SC = SCENARIOS[SCENARIO or ""]
say("SCENARIO %s", tostring(SCENARIO))
if not SC then say("END result=FAIL checks=0 failures=1 reason=unknown scenario '%s'", tostring(SCENARIO)) return end

local REQ, DONE = scriptDir .. "\\request.txt", scriptDir .. "\\done.txt"
os.remove(REQ); os.remove(DONE)

local MATCH_MAP = "/Game/Maps/SmallLoweIsland/SmallMap"
local FP = "BP_FirstPersonCharacter_C"
local SPAWN_DIST = 700
local ENEMY_SHORTS = { "SCP_AI_C", "Mimic_AI_C", "MadPatent_AI_C", "FastLearner_AI_C", "EyeMonster_AI_C", "Stalker_AI_C",
                       "SlugQueen_AI_C", "ApexPredatorAI_C", "Worm_AI_C", "BabyWorm_AI_C", "BP_BatEnemy_C", "Dog_Infected_AI_C" }

local S = { checks = 0, failures = 0, notShown = 0, hooks = {}, case = nil, dead = false, nested = 0 }

-- ---------------------------------------------------------------- helpers
local function valid(o)
    if o == nil or type(o) ~= "userdata" and type(o) ~= "table" then return false end
    local ok, v = pcall(function() return o:IsValid() end)
    return ok and v == true
end
local function nameOf(o) local ok, r = pcall(function() return o:GetFName():ToString() end) return ok and r or "?" end
local function classOf(o) local ok, r = pcall(function() return o:GetClass():GetFName():ToString() end) return ok and r or "?" end
local function pathOf(o) local ok, r = pcall(function() return (o:GetFullName():gsub("^%S+ ", "")) end) return ok and r or "?" end
local function check(cond, fmt, ...)
    S.checks = S.checks + 1
    if not cond then S.failures = S.failures + 1 end
    say("%s " .. fmt, cond and "OK" or "FAIL", ...)
    return cond
end
local function GS() return StaticFindObject("/Script/Engine.Default__GameplayStatics") end
local function KSL() return StaticFindObject("/Script/Engine.Default__KismetSystemLibrary") end
local function alive(a)
    if not valid(a) then return false end
    local f = StaticFindObject("/Script/Engine.KismetSystemLibrary:IsValid")
    local ok, r = pcall(function() return f(KSL(), a) end)
    return ok and r == true
end
local function notDefault(o) return valid(o) and not pathOf(o):find("Default__", 1, true) end
local function num(v) return type(v) == "number" and v or tonumber(tostring(v)) end
local function fmt1(v) return v and string.format("%.2f", v) or "?" end
local function get(p) if p == nil then return nil end local ok, v = pcall(function() return p:get() end) return ok and v or nil end
local function hpOf(ch) local ok, h = pcall(function() return ch.Health end) return ok and num(h) or nil end
local function montageOf(ch)
    local ok, m = pcall(function() return ch:GetCurrentMontage() end)
    return ok and valid(m) and nameOf(m) or "none"
end
local function pc()
    for _, c in ipairs(FindAllOf("PlayerController") or {}) do
        if valid(c) then
            local ok, l = pcall(function() return c:IsLocalPlayerController() end)
            if ok and l then return c end
        end
    end
    return nil
end
local function me()
    local c = pc()
    if not c then return nil end
    local ok, p = pcall(function() return c:K2_GetPawn() end)
    return ok and valid(p) and classOf(p) == FP and p or nil
end
local function isMe(ch) local m = me() return m ~= nil and valid(ch) and pathOf(ch) == pathOf(m) end
local function worldName() local c = pc() local ok, n = pcall(function() return c:GetWorld():GetFullName() end) return ok and n or "" end
local function gameState()
    for _, g in ipairs(FindAllOf("BP_FirstPersonGameState_C") or {}) do if notDefault(g) then return g end end
    return nil
end
-- The match's severe-blizzard director (native; nil where the map has none).
local function director()
    for _, b in ipairs(FindAllOf("NNBlizzardController") or {}) do if notDefault(b) and alive(b) then return b end end
    return nil
end
local function phaseOf(b) local ok, p = pcall(function() return num(b.Phase) end) return ok and p or nil end
local lostAt
local function gone()
    if me() then lostAt = nil return false end
    lostAt = lostAt or os.clock()
    return os.clock() - lostAt > 3
end
-- Test-only Health refill (logged), never while a grab may be in progress.
local function refill(why)
    local m = me()
    if not m then return end
    local hp = hpOf(m)
    if hp and math.abs(hp - 100) > 0.001 then pcall(function() m.Health = 100 end) say("REFILL hp %s -> 100 (%s, test only)", fmt1(hp), why) end
end

-- ---------------------------------------------------------------- hooks (natives: always loaded)
local function hook(fn, pre, post)
    if S.hooks[fn] then return true end
    local ok, err = pcall(RegisterHook, fn, function(...) local okB, e = pcall(pre, ...) if not okB then say("HOOKERR %s %s", fn, tostring(e)) end end,
        function(...) if post then local okB, e = pcall(post, ...) if not okB then say("HOOKERR %s post %s", fn, tostring(e)) end end end)
    if ok then S.hooks[fn] = true end
    say("HOOK %s %s%s", fn, ok and "ok" or "FAIL", ok and "" or (" " .. tostring(err)))
    return ok
end

-- A hit on the local player from the case's enemy: the first one is judged (Health read after the native).
local function onHit(via, attacker)
    local c = S.case
    if not c or c.judged or S.nested > 1 then return end
    if attacker and c.actor and pathOf(attacker) ~= c.actor then say("OTHER hit from %s during %s (not judged)", classOf(attacker), c.label) return end
    local m = me()
    local hp = m and hpOf(m)
    c.judged = true
    c.hitAt = os.clock()
    local loss = hp and ((c.base or 100) - hp) or nil
    if c.lo then -- a rolled hit: within the knob's 2-sigma range
        check(loss ~= nil and loss >= c.lo - 0.05 and loss <= c.hi + 0.05, "%s %s hit took %s HP (want %s..%s) via %s, hp now %s", SCENARIO, c.label, fmt1(loss), fmt1(c.lo), fmt1(c.hi), via, fmt1(hp))
    elseif c.kills then -- story 14: a ticked enemy's grab kills (at least Health applied)
        check(hp ~= nil and hp <= 0, "%s %s the grab's hit killed: took %s HP, hp now %s (want Health <= 0) via %s", SCENARIO, c.label, fmt1(loss), fmt1(hp), via)
    elseif c.maxLoss then -- a survivable grab from c.base: at most maxLoss taken, never below 1 HP
        check(loss ~= nil and hp >= 1 and loss <= c.maxLoss + 0.05, "%s %s hit took %s HP from %s (want at most %s, Health >= 1) via %s, hp now %s", SCENARIO, c.label, fmt1(loss), fmt1(c.base), fmt1(c.maxLoss), via, fmt1(hp))
    else
        check(loss ~= nil and math.abs(loss - c.want) <= c.tol, "%s %s hit took %s HP (want %s) via %s, hp now %s", SCENARIO, c.label, fmt1(loss), fmt1(c.want), via, fmt1(hp))
    end
end

local function installHooks()
    local CTX = "/Script/NuclearNightmare.Default__NNEnemyAttackContext"
    hook("/Script/NuclearNightmare.NNEnemyAttackContext:ApplyLockedDamage", function(_, attacker)
        S.nested = S.nested + 1
        local a = get(attacker)
        local v
        pcall(function() v = StaticFindObject(CTX):GetLockedVictim(a) end)
        S.lockedMine = isMe(v)
        S.lockedAttackerPath = S.lockedMine and valid(a) and pathOf(a) or nil
    end, function()
        S.nested = S.nested - 1
        if S.lockedMine then
            S.lockedHits, S.lockedAt = (S.lockedHits or 0) + 1, os.clock()
            S.lockedMine = false
            local c = S.case
            if c and not c.judged and c.actor and S.lockedAttackerPath == c.actor then onHit("ApplyLockedDamage", nil) end
        end
    end)
    hook("/Script/NuclearNightmare.NNEnemyAttackContext:ApplyStalkerDamage", function(_, victim)
        S.nested = S.nested + 1
        S.stalkerMine = isMe(get(victim))
    end, function()
        S.nested = S.nested - 1
        if S.stalkerMine then S.stalkerMine = false onHit("ApplyStalkerDamage", nil) end
    end)
    -- frostbite: counts V8.2's frostbite ticks on the local player while the frostbite window is open.
    hook("/Script/NuclearNightmare.NuclearNightmareCharacter:CallFrostbiteDamageEvent", function(selfp, amount)
        local v, n = get(selfp), num(get(amount))
        if S.frostOn and (n == 1 or n == 2) and isMe(v) then S.frostCalls = (S.frostCalls or 0) + 1 end
    end)
    -- clash: this driver's own pre-hook changes Health on every enemy hit (as another mod might).
    hook("/Script/NuclearNightmare.NuclearNightmareCharacter:CallDamageEvent", function(selfp, amount)
        local v, n = get(selfp), num(get(amount))
        if SC.clash and isMe(v) and n and n > 2 and S.case then
            local hp = hpOf(v)
            pcall(function() v.Health = hp + SC.clash end)
            say("CLASH +%s HP before CallDamageEvent(%s): hp %s -> %s (test only)", fmt1(SC.clash), fmt1(n), fmt1(hp), fmt1(hp + SC.clash))
        end
    end)
end

-- The Meek's grab multicast (after the body): the montage it picked on the victim.
local function installGrabHook(path)
    if path ~= MEEK.path then return end
    hook(MEEK.path .. ":Attack", function(_, _, character)
        local v = get(character)
        local c = S.case
        if not c or not isMe(v) then return end
        c.grabs = (c.grabs or 0) + 1
        if c.grabs == 1 then
            c.grabAt = os.clock()
            local m = montageOf(v)
            say("GRABSEEN %s montage=%s hp=%s", c.label, m, fmt1(hpOf(v)))
            if c.survivable then check(m:find(c.survivable, 1, true) ~= nil, "%s %s grab played the survivable montage (%s; want *%s*)", SCENARIO, c.label, m, c.survivable) end
            if c.execution then check(m:find(c.execution, 1, true) ~= nil, "%s %s grab played the execution montage (%s; want *%s*)", SCENARIO, c.label, m, c.execution) end
        end
    end)
end

-- ---------------------------------------------------------------- spawning (from DifficultyProbe)
local function loadClass(path)
    local c = StaticFindObject(path)
    if valid(c) then return c end
    pcall(LoadAsset, path:gsub("%.[^.]+$", ""))
    c = StaticFindObject(path)
    if valid(c) then return c end
    pcall(function()
        local ar = StaticFindObject("/Script/AssetRegistry.Default__AssetRegistryHelpers")
        local pkg = path:match("^(.-)%.")
        ar:GetAsset({ PackageName = FName(pkg), AssetName = FName(pkg:match("[^/]+$")) })
    end)
    c = StaticFindObject(path)
    return valid(c) and c or nil
end
local function spawnInFront(cls)
    local p = me()
    local loc, fwd = p:K2_GetActorLocation(), p:GetActorForwardVector()
    local at = { X = loc.X + fwd.X * SPAWN_DIST, Y = loc.Y + fwd.Y * SPAWN_DIST, Z = loc.Z + 50 }
    local yaw = math.atan(-fwd.Y, -fwd.X)
    local x
    local sp
    for _, a in ipairs(FindAllOf("AISpawner_C") or {}) do if alive(a) and notDefault(a) then sp = a end end
    if sp then
        local ok, r = pcall(function() return sp:SpawnValidatedEnemy(cls, 0) end)
        if ok and valid(r) then
            x = r
            pcall(function() local arr = sp.EnemiesSpawned arr[#arr + 1] = x end)
            pcall(function() x:K2_SetActorLocationAndRotation(at, { Pitch = 0, Yaw = math.deg(yaw), Roll = 0 }, false, {}, true) end)
        end
    end
    if not x then
        local xf = { Rotation = { X = 0, Y = 0, Z = math.sin(yaw / 2), W = math.cos(yaw / 2) }, Translation = at, Scale3D = { X = 1, Y = 1, Z = 1 } }
        x = GS():BeginDeferredActorSpawnFromClass(p, cls, xf, 2, nil, 1)
        if not valid(x) then error("BeginDeferredActorSpawnFromClass returned no actor") end
        GS():FinishSpawningActor(x, xf, 1)
    end
    local okC, ctl = pcall(function() return x:GetController() end)
    if not (okC and valid(ctl)) then pcall(function() x:SpawnDefaultController() end) end
    pcall(function() x:ActivateDormancyServer(true) end)
    return x
end
local function clearOthers(keep)
    for _, short in ipairs(ENEMY_SHORTS) do
        for _, e in ipairs(FindAllOf(short) or {}) do
            if notDefault(e) and alive(e) and pathOf(e) ~= keep then
                say("CLEAR natural %s %s", short, nameOf(e))
                pcall(function() e:K2_DestroyActor() end)
            end
        end
    end
end

-- ---------------------------------------------------------------- steps
local seq = 0
local function request(cmd)
    seq = seq + 1
    local f = io.open(REQ, "w"); f:write(seq .. " " .. cmd); f:close()
    local mine = seq
    return function()
        local d = io.open(DONE, "r"); if not d then return false end
        local s = d:read("*a"); d:close(); return tonumber(s) == mine
    end
end
local function after(sec) local t = os.clock() + sec return function() return os.clock() >= t end end
local steps = {}
local function step(name, fn) steps[#steps + 1] = { name = name, fn = fn } end

step("menu", function() return function() return worldName():find("NewMainMenu", 1, true) ~= nil end, 240, "menu world" end)
step("difficulty in the game instance", function()
    for _, gi in ipairs(FindAllOf("BP_GameInstance_C") or {}) do
        if notDefault(gi) then
            local ok = pcall(function() gi.Diffculty = SC.diff end)
            local okL = pcall(function() gi.LobbyMins = 0 end)
            say("GI Diffculty=%d set=%s LobbyMins=0 set=%s", SC.diff, tostring(ok), tostring(okL))
            local disable = SC.whiteouts ~= true
            local okW = pcall(function() gi.DisableWhiteOuts = disable end)
            say("GI DisableWhiteOuts=%s set=%s", tostring(disable), tostring(okW))
            if SC.cm then
                local okC = pcall(function() gi["Minium Classified"] = SC.cm end)
                say("GI Minium Classified=%d set=%s", SC.cm, tostring(okC))
            end
        end
    end
    return after(2), 5
end)
step("travel", function()
    say("TRAVEL OpenLevel %s?listen", MATCH_MAP)
    GS():OpenLevel(pc(), FName(MATCH_MAP), true, "listen")
    return after(3), 5
end)
-- signal-b keeps the steps from here on (it reaches the match through the screen's Create button, not OpenLevel).
local MATCH_WORLD_IDX = #steps + 1
step("match world", function() return function() return worldName():find("SmallMap", 1, true) ~= nil end, 150, "match world" end)
step("touchdown", function() say("TOUCHDOWN requesting Enter") return request("key ENTER"), 20, "touchdown key" end)
step("pawn", function()
    local t0
    return function()
        if not me() then t0 = nil return false end
        t0 = t0 or os.clock()
        return os.clock() - t0 > 20
    end, 120, "first-person pawn"
end)
-- The lobby countdown ends (UpdateFriendlyFire: CustomGameSettings' match start) with the scenario's Diffculty. Shortened
-- on the host, test only. The driver never writes Diffculty itself.
step("match start", function()
    local g = gameState()
    pcall(function() if num(g.LobbyMinutes) == 0 and num(g.LobbySeconds) > 5 then g.LobbySeconds = 5 say("LOBBY seconds -> 5 (test only)") end end)
    return function()
        local gs = gameState()
        local okS, started = pcall(function() return gs["StartedGame?"] end)
        local okD, d = pcall(function() return num(gs.Diffculty) end)
        if okS and started == true and okD and d == SC.diff then say("STARTED Diffculty=%s", tostring(d)) return true end
        return false
    end, 150, "match start (StartedGame? with Diffculty " .. SC.diff .. ")"
end)
step("set-up", function()
    for _, sky in ipairs(FindAllOf("Ultra_Dynamic_Sky_C") or {}) do
        if notDefault(sky) then pcall(function() sky["Animate Time of Day"] = false end) end
    end
    installHooks()
    local gs = gameState()
    local disabled, n, phase = "?", 0, "?"
    pcall(function() disabled = tostring(gs.DisableWhiteOuts) end)
    for _, b in ipairs(FindAllOf("NNBlizzardController") or {}) do
        if notDefault(b) and alive(b) then n = n + 1 phase = tostring(phaseOf(b)) end
    end
    say("WHITEOUT disabled=%s director=%d phase=%s", disabled, n, phase)
    return after(3), 5
end)

-- Game update V8.3.3: a match starts on the cargo plane (about 40 s cruise at z about 38000, about 20 s descent, movement mode 1
-- throughout, so a steady height alone is also true in the cruise). The cases spawn the enemy in front of the player, so they wait
-- for the real landing: z under 10000 (story 11's landing read z 169), then the height held (within 30 units) for 5 s, logging
-- its height and mode every 10 s; a pawn still on the plane or moving after 170 s goes on (the cases then say NOTSHOWN as before).
step("grounded", function()
    local t0, zRef, zAt, lastLog = os.clock(), nil, nil, 0
    return function()
        local m = me()
        if not m then return false end
        local mode, z
        pcall(function() mode = num(m.CharacterMovement.MovementMode) end)
        pcall(function() z = m:K2_GetActorLocation().Z end)
        local now = os.clock()
        if now - lastLog >= 10 then lastLog = now say("GROUNDED mode=%s z=%s after %.0f s", tostring(mode), z and string.format("%.0f", z) or "?", now - t0) end
        if z then
            if zRef == nil or math.abs(z - zRef) > 30 then zRef, zAt = z, now end
            if mode == 1 and z < 10000 and now - zAt >= 5 then say("GROUNDED still z=%.0f after %.0f s", z, now - t0) return true end
        end
        if now - t0 > 170 then say("GROUNDED gave up: still moving after %.0f s (z=%s)", now - t0, z and string.format("%.0f", z) or "?") return true end
        return false
    end, 180, "the pawn on the ground"
end)
for i, c in ipairs(SC.cases) do
    c.label = ("%s #%d"):format(c.enemy.name, i)
    step("spawn " .. c.label, function()
        local p = me()
        if not p then if gone() then S.dead = true end return end
        clearOthers(nil)
        refill("before " .. c.label)
        local cls = loadClass(c.enemy.path)
        if not check(cls ~= nil, "CLASS %s %s", c.label, c.enemy.path) then return end
        installGrabHook(c.enemy.path)
        S.case = c
        local okS, x = pcall(spawnInFront, cls)
        if not check(okS and valid(x), "SPAWN %s %s", c.label, okS and pathOf(x) or tostring(x)) then S.case = nil return end
        c.actor = pathOf(x)
        if c.base then -- test only: the grab is decided at this Health (spread-grab)
            local okH = pcall(function() p.Health = c.base end)
            say("SETHP %s -> %s before %s ok=%s (test only)", fmt1(hpOf(p)), fmt1(c.base), c.label, tostring(okH))
        end
        local t = os.clock()
        return function()
            local m = me()
            if not m then
                if gone() then
                    -- story 14: a ticked enemy's kill is the expected end (only after its hit was judged)
                    if c.kills and c.judged then c.died = c.died or "the pawn gone" return true end
                    S.dead = true return true
                end
                return false
            end
            -- story 14: the killed player still possessed: dead once Health has stayed <= 0 for 12 s
            if c.kills and c.judged and c.hitAt then
                local hp = hpOf(m)
                if hp and hp > 0 then c.lowSince = nil else c.lowSince = c.lowSince or os.clock() end
                if c.lowSince and os.clock() - c.lowSince >= 12 then c.died = "Health " .. fmt1(hp) .. " for 12 s" return true end
                if os.clock() - t > 120 then return true end
                return false
            end
            pcall(function() m.Temperature = 0 end) -- no frostbite during the cases (test only)
            if os.clock() - (c.clearAt or 0) >= 2 then c.clearAt = os.clock() clearOthers(c.actor) end
            if os.clock() - (c.pokeAt or 0) >= 10 and not c.judged then
                c.pokeAt = os.clock()
                local x2 = StaticFindObject(c.actor)
                if valid(x2) then
                    for _, fn in ipairs({ "SeePlayerServer", "SeeCharacter", "SeePlayer" }) do
                        if pcall(function() x2[fn](x2, m) end) then break end
                    end
                    pcall(function() x2:FindNewTarget() end)
                end
            end
            -- flip: 6 s after the grab, the player must be free (no montage, walking). Story 14's Stalker case (no grab
            -- hook for it) counts moveDelay seconds from its hit instead.
            local from = c.grabAt or (c.moveAfterHit and c.hitAt) or nil
            local delay = c.moveDelay or 6
            if c.moves and from and not c.moveChecked and os.clock() - from >= delay then
                c.moveChecked = true
                local playing, mode
                pcall(function() playing = m.PlayingMontage end)
                pcall(function() mode = num(m.CharacterMovement.MovementMode) end)
                check(playing ~= true and mode == 1, "%s %s moving again %d s after the %s (PlayingMontage=%s movement=%s montage=%s hp=%s)", SCENARIO, c.label, delay,
                    c.grabAt and "grab" or "hit", tostring(playing), tostring(mode), montageOf(m), fmt1(hpOf(m)))
            end
            local done = c.judged and (not c.moves or c.moveChecked) and (not c.survivable or c.grabs) and (not c.grab or c.grabs)
            if done then return true end
            if os.clock() - t > 120 then return true end
            return false
        end, 130, c.label
    end)
    step("despawn " .. c.label, function()
        if S.dead or S.over then return end
        if not c.judged then S.notShown = S.notShown + 1 say("NOTSHOWN %s: the %s didn't hit in 120 s", c.label, c.enemy.name)
        elseif (c.survivable or c.grab or c.execution) and not c.grabs then S.notShown = S.notShown + 1 say("NOTSHOWN %s: no grab seen", c.label) end
        if c.kills and c.judged then
            -- story 14: the expected death ends the run (no refill, no later case)
            if check(c.died ~= nil, "%s %s the player died after the grab (%s)", SCENARIO, c.label, tostring(c.died or "still alive")) then
                say("INSTAKILL %s death expected (%s)", c.label, c.died)
            end
            S.over = true
            S.case = nil
            return
        end
        S.case = nil
        local x = c.actor and StaticFindObject(c.actor)
        if valid(x) then pcall(function() x:K2_DestroyActor() end) end
        return after(4), 6
    end)
    step("refill after " .. c.label, function() if S.over then return end refill("after " .. c.label) return after(1), 3 end)
end

-- ---------------------------------------------------------------- story 4 phases
local COLD_SECONDS, FROST_LEAD, FROST_SECONDS = 60, 3, 20
local STOCK_COOL_SLOW, STOCK_COOL_FAST = 600, 310 -- s per full meter on Nightmare (knob-mechanics.md "Cooling")
local STORM_PHASE, STORM_WAIT = 2, 180 -- ENNBlizzardPhase::Blizzard; s to wait for it after RequestBlizzard
local NUKE_UI = "/Game/Graphics/Computer/NukeComputer_UI.NukeComputer_UI_C"
local function readBool(o, k) local ok, v = pcall(function() return o[k] end) if ok then return v end return nil end
-- Story 17 (DW-120): a core checkbox's ticked state, read from its button widget's Icon brush (core's SetIcon): the
-- game's checkbox_ticked / checkbox_unticked textures, or core's T_CheckboxOn / T_CheckboxOff fallback. nil: unknown.
local function boxTicked(w)
    local ok, n = pcall(function() return w.Icon.Brush.ResourceObject:GetFName():ToString() end)
    if not ok or type(n) ~= "string" then return nil, "none" end
    if n == "checkbox_ticked" or n == "T_CheckboxOn" then return true, n end
    if n == "checkbox_unticked" or n == "T_CheckboxOff" then return false, n end
    return nil, n
end
-- KILLBOX meek ticked=<true|false|unknown> after=<click|select|open|reopen> (want <v>); check.ps1 requires each one.
local function killBoxCheck(w, when, want)
    local t, n = nil, "no widget"
    if w then t, n = boxTicked(w) end
    if t == nil then say("KILLBOX meek brush=%s after=%s", n, when) end
    check(t == want, "KILLBOX meek ticked=%s after=%s (want %s)", t == nil and "unknown" or tostring(t), when, tostring(want))
end
local function temperatureOf(ch) local ok, t = pcall(function() return num(ch.Temperature) end) return ok and t or nil end
-- Natural enemies are cleared every 2 s during a phase (no enemy case runs in story 4).
local function keepClear(st) if os.clock() - (st.clearAt or 0) >= 2 then st.clearAt = os.clock() clearOthers(nil) end end

-- The computer's own text (GetText_3: "Reinforcement Tokens <limit - count>") from a widget never shown.
local function tokenText()
    local cls = loadClass(NUKE_UI)
    if not cls then return nil, "class not loaded" end
    local wbl = StaticFindObject("/Script/UMG.Default__WidgetBlueprintLibrary")
    local okW, w = pcall(function() return wbl:Create(pc(), cls, pc()) end)
    if not okW or not valid(w) then return nil, "Create failed: " .. tostring(w) end
    local okT, t = pcall(function() return w:GetText_3() end)
    local s
    if okT then
        if type(t) == "string" then s = t else pcall(function() s = t:ToString() end) end
    end
    pcall(function() w:RemoveFromParent() end)
    if not s then return nil, "GetText_3 failed: " .. tostring(t) end
    return s
end
-- The cold phase (cold, cold-zero, cold-whiteout; signal-b with cfg.factor 0): cfg = { factor, whiteouts }.
local function addColdSteps(cfg)
    local P = { }
    if cfg.whiteouts then
        step("storm", function()
            local b = director()
            if not b then
                P.noStorm = true
                S.notShown = S.notShown + 1
                say("NOTSHOWN cold-whiteout: no NNBlizzardController in this match")
                return
            end
            local ok, err = pcall(function() b:RequestBlizzard() end)
            local function f(k) local okF, v = pcall(function() return b[k] end) return okF and tostring(v) or "?" end
            say("STORM RequestBlizzard ok=%s %s enabled=%s phase=%s approach=%s storm=%s..%s", tostring(ok), ok and "" or tostring(err),
                f("bEnabled"), tostring(phaseOf(b)), f("ApproachSeconds"), f("MinimumStormSeconds"), f("MaximumStormSeconds"))
            local t0 = os.clock()
            return function()
                keepClear(P)
                local d = director()
                if d and phaseOf(d) == STORM_PHASE then say("STORM phase=%d after %.0f s", STORM_PHASE, os.clock() - t0) return true end
                if os.clock() - t0 < STORM_WAIT then return false end
                P.noStorm = true
                S.notShown = S.notShown + 1
                say("STORM at the timeout scheduled=%s start=%s grace=%s lead=%s",
                    d and tostring(d.bBlizzardScheduled) or "?", d and tostring(d.ScheduledStartServerSeconds) or "?",
                    d and tostring(d.InitialGraceSeconds) or "?", d and tostring(d.PlanningLeadSeconds) or "?")
                say("NOTSHOWN cold-whiteout: the storm phase never came in %d s (phase %s)", STORM_WAIT, d and tostring(phaseOf(d)) or "no director")
                return true
            end, STORM_WAIT + 10, "storm phase"
        end)
    end
    step("cold", function()
        if P.noStorm then return end
        local m = me()
        if not m then if gone() then S.dead = true end return end
        pcall(function() m.Temperature = 0 end) -- a lowering only (test only): the poll leaves falls alone
        local t = temperatureOf(m)
        if not check(t ~= nil, "%s Temperature readable (%s)", SCENARIO, tostring(t)) then return end
        P.t0, P.start, P.max, P.last, P.samples, P.outside, P.path = os.clock(), t, t, t, 0, 0, pathOf(m)
        say("COLDRUN start Temperature=0 (test only), %d s outdoors, factor %s", COLD_SECONDS, tostring(cfg.factor))
        return function()
            local p = me()
            if not p then if gone() then S.dead = true return true end return false end
            keepClear(P)
            if pathOf(p) ~= P.path then P.changed = true end
            local t = temperatureOf(p)
            P.samples = P.samples + 1
            if t then P.last = t if t > P.max then P.max = t end end
            if readBool(p, "IsInInside") == true or readBool(p, "InsideEnoughToStopFreezing") == true or readBool(p, "CanTakeTemperature") ~= true then
                P.outside = P.outside + 1
            end
            if cfg.whiteouts then
                local b = director()
                if not b or phaseOf(b) ~= STORM_PHASE then P.stormOff = (P.stormOff or 0) + 1 end
            end
            return os.clock() - P.t0 >= COLD_SECONDS
        end, COLD_SECONDS + 15, "cold phase"
    end)
    step("cold verdict", function()
        if S.dead or not P.t0 then return end
        local secs = os.clock() - P.t0
        local rise = P.last - P.start
        say("COLDRUN end seconds=%.1f start=%.4f end=%.4f max=%.4f rise=%.4f samples=%d indoors_or_vehicle=%d pawn_changed=%s",
            secs, P.start, P.last, P.max, rise, P.samples, P.outside, tostring(P.changed == true))
        if P.outside > 0 or P.changed then
            S.notShown = S.notShown + 1
            say("NOTSHOWN cold: the player was not outdoors on foot throughout (%d of %d samples; pawn changed %s)", P.outside, P.samples, tostring(P.changed == true))
            return
        end
        if cfg.whiteouts and (P.stormOff or 0) > 0 then
            S.notShown = S.notShown + 1
            say("NOTSHOWN cold-whiteout: the storm phase didn't last the %d s (%d of %d samples outside it)", COLD_SECONDS, P.stormOff, P.samples)
            return
        end
        if cfg.factor == 0 then
            check(P.max <= 0.005, "%s Temperature stayed at its start outdoors for %.0f s (max %.4f, want <= 0.005)", SCENARIO, secs, P.max)
            return
        end
        if rise <= 0.0005 then
            S.notShown = S.notShown + 1
            say("NOTSHOWN cold: Temperature didn't rise in %.0f s (rise %.4f): no cooling here", secs, rise)
            return
        end
        -- A quarter of Nightmare's stock range for this time, +-10% (the weather sets where in the range).
        local lo, hi = secs * cfg.factor / STOCK_COOL_SLOW * 0.9, secs * cfg.factor / STOCK_COOL_FAST * 1.1
        if cfg.whiteouts then
            if rise > hi then
                check(true, "%s rise %.4f in %.0f s above a quarter of Nightmare's stock range (up to %.4f): the storm cooled, scaled by the knob", SCENARIO, rise, secs, hi)
            else
                S.notShown = S.notShown + 1
                say("NOTSHOWN cold-whiteout: rise %.4f in %.0f s isn't above a quarter of Nightmare's stock range (%.4f); the storm's cold wasn't seen", rise, secs, hi)
            end
            return
        end
        check(rise >= lo and rise <= hi, "%s rise %.4f in %.0f s within a quarter of Nightmare's stock (%.4f..%.4f)", SCENARIO, rise, secs, lo, hi)
    end)
end
if SC.special == "cold" then addColdSteps(SC) end
if SC.special == "frost" then
    local P = {}
    step("frostbite", function()
        local m = me()
        if not m then if gone() then S.dead = true end return end
        if not check(temperatureOf(m) ~= nil and hpOf(m) ~= nil, "%s Temperature and Health readable", SCENARIO) then return end
        P.t0, P.path, P.phase = os.clock(), pathOf(m), "lead"
        say("FROSTRUN Temperature held at 1.5 (test only; cold is Default), %d s lead, then %d s", FROST_LEAD, FROST_SECONDS)
        return function()
            local p = me()
            if not p then if gone() then S.dead = true return true end return false end
            keepClear(P)
            pcall(function() p.Temperature = 1.5 end)
            if pathOf(p) ~= P.path then P.changed = true end
            if readBool(p, "InsideEnoughToStopFreezing") == true or readBool(p, "CanTakeTemperature") ~= true then P.outside = (P.outside or 0) + 1 end
            if P.phase == "lead" and os.clock() - P.t0 >= FROST_LEAD then
                refill("frostbite window start")
                P.phase, P.t1, P.hp0 = "window", os.clock(), hpOf(p)
                S.frostOn, S.frostCalls = true, 0
                return false
            end
            if P.phase == "window" and os.clock() - P.t1 >= FROST_SECONDS then
                S.frostOn = false
                P.hp1, P.secs = hpOf(p), os.clock() - P.t1
                return true
            end
            return false
        end, FROST_LEAD + FROST_SECONDS + 15, "frostbite phase"
    end)
    step("frostbite verdict", function()
        S.frostOn = false
        local m = me()
        if m then pcall(function() m.Temperature = 0 end) end -- a lowering: the frost ends (test only)
        if S.dead or not P.t0 then return end
        local loss = (P.hp0 and P.hp1) and (P.hp0 - P.hp1) or nil
        say("FROSTRUN end seconds=%.1f calls=%d hp %s -> %s loss=%s outside_gates=%d pawn_changed=%s", P.secs or 0, S.frostCalls or 0,
            fmt1(P.hp0), fmt1(P.hp1), fmt1(loss), P.outside or 0, tostring(P.changed == true))
        if (S.frostCalls or 0) == 0 or P.changed then
            S.notShown = S.notShown + 1
            say("NOTSHOWN frostbite: no frostbite tick on the player in %d s (calls %d; inside, a vehicle or a new pawn)", FROST_SECONDS, S.frostCalls or 0)
            return
        end
        check(loss ~= nil and math.abs(loss - SC.want) <= SC.tol, "%s lost %s HP in %.0f s while frozen (want %s +- %s; %d ticks)", SCENARIO,
            fmt1(loss), P.secs or 0, fmt1(SC.want), fmt1(SC.tol), S.frostCalls)
    end)
elseif SC.special == "tokens" then
    local P = { via = "synthetic" }
    local function radioActor()
        for _, r in ipairs(FindAllOf("BP_Radio_C") or {}) do if notDefault(r) and alive(r) then return r end end
        return nil
    end
    -- The native terminal on the local pawn (V8.2's route). Nothing is kept between steps.
    local function terminal(pawn)
        local t
        if pawn then pcall(function() t = pawn.RadioTerminal end) end
        return valid(t) and t or nil
    end
    local function terminalActive(t)
        local ok, a = pcall(function() return t:IsTerminalActive() end)
        return ok and a == true
    end
    local function openTerminal(tag)
        local p, r = me(), radioActor()
        local t = terminal(p)
        if not (p and r and t) then say("TERMINAL %s: no pawn, radio or RadioTerminal", tag) return end
        if terminalActive(t) then return end
        -- The terminal opens only on a powered computer the player stands at (BP_Radio_C's PoweredOn? gate, test only).
        local okP = pcall(function() r:ToggleEquipment(true) end)
        local okL = pcall(function()
            local at = r:K2_GetActorLocation()
            p:K2_TeleportTo({ X = at.X - 120, Y = at.Y, Z = at.Z + 100 }, p:K2_GetActorRotation())
        end)
        say("TERMINAL %s power=%s poweredOn=%s moved=%s", tag, tostring(okP), tostring(r["PoweredOn?"]), tostring(okL))
        local cdo = StaticFindObject("/Script/NuclearNightmare.Default__NNRadioTerminalComponent")
        local ok, err = pcall(function() cdo:OpenTerminal(r, p) end)
        say("TERMINAL %s OpenTerminal ok=%s %s", tag, tostring(ok), ok and "" or tostring(err))
        return after(2), 4
    end
    local function fpPaths()
        local t = {}
        for _, ch in ipairs(FindAllOf(FP) or {}) do if notDefault(ch) and alive(ch) then t[pathOf(ch)] = true end end
        return t
    end
    local function reinf()
        local g = gameState()
        if not g then return nil end
        local cnt, dis, cm
        pcall(function() cnt = num(g.TimesUsedReinforcements) end)
        pcall(function() dis = g["Disable Reinforcement"] end)
        pcall(function() cm = num(g["Classified Minium"]) end)
        return cnt, dis, cm
    end
    local function textCheck(left, when)
        local s, why = tokenText()
        say("TEXT %s %s", when, tostring(s or why))
        check(s == ("Reinforcement Tokens " .. left), "%s the computer's text %s is 'Reinforcement Tokens %d' (got %s)", SCENARIO, when, left, tostring(s or why))
    end
    step("tokens start", function()
        local cnt, dis, cm = reinf()
        say("REINF start count=%s disable=%s classifiedMin=%s", tostring(cnt), tostring(dis), tostring(cm))
        check(cm == SC.cm, "%s Classified Minium is %d (got %s)", SCENARIO, SC.cm, tostring(cm))
        check(cnt == SC.limit - SC.n, "%s count at the start is limit - N = %d (got %s)", SCENARIO, SC.limit - SC.n, tostring(cnt))
        check(dis == false, "%s Disable Reinforcement false at the start (got %s)", SCENARIO, tostring(dis))
        textCheck(SC.n, "at the start")
        return after(1), 3
    end)
    step("terminal open", function() return openTerminal("start") end)
    step("terminal state", function()
        local t = terminal(me())
        local active = t ~= nil and terminalActive(t)
        local orig = "none"
        if t then
            local okW, w = pcall(function() return t.OriginalWidget end)
            if okW and valid(w) then orig = classOf(w) end
        end
        say("TERMINAL open active=%s original=%s", tostring(active), orig)
        if not active then
            P.noTerminal = true
            S.notShown = S.notShown + 1
            say("NOTSHOWN terminal: OpenTerminal didn't activate the native terminal on the local pawn; the fallbacks run")
        end
    end)
    -- One reinforcement's steps; nAt: the reinforcement at which Disable must be set (the effective N).
    local function addReinforce(i, nAt)
        step("terminal ready #" .. i, function() -- a reinforcement can replace the pawn, and with it the terminal
            if P.abort or S.dead or P.noTerminal then return end
            return openTerminal("#" .. i)
        end)
        step("reinforce #" .. i, function()
            if P.abort then return end
            local p, c, g, r = me(), pc(), gameState(), radioActor()
            if not (p and c and g and r) then S.notShown = S.notShown + 1 P.abort = true say("NOTSHOWN reinforce #%d: no pawn, controller, game state or radio", i) return end
            local before = reinf()
            local t0, others = os.clock(), fpPaths()
            local via = P.via
            local function spectator()
                -- The count right before this call: a late synthetic revive already counted is judged from here.
                P.via, via, t0, others, before = "spectator", "spectator", os.clock(), fpPaths(), reinf()
                local okS, eS = pcall(function() radioActor():SpawnReinforcmentSpectator() end)
                say("REVIVE #%d SpawnReinforcmentSpectator ok=%s %s", i, tostring(okS), okS and "" or tostring(eS))
            end
            local function synthetic()
                via, t0, others, before = "synthetic", os.clock(), fpPaths(), reinf()
                local g2, c2, p2, r2 = gameState(), pc(), me(), radioActor()
                local okQ, eQ = pcall(function() g2:UpdateRespawnQue(c2, p2) end)
                local okR, eR = pcall(function() r2:ReinforceSpecficPlayer(p2) end)
                say("REVIVE #%d synthetic UpdateRespawnQue ok=%s %s; ReinforceSpecficPlayer ok=%s %s", i, tostring(okQ), okQ and "" or tostring(eQ), tostring(okR), okR and "" or tostring(eR))
            end
            local t = terminal(p)
            if not P.noTerminal and t and terminalActive(t) then
                via = "terminal"
                local okT, eT = pcall(function() t:OnReinforcement() end)
                say("REVIVE #%d terminal OnReinforcement ok=%s %s", i, tostring(okT), okT and "" or tostring(eT))
            elseif P.via == "synthetic" then
                synthetic()
            else
                spectator()
            end
            return function()
                if not me() then if gone() then S.dead = true return true end end
                keepClear(P)
                local now = reinf()
                if now and before and now == before + 1 then
                    if via ~= "synthetic" then -- a spectator reinforcement (the terminal may be one) leaves an orphan
                        local mine = me() and pathOf(me()) or ""
                        for path in pairs(fpPaths()) do
                            if not others[path] and path ~= mine then
                                local x = StaticFindObject(path)
                                if valid(x) then pcall(function() x:K2_DestroyActor() end) say("REVIVE #%d destroyed the orphan %s", i, path) end
                            end
                        end
                    end
                    say("REVIVE #%d via=%s count %d -> %d", i, via, before, now)
                    if via == "terminal" then P.terminalMoved = true say("TERMINAL reinforce #%d moved=true", i) end
                    check(true, "%s reinforcement #%d accepted (via %s)", SCENARIO, i, via)
                    return true
                end
                if now and before and now > before + 1 then
                    -- Both paths landed (a late terminal or synthetic revive and the fallback): the case can't be judged one by one.
                    S.notShown = S.notShown + 1
                    P.abort = true
                    say("NOTSHOWN reinforce #%d: the count jumped %d -> %d (a late terminal or synthetic revive and the %s path both counted)", i, before, now, via)
                    return true
                end
                if via == "terminal" and os.clock() - t0 > 15 then
                    local past = i > SC.limit and P.terminalMoved == true
                    say("TERMINAL reinforce #%d moved=false count=%s past_stock_limit=%s", i, tostring(now), tostring(past))
                    if past then
                        check(false, "%s the native terminal refused reinforcement #%d past the stock limit %d (moved=false): blocked", SCENARIO, i, SC.limit)
                    else
                        -- A living solo host has nobody queued to reinforce: the pair run's dp-revive proves this route.
                        P.noTerminal = true
                        say("TERMINAL OnReinforcement needs a queued player (solo: count %s); the rest use the fallbacks", tostring(now))
                    end
                    if P.via == "synthetic" then synthetic() else spectator() end
                    return false
                end
                if via == "synthetic" and os.clock() - t0 > 15 then
                    say("REVIVE #%d the synthetic revive wasn't accepted in 15 s (count %s); falling back to SpawnReinforcmentSpectator()", i, tostring(now))
                    spectator()
                    return false
                end
                if via == "spectator" and os.clock() - t0 > 10 then
                    S.notShown = S.notShown + 1
                    P.abort = true
                    say("NOTSHOWN reinforce #%d: neither path moved the count (%s)", i, tostring(now))
                    return true
                end
                return false
            end, 60, "reinforcement #" .. i
        end)
        -- The new pawn settles, CustomGameSettings' callback or poll re-checks; then Disable is false before N and true at N.
        step("after reinforce #" .. i, function()
            if P.abort or S.dead then return end
            local t0 = os.clock()
            return function()
                local m = me()
                if m then pcall(function() m.Temperature = 0 end) end -- a lowering (cold is Default): no frost while waiting
                keepClear(P)
                local _, dis = reinf()
                if i == nAt then
                    if dis == true or os.clock() - t0 > 5 then
                        check(dis == true, "%s Disable Reinforcement set after reinforcement #%d = N (got %s)", SCENARIO, i, tostring(dis))
                        return true
                    end
                    return false
                end
                if os.clock() - t0 < 4 then return false end
                check(dis == false, "%s Disable Reinforcement still false after reinforcement #%d of %d (got %s)", SCENARIO, i, nAt, tostring(dis))
                return true
            end, 10, "after reinforcement #" .. i
        end)
    end
    for i = 1, SC.n do addReinforce(i, SC.n) end
    -- Story 12 (tokens-classified): after the N tokens are used, each classified objective completed on the host gives
    -- k back (never capped): Disable cleared, the count lowered, the computer's text up; then the bonus tokens are used and
    -- Disable comes back at N + bonus. An objective is completed through a real intel actor's host-side interaction
    -- (BP_ClassifiedMaterial_C:PrimaryInteraction on the host: its authority branch calls the game state's
    -- UpdateClassifieds(value + 1)); if the counter doesn't rise, through the game state's UpdateClassifieds(value + 1).
    if SC.classified then
        local CM_CLASSES = { "BP_ClassifiedMaterial_C", "BP_CM_V1_C", "BP_CM_V2_C", "BP_CM_V3_C", "BP_CM_V4_C", "BP_CM_V5_C",
                             "BP_CM_V6_C", "BP_CM_V7_C", "BP_CM_V8_C", "BP_CM_V9_C" }
        local function classifiedValue()
            local g = gameState()
            if not g then return nil end
            local ok, v = pcall(function() return num(g.ClassifiedDynamicValue) end)
            return ok and v or nil
        end
        -- An intel pickup not used yet in this run (path), or nil.
        local function intel()
            for _, cls in ipairs(CM_CLASSES) do
                for _, a in ipairs(FindAllOf(cls) or {}) do
                    if notDefault(a) and alive(a) then
                        local p = pathOf(a)
                        local picked = readBool(a, "PickedUp")
                        if p and not P.usedIntel[p] and picked ~= true then return a, p, cls end
                    end
                end
            end
            return nil
        end
        P.usedIntel = {}
        local bonus = 0
        for j, add in ipairs(SC.classified.adds) do
            bonus = bonus + add
            local total = bonus -- this objective's running bonus (the closures below run later)
            local left = total -- every one of the N tokens is used by now: the computer shows the bonus
            step("classified #" .. j, function()
                if P.abort or S.dead then return end
                local before = classifiedValue()
                local t0, tries, via = os.clock(), 0, nil
                local function tryIntel()
                    local a, p, cls = intel()
                    if not a then return false end
                    P.usedIntel[p] = true
                    tries = tries + 1
                    local okI, eI = pcall(function() a:PrimaryInteraction(me()) end)
                    say("CLASSIFIED #%d intel %s %s PrimaryInteraction ok=%s %s", j, cls, p, tostring(okI), okI and "" or tostring(eI))
                    via = "intel"
                    return true
                end
                local function direct()
                    local g, v = gameState(), classifiedValue()
                    local okU, eU = pcall(function() g:UpdateClassifieds(v + 1) end)
                    say("CLASSIFIED #%d UpdateClassifieds(%s) ok=%s %s", j, tostring(v and v + 1), tostring(okU), okU and "" or tostring(eU))
                    via, t0 = "UpdateClassifieds", os.clock()
                end
                say("CLASSIFIED #%d before value=%s", j, tostring(before))
                if not tryIntel() then say("CLASSIFIED #%d no unused intel pickup on this map; the game state's UpdateClassifieds", j) direct() end
                return function()
                    keepClear(P)
                    local now = classifiedValue()
                    if now and before and now > before then
                        say("CLASSIFIED #%d done via=%s value %d -> %d", j, via, before, now)
                        if now ~= before + 1 then
                            S.notShown = S.notShown + 1
                            P.abort = true
                            say("NOTSHOWN classified #%d: the value jumped %d -> %d (two objectives at once)", j, before, now)
                        end
                        return true
                    end
                    if via == "intel" and os.clock() - t0 > 5 then
                        -- A second try on another pickup (the first call may only have initialized its DoOnce), then direct.
                        if tries < 2 and tryIntel() then t0 = os.clock() return false end
                        say("CLASSIFIED #%d the intel interaction didn't raise the value in 5 s; the game state's UpdateClassifieds", j)
                        direct()
                        return false
                    end
                    if via == "UpdateClassifieds" and os.clock() - t0 > 5 then
                        S.notShown = S.notShown + 1
                        P.abort = true
                        say("NOTSHOWN classified #%d: ClassifiedDynamicValue didn't rise (%s)", j, tostring(now))
                        return true
                    end
                    return false
                end, 30, "classified objective #" .. j
            end)
            -- CustomGameSettings' callback or poll (<= 250 ms) awards it: Disable cleared, the count down by the award.
            step("after classified #" .. j, function()
                if P.abort or S.dead then return end
                local t0 = os.clock()
                local want = SC.limit - total -- limit - (N + bonus) + used, with used = N
                return function()
                    keepClear(P)
                    local cnt, dis = reinf()
                    if (cnt == want and dis == false) or os.clock() - t0 > 5 then
                        say("REINF classified #%d count=%s disable=%s", j, tostring(cnt), tostring(dis))
                        check(cnt == want, "%s count after classified objective #%d is %d (+%d given back; got %s)", SCENARIO, j, want, add, tostring(cnt))
                        check(dis == false, "%s Disable Reinforcement cleared after classified objective #%d (got %s)", SCENARIO, j, tostring(dis))
                        textCheck(left, "after classified objective #" .. j)
                        return true
                    end
                    return false
                end, 10, "after classified objective #" .. j
            end)
        end
        -- The bonus tokens, then Disable again at N + bonus.
        for i = SC.n + 1, SC.n + bonus do addReinforce(i, SC.n + bonus) end
        P.total = SC.n + bonus
    end
    step("terminal close", function()
        local t = terminal(me())
        if not (t and terminalActive(t)) then return end -- closed whenever it's open, also after the solo fallbacks
        local ok, err = pcall(function() t:CloseTerminal() end)
        say("TERMINAL close CloseTerminal ok=%s %s", tostring(ok), ok and "" or tostring(err))
        return after(2), 4
    end)
    step("tokens end", function()
        if P.abort or S.dead then return end
        local cnt, dis = reinf()
        say("REINF end count=%s disable=%s via=%s", tostring(cnt), tostring(dis), P.via)
        check(cnt == SC.limit, "%s count after N reinforcements is the limit %d (got %s)", SCENARIO, SC.limit, tostring(cnt))
        textCheck(0, "after N reinforcements")
        if SC.classified then check(dis == true, "%s Disable Reinforcement set after N + bonus = %d (got %s)", SCENARIO, P.total or -1, tostring(dis)) end
    end)
end

-- ---------------------------------------------------------------- story 8: the match part of signal-b, spread, menu
if SC.special == "signal-b" then
    -- After the grab cases: 60 s outdoors with Cold Exposure 0 (the meter never rises), then the computer's text.
    addColdSteps({ factor = 0 })
    step("sig: tokens text", function()
        local s, why = tokenText()
        say("TEXT signal %s", tostring(s or why))
        check(s == "Reinforcement Tokens 8", "SIGTOKENS the computer's text is 'Reinforcement Tokens 8' (got %s)", tostring(s or why))
    end)
end

-- spread: 200 standard Meek hits at full Health. The direct route (one probe first) calls the hooked static
-- ApplyLockedDamage with an idle Meek as the attacker after TryBeginAttack locked the local player; the real route lets
-- a spawned Meek attack. Health is refilled to 100 between hits (test only; the real route only outside a grab
-- window). check.ps1 judges CustomGameSettings' rolled values; the driver's own losses are logged and bounded.
if SC.special == "spread" then
    local CTX = "/Script/NuclearNightmare.Default__NNEnemyAttackContext"
    local P = { losses = {}, mode = nil }
    local function ctx() return StaticFindObject(CTX) end
    local function meek() local x = P.actor and StaticFindObject(P.actor) return alive(x) and x or nil end
    local function stats(t)
        local n, sum, sq, lo, hi = #t, 0, 0, math.huge, -math.huge
        for _, v in ipairs(t) do sum = sum + v if v < lo then lo = v end if v > hi then hi = v end end
        local mean = n > 0 and sum / n or 0
        for _, v in ipairs(t) do sq = sq + (v - mean) ^ 2 end
        return n, mean, n > 1 and math.sqrt(sq / (n - 1)) or 0, lo, hi
    end
    -- An idle Meek: spawned, its controller unpossessed, so it only serves as the attacker.
    local function spawnIdle()
        local cls = loadClass(MEEK.path)
        if not cls then return nil, "class not loaded" end
        local p = me()
        local loc, fwd = p:K2_GetActorLocation(), p:GetActorForwardVector()
        local at = { X = loc.X + fwd.X * 1500, Y = loc.Y + fwd.Y * 1500, Z = loc.Z + 50 }
        local xf = { Rotation = { X = 0, Y = 0, Z = 0, W = 1 }, Translation = at, Scale3D = { X = 1, Y = 1, Z = 1 } }
        local x = GS():BeginDeferredActorSpawnFromClass(p, cls, xf, 1, nil, 1)
        if not valid(x) then return nil, "BeginDeferredActorSpawnFromClass returned no actor" end
        GS():FinishSpawningActor(x, xf, 1)
        local okC, ctl = pcall(function() return x:GetController() end)
        if okC and valid(ctl) then pcall(function() ctl:UnPossess() end) end
        return x
    end
    -- One direct hit: refill, lock, ApplyLockedDamage(meek, 25), complete. Returns the Health lost (nil: no hit).
    local function directHit()
        local m, x, c = me(), meek(), ctx()
        if not (m and x and c) then return nil, "no player, Meek or attack context" end
        pcall(function() m.Health = 100 end)
        local okB, eB = pcall(function() c:TryBeginAttack(x, m, 5.0) end)
        local okA, eA = pcall(function() c:ApplyLockedDamage(x, 25.0) end)
        pcall(function() c:CompleteAttack(x) end)
        local hp = hpOf(m)
        if not (okB and okA) then
            return nil, ("TryBeginAttack ok=%s %s; ApplyLockedDamage ok=%s %s"):format(tostring(okB), okB and "" or tostring(eB), tostring(okA), okA and "" or tostring(eA))
        end
        if not hp or hp > 99.95 then return nil, "Health still " .. fmt1(hp) end
        return 100 - hp
    end
    step("spread: idle Meek", function()
        if not me() then if gone() then S.dead = true end return end
        clearOthers(nil)
        refill("before spread")
        local ok, x, why = pcall(spawnIdle)
        if not check(ok and valid(x), "SPAWN spread idle Meek %s", ok and (valid(x) and pathOf(x) or tostring(why)) or tostring(x)) then P.abort = true return end
        P.actor = pathOf(x)
        return after(2), 4
    end)
    step("spread: probe", function()
        if P.abort or S.dead then return end
        local loss, why = directHit()
        say("SPREAD probe direct ApplyLockedDamage: loss=%s %s", fmt1(loss), loss and "" or tostring(why))
        if loss then
            P.mode = "direct"
            P.losses[#P.losses + 1] = loss
        else
            P.mode = "real"
            local d = meek()
            if d then pcall(function() d:K2_DestroyActor() end) end
            P.actor = nil
        end
        say("SPREADMODE %s", P.mode)
        refill("after the probe")
        return after(1), 3
    end)
    step("spread: hits", function()
        if P.abort or S.dead then return end
        local t0 = os.clock()
        if P.mode == "direct" then
            return function()
                if not me() then if gone() then S.dead = true return true end return false end
                if os.clock() - (P.clearAt or 0) >= 2 then P.clearAt = os.clock() clearOthers(P.actor) end
                local loss, why = directHit()
                if loss then P.losses[#P.losses + 1] = loss
                else
                    P.misses = (P.misses or 0) + 1
                    if P.misses <= 5 then say("SPREAD direct hit missed: %s", tostring(why)) end
                end
                if #P.losses >= SC.n then return true end
                if (P.misses or 0) > 50 then say("SPREAD direct route stopped after %d misses", P.misses) return true end
                return false
            end, 400, "spread: " .. SC.n .. " direct hits"
        end
        -- Real attacks: a Meek in front; each locked hit on the player is counted by the ApplyLockedDamage hook.
        S.lockedHits = 0
        return function()
            local m = me()
            if not m then if gone() then S.dead = true return true end return false end
            pcall(function() m.Temperature = 0 end)
            -- A Meek grab can start an infection that ends the player minutes later (VM run 2026-11-17: the pawn
            -- gone after 45 grabs): its timer is cleared (test only, logged).
            local okA, act = pcall(function() return KSL():K2_IsTimerActive(m, "BecomeInfected") end)
            local okI, inf = pcall(function() return m["StartedInfection?"] end)
            if (okA and act == true) or (okI and inf == true) then
                local okC = pcall(function() KSL():K2_ClearTimer(m, "BecomeInfected") end)
                local okW = pcall(function() m["StartedInfection?"] = false end)
                P.infections = (P.infections or 0) + 1
                say("INFECTCLEAR #%d timer=%s started=%s cleared=%s/%s (test only)", P.infections, tostring(act), tostring(inf), tostring(okC), tostring(okW))
            end
            if os.clock() - (P.clearAt or 0) >= 2 then P.clearAt = os.clock() clearOthers(P.actor) end
            if (S.lockedHits or 0) > #P.losses then
                local hp = hpOf(m)
                P.losses[#P.losses + 1] = hp and (100 - hp) or -1
                S.lockedHits = #P.losses
            end
            -- Refill half a second after each hit: on Normal at full Health every Meek grab is the game's own
            -- survivable one (no flip, so no temporary Health to restore), and the Meek grabs again about every 7 s.
            if S.lockedAt and os.clock() - S.lockedAt >= 0.5 then
                local hp = hpOf(m)
                if hp and hp > 0 and hp < 100 then refill("spread real route") end
            end
            if not meek() then
                local cls = loadClass(MEEK.path)
                local ok, x = pcall(spawnInFront, cls)
                if ok and valid(x) then P.actor = pathOf(x) end
            elseif os.clock() - (P.pokeAt or 0) >= 10 then
                P.pokeAt = os.clock()
                local x2 = meek()
                for _, fn in ipairs({ "SeePlayerServer", "SeeCharacter", "SeePlayer" }) do
                    if pcall(function() x2[fn](x2, m) end) then break end
                end
            end
            -- Ends by itself (NOTSHOWN below 200) before run.ps1's 2400 s host limit, counting the menu, travel and set-up.
            return #P.losses >= SC.n or os.clock() - t0 > 1950
        end, 2000, "spread: " .. SC.n .. " real hits"
    end)
    step("spread: verdict", function()
        local x = meek()
        if x then pcall(function() x:K2_DestroyActor() end) end
        refill("after spread")
        if S.dead or P.abort then return end
        local n, mean, sd, lo, hi = stats(P.losses)
        say("SPREADRUN end mode=%s hits=%d mean=%.3f sd=%.3f min=%.2f max=%.2f", tostring(P.mode), n, mean, sd, n > 0 and lo or 0, n > 0 and hi or 0)
        if n < SC.n then
            S.notShown = S.notShown + 1
            say("NOTSHOWN spread: only %d of %d hits (%s route)", n, SC.n, tostring(P.mode))
            return
        end
        -- The driver's own view on the direct route (one hit per refill): every loss inside 15..35 (25 +- 2 sigma).
        -- CustomGameSettings' rolled values are check.ps1's; the real route's losses can overlap a refill, so they are logged only.
        if P.mode == "direct" then
            check(lo >= 14.95 and hi <= 35.05, "spread %d hits, every loss in 15..35 (min %.2f, max %.2f; mean %.2f, sd %.2f)", n, lo, hi, mean, sd)
        else
            check(true, "spread %d real hits counted (losses logged only)", n)
        end
    end)
end

-- ---------------------------------------------------------------- story 13: the bosses' finisher grabs
-- Each boss ends its grab with the native static NNBossAttackRecovery:CommitLethalDamage(Boss, Victim) and plays the
-- kill presentation (its AttackMulti) only when that returns true. The driver makes each boss grab the local player,
-- logs the native's Health in/out and the player's state 0, 6 and 12 s after it, and judges survival (boss) or the
-- stock kill (boss-default). CustomGameSettings' own HIT line (via=CommitLethalDamage) is check.ps1's. Never keeps a UObject
-- between steps: the boss by path, the player re-found each poll.
if SC.special == "boss" then
    local REC = "/Script/NuclearNightmare.NNBossAttackRecovery:"
    local BOSSES = {
        { name = "Slug Queen", path = "/Game/AI/SlugQueen_AI.SlugQueen_AI_C", short = "SlugQueen_AI_C" },
        { name = "Apex", path = "/Game/AI/ApexPredator/ApexPredatorAI.ApexPredatorAI_C", short = "ApexPredatorAI_C" },
    }
    local NEAR, NUDGE_EVERY, LADDER_AT, ATTACK_EVERY, GIVE_UP = 100, 2, 20, 5, 60
    -- Story 14: insta-kill-boss runs the Apex first (SC.order) and expects the ticked boss (SC.kill) to kill.
    if SC.order then
        local byName = {}
        for _, b in ipairs(BOSSES) do byName[b.name] = b end
        BOSSES = {}
        for _, n in ipairs(SC.order) do BOSSES[#BOSSES + 1] = byName[n] end
    end
    local B = { cur = nil, over = false, tempLogged = false }
    local control = SC.control == true
    local function tf(v) if v == nil then return "?" end return tostring(v) end
    -- The grabbed player's state now, from the local pawn or else the victim's body by path (alive only while the
    -- local controller still possesses it, it is live and Health > 0; no body: alive=false).
    local function snap(vpath)
        local s = { alive = false, playing = "?", movement = "?", montage = "none" }
        local m = me()
        local possessed = m ~= nil and (not vpath or pathOf(m) == vpath)
        local ch = possessed and m or nil
        if not possessed and vpath then
            ch = StaticFindObject(vpath)
            if not alive(ch) then return s end
        end
        if not ch then return s end
        s.hp = hpOf(ch)
        s.alive = possessed and alive(ch) and s.hp ~= nil and s.hp > 0
        pcall(function() s.playing = ch.PlayingMontage end)
        pcall(function() s.movement = num(ch.CharacterMovement.MovementMode) end)
        s.montage = montageOf(ch)
        return s
    end
    local function stateLine(c, t, s, extra)
        say("BOSSSTATE %s t=%d alive=%s hp=%s playing=%s movement=%s montage=%s%s", c.name, t, tostring(s.alive), fmt1(s.hp),
            tf(s.playing), tf(s.movement), s.montage, extra or "")
    end
    local function caseFor(cls) local c = B.cur if c and cls == c.short then return c end return nil end

    step("boss: hooks", function()
        local okC = hook(REC .. "CommitLethalDamage", function(_, boss, victim)
            local b, v = get(boss), get(victim)
            local cls = classOf(b)
            local mine = isMe(v)
            say("BOSSCLD pre boss=%s victim=%s hp=%s", cls, mine and "local" or "other", fmt1(hpOf(v)))
            local c = caseFor(cls)
            B.lastPre = { cls = cls, vpath = valid(v) and pathOf(v) or nil }
            if c and mine and not c.cldAt then c.cldPre, c.vpath = os.clock(), pathOf(v) end
        end, function(_, _, _, ...)
            -- The post-hook's parameters are not readable (VM run 2026-11-18: boss=? and a victim Health of 150 read
            -- through them), so the boss and the victim are the pre-hook's: the case's boss class and the victim's path.
            -- The return value, if the pinned UE4SS passes one after the parameters (otherwise '?').
            local ret = "?"
            if select("#", ...) >= 1 then
                local r = get((select(1, ...)))
                if r == nil then r = (select(1, ...)) end
                if type(r) == "boolean" then ret = tostring(r) end
            end
            local c, lp = B.cur, B.lastPre or {}
            B.lastPre = nil
            local v = lp.vpath and StaticFindObject(lp.vpath)
            say("BOSSCLD post boss=%s hp=%s ret=%s", lp.cls or "?", fmt1(valid(v) and hpOf(v) or nil), ret)
            if c and c.cldPre and not c.cldAt then
                c.cldAt, c.ret, c.s0 = os.clock(), ret, snap(c.vpath)
            end
        end)
        check(okC, "BOSSHOOKS CommitLethalDamage hooked (the boss cases need it)")
        for _, fn in ipairs({ "StartWatching", "WatchFinisherPresentation" }) do
            hook(REC .. fn, function(_, boss)
                local cls = classOf(get(boss))
                say("BOSSHOOK %s boss=%s", fn, cls)
                local c = caseFor(cls)
                if c and fn == "StartWatching" and not c.watchAt then c.watchAt = os.clock() end
            end)
        end
        return after(1), 3
    end)

    for _, c in ipairs(BOSSES) do
        c.label = c.name
        step("boss: spawn " .. c.name, function()
            if B.over then say("NOTSHOWN %s: the control player is dead", c.name) return end
            local p = me()
            if not p then if gone() then S.dead = true end return end
            clearOthers(nil)
            refill("before the " .. c.name)
            local cls = loadClass(c.path)
            if not check(cls ~= nil, "CLASS %s %s", c.name, c.path) then return end
            -- AttackMulti is a Blueprint multicast: the callback runs after the body (never a pre-hook).
            hook(c.path .. ":AttackMulti", function(selfp)
                local cls2 = classOf(get(selfp))
                say("BOSSHOOK AttackMulti boss=%s", cls2)
                local cc = caseFor(cls2)
                if cc then cc.multiAt = os.clock() end
            end)
            local okS, x = pcall(spawnInFront, cls)
            if not check(okS and valid(x), "SPAWN %s %s", c.name, okS and pathOf(x) or tostring(x)) then return end
            c.actor = pathOf(x)
            B.cur = c
            c.tries = 0
            local t0 = os.clock()
            return function()
                local now = os.clock()
                local m = me()
                if not c.cldAt then
                    if not m then if gone() then S.dead = true return true end return false end
                    pcall(function() m.Temperature = 0 end)
                    if not B.tempLogged then B.tempLogged = true say("TEMP Temperature held at 0 during the boss cases (test only)") end
                    if now - (c.clearAt or 0) >= 2 then c.clearAt = now clearOthers(c.actor) end
                    local el = now - t0
                    -- A grab under way (the boss's AttackingPlayer, or its StartWatching seen): no more teleports or
                    -- nudges while it lasts, which could break the presentation; a grab under way at 60 s gets up to 20 s more.
                    local x1 = StaticFindObject(c.actor)
                    local okG, grabbing = pcall(function() return x1.AttackingPlayer end)
                    local busyNow = (okG and grabbing == true) or (c.watchAt ~= nil and now - c.watchAt < 15)
                    if busyNow then
                        c.busyAt = now
                        if not c.grabSeen then
                            c.grabSeen = now
                            say("BOSSGRAB %s t=%.0f AttackingPlayer=%s StartWatching=%s", c.name, el, tostring(okG and grabbing), tostring(c.watchAt ~= nil))
                        end
                    end
                    if el >= GIVE_UP and not (busyNow and el < GIVE_UP + 20) then
                        S.notShown = S.notShown + 1
                        say("NOTSHOWN %s: no CommitLethalDamage in %d s (%d BOSSTRY attempts)", c.name, GIVE_UP, c.tries)
                        return true
                    end
                    local route = el >= LADDER_AT and "attack" or "near"
                    local every = route == "attack" and ATTACK_EVERY or NUDGE_EVERY
                    if not busyNow and now - (c.tryAt or -1e9) >= every then
                        c.tryAt = now
                        c.tries = c.tries + 1
                        local x2 = StaticFindObject(c.actor)
                        if not alive(x2) then say("BOSSTRY %s route=%s t=%.0f boss gone", c.name, route, el) return false end
                        -- Route 1 (and before each route 2 call): the player about 100 uu in front of the boss.
                        local okT = pcall(function()
                            local bl, bf = x2:K2_GetActorLocation(), x2:GetActorForwardVector()
                            m:K2_SetActorLocation({ X = bl.X + bf.X * NEAR, Y = bl.Y + bf.Y * NEAR, Z = bl.Z }, false, {}, true)
                        end)
                        local okN, how
                        if route == "near" then
                            if c.short == "SlugQueen_AI_C" then
                                how = "SeePlayerServer"
                                okN = pcall(function() x2:SeePlayerServer(m) end)
                            else
                                how = "HeardNoise"
                                okN = pcall(function()
                                    local l = m:K2_GetActorLocation()
                                    x2:HeardNoise({ X = l.X, Y = l.Y, Z = l.Z }, 1.0)
                                end)
                            end
                        else
                            how = "AttackServer"
                            okN = pcall(function() x2:AttackServer(m) end)
                        end
                        say("BOSSTRY %s route=%s t=%.0f teleport=%s %s=%s", c.name, route, el, tostring(okT), how, tostring(okN))
                    end
                    return false
                end
                -- After CommitLethalDamage: the state lines at 0 (once the presentation is known: an AttackMulti for this
                -- boss within 2 s of the post-hook), 6 and 12 s.
                local since = now - c.cldAt
                -- The case lasts until the 12 s line: natural enemies still cleared, Temperature still held at 0.
                if m then pcall(function() m.Temperature = 0 end) end
                if now - (c.clearAt or 0) >= 2 then c.clearAt = now clearOthers(c.actor) end
                if not c.line0 and ((c.multiAt and c.multiAt >= c.cldAt) or since >= 2) then
                    c.line0 = true
                    c.presentation = (c.multiAt and c.multiAt >= c.cldAt and c.multiAt - c.cldAt <= 2) and "yes" or "no"
                    stateLine(c, 0, c.s0, (" ret=%s presentation=%s"):format(c.ret, c.presentation))
                end
                if c.line0 and not c.s6 and since >= 6 then c.s6 = snap(c.vpath) stateLine(c, 6, c.s6) end
                if c.s6 and since >= 12 then
                    local s = snap(c.vpath)
                    stateLine(c, 12, s)
                    local died = not s.alive -- the spec's rule: alive=false at 12 s
                    local ticked = SC.kill ~= nil and SC.kill == c.short -- story 14: this boss's Insta-kill box
                    if control or ticked then
                        local why = control and "stock" or "insta-kill"
                        check(died, "%s %s the %s grab kills (alive=false at 12 s; at 0/6/12 s alive=%s/%s/%s hp=%s)", SCENARIO, c.name,
                            control and "stock" or "ticked", tostring(c.s0.alive), tostring(c.s6.alive), tostring(s.alive), fmt1(s.hp))
                        if ticked then
                            check(c.presentation == "yes", "%s %s the kill presentation played (presentation=%s)", SCENARIO, c.name, tostring(c.presentation))
                        end
                        if died then
                            say("BOSSDEATH %s expected (%s)", c.name, why)
                            B.over = true
                        end
                    else
                        check(s.alive and s.hp ~= nil and s.hp >= 1, "%s %s alive at 12 s with Health >= 1 (alive=%s hp=%s)", SCENARIO, c.name, tostring(s.alive), fmt1(s.hp))
                        if SC.apexHp and c.short == "ApexPredatorAI_C" then
                            check(s.hp ~= nil and math.abs(s.hp - SC.apexHp) <= 0.05, "%s %s left %s HP at 12 s (want %s: unticked, the scaled hit)", SCENARIO, c.name, fmt1(s.hp), fmt1(SC.apexHp))
                        end
                        check(s.playing == false and s.movement == 1, "%s %s moving at 12 s (PlayingMontage=%s movement=%s montage=%s)", SCENARIO, c.name,
                            tf(s.playing), tf(s.movement), s.montage)
                        if not s.alive then S.dead = true end
                    end
                    return true
                end
                return false
            end, GIVE_UP + 45, "boss case " .. c.name
        end)
        step("boss: despawn " .. c.name, function()
            B.cur = nil
            local x = c.actor and StaticFindObject(c.actor)
            if valid(x) then pcall(function() x:K2_DestroyActor() end) end
            if B.over or S.dead then return end
            return after(4), 6
        end)
    end
end

-- no-core, old-core: the menu only. CustomGameSettings stops itself (its one line is check.ps1's); the driver only proves the
-- run reached the menu and stayed 20 s there.
if SC.special == "menu" then
    steps = {}
    step("menu", function() return function() return worldName():find("NewMainMenu", 1, true) ~= nil end, 240, "menu world" end)
    step("menu: 20 s", function() return after(20), 25 end)
    step("menu: reached", function() check(true, "MENU %s reached the menu world and stayed 20 s", SCENARIO) end)
end

-- ---------------------------------------------------------------- story 16: the enemy cards and the popup
-- What the presets, screen and signal scenarios share: the create-world screen's cards (EnemySlotButtons by EnemyType,
-- BatSlot), CustomGameSettings' popup (core's window tagged "#screen:enemy" and its elements by tag), and a card's click
-- called from Lua (core.fn's skip turns it into the popup, as a real click does). The game's texts read from a card's
-- tooltip are compared, never logged (lengths only).
local POP = {}
do
    local CORE_NAME = "Nucleus"
    local WB = "WBP_" .. CORE_NAME
    POP.TEXT_S, POP.SCREEN_S = WB .. "Text_C", WB .. "Screen_C"
    POP.TAG = CORE_NAME:lower() .. ":" .. (ME:gsub("Driver$", "")) .. ":"
    POP.CLICK = "BndEvt__EnemySlot_Button_Button_48_K2Node_ComponentBoundEvent_0_OnButtonClickedEvent__DelegateSignature"
    POP.TYPE = { stalker = 0, slugQueen = 1, meek = 2, mimic = 3, psycho = 4, husk = 5, watcher = 6, worm = 7, apex = 8 }
    POP.CARDS = { "stalker", "slugQueen", "meek", "mimic", "psycho", "husk", "watcher", "worm", "apex", "bat" }
    POP.HINT = "Click for options"
    POP.REFUSED = "At least one enemy besides the Worm must stay enabled."
    local function try(f) local ok, r = pcall(f) if ok then return r end return nil end
    POP.try = try
    local function prop(o, k) local r = try(function() return o[k] end) return valid(r) and r or nil end
    POP.prop = prop
    function POP.screen()
        for _, w in ipairs(FindAllOf("CreateServer_C") or {}) do
            if notDefault(w) and try(function() return w:IsInViewport() end) then return w end
        end
        return nil
    end
    -- The card of an enemy key on the open screen (by EnemyType; the Bat is BatSlot), or nil.
    function POP.card(key, cs)
        cs = cs or POP.screen()
        if not cs then return nil end
        if key == "bat" then return prop(cs, "BatSlot") end
        local arr = try(function() return cs.EnemySlotButtons end)
        local n = arr and try(function() return arr:GetArrayNum() end) or 0
        for i = 1, math.min(n, 32) do
            local c = try(function() return arr[i] end)
            if valid(c) and try(function() return c.EnemyType end) == POP.TYPE[key] then return c end
        end
        return nil
    end
    function POP.available(key) local c = POP.card(key) return c and try(function() return c.Available end) end
    -- The game instance's entry for a card (the Bat: not DisableBats).
    function POP.gi(key)
        for _, gi in ipairs(FindAllOf("BP_GameInstance_C") or {}) do
            if notDefault(gi) then
                if key == "bat" then local d = try(function() return gi.DisableBats end) if d == nil then return nil end return not d end
                local arr = try(function() return gi.EnemyDefinitions end)
                local n = arr and try(function() return arr:GetArrayNum() end) or 0
                for i = 1, math.min(n, 32) do
                    local e = try(function() return arr[i] end)
                    local t = e and try(function() return e.Enemy_3_BF4B99684B79D5A4DE353F8502DF2C75 end)
                    if t == POP.TYPE[key] then return try(function() return e.Available_4_B44B8C5E42AE5E7A47C7978FEF8D6593 end) end
                end
            end
        end
        return nil
    end
    -- What a card's tooltip call returns now (core's replacement while the mod's rule holds): its four fields.
    function POP.tip(key)
        local c = POP.card(key)
        if not c then return nil end
        local w = try(function() return c:GetToolTipWidget() end)
        if not valid(w) then return nil end
        local d = try(function() return w.Description:ToString() end)
        if type(d) == "string" and not d:find(POP.HINT, 1, true) then d = ("<the game's own text, %d bytes>"):format(#d) end
        -- story 21: the STATUS line (CostLabel_7's line) is collapsed when core's tip has no status
        local line = try(function() return w.CostLabel_7:GetParent() end)
        return { class = classOf(w), text = d,
                 status = try(function() return w.Status end), threat = try(function() return w.Diffculty end),
                 nameLen = #(try(function() return w.Name:ToString() end) or ""),
                 statusVis = valid(line) and try(function() return line:GetVisibility() end) or nil }
    end
    -- Whether CustomGameSettings has taken the card over (its tooltip shows our summary and the click hint).
    function POP.taken(key) local t = POP.tip(key) return t ~= nil and type(t.text) == "string" and t.text:find(POP.HINT, 1, true) ~= nil end
    -- A card's click called from Lua: core.fn skips it and CustomGameSettings opens the popup on the next frame.
    function POP.luaClick(key) local c = POP.card(key) if not c then error("no " .. key .. " card") end c[POP.CLICK](c) end
    -- A core widget's tag (a text's ToolTipText, every other kind's CoreTag).
    function POP.ctag(w)
        if not valid(w) then return nil end
        if classOf(w) == POP.TEXT_S then return try(function() return w.ToolTipText:ToString() end) end
        return try(function() return w.CoreTag:ToString() end)
    end
    function POP.child(container, id)
        if not valid(container) then return nil end
        local want = POP.TAG .. id
        local n = try(function() return container:GetChildrenCount() end) or 0
        for i = 0, n - 1 do
            local c = try(function() return container:GetChildAt(i) end)
            if valid(c) and POP.ctag(c) == want then return c end
        end
        return nil
    end
    -- The popup's window widget and its canvas (only while it is in the viewport).
    function POP.win()
        for _, s in ipairs(FindAllOf(POP.SCREEN_S) or {}) do
            if notDefault(s) and try(function() return s:IsInViewport() end) and POP.ctag(s) == POP.TAG .. "#screen:enemy" then return s, prop(s, "Canvas") end
        end
        return nil
    end
    function POP.isOpen() return POP.win() ~= nil end
    -- Story 23: a core widget of the popup's window by tag (id), anywhere in its tree (bounded), or nil.
    function POP.find(id)
        local s = POP.win()
        local t = s and prop(s, "WidgetTree")
        local root = t and prop(t, "RootWidget")
        if not root then return nil end
        local want = POP.TAG .. id
        local stack, seen = { root }, 0
        while #stack > 0 and seen < 2048 do
            local w = table.remove(stack)
            seen = seen + 1
            if POP.ctag(w) == want then return w end
            local n = try(function() return w:GetChildrenCount() end) or 0
            for i = n - 1, 0, -1 do local c = try(function() return w:GetChildAt(i) end) if valid(c) then stack[#stack + 1] = c end end
        end
        return nil
    end
    -- The popup's way back: story 23's hint bar's B BACK (the window then has no BACK of its own), else core's BACK.
    function POP.backW() return POP.find("#hint:p-hints:back") or POP.el("#close:enemy") end
    function POP.el(id) local _, c = POP.win() return POP.child(c, id) end
    local ROW_OF = { ["p-on"] = "p-r-on", ["p-on-t"] = "p-r-on", ["p-dmg"] = "p-r-dmg", ["p-dmg-t"] = "p-r-dmg", ["p-kill"] = "p-r-kill", ["p-kill-t"] = "p-r-kill" }
    -- An element of the popup: on its canvas, or inside one of its rows.
    function POP.get(id)
        local r = ROW_OF[id]
        if r then return POP.child(prop(POP.el(r), "HBox"), id) end
        return POP.el(id)
    end
    -- Whether an element is shown (not collapsed or hidden; a row's children with it).
    function POP.shown(id)
        local w = POP.get(id)
        if not w then return false end
        local r = ROW_OF[id] and POP.el(ROW_OF[id])
        for _, x in ipairs({ w, r }) do
            local v = try(function() return x:GetVisibility() end)
            if x and (v == 1 or v == 2) then return false end
        end
        return true
    end
    function POP.text(id) local w = POP.get(id) return w and try(function() return w.Text:GetText():ToString() end) or nil end
    function POP.ticked(id) local w = POP.get(id) if not w then return nil end return (boxTicked(w)) end
    function POP.focused(w) local b = prop(w, "Btn") or w return b ~= nil and try(function() return b:HasKeyboardFocus() end) == true end
    -- The popup's slider: its bar value, box text and hint (as the rows' sstate).
    function POP.slider()
        local w = POP.get("p-dmg")
        if not w then return nil, "?", "?" end
        local bar, box = prop(w, "Bar"), prop(w, "Box")
        local function s(x) if type(x) == "string" then return x end return try(function() return x:ToString() end) end
        return bar and try(function() return bar:GetValue() end), box and s(try(function() return box:GetText() end)) or "?",
            box and s(try(function() return box:GetHintText() end)) or "?"
    end
    -- The popup is open for key: its heading is that enemy's name (a card: the game's name, which the mod's tooltip
    -- panel for that card also carries, compared here and never logged; the others: CustomGameSettings' label).
    POP.LABEL = { leech = "LEECH", infectedDog = "INFECTED DOG", infectedPlayer = "INFECTED PLAYER", monster = "PLAYABLE ENEMY" }
    function POP.isFor(key)
        if not POP.isOpen() then return false end
        local h = POP.text("p-title")
        if type(h) ~= "string" or h == "" then return false end
        if POP.LABEL[key] then return h == POP.LABEL[key] end
        local c = POP.card(key)
        local w = c and try(function() return c:GetToolTipWidget() end)
        local n = valid(w) and try(function() return w.Name:ToString() end)
        return type(n) == "string" and n ~= "" and h == n
    end
    function POP.headingLen() local t = POP.text("p-title") return t and #t or 0 end
    -- A popup control clicked through its button's click function (core's checkbox: the mod's onChange runs).
    function POP.press(id) local w = POP.get(id) if not w then error("no popup element " .. id) end w:Nucleus_OnClicked() end
end

-- ---------------------------------------------------------------- story 6: presets (menu only)
-- The create-world screen's own preset handlers, driven on the main menu (no match, no session). CustomGameSettings keeps its
-- sidecar in step; this driver reads the file after each step and checks the DT6-* entries (index, decoded name, all
-- Default) and that the presets that were there before (the baseline) keep their entries. It cleans up its own presets
-- (the VM copy's _userdir is never reset by tools/vm). Never keeps the screen: found again in each step.
if SC.special == "presets" then
    steps = {}
    local CS_CLASS = "/Game/Graphics/MainMenu/CreateServer.CreateServer_C"
    local H_SELECT = "BndEvt__CreateServer_MultipleSelectBox_11_K2Node_ComponentBoundEvent_31_OnSelectionChanged__DelegateSignature"
    local H_SAVE = "BndEvt__CreateServer_Create_1_K2Node_ComponentBoundEvent_33_OnButtonClickedEvent__DelegateSignature"
    local H_UPDATE = "BndEvt__CreateServer_Create_2_K2Node_ComponentBoundEvent_34_OnButtonClickedEvent__DelegateSignature"
    local H_DELETE = "BndEvt__CreateServer_Create_4_K2Node_ComponentBoundEvent_35_OnButtonClickedEvent__DelegateSignature"
    local H_TEXT = "BndEvt__CreateServer_EditableText_K2Node_ComponentBoundEvent_32_OnEditableTextChangedEvent__DelegateSignature"
    local PREFIX = "DT6-"
    local P = { baseline = nil, file = nil, abort = false }
    local KPRESET = { PREFIX .. "K", "kill.meek=1" } -- story 14: the preset saved with Meek's Insta-kill box ticked
    local BOX_TAG = POP.TAG .. "p-kill" -- story 16: the popup's Insta-kill box
    local function str(v) if type(v) == "string" then return v end local ok, s = pcall(function() return v:ToString() end) return ok and s or nil end
    local function isOurs(name) return name:sub(1, #PREFIX) == PREFIX end
    local function screen()
        for _, w in ipairs(FindAllOf("CreateServer_C") or {}) do
            if notDefault(w) then
                local ok, v = pcall(function() return w:IsInViewport() end)
                if ok and v then return w end
            end
        end
        return nil
    end
    -- The game's preset names (selector items 2..n; item 1 is "None").
    local function names(cs)
        local r = {}
        local ok = pcall(function()
            local items = cs.MultipleSelectBox_11.Items
            for i = 2, math.min(items:GetArrayNum(), 300) do r[#r + 1] = str(items[i]) or "?" end
        end)
        return ok and r or nil
    end
    local function position(cs, name) for i, n in ipairs(names(cs) or {}) do if n == name then return i end end return nil end
    local function decode(s) return (s:gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end)) end
    -- The sidecar's entries: { index, name, values (the raw field) } in file order; nil when there is no file.
    local function readFile()
        local f = io.open(P.file, "rb")
        if not f then return nil end
        local text = f:read(256 * 1024) or ""
        f:close()
        local r = {}
        for line in text:gmatch("([^\n]*)\n") do
            local i, n, v = (line:gsub("\r$", "")):match("^(%d+)\t([^\t]*)\t([^\t]*)$")
            if i then r[#r + 1] = { index = tonumber(i), name = decode(n), values = v } end
        end
        return r
    end
    local function show(list)
        local t = {}
        for _, e in ipairs(list or {}) do t[#t + 1] = ("%d:%s:%s"):format(e.index, e.name, e.values == "" and "Default" or e.values) end
        return #t > 0 and table.concat(t, ",") or "-"
    end
    -- After a step: the baseline entries unchanged, and exactly the DT6-* entries in want (names in order, right after
    -- the baseline, all Default unless an entry of want is { name, values }); the game's own DT6 presets the same names.
    local function judge(label, want)
        local list = readFile()
        if not check(list ~= nil, "%s the sidecar exists (%s)", label, P.file) then return end
        local base, ours = {}, {}
        for _, e in ipairs(list) do if isOurs(e.name) then ours[#ours + 1] = e else base[#base + 1] = e end end
        check(show(base) == show(P.baseline), "%s baseline entries unchanged (%s)", label, show(base))
        local exp, wantNames = {}, {}
        for i, n in ipairs(want) do
            local nm, v = n, ""
            if type(n) == "table" then nm, v = n[1], n[2] end
            exp[i] = { index = #P.baseline + i - 1, name = nm, values = v }
            wantNames[i] = nm
        end
        check(show(ours) == show(exp), "%s DT6 entries %s (want %s)", label, show(ours), show(exp))
        local cs = screen()
        local game = cs and names(cs)
        if game then
            local g = {}
            for _, n in ipairs(game) do if isOurs(n) then g[#g + 1] = n end end
            check(table.concat(g, ",") == table.concat(wantNames, ","), "%s the game's DT6 presets [%s] (want [%s])", label, table.concat(g, ","), table.concat(wantNames, ","))
        end
    end
    -- Calls one of the screen's handlers; a handler that can't be driven is NOTSHOWN (and ends the scenario).
    local function drive(what, fn)
        local cs = screen()
        if not cs then P.abort = true S.notShown = S.notShown + 1 say("NOTSHOWN %s: no create-world screen in the viewport", what) return false end
        local ok, err = pcall(fn, cs)
        if not ok then P.abort = true S.notShown = S.notShown + 1 say("NOTSHOWN %s: %s", what, tostring(err)) return false end
        say("DRIVE %s", what)
        return true
    end
    -- Story 16: Meek's Insta-kill box is in CustomGameSettings' popup now: the popup opened by a Lua call of the Meek
    -- card's click (core.fn skips it and the mod opens the popup), its box "p-kill" clicked through the button's click
    -- function (core's checkbox).
    local function clickBox(what)
        return drive(what, function()
            local w = POP.get("p-kill")
            if not w then error("no popup Insta-kill box (" .. BOX_TAG .. ")") end
            w:Nucleus_OnClicked()
        end)
    end
    local pstep -- below (a step skipped once the scenario aborted)
    -- The popup for Meek (a Lua click on its card once the mod has taken the cards over), waited for.
    local function meekPopup(name)
        pstep(name .. ": cards taken over", function()
            return function() return POP.taken("meek") end, 10, name .. ": the cards taken over"
        end)
        pstep(name .. ": open Meek's popup", function()
            if not drive("open Meek's popup", function() POP.luaClick("meek") end) then return end
            return function() return POP.isOpen() and POP.get("p-kill") ~= nil end, 6, name .. ": Meek's popup open"
        end)
    end
    local function open(what)
        local p = pc()
        local cls = loadClass(CS_CLASS)
        local ok, err = pcall(function()
            if not cls then error("CreateServer_C not loaded") end
            local w = StaticFindObject("/Script/UMG.Default__WidgetBlueprintLibrary"):Create(p, cls, p)
            if not valid(w) then error("WidgetBlueprintLibrary:Create returned no widget") end
            w:AddToViewport(0)
        end)
        if not ok then P.abort = true S.notShown = S.notShown + 1 say("NOTSHOWN %s: %s", what, tostring(err)) return false end
        say("DRIVE %s", what)
        return true
    end
    local function selectAt(cs, i, option)
        cs.MultipleSelectBox_11:SetSelectedOption(i)
        cs[H_SELECT](cs, option, i)
    end
    local function selectName(what, name)
        return drive(what, function(cs)
            local i = position(cs, name)
            if not i then error("no preset " .. name) end
            selectAt(cs, i, name)
        end)
    end
    local function save(name)
        return drive("save " .. name, function(cs)
            local before = #(names(cs) or {})
            -- PresetName, as the name box's text-changed handler sets it; that handler (with an FText) if the write fails.
            local okN = pcall(function() cs.PresetName = name end)
            if not okN or str(cs.PresetName) ~= name then cs[H_TEXT](cs, FText(name)) say("NAME set through the text-changed handler") end
            cs[H_SAVE](cs)
            if #(names(cs) or {}) ~= before + 1 then error("the game's preset count didn't grow (PresetName " .. tostring(str(cs.PresetName)) .. ")") end
        end)
    end
    local function deleteName(name)
        if not selectName("select " .. name .. " for delete", name) then return false end
        return drive("delete " .. name, function(cs)
            cs[H_DELETE](cs)
            if position(cs, name) then error("the game still lists " .. name) end
        end)
    end
    pstep = function(name, fn) step(name, function() if P.abort then return end return fn() end) end

    step("menu", function() return function() return worldName():find("NewMainMenu", 1, true) ~= nil end, 240, "menu world" end)
    step("load the screen class", function()
        local cls = loadClass(CS_CLASS)
        check(cls ~= nil, "CLASS CreateServer_C loaded")
        local okD, d = pcall(function() return StaticFindObject("/Script/Engine.Default__BlueprintPathsLibrary"):ProjectSavedDir() end)
        d = okD and str(d) or nil
        if not check(type(d) == "string" and d ~= "", "SAVEDDIR %s", tostring(d)) then P.abort = true return end
        if not d:match("[/\\]$") then d = d .. "/" end
        P.file = d .. "SaveGames/" .. ME:gsub("Driver$", "") .. "_WorldPresets.txt"
        say("SIDECAR %s", P.file)
        -- CustomGameSettings registers its CreateServer_C hooks after the menu's LoadMap (retried every 3 s, 3 times).
        return after(12), 15
    end)
    -- Story 16: the popup is a core window, which opens only over the title-screen menu: Enter past the press-any-key
    -- screen first (as the screen scenario does).
    pstep("startup", function()
        local function menu()
            for _, w in ipairs(FindAllOf("MainMenu_C") or {}) do
                if notDefault(w) and POP.try(function() return w:IsInViewport() end) then return w end
            end
            return nil
        end
        if menu() then return end
        local done = request("key ENTER")
        local deadline, tries = os.clock() + 15, 1
        return function()
            if menu() then return true end
            if os.clock() > deadline and done() and tries < 4 then
                tries, deadline = tries + 1, os.clock() + 15
                say("STARTUP no menu yet; Enter again (%d)", tries)
                done = request("key ENTER")
            end
            return false
        end, 70, "menu after Enter"
    end)
    pstep("settle menu", function() return after(3), 6 end)
    pstep("1 open", function()
        if not open("open #1") then return end
        return after(2), 4
    end)
    pstep("1 delete leftovers", function()
        local n = 0
        while n < 20 do
            local cs = screen()
            local left
            for _, nm in ipairs(cs and names(cs) or {}) do if isOurs(nm) then left = nm break end end
            if not left then break end
            n = n + 1
            if not deleteName(left) then return end
        end
        say("CLEANUP deleted %d leftover %s preset(s)", n, PREFIX)
        return after(1), 3
    end)
    pstep("1 baseline", function()
        local list = readFile() or {}
        P.baseline = {}
        for _, e in ipairs(list) do if not isOurs(e.name) then P.baseline[#P.baseline + 1] = e end end
        local cs = screen()
        local game = cs and names(cs) or {}
        say("BASELINE presets=%d entries=%s", #game, show(P.baseline))
        check(#P.baseline == #game, "1 baseline: one sidecar entry per game preset (%d entries, %d presets)", #P.baseline, #game)
        if #game > 0 then judge("1 baseline:", {}) end
    end)
    pstep("2 save A", function() if save(PREFIX .. "A") then judge("2 save A:", { PREFIX .. "A" }) end return after(1), 3 end)
    pstep("2 save B", function() if save(PREFIX .. "B") then judge("2 save B:", { PREFIX .. "A", PREFIX .. "B" }) end return after(1), 3 end)
    -- Story 14: K saved with Meek's box ticked, then the box unticked again (the later steps stay Default).
    -- Story 17 (DW-120): the box's own ticked state after each click, select and reopen.
    local function boxRead(name, when, want)
        pstep(name, function() killBoxCheck(POP.get("p-kill"), when, want) end)
    end
    meekPopup("2")
    pstep("2 tick Meek's box", function() clickBox("tick Meek's Insta-kill box") return after(1), 3 end)
    boxRead("2 box after tick", "click", true)
    pstep("2 save K", function() if save(KPRESET[1]) then judge("2 save K:", { PREFIX .. "A", PREFIX .. "B", KPRESET }) end return after(1), 3 end)
    pstep("2 untick Meek's box", function() clickBox("untick Meek's Insta-kill box") return after(1), 3 end)
    boxRead("2 box after untick", "click", false)
    pstep("3 select A", function()
        if selectName("select " .. PREFIX .. "A", PREFIX .. "A") then judge("3 select A:", { PREFIX .. "A", PREFIX .. "B", KPRESET }) end
        return after(1), 3
    end)
    boxRead("3 box after select A", "select", false)
    pstep("4 update A", function()
        if drive("update " .. PREFIX .. "A", function(cs) cs[H_UPDATE](cs) end) then judge("4 update A:", { PREFIX .. "A", PREFIX .. "B", KPRESET }) end
        return after(1), 3
    end)
    pstep("4 select None", function()
        if drive("select None", function(cs) selectAt(cs, 0, "None") end) then judge("4 select None:", { PREFIX .. "A", PREFIX .. "B", KPRESET }) end
        return after(1), 3
    end)
    pstep("4 delete A", function() if deleteName(PREFIX .. "A") then judge("4 delete A:", { PREFIX .. "B", KPRESET }) end return after(1), 3 end)
    pstep("5 remove the screen", function()
        drive("remove the screen", function(cs) cs:RemoveFromParent() end)
        return function() return screen() == nil end, 5, "the screen removed"
    end)
    pstep("5 stale line", function()
        local f = io.open(P.file, "ab")
        if not check(f ~= nil, "5 the sidecar opened for append") then P.abort = true return end
        f:write("99\t" .. PREFIX .. "gone\tcold=50\n")
        f:close()
        say("STALE appended 99 %sgone cold=50 (test only)", PREFIX)
        return after(1), 3
    end)
    pstep("5 reopen", function()
        if not open("open #2") then return end
        return after(2), 4
    end)
    pstep("5 after reopen", function() judge("5 reopen:", { PREFIX .. "B", KPRESET }) end)
    meekPopup("5") -- the screen's removal closed the popup (core: reason parent)
    boxRead("5 box after reopen", "reopen", false)
    -- Story 14: K read back after the reopen (CustomGameSettings' PRESETS select line carries kill.meek=1: check.ps1).
    pstep("5 select K", function()
        if selectName("select " .. KPRESET[1], KPRESET[1]) then judge("5 select K:", { PREFIX .. "B", KPRESET }) end
        return after(1), 3
    end)
    boxRead("5 box after select K", "select", true)
    pstep("6 delete B", function() if deleteName(PREFIX .. "B") then judge("6 delete B:", { KPRESET }) end return after(1), 3 end)
    pstep("6 delete K", function() if deleteName(KPRESET[1]) then judge("6 delete K:", {}) end return after(1), 3 end)
    step("6 close", function()
        local cs = screen()
        if cs then pcall(function() cs:RemoveFromParent() end) say("CLOSE the screen removed") end
        return after(1), 3
    end)
end

-- ---------------------------------------------------------------- story 7: the rows on the screen (menu only, VM)
-- Real input through run.ps1 -Target vm (tools/vm/vm-sp.ps1: click, drag, type, key, shot). Ten opens by real clicks on
-- START GAME and Back: the 21 rows in VerticalBox_202 in the wanted order against the game's own order (read in a
-- Construct hook, before core attaches anything): the knob rows at children 2-8 right after Overlay_28 (story 12's
-- Tokens per Classified 4th, right after Reinforcement Tokens; its Default box
-- empty with the hint 0, SCNEWROWS), the per-enemy
-- rows right after Overlay_738, the game rows in their stock order, one widget per row; then CONFIGURE and real clicks
-- on the Difficulty picker's next and previous arrows (the value changes and comes back), CONFIRM and Back. An eleventh
-- open: CONFIGURE, a screenshot, a drag on Enemy Damage, 57 / 999 / empty typed into its box, a custom Cold, 2.3 typed
-- into Frostbite (2.5), Nightmare through the Difficulty picker's own handler (Default hints follow, Cold keeps its
-- value), a real click on that picker's prev arrow and on the Classified Minimum picker's next arrow (the tokens row
-- follows), then a preset: Cold cleared, Enemy Damage 17 saved as DT7-A on Hard, 40 typed, None (rows unchanged), the
-- screen put on Easy, DT7-A (17 again, Default rows follow DT7-A's Hard), DT7-A deleted; CONFIRM, Back and one more
-- open that starts Default on Normal. CustomGameSettings' own ROWS lines are judged by check.ps1. Never clicks Create.
if SC.special == "screen" or SC.special == "tabspike" or SC.special == "cardgc" or SC.special == "keys" or SC.special == "hints" or SC.special == "tree" or SC.special == "signal-a" or SC.special == "signal-b" then
    -- signal-b keeps the match steps (from "match world" on: the grab cases, cold and the computer's text) as its tail.
    local tail = {}
    if SC.special == "signal-b" then for i = MATCH_WORLD_IDX, #steps do tail[#tail + 1] = steps[i] end end
    steps = {}
    local CS_CLASS = "/Game/Graphics/MainMenu/CreateServer.CreateServer_C"
    local CS_SHORT, MENU_SHORT, START = "CreateServer_C", "MainMenu_C", "UI_Button_Master"
    local VB, CORE_NAME, OPENS, PREFIX = "VerticalBox_202", "Nucleus", 10, "DT7-"
    local ROW_SHORT, SLIDER_SHORT = "WBP_" .. CORE_NAME .. "Row_C", "WBP_" .. CORE_NAME .. "Slider_C"
    local TAG = CORE_NAME:lower() .. ":" .. ME:gsub("Driver$", "") .. ":"
    local ACTOR_CDO = "/Game/Mods/" .. CORE_NAME .. "/ModActor.Default__ModActor_C"
    local H_SELECT = "BndEvt__CreateServer_MultipleSelectBox_11_K2Node_ComponentBoundEvent_31_OnSelectionChanged__DelegateSignature"
    local H_SAVE = "BndEvt__CreateServer_Create_1_K2Node_ComponentBoundEvent_33_OnButtonClickedEvent__DelegateSignature"
    local H_DELETE = "BndEvt__CreateServer_Create_4_K2Node_ComponentBoundEvent_35_OnButtonClickedEvent__DelegateSignature"
    local H_TEXT = "BndEvt__CreateServer_EditableText_K2Node_ComponentBoundEvent_32_OnEditableTextChangedEvent__DelegateSignature"
    local H_DIFF = "BndEvt__CreateServer_MultipleSelectBox_6_K2Node_ComponentBoundEvent_5_OnSelectionChanged__DelegateSignature"
    local H_BACK = "BndEvt__CreateServer_Back_K2Node_ComponentBoundEvent_2_OnButtonClickedEvent__DelegateSignature"
    local KNOBS = { "enemyDamage", "spread", "revives", "classifiedTokens", "cold", "frostbite" }
    -- Story 16: the per-enemy rows moved into the popup. Story 22: the four enemies are tiles in ENEMYSLOTBOX (no row).
    local NROWS = #KNOBS -- the knob rows (6)
    local OTHER = { "leech", "infectedDog", "infectedPlayer", "monster" }
    local Z = { snap = nil, snaps = 0, snapOurs = nil, paths = {}, abort = false, allOk = true, opened = 0 }
    -- UI design system story 40: whether this scenario runs a part of the flow (SC.parts; none: every part, as `screen`).
    -- A part that needs what another part leaves (DT7-A with Meek's Insta-kill and Mimic off, Z.init, Z.row2, Z.g1 and
    -- Z.g3, the tab it starts on) sets it up itself when that part isn't in the run, and never judges it.
    function Z.has(p)
        if not SC.parts then return true end
        for _, q in ipairs(SC.parts) do if q == p then return true end end
        return false
    end
    -- Story 21: the tabs' helpers (filled below; a table, so the block adds one local).
    local TB = {}
    local function try(f) local ok, r = pcall(f) if ok then return r end return nil end
    local function prop(o, k) local r = try(function() return o[k] end) return valid(r) and r or nil end
    local function str(x) if type(x) == "string" then return x end return try(function() return x:ToString() end) end
    local function liveOf(short)
        for _, w in ipairs(FindAllOf(short) or {}) do
            if notDefault(w) and try(function() return w:IsInViewport() end) then return w end
        end
        return nil
    end
    local function screen() return liveOf(CS_SHORT) end
    local function nchild(w) return try(function() return w:GetChildrenCount() end) or 0 end
    local function child(w, i) local c = try(function() return w:GetChildAt(i) end) return valid(c) and c or nil end
    local function findIn(root, name)
        local stack, seen = { root }, 0
        while #stack > 0 and seen < 4096 do
            local w = table.remove(stack)
            seen = seen + 1
            if nameOf(w) == name then return w end
            for i = nchild(w) - 1, 0, -1 do local c = child(w, i) if c then stack[#stack + 1] = c end end
        end
        return nil
    end
    local function rootOf(s) local t = prop(s, "WidgetTree") return t and prop(t, "RootWidget") or nil end
    local function vbOf(s) s = s or screen() local r = s and rootOf(s) return r and findIn(r, VB) or nil end
    local function tagOf(w) return try(function() return w.CoreTag:ToString() end) end
    -- The box's children: { name (a game row's widget name, or our row's id), ours, w }.
    local function listOf(vb)
        local l = {}
        for i = 0, nchild(vb) - 1 do
            local c = child(vb, i)
            local t = c and tagOf(c) -- story 21: any core widget by its tag (the tab bar is "tabs")
            local id = type(t) == "string" and t:sub(1, #TAG) == TAG and t:sub(#TAG + 1) or nil
            l[#l + 1] = { name = id or (c and nameOf(c) or "?"), ours = id ~= nil, w = c }
        end
        return l
    end
    local function names(l) local t = {} for _, e in ipairs(l) do t[#t + 1] = e.name end return table.concat(t, ",") end
    -- A row of ours: in the box itself (a core without worldTabs), else in its game tab's group.
    local function rowW(key)
        local vb = vbOf()
        for _, e in ipairs(vb and listOf(vb) or {}) do if e.name == "r-" .. key then return e.w end end
        -- Game update V8.3.3 story 31: core's worldTabs puts each row into its game tab's group (the bar's Groups[i])
        for _, g in pairs(TB.groups()) do
            for _, e in ipairs(listOf(g)) do if e.name == "r-" .. key then return e.w end end
        end
        return nil
    end
    -- Our slider widget inside a row (tagged s-<key>), searched in the row's own widget tree. Story 16: a per-enemy
    -- key ("dmg.<enemy>") is the popup's slider (the popup must be open for that enemy).
    local function sliderW(key)
        if key:match("^dmg%.") then return POP.get("p-dmg") end
        local r = rowW(key)
        if not r then return nil end
        -- The row is a UserWidget: its tree starts at its own HBox (a UserWidget has no GetChildAt).
        local stack, seen = { prop(r, "HBox") }, 0
        while #stack > 0 and seen < 256 do
            local w = table.remove(stack)
            seen = seen + 1
            if classOf(w) == SLIDER_SHORT and tagOf(w) == TAG .. "s-" .. key then return w end
            for i = nchild(w) - 1, 0, -1 do local c = child(w, i) if c then stack[#stack + 1] = c end end
        end
        return nil
    end
    -- Story 22: an enemy tile (a core button tagged b-<enemy>) in ENEMYSLOTBOX (in core's grid, inside a frame).
    local function otherW(key)
        local r = TB.esb and TB.esb()
        if not r then return nil end
        local want = TAG .. "b-" .. key
        local stack, seen = { r }, 0
        while #stack > 0 and seen < 256 do
            local w = table.remove(stack)
            seen = seen + 1
            if tagOf(w) == want then return w end
            for i = nchild(w) - 1, 0, -1 do local c = child(w, i) if c then stack[#stack + 1] = c end end
        end
        return nil
    end
    -- A slider's bar value, box text and hint text.
    local function sstate(key)
        local w = sliderW(key)
        if not w then return nil, "?", "?" end
        local bar, box = prop(w, "Bar"), prop(w, "Box")
        return bar and try(function() return bar:GetValue() end), box and str(try(function() return box:GetText() end)) or "?",
            box and str(try(function() return box:GetHintText() end)) or "?"
    end
    -- A widget's rectangle in desktop pixels, from core's ModActor helpers (as core's own scenarios do).
    local function absR(w)
        local cdo = StaticFindObject(ACTOR_CDO)
        if not (valid(cdo) and valid(w)) then return nil end
        local ok, r = pcall(function()
            local a, b = cdo[CORE_NAME .. "_AbsTopLeft"](cdo, w), cdo[CORE_NAME .. "_AbsBottomRight"](cdo, w)
            return { l = a.X, t = a.Y, r = b.X, b = b.Y }
        end)
        return ok and r or nil
    end
    local function pointOf(w, fx, fy)
        local r = w and absR(w)
        if not (r and r.r > r.l and r.b > r.t) then return nil end
        return math.floor(r.l + (r.r - r.l) * fx + 0.5), math.floor(r.t + (r.b - r.t) * fy + 0.5)
    end
    local function sstep(name, fn) step(name, function() if Z.abort then return end return fn() end) end
    local function req(label, cmdOf, settle)
        sstep("sc: " .. label, function()
            local cmd = cmdOf()
            if not check(cmd ~= nil, "SCPOINT %s has a point on screen", label) then Z.abort = true return end
            say("SCREQ %s: %s", label, cmd)
            return request(cmd), 40, label
        end)
        sstep("sc: settle " .. label, function() return after(settle or 1.2), (settle or 1.2) + 3 end)
    end
    local function click(label, finder, fx, fy)
        req(label, function() local x, y = pointOf(finder(), fx or 0.5, fy or 0.5) if x then return string.format("click %d %d", x, y) end end)
    end
    -- A click on the box (it selects its text), then the text (or Backspace to empty it), then Enter.
    local function typeInto(label, key, text)
        -- story 32: a row of ours sits under its tab's game rows, mostly below the scroll box's fold (the popup's need no scroll)
        if not key:match("^dmg%.") then TB.inView(label, function() return rowW(key) end) end
        click(label .. " focus", function() return prop(sliderW(key), "Box") end, 0.85, 0.5)
        if text == "" then req(label .. " back", function() return "key BACK" end, 0.8)
        else req(label .. " type", function() return "type " .. text end, 0.8) end
        req(label .. " enter", function() return "key ENTER" end)
    end
    local function shot(label) sstep("sc: shot " .. label, function() return request("shot " .. label), 30, "screenshot " .. label end) end
    -- UI design system story 3 (Nucleus 0.41.0): a UI audit request for Custom Game Settings' elements on the open
    -- create-world screen (core.ui reads the shared variable on the screen's tick and logs AUDIT <label> ... lines with
    -- Custom Game Settings' tag). Report only: check.ps1 doesn't judge them (story 5 makes the audit pass).
    local auditSeq = 0
    local function auditReq(label)
        sstep("sc: audit " .. label, function()
            auditSeq = auditSeq + 1
            local v = string.format("%d %s %s", auditSeq, label, "CustomGameSettings")
            say("AUDITREQ %s", v)
            ModRef:SetSharedVariable("nucleus.ui.audit", v)
            return after(1.5), 6, "audit " .. label
        end)
    end
    local function fmtv(x) return x == nil and "nil" or string.format("%g", x) end
    local function near(a, b) return a ~= nil and b ~= nil and math.abs(a - b) < 0.01 end
    -- The game's preset names (selector items 2..n; item 1 is "None").
    local function presetNames(cs)
        local r = {}
        pcall(function()
            local items = cs.MultipleSelectBox_11.Items
            for i = 2, math.min(items:GetArrayNum(), 300) do r[#r + 1] = str(items[i]) or "?" end
        end)
        return r
    end
    local function selectAt(cs, i, option) cs.MultipleSelectBox_11:SetSelectedOption(i) cs[H_SELECT](cs, option, i) end
    local function drive(what, fn)
        local cs = screen()
        if not cs then Z.abort = true S.notShown = S.notShown + 1 say("NOTSHOWN %s: no create-world screen in the viewport", what) return false end
        local ok, err = pcall(fn, cs)
        if not ok then Z.abort = true S.notShown = S.notShown + 1 say("NOTSHOWN %s: %s", what, tostring(err)) return false end
        say("DRIVE %s", what)
        return true
    end
    local function deletePreset(cs, name)
        local pos
        for i, n in ipairs(presetNames(cs)) do if n == name then pos = i break end end
        if not pos then return false end
        selectAt(cs, pos, name)
        cs[H_DELETE](cs)
        return true
    end
    -- The wanted order: the game's own rows (Z.snap) with the knob rows after Overlay_28 and the per-enemy rows after
    -- Overlay_738.
    local function wanted()
        local t = {}
        for _, n in ipairs(Z.snap or {}) do
            t[#t + 1] = n
            if n == "Overlay_28" then for _, k in ipairs(KNOBS) do t[#t + 1] = "r-" .. k end end
        end
        return table.concat(t, ",")
    end
    -- Story 31: the rows of ours are in the game tabs' groups (TB.homes), not in VerticalBox_202 itself.
    local function ours(vb) local k = 0 for _ in pairs((TB.homes())) do k = k + 1 end return k end

    -- ---------------------------------------------------------------- the game's World Settings tabs (V8.3.3)
    -- Game update V8.3.3 story 32 (was story 21's own bar of core's game.tabs with its four tabs and the stash of the rows not shown):
    -- the game's bar (UNNWorldSettingsBar "NNWorldSettingsTabs", outside ScrollBox_54) with the tabs Expedition, Crew,
    -- Enemies and Supplies (core's worldTabs ids; the buttons NNWorldTab0..3), whose Groups[1..4] are the VerticalBoxes in
    -- VerticalBox_202 shown one at a time (new names at every open). Each row of ours sits in its tab's group after the game's rows
    -- (core's place.tab, story 31): TB.OURS. Nothing of the game's moves, so a tab is known by its drawn group.
    TB.TABS = { "expedition", "crew", "enemies", "supplies" }
    TB.IDX = {}
    for i, t in ipairs(TB.TABS) do TB.IDX[t] = i end
    TB.OURS = { expedition = "r-cold,r-frostbite", crew = "r-revives,r-classifiedTokens", enemies = "r-enemyDamage,r-spread", supplies = "" }
    -- The game's own children of the four groups (28 rows, the Forms heading and grid; Overlay_738, the old card row, collapsed by
    -- the game), sorted: measured on V8.3.3 (story 31's SCSTOCK, dumps/v8.3.3-build27145386/custom-game-settings/screen-opens.vm.log).
    TB.GAME_ROWS = { "NNWorldVirusForms", "NNWorldVirusGrid", "Overlay", "Overlay_11", "Overlay_12", "Overlay_13", "Overlay_14", "Overlay_15",
        "Overlay_16", "Overlay_17", "Overlay_18", "Overlay_19", "Overlay_20", "Overlay_21", "Overlay_22", "Overlay_23", "Overlay_24", "Overlay_25",
        "Overlay_27", "Overlay_28", "Overlay_29", "Overlay_30", "Overlay_31", "Overlay_32", "Overlay_33", "Overlay_34", "Overlay_35", "Overlay_36",
        "Overlay_738", "Overlay_9" }
    table.sort(TB.GAME_ROWS)
    -- The game's bar on the live screen, or nil. Its four groups (index -> widget; new widgets at every open) and where each of our
    -- rows is: key -> group index, and group index -> our row ids in the group's order (game update V8.3.3 story 31).
    function TB.bar() local s = screen() local root = s and rootOf(s) return root and findIn(root, "NNWorldSettingsTabs") or nil end
    function TB.groups()
        local out = {}
        -- the bar of the live screen only: a bar of an earlier open can outlive its screen until the next collection, and its
        -- groups hold that open's rows (SCNEW and SCPICK read a stale row from it)
        local bar = TB.bar()
        if bar then
            for gi = 1, 4 do
                local g = try(function() return bar.Groups[gi] end)
                if valid(g) then out[gi] = g end
            end
        end
        return out
    end
    function TB.homes()
        local homes, per = {}, { {}, {}, {}, {} }
        for gi, g in pairs(TB.groups()) do
            for _, e in ipairs(listOf(g)) do
                if e.ours and e.name:sub(1, 2) == "r-" then homes[e.name:sub(3)] = gi per[gi][#per[gi] + 1] = e.name end
            end
        end
        return homes, per
    end
    -- Whether widget w is drawn (not Collapsed or Hidden).
    function TB.drawn(w) local v = w and try(function() return w:GetVisibility() end) return v ~= nil and v ~= 1 and v ~= 2 end
    -- The tab shown (the drawn group's id), or nil.
    function TB.cur()
        local g = TB.groups()
        for i = 1, 4 do if g[i] and TB.drawn(g[i]) then return TB.TABS[i] end end
        return nil
    end
    function TB.group(tab) local i = tab and TB.IDX[tab] return i and TB.groups()[i] or nil end
    -- A tab's group's children (game rows by widget name, ours by id) as one string (default: the tab shown).
    function TB.rows(tab) local g = TB.group(tab or TB.cur()) return g and names(listOf(g)) or "" end
    -- Our row ids in a tab's group, in order (default: the tab shown).
    function TB.ours(tab)
        local g = TB.group(tab or TB.cur())
        local t = {}
        for _, e in ipairs(g and listOf(g) or {}) do if e.ours then t[#t + 1] = e.name end end
        return table.concat(t, ",")
    end
    -- One tab's button in the game's bar (NNWorldTab0..3, a UNNWorldSettingsTab button).
    function TB.tabW(id)
        local i = id and TB.IDX[id]
        local s = screen()
        local root = s and rootOf(s)
        return i and root and findIn(root, "NNWorldTab" .. (i - 1)) or nil
    end
    -- A tab's label widget: its button's first TextBlock (the game's own label; core's marker leaves its text alone).
    function TB.labelW(id)
        local queue, seen = { TB.tabW(id) }, 0
        while #queue > 0 and seen < 64 do
            local w = table.remove(queue, 1)
            seen = seen + 1
            if classOf(w) == "TextBlock" then return w end
            for i = 0, nchild(w) - 1 do local c = child(w, i) if c then queue[#queue + 1] = c end end
        end
        return nil
    end
    function TB.label(id)
        local w = TB.labelW(id)
        return w and str(try(function() return w:GetText() end)) or nil
    end
    -- A tab's marker (release 15 polish story 4, core's worldTabs.setMarker): "\u{2022}" while core's dot image (NNTabDot_<id>_<n>)
    -- sits in the Overlay above the tab's label, "" when none does, "?" without a label (what SkelTest's tabDot reads).
    function TB.badge(id)
        local l = TB.labelW(id)
        if not l then return "?" end
        local ov = l
        for _ = 1, 6 do
            ov = ov and try(function() return ov:GetParent() end)
            if not ov or classOf(ov) == "Overlay" then break end
        end
        for i = 0, (ov and nchild(ov) or 0) - 1 do
            local c = child(ov, i)
            local nm = c and nameOf(c)
            if type(nm) == "string" and nm:find("^NNTabDot_" .. id .. "_") then return "\u{2022}" end
        end
        return ""
    end
    -- A step that scrolls ScrollBox_54 so finder()'s widget is in view (the scroll box is 217 px tall at 720p: most rows of a tab
    -- sit below its fold).
    function TB.inView(label, finder)
        sstep("sc: in view " .. label, function()
            local s = screen()
            local sb = s and rootOf(s) and findIn(rootOf(s), "ScrollBox_54")
            local w = finder()
            if sb and w then pcall(function() sb:ScrollWidgetIntoView(w, false, 2, 0) end) end
            return after(0.8), 3
        end)
    end
    function TB.top(label)
        sstep("sc: top " .. label, function()
            local s = screen()
            local sb = s and rootOf(s) and findIn(rootOf(s), "ScrollBox_54")
            if sb then pcall(function() sb:ScrollToStart() end) end
            return after(0.6), 3
        end)
    end
    function TB.scroll()
        local s = screen()
        local sb = s and rootOf(s) and findIn(rootOf(s), "ScrollBox_54")
        return sb and try(function() return sb:GetScrollOffset() end)
    end
    -- The shown tab's rows' height against ScrollBox_54's (desktop pixels): one TABFIT line per tab (story 21's S3, measured;
    -- story 32: the drawn children of the shown group, the game's rows and ours).
    function TB.fit(tab)
        local s = screen()
        local sb = s and rootOf(s) and findIn(rootOf(s), "ScrollBox_54")
        local rb = sb and absR(sb)
        local g = TB.group(TB.cur())
        -- story 22: the rows' span from the first one's top to the last one's bottom (the slots' paddings included),
        -- and every row inside the scroll box's own rectangle (the scroll at its top), not only the sum of the heights
        local sum, top, bottom = 0, nil, nil
        for _, e in ipairs(g and listOf(g) or {}) do
            local r = TB.drawn(e.w) and absR(e.w)
            if r and r.b > r.t then
                sum = sum + (r.b - r.t)
                top = top and math.min(top, r.t) or r.t
                bottom = bottom and math.max(bottom, r.b) or r.b
            end
        end
        local box = rb and (rb.b - rb.t) or 0
        local span = (top and bottom) and (bottom - top) or 0
        local inside = rb ~= nil and top ~= nil and top >= rb.t - 1 and bottom <= rb.b + 1
        -- UI design system story 5 (CW note 4): the body's visible bottom (the scroll box clips its rows) stays above the
        -- SAVE WORLD PRESET row (Create_1's HorizontalBox), and rows taller than the body scroll instead
        local save = s and rootOf(s) and findIn(rootOf(s), "Create_1")
        local srow = save and try(function() return save:GetParent() end)
        local sr = srow and absR(srow)
        -- story 32: since V8.3.3 the preset area (with SAVE WORLD PRESET) sits above the game's tab bar (NNWorldPresetArea), so the
        -- body is clear of it when it ends above the row or starts below it
        local clear = rb ~= nil and sr ~= nil and sr.b > sr.t and (rb.b <= sr.t + 1 or rb.t >= sr.b - 1)
        local endOff = sb and try(function() return sb:GetScrollOffsetOfEnd() end) or 0
        local scrolls = (tonumber(endOff) or 0) > 0.5 -- the list can scroll: its rows (and paddings) are taller than it
        local fits = span > 0 and clear and (inside or scrolls)
        say("TABSPAN %s sum=%.0f span=%.0f top=%.0f bottom=%.0f box=%.0f..%.0f save=%.0f end=%s", tab, sum, span, top or -1, bottom or -1, rb and rb.t or -1, rb and rb.b or -1, sr and sr.t or -1, tostring(endOff))
        say("TABFIT %s rows=%.0f box=%.0f fits=%s clear=%s scrolls=%s", tab, span, box, tostring(fits), tostring(clear), tostring(scrolls))
        return fits
    end
    -- Story 22: the grid core makes in ENEMYSLOTBOX (its VerticalBox <Core>Grid_<mod>_<n>): its rows as lists of { key (a card's
    -- enemy key, a tile's "b-<enemy>"), w (the card or the tile), frame (a tile's SizeBox) }, or nil and why. Game update V8.3.3
    -- story 32: the game moves the card roster, core's grid with it, into its own Forms grid (NNWorldVirusGrid's WrapBox) at the
    -- first show of Enemies (docs/game-ui-components.md), so the grid is found by its name wherever it sits.
    function TB.esb()
        local s = screen()
        local root = s and rootOf(s)
        if not root then return nil end
        local want = "^" .. CORE_NAME .. "Grid_"
        local stack, seen = { root }, 0
        while #stack > 0 and seen < 4096 do
            local w = table.remove(stack)
            seen = seen + 1
            if nameOf(w):find(want) and classOf(w) == "VerticalBox" then return w end
            for i = nchild(w) - 1, 0, -1 do local c = child(w, i) if c then stack[#stack + 1] = c end end
        end
        return nil
    end
    function TB.cardKey(w)
        local a = try(function() return w:GetAddress() end)
        for _, k in ipairs(POP.CARDS) do
            local c = POP.card(k)
            if c and try(function() return c:GetAddress() end) == a then return k end
        end
        return nil
    end
    function TB.grid()
        local g = TB.esb()
        if not g then return nil, "no grid of core's on the screen" end
        local parent = try(function() return g:GetParent() end)
        local n = parent and nchild(parent) or 0 -- the grid alone in its container (ENEMYSLOTBOX, or the game's SizeBox in its Forms grid)
        local rows = {}
        for i = 0, nchild(g) - 1 do
            local hb = child(g, i)
            local row = {}
            for j = 0, (hb and nchild(hb) or 0) - 1 do
                local c = child(hb, j)
                local it = {}
                -- story 23: each item sits in core's marker overlay (NucleusGridMark_*), its dot box the second child
                if c and classOf(c) == "Overlay" and nameOf(c):find("^" .. CORE_NAME .. "GridMark_") then
                    it.mark, it.dot = c, child(c, 1)
                    c = child(c, 0)
                end
                it.w = c
                if c and classOf(c) == "SizeBox" then
                    local t = child(c, 0)
                    -- UI design system story 5: a framed tile sits in core's card Border (NucleusGridCard_*) in the SizeBox
                    if t and classOf(t) == "Border" and nameOf(t):find("^" .. CORE_NAME .. "GridCard_") then it.card = t t = child(t, 0) end
                    local tag = t and tagOf(t)
                    it.w, it.frame = t, c
                    it.key = type(tag) == "string" and tag:sub(1, #TAG) == TAG and tag:sub(#TAG + 1) or "?"
                else
                    it.key = c and TB.cardKey(c) or "?"
                end
                row[#row + 1] = it
            end
            rows[#rows + 1] = row
        end
        return rows, nil, n, g
    end
    function TB.gridStr(rows)
        local t = {}
        for _, row in ipairs(rows or {}) do
            local r = {}
            for _, it in ipairs(row) do r[#r + 1] = it.key end
            t[#t + 1] = table.concat(r, ",")
        end
        return table.concat(t, " | ")
    end
    -- The wanted grid: the cards in the game's order (EnemySlotButtons, then the Bat), then the four tiles.
    function TB.gridWant()
        local cs = screen()
        local t = {}
        local arr = cs and try(function() return cs.EnemySlotButtons end)
        local n = arr and try(function() return arr:GetArrayNum() end) or 0
        for i = 1, math.min(n, 32) do
            local c = try(function() return arr[i] end)
            local ty = c and try(function() return c.EnemyType end)
            for k, v in pairs(POP.TYPE) do if v == ty then t[#t + 1] = k end end
        end
        t[#t + 1] = "bat"
        for _, k in ipairs(OTHER) do t[#t + 1] = "b-" .. k end
        return t
    end
    -- Whether the grid is 2 rows of 7 in the wanted order with nothing else in ENEMYSLOTBOX; the layout and why.
    function TB.gridOk()
        local rows, why, n, g = TB.grid()
        if not rows then return false, why end
        local want = TB.gridWant()
        local w1, w2 = {}, {}
        for i, k in ipairs(want) do if i <= 7 then w1[#w1 + 1] = k else w2[#w2 + 1] = k end end
        local wantS = table.concat(w1, ",") .. " | " .. table.concat(w2, ",")
        local got = TB.gridStr(rows)
        local okG = n == 1 and #rows == 2 and #rows[1] == 7 and #rows[2] == 7 and got == wantS and #want == 14
        return okG, got .. (okG and "" or (" (want " .. wantS .. ", children in the grid's container " .. tostring(n) .. ")")), g
    end
    -- The grid's identity and layout (a reopen or a tab move must keep both).
    function TB.gridSig()
        local rows, why, _, g = TB.grid()
        if not rows then return "none: " .. tostring(why) end
        return tostring(try(function() return g:GetAddress() end)) .. " " .. TB.gridStr(rows)
    end
    -- The grid item with keyboard focus (its row and column), or nil.
    function TB.focusAt()
        local rows = TB.grid()
        for r, row in ipairs(rows or {}) do
            for c, it in ipairs(row) do
                local w = it.w
                if w and (try(function() return w:HasFocusedDescendants() end) == true or try(function() return w:HasKeyboardFocus() end) == true) then return r, c end
            end
        end
        return nil
    end
    function TB.at(r, c) return r and (tostring(r) .. "," .. tostring(c)) or "none" end
    -- The shown group's child (a game row's name, our row's id) holding keyboard focus, "tabs" for the game's bar, or nil.
    function TB.focusRow()
        local g = TB.group(TB.cur())
        for _, e in ipairs(g and listOf(g) or {}) do
            local w = e.w
            if w and (try(function() return w:HasFocusedDescendants() end) == true or try(function() return w:HasKeyboardFocus() end) == true) then return e.name end
        end
        local bar = TB.bar() -- the game's bar, outside the scroll box
        if bar and (try(function() return bar:HasFocusedDescendants() end) == true or try(function() return bar:HasKeyboardFocus() end) == true) then return "tabs" end
        return nil
    end
    -- Where keyboard focus is: a grid position ("r,c"), else "none(<the deepest focused widget of the screen>)" or
    -- "none(off screen)" (focus in a core window, the viewport or nowhere).
    function TB.focusWhere()
        local r, c = TB.focusAt()
        if r then return TB.at(r, c) end
        local s = screen()
        local root = s and rootOf(s)
        if not root then return "none(no screen)" end
        local function has(w) return try(function() return w:HasKeyboardFocus() end) == true or try(function() return w:HasFocusedDescendants() end) == true end
        if not has(root) then return "none(off screen)" end
        local best, bestD, stack, seen = root, 0, { { root, 0 } }, 0
        while #stack > 0 and seen < 4096 do
            local e = table.remove(stack)
            seen = seen + 1
            local w, d = e[1], e[2]
            if d > bestD then best, bestD = w, d end
            for i = 0, nchild(w) - 1 do
                local ch = child(w, i)
                if ch and has(ch) then stack[#stack + 1] = { ch, d + 1 } end
            end
        end
        local t = tagOf(best)
        return ("none(%s %s%s)"):format(nameOf(best), classOf(best), t and (" tag=" .. t) or "")
    end

    -- The hint bar: the last child of VerticalBox_1 tagged "hints", and its hints' tags.
    function TB.hints()
        local s = screen()
        local vb1 = s and rootOf(s) and findIn(rootOf(s), "VerticalBox_1")
        local n = vb1 and nchild(vb1) or 0
        local last = n > 0 and child(vb1, n - 1) or nil
        if not (last and tagOf(last) == TAG .. "hints") then return nil end
        local hb = prop(last, "HBox")
        local t = {}
        for i = 0, (hb and nchild(hb) or 0) - 1 do local c = child(hb, i) local g = c and tagOf(c) if g then t[#t + 1] = g:sub(#TAG + 1) end end
        return t
    end
    -- One hint of the bar (tag #hint:hints:<suffix>, e.g. "back").
    function TB.hintW(suffix)
        local s = screen()
        local vb1 = s and rootOf(s) and findIn(rootOf(s), "VerticalBox_1")
        local n = vb1 and nchild(vb1) or 0
        local last = n > 0 and child(vb1, n - 1) or nil
        local hb = last and tagOf(last) == TAG .. "hints" and prop(last, "HBox")
        for i = 0, (hb and nchild(hb) or 0) - 1 do
            local c = child(hb, i)
            if c and tagOf(c) == TAG .. "#hint:hints:" .. suffix then return c end
        end
        return nil
    end
    local function tabClick(label, id) click("tab " .. id .. " (" .. label .. ")", function() return TB.tabW(id) end) end
    local function tabKey(label, k) req("tab key " .. k .. " (" .. label .. ")", function() return "key " .. k end, 0.8) end
    -- Waits for tab (a key or click just asked for it: one of TB.TABS), then checks it is shown with its group's rows of ours.
    local function tabIs(label, tab, fn)
        sstep("tab: " .. label, function()
            local t0 = os.clock()
            return function()
                if TB.cur() == tab or os.clock() - t0 > 3 then
                    local cur, got = TB.cur(), TB.ours(tab)
                    local okT = cur == tab and got == TB.OURS[tab]
                    if not okT then say("TABROWS %s: shown %s, ours on %s [%s] (want [%s])", label, tostring(cur), tab, got, tostring(TB.OURS[tab])) end
                    if fn then local ok, err = pcall(fn, okT) if not ok then check(false, "TABSTEP %s threw: %s", label, tostring(err)) end end
                    return true
                end
                return false
            end, 6, label
        end)
    end

    step("menu", function() return function() return worldName():find("NewMainMenu", 1, true) ~= nil end, 240, "menu world" end)
    step("sc: class and the Construct snapshot", function()
        local cls = loadClass(CS_CLASS)
        if not check(cls ~= nil, "CLASS CreateServer_C loaded") then Z.abort = true return end
        -- The game's own rows, read right after Construct (core attaches our rows about a second later).
        hook(CS_CLASS .. ":Construct", function(ctx)
            local s = get(ctx)
            local vb = s and vbOf(s)
            if not vb then return end
            local t, k = {}, 0
            for _, e in ipairs(listOf(vb)) do if e.ours then k = k + 1 else t[#t + 1] = e.name end end
            Z.snap, Z.snaps, Z.snapOurs = t, Z.snaps + 1, k
            say("SCSNAP %d game rows, %d of ours at Construct: %s", #t, k, table.concat(t, ","))
        end)
        return after(12), 15 -- CustomGameSettings' preset hooks (and core's poll) settle after the menu's LoadMap
    end)
    sstep("sc: startup", function()
        if liveOf(MENU_SHORT) then return end
        local done = request("key ENTER")
        local deadline, tries = os.clock() + 15, 1
        return function()
            if liveOf(MENU_SHORT) then return true end
            if os.clock() > deadline and done() and tries < 4 then
                tries, deadline = tries + 1, os.clock() + 15
                say("STARTUP no menu yet; Enter again (%d)", tries)
                done = request("key ENTER")
            end
            return false
        end, 70, "menu after Enter"
    end)
    sstep("sc: settle menu", function() return after(3), 6 end)

    local function openOnce(n)
        click("START GAME " .. n, function() return prop(liveOf(MENU_SHORT), START) end)
        sstep("sc: rows attached " .. n, function()
            -- the game's bar on the screen and our rows in its groups
            return function()
                local vb = vbOf()
                if not vb then return false end
                if not findIn(rootOf(screen()), "NNWorldSettingsTabs") then return false end -- V8.3.3 story 7: the game's own bar
                return ours(vb) >= NROWS
            end, 12, "open " .. n .. ": the tab bar and the " .. NROWS .. " rows attached"
        end)
        sstep("sc: settle attach " .. n, function() return after(1), 4 end) -- the insert pass runs on the opened tick
        sstep("sc: order " .. n, function()
            Z.opened = Z.opened + 1 -- the opens done (story 40: GRIDREOPEN counts them)
            local vb = vbOf()
            if not check(vb ~= nil, "SCLIST open %d: %s found", n, VB) then Z.allOk = false return end
            -- Game update V8.3.3 story 31: the box holds the game's four groups (VerticalBoxes whose names change at every open) and
            -- nothing of ours; each of our seven rows is once in its game tab's group, after that group's game rows; the groups hold
            -- the game's rows (28 Overlay rows and the Forms heading and grid); the game's bar is once on the screen; only the first
            -- tab's rows of ours (Cold, Frostbite) are shown.
            local l = listOf(vb)
            local got = names(l)
            local groups, direct = 0, 0
            for _, e in ipairs(l) do
                if e.ours then direct = direct + 1
                elseif e.w and classOf(e.w) == "VerticalBox" and nameOf(e.w):find("^VerticalBox_%d+$") then groups = groups + 1 end
            end
            local homes, per = TB.homes()
            local gameKids, tailOk = {}, true
            for _, g in pairs(TB.groups()) do
                local seenOurs = false
                for _, e in ipairs(listOf(g)) do
                    if e.ours then seenOurs = true
                    else
                        gameKids[#gameKids + 1] = e.name
                        if seenOurs then tailOk = false end -- a game row after one of ours: ours are not at the end
                    end
                end
            end
            table.sort(gameKids)
            local wantKids = TB.GAME_ROWS
            local one = true
            local wantPer, perStr = {}, {}
            for gi = 1, 4 do perStr[gi], wantPer[gi] = table.concat(per[gi], ","), TB.OURS[TB.TABS[gi]] end
            for _, k in ipairs(KNOBS) do
                local cnt = 0
                for gi = 1, 4 do for _, id in ipairs(per[gi]) do if id == "r-" .. k then cnt = cnt + 1 end end end
                if cnt ~= 1 then one = false end
            end
            local bar = findIn(rootOf(screen()), "NNWorldSettingsTabs")
            if bar == nil then one = false end
            local okOrder = groups == 4 and direct == 0 and tailOk and table.concat(perStr, "|") == table.concat(wantPer, "|")
            local stock = table.concat(gameKids, ",") == table.concat(wantKids, ",")
            check(okOrder, "SCTABS open %d: the box holds the game's four groups, and the seven rows of ours are in their tab's group after its game rows%s", n, okOrder and "" or (": got " .. got .. " [" .. table.concat(perStr, "|") .. "] direct=" .. direct .. " tail=" .. tostring(tailOk)))
            check(stock, "SCSTOCK open %d: the groups hold the game's %d rows and Forms widgets once each (got %s)", n, #wantKids, table.concat(gameKids, ","))
            check(one, "SCONE open %d: one widget per row and the game's one tab bar (%d ids)", n, NROWS)
            local shownBad = {}
            for _, k in ipairs(KNOBS) do
                local rw = rowW(k)
                local gi = homes[k]
                local g = gi and TB.groups()[gi]
                local have = (rw == nil or g == nil) and "none" or ((TB.drawn(rw) and TB.drawn(g)) and "shown" or "collapsed")
                local want = (k == "cold" or k == "frostbite") and "shown" or "collapsed"
                if have ~= want then shownBad[#shownBad + 1] = k .. "=" .. have end
            end
            local okShown = #shownBad == 0
            check(okShown, "SCSHOWN open %d: only Expedition's rows (Cold Exposure, Frostbite Damage) of ours are shown%s", n, okShown and "" or (": " .. table.concat(shownBad, ",")))
            local w = rowW("enemyDamage")
            local p = w and pathOf(w)
            local new = p ~= nil and not Z.paths[p]
            if p then Z.paths[p] = true end
            local _, box, hint = sstate("enemyDamage")
            check(new and box == "" and hint == "25", "SCNEW open %d: a new row widget, Enemy Damage empty with the hint 25 (box '%s', hint %s)", n, tostring(box), tostring(hint))
            if n == 1 then
                -- Story 12: the row starts Default: Tokens per Classified at 0.
                local cv, cb, ch = sstate("classifiedTokens")
                check(cb == "" and ch == "0" and near(cv, 0),
                    "SCNEWROWS Tokens per Classified Default (box '%s', hint %s, bar %s; want empty, 0, 0)",
                    tostring(cb), tostring(ch), fmtv(cv))
            end
            if n == 1 or not okOrder then say("SCROWS open %d: %s", n, got) end
            Z.allOk = Z.allOk and okOrder and stock and one and new and okShown
            -- Story 22 (GRIDREOPEN): the cards and the four tiles as 2 rows of 7 on every open, no duplicate tile.
            local okG, gs = TB.gridOk()
            if okG then Z.gridGood = (Z.gridGood or 0) + 1 else say("GRIDROWS open %d: %s", n, gs) end
        end)
    end
    -- Story 47 (fix 3): a widget draws and takes a click only if it and every ancestor up to the screen is Visible (0) or
    -- SelfHitTestInvisible (4); Collapsed (1), Hidden (2) and HitTestInvisible (3) above it stop it. Returns true, or false and
    -- the first widget that stops it ("Name vis"). A state check that read only the widget's own flag passed with a collapsed parent
    -- (story 46: CONFIGURE read visible and enabled under a collapsed START GAME page, and drew nothing).
    local function chainShown(s, w)
        -- (every step checks the widget is live first: a call on a freed or null widget can crash the game)
        for _ = 1, 40 do
            if not valid(w) then return false, "no widget" end
            local v = try(function() return w:GetVisibility() end)
            local n = try(function() return w:GetFName():ToString() end) or "?"
            if v ~= 0 and v ~= 4 then return false, string.format("%s %s", n, tostring(v)) end
            local up = try(function() return w:GetParent() end)
            if not valid(up) then return true end -- the tree's root: nothing above it
            w = up
        end
        return false, "chain too long"
    end
    local function ancestorNamed(w, name)
        for _ = 1, 40 do
            if not valid(w) then return nil end
            local up = try(function() return w:GetParent() end)
            if not valid(up) then return nil end
            w = up
            if try(function() return w:GetFName():ToString() end) == name then return w end
        end
    end
    -- CONFIGURE shows the settings list (hidden until then), scrolled to its start.
    local function configure(label)
        click("CONFIGURE " .. label, function() return prop(screen(), "Button_216") end)
        sstep("sc: configure " .. label, function()
            local s = screen()
            local sb = s and rootOf(s) and findIn(rootOf(s), "ScrollBox_54")
            if sb then pcall(function() sb:ScrollToStart() end) end
            local vis = try(function() return prop(s, "Overlay_0"):GetVisibility() end)
            local shownO, badO = chainShown(s, prop(s, "Overlay_0"))
            local okC = check(vis ~= nil and vis ~= 1 and vis ~= 2 and shownO, "SCCONFIG %s: CONFIGURE shows the world settings (Overlay_0 visibility %s, its parents shown %s)", label, tostring(vis), shownO and "yes" or tostring(badO))
            if not okC and s then
                Z.deadClick = label -- the fallback below keeps the run going; TABREOPEN reads this so a dead click can't pass
                -- story 32 (diagnosis): the click didn't open the panel; CONFIGURE's own handler, so the run goes on (the FAIL stands)
                local b = prop(s, "Button_216")
                say("NOTE SCCONFIG %s: CONFIGURE hovered %s pressed %s focused %s", label, tostring(b and try(function() return b:IsHovered() end)),
                    tostring(b and try(function() return b:IsPressed() end)), tostring(b and try(function() return b:HasKeyboardFocus() end)))
                pcall(function() s["BndEvt__CreateServer_Button_216_K2Node_ComponentBoundEvent_12_OnButtonClickedEvent__DelegateSignature"](s) end)
                say("NOTE SCCONFIG %s: CONFIGURE's handler called from Lua: Overlay_0 %s", label, tostring(try(function() return prop(s, "Overlay_0"):GetVisibility() end)))
            end
            return after(1.5), 4
        end)
    end
    -- The screen's Diffculty, the Difficulty picker's shown option and Enemy Damage's hint.
    local function diffState()
        local cs = screen()
        local _, _, hint = sstate("enemyDamage")
        return cs and num(try(function() return cs.Diffculty end)), cs and str(try(function() return cs.MultipleSelectBox_6.SelectedOption end)), hint
    end
    -- One CONFIRM and Back (CONFIRM hides the settings again, so Back is reachable).
    local function confirmBack(label)
        click("CONFIRM " .. label, function() return prop(screen(), "Create_3") end)
        click("Back " .. label, function() return prop(screen(), "Back") end)
        sstep("sc: closed " .. label, function() return function() return screen() == nil end, 10, "screen closed " .. label end)
    end
    -- look.lua (UI design system story 5): Z.LK, once (a function in Z: main.lua's screen block is near Lua's 200-locals limit).
    function Z.loadLook()
        if Z.LK then return end
        local lookFn, lookErr = loadfile(scriptDir .. "\\look.lua")
        if not lookFn then check(false, "LOOK look.lua: %s", tostring(lookErr)) return end
        Z.LK = lookFn()({ say = say, check = check, sstep = sstep, after = after, req = req, click = click, shot = shot, screen = screen,
            rootOf = rootOf, findIn = findIn, prop = prop, try = try, valid = valid, absR = absR, child = child, nchild = nchild,
            classOf = classOf, nameOf = nameOf, tagOf = tagOf, vbOf = vbOf, listOf = listOf, rowW = rowW, sliderW = sliderW, TB = TB, Z = Z,
            tabClick = tabClick, tabIs = tabIs, configure = configure, pointOf = pointOf, liveOf = liveOf, MENU_SHORT = MENU_SHORT, START = START,
            H_BACK = H_BACK, CORE = CORE_NAME, TAG = TAG, drive = drive, request = request, typeInto = typeInto })
    end
    if SC.special == "tabspike" then
    -- Story 21's spike (spike.lua, next to this file): S1..S5, one SPIKE line each.
    local spikeFn, spikeErr = loadfile(scriptDir .. "\\spike.lua")
    if not spikeFn then check(false, "SPIKE spike.lua: %s", tostring(spikeErr)) else
        spikeFn()({ say = say, check = check, step = step, sstep = sstep, after = after, request = request, req = req, click = click,
            shot = shot, screen = screen, vbOf = vbOf, rootOf = rootOf, findIn = findIn, prop = prop, try = try, str = str,
            nameOf = nameOf, classOf = classOf, pathOf = pathOf, valid = valid, absR = absR, pointOf = pointOf,
            presetNames = presetNames, selectAt = selectAt, deletePreset = deletePreset, drive = drive, configure = configure,
            liveOf = liveOf, num = num, POP = POP, Z = Z, hook = hook, TAG = TAG, CS_CLASS = CS_CLASS, MENU_SHORT = MENU_SHORT,
            START = START, H = { DIFF = H_DIFF, TEXT = H_TEXT, SAVE = H_SAVE, BACK = H_BACK },
            TB = TB, listOf = listOf, sstate = sstate, CORE = CORE_NAME })
    end
    elseif SC.special == "cardgc" then
    do -- UI design system story 36: the cards' images across a garbage collection (look.lua cardgc)
        local lookFn, lookErr = loadfile(scriptDir .. "\\look.lua")
        if not lookFn then check(false, "LOOK look.lua: %s", tostring(lookErr)) else
            lookFn()({ say = say, check = check, sstep = sstep, after = after, req = req, click = click, shot = shot, screen = screen,
                rootOf = rootOf, findIn = findIn, prop = prop, try = try, valid = valid, absR = absR, child = child, nchild = nchild,
                classOf = classOf, nameOf = nameOf, tagOf = tagOf, vbOf = vbOf, listOf = listOf, rowW = rowW, sliderW = sliderW, TB = TB, Z = Z,
                tabClick = tabClick, tabIs = tabIs, configure = configure, openOnce = openOnce, pointOf = pointOf, liveOf = liveOf, MENU_SHORT = MENU_SHORT,
                START = START, H_BACK = H_BACK, CORE = CORE_NAME, TAG = TAG, drive = drive, request = request }).cardgc()
        end
    end
    elseif SC.special == "tree" then
    -- Game update V8.3.3 story 7 (measurement): START GAME, CONFIGURE, then each of the game's four World Settings tabs by a
    -- real click, with a SNAP of what each shows (the groups' visibility and labels, the Forms grid) and a shot.
    click("START GAME tree", function() return prop(liveOf(MENU_SHORT), START) end)
    sstep("sc: tree open", function() return function() return screen() ~= nil end, 20, "the create-world screen" end)
    sstep("sc: tree settle", function() return after(3), 6 end)
    configure("tree")
    local function snap(label)
        local function vis(w) local ok, v = pcall(function() return w:GetVisibility() end) return ok and tostring(v) or "?" end
        local function txt(w) local ok, v = pcall(function() return w:GetText():ToString() end) return ok and v or "" end
        local function walk(w, d, f)
            if d > 14 then return end
            f(w, d)
            for i = 0, nchild(w) - 1 do local c = child(w, i) if c then walk(c, d + 1, f) end end
        end
        local root = rootOf(screen())
        local shownGroup = 0
        for _, b in ipairs(FindAllOf("NNWorldSettingsBar") or {}) do
            if notDefault(b) then
                for gi = 1, 4 do
                    local g = try(function() return b.Groups[gi] end)
                    if valid(g) then
                        local labels = {}
                        walk(g, 0, function(w) if classOf(w) == "TextBlock" then labels[#labels + 1] = txt(w) end end)
                        say("SNAP %s group %d %s vis=%s labels=%s", label, gi, nameOf(g), vis(g), table.concat(labels, " | "))
                        local v = try(function() return g:GetVisibility() end)
                        if v ~= nil and v ~= 1 and v ~= 2 then shownGroup = gi end
                    end
                end
            end
        end
        local grid = findIn(root, "NNWorldVirusGrid")
        if grid then walk(grid, 0, function(w, d) say("SNAP %s grid %d %s %s vis=%s %s", label, d, nameOf(w), classOf(w), vis(w), classOf(w) == "TextBlock" and txt(w) or "") end) end
        local ours = {}
        for _, k in ipairs(KNOBS) do
            local rw = rowW(k)
            local v = rw and try(function() return rw:GetVisibility() end)
            ours[#ours + 1] = k .. "=" .. tostring(v)
        end
        say("SNAP %s rows %s", label, table.concat(ours, ","))
        -- Game update V8.3.3 story 31: a row of ours is shown when it is drawn and its game tab's group is (core's worldTabs places it
        -- in that group); its home group is read from the group that holds it.
        local shownRows, homeBad = {}, {}
        local homes = TB.homes()
        local grp = TB.groups()
        local HOME = { cold = 1, frostbite = 1, revives = 2, classifiedTokens = 2, enemyDamage = 3, spread = 3 }
        for _, k in ipairs(KNOBS) do
            local rw = rowW(k)
            if rw ~= nil and TB.drawn(rw) and homes[k] ~= nil and TB.drawn(grp[homes[k]]) then shownRows[#shownRows + 1] = k end
            if homes[k] ~= HOME[k] then homeBad[#homeBad + 1] = k .. "=" .. tostring(homes[k]) end
        end
        Z.treeGroup, Z.treeRows, Z.treeHome = shownGroup, table.concat(shownRows, ","), table.concat(homeBad, ",")
        local o = findIn(root, "Overlay_738")
        if o then say("SNAP %s Overlay_738 vis=%s", label, vis(o)) end
        local sb = findIn(root, "ScrollBox_54")
        if sb then local r = absR(sb) if r then say("SNAP %s ScrollBox_54 box=%.0f,%.0f,%.0f,%.0f", label, r.l, r.t, r.r, r.b) end end
        local bar = findIn(root, "NNWorldSettingsTabs")
        if bar then local r = absR(bar) if r then say("SNAP %s bar box=%.0f,%.0f,%.0f,%.0f", label, r.l, r.t, r.r, r.b) end end
    end
    sstep("sc: snap start", function() snap("start") return after(0.5), 3 end)
    shot("tree-start")
    -- Each game tab shows its group and exactly its rows of ours (core's worldTabs shows them with the group: no poll of ours).
    local TREE_WANT = { [0] = "cold,frostbite", [1] = "revives,classifiedTokens", [2] = "enemyDamage,spread", [3] = "" }
    for k = 0, 3 do
        click("World tab " .. k, function() return findIn(rootOf(screen()), "NNWorldTab" .. k) end)
        sstep("sc: snap " .. k, function()
            snap("tab" .. k)
            check(Z.treeHome == "", "TREEHOME tab%d: every row of ours is in its own tab's group (misplaced: [%s])", k, tostring(Z.treeHome))
            check(Z.treeGroup == k + 1 and Z.treeRows == TREE_WANT[k], "TREEROWS tab%d: group %s shown, rows of ours shown [%s] (want group %d, [%s])", k, tostring(Z.treeGroup), tostring(Z.treeRows), k + 1, TREE_WANT[k])
            return after(0.5), 3
        end)
        shot("tree-tab" .. k)
    end
    -- Does the game's bar take the tab keys (Q / E) that core's own bar took?
    click("World tab 0 again", function() return findIn(rootOf(screen()), "NNWorldTab0") end)
    -- Game update V8.3.3 story 31: the restored features against the real core: a custom Cold Exposure on Expedition (a real box
    -- entry) sets the tab's badge (log: MARKS rows=cold cards=- badges=expedition), Shift+Delete opens core's reset confirm,
    -- RESET TAB resets the tab (log: TABS reset expedition n=1, then MARKS ... badges=-).
    local function resetConfirmW()
        for _, s in ipairs(FindAllOf(POP.SCREEN_S) or {}) do
            if valid(s) and try(function() return s:IsInViewport() end) and POP.ctag(s) == POP.TAG .. "#screen:#reset" then return s end
        end
        return nil
    end
    -- a core element (tag POP.TAG .. id) inside core's confirm window, as keys.lua finds RESET TAB (main.lua's findIn matches widget
    -- names, and core's buttons are found by their tag)
    local function coreEl(s, id)
        local t = s and prop(s, "WidgetTree")
        local root = t and prop(t, "RootWidget")
        if not root then return nil end
        local want = POP.TAG .. id
        local stack, seen = { root }, 0
        while #stack > 0 and seen < 2048 do
            local w = table.remove(stack)
            seen = seen + 1
            if POP.ctag(w) == want then return w end
            local n = try(function() return w:GetChildrenCount() end) or 0
            for i = n - 1, 0, -1 do local c = try(function() return w:GetChildAt(i) end) if valid(c) then stack[#stack + 1] = c end end
            local hb = n == 0 and prop(w, "HBox") or nil
            if hb then stack[#stack + 1] = hb end
        end
        return nil
    end
    local TR = {}
    -- Cold Exposure is the last row of Expedition's group, below the fold of the 217 px scroll box: scroll to the end first
    sstep("sc: tree scroll to Cold", function()
        local sb = findIn(rootOf(screen()), "ScrollBox_54")
        if sb then pcall(function() sb:ScrollToEnd() end) end
        return after(1), 4
    end)
    typeInto("tree cold 50", "cold", "50")
    sstep("sc: tree cold set", function()
        local _, bx = sstate("cold")
        check(bx == "50", "TREECOLD Cold Exposure 50 typed on Expedition (box '%s')", tostring(bx))
        local bar = prop(sliderW("cold"), "Bar")
        if bar then pcall(function() bar:SetKeyboardFocus() end) end
        return after(0.6), 3
    end)
    req("tree Shift+Delete", function() return "key SHIFTDELETE" end, 1.5)
    sstep("sc: tree confirm", function()
        return function() TR.confirm = resetConfirmW() ~= nil return TR.confirm end, 8, "core's reset confirm over the screen"
    end)
    sstep("sc: tree confirm settle", function() return after(1.5), 5 end)
    click("tree RESET TAB", function() local c = resetConfirmW() return c and coreEl(c, "#reset:ok") end)
    sstep("sc: tree tab reset", function()
        local _, bx = sstate("cold")
        check(TR.confirm == true and resetConfirmW() == nil and bx == "",
            "TREERESET Shift+Delete opened core's reset confirm (%s); RESET TAB: Cold Exposure box '%s'", tostring(TR.confirm), tostring(bx))
    end)
    req("key E", function() return "key E" end, 1.2)
    sstep("sc: snap E", function() snap("keyE") return after(0.5), 3 end)
    shot("tree-keyE")
    confirmBack("tree")
    elseif SC.special == "keys" then
    -- UI design system story 38 (keys.lua, next to this file): the keyboard map and the clickable hints.
    openOnce(1)
    configure("keys")
    local keysFn, keysErr = loadfile(scriptDir .. "\\keys.lua")
    if not keysFn then check(false, "KEYS keys.lua: %s", tostring(keysErr)) else
        keysFn()({ say = say, check = check, sstep = sstep, after = after, req = req, click = click, shot = shot, screen = screen,
            rootOf = rootOf, findIn = findIn, prop = prop, try = try, valid = valid, POP = POP, TB = TB, sstate = sstate,
            typeInto = typeInto, tabClick = tabClick, tabIs = tabIs, sliderW = sliderW })
    end
    confirmBack("keys")
    elseif SC.special == "hints" then
    -- UI design system story 39 (hints.lua, next to this file): the clickable hint bars with the keyboard chips.
    openOnce(1)
    configure("hints")
    local hintsFn, hintsErr = loadfile(scriptDir .. "\\hints.lua")
    if not hintsFn then check(false, "HINTS hints.lua: %s", tostring(hintsErr)) else
        hintsFn()({ say = say, check = check, sstep = sstep, after = after, req = req, click = click, shot = shot, screen = screen,
            rootOf = rootOf, findIn = findIn, prop = prop, try = try, valid = valid, POP = POP, TB = TB, sstate = sstate,
            typeInto = typeInto, tabClick = tabClick, tabIs = tabIs, sliderW = sliderW })
    end
    confirmBack("hints")
    elseif SC.special == "screen" then
    Z.picks = 0
    if Z.has("opens") then -- part opens: ten opens by real clicks (SCTEN, SCNEWROWS, SCPICKTEN, GRIDOPENS)
    for n = 1, OPENS do
        openOnce(n)
        -- The game's Difficulty picker works on every open: next (Normal -> Hard), then back (Hard -> Normal).
        configure(tostring(n))
        click("Difficulty next " .. n, function() return prop(prop(screen(), "MultipleSelectBox_6"), "Button") end)
        sstep("sc: picked " .. n, function()
            local d, opt, hint = diffState()
            local okN = check(d == 1 and opt == "Hard" and hint == "50", "SCPICK open %d next: Diffculty %s, shown %s, Enemy Damage hint %s (want 1, Hard, 50)", n, tostring(d), tostring(opt), tostring(hint))
            Z.pickNext = okN
        end)
        click("Difficulty prev " .. n, function() return prop(prop(screen(), "MultipleSelectBox_6"), "Button_60") end)
        sstep("sc: picked back " .. n, function()
            local d, opt, hint = diffState()
            local okP = check(d == 2 and opt == "Normal" and hint == "25", "SCPICK open %d prev: Diffculty %s, shown %s, Enemy Damage hint %s (want 2, Normal, 25)", n, tostring(d), tostring(opt), tostring(hint))
            if okP and Z.pickNext then Z.picks = Z.picks + 1 end
        end)
        confirmBack(tostring(n))
    end
    sstep("sc: ten opens", function()
        check((Z.gridGood or 0) == OPENS, "GRIDOPENS the cards and the tiles as 2 rows of 7 on %d of %d opens", Z.gridGood or 0, OPENS)
        local k = 0
        for _ in pairs(Z.paths) do k = k + 1 end
        check(Z.allOk and k == OPENS and Z.snaps >= OPENS, "SCTEN %d opens by real clicks: every row once, in order, the game rows in stock order; %d distinct row widgets, %d Construct snapshots", OPENS, k, Z.snaps)
        check(Z.picks == OPENS, "SCPICKTEN the Difficulty picker changed its value by real clicks (and back) on %d of %d opens", Z.picks, OPENS)
    end)
    end -- part opens

    -- The eleventh open: the settings shown, then the real input (the first open of the parts that need the screen).
    if Z.has("tabs") or Z.has("rows") or Z.has("enemies") or Z.has("marks") then
    if Z.has("tabs") then
        -- look.lua's onScreen judges the nucleus look: since game update V8.3.3 story 7 Auto is the game's look (the mod names no theme
        -- to core's worldTabs), so the tabs part opens Create World under the Theme setting polar-night and puts it back at its end.
        sstep("sc: theme polar-night for the tabs part", function()
            Z.tabsThemeWas = try(function() return ModRef:GetSharedVariable(CORE_NAME:lower() .. ".ui.theme") end)
            ModRef:SetSharedVariable(CORE_NAME:lower() .. ".ui.theme", "polar-night")
            say("CWTHEME set polar-night for the tabs part (was %s)", tostring(Z.tabsThemeWas))
        end)
    end
    openOnce(OPENS + 1)
    sstep("sc: delete leftovers", function()
        local n = 0
        drive("delete leftover " .. PREFIX .. " presets", function(cs)
            for _ = 1, 20 do
                local left
                for _, nm in ipairs(presetNames(cs)) do if nm:sub(1, #PREFIX) == PREFIX then left = nm break end end
                if not left or not deletePreset(cs, left) then break end
                n = n + 1
            end
        end)
        say("CLEANUP deleted %d leftover %s preset(s)", n, PREFIX)
        return after(1), 3
    end)
    if Z.has("tabs") or Z.has("rows") or Z.has("enemies") then configure(tostring(OPENS + 1)) end -- marks does its own CONFIGURE
    if Z.has("tabs") then shot("screen-rows") end
    end -- the eleventh open

    if Z.has("tabs") then -- part tabs: the eleventh open's tab chrome
    -- Game update V8.3.3 story 32 (was story 21's chrome of core's own bar): the game's bar. TABOPEN (Expedition, its rows of ours,
    -- the hints), the four tabs by real E, E, E, Q and a click on Crew (TABKEY; shots, audits and TABFIT per tab), the wrap (TABWRAP:
    -- a click on Supplies, then E), typing in the preset name (TABTYPE). Story 21's TABSLOT and HIDDEN are gone with core's stash:
    -- core's worldTabs moves and hides no game row (core story 13), so no slot is rewritten and the game's own Disable Leeches? and
    -- Disable Playable Enemy? rows stay on Enemies (the game's choice).
    -- UI design system story 51: row help is in core's help line, no "?" buttons. HELPLINE: a real pointer on a row of ours shows
    -- its help in the line (the text starts with the row's help), keyboard focus on another row's slider takes it over,
    -- and no "?" is drawn anywhere on the screen (the old "?" buttons showed the same text as a popup).
    local function helpText()
        local best, bn = nil, -1
        for _, w in ipairs(FindAllOf("TextBlock") or {}) do
            if valid(w) then
                local n = try(function() return w:GetFName():ToString() end)
                if type(n) == "string" and n:find(CORE_NAME .. "HelpText_", 1, true) == 1 then
                    local k = tonumber(n:match("_(%d+)$")) or 0
                    if k > bn then best, bn = w, k end
                end
            end
        end
        if not best then
            local names = {}
            for _, cls in ipairs({ "TextBlock", "SizeBox" }) do
                for _, w in ipairs(FindAllOf(cls) or {}) do
                    local n = try(function() return w:GetFName():ToString() end)
                    if type(n) == "string" and n:find("Help", 1, true) then names[#names + 1] = n .. (valid(w) and "" or "(invalid)") end
                end
            end
            say("HELPDIAG no help text widget; widgets named Help*: [%s]", table.concat(names, ","))
        end
        local s = best and try(function() return best:GetText():ToString() end)
        return type(s) == "string" and s or nil
    end
    -- A widget and every ancestor drawn: not Collapsed (1) or Hidden (2).
    local function shown(w)
        local n = 0
        while w ~= nil and valid(w) and n < 40 do
            local v = try(function() return w:GetVisibility() end)
            if v == 1 or v == 2 then return false end
            w = try(function() return w:GetParent() end)
            n = n + 1
        end
        return true
    end
    local HELPSTART = { cold = "How fast players freeze", frostbite = "HP lost per second", revives = "Reinforcement tokens the team",
                        classifiedTokens = "Reinforcement tokens given back", enemyDamage = "HP taken from a standard enemy hit", spread = "Random spread of every enemy hit" }
    -- mode: "pointer" (a real pointer move onto key's row), "focus" (keyboard focus on key's slider box: the box takes typed keys,
    -- so only where the next step is a click on a tab), "both" (the pointer on key, then focus on other).
    local function helpNoQ(tab, keys)
        sstep("help: no ? " .. tab, function()
            local names = {}
            for _, key in ipairs(keys) do
                local w = rowW(key)
                local n = w and try(function() return w:GetFName():ToString() end)
                if n then names[#names + 1] = n end
            end
            local q = 0
            for _, w in ipairs(FindAllOf("TextBlock") or {}) do
                if valid(w) and try(function() return w:GetText():ToString() end) == "?" and shown(w) then
                    local full = try(function() return w:GetFullName() end) or ""
                    for _, n in ipairs(names) do if full:find(n .. ".", 1, true) then q = q + 1 break end end
                end
            end
            check(q == 0 and #names == #keys, "HELPNOQ %s: no \"?\" is drawn in our %d rows (%d visible)", tab, #names, q)
        end)
    end
    local function helpFocus(tab, key)
        sstep("help: focus " .. key, function() local b = prop(sliderW(key), "Box") if b then pcall(function() b:SetKeyboardFocus() end) end return after(1.3), 4 end)
        sstep("help: focus check " .. key, function()
            local t = helpText()
            check(t ~= nil and t:sub(1, #HELPSTART[key]) == HELPSTART[key], "HELPLINE %s: keyboard focus on %s takes the line over: %q", tab, key, tostring(t))
        end)
    end
    local function helpPointer(tab, key)
        TB.inView("help " .. key, function() return rowW(key) end)
        sstep("help: pointer on " .. key, function()
            local x, y = pointOf(rowW(key), 0.15, 0.5)
            if not x then say("HELPDIAG %s: no point on %s", tab, key) return end
            say("SCREQ help: pointer on %s: move %d %d", key, x, y)
            return request(string.format("move %d %d", x, y)), 40, "help pointer " .. key
        end)
        sstep("help: settle " .. key, function() return after(1.5), 5 end)
        sstep("help: pointer check " .. key, function()
            local t = helpText()
            check(t ~= nil and t:sub(1, #HELPSTART[key]) == HELPSTART[key], "HELPLINE %s: the pointer on %s shows its help: %q", tab, key, tostring(t))
        end)
    end
    sstep("tab: open", function()
        local h = TB.hints() or {}
        local hs = table.concat(h, ",")
        local cur = TB.cur()
        check(cur == "expedition" and TB.bar() ~= nil and TB.ours(cur) == TB.OURS.expedition and hs:find("#hint:hints:1:1", 1, true) ~= nil
            and hs:find("#hint:hints:4:2", 1, true) ~= nil and hs:find("#hint:hints:back", 1, true) ~= nil,
            "TABOPEN CONFIGURE opened on %s (want expedition): the game's bar, the group's rows of ours [%s]; the hint bar at the end of VerticalBox_1 (%s)",
            tostring(cur), TB.ours(cur), hs)
        TB.fit("expedition")
    end)
    shot("screen-tab-expedition")
    helpPointer("expedition", "cold")
    helpNoQ("expedition", { "cold", "frostbite" })
    shot("screen-help-expedition")
    auditReq("cw-expedition")
    tabKey("to crew", "E")
    tabIs("E: crew", "crew", function() Z.k1, Z.s1 = TB.cur(), TB.scroll() end)
    tabKey("to enemies", "E")
    tabIs("E: enemies", "enemies", function() Z.k2, Z.s2 = TB.cur(), TB.scroll() TB.fit("enemies") Z.g1 = TB.gridSig() end)
    shot("screen-tab-enemies")
    auditReq("cw-enemies")
    tabKey("to supplies", "E")
    tabIs("E: supplies", "supplies", function() Z.k3, Z.s3 = TB.cur(), TB.scroll() TB.fit("supplies") end)
    shot("screen-tab-supplies")
    auditReq("cw-supplies")
    tabKey("back to enemies", "Q")
    tabIs("Q: enemies", "enemies", function() Z.k4, Z.s4 = TB.cur(), TB.scroll() Z.g3 = TB.gridSig() end)
    -- story 51: our Enemies rows sit below the card grid, never painted until scrolled to (no pointer point), so the line is checked by keyboard focus;
    -- the next step is a click on a tab, which takes the focus off the slider box
    helpFocus("enemies", "enemyDamage")
    helpNoQ("enemies", { "enemyDamage", "spread" })
    shot("screen-help-enemies")
    tabClick("to crew", "crew")
    tabIs("click: crew", "crew", function(okT)
        Z.k5, Z.s5 = TB.cur(), TB.scroll()
        check(okT and Z.k1 == "crew" and Z.k2 == "enemies" and Z.k3 == "supplies" and Z.k4 == "enemies" and Z.k5 == "crew"
            and Z.s1 == 0 and Z.s2 == 0 and Z.s3 == 0 and Z.s4 == 0 and Z.s5 == 0,
            "TABKEY E, E, E, Q, then a click on Crew: %s %s %s %s %s, the scroll at the top each time (%s %s %s %s %s)",
            tostring(Z.k1), tostring(Z.k2), tostring(Z.k3), tostring(Z.k4), tostring(Z.k5),
            tostring(Z.s1), tostring(Z.s2), tostring(Z.s3), tostring(Z.s4), tostring(Z.s5))
        TB.fit("crew")
    end)
    shot("screen-tab-crew")
    helpPointer("crew", "revives")
    helpFocus("crew", "classifiedTokens")
    helpNoQ("crew", { "revives", "classifiedTokens" })
    auditReq("cw-crew")
    tabClick("to supplies", "supplies")
    tabIs("click: supplies", "supplies")
    -- UI design system story 5: Create World in the nucleus look (look.lua, next to this file): FOOTRULE, ROWLOOK, GRIDCENTRE,
    -- TILEFRAME, CARDIMG, FOCUSLAST on the open screen, starting and ending on Supplies; CWTHEME (the Theme setting) at the end.
    Z.loadLook()
    if Z.LK then Z.LK.onScreen() end
    tabKey("wrap", "E")
    tabIs("E on supplies: expedition", "expedition", function(okT)
        check(okT and TB.cur() == "expedition", "TABWRAP E on Supplies selects Expedition (%s)", tostring(TB.cur()))
    end)
    -- TABTYPE: Q typed into the preset name (a real click there first): no switch, the Q is in the box.
    click("preset name", function() return prop(screen(), "EditableText") end)
    tabKey("typed", "Q")
    sstep("tab: typed", function()
        local et = prop(screen(), "EditableText")
        local txt = et and str(try(function() return et:GetText() end)) or "?"
        check(TB.cur() == "expedition" and type(txt) == "string" and txt:lower():find("q", 1, true) ~= nil,
            "TABTYPE Q with the preset name focused: no switch (%s), Q typed ('%s')", tostring(TB.cur()), tostring(txt))
    end)
    req("typed: back", function() return "key BACK" end, 0.6)
    click("leave the name box", function() return prop(screen(), "Button_216") end)
    sstep("tab: left the name box", function()
        local et = prop(screen(), "EditableText")
        local still = et and try(function() return et:HasKeyboardFocus() end)
        -- still typing after the click: focus moved by Lua (the next keys must reach the tabs, not the name box)
        if still then pcall(function() prop(screen(), "Button_216"):SetKeyboardFocus() end) end
        say("NOTE TABTYPE after: the name box focused %s (then %s), text '%s'", tostring(still), tostring(et and try(function() return et:HasKeyboardFocus() end)),
            tostring(et and str(try(function() return et:GetText() end))))
    end)
    end -- part tabs

    if Z.has("rows") then -- part rows (its first half): the settings rows
    tabClick("to enemies for the rows", "enemies") -- (CONFIGURE or the tab part leaves Expedition selected)
    tabIs("click: enemies (rows)", "enemies")

    -- Enemy Damage: a drag, then 57, 999 and empty typed into its box. CustomGameSettings' ROWS change lines are check.ps1's.
    TB.inView("drag Enemy Damage", function() return rowW("enemyDamage") end)
    req("drag Enemy Damage", function()
        local bar = prop(sliderW("enemyDamage"), "Bar")
        local x1, y = pointOf(bar, 25 / 200, 0.5)
        local x2 = pointOf(bar, 0.4, 0.5)
        if x1 then return string.format("drag %d %d %d %d", x1, y, x2, y) end
    end, 1.5)
    sstep("sc: dragged", function()
        local val, box = sstate("enemyDamage")
        local v = tonumber(box)
        check(v ~= nil and v ~= 25 and v >= 40 and v <= 120 and math.floor(v) == v and near(val, v), "SCDRAG value=%s bar=%s (the box followed the drag)", tostring(box), fmtv(val))
    end)
    typeInto("ed 57", "enemyDamage", "57")
    sstep("sc: ed 57", function()
        local val, box = sstate("enemyDamage")
        check(box == "57" and near(val, 57), "SCTYPE 57: box '%s' bar %s", tostring(box), fmtv(val))
    end)
    typeInto("ed 999", "enemyDamage", "999")
    sstep("sc: ed 999", function()
        local val, box = sstate("enemyDamage")
        check(box == "200" and near(val, 200), "SCTYPE 999: clamped, box '%s' bar %s", tostring(box), fmtv(val))
    end)
    typeInto("ed empty", "enemyDamage", "")
    sstep("sc: ed empty", function()
        local val, box, hint = sstate("enemyDamage")
        check(box == "" and hint == "25" and near(val, 25), "SCTYPE empty: Default, box '%s' hint %s bar %s", tostring(box), tostring(hint), fmtv(val))
    end)
    tabClick("to expedition (cold)", "expedition")
    tabIs("click: expedition (cold)", "expedition")
    typeInto("cold 150", "cold", "150")
    sstep("sc: cold 150", function()
        local val, box = sstate("cold")
        check(box == "150" and near(val, 150), "SCTYPE cold 150: box '%s' bar %s", tostring(box), fmtv(val))
    end)
    -- The 0.5 step in game: 2.3 typed into Frostbite Damage becomes 2.5 (check.ps1: ROWS change frostbite=2.5).
    typeInto("frostbite 2.3", "frostbite", "2.3")
    sstep("sc: frostbite 2.3", function()
        local val, box = sstate("frostbite")
        check((box == "2.5" or box == "2,5") and near(val, 2.5), "SCSTEP frostbite 2.3 typed: box '%s' bar %s (want 2.5)", tostring(box), fmtv(val))
    end)

    -- Nightmare through the Difficulty picker's own handler: the Default rows follow, the custom Cold stays.
    tabClick("to enemies (Nightmare)", "enemies")
    tabIs("click: enemies (Nightmare)", "enemies")
    sstep("sc: Nightmare", function()
        drive("Difficulty Nightmare (handler)", function(cs)
            local msb = cs.MultipleSelectBox_6
            local idx
            local items = msb.Items
            for i = 1, math.min(items:GetArrayNum(), 16) do if str(items[i]) == "Nightmare" then idx = i - 1 end end
            if not idx then error("no Nightmare option") end
            msb:SetSelectedOption(idx)
            cs[H_DIFF](cs, "Nightmare", idx)
        end)
        return after(1), 3
    end)
    sstep("sc: Nightmare check", function()
        local cs = screen()
        local d = cs and num(try(function() return cs.Diffculty end))
        local val, box, hint = sstate("enemyDamage")
        local cv, cb, ch = sstate("cold")
        check(d == 0, "SCDIFF the screen's Diffculty is 0 (Nightmare): %s", tostring(d))
        check(box == "" and hint == "100" and near(val, 100), "SCNIGHTMARE Enemy Damage Default: hint %s, slider at %s, box '%s'", tostring(hint), fmtv(val), tostring(box))
        check(cb == "150" and near(cv, 150) and ch == "200", "SCNIGHTMARE Cold keeps 150 (box '%s', bar %s, hint %s)", tostring(cb), fmtv(cv), tostring(ch))
        -- Story 21 (story 32: the game's groups): Enemies shown; the game collapsed Overlay_12 itself (Nightmare, CreateServer's
        -- difficulty handler), wherever its group is; our Enemies rows still drawn.
        local vis, home = {}, nil
        for gi, g in pairs(TB.groups()) do
            for _, e in ipairs(listOf(g)) do
                vis[e.name] = try(function() return e.w:GetVisibility() end)
                if e.name == "Overlay_12" then home = TB.TABS[gi] end
            end
        end
        local oursOk = TB.drawn(rowW("enemyDamage")) and TB.drawn(rowW("spread"))
        check(TB.cur() == "enemies" and TB.ours("enemies") == TB.OURS.enemies and vis["Overlay_12"] == 1 and oursOk,
            "TABNIGHTMARE Nightmare on Enemies: Overlay_12 (on %s) collapsed by the game (%s), our rows %s and drawn (%s)", tostring(home),
            tostring(vis["Overlay_12"]), TB.ours("enemies"), tostring(oursOk))
    end)
    shot("screen-nightmare")
    -- The game's own picker still works: a real click on its previous arrow (Nightmare -> Hard).
    tabClick("to expedition (picker)", "expedition")
    tabIs("click: expedition (picker)", "expedition")
    TB.inView("the Difficulty picker", function() return prop(screen(), "MultipleSelectBox_6") end)
    click("Difficulty prev arrow", function() return prop(prop(screen(), "MultipleSelectBox_6"), "Button_60") end)
    sstep("sc: picker check", function()
        local cs = screen()
        local d = cs and num(try(function() return cs.Diffculty end))
        local opt = cs and str(try(function() return cs.MultipleSelectBox_6.SelectedOption end))
        local _, _, hint = sstate("enemyDamage")
        check(d == 1 and opt == "Hard", "SCPICKER a real click on the Difficulty picker's arrow: Diffculty %s, shown %s (want 1, Hard)", tostring(d), tostring(opt))
        check(hint == "50", "SCPICKER the Default Enemy Damage row follows the picker: hint %s (want 50)", tostring(hint))
    end)
    -- The Classified Minimum picker (MultipleSelectBox): a real click on its next arrow (Normal -> Hard, index 1); the
    -- Default Reinforcement Tokens row follows (6 -> 4; check.ps1: ROWS follow ... classified=1).
    TB.inView("the Classified Minimum picker", function() return prop(screen(), "MultipleSelectBox") end)
    click("Classified next", function() return prop(prop(screen(), "MultipleSelectBox"), "Button") end)
    sstep("sc: classified check", function()
        local cs = screen()
        local cm = cs and num(try(function() return cs["Minium Classified"] end))
        local opt = cs and str(try(function() return cs.MultipleSelectBox.SelectedOption end))
        local val, box, hint = sstate("revives")
        check(cm == 1 and opt == "Hard", "SCCLASS a real click on the Classified Minimum picker's arrow: Minium Classified %s, shown %s (want 1, Hard)", tostring(cm), tostring(opt))
        check(box == "" and hint == "4" and near(val, 4), "SCCLASS the Default Reinforcement Tokens row follows: hint %s, slider at %s, box '%s' (want 4)", tostring(hint), fmtv(val), tostring(box))
    end)

    end -- part rows (first half)

    -- Story 16: the enemy cards and the popup (POP* lines; check.ps1). Real input on the Meek card (hover, click, Enter),
    -- the popup's Enabled box, slider and Insta-kill box, Escape and BACK; Lua clicks through the popup for the refusal
    -- and the preset; the Leech's button; the Bat card. Cards, the game instance, checkboxes and presets are left as found.
    local function scrollToW(finder, inner)
        local s = screen()
        local root = s and rootOf(s)
        local w = finder()
        if not (root and w) then return end
        if inner then local sb0 = findIn(root, "ScrollBox_0") if sb0 then pcall(function() sb0:ScrollWidgetIntoView(w, false, 2, 0) end) end end
        local sb = findIn(root, "ScrollBox_54")
        if sb then pcall(function() sb:ScrollWidgetIntoView(w, false, 2, 0) end) end
    end
    local function meek() return POP.card("meek") end
    local function btnOf(card) return prop(card, "Button_48") end
    local function keyReq(label, k, settle) req(label, function() return "key " .. k end, settle) end
    -- A step that waits for pred (at most sec seconds, never a TIMEOUT failure), then runs fn.
    local function waitThen(name, pred, sec, fn)
        sstep("pop: " .. name, function()
            local t0 = os.clock()
            return function()
                local okP, yes = pcall(pred)
                if (okP and yes) or os.clock() - t0 > sec then
                    local ok, err = pcall(fn, okP and yes)
                    if not ok then check(false, "POPSTEP %s threw: %s", name, tostring(err)) end
                    return true
                end
                return false
            end, sec + 3, name
        end)
    end
    -- A sequence of { run, wait } actions in one step, each run after the previous wait holds (a TIMEOUT fails it).
    local function plan(name, build, timeout)
        sstep("pop: " .. name, function()
            local acts = build()
            local i, waiting = 0, nil
            return function()
                if waiting then
                    local okW, yes = pcall(waiting)
                    if not (okW and yes) then return false end
                    waiting = nil
                end
                i = i + 1
                local a = acts[i]
                if not a then return true end
                local ok, err = pcall(a.run)
                if not ok then say("POPPLAN %s action %d: %s", name, i, tostring(err)) end
                waiting = a.wait
                return false
            end, timeout or 60, name
        end)
    end
    local function openFor(k) return { run = function() POP.luaClick(k) end, wait = function() return POP.isFor(k) end } end
    local function setOn(k, want)
        return { run = function() if POP.available(k) ~= want then POP.press("p-on") end end,
                 wait = function() return POP.available(k) == want end }
    end
    local function escape()
        local done
        return { run = function() done = request("key ESCAPE") end, wait = function() return done() and not POP.isOpen() end }
    end

    if Z.has("enemies") then -- part enemies: the cards, the grid, the popup
    tabClick("to enemies (cards)", "enemies")
    tabIs("click: enemies (cards)", "enemies", function() if not Z.has("tabs") then Z.g1 = TB.gridSig() end end)
    if not Z.has("tabs") then
        -- GRIDREOPEN compares the grid before and after a tab move to Supplies and back (the tabs part makes it: E, Q)
        tabKey("to supplies (grid)", "E")
        tabIs("E: supplies (grid)", "supplies")
        tabKey("back to enemies (grid)", "Q")
        tabIs("Q: enemies (grid)", "enemies", function() Z.g3 = TB.gridSig() end)
    end
    -- Story 22: the grid (GRIDOPEN, GRIDREOPEN, NOOTHERROW, the shot), a moved card's tooltip and click and the Leech
    -- tile's click (GRIDTIP, GRIDCLICK), real arrow keys over the grid (GRIDNAV). The grid sits at the top of Enemies' group.
    TB.top("the grid")
    sstep("grid: open", function()
        local okG, gs = TB.gridOk()
        local rows = TB.grid() or {}
        local card, tile
        for _, row in ipairs(rows) do for _, it in ipairs(row) do
            if it.frame and not tile then tile = it.frame end
            if not it.frame and not card then card = it.w end
        end end
        local rc, rt = card and absR(card), tile and absR(tile)
        local sameSize = rc and rt and math.abs((rc.r - rc.l) - (rt.r - rt.l)) <= 2 and math.abs((rc.b - rc.t) - (rt.b - rt.t)) <= 2
        check(okG and sameSize == true, "GRIDOPEN core's grid (one VerticalBox, alone in its container: ENEMYSLOTBOX, or the game's Forms grid since V8.3.3) of 2 rows of 7: %s; a tile %s px, a card %s px",
            gs, rt and string.format("%.0fx%.0f", rt.r - rt.l, rt.b - rt.t) or "?", rc and string.format("%.0fx%.0f", rc.r - rc.l, rc.b - rc.t) or "?")
        -- story 40: counts the opens this scenario did (ten and the eleventh in `screen`)
        check(Z.g1 ~= nil and Z.g1 == Z.g3 and Z.g1:sub(1, 5) ~= "none:" and (Z.gridGood or 0) >= Z.opened - (Z.opened > 1 and 1 or 0),
            "GRIDREOPEN the same 2 x 7 on each of %d opens and this one (%d good), and the grid unchanged by a tab move and back (%s)",
            Z.opened - 1, Z.gridGood or 0, tostring(Z.g1 == Z.g3))
        check(rowW("other") == nil and TB.ours("enemies") == TB.OURS.enemies,
            "NOOTHERROW no Other enemies row in the box or a group; Enemies holds %s", TB.rows("enemies"))
        Z.row2 = nil
        for _, it in ipairs(rows[2] or {}) do if not it.frame then Z.row2 = it.key break end end
        if not check(Z.row2 ~= nil, "GRIDROW2 row 2 holds a game card (%s)", tostring(Z.row2)) then Z.row2 = "bat" end
    end)
    shot("screen-grid")
    -- GRIDNAV (game update V8.3.3 story 32: the game's own grid navigation, measured; story 22's two rows of ours stopped at the row
    -- ends): focus on row 1's first card, then real arrow keys: Right x6 walks row 1, the 7th Right wraps to row 2's first card,
    -- Down from there leaves the grid for the Enemies row below it, Up from that row comes back to row 2's last card, Up again to
    -- row 1's last. The grid's top edge (one more Up) is only logged.
    req("grid: nav hover away", function() local x, y = pointOf(screen(), 0.04, 0.5) if x then return string.format("move %d %d", x, y) end end, 1)
    sstep("grid: nav focus", function()
        local rows = TB.grid() or {}
        local first = rows[1] and rows[1][1]
        local b = first and prop(first.w, "Button_48")
        if b then pcall(function() b:SetKeyboardFocus() end) end
        return after(1.5), 4
    end)
    sstep("grid: nav start", function()
        -- focus again if something took it while waiting (a closing window hands focus on)
        if TB.at(TB.focusAt()) ~= "1,1" then
            local rows = TB.grid() or {}
            local b = rows[1] and rows[1][1] and prop(rows[1][1].w, "Button_48")
            if b then pcall(function() b:SetKeyboardFocus() end) end
        end
        Z.nav = { start = TB.focusWhere(), path = {} }
        -- the grid's items as laid out: each item's focusable button, its rect on screen, enabled and focusable
        for r, row in ipairs(TB.grid() or {}) do
            local t = {}
            for c, it in ipairs(row) do
                local b = prop(it.w, "Button_48") or prop(it.w, "Btn") or it.w
                local rr = b and absR(b)
                t[#t + 1] = ("%d,%d %s %s rect=%s en=%s foc=%s"):format(r, c, it.key, b and classOf(b) or "?",
                    rr and ("%.0f..%.0f x %.0f..%.0f"):format(rr.l, rr.r, rr.t, rr.b) or "?",
                    tostring(try(function() return b:GetIsEnabled() end)), tostring(try(function() return b.IsFocusable end)))
            end
            say("GRIDLAYOUT row %d: %s", r, table.concat(t, " | "))
        end
        return after(0.5), 3
    end)
    local function navKey(label, k)
        req("grid: " .. label, function() return "key " .. k end, 0.5)
        sstep("grid: after " .. label, function()
            local at = TB.focusWhere()
            Z.nav.path[#Z.nav.path + 1] = at
            say("GRIDNAVSTEP %s -> %s", label, at)
        end)
    end
    local function isCard(w) return type(w) == "string" and w:match("^%d+,%d+$") ~= nil end
    local function rowEdge(label, k, field)
        req("grid: " .. label, function() return "key " .. k end, 0.5)
        sstep("grid: after " .. label, function()
            local row = TB.focusRow()
            Z.nav[field] = row or TB.focusWhere()
            Z.nav[field .. "At"] = TB.focusWhere()
            say("GRIDNAVSTEP %s -> row %s (%s)", label, tostring(row), TB.focusWhere())
        end)
    end
    for i = 1, 7 do navKey("Right " .. i, "RIGHT") end
    sstep("grid: nav right", function() Z.nav.right = Z.nav.path[#Z.nav.path] end)
    navKey("Down", "DOWN")
    sstep("grid: nav down", function() Z.nav.down = Z.nav.path[#Z.nav.path] Z.nav.downRow = TB.focusRow() end)
    navKey("Up", "UP")
    sstep("grid: nav up", function() Z.nav.up = Z.nav.path[#Z.nav.path] end)
    navKey("Up (row 1)", "UP")
    sstep("grid: nav up2", function() Z.nav.up2 = Z.nav.path[#Z.nav.path] end)
    rowEdge("Up (top edge)", "UP", "edgeUp")
    sstep("grid: nav focus 2,7", function()
        local rows = TB.grid() or {}
        local it = rows[2] and rows[2][#rows[2]]
        local b = it and (prop(it.w, "Button_48") or prop(it.w, "Btn") or it.w)
        if b then pcall(function() b:SetKeyboardFocus() end) end
        return after(0.6), 3
    end)
    sstep("grid: nav at 2,7", function() Z.nav.at27 = TB.focusWhere() end)
    rowEdge("Down (row 2)", "DOWN", "edgeDown")
    sstep("grid: nav check", function()
        local n = Z.nav
        -- below = a child of Enemies' group after the game's Forms grid (NNWorldVirusGrid, which holds ENEMYSLOTBOX)
        local below, after = false, false
        for name in TB.rows("enemies"):gmatch("[^,]+") do
            if after and name == n.edgeDown then below = true end
            if name == "NNWorldVirusGrid" then after = true end
        end
        local row1 = true
        for i = 1, 6 do if n.path[i] ~= "1," .. (i + 1) then row1 = false end end
        check(n.start == "1,1" and row1 and n.right == "2,1" and not isCard(n.down) and n.up == "2,7" and n.up2 == "1,7"
            and n.at27 == "2,7" and below,
            "GRIDNAV real arrow keys from row 1's first card: Right x6 along row 1 (%s), the 7th wraps to %s (want 2,1); Down from there %s (want the row below the grid); Up %s (want 2,7), Up %s (want 1,7), Up again %s (%s, logged only); Down from %s %s (want an Enemies row below the grid); start %s; path %s",
            tostring(row1), n.right, n.down, n.up, n.up2, tostring(n.edgeUp), tostring(n.edgeUpAt), tostring(n.at27), tostring(n.edgeDown), n.start, table.concat(n.path, " / "))
    end)    -- focus back on the Enemies tab (a real click), where story 21's popup steps start from
    tabClick("to enemies (after the grid keys)", "enemies")
    tabIs("click: enemies (after the grid keys)", "enemies")
    sstep("pop: scroll to Meek", function() scrollToW(meek, true) return after(1), 3 end)
    sstep("pop: taken", function() return function() return POP.taken("meek") end, 8, "the cards taken over" end)
    -- POPHOVER: a real hover on the Meek card shows the game's enemy panel with our values.
    req("hover away", function() local x, y = pointOf(prop(screen(), "Button_216"), 0.5, 0.5) if x then return string.format("move %d %d", x, y) end end)
    req("hover Meek", function() local x, y = pointOf(meek(), 0.5, 0.5) if x then return string.format("move %d %d", x, y) end end, 2.5)
    shot("screen-tip")
    sstep("pop: hover check", function()
        local hovered = try(function() return btnOf(meek()):IsHovered() end)
        local t = POP.tip("meek") or {}
        local av = POP.available("meek")
        -- Story 21: nothing custom: only Click for options; no STATUS line (collapsed); the game's name and threat
        check(hovered == true and t.class == "W_ToolTip_EnemySelect_C" and t.text == POP.HINT and t.statusVis == 1 and (t.nameLen or 0) > 0
            and type(t.threat) == "number",
            "POPHOVER a real hover on Meek: hovered %s; its tooltip %s with our text '%s', the STATUS line collapsed (%s), threat %s (Available %s), the game's name (%d bytes)",
            tostring(hovered), tostring(t.class), tostring(t.text and (t.text:gsub("\n", " / "))), tostring(t.statusVis), tostring(t.threat), tostring(av), t.nameLen or 0)
    end)
    -- POPCLICK: a real click opens Meek's popup without toggling it; focus on its first control.
    sstep("pop: before the click", function() Z.av, Z.gi = POP.available("meek"), POP.gi("meek") end)
    click("Meek card", meek)
    waitThen("click check", function() return POP.isFor("meek") and POP.focused(POP.get("p-on")) end, 4, function()
        local av, gi = POP.available("meek"), POP.gi("meek")
        check(POP.isFor("meek") and av == Z.av and gi == Z.gi, "POPCLICK a real click on Meek: its popup open, no toggle (Available %s -> %s, GI %s -> %s)",
            tostring(Z.av), tostring(av), tostring(Z.gi), tostring(gi))
        check(POP.focused(POP.get("p-on")), "POPFOCUS the popup's first control (Enabled) has keyboard focus")
        local d = POP.text("p-desc")
        check(POP.shown("p-desc") and type(d) == "string" and #d > 0 and POP.ticked("p-on") == av and POP.shown("p-kill"),
            "POPFILL the game's description shown (%d bytes), Enabled %s, an Insta-kill box", d and #d or 0, tostring(POP.ticked("p-on")))
        killBoxCheck(POP.get("p-kill"), "open", false)
    end)
    shot("screen-popup")
    tabKey("with the popup open", "E")
    sstep("tab: popup", function()
        check(POP.isFor("meek") and TB.cur() == "enemies", "TABPOPUP E (RB's key) with the enemy popup open: no switch (%s), the popup open (%s)", tostring(TB.cur()), tostring(POP.isFor("meek")))
    end)
    -- POPENABLE: untick and re-tick Enabled; the card and the game instance follow (story 21: the tooltip has no STATUS).
    click("Enabled off", function() return POP.get("p-on") end)
    sstep("pop: enabled off", function()
        Z.off = { POP.available("meek"), POP.gi("meek"), POP.ticked("p-on") }
        say("POPENABLE off: Available %s GI %s box %s", tostring(Z.off[1]), tostring(Z.off[2]), tostring(Z.off[3]))
    end)
    click("Enabled on", function() return POP.get("p-on") end)
    sstep("pop: enabled on", function()
        local on = { POP.available("meek"), POP.gi("meek"), POP.ticked("p-on") }
        check(Z.off[1] == false and Z.off[2] == false and Z.off[3] == false and on[1] == true and on[2] == true and on[3] == true,
            "POPENABLE untick and re-tick by real clicks: Available, GI entry and box %s,%s,%s then %s,%s,%s",
            tostring(Z.off[1]), tostring(Z.off[2]), tostring(Z.off[3]), tostring(on[1]), tostring(on[2]), tostring(on[3]))
    end)
    -- POPDMG: a real drag on the popup's slider (Default sits at 100), then 150 typed.
    req("drag Meek damage", function()
        local bar = prop(POP.get("p-dmg"), "Bar")
        local x1, y = pointOf(bar, 100 / 500, 0.5)
        local x2 = pointOf(bar, 0.3, 0.5)
        if x1 and x2 then return string.format("drag %d %d %d %d", x1, y, x2, y) end
    end, 1.5)
    sstep("pop: dragged", function()
        local val, box = POP.slider()
        local v = tonumber(box)
        check(v ~= nil and v ~= 100 and v >= 110 and v <= 220 and math.floor(v / 5) * 5 == v and near(val, v), "POPDMG a real drag on Meek's damage: box '%s' bar %s", tostring(box), fmtv(val))
    end)
    typeInto("meek 150", "dmg.meek", "150")
    sstep("pop: 150", function()
        local val, box = POP.slider()
        check(box == "150" and near(val, 150), "POPDMG 150 typed: box '%s' bar %s", tostring(box), fmtv(val))
    end)
    -- POPKILL: a real click on Insta-kill; the tooltip's summary follows.
    click("Meek Insta-kill", function() return POP.get("p-kill") end)
    sstep("pop: tip check", function()
        -- Story 21: Meek with Damage 150% (and its Insta-kill), Stalker with nothing custom; the STATUS line collapsed
        local m, st = POP.tip("meek") or {}, POP.tip("stalker") or {}
        check(m.text == "Damage 150% \u{B7} Insta-kill\n" .. POP.HINT and st.text == POP.HINT and m.statusVis == 1 and st.statusVis == 1
            and type(m.threat) == "number" and type(st.threat) == "number" and (st.nameLen or 0) > 0,
            "TIP Meek '%s', Stalker '%s': the name, the difficulty (threat %s, %s), the summary only when custom, Click for options; no STATUS line (%s, %s)",
            tostring(m.text and (m.text:gsub("\n", " / "))), tostring(st.text and (st.text:gsub("\n", " / "))), tostring(m.threat), tostring(st.threat),
            tostring(m.statusVis), tostring(st.statusVis))
    end)
    sstep("pop: kill check", function()
        killBoxCheck(POP.get("p-kill"), "click", true)
        local t = POP.tip("meek") or {}
        check(t.text == "Damage 150% \u{B7} Insta-kill\n" .. POP.HINT, "POPKILL the tooltip after 150 and Insta-kill: '%s'", tostring(t.text and (t.text:gsub("\n", " / "))))
    end)
    -- POPCLOSE: Escape closes it with focus on the card; Enter there opens it again; BACK closes it.
    keyReq("Escape", "ESCAPE", 1)
    waitThen("escape check", function() return not POP.isOpen() and POP.focused(btnOf(meek())) end, 3, function()
        check(not POP.isOpen() and POP.focused(btnOf(meek())), "POPCLOSE Escape: the popup closed (%s), keyboard focus on the Meek card (%s), not the hidden menu",
            tostring(not POP.isOpen()), tostring(POP.focused(btnOf(meek()))))
    end)
    sstep("pop: before Enter", function() Z.av = POP.available("meek") end)
    keyReq("Enter on the card", "ENTER", 1)
    waitThen("enter check", function() return POP.isFor("meek") end, 4, function()
        check(POP.isFor("meek") and POP.available("meek") == Z.av, "POPCLOSE Enter on the focused card opens Meek's popup again (no toggle: Available %s)", tostring(POP.available("meek")))
    end)
    click("BACK", function() return POP.backW() end)
    waitThen("back check", function() return not POP.isOpen() and POP.focused(btnOf(meek())) end, 3, function()
        check(not POP.isOpen() and POP.focused(btnOf(meek())), "POPCLOSE BACK: the popup closed (%s), focus on the Meek card (%s)", tostring(not POP.isOpen()), tostring(POP.focused(btnOf(meek()))))
    end)
    -- Story 21 (DISMISS): opened again by Enter on the card, closed by a real click on the backdrop (left of the card).
    keyReq("Enter for the dismiss", "ENTER", 1)
    waitThen("dismiss open", function() return POP.isFor("meek") end, 4, function() end)
    req("click outside the popup", function()
        -- the create-world screen fills the viewport and the popup's card sits in its middle: 4 % from its left edge
        -- is on the popup's backdrop
        local x, y = pointOf(screen(), 0.04, 0.5)
        if x then return string.format("click %d %d", x, y) end
    end, 1)
    waitThen("dismiss check", function() return not POP.isOpen() and POP.focused(btnOf(meek())) end, 3, function()
        check(not POP.isOpen() and POP.focused(btnOf(meek())), "DISMISS a click outside the popup: closed as B (%s), focus on the Meek card (%s)",
            tostring(not POP.isOpen()), tostring(POP.focused(btnOf(meek()))))
    end)
    -- Story 22 (after the Meek popup's first open, whose focus POPFOCUS checks): GRIDTIP, GRIDCLICK, GRIDNAV.
    tabClick("to enemies (grid)", "enemies")
    tabIs("click: enemies (grid)", "enemies")
    req("grid: hover away", function() local x, y = pointOf(prop(screen(), "Button_216"), 0.5, 0.5) if x then return string.format("move %d %d", x, y) end end)
    req("grid: hover row 2", function() local x, y = pointOf(POP.card(Z.row2), 0.5, 0.5) if x then return string.format("move %d %d", x, y) end end, 2.5)
    sstep("grid: tip", function()
        local c = POP.card(Z.row2)
        local hovered = c and try(function() return prop(c, "Button_48"):IsHovered() end)
        local t = POP.tip(Z.row2) or {}
        check(hovered == true and t.class == "W_ToolTip_EnemySelect_C" and type(t.text) == "string" and t.text:find(POP.HINT, 1, true) ~= nil,
            "GRIDTIP a real hover on %s in row 2: hovered %s, its tooltip %s with our text", tostring(Z.row2), tostring(hovered), tostring(t.class))
    end)
    click("grid: row 2 card", function() return POP.card(Z.row2) end)
    sstep("grid: row 2 popup", function()
        return function() return POP.isFor(Z.row2) end, 4, "the popup for the row 2 card"
    end)
    sstep("grid: row 2 clicked", function()
        Z.gc1 = POP.isFor(Z.row2)
        say("NOTE GRIDFOCUS the row 2 card's popup: Enabled has keyboard focus %s", tostring(POP.focused(POP.get("p-on"))))
    end)
    click("grid: BACK (card)", function() return POP.backW() end)
    sstep("grid: card popup closed", function() return function() return not POP.isOpen() end, 4, "the row 2 card's popup closed" end)
    click("grid: Leech tile", function() return otherW("leech") end)
    sstep("grid: leech popup", function()
        return function() return POP.isFor("leech") end, 4, "the Leech's popup from its tile"
    end)
    sstep("grid: leech clicked", function()
        check(Z.gc1 == true and POP.isFor("leech"), "GRIDCLICK real clicks: %s in row 2 opens its popup (%s), the Leech tile opens the Leech's (%s)",
            tostring(Z.row2), tostring(Z.gc1), tostring(POP.isFor("leech")))
    end)
    click("grid: BACK (tile)", function() return POP.backW() end)
    sstep("grid: tile popup closed", function() return function() return not POP.isOpen() end, 4, "the Leech's popup closed" end)
    sstep("grid: scroll back", function()
        local s = screen()
        local sb = s and rootOf(s) and findIn(rootOf(s), "ScrollBox_54")
        if sb then pcall(function() sb:ScrollToStart() end) end
        return after(0.5), 3
    end)
    -- POPREFUSE: every enemy but Stalker and the Worm switched off through their popups (Lua clicks: the mod's
    -- runOriginal), then Stalker unticked: refused, the note shown; everything put back.
    sstep("pop: refuse setup", function()
        Z.init = {}
        for _, k in ipairs(POP.CARDS) do Z.init[k] = POP.available(k) end
        Z.offList = {}
        for _, k in ipairs({ "slugQueen", "meek", "mimic", "psycho", "husk", "watcher", "apex" }) do if Z.init[k] then Z.offList[#Z.offList + 1] = k end end
        say("POPREFUSE start: %d to switch off; Stalker %s", #Z.offList, tostring(Z.init.stalker))
        if not check(Z.init.stalker == true, "POPREFUSE Stalker is enabled to start with") then Z.abort = true end
    end)
    plan("refuse", function()
        local a = {}
        for _, k in ipairs(Z.offList) do a[#a + 1] = openFor(k) a[#a + 1] = setOn(k, false) end
        a[#a + 1] = openFor("stalker")
        a[#a + 1] = { run = function() POP.press("p-on") end, wait = function() return POP.shown("p-note") end }
        return a
    end, 60)
    shot("screen-refused")
    sstep("pop: refuse check", function()
        check(POP.available("stalker") == true and POP.gi("stalker") == true and POP.ticked("p-on") == true and POP.shown("p-note") and POP.text("p-note") == POP.REFUSED,
            "POPREFUSE Stalker, the last enemy besides the Worm: refused (Available %s, GI %s, box %s), the note shown",
            tostring(POP.available("stalker")), tostring(POP.gi("stalker")), tostring(POP.ticked("p-on")))
    end)
    plan("restore", function()
        local a = {}
        for _, k in ipairs(Z.offList) do a[#a + 1] = openFor(k) a[#a + 1] = setOn(k, true) end
        a[#a + 1] = escape()
        return a
    end, 60)
    sstep("pop: restore check", function()
        local bad = {}
        for _, k in ipairs(POP.CARDS) do if POP.available(k) ~= Z.init[k] or POP.gi(k) ~= Z.init[k] then bad[#bad + 1] = k end end
        check(#bad == 0, "POPREFUSE every card and game-instance entry back as found%s", #bad > 0 and (": " .. table.concat(bad, ",")) or "")
    end)
    -- POPOTHER: the Leech tile (story 22: in the grid); its Enabled flips DisableLeeches and the game's own checkbox.
    sstep("pop: scroll to Other", function() scrollToW(function() return otherW("leech") end, true) return after(1), 3 end)
    sstep("pop: other before", function()
        local cs = screen()
        Z.dl, Z.cb = cs and try(function() return cs.DisableLeeches end), cs and try(function() return cs.CheckBox_11:IsChecked() end)
        check(otherW("leech") ~= nil and otherW("infectedDog") ~= nil and otherW("infectedPlayer") ~= nil and otherW("monster") ~= nil,
            "POPOTHERROW the grid has the Leech, Infected Dog, Infected Player and Playable Enemy tiles")
        -- Story 21: the rename (the game says "Playable Enemy"); story 22: the tile's two lines
        local lbl = prop(otherW("monster"), "Label")
        local txt = lbl and str(try(function() return lbl:GetText() end))
        check(txt == "PLAYABLE\nENEMY", "RENAME the Playable Enemy tile reads '%s' (want 'PLAYABLE / ENEMY')", tostring(txt and txt:gsub("\n", " / ")))
    end)
    click("Leech button", function() return otherW("leech") end)
    waitThen("leech open", function() return POP.isFor("leech") end, 4, function()
        check(POP.isFor("leech") and not POP.shown("p-desc") and not POP.shown("p-kill") and POP.ticked("p-on") == (Z.dl == false),
            "POPOTHER Leech's popup: no description, no Insta-kill, Enabled %s = not DisableLeeches (%s)", tostring(POP.ticked("p-on")), tostring(Z.dl))
    end)
    click("Leech Enabled", function() return POP.get("p-on") end)
    sstep("pop: leech flipped", function()
        local cs = screen()
        Z.dl2, Z.cb2 = cs and try(function() return cs.DisableLeeches end), cs and try(function() return cs.CheckBox_11:IsChecked() end)
    end)
    click("Leech Enabled back", function() return POP.get("p-on") end)
    sstep("pop: leech back", function()
        local cs = screen()
        local dl3, cb3 = cs and try(function() return cs.DisableLeeches end), cs and try(function() return cs.CheckBox_11:IsChecked() end)
        check(type(Z.dl) == "boolean" and Z.dl2 == not Z.dl and Z.cb2 == not Z.cb and dl3 == Z.dl and cb3 == Z.cb,
            "POPOTHER Leech's Enabled flips DisableLeeches (%s -> %s -> %s) and the game's checkbox (%s -> %s -> %s), restored",
            tostring(Z.dl), tostring(Z.dl2), tostring(dl3), tostring(Z.cb), tostring(Z.cb2), tostring(cb3))
    end)
    keyReq("Escape Leech", "ESCAPE", 1)
    -- The Bat card (clipped by its row at 1280x720): scrolled into view, a real click opens its popup.
    sstep("pop: scroll to the Bat", function() scrollToW(function() return POP.card("bat") end, true) Z.bav = POP.available("bat") return after(1), 3 end)
    click("Bat card", function() return POP.card("bat") end)
    waitThen("bat open", function() return POP.isFor("bat") end, 4, function()
        check(POP.isFor("bat") and not POP.shown("p-kill") and POP.available("bat") == Z.bav, "POPBAT a real click on the Bat card: its popup (no Insta-kill), no toggle (Available %s)", tostring(POP.available("bat")))
    end)
    keyReq("Escape Bat", "ESCAPE", 1)
    -- For the preset (POPPRESET): Mimic switched off through its popup, so DT7-A is saved with it off.
    if Z.has("rows") then
    sstep("pop: scroll to the cards", function() scrollToW(meek, true) return after(1), 3 end)
    plan("Mimic off", function() return { openFor("mimic"), setOn("mimic", false), escape() } end, 30)
    end
    end -- part enemies

    if Z.has("rows") then -- part rows (its second half): the preset DT7-A
    if not Z.has("enemies") then
        -- Rows alone: what the enemies part leaves for DT7-A, set up the same way and judged by nothing here: the cards as
        -- found (Z.init, Z.dl: POPLEFT compares with them), Meek at 150 with Insta-kill ticked, Mimic off.
        tabClick("to enemies (DT7-A setup)", "enemies")
        tabIs("click: enemies (DT7-A setup)", "enemies")
        sstep("pop: setup scroll to the cards", function() scrollToW(meek, true) return after(1), 3 end)
        sstep("pop: setup taken", function() return function() return POP.taken("meek") end, 8, "the cards taken over" end)
        sstep("pop: setup as found", function()
            Z.init = {}
            for _, k in ipairs(POP.CARDS) do Z.init[k] = POP.available(k) end
            local cs = screen()
            Z.dl = cs and try(function() return cs.DisableLeeches end)
            say("SETUP DT7-A: the cards as found %s, DisableLeeches %s", tostring(Z.init.meek), tostring(Z.dl))
        end)
        plan("setup Meek's popup", function() return { openFor("meek") } end, 30)
        typeInto("setup meek 150", "dmg.meek", "150")
        click("setup Meek Insta-kill", function() return POP.get("p-kill") end)
        plan("setup Mimic off", function() return { escape(), openFor("mimic"), setOn("mimic", false), escape() } end, 30)
    end
    sstep("sc: scroll back", function()
        local s = screen()
        local sb = s and rootOf(s) and findIn(rootOf(s), "ScrollBox_54")
        if sb then pcall(function() sb:ScrollToStart() end) end
        return after(1), 3
    end)

    -- A preset: Enemy Damage 17 (Cold back to Default) saved as DT7-A on Hard; 40 typed; None leaves the rows; the
    -- screen put on Easy; DT7-A brings 17 back and the Default rows follow its Hard.
    tabClick("to expedition (preset)", "expedition")
    tabIs("click: expedition (preset)", "expedition")
    typeInto("cold empty", "cold", "")
    tabClick("to enemies (preset)", "enemies")
    tabIs("click: enemies (preset)", "enemies")
    typeInto("ed 17", "enemyDamage", "17")
    sstep("sc: save", function()
        drive("save " .. PREFIX .. "A", function(cs)
            local before = #presetNames(cs)
            local okN = pcall(function() cs.PresetName = PREFIX .. "A" end)
            if not okN or str(cs.PresetName) ~= PREFIX .. "A" then cs[H_TEXT](cs, FText(PREFIX .. "A")) say("NAME set through the text-changed handler") end
            cs[H_SAVE](cs)
            if #presetNames(cs) ~= before + 1 then error("the game's preset count didn't grow") end
        end)
        return after(1), 3
    end)
    -- Story 16: after the save, Mimic back on and Meek's Insta-kill unticked through the popup (the select brings both
    -- back from DT7-A: POPPRESET).
    plan("after the save", function()
        return { openFor("mimic"), setOn("mimic", true), openFor("meek"),
                 { run = function() if POP.ticked("p-kill") then POP.press("p-kill") end end, wait = function() return POP.ticked("p-kill") == false end },
                 escape() }
    end, 30)
    typeInto("ed 40", "enemyDamage", "40")
    sstep("sc: None", function()
        drive("select None", function(cs) selectAt(cs, 0, "None") end)
        return after(1), 3
    end)
    sstep("sc: None check", function()
        local val, box = sstate("enemyDamage")
        check(box == "40" and near(val, 40), "SCNONE None leaves the rows: Enemy Damage box '%s' bar %s (want 40)", tostring(box), fmtv(val))
    end)
    sstep("sc: Easy", function()
        drive("Difficulty Easy (handler)", function(cs)
            local msb = cs.MultipleSelectBox_6
            local idx
            local items = msb.Items
            for i = 1, math.min(items:GetArrayNum(), 16) do if str(items[i]) == "Easy" then idx = i - 1 end end
            if not idx then error("no Easy option") end
            msb:SetSelectedOption(idx)
            cs[H_DIFF](cs, "Easy", idx)
        end)
        return after(1), 3
    end)
    sstep("sc: Easy check", function()
        local d = diffState()
        local _, _, ch = sstate("cold")
        check(d == 3 and ch == "50", "SCEASY the screen on Easy before the select: Diffculty %s, Cold hint %s (want 3, 50)", tostring(d), tostring(ch))
    end)
    plan("Meek's popup for the select", function() return { openFor("meek") } end, 10)
    sstep("sc: select A", function()
        drive("select " .. PREFIX .. "A", function(cs)
            local pos
            for i, n in ipairs(presetNames(cs)) do if n == PREFIX .. "A" then pos = i end end
            if not pos then error("no preset " .. PREFIX .. "A") end
            selectAt(cs, pos, PREFIX .. "A")
        end)
        return after(1), 3
    end)
    sstep("sc: select A check", function()
        local val, box = sstate("enemyDamage")
        check(box == "17" and near(val, 17), "SCPRESET DT7-A shows Enemy Damage 17: box '%s' bar %s", tostring(box), fmtv(val))
        local d = diffState()
        local cv, cb, ch = sstate("cold")
        check(d == 1 and cb == "" and ch == "133" and near(cv, 133), "SCPRESETDIFF the Default rows follow DT7-A's Hard: Diffculty %s, Cold box '%s' hint %s slider %s (want 1, empty, 133)",
            tostring(d), tostring(cb), tostring(ch), fmtv(cv))
        -- Story 16 (POPPRESET): the open popup shows DT7-A's Meek (150, Insta-kill ticked); DT7-A turned Mimic off (the
        -- game's own preset load), and its tooltip says DISABLED.
        killBoxCheck(POP.get("p-kill"), "select", true) -- DT7-A was saved with Meek's box ticked
        local pv, pb = POP.slider()
        check(POP.isFor("meek") and pb == "150" and near(pv, 150) and POP.available("mimic") == false,
            "POPPRESET DT7-A selected: Meek's open popup shows 150 (box '%s' bar %s); Mimic Available %s",
            tostring(pb), fmtv(pv), tostring(POP.available("mimic")))
    end)
    -- After a Lua-driven preset select with the popup open (not a player's path: the popup's backdrop covers the
    -- preset selector), keyboard focus may sit outside the window, so Escape doesn't reach it (VM, 2026-11-22: three
    -- runs in a row). Where focus is gets a NOTE; the popup closes by a real click on its BACK button.
    sstep("pop: focus after the select", function()
        say("NOTE POPFOCUSSELECT after the select: Enabled has keyboard focus %s", tostring(POP.focused(POP.get("p-on"))))
    end)
    click("BACK after the select", function() return POP.backW() end)
    waitThen("close after the select", function() return not POP.isOpen() end, 5, function()
        check(not POP.isOpen(), "POPCLOSESELECT BACK after the select: the popup closed (%s)", tostring(not POP.isOpen()))
    end)
    -- Story 21 (TABPRESET): on Supplies, the screen put on Easy and DT7-A (saved on Hard) selected again, both through the
    -- game's handlers while Expedition (the Difficulty picker) is not shown; Expedition then shows DT7-A's Difficulty.
    tabClick("to supplies (preset select)", "supplies")
    tabIs("click: supplies (preset select)", "supplies")
    sstep("tab: Easy and DT7-A on supplies", function()
        drive("Difficulty Easy on supplies (handler)", function(cs)
            local msb = cs.MultipleSelectBox_6
            local idx
            local items = msb.Items
            for i = 1, math.min(items:GetArrayNum(), 16) do if str(items[i]) == "Easy" then idx = i - 1 end end
            if not idx then error("no Easy option") end
            msb:SetSelectedOption(idx)
            cs[H_DIFF](cs, "Easy", idx)
        end)
        drive("select " .. PREFIX .. "A on supplies", function(cs)
            local pos
            for i, n in ipairs(presetNames(cs)) do if n == PREFIX .. "A" then pos = i end end
            if not pos then error("no preset " .. PREFIX .. "A") end
            selectAt(cs, pos, PREFIX .. "A")
        end)
        return after(1), 3
    end)
    tabClick("to expedition (preset shown)", "expedition")
    tabIs("click: expedition (preset shown)", "expedition", function(okT)
        local cs = screen()
        local d = cs and num(try(function() return cs.Diffculty end))
        local opt = cs and str(try(function() return cs.MultipleSelectBox_6.SelectedOption end))
        check(okT and d == 1 and opt == "Hard", "TABPRESET DT7-A selected on Supplies, then Expedition: its Difficulty shows (%s, Diffculty %s)", tostring(opt), tostring(d))
    end)
    shot("screen-preset")
    sstep("sc: delete A", function()
        drive("delete " .. PREFIX .. "A", function(cs) if not deletePreset(cs, PREFIX .. "A") then error("no preset " .. PREFIX .. "A") end end)
        return after(1), 3
    end)
    -- the cards' tab first: the popup gives focus back to its card on close (story 21)
    tabClick("to enemies (Mimic back on)", "enemies")
    tabIs("click: enemies (Mimic back on)", "enemies")
    plan("Mimic back on", function() return { openFor("mimic"), setOn("mimic", true), escape() } end, 30)
    sstep("pop: left as found", function()
        local bad = {}
        for _, k in ipairs(POP.CARDS) do if POP.available(k) ~= Z.init[k] or POP.gi(k) ~= Z.init[k] then bad[#bad + 1] = k end end
        local cs = screen()
        local dl = cs and try(function() return cs.DisableLeeches end)
        check(#bad == 0 and dl == Z.dl, "POPLEFT the cards, the game instance and DisableLeeches as found%s", #bad > 0 and (": " .. table.concat(bad, ",")) or "")
    end)
    end -- part rows (second half)

    if Z.has("tabs") then -- part tabs (its second half): the panel's back
    -- One more real Back and START GAME: the rows start Default on Normal again (story 6's rule).
    -- Story 21 (review): B BACK on Supplies closes the panel with the values kept (TABBACK); E while it is closed switches
    -- nothing (TABCLOSED: core drops it, the bar isn't drawn); CONFIGURE again shows a tab with that tab's hints (TABREOPEN).
    tabClick("to supplies (BACK)", "supplies")
    tabIs("click: supplies (BACK)", "supplies", function() local _, box = sstate("enemyDamage") Z.backBox = box end)
    click("B BACK", function() return TB.hintW("back") end)
    sstep("tab: back check", function()
        local s = screen()
        local v = s and try(function() return prop(s, "Overlay_0"):GetVisibility() end)
        local _, box = sstate("enemyDamage")
        if s then -- (diagnosis, story 32: the shot after B BACK draws no screen at all)
            local function vis(n) local w = prop(s, n) return w and try(function() return w:GetVisibility() end) end
            local surf = rootOf(s) and findIn(rootOf(s), "NNStartSurface")
            say("NOTE TABBACK after the click: screen visibility %s, Overlay_0 %s, Overlay_2 %s, Back %s, Create_3 %s, NNStartSurface %s, CreateServer_C live %d",
                tostring(try(function() return s:GetVisibility() end)), tostring(vis("Overlay_0")), tostring(vis("Overlay_2")), tostring(vis("Back")),
                tostring(vis("Create_3")), tostring(surf and try(function() return surf:GetVisibility() end)), #(FindAllOf("CreateServer_C") or {}))
        end
        -- Story 47: B BACK presses the game's own CONFIRM, so the START GAME page (Overlay_2, CONFIGURE's parent) is shown again
        -- and CONFIGURE and everything above it is shown. Story 46: the Blueprint handler alone left Overlay_2 Collapsed.
        local cfg = s and prop(s, "Button_216")
        local shownC, badC = chainShown(s, cfg)
        local ov2 = ancestorNamed(cfg, "Overlay_2")
        local v2 = ov2 and try(function() return ov2:GetVisibility() end)
        check(s ~= nil and (v == 1 or v == 2) and box == Z.backBox and shownC and (v2 == 0 or v2 == 4),
            "TABBACK a real click on B BACK: the panel closed (Overlay_0 %s), the screen open, the values kept (Enemy Damage '%s', was '%s'), the START GAME page shown (Overlay_2 %s), CONFIGURE and its parents shown %s",
            tostring(v), tostring(box), tostring(Z.backBox), tostring(v2), shownC and "yes" or tostring(badC))
    end)
    shot("screen-back0") -- (diagnosis, story 32) the screen after the click on B BACK, before E
    tabKey("while closed", "E")
    sstep("tab: closed check", function()
        local t0 = os.clock()
        return function()
            if os.clock() - t0 < 1 then return false end
            check(TB.cur() == "supplies", "TABCLOSED E with CONFIGURE closed: no switch (%s)", tostring(TB.cur()))
            return true
        end, 4, "tab: closed check"
    end)
    shot("screen-back")
    sstep("tab: before the reopen", function()
        local s = screen()
        local b = prop(s, "Button_216")
        local r = b and absR(b)
        local surf = s and rootOf(s) and findIn(rootOf(s), "NNStartSurface")
        say("NOTE TABREOPEN before: CONFIGURE (Button_216) visibility %s enabled %s rect %s; Overlay_0 %s; NNStartSurface %s",
            tostring(b and try(function() return b:GetVisibility() end)), tostring(b and try(function() return b:GetIsEnabled() end)),
            r and string.format("%.0f,%.0f-%.0f,%.0f", r.l, r.t, r.r, r.b) or "none", tostring(try(function() return prop(s, "Overlay_0"):GetVisibility() end)),
            tostring(surf and try(function() return surf:GetVisibility() end)))
    end)
    configure("reopen")
    -- The tab CONFIGURE shows again is the game's choice (its bar); the hint bar must be that tab's: RESET TAB (item 3) greyed
    -- (HitTestInvisible, 3) on Supplies only.
    sstep("tab: reopen", function()
        local t0 = os.clock()
        return function()
            if os.clock() - t0 < 1 then return false end
            local cur = TB.cur()
            local x = TB.hintW("3:1")
            local grey = x and try(function() return x:GetVisibility() end) == 3
            check(cur ~= nil and TB.ours(cur) == TB.OURS[cur] and grey == (cur == "supplies") and TB.scroll() == 0 and Z.deadClick == nil,
                "TABREOPEN CONFIGURE again on the same screen: %s shown with its rows of ours [%s], RESET TAB greyed %s, the scroll %s (want the tab's hints, at the top), the click itself opened it (dead click: %s)",
                tostring(cur), TB.ours(cur), tostring(grey), tostring(TB.scroll()), tostring(Z.deadClick))
            return true
        end, 5, "tab: reopen"
    end)
    -- UI design system story 3 (CW 1), corrected by game update V8.3.3 stories 46 and 47: a real Escape on the open CONFIGURE
    -- panel closes it through the game's own handling (the hint bar's back does not run on V8.3.3, so no HINTS back line); the
    -- screen stays (CWESC); then CONFIGURE again for the final CONFIRM and Back.
    req("CW escape", function() return "key ESCAPE" end, 1.5)
    sstep("tab: escape check", function()
        local s = screen()
        local v = s and try(function() return prop(s, "Overlay_0"):GetVisibility() end)
        -- Story 46: a real Escape closes the panel through the game's own handling; the hint bar's back does not run (no HINTS back
        -- line), so this checks what Escape does, not the mod's back. The START GAME page must be shown after it as well.
        local cfg = s and prop(s, "Button_216")
        local shownC, badC = chainShown(s, cfg)
        check(s ~= nil and (v == 1 or v == 2) and shownC,
            "CWESC a real Escape on CONFIGURE: the game closed the panel (Overlay_0 %s), the screen open, CONFIGURE and its parents shown %s", tostring(v), shownC and "yes" or tostring(badC))
    end)
    shot("screen-esc") -- (story 32) the screen after Escape closed the panel, against screen-back after the click on B BACK
    configure("after escape")
    sstep("sc: theme back after the tabs part", function()
        ModRef:SetSharedVariable(CORE_NAME:lower() .. ".ui.theme", Z.tabsThemeWas == nil and "auto" or Z.tabsThemeWas)
        say("CWTHEME the setting back to %s after the tabs part", tostring(Z.tabsThemeWas))
    end)
    end -- part tabs (second half)

    -- The screen is closed by CONFIRM and Back, then opened once more (rows: SCREOPEN; marks and the enemies' tail follow it).
    if Z.has("tabs") or Z.has("rows") or Z.has("enemies") then
        if not Z.has("tabs") and not Z.has("rows") then
            sstep("sc: scroll back (final)", function()
                local s = screen()
                local sb = s and rootOf(s) and findIn(rootOf(s), "ScrollBox_54")
                if sb then pcall(function() sb:ScrollToStart() end) end
                return after(1), 3
            end)
        end
        confirmBack("final")
    end
    if Z.has("rows") or Z.has("enemies") then openOnce(OPENS + 2) end
    if Z.has("rows") then
    sstep("sc: reopen check", function()
        local _, eb, eh = sstate("enemyDamage")
        local _, cb, ch = sstate("cold")
        check(eb == "" and eh == "25" and cb == "" and ch == "100", "SCREOPEN a new open starts Default on Normal: Enemy Damage box '%s' hint %s, Cold box '%s' hint %s (want empty 25, empty 100)",
            tostring(eb), tostring(eh), tostring(cb), tostring(ch))
    end)
    end
    -- Story 23: the custom-value dots, the badges, Y and X, the hints per tab (marks.lua, next to this file).
    if Z.has("marks") then
        local marksFn, marksErr = loadfile(scriptDir .. "\\marks.lua")
        if not marksFn then check(false, "MARKS marks.lua: %s", tostring(marksErr)) else
            marksFn()({ say = say, check = check, sstep = sstep, after = after, request = request, req = req, click = click, shot = shot,
                screen = screen, rootOf = rootOf, findIn = findIn, prop = prop, try = try, str = str, valid = valid, notDefault = notDefault,
                pointOf = pointOf, POP = POP, TB = TB, Z = Z, sstate = sstate, typeInto = typeInto, tabClick = tabClick, tabIs = tabIs,
                configure = configure, rowW = rowW, otherW = otherW, sliderW = sliderW, drive = drive, presetNames = presetNames,
                selectAt = selectAt, deletePreset = deletePreset, PREFIX = PREFIX, H = { TEXT = H_TEXT, SAVE = H_SAVE } })
        end
    end
    if Z.has("enemies") then -- part enemies (its tail): the popup after a reopen, and the screen's Back with it open
    if not Z.has("marks") then
        -- (marks leaves CONFIGURE open on Enemies; without it the reopened screen's panel is still closed)
        configure("popup after the reopen")
        tabClick("to enemies (after the reopen)", "enemies")
        tabIs("click: enemies (after the reopen)", "enemies")
    end
    plan("Meek's popup after the reopen", function()
        return { { run = function() end, wait = function() return POP.taken("meek") end }, openFor("meek") }
    end, 15)
    sstep("pop: reopen box", function() killBoxCheck(POP.get("p-kill"), "reopen", false) end)
    -- POPPARENT: the screen's Back with the popup open (its backdrop covers Back, so the game's handler is called).
    sstep("pop: Back with the popup open", function()
        drive("Back (handler) with the popup open", function(cs) cs[H_BACK](cs) end)
        return function() return not POP.isOpen() and screen() == nil end, 5, "the popup closed with the screen"
    end)
    sstep("pop: parent check", function()
        check(not POP.isOpen() and screen() == nil, "POPPARENT Back with the popup open: the screen and the popup closed")
    end)
    end -- part enemies (its tail)
    if Z.has("theme") then -- part theme (look.lua): the screen is closed here
        Z.loadLook()
        if Z.LK then Z.LK.themes() end -- UI design system story 5: CWTHEME (three more opens, the Theme setting each time)
        if Z.LK then Z.LK.mm() end -- UI design system story 6: Mod Manager's window once, for a shot beside Create World's (or a SKIP)
    end
    step("sc: close", function()
        local cs = screen()
        if cs then pcall(function() cs:RemoveFromParent() end) say("CLOSE the screen removed") end
        return after(1), 3
    end)
    else
    -- ------------------------------------------------------------ story 8: signal (two launches, saves kept)
    -- signal-a sets the rows on the screen the way a player would and saves DT8-SIGNAL; signal-b (the next launch)
    -- selects it, checks every row and hosts a friends-only solo match through the screen's Create button; the match
    -- part (grabs, cold, the computer's text) is the generic tail kept above. No dev.lua in either launch.
    local SIG = "DT8-SIGNAL"
    local SIGPREFIX = "DT8-"
    local H_CREATE = "BndEvt__CreateServer_Create_K2Node_ComponentBoundEvent_3_OnButtonClickedEvent__DelegateSignature"
    local MAPSAVE = "/Game/Graphics/MainMenu/MapSelect_Save.MapSelect_Save_C"
    -- The values the screen gets, in the rows' own text (the box shows what the model holds).
    local WANT = { { "enemyDamage", "25" }, { "spread", "20" }, { "revives", "8" }, { "classifiedTokens", "2" },
                   { "cold", "0" }, { "frostbite", "0" }, { "dmg.stalker", "200" } }
    local KMIN = { enemyDamage = 0, spread = 0, revives = 0, cold = 0, frostbite = 0, ["dmg.stalker"] = 0 }
    local KMAX = { enemyDamage = 200, spread = 50, revives = 20, cold = 400, frostbite = 20, ["dmg.stalker"] = 500 }
    local G = { fixRevives = false, sessionAt = nil }
    -- A step that asks for real input only when cond() holds (otherwise it does nothing).
    local function reqIf(label, cond, cmdOf, settle)
        sstep("sig: " .. label, function()
            if cond and not cond() then return end
            local cmd = cmdOf()
            if not check(cmd ~= nil, "SCPOINT %s has a point on screen", label) then Z.abort = true return end
            say("SCREQ %s: %s", label, cmd)
            return request(cmd), 40, label
        end)
        sstep("sig: settle " .. label, function() if cond and not cond() then return end return after(settle or 1.2), (settle or 1.2) + 3 end)
    end
    -- The settings list scrolled so a row is in view (its centre), before a click, a drag or typing on it.
    local function scrollTo(key)
        sstep("sig: scroll to " .. key, function()
            local s = screen()
            local sb = s and rootOf(s) and findIn(rootOf(s), "ScrollBox_54")
            local r = rowW(key)
            if sb and r then pcall(function() sb:ScrollWidgetIntoView(r, false, 2, 0) end) end
            return after(1), 3
        end)
    end
    local function typeRow(key, text, cond)
        scrollTo(key)
        reqIf("type " .. key .. " focus", cond, function()
            local x, y = pointOf(prop(sliderW(key), "Box"), 0.85, 0.5)
            if x then return string.format("click %d %d", x, y) end
        end)
        reqIf("type " .. key .. " text", cond, function() return "type " .. text end, 0.8)
        reqIf("type " .. key .. " enter", cond, function() return "key ENTER" end)
        sstep("sig: typed " .. key, function()
            if cond and not cond() then return end
            local val, box = sstate(key)
            check(box == text and near(val, tonumber(text)), "SIGTYPE %s typed %s: box '%s' bar %s", key, text, tostring(box), fmtv(val))
        end)
    end
    -- A real drag on a row's slider from its thumb to the value's point (target "min": past the bar's left end).
    local function dragRow(key, target)
        scrollTo(key)
        reqIf("drag " .. key, nil, function()
            local bar = prop(sliderW(key), "Bar")
            local val = sstate(key)
            local span = KMAX[key] - KMIN[key]
            local from = ((val or KMIN[key]) - KMIN[key]) / span
            local x1, y = pointOf(bar, from, 0.5)
            local r = bar and absR(bar)
            if not (x1 and r) then return nil end
            local x2 = target == "min" and math.floor(r.l - 40) or select(1, pointOf(bar, (target - KMIN[key]) / span, 0.5))
            return string.format("drag %d %d %d %d", x1, y, x2, y)
        end, 1.5)
    end
    -- Story 16: Stalker's damage is in the popup: opened by a Lua call of its card's click (once the mod has taken the
    -- cards over), closed by a real click on its BACK button (Escape after a Lua-called open: see POPFOCUSSELECT).
    local function sigPopup(key)
        sstep("sig: popup " .. key, function()
            local clicked = false
            return function()
                if POP.isFor(key) then return true end
                if not clicked and POP.taken(key) then clicked = true pcall(POP.luaClick, key) end
                return false
            end, 15, key .. "'s popup"
        end)
        sstep("sig: popup settle " .. key, function() return after(0.6), 3 end)
    end
    local function sigClose(key)
        sstep("sig: popup close " .. key, function()
            if not POP.isOpen() then return end
            local x, y = pointOf(POP.backW(), 0.5, 0.5)
            if not x then error("no BACK button on " .. key .. "'s popup") end
            return request(string.format("click %d %d", x, y)), 20, "BACK"
        end)
        sstep("sig: popup closed " .. key, function() return function() return not POP.isOpen() end, 5, key .. "'s popup closed" end)
    end
    -- V8.3 story 9 (game update V8.3.3 story 32: the game's tabs): the knob rows sit on Expedition (Cold, Frostbite), Crew (the
    -- tokens) and Enemies (Enemy Damage, Damage Spread); a real click on the tab (one of TB.TABS) before a click, a drag or
    -- typing on its rows (rows on another tab have no point on screen), then Expedition again (the Difficulty picker).
    local function sigTab(id)
        sstep("sig: list at the top for " .. id, function() -- the game's bar sits above the scroll box; the rows start at the top
            local sc = screen()
            local sb = sc and rootOf(sc) and findIn(rootOf(sc), "ScrollBox_54")
            if not sb then say("NOTE sigTab %s: ScrollBox_54 not found; the tab bar may be out of view", id)
            else
                local okS, errS = pcall(function() sb:ScrollToStart() end)
                if not okS then say("NOTE sigTab %s: ScrollToStart failed: %s", id, tostring(errS)) end
            end
            return after(0.6), 3
        end)
        click("tab " .. id .. " (signal)", function() return TB.tabW(id) end)
        sstep("sig: on " .. id, function() return function() return TB.cur() == id end, 5, id .. " selected" end)
    end
    local function rowsCheck(tag)
        sigTab("enemies")
        sigPopup("stalker")
        sstep("sig: rows " .. tag, function()
            local bad = {}
            for _, kv in ipairs(WANT) do
                local val, box = sstate(kv[1])
                if box ~= kv[2] or not near(val, tonumber(kv[2])) then bad[#bad + 1] = ("%s box '%s' bar %s (want %s)"):format(kv[1], tostring(box), fmtv(val), kv[2]) end
            end
            local d, opt = diffState()
            check(#bad == 0 and d == 0, "SIGROWS %s: every row shows its value and the screen is on Nightmare (Diffculty %s, shown %s)%s", tag, tostring(d), tostring(opt),
                #bad > 0 and (": " .. table.concat(bad, "; ")) or "")
        end)
        sigClose("stalker")
        sigTab("expedition")
    end
    local function devLua()
        sstep("sig: dev.lua", function()
            local dir = scriptDir:gsub("[/\\][^/\\]+[/\\]Scripts$", "")
            local path = dir .. "\\" .. ME:gsub("Driver$", "") .. "\\Scripts\\dev.lua"
            local f = io.open(path, "r")
            if f then f:close() end
            say("DEVLUA %s %s", f and "present" or "absent", path)
            check(f == nil, "SIGDEV no dev.lua in %s's Scripts (the values come only from the screen, the preset and the capture)", ME:gsub("Driver$", ""))
        end)
    end
    local function deleteOurs(tag)
        sstep("sig: delete " .. tag, function()
            local n = 0
            drive("delete " .. SIGPREFIX .. "* (" .. tag .. ")", function(cs)
                for _ = 1, 20 do
                    local left
                    for _, nm in ipairs(presetNames(cs)) do if nm:sub(1, #SIGPREFIX) == SIGPREFIX then left = nm break end end
                    if not left or not deletePreset(cs, left) then break end
                    n = n + 1
                end
            end)
            say("CLEANUP deleted %d %s preset(s) (%s)", n, SIGPREFIX, tag)
            return after(1), 3
        end)
    end

    devLua()
    openOnce(1)
    if SC.special == "signal-a" then
        deleteOurs("leftovers")
        configure("signal")
        -- Nightmare by real clicks on the Difficulty picker's next arrow (Normal -> Hard -> Nightmare).
        for k = 1, 3 do
            reqIf("Nightmare click " .. k, function() return diffState() ~= 0 end, function()
                local x, y = pointOf(prop(prop(screen(), "MultipleSelectBox_6"), "Button"), 0.5, 0.5)
                if x then return string.format("click %d %d", x, y) end
            end)
        end
        sstep("sig: Nightmare", function()
            local d, opt, hint = diffState()
            check(d == 0 and opt == "Nightmare" and hint == "100", "SIGDIFF Nightmare by real clicks: Diffculty %s, shown %s, Enemy Damage hint %s (want 0, Nightmare, 100)", tostring(d), tostring(opt), tostring(hint))
        end)
        sigTab("enemies")
        typeRow("enemyDamage", "25")
        typeRow("spread", "20")
        sigPopup("stalker")
        typeRow("dmg.stalker", "200")
        sigClose("stalker")
        -- Story 12: Tokens per Classified, restored after the restart (SIGROWS in launch 2); on Crew with
        -- Reinforcement Tokens (one drag to a value: 8).
        sigTab("crew")
        typeRow("classifiedTokens", "2")
        dragRow("revives", 8)
        sstep("sig: dragged revives", function()
            local val, box = sstate("revives")
            local okD = box == "8" and near(val, 8)
            say("SIGDRAG revives dragged to 8: box '%s' bar %s%s", tostring(box), fmtv(val), okD and "" or " (typed next)")
            G.fixRevives = not okD
        end)
        typeRow("revives", "8", function() return G.fixRevives end)
        -- Two drags to the slider's start on Expedition (Cold Exposure 0, Frostbite Damage 0).
        sigTab("expedition")
        for _, key in ipairs({ "cold", "frostbite" }) do
            dragRow(key, "min")
            sstep("sig: dragged " .. key, function()
                local val, box = sstate(key)
                check(box == "0" and near(val, 0), "SIGDRAG %s dragged to the start: box '%s' bar %s (want 0)", key, tostring(box), fmtv(val))
            end)
        end
        rowsCheck("before the save")
        shot("signal-rows")
        sstep("sig: save", function()
            drive("save " .. SIG, function(cs)
                local before = #presetNames(cs)
                local okN = pcall(function() cs.PresetName = SIG end)
                if not okN or str(cs.PresetName) ~= SIG then cs[H_TEXT](cs, FText(SIG)) say("NAME set through the text-changed handler") end
                cs[H_SAVE](cs)
                if #presetNames(cs) ~= before + 1 then error("the game's preset count didn't grow") end
            end)
            return after(1.5), 4
        end)
        sstep("sig: saved", function()
            local cs = screen()
            local found = false
            for _, n in ipairs(cs and presetNames(cs) or {}) do if n == SIG then found = true end end
            check(found, "SIGSAVED %s is in the game's presets", SIG)
        end)
        confirmBack("signal")
    else
        -- signal-b: the preset saved by launch 1, after a restart.
        configure("signal")
        sstep("sig: select", function()
            local cs = screen()
            local pos
            for i, n in ipairs(cs and presetNames(cs) or {}) do if n == SIG then pos = i end end
            if not check(pos ~= nil, "SIGFOUND %s is in the game's presets after the restart (presets across a restart)", SIG) then Z.abort = true return end
            drive("select " .. SIG, function(c) selectAt(c, pos, SIG) end)
            return after(1.5), 4
        end)
        rowsCheck("after the select")
        shot("signal-select")
        -- Before hosting (test only, logged): Tower Island (the MapType save slot the screen's own map buttons write),
        -- a friends-only session, no lobby countdown, no White Outs. Never clicks Create unless FriendsOnly reads true.
        sstep("sig: host settings", function()
            local cs = screen()
            if not cs then Z.abort = true S.notShown = S.notShown + 1 say("NOTSHOWN signal: no create-world screen") return end
            local okF = pcall(function() cs.FriendsOnly = true end)
            local fo = try(function() return cs.FriendsOnly end)
            local okL = pcall(function() cs["Lobby Minutes"] = 0 end)
            local okW = false
            for _, gi in ipairs(FindAllOf("BP_GameInstance_C") or {}) do
                if notDefault(gi) then okW = pcall(function() gi.DisableWhiteOuts = true end) end
            end
            local okM, typ = pcall(function()
                local gs = GS()
                local sg = gs:LoadGameFromSlot("MapType", 0)
                if not valid(sg) then
                    local cls = loadClass(MAPSAVE)
                    sg = gs:CreateSaveGameObject(cls)
                end
                local was = num(sg.Type)
                if was ~= 2 then sg.Type = 2 gs:SaveGameToSlot(sg, "MapType", 0) end
                return was
            end)
            say("SIGHOST FriendsOnly=%s (set %s) LobbyMinutes=0 set=%s DisableWhiteOuts set=%s MapType was %s -> 2 ok=%s (test only)",
                tostring(fo), tostring(okF), tostring(okL), tostring(okW), tostring(typ), tostring(okM))
            if not check(fo == true, "SIGFRIENDS the screen's FriendsOnly reads true before Create (a friends-only lobby)") then Z.abort = true end
            -- A Blueprint function's UE4SS hook runs its first callback after the body (the second one never runs).
            hook("/Game/FirstPerson/Blueprints/BP_GameInstance.BP_GameInstance_C:CreateSteamSession", function(_, _, advertise, _, lan, friendsOnly)
                -- get() turns false into nil; these are booleans, read as they are.
                local function b(prm) local ok, v = pcall(function() return prm:get() end) if ok then return v end return nil end
                local a, l, f = b(advertise), b(lan), b(friendsOnly)
                G.sessionAt = os.clock()
                say("SIGSESSION advertise=%s lan=%s friendsOnly=%s", tostring(a), tostring(l), tostring(f))
                check(a == false and f == true, "SIGSESSION CreateSteamSession friends-only (advertise=%s friendsOnly=%s)", tostring(a), tostring(f))
            end)
            return after(1), 3
        end)
        click("CONFIRM signal", function() return prop(screen(), "Create_3") end)
        -- The screen's own Create button, a real click; the handler only if no session started within 15 s.
        reqIf("Create", function() return G.sessionAt == nil end, function()
            local x, y = pointOf(prop(screen(), "Create"), 0.5, 0.5)
            if x then return string.format("click %d %d", x, y) end
        end, 1)
        sstep("sig: session", function()
            local t0 = os.clock()
            return function()
                if G.sessionAt then say("SIGCREATE via=click") return true end
                if os.clock() - t0 < 15 then return false end
                if not screen() then -- the click took the screen away (the travel began): no handler call
                    say("SIGCREATE the screen is gone 15 s after the click, but no CreateSteamSession seen")
                    return true
                end
                local fo = try(function() return screen().FriendsOnly end)
                if fo ~= true then check(false, "SIGCREATE no session after the click, and FriendsOnly no longer reads true: not hosting") Z.abort = true return true end
                say("SIGCREATE no session 15 s after the click; the Create handler instead")
                drive("Create (handler)", function(cs) cs[H_CREATE](cs) end)
                return true
            end, 25, "the session after Create"
        end)
        sstep("sig: session started", function()
            return function() return G.sessionAt ~= nil end, 30, "CreateSteamSession"
        end)
        -- The match part, skipped when hosting was refused or failed (Z.abort: a FAIL or NOTSHOWN is already logged).
        for _, s in ipairs(tail) do
            local fn = s.fn
            steps[#steps + 1] = { name = s.name, fn = function() if Z.abort then return end return fn() end }
        end
        -- Back to the menu, DT8-SIGNAL deleted on the screen (opened without the menu's buttons, as story 6 does).
        step("sig: back to the menu", function()
            say("SIGBACK OpenLevel NewMainMenu")
            pcall(function() GS():OpenLevel(pc(), FName("NewMainMenu"), true, "") end)
            return function() return worldName():find("NewMainMenu", 1, true) ~= nil end, 120, "menu world after the match"
        end)
        step("sig: menu settle", function() return after(12), 15 end)
        step("sig: open for cleanup", function()
            local p = pc()
            local cls = loadClass(CS_CLASS)
            local ok, err = pcall(function()
                local w = StaticFindObject("/Script/UMG.Default__WidgetBlueprintLibrary"):Create(p, cls, p)
                if not valid(w) then error("WidgetBlueprintLibrary:Create returned no widget") end
                w:AddToViewport(0)
            end)
            say("SIGCLEAN open ok=%s %s", tostring(ok), ok and "" or tostring(err))
            return after(3), 5
        end)
        step("sig: delete " .. SIG, function()
            local cs = screen()
            local n = 0
            if cs then
                for _ = 1, 20 do
                    local left
                    for _, nm in ipairs(presetNames(cs)) do if nm:sub(1, #SIGPREFIX) == SIGPREFIX then left = nm break end end
                    if not left or not pcall(deletePreset, cs, left) then break end
                    n = n + 1
                end
            end
            local still = false
            for _, nm in ipairs(cs and presetNames(cs) or {}) do if nm:sub(1, #SIGPREFIX) == SIGPREFIX then still = true end end
            say("CLEANUP deleted %d %s preset(s) at the end", n, SIGPREFIX)
            -- Soft (check.ps1 "?OK SIGCLEAN"): a leftover goes at the next launch 1, so it never fails the run.
            say("%s SIGCLEAN no %s preset left (deleted %d)", (cs ~= nil and not still) and "OK" or "WARN", SIGPREFIX, n)
            if cs then pcall(function() cs:RemoveFromParent() end) end
            return after(1), 3
        end)
    end
    end
end

-- ---------------------------------------------------------------- runner (game thread, every 250 ms)
local idx, waiting, busy, finished = 0, nil, false, false
local function finish()
    finished = true
    local result = (S.failures > 0 or S.dead) and "FAIL" or (S.notShown > 0 and "NOTSHOWN") or (S.checks == 0 and "FAIL" or "PASS")
    say("END result=%s checks=%d failures=%d notshown=%d dead=%s", result, S.checks, S.failures, S.notShown, tostring(S.dead))
end
local function tick()
    if busy or finished then return end
    busy = true
    local ok, err = pcall(function()
        if S.dead then say("DEATH the player died (case %s)", S.case and S.case.label or "-") finish() return end
        if waiting then
            if not waiting.pred() then
                if os.clock() <= waiting.deadline then return end
                check(false, "TIMEOUT %s", waiting.what)
            end
            waiting = nil
        end
        idx = idx + 1
        local s = steps[idx]
        if not s then finish() return end
        say("STEP %s", s.name)
        local pred, timeout, what = s.fn()
        if pred then waiting = { pred = pred, deadline = os.clock() + (timeout or 10), what = what or s.name } end
    end)
    if not ok then
        check(false, "STEP '%s' threw: %s", steps[idx] and steps[idx].name or "?", tostring(err))
        waiting = nil
    end
    busy = false
end
local runner
local okL, res = pcall(LoopInGameThreadWithDelay, 250, function()
    tick()
    if finished and runner then pcall(CancelDelayedAction, runner); runner = nil end
end)
if okL then runner = res else say("END result=FAIL checks=0 failures=1 reason=loop %s", tostring(res)) end
say("LOADED scenario=%s %d steps", SCENARIO, #steps)
