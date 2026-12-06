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
local function remember()
    local pts = flightPoints()
    local nodes, current = snapshot()
    local p = current and pts and pts[current]
    if not p then return end
    store()[p.continent] = { from = current, nodes = nodes, at = now() }
    note("Flight map at " .. current .. " remembered")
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
                if p.continent == continent and not nodes[name] and try(q.knownFlight, name) then nodes[name] = "REACHABLE" end
            end
            nodes[from] = "CURRENT"
            if pcall(q.learnFlights, nodes) then n, given[continent] = n + 1, nodes end
        end
    end
    if n > 0 then note("Gave Leveling Codex " .. n .. " remembered flight map" .. (n == 1 and "" or "s")) end
    return n
end
ns.restoreFlightMaps = restore

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "TAXIMAP_OPENED", "NEW_TAXI_PATH" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, e)
    local ok, err = pcall(function()
        if e == "TAXIMAP_OPENED" then remember()
        elseif e == "NEW_TAXI_PATH" then
            -- after Codex has read the event; the flight map, if it opens, takes over
            if C_Timer and C_Timer.After then C_Timer.After(0.5, learned) else learned() end
        elseif e == "PLAYER_ENTERING_WORLD" then
            -- once Codex has built its route and read its own list of flight paths
            if C_Timer and C_Timer.After then C_Timer.After(3, restore) else restore() end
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
