-- Auto-accept, auto turn-in and auto-fly for TrepGuides guides.
-- Leveling Codex switches its quest automation off while any guide pack's guide is open, so with a
-- TrepGuides guide your Codex settings "Auto-accept", "Auto turn-in" and "Auto-fly" did nothing. This file does
-- the same job for our guides only, following those same Codex settings, the way Codex does it:
-- only the quest the guide's current step names, never in combat, Shift (your choice in /tgc; or your quest tracker's
-- hold-back key) holds it back, and a turn-in with a reward to choose or money to pay is left to you.
-- If a Codex version handles pack guides itself, this steps aside.
local _, ns = ...
local core = LevelingCodexCore

local function try(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c, d, e = pcall(fn, ...)
    if ok then return a, b, c, d, e end
end

-- The current step when it belongs to one of our guides and Codex isn't automating it itself.
local travelGossip, takeFlight -- defined with the travel code below

local function ourStep(anyKind)
    local Q = core and core.quests
    if not (Q and Q.autoStep and Q.rows) then return end
    if Q.guidanceMode and Q.guidanceMode() ~= "normal" then return end
    if Q.questAutomationAllowed and Q.questAutomationAllowed() then return end   -- Codex does it
    local ok, _, _, _, _, current = pcall(Q.rows)
    if not ok or not (current and current.id and ns.titles and ns.titles[current.id]) then return end
    local s = try(Q.autoStep)
    if type(s) == "table" and (s.quest or anyKind) then return s end
end

local function settings()
    local db = core and core.db and try(core.db) or {}
    local qs = core and core.questSupport
    local tracker = qs and qs.autoAccept and try(qs.autoAccept)        -- quest tracker addon handles it
    local trackerDone = qs and qs.autoComplete and try(qs.autoComplete)
    return db.questAutoAccept and not tracker, db.questAutoTurnin and not trackerDone
end

local function heldBack()
    if ns.holdKeyDown() then return true end
    local qs = core and core.questSupport
    return qs and qs.modifierHeld and try(qs.modifierHeld) or false
end

local function sameTitle(a, b)
    return type(a) == "string" and type(b) == "string" and a:lower() == b:lower()
end

-- Gossip and greeting lists: pick the step's quest (never another one).
local function pickFromList(event, s, accept)
    if event == "GOSSIP_SHOW" then
        local G = C_GossipInfo
        if type(G) ~= "table" then return end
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

-- Work the step through the NPC's list. Returns true when it picked a quest or has nothing to do.
local function workList(event)
    local s = ourStep()
    if not s or try(InCombatLockdown) ~= false or heldBack() then return true end
    local autoAccept, autoTurnin = settings()
    local accept = s.type == "accept" and autoAccept
    local turnin = s.type == "turnin" and autoTurnin
    if not accept and not turnin then return true end
    return pickFromList(event, s, accept)
end

-- After a turn-in or accept the NPC's list comes back before the guide has moved on to the next step,
-- so the step's quest isn't in it yet. Look again for a moment while the list stays open (several
-- quests at one NPC or wanted board then go one after another).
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

local function onEvent(_, event)
    if event == "TAXIMAP_OPENED" then return takeFlight() end
    if event == "QUEST_ACCEPTED" or event == "QUEST_TURNED_IN" then return retryList() end
    if event == "GOSSIP_SHOW" then travelGossip() end
    if event == "GOSSIP_SHOW" or event == "QUEST_GREETING" then
        if not workList(event) then retryList() end
        return
    end
    local s = ourStep()
    if not s or try(InCombatLockdown) ~= false or heldBack() then return end
    local autoAccept, autoTurnin = settings()
    local accept = s.type == "accept" and autoAccept
    local turnin = s.type == "turnin" and autoTurnin
    if not accept and not turnin then return end
    if try(GetQuestID) ~= s.quest then return end
    if event == "QUEST_DETAIL" and accept then
        try(AcceptQuest)
    elseif turnin and event == "QUEST_PROGRESS" and try(IsQuestCompletable) == true then
        try(CompleteQuest)
    elseif turnin and event == "QUEST_COMPLETE" and (try(GetNumQuestChoices) or 0) == 0
        and (try(GetQuestMoneyToGet) or 0) == 0 then
        try(GetQuestReward, 0)   -- no reward to choose: finish it
    end
end

-- Travel (Codex's "Auto-fly: take the guide's flights and binds"): at a flight master on a Fly or
-- flight path step, open the flight map; on a Fly step, take that flight; at the step's own inn on
-- a bind step, pick "Make this inn your home" (its confirmation popup stays yours, as in Codex).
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
    local name = type(option.name) == "string" and option.name:lower() or ""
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

local function travelStep()
    local s = ourStep and ourStep(true)
    local tv = s and ns.travelOf and ns.travelOf[s]
    if not tv then return end
    local db = core and core.db and try(core.db) or {}
    if not db.questAutoTravel or try(InCombatLockdown) ~= false or ns.holdKeyDown() then return end
    return s, tv
end

-- A bind only happens at the step's own inn: within twice Codex's arrival distance of the step.
local function nearStep(s)
    local Q = core and core.quests
    if not (Q and Q.vector and Q.position) then return false end
    local _, yards = try(Q.vector, s, try(Q.position))
    local near = (tonumber(Q.arrived and try(Q.arrived)) or 15) * 2
    return yards and yards <= near or false
end

function travelGossip()
    local s, tv = travelStep()
    if not s then return end
    if tv.fly or tv.fp then
        pickGossip("taxi")
    elseif tv.bind and nearStep(s) then
        pickGossip("binder")
    end
end

local function plainName(n) return type(n) == "string" and n:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):lower() or "" end

function takeFlight()
    local s, tv = travelStep()
    if not (s and tv.fly) then return end
    local want = plainName(tv.fly)
    local wantTown = want:match("^([^,]+)")
    for i = 1, tonumber(try(NumTaxiNodes)) or 0 do
        local name = plainName(try(TaxiNodeName, i))
        if name == want or (wantTown and name:match("^([^,]+)") == wantTown) then
            if try(TaxiNodeGetType, i) == "REACHABLE" then
                local button = _G["TaxiButton" .. i]
                if button and type(TaxiNodeOnButtonEnter) == "function" then try(TaxiNodeOnButtonEnter, button) end
                ns.say("Flying to " .. (try(TaxiNodeName, i) or tv.fly) .. ". Hold " .. ns.holdKey() .. " at the flight master to pick your own flight.")
                try(TakeTaxiNode, i)
            end
            return
        end
    end
end

local frame = CreateFrame("Frame")
for _, e in ipairs({ "GOSSIP_SHOW", "QUEST_GREETING", "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE", "TAXIMAP_OPENED",
                        "QUEST_ACCEPTED", "QUEST_TURNED_IN" }) do
    pcall(frame.RegisterEvent, frame, e)
end
frame:SetScript("OnEvent", onEvent)

-- /tgc status: what quest automation is doing
function ns.autoQuestLine()
    local a, t = settings()
    local db = core and core.db and try(core.db) or {}
    return "Auto-accept " .. (a and "on" or "off") .. ", auto turn-in " .. (t and "on" or "off")
        .. ", auto-fly " .. (db.questAutoTravel and "on" or "off")
        .. " (Leveling Codex settings; TrepGuides applies them to its own guides)"
end
