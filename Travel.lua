-- Travel.lua: what a Fly step says in Leveling Codex's step window.
--
-- Codex writes a Fly step as its own text plus "Talk to the flight master and choose <flight>.", so
-- the step window read "Fly to Marshal's Refuge. Talk to the flight master and choose Marshal's
-- Refuge, Un'Goro Crater." under a header that already says "Fly  Marshal's Refuge, Un'Goro Crater".
-- It also said that on the wrong continent, where no flight master can take you there.
--
-- This file rewrites that text (Fly steps only, Codex's own guides and ours alike):
--  * on the flight's continent: one sentence, "Talk to <flight master> and fly to Marshal's Refuge.",
--    plus the step's other notes. The flight master the guide names (it stands where the guide takes
--    off) only when you are at that flight point; elsewhere "the flight master". A flight path you don't have keeps Codex's own explanation.
--  * on the other continent: it says so, then the way across. Your Hearthstone when it's set to a
--    town on the flight's continent (with the wait if it's cooling down), else the boat or zeppelin
--    that gets you closest: the dock nearest you whose landing is nearest the flight. Then the flight
--    from the flight master nearest where you land.
--
-- Read from Codex (all guarded; if a Codex update changes them the step reads as Codex writes it):
-- ns.quests.text / position / hearthSpot / bindLocation / hearthCooldown / knownFlight /
-- flightGap / flightUnlearned / plain, LevelingCodexCore.questWorld (each map's continent and place
-- in world yards) and questFlightNodes (flight points). The docks below are Codex's own Forever
-- dock spots (QuestData3040, QuestAlternateData, QuestHorde3040, QuestHorde22to30).
local _, ns = ...

local HEARTHSTONE = 6948
local CONTINENT = { [0] = "the Eastern Kingdoms", [1] = "Kalimdor" }

-- Boats and zeppelins between the continents. who: the factions that may take it.
local DOCKS = {
    { who = "H", from = { 1411, 50.8, 13.8 }, to = { 1420, 60.7, 58.8 },
      place = "the zeppelin tower outside Orgrimmar", ride = "the zeppelin to Tirisfal Glades" },
    { who = "H", from = { 1411, 50.7, 12.9 }, to = { 1434, 31.4, 29.9 },
      place = "the zeppelin tower outside Orgrimmar", ride = "the zeppelin to Grom'gol in Stranglethorn Vale" },
    { who = "H", from = { 1420, 60.8, 58.7 }, to = { 1411, 50.8, 13.8 },
      place = "the zeppelin tower outside Brill in Tirisfal Glades", ride = "the zeppelin to Orgrimmar" },
    { who = "H", from = { 1434, 31.4, 29.9 }, to = { 1411, 50.7, 12.9 },
      place = "the zeppelin tower at Grom'gol in Stranglethorn Vale", ride = "the zeppelin to Orgrimmar" },
    { who = "AH", from = { 1434, 25.8, 73.1 }, to = { 1413, 63.7, 38.6 },
      place = "the Booty Bay docks", ride = "the boat to Ratchet" },
    { who = "AH", from = { 1413, 63.7, 38.6 }, to = { 1434, 25.8, 73.1 },
      place = "the Ratchet dock in The Barrens", ride = "the boat to Booty Bay" },
    { who = "A", from = { 1437, 4.49, 56.66 }, to = { 1445, 71.5, 56.3 },
      place = "Menethil Harbor's south pier in the Wetlands", ride = "the ship to Theramore" },
    { who = "A", from = { 1445, 71.5, 56.3 }, to = { 1437, 4.49, 56.66 },
      place = "the Theramore docks in Dustwallow Marsh", ride = "the ship to Menethil Harbor" },
    { who = "A", from = { 1437, 4.49, 56.66 }, to = { 1439, 32.4, 44.1 },
      place = "Menethil Harbor's north pier in the Wetlands", ride = "the ship to Auberdine (stay aboard past Southshore)" },
    { who = "A", from = { 1439, 32.4, 44.1 }, to = { 1437, 4.49, 56.66 },
      place = "Auberdine's west pier in Darkshore", ride = "the ship to Menethil Harbor" },
    { who = "A", from = { 1453, 21.8, 56.8 }, to = { 1439, 32.67, 42.11 },
      place = "Stormwind Harbor", ride = "the ship to Auberdine in Darkshore" },
    { who = "A", from = { 1439, 32.67, 42.11 }, to = { 1453, 21.8, 56.8 },
      place = "Auberdine's south pier in Darkshore", ride = "the ship to Stormwind" },
}
ns.TRAVEL_DOCKS = DOCKS
ns.flyFrom = ns.flyFrom or setmetatable({}, { __mode = "k" })   -- our Fly step -> the flight point the guide takes off from (Register.lua)
local AT_FLIGHT_POINT = 200   -- yards: standing at the guide's take-off flight point, its flight master is the one to talk to

local function try(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c = pcall(fn, ...)
    if ok then return a, b, c end
end

local function core() return LevelingCodexCore end
local function quests() local c = core(); return c and c.quests end
local function short(name) return type(name) == "string" and (name:match("^[^,]+")) or name end

local function factionLetter()
    local f = try(UnitFactionGroup, "player")
    return f == "Alliance" and "A" or f == "Horde" and "H" or nil
end

-- continent, yards north, yards west of a spot (nil when the map isn't one Codex places)
local function world(map, x, y)
    local c = core()
    local w = c and type(c.questWorld) == "table" and map and c.questWorld[map]
    if not w then return end
    if not (x and y) then return w[1] end
    return w[1], w[2] - y / 100 * w[4], w[3] - x / 100 * w[5]
end

local function yards(ay, ax, by, bx)
    if not (ay and ax and by and bx) then return nil end
    local dy, dx = ay - by, ax - bx
    return math.sqrt(dx * dx + dy * dy)
end

-- your continent (and place): your map, else the first parent map Codex places (a city's
-- district, a cave) with no place, as the yards are then unknown
local function here()
    local q = quests()
    local map, x, y = try(q and q.position)
    if not map then return end
    local c, wy, wx = world(map, x, y)
    if c then return c, wy, wx end
    local id = map
    for _ = 1, 6 do
        local info = try(C_Map and C_Map.GetMapInfo, id)
        id = type(info) == "table" and info.parentMapID
        if not id or id == 0 then return end
        c = world(id)
        if c then return c end
    end
end

-- your faction's flight points: { name, continent, wy, wx }
local function flightPoints()
    local c, letter = core(), factionLetter()
    local data = c and c.questFlightNodes
    if type(data) ~= "table" or not letter then return {} end
    local out = {}
    for _, d in pairs(data) do
        if type(d) == "table" and type(d[1]) == "string" and type(d[2]) == "string" and d[2]:find(letter, 1, true) then
            local cont, wy, wx = world(d[3], d[4], d[5])
            if cont then out[#out + 1] = { name = d[1], continent = cont, wy = wy, wx = wx } end
        end
    end
    return out
end

-- the flight point nearest a spot on that continent: one you have, else any (Codex may not know your list yet)
local function nearestFlight(cont, wy, wx)
    local q = quests()
    local known, any, knownYards, anyYards
    for _, p in ipairs(flightPoints()) do
        if p.continent == cont then
            local d = yards(wy, wx, p.wy, p.wx)
            if d and (not anyYards or d < anyYards) then any, anyYards = p, d end
            if d and q and try(q.knownFlight, p.name) == true and (not knownYards or d < knownYards) then
                known, knownYards = p, d
            end
        end
    end
    return known or any
end

-- where your Hearthstone takes you: continent, yards north/west (when known) and the town's name
local function hearthPlace()
    local q = quests()
    if not q then return end
    local count = try(core().itemCount, HEARTHSTONE)
    if count == nil then count = try(GetItemCount, HEARTHSTONE) end
    if count == 0 then return end
    local spot, name = try(q.hearthSpot)
    if type(spot) == "table" then
        local c, wy, wx = world(spot.map, spot.x, spot.y)
        if c then return c, wy, wx, name end
    end
    name = name or try(q.bindLocation)
    if type(name) ~= "string" then return end
    local low = name:lower()
    for _, p in ipairs(flightPoints()) do   -- "Gadgetzan" = "Gadgetzan, Tanaris"
        if short(p.name):lower() == low then return p.continent, p.wy, p.wx, name end
    end
end

-- the dock to take: nearest you, then nearest the flight on the other side
local function bestDock(fromC, wy, wx, toC, dy, dx)
    local letter = factionLetter()
    local best, bestYards
    for _, d in ipairs(DOCKS) do
        if letter and d.who:find(letter, 1, true) then
            local c1, y1, x1 = world(d.from[1], d.from[2], d.from[3])
            local c2, y2, x2 = world(d.to[1], d.to[2], d.to[3])
            if c1 == fromC and c2 == toC then
                local total = (yards(wy, wx, y1, x1) or 0) + (yards(dy, dx, y2, x2) or 0)
                if not bestYards or total < bestYards then best, bestYards = d, total end
            end
        end
    end
    return best
end

local function minutes(seconds)
    local m = math.ceil(seconds / 60)
    return m <= 1 and "a minute" or (m .. " min")
end

-- "Fly to X. Talk to Y. (Only if ...)" -> "Y", "(Only if ...)"
local function split(text)
    local t = type(text) == "string" and text or ""
    t = t:gsub("^%s*Fly to [^.]*%.%s*", "", 1)
    local npc, rest = t:match("^Talk to ([^.]-)%.%s*(.*)$")
    if npc then t = rest end
    t = t:gsub("^%s+", ""):gsub("%s+$", "")
    return npc, t ~= "" and t or nil
end

local function join(...)
    local parts = {}
    for i = 1, select("#", ...) do
        local p = select(i, ...)
        if type(p) == "string" and p ~= "" then parts[#parts + 1] = p end
    end
    return table.concat(parts, " ")
end

-- The text for a Fly step; nil = leave it to Codex.
local function flyText(step, codexText)
    local q = quests()
    local flight = step.flight
    if not (q and type(flight) == "string") then return end
    local name = short(flight)
    local npc, extra = split(step.text)
    local destC, destY, destX = world(step.map, step.x, step.y)
    if not destC then
        for _, p in ipairs(flightPoints()) do
            if p.name == flight then destC, destY, destX = p.continent, p.wy, p.wx end
        end
    end
    local myC, myY, myX = here()
    if destC and myC and myC ~= destC then
        local there = CONTINENT[destC]
        local intro = there and CONTINENT[myC]
            and (name .. " is in " .. there .. " and you're in " .. CONTINENT[myC] .. ".")
            or (name .. " is on another continent.")
        local way, landY, landX
        local hc, hy, hx, town = hearthPlace()
        local wait = try(q.hearthCooldown)
        if hc == destC then
            landY, landX = hy, hx
            if wait and wait >= 60 then
                way = "Your Hearthstone (set to " .. town .. ") is ready in " .. minutes(wait) .. "."
            else
                way = "Use your Hearthstone to " .. town .. "."
            end
        end
        local dock = destC and bestDock(myC, myY, myX, destC, destY, destX)
        if dock and (not way or (wait and wait >= 60)) then
            local c2, y2, x2 = world(dock.to[1], dock.to[2], dock.to[3])
            local boat = "Go to " .. dock.place .. " and take " .. dock.ride .. "."
            if way then
                -- two ways: the flight from wherever you land
                way, landY, landX = way .. " Or: " .. (boat:gsub("^G", "g")), nil, nil
            else
                way, landY, landX = boat, y2, x2
            end
        elseif not way then
            way = there and ("Travel to " .. there .. " first.") or "Travel there first."
        end
        local onward
        if try(q.flightUnlearned, step) then
            onward = "You don't have the " .. name .. " flight path yet: once there, ride to " .. name .. " and talk to its flight master to learn it."
        else
            local from = landY and nearestFlight(destC, landY, landX)
            if from and from.name == flight then
                onward = "That puts you at " .. name .. "."
            elseif from then
                onward = "Then fly to " .. name .. " from " .. short(from.name) .. "."
            else
                onward = "Then talk to a flight master and fly to " .. name .. "."
            end
        end
        return join(intro, way, onward, extra)
    end
    local gap = try(q.flightGap, step)
    if type(gap) == "table" and type(gap.text) == "string" then
        return join(gap.text, extra)
    end
    -- the guide names the flight master where it takes off (Omusa at Camp Taurajo): only right there
    local from = ns.flyFrom[step]
    if npc and from then
        local here_ = false
        for _, p in ipairs(flightPoints()) do
            if p.name == from and p.continent == myC then
                local d = yards(myY, myX, p.wy, p.wx)
                here_ = d ~= nil and d <= AT_FLIGHT_POINT
            end
        end
        if not here_ then npc = nil end
    end
    return join("Talk to " .. (npc or "the flight master") .. " and fly to " .. name .. ".", extra)
end
ns.flyText = flyText

ns.travelHooked = false
local function hook()
    local Q = quests()
    if ns.travelHooked or type(Q) ~= "table" or type(Q.text) ~= "function" then return end
    local text = Q.text
    Q.text = function(step, ...)
        local out = text(step, ...)
        if type(step) == "table" and step.type == "fly" and step.flight then
            local ok, mine = pcall(flyText, step, out)
            if ok and type(mine) == "string" and mine ~= "" then
                return mine
            elseif not ok then
                ns.travelError = tostring(mine)
            end
        end
        return out
    end
    ns.travelHooked = true
end
hook()

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function(_, event)
    hook()
    if ns.travelHooked and event == "PLAYER_LOGIN" then frame:UnregisterEvent("ADDON_LOADED") end
end)

-- /tgc debug
local guideLines = ns.guideLines
function ns.guideLines()
    local lines = guideLines and guideLines() or {}
    lines[#lines + 1] = "Fly step text: " .. (ns.travelHooked and "on" or "not hooked")
        .. (ns.travelError and (" (last error: " .. ns.travelError .. ")") or "")
    return lines
end
