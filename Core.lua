-- TrepGuides for Leveling Codex.
-- Guide files append compact guide tables to ns.G; Register.lua filters them for this character
-- and your chosen route and hands them to LevelingCodexAPI.RegisterGuidePack (Guide Pack API 2), each
-- with its next guide; Leveling Codex runs them, chains them and automates their quests and travel.
-- QuestHelp.lua and AutoSteps.lua add what Codex doesn't do; Settings.lua is the /tgc panel.
local addonName, ns = ...
ns.G = {}
ns.status = "guide files did not finish loading"
ns.problems = {}
ns.nextOf = {}      -- Codex section id -> next section id (as registered)
ns.titles = {}      -- section id -> guide title
ns.modeOf = {}      -- section id -> "dung" / "speed" / "aoe"
ns.levelsOf = {}    -- section id -> { min, max } level range
ns.advOf = {}       -- section id -> true for the ADV Mage AoE route
ns.loaded = {}      -- route, auto-next and dungeon picks as registered this session (Register.lua)

ns.ROUTES = { dung = "Dungeon Leveling", speed = "Speed Leveling", aoe = "Mage AoE" }
ns.ROUTE_ORDER = { "dung", "speed", "aoe" }

function ns.say(msg) print("|cff00ccffTrepGuides:|r " .. msg) end

function ns.db()
    LevelingCodexTGDB = LevelingCodexTGDB or {}
    return LevelingCodexTGDB
end

function ns.charDB()
    LevelingCodexTGCharDB = LevelingCodexTGCharDB or {}
    LevelingCodexTGCharDB.dungeons = LevelingCodexTGCharDB.dungeons or {}
    return LevelingCodexTGCharDB
end

function ns.isMage()
    local _, class = UnitClass("player")
    return class == "MAGE"
end

function ns.autoNextOn() return ns.db().autoNext ~= false end

-- The key that holds back Codex's auto-accept and auto turn-in in TrepGuides guides, and TrepGuides'
-- own auto-fly and auto-bind (AutoTravel.lua). Default Shift; Alt always does (Codex's own key).
ns.HOLD_KEYS = { "Shift", "Ctrl", "Alt" }
function ns.holdKey()
    local k = ns.db().holdKey
    return (k == "Ctrl" or k == "Alt") and k or "Shift"
end
function ns.setHoldKey(k) ns.db().holdKey = (k == "Ctrl" or k == "Alt") and k or nil end
function ns.holdKeyDown()
    local fn = ({ Shift = IsShiftKeyDown, Ctrl = IsControlKeyDown, Alt = IsAltKeyDown })[ns.holdKey()]
    local ok, down = pcall(fn or function() end)
    return ok and down and true or false
end
function ns.setAutoNext(on) ns.db().autoNext = on and true or false end

-- The leveling route this character follows. Default: Dungeon Leveling.
function ns.routeMode()
    local m = ns.charDB().route
    if m == "aoe" and not ns.isMage() then m = nil end
    if m ~= "dung" and m ~= "speed" and m ~= "aoe" then m = "dung" end
    return m
end

function ns.setRouteMode(mode)
    if not ns.ROUTES[mode] or (mode == "aoe" and not ns.isMage()) then return false end
    ns.charDB().route = mode
    return true
end

function ns.dungeonOn(tag) return ns.charDB().dungeons[tag] ~= false end

function ns.setDungeon(tag, on)
    local faction = UnitFactionGroup("player")
    for _, d in ipairs((ns.dungeonList and ns.dungeonList[faction]) or {}) do
        if d.tag == tag then
            ns.charDB().dungeons[tag] = on and true or false
            return d
        end
    end
end

-- Route, dungeon and auto-next choices only take effect when Codex reads the guides, i.e. after a reload.
function ns.needsReload()
    if not ns.loaded.route then return false end
    if ns.routeMode() ~= ns.loaded.route then return true end
    if ns.loaded.autoNext ~= nil and ns.autoNextOn() ~= ns.loaded.autoNext then return true end
    local faction = UnitFactionGroup("player")
    for _, d in ipairs((ns.dungeonList and ns.dungeonList[faction]) or {}) do
        if ns.dungeonOn(d.tag) ~= (ns.loaded.dungeons[d.tag] ~= false) then return true end
    end
    return false
end

local function loaded(name)
    if C_AddOns and C_AddOns.IsAddOnLoaded then return C_AddOns.IsAddOnLoaded(name) end
    return IsAddOnLoaded and IsAddOnLoaded(name)
end

-- Versions from the .toc files (C_AddOns on newer clients, the old global otherwise).
local function addonMeta(name, field)
    local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    if not get then return nil end
    local ok, v = pcall(get, name, field)
    return ok and v or nil
end
function ns.version() return addonMeta(addonName, "Version") or "?" end
function ns.codexVersion() return addonMeta("LevelingCodex", "Version") end
ns.WEBSITE = "https://github.com/TrepGaming/TrepGuides-LevelingCodex"

local function printStatus()
    local codex = ns.codexVersion()
    ns.say("TrepGuides for Leveling Codex v" .. ns.version() .. (codex and (" | Leveling Codex v" .. codex) or ""))
    ns.say(ns.status)
    ns.say("Route: " .. ns.ROUTES[ns.routeMode()] .. (ns.needsReload() and " (reload to apply)" or "")
        .. " | Auto next guide: " .. (ns.autoNextOn() and "on" or "off") .. (ns.needsReload() and " (reload to apply)" or ""))
    if ns.autoQuestLine then ns.say(ns.autoQuestLine()) end
    if ns.autoStepsOn then ns.say("Pass steps the game shows are done (items, spells, level, flights...): " .. (ns.autoStepsOn() and "on" or "off") .. " (/tgc steps)") end
    local api = LevelingCodexAPI
    local v = api and tonumber(api.GUIDE_PACK_API_VERSION) or 0
    ns.say("Leveling Codex guide pack API: " .. (api and ("v" .. tostring(api.GUIDE_PACK_API_VERSION) .. (v < 2 and " - too old, update Leveling Codex to 0.37.0+" or "")) or "NOT found - update Leveling Codex to 0.37.0+"))
    ns.say("Leveling Codex: Quest Guide loaded: " .. (loaded("LevelingCodex_QuestGuide") and "yes" or "NO - enable it in the AddOns list (it shows the Packs guide list)"))
    for _, m in ipairs(ns.problems) do ns.say("|cffff7f00" .. m .. "|r") end
end

SLASH_TREPGUIDESCODEX1 = "/tgc"
SlashCmdList.TREPGUIDESCODEX = function(msg)
    msg = (msg or ""):lower():match("^%s*(.-)%s*$")
    if msg == "" then
        if ns.openSettings then ns.openSettings("General") end
    elseif msg == "dungeons" then
        if ns.openSettings then ns.openSettings("Dungeons") end
    elseif msg == "bags" then
        if ns.openSettings then ns.openSettings("Bags") end
    elseif msg == "text" then
        if ns.openSettings then ns.openSettings("Step text") end
    elseif msg == "scan" then
        if ns.scanCommand then ns.scanCommand() end
    elseif msg == "item" or msg:match("^item%s") then
        for _, line in ipairs(ns.explainItem and ns.explainItem(msg:match("^item%s+(%d+)")) or { "Bag advice isn't loaded." }) do ns.say(line) end
    elseif msg == "debug" then
        for _, line in ipairs(ns.guideLines()) do ns.say(line) end
        if not ns.stepTrace or #ns.stepTrace == 0 then ns.say("No steps passed by themselves yet.") end
        for _, line in ipairs(ns.stepTrace or {}) do ns.say(line) end
        if ns.lastBagError then ns.say("Last bag advice error: " .. ns.lastBagError) end
        if ns.questTipsOn then
            local n = 0 for _ in pairs(ns.questStops or {}) do n = n + 1 end
            ns.say("Quest tooltips: " .. (ns.questTipsOn() and "on" or "off") .. ", " .. n .. " quests indexed, shown on "
                .. (ns.questTipHooks or "nothing (no quest tooltip found to hook)"))
            if ns.questTipError then ns.say("Last quest tooltip error: " .. ns.questTipError) end
        end
        ns.say("Step window colours: " .. (ns.stepTextOn and ns.stepTextOn() and "on" or "off")
            .. (ns.stepTextHooked and "" or " (not hooked: this Leveling Codex has no step window to change)"))
        if ns.stepTextError then ns.say("Last step window error: " .. ns.stepTextError) end
    elseif msg == "status" or msg == "about" or msg == "version" then
        printStatus()
        if ns.openSettings then ns.openSettings("About") end
    elseif msg == "auto" or msg == "auto on" or msg == "auto off" then
        if msg == "auto" then ns.setAutoNext(not ns.autoNextOn()) else ns.setAutoNext(msg == "auto on") end
        ns.say("Start the next guide automatically: " .. (ns.autoNextOn() and "ON" or "OFF")
            .. (ns.needsReload() and ". Type /reload to apply." or ""))
    elseif (msg == "steps" or msg == "steps on" or msg == "steps off") and ns.setAutoSteps then
        if msg == "steps" then ns.setAutoSteps(not ns.autoStepsOn()) else ns.setAutoSteps(msg == "steps on") end
        ns.say("Pass steps the game shows are done: " .. (ns.autoStepsOn() and "ON" or "OFF"))
    elseif msg:match("^route") then
        local r = msg:match("^route%s+(%S+)$")
        local mode = (r == "dungeon" or r == "dung") and "dung" or (r == "speed" or r == "speedrun") and "speed"
            or (r == "aoe" or r == "mage") and "aoe" or nil
        if mode and ns.setRouteMode(mode) then
            ns.say("Route: " .. ns.ROUTES[mode] .. "." .. (ns.needsReload() and " Type /reload to apply." or ""))
        else
            ns.say("Use /tgc route dungeon, /tgc route speed" .. (ns.isMage() and " or /tgc route aoe" or "") .. ".")
        end
    elseif msg == "dungeons list" then
        local faction = UnitFactionGroup("player")
        ns.say("Dungeons in Dungeon Leveling (/tgc dungeon <TAG> on|off):")
        for _, d in ipairs((ns.dungeonList and ns.dungeonList[faction]) or {}) do
            print(string.format("   %s %s (%s)", ns.dungeonOn(d.tag) and "|cff40ff40[on]|r " or "|cffff5050[off]|r", d.name, d.tag))
        end
    elseif msg:match("^dungeon%s") then
        local tag, state = msg:match("^dungeon%s+(%S+)%s+(%S+)$")
        local d = tag and (state == "on" or state == "off") and ns.setDungeon(tag:upper(), state == "on")
        if d then ns.say(d.name .. " " .. state:upper() .. "." .. (ns.needsReload() and " Type /reload to apply." or ""))
        else ns.say("Use /tgc dungeon <TAG> on|off. /tgc dungeons list shows the tags.") end
    else
        ns.say("/tgc (settings), /tgc dungeons, /tgc bags, /tgc text (step text colours), /tgc scan (at the auction house), /tgc status (version and about), /tgc route dungeon|speed" .. (ns.isMage() and "|aoe" or "")
            .. ", /tgc auto, /tgc steps, /tgc dungeon <TAG> on|off")
    end
end

-- /tgc debug: the guide you follow now and the guide Codex starts after it.
function ns.guideLines()
    local api = LevelingCodexAPI
    local ok, id = pcall(api and api.GetCurrentGuide or function() end)
    if not (ok and id and ns.titles[id]) then return { "Not in a TrepGuides guide right now." } end
    local nxt = ns.nextOf[id]
    local lines = { "Guide: " .. ns.titles[id], "Next guide: " .. (nxt and (ns.titles[nxt] or nxt)
        or (ns.loaded.autoNext == false and "none (Start the next guide automatically is off)" or "none")) }
    if ns.crossPackLinks then lines[#lines + 1] = "Links between TrepGuides lists added: " .. ns.crossPackLinks end
    lines[#lines + 1] = "Hold key: " .. ns.holdKey() .. (ns.holdHooked and "" or " (not hooked: this Leveling Codex has no hold-back hook)")
    return lines
end

-- The level 60 prep guides the route goes on into after its last leveling guide, in order.
ns.PREP_ORDER = { "Blackrock Depths Key", "Dire Maul Key", "Upper Blackrock Spire Key", "Scholomance Key",
                  "Onyxia Attunement", "Tier 0.5 Set Part 1: Bracers" }
