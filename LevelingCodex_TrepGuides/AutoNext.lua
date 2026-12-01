-- When a TrepGuides guide finishes, Leveling Codex returns to its own route. This starts the next
-- TrepGuides guide instead: the next part of a split guide, then the guide's own next guide. After a
-- shared "All Guides" guide (optional build) it continues on your route. On the Mage AoE route, a guide
-- whose next guide isn't an AoE guide hands over to the AoE guide for your level.
-- It fires whenever Codex moves on from a TrepGuides guide by itself: you finished it, or clicked
-- Next through its last steps. Picking another guide yourself (the guide list, a dungeon, a quest)
-- is left alone.
local addonName, ns = ...
local core = LevelingCodexCore
if not (core and C_Timer and C_Timer.NewTicker) then return end

local last, pending, waitingSaid
local pickedAway, ownJump -- you picked another guide yourself since the last check; our own jump

-- Codex jumps to a guide when you pick one (guide list, dungeon, quest log, party). Codex moving on
-- from a guide whose steps ran out is not a jump, so a jump away means you left on purpose.
-- The last few auto-next decisions, for /tgc debug.
ns.trace = {}
local function trace(text)
    local t = ns.trace
    t[#t + 1] = date and date("%H:%M:%S ") .. text or text
    if #t > 12 then table.remove(t, 1) end
end

local wrapped
local function watchJumps(Q)
    if wrapped == Q.jump then return end
    local original = Q.jump
    Q.jump = function(section, ...)
        if not ownJump and last and not (section and section.id == last) then pickedAway = true end
        return original(section, ...)
    end
    wrapped = Q.jump
end

local function find(sections, id)
    for _, s in ipairs(sections) do if s.id == id then return s end end
end

local function finished(Q, section)
    local done, total = Q.stepProgress(section)
    return total and total > 0 and done >= total
end

-- Mage AoE: the unfinished AoE guide for your level - the highest one starting at or below your
-- level, staying in the same AoE list as the guide you finished (else the full ADV route).
local function aoeFor(Q, sections, level, fromId)
    local best, bestKey
    local fromAoe = fromId and ns.modeOf[fromId] == "aoe"
    local wantAdv = not fromAoe or ns.advOf[fromId] == true
    for _, s in ipairs(sections) do
        local lr = ns.levelsOf[s.id]
        if ns.modeOf[s.id] == "aoe" and lr and not finished(Q, s) then
            local fits = lr[1] <= level
            local sameList = (ns.advOf[s.id] == true) == wantAdv
            local key = (fits and 0 or 1) * 1000 + (fits and (100 - lr[1]) or lr[1]) * 2 + (sameList and 0 or 1)
            if not bestKey or key < bestKey then best, bestKey = s.id, key end
        end
    end
    return best
end

local function nextFor(Q, sections, level, id)
    local route = ns.activeRoute
    local byMode = ns.nextByMode[id]
    local target = ns.nextOf[id] or (byMode and (byMode[route] or (route == "aoe" and byMode.speed))) or nil
    -- AoE route: a starting-zone guide whose next guide is hidden, or the end of an AoE chain
    local lr = ns.levelsOf[id]
    if not target and route == "aoe" and not (lr and lr[2] >= 60) then target = aoeFor(Q, sections, level, id) end
    return target
end

local function tick()
    local Q = core.quests
    if not (Q and Q.rows and Q.jump and Q.stepProgress) or not ns.autoNextOn() then return end
    if Q.guideEnabled and not Q.guideEnabled() then return end
    if Q.guidanceMode and Q.guidanceMode() ~= "normal" then return end
    local ok, _, sections, _, level, current = pcall(Q.rows)
    if not ok or type(sections) ~= "table" then return end
    local cur = current and current.id
    level = tonumber(level) or UnitLevel("player") or 1

    watchJumps(Q)
    -- A TrepGuides guide just ended: did Codex move on by itself (finished, or Next past its end)?
    if last and cur ~= last then
        local prev = find(sections, last)
        local endedBy = not prev and "guide not found" or (current and current.pack) and "you picked another TrepGuides guide"
            or (pickedAway and not finished(Q, prev)) and "you picked another guide" or nil
        if endedBy then
            trace("left " .. tostring(ns.titles[last]) .. " - no auto-next: " .. endedBy)
        else
            local target = nextFor(Q, sections, level, last)
            trace("ended " .. tostring(ns.titles[last]) .. " -> next: " .. tostring(target and ns.titles[target] or "none"))
            if target then pending, waitingSaid = target, nil end
        end
    end
    -- The player picked another guide themselves: drop the pending start.
    if pending and current and current.pack and cur ~= pending then pending = nil end

    -- Start the pending guide. If Codex doesn't stay on it, it has nothing left for you (all done, or
    -- every quest in it is too low for your level): skip it and try the guide after it.
    local hops = 0
    while pending and hops < 20 do
        hops = hops + 1
        local nxt = find(sections, pending)
        if not nxt or cur == pending then
            pending = nil
        else
            local name = ns.titles[pending] or nxt.title or "?"
            local minimum = Q.guideMinimum and Q.guideMinimum(nxt)
            if minimum then
                if not waitingSaid then
                    ns.say("Next guide: " .. name .. " - it starts automatically at level " .. minimum .. ".")
                    waitingSaid = true
                end
                break
            end
            ownJump = true
            local jumped, err = pcall(Q.jump, nxt)
            ownJump = false
            if not jumped then error(err, 0) end
            local _, _, _, _, now = Q.rows()
            if now and now.id == pending then
                -- Redraw Codex's step window (its header names the guide), as Codex's guide list does
                if type(core.questRefresh) == "function" then pcall(core.questRefresh) end
                ns.say("Starting the next guide: " .. name)
                trace("started " .. name)
                pending = nil
            else
                local after = nextFor(Q, sections, level, pending)
                ns.say("Skipping " .. name .. ": nothing left to do in it for you.")
                trace("skipped " .. name .. " (Codex stayed on " .. tostring(now and (now.title or now.id)) .. ")")
                pending, waitingSaid = after, nil
            end
        end
    end

    if cur ~= last then pickedAway = false end
    last = (cur and ns.titles[cur]) and cur or nil
end

C_Timer.NewTicker(1, function()
    local ok, err = pcall(tick)
    if not ok and not ns.autoNextError then
        ns.autoNextError = true
        ns.problems[#ns.problems + 1] = "Auto next guide stopped: " .. tostring(err)
    end
end)
