-- Flights.lua: remembers your flight map between sessions, so a Fly step to a flight path you don't
-- have says so (and shows the way there) before you reach a flight master.
--
-- Leveling Codex already handles a Fly step whose flight path you don't have: the step says "You don't
-- have the Flame Crest flight path yet. Fly to <the closest one you have>, then ride ... and talk to
-- <flight master> to learn it", the arrow leads there, the flight map marks that flight, and the step
-- waits at the flight master until you have learned it (Codex QuestTravel.lua, Q.flightGap). But Codex
-- only does that once it knows the list of your flight paths on that continent is complete: the game
-- listed them at login (Forever's client doesn't seem to) or you opened a flight map there in this
-- session. After every login or /reload it forgets, so until you open a flight map the step just says
-- "Fly to Flame Crest" and the arrow leads to a flight master that can't take you there.
--
-- This file keeps, per character, the last flight map you opened on each continent (Codex's own
-- snapshot: each flight point the map lists and its state) and hands it back to Codex after each login
-- or /reload (Q.learnFlights, the call Codex makes itself when a flight map opens). A flight path you
-- learn afterwards is added: Codex's own list of known flight paths, and the flight master you stand
-- next to when the game says you learned a new one (NEW_TAXI_PATH). Opening a flight map again
-- replaces the snapshot. Everything is read from the game; nothing in Codex is changed except what it
-- would know anyway after opening that flight map. All calls are guarded: an older or newer Codex
-- without these calls just keeps its own behaviour.
local _, ns = ...

local NEAR = 60   -- yards: the flight master you learned a flight path from (taxi NPCs stand at the point)

local function try(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c = pcall(fn, ...)
    if ok then return a, b, c end
end

local function codex() return LevelingCodexCore end
local function Q() local c = codex(); return c and c.quests end

-- saved per character: LevelingCodexTGCharDB.flightMaps = { [continent] = { from = name, nodes = { [name] = state }, at = t } }
local given = {}   -- continent -> the table handed to Codex (Codex keeps it as that flight map)

local function store()
    local db = ns.charDB()
    db.flightMaps = db.flightMaps or {}
    return db.flightMaps
end

-- your faction's flight points from Codex's data: name -> { continent, map, x, y }
local points
local function flightPoints()
    if points then return points end
    local c = codex()
    local data, world = c and c.questFlightNodes, c and c.questWorld
    local faction = try(UnitFactionGroup, "player")
    local letter = faction == "Alliance" and "A" or faction == "Horde" and "H"
    if type(data) ~= "table" or type(world) ~= "table" or not letter then return nil end
    points = {}
    for _, d in pairs(data) do
        local w = type(d) == "table" and world[d[3]]
        if w and type(d[1]) == "string" and type(d[2]) == "string" and d[2]:find(letter, 1, true) then
            points[d[1]] = { continent = w[1], map = d[3], x = d[4], y = d[5] }
        end
    end
    return points
end

local function now() return (GetServerTime and GetServerTime()) or (time and time()) or 0 end

-- what the open flight map lists, as Codex reads it (QuestGuide.lua taxiSnapshot)
local function snapshot()
    local nodes, current = {}, nil
    for i = 1, tonumber(try(NumTaxiNodes)) or 0 do
        local name, state = try(TaxiNodeName, i), try(TaxiNodeGetType, i)
        if type(name) == "string" and type(state) == "string" and state ~= "NONE" then
            nodes[name] = state
            if state == "CURRENT" then current = name end
        end
    end
    return nodes, current
end

ns.flightTrace = {}
local function note(line)
    local t = ns.flightTrace
    t[#t + 1] = (date and date("%H:%M:%S ") or "") .. line
    while #t > 8 do table.remove(t, 1) end
end

-- TAXIMAP_OPENED: keep this continent's flight map
local oneWayPoints
local function remember()
    local pts = flightPoints()
    local nodes, current = snapshot()
    local p = current and pts and pts[current]
    if not p then return end
    -- the Nighthaven druid flight master's map only lists its own flight: not kept as the continent's map
    if (oneWayPoints() or {})[current] then return end
    store()[p.continent] = { from = current, nodes = nodes, at = now() }
    note("Flight map at " .. current .. " remembered")
end

-- Flight points no flight point flies to: the druid flight masters in Nighthaven, Moonglade, who only
-- fly to Thunder Bluff (Horde) or Rut'theran Village (Alliance). Codex's trip planner, with no flight
-- map opened at a flight point this session, assumes you can fly from it to anywhere its flight paths
-- lead on to, so it sent druids to Nighthaven to "Fly to Everlook". The game doesn't route flights
-- through these flight masters (they aren't even on the other flight maps), so once Codex already
-- has a flight map on that continent, it gets one for each of these too: only their own flights.
-- name -> { continent = c, to = { names } }, read from Codex's flight data (no names written here).
local ends
function oneWayPoints()
    if ends then return ends end
    local c = codex()
    local data, world = c and c.questFlightNodes, c and c.questWorld
    local faction = try(UnitFactionGroup, "player")
    local letter = faction == "Alliance" and "A" or faction == "Horde" and "H"
    if type(data) ~= "table" or type(world) ~= "table" or not letter then return nil end
    local mine, linked = {}, {}
    for id, d in pairs(data) do
        if type(d) == "table" and type(d[1]) == "string" and type(d[2]) == "string" and d[2]:find(letter, 1, true)
            and world[d[3]] and type(d[6]) == "table" then
            mine[id] = d
        end
    end
    for _, d in pairs(mine) do
        for _, to in ipairs(d[6]) do linked[to] = true end
    end
    ends = {}
    for id, d in pairs(mine) do
        if not linked[id] and #d[6] > 0 then
            local to = {}
            for _, l in ipairs(d[6]) do
                if mine[l] then to[#to + 1] = mine[l][1] end
            end
            ends[d[1]] = { continent = world[d[3]][1], to = to }
        end
    end
    return ends
end

-- NEW_TAXI_PATH: the flight master you stand next to is a flight path you now have
local function learned()
    local q, pts = Q(), flightPoints()
    local c = codex()
    if not (q and pts and c and c.questWorld) then return end
    local map, x, y = try(q.position)
    if not (map and x and y) then return end
    local best, bestYards
    for name, p in pairs(pts) do
        local w = p.map == map and c.questWorld[map]
        if w then
            local dy, dx = (y - p.y) / 100 * w[4], (x - p.x) / 100 * w[5]
            local yards = math.sqrt(dx * dx + dy * dy)
            if yards <= NEAR and (not bestYards or yards < bestYards) then best, bestYards = name, yards end
        end
    end
    if not best then return end
    local continent = pts[best].continent
    local saved = store()[continent]
    if (oneWayPoints() or {})[best] then   -- a Nighthaven druid flight master: no other flight map flies there
        try(q.learnFlights, { [best] = "REACHABLE" })   -- remembered as yours, but not added to the saved maps
        note("Learned " .. best)
        return
    end
    if saved and saved.nodes and saved.nodes[best] ~= "CURRENT" then saved.nodes[best] = "REACHABLE" end
    -- the map handed to Codex after the login says you can fly there now too (Codex plans with it)
    if given[continent] and given[continent][best] ~= "CURRENT" then given[continent][best] = "REACHABLE" end
    try(q.learnFlights, { [best] = "REACHABLE" })   -- remembered, and Codex plans again
    note("Learned " .. best)
end

-- After a login or /reload: give Codex back each continent's flight map, with the flight paths learned since.
local function restore()
    local q, pts = Q(), flightPoints()
    if not (q and pts and type(q.learnFlights) == "function" and type(q.flightMapFrom) == "function") then return 0 end
    local n = 0
    for continent, saved in pairs(store()) do
        local from = type(saved) == "table" and saved.from
        if from and type(saved.nodes) == "table" and not try(q.flightMapFrom, from) then
            local nodes = {}
            for name, state in pairs(saved.nodes) do nodes[name] = state end
            for name, p in pairs(pts) do
                if p.continent == continent and not nodes[name] and try(q.knownFlight, name)
                    and not (oneWayPoints() or {})[name] then nodes[name] = "REACHABLE" end
            end
            nodes[from] = "CURRENT"
            if pcall(q.learnFlights, nodes) then n, given[continent] = n + 1, nodes end
        end
    end
    if n > 0 then note("Gave Leveling Codex " .. n .. " remembered flight map" .. (n == 1 and "" or "s")) end
    return n
end
ns.restoreFlightMaps = restore

-- Codex trusts your list of flight paths on a continent once it has a flight map there.
local function mapped(q, continent)
    if try(q.flightsListed) then return true end
    for name, p in pairs(flightPoints() or {}) do
        if p.continent == continent and try(q.flightMapFrom, name) then return true end
    end
    return false
end

local function oneWay()
    local q, list = Q(), oneWayPoints()
    if not (q and list and type(q.learnFlights) == "function" and type(q.flightMapFrom) == "function") then return 0 end
    local n = 0
    for name, p in pairs(list) do
        if try(q.knownFlight, name) and not try(q.flightMapFrom, name) and mapped(q, p.continent) then
            local nodes = { [name] = "CURRENT" }
            for _, to in ipairs(p.to) do
                if try(q.knownFlight, to) then nodes[to] = "REACHABLE" end
            end
            if pcall(q.learnFlights, nodes) then
                n = n + 1
                note(name:match("^[^,]+") .. " only flies to " .. (#p.to > 0 and table.concat(p.to, ", ") or "nothing you have"))
            end
        end
    end
    return n
end
ns.oneWayFlights = oneWay

local function later(fn, s) if C_Timer and C_Timer.After then C_Timer.After(s, fn) else fn() end end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "TAXIMAP_OPENED", "NEW_TAXI_PATH" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, e)
    local ok, err = pcall(function()
        if e == "TAXIMAP_OPENED" then
            remember()
            later(oneWay, 0.2)   -- after Codex has read this flight map
        elseif e == "NEW_TAXI_PATH" then
            -- after Codex has read the event; the flight map, if it opens, takes over
            later(function() learned(); oneWay() end, 0.5)
        elseif e == "PLAYER_ENTERING_WORLD" then
            -- once Codex has built its route and read its own list of flight paths
            later(function() restore(); oneWay() end, 3)
        end
    end)
    if not ok then note("Error (" .. e .. "): " .. tostring(err)) end
end)

-- /tgc debug: what is remembered
local guideLines = ns.guideLines
function ns.guideLines()
    local lines = guideLines and guideLines() or {}
    local parts = {}
    for _, saved in pairs(store()) do
        if type(saved) == "table" and saved.from then
            local k = 0
            for _ in pairs(saved.nodes or {}) do k = k + 1 end
            parts[#parts + 1] = saved.from:match("^[^,]+") .. " (" .. k .. " flight points)"
        end
    end
    lines[#lines + 1] = "Remembered flight maps: " .. (#parts > 0 and table.concat(parts, ", ") or "none yet (open a flight map once on each continent)")
    for _, l in ipairs(ns.flightTrace) do lines[#lines + 1] = l end
    return lines
end
