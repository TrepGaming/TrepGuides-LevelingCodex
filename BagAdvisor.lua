-- TrepGuides bag advice: a few lines on item tooltips saying what to do with the item.
--
-- 1. Quests first. An item is kept when a quest in your log needs it (matched by the quest log's own
--    item objectives) or when a quest still ahead on your TrepGuides route needs it (ItemData.lua: the
--    items the guides tie to quests). If that quest is a few levels away, it says to bank it. Items whose
--    quests you've turned in, and quest items nothing on your route uses, are marked as safe to sell
--    or destroy. When you have more than the quests need, it says how many are extra.
-- 2. Otherwise the best payout: vendor, auction house (after the auction house cut: 5% at your faction's
--    house, 15% at the neutral Blackwater house) or disenchanting (materials sold at the auction house,
--    after the same cut). Auction prices come from Auctionator's scan data or TradeSkillMaster; without
--    either, only the vendor price is known.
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
ns.HOUSES = { faction = "Faction auction house (5% cut)", neutral = "Blackwater auction house (15% cut)" }
ns.PRICE_SOURCES = { "auto", "auctionator", "tsm" }
function ns.bagAdviceOn() return ns.db().bagAdvice ~= false end
function ns.setBagAdvice(on) ns.db().bagAdvice = on and true or false end
function ns.bagOwnedOnly() return ns.db().bagOwnedOnly ~= false end
function ns.setBagOwnedOnly(on) ns.db().bagOwnedOnly = on and true or false end
function ns.ahHouse() return ns.db().ahHouse == "neutral" and "neutral" or "faction" end
function ns.setAhHouse(h) ns.db().ahHouse = (h == "neutral") and "neutral" or nil end
function ns.priceSourcePref()
    local p = ns.db().priceSource
    return (p == "auctionator" or p == "tsm") and p or "auto"
end
function ns.setPriceSourcePref(p) ns.db().priceSource = (p == "auctionator" or p == "tsm") and p or nil end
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
function ns.noteRouteStep(g, e)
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

-- game state, cached until it changes ----------------------------------------------------------------
local logCache, hasEnchantingCache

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
                local entry = { id = id, title = usable(info.title) or ("quest " .. id), items = {} }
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

local function hasEnchanting()
    if hasEnchantingCache ~= nil then return hasEnchantingCache end
    hasEnchantingCache = false
    local S = C_SkillInfo
    if S and S.GetNumSkillLines and S.GetSkillLineInfo then
        for i = 1, S.GetNumSkillLines() or 0 do
            local a = S.GetSkillLineInfo(i)
            if a and a.skillID == ENCHANTING and (a.rank or 0) > 0 then hasEnchantingCache = true break end
        end
    elseif GetNumSkillLines and GetSkillLineInfo then   -- older clients: by name
        local want = GetSpellInfo and GetSpellInfo(7411)        -- "Enchanting"
        for i = 1, GetNumSkillLines() or 0 do
            local name, header, _, rank = GetSkillLineInfo(i)
            if not header and want and name == want and (rank or 0) > 0 then hasEnchantingCache = true break end
        end
    end
    return hasEnchantingCache
end

local watch = CreateFrame("Frame")
for _, ev in ipairs({ "QUEST_LOG_UPDATE", "QUEST_TURNED_IN", "QUEST_ACCEPTED", "QUEST_REMOVED", "SKILL_LINES_CHANGED",
                      "PLAYER_LEVEL_UP" }) do
    pcall(watch.RegisterEvent, watch, ev)
end
watch:SetScript("OnEvent", function(_, ev)
    if ev == "SKILL_LINES_CHANGED" then hasEnchantingCache = nil else logCache = nil end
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

-- auction prices: Auctionator API v1 or TradeSkillMaster's TSM_API ------------------------------------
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
    local a = Auctionator and Auctionator.API and Auctionator.API.v1 and "Auctionator"
    local t = TSM_API and TSM_API.GetCustomPriceValue and "TradeSkillMaster"
    if pref == "auctionator" then return a end
    if pref == "tsm" then return t end
    return a or t
end

local function prices(link)
    local pref = ns.priceSourcePref()
    if pref == "auctionator" then return auctionatorPrices(link) end
    if pref == "tsm" then return tsmPrices(link) end
    local a = auctionatorPrices(link)
    if a and (a.ah or a.de) then return a end
    return tsmPrices(link) or a
end

-- the advice itself ----------------------------------------------------------------------------------
local function playerLevel() return UnitLevel and UnitLevel("player") or 1 end

-- Which quests need this item, and what's left over. Returns a table (see the fields below).
function ns.questAdvice(id, info)
    local res = { needs = {}, done = {}, other = {}, total = itemCount(id, true), bags = itemCount(id, false) }
    local log = questLog()
    local seen = {}
    -- quests in your log whose item objective is this item (the quest log names the item)
    for _, entry in ipairs(log.list) do
        for _, o in ipairs(entry.items) do
            if o.text:find(info.name, 1, true) then
                res.needs[#res.needs + 1] = { q = entry.id, name = entry.title, need = o.need, where = "log",
                                              have = o.have, objDone = o.done }
                seen[entry.id] = true
                break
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
                    res.needs[#res.needs + 1] = { q = q, name = log.byID[q].title, need = n, where = "log" }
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
function ns.valueAdvice(info, soulbound)
    local v = { vendor = info.sell or 0 }
    local tradable = not soulbound and info.bind ~= BIND_PICKUP and info.bind ~= BIND_QUEST
    local p = info.link and prices(info.link)
    local cut = CUT[ns.ahHouse()]
    v.source, v.age = p and p.source, p and p.age
    if p and p.ah and tradable then v.ah = math.floor(p.ah * (1 - cut)) end
    if p and p.de then
        v.de = math.floor(p.de * (1 - cut))
        v.deOK = hasEnchanting() or ns.deWithoutSkill()
    end
    local best, bestV = "vendor", v.vendor
    if v.ah and v.ah > bestV then best, bestV = "ah", v.ah end
    if v.de and v.deOK and v.de > bestV then best, bestV = "de", v.de end
    if bestV <= 0 then best = "destroy" end
    v.best, v.bestValue = best, bestV
    return v
end

-- tooltip lines ----------------------------------------------------------------------------------------
local function money(c)
    c = math.floor(c or 0)
    if c <= 0 then return "0c" end
    local g, s, cp = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
    local t = {}
    if g > 0 then t[#t + 1] = "|cffffd700" .. g .. "g|r" end
    if s > 0 then t[#t + 1] = "|cffc7c7cf" .. s .. "s|r" end
    if cp > 0 and g == 0 then t[#t + 1] = "|cffeda55f" .. cp .. "c|r" end
    return table.concat(t, " ")
end
ns.money = money

local HEAD = "|cff00ccffTrepGuides:|r "
local GREEN, YELLOW, ORANGE, GREY = "|cff40ff40", "|cffffd200", "|cffff9933", "|cffa0a0a0"
local BEST = { vendor = "Sell to a vendor", ah = "Sell at the auction house", de = "Disenchant",
               destroy = "Destroy it" }

function ns.adviceLines(id, soulbound)
    local info = itemInfo(id)
    if not info then return nil end
    local qa = ns.questAdvice(id, info)
    if ns.bagOwnedOnly() and qa.total == 0 then return nil end
    local lines = {}
    local function add(s) lines[#lines + 1] = s end
    local showValue = true

    if #qa.needs > 0 then
        local first = qa.needs[1]
        for _, nd in ipairs(qa.needs) do if nd.where == "log" then first = nd break end end
        local need = qa.needTotal and (" " .. qa.needTotal) or ""
        if qa.bankIt then
            add(HEAD .. YELLOW .. "Bank it|r - needed at level " .. qa.soonest .. " for " .. first.name)
            add(GREY .. "   in " .. first.guide .. "|r")
        else
            add(HEAD .. GREEN .. "Keep" .. need .. "|r - needed for " .. first.name
                .. (first.where == "log" and " (in your quest log" .. ((first.need or 0) > 0 and (", " .. first.have .. "/" .. first.need) or "") .. ")"
                    or (" (" .. first.guide .. ")")))
            if qa.behind and not qa.inLog then
                add(GREY .. "   That guide is behind you; keep it only if you still mean to do the quest.|r")
            end
        end
        if #qa.needs > 1 then
            local more = {}
            for i = 2, math.min(#qa.needs, 4) do more[#more + 1] = qa.needs[i].name end
            add(GREY .. "   Also for: " .. table.concat(more, ", ") .. "|r")
        end
        if qa.extra > 0 then
            add(GREY .. "   You have " .. qa.extra .. " more than the quests need.|r")
        else
            showValue = false
        end
    elseif #qa.done > 0 then
        add(HEAD .. ORANGE .. "Quest done|r - " .. questName(qa.done[1]) .. " is turned in; you don't need this any more.")
    elseif info.classID == QUEST_CLASS or info.bind == BIND_QUEST then
        if #qa.other > 0 then
            add(HEAD .. "For " .. questName(qa.other[1]) .. ", which isn't on your TrepGuides route.")
        else
            add(HEAD .. "No quest in your log or on your TrepGuides route uses this.")
        end
    elseif #qa.other > 0 then
        add(HEAD .. GREY .. "Also used by " .. questName(qa.other[1]) .. " (not on your route).|r")
    end

    if showValue then
        local v = ns.valueAdvice(info, soulbound)
        local each = BEST[v.best]
        local what = (v.best == "destroy") and "no vendor or auction value"
            or (money(v.bestValue) .. (v.best == "de" and " in materials" or "") .. " each")
        if qa.extra > 0 then each = "Extras: " .. each:sub(1, 1):lower() .. each:sub(2) end
        add((#lines == 0 and HEAD or "   ") .. GREEN .. each .. "|r - " .. what)
        local parts = { "Vendor " .. (v.vendor > 0 and money(v.vendor) or "-") }
        if v.source then
            parts[#parts + 1] = "Auction " .. (v.ah and money(v.ah) or "-")
            if v.de then parts[#parts + 1] = "Disenchant " .. money(v.de) .. (v.deOK and "" or " (needs an enchanter)") end
        end
        local note = v.source and ("after the " .. (ns.ahHouse() == "neutral" and "Blackwater" or "faction") .. " cut, "
            .. v.source .. (v.age and v.age > 2 and (", scan " .. v.age .. " days old") or "") .. ")")
            or "(no auction data: install Auctionator and scan the auction house)"
        add(GREY .. "   " .. table.concat(parts, "  |  ") .. "  " .. (v.source and ("(" .. note) or note) .. "|r")
        if qa.bags > 1 and v.bestValue > 0 then
            local n = qa.extra > 0 and math.min(qa.extra, qa.bags) or qa.bags
            add(GREY .. "   " .. n .. " in your bags: " .. money(v.bestValue * n) .. "|r")
        end
    end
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
        end
    end
    return false
end

local function decorate(tooltip, id, data)
    if not ns.bagAdviceOn() or not id then return end
    local ok, lines = pcall(ns.adviceLines, id, soulboundLine(data))
    if not ok then
        ns.lastBagError = lines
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
