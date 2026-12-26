-- Dino_Questfortschritt · Kern: Speicher (Allianz & Horde getrennt), Rassen-/Klassenerkennung & WoW-Forever-Sync
-- Greift ausschließlich lesend auf Questie / QuestieDB zu – verändert keinerlei Questie-Dateien oder -Tabellen.
local ADDON, _m = ...
local ns = _m.Quests
ns.ADDON = ADDON
ns.VERSION = "1.16.12"
ns.MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"
ns.DINO_ICON = ns.MEDIA .. "dino"

-- Echte WoW-Textur-Icons (keine fehlenden Unicode-Zeichen)
ns.CHECK         = "|TInterface\\RaidFrame\\ReadyCheck-Ready:14:14:0:0|t"
ns.CROSS         = "|TInterface\\RaidFrame\\ReadyCheck-NotReady:14:14:0:0|t"
ns.ACTIVE_ICON   = "|TInterface\\RaidFrame\\ReadyCheck-Waiting:14:14:0:0|t"
ns.CHECK_SMALL   = "|TInterface\\RaidFrame\\ReadyCheck-Ready:12:12:0:0|t"
ns.CROSS_SMALL   = "|TInterface\\RaidFrame\\ReadyCheck-NotReady:12:12:0:0|t"
ns.ICON_ALLIANCE = "|TInterface\\TargetingFrame\\UI-PVP-Alliance:16:16:0:0:64:64:0:38:0:38|t"
ns.ICON_HORDE    = "|TInterface\\TargetingFrame\\UI-PVP-Horde:16:16:0:0:64:64:0:38:0:38|t"
ns.TROPHY_ICON   = "Interface\\Icons\\INV_Misc_Trophy_Argent"
ns.ICON_TROPHY   = "|TInterface\\Icons\\INV_Misc_Trophy_Argent:13:13:0:0:64:64:5:59:5:59|t"
ns.ICON_DROPS    = "|TInterface\\GossipFrame\\AvailableQuestIcon:13:13:0:0|t"
ns.ICON_DUNGEON  = "|TInterface\\Icons\\INV_Misc_Key_03:13:13:0:0:64:64:5:59:5:59|t"
ns.ICON_MAP      = "|TInterface\\Icons\\INV_Misc_Map_01:13:13:0:0:64:64:5:59:5:59|t"
ns.ICON_REPEAT   = "|TInterface\\GossipFrame\\DailyQuestIcon:13:13:0:0|t"
ns.ICON_BOOK     = "|TInterface\\Icons\\INV_Misc_Book_09:13:13:0:0:64:64:5:59:5:59|t"
ns.ICON_CHARQ    = "|TInterface\\Icons\\INV_Scroll_06:13:13:0:0:64:64:5:59:5:59|t"
ns.ICON_GEAR     = "|TInterface\\Buttons\\UI-OptionsButton:14:14:0:0|t"
ns.ICON_DOT      = "|TInterface\\Common\\Indicator-Gray:10:10:0:0|t"

-- Farbkonstanten
ns.GREEN        = "|cff33ff66"
ns.RED          = "|cffff5555"
ns.CYAN         = "|cff00d8ff"
ns.GOLD         = "|cffffd100"
ns.GREY         = "|cff9d9d9d"
ns.ORANGE       = "|cffff9933"
ns.ALLIANCE_HEX = "|cff4da6ff"
ns.HORDE_HEX    = "|cffff4d4d"

function ns.Print(msg)
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("|cff00d8ffDino's Questfortschritt|r: " .. tostring(msg))
    end
end

function ns.After(sec, fn)
    if C_Timer and C_Timer.After then
        C_Timer.After(sec, fn)
    else
        fn()
    end
end

-- ------------------------------------------------------------------ Text-Normalisierung für Suche (DE/EN)
local ACCENTS = {
    ["ä"] = "a", ["ö"] = "o", ["ü"] = "u", ["Ä"] = "a", ["Ö"] = "o", ["Ü"] = "u", ["ß"] = "ss",
    ["á"] = "a", ["à"] = "a", ["â"] = "a", ["é"] = "e", ["è"] = "e", ["ê"] = "e", ["ë"] = "e",
    ["í"] = "i", ["ì"] = "i", ["î"] = "i", ["ï"] = "i", ["ó"] = "o", ["ò"] = "o", ["ô"] = "o",
    ["ú"] = "u", ["ù"] = "u", ["û"] = "u", ["ñ"] = "n", ["ç"] = "c", ["É"] = "e", ["À"] = "a",
    ["’"] = "'", ["´"] = "'", ["`"] = "'",
}

function ns.norm(s)
    if type(s) ~= "string" then return "" end
    s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    s = s:gsub("[%z\1-\127\194-\244][\128-\191]*", function(c) return ACCENTS[c] or c end)
    s = s:lower():gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
    return s
end

-- 64-Bit-sicherer Bitmasken-Check (wichtig für WoW Forever Skyborne-Bits 2^32 und 2^33!)
function ns.HasBit(mask, bitVal)
    if not mask or mask <= 0 or not bitVal or bitVal <= 0 then
        return false
    end
    return (mask % (bitVal * 2)) >= bitVal
end

-- Fallback-Rassenmasken (falls LibQuestieDB beim allerersten Event noch lädt, inkl. Forever Skyborne 95/96)
local FALLBACK_RACE_MASK_BY_ID = {
    [1]  = 1,          -- Mensch
    [2]  = 2,          -- Orc
    [3]  = 4,          -- Zwerg
    [4]  = 8,          -- Nachtelf
    [5]  = 16,         -- Untoter
    [6]  = 32,         -- Tauren
    [7]  = 64,         -- Gnom
    [8]  = 128,        -- Troll
    [9]  = 256,        -- Goblin
    [10] = 512,        -- Blutelf
    [11] = 1024,       -- Draenei
    [22] = 2097152,    -- Worgen
    [24] = 8388608,    -- Pandaren
    [25] = 16777216,   -- Pandaren (Allianz)
    [26] = 33554432,   -- Pandaren (Horde)
    [95] = 4294967296, -- Skyborne (Allianz, WoW Forever)
    [96] = 8589934592, -- Skyborne (Horde, WoW Forever)
}

function ns.GetItemIconSafe(itemId)
    if not itemId or itemId <= 0 then
        return "Interface\\Icons\\INV_Misc_QuestionMark"
    end
    if C_Item and C_Item.GetItemIconByID then
        local ok, ic = pcall(C_Item.GetItemIconByID, itemId)
        if ok and ic then return ic end
    end
    if GetItemIcon then
        local ok, ic = pcall(GetItemIcon, itemId)
        if ok and ic then return ic end
    end
    return "Interface\\Icons\\INV_Misc_QuestionMark"
end

function ns.FormatPercent(done, total)
    if not total or total <= 0 then return "0.0%" end
    if done >= total then return "100%" end
    local pct = (done * 100) / total
    if pct > 99.9 and done < total then
        pct = 99.9
    end
    return string.format("%.1f%%", pct)
end

function ns.FormatMoney(copper)
    copper = tonumber(copper) or 0
    if copper <= 0 then return nil end
    if GetCoinTextureString then
        local ok, s = pcall(GetCoinTextureString, copper)
        if ok and type(s) == "string" and s ~= "" then
            return s
        end
    end
    local g = math.floor(copper / 10000)
    local s = math.floor((copper % 10000) / 100)
    local c = copper % 100
    local parts = {}
    if g > 0 then parts[#parts + 1] = string.format("|cffffd700%dg|r", g) end
    if s > 0 then parts[#parts + 1] = string.format("|cffc7c7cf%ds|r", s) end
    if c > 0 or #parts == 0 then parts[#parts + 1] = string.format("|cffeda55f%dk|r", c) end
    return table.concat(parts, " ")
end

function ns.GetKnownQuestGold(qid)
    if not qid then return nil end
    if GetQuestLogRewardMoney then
        local ok, money = pcall(GetQuestLogRewardMoney, qid)
        if ok and type(money) == "number" and money > 0 then
            if DinoQuestfortschrittDB and DinoQuestfortschrittDB.goldCache then
                DinoQuestfortschrittDB.goldCache[qid] = money
            end
            return money
        end
    end
    if DinoQuestfortschrittDB and DinoQuestfortschrittDB.goldCache then
        local cached = DinoQuestfortschrittDB.goldCache[qid]
        if type(cached) == "number" and cached > 0 then
            return cached
        end
    end
    return nil
end

function ns.GetFactionLabel(faction)
    if faction == "Alliance" then
        return ns.ALLIANCE_HEX .. "Allianz|r"
    elseif faction == "Horde" then
        return ns.HORDE_HEX .. "Horde|r"
    end
    return ns.GOLD .. "Beide|r"
end

-- ------------------------------------------------------------------ Gespeicherte Daten (Accountweit, Fraktionen getrennt!)
local DEFAULTS = {
    version = 3,
    factions = {
        Alliance = {
            completed       = {},
            manualCompleted = {},
            lastRaceMask    = 0,
            lastClassMask   = 0,
            lastRaceName    = "",
            lastClassName   = "",
            centaurClan     = nil, -- "Gelkis" | "Magram" (automatisch per Ruf/Quests erkannt)
        },
        Horde = {
            completed       = {},
            manualCompleted = {},
            lastRaceMask    = 0,
            lastClassMask   = 0,
            lastRaceName    = "",
            lastClassName   = "",
            centaurClan     = nil, -- "Gelkis" | "Magram"
        },
    },
    chars = {}, -- [Name-Realm] = { name, realm, faction, race, raceMask, class, classMask, level, lastSync, completed = {} }
    goldCache = {}, -- [questId] = copper (automatisch beim Annehmen/Abgeben/im Questlog erfasst)
    settings = {
        hidePvP              = false, -- PvP- & Schlachtfeld-Quests ausblenden
        hideRaids            = true,  -- Raid- / Schlachtzug-Quests standardmäßig ausblenden
        hideBloodsail        = false, -- Blutsegelbukaniere-Quests ausblenden
        hideWeekly           = true,  -- Wöchentliche Quests (z. B. "Her mit dem Geld", Tanaris-Weeklies) aus der 100%-Wertung ausblenden
        hideEnemyZones       = false, -- Gebiete der Gegenfraktion mit wenigen Einzelquests ausblenden (Standard: aus)
        showQuestDrops       = false, -- Quest-Drops-Button standardmäßig deaktiviert
        hideRepeatable       = true,  -- Endlos wiederholbare Ruf-/Abgabe-Quests & Dailies ausblenden
        hideEvents           = true,  -- Saisonale Feiertags-/Weltevent-Quests ausblenden
        countExclusiveAsDone = true,  -- Durch Alternativwahl / Folgequest gesperrte Quests für 100% mitzählen
        autoSwitchFaction    = true,  -- Beim Einloggen automatisch auf die Fraktion des Charakters umschalten
        onlyCurrentChar      = true,  -- Jedes Profil speichert getrennt pro Charakter
        showMapButton        = true,  -- Schnellbutton am Questlog anzeigen
        fontSize             = 2,     -- 1 = Klein, 2 = Normal, 3 = Groß
    },
    minimap = {
        angle = 222,
        hide  = false,
    },
    ui = {
        page               = "summary", -- "summary" | "zone"
        viewFaction        = nil,       -- "Alliance" | "Horde" (Wechsel erfolgt in den Einstellungen)
        selectedZone       = nil,
        navSort            = "name",    -- "name" | "pct" | "level"
        questFilter        = "missing", -- "missing" | "all" | "completed"
        onlyReachableLevel = false,     -- Nur Quests bis zum aktuellen Charakter-Level anzeigen
        dropMode           = "starter", -- "starter" | "objective" | "all"
        dropFilter         = "missing", -- "all" | "missing" | "completed"
        dungeonFilter      = "missing", -- "missing" | "active" | "all" | "completed"
        repeatFilter       = "all",     -- "all" | "rep" | "daily" | "writ" | "gold"
        booksFilter        = "missing", -- "missing" | "all" | "completed"
        charQKind          = "all",     -- "all" | "class" | "profession"
        charQFilter        = "missing", -- "missing" | "all" | "completed"
    },
}

local function applyDefaults(target, defaults)
    for k, v in pairs(defaults) do
        if target[k] == nil then
            if type(v) == "table" then
                local copy = {}
                applyDefaults(copy, v)
                target[k] = copy
            else
                target[k] = v
            end
        elseif type(v) == "table" and type(target[k]) == "table" then
            applyDefaults(target[k], v)
        end
    end
end

local function deepCopyTable(src)
    if type(src) ~= "table" then return src end
    local dst = {}
    for k, v in pairs(src) do
        dst[k] = deepCopyTable(v)
    end
    return dst
end

local charProfileReady = false
local function applyPerCharMigration(surnameKnown)
    local db = DinoQuestfortschrittDB
    local cdb = DinoQuestfortschrittCharDB
    if not db or not cdb or not surnameKnown then return end

    if not cdb.perCharOnlyV4 then
        cdb.perCharOnlyV4 = true
        cdb.ignoredFromSync = nil
        cdb.explicitReset = nil
        cdb.transferredAccountToXariniaElysium = nil
        cdb.perCharOnlyV3 = nil

        -- Vorhandene Charakter-Daten (falls bereits erfasst) in das eigene Charakter-Profil übernehmen
        if ns.playerKey and db.chars and db.chars[ns.playerKey] then
            local oldChar = db.chars[ns.playerKey]
            for qid, v in pairs(oldChar.completed or {}) do
                if v then cdb.completed[qid] = true end
            end
            for qid, v in pairs(oldChar.manualCompleted or {}) do
                if v and not cdb.completed[qid] then cdb.manualCompleted[qid] = true end
            end
            if not cdb.centaurClan and (oldChar.centaurClan == "Gelkis" or oldChar.centaurClan == "Magram") then
                cdb.centaurClan = oldChar.centaurClan
            end
        end

        -- Aktuellen Stand dieses Charakters direkt mit Questie & dem Server abgleichen
        if ns.SyncCompletedQuests then
            ns.SyncCompletedQuests()
        end
    end
end

local function ensureCharProfile(fac, surnameKnown)
    if not DinoQuestfortschrittDB then return end
    local db = DinoQuestfortschrittDB
    DinoQuestfortschrittCharDB = DinoQuestfortschrittCharDB or {}
    local cdb = DinoQuestfortschrittCharDB
    if not charProfileReady then
        cdb.initialized     = true
        cdb.version         = 3
        cdb.completed       = type(cdb.completed) == "table" and cdb.completed or {}
        cdb.manualCompleted = type(cdb.manualCompleted) == "table" and cdb.manualCompleted or {}
        cdb.ignoredFromSync = nil
        cdb.useCharProfile  = true
        cdb.hasCustomProfile = true

        if type(cdb.settings) ~= "table" then
            cdb.settings = deepCopyTable(db.accountSettings or db.settings or DEFAULTS.settings)
        end
        applyDefaults(cdb.settings, DEFAULTS.settings)
        cdb.settings.onlyCurrentChar = true

        if type(cdb.ui) ~= "table" then
            cdb.ui = deepCopyTable(db.accountUi or db.ui or DEFAULTS.ui)
            cdb.ui.viewFaction = nil
        end
        applyDefaults(cdb.ui, DEFAULTS.ui)

        db.settings = cdb.settings
        db.ui       = cdb.ui
        charProfileReady = true
    end

    cdb.name      = (ns.playerName and ns.playerName ~= "" and ns.playerName) or (ns.GetPlayerDisplayName and ns.GetPlayerDisplayName()) or cdb.name or "Unknown"
    cdb.realm     = (GetRealmName and GetRealmName()) or cdb.realm or ""
    cdb.playerKey = ns.playerKey or cdb.playerKey
    if fac == "Alliance" or fac == "Horde" then
        cdb.faction = fac
    end

    applyPerCharMigration(surnameKnown)
end

function ns.IsUsingCharProfile()
    return DinoQuestfortschrittCharDB ~= nil
end

-- Setzt das Profil dieses Charakters zurück (löscht manuelle Häkchen/Zwischenstände) und gleicht direkt neu mit Questie & Server ab
function ns.ResetCharProfileQuests(silent)
    local db = DinoQuestfortschrittDB
    if not db then return end
    ensureCharProfile(ns.playerFaction, false)

    local cdb = DinoQuestfortschrittCharDB
    cdb.useCharProfile = true
    cdb.hasCustomProfile = true
    cdb.explicitReset = nil
    cdb.completed = {}
    cdb.manualCompleted = {}
    cdb.ignoredFromSync = nil

    local charRec = ns.playerKey and db.chars and db.chars[ns.playerKey]
    if charRec then
        charRec.completed = {}
        charRec.manualCompleted = {}
    end

    if ns.SyncCompletedQuests then ns.SyncCompletedQuests() end
    if ns.scannerReady and ns.VerifyAllOpenQuestsDirect then
        ns.VerifyAllOpenQuestsDirect(true)
    end

    local finalCount = 0
    for _, v in pairs(cdb.completed or {}) do
        if v then finalCount = finalCount + 1 end
    end

    if ns.InvalidateStats then ns.InvalidateStats() end
    if ns.RefreshUI then ns.RefreshUI() end
    if ns.UpdateMinimapTooltip then ns.UpdateMinimapTooltip() end

    if not silent then
        local pName = (ns.GetPlayerDisplayName and ns.GetPlayerDisplayName()) or UnitName("player") or "Charakter"
        ns.Print(string.format("Profil von '%s' zurückgesetzt und mit Questie/Server abgeglichen (%d erledigte Quests übernommen).", pName, finalCount))
    end
end

-- Laufzeit-Infos zum aktuellen Spieler (inkl. WoW-Forever-Doppelnamen, Rasse & Klasse!)
ns.playerKey       = nil
ns.playerName      = ""
ns.playerFaction   = "Alliance"
ns.playerRaceName  = ""
ns.playerClassName = ""
ns.playerRaceMask  = 0
ns.playerClassMask = 0
ns.activeQuestLog  = {} -- [questId] = true

function ns.GetPlayerDisplayName()
    local first, second
    if type(UnitNameUnmodified) == "function" then
        first, second = UnitNameUnmodified("player")
    end
    if not first or first == "" then
        if type(UnitFullName) == "function" then
            first, second = UnitFullName("player")
        end
    end
    if (not first or first == "") and UnitName then
        first, second = UnitName("player")
    end
    first = (type(first) == "string" and first ~= "") and first or "Unknown"
    if type(second) == "string" and second ~= "" then
        return first .. " " .. second, first, second
    end
    if type(GetUnitName) == "function" then
        local full = GetUnitName("player", true)
        if type(full) == "string" and full ~= "" and full ~= first then
            local clean = full:gsub("%-", " ")
            return clean, first, ""
        end
    end
    return first, first, ""
end

function ns.UpdatePlayerInfo(isLogin)
    local fullName, firstName, surname = ns.GetPlayerDisplayName()
    local realm = GetRealmName and GetRealmName() or ""
    ns.playerName = fullName
    if realm ~= "" then
        ns.playerKey = fullName .. "-" .. realm
    else
        ns.playerKey = fullName
    end

    local fac = UnitFactionGroup and UnitFactionGroup("player")
    if fac == "Alliance" or fac == "Horde" then
        ns.playerFaction = fac
    end

    local raceName, _, raceId = UnitRace("player")
    ns.playerRaceName = raceName or ""
    if LibQuestieDB and LibQuestieDB.Enum and LibQuestieDB.Enum.raceMaskById and raceId then
        ns.playerRaceMask = LibQuestieDB.Enum.raceMaskById[raceId] or FALLBACK_RACE_MASK_BY_ID[raceId] or 0
    elseif raceId then
        ns.playerRaceMask = FALLBACK_RACE_MASK_BY_ID[raceId] or 0
    end

    local className, classFile, classId = UnitClass("player")
    ns.playerClassName = className or classFile or ""
    if classId and classId > 0 then
        ns.playerClassMask = 2 ^ (classId - 1)
    end

    if DinoQuestfortschrittDB then
        local hasDoubleReady = (surname ~= "") or (not RegionalUniqueNamesEnabled) or (not RegionalUniqueNamesEnabled()) or (not isLogin)
        ensureCharProfile(fac, hasDoubleReady)
        local autoSwitch = DinoQuestfortschrittDB.settings and (DinoQuestfortschrittDB.settings.autoSwitchFaction ~= false)
        if (isLogin and autoSwitch and (fac == "Alliance" or fac == "Horde"))
            or (DinoQuestfortschrittDB.ui.viewFaction ~= "Alliance" and DinoQuestfortschrittDB.ui.viewFaction ~= "Horde")
        then
            DinoQuestfortschrittDB.ui.viewFaction = ns.playerFaction
        end

        if fac == "Alliance" or fac == "Horde" then
            local chars = DinoQuestfortschrittDB.chars
            local legacyKey = firstName .. "-" .. realm
            if legacyKey ~= ns.playerKey and chars[legacyKey] then
                local leg = chars[legacyKey]
                if (not chars[ns.playerKey])
                    and leg.faction == fac
                    and (leg.classMask or 0) == (ns.playerClassMask or 0)
                    and (leg.raceMask or 0) == (ns.playerRaceMask or 0)
                then
                    chars[ns.playerKey] = leg
                    chars[legacyKey] = nil
                end
            end
            local rec = chars[ns.playerKey]
            if not rec then
                rec = { completed = {}, manualCompleted = {} }
                chars[ns.playerKey] = rec
            end
            rec.name            = fullName
            rec.realm           = realm
            rec.faction         = fac
            rec.race            = ns.playerRaceName
            rec.raceMask        = ns.playerRaceMask
            rec.class           = ns.playerClassName
            rec.classMask       = ns.playerClassMask
            rec.level            = UnitLevel("player") or 1
            rec.completed        = rec.completed or {}
            rec.manualCompleted  = rec.manualCompleted or {}
            if DinoQuestfortschrittCharDB then
                for qid, v in pairs(DinoQuestfortschrittCharDB.completed or {}) do
                    if v and not rec.completed[qid] then rec.completed[qid] = true end
                end
            end

            -- Zuletzt gespielte Rasse & Klasse dieser Fraktion merken (auch wenn man später die Fraktionsansicht wechselt)
            local fStore = DinoQuestfortschrittDB.factions[fac]
            if fStore then
                if ns.playerRaceMask > 0 then
                    fStore.lastRaceMask = ns.playerRaceMask
                    fStore.lastRaceName = ns.playerRaceName
                end
                if ns.playerClassMask > 0 then
                    fStore.lastClassMask = ns.playerClassMask
                    fStore.lastClassName = ns.playerClassName
                end
            end
        end
    end
end

-- Liest den Rufwert einer Fraktion (z. B. 92 = Gelkis, 93 = Magram) kompatibel für Classic & moderne Clients
local function getFactionEarnedValue(factionId)
    if C_Reputation and type(C_Reputation.GetFactionDataByID) == "function" then
        local ok, data = pcall(C_Reputation.GetFactionDataByID, factionId)
        if ok and type(data) == "table" and type(data.currentStanding) == "number" then
            return data.currentStanding
        end
    end
    if type(GetFactionInfoByID) == "function" then
        local ok, _, _, _, _, _, earnedValue = pcall(GetFactionInfoByID, factionId)
        if ok and type(earnedValue) == "number" then
            return earnedValue
        end
    end
    return nil
end

-- Erkennt automatisch, bei welchem Zentaurenklan (Gelkis 92 vs. Magram 93) der Spieler Ruf hat
function ns.UpdateCentaurReputation()
    if not DinoQuestfortschrittDB then return end
    local fac = UnitFactionGroup and UnitFactionGroup("player")
    if fac ~= "Alliance" and fac ~= "Horde" then return end
    local fStore = DinoQuestfortschrittDB.factions and DinoQuestfortschrittDB.factions[fac]
    if not fStore then return end

    local gelkisRep = getFactionEarnedValue(92)
    local magramRep = getFactionEarnedValue(93)
    if gelkisRep and magramRep then
        local clan
        if gelkisRep > magramRep then
            clan = "Gelkis"
        elseif magramRep > gelkisRep then
            clan = "Magram"
        end
        if clan then
            fStore.centaurClan = clan
            local charRec = ns.playerKey and DinoQuestfortschrittDB.chars and DinoQuestfortschrittDB.chars[ns.playerKey]
            if charRec then charRec.centaurClan = clan end
            if DinoQuestfortschrittCharDB then DinoQuestfortschrittCharDB.centaurClan = clan end
        end
    end
end

-- Liefert den aktiven Zentaurenklan ("Gelkis" oder "Magram") für die gewählte Fraktion
function ns.GetActiveCentaurClan(faction, compTable)
    faction = faction or ns.GetViewFaction()
    if faction == ns.playerFaction then
        ns.UpdateCentaurReputation()
        if DinoQuestfortschrittDB and DinoQuestfortschrittDB.settings and DinoQuestfortschrittDB.settings.onlyCurrentChar then
            if DinoQuestfortschrittCharDB and (DinoQuestfortschrittCharDB.centaurClan == "Gelkis" or DinoQuestfortschrittCharDB.centaurClan == "Magram") then
                return DinoQuestfortschrittCharDB.centaurClan, true
            end
            local charRec = ns.playerKey and DinoQuestfortschrittDB.chars and DinoQuestfortschrittDB.chars[ns.playerKey]
            if charRec and (charRec.centaurClan == "Gelkis" or charRec.centaurClan == "Magram") then
                return charRec.centaurClan, true
            end
        end
    end
    local fStore = DinoQuestfortschrittDB and DinoQuestfortschrittDB.factions and DinoQuestfortschrittDB.factions[faction]
    if fStore and (fStore.centaurClan == "Gelkis" or fStore.centaurClan == "Magram") then
        return fStore.centaurClan, true
    end
    -- Fallback über bereits erledigte Gelkis-/Magram-Quests im Speicher
    compTable = compTable or ns.GetCompletionTable(faction)
    if ns.quests then
        local gDone, mDone = 0, 0
        for qid in pairs(compTable) do
            local q = ns.quests[qid]
            if q and q.centaurClan == "Gelkis" then gDone = gDone + 1
            elseif q and q.centaurClan == "Magram" then mDone = mDone + 1 end
        end
        if gDone > mDone then return "Gelkis", true end
        if mDone > gDone then return "Magram", true end
    end
    -- Noch kein Klan begonnen -> zähle standardmäßig nur 1 Seite (Gelkis), damit die Gegenseite nicht doppelt einfließt!
    return "Gelkis", false
end

-- Liefert Rassenmaske, Klassenmaske & Anzeige-Text für die aktuell betrachtete Fraktion
function ns.GetActiveRaceClassForFaction(faction)
    faction = faction or ns.GetViewFaction()
    if faction == ns.playerFaction and ns.playerRaceMask > 0 and ns.playerClassMask > 0 then
        return ns.playerRaceMask, ns.playerClassMask, ns.playerRaceName, ns.playerClassName
    end
    local fStore = DinoQuestfortschrittDB and DinoQuestfortschrittDB.factions and DinoQuestfortschrittDB.factions[faction]
    if fStore and (fStore.lastRaceMask or 0) > 0 then
        return fStore.lastRaceMask or 0, fStore.lastClassMask or 0, fStore.lastRaceName or "", fStore.lastClassName or ""
    end
    return 0, 0, "", ""
end

function ns.GetViewFaction()
    local db = DinoQuestfortschrittDB
    local vf = db and db.ui and db.ui.viewFaction
    if vf == "Alliance" or vf == "Horde" then
        return vf
    end
    return ns.playerFaction or "Alliance"
end

function ns.SetViewFaction(faction)
    if faction ~= "Alliance" and faction ~= "Horde" then return end
    if DinoQuestfortschrittDB and DinoQuestfortschrittDB.ui then
        DinoQuestfortschrittDB.ui.viewFaction = faction
    end
    if ns.InvalidateStats then ns.InvalidateStats() end
    if ns.RefreshUI then ns.RefreshUI() end
    if ns.UpdateMinimapTooltip then ns.UpdateMinimapTooltip() end
end

function ns.ScanActiveQuestLog()
    wipe(ns.activeQuestLog)
    if C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo then
        local num = C_QuestLog.GetNumQuestLogEntries() or 0
        for i = 1, num do
            local info = C_QuestLog.GetInfo(i)
            if info and not info.isHeader and info.questID and info.questID > 0 then
                ns.activeQuestLog[info.questID] = true
            end
        end
    elseif GetNumQuestLogEntries and GetQuestLogTitle then
        local num = GetNumQuestLogEntries() or 0
        for i = 1, num do
            local _, _, _, isHeader, _, _, _, questID = GetQuestLogTitle(i)
            if not isHeader and questID and questID > 0 then
                ns.activeQuestLog[questID] = true
            end
        end
    end
    -- Zusätzlich rein lesend mit Questies aktivem Questlog abgleichen
    if QuestieLoader and type(QuestieLoader.ImportModule) == "function" then
        local ok, QP = pcall(QuestieLoader.ImportModule, QuestieLoader, "QuestiePlayer")
        if ok and QP and type(QP.currentQuestlog) == "table" then
            for qid, entry in pairs(QP.currentQuestlog) do
                if entry and type(qid) == "number" and qid > 0 then
                    ns.activeQuestLog[qid] = true
                end
            end
        end
    end
end

function ns.SyncCompletedQuests(singleQuestId)
    if not DinoQuestfortschrittDB then return 0 end
    ns.UpdatePlayerInfo()
    ns.ScanActiveQuestLog()

    local fac = UnitFactionGroup and UnitFactionGroup("player")
    if fac ~= "Alliance" and fac ~= "Horde" then
        return 0
    end

    local charRec = DinoQuestfortschrittDB.chars[ns.playerKey]
    local facPool = DinoQuestfortschrittDB.factions[fac] and DinoQuestfortschrittDB.factions[fac].completed
    if not charRec or not facPool then return 0 end
    local charComp = charRec.completed

    local added = 0
    local cdb = DinoQuestfortschrittCharDB
    local cdbComp = cdb and cdb.completed
    local function markDone(qid)
        if type(qid) == "number" and qid > 0 then
            if not facPool[qid] then
                facPool[qid] = true
            end
            if not charComp[qid] then
                charComp[qid] = true
                added = added + 1
            end
            if cdbComp and not cdbComp[qid] then
                cdbComp[qid] = true
                added = added + 1
            end
        end
    end

    if singleQuestId then
        markDone(singleQuestId)
    end

    if C_QuestLog and C_QuestLog.GetAllCompletedQuestIDs then
        local ok, list = pcall(C_QuestLog.GetAllCompletedQuestIDs)
        if ok and type(list) == "table" then
            for i = 1, #list do
                markDone(list[i])
            end
        end
    elseif GetQuestsCompleted then
        local ok, tbl = pcall(GetQuestsCompleted)
        if ok and type(tbl) == "table" then
            for qid, done in pairs(tbl) do
                if done then markDone(qid) end
            end
        end
    end

    if Questie and Questie.db and Questie.db.char and type(Questie.db.char.complete) == "table" then
        for qid, done in pairs(Questie.db.char.complete) do
            if done == true and not ns.activeQuestLog[qid] then
                markDone(qid)
            end
        end
    end

    charRec.lastSync = time and time() or 0
    charRec.level = UnitLevel("player") or charRec.level or 1

    if added > 0 and ns.InvalidateStats then
        ns.InvalidateStats()
    end
    return added
end

function ns.GetCompletionTable(faction)
    local db = DinoQuestfortschrittDB
    if not db then return {} end
    faction = faction or ns.GetViewFaction()
    if db.settings and db.settings.onlyCurrentChar then
        if faction == ns.playerFaction and DinoQuestfortschrittCharDB and type(DinoQuestfortschrittCharDB.completed) == "table" then
            return DinoQuestfortschrittCharDB.completed
        end
        local charRec = ns.playerKey and db.chars[ns.playerKey]
        if charRec and charRec.faction == faction then
            return charRec.completed or {}
        end
        return {}
    end
    return (db.factions[faction] and db.factions[faction].completed) or {}
end

local function getManualCompletedTable(faction, createIfMissing)
    local db = DinoQuestfortschrittDB
    if not db then return nil end
    faction = faction or ns.GetViewFaction()
    if db.settings and db.settings.onlyCurrentChar then
        if faction == ns.playerFaction and DinoQuestfortschrittCharDB then
            if createIfMissing and type(DinoQuestfortschrittCharDB.manualCompleted) ~= "table" then
                DinoQuestfortschrittCharDB.manualCompleted = {}
            end
            return DinoQuestfortschrittCharDB.manualCompleted
        end
        local charRec = ns.playerKey and db.chars and db.chars[ns.playerKey]
        if charRec and charRec.faction == faction then
            if createIfMissing and not charRec.manualCompleted then
                charRec.manualCompleted = {}
            end
            return charRec.manualCompleted
        end
        return nil
    end
    local fStore = db.factions and db.factions[faction]
    if not fStore then return nil end
    if createIfMissing and not fStore.manualCompleted then
        fStore.manualCompleted = {}
    end
    return fStore.manualCompleted
end

function ns.GetActiveManualCount(faction)
    local tbl = getManualCompletedTable(faction, false)
    local n = 0
    if type(tbl) == "table" then
        for _, v in pairs(tbl) do
            if v then n = n + 1 end
        end
    end
    return n
end

function ns.IsManualQuestDone(questId, faction)
    if not questId then return false end
    local tbl = getManualCompletedTable(faction, false)
    return (tbl and tbl[questId]) and true or false
end

local function syncQuestieHiddenState(questId, hideInQuestie)
    if not questId or not QuestieLoader or type(QuestieLoader.ImportModule) ~= "function" then return end
    local ok, QuestieQuest = pcall(QuestieLoader.ImportModule, QuestieLoader, "QuestieQuest")
    if not ok or not QuestieQuest then return end
    if hideInQuestie and type(QuestieQuest.HideQuest) == "function" then
        pcall(QuestieQuest.HideQuest, QuestieQuest, questId)
    elseif (not hideInQuestie) and type(QuestieQuest.UnhideQuest) == "function" then
        pcall(QuestieQuest.UnhideQuest, QuestieQuest, questId)
    end
end

function ns.SyncAllManualHiddenToQuestie()
    if not DinoQuestfortschrittDB or not Questie or not Questie.db or not Questie.db.char then return end
    local fac = ns.playerFaction
    local fStore = DinoQuestfortschrittDB.factions and DinoQuestfortschrittDB.factions[fac]
    if not fStore then return end
    local hidden = Questie.db.char.hidden
    local qComplete = Questie.db.char.complete or {}

    -- 1. Alle manuell abgehakten Quests dieser Fraktion / dieses Charakters in Questie verstecken
    local manualTbl = getManualCompletedTable(fac, false)
    if type(manualTbl) == "table" then
        for qid, isManual in pairs(manualTbl) do
            if isManual and (not hidden or not hidden[qid]) then
                syncQuestieHiddenState(qid, true)
            end
        end
    end

    -- 2. Alle in Dino_Questfortschritt als erledigt (inkl. Alternativpfad wie #635 Kristall in den Bergen / #535 Valik) erkannten Quests,
    -- die Questie selbst noch nicht als abgeschlossen kennt, automatisch über Questies eigene HideQuest-Funktion ausblenden!
    if ns.scannerReady and type(ns.questList) == "table" and ns.GetQuestStatus then
        local comp = ns.GetCompletionTable(fac)
        for i = 1, #ns.questList do
            local q = ns.questList[i]
            if (q.faction == "Both" or q.faction == fac) and not qComplete[q.id] and (not hidden or not hidden[q.id]) then
                local st = ns.GetQuestStatus(q, fac, comp)
                if st == "manual_completed" or st == "alt_completed" or st == "completed" then
                    syncQuestieHiddenState(q.id, true)
                end
            end
        end
    end
end

function ns.ToggleManualQuestDone(questId, faction, questName)
    local db = DinoQuestfortschrittDB
    if not db or not questId then return false end
    faction = faction or ns.GetViewFaction()
    local comp = ns.GetCompletionTable(faction)
    if comp[questId] then
        ns.Print(string.format("'%s' (#%d) ist bereits offiziell erledigt (lt. Questie/Server).", tostring(questName or "Quest"), questId))
        return false
    end
    local manualTbl = getManualCompletedTable(faction, true)
    if not manualTbl then return false end

    local nowDone
    local mirrorCharRec = (db.settings and db.settings.onlyCurrentChar and ns.playerKey and db.chars) and db.chars[ns.playerKey] or nil
    if manualTbl[questId] then
        manualTbl[questId] = nil
        if mirrorCharRec and mirrorCharRec.manualCompleted then
            mirrorCharRec.manualCompleted[questId] = nil
        end
        nowDone = false
        if faction == ns.playerFaction then
            syncQuestieHiddenState(questId, false)
        end
        ns.Print(string.format("Manuelles Häkchen für '%s' (#%d) entfernt (in Questie wieder eingeblendet).", tostring(questName or "Quest"), questId))
    else
        manualTbl[questId] = true
        if mirrorCharRec then
            mirrorCharRec.manualCompleted = mirrorCharRec.manualCompleted or {}
            mirrorCharRec.manualCompleted[questId] = true
        end
        nowDone = true
        if faction == ns.playerFaction then
            syncQuestieHiddenState(questId, true)
        end
        ns.Print(string.format("'%s' (#%d) manuell als erledigt abgehakt (und in Questie ausgeblendet).", tostring(questName or "Quest"), questId))
    end
    if ns.InvalidateStats then ns.InvalidateStats() end
    if ns.RefreshUI then ns.RefreshUI() end
    if ns.UpdateMinimapTooltip then ns.UpdateMinimapTooltip() end
    return nowDone
end

-- Direkte Abfrage beim WoW-Client/Server (OHNE Questie!), ob eine Quest-ID abgeschlossen ist
local function isBlizzardQuestFlaggedCompleted(questId)
    if C_QuestLog and type(C_QuestLog.IsQuestFlaggedCompleted) == "function" then
        local ok, res = pcall(C_QuestLog.IsQuestFlaggedCompleted, questId)
        if ok then return res and true or false end
    end
    if type(IsQuestFlaggedCompleted) == "function" then
        local ok, res = pcall(IsQuestFlaggedCompleted, questId)
        if ok then return res and true or false end
    end
    return nil
end

local function isBlizzardQuestOnLog(questId)
    if C_QuestLog and type(C_QuestLog.IsOnQuest) == "function" then
        local ok, res = pcall(C_QuestLog.IsOnQuest, questId)
        if ok and res then return true end
    end
    return ns.activeQuestLog and ns.activeQuestLog[questId] and true or false
end

ns.IsBlizzardQuestCompleted = isBlizzardQuestFlaggedCompleted
ns.IsBlizzardQuestOnLog     = isBlizzardQuestOnLog

-- Prüft eine Quest-ID direkt per WoW-Befehl (auch für Makros: /dqf check <ID> oder /dqf <ID>)
-- Ist sie abgeschlossen, wird sie sofort automatisch im Tool als erledigt markiert!
function ns.CheckQuestCompletedDirect(rawInput, silent)
    local qid = tonumber(rawInput)
    if not qid and type(rawInput) == "string" then
        local numStr = rawInput:match("quest=(%d+)") or rawInput:match("Hquest:(%d+)") or rawInput:match("(%d+)")
        qid = numStr and tonumber(numStr) or nil
    end
    if not qid or qid <= 0 then
        local err = "Bitte eine gültige Quest-ID angeben (z. B. 1234)."
        if not silent then ns.Print(err) end
        return false, "invalid", err, nil, nil
    end

    local flagged = isBlizzardQuestFlaggedCompleted(qid)
    if flagged == nil then
        local err = "WoW-API zur direkten Quest-Prüfung nicht verfügbar."
        if not silent then ns.Print(err) end
        return false, "unavailable", err, qid, nil
    end

    local accountFlagged = false
    if not flagged and C_QuestLog and type(C_QuestLog.IsQuestFlaggedCompletedOnAccount) == "function" then
        local okA, resA = pcall(C_QuestLog.IsQuestFlaggedCompletedOnAccount, qid)
        if okA and resA then accountFlagged = true end
    end

    local qRec = (ns.quests and ns.quests[qid]) or (ns.booksById and ns.booksById[qid]) or (ns.charQuestsById and ns.charQuestsById[qid])
    local qName = (qRec and qRec.name) or (C_QuestLog and C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(qid)) or ("Quest #" .. qid)
    local qLvlTxt = (qRec and qRec.level and qRec.level > 0) and string.format("[%d] ", qRec.level) or ""

    if flagged or accountFlagged then
        ns.UpdatePlayerInfo()
        local fac = UnitFactionGroup and UnitFactionGroup("player")
        local newlyAdded = false
        if DinoQuestfortschrittDB and (fac == "Alliance" or fac == "Horde") then
            local charRec = ns.playerKey and DinoQuestfortschrittDB.chars[ns.playerKey]
            local fStore  = DinoQuestfortschrittDB.factions and DinoQuestfortschrittDB.factions[fac]
            if flagged then
                if DinoQuestfortschrittCharDB then
                    DinoQuestfortschrittCharDB.completed = DinoQuestfortschrittCharDB.completed or {}
                    if not DinoQuestfortschrittCharDB.completed[qid] then
                        DinoQuestfortschrittCharDB.completed[qid] = true
                        newlyAdded = true
                    end
                    if DinoQuestfortschrittCharDB.manualCompleted then
                        DinoQuestfortschrittCharDB.manualCompleted[qid] = nil
                    end
                end
                if charRec then
                    charRec.completed = charRec.completed or {}
                    if not charRec.completed[qid] then
                        charRec.completed[qid] = true
                        newlyAdded = true
                    end
                end
            end
            if fStore then
                fStore.completed = fStore.completed or {}
                if not fStore.completed[qid] then
                    fStore.completed[qid] = true
                    newlyAdded = true
                end
                if fStore.manualCompleted and fStore.manualCompleted[qid] then
                    fStore.manualCompleted[qid] = nil
                end
            end
        end
        if newlyAdded then
            syncQuestieHiddenState(qid, true)
            if ns.InvalidateStats then ns.InvalidateStats() end
            if ns.RefreshUI then ns.RefreshUI() end
            if ns.UpdateMinimapTooltip then ns.UpdateMinimapTooltip() end
        end
        local srcTxt = flagged and "lt. WoW-Server" or "lt. WoW-Account"
        local msg = string.format("%s %s%s (#%d): %sERLEDIGT (%s)|r%s",
            ns.CHECK_SMALL, qLvlTxt, qName, qid, ns.GREEN, srcTxt,
            newlyAdded and " - automatisch im Tool als abgeschlossen markiert!" or " (war bereits erfasst)")
        if not silent then ns.Print(msg) end
        return true, newlyAdded and "added" or "already_done", msg, qid, qName
    end

    ns.ScanActiveQuestLog()
    local onLog = isBlizzardQuestOnLog(qid)
    local extraHint = ""
    if qRec then
        local followId = qRec.breadcrumbFor or qRec.nextInChain
        if followId and isBlizzardQuestFlaggedCompleted(followId) == true then
            local fq = ns.quests and ns.quests[followId]
            extraHint = string.format("\n|cffffd100Hinweis:|r Folgequest '%s' (#%d) ist bereits erledigt - deshalb bietet der NPC diese Quest nicht mehr an.",
                fq and fq.name or ("Quest #" .. followId), followId)
        end
    end
    if extraHint == "" and ns.GetExtraExclusiveLocks then
        local locks = ns.GetExtraExclusiveLocks(qid)
        if type(locks) == "table" then
            for i = 1, #locks do
                local lid = locks[i]
                if isBlizzardQuestFlaggedCompleted(lid) == true then
                    local lq = ns.quests and ns.quests[lid]
                    extraHint = string.format("\n|cff88ddffAlternativpfad:|r '%s' (#%d) ist bereits erledigt - diese Quest zählt automatisch als erledigt!",
                        lq and lq.name or ("Quest #" .. lid), lid)
                    break
                end
            end
        end
    end

    local msg
    if onLog then
        msg = string.format("%s %s%s (#%d): %sAktiv im Questlog|r (noch nicht abgegeben)",
            ns.ACTIVE_ICON, qLvlTxt, qName, qid, ns.GOLD)
    else
        msg = string.format("%s %s%s (#%d): %sNICHT erledigt|r (lt. WoW-Server)%s",
            ns.CROSS_SMALL, qLvlTxt, qName, qid, ns.RED, extraHint)
    end
    if not silent then ns.Print(msg:gsub("\n", " ")) end
    return false, onLog and "active" or "incomplete", msg, qid, qName
end

-- Prüft alle aktuell offenen Quests der eigenen Fraktion direkt gegen IsQuestFlaggedCompleted (ohne Questie)
function ns.VerifyAllOpenQuestsDirect(silent)
    if not DinoQuestfortschrittDB or not ns.scannerReady then
        if not silent then ns.Print("Bitte kurz warten, bis die Quest-Datenbank geladen ist.") end
        return 0
    end
    ns.UpdatePlayerInfo()
    local fac = UnitFactionGroup and UnitFactionGroup("player")
    if fac ~= "Alliance" and fac ~= "Horde" then return 0 end

    local charRec = ns.playerKey and DinoQuestfortschrittDB.chars[ns.playerKey]
    local fStore  = DinoQuestfortschrittDB.factions and DinoQuestfortschrittDB.factions[fac]
    if not charRec or not fStore then return 0 end
    charRec.completed = charRec.completed or {}
    fStore.completed  = fStore.completed or {}

    local cdb = DinoQuestfortschrittCharDB
    local found = 0
    local function checkList(list)
        if type(list) ~= "table" then return end
        for i = 1, #list do
            local q = list[i]
            if (q.faction == "Both" or q.faction == fac) and (not charRec.completed[q.id] or (cdb and cdb.completed and not cdb.completed[q.id])) then
                if isBlizzardQuestFlaggedCompleted(q.id) == true then
                    fStore.completed[q.id] = true
                    if fStore.manualCompleted then fStore.manualCompleted[q.id] = nil end
                    charRec.completed[q.id] = true
                    if cdb and cdb.completed then cdb.completed[q.id] = true end
                    if cdb and cdb.manualCompleted then cdb.manualCompleted[q.id] = nil end
                    found = found + 1
                end
            end
        end
    end
    checkList(ns.questList)
    checkList(ns.books)
    checkList(ns.charQuests)

    if found > 0 then
        if ns.InvalidateStats then ns.InvalidateStats() end
        if ns.RefreshUI then ns.RefreshUI() end
        if ns.UpdateMinimapTooltip then ns.UpdateMinimapTooltip() end
        if not silent then
            ns.Print(string.format("Direkt-Prüfung abgeschlossen: %s%d bisher fehlende Quests|r wurden vom WoW-Server als erledigt bestätigt und automatisch markiert!", ns.GREEN, found))
        end
    else
        if not silent then
            ns.Print("Direkt-Prüfung abgeschlossen: Alle bereits erledigten Quests dieses Charakters waren schon erfasst.")
        end
    end
    return found
end

function ns.TryInsertQuestLink(questId, questName, questLevel)
    if not ChatEdit_GetActiveWindow or not ChatEdit_GetActiveWindow() then
        return false
    end
    if QuestieLoader then
        local ok, QuestieLink = pcall(QuestieLoader.ImportModule, QuestieLoader, "QuestieLink")
        if ok and QuestieLink and QuestieLink.GetQuestLinkStringById then
            local ok2, link = pcall(QuestieLink.GetQuestLinkStringById, questId)
            if ok2 and type(link) == "string" and link ~= "" then
                ChatEdit_InsertLink(link)
                return true
            end
        end
    end
    ChatEdit_InsertLink(string.format("[%s (%d) #%d]", tostring(questName or "Quest"), tonumber(questLevel) or 0, questId))
    return true
end

function ns.TryInsertItemLink(itemId, itemName)
    if not ChatEdit_GetActiveWindow or not ChatEdit_GetActiveWindow() then
        return false
    end
    local link
    if C_Item and C_Item.GetItemInfo then
        local _, itemLink = C_Item.GetItemInfo(itemId)
        link = itemLink
    elseif GetItemInfo then
        local _, itemLink = GetItemInfo(itemId)
        link = itemLink
    end
    if link then
        ChatEdit_InsertLink(link)
        return true
    end
    ChatEdit_InsertLink(string.format("[%s (Item #%d)]", tostring(itemName or "Item"), itemId))
    return true
end

-- ------------------------------------------------------------------ Event-Frame & Questie-Ready-Hook
local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("QUEST_TURNED_IN")
ev:RegisterEvent("QUEST_DETAIL")
ev:RegisterEvent("QUEST_COMPLETE")
ev:RegisterEvent("QUEST_REMOVED")
ev:RegisterEvent("QUEST_LOG_UPDATE")
ev:RegisterEvent("UPDATE_FACTION")
ev:RegisterEvent("ZONE_CHANGED_NEW_AREA")
ev:RegisterEvent("ZONE_CHANGED")
ev:RegisterEvent("BAG_UPDATE_DELAYED")
ev:RegisterEvent("SKILL_LINES_CHANGED")

local questieHooked = false
local syncPending = false

local function scheduleRefresh(delay)
    if syncPending then return end
    syncPending = true
    ns.After(delay or 0.6, function()
        syncPending = false
        ns.SyncCompletedQuests()
        if ns.InvalidateStats then ns.InvalidateStats() end
        if ns.RefreshUI then ns.RefreshUI() end
        if ns.UpdateMinimapTooltip then ns.UpdateMinimapTooltip() end
    end)
end

local function hookQuestieWhenAvailable()
    if questieHooked then return end
    if Questie and Questie.API and type(Questie.API.RegisterOnReady) == "function" then
        questieHooked = true
        Questie.API.RegisterOnReady(function()
            ns.UpdatePlayerInfo()
            ns.SyncCompletedQuests()
            ns.SyncAllManualHiddenToQuestie()
            if ns.StartScanner then
                ns.StartScanner()
            end
        end)
        if type(Questie.API.RegisterForQuestUpdates) == "function" then
            Questie.API.RegisterForQuestUpdates(function()
                scheduleRefresh(0.5)
            end)
        end
    end
end

ev:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 == ADDON then
            DinoQuestfortschrittDB = DinoQuestfortschrittDB or {}
            applyDefaults(DinoQuestfortschrittDB, DEFAULTS)
            if DinoQuestfortschrittDB.settings then
                DinoQuestfortschrittDB.settings.hideSecret = nil
            end
            ns.UpdatePlayerInfo(true)
            if ns.SetupMinimapButton then ns.SetupMinimapButton() end
            if ns.SetupMapButtons then ns.SetupMapButtons() end
            hookQuestieWhenAvailable()
        elseif arg1 == "Questie" then
            hookQuestieWhenAvailable()
        elseif arg1 == "Blizzard_WorldMap" then
            if ns.SetupMapButtons then ns.SetupMapButtons() end
        end
    elseif event == "PLAYER_ENTERING_WORLD" then
        ns.UpdatePlayerInfo(true)
        if ns.SetupMapButtons then ns.SetupMapButtons() end
        hookQuestieWhenAvailable()
        ns.After(1.5, function()
            ns.SyncCompletedQuests()
            if ns.InvalidateStats then ns.InvalidateStats() end
            if ns.RefreshUI then ns.RefreshUI() end
        end)
        ns.After(4.0, function()
            if not ns.scannerStarted and not ns.scannerReady and QuestieLoader then
                if ns.StartScanner then ns.StartScanner() end
            end
        end)
    elseif event == "QUEST_DETAIL" or event == "QUEST_COMPLETE" then
        local qid = GetQuestID and GetQuestID()
        local money = GetRewardMoney and GetRewardMoney()
        if qid and qid > 0 and money and money > 0 and DinoQuestfortschrittDB then
            DinoQuestfortschrittDB.goldCache = DinoQuestfortschrittDB.goldCache or {}
            DinoQuestfortschrittDB.goldCache[qid] = money
        end
    elseif event == "QUEST_TURNED_IN" then
        local qid = tonumber(arg1)
        if qid then
            ns.SyncCompletedQuests(qid)
        end
        scheduleRefresh(1.1)
    elseif event == "QUEST_REMOVED" or event == "QUEST_LOG_UPDATE" then
        scheduleRefresh(0.8)
    elseif event == "UPDATE_FACTION" then
        local oldClan = DinoQuestfortschrittDB and DinoQuestfortschrittDB.factions and DinoQuestfortschrittDB.factions[ns.playerFaction] and DinoQuestfortschrittDB.factions[ns.playerFaction].centaurClan
        ns.UpdateCentaurReputation()
        local newClan = DinoQuestfortschrittDB and DinoQuestfortschrittDB.factions and DinoQuestfortschrittDB.factions[ns.playerFaction] and DinoQuestfortschrittDB.factions[ns.playerFaction].centaurClan
        if oldClan ~= newClan then
            if ns.InvalidateStats then ns.InvalidateStats() end
            if ns.RefreshUI then ns.RefreshUI() end
        end
    elseif event == "ZONE_CHANGED_NEW_AREA" or event == "ZONE_CHANGED" then
        if ns.IsUIShown and ns.IsUIShown() and ns.RefreshUI then
            ns.RefreshUI()
        end
    elseif event == "BAG_UPDATE_DELAYED" then
        if ns.RefreshCheckWindow then
            ns.RefreshCheckWindow()
        end
        if ns.RefreshBooksWindow then
            ns.RefreshBooksWindow()
        end
    elseif event == "SKILL_LINES_CHANGED" then
        if ns.InvalidateProfessionCache then ns.InvalidateProfessionCache() end
        if ns.IsUIShown and ns.IsUIShown() and ns.RefreshUI then
            ns.RefreshUI()
        elseif ns.RefreshCharQuestsWindow then
            ns.RefreshCharQuestsWindow()
        end
    end
end)
