-- /tgc: TrepGuides settings panel (General, Dungeons, Bags, Step text and About tabs), drawn in Leveling Codex's current
-- theme: its Forever or Codex colours, or the external skin (Ellesmere UI) when Codex uses that.
-- It repaints itself when Codex's theme changes. Route and dungeon choices take effect when Codex
-- reads the guides, so the Save button turns into Reload while such a change is pending.
local addonName, ns = ...
local core = LevelingCodexCore

local FALLBACK = { -- Codex's Forever palette, for the rare case its theme isn't available yet
    bg = { 0.03, 0.08, 0.12, 0.97 }, panel = { 0.05, 0.13, 0.19, 1 }, gold = { 0.45, 0.85, 0.95 },
    edge = { 0.2, 0.73, 0.84, 1 }, edgeSoft = { 0.13, 0.4, 0.52, 1 }, light = { 0.88, 0.94, 0.97 },
    dim = { 0.58, 0.7, 0.77 }, accent = { 0.2, 0.73, 0.84 }, btnOn = { 0.13, 0.55, 0.69, 1 },
    btnOnInk = { 0.96, 0.99, 1 }, btnOff = { 0.04, 0.11, 0.16, 1 },
}
local function C(key)
    local pal = core and core.C
    local v = pal and pal[key] or FALLBACK[key] or FALLBACK.light
    return v[1], v[2], v[3], v[4] or 1
end
local function skin() return core and core.skinSupport end
local function euiOn()
    local E = skin()
    return E and E.on and E.on() or false
end

local W, H = 460, 612
local panel, painted, activeTab
local paint = {}   -- { obj, colorKey, how }

local function remember(obj, key, how) paint[#paint + 1] = { obj, key, how } end
local function tex(parent, layer, key)
    local t = parent:CreateTexture(nil, layer)
    t:SetColorTexture(C(key))
    remember(t, key, "tex")
    return t
end
local function text(parent, template, key, size)
    local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlight")
    fs:SetTextColor(C(key or "light"))
    remember(fs, key or "light", "font")
    if size then
        local f, _, flags = fs:GetFont()
        fs:SetFont(f, size, flags)
    end
    return fs
end
local function border(f, key)
    local t = {}
    for i, p in ipairs({ { "TOPLEFT", "TOPRIGHT", nil, 1 }, { "BOTTOMLEFT", "BOTTOMRIGHT", nil, 1 },
                         { "TOPLEFT", "BOTTOMLEFT", 1, nil }, { "TOPRIGHT", "BOTTOMRIGHT", 1, nil } }) do
        local e = tex(f, "BORDER", key)
        e:SetPoint(p[1]); e:SetPoint(p[2])
        if p[3] then e:SetWidth(p[3]) else e:SetHeight(p[4]) end
        t[i] = e
    end
    return t
end

-- A flat button in the theme's colours (Codex draws its own buttons the same way).
local function button(parent, label, w, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, 24)
    b.bg = tex(b, "BACKGROUND", "btnOff"); b.bg:SetAllPoints()
    border(b, "edgeSoft")
    b.label = text(b, "GameFontHighlight", "light")
    b.label:SetPoint("CENTER")
    b.label:SetText(label)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(); hl:SetColorTexture(1, 1, 1, 0.08)
    b:SetScript("OnClick", onClick)
    function b:SetActive(on)
        self.active = on
        self.bg:SetColorTexture(C(on and "btnOn" or "btnOff"))
        self.label:SetTextColor(C(on and "btnOnInk" or "light"))
    end
    return b
end

-- A flat checkbox / radio row: box, label and an optional dim description.
local function option(parent, label, desc, radio, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(W - 60, desc and 36 or 22)
    local box = CreateFrame("Frame", nil, b)
    box:SetSize(16, 16); box:SetPoint("TOPLEFT", 0, -2)
    tex(box, "BACKGROUND", "btnOff"):SetAllPoints()
    border(box, "edge")
    b.mark = tex(box, "ARTWORK", "accent")
    b.mark:SetPoint("TOPLEFT", radio and 4 or 3, radio and -4 or -3)
    b.mark:SetPoint("BOTTOMRIGHT", radio and -4 or -3, radio and 4 or 3)
    b.label = text(b, "GameFontHighlight", "light")
    b.label:SetPoint("TOPLEFT", box, "TOPRIGHT", 8, -1)
    b.label:SetText(label)
    if desc then
        b.desc = text(b, "GameFontHighlightSmall", "dim")
        b.desc:SetPoint("TOPLEFT", b.label, "BOTTOMLEFT", 0, -3)
        b.desc:SetWidth(W - 90); b.desc:SetJustifyH("LEFT")
        b.desc:SetText(desc)
    end
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetPoint("TOPLEFT", -4, 2); hl:SetPoint("BOTTOMRIGHT", 0, -2); hl:SetColorTexture(1, 1, 1, 0.05)
    b:SetScript("OnClick", onClick)
    function b:SetChecked(on) self.mark:SetShown(on and true or false) end
    return b
end

-- The game's own colour picker (the wheel and its darkness slider). `onChange(r, g, b)` runs as the
-- colour moves; Cancel calls `onCancel()` (else onChange with the old colour). Newer clients open it with
-- SetupColorPickerAndShow; older ones take the fields on the frame and are shown directly.
function ns.openColourWheel(r, g, b, onChange, onCancel)
    local CPF = ColorPickerFrame
    if not CPF then ns.say("The game's colour picker isn't available."); return false end
    local function current() return CPF:GetColorRGB() end
    local function changed() onChange(current()) end
    local function cancelled(prev)
        if onCancel then onCancel(); return end
        local pr, pg, pb = r, g, b
        if type(prev) == "table" then pr, pg, pb = prev.r or prev[1] or r, prev.g or prev[2] or g, prev.b or prev[3] or b end
        onChange(pr, pg, pb)
    end
    local ok = false
    if CPF.SetupColorPickerAndShow then
        ok = pcall(CPF.SetupColorPickerAndShow, CPF, { r = r, g = g, b = b, hasOpacity = false,
            swatchFunc = changed, cancelFunc = cancelled })
    end
    if not ok then
        ok = pcall(function()
            CPF:Hide()
            CPF.hasOpacity, CPF.opacityFunc = false, nil
            CPF.func, CPF.swatchFunc, CPF.cancelFunc = changed, changed, cancelled
            CPF.previousValues = { r = r, g = g, b = b }
            CPF:SetColorRGB(r, g, b)
            if ShowUIPanel then ShowUIPanel(CPF) else CPF:Show() end
        end)
    end
    if ok then pcall(CPF.SetFrameStrata, CPF, "FULLSCREEN_DIALOG"); pcall(CPF.Raise, CPF) end
    if not ok then ns.say("The game's colour picker couldn't be opened: use a colour or the hex box instead.") end
    return ok
end

local function heading(parent, label, x, y)
    local fs = text(parent, "GameFontNormal", "gold")
    fs:SetPoint("TOPLEFT", x, y)
    fs:SetText(label)
    return fs
end

-- the same look for the Scan panel on the auction window (AuctionScan.lua)
ns.uiKit = { C = C, tex = tex, text = text, border = border, button = button, option = option }

local function refresh()
    if not panel then return end
    local route = ns.routeMode()
    for mode, b in pairs(panel.routeButtons) do b:SetChecked(route == mode) end
    panel.auto:SetChecked(ns.autoNextOn())
    if panel.steps and ns.autoStepsOn then panel.steps:SetChecked(ns.autoStepsOn()) end
    if panel.autoBind and ns.autoBindOn then panel.autoBind:SetChecked(ns.autoBindOn()) end
    if panel.autoFly and ns.autoFlyOn then panel.autoFly:SetChecked(ns.autoFlyOn()) end
    if panel.planFly and ns.planFlyOn then
        panel.planFly:SetChecked(ns.autoFlyOn() and ns.planFlyOn())
        if panel.planFly.SetEnabled then panel.planFly:SetEnabled(ns.autoFlyOn()) end
    end
    if panel.questTips and ns.questTipsOn then panel.questTips:SetChecked(ns.questTipsOn()) end
    if panel.stepNumber and ns.stepNumberOn then panel.stepNumber:SetChecked(ns.stepNumberOn()) end
    if panel.travelNote and ns.codexTravelOn then
        panel.travelNote:SetText(ns.codexTravelOn()
            and "|cffff7f00Leveling Codex's own \"Auto-fly and bind\" is on: Codex does these its own way (only Alt stops it). Turn it off to use these.|r"
            or "Keep Leveling Codex's own \"Auto-fly and bind\" off for these.")
    end
    if panel.stepText and ns.stepTextOn then panel.stepText:SetChecked(ns.stepTextOn()) end
    for _, row in ipairs(panel.colourRows or {}) do
        local r, g, b, own = row.get()
        row.swatch:SetColorTexture(r, g, b, 1)
        if not row.box:HasFocus() then row.box:SetText(ns.hexColour(r, g, b)) end
        row.reset:SetActive(not own)
    end
    if panel.stepPreview and ns.hexColour then
        local item, mob = ns.hexColour(ns.itemColour()), ns.hexColour(ns.mobColour())
        local npc = ns.hexColour(ns.npcColour())
        panel.stepPreview:SetText("Talk to |cff" .. npc .. "Torwa Pathfinder|r. Open |cff" .. item .. "[Torwa's Pouch]|r, then use the |cff" .. item
            .. "[Preserved Threshadon Meat]|r. Kill |cff" .. mob .. "Lar'korwi|r as he spawns.")
    end
    for k, b in pairs(panel.holdButtons) do b:SetActive(k == ns.holdKey()) end
    for _, b in ipairs(panel.dungeonBoxes) do b:SetChecked(ns.dungeonOn(b.tag)) end
    panel.dungeonNote:SetText(route == "dung" and "Ticked dungeons are part of the Dungeon Leveling route: their quests and the run itself."
        or "These only change the Dungeon Leveling route. You're on " .. ns.ROUTES[route] .. ".")
    local reload = ns.needsReload()
    panel.save.label:SetText(reload and "Reload" or "Save")
    panel.save:SetActive(reload)
    panel.status:SetText(reload and "Reload to apply your changes - Codex reads the guides when the game loads." or "")
    local codex = ns.codexVersion()
    panel.aboutVersion:SetText("TrepGuides " .. ns.version())
    panel.aboutCodex:SetText("Leveling Codex " .. (codex or "not found") .. "  -  guide pack API "
        .. (LevelingCodexAPI and ("v" .. tostring(LevelingCodexAPI.GUIDE_PACK_API_VERSION)) or "not found"))
    local lines = { tostring(ns.status or "Guides not registered yet."),
        "Route: " .. ns.ROUTES[route] .. (reload and " (reload to apply)" or "")
            .. "   -   Next guide automatically: " .. (ns.autoNextOn() and "on" or "off") }
    for _, m in ipairs(ns.problems or {}) do lines[#lines + 1] = "|cffff7f00" .. m .. "|r" end
    panel.aboutStatus:SetText(table.concat(lines, "\n"))
    panel.bagOn:SetChecked(ns.bagAdviceOn and ns.bagAdviceOn())
    panel.bagOwned:SetChecked(ns.bagOwnedOnly and ns.bagOwnedOnly())
    panel.bagDE:SetChecked(ns.deWithoutSkill and ns.deWithoutSkill())
    for k, b in pairs(panel.sourceButtons) do b:SetActive(ns.priceSourcePref and k == ns.priceSourcePref()) end
    local src = ns.priceSourceName and ns.priceSourceName()
    panel.bagSource:SetText("Your own scans and searches at each house come first" .. (src and (", then " .. src) or "")
        .. ". " .. (ns.auctionAddonLoaded and ns.auctionAddonLoaded() and "" or "No auction addon is needed: TrepGuides can scan by itself."))
    if panel.scanTab then panel.scanTab:SetChecked(ns.scanTabOn()) end
    if panel.autoScan then panel.autoScan:SetChecked(ns.autoScanOn()) end
    for name, b in pairs(panel.tabs) do b:SetActive(name == activeTab) end
    for name, page in pairs(panel.pages) do page:SetShown(name == activeTab) end
end

local function repaint()
    local version = core and core.themeVersion or 0
    local eui = euiOn()
    if painted == tostring(version) .. tostring(eui) then return end
    painted = tostring(version) .. tostring(eui)
    for _, p in ipairs(paint) do
        if p[3] == "tex" then p[1]:SetColorTexture(C(p[2])) else p[1]:SetTextColor(C(p[2])) end
    end
    -- Ellesmere UI: its window shell behind the panel (our own fill and border step aside)
    local E = skin()
    local shell = E and E.backing and E.backing(panel, "Shell")   -- shows with the skin on, hides with it off
    panel.fill:SetShown(not shell)
    for _, e in ipairs(panel.edges) do e:SetShown(not shell) end
    -- the title bar laid out like the other TrepGaming addons' (TrepArmory): a compact one on
    -- Ellesmere UI's look, a larger title on the Blizzard/Codex look
    local t, c = panel.title, panel.close
    t:ClearAllPoints(); c:ClearAllPoints()
    if eui then
        t:SetFontObject("GameFontNormal")
        t:SetPoint("LEFT", panel, "TOPLEFT", 12, -12.5)
        c:SetSize(22, 22); c:SetPoint("TOPRIGHT", -2, -2)
    else
        t:SetFontObject("GameFontNormalLarge")
        t:SetPoint("LEFT", panel, "TOPLEFT", 14, -22)
        c:SetSize(32, 32); c:SetPoint("TOPRIGHT", -4, -4)
    end
    t.codexFontFor = nil; panel.version.codexFontFor = nil   -- let the skin's font pass redo them
    if E and E.fonts then pcall(E.fonts, panel) end
    if eui and E and E.call and panel.close.euiDone == nil then
        panel.close.euiDone = E.call("CloseButton", panel.close)
    end
    -- the skin may size its close button: same size and place as TrepArmory's
    if eui then c:SetSize(22, 22) else c:SetSize(32, 32); t:SetFontObject("GameFontNormalLarge") end
    -- (a font object brings its own colour: the theme's goes on last)
    t:SetTextColor(C("gold")); panel.version:SetTextColor(C("dim"))
    refresh()
end

local function build()
    local f = CreateFrame("Frame", "TrepGuidesSettingsPanel", UIParent)
    panel = f
    f:SetSize(W, H)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    tinsert(UISpecialFrames, "TrepGuidesSettingsPanel")   -- Escape closes it

    f.fill = tex(f, "BACKGROUND", "bg"); f.fill:SetAllPoints()
    f.edges = border(f, "edge")

    -- title and version; placed in repaint(), which knows whether Ellesmere UI's look is on
    f.title = text(f, "GameFontNormalLarge", "gold")
    f.title:SetJustifyH("LEFT")
    f.title:SetText("TrepGuides")
    f.version = text(f, "GameFontDisableSmall", "dim")
    f.version:SetPoint("LEFT", f.title, "RIGHT", 8, -1)
    f.version:SetText("v" .. ns.version())

    f.close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    f.close:SetPoint("TOPRIGHT", -4, -4)

    -- tabs
    f.tabs, f.pages = {}, {}
    local x = 18
    for _, name in ipairs({ "General", "Dungeons", "Bags", "Step text", "About" }) do
        local b = button(f, name, 80, function() activeTab = name; refresh() end)
        b:SetPoint("TOPLEFT", x, -46)
        f.tabs[name] = b
        x = x + 85
        local page = CreateFrame("Frame", nil, f)
        page:SetPoint("TOPLEFT", 18, -82)
        page:SetPoint("BOTTOMRIGHT", -18, 56)
        f.pages[name] = page
    end
    local rule = tex(f, "ARTWORK", "edgeSoft")
    rule:SetPoint("TOPLEFT", 18, -74); rule:SetPoint("TOPRIGHT", -18, -74); rule:SetHeight(1)

    -- General
    local g = f.pages.General
    heading(g, "LEVELING ROUTE", 0, 0)
    f.routeButtons = {}
    local y = -24
    local routes = {
        { "dung", "Dungeon Leveling", "Questing routes that include dungeons and their quests (DungLeveling)." },
        { "speed", "Speed Leveling", "The fastest questing routes, without dungeons (SpeedRun)." },
    }
    if ns.isMage() then
        routes[#routes + 1] = { "aoe", "Mage AoE", "AoE grinding routes for Mages (MageAoE)." }
    end
    for _, r in ipairs(routes) do
        local b = option(g, r[2], r[3], true, function()
            ns.setRouteMode(r[1]); refresh()
        end)
        b:SetPoint("TOPLEFT", 4, y)
        f.routeButtons[r[1]] = b
        y = y - 42
    end
    local note = text(g, "GameFontHighlightSmall", "dim")
    note:SetPoint("TOPLEFT", 4, y + 4); note:SetWidth(W - 50); note:SetJustifyH("LEFT")
    note:SetText("The routes you don't pick are hidden from Codex's guide list. Dungeon Quests and Riverglades always show.")
    y = y - 40
    heading(g, "GUIDES", 0, y)
    f.auto = option(g, "Start the next guide automatically", "When you finish a guide, the next one on your route starts by itself (reload to apply).",
        false, function() ns.setAutoNext(not ns.autoNextOn()); refresh() end)
    f.auto:SetPoint("TOPLEFT", 4, y - 24)
    f.steps = option(g, "Pass steps the game shows are done", "Item, training, level, flight and hearthstone steps move on by themselves.",
        false, function() ns.setAutoSteps(not ns.autoStepsOn()); refresh() end)
    f.steps:SetPoint("TOPLEFT", 4, y - 66)
    f.autoBind = option(g, "Set your hearthstone at the guide's inn", "On a Set Hearthstone step, picks the bind option at that innkeeper. Accept the game's popup yourself.",
        false, function() ns.setAutoBind(not ns.autoBindOn()); refresh() end)
    f.autoBind:SetPoint("TOPLEFT", 4, y - 108)
    f.autoFly = option(g, "Take the guide's flights", "On a Fly step: waits 3 seconds on the flight map, then flies. Hold your key below or close the map to stop it.",
        false, function() ns.setAutoFly(not ns.autoFlyOn()); refresh() end)
    f.autoFly:SetPoint("TOPLEFT", 4, y - 150)
    f.planFly = option(g, "Also the flight Leveling Codex marks", "On other steps, the flight lit up on the map for your next step, with the same 3-second wait.",
        false, function() ns.setPlanFly(not ns.planFlyOn()); refresh() end)
    f.planFly:SetPoint("TOPLEFT", 4, y - 192)
    f.travelNote = text(g, "GameFontHighlightSmall", "dim")
    f.travelNote:SetPoint("TOPLEFT", 4, y - 232); f.travelNote:SetWidth(W - 50); f.travelNote:SetJustifyH("LEFT")
    local hold = text(g, "GameFontHighlight", "light")
    hold:SetPoint("TOPLEFT", 4, y - 264)
    hold:SetText("Hold to stop auto quests and flights:")
    f.holdButtons = {}
    local hx = 0
    for _, k in ipairs(ns.HOLD_KEYS) do
        local b = button(g, k, 56, function() ns.setHoldKey(k); refresh() end)
        b:SetPoint("LEFT", hold, "RIGHT", 10 + hx, 0)
        hx = hx + 60
        f.holdButtons[k] = b
    end
    local holdNote = text(g, "GameFontHighlightSmall", "dim")
    holdNote:SetPoint("TOPLEFT", 4, y - 286); holdNote:SetWidth(W - 50); holdNote:SetJustifyH("LEFT")
    holdNote:SetText("Alt always holds them back too.")

    -- Dungeons
    local d = f.pages.Dungeons
    heading(d, "DUNGEONS IN DUNGEON LEVELING", 0, 0)
    f.dungeonNote = text(d, "GameFontHighlightSmall", "dim")
    f.dungeonNote:SetPoint("TOPLEFT", 4, -20); f.dungeonNote:SetWidth(W - 50); f.dungeonNote:SetJustifyH("LEFT")
    f.dungeonBoxes = {}
    local faction = UnitFactionGroup("player")
    local list = (ns.dungeonList and ns.dungeonList[faction]) or {}
    local half = math.ceil(#list / 2)
    for i, dg in ipairs(list) do
        local col, row = (i <= half) and 0 or 1, (i <= half) and (i - 1) or (i - half - 1)
        local b = option(d, dg.name, nil, false, function(self)
            ns.setDungeon(dg.tag, not ns.dungeonOn(dg.tag)); refresh()
        end)
        b:SetWidth((W - 60) / 2)
        b:SetPoint("TOPLEFT", 4 + col * ((W - 40) / 2), -48 - row * 26)
        b.tag = dg.tag
        f.dungeonBoxes[#f.dungeonBoxes + 1] = b
    end
    if #list == 0 then
        local none = text(d, "GameFontHighlightSmall", "dim")
        none:SetPoint("TOPLEFT", 4, -48); none:SetText("No dungeon choices for this faction's routes.")
    end
    local all = button(d, "All", 70, function() for _, x in ipairs(list) do ns.setDungeon(x.tag, true) end refresh() end)
    all:SetPoint("BOTTOMLEFT", 4, 4)
    local none = button(d, "None", 70, function() for _, x in ipairs(list) do ns.setDungeon(x.tag, false) end refresh() end)
    none:SetPoint("LEFT", all, "RIGHT", 6, 0)

    -- Bags
    local bg = f.pages.Bags
    heading(bg, "ITEM TOOLTIPS", 0, 0)
    f.bagOn = option(bg, "Show what to do with an item", "Keep or bank it for a quest on your route, or the best payout: vendor, auction house or disenchant.",
        false, function() ns.setBagAdvice(not ns.bagAdviceOn()); refresh() end)
    f.bagOn:SetPoint("TOPLEFT", 4, -24)
    f.bagOwned = option(bg, "Only for items you carry or have in the bank", "Off: also on loot, vendor and link tooltips.",
        false, function() ns.setBagOwnedOnly(not ns.bagOwnedOnly()); refresh() end)
    f.bagOwned:SetPoint("TOPLEFT", 4, -66)
    heading(bg, "AUCTION HOUSE", 0, -112)
    local srcl = text(bg, "GameFontHighlight", "light")
    srcl:SetPoint("TOPLEFT", 4, -136); srcl:SetText("Fill in with:")
    f.sourceButtons = {}
    local hx2 = 0
    for _, p in ipairs({ { "auto", "Auto" }, { "goldwright", "Goldwright" }, { "auctionator", "Auctionator" }, { "tsm", "TSM" } }) do
        local b = button(bg, p[2], p[1] == "tsm" and 50 or 80, function() ns.setPriceSourcePref(p[1]); refresh() end)
        b:SetPoint("LEFT", srcl, "RIGHT", 8 + hx2, 0)
        hx2 = hx2 + (p[1] == "tsm" and 54 or 84)
        f.sourceButtons[p[1]] = b
    end
    f.bagSource = text(bg, "GameFontHighlightSmall", "dim")
    f.bagSource:SetPoint("TOPLEFT", 4, -160); f.bagSource:SetWidth(W - 50); f.bagSource:SetJustifyH("LEFT")
    f.scanTab = option(bg, "Show the TrepGuides Scan tab on the auction window", "Its Scan button scans the house you're at.",
        false, function() ns.setScanTab(not ns.scanTabOn()); refresh() end)
    f.scanTab:SetPoint("TOPLEFT", 4, -188)
    f.autoScan = option(bg, "Scan by itself when no auction addon is loaded", "When the auction house opens, at most once per 15 minutes.",
        false, function() ns.setAutoScan(not ns.autoScanOn()); refresh() end)
    f.autoScan:SetPoint("TOPLEFT", 4, -226)
    f.bagDE = option(bg, "Suggest disenchanting even without Enchanting", "For Bind on Equip items an alt or a friend can disenchant for you.",
        false, function() ns.setDeWithoutSkill(not ns.deWithoutSkill()); refresh() end)
    f.bagDE:SetPoint("TOPLEFT", 4, -264)
    local bnote = text(bg, "GameFontHighlightSmall", "dim")
    bnote:SetPoint("TOPLEFT", 4, -302); bnote:SetWidth(W - 50); bnote:SetJustifyH("LEFT")
    bnote:SetText("Prices are kept per house: scan at your faction's house and at Blackwater to compare them (after the 5% and 15% cuts).")
    heading(bg, "QUEST TOOLTIPS", 0, -340)
    f.questTips = option(bg, "Show where your route turns a quest in", "On quest tooltips: the guide and step of your route that hands it in, or that it isn't on your route.",
        false, function() ns.setQuestTips(not ns.questTipsOn()); refresh() end)
    f.questTips:SetPoint("TOPLEFT", 4, -364)

    -- Step text
    local st = f.pages["Step text"]
    heading(st, "LEVELING CODEX STEP WINDOW", 0, 0)
    f.stepText = option(st, "Colour the text of TrepGuides steps",
        "Quest names in their difficulty colour; quest items, creatures and NPCs highlighted; Along the way quests in their own section with progress bars.",
        false, function() ns.setStepText(not ns.stepTextOn()); refresh(); ns.redrawSteps() end)
    f.stepText:SetPoint("TOPLEFT", 4, -24)
    f.colourRows = {}
    local function colourRow(y, label, get, set, defaultLabel)
        heading(st, label, 0, y)
        local row = CreateFrame("Frame", nil, st)
        row:SetSize(W - 40, 24); row:SetPoint("TOPLEFT", 4, y - 22)
        row.swatch = row:CreateTexture(nil, "ARTWORK")
        row.swatch:SetSize(22, 22); row.swatch:SetPoint("LEFT", 0, 0)
        local edge = CreateFrame("Frame", nil, row)
        edge:SetAllPoints(row.swatch); border(edge, "edge")
        -- quick picks
        for i, c in ipairs(ns.SWATCHES) do
            local b = CreateFrame("Button", nil, row)
            b:SetSize(14, 14); b:SetPoint("LEFT", 28 + (i - 1) * 17, 0)
            local t = b:CreateTexture(nil, "ARTWORK"); t:SetAllPoints(); t:SetColorTexture(c[1], c[2], c[3], 1)
            border(b, "edgeSoft")
            local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 1, 1, 0.25)
            b:SetScript("OnClick", function() set(c[1], c[2], c[3]); refresh() end)
        end
        -- the game's colour wheel with its darkness slider
        local wheel = button(row, "Wheel...", 60, function()
            local r, g, b, own = get()
            ns.openColourWheel(r, g, b, function(nr, ng, nb) set(nr, ng, nb); refresh() end,
                function() if own then set(r, g, b) else set(nil) end; refresh() end)
        end)
        wheel:SetHeight(22); wheel:SetPoint("LEFT", 28 + #ns.SWATCHES * 17 + 4, 0)
        -- your own: six hex digits (66bfff)
        local box = CreateFrame("EditBox", nil, row)
        box:SetSize(62, 22); box:SetPoint("LEFT", wheel, "RIGHT", 4, 0)
        box:SetAutoFocus(false); box:SetFontObject("GameFontHighlightSmall"); box:SetTextInsets(6, 6, 0, 0)
        box:SetMaxLetters(7)
        tex(box, "BACKGROUND", "btnOff"):SetAllPoints()
        border(box, "edgeSoft")
        local function apply(self)
            local h = (self:GetText() or ""):gsub("^#", ""):lower()
            if h:match("^%x%x%x%x%x%x$") then
                set(tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255)
            end
            self:ClearFocus(); refresh()
        end
        box:SetScript("OnEnterPressed", apply)
        box:SetScript("OnEscapePressed", function(self) self:ClearFocus(); refresh() end)
        row.box = box
        local reset = button(row, defaultLabel, 76, function() set(nil); refresh() end)
        reset:SetHeight(22); reset:SetPoint("LEFT", box, "RIGHT", 4, 0)
        row.reset = reset
        row.get = get
        f.colourRows[#f.colourRows + 1] = row
        return row
    end
    colourRow(-80, "QUEST ITEMS", function() return ns.itemColour() end, function(...) ns.setItemColour(...) end, "Default")
    colourRow(-130, "CREATURES", function() return ns.mobColour() end, function(...) ns.setMobColour(...) end, "Theme")
    colourRow(-180, "NPCS TO TALK TO", function() return ns.npcColour() end, function(...) ns.setNpcColour(...) end, "Default")
    local hint = text(st, "GameFontHighlightSmall", "dim")
    hint:SetPoint("TOPLEFT", 4, -232); hint:SetWidth(W - 50); hint:SetJustifyH("LEFT")
    hint:SetText("Click a colour, open the colour wheel, or type six hex digits (like 66bfff) and press Enter. "
        .. "Theme uses the colour of Leveling Codex's Next step button in the theme you pick there.")
    heading(st, "EXAMPLE", 0, -270)
    f.stepPreview = text(st, "GameFontHighlightSmall", "light")
    f.stepPreview:SetPoint("TOPLEFT", 4, -290); f.stepPreview:SetWidth(W - 50); f.stepPreview:SetJustifyH("LEFT")
    f.stepNumber = option(st, "Show which step you're on", "\"Step 38 of 115\" above each TrepGuides step, counted the way Codex's step bar counts.",
        false, function() ns.setStepNumber(not ns.stepNumberOn()); refresh(); ns.redrawSteps() end)
    f.stepNumber:SetPoint("TOPLEFT", 4, -352)

    -- About
    local a = f.pages.About
    heading(a, "VERSION", 0, 0)
    f.aboutVersion = text(a, "GameFontNormalLarge", "gold")
    f.aboutVersion:SetPoint("TOPLEFT", 4, -22)
    f.aboutCodex = text(a, "GameFontHighlightSmall", "dim")
    f.aboutCodex:SetPoint("TOPLEFT", 4, -46); f.aboutCodex:SetWidth(W - 50); f.aboutCodex:SetJustifyH("LEFT")
    heading(a, "THIS CHARACTER", 0, -78)
    f.aboutStatus = text(a, "GameFontHighlightSmall", "light")
    f.aboutStatus:SetPoint("TOPLEFT", 4, -98); f.aboutStatus:SetWidth(W - 50); f.aboutStatus:SetJustifyH("LEFT")
    f.aboutStatus:SetSpacing(3)
    heading(a, "UPDATES AND HELP", 0, -168)
    local web = text(a, "GameFontHighlightSmall", "dim")
    web:SetPoint("TOPLEFT", 4, -188); web:SetWidth(W - 50); web:SetJustifyH("LEFT")
    web:SetText("New versions, the change list and questions: click the link, then press Ctrl+C to copy it.")
    local box = CreateFrame("EditBox", nil, a)
    box:SetSize(W - 50, 22); box:SetPoint("TOPLEFT", 4, -208)
    box:SetAutoFocus(false); box:SetFontObject("GameFontHighlightSmall"); box:SetTextInsets(6, 6, 0, 0)
    tex(box, "BACKGROUND", "btnOff"):SetAllPoints()
    border(box, "edgeSoft")
    local function fill(self) self:SetText(ns.WEBSITE); self:HighlightText() end
    box:SetScript("OnEditFocusGained", fill)
    box:SetScript("OnTextChanged", function(self, user) if user then fill(self) end end)
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    box:SetText(ns.WEBSITE); box:SetCursorPosition(0)
    f.aboutLink = box
    local credit = text(a, "GameFontHighlightSmall", "dim")
    credit:SetPoint("TOPLEFT", 4, -242); credit:SetWidth(W - 50); credit:SetJustifyH("LEFT")
    credit:SetText("Free to use and share under CC BY-NC-SA 4.0. Credits are in the NOTICE file. "
        .. "Not affiliated with Leveling Codex. Commands: /tgc, /tgc dungeons, /tgc bags, /tgc scan, /tgc status, /tgc debug.")

    -- footer: status and Save / Reload
    f.status = text(f, "GameFontHighlightSmall", "gold")
    f.status:SetPoint("BOTTOMLEFT", 18, 22); f.status:SetWidth(W - 170); f.status:SetJustifyH("LEFT")
    f.save = button(f, "Save", 120, function()
        if ns.needsReload() then ReloadUI() else f:Hide() end
    end)
    f.save:SetPoint("BOTTOMRIGHT", -18, 16)

    f:SetScript("OnShow", repaint)
    f:Hide()
end

-- Settings are saved as you click; Save just closes, Reload applies route/dungeon changes.
function ns.openSettings(tab)
    if not panel then build() end
    activeTab = tab or activeTab or "General"
    panel:Show()
    repaint()
    refresh()
end
