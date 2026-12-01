-- Auto-accept and auto turn-in for TrepGuides guides.
-- Leveling Codex switches its quest automation off while any guide pack's guide is open, so with a
-- TrepGuides guide your Codex settings "Auto-accept" and "Auto turn-in" did nothing. This file does
-- the same job for our guides only, following those same Codex settings, the way Codex does it:
-- only the quest the guide's current step names, never in combat, Alt (or your quest tracker's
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
local function ourStep()
    local Q = core and core.quests
    if not (Q and Q.autoStep and Q.rows) then return end
    if Q.guidanceMode and Q.guidanceMode() ~= "normal" then return end
    if Q.questAutomationAllowed and Q.questAutomationAllowed() then return end   -- Codex does it
    local ok, _, _, _, _, current = pcall(Q.rows)
    if not ok or not (current and current.id and ns.titles and ns.titles[current.id]) then return end
    local s = try(Q.autoStep)
    if type(s) == "table" and s.quest then return s end
end

local function settings()
    local db = core and core.db and try(core.db) or {}
    local qs = core and core.questSupport
    local tracker = qs and qs.autoAccept and try(qs.autoAccept)        -- quest tracker addon handles it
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

-- Gossip and greeting lists: pick the step's quest (never another one).
local function pickFromList(event, s, accept)
    if event == "GOSSIP_SHOW" then
        local G = C_GossipInfo
        if type(G) ~= "table" then return end
        local list = try(accept and G.GetAvailableQuests or G.GetActiveQuests)
        for _, q in ipairs(type(list) == "table" and list or {}) do
            if type(q) == "table" and (q.questID == s.quest or sameTitle(q.title, s.name)) then
                try(accept and G.SelectAvailableQuest or G.SelectActiveQuest, q.questID)
                return
            end
        end
        return
    end
    for i = 1, tonumber(try(accept and GetNumAvailableQuests or GetNumActiveQuests)) or 0 do
        local id
        if accept then id = select(5, try(GetAvailableQuestInfo, i)) else id = try(GetActiveQuestID, i) end
        if id == s.quest or sameTitle(try(accept and GetAvailableTitle or GetActiveTitle, i), s.name) then
            try(accept and SelectAvailableQuest or SelectActiveQuest, i)
            return
        end
    end
end

local function onEvent(_, event)
    local s = ourStep()
    if not s or try(InCombatLockdown) ~= false or heldBack() then return end
    local autoAccept, autoTurnin = settings()
    local accept = s.type == "accept" and autoAccept
    local turnin = s.type == "turnin" and autoTurnin
    if not accept and not turnin then return end
    if event == "GOSSIP_SHOW" or event == "QUEST_GREETING" then
        pickFromList(event, s, accept)
        return
    end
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

local frame = CreateFrame("Frame")
for _, e in ipairs({ "GOSSIP_SHOW", "QUEST_GREETING", "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE" }) do
    pcall(frame.RegisterEvent, frame, e)
end
frame:SetScript("OnEvent", onEvent)

-- /tgc status: what quest automation is doing
function ns.autoQuestLine()
    local a, t = settings()
    return "Auto-accept " .. (a and "on" or "off") .. ", auto turn-in " .. (t and "on" or "off")
        .. " (Leveling Codex settings; TrepGuides applies them to its own guides)"
end
