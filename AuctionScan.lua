-- TrepGuides' own auction prices: one list per auction house (your faction's house and Blackwater).
--
-- Every auction house search the game answers is read here, whoever asked for it: Auctionator's scan
-- (its default scan is a series of browse searches), a full scan by Auctionator, Goldwright or
-- TradeSkillMaster, TrepGuides' own Scan button, or a search you type in the default auction window.
-- Each lowest price per item is saved under the house you're standing at, with the time it was seen.
-- So no auction addon is needed, and none of them is changed.
--
-- Full scans (C_AuctionHouse.ReplicateItems) on Forever, as Goldwright 0.7.13 measured them (its Scan.lua):
-- one scan that returns data per ~15 minutes per account, whichever addon asks, and every addon gets the
-- answer; a refused request gets no answer at all; ~170,000-330,000 rows, 0-based, item ID is the 17th
-- value of GetReplicateItemInfo, buyout is for the whole stack; REPLICATE_ITEM_LIST_UPDATE repeats many
-- times for one list, so a list is read once, after a request. Reading is spread over frames.
--
-- Settings (LevelingCodexTGDB): scanTab (the Scan tab on the auction window, default on), autoScan (a full
-- scan when the auction house opens and no auction addon is loaded, default on).
local addonName, ns = ...

local KEEP_DAYS = 30
local COOLDOWN = 15 * 60       -- one full scan with data per 15 minutes per account (server rule)
local TIMEOUT = 180            -- no listings after this long: the server ignored the request
local BUDGET_MS = 8            -- reading time per frame
local ROWS_PER_CHECK = 200     -- rows read between looks at the clock
-- auction addons that scan or price on their own: with one loaded, TrepGuides doesn't scan by itself
ns.AH_ADDONS = { "Auctionator", "TradeSkillMaster", "Goldwright", "Auc-Advanced", "aux-addon", "auxForever",
                 "Hammerprice", "GoldForever", "GoldMatters", "GoblinTerminal" }

local function now() return (GetServerTime and GetServerTime()) or (time and time()) or 0 end
local function clock(sec)
    sec = math.max(0, math.floor(sec + 0.5))
    return string.format("%d:%02d", math.floor(sec / 60), sec % 60)
end

-- settings -------------------------------------------------------------------------------------------
function ns.scanTabOn() return ns.db().scanTab ~= false end
function ns.setScanTab(on) ns.db().scanTab = on and true or false; if ns.updateScanTab then ns.updateScanTab() end end
function ns.autoScanOn() return ns.db().autoScan ~= false end
function ns.setAutoScan(on) ns.db().autoScan = on and true or false end

local function addonLoaded(name)
    local f = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
    if not f then return false end
    local ok, yes = pcall(f, name)
    return ok and yes and true or false
end
-- the first auction addon that is loaded, or nil
function ns.auctionAddonLoaded()
    for _, name in ipairs(ns.AH_ADDONS) do if addonLoaded(name) then return name end end
    return nil
end

-- the saved prices ------------------------------------------------------------------------------------
-- LevelingCodexTGDB.ah = { lastFullScanAt = t, houses = { ["Realm|Horde"] = { items = { [itemID] = { copper, t } },
--   scanAt = t, scanItems = n }, ["Realm|Blackwater"] = ... } }. Blackwater is shared by both factions.
local function store()
    local db = ns.db()
    db.ahMemory = nil   -- 2.8.x: prices filed by the day's house, replaced by this
    db.ah = db.ah or {}
    db.ah.houses = db.ah.houses or {}
    return db.ah
end
local function realm() return tostring(GetRealmName and GetRealmName() or "?") end
function ns.houseKey(house)
    if house == "neutral" then return realm() .. "|Blackwater" end
    if house == "faction" then return realm() .. "|" .. tostring(UnitFactionGroup and UnitFactionGroup("player") or "?") end
end
local function houseData(house, create)
    local key = ns.houseKey(house)
    if not key then return nil end
    local s = store()
    local h = s.houses[key]
    if not h and create then h = { items = {} }; s.houses[key] = h end
    return h
end
ns.houseData = houseData

-- a newer sighting replaces an older one; sightings at the same moment keep the lowest
local function record(h, id, unit, t)
    if not (id and unit and unit > 0) then return false end
    local cur = h.items[id]
    if cur and cur[2] > t then return false end
    if cur and cur[2] == t then
        if unit < cur[1] then cur[1] = unit end
        return true
    end
    h.items[id] = { unit, t }
    return true
end

-- Your own price for an item at one house ("faction" or "neutral"): copper per item, time seen.
function ns.ownPrice(house, id)
    local h = houseData(house)
    local e = h and h.items and h.items[id]
    if e and e[2] >= now() - KEEP_DAYS * 86400 then return e[1], e[2] end
    return nil
end

function ns.pruneAuctionPrices()
    local cutoff = now() - KEEP_DAYS * 86400
    for _, h in pairs(store().houses) do
        for id, e in pairs(h.items or {}) do if type(e) ~= "table" or (e[2] or 0) < cutoff then h.items[id] = nil end end
        if (h.scanAt or 0) < cutoff then h.scanAt, h.scanItems = nil, nil end   -- its prices are gone too
    end
end

-- where you are ---------------------------------------------------------------------------------------
local atAH = false
local function hereHouse()
    if not atAH then return nil end
    return ns.currentHouse and ns.currentHouse() or nil
end

-- searches: browse results, commodity and item searches -----------------------------------------------
-- items priced from searches during this visit to the auction house (reset each time it opens)
local visit = { house = nil, ids = {}, n = 0 }
local function noteSeen(house, id)
    if visit.house ~= house then visit.house, visit.ids, visit.n = house, {}, 0 end
    if id and not visit.ids[id] then visit.ids[id] = true; visit.n = visit.n + 1 end
end

local function fromBrowse(results)
    local house = hereHouse()
    if not house or type(results) ~= "table" then return end
    local h, t = houseData(house, true), now()
    for _, r in ipairs(results) do
        local id = type(r) == "table" and r.itemKey and r.itemKey.itemID
        local p = type(r) == "table" and tonumber(r.minPrice)
        if id and p and record(h, id, p, t) then noteSeen(house, id) end
    end
end

local function fromCommodity(itemID)
    local AH = C_AuctionHouse
    local house = hereHouse()
    if not (house and itemID and AH and AH.GetNumCommoditySearchResults and AH.GetCommoditySearchResultInfo) then return end
    local low
    for i = 1, math.min(AH.GetNumCommoditySearchResults(itemID) or 0, 20) do
        local r = AH.GetCommoditySearchResultInfo(itemID, i)
        local p = r and tonumber(r.unitPrice)
        if p and p > 0 and (not low or p < low) then low = p end
    end
    if low and record(houseData(house, true), itemID, low, now()) then noteSeen(house, itemID) end
end

local function fromItemSearch(itemKey)
    local AH = C_AuctionHouse
    local house = hereHouse()
    if not (house and type(itemKey) == "table" and itemKey.itemID and AH and AH.GetNumItemSearchResults and AH.GetItemSearchResultInfo) then return end
    local low
    for i = 1, math.min(AH.GetNumItemSearchResults(itemKey) or 0, 100) do
        local r = AH.GetItemSearchResultInfo(itemKey, i)
        local p = r and tonumber(r.buyoutAmount)
        if p and p > 0 then
            p = math.floor(p / math.max(tonumber(r.quantity) or 1, 1))
            if not low or p < low then low = p end
        end
    end
    if low and record(houseData(house, true), itemKey.itemID, low, now()) then noteSeen(house, itemKey.itemID) end
end

-- full scans ------------------------------------------------------------------------------------------
local awaiting, taken = false, false   -- a full scan was requested / its list was already taken
local ours                             -- { at, auto } when the request was TrepGuides'
local run                              -- the list being read
ns.scanStatus = nil                    -- a line for the Scan tab

function ns.scanCooldownLeft()
    local last = store().lastFullScanAt or 0
    if last == 0 then return 0 end
    return math.max(0, last + COOLDOWN - now())
end
function ns.scanRunning() return run ~= nil or awaiting end

local function redraw() if ns.redrawScanPanel then pcall(ns.redrawScanPanel) end end

local function finish(outcome)
    local r = run
    run = nil
    if not r then return end
    if outcome == "saved" then
        local h = houseData(r.house, true)
        h.items = h.items or {}
        for id, p in pairs(r.agg) do record(h, id, p, r.at) end
        h.scanAt, h.scanItems = r.at, r.items
        ns.scanStatus = nil   -- the house list shows it: "Last full scan 1m ago (5,070 items)"
    elseif outcome == "closed" then
        ns.scanStatus = "The auction house closed while the scan was being read, so it wasn't saved."
    else
        ns.scanStatus = "Full scan: " .. tostring(outcome)
    end
    redraw()
end

local function readStep()
    local r = run
    if not r then return end
    if not atAH then return finish("closed") end
    local get = C_AuctionHouse.GetReplicateItemInfo
    local clockf = debugprofilestop
    local start = clockf and clockf()
    while r.i <= r.last do
        for _ = 1, ROWS_PER_CHECK do
            if r.i > r.last then break end
            local _, _, count, _, _, _, _, _, _, buyout, _, _, _, _, _, _, itemID = get(r.i)
            buyout = tonumber(buyout)
            if itemID and buyout and buyout > 0 then
                local unit = math.floor(buyout / math.max(tonumber(count) or 1, 1))
                local cur = r.agg[itemID]
                if not cur then r.items = r.items + 1 end
                if not cur or unit < cur then r.agg[itemID] = unit end
            end
            r.i = r.i + 1
        end
        if not start or clockf() - start > BUDGET_MS then break end
    end
    r.done = r.i - r.first
    if r.i > r.last then return finish("saved") end
    if r.done % 5000 < ROWS_PER_CHECK then redraw() end
    C_Timer.After(0, readStep)
end

local function onReplicate()
    local AH = C_AuctionHouse
    if run or not (AH and AH.GetNumReplicateItems and AH.GetReplicateItemInfo) then return end
    local total = AH.GetNumReplicateItems() or 0
    local s = store()
    -- the event repeats for a list already taken: a list is new only after a request, or (none seen,
    -- e.g. after a /reload) when the last full scan is older than the 15 minutes
    local new = awaiting or (not taken and now() - (s.lastFullScanAt or 0) >= COOLDOWN)
    if total == 0 or not new then return end
    awaiting, taken, ours = false, true, nil
    s.lastFullScanAt = now()
    local house = hereHouse()
    if not house then
        ns.scanStatus = atAH and "A full scan came in here, but prices on Zephras Isle aren't recorded." or nil
        return redraw()
    end
    local first = 0
    if select(17, AH.GetReplicateItemInfo(0)) == nil and select(17, AH.GetReplicateItemInfo(total)) ~= nil then first = 1 end
    run = { house = house, at = now(), total = total, first = first, i = first, last = first + total - 1,
            agg = {}, items = 0, done = 0 }
    ns.scanStatus = nil
    redraw()
    C_Timer.After(0, readStep)
end

-- any addon's request (and the game's) passes through here; the hook never changes what it does
if hooksecurefunc and C_AuctionHouse and C_AuctionHouse.ReplicateItems then
    pcall(hooksecurefunc, C_AuctionHouse, "ReplicateItems", function()
        awaiting, taken = true, false
        local asked = GetTime and GetTime() or 0
        C_Timer.After(TIMEOUT, function()
            if awaiting and not run and (not ours or ours.at == asked) then
                awaiting = false
                if ours then
                    ns.scanStatus = "The server didn't send the listings. That happens when any addon did a full scan in the last 15 minutes."
                end
                ours = nil
                redraw()
            end
        end)
        if ours then ours.at = asked end
    end)
end

-- TrepGuides' own full scan. Returns true, or false and why not.
function ns.startScan(auto)
    local AH = C_AuctionHouse
    if run or awaiting then return false, "A full scan is already running." end
    if not atAH then return false, "Open the auction house first." end
    if not (AH and AH.ReplicateItems) then return false, "This game version has no full scan." end
    if not (ns.currentHouse and ns.currentHouse()) then return false, "Prices on Zephras Isle aren't recorded." end
    local left = ns.scanCooldownLeft()
    if left > 0 then
        return false, "The next full scan is possible in " .. clock(left) .. " (one per 15 minutes per account, whichever addon scans)."
    end
    ours = { auto = auto and true or false }
    AH.ReplicateItems()
    ns.scanStatus = auto and "Scanning by itself (no auction addon loaded). Waiting for the server..." or "Waiting for the server..."
    redraw()
    return true
end

-- 12345 -> "12,345"
local function count(n)
    local str = tostring(math.floor(n or 0))
    local out = str:reverse():gsub("(%d%d%d)", "%1,"):reverse()
    return (out:gsub("^,", ""))
end
ns.countText = count
local function items(n) return count(n) .. (n == 1 and " item" or " items") end

-- Scan tab: the panel's text
function ns.scanLines()
    local out = {}
    local house = atAH and ns.currentHouse and ns.currentHouse()
    out.here = not atAH and "Open the auction house to scan it."
        or house and ("You're at: " .. (ns.HOUSES[house] or house) .. (house == "faction" and " (5% cut)" or " (15% cut)"))
        or "You're on Zephras Isle. Prices here aren't saved."
    if run then
        out.state = "Reading the scan: " .. count(run.done) .. " of " .. count(run.total) .. " listings..."
    elseif awaiting then
        out.state = "Waiting for the server to send the listings (usually 20-60 seconds)..."
    else
        out.state = ns.scanStatus or ""
    end
    local left = ns.scanCooldownLeft()
    out.cooldown = ((run or awaiting) and "" or left > 0 and ("Next full scan in " .. clock(left) .. ". ") or "Ready to scan. ")
        .. "The game allows one full scan per 15 minutes per account, whichever addon asks."
    out.houses = {}
    for _, hs in ipairs({ "faction", "neutral" }) do
        local h = houseData(hs)
        local n = 0
        for _ in pairs(h and h.items or {}) do n = n + 1 end
        local name = ns.HOUSES[hs] or hs
        local head = n > 0 and (name .. ": " .. items(n) .. " priced") or (name .. ": nothing saved yet")
        local detail
        if h and h.scanAt then
            detail = "Last full scan " .. ns.agoText(h.scanAt) .. " (" .. items(h.scanItems or 0) .. ")."
        elseif n > 0 then
            detail = "No full scan yet. These prices come from searches."
        end
        if atAH and house == hs and visit.house == hs and visit.n > 0 then
            detail = (detail and (detail .. " ") or "") .. items(visit.n) .. " updated from searches this visit."
        end
        out.houses[#out.houses + 1] = { head = head, detail = detail }
    end
    return out
end

-- "5m ago", "3h ago", "2d ago"
function ns.agoText(t)
    local s = math.max(0, now() - (t or 0))
    if s < 3600 then return math.max(1, math.floor(s / 60)) .. "m ago" end
    if s < 48 * 3600 then return math.floor(s / 3600) .. "h ago" end
    return math.floor(s / 86400) .. "d ago"
end

-- events ----------------------------------------------------------------------------------------------
local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "REPLICATE_ITEM_LIST_UPDATE",
                     "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", "AUCTION_HOUSE_BROWSE_RESULTS_ADDED",
                     "COMMODITY_SEARCH_RESULTS_UPDATED", "ITEM_SEARCH_RESULTS_UPDATED" }) do
    pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, e, a1)
    local ok, err = pcall(function()
        if e == "REPLICATE_ITEM_LIST_UPDATE" then onReplicate()
        elseif e == "AUCTION_HOUSE_BROWSE_RESULTS_ADDED" then fromBrowse(a1)
        elseif e == "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" then
            if C_AuctionHouse and C_AuctionHouse.GetBrowseResults then fromBrowse(C_AuctionHouse.GetBrowseResults()) end
        elseif e == "COMMODITY_SEARCH_RESULTS_UPDATED" then fromCommodity(a1)
        elseif e == "ITEM_SEARCH_RESULTS_UPDATED" then fromItemSearch(a1)
        elseif e == "AUCTION_HOUSE_SHOW" then
            atAH = true
            visit.house, visit.ids, visit.n = nil, {}, 0
            -- the panel must never stop the scan below
            if ns.updateScanTab then
                local okTab, errTab = pcall(ns.updateScanTab, true)
                if not okTab then ns.lastBagError = "scan panel: " .. tostring(errTab) end
            end
            -- no auction addon: scan by itself (the 15-minute rule still applies)
            if ns.autoScanOn() and not ns.auctionAddonLoaded() and ns.scanCooldownLeft() == 0 then
                C_Timer.After(1, function() if atAH and not ns.scanRunning() then ns.startScan(true) end end)
            end
            redraw()
        elseif e == "AUCTION_HOUSE_CLOSED" then
            atAH = false
            if run then finish("closed") end
        elseif e == "PLAYER_LOGIN" then
            ns.pruneAuctionPrices()
        end
    end)
    if not ok then ns.lastBagError = "auction scan (" .. e .. "): " .. tostring(err) end
end)

-- the Scan tab on the auction window -------------------------------------------------------------------
-- A tab-shaped button under the auction window's right edge (Blizzard's own tabs stay as they are) and a
-- small panel beside the window: where you are, the Scan button and what is saved for each house.
-- The panel opens with the auction window. Closing it (X or the tab) is remembered (scanPanelOpen) until
-- it is opened again with the tab.
local tab, scanPanel, ticker
local PAD, WIDTH = 12, 300
local TEXT_W = WIDTH - 2 * PAD

function ns.scanPanelOpenOn() return ns.db().scanPanelOpen ~= false end

-- stacks the panel's parts top to bottom: wrapped text never runs into the next part, and the panel's
-- height follows its content
local function layout(p)
    local y = -PAD
    local function place(obj, gap, h)
        if not obj:IsShown() then return end
        y = y - (gap or 0)
        obj:ClearAllPoints()
        obj:SetPoint("TOPLEFT", p, "TOPLEFT", PAD + (rawget(obj, "indent") or 0), y)
        y = y - (h or obj:GetHeight())
    end
    local function textH(fs) return math.ceil(fs:GetStringHeight() or 0) end
    place(p.title, 0, 16)
    place(p.here, 10, textH(p.here))
    place(p.scan, 8, 24)
    place(p.cooldown, 6, textH(p.cooldown))
    place(p.state, 8, textH(p.state))
    place(p.housesHead, 14, 14)
    for _, r in ipairs(p.houseRows) do
        place(r.head, 6, textH(r.head))
        place(r.detail, 2, textH(r.detail))
    end
    local autoH = math.max(20, textH(p.auto.label) + 4)
    p.auto:SetHeight(autoH)
    place(p.auto, 14, autoH)
    place(p.autoNote, 4, textH(p.autoNote))
    p:SetHeight(-y + PAD)
end

function ns.redrawScanPanel()
    local p = scanPanel
    if not (p and p:IsShown()) then return end
    local l = ns.scanLines()
    p.here:SetText(l.here)
    p.cooldown:SetText(l.cooldown)
    p.state:SetText(l.state)
    p.state:SetShown(l.state ~= "")
    for i, r in ipairs(p.houseRows) do
        local h = l.houses[i] or {}
        r.head:SetText(h.head or "")
        r.detail:SetText(h.detail or "")
        r.detail:SetShown(h.detail ~= nil)
    end
    local can = atAH and not ns.scanRunning() and ns.scanCooldownLeft() == 0 and ns.currentHouse and ns.currentHouse()
    p.scan:SetActive(can and true or false)
    p.auto:SetChecked(ns.autoScanOn())
    local addon = ns.auctionAddonLoaded()
    p.autoNote:SetText(addon and ("Not now: " .. addon .. " is loaded and scans for you. Its scans are saved here too.")
        or "Only when no auction addon is loaded.")
    layout(p)
end

local function setPanelOpen(open)
    ns.db().scanPanelOpen = open and true or false
    if scanPanel then scanPanel:SetShown(open) end
    redraw()
end

local function buildScanUI()
    local AHF = AuctionHouseFrame
    local kit = ns.uiKit
    if not (AHF and kit) then return false end
    tab = kit.button(AHF, "TrepGuides Scan", 130, function()
        setPanelOpen(not scanPanel:IsShown())
    end)
    tab:SetPoint("TOPRIGHT", AHF, "BOTTOMRIGHT", -8, 2)

    local p = CreateFrame("Frame", "TrepGuidesScanPanel", AHF)
    scanPanel = p
    p:SetSize(WIDTH, 300)
    p:SetPoint("TOPLEFT", AHF, "TOPRIGHT", 4, 0)
    p:EnableMouse(true)
    kit.tex(p, "BACKGROUND", "bg"):SetAllPoints()
    kit.border(p, "edge")
    local function line(template, key, width)
        local fs = kit.text(p, template or "GameFontHighlightSmall", key or "light")
        fs:SetWidth(width or TEXT_W); fs:SetJustifyH("LEFT"); fs:SetWordWrap(true)
        return fs
    end
    p.title = line("GameFontNormal", "gold", TEXT_W - 24)
    p.title:SetText("TrepGuides auction scan")
    local close = CreateFrame("Button", nil, p, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -2, -2)
    close:SetScript("OnClick", function() setPanelOpen(false) end)
    p.here = line("GameFontHighlight")
    p.scan = kit.button(p, "Scan this auction house", TEXT_W, function()
        local ok, why = ns.startScan(false)
        if not ok then ns.scanStatus = why end
        ns.redrawScanPanel()
    end)
    p.cooldown = line(nil, "dim")
    p.state = line()
    p.housesHead = line("GameFontNormalSmall", "gold")
    p.housesHead:SetText("Saved prices")
    p.houseRows = {}
    for i = 1, 2 do
        local r = { head = line() }
        r.detail = line(nil, "dim", TEXT_W - 10)
        r.detail.indent = 10
        p.houseRows[i] = r
    end
    p.auto = kit.option(p, "Scan automatically when I open the auction house", nil, false, function()
        ns.setAutoScan(not ns.autoScanOn()); ns.redrawScanPanel()
    end)
    p.auto:SetWidth(TEXT_W)
    p.auto.label:SetWidth(TEXT_W - 24); p.auto.label:SetJustifyH("LEFT"); p.auto.label:SetWordWrap(true)
    p.autoNote = line(nil, "dim", TEXT_W - 24)
    p.autoNote.indent = 24
    p:SetScript("OnShow", function()
        redraw()
        if not ticker and C_Timer.NewTicker then ticker = C_Timer.NewTicker(1, ns.redrawScanPanel) end
    end)
    p:SetScript("OnHide", function() if ticker then ticker:Cancel(); ticker = nil end end)
    p:Hide()
    return true
end

-- opening: true when the auction window has just opened (the panel then opens unless you closed it)
function ns.updateScanTab(opening)
    if not tab and ns.scanTabOn() and AuctionHouseFrame then pcall(buildScanUI) end
    if not tab then return end
    tab:SetShown(ns.scanTabOn())
    if not ns.scanTabOn() then
        scanPanel:Hide()
    elseif opening and ns.scanPanelOpenOn() then
        scanPanel:Show()
    end
end

-- /tgc scan
function ns.scanCommand()
    local ok, why = ns.startScan(false)
    ns.say(ok and "Full scan requested." or why)
end
