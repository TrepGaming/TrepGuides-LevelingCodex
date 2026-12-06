-- TrepGuides bag advice: a few lines on item tooltips saying what to do with the item.
--
-- 1. Quests first. An item is kept when a quest in your log needs it (matched by the quest log's own
--    item objectives) or when a quest still ahead on your TrepGuides route needs it (ItemData.lua: the
--    items the guides tie to quests). If that quest is a few levels away, it says to bank it. Items whose
--    quests you've turned in, and quest items nothing on your route uses, are marked as safe to sell
--    or destroy. When you have more than the quests need, it says how many are extra.
--    Dungeon keys and boss-summoning items (DUNGEON_ITEMS) say BANK, or KEEP while you're inside
--    that dungeon.
--    Items you keep for good (KEEP_ITEMS, e.g. the Goblin Transponder) always say KEEP.
--    Items for a repeatable hand-in the route doesn't do (TURN_IN_ITEMS, e.g. Patch of Tainted Skin for
--    Cenarion Plant Salve) say KEEP with where to hand them in, while that hand-in can still pay you.
-- 2. Otherwise the best payout: vendor, auction house or disenchanting. The auction price is shown for
--    both houses after their cut (5% at your faction's house, 15% at the neutral Blackwater house), with
--    the better one highlighted. Each house's price is TrepGuides' own (AuctionScan.lua: any scan or
--    search made at that house, whichever addon made it) or Goldwright's, the newer of the two. With
--    neither, Auctionator's or TradeSkillMaster's single price is shown as "house unknown"; with no
--    price at all, only the vendor price.
--
-- Everything is read-only and guarded: a missing or changed API means a line is left out, never an error.
local addonName, ns = ...

local CALLER = "TrepGuides"
local BANK_GAP = 3            -- a route quest more than this many levels away: bank the item
local CUT = { faction = 0.05, neutral = 0.15 }
local ENCHANTING = 333        -- skill line ID
local QUEST_CLASS = 12        -- item class "Quest"
local BIND_PICKUP, BIND_QUEST = 1, 4

-- settings (account-wide, in LevelingCodexTGDB) ------------------------------------------------------
ns.HOUSES = { faction = "Faction AH", neutral = "Blackwater" }
ns.PRICE_SOURCES = { "auto", "goldwright", "auctionator", "tsm" }
function ns.bagAdviceOn() return ns.db().bagAdvice ~= false end
function ns.setBagAdvice(on) ns.db().bagAdvice = on and true or false end
function ns.bagOwnedOnly() return ns.db().bagOwnedOnly ~= false end
function ns.setBagOwnedOnly(on) ns.db().bagOwnedOnly = on and true or false end
function ns.priceSourcePref()
    local p = ns.db().priceSource
    return (p == "goldwright" or p == "auctionator" or p == "tsm") and p or "auto"
end
function ns.setPriceSourcePref(p)
    ns.db().priceSource = (p == "goldwright" or p == "auctionator" or p == "tsm") and p or nil
end
function ns.deWithoutSkill() return ns.db().deAnyway == true end
function ns.setDeWithoutSkill(on) ns.db().deAnyway = on and true or nil end

-- values that Forever may hand out as "secret" (in combat or instances) can't be compared or used
local function usable(v)
    if v == nil then return nil end
    if issecretvalue and issecretvalue(v) then return nil end
    if canaccessvalue and not canaccessvalue(v) then return nil end
    return v
end

-- the route: which quests your registered TrepGuides guides use, and where -----------------------------
-- Register.lua calls this for every step it registers (this character, your route, your dungeons).
local routeQuest = {}   -- questID -> { title = guide title, min = level, max = level, name = quest name }
local routeBank = {}    -- itemID -> { { kind = "deposit"|"withdraw"|"destroy", min, max, title, n }, ... }
local stepCount = 0
function ns.routeStepCount() return stepCount end
function ns.noteRouteStep(g, e)
    stepCount = stepCount + 1
    -- the route's own bank and destroy steps (Guides/*.lua: bd = deposit, bw = withdraw, bx = destroy)
    -- (also read from the step's check table, f.bd / f.bw / f.dx, where a self-checking step keeps them)
    for field, kind in pairs({ bd = "deposit", bw = "withdraw", bx = "destroy" }) do
        local items = e[field] or (type(e.f) == "table" and e.f[field == "bx" and "dx" or field])
        if type(items) == "table" then
            for _, item in ipairs(items) do
                local list = routeBank[item] or {}
                routeBank[item] = list
                list[#list + 1] = { kind = kind, min = (g.lr and g.lr[1]) or g.minLevel or 1,
                                    max = (g.lr and g.lr[2]) or g.minLevel or 1, title = g.title, n = stepCount }
            end
        end
    end
    local q = e.q
    if not q then return end
    local lo = (g.lr and g.lr[1]) or g.minLevel or 1
    local cur = routeQuest[q]
    if not cur or lo < cur.min then
        routeQuest[q] = { title = g.title, min = lo, max = (g.lr and g.lr[2]) or lo, name = (cur and cur.name) or e.n }
    elseif not cur.name then
        cur.name = e.n
    end
end
ns.routeQuest = routeQuest
ns.routeBank = routeBank

-- What the route's bank steps say about an item at your level: "bank" (the route takes it out of the
-- bank in a guide above your level), "destroy" (a guide at or below your level says to destroy it and
-- nothing later takes it out), "keep" (the last step at or below your level took it out), or nil. Returns the verdict and the event it rests on.
function ns.routePlan(id, lvl)
    local list = routeBank[id]
    if not list then return nil end
    local nextUp, lastDown, laterWithdraw
    for _, ev in ipairs(list) do
        if ev.min > lvl then
            if not nextUp or ev.min < nextUp.min or (ev.min == nextUp.min and ev.n < nextUp.n) then nextUp = ev end
            if ev.kind == "withdraw" then laterWithdraw = true end
        elseif not lastDown or ev.min > lastDown.min or (ev.min == lastDown.min and ev.n > lastDown.n) then
            lastDown = ev
        end
    end
    if nextUp and nextUp.kind == "withdraw" then return "bank", nextUp end
    if nextUp and nextUp.kind == "deposit" then return "hold", nextUp end            -- the route banks it later: carry it till then
    if lastDown and lastDown.kind == "destroy" and not laterWithdraw then return "destroy", lastDown end
    if lastDown and lastDown.kind == "withdraw" then return "keep", lastDown end   -- taken out for what comes next
    return nil
end

-- game state, cached until it changes ----------------------------------------------------------------
local logCache

local function questLog()
    if logCache then return logCache end
    local log = { byID = {}, list = {} }
    local QL = C_QuestLog
    if QL and QL.GetNumQuestLogEntries and QL.GetInfo then
        local n = QL.GetNumQuestLogEntries() or 0
        for i = 1, n do
            local info = QL.GetInfo(i)
            local id = info and not info.isHeader and usable(info.questID)
            if id then
                local entry = { id = id, title = usable(info.title) or ("quest " .. id), items = {},
                                level = usable(info.level) }
                local objs = QL.GetQuestObjectives and QL.GetQuestObjectives(id) or {}
                for _, o in ipairs(objs) do
                    local text = usable(o.text)
                    if o.type == "item" and text then
                        entry.items[#entry.items + 1] = { text = text, have = usable(o.numFulfilled) or 0,
                                                          need = usable(o.numRequired) or 0, done = o.finished }
                    end
                end
                log.byID[id] = entry
                log.list[#log.list + 1] = entry
            end
        end
    end
    logCache = log
    return log
end

local function questDone(q)
    local QL = C_QuestLog
    if QL and QL.IsQuestFlaggedCompleted then
        local ok, done = pcall(QL.IsQuestFlaggedCompleted, q)
        return ok and done and true or false
    end
    return false
end

local function questName(q)
    local r = routeQuest[q]
    if r and r.name then return r.name end
    local QL = C_QuestLog
    if QL and QL.GetTitleForQuestID then
        local ok, t = pcall(QL.GetTitleForQuestID, q)
        if ok and usable(t) and t ~= "" then return t end
    end
    return "quest " .. q
end

-- your rank in a profession (0 if you don't have it); cached until your skills change
local skillCache = {}
local function skillRank(skillID, spellID)
    if skillCache[skillID] ~= nil then return skillCache[skillID] end
    local rank = 0
    local S = C_SkillInfo
    if S and S.GetNumSkillLines and S.GetSkillLineInfo then
        for i = 1, S.GetNumSkillLines() or 0 do
            local a = S.GetSkillLineInfo(i)
            if a and a.skillID == skillID then rank = a.rank or 0 break end
        end
    elseif GetNumSkillLines and GetSkillLineInfo then   -- older clients: by name
        local want = spellID and GetSpellInfo and GetSpellInfo(spellID)
        for i = 1, GetNumSkillLines() or 0 do
            local name, header, _, r = GetSkillLineInfo(i)
            if not header and want and name == want then rank = r or 0 break end
        end
    end
    skillCache[skillID] = rank
    return rank
end

local function hasEnchanting() return skillRank(ENCHANTING, 7411) > 0 end   -- 7411: "Enchanting"

local watch = CreateFrame("Frame")
for _, ev in ipairs({ "QUEST_LOG_UPDATE", "QUEST_TURNED_IN", "QUEST_ACCEPTED", "QUEST_REMOVED", "SKILL_LINES_CHANGED",
                      "PLAYER_LEVEL_UP" }) do
    pcall(watch.RegisterEvent, watch, ev)
end
watch:SetScript("OnEvent", function(_, ev)
    if ev == "SKILL_LINES_CHANGED" then skillCache = {}
    else logCache = nil end
end)

-- item information ----------------------------------------------------------------------------------
local function itemInfo(item)
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if not get then return nil end
    local name, link, quality, ilvl, _, _, _, _, _, _, sell, classID, _, bind = get(item)
    if not name then return nil end
    return { name = name, link = link, quality = quality, ilvl = ilvl, sell = sell or 0, classID = classID, bind = bind }
end

local function itemCount(id, bank)
    local f = (C_Item and C_Item.GetItemCount) or GetItemCount
    if not f then return 0 end
    local ok, n = pcall(f, id, bank and true or false)
    return ok and n or 0
end

-- auction prices: Goldwright (per house), Auctionator API v1 or TradeSkillMaster's TSM_API -------------
-- Goldwright (Goldwright 0.7.13 source, read 4 Dec 2026): _G.Goldwright, GW.ItemData(key) -> per-house tables
-- ("A", "H", "N" = Blackwater) with mv (market value) and min; key = item ID, or "id:bonus" for suffix gear
-- (GW.LinkVariant); GW.CUT[side] = the cut it measured from your sale invoices; GW.DisenchantValue(id, side).
local function goldwrightPrices(id, link)
    local GW = Goldwright
    if not (GW and GW.ItemData) then return nil end
    if GW.Pack and not GW.Pack() and GW.LoadPack then pcall(GW.LoadPack) end
    local data
    local ok, variant = pcall(GW.LinkVariant or function() end, link)
    if ok and variant and variant ~= "" then
        local ok2, d = pcall(GW.ItemData, id .. ":" .. variant)
        if ok2 then data = d end
    end
    if not data then
        local ok3, d = pcall(GW.ItemData, id)
        if ok3 then data = d end
    end
    local side = UnitFactionGroup("player") == "Horde" and "H" or "A"
    local out = { source = "Goldwright", perHouse = true, cut = { faction = CUT.faction, neutral = CUT.neutral } }
    if type(GW.CUT) == "table" then
        out.cut.faction = tonumber(GW.CUT[side]) or out.cut.faction
        out.cut.neutral = tonumber(GW.CUT.N) or out.cut.neutral
    end
    local function price(d) local v = d and (d.mv or d.min); return (type(v) == "number" and v > 0) and v or nil end
    if data then
        out.fac, out.neu = price(data[side]), price(data.N)
        out.facAt = data[side] and tonumber(data[side].at)   -- its data pack's or its own scan's time
        out.neuAt = data.N and tonumber(data.N.at)
    end
    out.ah = out.fac or out.neu
    if GW.DisenchantValue then
        local ok4, dv = pcall(GW.DisenchantValue, id, side)
        if ok4 and dv and type(dv.value) == "number" and dv.value > 0 then out.de = math.floor(dv.value) end
    end
    if GW.PackAgeDays then
        local ok5, age = pcall(GW.PackAgeDays)
        if ok5 and type(age) == "number" then out.age = math.floor(age) end
    end
    return out
end

local function auctionatorPrices(link)
    local api = Auctionator and Auctionator.API and Auctionator.API.v1
    if not (api and api.GetAuctionPriceByItemLink) then return nil end
    local out = { source = "Auctionator" }
    local ok, p = pcall(api.GetAuctionPriceByItemLink, CALLER, link)
    if ok and type(p) == "number" and p > 0 then out.ah = p end
    if api.GetDisenchantPriceByItemLink then
        ok, p = pcall(api.GetDisenchantPriceByItemLink, CALLER, link)
        if ok and type(p) == "number" and p > 0 then out.de = p end
    end
    if api.GetAuctionAgeByItemLink then
        ok, p = pcall(api.GetAuctionAgeByItemLink, CALLER, link)
        if ok and type(p) == "number" then out.age = p end
    end
    return out
end

local function tsmPrices(link)
    local api = TSM_API
    if not (api and api.GetCustomPriceValue and api.ToItemString) then return nil end
    local ok, s = pcall(api.ToItemString, link)
    if not ok or not s then return nil end
    local out = { source = "TradeSkillMaster" }
    for _, src in ipairs({ "dbmarket", "dbminbuyout" }) do
        local ok2, p = pcall(api.GetCustomPriceValue, src, s)
        if ok2 and type(p) == "number" and p > 0 then out.ah = p break end
    end
    local ok3, p = pcall(api.GetCustomPriceValue, "destroy", s)
    if ok3 and type(p) == "number" and p > 0 then out.de = p end
    return out
end

function ns.priceSourceName()
    local pref = ns.priceSourcePref()
    local g = Goldwright and Goldwright.ItemData and "Goldwright"
    local a = Auctionator and Auctionator.API and Auctionator.API.v1 and "Auctionator"
    local t = TSM_API and TSM_API.GetCustomPriceValue and "TradeSkillMaster"
    if pref == "goldwright" then return g end
    if pref == "auctionator" then return a end
    if pref == "tsm" then return t end
    return g or a or t
end

-- Each house's price: TrepGuides' own (AuctionScan.lua) or Goldwright's, whichever is newer. Goldwright is
-- used with the source on Auto or Goldwright. With no price for either house, Auctionator's or TSM's single
-- price (Auto, or the one picked), shown as "house unknown". Disenchant values come from the same sources.
-- Returns { faction = { p, at, src }, neutral = ..., shared = { p, age, src }, de = copper, cut = {...} }.
function ns.auctionPrices(id, link)
    local pref = ns.priceSourcePref()
    local out = { cut = { faction = CUT.faction, neutral = CUT.neutral } }
    local g = (pref == "auto" or pref == "goldwright") and goldwrightPrices(id, link) or nil
    if g then out.cut = g.cut end
    for _, hs in ipairs({ "faction", "neutral" }) do
        local own, ownAt
        if ns.ownPrice then own, ownAt = ns.ownPrice(hs, id) end
        local gp = g and (hs == "faction" and g.fac or g.neu)
        local gat = g and (hs == "faction" and g.facAt or g.neuAt) or 0
        if own and (not gp or ownAt >= gat) then out[hs] = { p = own, at = ownAt, src = "TrepGuides" }
        elseif gp then out[hs] = { p = gp, at = gat > 0 and gat or nil, src = "Goldwright" } end
    end
    out.de = g and g.de
    local others = {}
    if pref == "auto" or pref == "auctionator" then others[#others + 1] = auctionatorPrices end
    if pref == "auto" or pref == "tsm" then others[#others + 1] = tsmPrices end
    for _, f in ipairs(others) do
        if out.de and (out.faction or out.neutral or out.shared) then break end
        local s = f(link)
        if s then
            if s.ah and not (out.faction or out.neutral or out.shared) then out.shared = { p = s.ah, age = s.age, src = s.source } end
            out.de = out.de or s.de
        end
    end
    return out
end

-- which auction house: faction or Blackwater -----------------------------------------------------------
-- Blackwater's auctioneers are in Gadgetzan, Booty Bay and Everlook; faction houses are in the capitals.
-- Valanaar (Zephras Isle) is open to both factions but its cut isn't confirmed, so visits there aren't filed.
local NEUTRAL_TOWNS = { ["Gadgetzan"] = true, ["Booty Bay"] = true, ["Everlook"] = true }
local NEUTRAL_ZONES = { [1446] = true, [1434] = true, [1452] = true }   -- Tanaris, Stranglethorn Vale, Winterspring
local NEUTRAL_ZONE_NAMES = { ["Tanaris"] = true, ["Stranglethorn Vale"] = true, ["Winterspring"] = true }
local UNSURE_ZONES = { [2521] = true, [2665] = true }                   -- Zephras Isle
function ns.currentHouse()
    local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    map = usable(map)
    if map and UNSURE_ZONES[map] then return nil end
    local sub = usable(GetSubZoneText and GetSubZoneText())
    local zone = usable(GetZoneText and GetZoneText())
    if (sub and NEUTRAL_TOWNS[sub]) or (zone and (NEUTRAL_TOWNS[zone] or NEUTRAL_ZONE_NAMES[zone]))
        or (map and NEUTRAL_ZONES[map]) then
        return "neutral"
    end
    return "faction"
end

-- dungeon keys and boss summons --------------------------------------------------------------------------
-- itemID -> { instanceID (GetInstanceInfo's 8th value), dungeon, what it does }. Item IDs checked by name.
local DUNGEON_ITEMS = {
    [9240] = { 209, "Zul'Farrak", "summons Gahz'rilla" },               -- Mallet of Zul'Farrak
    [7146] = { 189, "Scarlet Monastery", "opens its doors" },          -- The Scarlet Key
    [6893] = { 90, "Gnomeregan", "opens the Workshop door" },          -- Workshop Key
    [11000] = { 230, "Blackrock Depths", "opens the Shadowforge gate" }, -- Shadowforge Key
    [11140] = { 230, "Blackrock Depths", "opens the prison cells" },   -- Prison Cell Key
    [11078] = { 230, "Blackrock Depths", "opens Relic Coffers" },      -- Relic Coffer Key
    [18249] = { 429, "Dire Maul", "opens its doors" },                 -- Crescent Key
    [13704] = { 289, "Scholomance", "opens its door" },                -- Skeleton Key
    [12382] = { 329, "Stratholme", "opens its gates" },                -- Key to the City
    [12344] = { 229, "Upper Blackrock Spire", "opens it" },            -- Seal of Ascension
    [16309] = { 249, "Onyxia's Lair", "lets you in" },                 -- Drakefire Amulet
    [17191] = { 349, "Maraudon", "opens the portal inside" },          -- Scepter of Celebras
}
ns.DUNGEON_ITEMS = DUNGEON_ITEMS

-- items you keep for good, whatever the quests say: itemID -> the reason lines. Item IDs checked by name.
local KEEP_ITEMS = {
    -- Goblin Transponder, from Gnomer-gooooone! (2843): Scooty's pad in Booty Bay only works with it in your bags
    [9173] = { "Scooty's pad in Booty Bay takes you to Gnomeregan and back while it's in your bags.",
               "Scooty may not give you another one." },
}
ns.KEEP_ITEMS = KEEP_ITEMS

-- Items for a repeatable hand-in that your route doesn't do: KEEP them (with where to hand them in)
-- while the hand-in can still pay you. itemID -> {
--   per = how many each hand-in takes, quest = its name, who = the NPC (or { Alliance = , Horde = }),
--   where = the place, gives = what one hand-in gives, use = an extra line (optional),
--   skill/skillSpell/skillName = a profession you must have (optional),
--   rep/repName = a reputation it raises; Exalted means it no longer pays (optional) }
-- Item IDs checked by name.
local SKINNING, TIMBERMAW, EXALTED = 393, 576, 8
local TURN_IN_ITEMS = {
    -- Patch of Tainted Skin: Salve via Skinning (Alliance 4106 then 4111, Horde 5885 then 5890). Only
    -- skinners are offered it; the patches come from skinning Felwood kills with a Cenarion Beacon.
    [11512] = { per = 5, quest = "Salve via Skinning", where = "Felwood",
                who = { Alliance = "Arathandris Silversky", Horde = "Maybess Riverbreeze" },
                gives = "2 Cenarion Plant Salve",
                use = "Use the salve on corrupted plants in Felwood for buffs like Songflower Serenade.",
                skill = SKINNING, skillSpell = 8613, skillName = "Skinning" },
    -- Severed Legashi Horn (new in Forever): Legashi Horns at Ekkal, both factions, level 47
    [235256] = { per = 5, quest = "Legashi Horns", who = "Ekkal", where = "Ruins of Eldarath, Azshara",
                 gives = "Timbermaw Hold reputation", rep = TIMBERMAW, repName = "Timbermaw Hold" },
}
ns.TURN_IN_ITEMS = TURN_IN_ITEMS

-- your standing with a faction (1 Hated .. 8 Exalted), or nil if the game can't say
local function standing(factionID)
    local R = C_Reputation
    if R and R.GetFactionDataByID then
        local ok, d = pcall(R.GetFactionDataByID, factionID)
        if ok and type(d) == "table" and type(usable(d.reaction)) == "number" then return d.reaction end
    end
    if GetFactionInfoByID then
        local ok, _, _, st = pcall(GetFactionInfoByID, factionID)
        if ok and type(usable(st)) == "number" then return st end
    end
end

-- does the hand-in still pay you? true, or false and the reason it doesn't
local function turnInPays(t)
    if t.skill and skillRank(t.skill, t.skillSpell) <= 0 then
        return false, t.quest .. " is only offered to players with " .. t.skillName .. "."
    end
    if t.rep and standing(t.rep) == EXALTED then
        return false, "You're Exalted with " .. t.repName .. ", so " .. t.quest .. " gives you nothing more."
    end
    return true
end

local function currentInstance()
    if not GetInstanceInfo then return nil end
    local ok, _, kind, _, _, _, _, _, id = pcall(GetInstanceInfo)
    if ok and usable(kind) and kind ~= "none" then return usable(id) end
end

-- the advice itself ----------------------------------------------------------------------------------
local function playerLevel() return UnitLevel and UnitLevel("player") or 1 end

-- QuestieDB's quest record: does quest q hand you item id (source item), need it to start, or ask for it?
local function questUsesItem(QDB, q, id)
    local function get(field)
        local f = QDB[field]
        if type(f) ~= "function" then return nil end
        local ok, v = pcall(f, q)
        return ok and v or nil
    end
    if get("sourceItemId") == id then return true end
    local req = get("requiredSourceItems")
    if type(req) == "table" then for _, v in pairs(req) do if v == id then return true end end end
    local obj = get("objectives")
    local items = type(obj) == "table" and obj[3]
    if type(items) == "table" then
        for _, o in pairs(items) do if (type(o) == "table" and o[1] or o) == id then return true end end
    end
    return false
end

-- QuestieDB: the quests on your route that hand you an item (sourceItemId), need it to start
-- (requiredSourceItems) or ask for it (item objectives). Built once, the first time it's needed,
-- from the quests your registered guides use; item -> { questID, ... }.
local routeItemIndex
local function routeQuestsUsing(QDB, id)
    if not routeItemIndex then
        routeItemIndex = {}
        local function link(item, q)
            if type(item) ~= "number" then return end
            local list = routeItemIndex[item] or {}
            routeItemIndex[item] = list
            for _, x in ipairs(list) do if x == q then return end end
            list[#list + 1] = q
        end
        local function get(field, q)
            local f = QDB[field]
            if type(f) ~= "function" then return nil end
            local ok, v = pcall(f, q)
            return ok and v or nil
        end
        for q in pairs(routeQuest) do
            link(get("sourceItemId", q), q)
            local req = get("requiredSourceItems", q)
            if type(req) == "table" then for _, v in pairs(req) do link(v, q) end end
            local obj = get("objectives", q)
            local items = type(obj) == "table" and obj[3]
            if type(items) == "table" then
                for _, o in pairs(items) do link(type(o) == "table" and o[1] or o, q) end
            end
        end
    end
    return routeItemIndex[id] or {}
end
ns.routeQuestsUsing = routeQuestsUsing

-- Which quests need this item, and what's left over. Returns a table (see the fields below).
-- QuestieDB route quests count as done (always) and as still needed (only when the route's own bank
-- steps say nothing about the item: those decide where it should be)
function ns.questAdvice(id, info)
    local res = { needs = {}, done = {}, other = {}, total = itemCount(id, true), bags = itemCount(id, false) }
    local log = questLog()
    local seen = {}
    -- quests in your log whose item objective is this item (the quest log names the item)
    for _, entry in ipairs(log.list) do
        for _, o in ipairs(entry.items) do
            if o.text:find(info.name, 1, true) then
                res.needs[#res.needs + 1] = { q = entry.id, name = entry.title, need = o.need, where = "log", level = entry.level,
                                              have = o.have, objDone = o.done }
                seen[entry.id] = true
                break
            end
        end
    end
    -- QuestieDB: quests in your log that hand you this item or ask for it without an item objective
    local QDB = rawget(_G, "QuestDB")
    if QDB then
        for _, entry in ipairs(log.list) do
            if not seen[entry.id] and questUsesItem(QDB, entry.id, id) then
                res.needs[#res.needs + 1] = { q = entry.id, name = entry.title, need = 0, where = "log", level = entry.level }
                seen[entry.id] = true
            end
        end
    end
    local links = ns.ITEM_QUESTS and ns.ITEM_QUESTS[id]
    if links then
        for i = 1, #links, 2 do
            local q, n = links[i], links[i + 1]
            if not seen[q] then
                seen[q] = true
                local r = routeQuest[q]
                if log.byID[q] then        -- in your log, used (not handed in) or not listed as an objective
                    res.needs[#res.needs + 1] = { q = q, name = log.byID[q].title, need = n, where = "log",
                                                  level = log.byID[q].level }
                elseif questDone(q) then
                    res.done[#res.done + 1] = q
                elseif r then
                    res.needs[#res.needs + 1] = { q = q, name = questName(q), need = n, where = "route",
                                                  min = r.min, max = r.max, guide = r.title }
                else
                    res.other[#res.other + 1] = q
                end
            end
        end
    end
    -- QuestieDB (installed alongside, read in your game, never copied): quests a Quest-class item is
    -- related to or starts, for items the guides never name (items quest givers hand you, quest starters)
    if (info.classID == QUEST_CLASS or info.bind == BIND_QUEST) and ItemDB then
        local qs = {}
        local ok, rel = pcall(function() return ItemDB.relatedQuests(id) end)
        if ok and type(rel) == "table" then for _, q in pairs(rel) do qs[#qs + 1] = q end end
        local ok2, sq = pcall(function() return ItemDB.startQuest(id) end)
        if ok2 and type(sq) == "number" and sq ~= 0 then qs[#qs + 1] = sq end
        for _, q in ipairs(qs) do
            if type(q) == "number" and not seen[q] then
                seen[q] = true
                local r = routeQuest[q]
                if log.byID[q] then
                    res.needs[#res.needs + 1] = { q = q, name = log.byID[q].title, need = 0, where = "log", level = log.byID[q].level }
                elseif questDone(q) then
                    res.done[#res.done + 1] = q
                elseif r then
                    res.needs[#res.needs + 1] = { q = q, name = questName(q), need = 0, where = "route",
                                                  min = r.min, max = r.max, guide = r.title }
                else
                    res.other[#res.other + 1] = q
                end
            end
        end
    end
    -- QuestieDB: quests on your route that hand you this item or use it, even before they're in your
    -- log (or after you turned them in), for items the guides never name (Horde: Linken's Training Sword)
    if QDB and (info.classID == QUEST_CLASS or info.bind == BIND_QUEST) then
        for _, q in ipairs(routeQuestsUsing(QDB, id)) do
            if not seen[q] then
                seen[q] = true
                local r = routeQuest[q]
                if log.byID[q] then
                    res.needs[#res.needs + 1] = { q = q, name = log.byID[q].title, need = 0, where = "log", level = log.byID[q].level }
                elseif questDone(q) then
                    res.done[#res.done + 1] = q
                elseif r and not routeBank[id] then
                    res.needs[#res.needs + 1] = { q = q, name = questName(q), need = 0, where = "route",
                                                  min = r.min, max = r.max, guide = r.title }
                end
            end
        end
    end
    local lvl = playerLevel()
    local total, counted, soonest, inLog, behind = 0, true, nil, false, false
    for _, nd in ipairs(res.needs) do
        if (nd.need or 0) > 0 then total = total + nd.need else counted = false end
        if nd.where == "log" then inLog = true
        else
            if lvl > nd.max + 2 then behind = true end
            soonest = math.min(soonest or 99, nd.min)
        end
    end
    res.needTotal = counted and total or nil
    res.extra = (counted and #res.needs > 0 and res.total > total) and (res.total - total) or 0
    res.inLog, res.behind = inLog, behind
    res.bankIt = (#res.needs > 0) and not inLog and soonest and soonest > lvl + BANK_GAP
    res.soonest = soonest
    return res
end

-- Value of one item each way (copper, after the auction house cut). Returns a table.
-- Bind types (Enum.ItemBind): 7 / 8 / 9 = bound to the account (can go to your other characters).
local BIND_ACCOUNT = { [7] = true, [8] = true, [9] = true }

-- soulbound: true (the tooltip says Soulbound), "account" (bound to your account), or false
function ns.valueAdvice(id, info, soulbound)
    local v = { vendor = info.sell or 0 }
    local account = soulbound == "account" or BIND_ACCOUNT[info.bind or -1] == true
    local tradable = not soulbound and not account and info.bind ~= BIND_PICKUP and info.bind ~= BIND_QUEST
    -- an alt or a friend can only disenchant what you can hand over: not soulbound (Bind on Equip, or
    -- on the account for your own alts)
    local canPass = soulbound ~= true and info.bind ~= BIND_PICKUP and info.bind ~= BIND_QUEST
    local p = info.link and ns.auctionPrices(id, info.link)
    v.tradable = tradable
    v.source = p and (p.faction or p.neutral or p.shared) and true or nil   -- an auction price exists (soulbound note)
    v.cutF = (p and p.cut.faction) or CUT.faction
    v.cutN = (p and p.cut.neutral) or CUT.neutral
    if p and tradable then
        if p.faction then v.fac, v.facAt, v.facSrc = math.floor(p.faction.p * (1 - v.cutF)), p.faction.at, p.faction.src end
        if p.neutral then v.neu, v.neuAt, v.neuSrc = math.floor(p.neutral.p * (1 - v.cutN)), p.neutral.at, p.neutral.src end
        if v.fac and (not v.neu or v.fac >= v.neu) then v.ah, v.house = v.fac, "faction"
        elseif v.neu then v.ah, v.house = v.neu, "neutral"
        elseif p.shared then   -- one price for both houses: valued after the larger (Blackwater) cut
            v.shared = math.floor(p.shared.p * (1 - CUT.neutral))
            v.sharedSrc, v.sharedAge = p.shared.src, p.shared.age
            v.ah, v.house = v.shared, "shared"
        end
    end
    if p and p.de then   -- materials go to the auction house: the faction house's cut
        v.de = math.floor(p.de * (1 - v.cutF))
        v.deOK = hasEnchanting() or (ns.deWithoutSkill() and canPass)
        v.deWhy = not v.deOK and (canPass and "needs an enchanter" or "soulbound: only an enchanter can disenchant it themselves")
    end
    local best, bestV = "vendor", v.vendor
    if v.ah and v.ah > bestV then best, bestV = "ah", v.ah end
    if v.de and v.deOK and v.de > bestV then best, bestV = "de", v.de end
    if bestV <= 0 then best = "destroy" end
    v.best, v.bestValue = best, bestV
    return v
end

-- tooltip lines ----------------------------------------------------------------------------------------
-- Money as the game shows it: coloured amounts with the gold, silver and copper coin icons.
local COIN = {
    g = { "|cffffd700", "|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t" },
    s = { "|cffe8e8f0", "|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0|t" },
    c = { "|cffeda55f", "|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:2:0|t" },
}
local function money(c)
    c = math.floor(c or 0)
    local g, s, cp = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
    local t = {}
    local function part(n, k) t[#t + 1] = COIN[k][1] .. n .. "|r" .. COIN[k][2] end
    if g > 0 then part(g, "g") end
    if s > 0 then part(s, "s") end
    if cp > 0 or c <= 0 then part(cp, "c") end
    return table.concat(t, " ")
end
ns.money = money

-- Quest names in the quest log's difficulty colours: the client's own GetQuestDifficultyColor when it
-- has one, else the classic quest log rules (red 5+ levels above you, orange 3-4, yellow -2..+2,
-- green down to the grey level, grey below it).
local function questLevelOf(nd)
    if nd.level and nd.level > 0 then return nd.level end
    local QL = C_QuestLog
    if QL and QL.GetQuestDifficultyLevel then
        local ok, l = pcall(QL.GetQuestDifficultyLevel, nd.q)
        l = ok and usable(l)
        if type(l) == "number" and l > 0 then return l end
    end
    return nd.min   -- a route quest we can't look up: the level its guide starts at
end

local function greyRange(lvl)
    if UnitQuestTrivialLevelRange then
        local ok, r = pcall(UnitQuestTrivialLevelRange, "player")
        if ok and type(r) == "number" then return r end
    end
    return lvl <= 9 and 5 or lvl <= 19 and 6 or lvl <= 29 and 7 or lvl <= 39 and 8 or 9
end

local function questColor(level)
    if not level then return "|cffffffff" end
    if GetQuestDifficultyColor then
        local ok, c = pcall(GetQuestDifficultyColor, level)
        if ok and type(c) == "table" and c.r then
            return string.format("|cff%02x%02x%02x", c.r * 255, c.g * 255, c.b * 255)
        end
    end
    local lvl = playerLevel()
    local d = level - lvl
    if d >= 5 then return "|cffff1a1a" elseif d >= 3 then return "|cffff8040" elseif d >= -2 then return "|cffffff00"
    elseif -d <= greyRange(lvl) then return "|cff40c040" end
    return "|cff808080"
end

local function questLabel(nd) return questColor(questLevelOf(nd)) .. nd.name .. "|r" end

local HEAD = "|cff00ccffTrepGuides:|r "
-- verdict word and colour; the row that verdict uses is drawn in the same colour
local VERDICT = {
    keep = { "KEEP", "|cff40ff40" }, bank = { "BANK", "|cffff8000" }, ah = { "AUCTION", "|cffffd100" },
    vendor = { "VENDOR", "|cff8fb8ff" }, de = { "DISENCHANT", "|cffa335ee" }, destroy = { "DESTROY", "|cffa0a0a0" },
}
local GREY = "|cffa0a0a0"
local function verdict(kind) return VERDICT[kind][2] .. VERDICT[kind][1] .. "|r" end
local function pct(c) return math.floor(c * 100 + 0.5) .. "%" end

-- One row per value we have; the one to use is drawn in the verdict's colour (coin amounts keep theirs).
local function valueRows(add, v, n, indent)
    indent = indent or "   "
    local function row(kind, text)
        add(indent .. (kind and VERDICT[kind][2] or GREY) .. text .. "|r")
    end
    if v.vendor > 0 then row(v.best == "vendor" and "vendor", "Vendor " .. money(v.vendor)) end
    local pick = v.best == "ah" and v.house
    local function seen(at, src)
        if not at then return src == "Goldwright" and ", Goldwright" or "" end
        return (src == "Goldwright" and ", Goldwright " or ", seen ") .. ns.agoText(at)
    end
    if v.fac or v.neu then
        local function house(key, label, value, cut, at, src)
            if not value then return row(nil, label .. " not scanned yet") end
            row(pick == key and "ah", label .. " " .. money(value) .. " (after " .. pct(cut) .. " cut" .. seen(at, src) .. ")")
        end
        house("faction", "Faction AH", v.fac, v.cutF, v.facAt, v.facSrc)
        house("neutral", "Blackwater AH", v.neu, v.cutN, v.neuAt, v.neuSrc)
    elseif v.shared then
        local age = (v.sharedAge and v.sharedAge > 0) and (", " .. v.sharedAge .. " days old") or ""
        row(pick == "shared" and "ah", "Auction house " .. money(v.shared) .. " (house unknown: " .. tostring(v.sharedSrc)
            .. " price after 15% cut" .. age .. ")")
    end
    if v.de then
        row(v.best == "de" and "de", "Disenchant " .. money(v.de) .. " in materials" .. (v.deOK and "" or (" (" .. (v.deWhy or "needs an enchanter") .. ")")))
    end
    if n and n > 1 and v.bestValue > 0 then row(nil, n .. " of them: " .. money(v.bestValue * n)) end
end

local WHITE = "|cffffffff"
local function note(add, text) add("   " .. WHITE .. text .. "|r") end

function ns.adviceLines(id, soulbound)
    local info = itemInfo(id)
    if not info then return nil end
    local qa = ns.questAdvice(id, info)
    if ns.bagOwnedOnly() and qa.total == 0 then return nil end
    local lines = {}
    local function add(s) lines[#lines + 1] = s end
    local dungeon = DUNGEON_ITEMS[id]
    if KEEP_ITEMS[id] then
        add(HEAD .. verdict("keep"))
        for _, why in ipairs(KEEP_ITEMS[id]) do note(add, why) end
        return lines
    end
    local plan, ev
    if not (#qa.done > 0 and #qa.needs == 0) then   -- its quests are all turned in: that wins over the bank steps
        plan, ev = ns.routePlan(id, playerLevel())
    end

    -- the route banks it now and takes it out later: follow the route, even while its quest is in your log
    if plan == "bank" then
        add(HEAD .. verdict("bank"))
        note(add, "Your route takes it out of the bank at level " .. ev.min .. " (" .. ev.title .. ").")
        if #qa.needs > 0 then
            local more = {}
            for i = 1, math.min(#qa.needs, 3) do more[#more + 1] = questLabel(qa.needs[i]) end
            note(add, "For: " .. table.concat(more, ", "))
        end
        return lines
    end

    if plan == "hold" and #qa.needs == 0 and #qa.done == 0 then
        add(HEAD .. verdict("keep"))
        note(add, "Your route banks it at level " .. ev.min .. " (" .. ev.title .. ") for later.")
        return lines
    end

    if plan == "keep" and #qa.needs == 0 and #qa.done == 0 then
        add(HEAD .. verdict("keep"))
        note(add, "Your route took it out of the bank for what comes next (" .. ev.title .. ").")
        return lines
    end

    if #qa.needs > 0 then
        local first = qa.needs[1]
        for _, nd in ipairs(qa.needs) do if nd.where == "log" then first = nd break end end
        if qa.bankIt then
            add(HEAD .. verdict("bank"))
            note(add, "Needed at level " .. qa.soonest .. " for " .. questLabel(first) .. " (" .. first.guide .. ")")
        else
            add(HEAD .. verdict("keep") .. (qa.needTotal and (" " .. qa.needTotal) or ""))
            local where
            if first.where == "log" then
                where = "in quest log" .. ((first.have and (first.need or 0) > 0) and (", " .. first.have .. "/" .. first.need) or "")
            else
                where = first.guide
            end
            note(add, "Needed for " .. questLabel(first) .. " (" .. where .. ")")
            if qa.behind and not qa.inLog then
                note(add, "That guide is behind you; keep it only if you still mean to do the quest.")
            end
        end
        if #qa.needs > 1 then
            local more = {}
            for i = 2, math.min(#qa.needs, 4) do more[#more + 1] = questLabel(qa.needs[i]) end
            note(add, "Also for: " .. table.concat(more, ", "))
        end
        if qa.extra > 0 then
            local v = ns.valueAdvice(id, info, soulbound)
            add("   " .. qa.extra .. " extra: " .. verdict(v.best))
            valueRows(add, v, math.min(qa.extra, qa.bags), "      ")
        end
        return lines
    end

    local turnIn, turnInWhy = TURN_IN_ITEMS[id], nil
    if turnIn then
        local pays, why = turnInPays(turnIn)
        if pays then
            local who = turnIn.who
            if type(who) == "table" then who = who[UnitFactionGroup and UnitFactionGroup("player") or ""] end
            add(HEAD .. verdict("keep"))
            note(add, "Hand in " .. turnIn.per .. " at a time for " .. turnIn.quest .. " (repeatable)"
                .. (who and (": " .. who .. ", " .. turnIn.where) or (", " .. turnIn.where)) .. ".")
            note(add, "Each hand-in gives " .. turnIn.gives .. ".")
            local n, per = qa.total, turnIn.per
            if n > 0 then
                local full, left = math.floor(n / per), n % per
                local t
                if full == 0 then t = "You have " .. n .. " of the " .. per .. " for a hand-in."
                else
                    t = "You have " .. n .. ": " .. full .. (full == 1 and " hand-in" or " hand-ins")
                        .. (left > 0 and (", " .. left .. " toward the next") or "") .. "."
                end
                note(add, t)
            end
            if turnIn.use then note(add, turnIn.use) end
            return lines
        end
        turnInWhy = why
    end

    if dungeon then
        if currentInstance() == dungeon[1] then
            add(HEAD .. verdict("keep"))
            note(add, "It " .. dungeon[3] .. " in " .. dungeon[2] .. ", and you're in it.")
        else
            add(HEAD .. verdict("bank"))
            note(add, "It " .. dungeon[3] .. " in " .. dungeon[2] .. "; take it with you when you run it.")
        end
        return lines
    end

    local v = ns.valueAdvice(id, info, soulbound)
    add(HEAD .. verdict(v.best))
    if turnInWhy then note(add, turnInWhy) end
    if plan == "destroy" then
        note(add, "Your route says to get rid of it (" .. ev.title .. ").")
    elseif #qa.done > 0 then
        note(add, "Its quest is done (" .. questName(qa.done[1]) .. ").")
    elseif info.classID == QUEST_CLASS or info.bind == BIND_QUEST then
        note(add, (#qa.other > 0) and ("For " .. questName(qa.other[1]) .. ", which isn't on your route.")
            or "No quest in log or route needs it.")
        if #qa.other == 0 and not rawget(_G, "QuestDB") then
            note(add, "QuestieDB isn't loaded, so items a quest giver hands you can't be checked (/tgc item).")
        end
    elseif #qa.other > 0 then
        note(add, "Also used by " .. questName(qa.other[1]) .. " (not on your route).")
    end
    if v.best == "destroy" then
        note(add, "It has no vendor or auction value.")
    elseif not v.tradable and v.source then
        note(add, (soulbound == "account" or BIND_ACCOUNT[info.bind or -1]) and "Bound to your account: it can't go on the auction house."
            or "Soulbound: it can't go on the auction house.")
    end
    valueRows(add, v, qa.bags)
    return lines
end

-- tooltip hook ----------------------------------------------------------------------------------------
local function soulboundLine(data)
    local T = Enum and Enum.TooltipDataLineType
    if not (data and data.lines and T and T.ItemBinding and ITEM_SOULBOUND) then return false end
    for _, line in ipairs(data.lines) do
        if line.type == T.ItemBinding then
            local t = usable(line.leftText)
            if t and t == ITEM_SOULBOUND then return true end
            for _, g in ipairs({ "ITEM_ACCOUNTBOUND", "ITEM_BNETACCOUNTBOUND", "ITEM_BIND_TO_ACCOUNT", "ITEM_BIND_TO_BNETACCOUNT",
                                 "ITEM_ACCOUNTBOUND_UNTIL_EQUIP", "ITEM_BIND_TO_ACCOUNT_UNTIL_EQUIP" }) do
                local text = rawget(_G, g)
                if t and type(text) == "string" and t == text then return "account" end
            end
        end
    end
    return false
end

-- /tgc item: what the bag advice knows about an item (the last one you hovered, or an item ID)
function ns.explainItem(id)
    id = tonumber(id) or ns.lastItemID
    local out = {}
    local function say(t) out[#out + 1] = t end
    if not id then return { "Hover an item first (or type /tgc item <itemID>)." } end
    local info = itemInfo(id)
    local race
    if UnitRace then race = select(2, UnitRace("player")) end
    say("Item " .. id .. (info and (" (" .. tostring(info.name) .. ", class " .. tostring(info.classID) .. ", bind " .. tostring(info.bind) .. ")") or " (not cached yet)"))
    say("You: level " .. tostring(playerLevel()) .. " " .. tostring(UnitFactionGroup and UnitFactionGroup("player")) .. " " .. tostring(race)
        .. ", route " .. tostring(ns.activeRoute) .. ", " .. tostring(ns.routeStepCount and ns.routeStepCount() or "?") .. " route steps, "
        .. (function() local n = 0 for _ in pairs(routeQuest) do n = n + 1 end return n end)() .. " route quests")
    local loaded = (C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("QuestieDB")) or (IsAddOnLoaded and IsAddOnLoaded("QuestieDB"))
    local QDB = rawget(_G, "QuestDB")
    say("QuestieDB: " .. (loaded and "loaded" or "NOT loaded") .. ", QuestDB " .. (QDB and "found" or "MISSING") .. ", ItemDB " .. (rawget(_G, "ItemDB") and "found" or "MISSING"))
    if not loaded then   -- the game's own reason (the AddOns list shows the same)
        local getInfo = (C_AddOns and C_AddOns.GetAddOnInfo) or GetAddOnInfo
        local ok, name, title, _, loadable, reason = pcall(getInfo or error, "QuestieDB")
        local getState = (C_AddOns and C_AddOns.GetAddOnEnableState) or GetAddOnEnableState
        local ok2, state = pcall(getState or error, "QuestieDB", UnitName and UnitName("player"))
        if not ok2 then ok2, state = pcall(getState or error, UnitName and UnitName("player"), "QuestieDB") end
        local onDemand = C_AddOns and C_AddOns.IsAddOnLoadOnDemand and select(2, pcall(C_AddOns.IsAddOnLoadOnDemand, "QuestieDB"))
        say("QuestieDB in the AddOns list: " .. (ok and name and ("found, loadable " .. tostring(loadable) .. ", reason " .. tostring(reason)) or "NOT FOUND")
            .. ", enabled for this character: " .. (ok2 and tostring(state) or "?") .. ", load on demand: " .. tostring(onDemand))
        -- ask the game to load it now and report its answer (the reason it gives is the useful part)
        local load = (C_AddOns and C_AddOns.LoadAddOn) or LoadAddOn
        local ok3, done, why = pcall(load or error, "QuestieDB")
        say("Asked the game to load QuestieDB: " .. (ok3 and ((done and "it loaded" or "refused") .. (why and (", reason " .. tostring(why)) or "")) or ("error: " .. tostring(done)))
            .. (rawget(_G, "QuestDB") and " - QuestDB is there now: hover the item again" or ""))
        if rawget(_G, "QuestDB") then routeItemIndex = nil; logCache = nil end
    end
    local links = ns.ITEM_QUESTS and ns.ITEM_QUESTS[id]
    if links then
        local t = {} for i = 1, #links, 2 do t[#t + 1] = tostring(links[i]) end
        say("Guides tie it to quest(s): " .. table.concat(t, ", "))
    else say("Guides tie it to no quest.") end
    if QDB then
        local ok, list = pcall(routeQuestsUsing, QDB, id)
        local t = {}
        for _, q in ipairs(ok and list or {}) do
            local where = questLog().byID[q] and "in your log" or questDone(q) and "turned in" or "ahead"
            t[#t + 1] = questName(q) .. " (" .. q .. ", " .. where .. ")"
        end
        say("QuestieDB route quests using it: " .. (ok and (#t > 0 and table.concat(t, "; ") or "none") or ("error: " .. tostring(list))))
    end
    local log = questLog()
    local t = {} for _, e in ipairs(log.list) do t[#t + 1] = tostring(e.id) end
    say("Quest log (" .. #log.list .. "): " .. table.concat(t, ", "))
    local bank = routeBank[id]
    say("Route bank steps for it: " .. (bank and #bank or 0) .. (bank and (", plan: " .. tostring((ns.routePlan(id, playerLevel())))) or ""))
    if info and info.link then
        local ok, p = pcall(ns.auctionPrices, id, info.link)
        local function one(h)
            local e = ok and p[h]
            return e and (money(e.p) .. " (" .. e.src .. (e.at and (", " .. ns.agoText(e.at)) or "") .. ")") or "none"
        end
        say("Auction prices before the cut (source " .. ns.priceSourcePref() .. "): Faction AH " .. one("faction") .. ", Blackwater " .. one("neutral")
            .. ((ok and p.shared) and (", house unknown " .. money(p.shared.p) .. " (" .. tostring(p.shared.src) .. ")") or "")
            .. (ok and "" or (" - error: " .. tostring(p))))
    end
    if info then
        local ok, lines = pcall(ns.adviceLines, id, nil)
        if not ok then say("Advice error: " .. tostring(lines))
        elseif lines then for _, l in ipairs(lines) do say("  " .. l) end end
    end
    return out
end

local function decorate(tooltip, id, data)
    if id then ns.lastItemID = id end
    if not ns.bagAdviceOn() or not id then return end
    local ok, lines = pcall(ns.adviceLines, id, soulboundLine(data))
    if not ok then   -- never fail silently: say so, and keep the error for /tgc debug
        ns.lastBagError = "item " .. tostring(id) .. ": " .. tostring(lines)
        tooltip:AddLine(HEAD .. GREY .. "couldn't work this item out (/tgc debug shows why)|r", 1, 1, 1, true)
        return
    end
    if not lines then return end
    for _, l in ipairs(lines) do tooltip:AddLine(l, 1, 1, 1, true) end
end

local function hook()
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
            if tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip then return end
            local id = data and usable(data.id)
            if type(id) == "number" then decorate(tooltip, id, data) end
        end)
        ns.bagHook = "TooltipDataProcessor"
    elseif GameTooltip and GameTooltip.HookScript then   -- older clients
        local function onItem(tooltip)
            local _, link = tooltip:GetItem()
            local id = link and tonumber(link:match("item:(%d+)"))
            if id then decorate(tooltip, id, nil) end
        end
        GameTooltip:HookScript("OnTooltipSetItem", onItem)
        if ItemRefTooltip then ItemRefTooltip:HookScript("OnTooltipSetItem", onItem) end
        ns.bagHook = "OnTooltipSetItem"
    end
end
hook()
