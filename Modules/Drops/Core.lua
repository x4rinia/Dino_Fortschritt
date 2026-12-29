-- Dino_DropTracker · Kern: Hilfsfunktionen, SavedVariables, Taschen-Scanner & Event-Handling
-- Greift ausschließlich lesend auf Questie / QuestieDB zu – verändert keinerlei Questie-Dateien oder -Tabellen.
local ADDON, _m = ...
local ns = _m.Drops
ns.ADDON     = ADDON
ns.VERSION   = "2.2.2"
ns.MEDIA     = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"
ns.DINO_ICON = ns.MEDIA .. "dino"

-- Echte WoW-Textur-Icons (keine Kästchen-Emojis)
ns.CHECK       = "|TInterface\\RaidFrame\\ReadyCheck-Ready:14:14:0:0|t"
ns.CROSS       = "|TInterface\\RaidFrame\\ReadyCheck-NotReady:14:14:0:0|t"
ns.ICON_SEARCH = "|TInterface\\Icons\\INV_Misc_Spyglass_03:13:13:0:0:64:64:5:59:5:59|t"
ns.ICON_BAG    = "|TInterface\\Icons\\INV_Misc_Bag_08:13:13:0:0:64:64:5:59:5:59|t"
ns.ICON_SKULL  = "|TInterface\\TargetingFrame\\UI-TargetingFrame-Skull:13:13:0:0|t"
ns.ICON_MAP    = "|TInterface\\Icons\\INV_Misc_Map_01:13:13:0:0:64:64:5:59:5:59|t"
ns.ICON_STAR   = "|TInterface\\COMMON\\ReputationStar:13:13:0:0:32:32:0:16:0:16|t"
ns.ICON_VENDOR = "|TInterface\\GossipFrame\\VendorGossipIcon:13:13:0:0|t"
ns.ICON_CHEST  = "|TInterface\\Icons\\INV_Box_01:13:13:0:0:64:64:5:59:5:59|t"

ns.GREEN  = "|cff33ff66"
ns.RED    = "|cffff5555"
ns.CYAN   = "|cff00d8ff"
ns.GOLD   = "|cffffd100"
ns.GREY   = "|cff9d9d9d"
ns.ORANGE = "|cffff9933"
ns.PURPLE = "|cffc07aff"

function ns.Print(msg)
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("|cff33ff66Dino's Drop-Tracker|r: " .. tostring(msg))
    end
end

function ns.After(sec, fn)
    if C_Timer and C_Timer.After then
        C_Timer.After(sec, fn)
    else
        fn()
    end
end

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

function ns.safeCall(label, fn, ...)
    local ok, res = pcall(fn, ...)
    if not ok then
        ns.Print(ns.RED .. "Fehler (" .. tostring(label) .. "): " .. tostring(res) .. "|r")
        return nil
    end
    return res
end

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

function ns.GetItemNameSafe(itemId)
    if not itemId or itemId <= 0 then return nil end
    if C_Item and C_Item.GetItemNameByID then
        local ok, n = pcall(C_Item.GetItemNameByID, itemId)
        if ok and type(n) == "string" and n ~= "" then return n end
    end
    if GetItemInfo then
        local ok, n = pcall(GetItemInfo, itemId)
        if ok and type(n) == "string" and n ~= "" then return n end
    end
    return nil
end

function ns.GetItemQualitySafe(itemId)
    if not itemId or itemId <= 0 then return 1 end
    if C_Item and C_Item.GetItemQualityByID then
        local ok, q = pcall(C_Item.GetItemQualityByID, itemId)
        if ok and type(q) == "number" then return q end
    end
    if GetItemInfo then
        local ok, _, _, q = pcall(GetItemInfo, itemId)
        if ok and type(q) == "number" then return q end
    end
    return 1
end

local QUALITY_HEX = {
    [0] = "|cff9d9d9d", -- Grau
    [1] = "|cffffffff", -- Weiß
    [2] = "|cff1eff00", -- Grün
    [3] = "|cff0070dd", -- Blau
    [4] = "|cffa335ee", -- Lila
    [5] = "|cffff8000", -- Orange
    [6] = "|cffe6cc80", -- Artefakt
}

function ns.GetQualityHex(q)
    return QUALITY_HEX[q or 1] or "|cffffffff"
end

function ns.FormatDropRate(rate)
    rate = tonumber(rate)
    if not rate or rate <= 0 then return "?" end
    if rate >= 100 then return "100%" end
    if rate >= 10 then return string.format("%.0f%%", rate) end
    if rate >= 1 then return string.format("%.1f%%", rate) end
    return string.format("%.2f%%", rate)
end

function ns.ParseNpcIdFromGUID(guid)
    if type(guid) ~= "string" then return nil end
    local unitType, _, _, _, _, npcId = strsplit("-", guid)
    if unitType == "Creature" or unitType == "Vehicle" then
        return tonumber(npcId)
    end
    return nil
end

function ns.GetTargetNpcId()
    if not UnitExists or not UnitExists("target") then return nil end
    local ok, guid = pcall(UnitGUID, "target")
    if not ok then return nil end
    return ns.ParseNpcIdFromGUID(guid)
end

-- ------------------------------------------------------------------ Taschen-Zähler (live via BAG_UPDATE_DELAYED)
ns.bagCounts = {}

function ns.RefreshBagCounts()
    local map = {}
    local getNumSlots = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
    local getInfo     = C_Container and C_Container.GetContainerItemInfo
    local getLegacy   = GetContainerItemInfo
    if getNumSlots then
        for bag = 0, 4 do
            local okS, slots = pcall(getNumSlots, bag)
            if okS and type(slots) == "number" then
                for slot = 1, slots do
                    if getInfo then
                        local ok, info = pcall(getInfo, bag, slot)
                        if ok and type(info) == "table" and info.itemID then
                            map[info.itemID] = (map[info.itemID] or 0) + (info.stackCount or 1)
                        end
                    elseif getLegacy then
                        local ok, _, count, _, _, _, _, _, _, _, itemID = pcall(getLegacy, bag, slot)
                        if ok and itemID then
                            map[itemID] = (map[itemID] or 0) + (count or 1)
                        end
                    end
                end
            end
        end
    end
    ns.bagCounts = map
    return map
end

function ns.GetBagCount(itemId)
    return (itemId and ns.bagCounts[itemId]) or 0
end

-- ------------------------------------------------------------------ SavedVariables Defaults
ns.MAX_TRACKED = 2

local function ensureDefaults()
    if type(DinoDropTrackerDB) ~= "table" then DinoDropTrackerDB = {} end
    if type(DinoDropTrackerDB.minimap) ~= "table" then
        DinoDropTrackerDB.minimap = { angle = 285, hide = false }
    end
    if type(DinoDropTrackerDB.onlyWithDrops) ~= "boolean" then
        DinoDropTrackerDB.onlyWithDrops = true
    end
    if type(DinoDropTrackerDB.showMiniTracker) ~= "boolean" then
        DinoDropTrackerDB.showMiniTracker = false
    end
    if type(DinoDropTrackerDB.autoZoneScan) ~= "boolean" then
        DinoDropTrackerDB.autoZoneScan = true
    end
    if type(DinoDropTrackerDB.miniPos) ~= "table" then
        DinoDropTrackerDB.miniPos = nil
    end

    if type(DinoDropTrackerCharDB) ~= "table" then DinoDropTrackerCharDB = {} end
    if type(DinoDropTrackerCharDB.tracked) ~= "table" then
        DinoDropTrackerCharDB.tracked = {} -- [itemId] = { itemId, name, target = 10, addedAt = time }
    end
    if type(DinoDropTrackerCharDB.settings) ~= "table" then
        DinoDropTrackerCharDB.settings = {}
    end
    local s = DinoDropTrackerCharDB.settings
    if type(s.showMaterialTiers)     ~= "boolean" then s.showMaterialTiers     = true end
    if type(s.showMatMeat)           ~= "boolean" then s.showMatMeat           = true end
    if type(s.showMatFish)           ~= "boolean" then s.showMatFish           = true end
    if type(s.showMatScales)         ~= "boolean" then s.showMatScales         = true end
    if type(s.showSkinningTooltip)   ~= "boolean" then s.showSkinningTooltip   = true end
    if type(s.showDisenchantTooltip) ~= "boolean" then s.showDisenchantTooltip = true end
    if type(s.showClothTooltip)      ~= "boolean" then s.showClothTooltip      = true end
    -- Sicherstellen, dass maximal 2 Items aktiv getrackt sind
    local list = {}
    for id, e in pairs(DinoDropTrackerCharDB.tracked) do
        list[#list + 1] = { id = id, addedAt = (type(e) == "table" and e.addedAt) or 0 }
    end
    if #list > ns.MAX_TRACKED then
        table.sort(list, function(a, b) return a.addedAt < b.addedAt end)
        for i = ns.MAX_TRACKED + 1, #list do
            DinoDropTrackerCharDB.tracked[list[i].id] = nil
        end
    end
end

function ns.GetTrackedList()
    local list = {}
    local t = DinoDropTrackerCharDB and DinoDropTrackerCharDB.tracked
    if not t then return list end
    for _, entry in pairs(t) do
        if type(entry) == "table" and entry.itemId then
            list[#list + 1] = entry
        end
    end
    table.sort(list, function(a, b)
        if (a.addedAt or 0) ~= (b.addedAt or 0) then return (a.addedAt or 0) < (b.addedAt or 0) end
        return (a.name or "") < (b.name or "")
    end)
    for i = 1, #list do list[i].slot = i end
    return list
end

function ns.IsItemTracked(itemId)
    return itemId and DinoDropTrackerCharDB and DinoDropTrackerCharDB.tracked
        and DinoDropTrackerCharDB.tracked[itemId] ~= nil
end

function ns.GetTrackedCount()
    if not DinoDropTrackerCharDB or not DinoDropTrackerCharDB.tracked then return 0 end
    local n = 0
    for _ in pairs(DinoDropTrackerCharDB.tracked) do n = n + 1 end
    return n
end

function ns.ToggleTrackItem(itemId, name, target)
    if not itemId or not DinoDropTrackerCharDB or not DinoDropTrackerCharDB.tracked then return false end
    local t = DinoDropTrackerCharDB.tracked
    if t[itemId] then
        t[itemId] = nil
        ns.Print("Tracking entfernt: " .. ns.GOLD .. (name or ("Item #" .. itemId)) .. "|r")
        if ns.RefreshTrackingUI then ns.RefreshTrackingUI() end
        if ns.AutoScanOpenMap then ns.AutoScanOpenMap(true) end
        return false
    else
        if ns.GetTrackedCount() >= ns.MAX_TRACKED then
            ns.Print(ns.ORANGE .. "Maximal " .. ns.MAX_TRACKED .. " Items gleichzeitig trackbar!|r Entferne zuerst eines im Tracking-Tab.")
            return false
        end
        local displayName = ns.GetItemNameSafe(itemId) or name or ("Item #" .. itemId)
        t[itemId] = {
            itemId  = itemId,
            name    = displayName,
            target  = tonumber(target) or 10,
            addedAt = time and time() or 0,
        }
        ns.Print("Wird getrackt (" .. ns.GetTrackedCount() .. "/" .. ns.MAX_TRACKED .. "): "
            .. ns.GREEN .. displayName .. "|r (" .. ns.GetBagCount(itemId) .. "/" .. t[itemId].target .. ")")
        if ns.RefreshTrackingUI then ns.RefreshTrackingUI() end
        if ns.AutoScanOpenMap then ns.AutoScanOpenMap(true) end
        return true
    end
end

function ns.AdjustTrackTarget(itemId, delta)
    if not itemId or not DinoDropTrackerCharDB or not DinoDropTrackerCharDB.tracked then return end
    local entry = DinoDropTrackerCharDB.tracked[itemId]
    if not entry then return end
    local nt = (entry.target or 10) + (delta or 0)
    if nt < 1 then nt = 1 end
    if nt > 9999 then nt = 9999 end
    entry.target = nt
    if ns.RefreshTrackingUI then ns.RefreshTrackingUI() end
end

-- ------------------------------------------------------------------ Events (pcall-geschützt für WoW Forever 16001)
local ev = CreateFrame("Frame")
local function safeRegister(eventName)
    pcall(ev.RegisterEvent, ev, eventName)
end

safeRegister("ADDON_LOADED")
safeRegister("PLAYER_LOGIN")
safeRegister("PLAYER_ENTERING_WORLD")
safeRegister("BAG_UPDATE_DELAYED")
safeRegister("PLAYER_TARGET_CHANGED")
safeRegister("CHAT_MSG_ADDON")
safeRegister("GROUP_ROSTER_UPDATE")
safeRegister("GUILD_ROSTER_UPDATE")

-- ------------------------------------------------------------------ Versions-Check & Chat-Info bei neuer Version
local VER_PREFIX = "DinoFort"
local verNotified = false
local lastVerBroadcast = 0

if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
    pcall(C_ChatInfo.RegisterAddonMessagePrefix, VER_PREFIX)
end

local function getActiveVersion()
    return (ns.Hub and ns.Hub.VERSION) or ns.VERSION or "2.2.0"
end

local function printSuiteOrDrops(msg)
    if ns.HubManaged and ns.Hub and ns.Hub.Print then
        ns.Hub.Print(msg)
    else
        ns.Print(msg)
    end
end

local function isNewerVersion(remoteVer, localVer)
    if type(remoteVer) ~= "string" or type(localVer) ~= "string" or remoteVer == localVer then
        return false
    end
    local r1, r2, r3 = remoteVer:match("^(%d+)%.(%d+)%.?(%d*)$")
    local l1, l2, l3 = localVer:match("^(%d+)%.(%d+)%.?(%d*)$")
    if not r1 or not l1 then return false end
    r1, r2, r3 = tonumber(r1) or 0, tonumber(r2) or 0, tonumber(r3) or 0
    l1, l2, l3 = tonumber(l1) or 0, tonumber(l2) or 0, tonumber(l3) or 0
    if r1 ~= l1 then return r1 > l1 end
    if r2 ~= l2 then return r2 > l2 end
    return r3 > l3
end

local function broadcastVersion()
    if not C_ChatInfo or not C_ChatInfo.SendAddonMessage then return end
    local now = (GetTime and GetTime()) or 0
    if now > 0 and (now - lastVerBroadcast) < 45 then return end
    lastVerBroadcast = now

    local payload = "VER:" .. tostring(getActiveVersion())
    if IsInGuild and IsInGuild() then
        pcall(C_ChatInfo.SendAddonMessage, VER_PREFIX, payload, "GUILD")
    end
    if LE_PARTY_CATEGORY_INSTANCE and IsInGroup and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then
        pcall(C_ChatInfo.SendAddonMessage, VER_PREFIX, payload, "INSTANCE_CHAT")
    elseif IsInRaid and IsInRaid() then
        pcall(C_ChatInfo.SendAddonMessage, VER_PREFIX, payload, "RAID")
    elseif IsInGroup and IsInGroup() then
        pcall(C_ChatInfo.SendAddonMessage, VER_PREFIX, payload, "PARTY")
    end
end

local function checkLocalVersionUpdated()
    local cur = getActiveVersion()
    local db = (ns.HubManaged and DinoFortschrittDB) or DinoDropTrackerDB
    if type(db) ~= "table" then return end
    if db.lastSeenVersion and db.lastSeenVersion ~= cur then
        printSuiteOrDrops(ns.GREEN .. "Aktualisiert auf Version v" .. cur .. "!|r")
    end
    db.lastSeenVersion = cur
end

local questieHooked = false
local function tryHookQuestieReady()
    if questieHooked then return end
    if Questie and Questie.API and type(Questie.API.RegisterOnReady) == "function" then
        questieHooked = true
        pcall(Questie.API.RegisterOnReady, function()
            ns.After(0.5, function()
                if ns.StartScanner then ns.StartScanner() end
            end)
        end)
    end
end

ev:SetScript("OnEvent", function(_, event, arg1, arg2)
    if event == "ADDON_LOADED" and arg1 == ADDON then
        ensureDefaults()
        tryHookQuestieReady()
    elseif event == "ADDON_LOADED" and arg1 == "Blizzard_WorldMap" then
        if ns.SetupWorldMapButton then ns.SetupWorldMapButton() end
    elseif event == "PLAYER_LOGIN" then
        ensureDefaults()
        ns.RefreshBagCounts()
        if ns.SetupMinimapButton then ns.SetupMinimapButton() end
        if ns.SetupWorldMapButton then ns.SetupWorldMapButton() end
        if ns.UpdateMiniTracker then ns.UpdateMiniTracker() end
        tryHookQuestieReady()
        ns.After(1.5, function()
            if ns.StartScanner then ns.StartScanner() end
        end)
        ns.After(3.0, function()
            checkLocalVersionUpdated()
            broadcastVersion()
        end)
    elseif event == "PLAYER_ENTERING_WORLD" then
        ns.RefreshBagCounts()
        if ns.SetupWorldMapButton then ns.SetupWorldMapButton() end
        if ns.UpdateMiniTracker then ns.UpdateMiniTracker() end
        ns.After(5.0, broadcastVersion)
    elseif event == "GROUP_ROSTER_UPDATE" or event == "GUILD_ROSTER_UPDATE" then
        broadcastVersion()
    elseif event == "CHAT_MSG_ADDON" then
        if not verNotified and arg1 == VER_PREFIX and type(arg2) == "string" then
            local remoteVer = arg2:match("^VER:([%d%.]+)$")
            local localVer  = getActiveVersion()
            if remoteVer and isNewerVersion(remoteVer, localVer) then
                verNotified = true
                printSuiteOrDrops(ns.GOLD .. "Neue Version verfügbar: v" .. remoteVer .. "|r (installiert: v" .. localVer .. ") – bitte über WowUp oder GitHub aktualisieren.")
            end
        end
    elseif event == "BAG_UPDATE_DELAYED" then
        ns.RefreshBagCounts()
        if ns.RefreshTrackingUI then ns.RefreshTrackingUI() end
        if ns.UpdateMiniTracker then ns.UpdateMiniTracker() end
        if ns.UpdateMinimapTooltip then ns.UpdateMinimapTooltip() end
    elseif event == "PLAYER_TARGET_CHANGED" then
        if ns.OnTargetChanged then ns.OnTargetChanged() end
    end
end)
