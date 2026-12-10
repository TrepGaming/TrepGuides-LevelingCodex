local addonName, ns = ...
-- Quest tooltips: whether a quest is on the route you picked (/tgc > General) and the guide and step it is
-- handed in at. Shown on EllesmereUI's quest card (its tracker's hover, and beside the map's quest log) and
-- on the game's quest tooltips (quest links in chat and other addons that use them).
-- The index (ns.questStops, quest -> { sid, i, kind, route }) is built by Register.lua as it registers.

local MAX_SHOWN = 3   -- hand-ins listed at most (a repeatable hand-in can be on the route several times)

function ns.questTipsOn() return ns.db().questTips ~= false end
function ns.setQuestTips(on) ns.db().questTips = on and true or false end

local function usable(v)
    if v == nil then return nil end
    if issecretvalue and issecretvalue(v) then return nil end
    if canaccessvalue and not canaccessvalue(v) then return nil end
    return v
end

-- Codex's live section for a section id (the guide packs' tables, patched by Register.lua)
local sectionById
local function section(sid)
    local s = sectionById and sectionById[sid]
    if s then return s end
    sectionById = {}
    local core = rawget(_G, "LevelingCodexCore")
    local list = core and core.guidePacks and core.guidePacks.sections
        and core.guidePacks.sections(UnitFactionGroup("player"))
    for _, sec in ipairs(list or {}) do sectionById[sec.id] = sec end
    return sectionById[sid]
end

-- Where registered steps stand in Codex now, from its route rows: for each stop its number among its guide's
-- steps that count (the ones in Codex's step bar: not hidden by a condition, not greyed or cut), the guide's
-- count and the step's state. A guide with no rows at all isn't one Codex offers this character (another
-- race's starting zone): its stops are left out. Without readable rows each stop keeps its place in its guide.
local function locate(stops)
    local want, bySec = {}, {}
    for _, stop in ipairs(stops) do
        local sec = section(stop.sid)
        local step = sec and type(sec.steps) == "table" and sec.steps[stop.i]
        stop.sec, stop.step = sec, step
        if sec then want[sec] = true end
    end
    local core = rawget(_G, "LevelingCodexCore")
    local Q = core and core.quests
    local ok, rows = false, nil
    if Q and Q.rows then ok, rows = pcall(Q.rows) end
    if ok and type(rows) == "table" then
        for _, row in ipairs(rows) do
            local sec = row.section
            if sec and want[sec] then
                local t = bySec[sec]
                if not t then t = { total = 0, steps = {} }; bySec[sec] = t end
                local counts = row.state ~= "filtered" and not row.grey and not row.cut
                if counts then t.total = t.total + 1 end
                if row.step then t.steps[row.step] = { counts and t.total or false, row.state } end
            end
        end
    else
        bySec = nil
    end
    local out = {}
    for _, stop in ipairs(stops) do
        if not bySec then
            stop.n, stop.total, stop.state = stop.i, stop.sec and type(stop.sec.steps) == "table" and #stop.sec.steps or nil, nil
            out[#out + 1] = stop
        else
            local t = stop.sec and bySec[stop.sec]
            local r = t and stop.step and t.steps[stop.step]
            if r then
                stop.n, stop.total, stop.state = r[1], t.total, r[2]
                out[#out + 1] = stop
            end
        end
    end
    return out
end

-- One stop per guide: a quest handed in at several places in one guide (copies for different conditions)
-- shows the first one that isn't hidden right now, else the first.
local function onePerGuide(stops)
    local out, at = {}, {}
    for _, stop in ipairs(stops) do
        local k = at[stop.sid]
        if not k then
            out[#out + 1] = stop; at[stop.sid] = #out
        elseif out[k].n == false and stop.n then
            out[k] = stop
        end
    end
    return out
end

local function currentGuide()
    local api = rawget(_G, "LevelingCodexAPI")
    local ok, id = pcall(api and api.GetCurrentGuide or function() end)
    return ok and id or nil
end

local WHITE, DIM, GOOD, WARN = { 1, 1, 1 }, { 0.63, 0.63, 0.63 }, { 0.25, 1, 0.25 }, { 1, 0.5, 0 }

-- One stop as two lines: the guide's name, then its step and how it stands.
local function stopLines(out, prefix, stop, here)
    local n, total, state = stop.n, stop.total, stop.state
    local title = ns.titles[stop.sid] or stop.sid
    out[#out + 1] = { prefix .. title, WHITE }
    local bits = {}
    if n then bits[#bits + 1] = "Step " .. n .. (total and (" of " .. total) or "")
    else bits[#bits + 1] = "Step hidden for now (its condition isn't met yet)" end
    if state == "done" then bits[#bits + 1] = "done"
    elseif state == "skipped" then bits[#bits + 1] = "skipped" end
    if stop.sid == here then bits[#bits + 1] = "the guide you're on" end
    out[#out + 1] = { table.concat(bits, ", "), DIM }
end

-- The lines for a quest: { text, colour } pairs, or nil when there is nothing to say.
function ns.questTipLines(q)
    if not ns.questStops then return nil end   -- not registered (see /tgc status)
    local routeName = ns.ROUTES[ns.loaded.route or ns.routeMode()] or "chosen"
    local turnins, others, accepts = {}, {}, {}
    for _, stop in ipairs(ns.questStops[q] or {}) do
        if stop.kind == "turnin" then
            if stop.route then turnins[#turnins + 1] = stop else others[#others + 1] = stop end
        elseif stop.route then
            accepts[#accepts + 1] = stop
        end
    end
    turnins, others, accepts = onePerGuide(locate(turnins)), onePerGuide(locate(others)), onePerGuide(locate(accepts))
    local here = currentGuide()
    local out = {}
    if #turnins > 0 then
        for k = 1, math.min(#turnins, MAX_SHOWN) do
            stopLines(out, k == 1 and "Turn in: " or "Also turned in: ", turnins[k], here)
        end
        if #turnins > MAX_SHOWN then
            out[#out + 1] = { "and " .. (#turnins - MAX_SHOWN) .. " more", DIM }
        end
        out.verdict = GOOD
    elseif #accepts > 0 then
        out[#out + 1] = { "On your " .. routeName .. " route, but not turned in there.", WARN }
        stopLines(out, "Picked up in: ", accepts[1], here)
        out.verdict = WARN
    else
        out[#out + 1] = { "Not on your " .. routeName .. " route.", WARN }
        out.verdict = WARN
    end
    if #turnins == 0 and #others > 0 then
        stopLines(out, "Turned in in another list: ", others[1], here)
    end
    return out
end

-- A quest's lines with the error caught: never fail silently (the error is kept for /tgc debug).
local function safeLines(q)
    local ok, lines = pcall(ns.questTipLines, q)
    if ok then return lines end
    ns.questTipError = "quest " .. tostring(q) .. ": " .. tostring(lines)
    return { { "Couldn't work this quest out (/tgc debug shows why).", WARN } }
end

-- Game tooltips --------------------------------------------------------------------------------------------
local function hookGameTooltips()
    if not (TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType
            and Enum.TooltipDataType.Quest) then return end
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Quest, function(tooltip, data)
        if tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip then return end
        if not ns.questTipsOn() then return end
        local q = data and usable(data.id)
        if type(q) ~= "number" then return end
        local lines = safeLines(q)
        if not lines then return end
        tooltip:AddLine(" ")
        tooltip:AddLine("TrepGuides", 0, 0.8, 1)
        for _, l in ipairs(lines) do tooltip:AddLine(l[1], l[2][1], l[2][2], l[2][3], true) end
        tooltip:Show()
    end)
    ns.questTipHooks = (ns.questTipHooks and (ns.questTipHooks .. ", ") or "") .. "game tooltips"
end

-- EllesmereUI quest card ----------------------------------------------------------------------------------
-- The card is EllesmereUI's own frame (EllesmereUIQuestTracker_Details.lua), filled by its FillCard and
-- ended by card:SetSize(width, height). Our section goes under its rewards: after each SetSize we write
-- our lines below its content and make the card that much taller, before EllesmereUI paints its look.
local PAD = 10          -- the card's padding (CARD_PAD)
local cardQuest         -- the quest the card was last asked to show
local card              -- the card frame, found on its first show
local texts, used = {}, 0

local function cardText(f, EQT, EUI, text, y, size, rgb)
    used = used + 1
    local fs = texts[used]
    if not fs then
        fs = f:CreateFontString(nil, "OVERLAY")
        fs:SetJustifyH("LEFT")
        fs:SetWordWrap(true)
        texts[used] = fs
    end
    local flag = EUI.GetFontOutlineFlag and EUI.GetFontOutlineFlag("questTracker") or ""
    local font = EQT.GetFont and EQT.GetFont()
    if not (font and pcall(fs.SetFont, fs, font, size, flag)) then fs:SetFont("Fonts/FRIZQT__.TTF", size, flag) end
    fs:SetSpacing(2)
    fs:SetWidth(f:GetWidth() - PAD * 2)
    fs:SetTextColor(rgb[1], rgb[2], rgb[3], 1)
    fs:SetText(text)
    fs:ClearAllPoints()
    fs:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -y)
    fs:Show()
    return math.ceil(fs:GetStringHeight())
end

local function extendCard(f, height, EQT, EUI)
    used = 0
    local lines = cardQuest and ns.questTipsOn() and safeLines(cardQuest)
    if lines and type(height) == "number" then
        -- EllesmereUI ends the card at its content's bottom + PAD - 3; ours starts a section gap below that
        local y = height - PAD + 3 + 8
        local accent = EUI.ELLESMERE_GREEN
        local head = accent and { accent.r, accent.g, accent.b } or { 0, 0.8, 1 }
        y = y + cardText(f, EQT, EUI, "TREPGUIDES", y, 10, head) + 5
        for _, l in ipairs(lines) do
            local rgb = l[2]
            if rgb == DIM and EUI.TEXT_DIM then rgb = { EUI.TEXT_DIM.r, EUI.TEXT_DIM.g, EUI.TEXT_DIM.b } end
            y = y + cardText(f, EQT, EUI, l[1], y, rgb == WHITE and 12 or 11, rgb) + 3
        end
        f:SetHeight(y + PAD - 3)
    end
    for k = used + 1, #texts do texts[k]:Hide() end
end

local function hookEllesmere()
    local EQT, EUI = rawget(_G, "EllesmereUIQuestTracker"), rawget(_G, "EllesmereUI")
    if not (EQT and EUI and type(EQT.ShowQuestCard) == "function" and type(EUI.ShowTooltipFrame) == "function"
            and type(EQT.QuestCardOwner) == "function") then return end
    local inside, lastShown = false, nil
    hooksecurefunc(EUI, "ShowTooltipFrame", function(f) if inside then lastShown = f end end)
    local function attach(f)
        card = f
        hooksecurefunc(f, "SetSize", function(self, _, h)
            local ok, err = pcall(extendCard, self, h, EQT, EUI)
            if not ok then ns.questTipError = "quest card: " .. tostring(err) end
        end)
    end
    local show = EQT.ShowQuestCard
    EQT.ShowQuestCard = function(line, id, beside)
        cardQuest, inside, lastShown = id, true, nil
        show(line, id, beside)
        inside = false
        -- the first card: now we know the frame, so fill it again with our section in it
        if not card and lastShown and line and EQT.QuestCardOwner() == line then
            attach(lastShown)
            show(line, id, beside)
        end
    end
    ns.questTipHooks = (ns.questTipHooks and (ns.questTipHooks .. ", ") or "") .. "EllesmereUI quest card"
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function(self, event)
    if event ~= "PLAYER_LOGIN" then return end
    self:UnregisterAllEvents()
    local ok, err = pcall(hookGameTooltips)
    if not ok then ns.questTipError = "game tooltip hook: " .. tostring(err) end
    ok, err = pcall(hookEllesmere)
    if not ok then ns.questTipError = "EllesmereUI hook: " .. tostring(err) end
end)
