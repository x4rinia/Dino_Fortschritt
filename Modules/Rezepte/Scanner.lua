-- Dino_Rezeptfortschritt · Scanner: QuestieDB Rezept-Items, Quellen (Händler/Drops/Quests/Lehrer) & Karten-Koordinaten
-- Ausschließlich lesender Zugriff auf Questie / QuestieDB!
local _, _m = ...
local ns = _m.Rezepte

ns.scannerStarted = false
ns.scannerReady   = false
ns.scanProgress   = 0
ns.scanTotal      = 0

ns.recipes        = {} -- Alle erfassten Rezepte (QuestieDB + Client TradeSkill + Lehrer-Cache)
ns.recipesByKey   = {} -- [key] = RecipeRecord
ns.recipesByProf  = {} -- [profId] = { RecipeRecord, ... }

local QuestieDB, ZoneDB, QuestieProfessions

local function safeImport(name)
    if not QuestieLoader or type(QuestieLoader.ImportModule) ~= "function" then return nil end
    local ok, mod = pcall(QuestieLoader.ImportModule, QuestieLoader, name)
    return ok and mod or nil
end

local SUBCLASS_TO_PROF = {
    [1]  = 165, -- Lederverarbeitung
    [2]  = 197, -- Schneiderei
    [3]  = 202, -- Ingenieurskunst
    [4]  = 164, -- Schmiedekunst
    [5]  = 185, -- Kochkunst
    [6]  = 171, -- Alchemie
    [7]  = 129, -- Erste Hilfe
    [8]  = 333, -- Verzauberkunst
    [9]  = 356, -- Angeln
    [10] = 755, -- Juwelenschleifen
    [11] = 773, -- Inschriftenkunde
}

local ALLIANCE_CAPITALS = { [1519] = true, [1537] = true, [1657] = true, [3557] = true, [16919] = true }
local HORDE_CAPITALS    = { [1637] = true, [1638] = true, [1497] = true, [3487] = true }

local FOREVER_ZONE_OVERRIDES = {
    [16606] = { name = "Dunkelspeerinseln", uiMapId = 1970 },
    [16908] = { name = "Südküstenpass",     uiMapId = 2033 },
    [16919] = { name = "Die Halle der Thane", uiMapId = 2022 },
}

-- Bestimmt den Beruf eines Rezept-Items (insbesondere auch für subClass == 0 Bücher/Manuals)
local function resolveItemProfession(subClass, name)
    if SUBCLASS_TO_PROF[subClass] then
        return SUBCLASS_TO_PROF[subClass]
    end
    local n = ns.norm(name)
    if n == "" then return nil end

    -- Sammelberufe & Verhütten (meist als Rezept-Buch / Trainer)
    if n:find("smelt", 1, true) or n:find("verhutten", 1, true) or n:find("bergbau", 1, true) or n:find("mining", 1, true) then
        return 186
    end
    if n:find("herbalism", 1, true) or n:find("krauter", 1, true) or n:find("kräuter", 1, true) then
        return 182
    end
    if n:find("skinning", 1, true) or n:find("kursch", 1, true) or n:find("kürsch", 1, true) then
        return 393
    end
    if n:find("campfire", 1, true) or n:find("lagerfeuer", 1, true) or n:find("camping", 1, true) then
        return 185
    end
    if subClass == 0 then
        if n:find("first aid", 1, true) or n:find("erste hilfe", 1, true) or n:find("bandage", 1, true) or n:find("verband", 1, true) or n:find("gegengift", 1, true) or n:find("anti-venom", 1, true) then
            return 129
        elseif n:find("kochkunst", 1, true) or n:find("cooking", 1, true) or n:find("^rezept:.*wurst") or n:find("^recipe:") then
            return 185
        elseif n:find("angeln", 1, true) or n:find("fishing", 1, true) or n:find("fischen", 1, true) then
            return 356
        elseif n:find("alchemie", 1, true) or n:find("alchemy", 1, true) or n:find("transmut", 1, true) then
            return 171
        elseif n:find("schmiedekunst", 1, true) or n:find("blacksmith", 1, true) or n:find("^plane:") or n:find("^plaene:") or n:find("^plans:") then
            return 164
        elseif n:find("verzauber", 1, true) or n:find("enchant", 1, true) or n:find("^formel:") or n:find("^formula:") then
            return 333
        elseif n:find("ingenieur", 1, true) or n:find("engineer", 1, true) or n:find("^bauplan:") or n:find("^schematic:") then
            return 202
        elseif n:find("leder", 1, true) or n:find("leather", 1, true) then
            return 165
        elseif n:find("schneider", 1, true) or n:find("tailor", 1, true) then
            return 197
        elseif n:find("juwel", 1, true) or n:find("jewel", 1, true) then
            return 755
        elseif n:find("inschrift", 1, true) or n:find("inscri", 1, true) then
            return 773
        end
    end
    return nil
end

local function isRecipePrefixName(name)
    local n = ns.norm(name)
    return n:find("^rezept:") or n:find("^pläne:") or n:find("^plane:") or n:find("^plaene:")
        or n:find("^muster:") or n:find("^bauplan:") or n:find("^formel:")
        or n:find("^vorlage:") or n:find("^technik:") or n:find("^handbuch:")
        or n:find("^recipe:") or n:find("^plans:") or n:find("^pattern:")
        or n:find("^schematic:") or n:find("^formula:") or n:find("^design:")
        or n:find("^technique:") or n:find("^manual:")
end

-- ------------------------------------------------------------------ Zone / NPC / Objekt / Karten-Helfer
local npcNameCache, objNameCache = {}, {}

function ns.GetNpcName(npcId)
    if not npcId then return nil end
    if npcNameCache[npcId] ~= nil then return npcNameCache[npcId] or nil end
    local n = QuestieDB and QuestieDB.QueryNPCSingle and QuestieDB.QueryNPCSingle(npcId, "name") or nil
    npcNameCache[npcId] = n or false
    return n
end

function ns.GetObjectName(objId)
    if not objId then return nil end
    if objNameCache[objId] ~= nil then return objNameCache[objId] or nil end
    local n = QuestieDB and QuestieDB.QueryObjectSingle and QuestieDB.QueryObjectSingle(objId, "name") or nil
    objNameCache[objId] = n or false
    return n
end

function ns.GetZoneName(zoneId)
    if not zoneId or zoneId <= 0 then return "Unbekannt" end
    if FOREVER_ZONE_OVERRIDES[zoneId] then return FOREVER_ZONE_OVERRIDES[zoneId].name end
    if ZoneDB and ZoneDB.GetLocalizedZoneName then
        local ok, n = pcall(ZoneDB.GetLocalizedZoneName, ZoneDB, zoneId)
        if ok and type(n) == "string" and n ~= "" then return n end
    end
    if C_Map and C_Map.GetAreaInfo then
        local n = C_Map.GetAreaInfo(zoneId)
        if type(n) == "string" and n ~= "" then return n end
    end
    return "Gebiet #" .. tostring(zoneId)
end

function ns.GetUiMapIdForZone(zoneId)
    if not zoneId or zoneId <= 0 then return nil end
    if FOREVER_ZONE_OVERRIDES[zoneId] and FOREVER_ZONE_OVERRIDES[zoneId].uiMapId then
        return FOREVER_ZONE_OVERRIDES[zoneId].uiMapId
    end
    if ZoneDB and ZoneDB.GetUiMapIdByAreaId then
        local ok, mId = pcall(ZoneDB.GetUiMapIdByAreaId, ZoneDB, zoneId)
        if ok and mId and mId > 0 then return mId end
    end
    return nil
end

local function isNpcFriendly(npcId, faction)
    if not QuestieDB or not QuestieDB.QueryNPCSingle then return true end
    local ftf = QuestieDB.QueryNPCSingle(npcId, "friendlyToFaction")
    if type(ftf) ~= "string" or ftf == "" or ftf == "AH" or ftf == "HA" then
        return true
    end
    if faction == "Alliance" then return ftf:find("A", 1, true) ~= nil end
    if faction == "Horde"    then return ftf:find("H", 1, true) ~= nil end
    return true
end

local function isEnemyCapital(zoneId, faction)
    if not zoneId or zoneId <= 0 then return false end
    if faction == "Horde"    and ALLIANCE_CAPITALS[zoneId] then return true end
    if faction == "Alliance" and HORDE_CAPITALS[zoneId]    then return true end
    return false
end

local function resolveOutdoorCoords(rawZoneId, rawX, rawY)
    if rawZoneId and rawZoneId > 0 then
        local mId = ns.GetUiMapIdForZone(rawZoneId)
        if mId and rawX and rawY and rawX > 0 and rawY > 0 then
            return mId, rawZoneId, ns.GetZoneName(rawZoneId), rawX, rawY, false
        end
        if ZoneDB and ZoneDB.GetDungeonLocation then
            local ok, dLoc = pcall(ZoneDB.GetDungeonLocation, ZoneDB, rawZoneId)
            if ok and type(dLoc) == "table" and dLoc[1] then
                local oz, ox, oy = dLoc[1][1], dLoc[1][2], dLoc[1][3]
                local om = ns.GetUiMapIdForZone(oz)
                if om and ox and oy then
                    return om, rawZoneId, ns.GetZoneName(rawZoneId), ox, oy, true
                end
            end
        end
        if ZoneDB and ZoneDB.GetParentZoneId then
            local okP, pz = pcall(ZoneDB.GetParentZoneId, ZoneDB, rawZoneId)
            if okP and pz and pz > 0 then
                local pm = ns.GetUiMapIdForZone(pz)
                if pm then
                    return pm, pz, ns.GetZoneName(pz), rawX or 50, rawY or 50, false
                end
            end
        end
        if mId then
            return mId, rawZoneId, ns.GetZoneName(rawZoneId), 50, 50, false
        end
    end
    return nil, nil, nil, nil, nil, false
end

local function getPrimaryEntitySpot(entityId, queryFn, preferFaction)
    if not entityId or not queryFn then return nil end
    local spawns = queryFn(entityId, "spawns")
    local best = nil
    if type(spawns) == "table" then
        for sz, coords in pairs(spawns) do
            if type(coords) == "table" and coords[1] and not isEnemyCapital(sz, preferFaction) then
                local uiMapId, areaId, zName, x, y, inDung = resolveOutdoorCoords(sz, coords[1][1], coords[1][2])
                if uiMapId then
                    local cand = { uiMapId = uiMapId, areaId = areaId, zoneName = zName, x = x, y = y, inDungeon = inDung }
                    if not inDung then return cand end
                    best = best or cand
                end
            end
        end
    end
    if not best then
        local z = queryFn(entityId, "zoneID")
        if z and z > 0 and not isEnemyCapital(z, preferFaction) then
            local uiMapId, areaId, zName, x, y, inDung = resolveOutdoorCoords(z, nil, nil)
            if uiMapId then
                best = { uiMapId = uiMapId, areaId = areaId, zoneName = zName, x = x, y = y, inDungeon = inDung }
            end
        end
    end
    return best
end

-- Ermittelt Karten-Informationen (Händler -> Mob-Drop -> Objekt -> Quest -> Lehrer) für ein Rezept
local mapCache = {}

function ns.GetRecipeMapInfo(rec)
    if not rec or not rec.key then return nil end
    local pf = ns.playerFaction or "Alliance"
    local cKey = rec.key .. ":" .. pf
    if mapCache[cKey] ~= nil then return mapCache[cKey] or nil end

    local best = nil

    -- 1. Händler (passend zur Fraktion)
    if type(rec.vendors) == "table" then
        for pass = 1, 2 do
            for i = 1, math.min(#rec.vendors, 15) do
                local vid = rec.vendors[i]
                if pass == 2 or isNpcFriendly(vid, pf) then
                    local spot = getPrimaryEntitySpot(vid, QuestieDB and QuestieDB.QueryNPCSingle, pf)
                    if spot then
                        spot.targetName = "Händler: " .. (ns.GetNpcName(vid) or ("NPC #" .. vid))
                        spot.kind = "vendor"
                        if not spot.inDungeon then best = spot; break end
                        best = best or spot
                    end
                end
            end
            if best then break end
        end
    end

    -- 2. Quest-Belohnung
    if not best and type(rec.questRewards) == "table" and QuestieDB and QuestieDB.QueryQuestSingle then
        for i = 1, math.min(#rec.questRewards, 8) do
            local qid = rec.questRewards[i]
            local sb = QuestieDB.QueryQuestSingle(qid, "startedBy")
            if type(sb) == "table" and type(sb[1]) == "table" then
                for j = 1, #sb[1] do
                    local nid = sb[1][j]
                    if isNpcFriendly(nid, pf) then
                        local spot = getPrimaryEntitySpot(nid, QuestieDB.QueryNPCSingle, pf)
                        if spot then
                            local qName = QuestieDB.QueryQuestSingle(qid, "name") or ("Quest #" .. qid)
                            spot.targetName = "Quest: " .. qName .. " (" .. (ns.GetNpcName(nid) or "NPC") .. ")"
                            spot.kind = "quest"
                            best = spot
                            break
                        end
                    end
                end
            end
            if best then break end
        end
    end

    -- 3. Mob-/Boss-Drop
    if not best and type(rec.npcDrops) == "table" then
        for i = 1, math.min(#rec.npcDrops, 15) do
            local nid = rec.npcDrops[i]
            local spot = getPrimaryEntitySpot(nid, QuestieDB and QuestieDB.QueryNPCSingle, nil)
            if spot then
                local dr = rec.bestDropRate and string.format(" (%.1f%%)", rec.bestDropRate) or ""
                spot.targetName = "Drop: " .. (ns.GetNpcName(nid) or ("NPC #" .. nid)) .. dr
                spot.kind = "drop"
                if not spot.inDungeon then best = spot; break end
                best = best or spot
            end
        end
    end

    -- 4. Objekt / Kiste
    if not best and type(rec.objectDrops) == "table" then
        for i = 1, math.min(#rec.objectDrops, 10) do
            local oid = rec.objectDrops[i]
            local spot = getPrimaryEntitySpot(oid, QuestieDB and QuestieDB.QueryObjectSingle, nil)
            if spot then
                spot.targetName = "Objekt: " .. (ns.GetObjectName(oid) or ("Objekt #" .. oid))
                spot.kind = "drop"
                best = spot
                break
            end
        end
    end

    -- 5. Gescannter Berufslehrer
    if not best and rec.trainerInfo and rec.trainerInfo.uiMapId then
        local t = rec.trainerInfo
        best = {
            uiMapId    = t.uiMapId,
            areaId     = nil,
            zoneName   = t.zoneName or "Lehrer",
            x          = t.x or 50,
            y          = t.y or 50,
            inDungeon  = false,
            targetName = "Lehrer: " .. (t.trainerName or "Berufslehrer"),
            kind       = "trainer",
        }
    end

    mapCache[cKey] = best or false
    return best
end

function ns.GetRecipeLocationShort(rec)
    if not rec then return "" end
    local info = ns.GetRecipeMapInfo(rec)
    if info then
        if info.inDungeon then
            return string.format("Dungeon (%s): %s", info.zoneName or "?", info.targetName or "")
        end
        return string.format("%s: %s (%.1f, %.1f)", info.zoneName or "?", info.targetName or "", info.x or 0, info.y or 0)
    end
    if rec.sourceText and rec.sourceText ~= "" then
        return rec.sourceText
    end
    if type(rec.itemDrops) == "table" and rec.itemDrops[1] and QuestieDB and QuestieDB.QueryItemSingle then
        local cName = QuestieDB.QueryItemSingle(rec.itemDrops[1], "name")
        if cName then return "Aus: " .. cName end
    end
    if rec.sourceKind == "trainer" then
        return "Berufslehrer (Lehrer besuchen zum Einlesen)"
    end
    return "Spezial / Welt-Quelle"
end

-- ------------------------------------------------------------------ Dynamische Client- & Lehrer-Caches einmischen
-- Bekannte WoW-Forever Camping-/Lagerfeuer- & Nebenberuf-Rezepte (damit sie auch vor dem ersten Öffnen des Berufsfensters geprüft werden)
local FOREVER_CORE_RECIPES = {
    -- Kochkunst: Lagerfeuer-Baupläne & Forever-Rezepte
    { spellId = 1229737, itemId = 279981, profId = 185, name = "Basic Campfire Kit (Lagerfeuer)",       reqSkill = 1,   category = "Camping", isForever = true, sourceKind = "trainer", sourceText = "WoW Forever Camping / Lagerfeuer" },
    { spellId = 1283400, itemId = 279961, profId = 185, name = "Journeyman Campfire Kit (Lagerfeuer)",  reqSkill = 90,  category = "Camping", isForever = true, sourceKind = "trainer", sourceText = "WoW Forever Camping / Lagerfeuer" },
    { spellId = 1291341, itemId = 279974, profId = 185, name = "Expert Campfire Kit (Lagerfeuer)",      reqSkill = 200, category = "Camping", isForever = true, sourceKind = "trainer", sourceText = "WoW Forever Camping / Lagerfeuer" },
    { spellId = 1255241, itemId = 252683, profId = 185, name = "Cleansing Stew",                        reqSkill = 1,   isForever = true, sourceKind = "unknown", sourceText = "WoW Forever Kochkunst" },
    { spellId = 1270632, itemId = 263507, profId = 185, name = "Critter Cookie",                        reqSkill = 1,   isForever = true, sourceKind = "unknown", sourceText = "WoW Forever Kochkunst" },
    -- Kürschnerei: WoW Forever Camping-/Gerben-Fertigkeit ("Sonnen" / Tanning)
    { profId = 393, name = "Sonnen (Tanning / Leder-Gestell)", reqSkill = 1, category = "Camping", isForever = true, spellNames = { "Sonnen", "Tanning" }, sourceKind = "quest", sourceText = "WoW Forever Kürschnerei-Questreihe (Lagerfeuer / Camping)" },
    -- Erste Hilfe: Camping-Kit & Forever-Verbände/Tränke
    { spellId = 1230117, itemId = 279968, profId = 129, name = "First Aid Kit (Camping-Set)",           reqSkill = 1,   category = "Camping", isForever = true, sourceKind = "trainer", sourceText = "WoW Forever Camping / Erste Hilfe" },
    { spellId = 1244431, itemId = 118,    profId = 129, name = "Minor Healing Potion (Erste Hilfe)",    reqSkill = 1,   isForever = true, sourceKind = "trainer", sourceText = "WoW Forever Erste Hilfe" },
    { spellId = 1244432, itemId = 858,    profId = 129, name = "Lesser Healing Potion (Erste Hilfe)",   reqSkill = 55,  isForever = true, sourceKind = "trainer", sourceText = "WoW Forever Erste Hilfe" },
    { spellId = 1259342, itemId = 255716, profId = 129, name = "Simple Poultice",                       reqSkill = 90,  isForever = true, sourceKind = "trainer", sourceText = "WoW Forever Erste Hilfe" },
    { spellId = 1259347, itemId = 255720, profId = 129, name = "Woolen Tourniquet",                     reqSkill = 120, isForever = true, sourceKind = "trainer", sourceText = "WoW Forever Erste Hilfe" },
    { spellId = 1244433, itemId = 929,    profId = 129, name = "Healing Potion (Erste Hilfe)",          reqSkill = 110, isForever = true, sourceKind = "trainer", sourceText = "WoW Forever Erste Hilfe" },
}

local bySpellId = {}
local byItemId  = {}
local byTitle   = {} -- ["profId:normTitle"] = rec

local function registerRecord(rec)
    ns.recipes[#ns.recipes + 1] = rec
    ns.recipesByKey[rec.key] = rec
    if not ns.recipesByProf[rec.profId] then ns.recipesByProf[rec.profId] = {} end
    table.insert(ns.recipesByProf[rec.profId], rec)
    if rec.spellId and rec.spellId > 0 then bySpellId[rec.spellId] = rec end
    if rec.itemId and rec.itemId > 0 then byItemId[rec.itemId] = rec end
    byTitle[tostring(rec.profId) .. ":" .. ns.NormalizeRecipeTitle(rec.name)] = rec
end

function ns.MergeDynamicCaches()
    if not DinoRezeptfortschrittDB then return end
    wipe(mapCache)

    -- 0a. Vollständige WoW-Forever-Rezeptliste (2.177 Rezepte inkl. spellId, recipeItemId & reqSkill) einmischen
    if type(ns.FOREVER_RECIPES) == "table" and QuestieDB then
        local QueryItem = QuestieDB.QueryItemSingle
        for i = 1, #ns.FOREVER_RECIPES do
            local row = ns.FOREVER_RECIPES[i]
            local pid, sid, ri, req, name, cat, oi = row[1], row[2], row[3], row[4], row[5], row[6], row[7]
            if pid and ns.PROF_BY_ID[pid] and sid and sid > 0 and name and name ~= "" then
                local riId = (ri and ri > 0) and ri or nil
                local titleKey = tostring(pid) .. ":" .. ns.NormalizeRecipeTitle(name)
                local existing = bySpellId[sid] or (riId and byItemId[riId]) or byTitle[titleKey]
                if existing then
                    existing.spellId   = existing.spellId or sid
                    existing.itemId    = existing.itemId or riId
                    existing.outItemId = existing.outItemId or (oi and oi > 0 and oi or nil)
                    existing.category  = existing.category or cat
                    existing.isForever = true
                    if (existing.reqSkill or 0) <= 0 and req and req > 0 then
                        existing.reqSkill = req
                    end
                    bySpellId[sid] = existing
                    if riId then byItemId[riId] = existing end
                else
                    local vendors, npcDrops, objectDrops, itemDrops, questRewards
                    local hasVend, hasNpc, hasObj, hasCont, hasQst = false, false, false, false, false
                    local bestRate = nil
                    if riId and QueryItem then
                        vendors      = QueryItem(riId, "vendors")
                        npcDrops     = QueryItem(riId, "npcDrops")
                        objectDrops  = QueryItem(riId, "objectDrops")
                        itemDrops    = QueryItem(riId, "itemDrops")
                        questRewards = QueryItem(riId, "questRewards")
                        hasVend = type(vendors) == "table" and #vendors > 0
                        hasNpc  = type(npcDrops) == "table" and #npcDrops > 0
                        hasObj  = type(objectDrops) == "table" and #objectDrops > 0
                        hasCont = type(itemDrops) == "table" and #itemDrops > 0
                        hasQst  = type(questRewards) == "table" and #questRewards > 0
                        if hasNpc and QuestieDB.GetItemDroprate then
                            for k = 1, math.min(#npcDrops, 15) do
                                local dr = QuestieDB.GetItemDroprate(riId, npcDrops[k])
                                local rVal = type(dr) == "table" and dr[1] or nil
                                if type(rVal) == "number" and rVal > 0 and (not bestRate or rVal > bestRate) then
                                    bestRate = rVal
                                end
                            end
                        end
                    end
                    local srcKind = "trainer"
                    if hasVend then srcKind = "vendor"
                    elseif hasQst then srcKind = "quest"
                    elseif hasNpc or hasObj or hasCont then srcKind = "drop"
                    elseif riId then srcKind = "unknown"
                    end
                    local rec = {
                        key          = "F:" .. tostring(sid),
                        name         = name,
                        normName     = ns.norm(name),
                        normTitle    = ns.NormalizeRecipeTitle(name),
                        profId       = pid,
                        spellId      = sid,
                        itemId       = riId,
                        outItemId    = (oi and oi > 0) and oi or nil,
                        reqSkill     = req or 0,
                        category     = cat,
                        isForever    = true,
                        icon         = ns.GetSpellIconSafe(sid) or (oi and oi > 0 and ns.GetItemIconSafe(oi)) or (riId and ns.GetItemIconSafe(riId)) or ns.PROF_BY_ID[pid].icon,
                        sourceKind   = srcKind,
                        vendors      = hasVend and vendors or nil,
                        npcDrops     = hasNpc and npcDrops or nil,
                        objectDrops  = hasObj and objectDrops or nil,
                        itemDrops    = hasCont and itemDrops or nil,
                        questRewards = hasQst and questRewards or nil,
                        bestDropRate = bestRate,
                    }
                    registerRecord(rec)
                end
            end
        end
    end

    -- 0b. Zusätzliche WoW Forever Kern-Rezepte (Lagerfeuer / Sonnen-Tanning) einmischen
    for i = 1, #FOREVER_CORE_RECIPES do
        local fr = FOREVER_CORE_RECIPES[i]
        local titleKey = tostring(fr.profId) .. ":" .. ns.NormalizeRecipeTitle(fr.name)
        local keyId = fr.spellId and ("F:" .. tostring(fr.spellId)) or ("FQ:" .. titleKey)
        local existing = (fr.spellId and bySpellId[fr.spellId]) or (fr.itemId and byItemId[fr.itemId]) or byTitle[titleKey] or ns.recipesByKey[keyId]
        if existing then
            existing.spellId    = existing.spellId or fr.spellId
            existing.category   = existing.category or fr.category
            existing.spellNames = existing.spellNames or fr.spellNames
            existing.isForever  = true
            if (existing.reqSkill or 0) <= 0 and fr.reqSkill and fr.reqSkill > 0 then
                existing.reqSkill = fr.reqSkill
            end
            existing.sourceText = existing.sourceText or fr.sourceText
            if fr.spellId then bySpellId[fr.spellId] = existing end
        else
            local rec = {
                key        = keyId,
                name       = fr.name,
                normName   = ns.norm(fr.name),
                normTitle  = ns.NormalizeRecipeTitle(fr.name),
                profId     = fr.profId,
                spellId    = fr.spellId,
                spellNames = fr.spellNames,
                itemId     = fr.itemId,
                reqSkill   = fr.reqSkill or 0,
                category   = fr.category,
                isForever  = true,
                icon       = (fr.spellId and ns.GetSpellIconSafe(fr.spellId)) or (fr.itemId and ns.GetItemIconSafe(fr.itemId)) or ns.PROF_BY_ID[fr.profId].icon,
                sourceKind = fr.sourceKind or "unknown",
                sourceText = fr.sourceText,
            }
            registerRecord(rec)
        end
    end

    -- 1. Aus C_TradeSkillUI erfasste Rezepte einmischen
    for spellId, cr in pairs(DinoRezeptfortschrittDB.clientRecipes or {}) do
        if cr and cr.profId and ns.PROF_BY_ID[cr.profId] and cr.name then
            local titleKey = tostring(cr.profId) .. ":" .. ns.NormalizeRecipeTitle(cr.name)
            local existing = bySpellId[spellId] or (cr.itemId and byItemId[cr.itemId]) or byTitle[titleKey]
            if existing then
                existing.spellId    = existing.spellId or spellId
                existing.clientName = cr.name
                existing.icon       = existing.icon or cr.icon
                existing.sourceText = cr.sourceText or existing.sourceText
                if (existing.reqSkill or 0) <= 0 and cr.reqSkill and cr.reqSkill > 0 then
                    existing.reqSkill = cr.reqSkill
                end
                if existing.sourceKind == "unknown" then
                    if cr.sourceType == 0 or (cr.sourceText and ns.norm(cr.sourceText):find("trainer", 1, true)) or (cr.sourceText and ns.norm(cr.sourceText):find("lehrer", 1, true)) then
                        existing.sourceKind = "trainer"
                    end
                end
                bySpellId[spellId] = existing
            else
                local srcKind = "trainer"
                if cr.itemId and cr.itemId > 0 then srcKind = "unknown" end
                if cr.sourceText then
                    local sn = ns.norm(cr.sourceText)
                    if sn:find("vendor", 1, true) or sn:find("händler", 1, true) or sn:find("haendler", 1, true) then
                        srcKind = "vendor"
                    elseif sn:find("quest", 1, true) then
                        srcKind = "quest"
                    elseif sn:find("drop", 1, true) or sn:find("welt", 1, true) or sn:find("world", 1, true) or sn:find("boss", 1, true) then
                        srcKind = "drop"
                    end
                end
                local rec = {
                    key        = "S:" .. tostring(spellId),
                    name       = cr.name,
                    normName   = ns.norm(cr.name),
                    normTitle  = ns.NormalizeRecipeTitle(cr.name),
                    profId     = cr.profId,
                    spellId    = spellId,
                    itemId     = cr.itemId,
                    reqSkill   = cr.reqSkill or 0,
                    category   = cr.category,
                    icon       = cr.icon or ns.GetSpellIconSafe(spellId) or ns.PROF_BY_ID[cr.profId].icon,
                    sourceKind = srcKind,
                    sourceText = cr.sourceText,
                }
                registerRecord(rec)
            end
        end
    end

    -- 2. Aus besuchten Berufslehrern erfasste Rezepte einmischen
    for tKey, tr in pairs(DinoRezeptfortschrittDB.trainerCache or {}) do
        if tr and tr.profId and ns.PROF_BY_ID[tr.profId] and tr.name then
            local titleKey = tostring(tr.profId) .. ":" .. ns.NormalizeRecipeTitle(tr.name)
            local existing = byTitle[titleKey]
            if existing then
                existing.trainerInfo = tr
                if (existing.reqSkill or 0) <= 0 and (tr.reqSkill or 0) > 0 then
                    existing.reqSkill = tr.reqSkill
                end
                if existing.sourceKind == "unknown" then
                    existing.sourceKind = "trainer"
                end
            else
                local rec = {
                    key         = "T:" .. titleKey,
                    name        = tr.name,
                    normName    = ns.norm(tr.name),
                    normTitle   = ns.NormalizeRecipeTitle(tr.name),
                    profId      = tr.profId,
                    reqSkill    = tr.reqSkill or 0,
                    icon        = ns.PROF_BY_ID[tr.profId].icon,
                    sourceKind  = "trainer",
                    trainerInfo = tr,
                }
                registerRecord(rec)
            end
        end
    end

    for _, list in pairs(ns.recipesByProf) do
        table.sort(list, function(a, b)
            if (a.reqSkill or 0) ~= (b.reqSkill or 0) then return (a.reqSkill or 0) < (b.reqSkill or 0) end
            return a.name < b.name
        end)
    end
end

-- ------------------------------------------------------------------ Haupt-Scanner über QuestieDB ItemDB
function ns.StartScanner()
    if ns.Hub and ns.Hub.IsModuleEnabled and not ns.Hub.IsModuleEnabled("rezepte") then return end
    if ns.scannerStarted or ns.scannerReady then return end
    ns.scannerStarted = true

    QuestieDB          = safeImport("QuestieDB")
    ZoneDB             = safeImport("ZoneDB")
    QuestieProfessions = safeImport("QuestieProfessions")

    if not QuestieDB or not QuestieDB.QueryItemSingle then
        ns.scannerStarted = false
        ns.After(2.0, ns.StartScanner)
        return
    end

    local pointers = QuestieDB.ItemPointers
    if type(pointers) ~= "table" and LibQuestieDB and LibQuestieDB.Item and LibQuestieDB.Item.GetAllIds then
        local ok, a, b = pcall(LibQuestieDB.Item.GetAllIds, true)
        if ok then
            pointers = (type(b) == "table" and b) or (type(a) == "table" and a) or nil
        end
    end
    if type(pointers) ~= "table" or next(pointers) == nil then
        ns.scannerStarted = false
        ns.After(2.0, ns.StartScanner)
        return
    end

    local idList = {}
    for iid in pairs(pointers) do
        if type(iid) == "number" and iid > 0 then
            idList[#idList + 1] = iid
        end
    end
    table.sort(idList)

    wipe(ns.recipes)
    wipe(ns.recipesByKey)
    wipe(ns.recipesByProf)
    wipe(bySpellId)
    wipe(byItemId)
    wipe(byTitle)
    wipe(mapCache)

    ns.scanTotal    = #idList
    ns.scanProgress = 0

    local QueryItem = QuestieDB.QueryItemSingle
    local cursor    = 1
    local CHUNK     = 450

    local ticker
    ticker = C_Timer.NewTicker(0.01, function()
        local stopIdx = math.min(#idList, cursor + CHUNK - 1)
        for i = cursor, stopIdx do
            local iid = idList[i]
            local cls = QueryItem(iid, "class")
            local sub = QueryItem(iid, "subClass")
            local teachesSpell = QueryItem(iid, "teachesSpell")
            local name = QueryItem(iid, "name")

            if type(name) == "string" and name ~= "" then
                local isRecipeItem = (cls == 9) or (teachesSpell and teachesSpell > 0 and isRecipePrefixName(name))
                if isRecipeItem then
                    local profId = resolveItemProfession(sub, name)
                    if profId and ns.PROF_BY_ID[profId] then
                        local vendors      = QueryItem(iid, "vendors")
                        local npcDrops     = QueryItem(iid, "npcDrops")
                        local objectDrops  = QueryItem(iid, "objectDrops")
                        local itemDrops    = QueryItem(iid, "itemDrops")
                        local questRewards = QueryItem(iid, "questRewards")

                        local hasVend = type(vendors) == "table" and #vendors > 0
                        local hasNpc  = type(npcDrops) == "table" and #npcDrops > 0
                        local hasObj  = type(objectDrops) == "table" and #objectDrops > 0
                        local hasCont = type(itemDrops) == "table" and #itemDrops > 0
                        local hasQst  = type(questRewards) == "table" and #questRewards > 0

                        local bestRate = nil
                        if hasNpc and QuestieDB.GetItemDroprate then
                            for k = 1, math.min(#npcDrops, 15) do
                                local dr = QuestieDB.GetItemDroprate(iid, npcDrops[k])
                                local rVal = type(dr) == "table" and dr[1] or nil
                                if type(rVal) == "number" and rVal > 0 and (not bestRate or rVal > bestRate) then
                                    bestRate = rVal
                                end
                            end
                        end

                        local srcKind = "unknown"
                        if hasVend then srcKind = "vendor"
                        elseif hasQst then srcKind = "quest"
                        elseif hasNpc or hasObj or hasCont then srcKind = "drop"
                        end

                        local rec = {
                            key          = "I:" .. tostring(iid),
                            itemId       = iid,
                            spellId      = (teachesSpell and teachesSpell > 0) and teachesSpell or nil,
                            name         = name,
                            normName     = ns.norm(name),
                            normTitle    = ns.NormalizeRecipeTitle(name),
                            profId       = profId,
                            reqSkill     = 0,
                            reqLevel     = QueryItem(iid, "requiredLevel") or 0,
                            icon         = ns.GetItemIconSafe(iid),
                            sourceKind   = srcKind,
                            vendors      = hasVend and vendors or nil,
                            npcDrops     = hasNpc and npcDrops or nil,
                            objectDrops  = hasObj and objectDrops or nil,
                            itemDrops    = hasCont and itemDrops or nil,
                            questRewards = hasQst and questRewards or nil,
                            bestDropRate = bestRate,
                        }
                        registerRecord(rec)
                    end
                end
            end
        end

        ns.scanProgress = stopIdx
        cursor = stopIdx + 1

        if cursor > #idList then
            ticker:Cancel()
            ns.MergeDynamicCaches()
            ns.scannerReady = true
            ns.InvalidateStats()
            if ns.RefreshUI then ns.RefreshUI() end
            if ns.UpdateMinimapTooltip then ns.UpdateMinimapTooltip() end
        elseif ns.IsUIShown and ns.IsUIShown() and ns.RefreshUI then
            ns.RefreshUI()
        end
    end)
end

-- ------------------------------------------------------------------ Status & Fortschritts-Statistik
local statsCache = {}

function ns.InvalidateStats()
    wipe(statsCache)
end

function ns.GetRecipeStatus(rec)
    if not rec then return "missing" end
    local cdb = DinoRezeptfortschrittCharDB
    if rec.spellId and rec.spellId > 0 then
        if (IsSpellKnown and IsSpellKnown(rec.spellId)) or (IsPlayerSpell and IsPlayerSpell(rec.spellId)) then
            return "learned"
        end
        if cdb and cdb.learnedSpells and cdb.learnedSpells[rec.spellId] then
            return "learned"
        end
    end
    if type(rec.spellNames) == "table" then
        for i = 1, #rec.spellNames do
            local sn = rec.spellNames[i]
            if C_Spell and C_Spell.GetSpellInfo then
                local okS, sInfo = pcall(C_Spell.GetSpellInfo, sn)
                if okS and type(sInfo) == "table" and sInfo.spellID and ((IsSpellKnown and IsSpellKnown(sInfo.spellID)) or (IsPlayerSpell and IsPlayerSpell(sInfo.spellID))) then
                    return "learned"
                end
            elseif GetSpellInfo then
                local _, _, _, _, _, _, sid = GetSpellInfo(sn)
                if sid and ((IsSpellKnown and IsSpellKnown(sid)) or (IsPlayerSpell and IsPlayerSpell(sid))) then
                    return "learned"
                end
            end
        end
    end
    if cdb and cdb.learnedNames and rec.profId then
        local tKey = tostring(rec.profId) .. ":" .. (rec.normTitle or ns.NormalizeRecipeTitle(rec.name))
        if cdb.learnedNames[tKey] then
            return "learned"
        end
        if rec.itemId and C_Item and C_Item.GetItemNameByID then
            local locName = C_Item.GetItemNameByID(rec.itemId)
            if type(locName) == "string" and locName ~= "" then
                local lKey = tostring(rec.profId) .. ":" .. ns.NormalizeRecipeTitle(locName)
                if cdb.learnedNames[lKey] then
                    return "learned"
                end
            end
        end
    end
    if cdb and cdb.manualDone and cdb.manualDone[rec.key] then
        return "learned"
    end

    local pInfo = ns.playerProfs and ns.playerProfs[rec.profId]
    if pInfo and (pInfo.rank or 0) >= (rec.reqSkill or 0) then
        return "learnable"
    end
    return "missing"
end

function ns.GetRecipeSummary(onlyLearnedProfs)
    local modeKey = onlyLearnedProfs and "mine" or "all"
    if statsCache[modeKey] then return statsCache[modeKey] end

    local byProf = {}
    local totalDone, totalAll, profsComplete, profsTotal = 0, 0, 0, 0

    for i = 1, #ns.PROFESSIONS do
        local p = ns.PROFESSIONS[i]
        local hasProf = (ns.playerProfs and ns.playerProfs[p.id] ~= nil)
        if (not onlyLearnedProfs) or hasProf then
            local list = ns.recipesByProf[p.id] or {}
            local done, learnable, total = 0, 0, #list
            for j = 1, total do
                local st = ns.GetRecipeStatus(list[j])
                if st == "learned" then
                    done = done + 1
                elseif st == "learnable" then
                    learnable = learnable + 1
                end
            end
            byProf[p.id] = {
                id        = p.id,
                done      = done,
                learnable = learnable,
                missing   = total - done,
                total     = total,
                hasProf   = hasProf,
                rank      = hasProf and (ns.playerProfs[p.id].rank or 0) or 0,
                maxRank   = hasProf and (ns.playerProfs[p.id].maxRank or 300) or 300,
                isGather  = p.isGathering and true or false,
            }
            if total > 0 then
                profsTotal = profsTotal + 1
                if done >= total then profsComplete = profsComplete + 1 end
            end
            totalDone = totalDone + done
            totalAll  = totalAll  + total
        end
    end

    local res = {
        done          = totalDone,
        total         = totalAll,
        missing       = math.max(0, totalAll - totalDone),
        profsComplete = profsComplete,
        profsTotal    = profsTotal,
        byProf        = byProf,
    }
    statsCache[modeKey] = res
    return res
end
