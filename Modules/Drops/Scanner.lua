-- Dino_DropTracker · Scanner: QuestieDB Items, Mob-Drops (vorwärts & rückwärts), Objekte, Händler & Koordinaten
-- Ausschließlich lesender Zugriff auf Questie / QuestieDB!
local _, _m = ...
local ns = _m.Drops

ns.scannerStarted = false
ns.scannerReady   = false
ns.scanProgress   = 0
ns.scanTotal      = 0

ns.itemList   = {} -- Array von Item-Records (alle Items mit Name)
ns.itemsById  = {} -- [itemId] = Item-Record
ns.mobDrops   = {} -- [npcId] = { itemId, ... } (Rückwärts-Index: was droppt ein Mob?)
ns.mobCache   = {} -- [npcId] = { id, name, normName, minLevel, maxLevel, dropCount }

local QuestieDB, ZoneDB
local npcNameCache, objNameCache = {}, {}

local FOREVER_ZONE_OVERRIDES = {
    [16606] = { name = "Dunkelspeerinseln",   uiMapId = 1970 },
    [16908] = { name = "Südküstenpass",       uiMapId = 2033 },
    [16919] = { name = "Die Halle der Thane", uiMapId = 2022 },
}

-- Bekannte Farm-Materialien vorab anfordern, damit der deutsche Client-Name sofort im Cache liegt
local PRELOAD_FARM_ITEMS = {
    12803, -- Essenz des Lebens
    7078,  -- Essenz des Feuers
    7080,  -- Essenz des Wassers
    7082,  -- Essenz der Luft
    7076,  -- Essenz der Erde
    12808, -- Essenz des Untods
    12811, -- Gerechtigkeitskugel
    13468, -- Schwarzer Lotus
    12363, -- Arkankristall
    14256, -- Teufelsstoff
    14047, -- Runenstoff
    12820, -- Feuerwasser der Winterfelle
    12804, -- Mächtige Mojo
    12809, -- Wächterstein
    13463, -- Traumblatt
    13464, -- Goldener Sansam
    13465, -- Bergsilberweisling
    13466, -- Pestblüte
    13467, -- Eiskappe
    7075,  -- Kern der Erde
    7077,  -- Herz des Feuers
    7079,  -- Kugel des Wassers
    7081,  -- Atem des Windes
    12810, -- Verzaubertes Leder / etc.
    8170,  -- Unverwüstliches Leder
    15416, -- Schwarze Drachenschuppe
    15414, -- Rote Drachenschuppe
    15415, -- Blaue Drachenschuppe
    15412, -- Grüne Drachenschuppe
    12662, -- Dämonische Rune
    12938, -- Blut von Helden
    11370, -- Dunkeleisenerz
    10620, -- Thoriumerz
    12361, -- Blauer Saphir
    12364, -- Riesensmaragd
    12800, -- Azerothianischer Diamant
    12799, -- Großer Opal
    7912,  -- Solider Stein
    12365, -- Verdichteter Stein
}

-- ------------------------------------------------------------------ Modul-Import & Basis-Helfer
local function safeImport(name)
    if not QuestieLoader or type(QuestieLoader.ImportModule) ~= "function" then return nil end
    local ok, mod = pcall(QuestieLoader.ImportModule, QuestieLoader, name)
    return ok and mod or nil
end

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
        local ok, n = pcall(C_Map.GetAreaInfo, zoneId)
        if ok and type(n) == "string" and n ~= "" then return n end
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

function ns.IsZoneDungeon(zoneId)
    if not zoneId or not ZoneDB or not ZoneDB.GetDungeonLocation then return false end
    local ok, loc = pcall(ZoneDB.GetDungeonLocation, ZoneDB, zoneId)
    return ok and type(loc) == "table" and #loc > 0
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

-- Extrahiert beste Zone + alle Spawn-Koordinaten aus QuestieDB spawns-Tabelle
-- spawns = { [zoneId] = { {x, y}, {x, y}, ... }, ... }
local function extractSpawnInfo(spawns, fallbackZoneId)
    local bestZone, bestCoords, bestCount = nil, nil, 0
    local zoneList = {}

    if type(spawns) == "table" then
        for zId, coords in pairs(spawns) do
            if type(zId) == "number" and type(coords) == "table" and #coords > 0 then
                local valid = {}
                for i = 1, #coords do
                    local c = coords[i]
                    if type(c) == "table" and type(c[1]) == "number" and type(c[2]) == "number" then
                        if c[1] > 0 and c[2] > 0 and c[1] <= 100 and c[2] <= 100 then
                            valid[#valid + 1] = { x = c[1], y = c[2] }
                        end
                    end
                end
                if #valid > 0 then
                    local uiMapId = ns.GetUiMapIdForZone(zId)
                    zoneList[#zoneList + 1] = {
                        zoneId   = zId,
                        zoneName = ns.GetZoneName(zId),
                        uiMapId  = uiMapId,
                        coords   = valid,
                        count    = #valid,
                        dungeon  = ns.IsZoneDungeon(zId),
                    }
                    if #valid > bestCount or (#valid == bestCount and uiMapId and not (bestZone and ns.GetUiMapIdForZone(bestZone))) then
                        bestCount  = #valid
                        bestZone   = zId
                        bestCoords = valid
                    end
                end
            end
        end
    end

    table.sort(zoneList, function(a, b)
        if a.count ~= b.count then return a.count > b.count end
        return a.zoneName < b.zoneName
    end)

    if not bestZone and fallbackZoneId and fallbackZoneId > 0 then
        bestZone = fallbackZoneId
    end

    local x, y
    if bestCoords and bestCoords[1] then
        x, y = bestCoords[1].x, bestCoords[1].y
    end

    return {
        zoneId   = bestZone,
        zoneName = bestZone and ns.GetZoneName(bestZone) or "Unbekannt",
        uiMapId  = bestZone and ns.GetUiMapIdForZone(bestZone) or nil,
        x        = x,
        y        = y,
        coords   = bestCoords or {},
        zones    = zoneList,
        dungeon  = bestZone and ns.IsZoneDungeon(bestZone) or false,
    }
end

local function getDropRatePercent(itemId, npcId)
    if not QuestieDB or type(QuestieDB.GetItemDroprate) ~= "function" then return nil end
    local ok, dr = pcall(QuestieDB.GetItemDroprate, itemId, npcId)
    if not ok then
        ok, dr = pcall(QuestieDB.GetItemDroprate, QuestieDB, itemId, npcId)
    end
    if ok and type(dr) == "table" and tonumber(dr[1]) then
        return tonumber(dr[1])
    elseif ok and type(dr) == "number" then
        return dr
    end
    return nil
end

local function hasEntries(t)
    return type(t) == "table" and #t > 0
end

local function getLocalizedItemNameCached(itemId, fallbackName)
    local loc = ns.GetItemNameSafe(itemId)
    if loc and loc ~= "" then return loc end
    return fallbackName or ("Item #" .. tostring(itemId))
end

local function preloadFarmItems()
    if C_Item and C_Item.RequestLoadItemDataByID then
        for i = 1, #PRELOAD_FARM_ITEMS do
            pcall(C_Item.RequestLoadItemDataByID, PRELOAD_FARM_ITEMS[i])
        end
    end
end

-- ------------------------------------------------------------------ Haupt-Scanner über QuestieDB ItemDB
function ns.StartScanner()
    if ns.Hub and ns.Hub.IsModuleEnabled and not ns.Hub.IsModuleEnabled("drops") then return end
    if ns.scannerStarted or ns.scannerReady then return end
    ns.scannerStarted = true

    QuestieDB = safeImport("QuestieDB")
    ZoneDB    = safeImport("ZoneDB")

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

    preloadFarmItems()

    local ids = {}
    for id in pairs(pointers) do
        if type(id) == "number" then ids[#ids + 1] = id end
    end
    table.sort(ids)

    ns.scanTotal    = #ids
    ns.scanProgress = 0
    ns.itemList     = {}
    ns.itemsById    = {}
    ns.mobDrops     = {}
    ns.mobCache     = {}

    local idx = 1
    local BATCH = 650

    local ticker
    local function step()
        local stop = math.min(idx + BATCH - 1, #ids)
        local qItem = QuestieDB.QueryItemSingle
        for i = idx, stop do
            local itemId = ids[i]
            local name = qItem(itemId, "name")
            if type(name) == "string" and name ~= "" then
                local npcDrops  = qItem(itemId, "npcDrops")
                local objDrops  = qItem(itemId, "objectDrops")
                local itemDrops = qItem(itemId, "itemDrops")
                local vendors   = qItem(itemId, "vendors")

                local npcCount  = hasEntries(npcDrops) and #npcDrops or 0
                local objCount  = hasEntries(objDrops) and #objDrops or 0
                local contCount = hasEntries(itemDrops) and #itemDrops or 0
                local vendCount = hasEntries(vendors) and #vendors or 0

                local locName = ns.GetItemNameSafe(itemId)
                local rec = {
                    id           = itemId,
                    enName       = name,
                    name         = locName or name,
                    normEn       = ns.norm(name),
                    normLoc      = locName and ns.norm(locName) or nil,
                    npcCount     = npcCount,
                    objCount     = objCount,
                    contCount    = contCount,
                    vendCount    = vendCount,
                    hasAnySource = (npcCount + objCount + contCount + vendCount) > 0,
                }
                ns.itemList[#ns.itemList + 1] = rec
                ns.itemsById[itemId] = rec

                -- Rückwärts-Index für Mob-Suche: [npcId] -> { itemId, ... }
                if npcCount > 0 then
                    for j = 1, npcCount do
                        local npcId = npcDrops[j]
                        if type(npcId) == "number" then
                            local list = ns.mobDrops[npcId]
                            if not list then
                                list = {}
                                ns.mobDrops[npcId] = list
                            end
                            list[#list + 1] = itemId
                        end
                    end
                end
            end
        end

        idx = stop + 1
        ns.scanProgress = stop
        if ns.OnScanProgress then ns.OnScanProgress(ns.scanProgress, ns.scanTotal) end

        if idx > #ids then
            if ticker and ticker.Cancel then ticker:Cancel() end
            ns.scannerReady = true
            ns.Print(string.format("Datenbank bereit: %d Items & Drops indexiert. (/ddt)", #ns.itemList))
            if ns.OnScannerReady then ns.OnScannerReady() end
        end
    end

    if C_Timer and C_Timer.NewTicker then
        ticker = C_Timer.NewTicker(0.02, step)
    else
        while idx <= #ids do step() end
    end
end

-- ------------------------------------------------------------------ Item-Suche
function ns.EnsureItemLocalized(rec)
    if not rec then return end
    if not rec.normLoc then
        local loc = ns.GetItemNameSafe(rec.id)
        if loc and loc ~= "" then
            rec.name    = loc
            rec.normLoc = ns.norm(loc)
        end
    end
end

function ns.SearchItems(query, onlyWithDrops, limit)
    limit = limit or 60
    local q = ns.norm(query or "")
    local stripped = (query or ""):gsub("^#", "")
    local qNum = tonumber(stripped)
    local results = {}

    if qNum and ns.itemsById[qNum] then
        local rec = ns.itemsById[qNum]
        ns.EnsureItemLocalized(rec)
        return { rec }
    end

    -- Bei leerer Suche: bekannte Farm-Materialien mit Drops zuerst zeigen
    if q == "" then
        for i = 1, #PRELOAD_FARM_ITEMS do
            local rec = ns.itemsById[PRELOAD_FARM_ITEMS[i]]
            if rec and (not onlyWithDrops or rec.hasAnySource) then
                ns.EnsureItemLocalized(rec)
                results[#results + 1] = rec
            end
        end
        return results
    end

    local scored = {}
    for i = 1, #ns.itemList do
        local rec = ns.itemList[i]
        if (not onlyWithDrops) or rec.npcCount > 0 or rec.objCount > 0 or rec.contCount > 0 then
            if not rec.normLoc then
                local loc = ns.GetItemNameSafe(rec.id)
                if loc and loc ~= "" then
                    rec.name    = loc
                    rec.normLoc = ns.norm(loc)
                end
            end

            local score = nil
            local nLoc = rec.normLoc
            local nEn  = rec.normEn
            if nLoc and nLoc == q then
                score = 1
            elseif nEn == q then
                score = 2
            elseif nLoc and nLoc:sub(1, #q) == q then
                score = 3
            elseif nEn:sub(1, #q) == q then
                score = 4
            elseif nLoc and nLoc:find(q, 1, true) then
                score = 5
            elseif nEn:find(q, 1, true) then
                score = 6
            end

            if score then
                -- Items mit echten Mob-Drops leicht bevorzugen
                if rec.npcCount > 0 then score = score - 0.3 end
                if ns.GetBagCount(rec.id) > 0 then score = score - 0.1 end
                scored[#scored + 1] = { rec = rec, score = score }
            end
        end
    end

    table.sort(scored, function(a, b)
        if a.score ~= b.score then return a.score < b.score end
        if a.rec.npcCount ~= b.rec.npcCount then return a.rec.npcCount > b.rec.npcCount end
        return (a.rec.name or "") < (b.rec.name or "")
    end)

    for i = 1, math.min(#scored, limit) do
        results[i] = scored[i].rec
    end
    return results
end

-- ------------------------------------------------------------------ Quellen für ein Item (Mobs, Objekte, Händler, Kisten)
function ns.GetItemSources(itemId)
    local out = { npcs = {}, objects = {}, vendors = {}, containers = {} }
    if not itemId or not QuestieDB or not QuestieDB.QueryItemSingle then return out end

    local qItem = QuestieDB.QueryItemSingle
    local qNpc  = QuestieDB.QueryNPCSingle
    local qObj  = QuestieDB.QueryObjectSingle
    local faction = UnitFactionGroup and UnitFactionGroup("player") or nil

    local npcDrops = qItem(itemId, "npcDrops")
    if hasEntries(npcDrops) and qNpc then
        for i = 1, math.min(#npcDrops, 120) do
            local npcId = npcDrops[i]
            if type(npcId) == "number" then
                local name = ns.GetNpcName(npcId) or ("NPC #" .. npcId)
                local minL = qNpc(npcId, "minLevel") or 0
                local maxL = qNpc(npcId, "maxLevel") or minL
                local spawns = qNpc(npcId, "spawns")
                local zoneID = qNpc(npcId, "zoneID")
                local loc = extractSpawnInfo(spawns, zoneID)
                local rate = getDropRatePercent(itemId, npcId)

                out.npcs[#out.npcs + 1] = {
                    kind     = "npc",
                    id       = npcId,
                    name     = name,
                    minLevel = minL,
                    maxLevel = maxL,
                    dropRate = rate,
                    zoneId   = loc.zoneId,
                    zoneName = loc.zoneName,
                    uiMapId  = loc.uiMapId,
                    x        = loc.x,
                    y        = loc.y,
                    coords   = loc.coords,
                    zones    = loc.zones,
                    dungeon  = loc.dungeon,
                }
            end
        end
        table.sort(out.npcs, function(a, b)
            local ra, rb = a.dropRate or -1, b.dropRate or -1
            if ra ~= rb then return ra > rb end
            if #a.coords ~= #b.coords then return #a.coords > #b.coords end
            return a.name < b.name
        end)
    end

    local objDrops = qItem(itemId, "objectDrops")
    if hasEntries(objDrops) and qObj then
        for i = 1, math.min(#objDrops, 60) do
            local objId = objDrops[i]
            if type(objId) == "number" then
                local name = ns.GetObjectName(objId) or ("Objekt #" .. objId)
                local spawns = qObj(objId, "spawns")
                local zoneID = qObj(objId, "zoneID")
                local loc = extractSpawnInfo(spawns, zoneID)
                out.objects[#out.objects + 1] = {
                    kind     = "object",
                    id       = objId,
                    name     = name,
                    zoneId   = loc.zoneId,
                    zoneName = loc.zoneName,
                    uiMapId  = loc.uiMapId,
                    x        = loc.x,
                    y        = loc.y,
                    coords   = loc.coords,
                    zones    = loc.zones,
                    dungeon  = loc.dungeon,
                }
            end
        end
        table.sort(out.objects, function(a, b)
            if #a.coords ~= #b.coords then return #a.coords > #b.coords end
            return a.name < b.name
        end)
    end

    local vendors = qItem(itemId, "vendors")
    if hasEntries(vendors) and qNpc then
        for i = 1, math.min(#vendors, 60) do
            local npcId = vendors[i]
            if type(npcId) == "number" and isNpcFriendly(npcId, faction) then
                local name = ns.GetNpcName(npcId) or ("Händler #" .. npcId)
                local spawns = qNpc(npcId, "spawns")
                local zoneID = qNpc(npcId, "zoneID")
                local loc = extractSpawnInfo(spawns, zoneID)
                out.vendors[#out.vendors + 1] = {
                    kind     = "vendor",
                    id       = npcId,
                    name     = name,
                    zoneId   = loc.zoneId,
                    zoneName = loc.zoneName,
                    uiMapId  = loc.uiMapId,
                    x        = loc.x,
                    y        = loc.y,
                    coords   = loc.coords,
                    zones    = loc.zones,
                    dungeon  = loc.dungeon,
                }
            end
        end
        table.sort(out.vendors, function(a, b)
            if a.zoneName ~= b.zoneName then return a.zoneName < b.zoneName end
            return a.name < b.name
        end)
    end

    local itemDrops = qItem(itemId, "itemDrops")
    if hasEntries(itemDrops) then
        for i = 1, math.min(#itemDrops, 40) do
            local cid = itemDrops[i]
            if type(cid) == "number" then
                local cRec = ns.itemsById[cid]
                local name = getLocalizedItemNameCached(cid, cRec and cRec.enName)
                out.containers[#out.containers + 1] = {
                    kind = "container",
                    id   = cid,
                    name = name,
                }
            end
        end
    end

    return out
end

-- Sammelt für ein Item die besten Spawn-Pins einer Zone (für 1-Klick "Alle auf Karte" / Tracking-Karte)
function ns.GetBestMapPinsForItem(itemId, preferredZoneId)
    local src = ns.GetItemSources(itemId)
    local itemName = getLocalizedItemNameCached(itemId, ns.itemsById[itemId] and ns.itemsById[itemId].enName)

    -- Zonen nach Summe aus (DropRate * SpawnCount) bewerten
    local zoneScore = {}
    local zoneMeta  = {}
    local function addEntry(e)
        if not e.zones then return end
        for i = 1, #e.zones do
            local z = e.zones[i]
            if z.uiMapId and z.uiMapId > 0 then
                local sc = (e.dropRate or 5) * math.min(#z.coords, 20)
                if e.kind == "object" then sc = math.min(#z.coords, 25) * 4 end
                zoneScore[z.zoneId] = (zoneScore[z.zoneId] or 0) + sc
                zoneMeta[z.zoneId]  = z
            end
        end
    end

    for i = 1, math.min(#src.npcs, 40) do addEntry(src.npcs[i]) end
    for i = 1, math.min(#src.objects, 20) do addEntry(src.objects[i]) end

    local bestZoneId = preferredZoneId
    if not bestZoneId or not zoneMeta[bestZoneId] then
        local bestScore = -1
        for zId, sc in pairs(zoneScore) do
            if sc > bestScore then
                bestScore  = sc
                bestZoneId = zId
            end
        end
    end
    if not bestZoneId or not zoneMeta[bestZoneId] then return nil end

    local uiMapId  = zoneMeta[bestZoneId].uiMapId
    local zoneName = zoneMeta[bestZoneId].zoneName
    local pins = {}
    local MAX_PINS = 60

    local function pushCoords(entry)
        if #pins >= MAX_PINS or not entry.zones then return end
        for i = 1, #entry.zones do
            local z = entry.zones[i]
            if z.zoneId == bestZoneId then
                for j = 1, #z.coords do
                    if #pins >= MAX_PINS then break end
                    local c = z.coords[j]
                    pins[#pins + 1] = {
                        x        = c.x,
                        y        = c.y,
                        label    = entry.name,
                        kind     = entry.kind,
                        itemId   = itemId,
                        itemName = itemName,
                        dropRate = entry.dropRate,
                        minLevel = entry.minLevel,
                        maxLevel = entry.maxLevel,
                    }
                end
                break
            end
        end
    end

    for i = 1, math.min(#src.npcs, 15) do pushCoords(src.npcs[i]) end
    if #pins < MAX_PINS then
        for i = 1, math.min(#src.objects, 8) do pushCoords(src.objects[i]) end
    end

    return {
        uiMapId  = uiMapId,
        zoneName = zoneName,
        zoneId   = bestZoneId,
        title    = itemName,
        pins     = pins,
    }
end

-- ------------------------------------------------------------------ Gebiets-Scan für aktive Karte (max. 2 getrackte Items)
function ns.GetCurrentPlayerUiMapId()
    if C_Map and C_Map.GetBestMapForUnit then
        local ok, mId = pcall(C_Map.GetBestMapForUnit, "player")
        if ok and type(mId) == "number" and mId > 0 then return mId end
    end
    if WorldMapFrame and WorldMapFrame:IsShown() and type(WorldMapFrame.GetMapID) == "function" then
        local ok, mId = pcall(WorldMapFrame.GetMapID, WorldMapFrame)
        if ok and type(mId) == "number" and mId > 0 then return mId end
    end
    return nil
end

function ns.GetMapNameByUiMapId(uiMapId)
    if not uiMapId or uiMapId <= 0 then return "Unbekannt" end
    if C_Map and C_Map.GetMapInfo then
        local ok, info = pcall(C_Map.GetMapInfo, uiMapId)
        if ok and type(info) == "table" and type(info.name) == "string" and info.name ~= "" then
            return info.name
        end
    end
    return "Karte #" .. tostring(uiMapId)
end

-- Durchsucht ein konkretes uiMapId-Gebiet danach, ob die Mobs/Objekte der getrackten Items (1-2 Stück) dort spawnen
function ns.ScanZoneForTrackedItems(uiMapId)
    local tracked = ns.GetTrackedList and ns.GetTrackedList() or {}
    local zoneName = ns.GetMapNameByUiMapId(uiMapId)
    if not uiMapId or uiMapId <= 0 or #tracked == 0 or not ns.scannerReady then
        return {
            uiMapId   = uiMapId,
            zoneName  = zoneName,
            totalPins = 0,
            perItem   = {},
            pins      = {},
        }
    end

    local pins = {}
    local perItem = {}
    local MAX_PER_ITEM = 45

    for idx = 1, #tracked do
        local entry = tracked[idx]
        local slot = entry.slot or idx
        local itemId = entry.itemId
        local itemName = getLocalizedItemNameCached(itemId, entry.name or (ns.itemsById[itemId] and ns.itemsById[itemId].enName))
        local src = ns.GetItemSources(itemId)
        local itemPins = 0
        local matchedMobs = {}
        local seenMobs = {}

        local function collect(sourceEntry)
            if itemPins >= MAX_PER_ITEM or not sourceEntry.zones then return end
            for i = 1, #sourceEntry.zones do
                local z = sourceEntry.zones[i]
                if z.uiMapId == uiMapId and z.coords and #z.coords > 0 then
                    if not seenMobs[sourceEntry.name] then
                        seenMobs[sourceEntry.name] = true
                        matchedMobs[#matchedMobs + 1] = sourceEntry.name
                    end
                    for j = 1, #z.coords do
                        if itemPins >= MAX_PER_ITEM then break end
                        local c = z.coords[j]
                        pins[#pins + 1] = {
                            x        = c.x,
                            y        = c.y,
                            label    = sourceEntry.name,
                            kind     = sourceEntry.kind,
                            itemId   = itemId,
                            itemName = itemName,
                            dropRate = sourceEntry.dropRate,
                            minLevel = sourceEntry.minLevel,
                            maxLevel = sourceEntry.maxLevel,
                            slot     = slot,
                        }
                        itemPins = itemPins + 1
                    end
                end
            end
        end

        for i = 1, math.min(#src.npcs, 80) do collect(src.npcs[i]) end
        if itemPins < MAX_PER_ITEM then
            for i = 1, math.min(#src.objects, 30) do collect(src.objects[i]) end
        end

        perItem[#perItem + 1] = {
            itemId   = itemId,
            name     = itemName,
            slot     = slot,
            count    = itemPins,
            mobCount = #matchedMobs,
        }
    end

    return {
        uiMapId   = uiMapId,
        zoneName  = zoneName,
        totalPins = #pins,
        perItem   = perItem,
        pins      = pins,
    }
end

-- ------------------------------------------------------------------ Mob-Suche & Reverse-Lookup (Mob -> Drops)
local function ensureMobInfo(npcId)
    local cached = ns.mobCache[npcId]
    if cached then return cached end
    local qNpc = QuestieDB and QuestieDB.QueryNPCSingle
    local name = ns.GetNpcName(npcId) or ("NPC #" .. tostring(npcId))
    local minL = qNpc and qNpc(npcId, "minLevel") or 0
    local maxL = qNpc and qNpc(npcId, "maxLevel") or minL
    local dropList = ns.mobDrops[npcId]
    local info = {
        id        = npcId,
        name      = name,
        normName  = ns.norm(name),
        minLevel  = minL,
        maxLevel  = maxL,
        dropCount = dropList and #dropList or 0,
    }
    ns.mobCache[npcId] = info
    return info
end

function ns.GetMobLocation(npcId)
    if not npcId or not QuestieDB or not QuestieDB.QueryNPCSingle then return nil end
    local spawns = QuestieDB.QueryNPCSingle(npcId, "spawns")
    local zoneID = QuestieDB.QueryNPCSingle(npcId, "zoneID")
    return extractSpawnInfo(spawns, zoneID)
end

function ns.SearchMobs(query, limit)
    limit = limit or 60
    local q = ns.norm(query or "")
    local stripped = (query or ""):gsub("^#", "")
    local qNum = tonumber(stripped)
    local results = {}

    if qNum and (ns.mobDrops[qNum] or (QuestieDB and QuestieDB.QueryNPCSingle and ns.GetNpcName(qNum))) then
        return { ensureMobInfo(qNum) }
    end

    if q == "" then
        -- Ziel zuerst, falls vorhanden
        local tId = ns.GetTargetNpcId()
        if tId then
            results[#results + 1] = ensureMobInfo(tId)
        end
        return results
    end

    local scored = {}
    for npcId, list in pairs(ns.mobDrops) do
        local info = ensureMobInfo(npcId)
        local n = info.normName
        local score = nil
        if n == q then
            score = 1
        elseif n:sub(1, #q) == q then
            score = 2
        elseif n:find(q, 1, true) then
            score = 3
        end
        if score then
            scored[#scored + 1] = { info = info, score = score, drops = #list }
        end
    end

    table.sort(scored, function(a, b)
        if a.score ~= b.score then return a.score < b.score end
        if a.drops ~= b.drops then return a.drops > b.drops end
        return a.info.name < b.info.name
    end)

    for i = 1, math.min(#scored, limit) do
        results[i] = scored[i].info
    end
    return results
end

function ns.GetMobDrops(npcId)
    local out = {}
    local list = ns.mobDrops[npcId]
    if not list then return out end
    for i = 1, #list do
        local itemId = list[i]
        local rec = ns.itemsById[itemId]
        local name = getLocalizedItemNameCached(itemId, rec and rec.enName)
        local rate = getDropRatePercent(itemId, npcId)
        out[#out + 1] = {
            itemId   = itemId,
            name     = name,
            dropRate = rate,
            icon     = ns.GetItemIconSafe(itemId),
            quality  = ns.GetItemQualitySafe(itemId),
            bagCount = ns.GetBagCount(itemId),
        }
    end
    table.sort(out, function(a, b)
        local ra, rb = a.dropRate or -1, b.dropRate or -1
        if ra ~= rb then return ra > rb end
        return a.name < b.name
    end)
    return out
end
