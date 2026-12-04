local addonName, ns = ...
local MAX_STEPS, MAX_GUIDES = 250, 50

local function problem(msg)
    ns.problems[#ns.problems + 1] = msg
    ns.say("|cffff7f00" .. msg .. "|r")
end

local api = LevelingCodexAPI
if not api or (api.GUIDE_PACK_API_VERSION or 0) < 1 then
    ns.status = "NOT registered: Leveling Codex guide pack API not found."
    problem("Leveling Codex guide pack API not found (needs Leveling Codex 0.35.0+ with Core enabled).")
    return
end

local function register()
    -- Class/race/gender steps are resolved once for this character, like the original guides do.
    local _, playerClass = UnitClass("player")
    local _, playerRace = UnitRace("player")
    local playerFaction = UnitFactionGroup("player")
    local playerGender = UnitSex("player")
    local hardcore = false
    if C_GameRules and C_GameRules.IsHardcoreActive then
        local ok, value = pcall(C_GameRules.IsHardcoreActive)
        hardcore = ok and value and true or false
    end
    local route = ns.routeMode()
    local chosen = ns.charDB().dungeons
    ns.loaded.route = route
    ns.loaded.dungeons = {}
    for k, v in pairs(chosen) do ns.loaded.dungeons[k] = v end

    local function has(list, value)
        if type(list) ~= "table" then return list == value end
        for _, v in ipairs(list) do if v == value then return true end end
        return false
    end

    local function applies(w)
        if not w then return true end
        if w.Class and playerClass and not has(w.Class, playerClass) then return false end
        if w.ClassNot and playerClass and has(w.ClassNot, playerClass) then return false end
        if w.Race and playerRace and not has(w.Race, playerRace) then return false end
        if w.Gender and playerGender and w.Gender ~= playerGender then return false end
        if w.Hardcore ~= nil and w.Hardcore ~= hardcore then return false end
        if w.Not and applies(w.Not) then return false end
        if w.AnyOf then
            local any = false
            for _, sub in ipairs(w.AnyOf) do if applies(sub) then any = true break end end
            if not any then return false end
        end
        if w.AllOf then
            for _, sub in ipairs(w.AllOf) do if not applies(sub) then return false end end
        end
        return true
    end

    local function dungeonOn(tag) return chosen[tag] ~= false end
    local function dungeonsAllow(d)
        if not d then return true end
        for _, t in ipairs(d) do
            if t:sub(1, 1) == "!" then
                if dungeonOn(t:sub(2)) then return false end
            elseif not dungeonOn(t) then
                return false
            end
        end
        return true
    end

    local function forMe(g) return (not playerFaction or g.faction == playerFaction) and applies(g.w) end

    -- Mage AoE: where this character's AoE guides start. Below that, the SpeedRun starting-zone
    -- guides stay so the route has no gap (Horde AoE starts at 12).
    local aoeStart
    if route == "aoe" then
        for _, g in ipairs(ns.G) do
            if g.mode == "aoe" and forMe(g) and g.lr then aoeStart = math.min(aoeStart or 99, g.lr[1]) end
        end
        if not aoeStart then route = "speed"; ns.loaded.route = "aoe" end
    end
    local function onRoute(g)
        if not g.mode then return true end          -- All Guides, Dungeon Quests, Riverglades
        if g.mode == route then return true end
        -- Mage AoE: keep the SpeedRun guides that start before this character's AoE guides begin
        if route == "aoe" and g.mode == "speed" and g.lr and aoeStart and g.lr[1] < aoeStart then return true end
        return false
    end

    local function toStep(e)
        local text = e.t
        if e.tl then -- lines for one class only ('[Mage] ...'): keep the shared ones and yours
            local keep = {}
            for _, l in ipairs(e.tl) do
                local mine = not playerClass
                    or ((not l.c or has(l.c, playerClass)) and not (l.cn and has(l.cn, playerClass)))
                if mine then keep[#keep + 1] = l.t end
            end
            if #keep > 0 then text = table.concat(keep, " ") end
        end
        local s = { kind = e.k, text = text }
        if e.q then s.questID, s.title = e.q, e.n
        elseif e.n then s.title = e.n end
        if e.m then s.mapID, s.x, s.y = e.m, e.x, e.y end
        return s
    end

    local function packKey(title)
        return (title:lower():gsub("[^%w]+", "-"):gsub("^%-+", ""):gsub("%-+$", ""))
    end

    local order, byPack, packTitle = {}, {}, {}
    for _, g in ipairs(ns.G) do
        if forMe(g) and onRoute(g) then
            local steps, gates = {}, {}
            for _, e in ipairs(g.steps) do
                if applies(e.w) and dungeonsAllow(e.d) then
                    if ns.noteRouteStep then ns.noteRouteStep(g, e) end   -- BagAdvisor.lua: quests on your route
                    steps[#steps + 1] = toStep(e)
                    gates[#steps] = e.f
                end
            end
            if #steps > 0 then
                local pk = g.pk or g.pack
                local parts = math.ceil(#steps / MAX_STEPS)
                for p = 1, parts do
                    local chunk, chunkGates = {}, {}
                    for i = (p - 1) * MAX_STEPS + 1, math.min(p * MAX_STEPS, #steps) do
                        chunk[#chunk + 1] = steps[i]
                        chunkGates[#chunk] = gates[i]
                    end
                    local guide = {
                        id = parts > 1 and (g.id:sub(1, 58) .. "-p" .. p) or g.id,
                        title = parts > 1 and (g.title .. " (" .. p .. "/" .. parts .. ")") or g.title,
                        mapID = g.mapID, minLevel = g.minLevel, faction = g.faction,
                        summary = g.summary, steps = chunk,
                    }
                    guide._ref, guide._nx, guide._nxm, guide._mode, guide._lr = pk .. "/" .. g.id, g.nx, g.nxm, g.mode, g.lr
                    guide._adv = pk:find("ADV") ~= nil
                    guide._gates = chunkGates
                    if not byPack[pk] then byPack[pk] = {}; order[#order + 1] = pk; packTitle[pk] = g.pack end
                    table.insert(byPack[pk], guide)
                end
            end
        end
    end

    local registered, failed = 0, 0
    local tuneLater = {}
    ns.travelOf = setmetatable({}, { __mode = "k" })
    ns.checkOf = setmetatable({}, { __mode = "k" })   -- AutoSteps.lua: what shows a note is done
    local chains, packOrder = {}, {}
    for _, pk in ipairs(order) do
        local list = byPack[pk]
        table.sort(list, function(a, b) return a.id < b.id end)
        local title = packTitle[pk]
        local chunks = math.ceil(#list / MAX_GUIDES)
        for c = 1, chunks do
            local guides, clean = {}, {}
            for i = (c - 1) * MAX_GUIDES + 1, math.min(c * MAX_GUIDES, #list) do guides[#guides + 1] = list[i] end
            for i, guide in ipairs(guides) do
                local copy = {}
                for k, v in pairs(guide) do if k:sub(1, 1) ~= "_" then copy[k] = v end end
                clean[i] = copy
            end
            -- the pack id comes from the internal key, so Codex keeps your place across renames
            local id = ("tg-" .. packKey(pk)):sub(1, 60) .. "-" .. c
            local ok, reason = api.RegisterGuidePack(id, { apiVersion = 1, title = title, guides = clean })
            if ok then
                registered = registered + #guides
                for _, guide in ipairs(guides) do
                    local sid = "pack:" .. id:lower() .. ":" .. guide.id:lower()
                    ns.titles[sid] = guide.title
                    if guide._mode then ns.modeOf[sid] = guide._mode end
                    if guide._lr then ns.levelsOf[sid] = guide._lr end
                    if guide._adv then ns.advOf[sid] = true end
                    tuneLater[sid] = guide
                    if not chains[guide._ref] then
                        chains[guide._ref] = { nx = guide._nx, nxm = guide._nxm }
                        packOrder[#packOrder + 1] = guide._ref
                    end
                    table.insert(chains[guide._ref], sid)
                end
            else
                failed = failed + 1
                problem(title .. " (" .. c .. ") rejected by Leveling Codex: " .. tostring(reason))
            end
        end
    end

    -- Codex copies a pack guide's steps as they are, without the original's conditions, and lists every
    -- pack guide as going up to level 60. Its own route steps can carry quest and level conditions, so
    -- add them to our registered steps (a step only for those on a quest, or who finished one, or below
    -- a level) and give each guide its real top level. Codex then skips steps you've done or that
    -- don't apply, counts the guide Complete when it is, and shows Outleveled once you're past it.
    -- Leveling Codex internals: if a future version changes them, the guides still load as they are.
    pcall(function()
        local core = LevelingCodexCore
        local list = core and core.guidePacks and core.guidePacks.sections and core.guidePacks.sections(UnitFactionGroup("player"))
        for _, section in ipairs(list or {}) do
            local guide = tuneLater[section.id]
            if guide and type(section.steps) == "table" then
                local lr = guide._lr
                if lr and type(section.levels) == "table" and lr[2] and lr[2] >= (section.levels[1] or 1) then
                    section.levels[2] = lr[2]
                end
                for i, gate in pairs(guide._gates or {}) do
                    local step = section.steps[i]
                    if step then
                        step.ifOnQuest, step.ifDone, step.unlessDone, step.maxLevel = gate.o, gate.d, gate.u, gate.x
                        if gate.fly or gate.fp or gate.bind then   -- for AutoQuest.lua's travel automation
                            ns.travelOf[step] = { fly = gate.fly, fp = gate.fp, bind = gate.bind }
                        end
                        if step.type == "note" and ns.isCheck and ns.isCheck(gate) then ns.checkOf[step] = gate end
                    end
                end
            end
        end
    end)

    -- Next guide for every registered section: the next part of the same guide, then the guide's
    -- own next guide (when it is on your route). After a shared guide, the next guide of your route.
    local function first(list)
        for _, nref in ipairs(list or {}) do
            if chains[nref] then return chains[nref][1] end
        end
    end
    for _, ref in ipairs(packOrder) do
        local parts = chains[ref]
        for p = 1, #parts - 1 do ns.nextOf[parts[p]] = parts[p + 1] end
        local last = parts[#parts]
        local target = first(parts.nx)
        if target then ns.nextOf[last] = target end
        if parts.nxm then
            local speed, dung = first(parts.nxm.speed), first(parts.nxm.dung)
            if speed and speed == dung then ns.nextOf[last] = speed
            elseif speed or dung then ns.nextByMode[last] = { speed = speed, dung = dung } end
        end
    end
    -- At 60 the leveling route goes on into the level 60 prep guides, in this order: the dungeon
    -- keys, then Onyxia, then the Tier 0.5 set (its parts already lead from one to the next).
    -- A prep guide with nothing left for you is skipped by AutoNext.
    local prep, seq = {}, {}
    for _, ref in ipairs(packOrder) do
        local title = ns.titles[chains[ref][1]]
        local name = title and title:match("^60Prep %- (.+)$")
        if name then prep[(name:gsub(" %(%d+/%d+%)$", ""))] = ref end
    end
    for _, name in ipairs(ns.PREP_ORDER) do
        if prep[name] then seq[#seq + 1] = prep[name] end
    end
    for i = 1, #seq - 1 do
        local parts = chains[seq[i]]
        local last = parts[#parts]
        if not ns.nextOf[last] then ns.nextOf[last] = chains[seq[i + 1]][1] end
    end
    if seq[1] then
        for _, ref in ipairs(packOrder) do
            local parts = chains[ref]
            local last = parts[#parts]
            local lr = ns.levelsOf[last]
            if ns.modeOf[last] and lr and lr[2] >= 60 and not ns.nextOf[last] and not ns.nextByMode[last] then
                ns.nextOf[last] = chains[seq[1]][1]
            end
        end
    end

    ns.activeRoute = route
    ns.status = registered .. " guides registered for this " .. tostring(playerFaction) .. " " .. tostring(playerClass)
        .. " (" .. ns.ROUTES[ns.loaded.route] .. ")"
        .. (failed > 0 and (", " .. failed .. " pack(s) rejected") or "") .. ". Open /codex > Quests > Routes > Special."
end

-- Saved variables are readable from ADDON_LOADED on; Codex accepts packs until PLAYER_LOGIN.
local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent", function(self, _, name)
    if name ~= addonName then return end
    self:UnregisterAllEvents()
    ns.charDB()
    local ok, err = pcall(register)
    if not ok then
        ns.status = "NOT registered: error while registering."
        problem("Error while registering guides: " .. tostring(err))
    end
    ns.G = nil
end)
