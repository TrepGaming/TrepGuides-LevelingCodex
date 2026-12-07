-- How a TrepGuides step reads in Leveling Codex's step window (Codex draws the window; this only
-- changes what it is given for our guides' steps):
--  * the step's own quest name in its quest-log difficulty colour, worked out against your level
--    each time the step is drawn (grey, green, yellow, orange, red);
--  * creature names (the ones the step's quests need, and those of the quests in your log) stand
--    out in a colour of their own. The game's fonts can't do bold inside a line, so this is colour;
--  * "Along the way: ..." no longer runs on inside the instructions. The quests it names get a
--    section of their own under the step, each with its objectives and progress bars (the ones
--    you don't have are listed on one line).
-- /tgc > General can switch it off. Codex internals used (all guarded; if a Codex update changes
-- them, the step window just shows the plain text again): ns.quests.detailBlocks (the window's
-- pieces), ns.quests.plain (it would turn a colour code's | into /: our own coloured strings, and
-- only those, pass through untouched), ns.quests.log / logEntries, ns.questMobs and the route data
-- in LevelingCodexQuests (quest levels). The quest database addon (QuestieDB), when installed,
-- fills in quest levels and objective creatures Codex doesn't have.
local _, ns = ...

ns.ourSteps = setmetatable({}, { __mode = "k" })   -- Codex step tables of our guides (Register.lua)
ns.questIdsByName = {}                             -- quest name -> { ids } on this character's routes (Register.lua)

function ns.stepTextOn() return ns.db().stepText ~= false end
function ns.setStepText(on) ns.db().stepText = on and true or false end

local MOB_COLOR = "ff6f61"   -- creatures: Codex's own "watch out" red, lightened a little
local ALONG_HEADING = "Along the way"

local function try(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c = pcall(fn, ...)
    if ok then return a, b, c end
end

local function quests() local core = LevelingCodexCore; return core and core.quests end

-- ---------------------------------------------------------------- our coloured strings

-- Codex runs every line through Q.plain, which turns | into /. Strings made here are remembered
-- and handed back unchanged; everything else goes through Codex's own Q.plain as before.
local rich, richCount = {}, 0
local function keep(s)
    if not rich[s] then
        if richCount > 3000 then rich, richCount = {}, 0 end
        rich[s], richCount = true, richCount + 1
    end
    return s
end
ns.isStepTextString = function(s) return rich[s] == true end

local function hex(r, g, b)
    local function c(v) return math.max(0, math.min(255, math.floor((tonumber(v) or 1) * 255 + 0.5))) end
    return string.format("%02x%02x%02x", c(r), c(g), c(b))
end

-- ---------------------------------------------------------------- quest levels

local codexLevels
local function codexLevel(id)
    if not codexLevels then
        codexLevels = {}
        pcall(function()
            for _, route in pairs(type(LevelingCodexQuests) == "table" and LevelingCodexQuests or {}) do
                for _, section in ipairs(type(route) == "table" and type(route.sections) == "table" and route.sections or {}) do
                    for _, step in ipairs(type(section.steps) == "table" and section.steps or {}) do
                        if type(step) == "table" and type(step.quest) == "number" and type(step.level) == "number" and step.level > 0 then
                            codexLevels[step.quest] = codexLevels[step.quest] or step.level
                        end
                    end
                end
            end
        end)
    end
    return codexLevels[id]
end

local function questieDB()
    local lib = _G.LibQuestieDB
    return type(lib) == "table" and type(lib.Quest) == "table" and lib or nil
end

-- The quest's level: your quest log first, then the quest database addon, then Codex's route data.
function ns.questLevel(id)
    if type(id) ~= "number" then return end
    local Q = quests()
    local entry = Q and try(Q.log, id)
    local level = type(entry) == "table" and tonumber(entry.level)
    if level and level > 0 then return level end
    local lib = questieDB()
    level = lib and tonumber(try(lib.Quest.questLevel, id))
    if level and level > 0 then return level end
    return codexLevel(id)
end

local function difficultyHex(level)
    local c = level and try(GetQuestDifficultyColor, level)
    if type(c) == "table" and type(c.r) == "number" then return hex(c.r, c.g, c.b) end
end

-- ---------------------------------------------------------------- quest names <-> ids

local function logEntries()
    local Q = quests()
    local all = Q and try(Q.logEntries)
    return type(all) == "table" and all or {}
end

-- The quest a name means: the one in your log, else the one on your routes.
function ns.questIdFor(name)
    if type(name) ~= "string" then return end
    local ids = ns.questIdsByName[name]
    local Q = quests()
    for _, id in ipairs(ids or {}) do
        if Q and try(Q.log, id) then return id end
    end
    if ids and ids[1] then return ids[1] end
    for id, e in pairs(logEntries()) do
        if type(e) == "table" and e.title == name then return id end
    end
end

-- ---------------------------------------------------------------- "Along the way: A, B."

-- The step text without its "Along the way" part, and the quest names it listed. The names are
-- separated by ", " and end with "." (or the name's own ! or ?); a name with a comma of its own is
-- found by preferring the longest known quest name. "Quest 1" (a placeholder in a few source
-- guides, not a real quest) is dropped.
function ns.splitAlong(text)
    if type(text) ~= "string" then return text, {} end
    local s, e = text:find("Along the way: ", 1, true)
    if not s then return text, {} end
    local before, tail = text:sub(1, s - 1), text:sub(e + 1)
    local names, i = {}, 1
    while i <= #tail do
        -- where this name could end: before ", ", ".", " (" or the end of the text; the list
        -- itself ends at a full stop before a space (or the end), at " (" or at the end
        local best, firstEnd
        for j = i + 1, #tail + 1 do
            local one, two = tail:sub(j, j), tail:sub(j, j + 1)
            local atEnd = j == #tail + 1
            if atEnd or two == ", " or one == "." or two == " (" then
                local candidate = tail:sub(i, j - 1)
                firstEnd = firstEnd or candidate
                if ns.questIdsByName[candidate] then best = candidate end
            end
            if atEnd or two == " (" or (one == "." and (j == #tail or tail:sub(j + 1, j + 1) == " ")) then break end
        end
        local name = best or firstEnd
        if not name or name == "" then break end
        if not name:match("^Quest %d+$") then names[#names + 1] = name end
        i = i + #name
        if tail:sub(i, i + 1) == ", " then i = i + 2 else break end
    end
    if tail:sub(i, i) == "." then i = i + 1 end
    local rest = tail:sub(i):gsub("^%s+", "")
    local body = before:gsub("%s+$", "")
    if rest ~= "" then body = (body ~= "" and (body .. " ") or "") .. rest end
    return body, names
end

-- ---------------------------------------------------------------- creature names

local mobCache = {}   -- quest id -> { names }
local function questieMobs(id)
    local lib = questieDB()
    if not (lib and lib.Npc) then return end
    local groups = try(lib.Quest.objectives, id)
    if type(groups) ~= "table" then return end
    local out = {}
    for _, row in ipairs(type(groups[1]) == "table" and groups[1] or {}) do
        local name = type(row) == "table" and (type(row[2]) == "string" and row[2] ~= "" and row[2] or try(lib.Npc.name, row[1]))
        if type(name) == "string" and name ~= "" then out[#out + 1] = name end
    end
    for _, row in ipairs(type(groups[5]) == "table" and groups[5] or {}) do
        local name = type(row) == "table" and (type(row[3]) == "string" and row[3] ~= "" and row[3] or try(lib.Npc.name, row[2]))
        if type(name) == "string" and name ~= "" then out[#out + 1] = name end
    end
    return out
end

local function mobsOf(id)
    if type(id) ~= "number" then return {} end
    local cached = mobCache[id]
    if cached then return cached end
    local list, seen = {}, {}
    local function add(name)
        if type(name) == "string" and #name >= 3 and not seen[name] then seen[name] = true; list[#list + 1] = name end
    end
    local core = LevelingCodexCore
    for _, name in ipairs(core and type(core.questMobs) == "table" and core.questMobs[id] or {}) do add(name) end
    for _, name in ipairs(questieMobs(id) or {}) do add(name) end
    mobCache[id] = list
    return list
end

-- ---------------------------------------------------------------- colouring a line

-- What stands before a quest's name when the text means the quest (from the guides' own wording).
local QUEST_LEADS = { "Accept ", "Turn in ", "Abandon ", "objectives of ", "objective of ", "turned in ",
    "finished ", "Complete ", "Finish " }

local function wordChar(c) return c ~= "" and c:find("[%w]") ~= nil end

local function insideBrackets(text, at)
    local open, close = 0, 0
    for k = at - 1, 1, -1 do
        local c = text:sub(k, k)
        if c == "]" then close = k; break end
        if c == "[" then open = k; break end
    end
    return open > 0 and close == 0
end

local function overlaps(spans, a, b)
    for _, sp in ipairs(spans) do
        if a <= sp[2] and b >= sp[1] then return true end
    end
    return false
end

-- Every whole-word place `name` stands in `text` (creatures: also its plural), not inside [item]
-- names, not overlapping a span already taken.
local function addSpans(text, name, color, spans, creature)
    local init = 1
    while true do
        local s, e = text:find(name, init, true)
        if not s then return end
        init = s + 1
        local stop = e
        if creature then
            if text:sub(e + 1, e + 2) == "es" and not wordChar(text:sub(e + 3, e + 3)) then stop = e + 2
            elseif text:sub(e + 1, e + 1) == "s" and not wordChar(text:sub(e + 2, e + 2)) then stop = e + 1 end
        end
        local before, after = text:sub(s - 1, s - 1), text:sub(stop + 1, stop + 1)
        local ok = not (wordChar(before) or before == "'") and not (wordChar(after) or after == "'")
        if ok and insideBrackets(text, s) then ok = false end
        if ok and creature == false then
            -- a quest name only where the text speaks of the quest ("Accept X"): the same words are
            -- often also an item, a creature or a person ("Loot them for their Red Leather Bandanas")
            ok = s == 1 and #name == #text
            for _, lead in ipairs(QUEST_LEADS) do
                if not ok and text:sub(math.max(1, s - #lead), s - 1) == lead then ok = true end
            end
        end
        if ok and creature then
            -- "Grell Earrings", "Murloc Streamrunners": part of a longer name, not this creature
            if text:sub(stop + 1, stop + 2):match("^ %u") then ok = false end
            -- "Talk to Sprinkle": someone to talk to
            if text:sub(math.max(1, s - 8), s - 1) == "Talk to " then ok = false end
        end
        if ok and not overlaps(spans, s, stop) then spans[#spans + 1] = { s, stop, color } end
    end
end

local function paint(text, spans)
    if #spans == 0 then return text end
    table.sort(spans, function(a, b) return a[1] < b[1] end)
    local out, at = {}, 1
    for _, sp in ipairs(spans) do
        out[#out + 1] = text:sub(at, sp[1] - 1)
        out[#out + 1] = "|cff" .. sp[3] .. text:sub(sp[1], sp[2]) .. "|r"
        at = sp[2] + 1
    end
    out[#out + 1] = text:sub(at)
    return table.concat(out)
end

-- `text` (already plain) with the quest names in `questNames` ({ name = id }) in their difficulty
-- colour and the creatures of `mobQuests` (ids) in the creature colour.
function ns.colourLine(text, questNames, mobQuests, extraMobs)
    local spans = {}
    local list = {}
    for name, id in pairs(questNames or {}) do list[#list + 1] = { name, id } end
    table.sort(list, function(a, b) return #a[1] > #b[1] end)
    for _, q in ipairs(list) do
        local color = difficultyHex(ns.questLevel(q[2]))
        if color and #q[1] >= 3 then addSpans(text, q[1], color, spans, false) end
    end
    local mobs, seen = {}, {}
    local function add(name) if type(name) == "string" and #name >= 3 and not seen[name] then seen[name] = true; mobs[#mobs + 1] = name end end
    for _, name in ipairs(extraMobs or {}) do add(name) end
    for _, id in ipairs(mobQuests or {}) do for _, name in ipairs(mobsOf(id)) do add(name) end end
    table.sort(mobs, function(a, b) return #a > #b end)
    for _, name in ipairs(mobs) do addSpans(text, name, MOB_COLOR, spans, true) end
    return paint(text, spans), #spans > 0
end

-- ---------------------------------------------------------------- the along-the-way section

local function finished(obj) return obj.finished == true or obj.finished == 1 end

-- One objective as Codex's goal row (box, name, count and bar); the same reading as Codex's own.
local function goal(obj)
    local raw = type(obj) == "table" and type(obj.text) == "string" and obj.text
    if not raw then return end
    local Q = quests()
    raw = Q and try(Q.plain, raw) or raw
    local have, need, name = raw:match("^(%d+)%s*/%s*(%d+)%s+(.+)$")
    if not have then name, have, need = raw:match("^(.-):?%s+(%d+)%s*/%s*(%d+)%.?$") end
    local done = finished(obj)
    have, need = tonumber(have), tonumber(need)
    if have and need and have >= need then done = true end
    return { kind = "goal", text = (name and name ~= "") and name or raw, count = have and (have .. "/" .. need),
        started = (have or 0) > 0, done = done, small = true, indent = 12, flat = raw }
end

local function questDone(id)
    if C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted then
        if try(C_QuestLog.IsQuestFlaggedCompleted, id) then return true end
    end
    return try(IsQuestFlaggedCompleted, id) and true or false
end

-- The blocks for the along-the-way quests: each one in your log with its objectives (finished ones
-- ticked green), a quest whose objectives are all done says so, and the ones you don't have are
-- named on one line. Turned-in quests are left out.
function ns.alongBlocks(names)
    local out, missing = {}, {}
    local Q = quests()
    for _, name in ipairs(names or {}) do
        local id = ns.questIdFor(name)
        local entry = id and Q and try(Q.log, id)
        if type(entry) == "table" then
            local title = (Q and try(Q.plain, entry.title or name)) or name
            out[#out + 1] = { kind = "quest", text = keep((ns.colourLine(title, { [title] = id }))), flat = title }
            local n = 0
            for _, obj in ipairs(type(entry.objectives) == "table" and entry.objectives or {}) do
                local b = goal(obj)
                if b then out[#out + 1] = b; n = n + 1 end
            end
            if entry.ready and n == 0 then
                out[#out + 1] = { kind = "goal", text = "Ready to turn in", done = true, small = true, indent = 12, flat = "Ready to turn in" }
            end
        elseif id and not questDone(id) then
            -- (a name that is on none of this character's routes, such as another class's quest, is left out)
            missing[#missing + 1] = name
        end
    end
    if #missing > 0 then
        out[#out + 1] = { kind = "note", tone = "dim", text = "Not in your quest log: " .. table.concat(missing, ", ") .. "." }
    end
    if #out > 0 then table.insert(out, 1, { kind = "heading", text = ALONG_HEADING }) end
    return out
end

-- ---------------------------------------------------------------- the hook

local logStamp = 0
local textCache = setmetatable({}, { __mode = "k" })   -- step -> { key, text, flat, names }

local function stepQuestNames(step)
    local list = {}
    if type(step.quest) == "number" and type(step.name) == "string" then list[step.name] = step.quest end
    return list
end

-- The step's text block (Codex's Q.text) recoloured and without its along-the-way part.
local function enrich(step, out)
    local textAt
    for i, b in ipairs(out) do
        if b.kind == "text" and type(b.text) == "string" then textAt = i; break end
    end
    if not textAt then return end
    local Q = quests()
    local level = try(UnitLevel, "player") or 0
    local source = out[textAt].text
    local key = source .. "\0" .. level .. "\0" .. logStamp
    local c = textCache[step]
    if not c or c.key ~= key then
        local body, names = ns.splitAlong(source)
        local plainBody = (Q and try(Q.plain, body)) or body
        local mobQuests = {}
        if type(step.quest) == "number" then mobQuests[#mobQuests + 1] = step.quest end
        for _, name in ipairs(names) do
            local id = ns.questIdFor(name)
            if id then mobQuests[#mobQuests + 1] = id end
        end
        for id in pairs(logEntries()) do mobQuests[#mobQuests + 1] = id end
        local coloured, changed = ns.colourLine(plainBody, stepQuestNames(step), mobQuests, step.mobs)
        c = { key = key, text = changed and keep(coloured) or plainBody, flat = plainBody, names = names }
        textCache[step] = c
    end
    out[textAt].text, out[textAt].flat = c.text, c.flat
    if #c.names == 0 then return end
    local along = ns.alongBlocks(c.names)
    if #along == 0 then return end
    -- after the step's own goals and lines, before the dangers, Codex's own sections and the chain line
    local at = #out + 1
    for i = textAt + 1, #out do
        local k = out[i].kind
        if k == "danger" or k == "heading" or k == "chain" then at = i; break end
    end
    for j, b in ipairs(along) do table.insert(out, at + j - 1, b) end
end

ns.stepTextHooked = false
local function hook()
    local Q = quests()
    if ns.stepTextHooked or type(Q) ~= "table" or type(Q.detailBlocks) ~= "function" or type(Q.plain) ~= "function" then return end
    local plain, detailBlocks = Q.plain, Q.detailBlocks
    Q.plain = function(value, ...)
        if type(value) == "string" and rich[value] then return value end
        return plain(value, ...)
    end
    Q.detailBlocks = function(step, ...)
        local out = detailBlocks(step, ...)
        if type(out) == "table" and type(step) == "table" and ns.ourSteps[step] and ns.stepTextOn() then
            local ok, err = pcall(enrich, step, out)
            if not ok then ns.stepTextError = tostring(err) end
        end
        return out
    end
    ns.stepTextHooked = true
end
hook()

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("QUEST_LOG_UPDATE")
frame:RegisterEvent("PLAYER_LEVEL_UP")
frame:SetScript("OnEvent", function(_, event)
    if event == "QUEST_LOG_UPDATE" or event == "PLAYER_LEVEL_UP" then logStamp = logStamp + 1; return end
    hook()
    if ns.stepTextHooked and event == "PLAYER_LOGIN" then frame:UnregisterEvent("ADDON_LOADED") end
end)

-- Draw the step window again now (the /tgc switch).
function ns.redrawSteps()
    local core = LevelingCodexCore
    if core then try(core.questRefresh) end
end
