-- Dino_Rezeptfortschritt · Kern: Berufserkennung, TradeSkill-/Lehrer-Scanner & Speicher pro Charakter
-- Greift ausschließlich lesend auf Questie / QuestieDB zu – verändert keinerlei Questie-Dateien oder -Tabellen.
local ADDON, _m = ...
local ns = _m.Rezepte
ns.ADDON     = ADDON
ns.VERSION   = "1.2.2"
ns.MEDIA     = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"
ns.DINO_ICON = ns.MEDIA .. "dino"

-- Echte WoW-Textur-Icons (keine Kästchen-Emojis)
ns.CHECK        = "|TInterface\\RaidFrame\\ReadyCheck-Ready:14:14:0:0|t"
ns.CROSS        = "|TInterface\\RaidFrame\\ReadyCheck-NotReady:14:14:0:0|t"
ns.LEARN_ICON   = "|TInterface\\GossipFrame\\AvailableQuestIcon:13:13:0:0|t"
ns.TROPHY_ICON  = "Interface\\Icons\\INV_Misc_Trophy_Argent"
ns.ICON_TROPHY  = "|TInterface\\Icons\\INV_Misc_Trophy_Argent:13:13:0:0:64:64:5:59:5:59|t"
ns.ICON_RECIPE  = "|TInterface\\Icons\\INV_Scroll_03:13:13:0:0:64:64:5:59:5:59|t"
ns.ICON_VENDOR  = "|TInterface\\GossipFrame\\VendorGossipIcon:13:13:0:0|t"
ns.ICON_TRAINER = "|TInterface\\GossipFrame\\TrainerGossipIcon:13:13:0:0|t"
ns.ICON_MAP     = "|TInterface\\Icons\\INV_Misc_Map_01:13:13:0:0:64:64:5:59:5:59|t"
ns.ICON_GEAR    = "|TInterface\\Buttons\\UI-OptionsButton:14:14:0:0|t"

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
        DEFAULT_CHAT_FRAME:AddMessage("|cff00d8ffDino's Rezeptfortschritt|r: " .. tostring(msg))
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

-- Normalisiert Rezeptnamen ohne Berufs-Präfix ("Rezept: ", "Pläne: ", "Formel: " usw.) für Abgleich zwischen Item & Craft-Zauber
local RECIPE_PREFIXES = {
    "rezept:", "plane:", "plaene:", "pläne:", "muster:", "bauplan:", "formel:", "vorlage:", "technik:",
    "handbuch:", "leitfaden:", "buch:", "fibel:", "recipe:", "plans:", "pattern:", "schematic:",
    "formula:", "design:", "technique:", "manual:", "guide:", "book:", "tome:",
    "verzauberkunst:", "verzauberung:", "enchant:",
}

function ns.NormalizeRecipeTitle(s)
    local n = ns.norm(s)
    for i = 1, #RECIPE_PREFIXES do
        local p = RECIPE_PREFIXES[i]
        if n:sub(1, #p) == p then
            n = n:sub(#p + 1):gsub("^%s+", "")
            break
        end
    end
    return n
end

function ns.GetItemIconSafe(itemId)
    if not itemId or itemId <= 0 then
        return "Interface\\Icons\\INV_Scroll_03"
    end
    if C_Item and C_Item.GetItemIconByID then
        local ok, ic = pcall(C_Item.GetItemIconByID, itemId)
        if ok and ic then return ic end
    end
    if GetItemIcon then
        local ok, ic = pcall(GetItemIcon, itemId)
        if ok and ic then return ic end
    end
    return "Interface\\Icons\\INV_Scroll_03"
end

function ns.GetSpellIconSafe(spellId)
    if not spellId or spellId <= 0 then return nil end
    if C_Spell and C_Spell.GetSpellTexture then
        local ok, ic = pcall(C_Spell.GetSpellTexture, spellId)
        if ok and ic then return ic end
    end
    if GetSpellTexture then
        local ok, ic = pcall(GetSpellTexture, spellId)
        if ok and ic then return ic end
    end
    return nil
end

function ns.FormatPercent(done, total)
    if not total or total <= 0 then return "0.0%" end
    if done >= total then return "100%" end
    local pct = (done * 100) / total
    if pct > 99.9 and done < total then pct = 99.9 end
    return string.format("%.1f%%", pct)
end

function ns.FormatMoney(copper)
    copper = tonumber(copper) or 0
    if copper <= 0 then return nil end
    if GetCoinTextureString then
        local ok, s = pcall(GetCoinTextureString, copper)
        if ok and type(s) == "string" and s ~= "" then return s end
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

-- ------------------------------------------------------------------ Berufe-Metadaten (inkl. Übersetzungen)
ns.PROFESSIONS = {
    -- Hauptberufe (Herstellung)
    { id = 171, key = "ALCHEMY",        cat = 1, name = "Alchemie",         en = "Alchemy",        icon = "Interface\\Icons\\Trade_Alchemy" },
    { id = 164, key = "BLACKSMITHING",  cat = 1, name = "Schmiedekunst",    en = "Blacksmithing",  icon = "Interface\\Icons\\Trade_BlackSmithing" },
    { id = 333, key = "ENCHANTING",     cat = 1, name = "Verzauberkunst",   en = "Enchanting",     icon = "Interface\\Icons\\Trade_Engraving" },
    { id = 202, key = "ENGINEERING",    cat = 1, name = "Ingenieurskunst",  en = "Engineering",    icon = "Interface\\Icons\\Trade_Engineering" },
    { id = 773, key = "INSCRIPTION",    cat = 1, name = "Inschriftenkunde", en = "Inscription",    icon = "Interface\\Icons\\INV_Inscription_Tradeskill01" },
    { id = 755, key = "JEWELCRAFTING",  cat = 1, name = "Juwelenschleifen", en = "Jewelcrafting",  icon = "Interface\\Icons\\INV_Misc_Gem_01" },
    { id = 165, key = "LEATHERWORKING", cat = 1, name = "Lederverarbeitung",en = "Leatherworking", icon = "Interface\\Icons\\INV_Misc_ArmorKit_17" },
    { id = 197, key = "TAILORING",      cat = 1, name = "Schneiderei",      en = "Tailoring",      icon = "Interface\\Icons\\Trade_Tailoring" },
    -- Nebenberufe
    { id = 185, key = "COOKING",        cat = 2, name = "Kochkunst",        en = "Cooking",        icon = "Interface\\Icons\\INV_Misc_Food_15" },
    { id = 129, key = "FIRST_AID",      cat = 2, name = "Erste Hilfe",      en = "First Aid",      icon = "Interface\\Icons\\Spell_Holy_SealOfSacrifice" },
    { id = 356, key = "FISHING",        cat = 2, name = "Angeln",           en = "Fishing",        icon = "Interface\\Icons\\Trade_Fishing" },
    -- Sammelberufe
    { id = 186, key = "MINING",         cat = 3, isGathering = true, name = "Bergbau",      en = "Mining",    icon = "Interface\\Icons\\Trade_Mining" },
    { id = 182, key = "HERBALISM",      cat = 3, isGathering = true, name = "Kräuterkunde", en = "Herbalism", icon = "Interface\\Icons\\Trade_Herbalism" },
    { id = 393, key = "SKINNING",       cat = 3, isGathering = true, name = "Kürschnerei",  en = "Skinning",  icon = "Interface\\Icons\\INV_Misc_Pelt_Wolf_01" },
}

ns.PROF_BY_ID = {}
ns.PROF_BY_NAME_NORM = {}
for i = 1, #ns.PROFESSIONS do
    local p = ns.PROFESSIONS[i]
    p.order = i
    ns.PROF_BY_ID[p.id] = p
    ns.PROF_BY_NAME_NORM[ns.norm(p.name)] = p.id
    ns.PROF_BY_NAME_NORM[ns.norm(p.en)] = p.id
end
-- Zusätzliche Varianten / Synonyme
ns.PROF_BY_NAME_NORM["schmieden"]      = 164
ns.PROF_BY_NAME_NORM["verzaubern"]     = 333
ns.PROF_BY_NAME_NORM["ingenieurskunst"] = 202
ns.PROF_BY_NAME_NORM["schneidern"]     = 197
ns.PROF_BY_NAME_NORM["alchimie"]       = 171
ns.PROF_BY_NAME_NORM["juwelenschleiferei"] = 755
ns.PROF_BY_NAME_NORM["inschrift"]      = 773
ns.PROF_BY_NAME_NORM["kochen"]         = 185
ns.PROF_BY_NAME_NORM["mining"]         = 186
ns.PROF_BY_NAME_NORM["krauterkunde"]   = 182
ns.PROF_BY_NAME_NORM["kräuterkunde"]   = 182
ns.PROF_BY_NAME_NORM["herbalism"]      = 182
ns.PROF_BY_NAME_NORM["kurschnerei"]    = 393
ns.PROF_BY_NAME_NORM["kürschnerei"]    = 393
ns.PROF_BY_NAME_NORM["skinning"]       = 393
ns.PROF_BY_NAME_NORM["erste hilfe"]    = 129
ns.PROF_BY_NAME_NORM["angeln"]         = 356

function ns.ResolveProfessionIdByName(name)
    if type(name) ~= "string" or name == "" then return nil end
    local n = ns.norm(name)
    if ns.PROF_BY_NAME_NORM[n] then return ns.PROF_BY_NAME_NORM[n] end
    for k, pid in pairs(ns.PROF_BY_NAME_NORM) do
        if n:find(k, 1, true) then return pid end
    end
    return nil
end

-- ------------------------------------------------------------------ Gespeicherte Daten
local DEFAULTS = {
    version = 1,
    clientRecipes = {}, -- [spellId] = { spellId, name, profId, itemId, reqSkill, sourceType, sourceText, icon, isTrainer }
    trainerCache  = {}, -- [key] = { key, name, profId, reqSkill, trainerName, npcId, uiMapId, zoneName, x, y, cost, faction }
    chars = {},         -- [playerKey] = { name, faction, professions = {} }
    minimap = {
        angle = 250,
        hide  = false,
    },
}

local CHAR_DEFAULTS = {
    version       = 1,
    learnedSpells = {}, -- [spellId] = true
    learnedNames  = {}, -- ["profId:normName"] = true
    manualDone    = {}, -- [recipeKey] = true
    scannedProfs  = {}, -- [profId] = timestamp
    settings = {
        onlyLearnedProfs = true,  -- Standard: Meine Berufe; umschaltbar auf Alle Berufe
        onlyReachable    = false, -- Nur mit aktuellem Skill lernbare Rezepte
        fontSize         = 2,     -- 1 Klein, 2 Normal, 3 Groß
        minimapShow      = true,
    },
    ui = {
        page         = "summary", -- "summary" | "prof"
        selectedProf = nil,
        navSort      = "order",   -- "order" | "name" | "pct"
        recipeFilter = "missing", -- "missing" | "all" | "learned"
        sourceFilter = "all",     -- "all" | "vendor" | "drop" | "quest" | "trainer"
    },
}

local function applyDefaults(target, defaults)
    for k, v in pairs(defaults) do
        if target[k] == nil then
            if type(v) == "table" then
                local cp = {}
                applyDefaults(cp, v)
                target[k] = cp
            else
                target[k] = v
            end
        elseif type(v) == "table" and type(target[k]) == "table" then
            applyDefaults(target[k], v)
        end
    end
end

-- ------------------------------------------------------------------ Spieler-Infos (Doppelnamen & Berufe)
ns.playerKey     = nil
ns.playerName    = ""
ns.playerFaction = "Alliance"
ns.playerProfs   = {} -- [profId] = { name, rank, maxRank }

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
    return first, first, ""
end

local function ensureCharDB()
    DinoRezeptfortschrittCharDB = DinoRezeptfortschrittCharDB or {}
    applyDefaults(DinoRezeptfortschrittCharDB, CHAR_DEFAULTS)
    return DinoRezeptfortschrittCharDB
end

function ns.RefreshPlayerProfessions()
    wipe(ns.playerProfs)

    -- 1. QuestieProfessions auslesen (zuverlässig auf Classic & WoW Forever inkl. Übersetzung!)
    if QuestieLoader and type(QuestieLoader.ImportModule) == "function" then
        local ok, QP = pcall(QuestieLoader.ImportModule, QuestieLoader, "QuestieProfessions")
        if ok and QP then
            if type(QP.Update) == "function" then
                pcall(QP.Update, QP)
            end
            if type(QP.GetPlayerProfessions) == "function" then
                local ok2, tbl = pcall(QP.GetPlayerProfessions, QP)
                if ok2 and type(tbl) == "table" then
                    for pid, info in pairs(tbl) do
                        if type(pid) == "number" and ns.PROF_BY_ID[pid] and type(info) == "table" then
                            ns.playerProfs[pid] = {
                                id      = pid,
                                name    = ns.PROF_BY_ID[pid].name,
                                rank    = tonumber(info[2]) or 1,
                                maxRank = 300,
                            }
                        end
                    end
                end
            end
        end
    end

    -- 2. Zusätzlich WoW Skill-Lines / GetProfessions für maxRank prüfen
    if type(GetProfessions) == "function" and type(GetProfessionInfo) == "function" then
        local p1, p2, arch, fish, cook, fa = GetProfessions()
        for _, idx in ipairs({ p1, p2, arch, fish, cook, fa }) do
            if idx then
                local name, _, rank, maxRank, _, _, skillLine = GetProfessionInfo(idx)
                local pid = (skillLine and ns.PROF_BY_ID[skillLine] and skillLine) or ns.ResolveProfessionIdByName(name)
                if pid and ns.PROF_BY_ID[pid] then
                    ns.playerProfs[pid] = {
                        id      = pid,
                        name    = ns.PROF_BY_ID[pid].name,
                        rank    = tonumber(rank) or 1,
                        maxRank = tonumber(maxRank) or 300,
                    }
                end
            end
        end
    elseif type(GetNumSkillLines) == "function" and type(GetSkillLineInfo) == "function" then
        for i = 1, GetNumSkillLines() do
            local sName, isHdr, _, sRank, _, _, sMaxRank, isAbandonable, _, _, _, _, _, skillLineId = GetSkillLineInfo(i)
            if not isHdr and sName then
                local pid = (skillLineId and ns.PROF_BY_ID[skillLineId] and skillLineId) or ns.ResolveProfessionIdByName(sName)
                if pid and ns.PROF_BY_ID[pid] and (sRank or 0) > 0 then
                    ns.playerProfs[pid] = {
                        id      = pid,
                        name    = ns.PROF_BY_ID[pid].name,
                        rank    = tonumber(sRank) or 1,
                        maxRank = tonumber(sMaxRank) or 300,
                    }
                end
            end
        end
    end
end

function ns.UpdatePlayerInfo()
    local fullName = ns.GetPlayerDisplayName()
    local realm = GetRealmName and GetRealmName() or ""
    ns.playerName = fullName
    ns.playerKey  = (realm ~= "") and (fullName .. "-" .. realm) or fullName

    local fac = UnitFactionGroup and UnitFactionGroup("player")
    if fac == "Alliance" or fac == "Horde" then
        ns.playerFaction = fac
    end

    ns.RefreshPlayerProfessions()

    local cdb = ensureCharDB()
    cdb.name      = fullName
    cdb.playerKey = ns.playerKey
    cdb.faction   = ns.playerFaction

    if DinoRezeptfortschrittDB then
        local c = DinoRezeptfortschrittDB.chars[ns.playerKey]
        if not c then
            c = {}
            DinoRezeptfortschrittDB.chars[ns.playerKey] = c
        end
        c.name    = fullName
        c.faction = ns.playerFaction
        c.level   = UnitLevel and UnitLevel("player") or 1
        c.profs   = {}
        for pid, info in pairs(ns.playerProfs) do
            c.profs[pid] = info.rank
        end
    end
end

-- ------------------------------------------------------------------ Live-Scanner für geöffnete Berufe (C_TradeSkillUI + Classic)
local function recordLearnedName(cdb, profId, name)
    if not cdb or not profId or type(name) ~= "string" or name == "" then return end
    cdb.learnedNames[tostring(profId) .. ":" .. ns.NormalizeRecipeTitle(name)] = true
end

function ns.ScanPlayerTradeSkill()
    if not DinoRezeptfortschrittDB then return 0 end
    local cdb = ensureCharDB()
    local db  = DinoRezeptfortschrittDB
    local addedClient, addedLearned = 0, 0
    local activeProfId = nil

    -- Moderne C_TradeSkillUI (WoW Forever / Classic Era 1.15+)
    if C_TradeSkillUI and C_TradeSkillUI.GetAllRecipeIDs and C_TradeSkillUI.GetRecipeInfo then
        if C_TradeSkillUI.GetBaseProfessionInfo then
            local okP, bInfo = pcall(C_TradeSkillUI.GetBaseProfessionInfo)
            if okP and type(bInfo) == "table" then
                activeProfId = (bInfo.professionID and ns.PROF_BY_ID[bInfo.professionID] and bInfo.professionID)
                    or ns.ResolveProfessionIdByName(bInfo.professionName)
            end
        end
        if not activeProfId and C_TradeSkillUI.GetTradeSkillLine then
            local okL, _, lineName = pcall(C_TradeSkillUI.GetTradeSkillLine)
            if okL and lineName then
                activeProfId = ns.ResolveProfessionIdByName(lineName)
            end
        end

        local okIds, recipeIds = pcall(C_TradeSkillUI.GetAllRecipeIDs)
        if okIds and type(recipeIds) == "table" and activeProfId then
            for i = 1, #recipeIds do
                local rid = recipeIds[i]
                local okR, rInfo = pcall(C_TradeSkillUI.GetRecipeInfo, rid)
                if okR and type(rInfo) == "table" and rInfo.name and rInfo.name ~= "" then
                    local spellId = tonumber(rInfo.recipeID) or tonumber(rid)
                    if rInfo.learned == true then
                        if spellId and spellId > 0 and not cdb.learnedSpells[spellId] then
                            cdb.learnedSpells[spellId] = true
                            addedLearned = addedLearned + 1
                        end
                        recordLearnedName(cdb, activeProfId, rInfo.name)
                    elseif rInfo.learned == false and spellId and spellId > 0 then
                        cdb.learnedSpells[spellId] = nil
                    end

                    local srcTxt = nil
                    if C_TradeSkillUI.GetRecipeSourceText then
                        local okS, st = pcall(C_TradeSkillUI.GetRecipeSourceText, rid)
                        if okS and type(st) == "string" and st ~= "" then
                            srcTxt = st:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("\r?\n", " · ")
                        end
                    end

                    local itemId = tonumber(rInfo.recipeItemID) or nil
                    local rCat = (rInfo.name and (ns.norm(rInfo.name):find("lagerfeuer", 1, true) or ns.norm(rInfo.name):find("campfire", 1, true))) and "Camping" or nil
                    if spellId and spellId > 0 then
                        local prev = db.clientRecipes[spellId]
                        if not prev then addedClient = addedClient + 1 end
                        db.clientRecipes[spellId] = {
                            spellId    = spellId,
                            name       = rInfo.name,
                            profId     = activeProfId,
                            itemId     = itemId or (prev and prev.itemId) or nil,
                            reqSkill   = tonumber(rInfo.skillLineAbilitySkillUp) or (prev and prev.reqSkill) or nil,
                            sourceType = tonumber(rInfo.sourceType) or (prev and prev.sourceType) or nil,
                            sourceText = srcTxt or (prev and prev.sourceText) or nil,
                            category   = rCat or (prev and prev.category) or nil,
                            icon       = rInfo.icon or (prev and prev.icon) or ns.GetSpellIconSafe(spellId),
                        }
                    end
                end
            end
            cdb.scannedProfs[activeProfId] = time and time() or 1
        end
    end

    -- Fallback Classic GetTradeSkillLine / GetNumTradeSkills
    if (not activeProfId) and type(GetTradeSkillLine) == "function" and type(GetNumTradeSkills) == "function" then
        local profName = GetTradeSkillLine()
        activeProfId = ns.ResolveProfessionIdByName(profName)
        if activeProfId then
            local num = GetNumTradeSkills() or 0
            for i = 1, num do
                local skillName, skillType = GetTradeSkillInfo(i)
                if skillName and skillType ~= "header" and skillType ~= "subheader" then
                    recordLearnedName(cdb, activeProfId, skillName)
                    if GetTradeSkillRecipeLink then
                        local link = GetTradeSkillRecipeLink(i)
                        local sid = link and tonumber(link:match("enchant:(%d+)") or link:match("spell:(%d+)"))
                        if sid and sid > 0 then
                            if not cdb.learnedSpells[sid] then
                                cdb.learnedSpells[sid] = true
                                addedLearned = addedLearned + 1
                            end
                            if not db.clientRecipes[sid] then
                                addedClient = addedClient + 1
                            end
                            db.clientRecipes[sid] = db.clientRecipes[sid] or {
                                spellId = sid,
                                name    = skillName,
                                profId  = activeProfId,
                                icon    = ns.GetSpellIconSafe(sid),
                            }
                        end
                    end
                end
            end
            cdb.scannedProfs[activeProfId] = time and time() or 1
        end
    end

    -- Fallback Classic Verzauberkunst (Craft API)
    if type(GetCraftDisplaySkillLine) == "function" and type(GetNumCrafts) == "function" then
        local cName = GetCraftDisplaySkillLine()
        local cProfId = ns.ResolveProfessionIdByName(cName)
        if cProfId then
            local num = GetNumCrafts() or 0
            for i = 1, num do
                local sName, _, craftType = GetCraftInfo(i)
                if sName and craftType ~= "header" then
                    recordLearnedName(cdb, cProfId, sName)
                    addedLearned = addedLearned + 1
                end
            end
            cdb.scannedProfs[cProfId] = time and time() or 1
        end
    end

    if (addedClient > 0 or addedLearned > 0) and ns.scannerReady then
        if addedClient > 0 and ns.MergeDynamicCaches then
            ns.MergeDynamicCaches()
        end
        if ns.InvalidateStats then ns.InvalidateStats() end
        if ns.RefreshUI then ns.RefreshUI() end
    end
    return addedClient + addedLearned
end

-- ------------------------------------------------------------------ Live-Scanner für Berufslehrer (TRAINER_SHOW)
function ns.ScanActiveTrainer()
    if not DinoRezeptfortschrittDB or not GetNumTrainerServices or not GetTrainerServiceInfo then return 0 end
    local num = GetNumTrainerServices() or 0
    if num <= 0 then return 0 end

    local trainerName = (UnitName and UnitName("npc")) or "Berufslehrer"
    local guid = UnitGUID and UnitGUID("npc")
    local npcId = nil
    if type(guid) == "string" then
        local _, _, _, _, _, idStr = strsplit("-", guid)
        npcId = tonumber(idStr)
    end

    local uiMapId, x, y, zoneName = nil, nil, nil, ""
    if C_Map and C_Map.GetBestMapForUnit then
        uiMapId = C_Map.GetBestMapForUnit("player")
        if uiMapId and uiMapId > 0 then
            local info = C_Map.GetMapInfo and C_Map.GetMapInfo(uiMapId)
            zoneName = (info and info.name) or (GetRealZoneText and GetRealZoneText()) or ""
            if C_Map.GetPlayerMapPosition then
                local okP, pos = pcall(C_Map.GetPlayerMapPosition, uiMapId, "player")
                if okP and pos and pos.GetXY then
                    local px, py = pos:GetXY()
                    if px and py and px > 0 and py > 0 then
                        x = math.floor(px * 1000 + 0.5) / 10
                        y = math.floor(py * 1000 + 0.5) / 10
                    end
                end
            end
        end
    end

    local cdb = ensureCharDB()
    local tc  = DinoRezeptfortschrittDB.trainerCache
    local added = 0
    local headerProfId = nil

    for i = 1, num do
        local sName, sSub, sCat = GetTrainerServiceInfo(i)
        if sName and sCat == "header" then
            headerProfId = ns.ResolveProfessionIdByName(sName) or headerProfId
        elseif sName and sName ~= "" and sCat ~= "header" then
            local reqProf, reqSkill = nil, nil
            if GetTrainerServiceSkillReq then
                reqProf, reqSkill = GetTrainerServiceSkillReq(i)
            end
            local profId = ns.ResolveProfessionIdByName(reqProf) or headerProfId
            if profId and ns.PROF_BY_ID[profId] then
                if sCat == "used" then
                    recordLearnedName(cdb, profId, sName)
                end
                local cost = GetTrainerServiceCost and GetTrainerServiceCost(i) or 0
                local key = tostring(profId) .. ":" .. ns.NormalizeRecipeTitle(sName)
                if not tc[key] then added = added + 1 end
                tc[key] = {
                    key         = key,
                    name        = sName,
                    profId      = profId,
                    reqSkill    = tonumber(reqSkill) or 0,
                    trainerName = trainerName,
                    npcId       = npcId,
                    uiMapId     = uiMapId,
                    zoneName    = zoneName,
                    x           = x,
                    y           = y,
                    cost        = tonumber(cost) or 0,
                    faction     = ns.playerFaction,
                }
            end
        end
    end

    if added > 0 and ns.scannerReady then
        if ns.MergeDynamicCaches then ns.MergeDynamicCaches() end
        if ns.InvalidateStats then ns.InvalidateStats() end
        if ns.RefreshUI then ns.RefreshUI() end
    end
    return added
end

-- ------------------------------------------------------------------ Manuelles Abhaken (Rechtsklick)
function ns.ToggleManualRecipe(rec)
    if not rec or not rec.key then return end
    local cdb = ensureCharDB()
    if cdb.manualDone[rec.key] then
        cdb.manualDone[rec.key] = nil
        ns.Print(string.format("Manuelles Häkchen für '%s' entfernt.", tostring(rec.name or "Rezept")))
    else
        cdb.manualDone[rec.key] = true
        ns.Print(string.format("'%s' manuell als gelernt markiert.", tostring(rec.name or "Rezept")))
    end
    if ns.InvalidateStats then ns.InvalidateStats() end
    if ns.RefreshUI then ns.RefreshUI() end
end

-- ------------------------------------------------------------------ Events (pcall-geschützt für Classic/Forever 12.x)
local ev = CreateFrame("Frame")
for _, evName in ipairs({
    "ADDON_LOADED",
    "PLAYER_LOGIN",
    "PLAYER_ENTERING_WORLD",
    "SKILL_LINES_CHANGED",
    "LEARNED_SPELL_IN_TAB",
    "NEW_RECIPE_LEARNED",
    "TRADE_SKILL_SHOW",
    "TRADE_SKILL_LIST_UPDATE",
    "TRADE_SKILL_DATA_SOURCE_CHANGED",
    "TRADE_SKILL_UPDATE",
    "CRAFT_SHOW",
    "TRAINER_SHOW",
    "TRAINER_UPDATE",
}) do
    pcall(ev.RegisterEvent, ev, evName)
end

local refreshPending = false
local function scheduleRefresh(delay)
    if refreshPending then return end
    refreshPending = true
    ns.After(delay or 0.4, function()
        refreshPending = false
        ns.UpdatePlayerInfo()
        if ns.InvalidateStats then ns.InvalidateStats() end
        if ns.RefreshUI then ns.RefreshUI() end
    end)
end

local dbInitialized = false
local function initAddonDB()
    if dbInitialized then return end
    dbInitialized = true
    DinoRezeptfortschrittDB = DinoRezeptfortschrittDB or {}
    applyDefaults(DinoRezeptfortschrittDB, DEFAULTS)
    ensureCharDB()
    ns.UpdatePlayerInfo()
    if ns.SetupMinimapButton then pcall(ns.SetupMinimapButton) end
    if ns.SetupProfBookButton then pcall(ns.SetupProfBookButton) end
end

local function installProfHooks()
    if ev.profHooksDone then return end
    ev.profHooksDone = true
    if hooksecurefunc then
        if type(ToggleSpellBook) == "function" then
            pcall(hooksecurefunc, "ToggleSpellBook", function() ns.After(0, ns.SetupProfBookButton) end)
        end
        if type(SpellBookFrame_Update) == "function" then
            pcall(hooksecurefunc, "SpellBookFrame_Update", function() ns.After(0, ns.SetupProfBookButton) end)
        end
        if type(ToggleProfessionsBook) == "function" then
            pcall(hooksecurefunc, "ToggleProfessionsBook", function() ns.After(0, ns.SetupProfBookButton) end)
        end
        if type(ShowUIPanel) == "function" then
            pcall(hooksecurefunc, "ShowUIPanel", function()
                ns.After(0, function()
                    if ns.SetupProfBookButton then pcall(ns.SetupProfBookButton) end
                    if ns.SetupTradeSkillButton then pcall(ns.SetupTradeSkillButton) end
                end)
            end)
        end
    end
end

local questieHooked = false
local function hookQuestieWhenAvailable()
    if questieHooked then return end
    if Questie and Questie.API and type(Questie.API.RegisterOnReady) == "function" then
        questieHooked = true
        pcall(Questie.API.RegisterOnReady, function()
            ns.UpdatePlayerInfo()
            if ns.StartScanner and not ns.scannerStarted and not ns.scannerReady then
                ns.StartScanner()
            end
        end)
    end
end

ev:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 == ADDON then
            initAddonDB()
            hookQuestieWhenAvailable()
        elseif arg1 == "Questie" or arg1 == "QuestieDB" then
            hookQuestieWhenAvailable()
        elseif arg1 == "Blizzard_TradeSkillUI" or arg1 == "Blizzard_Professions" then
            if ns.SetupTradeSkillButton then pcall(ns.SetupTradeSkillButton) end
        elseif type(arg1) == "string" and arg1:sub(1, 9) == "Blizzard_" then
            if ns.SetupProfBookButton then
                pcall(ns.SetupProfBookButton)
                ns.After(0, ns.SetupProfBookButton)
            end
            if ns.SetupTradeSkillButton then
                pcall(ns.SetupTradeSkillButton)
            end
        end
    elseif event == "PLAYER_LOGIN" or event == "PLAYER_ENTERING_WORLD" then
        initAddonDB()
        hookQuestieWhenAvailable()
        ns.UpdatePlayerInfo()
        if ns.SetupTradeSkillButton then pcall(ns.SetupTradeSkillButton) end
        if ns.SetupProfBookButton then
            pcall(ns.SetupProfBookButton)
            installProfHooks()
        end
        ns.After(2.0, function()
            ns.UpdatePlayerInfo()
            hookQuestieWhenAvailable()
            if ns.SetupProfBookButton then pcall(ns.SetupProfBookButton) end
            if ns.SetupTradeSkillButton then pcall(ns.SetupTradeSkillButton) end
            if ns.StartScanner and not ns.scannerStarted and not ns.scannerReady then
                ns.StartScanner()
            end
        end)
    elseif event == "SKILL_LINES_CHANGED" then
        scheduleRefresh(0.3)
    elseif event == "NEW_RECIPE_LEARNED" then
        local sid = tonumber(arg1)
        if sid and sid > 0 then
            local cdb = ensureCharDB()
            cdb.learnedSpells[sid] = true
        end
        scheduleRefresh(0.3)
    elseif event == "LEARNED_SPELL_IN_TAB" then
        scheduleRefresh(0.4)
    elseif event == "TRADE_SKILL_SHOW" or event == "TRADE_SKILL_DATA_SOURCE_CHANGED" or event == "TRADE_SKILL_LIST_UPDATE" or event == "TRADE_SKILL_UPDATE" or event == "CRAFT_SHOW" then
        if ns.SetupTradeSkillButton then pcall(ns.SetupTradeSkillButton) end
        pcall(ns.ScanPlayerTradeSkill)
        ns.After(0.2, function() pcall(ns.ScanPlayerTradeSkill) end)
        ns.After(0.8, function() pcall(ns.ScanPlayerTradeSkill) end)
    elseif event == "TRAINER_SHOW" or event == "TRAINER_UPDATE" then
        ns.After(0.15, ns.ScanActiveTrainer)
    end
end)
