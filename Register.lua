local addonName, ns = ...
-- Guide Pack API 2 limits (Leveling Codex 0.37.0+): 200 guides per pack, 1,000 steps per guide.
local MAX_STEPS, MAX_GUIDES = 1000, 200

local function problem(msg)
    ns.problems[#ns.problems + 1] = msg
    ns.say("|cffff7f00" .. msg .. "|r")
end

local api = LevelingCodexAPI
if not api or (api.GUIDE_PACK_API_VERSION or 0) < 2 then
    ns.status = "NOT registered: this Leveling Codex is too old (TrepGuides needs Leveling Codex 0.37.0 or newer)."
    problem(api and "Leveling Codex is too old for TrepGuides: update Leveling Codex to 0.37.0 or newer."
        or "Leveling Codex guide pack API not found (needs Leveling Codex 0.37.0+ with Core enabled).")
    return
end

local function packKey(title)
    return (title:lower():gsub("[^%w]+", "-"):gsub("^%-+", ""):gsub("%-+$", ""))
end

-- Leveling Codex 0.37-0.38 refuses a next guide in another pack ("OtherPack:guide-id"): its check keeps
-- only the first part of the name. Ask it once whether it takes one now; until it does, the links between
-- our packs (a route's end -> the level 60 prep guides, Mage AoE hand-offs) are added after registering.
local function crossPackNextWorks()
    local ok, accepted = pcall(api.ValidateGuidePack, "tgprobe", { apiVersion = 2, title = "probe", guides = {
        { id = "a", title = "a", mapID = 1, minLevel = 1, next = "tgother:b", steps = { { kind = "note", text = "x" } } } } })
    return ok and accepted == true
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
    ns.loaded.autoNext = ns.autoNextOn()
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
        if not g.mode then return true end          -- Dungeon Quests, Riverglades, 60Prep
        if g.mode == route then return true end
        -- Mage AoE: keep the SpeedRun guides that start before this character's AoE guides begin
        if route == "aoe" and g.mode == "speed" and g.lr and aoeStart and g.lr[1] < aoeStart then return true end
        return false
    end

    -- One step of a guide file -> a Guide Pack API 2 step. Codex completes accept/complete/turnin,
    -- fly, getfp, sethearth, grind and abandon steps itself; notes it can't check are kept for
    -- AutoSteps.lua (their checks stay in the guide file's f table).
    local function toStep(e)
        local text = e.t
        if e.tl then -- lines for one class only ('[Mage] ...'): keep the shared ones and yours
            local keep = {}
            for _, l in ipairs(e.tl) do
                local mine = not playerClass
                    or ((not l.c or has(l.c, playerClass)) and not (l.cn and has(l.cn, playerClass)))
                if mine then keep[#keep + 1] = l.t end
            end
            if #keep > 0 then text = table.concat(keep, " ")
            else   -- every line is for other classes: say what the step itself is (not another class's line)
                local n = e.n or "the quest"
                text = ({ accept = "Accept " .. n .. ".", turnin = "Turn in " .. n .. ".",
                          complete = "Complete the objectives of " .. n .. ".", hearth = "Use your Hearthstone.",
                          sethearth = "Set your Hearthstone at the innkeeper." })[e.k] or text
            end
        end
        local s = { kind = e.k, text = text }
        if e.q and e.n and ns.questIdsByName then   -- StepText.lua: names in "Along the way" -> quests
            local ids = ns.questIdsByName[e.n]
            if not ids then ids = {}; ns.questIdsByName[e.n] = ids end
            if ids[#ids] ~= e.q then
                local seen = false
                for _, id in ipairs(ids) do if id == e.q then seen = true break end end
                if not seen then ids[#ids + 1] = e.q end
            end
        end
        if e.q then s.questID, s.title = e.q, e.n
        elseif e.n then s.title = e.n end
        if e.m then s.mapID, s.x, s.y = e.m, e.x, e.y end
        if e.k == "fly" or e.k == "getfp" then
            s.flight = e.fl
            if not (s.flight and s.mapID) then s.kind = "note"; s.flight = nil end   -- (never in the shipped guides)
        elseif e.k == "sethearth" or e.k == "hearth" then
            s.bind = e.b
            if not s.bind then s.kind = "note" end
        elseif e.k == "grind" then
            s.level = e.lv
            if not s.level then s.kind = "note" end
        elseif e.k == "abandon" then
            s.questID, s.title = e.aq, e.n or ("Quest " .. tostring(e.aq))
            if not e.aq then s.kind = "note" end
        end
        local f = e.f
        if type(f) == "table" then   -- quest and level conditions: show only while on / once done / not once done / below
            s.ifOnQuest, s.ifDone, s.unlessDone, s.maxLevel = f.o, f.d, f.u, f.x
        end
        return s
    end

    local order, byPack, packTitle = {}, {}, {}
    for _, g in ipairs(ns.G) do
        if forMe(g) and onRoute(g) then
            local steps, checks, objs, froms, carried, stops = {}, {}, {}, {}, {}, {}
            -- quests this guide picks up itself; a hand-in or objective for any other quest is carried in
            -- from an earlier guide (2.12.0, see the patch after registering)
            local picks = {}
            for _, e in ipairs(g.steps) do
                if e.k == "accept" and e.q and applies(e.w) and dungeonsAllow(e.d) then picks[e.q] = true end
            end
            for _, e in ipairs(g.steps) do
                if applies(e.w) and dungeonsAllow(e.d) then
                    if ns.noteRouteStep then ns.noteRouteStep(g, e) end   -- BagAdvisor.lua: quests on your route
                    steps[#steps + 1] = toStep(e)
                    if type(e.f) == "table" and ns.isCheck and ns.isCheck(e.f) then checks[#steps] = e.f end
                    -- a Hearthstone step only for those bound there (2.11.0): AutoSteps.lua passes it otherwise
                    if e.k == "hearth" and e.bo and e.b then checks[#steps] = { bo = e.b } end
                    if e.oi and e.k == "complete" then objs[#steps] = e.oi end   -- one objective of the quest only
                    if e.fr and e.k == "fly" then froms[#steps] = e.fr end   -- Travel.lua: where the guide takes off
                    if (e.k == "turnin" or e.k == "complete") and e.q and not picks[e.q] then carried[#steps] = true end
                    -- QuestTips.lua: where the route picks up and hands in each quest
                    if (e.k == "turnin" or e.k == "accept") and e.q then stops[#steps] = { e.k, e.q } end
                end
            end
            if #steps > 0 then
                local pk = g.pk or g.pack
                local parts = math.ceil(#steps / MAX_STEPS)
                local top = g.lr and g.lr[2] or nil
                for p = 1, parts do
                    local chunk, chunkChecks, chunkObjs, chunkFroms, chunkCarried, chunkStops = {}, {}, {}, {}, {}, {}
                    for i = (p - 1) * MAX_STEPS + 1, math.min(p * MAX_STEPS, #steps) do
                        chunk[#chunk + 1] = steps[i]
                        chunkChecks[#chunk] = checks[i]
                        chunkObjs[#chunk] = objs[i]
                        chunkFroms[#chunk] = froms[i]
                        chunkCarried[#chunk] = carried[i]
                        chunkStops[#chunk] = stops[i]
                    end
                    local guide = {
                        id = parts > 1 and (g.id:sub(1, 58) .. "-p" .. p) or g.id,
                        title = parts > 1 and (g.title .. " (" .. p .. "/" .. parts .. ")") or g.title,
                        mapID = g.mapID, minLevel = g.minLevel, faction = g.faction,
                        summary = g.summary, steps = chunk,
                    }
                    -- the guide's real top level: Codex shows Outleveled past it
                    if top and top >= (g.minLevel or 1) then guide.maxLevel = math.min(60, top) end
                    -- level 60 prep guides also show in Codex's Max Level Prep
                    if g.title:match("^60Prep %- ") then guide.prep = true end
                    guide._ref, guide._nx, guide._nxm, guide._mode, guide._lr = pk .. "/" .. g.id, g.nx, g.nxm, g.mode, g.lr
                    guide._adv = pk:find("ADV") ~= nil
                    guide._was = parts == 1 and g.was or nil   -- the guide's old id, if it moved (moveSaved)
                    guide._checks = chunkChecks
                    guide._objs = chunkObjs
                    guide._froms = chunkFroms
                    guide._carried = chunkCarried
                    guide._stops = chunkStops
                    if not byPack[pk] then byPack[pk] = {}; order[#order + 1] = pk; packTitle[pk] = g.pack end
                    table.insert(byPack[pk], guide)
                end
            end
        end
    end

    -- Pack ids and Codex's section ids, worked out before registering so each guide can name its next.
    local chains, refOrder, guideOf, sidOf = {}, {}, {}, {}
    for _, pk in ipairs(order) do
        local list = byPack[pk]
        table.sort(list, function(a, b) return a.id < b.id end)
        local chunks = math.ceil(#list / MAX_GUIDES)
        for c = 1, chunks do
            -- the pack id comes from the internal key, so Codex keeps your place across renames
            local id = ("tg-" .. packKey(pk)):sub(1, 60) .. "-" .. c
            for i = (c - 1) * MAX_GUIDES + 1, math.min(c * MAX_GUIDES, #list) do
                local guide = list[i]
                guide._pack, guide._chunk = id, c
                if type(guide._was) == "string" then   -- moved to a new id (list order, 2.13.0): see moveSaved()
                    ns.idMoves = ns.idMoves or {}
                    ns.idMoves["pack:" .. id:lower() .. ":" .. guide._was:lower()] = "pack:" .. id:lower() .. ":" .. guide.id:lower()
                end
                local sid = "pack:" .. id:lower() .. ":" .. guide.id:lower()
                sidOf[guide], guideOf[sid] = sid, guide
                if not chains[guide._ref] then
                    chains[guide._ref] = { nx = guide._nx, nxm = guide._nxm }
                    refOrder[#refOrder + 1] = guide._ref
                end
                table.insert(chains[guide._ref], sid)
            end
        end
    end

    -- Next guide for every guide: the next part of the same guide, then the guide's own next guide
    -- (when it is on your route). Codex starts it when the guide ends (finished, or Next past its end),
    -- passes over one with nothing left to do, and waits for a guide's level.
    local nextOf = {}
    local function first(list)
        for _, nref in ipairs(list or {}) do
            if chains[nref] then return chains[nref][1] end
        end
    end
    for _, ref in ipairs(refOrder) do
        local parts = chains[ref]
        for p = 1, #parts - 1 do nextOf[parts[p]] = parts[p + 1] end
        local last = parts[#parts]
        local target = first(parts.nx)
        if target then nextOf[last] = target end
        if parts.nxm then
            local byMode = { speed = first(parts.nxm.speed), dung = first(parts.nxm.dung) }
            nextOf[last] = nextOf[last] or byMode[route] or (route == "aoe" and byMode.speed) or nil
        end
    end
    -- Mage AoE: a starting-zone guide whose next guide isn't on your route, or the end of an AoE list,
    -- hands over to the AoE guide for the level you finish it at: the highest one starting at or below
    -- that level, staying in the same AoE list (else the full ADV route).
    if route == "aoe" then
        local function aoeFor(fromSid, level)
            local best, bestKey
            local from = guideOf[fromSid]
            local fromAoe = from and from._mode == "aoe"
            local wantAdv = not fromAoe or from._adv == true
            for sid, g in pairs(guideOf) do
                local lr = g._lr
                if sid ~= fromSid and g._mode == "aoe" and lr and lr[1] > (from and from._lr and from._lr[1] or 0) then
                    local fits = lr[1] <= level
                    local sameList = (g._adv == true) == wantAdv
                    local key = (fits and 0 or 1) * 1000 + (fits and (100 - lr[1]) or lr[1]) * 2 + (sameList and 0 or 1)
                    if not bestKey or key < bestKey or (key == bestKey and sid < best) then best, bestKey = sid, key end
                end
            end
            return best
        end
        for _, ref in ipairs(refOrder) do
            local last = chains[ref][#chains[ref]]
            local g = guideOf[last]
            local lr = g._lr
            if not nextOf[last] and g._mode and lr and lr[2] < 60 then nextOf[last] = aoeFor(last, lr[2]) end
        end
    end
    -- At 60 the leveling route goes on into the level 60 prep guides, in this order: the dungeon
    -- keys, then Onyxia, then the Tier 0.5 set (its parts already lead from one to the next).
    local prep, seq = {}, {}
    for _, ref in ipairs(refOrder) do
        local title = guideOf[chains[ref][1]].title
        local name = title and title:match("^60Prep %- (.+)$")
        if name then prep[(name:gsub(" %(%d+/%d+%)$", ""))] = ref end
    end
    for _, name in ipairs(ns.PREP_ORDER) do
        if prep[name] then seq[#seq + 1] = prep[name] end
    end
    for i = 1, #seq - 1 do
        local parts = chains[seq[i]]
        local last = parts[#parts]
        if not nextOf[last] then nextOf[last] = chains[seq[i + 1]][1] end
    end
    if seq[1] then
        for _, ref in ipairs(refOrder) do
            local parts = chains[ref]
            local last = parts[#parts]
            local g = guideOf[last]
            if g._mode and g._lr and g._lr[2] >= 60 and not nextOf[last] then
                nextOf[last] = chains[seq[1]][1]
            end
        end
    end

    -- Hand each guide its next guide (unless "Start the next guide automatically" is off).
    local crossOK = crossPackNextWorks()
    local crossLater = {}   -- section id -> next section id, for links Codex refuses to take directly
    ns.nextOf = {}
    if ns.loaded.autoNext then
        for sid, target in pairs(nextOf) do
            local g, t = guideOf[sid], guideOf[target]
            ns.nextOf[sid] = target
            if g._pack == t._pack then
                g.next = t.id
            elseif crossOK then
                g.next = t._pack .. ":" .. t.id
            else
                crossLater[sid] = target
            end
        end
    end

    local registered, failed = 0, 0
    local tuneLater = {}
    ns.checkOf = setmetatable({}, { __mode = "k" })   -- AutoSteps.lua: what shows a note is done
    for _, pk in ipairs(order) do
        local list = byPack[pk]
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
            local id = guides[1]._pack
            local ok, reason = api.RegisterGuidePack(id, {
                apiVersion = 2, title = title, guides = clean,
                author = "TrepGaming", version = tostring(ns.version()):sub(1, 32), website = ns.WEBSITE,
                notes = "TrepGuides leveling routes for WoW Forever. /tgc for settings.",
            })
            if ok then
                registered = registered + #guides
                for _, guide in ipairs(guides) do
                    local sid = sidOf[guide]
                    ns.titles[sid] = guide.title
                    if guide._mode then ns.modeOf[sid] = guide._mode end
                    if guide._lr then ns.levelsOf[sid] = guide._lr end
                    if guide._adv then ns.advOf[sid] = true end
                    tuneLater[sid] = guide
                end
            else
                failed = failed + 1
                problem(title .. " (" .. c .. ") rejected by Leveling Codex: " .. tostring(reason))
            end
        end
    end

    -- QuestTips.lua: every quest's pick-ups and hand-ins in the guides registered for this character.
    -- "On your route" = a Speed/Dungeon/AoE leveling guide, or a guide the route goes on into by itself
    -- (the level 60 prep guides after the last leveling guide); the lists shown for everyone (Dungeon
    -- Quests) that the route never reaches are kept apart.
    local onPath = {}
    local walk = {}
    for sid, guide in pairs(tuneLater) do
        if guide._mode then walk[#walk + 1] = sid end
    end
    while #walk > 0 do
        local sid = table.remove(walk)
        if not onPath[sid] then
            onPath[sid] = true
            local nx = nextOf[sid]
            if nx and tuneLater[nx] and not onPath[nx] then walk[#walk + 1] = nx end
        end
    end
    -- the order you meet the guides in: how many guides come before each one along the chains of next
    -- guides (the longest way there, so a guide where two starting zones meet comes after both), then level
    local depth, count = {}, 0
    for sid in pairs(onPath) do depth[sid] = 0; count = count + 1 end
    for _ = 1, count do
        local changed = false
        for sid in pairs(onPath) do
            local nx = nextOf[sid]
            if nx and onPath[nx] and depth[nx] < depth[sid] + 1 and depth[sid] < count then
                depth[nx] = depth[sid] + 1; changed = true
            end
        end
        if not changed then break end
    end
    local function lo(sid) local g = tuneLater[sid]; return g and (g._lr and g._lr[1] or g.minLevel) or 0 end
    local ranked = {}
    for sid in pairs(onPath) do ranked[#ranked + 1] = sid end
    table.sort(ranked, function(a, b)
        if depth[a] ~= depth[b] then return depth[a] < depth[b] end
        if lo(a) ~= lo(b) then return lo(a) < lo(b) end
        return a < b
    end)
    ns.routeOrder = {}
    for k, sid in ipairs(ranked) do ns.routeOrder[sid] = k end

    ns.questStops = {}
    for sid, guide in pairs(tuneLater) do
        for i, st in pairs(guide._stops or {}) do
            local list = ns.questStops[st[2]]
            if not list then list = {}; ns.questStops[st[2]] = list end
            list[#list + 1] = { sid = sid, i = i, kind = st[1], route = onPath[sid] or false,
                                lo = guide._lr and guide._lr[1] or guide.minLevel or 0 }
        end
    end
    for _, list in pairs(ns.questStops) do   -- route order (other lists by level after it), then step
        table.sort(list, function(a, b)
            local oa, ob = ns.routeOrder[a.sid] or (100000 + a.lo), ns.routeOrder[b.sid] or (100000 + b.lo)
            if oa ~= ob then return oa < ob end
            if a.sid ~= b.sid then return (ns.titles[a.sid] or a.sid) < (ns.titles[b.sid] or b.sid) end
            return a.i < b.i
        end)
    end

    -- Codex copies our steps into its own tables. AutoSteps.lua needs to know which of those note steps
    -- it may pass, and the links between our packs that Codex can't take yet go straight into its
    -- sections (Leveling Codex internals: if a future version changes them, the guides still load and
    -- only those links and self-passing notes are missing).
    ns.crossPackLinks = 0
    pcall(function()
        local core = LevelingCodexCore
        local list = core and core.guidePacks and core.guidePacks.sections and core.guidePacks.sections(playerFaction)
        for _, section in ipairs(list or {}) do
            local guide = tuneLater[section.id]
            if guide and type(section.steps) == "table" then
                if ns.ourSteps then   -- StepText.lua: these are ours
                    for _, step in ipairs(section.steps) do ns.ourSteps[step] = true end
                end
                for i, f in pairs(guide._checks or {}) do
                    local step = section.steps[i]
                    if step and (step.type == "note" or (step.type == "hearth" and f.bo) or (step.type == "goto" and f.zn)) then ns.checkOf[step] = f end
                end
                -- a step for one objective of its quest (Expedition Salvation's crate): Codex passes it
                -- once that objective is done and shows only that objective, as its own guides do
                for i, fr in pairs(guide._froms or {}) do
                    local step = section.steps[i]
                    if step and step.type == "fly" and ns.flyFrom then ns.flyFrom[step] = fr end
                end
                -- A hand-in or objective for a quest picked up in an earlier guide (Bone-Bladed Weapons, handed
                -- in in Azshara and again at the end of Felwood/Winterspring) is Codex's "carried hand-in":
                -- optional, so it shows only while the quest is in your log. Codex passes a guide's travel
                -- and notes once any LATER step of it is done, and doesn't count optional steps, so an old
                -- hand-in at the end of a guide no longer skips the travel and notes before it (2.12.0).
                for i in pairs(guide._carried or {}) do
                    local step = section.steps[i]
                    if step and step.quest and (step.type == "turnin" or step.type == "complete") then
                        step.optional = true
                        ns.carriedSteps = (ns.carriedSteps or 0) + 1
                    end
                end
                for i, oi in pairs(guide._objs or {}) do
                    local step = section.steps[i]
                    if step and step.type == "complete" and step.quest then step.objectiveIndex = oi end
                end
                local target = crossLater[section.id]
                if target and tuneLater[target] then
                    section.nextIDs = { target }
                    ns.crossPackLinks = ns.crossPackLinks + 1
                end
            end
        end
    end)

    ns.activeRoute = route
    ns.status = registered .. " guides registered for this " .. tostring(playerFaction) .. " " .. tostring(playerClass)
        .. " (" .. ns.ROUTES[ns.loaded.route] .. ")"
        .. (failed > 0 and (", " .. failed .. " pack(s) rejected") or "") .. ". Open /codex > Quests > Packs."
end

-- A guide that got a new id (Leveling Codex lists a pack's guides by id, so the guides the route order moved
-- were renumbered in 2.13.0) would lose Codex's saved place in it and the steps you passed. Codex keys both by
-- section id (charDB.questPlace, charDB.questSkips "pack:<pack>:<guide>:..."), and reads them only after
-- login, so rename the old section ids in this character's Codex data here, once.
local function moveSaved()
    local moves, cdb = ns.idMoves, _G.LevelingCodexCharDB
    if not moves or type(cdb) ~= "table" then return 0 end
    local function moved(v)
        if type(v) ~= "string" or v:sub(1, 5) ~= "pack:" then return v end
        for old, new in pairs(moves) do
            if v == old then return new end
            if v:sub(1, #old + 1) == old .. ":" then return new .. v:sub(#old + 1) end
        end
        return v
    end
    local count = 0
    local function walk(t, depth)
        if depth > 6 then return end
        local renames = {}
        for k, v in pairs(t) do
            if type(v) == "table" then walk(v, depth + 1)
            elseif type(v) == "string" then
                local nv = moved(v)
                if nv ~= v then t[k] = nv; count = count + 1 end
            end
            local nk = moved(k)
            if nk ~= k then renames[k] = nk end
        end
        for k, nk in pairs(renames) do
            if t[nk] == nil then t[nk] = t[k] end
            t[k] = nil
            count = count + 1
        end
    end
    for _, key in ipairs({ "questPlace", "questSkips" }) do
        if type(cdb[key]) == "table" then walk(cdb[key], 1) end
    end
    return count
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
    local okMove, moved = pcall(moveSaved)
    if okMove then ns.savedMoved = moved else problem("Error while moving saved guide places: " .. tostring(moved)) end
    ns.G = nil
end)
