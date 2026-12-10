-- How a TrepGuides step reads in Leveling Codex's step window (Codex draws the window; this only
-- changes what it is given for our guides' steps):
--  * the step's own quest name in its quest-log difficulty colour, worked out against your level
--    each time the step is drawn (grey, green, yellow, orange, red);
--  * creature names (the ones the step's quests need, and those of the quests in your log) stand
--    out in a colour of their own (default: the theme's button colour). The game's fonts can't do
--    bold inside a line, so this is colour;
--  * people to talk to ("Talk to Torwa Pathfinder", "Speak with ...", and the step's quest giver or
--    turn-in NPC) in their own colour (default bf8cff);
--  * [quest items] (items tied to the step's quests, along-the-way quests or quests in your log) in
--    yellow; other brackets (spells, food, class labels) stay as they are;
--  * Codex's "Chain: part N of M." line moves from under the title (where it touches the title band)
--    to the top of the step's own lines;
--  * "Along the way: ..." no longer runs on inside the instructions. The quests it names get a
--    section of their own under the step, each with its objectives and progress bars (the ones
--    you don't have are listed on one line).
-- /tgc > Step text switches it off and sets the colours. Codex internals used (all guarded; if a Codex update changes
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

-- Colours: /tgc > Step text can set its own for quest items and creatures (saved as { r, g, b }).
-- Quest items default to light blue (66bfff); creatures to the colour of Codex's buttons
-- (Next step, Return to leveling) in the theme you use, brightened if needed so it reads on the
-- dark window.
ns.ITEM_COLOR_DEFAULT = { 0.4, 0.75, 1 }   -- 66bfff
local stamp = 0   -- goes up whenever what the step text shows could change (log, level, items, colours)
local function bump() stamp = stamp + 1 end

local function themeButtonColour()
    local core = LevelingCodexCore
    local v = core and type(core.C) == "table" and type(core.C.btnOn) == "table" and core.C.btnOn or { 0.78, 0.6, 0.25 }
    local r, g, b = tonumber(v[1]) or 0.78, tonumber(v[2]) or 0.6, tonumber(v[3]) or 0.25
    local top = math.max(r, g, b)
    if top > 0 and top < 0.85 then r, g, b = r * 0.85 / top, g * 0.85 / top, b * 0.85 / top end
    return r, g, b
end

local function saved(key)
    local c = ns.db()[key]
    if type(c) == "table" and tonumber(c[1]) and tonumber(c[2]) and tonumber(c[3]) then return c[1], c[2], c[3] end
end
-- r, g, b and whether it is your own colour
function ns.itemColour()
    local r, g, b = saved("itemColor")
    if r then return r, g, b, true end
    local d = ns.ITEM_COLOR_DEFAULT
    return d[1], d[2], d[3], false
end
function ns.mobColour()
    local r, g, b = saved("mobColor")
    if r then return r, g, b, true end
    r, g, b = themeButtonColour()
    return r, g, b, false
end
local function setColour(key, r, g, b)
    if r then ns.db()[key] = { r, g, b } else ns.db()[key] = nil end
    bump()
    if ns.redrawSteps then ns.redrawSteps() end
end
-- The quick picks in /tgc > Step text: quest-text yellow, bright yellow, orange, red, pink, purple,
-- sky blue, teal, green, white.
ns.SWATCHES = { { 1, 0.82, 0 }, { 1, 1, 0.2 }, { 1, 0.55, 0.15 }, { 1, 0.36, 0.33 }, { 1, 0.5, 0.8 },
    { 0.75, 0.55, 1 }, { 0.4, 0.75, 1 }, { 0.3, 0.9, 0.85 }, { 0.45, 0.9, 0.4 }, { 1, 1, 1 } }
function ns.setItemColour(r, g, b) setColour("itemColor", r, g, b) end
function ns.setMobColour(r, g, b) setColour("mobColor", r, g, b) end
ns.NPC_COLOR_DEFAULT = { 0.75, 0.55, 1 }   -- bf8cff
function ns.npcColour()
    local r, g, b = saved("npcColor")
    if r then return r, g, b, true end
    local d = ns.NPC_COLOR_DEFAULT
    return d[1], d[2], d[3], false
end
function ns.setNpcColour(r, g, b) setColour("npcColor", r, g, b) end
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
ns.hexColour = hex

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

-- ---------------------------------------------------------------- quest items

-- Quest items are the [bracketed] names the text gives that belong to a quest: the guides' own
-- item links (ItemData.lua), the quest database addon's objective, starting and provided items,
-- and the quest log's objectives. Other brackets (spells, food, class labels) stay as they are.
local itemsByQuest
local function guideItems(id)
    if not itemsByQuest then
        itemsByQuest = {}
        for item, list in pairs(type(ns.ITEM_QUESTS) == "table" and ns.ITEM_QUESTS or {}) do
            for k = 1, #list, 2 do
                local q = list[k]
                itemsByQuest[q] = itemsByQuest[q] or {}
                table.insert(itemsByQuest[q], item)
            end
        end
    end
    return itemsByQuest[id] or {}
end

local asked = {}
local function itemName(id)
    if type(id) == "string" then return id end
    if type(id) ~= "number" then return end
    local lib = _G.LibQuestieDB
    local name = lib and type(lib.Item) == "table" and try(lib.Item.name, id)
    if type(name) == "string" and name ~= "" then return name end
    name = C_Item and try(C_Item.GetItemNameByID, id) or try(GetItemInfo, id)
    if type(name) == "string" and name ~= "" then return name end
    -- not in the game's item cache yet: ask for it (GET_ITEM_INFO_RECEIVED redraws)
    if not asked[id] then
        asked[id] = true
        if C_Item and C_Item.RequestLoadItemDataByID then try(C_Item.RequestLoadItemDataByID, id) end
    end
end

-- Names of every item in ItemData.lua, filled in as the game's item cache answers.
local routeNames, routeMissing = {}, nil
function ns.routeItemNames()
    if not routeMissing then
        routeMissing = {}
        for item in pairs(type(ns.ITEM_QUESTS) == "table" and ns.ITEM_QUESTS or {}) do routeMissing[item] = true end
    end
    if next(routeMissing) then
        for item in pairs(routeMissing) do
            local name = itemName(item)
            if name then routeNames[name] = true; routeMissing[item] = nil end
        end
    end
    return routeNames
end

local function questieItems(id, add)
    local lib = questieDB()
    if not lib then return end
    local groups = try(lib.Quest.objectives, id)
    for _, row in ipairs(type(groups) == "table" and type(groups[3]) == "table" and groups[3] or {}) do
        if type(row) == "table" then add(type(row[2]) == "string" and row[2] ~= "" and row[2] or itemName(row[1])) end
    end
    add(itemName(try(lib.Quest.sourceItemId, id)))
    local needs = try(lib.Quest.requiredSourceItems, id)
    for _, item in ipairs(type(needs) == "table" and needs or {}) do add(itemName(item)) end
    local started = try(lib.Quest.startedBy, id)
    for _, item in ipairs(type(started) == "table" and type(started[3]) == "table" and started[3] or {}) do add(itemName(item)) end
end

local function questItemNames(questIDs, step, withoutLog)
    local names = {}
    local function add(name) if type(name) == "string" and name ~= "" then names[name] = true end end
    local Q = quests()
    for _, id in ipairs(questIDs) do
        for _, item in ipairs(guideItems(id)) do add(itemName(item)) end
        questieItems(id, add)
        local entry = not withoutLog and Q and try(Q.log, id)
        for _, obj in ipairs(type(entry) == "table" and type(entry.objectives) == "table" and entry.objectives or {}) do
            local t = type(obj) == "table" and obj.text
            if type(t) == "string" then
                add(t:match("^(.-):%s*%d+%s*/%s*%d+") or t:match("^%d+%s*/%s*%d+%s+(.+)$"))
            end
        end
    end
    if step then add(itemName(step.item)) end
    return names
end

-- ---------------------------------------------------------------- people to talk to

local NAME_JOINS = { ["the"] = true, ["of"] = true, ["de"] = true, ["la"] = true, ["von"] = true }

-- The names right after "Talk to", "Speak to" and "Speak with": capitalised words ("Lolo the
-- Lookout", "Mus'hale", "Sanath Lim-yo"), several joined by "and", "or" or commas ("Talk to Velma
-- and Zachariah"). "Talk to Krazek in Booty Bay" stops at "in"; "Talk to a Darnassus Auctioneer"
-- names nobody. Returns { { start, stop } }.
local LEADS = { "Talk to ", "Speak to ", "Speak with " }
local function talkToSpans(text)
    local found = {}
    for _, lead in ipairs(LEADS) do
        local init = 1
        while true do
            local s, e = text:find(lead, init, true)
            if not s then break end
            init = e + 1
            local at = e + 1
            if text:sub(at, at + 3) == "the " and text:sub(at + 4, at + 4):match("%u") then at = at + 4 end
            while true do
                -- one name: capitalised words, with "the"/"of" between two of them
                local first, last = at, nil
                local pos = at
                while true do
                    local ws, we = text:find("^[%u][%w'%-]*", pos)
                    if not ws then break end
                    last = we
                    local js, je, join = text:find("^ (%l+) ", we + 1)
                    if join and NAME_JOINS[join] and text:sub(je + 1, je + 1):match("%u") then pos = je + 1
                    elseif text:sub(we + 1, we + 2):match("^ %u") then pos = we + 2
                    else break end
                end
                if not last then break end
                found[#found + 1] = { first, last }
                local _, je = text:find("^,? and ", last + 1)
                if not je then _, je = text:find("^,? or ", last + 1) end
                if not je then _, je = text:find("^, ", last + 1) end
                if not je or not text:sub(je + 1, je + 1):match("%u") then break end
                at = je + 1
            end
        end
    end
    return found
end

-- Quest givers and turn-in NPCs of a quest (quest database addon), for "Accept from X" and the like.
local function questNpcs(id)
    local lib = questieDB()
    if not (lib and lib.Npc and type(id) == "number") then return {} end
    local out = {}
    for _, field in ipairs({ "startedBy", "finishedBy" }) do
        local by = try(lib.Quest[field], id)
        for _, npc in ipairs(type(by) == "table" and type(by[1]) == "table" and by[1] or {}) do
            local name = try(lib.Npc.name, npc)
            if type(name) == "string" and #name >= 3 then out[#out + 1] = name end
        end
    end
    return out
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

-- [Item] where Item is one of `names`: the whole bracket in the item colour.
-- `inner` (the words between the brackets) as one of the quest's items. The guides don't always use
-- the item's exact name: "[Scraping Vial]" for Unused Scraping Vial, "[Gorilla Fangs]" for Gorilla
-- Fang, "[The Videre Elixir]" for Videre Elixir. So also: without a plural s/es, and either name
-- standing as whole words inside the other (the shorter one 6 letters or more).
local function wholeWordsIn(short, long)
    if #short < 6 then return false end
    local init = 1
    while true do
        local s, e = long:find(short, init, true)
        if not s then return false end
        local before, after = long:sub(s - 1, s - 1), long:sub(e + 1, e + 1)
        if not before:find("[%a]") and not after:find("[%a]") then return true end
        init = s + 1
    end
end
local function exactItem(inner, names)
    return names[inner] or (inner:sub(-2) == "es" and names[inner:sub(1, -3)])
        or (inner:sub(-1) == "s" and names[inner:sub(1, -2)]) or false
end
-- `names`: this step's quests' items (looser matching); `routeItems`: every item the guides tie to
-- any quest ("Save any [Gorilla Fangs] you loot ... for another quest later"), exact names only.
local function isQuestItem(inner, names, routeItems)
    if exactItem(inner, names) or (routeItems and exactItem(inner, routeItems)) then return true end
    for name in pairs(names) do
        if wholeWordsIn(inner, name) or wholeWordsIn(name, inner) then return true end
    end
    return false
end

local function addItemSpans(text, names, color, spans, routeItems)
    local init = 1
    while true do
        local s, e, inner = text:find("%[([^%[%]]+)%]", init)
        if not s then return end
        init = e + 1
        if isQuestItem(inner, names, routeItems) and not overlaps(spans, s, e) then spans[#spans + 1] = { s, e, color } end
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
function ns.colourLine(text, questNames, mobQuests, extraMobs, itemNames, npcNames)
    local spans = {}
    if itemNames then addItemSpans(text, itemNames, hex(ns.itemColour()), spans, ns.routeItemNames()) end
    local list = {}
    for name, id in pairs(questNames or {}) do list[#list + 1] = { name, id } end
    table.sort(list, function(a, b) return #a[1] > #b[1] end)
    for _, q in ipairs(list) do
        local color = difficultyHex(ns.questLevel(q[2]))
        if color and #q[1] >= 3 then addSpans(text, q[1], color, spans, false) end
    end
    if npcNames then
        local npcHex = hex(ns.npcColour())
        for _, sp in ipairs(talkToSpans(text)) do
            if not overlaps(spans, sp[1], sp[2]) and not insideBrackets(text, sp[1]) then spans[#spans + 1] = { sp[1], sp[2], npcHex } end
        end
        local list2 = {}
        for _, name in ipairs(npcNames) do list2[#list2 + 1] = name end
        table.sort(list2, function(a, b) return #a > #b end)
        for _, name in ipairs(list2) do addSpans(text, name, npcHex, spans, true) end
    end
    local mobs, seen = {}, {}
    local function add(name) if type(name) == "string" and #name >= 3 and not seen[name] then seen[name] = true; mobs[#mobs + 1] = name end end
    for _, name in ipairs(extraMobs or {}) do add(name) end
    for _, id in ipairs(mobQuests or {}) do for _, name in ipairs(mobsOf(id)) do add(name) end end
    table.sort(mobs, function(a, b) return #a > #b end)
    local mobHex = hex(ns.mobColour())
    for _, name in ipairs(mobs) do addSpans(text, name, mobHex, spans, true) end
    return paint(text, spans), #spans > 0
end

-- ---------------------------------------------------------------- the along-the-way section

local function finished(obj) return obj.finished == true or obj.finished == 1 end

-- One objective as Codex's goal row (box, name, count and bar); the same reading as Codex's own.
-- An objective's name in the item or creature colour while it is still open: the log says which
-- kind it is ("item", "monster"); without that, the quest's item and creature names decide.
local function goalColour(obj, id)
    local kind = obj.type
    local name = type(obj.text) == "string" and (obj.text:match("^(.-):%s*%d+%s*/%s*%d+") or obj.text:match("^%d+%s*/%s*%d+%s+(.+)$")) or nil
    if kind ~= "item" and kind ~= "monster" and name and id then
        kind = nil
        for _, mob in ipairs(mobsOf(id)) do
            if name == mob or name:sub(1, #mob + 1) == mob .. " " then kind = "monster"; break end
        end
        if not kind and questItemNames({ id }, nil, true)[name] then kind = "item" end
    end
    if kind == "item" then return hex(ns.itemColour()) end
    if kind == "monster" then return hex(ns.mobColour()) end
end

local function goal(obj, id)
    local raw = type(obj) == "table" and type(obj.text) == "string" and obj.text
    if not raw then return end
    local Q = quests()
    raw = Q and try(Q.plain, raw) or raw
    local have, need, name = raw:match("^(%d+)%s*/%s*(%d+)%s+(.+)$")
    if not have then name, have, need = raw:match("^(.-):?%s+(%d+)%s*/%s*(%d+)%.?$") end
    local done = finished(obj)
    have, need = tonumber(have), tonumber(need)
    if have and need and have >= need then done = true end
    local label = (name and name ~= "") and name or raw
    local colour = not done and goalColour(obj, id)
    if colour then label = keep("|cff" .. colour .. label .. "|r") end
    return { kind = "goal", text = label, count = have and (have .. "/" .. need),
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
                local b = goal(obj, id)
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
    local core = LevelingCodexCore
    local key = source .. "\0" .. level .. "\0" .. stamp .. "\0" .. tostring(core and core.themeVersion)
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
        local npcs = questNpcs(step.quest)
        if type(step.npc) == "string" and #step.npc >= 3 then npcs[#npcs + 1] = step.npc end
        local coloured, changed = ns.colourLine(plainBody, stepQuestNames(step), mobQuests, step.mobs,
            questItemNames(mobQuests, step), npcs)
        c = { key = key, text = changed and keep(coloured) or plainBody, flat = plainBody, names = names }
        textCache[step] = c
    end
    out[textAt].text, out[textAt].flat = c.text, c.flat
    -- Codex puts the "Chain: part 3 of 3." line right under the title band, touching it; ours goes
    -- just above the instructions instead (after any warning such as "Pick up this quest first"),
    -- dim, as Codex draws it.
    for i, b in ipairs(out) do
        if b.kind == "chain" and type(b.text) == "string" then
            table.remove(out, i)
            if i < textAt then textAt = textAt - 1 end
            table.insert(out, textAt, { kind = "note", tone = "dim", text = b.text, flat = b.text, chain = true })
            textAt = textAt + 1
            break
        end
    end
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

-- "Step 38 of 115" above the step's instructions (and above the chain line), dim: the step's number among
-- the guide's steps that count, as Codex's step bar counts them (QuestTips.lua, ns.stepPlace).
function ns.stepNumberOn() return ns.db().stepNumber ~= false end
function ns.setStepNumber(on) ns.db().stepNumber = on and true or false end
local function stepNumber(step, out)
    if not ns.stepPlace then return end
    local n, total = ns.stepPlace(step)
    if not (n and total) then return end
    local at
    for i, b in ipairs(out) do
        if b.chain or b.kind == "text" then at = i; break end
    end
    local text = "Step " .. n .. " of " .. total
    table.insert(out, at or 1, { kind = "note", tone = "dim", text = text, flat = text, stepNumber = true })
end

ns.stepTextHooked = false
local function hook()
    local Q = quests()
    if ns.stepTextHooked or type(Q) ~= "table" or type(Q.detailBlocks) ~= "function" or type(Q.plain) ~= "function" then return end
    local plain, detailBlocks = Q.plain, Q.detailBlocks
    Q.plain = function(value, ...)
        -- a secret string (Forever hands some gossip and quest text out as secret values) can't be a
        -- table key: indexing with it errors and broke Codex's gossip picking (BugGrabber, StepText.lua:691)
        if type(value) == "string" and not (issecretvalue and issecretvalue(value)) and rich[value] then return value end
        return plain(value, ...)
    end
    Q.detailBlocks = function(step, ...)
        local out = detailBlocks(step, ...)
        if type(out) == "table" and type(step) == "table" and ns.ourSteps[step] and ns.stepTextOn() then
            local ok, err = pcall(enrich, step, out)
            if not ok then ns.stepTextError = tostring(err) end
        end
        if type(out) == "table" and type(step) == "table" and ns.ourSteps[step] and ns.stepNumberOn() then
            local ok, err = pcall(stepNumber, step, out)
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
frame:RegisterEvent("GET_ITEM_INFO_RECEIVED")
local itemRedraw = false
frame:SetScript("OnEvent", function(_, event)
    if event == "QUEST_LOG_UPDATE" or event == "PLAYER_LEVEL_UP" then bump(); return end
    if event == "GET_ITEM_INFO_RECEIVED" then
        -- names arrive one by one: redraw once, a moment after the first
        bump()
        if not itemRedraw and C_Timer and C_Timer.After then
            itemRedraw = true
            C_Timer.After(0.5, function() itemRedraw = false; if ns.redrawSteps then ns.redrawSteps() end end)
        end
        return
    end
    hook()
    if ns.stepTextHooked and event == "PLAYER_LOGIN" then frame:UnregisterEvent("ADDON_LOADED") end
end)

-- Draw the step window again now (the /tgc switch).
function ns.redrawSteps()
    local core = LevelingCodexCore
    if core then try(core.questRefresh) end
end
