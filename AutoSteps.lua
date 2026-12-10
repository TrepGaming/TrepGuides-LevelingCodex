-- Passes a TrepGuides note step by itself once the game shows it is done, so you don't have to
-- click Next: items destroyed, banked or taken out of the bank, items collected or bought, spells
-- trained, a level reached, quests abandoned, an item equipped, a flight landed, a flight path
-- learned, your hearthstone set or used, a death skip taken, a zone reached, an optional quest taken.
-- Leveling Codex passes its own step kinds by itself (flights, flight paths, hearthstone, level, abandon)
-- but treats every note of a guide pack as "click Next". The guide files say what to check on those
-- notes (Register.lua files it in ns.checkOf), and this file checks the current step the way Codex
-- checks its own steps. It also passes a Hearthstone step that has no inn to arrive at (the route
-- never set your hearthstone there) once you use your hearthstone; Codex would wait for Next. A Hearthstone
-- step the guide meant only for those bound there ("Hearth to Camp Taurajo") is passed when yours is set
-- somewhere else (2.11.0): the next steps say how to get on.
-- Only the current step of one of our guides is ever passed, never while you look back at an
-- earlier step, and Next still works.
-- /tgc steps turns it off and on.
local _, ns = ...
local core = LevelingCodexCore

local function try(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c, d = pcall(fn, ...)
    if ok then return a, b, c, d end
end

local KEYS = { "qa", "dx", "bd", "bw", "it", "tr", "ta", "lv", "ab", "eq", "zn", "hs", "dk", "fly", "fp", "bind", "bo" }

-- A step's f table holds a check (Register.lua asks before filing it).
function ns.isCheck(f)
    if type(f) ~= "table" then return false end
    for _, k in ipairs(KEYS) do
        if f[k] ~= nil then return true end
    end
    return false
end

function ns.autoStepsOn()
    local db = ns.db()
    return db.autoSteps ~= false
end

function ns.setAutoSteps(on)
    ns.db().autoSteps = on and true or false
end

-- What passed which step, for /tgc debug.
ns.stepTrace = {}
local function trace(text)
    local t = ns.stepTrace
    t[#t + 1] = (date and date("%H:%M:%S ") or "") .. text
    if #t > 12 then table.remove(t, 1) end
end

-- ---------------------------------------------------------------- game state

local function bagCount(item)
    return tonumber(C_Item and try(C_Item.GetItemCount, item) or try(GetItemCount, item)) or 0
end

local function knowsSpell(id)
    return (C_SpellBook and try(C_SpellBook.IsSpellKnown, id)) == true or try(IsPlayerSpell, id) == true
        or try(IsSpellKnown, id) == true
end

local function spellName(id)
    return (C_Spell and try(C_Spell.GetSpellName, id)) or try(GetSpellInfo, id)
end

local function equipped(id)
    return (C_Item and try(C_Item.IsEquippedItem, id)) == true or try(IsEquippedItem, id) == true
end

local function questsInLog()
    local inLog = {}
    local Q = C_QuestLog
    for i = 1, tonumber(Q and try(Q.GetNumQuestLogEntries)) or 0 do
        local info = try(Q.GetInfo, i)
        if type(info) == "table" and info.questID and not info.isHeader then inLog[info.questID] = true end
    end
    return inLog
end

local function questDone(id)
    return C_QuestLog and try(C_QuestLog.IsQuestFlaggedCompleted, id) == true
end

-- On that map, or in a zone inside it.
local function onMap(want)
    local map = C_Map and try(C_Map.GetBestMapForUnit, "player")
    for _ = 1, 4 do
        if not map then return false end
        if map == want then return true end
        local info = try(C_Map.GetMapInfo, map)
        map = info and info.parentMapID
    end
    return false
end

local function levelReached(level, xp)
    local now = tonumber(try(UnitLevel, "player")) or 1
    if not xp or xp == 0 then return now >= level end
    if now > level then return true end
    local cur, max = tonumber(try(UnitXP, "player")), tonumber(try(UnitXPMax, "player"))
    if xp > 0 then return now == level and cur ~= nil and cur >= xp end
    -- xp < 0: that much short of the level
    return now >= level or (now == level - 1 and cur ~= nil and max ~= nil and max - cur <= -xp)
end

local function plain(n) return type(n) == "string" and n:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):lower() or "" end

-- ---------------------------------------------------------------- the current step

local HEARTH_CHECK = { hs = true }   -- a Codex hearth step without a waypoint: passed once you hearth

local function current()
    if not ns.autoStepsOn() then return end
    local Q = core and core.quests
    if not (Q and Q.autoStep and Q.rows) then return end
    if Q.guidanceMode and try(Q.guidanceMode) ~= "normal" then return end
    local ok, _, _, _, _, section = pcall(Q.rows)
    if not ok or not (section and section.id and ns.titles and ns.titles[section.id]) then return end
    local s = try(Q.autoStep)
    if type(s) ~= "table" then return end
    if s.type == "hearth" then
        local f = ns.checkOf and ns.checkOf[s]
        if f and f.bo then   -- only for those bound there; without a waypoint also passed once you hearth
            return s, s.map and f or { bo = f.bo, hs = true }, Q
        end
        if not s.map then return s, HEARTH_CHECK, Q end
        return
    end
    if s.type == "goto" then
        -- a travel step into another zone ("Cross the Darkwhisper Gorge into Hyjal."): passed once you are in
        -- that zone, however you got there (Codex itself only passes it within a few yards of the waypoint).
        -- Only the zone check counts here; a goto's other checks are left to Codex.
        local f = ns.checkOf and ns.checkOf[s]
        if f and f.zn then return s, { zn = f.zn }, Q end
        return
    end
    if s.type ~= "note" then return end
    local f = ns.checkOf and ns.checkOf[s]
    if f then return s, f, Q end
end

local lastPassed
local function pass(s, Q, why)
    if lastPassed == s then return end   -- asked once; Codex decides
    lastPassed = s
    trace("Passed \"" .. tostring(s.title or s.text or "note"):sub(1, 50) .. "\": " .. why)
    if Q.acknowledge then
        try(Q.acknowledge, s.type, function(step) return step == s end)
    elseif Q.next then
        try(Q.next)
    end
end

-- Event marks: things that happened while a step was current (a landing, a death, a bind).
local mark = {}

-- Checks that only need the game's state now. Returns why it is done, or nil.
local function stateDone(f)
    if f.bo then   -- "Hearth to Camp Taurajo" for those bound there: your hearthstone is set somewhere else
        local bind = try(GetBindLocation)
        if type(bind) == "string" and bind ~= "" and bind:lower() ~= tostring(f.bo):lower() then
            return "your hearthstone is set to " .. bind .. ", not " .. tostring(f.bo)
        end
        return
    end
    if f.qa then   -- an optional pickup (e.g. a quest started by a random drop): you have it, or it's done
        local inLog = questsInLog()
        for _, id in ipairs(f.qa) do
            if inLog[id] or questDone(id) then return "you have the quest" end
        end
        return
    end
    if f.dx then
        for _, id in ipairs(f.dx) do if bagCount(id) > 0 then return end end
        return "the items are gone from your bags"
    end
    if f.bd then
        for _, id in ipairs(f.bd) do if bagCount(id) > 0 then return end end
        return "the items are in the bank"
    end
    if f.bw then
        for _, id in ipairs(f.bw) do if bagCount(id) < 1 then return end end
        return "the items are in your bags"
    end
    if f.it then
        for _, id in ipairs(f.iq or {}) do
            if questDone(id) then return "its quest is done" end
        end
        for i = 1, #f.it, 2 do
            if bagCount(f.it[i]) < (f.it[i + 1] or 1) then return end
        end
        return "your bags hold the items"
    end
    if f.tr then
        for _, id in ipairs(f.tr) do if not knowsSpell(id) then return end end
        return "you know the spells"
    end
    if f.ta then   -- versions of one trainer visit: any one done
        for _, set in ipairs(f.ta) do
            local all = true
            for _, id in ipairs(set) do if not knowsSpell(id) then all = false; break end end
            if all then return "you know the spells" end
        end
        return
    end
    if f.lv then
        if levelReached(f.lv, f.xp) then return "level reached" end
        return
    end
    if f.ab then
        local inLog = questsInLog()
        for _, id in ipairs(f.ab) do if inLog[id] then return end end
        return "the quests are abandoned"
    end
    if f.eq then
        for _, id in ipairs(type(f.eq) == "table" and f.eq or { f.eq }) do
            if equipped(id) then return "the item is equipped" end
        end
        return
    end
    if f.zn then
        if onMap(f.zn) then return "you are there" end
        return
    end
end

local function check()
    local s, f, Q = current()
    if lastPassed and lastPassed ~= s then lastPassed = nil end   -- a new step: it may be asked about again later
    if not s then return end
    if mark.step ~= s then mark = { step = s } end
    -- a flight: on the taxi while this step is current, then off it
    if f.fly then
        local onTaxi = try(UnitOnTaxi, "player") == true
        if onTaxi then mark.flying = true elseif mark.flying then return pass(s, Q, "landed") end
        return
    end
    if f.dk then
        local dead = try(UnitIsDeadOrGhost, "player") == true
        if dead then mark.died = true elseif mark.died then return pass(s, Q, "resurrected") end
        return
    end
    if mark.done then return pass(s, Q, mark.done) end
    local why = stateDone(f)
    if why then pass(s, Q, why) end
end

-- ---------------------------------------------------------------- events

local HEARTHSTONE = 8690
local frame = CreateFrame("Frame")
for _, e in ipairs({ "BAG_UPDATE_DELAYED", "LEARNED_SPELL_IN_TAB", "PLAYER_LEVEL_UP", "PLAYER_XP_UPDATE",
                     "QUEST_LOG_UPDATE", "PLAYER_EQUIPMENT_CHANGED", "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED",
                     "PLAYER_CONTROL_GAINED", "PLAYER_ALIVE", "PLAYER_UNGHOST", "UNIT_SPELLCAST_SUCCEEDED",
                     "HEARTHSTONE_BOUND", "PLAYER_BIND_CHANGED", "TAXIMAP_OPENED" }) do
    pcall(frame.RegisterEvent, frame, e)
end
frame:SetScript("OnEvent", function(_, event, unit, _, spellID)
    local s, f = current()
    if s then
        if mark.step ~= s then mark = { step = s } end
        if event == "UNIT_SPELLCAST_SUCCEEDED" then
            if unit == "player" and f.hs then
                local name = spellName(spellID)
                if spellID == HEARTHSTONE or plain(name) == "hearthstone" then mark.done = "hearthstone used" end
            end
        elseif (event == "HEARTHSTONE_BOUND" or event == "PLAYER_BIND_CHANGED") and f.bind then
            mark.done = "hearthstone set"
        elseif event == "TAXIMAP_OPENED" and f.fp then
            -- the flight master's map is open: you know this flight path now
            local want = type(f.fp) == "string" and plain(f.fp)
            if not want then
                mark.done = "flight path learned"
            else
                for i = 1, tonumber(try(NumTaxiNodes)) or 0 do
                    local name = plain(try(TaxiNodeName, i))
                    if name == want or name:match("^([^,]+)") == want:match("^([^,]+)") then
                        if try(TaxiNodeGetType, i) ~= "NONE" then mark.done = "flight path learned" end
                    end
                end
            end
        end
    end
    check()
end)

if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(0.5, check) end
