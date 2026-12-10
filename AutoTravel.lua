-- AutoTravel.lua: TrepGuides' own auto-bind and auto-fly, for players who keep Leveling Codex's
-- "Auto-fly and bind" setting off.
--
-- Codex's own travel automation takes the guide's flights and binds, but only Alt holds it back (its
-- check doesn't ask TrepGuides' hold key), and it also takes the flight its travel plan names when the
-- step isn't a Fly step. So it is easy to end up on a flight you didn't want. With Codex's setting off,
-- this file does a narrower version for TrepGuides guides only:
--  * Bind: on a Set Hearthstone step, at that step's innkeeper (within twice Codex's arrival distance of
--    the step), it picks "Make this inn your home". The game's confirmation popup stays yours: addons
--    may not accept it.
--  * Fly: on a Fly step, its flight; on other steps (second switch, "planFly"), the flight Codex marks on
--    the map for the travel plan (Q.flightTarget, the one lit up). At the flight master it opens the
--    flight map (also on a flight path step, so the path is learned); on the map it waits FLY_WAIT
--    seconds, saying where it will fly, then takes that flight. Holding the hold key (/tgc > General, Shift by default), Alt or your quest tracker's
--    key at any point, or closing the map, cancels it.
-- Nothing in combat. When Codex's own "Auto-fly and bind" is on, Codex does all this its own way and
-- this file does nothing. Each part has its own switch in /tgc > General (both on by default).
local _, ns = ...

local FLY_WAIT = 3    -- seconds on the flight map before the flight is taken
local TICK = 0.1

local function try(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c, d = pcall(fn, ...)
    if ok then return a, b, c, d end
end

local function core() return LevelingCodexCore end
local function Q() local c = core(); return c and c.quests end

function ns.autoBindOn() return ns.db().autoBind ~= false end
function ns.setAutoBind(on) ns.db().autoBind = on and true or false end
function ns.autoFlyOn() return ns.db().autoFly ~= false end
function ns.setAutoFly(on) ns.db().autoFly = on and true or false end
function ns.planFlyOn() return ns.db().planFly ~= false end
function ns.setPlanFly(on) ns.db().planFly = on and true or false end

-- Leveling Codex's own "Auto-fly and bind" is on: it does the travel, not us
function ns.codexTravelOn()
    local c = core()
    local db = c and c.db and try(c.db)
    return type(db) == "table" and db.questAutoTravel and true or false
end

-- The trace is also kept in the saved variables (LevelingCodexTGDB.travelLog, last 40 lines), so what
-- happened at a flight master can be read after a /reload without copying /tgc debug by hand.
ns.travelTrace = {}
local function note(line)
    local t = ns.travelTrace
    line = (date and date("%H:%M:%S ") or "") .. line
    t[#t + 1] = line
    while #t > 8 do table.remove(t, 1) end
    local db = ns.db and ns.db()
    if type(db) == "table" then
        db.travelLog = type(db.travelLog) == "table" and db.travelLog or {}
        local log = db.travelLog
        log[#log + 1] = (date and date("%m-%d ") or "") .. line
        while #log > 40 do table.remove(log, 1) end
    end
end

local function secret(v) return issecretvalue and try(issecretvalue, v) and true or false end

local function plain(s)
    if type(s) ~= "string" or secret(s) then return "" end
    s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    return (s:gsub("^%s+", ""):gsub("%s+$", "")):lower()
end

-- Alt, the TrepGuides hold key, or the quest tracker's key (Codex's questSupport.modifierHeld, which
-- QuestHelp.lua extends with the TrepGuides hold key)
local function heldBack()
    if try(IsAltKeyDown) then return true end
    if ns.holdKeyDown and ns.holdKeyDown() then return true end
    local c = core()
    local qs = c and c.questSupport
    return qs and qs.modifierHeld and try(qs.modifierHeld) and true or false
end

-- Why this file can't act now (for the trace), or nil when it can.
local function whyNot()
    local q = Q()
    if not (q and q.autoStep and q.questAutomationAllowed) then return "Leveling Codex isn't loaded" end
    if ns.codexTravelOn() then return "Leveling Codex's own Auto-fly and bind is on" end
    if not try(q.questAutomationAllowed) then return "Leveling Codex isn't automating this guide (guidance mode?)" end
    if not (ns.inOurGuide and ns.inOurGuide()) then return "not in a TrepGuides guide" end
    if try(InCombatLockdown) ~= false then return "in combat" end
    if heldBack() then return "hold key or Alt held" end
    local s = try(q.autoStep)
    if type(s) ~= "table" then return "no current step (viewing an earlier step that isn't a Fly step?)" end
end

-- The current step, when this file may act on it now. With `viewed`, a Fly step you went Back to look at
-- counts too: Codex's autoStep() is empty while you view an earlier step (owner, 10 Dec 2026: at the
-- Tainted Foothills flight master on the Fly step he had gone back to, the trace said "no current step"),
-- and opening the flight map there means you want that flight.
local function stepToAutomate(viewed)
    local q = Q()
    if not (q and q.autoStep and q.questAutomationAllowed) then return end
    if ns.codexTravelOn() then return end                        -- Codex does it
    if not try(q.questAutomationAllowed) then return end          -- Codex isn't automating this guide
    if not (ns.inOurGuide and ns.inOurGuide()) then return end
    if try(InCombatLockdown) ~= false or heldBack() then return end
    local s = try(q.autoStep)
    if type(s) == "table" then return s end
    if viewed and q.current then
        local row = try(q.current)
        local v = type(row) == "table" and row.step
        if type(v) == "table" and v.type == "fly" then return v, true end
    end
end

-- At the step's own inn: within twice Codex's arrival distance of the step (as Codex does).
local function nearStep(s)
    local q = Q()
    if not (q and q.vector and q.position and q.arrived) then return false end
    local _, yards = try(q.vector, s, try(q.position))
    local reach = tonumber(try(q.arrived)) or 35
    return type(yards) == "number" and yards <= reach * 2
end

local GOSSIP = {
    taxi = { icon = "TaxiGossipIcon", words = { "where i can fly", "i need a ride" } },
    binder = { icon = "BinderGossipIcon", words = { "inn your home", "make this inn" } },
}

local function gossipIs(option, kind)
    local want = GOSSIP[kind]
    if option.type == kind then return true end
    local icon = option.icon
    if type(icon) == "string" and icon:find(want.icon, 1, true) then return true end
    if type(icon) == "number" and icon == try(GetFileIDFromPath, "Interface\\GossipFrame\\" .. want.icon) then return true end
    local name = plain(option.name)
    for _, word in ipairs(want.words) do
        if name:find(word, 1, true) then return true end
    end
    return false
end

local function pickGossip(kind)
    local G = C_GossipInfo
    local options = type(G) == "table" and try(G.GetOptions)
    if type(options) == "table" then
        for _, option in ipairs(options) do
            if type(option) == "table" and option.gossipOptionID and gossipIs(option, kind) then
                try(G.SelectOption, option.gossipOptionID)
                return true
            end
        end
        return false
    end
    local list = { try(GetGossipOptions) }   -- classic: text, type pairs
    for i = 1, #list, 2 do
        if gossipIs({ name = list[i], type = list[i + 1] }, kind) then
            try(SelectGossipOption, (i + 1) / 2)
            return true
        end
    end
    return false
end

local function flyStep(s)
    local q = Q()
    return s.type == "fly" and type(s.flight) == "string" and not (q and try(q.inFlight))
end

-- The last Fly step that was current, and when. Leveling Codex can pass a Fly step the moment the
-- flight map opens (owner report 10 Dec 2026: "Fly to Marshal's Refuge" at Gadgetzan moved on to
-- "Turn in Linken's Sword" as the map opened, before TrepGuides saw the map), so the flight map uses
-- a Fly step that was current a few seconds ago.
local FLY_MEMORY = 20   -- seconds
local lastFly
local function rememberFly(s)
    if s and flyStep(s) then lastFly = { step = s, flight = s.flight, at = tonumber(try(GetTime)) or 0 } end
end
local function recentFly()
    local now = tonumber(try(GetTime)) or 0
    if lastFly and now - lastFly.at <= FLY_MEMORY then return lastFly end
end

local function onGossip()
    local s = stepToAutomate(true)
    rememberFly(s)
    if not s then
        if ns.autoFlyOn() and try(UnitExists, "npc") then note("Talked to an NPC, nothing done: " .. (whyNot() or "?")) end
        return
    end
    if s.type == "sethearth" and ns.autoBindOn() and nearStep(s) then
        if pickGossip("binder") then note("Picked the bind option (accept the popup yourself)") end
    elseif (flyStep(s) or s.type == "getfp") and ns.autoFlyOn() then
        if pickGossip("taxi") then note("Opened the flight map") else note("Fly step, but no flight option in this NPC's gossip") end
    elseif ns.autoFlyOn() and ns.planFlyOn() then
        local q = Q()
        if q and try(q.atPlannedFlightMaster) and pickGossip("taxi") then note("Opened the flight map (travel plan)") end
    end
end

-- ---------------------------------------------------------------- the flight, after a short wait

local pending   -- { step, name, ticker, left, label }

local function nodeIndex(want)
    for i = 1, tonumber(try(NumTaxiNodes)) or 0 do
        if plain(try(TaxiNodeName, i)) == want then return i end
    end
end

local label
local function showLabel(msg)
    local frame = _G.TaxiFrame
    if not frame then return end
    if not label then
        label = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        label:SetPoint("BOTTOM", frame, "TOP", 0, 6)
    end
    label:SetText(msg or "")
    label:SetShown(msg ~= nil)
end

local function cancel(why)
    if not pending then return end
    if pending.ticker then try(pending.ticker.Cancel, pending.ticker) end
    pending = nil
    showLabel(nil)
    if why then
        note("Flight cancelled: " .. why)
        if why == "held" then ns.say("Auto-fly cancelled. Pick your own flight.") end
    end
end

local function takeOff()
    local p = pending
    cancel()
    if not p then return end
    local i = nodeIndex(p.want)
    if not i or try(TaxiNodeGetType, i) ~= "REACHABLE" then note("Flight to " .. p.name .. " no longer on the map"); return end
    -- Forever needs the same route set-up as hovering the map button (as Codex does)
    local button = _G["TaxiButton" .. i]
    if button and type(TaxiNodeOnButtonEnter) == "function" then try(TaxiNodeOnButtonEnter, button) end
    note("Flying to " .. p.name)
    local ok, err = pcall(TakeTaxiNode, i)
    if not ok then note("TakeTaxiNode failed: " .. tostring(err)); return end
    -- did the game take the flight? (a flight started from a timer might not be allowed)
    if C_Timer and C_Timer.After then
        C_Timer.After(1.5, function()
            note(try(UnitOnTaxi, "player") and "In flight" or "Not in flight 1.5 s after TakeTaxiNode")
        end)
    end
end

local function tick()
    local p = pending
    if not p then return end
    local q = Q()
    if heldBack() then return cancel("held") end
    if try(InCombatLockdown) ~= false then return cancel("combat") end
    if (tonumber(try(NumTaxiNodes)) or 0) == 0 then return cancel("the map closed") end
    p.left = p.left - TICK
    if p.left <= 0 then return takeOff() end
    showLabel(("Flying to %s in %d... hold %s to pick your own"):format(p.short, math.ceil(p.left), ns.holdKey()))
end

-- the Fly step takes off from the flight master whose map this is (Register.lua's ns.flyFrom; unknown: yes)
local function fromHere(step)
    local from = ns.flyFrom and ns.flyFrom[step]
    if not from then return true end
    local i = nodeIndex(plain(from))
    return i ~= nil and try(TaxiNodeGetType, i) == "CURRENT"
end

local function onTaxiMap()
    cancel()
    local s, viewed = stepToAutomate(true)
    if not ns.autoFlyOn() then return end
    if not s then note("Flight map opened, nothing done: " .. (whyNot() or "?")); return end
    note("Flight map opened on a " .. (viewed and "viewed " or "") .. tostring(s.type) .. " step"
        .. (s.flight and (" (" .. s.flight .. ")") or ""))
    local target
    local recent = recentFly()
    if flyStep(s) then
        target = s.flight
    elseif recent and fromHere(recent.step) then
        target = recent.flight
        note("Using the Fly step that was current " .. math.floor((tonumber(try(GetTime)) or 0) - recent.at) .. " s ago")
    elseif ns.planFlyOn() then
        -- the flight Codex lights up on the map for this step (its travel plan), from the map's own nodes
        local q, seen = Q(), {}
        for n = 1, tonumber(try(NumTaxiNodes)) or 0 do
            local name = try(TaxiNodeName, n)
            if type(name) == "string" then seen[name] = try(TaxiNodeGetType, n) end
        end
        target = q and q.flightTarget and try(q.flightTarget, seen)
        if type(target) ~= "string" then return end
    else
        return
    end
    local want = plain(target)
    local i = nodeIndex(want)
    if not i then note("The guide's flight " .. target .. " isn't on this map (" .. (tonumber(try(NumTaxiNodes)) or 0) .. " nodes)"); return end
    local kind = try(TaxiNodeGetType, i)
    if kind ~= "REACHABLE" then note("The flight to " .. target .. " is " .. tostring(kind) .. ", not REACHABLE"); return end
    local name = try(TaxiNodeName, i) or target
    local short = name:match("^[^,]+") or name
    local T = C_Timer
    if not (T and T.NewTicker) then return end
    lastFly = nil
    pending = { step = s, want = want, name = name, short = short, left = FLY_WAIT }
    ns.say(("Flying to %s in %d seconds. Hold %s or close the map to pick your own flight."):format(short, FLY_WAIT, ns.holdKey()))
    note("Waiting to fly to " .. name)
    pending.ticker = T.NewTicker(TICK, tick)
    tick()
end

-- keep track of the current Fly step (cheap: one table read a second)
if C_Timer and C_Timer.NewTicker then
    C_Timer.NewTicker(1, function()
        local q = Q()
        local s = q and q.autoStep and try(q.autoStep)
        if type(s) == "table" then rememberFly(s) end
    end)
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "GOSSIP_SHOW", "TAXIMAP_OPENED", "TAXIMAP_CLOSED", "PLAYER_REGEN_DISABLED" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, e)
    local ok, err = pcall(function()
        if e == "GOSSIP_SHOW" then onGossip()
        elseif e == "TAXIMAP_OPENED" then onTaxiMap()
        elseif e == "TAXIMAP_CLOSED" then cancel(pending and "the map closed")
        elseif e == "PLAYER_REGEN_DISABLED" then cancel(pending and "combat") end
    end)
    if not ok then note("Error (" .. e .. "): " .. tostring(err)) end
end)

-- for the tests
ns.autoTravel = { onGossip = onGossip, onTaxiMap = onTaxiMap, tick = tick, cancel = cancel,
                  pending = function() return pending end }

-- /tgc debug
local guideLines = ns.guideLines
function ns.guideLines()
    local lines = guideLines and guideLines() or {}
    lines[#lines + 1] = "TrepGuides auto-bind " .. (ns.autoBindOn() and "on" or "off") .. ", auto-fly " .. (ns.autoFlyOn() and "on" or "off")
        .. (ns.autoFlyOn() and (ns.planFlyOn() and " (Fly steps and Codex's marked flight)" or " (Fly steps only)") or "")
        .. (ns.codexTravelOn() and " (Leveling Codex's own Auto-fly and bind is on, so Codex does it)" or "")
    for _, l in ipairs(ns.travelTrace) do lines[#lines + 1] = l end
    return lines
end
