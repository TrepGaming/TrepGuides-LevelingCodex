-- What Leveling Codex's own automation doesn't do for TrepGuides guides, added on top of it:
--  * the TrepGuides hold key. Codex holds its auto-accept and auto turn-in back with Alt (or your
--    quest tracker's key); in TrepGuides guides the key picked in /tgc > General (Shift by default)
--    holds them back too. Codex asks questSupport.modifierHeld() each time, so that is wrapped.
--  * several quests at one NPC or wanted board. After a turn-in or accept, the NPC's quest list comes
--    back before the guide has moved on to the next step, so Codex finds nothing to pick and stops.
--    While the list stays open, this looks again for a moment and picks the guide's next quest; the
--    quest window that opens is then Codex's to accept or turn in, as usual.
-- Both follow Codex's own settings (Auto-accept, Auto turn-in) and only touch TrepGuides guides.
local _, ns = ...
local core = LevelingCodexCore

local function try(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c, d, e = pcall(fn, ...)
    if ok then return a, b, c, d, e end
end

-- The guide you follow now is one of ours.
function ns.inOurGuide()
    local api = LevelingCodexAPI
    local id, _, packID = try(api and api.GetCurrentGuide)
    if type(packID) == "string" then return packID:sub(1, 3) == "tg-" end
    return type(id) == "string" and ns.titles[id] ~= nil
end

-- ---------------------------------------------------------------- hold key

ns.holdHooked = false
local function hookHoldKey()
    local qs = core and core.questSupport
    if type(qs) ~= "table" or type(qs.modifierHeld) ~= "function" or qs.trepGuidesHold then return end
    local original = qs.modifierHeld
    qs.modifierHeld = function(...)
        if original(...) then return true end
        -- Alt already holds Codex back; Shift or Ctrl only in our guides
        return ns.holdKey() ~= "Alt" and ns.holdKeyDown() and ns.inOurGuide() or false
    end
    qs.trepGuidesHold = true
    ns.holdHooked = true
end
hookHoldKey()

-- ---------------------------------------------------------------- several quests at one NPC

-- The current step, when it is a quest step of one of our guides and Codex automates it.
local function ourQuestStep()
    local Q = core and core.quests
    if not (Q and Q.autoStep and Q.questAutomationAllowed) then return end
    if not try(Q.questAutomationAllowed) or not ns.inOurGuide() then return end
    local s = try(Q.autoStep)
    if type(s) == "table" and s.quest then return s end
end

local function settings()
    local db = core and core.db and try(core.db) or {}
    local qs = core and core.questSupport
    local tracker = qs and qs.autoAccept and try(qs.autoAccept)        -- the quest tracker addon handles it
    local trackerDone = qs and qs.autoComplete and try(qs.autoComplete)
    return db.questAutoAccept and not tracker, db.questAutoTurnin and not trackerDone
end

local function heldBack()
    if try(IsAltKeyDown) then return true end
    local qs = core and core.questSupport
    return qs and qs.modifierHeld and try(qs.modifierHeld) or false
end

local function sameTitle(a, b)
    return type(a) == "string" and type(b) == "string" and a:lower() == b:lower()
end

-- Gossip and greeting lists: pick the step's quest (never another one). True when it picked one.
local function pickFromList(event, s, accept)
    if event == "GOSSIP_SHOW" then
        local G = C_GossipInfo
        if type(G) ~= "table" then return false end
        local list = try(accept and G.GetAvailableQuests or G.GetActiveQuests)
        for _, q in ipairs(type(list) == "table" and list or {}) do
            if type(q) == "table" and (q.questID == s.quest or sameTitle(q.title, s.name)) then
                try(accept and G.SelectAvailableQuest or G.SelectActiveQuest, q.questID)
                return true
            end
        end
        return false
    end
    for i = 1, tonumber(try(accept and GetNumAvailableQuests or GetNumActiveQuests)) or 0 do
        local id
        if accept then id = select(5, try(GetAvailableQuestInfo, i)) else id = try(GetActiveQuestID, i) end
        if id == s.quest or sameTitle(try(accept and GetAvailableTitle or GetActiveTitle, i), s.name) then
            try(accept and SelectAvailableQuest or SelectActiveQuest, i)
            return true
        end
    end
    return false
end

-- The NPC's quest list (gossip or greeting), if it is still open.
local function listOpen()
    local g = _G.GossipFrame
    if g and try(g.IsShown, g) then return "GOSSIP_SHOW" end
    local q = _G.QuestFrameGreetingPanel
    if q and try(q.IsShown, q) then return "QUEST_GREETING" end
end

-- True when it picked a quest or there is nothing to do.
local function workList(event)
    local s = ourQuestStep()
    if not s or try(InCombatLockdown) ~= false or heldBack() then return true end
    local autoAccept, autoTurnin = settings()
    local accept = s.type == "accept" and autoAccept
    local turnin = s.type == "turnin" and autoTurnin
    if not accept and not turnin then return true end
    return pickFromList(event, s, accept)
end

local retryGen = 0
local function retryList()
    retryGen = retryGen + 1
    local gen, tries = retryGen, 0
    local T = C_Timer
    if type(T) ~= "table" or type(T.After) ~= "function" then return end
    local function again()
        if gen ~= retryGen then return end
        tries = tries + 1
        local event = listOpen()
        if not event or workList(event) or tries >= 12 then return end
        T.After(0.25, again)
    end
    T.After(0.25, again)
end

local frame = CreateFrame("Frame")
for _, e in ipairs({ "QUEST_ACCEPTED", "QUEST_TURNED_IN", "PLAYER_LOGIN" }) do pcall(frame.RegisterEvent, frame, e) end
frame:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then return hookHoldKey() end
    retryList()
end)

-- /tgc status: what quest automation is doing
function ns.autoQuestLine()
    local a, t = settings()
    local db = core and core.db and try(core.db) or {}
    return "Auto-accept " .. (a and "on" or "off") .. ", auto turn-in " .. (t and "on" or "off")
        .. " (Leveling Codex settings, done by Leveling Codex in TrepGuides guides; hold " .. ns.holdKey()
        .. (ns.holdKey() ~= "Alt" and " or Alt" or "") .. " to stop it). "
        .. (db.questAutoTravel and "Flights and binds: Leveling Codex's own Auto-fly is on, so Codex does them (only Alt stops it)"
            or ("Flights and binds by TrepGuides: auto-bind " .. (ns.autoBindOn and ns.autoBindOn() and "on" or "off")
                .. ", auto-fly " .. (ns.autoFlyOn and ns.autoFlyOn() and "on" or "off") .. " (/tgc > General)"))
end
