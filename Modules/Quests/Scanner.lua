-- Dino_Questfortschritt · Scanner für WoW Forever (Questie-Datenbank, rein lesend, OHNE Klassenquests!)
local _, _m = ...
local ns = _m.Quests

ns.scannerStarted = false
ns.scannerReady   = false
ns.scanProgress   = 0
ns.scanTotal      = 0

ns.quests     = {} -- [questId] = QuestRecord
ns.questList  = {} -- sortierte Liste aller gültigen WoW-Forever-Quests (ohne Klassenquests)
ns.zones      = {} -- [zoneId] = { id, name, normName, catId, catName, quests = { qRec, ... } }
ns.categories = {} -- sortierte Liste { id, name, zones = { zRec, ... } }
ns.drops        = {} -- Liste aller Quest-Drops (Starter-Drops & Ziel-Drops)
ns.dungeons        = {} -- nach Stufe geordnete Liste aller Dungeons { id, name, minLevel, maxLevel, quests = { qRec, ... } }
ns.repeatables     = {} -- Liste aller wiederholbaren Quests (Dailies, Ruf-Abgaben, Stoffspenden, Verfügungen etc.)
ns.repeatablesById = {} -- [questId] = RepeatableRecord
ns.books           = {} -- Liste aller Bücherei-Quests (Unterstadt / Sturmwind Bibliothek)
ns.booksById       = {} -- [questId] = BookRecord
ns.charQuests      = {} -- Liste aller Klassen- & Berufs-Quests (eigenes Extra-Fenster)
ns.charQuestsById  = {} -- [questId] = CharQuestRecord
ns.itemToQuests    = {} -- [itemId] = { qid1, qid2, ... } (für Taschen-Quest-Item-Prüfung)

local QuestieDB, ZoneDB, DropDB, QuestieCorrections, QuestieQuestBlacklist, QuestieEvent, QuestiePlayer, QuestieProfessions, l10n

local function safeImport(name)
    if not QuestieLoader or type(QuestieLoader.ImportModule) ~= "function" then return nil end
    local ok, mod = pcall(QuestieLoader.ImportModule, QuestieLoader, name)
    return ok and mod or nil
end

-- 64-Bit-sichere Rassen-Bits für WoW Forever (inkl. Skyborne 2^32 & 2^33)
local ALLIANCE_RACE_BITS = {
    1,          -- Mensch
    4,          -- Zwerg
    8,          -- Nachtelf
    64,         -- Gnom
    1024,       -- Draenei
    2097152,    -- Worgen
    16777216,   -- Pandaren (Allianz)
    4294967296, -- Himmelsgeborene / Skyborne (Allianz, WoW Forever)
}

local HORDE_RACE_BITS = {
    2,          -- Orc
    16,         -- Untoter
    32,         -- Tauren
    128,        -- Troll
    256,        -- Goblin
    512,        -- Blutelf
    33554432,   -- Pandaren (Horde)
    8589934592, -- Himmelsgeborene / Skyborne (Horde, WoW Forever)
}

-- Klassen-SortKeys: Werden zu 100% ausgeklammert!
local CLASS_SORT_IDS = {
    [-61]  = true, -- Hexenmeister
    [-81]  = true, -- Krieger
    [-82]  = true, -- Schamane
    [-141] = true, -- Paladin
    [-161] = true, -- Magier
    [-162] = true, -- Schurke
    [-261] = true, -- Jäger
    [-262] = true, -- Priester
    [-263] = true, -- Druide
    [-372] = true, -- Todesritter
    [-395] = true, -- Mönch
}

local CLASS_SORT_TO_MASK = {
    [-81]  = 1,    -- Krieger
    [-141] = 2,    -- Paladin
    [-261] = 4,    -- Jäger
    [-162] = 8,    -- Schurke
    [-262] = 16,   -- Priester
    [-372] = 32,   -- Todesritter
    [-82]  = 64,   -- Schamane
    [-161] = 128,  -- Magier
    [-61]  = 256,  -- Hexenmeister
    [-395] = 512,  -- Mönch
    [-263] = 1024, -- Druide
}

local CLASS_MASK_NAMES_DE = {
    { 1,    "Krieger" },
    { 2,    "Paladin" },
    { 4,    "Jäger" },
    { 8,    "Schurke" },
    { 16,   "Priester" },
    { 32,   "Todesritter" },
    { 64,   "Schamane" },
    { 128,  "Magier" },
    { 256,  "Hexenmeister" },
    { 512,  "Mönch" },
    { 1024, "Druide" },
}

-- Berufe-, Handwerks- & Camping-Kategorien (inkl. Startgebiets-Berufequests): Werden zu 100% ausgeklammert!
local PROFESSION_SORT_IDS = {
    [-24]   = true, -- Kräuterkunde
    [-101]  = true, -- Angeln
    [-121]  = true, -- Schmiedekunst
    [-181]  = true, -- Alchemie
    [-182]  = true, -- Lederverarbeitung
    [-201]  = true, -- Ingenieurskunst
    [-264]  = true, -- Schneiderei
    [-304]  = true, -- Kochkunst
    [-324]  = true, -- Erste Hilfe
    [-371]  = true, -- Inschriftenkunde
    [-373]  = true, -- Juwelenschleifen
    [-377]  = true, -- Archäologie
    [-500]  = true, -- Kürschnerei
    [-501]  = true, -- Bergbau
    [-502]  = true, -- Verzauberkunst
    [-666]  = true, -- Camping (Forever)
}

local PROF_SORT_TO_SKILL_ID = {
    [-24]  = 182,
    [-101] = 356,
    [-121] = 164,
    [-181] = 171,
    [-182] = 165,
    [-201] = 202,
    [-264] = 197,
    [-304] = 185,
    [-324] = 129,
    [-371] = 773,
    [-373] = 755,
    [-377] = 794,
    [-500] = 393,
    [-501] = 186,
    [-502] = 333,
}

local PROF_SKILL_NAMES_DE = {
    [129] = "Erste Hilfe",
    [164] = "Schmiedekunst",
    [165] = "Lederverarbeitung",
    [171] = "Alchemie",
    [182] = "Kräuterkunde",
    [185] = "Kochkunst",
    [186] = "Bergbau",
    [197] = "Schneiderei",
    [202] = "Ingenieurskunst",
    [333] = "Verzauberkunst",
    [356] = "Angeln",
    [393] = "Kürschnerei",
    [755] = "Juwelenschleifen",
    [773] = "Inschriftenkunde",
    [794] = "Archäologie",
}

-- Nicht-Forever-Saison-Kategorien & reine Material-/Ruf-Abgabekategorien: Werden ausgeklammert!
local NON_FOREVER_SORT_IDS = {
    [-641] = true, -- Nightmare Incursions (SoD)
    [-644] = true, -- Blackrock Eruption (SoD)
    [-662] = true, -- Titan-Reforged Realm
    [-365] = true, -- Kriegsanstrengungen von Ahn'Qiraj (reine Materialabgaben)
    [-367] = true, -- Reine Ruf-Abgaben
}

-- Stoffspenden ("Spendet Wolle/Seide/Magiestoff/Runenstoff" inkl. WoW Forever Skyborne)
-- sowie einmalige Vor-Abgaben für endlos wiederholbare Ruf-/Material-Turn-ins: komplett ausgeklammert!
local REPEATABLE_TURNIN_BLACKLIST = {
    -- Stoffspenden Classic (Sturmwind, Eisenschmiede, Darnassus, Orgrimmar, Unterstadt, Donnerfels, Dunkelspeertrolle, Gnome)
    [7791] = true, [7792] = true, [7793] = true, [7794] = true, [7795] = true, [7796] = true,
    [7798] = true, [7799] = true, [7800] = true, [7801] = true, [7802] = true, [7803] = true,
    [7804] = true, [7805] = true, [7806] = true, [7807] = true, [7808] = true, [7809] = true,
    [7811] = true, [7812] = true, [7813] = true, [7814] = true, [7817] = true, [7818] = true,
    [7819] = true, [7820] = true, [7821] = true, [7822] = true, [7823] = true, [7824] = true,
    [7825] = true, [7826] = true, [7827] = true, [7831] = true, [7832] = true, [7833] = true,
    [7834] = true, [7835] = true, [7836] = true, [7837] = true,
    -- Stoffspenden WoW Forever (Skyborne / Neue Fraktionsquartiermeister)
    [99191] = true, [99192] = true, [99193] = true, [99194] = true, [99195] = true,
    [99196] = true, [99197] = true, [99198] = true, [99199] = true, [99200] = true,
    -- Morgenkorn / Morrowgrain Abgaben
    [3781] = true, [3782] = true, [3785] = true, [3786] = true, [3791] = true,
    [3792] = true, [3803] = true, [3804] = true,
    -- Teufelswald-Salben (Salve via Hunting/Mining/Gathering/Skinning/Disenchanting)
    [5882] = true, [5883] = true, [5884] = true, [5885] = true, [5886] = true,
    [5887] = true, [5888] = true, [5889] = true, [5890] = true, [5891] = true,
    -- Verwüstete Lande Buff-Turn-ins & Kum'isha
    [2521] = true, [2581] = true, [2583] = true, [2585] = true, [2601] = true, [2603] = true,
    -- Sonstige Ruf-/Material-/Kopfgeld-Vorabgaben & Legacy-Promos
    [1707] = true, [2880] = true, [3501] = true, [3639] = true, [3641] = true, [3643] = true,
    [4972] = true, [5518] = true, [5525] = true, [6031] = true, [7003] = true, [7223] = true,
    [7224] = true, [7721] = true, [8318] = true, [8323] = true, [8348] = true, [8352] = true,
    [8361] = true, [8367] = true, [8371] = true, [8464] = true, [9124] = true, [9126] = true,
    [9128] = true, [9131] = true, [9136] = true, [9141] = true, [93165] = true,
    -- Nicht erspielbare Promo-/Legacy-Belohnungen & Frachtkisten-Turn-ins
    [60860] = true, [60870] = true, [96339] = true, [96383] = true, [93862] = true,
    [91899] = true, [91900] = true, [91901] = true, [91902] = true, [91903] = true,
    [91904] = true, [91905] = true, [91906] = true, [91907] = true,
}

-- Reit- & Reittier-Quests (Stufe 40 & 60 Reitkunst / Erstes Reittier / Classic Mount-Tausch): komplett ausklammern
local RIDING_QUEST_BLACKLIST = {
    -- Stufe 40 Reitkunst & Erstes Reittier (inkl. WoW Forever Himmelsgeborene)
    [95511] = true, [96982] = true, [96989] = true, [96994] = true, [96996] = true,
    [96997] = true, [97017] = true, [97018] = true, [97045] = true, [97046] = true,
    [97074] = true, [97170] = true, [97171] = true, [97188] = true, [97194] = true,
    [97200] = true, [97203] = true, [97204] = true, [97205] = true, [97446] = true,
    [98166] = true, [99326] = true,
    -- Stufe 60 Schnelles Reiten & Episches Reittier
    [99201] = true, [99202] = true, [99203] = true, [99204] = true, [99205] = true,
    [99206] = true, [99207] = true, [99208] = true, [99209] = true, [99210] = true,
    [99211] = true, [99212] = true, [99213] = true, [99214] = true, [99215] = true,
    [99216] = true, [99217] = true, [99218] = true, [99366] = true, [99367] = true,
    -- Classic Mount-Umtausch-Quests
    [7660]  = true, [7661]  = true, [7662]  = true, [7663]  = true, [7664]  = true,
    [7665]  = true, [7671]  = true, [7672]  = true, [7673]  = true, [7674]  = true,
    [7675]  = true, [7676]  = true, [7677]  = true, [7678]  = true,
    -- Durotar Supply & Logistics / Handelsruf-Einführungsquests (nicht Teil der regulären 100%-Gebietswertung)
    [95819] = true, -- Sign Me Up! / Lizenzvertrag (Brachland)
    [98248] = true, -- Shipping Label (Brachland, Durotar Supply & Logistics)
}

-- Einmalige Spezial-Quests, die in der DBC sf=1 tragen, aber normale einmalige Quests sind
local ONE_TIME_REPEATABLE_WHITELIST = {
    [2882]  = true, -- Cuergos Gold (Tanaris)
    [3861]  = true, -- GACK! / CLUCK! (Westfall-Huhn)
    [97583] = true, -- WRIGGLE. (Forever-Schleim)
}

local function isDonationOrRepeatableName(name)
    if type(name) ~= "string" then return false end
    local n = ns.norm(name)
    if n:find("^spendet wolle") or n:find("^spendet seide") or n:find("^spendet magiestoff")
        or n:find("^spendet runenstoff") or n:find("^spendet leinen") or n:find("^noch mehr runenstoff")
        or n:find("^a donation of ") or n:find("^additional runecloth")
    then
        return true
    end
    return false
end

-- Schlachtfelder in WoW Forever (inkl. Dunkelspeerinseln)
local BG_ZONE_IDS = {
    [-25]   = true, -- Schlachtfelder
    [2597]  = true, -- Alteractal
    [3277]  = true, -- Kriegshymnenschlucht
    [3358]  = true, -- Arathibecken
    [16606] = true, -- Dunkelspeerinseln (WoW Forever)
}

-- Schlachtzug-Instanzen (Raids) in Classic & WoW Forever
local RAID_ZONE_IDS = {
    [-41]  = false,
    [1977] = true, -- Zul'Gurub
    [2159] = true, -- Onyxias Hort
    [2677] = true, -- Pechschwingenhort
    [2717] = true, -- Geschmolzener Kern
    [3428] = true, -- Tempel von Ahn'Qiraj (AQ40)
    [3429] = true, -- Ruinen von Ahn'Qiraj (AQ20)
    [3456] = true, -- Naxxramas
}

-- Dungeon-Subzonen, die in QuestieDB eine Outdoor-Parentzone haben, aber vollständig zum Dungeon gehören
local DUNGEON_SUBZONE_TO_INSTANCE = {
    [133]  = 721,  -- Gnomeregan
    [978]  = 1176, -- Zul'Farrak
    [1417] = 1477, -- Der Tempel von Atal'Hakkar (Versunkener Tempel)
    [1517] = 1337, -- Uldaman
    [1717] = 491,  -- Kral der Klingenhauer
}

-- Hauptstädte & reine Hauptstadt-Instanzen (für strikte Fraktions-Trennung bei Dungeons & Drops!)
local ALLIANCE_CAPITAL_ZONES = {
    [1519]  = true, -- Sturmwind
    [1537]  = true, -- Eisenschmiede
    [1657]  = true, -- Darnassus
    [717]   = true, -- Das Verlies (in Sturmwind)
    [16919] = true, -- Die Halle der Thane (in Eisenschmiede)
}

local HORDE_CAPITAL_ZONES = {
    [1497] = true, -- Unterstadt
    [1637] = true, -- Orgrimmar
    [1638] = true, -- Donnerfels
    [2437] = true, -- Flammenschlund (in Orgrimmar)
}

-- Fraktions-Kerngebiete (Allianz- vs. Horde-Territorium) für farbliche Gegenfraktions-Markierung
local ZONE_TERRITORY = {
    -- Allianz-Gebiete
    [1]    = "Alliance", -- Dun Morogh
    [10]   = "Alliance", -- Dämmerwald (Duskwood)
    [11]   = "Alliance", -- Sumpfland (Wetlands)
    [12]   = "Alliance", -- Wald von Elwynn
    [38]   = "Alliance", -- Loch Modan
    [40]   = "Alliance", -- Westfall
    [44]   = "Alliance", -- Rotkammgebirge (Redridge Mountains)
    [141]  = "Alliance", -- Teldrassil
    [148]  = "Alliance", -- Dunkelküste (Darkshore)
    [1519] = "Alliance", -- Sturmwind (Stormwind City)
    [1537] = "Alliance", -- Eisenschmiede (Ironforge)
    [1657] = "Alliance", -- Darnassus
    -- Horde-Gebiete
    [14]   = "Horde",    -- Durotar
    [17]   = "Horde",    -- Brachland (The Barrens)
    [85]   = "Horde",    -- Tirisfal
    [130]  = "Horde",    -- Silberwald (Silverpine Forest)
    [215]  = "Horde",    -- Mulgore
    [1497] = "Horde",    -- Unterstadt (Undercity)
    [1637] = "Horde",    -- Orgrimmar
    [1638] = "Horde",    -- Donnerfels (Thunder Bluff)
}

-- Erkennt Handwerksverfügungen (Craftsman's Writs in WoW Forever & Kapelle des Hoffnungsvollen Lichts)
local function isCraftingWritQuest(qid, zoneOrSort, name)
    if zoneOrSort == 16941 or qid == 9142 or (qid >= 9178 and qid <= 9206) then
        return true
    end
    if type(name) == "string" then
        local n = ns.norm(name)
        if n:find("^handwerksverfugung") or n:find("^craftsman's writ") then
            return true
        end
    end
    return false
end

-- WoW Forever Bücherei-Quests (Unterstadt / Sturmwind Bibliothek)
local LIBRARY_BOOK_QUEST_IDS = {
    [78124] = true, [78127] = true, [78142] = true, [78143] = true, [78145] = true,
    [78146] = true, [78147] = true, [78148] = true, [78149] = true, [78150] = true,
    [79091] = true, [79092] = true, [79093] = true, [79094] = true, [79095] = true,
    [79096] = true, [79097] = true, [79535] = true, [79536] = true, [79947] = true,
    [79948] = true, [79949] = true, [79950] = true, [79951] = true, [79952] = true,
    [79953] = true, [81947] = true, [81949] = true, [81951] = true, [81952] = true,
    [81953] = true, [81954] = true, [81955] = true, [81956] = true, [82084] = true,
    [82208] = true, [84394] = true, [84395] = true, [84396] = true, [84397] = true,
    [84398] = true, [84399] = true, [84400] = true, [84401] = true, [84402] = true,
    [97286] = true,
}
local LIBRARY_NPC_IDS = {
    [211022] = true, -- Owen Thadd (Unterstadt)
    [211033] = true, -- Garion Wendell (Sturmwind)
}
-- Strikt fraktionsgebundene Bücherei-Quests (Bücher im reinen Allianz- bzw. Horde-Gebiet sind nur für die jeweilige Fraktion verfügbar)
local LIBRARY_BOOK_FACTION = {
    -- Allianz-Bücher
    [78124] = "Alliance", -- Nar'thalas Almanac (Dunkelküste)
    [78142] = "Alliance", -- Bewitchments and Glamours (Westfall)
    [78146] = "Alliance", -- Goaz Scrolls (Sumpfland)
    [78147] = "Alliance", -- Crimes Against Anatomy (Dämmerwald)
    [78148] = "Alliance", -- Runes of the Sorcerer-Kings (Loch Modan)
    [79091] = "Alliance", -- Archmage Antonidas: The Unabridged Autobiography (Eisenschmiede)
    [79092] = "Alliance", -- Archmage Theocritus' Research Journal (Wald von Elwynn)
    [79093] = "Alliance", -- Rumi of Gnomeregan: The Collected Works (Loch Modan / Westfall)
    -- Horde-Bücher
    [78127] = "Horde",    -- The Dalaran Digest (Silberwald)
    [78143] = "Horde",    -- Secrets of the Dreamers (Brachland)
    [78145] = "Horde",    -- Arcanic Systems Manual (Brachland)
    [79094] = "Horde",    -- The Lessons of Ta'zo (Orgrimmar)
    [79095] = "Horde",    -- The Apothecary's Metaphysical Primer (Tirisfal)
    [79096] = "Horde",    -- Ataeric: On Arcane Curiosities (Silberwald)
    [79097] = "Horde",    -- Baxtan: On Destructive Magics (Brachland)
}

local function hasAnyLibraryNpc(npcList)
    if type(npcList) ~= "table" then return false end
    for i = 1, #npcList do
        if LIBRARY_NPC_IDS[npcList[i]] then return true end
    end
    return false
end

local function isLibraryBookQuest(qid, startedBy, finishedBy)
    if LIBRARY_BOOK_QUEST_IDS[qid] then return true end
    if type(startedBy) == "table" and hasAnyLibraryNpc(startedBy[1]) then return true end
    if type(finishedBy) == "table" and hasAnyLibraryNpc(finishedBy[1]) then return true end
    return false
end

-- Liefert "Alliance" (Horde-Spieler in Allianz-Gebiet -> bläulich) bzw. "Horde" (Allianz-Spieler in Horde-Gebiet -> rötlich)
function ns.GetCrossTerritoryKind(zoneTerritory, faction)
    if not zoneTerritory then return nil end
    faction = faction or ns.GetViewFaction()
    if faction == "Horde" and zoneTerritory == "Alliance" then
        return "Alliance"
    elseif faction == "Alliance" and zoneTerritory == "Horde" then
        return "Horde"
    end
    return nil
end

-- Saisonale Feiertage & zeitlich begrenzte Weltereignisse
local HOLIDAY_SORT_IDS = {
    [-21]  = true, -- Schlotternächte
    [-22]  = true, -- Saisonal
    [-41]  = true, -- Tag der Toten
    [-284] = true, -- Spezial / Feiertags-Events
    [-364] = true, -- Dunkelmond-Jahrmarkt
    [-366] = true, -- Mondfest
    [-368] = true, -- Invasion der Geißel (Weltereignis)
    [-369] = true, -- Sonnenwendfest
    [-370] = true, -- Braufest
    [-374] = true, -- Nobelgarten
    [-375] = true, -- Pilgerfreudenfest
    [-376] = true, -- Liebe liegt in der Luft
    [-378] = true, -- Kinderwoche
    [-402] = true, -- Erntedankfest
    [-404] = true, -- Winterhauchfest
}

-- WoW-Forever-Kategorien (schlank & übersichtlich wie im Erfolgsfenster, OHNE Klassen- & Berufsquests!)
local CATEGORY_ORDER = { 1, 2, 8, 9, 10, 13, 14 }

local CATEGORY_NAMES_DE = {
    [1]  = "Östliche Königreiche",
    [2]  = "Kalimdor",
    [8]  = "Die Insel Zephras",
    [9]  = "Dungeons & Schlachtzüge",
    [10] = "Schlachtfelder (PvP)",
    [13] = "Weltereignisse & Feiertage",
    [14] = "Handwerksverfügungen",
}

-- Feste Zuordnungen & deutsche Namen für spezielle / neue WoW-Forever-Gebiete
local FOREVER_ZONE_OVERRIDES = {
    -- Neue offene Zonen in WoW Forever
    [16591] = { catId = 1,  de = "Flussauen (Riverglades)", en = "Riverglades" },
    [16651] = { catId = 2,  de = "Shen'dralas",             en = "Shen'dralas" },
    [16593] = { catId = 8,  de = "Die Insel Zephras",       en = "Zephras Isle" },
    -- Neue WoW-Forever-Dungeons & Instanzen
    [16544] = { catId = 9,  de = "Stadt Dalaran",                en = "City of Dalaran" },
    [16550] = { catId = 9,  de = "Die Versunkene Stadt",         en = "The Drowned City" },
    [16554] = { catId = 9,  de = "Schwarzschlundfeste",          en = "Blackmaw Hold" },
    [16611] = { catId = 9,  de = "Ruinen von Lordaeron",         en = "Ruins of Lordaeron" },
    [16620] = { catId = 9,  de = "Gefängnis von Alcaz",          en = "Alcaz Prison" },
    [16667] = { catId = 9,  de = "Die Terrasse des Formers",     en = "The Shaper's Terrace" },
    [16732] = { catId = 9,  de = "Ausgrabungsstätte: Sumpfland", en = "Excavation Site: Wetlands" },
    [16842] = { catId = 9,  de = "Festung Krol'dok",             en = "Krol'dok Stronghold" },
    [16919] = { catId = 9,  de = "Die Halle der Thane",          en = "The Hall of Thanes" },
    -- Neues WoW-Forever-Schlachtfeld
    [16606] = { catId = 10, de = "Dunkelspeerinseln",            en = "Darkspear Islands" },
    -- Spezial-Kategorie in Forever
    [-660]  = { catId = 13, de = "Der Hohe Orden",               en = "The High Order" },
    [16941] = { catId = 14, de = "Handwerksverfügungen",         en = "Craftsman's Writs" },
}

local SPECIAL_ZONE_FALLBACK_DE = {
    [-1]    = "Episch",
    [-21]   = "Schlotternächte",
    [-22]   = "Saisonal",
    [-23]   = "Unterstadt",
    [-24]   = "Kräuterkunde",
    [-25]   = "Schlachtfelder",
    [-101]  = "Angeln",
    [-121]  = "Schmiedekunst",
    [-181]  = "Alchemie",
    [-182]  = "Lederverarbeitung",
    [-201]  = "Ingenieurskunst",
    [-221]  = "Schatzkarte",
    [-264]  = "Schneiderei",
    [-284]  = "Spezial",
    [-304]  = "Kochkunst",
    [-324]  = "Erste Hilfe",
    [-344]  = "Legendär",
    [-364]  = "Dunkelmond-Jahrmarkt",
    [-365]  = "Krieg von Ahn'Qiraj",
    [-366]  = "Mondfest",
    [-367]  = "Ruf",
    [-368]  = "Invasion der Geißel",
    [-369]  = "Sonnenwendfest",
    [-370]  = "Braufest",
    [-376]  = "Liebe liegt in der Luft",
    [-378]  = "Kinderwoche",
    [-402]  = "Erntedankfest",
    [-404]  = "Winterhauchfest",
    [-660]  = "Der Hohe Orden",
    [-666]  = "Camping (Forever)",
    [-1000] = "Allgemein & Spezial",
    [16941] = "Handwerksverfügungen",
}

local function tr(text)
    if not text or text == "" then return nil end
    if type(l10n) == "table" or type(l10n) == "function" then
        local ok, res = pcall(l10n, text)
        if ok and type(res) == "string" and res ~= "" then
            return res
        end
    end
    return text
end

local zoneMetaCache = {}
local npcNameCache  = {}
local npcZoneCache  = {}
local objNameCache  = {}

local function buildZoneLookupTables()
    wipe(zoneMetaCache)
    local isDE = (GetLocale and GetLocale() == "deDE")

    -- Nur WoW-Forever-relevante Kategorien aus Questie übernehmen (keine Fremd-Expansions, keine Klassen, kein Handwerk!)
    if l10n and type(l10n.zoneCategoryLookup) == "table" then
        for _, catId in ipairs({ 1, 2, 8, 13, 9, 10 }) do
            local entries = l10n.zoneCategoryLookup[catId]
            if type(entries) == "table" then
                local catName = CATEGORY_NAMES_DE[catId] or "Sonstiges"
                for zId, rawZoneName in pairs(entries) do
                    if type(rawZoneName) == "string"
                        and not CLASS_SORT_IDS[zId]
                        and not PROFESSION_SORT_IDS[zId]
                        and not NON_FOREVER_SORT_IDS[zId]
                    then
                        local zName = tr(rawZoneName)
                        if zId > 0 and C_Map and C_Map.GetAreaInfo then
                            local areaName = C_Map.GetAreaInfo(zId)
                            if areaName and areaName ~= "" then
                                zName = areaName
                            end
                        end
                        zoneMetaCache[zId] = {
                            catId   = catId,
                            catName = catName,
                            name    = zName or SPECIAL_ZONE_FALLBACK_DE[zId] or rawZoneName,
                        }
                    end
                end
            end
        end
    end

    -- WoW-Forever-Spezialzonen gezielt setzen/veredeln
    for zId, ov in pairs(FOREVER_ZONE_OVERRIDES) do
        local clientName = (zId > 0 and C_Map and C_Map.GetAreaInfo and C_Map.GetAreaInfo(zId)) or nil
        local finalName = (clientName and clientName ~= "") and clientName or (isDE and ov.de or ov.en)
        zoneMetaCache[zId] = {
            catId   = ov.catId,
            catName = CATEGORY_NAMES_DE[ov.catId],
            name    = finalName,
        }
    end
end

local function resolveZoneMeta(zoneId)
    if zoneMetaCache[zoneId] then
        return zoneMetaCache[zoneId]
    end
    local name
    local catId = 13
    if zoneId > 0 then
        if ZoneDB and ZoneDB.IsDungeonZone and ZoneDB.IsDungeonZone(zoneId) then
            catId = 9
            if ZoneDB.GetLocalizedDungeonName then
                name = ZoneDB:GetLocalizedDungeonName(zoneId)
            end
        elseif BG_ZONE_IDS[zoneId] then
            catId = 10
        else
            catId = 1
        end
        if not name and C_Map and C_Map.GetAreaInfo then
            name = C_Map.GetAreaInfo(zoneId)
        end
    else
        catId = BG_ZONE_IDS[zoneId] and 10 or 13
        if l10n and l10n.questCategoryLookup and l10n.questCategoryLookup[zoneId] then
            name = tr(l10n.questCategoryLookup[zoneId])
        end
    end
    name = name or SPECIAL_ZONE_FALLBACK_DE[zoneId] or ("Gebiet #" .. tostring(zoneId))
    local meta = { catId = catId, catName = CATEGORY_NAMES_DE[catId] or "Spezial", name = name }
    zoneMetaCache[zoneId] = meta
    return meta
end

function ns.GetNpcName(npcId)
    if not npcId then return nil end
    if npcNameCache[npcId] ~= nil then return npcNameCache[npcId] or nil end
    local name = QuestieDB and QuestieDB.QueryNPCSingle and QuestieDB.QueryNPCSingle(npcId, "name")
    npcNameCache[npcId] = name or false
    return name
end

function ns.GetObjectName(objId)
    if not objId then return nil end
    if objNameCache[objId] ~= nil then return objNameCache[objId] or nil end
    local name = QuestieDB and QuestieDB.QueryObjectSingle and QuestieDB.QueryObjectSingle(objId, "name")
    objNameCache[objId] = name or false
    return name
end

function ns.GetNpcPrimarySpawn(npcId)
    if not npcId or not QuestieDB or not QuestieDB.QueryNPCSingle then return nil, nil, nil end
    local zId = QuestieDB.QueryNPCSingle(npcId, "zoneID")
    local spawns = QuestieDB.QueryNPCSingle(npcId, "spawns")
    local bestZone, x, y = zId, nil, nil
    if type(spawns) == "table" then
        if bestZone and spawns[bestZone] and spawns[bestZone][1] then
            x, y = spawns[bestZone][1][1], spawns[bestZone][1][2]
        else
            for sz, coords in pairs(spawns) do
                if type(coords) == "table" and coords[1] then
                    bestZone = sz
                    x, y = coords[1][1], coords[1][2]
                    break
                end
            end
        end
    end
    if bestZone and bestZone > 0 and ZoneDB and ZoneDB.GetParentZoneId then
        local parent = ZoneDB:GetParentZoneId(bestZone)
        if parent and parent > 0 then bestZone = parent end
    end
    return bestZone, x, y
end

function ns.GetObjectPrimarySpawn(objId)
    if not objId or not QuestieDB or not QuestieDB.QueryObjectSingle then return nil, nil, nil end
    local zId = QuestieDB.QueryObjectSingle(objId, "zoneID")
    local spawns = QuestieDB.QueryObjectSingle(objId, "spawns")
    local bestZone, x, y = zId, nil, nil
    if type(spawns) == "table" then
        for sz, coords in pairs(spawns) do
            if type(coords) == "table" and coords[1] then
                bestZone = sz
                x, y = coords[1][1], coords[1][2]
                break
            end
        end
    end
    if bestZone and bestZone > 0 and ZoneDB and ZoneDB.GetParentZoneId then
        local parent = ZoneDB:GetParentZoneId(bestZone)
        if parent and parent > 0 then bestZone = parent end
    end
    return bestZone, x, y
end

local function getNpcZoneCached(npcId)
    if not npcId then return nil end
    if npcZoneCache[npcId] ~= nil then return npcZoneCache[npcId] or nil end
    local z = ns.GetNpcPrimarySpawn(npcId)
    npcZoneCache[npcId] = z or false
    return z
end

function ns.GetUiMapIdForZone(zoneId)
    if not zoneId or zoneId <= 0 or not ZoneDB or not ZoneDB.GetUiMapIdByAreaId then return nil end
    local ok, uiMapId = pcall(ZoneDB.GetUiMapIdByAreaId, ZoneDB, zoneId)
    if ok and uiMapId and uiMapId > 0 then return uiMapId end
    if ZoneDB.GetDungeonLocation then
        local okL, locs = pcall(ZoneDB.GetDungeonLocation, ZoneDB, zoneId)
        if okL and type(locs) == "table" and type(locs[1]) == "table" and locs[1][1] then
            local okM, mapId = pcall(ZoneDB.GetUiMapIdByAreaId, ZoneDB, locs[1][1])
            if okM and mapId and mapId > 0 then return mapId end
        end
    end
    return nil
end

function ns.FindZoneByNameText(text)
    local q = ns.norm(text or "")
    if q == "" then return nil end
    local exact, partial = nil, nil
    for zId, zRec in pairs(ns.zones) do
        if zRec.normName == q then
            exact = zId
            break
        elseif not partial and zRec.normName and zRec.normName:find(q, 1, true) then
            partial = zId
        end
    end
    return exact or partial
end

function ns.GetZoneIdForUiMap(uiMapId)
    if not uiMapId or not ZoneDB or not ZoneDB.GetAreaIdByUiMapId then return nil end
    local ok, z = pcall(ZoneDB.GetAreaIdByUiMapId, ZoneDB, uiMapId)
    if ok and z and z > 0 then
        local pz = ZoneDB.GetParentZoneId and ZoneDB:GetParentZoneId(z)
        z = (pz and pz > 0) and pz or z
        if ns.zones[z] then return z end
    end
    return nil
end

function ns.GetPlayerZoneId()
    if QuestiePlayer and QuestiePlayer.GetCurrentZoneId then
        local ok, z = pcall(QuestiePlayer.GetCurrentZoneId, QuestiePlayer)
        if ok and z and z > 0 then
            if ZoneDB and ZoneDB.GetParentZoneId then
                local pz = ZoneDB:GetParentZoneId(z)
                if pz and pz > 0 then z = pz end
            end
            if ns.zones[z] then return z end
        end
    end
    if C_Map and C_Map.GetBestMapForUnit and ZoneDB and ZoneDB.GetAreaIdByUiMapId then
        local uiMapId = C_Map.GetBestMapForUnit("player")
        if uiMapId then
            local ok, z = pcall(ZoneDB.GetAreaIdByUiMapId, ZoneDB, uiMapId)
            if ok and z and z > 0 then
                local pz = ZoneDB.GetParentZoneId and ZoneDB:GetParentZoneId(z)
                z = (pz and pz > 0) and pz or z
                if ns.zones[z] then return z end
            end
        end
    end
    -- Fallback über aktuellen Zonennamen des Spielers (z. B. "Sümpfe des Elends")
    if GetRealZoneText then
        local rz = ns.norm(GetRealZoneText() or "")
        if rz ~= "" then
            for zId, zRec in pairs(ns.zones) do
                if zRec.normName == rz then
                    return zId
                end
            end
        end
    end
    -- Letzter Fallback: aktuell geöffnete Karte im WorldMapFrame
    if WorldMapFrame and WorldMapFrame:IsShown() and type(WorldMapFrame.GetMapID) == "function" and ZoneDB and ZoneDB.GetAreaIdByUiMapId then
        local okM, mapId = pcall(WorldMapFrame.GetMapID, WorldMapFrame)
        if okM and mapId then
            local okZ, z = pcall(ZoneDB.GetAreaIdByUiMapId, ZoneDB, mapId)
            if okZ and z and z > 0 then
                local pz = ZoneDB.GetParentZoneId and ZoneDB:GetParentZoneId(z)
                z = (pz and pz > 0) and pz or z
                if ns.zones[z] then return z end
            end
        end
    end
    return nil
end

local function classifyQuestFaction(requiredRaces, startedBy, finishedBy, zoneId)
    if requiredRaces and requiredRaces > 0 then
        local hasA, hasH = false, false
        for i = 1, #ALLIANCE_RACE_BITS do
            if ns.HasBit(requiredRaces, ALLIANCE_RACE_BITS[i]) then
                hasA = true
                break
            end
        end
        for i = 1, #HORDE_RACE_BITS do
            if ns.HasBit(requiredRaces, HORDE_RACE_BITS[i]) then
                hasH = true
                break
            end
        end
        if not hasA and not hasH and QuestieDB and QuestieDB.raceKeys then
            local aMask = QuestieDB.raceKeys.ALL_ALLIANCE
            local hMask = QuestieDB.raceKeys.ALL_HORDE
            if aMask and requiredRaces == aMask then hasA = true end
            if hMask and requiredRaces == hMask then hasH = true end
        end
        if hasA and not hasH then return "Alliance" end
        if hasH and not hasA then return "Horde" end
        if hasA and hasH then return "Both" end
    end

    -- Reine Hauptstadt-Instanzen sind nur für die jeweilige Fraktion annehmbar/betretbar
    if zoneId == 717 or zoneId == 16919 then
        return "Alliance"
    elseif zoneId == 2437 then
        return "Horde"
    end

    if QuestieDB and QuestieDB.QueryNPCSingle then
        for _, group in ipairs({ startedBy, finishedBy }) do
            local npcs = type(group) == "table" and group[1]
            if type(npcs) == "table" and #npcs > 0 then
                local seenA, seenH = false, false
                for i = 1, #npcs do
                    local f = QuestieDB.QueryNPCSingle(npcs[i], "friendlyToFaction")
                    if type(f) == "string" then
                        if f:find("A", 1, true) then seenA = true end
                        if f:find("H", 1, true) then seenH = true end
                    end
                end
                if seenA and not seenH then return "Alliance" end
                if seenH and not seenA then return "Horde" end
            end
        end

        -- Wichtig (z. B. Darnassus-Quest "Auf der Suche nach Thaelrid" #1198 mit Argentumdämmerungs-NPC 'AH'):
        -- Liegen ALLE Queststarter ODER ALLE Questabgaben ausschließlich in feindlichen Hauptstädten,
        -- kann die Gegenseite diese Quest dort nicht annehmen/abgeben!
        for _, group in ipairs({ startedBy, finishedBy }) do
            if type(group) == "table" then
                local totalSpawns, alliCap, hordeCap = 0, 0, 0
                if type(group[1]) == "table" then
                    for i = 1, #group[1] do
                        local nz = getNpcZoneCached(group[1][i])
                        if nz and nz ~= 0 then
                            totalSpawns = totalSpawns + 1
                            if ALLIANCE_CAPITAL_ZONES[nz] then alliCap = alliCap + 1 end
                            if HORDE_CAPITAL_ZONES[nz] then hordeCap = hordeCap + 1 end
                        end
                    end
                end
                if type(group[2]) == "table" then
                    for i = 1, #group[2] do
                        local oz = ns.GetObjectPrimarySpawn(group[2][i])
                        if oz and oz ~= 0 then
                            totalSpawns = totalSpawns + 1
                            if ALLIANCE_CAPITAL_ZONES[oz] then alliCap = alliCap + 1 end
                            if HORDE_CAPITAL_ZONES[oz] then hordeCap = hordeCap + 1 end
                        end
                    end
                end
                if totalSpawns > 0 then
                    if alliCap == totalSpawns and hordeCap == 0 then
                        return "Alliance"
                    elseif hordeCap == totalSpawns and alliCap == 0 then
                        return "Horde"
                    end
                end
            end
        end
    end

    return "Both"
end

local itemDungeonCache = { npc = {}, obj = {}, item = {} }

local function isDungeonZoneId(ez)
    if not ez or ez <= 0 or RAID_ZONE_IDS[ez] or BG_ZONE_IDS[ez] then return false end
    if ZoneDB and ZoneDB.IsDungeonZone and ZoneDB.IsDungeonZone(ez) then return true end
    local ov = FOREVER_ZONE_OVERRIDES and FOREVER_ZONE_OVERRIDES[ez]
    return ov and ov.catId == 9 or false
end

local function normalizeZoneForDungeonCheck(z)
    if not z or z == 0 then return nil end
    if DUNGEON_SUBZONE_TO_INSTANCE[z] then return DUNGEON_SUBZONE_TO_INSTANCE[z] end
    if RAID_ZONE_IDS[z] then return z end
    local ov = FOREVER_ZONE_OVERRIDES and FOREVER_ZONE_OVERRIDES[z]
    if ov and ov.catId == 9 then return z end
    if ZoneDB then
        local dTbl = ZoneDB.GetDungeons and ZoneDB:GetDungeons()
        if type(dTbl) == "table" and dTbl[z] then
            return z
        end
        if ZoneDB.GetParentZoneId then
            local pz = ZoneDB:GetParentZoneId(z)
            if pz and pz > 0 then
                return DUNGEON_SUBZONE_TO_INSTANCE[pz] or pz
            end
        end
    end
    return z
end

-- Prüft für einen NPC oder ein Objekt, ob ALLE Spawns ausschließlich in einem Dungeon oder Raid liegen
local function getEntityInstanceInfo(entityId, queryFn, cacheSub)
    if not entityId or entityId <= 0 or not queryFn then return nil, nil end
    local cached = cacheSub[entityId]
    if cached ~= nil then
        if cached == false then return nil, nil end
        return cached[1], cached[2]
    end

    local foundDung, foundRaid, hasOutdoor = nil, nil, false
    local function checkRawZone(rawZ)
        local ez = normalizeZoneForDungeonCheck(rawZ)
        if not ez or ez <= 0 then return end
        if RAID_ZONE_IDS[ez] then
            foundRaid = foundRaid or ez
        elseif BG_ZONE_IDS[ez] then
            hasOutdoor = true
        elseif isDungeonZoneId(ez) then
            foundDung = foundDung or ez
        else
            hasOutdoor = true
        end
    end

    local sp = queryFn(entityId, "spawns")
    local sawSpawn = false
    if type(sp) == "table" then
        for sz in pairs(sp) do
            sawSpawn = true
            checkRawZone(sz)
            if hasOutdoor then break end
        end
    end
    if not sawSpawn then
        checkRawZone(queryFn(entityId, "zoneID"))
    end

    if not hasOutdoor then
        if foundRaid and not foundDung then
            cacheSub[entityId] = { foundRaid, "raid" }
            return foundRaid, "raid"
        elseif foundDung then
            cacheSub[entityId] = { foundDung, "dungeon" }
            return foundDung, "dungeon"
        end
    end
    cacheSub[entityId] = false
    return nil, nil
end

-- Prüft, ob ein Item ausschließlich in einem Dungeon oder Raid droppt (keine Händler, keine Outdoor-Quellen)
local function getItemInstanceInfo(itemId)
    if not itemId or itemId <= 0 or not QuestieDB or not QuestieDB.QueryItemSingle then return nil, nil end
    local sub = itemDungeonCache.item
    local cached = sub[itemId]
    if cached ~= nil then
        if cached == false then return nil, nil end
        return cached[1], cached[2]
    end

    local vendors = QuestieDB.QueryItemSingle(itemId, "vendors")
    if type(vendors) == "table" and #vendors > 0 then
        sub[itemId] = false
        return nil, nil
    end

    local foundDung, foundRaid, hasOutdoor, sawAny = nil, nil, false, false
    local function scanIds(idList, queryFn, cacheTbl)
        if type(idList) ~= "table" then return end
        for i = 1, #idList do
            sawAny = true
            local z, k = getEntityInstanceInfo(idList[i], queryFn, cacheTbl)
            if k == "dungeon" then
                foundDung = foundDung or z
            elseif k == "raid" then
                foundRaid = foundRaid or z
            else
                hasOutdoor = true
                return
            end
        end
    end

    scanIds(QuestieDB.QueryItemSingle(itemId, "npcDrops"), QuestieDB.QueryNPCSingle, itemDungeonCache.npc)
    if not hasOutdoor then
        scanIds(QuestieDB.QueryItemSingle(itemId, "objectDrops"), QuestieDB.QueryObjectSingle, itemDungeonCache.obj)
    end

    if sawAny and not hasOutdoor then
        if foundRaid and not foundDung then
            sub[itemId] = { foundRaid, "raid" }
            return foundRaid, "raid"
        elseif foundDung then
            sub[itemId] = { foundDung, "dungeon" }
            return foundDung, "dungeon"
        end
    end
    sub[itemId] = false
    return nil, nil
end

-- Prüft, ob ALLE Starter- bzw. Abgabe-Punkte einer Gruppe (NPCs + Objekte) ausschließlich in einer Instanz liegen
local function getGroupAllInstanceInfo(group)
    if type(group) ~= "table" then return nil, nil, nil end
    local npcs = type(group[1]) == "table" and group[1] or nil
    local objs = type(group[2]) == "table" and group[2] or nil
    local hasN = npcs and #npcs > 0
    local hasO = objs and #objs > 0
    if not hasN and not hasO then return nil, nil, nil end

    local foundDung, foundRaid, firstLabel = nil, nil, nil
    if hasN then
        for i = 1, #npcs do
            local z, k = getEntityInstanceInfo(npcs[i], QuestieDB.QueryNPCSingle, itemDungeonCache.npc)
            if not k then return nil, nil, nil end
            if k == "raid" then foundRaid = foundRaid or z else foundDung = foundDung or z end
            if not firstLabel then
                firstLabel = (ns.GetNpcName and ns.GetNpcName(npcs[i])) or ("NPC #" .. tostring(npcs[i]))
            end
        end
    end
    if hasO then
        for i = 1, #objs do
            local z, k = getEntityInstanceInfo(objs[i], QuestieDB.QueryObjectSingle, itemDungeonCache.obj)
            if not k then return nil, nil, nil end
            if k == "raid" then foundRaid = foundRaid or z else foundDung = foundDung or z end
            if not firstLabel then
                firstLabel = (QuestieDB.QueryObjectSingle and QuestieDB.QueryObjectSingle(objs[i], "name")) or ("Objekt #" .. tostring(objs[i]))
            end
        end
    end
    if foundRaid and not foundDung then
        return foundRaid, "raid", firstLabel
    elseif foundDung then
        return foundDung, "dungeon", firstLabel
    end
    return nil, nil, nil
end

local function resolveQuestZoneId(questId, zoneOrSort, startedBy, finishedBy)
    zoneOrSort = zoneOrSort or 0
    if zoneOrSort == -676 then return 141 end -- Nachtelfen -> Teldrassil
    if zoneOrSort == 16560 then return 16544 end -- Stadt Dalaran zusammenführen
    if zoneOrSort == 16985 then return 16667 end -- Die Terrasse des Formers zusammenführen
    if DUNGEON_SUBZONE_TO_INSTANCE[zoneOrSort] then
        return DUNGEON_SUBZONE_TO_INSTANCE[zoneOrSort]
    end

    if zoneOrSort > 0 then
        if ZoneDB and ZoneDB.GetParentZoneId then
            local parent = ZoneDB:GetParentZoneId(zoneOrSort)
            if parent and parent ~= 0 then
                return parent
            end
        end
        return zoneOrSort
    end

    if zoneOrSort == -22 or zoneOrSort == -284 then
        local evName = QuestieEvent and QuestieEvent.GetEventNameFor and QuestieEvent.GetEventNameFor(questId)
        if evName == "Love is in the Air" then return -376
        elseif evName == "Children's Week" then return -378
        elseif evName == "Harvest Festival" then return -402
        elseif evName == "Hallow's End" then return -21
        elseif evName == "Winter Veil" then return -404
        elseif evName == "Lunar Festival" then return -366
        elseif evName == "Midsummer" then return -369
        elseif evName == "Brewfest" then return -370
        elseif evName == "Noblegarden" then return -374
        elseif evName == "Pilgrim's Bounty" then return -375
        elseif evName == "Day of the Dead" then return -41
        elseif zoneOrSort == -22 then return -22
        else return -1000 end
    end

    if zoneOrSort < 0 then
        return zoneOrSort
    end

    for _, group in ipairs({ startedBy, finishedBy }) do
        if type(group) == "table" then
            if type(group[1]) == "table" then
                for i = 1, #group[1] do
                    local nz = getNpcZoneCached(group[1][i])
                    if nz and nz ~= 0 then return nz end
                end
            end
            if type(group[2]) == "table" then
                for i = 1, #group[2] do
                    local oz = ns.GetObjectPrimarySpawn(group[2][i])
                    if oz and oz ~= 0 then return oz end
                end
            end
        end
    end

    return -1000
end

local function isInvalidQuestName(name)
    if type(name) ~= "string" or name == "" then return true end
    local up = name:upper()
    if up:find("<NYI>", 1, true) or up:find("[DEPRECATED]", 1, true) or up:find("<TXT>", 1, true) or up:find("UNUSED", 1, true) or up:find("[PH]", 1, true) then
        return true
    end
    return false
end

-- Prüft Ruf-Bedingungen & Ruf-Belohnungen auf Zentaurenklan (Gelkis 92 / Magram 93) sowie Blutsegelbukaniere (87)
local function classifyFactionRivalry(reqMinRep, reqMaxRep, repReward)
    local centaurClan = nil
    local isBloodsail = false

    if type(reqMinRep) == "table" then
        if reqMinRep[1] == 92 then centaurClan = "Gelkis"
        elseif reqMinRep[1] == 93 then centaurClan = "Magram"
        elseif reqMinRep[1] == 87 then isBloodsail = true end
    end
    if type(reqMaxRep) == "table" and reqMaxRep[1] == 21 and (reqMaxRep[2] or 0) < 0 then
        isBloodsail = true
    end

    if type(repReward) == "table" then
        local gain92, lose92, gain93, lose93 = false, false, false, false
        for i = 1, #repReward do
            local pair = repReward[i]
            if type(pair) == "table" then
                local fid, val = pair[1], pair[2] or 0
                if fid == 87 and val > 0 then
                    isBloodsail = true
                elseif fid == 92 then
                    if val > 0 then gain92 = true elseif val < 0 then lose92 = true end
                elseif fid == 93 then
                    if val > 0 then gain93 = true elseif val < 0 then lose93 = true end
                end
            end
        end
        if not centaurClan then
            if gain92 and not gain93 then
                centaurClan = "Gelkis"
            elseif gain93 and not gain92 then
                centaurClan = "Magram"
            elseif lose93 and not lose92 then
                centaurClan = "Gelkis"
            elseif lose92 and not lose93 then
                centaurClan = "Magram"
            end
        end
    end

    return centaurClan, isBloodsail
end

-- Ausnahme: Quest 792 ("Üble Familiare", reqClasses = 1247 = 8 Klassen) ist eine normale Gebietsquest in Durotar.
-- Rassen-Startquests (reqClasses == 0, reqRaces > 0) bleiben erhalten und werden auf die gespielte Rasse geprüft!
-- Prüft, ob eine Quest eine Klassenquest oder Handwerks-/Berufsquest ist (auch im Startgebiet!) -> wird komplett ausgeklammert!
local function isExcludedClassOrProfessionQuest(qid, reqClasses, zoneOrSort, zoneId, tagId, QueryQuest)
    if CLASS_SORT_IDS[zoneOrSort] or CLASS_SORT_IDS[zoneId] then
        return true
    end
    if PROFESSION_SORT_IDS[zoneOrSort] or PROFESSION_SORT_IDS[zoneId] then
        return true
    end
    if tagId == 21 then -- QuestieDB.questTagIds.CLASS
        return true
    end
    -- Alle klassenspezifischen Quests (inkl. Klassenlehrer-Briefe & Klassenquests im Startgebiet!) ausschließen
    if reqClasses and reqClasses > 0 and reqClasses ~= 1503 and reqClasses ~= 2047 and reqClasses ~= 1247 then
        return true
    end
    -- Alle Berufe- & Handwerksquests (auch wenn sie einem normalen Gebiet / Startgebiet zugeordnet sind!) ausschließen
    local reqSkill = QueryQuest(qid, "requiredSkill")
    if type(reqSkill) == "table" and reqSkill[1] and reqSkill[1] > 0 then
        return true
    end
    local reqSpec = QueryQuest(qid, "requiredSpecialization")
    if reqSpec and reqSpec > 0 then
        return true
    end
    local reqRanks = QueryQuest(qid, "requiredRanks")
    if type(reqRanks) == "table" and #reqRanks > 0 then
        return true
    end
    return false
end

local function buildDropRecord(itemId, questRec, kind)
    if not itemId or itemId <= 0 or not QuestieDB or not QuestieDB.QueryItemSingle then return nil end
    if QuestieCorrections and QuestieCorrections.questItemBlacklist and QuestieCorrections.questItemBlacklist[itemId] then
        return nil
    end

    local itemName = QuestieDB.QueryItemSingle(itemId, "name")
    if (not itemName or itemName == "") and C_Item and C_Item.GetItemNameByID then
        itemName = C_Item.GetItemNameByID(itemId)
    end
    if not itemName or itemName == "" then
        itemName = "Gegenstand #" .. tostring(itemId)
    end

    local npcDrops    = QuestieDB.QueryItemSingle(itemId, "npcDrops")
    local objectDrops = QuestieDB.QueryItemSingle(itemId, "objectDrops")
    local itemDrops   = QuestieDB.QueryItemSingle(itemId, "itemDrops")
    local vendors     = QuestieDB.QueryItemSingle(itemId, "vendors")

    local hasNpcs = type(npcDrops) == "table" and #npcDrops > 0
    local hasObjs = type(objectDrops) == "table" and #objectDrops > 0
    local hasCont = type(itemDrops) == "table" and #itemDrops > 0
    local hasVend = type(vendors) == "table" and #vendors > 0

    if kind == "objective" and not hasNpcs and not hasObjs and not hasCont then
        return nil
    end

    local bestNpcId, bestRate, bestSourceName = nil, nil, nil
    local npcCount = hasNpcs and #npcDrops or 0
    local objCount = hasObjs and #objectDrops or 0

    if hasNpcs then
        bestNpcId = npcDrops[1]
        local limit = math.min(npcCount, 25)
        for i = 1, limit do
            local nid = npcDrops[i]
            if QuestieDB.GetItemDroprate then
                local dr = QuestieDB.GetItemDroprate(itemId, nid)
                local rate = type(dr) == "table" and dr[1] or nil
                if type(rate) == "number" and rate > 0 and (not bestRate or rate > bestRate) then
                    bestRate = rate
                    bestNpcId = nid
                end
            end
        end
        bestSourceName = ns.GetNpcName(bestNpcId)
    elseif hasObjs then
        bestSourceName = ns.GetObjectName(objectDrops[1])
    elseif hasCont then
        bestSourceName = QuestieDB.QueryItemSingle(itemDrops[1], "name")
    elseif hasVend then
        bestSourceName = ns.GetNpcName(vendors[1])
    end

    return {
        itemId         = itemId,
        itemName       = itemName,
        kind           = kind,
        questId        = questRec.id,
        quest          = questRec,
        npcDrops       = hasNpcs and npcDrops or nil,
        objectDrops    = hasObjs and objectDrops or nil,
        itemDrops      = hasCont and itemDrops or nil,
        vendors        = hasVend and vendors or nil,
        npcCount       = npcCount,
        objCount       = objCount,
        bestNpcId      = bestNpcId,
        bestRate       = bestRate,
        bestSourceName = bestSourceName,
        normSearch     = ns.norm(table.concat({ itemName, questRec.name, questRec.zoneName or "", bestSourceName or "" }, " ")),
    }
end

-- ------------------------------------------------------------------ Haupt-Scan (gestückelt per Ticker)
function ns.StartScanner()
    if ns.Hub and ns.Hub.IsModuleEnabled and not ns.Hub.IsModuleEnabled("quests") then return end
    if ns.scannerStarted then return end
    QuestieDB             = safeImport("QuestieDB")
    ZoneDB                = safeImport("ZoneDB")
    DropDB                = safeImport("DropDB")
    QuestieCorrections    = safeImport("QuestieCorrections")
    QuestieQuestBlacklist = safeImport("QuestieQuestBlacklist")
    QuestieEvent          = safeImport("QuestieEvent")
    QuestiePlayer         = safeImport("QuestiePlayer")
    QuestieProfessions    = safeImport("QuestieProfessions")
    l10n                  = safeImport("l10n")

    if not QuestieDB or not QuestieDB.QueryQuestSingle then
        ns.After(2.0, function() ns.StartScanner() end)
        return
    end

    ns.scannerStarted = true
    ns.scannerReady   = false
    buildZoneLookupTables()

    local pointers = QuestieDB.QuestPointers
    if not pointers and LibQuestieDB and LibQuestieDB.Quest and LibQuestieDB.Quest.GetAllIds then
        local _, map = LibQuestieDB.Quest.GetAllIds(true)
        pointers = map
    end
    if type(pointers) ~= "table" then
        ns.scannerStarted = false
        return
    end

    local idList = {}
    for qid in pairs(pointers) do
        if type(qid) == "number" and qid > 0 then
            idList[#idList + 1] = qid
        end
    end
    table.sort(idList)

    wipe(ns.quests)
    wipe(ns.questList)
    wipe(ns.zones)
    wipe(ns.categories)
    wipe(ns.drops)
    wipe(ns.dungeons)
    wipe(ns.repeatables)
    wipe(ns.repeatablesById)
    wipe(ns.books)
    wipe(ns.booksById)
    wipe(ns.charQuests)
    wipe(ns.charQuestsById)
    wipe(ns.itemToQuests)
    itemDungeonCache = { npc = {}, obj = {}, item = {} }

    ns.scanTotal    = #idList
    ns.scanProgress = 0

    local hiddenQuests = QuestieCorrections and QuestieCorrections.hiddenQuests or {}
    local HIDE_ON_MAP  = (QuestieQuestBlacklist and QuestieQuestBlacklist.HIDE_ON_MAP) or "HIDE_ON_MAP"
    local QueryQuest   = QuestieDB.QueryQuestSingle
    local isSoDActive  = Questie and Questie.IsSoD and true or false

    local seenDropKey = {}
    local cursor = 1
    local BATCH_SIZE = 200

    local ticker
    ticker = C_Timer.NewTicker(0.01, function()
        local stopIdx = math.min(cursor + BATCH_SIZE - 1, #idList)
        for idx = cursor, stopIdx do
            local qid = idList[idx]
            local hidden = hiddenQuests[qid]
            local isEventQuest = QuestieEvent and QuestieEvent.IsEventQuest and QuestieEvent.IsEventQuest(qid) or false

            local reqClasses = QueryQuest(qid, "requiredClasses") or 0
            -- SoD-Runenquests sowie Stoffspenden/Turn-ins in WoW Forever strikt ausschließen
            local isSoDRune = (not isSoDActive) and reqClasses > 0 and QuestieDB.IsSoDRuneQuest and QuestieDB.IsSoDRuneQuest(qid) or false

            local isLegacyPromo = (qid == 60860 or qid == 60870 or qid == 96339 or qid == 96383 or qid == 93862)
            if not isSoDRune and not isLegacyPromo and not RIDING_QUEST_BLACKLIST[qid] and ((not hidden) or (hidden == HIDE_ON_MAP) or isEventQuest) then
                local name = QueryQuest(qid, "name")
                if not isInvalidQuestName(name) then
                    local isDaily   = QuestieDB.IsDailyQuest and QuestieDB.IsDailyQuest(qid) or false
                    local nLow      = ns.norm and ns.norm(name) or ""
                    local isWeeklyTitle = (nLow:find("her mit dem geld", 1, true) ~= nil)
                        or (nLow:find("field of honor", 1, true) ~= nil)
                        or (nLow:find("in demand", 1, true) ~= nil)
                    local isWeekly  = (QuestieDB.IsWeeklyQuest and QuestieDB.IsWeeklyQuest(qid)) or isWeeklyTitle or false
                    local isMonthly = QuestieDB.IsMonthlyQuest and QuestieDB.IsMonthlyQuest(qid) or false
                    local isRepeat  = (QuestieDB.IsRepeatable and QuestieDB.IsRepeatable(qid)) or isDaily or isWeekly or isMonthly or false
                    local isDonName = isDonationOrRepeatableName(name)
                    local isBlTurn  = REPEATABLE_TURNIN_BLACKLIST[qid] and true or false
                    local zoneOrSort    = QueryQuest(qid, "zoneOrSort") or 0
                    local isWrit        = isCraftingWritQuest(qid, zoneOrSort, name)
                    local startedBy     = QueryQuest(qid, "startedBy")
                    local finishedBy    = QueryQuest(qid, "finishedBy")
                    local isLibraryBook = isLibraryBookQuest(qid, startedBy, finishedBy)

                    -- 1. Bücherei-Quests (Unterstadt / Sturmwind Bibliothek) separat für das eigene "Bücher"-Fenster sammeln (NICHT in 100% / NICHT in Wiederholbare)
                    if isLibraryBook and not CLASS_SORT_IDS[zoneOrSort] and reqClasses == 0 then
                        local zoneId     = resolveQuestZoneId(qid, zoneOrSort, startedBy, finishedBy)
                        local reqLevel   = QueryQuest(qid, "requiredLevel") or 0
                        local qLevel     = QueryQuest(qid, "questLevel") or reqLevel or 0
                        local reqRaces   = QueryQuest(qid, "requiredRaces") or 0
                        local repReward  = QueryQuest(qid, "reputationReward")
                        local objText    = QueryQuest(qid, "objectivesText")
                        local zMeta      = resolveZoneMeta(zoneId)
                        local starterNpcId      = (type(startedBy) == "table" and type(startedBy[1]) == "table" and startedBy[1][1]) or nil
                        local starterObjId      = (type(startedBy) == "table" and type(startedBy[2]) == "table" and startedBy[2][1]) or nil
                        local starterItemIds    = (type(startedBy) == "table" and type(startedBy[3]) == "table" and #startedBy[3] > 0) and startedBy[3] or nil
                        local objZone           = starterObjId and ns.GetObjectPrimarySpawn(starterObjId) or nil
                        local bookZoneTerritory = objZone and ZONE_TERRITORY[objZone] or nil

                        local faction = LIBRARY_BOOK_FACTION[qid]
                        if not faction then
                            if bookZoneTerritory == "Alliance" or bookZoneTerritory == "Horde" then
                                faction = bookZoneTerritory
                            elseif LIBRARY_BOOK_QUEST_IDS[qid] then
                                if qid ~= 84394 and reqRaces and reqRaces > 0 then
                                    faction = classifyQuestFaction(reqRaces, nil, nil, 0)
                                else
                                    faction = "Both"
                                end
                            else
                                faction = classifyQuestFaction(reqRaces, startedBy, finishedBy, zoneId)
                            end
                        end

                        local objectives        = QueryQuest(qid, "objectives")
                        local sourceItemId      = QueryQuest(qid, "sourceItemId")
                        local reqSrcItems       = QueryQuest(qid, "requiredSourceItems")
                        local bookItemIds       = {}
                        local seenBookItem      = {}
                        local function addBookItem(iid)
                            if type(iid) == "number" and iid > 0 and not seenBookItem[iid] then
                                seenBookItem[iid] = true
                                bookItemIds[#bookItemIds + 1] = iid
                            end
                        end
                        if sourceItemId and sourceItemId > 0 then
                            addBookItem(sourceItemId)
                        end
                        if type(reqSrcItems) == "table" then
                            for rIdx = 1, #reqSrcItems do addBookItem(reqSrcItems[rIdx]) end
                        end
                        if starterItemIds then
                            for sIdx = 1, #starterItemIds do addBookItem(starterItemIds[sIdx]) end
                        end
                        if type(objectives) == "table" and type(objectives[3]) == "table" then
                            for oIdx = 1, #objectives[3] do
                                local itemObj = objectives[3][oIdx]
                                addBookItem(type(itemObj) == "table" and itemObj[1] or nil)
                            end
                        end

                        local bRec = {
                            id             = qid,
                            name           = name,
                            normName       = ns.norm(name),
                            level          = qLevel > 0 and qLevel or reqLevel,
                            reqLevel       = reqLevel,
                            reqRaces       = reqRaces,
                            reqClasses     = 0,
                            faction        = faction,
                            zoneId         = zoneId,
                            zoneName       = zMeta.name,
                            zoneTerritory  = bookZoneTerritory,
                            normZone       = ns.norm(zMeta.name),
                            catId          = zMeta.catId,
                            catName        = zMeta.catName,
                            isLibraryBook  = true,
                            repReward      = (type(repReward) == "table" and #repReward > 0) and repReward or nil,
                            objectivesText = (type(objText) == "table" and objText[1]) or nil,
                            startedBy      = startedBy,
                            finishedBy     = finishedBy,
                            starterNpcId   = starterNpcId,
                            starterObjId   = starterObjId,
                            starterItemId  = starterItemIds and starterItemIds[1] or nil,
                            bookItemIds    = (#bookItemIds > 0) and bookItemIds or nil,
                        }
                        ns.books[#ns.books + 1] = bRec
                        ns.booksById[qid] = bRec
                    end

                    -- 2. Wiederholbare Quests & Handwerksverfügungen separat für das "Wiederholbare Quests"-Fenster sammeln (zählen NICHT für 100%!)
                    if (not isLibraryBook) and ((isRepeat and not ONE_TIME_REPEATABLE_WHITELIST[qid]) or isDonName or isBlTurn or isWrit)
                        and not CLASS_SORT_IDS[zoneOrSort]
                        and (reqClasses == 0)
                        and zoneOrSort ~= -641 and zoneOrSort ~= -644 and zoneOrSort ~= -662 and zoneOrSort ~= -365
                    then
                        local zoneId     = resolveQuestZoneId(qid, zoneOrSort, startedBy, finishedBy)
                        if zoneId ~= -641 and zoneId ~= -644 and zoneId ~= -662 and zoneId ~= -365 then
                            local reqLevel   = QueryQuest(qid, "requiredLevel") or 0
                            local qLevel     = QueryQuest(qid, "questLevel") or reqLevel or 0
                            local reqRaces   = QueryQuest(qid, "requiredRaces") or 0
                            local repReward  = QueryQuest(qid, "reputationReward")
                            local objText    = QueryQuest(qid, "objectivesText")
                            local faction    = classifyQuestFaction(reqRaces, startedBy, finishedBy, zoneId)
                            local zMeta      = resolveZoneMeta(zoneId)
                            local isHoliday  = isEventQuest or HOLIDAY_SORT_IDS[zoneId] or HOLIDAY_SORT_IDS[zoneOrSort] or (zMeta.catId == 13 and not isWrit) or false
                            local isPvP      = (QuestieDB.IsPvPQuest and QuestieDB.IsPvPQuest(qid)) or (zMeta.catId == 10) or BG_ZONE_IDS[zoneId] or BG_ZONE_IDS[zoneOrSort] or false
                            local starterNpcId   = (type(startedBy) == "table" and type(startedBy[1]) == "table" and startedBy[1][1]) or nil
                            local starterObjId   = (type(startedBy) == "table" and type(startedBy[2]) == "table" and startedBy[2][1]) or nil
                            local starterItemIds = (type(startedBy) == "table" and type(startedBy[3]) == "table" and #startedBy[3] > 0) and startedBy[3] or nil

                            local rRec = {
                                id             = qid,
                                name           = name,
                                normName       = ns.norm(name),
                                level          = qLevel > 0 and qLevel or reqLevel,
                                reqLevel       = reqLevel,
                                reqRaces       = reqRaces,
                                reqClasses     = 0,
                                faction        = faction,
                                zoneId         = zoneId,
                                zoneName       = zMeta.name,
                                normZone       = ns.norm(zMeta.name),
                                catId          = zMeta.catId,
                                catName        = zMeta.catName,
                                isDaily        = isDaily,
                                isWeekly       = isWeekly,
                                isMonthly      = isMonthly,
                                isEvent        = isHoliday,
                                isPvP          = isPvP,
                                isCraftingWrit = isWrit,
                                isRepeatable   = true,
                                repReward      = (type(repReward) == "table" and #repReward > 0) and repReward or nil,
                                objectivesText = (type(objText) == "table" and objText[1]) or nil,
                                startedBy      = startedBy,
                                starterNpcId   = starterNpcId,
                                starterObjId   = starterObjId,
                                starterItemId  = starterItemIds and starterItemIds[1] or nil,
                            }
                            ns.repeatables[#ns.repeatables + 1] = rRec
                            ns.repeatablesById[qid] = rRec
                        end
                    end

                    -- 3. Normale Quests für den 100%-Questfortschritt & separat Klassen-/Berufsquests
                    if (not isLibraryBook) and (not isWrit) and (not isBlTurn) and (not isDonName) and ((not isRepeat) or ONE_TIME_REPEATABLE_WHITELIST[qid]) then
                        if not NON_FOREVER_SORT_IDS[zoneOrSort] then
                            local tagId, tagName
                            if QuestieDB.GetQuestTagInfo then
                                local ok, tid, tname = pcall(QuestieDB.GetQuestTagInfo, qid)
                                if ok then tagId, tagName = tid, tname end
                            end

                            local zoneId = resolveQuestZoneId(qid, zoneOrSort, startedBy, finishedBy)
                            if qid == 3861 and zoneId < 0 then zoneId = 40 end  -- CLUCK! -> Westfall
                            if qid == 97583 and zoneId < 0 then zoneId = 85 end -- WRIGGLE. -> Tirisfal

                            if not NON_FOREVER_SORT_IDS[zoneId] then
                                if not isExcludedClassOrProfessionQuest(qid, reqClasses, zoneOrSort, zoneId, tagId, QueryQuest) then
                                local reqLevel    = QueryQuest(qid, "requiredLevel") or 0
                                local qLevel      = QueryQuest(qid, "questLevel") or reqLevel or 0
                                local reqRaces    = QueryQuest(qid, "requiredRaces") or 0
                                local questFlags  = QueryQuest(qid, "questFlags") or 0
                                local objectives  = QueryQuest(qid, "objectives")
                                local exclusiveTo = QueryQuest(qid, "exclusiveTo")
                                local breadcrumb  = QueryQuest(qid, "breadcrumbForQuestId")
                                local parentQuest = QueryQuest(qid, "parentQuest")
                                local nextInChain = QueryQuest(qid, "nextQuestInChain")
                                local preSingle   = QueryQuest(qid, "preQuestSingle")
                                local preGroup    = QueryQuest(qid, "preQuestGroup")
                                local reqMinRep   = QueryQuest(qid, "requiredMinRep")
                                local reqMaxRep   = QueryQuest(qid, "requiredMaxRep")
                                local repReward   = QueryQuest(qid, "reputationReward")

                                local faction = classifyQuestFaction(reqRaces, startedBy, finishedBy, zoneId)
                                local zMeta   = resolveZoneMeta(zoneId)
                                local centaurClan, isBloodsail = classifyFactionRivalry(reqMinRep, reqMaxRep, repReward)
                                local isHoliday = isEventQuest
                                    or HOLIDAY_SORT_IDS[zoneId]
                                    or HOLIDAY_SORT_IDS[zoneOrSort]
                                    or (zMeta.catId == 13 and not isWrit)
                                    or false

                                local isPvP = (tagId == 41)
                                    or (QuestieDB.IsPvPQuest and QuestieDB.IsPvPQuest(qid))
                                    or (zMeta.catId == 10)
                                    or BG_ZONE_IDS[zoneId]
                                    or BG_ZONE_IDS[zoneOrSort]
                                    or false

                                local isRaid = (tagId == 62 or tagId == 88 or tagId == 89)
                                    or (QuestieDB.IsRaidQuest and QuestieDB.IsRaidQuest(qid))
                                    or ns.HasBit(questFlags, 64)
                                    or RAID_ZONE_IDS[zoneId]
                                    or RAID_ZONE_IDS[zoneOrSort]
                                    or false

                                local isDungeon = (not isRaid) and (
                                    (zMeta.catId == 9)
                                    or (tagId == 81)
                                    or (QuestieDB.IsDungeonQuest and QuestieDB.IsDungeonQuest(qid))
                                ) or false

                                local starterNpcId   = (type(startedBy) == "table" and type(startedBy[1]) == "table" and startedBy[1][1]) or nil
                                local starterObjId   = (type(startedBy) == "table" and type(startedBy[2]) == "table" and startedBy[2][1]) or nil
                                local starterItemIds = (type(startedBy) == "table" and type(startedBy[3]) == "table" and #startedBy[3] > 0) and startedBy[3] or nil
                                local finishedObjId  = (type(finishedBy) == "table" and type(finishedBy[2]) == "table" and finishedBy[2][1]) or nil

                                local dungeonZoneId = (zMeta.catId == 9 and not isRaid) and zoneId or nil
                                local isDungeonDrop = false
                                local dungeonTarget = nil
                                if not isPvP then
                                    -- 1) Starter-Items aus Instanzen
                                    if starterItemIds then
                                        for sIdx = 1, #starterItemIds do
                                            local iid = starterItemIds[sIdx]
                                            local dz, ik = getItemInstanceInfo(iid)
                                            if ik == "raid" then
                                                isRaid = true
                                                isDungeon = false
                                                break
                                            elseif ik == "dungeon" then
                                                isDungeon = true
                                                isDungeonDrop = true
                                                dungeonZoneId = dungeonZoneId or dz
                                                local iName = QuestieDB.QueryItemSingle(iid, "name") or ("Item #" .. tostring(iid))
                                                dungeonTarget = dungeonTarget or ("Start-Drop: " .. iName)
                                                break
                                            end
                                        end
                                    end
                                    -- 2) Pflicht-Ziele in objectives: [1] Boss/NPC töten, [2] Objekt, [3] Item sammeln, [5] KillCredit-Gruppen
                                    if not isRaid and type(objectives) == "table" then
                                        if type(objectives[1]) == "table" then
                                            for oIdx = 1, #objectives[1] do
                                                local npcObj = objectives[1][oIdx]
                                                local nid = type(npcObj) == "table" and npcObj[1] or nil
                                                if nid then
                                                    local dz, ik = getEntityInstanceInfo(nid, QuestieDB.QueryNPCSingle, itemDungeonCache.npc)
                                                    if ik == "raid" then
                                                        isRaid = true; isDungeon = false; break
                                                    elseif ik == "dungeon" then
                                                        isDungeon = true
                                                        dungeonZoneId = dungeonZoneId or dz
                                                        local nName = (ns.GetNpcName and ns.GetNpcName(nid)) or ("Boss/NPC #" .. tostring(nid))
                                                        dungeonTarget = dungeonTarget or ("Boss / Gegner: " .. nName)
                                                    end
                                                end
                                            end
                                        end
                                        if not isRaid and type(objectives[2]) == "table" then
                                            for oIdx = 1, #objectives[2] do
                                                local objEnt = objectives[2][oIdx]
                                                local oid = type(objEnt) == "table" and objEnt[1] or nil
                                                if oid then
                                                    local dz, ik = getEntityInstanceInfo(oid, QuestieDB.QueryObjectSingle, itemDungeonCache.obj)
                                                    if ik == "raid" then
                                                        isRaid = true; isDungeon = false; break
                                                    elseif ik == "dungeon" then
                                                        isDungeon = true
                                                        dungeonZoneId = dungeonZoneId or dz
                                                        local oName = (QuestieDB.QueryObjectSingle and QuestieDB.QueryObjectSingle(oid, "name")) or ("Objekt #" .. tostring(oid))
                                                        dungeonTarget = dungeonTarget or ("Objekt: " .. oName)
                                                    end
                                                end
                                            end
                                        end
                                        if not isRaid and type(objectives[3]) == "table" then
                                            for oIdx = 1, #objectives[3] do
                                                local itemObj = objectives[3][oIdx]
                                                local iid = type(itemObj) == "table" and itemObj[1] or nil
                                                if iid then
                                                    local dz, ik = getItemInstanceInfo(iid)
                                                    if ik == "raid" then
                                                        isRaid = true; isDungeon = false; break
                                                    elseif ik == "dungeon" then
                                                        isDungeon = true
                                                        dungeonZoneId = dungeonZoneId or dz
                                                        local iName = QuestieDB.QueryItemSingle(iid, "name") or ("Item #" .. tostring(iid))
                                                        dungeonTarget = dungeonTarget or ("Drop / Item: " .. iName)
                                                    end
                                                end
                                            end
                                        end
                                        if not isRaid and type(objectives[5]) == "table" then
                                            for oIdx = 1, #objectives[5] do
                                                local kc = objectives[5][oIdx]
                                                local idListKc = type(kc) == "table" and kc[1] or nil
                                                if type(idListKc) == "table" and #idListKc > 0 then
                                                    local kcDung, kcRaid, allInst = nil, nil, true
                                                    for kIdx = 1, #idListKc do
                                                        local dz, ik = getEntityInstanceInfo(idListKc[kIdx], QuestieDB.QueryNPCSingle, itemDungeonCache.npc)
                                                        if not ik then allInst = false; break end
                                                        if ik == "raid" then kcRaid = kcRaid or dz else kcDung = kcDung or dz end
                                                    end
                                                    if allInst then
                                                        if kcRaid and not kcDung then
                                                            isRaid = true; isDungeon = false; break
                                                        elseif kcDung then
                                                            isDungeon = true
                                                            dungeonZoneId = dungeonZoneId or kcDung
                                                            local rootNid = kc[2] or idListKc[1]
                                                            local nName = (ns.GetNpcName and ns.GetNpcName(rootNid)) or "Dungeon-Gegner"
                                                            dungeonTarget = dungeonTarget or ("Boss / Gegner: " .. nName)
                                                        end
                                                    end
                                                end
                                            end
                                        end
                                    end
                                    -- 3) Questgeber oder Abgabe-Punkt liegt ausschließlich IN einer Instanz
                                    if not isRaid and not starterItemIds then
                                        local sz, sk, sLbl = getGroupAllInstanceInfo(startedBy)
                                        if sk == "raid" then
                                            isRaid = true; isDungeon = false
                                        elseif sk == "dungeon" then
                                            isDungeon = true
                                            dungeonZoneId = dungeonZoneId or sz
                                            dungeonTarget = dungeonTarget or ("Questgeber im Dungeon: " .. tostring(sLbl or ""))
                                        end
                                    end
                                    if not isRaid then
                                        local fz, fk, fLbl = getGroupAllInstanceInfo(finishedBy)
                                        if fk == "raid" then
                                            isRaid = true; isDungeon = false
                                        elseif fk == "dungeon" then
                                            isDungeon = true
                                            dungeonZoneId = dungeonZoneId or fz
                                            dungeonTarget = dungeonTarget or ("Abgabe im Dungeon: " .. tostring(fLbl or ""))
                                        end
                                    end
                                end

                                local qRec = {
                                    id             = qid,
                                    name           = name,
                                    normName       = ns.norm(name),
                                    level          = qLevel > 0 and qLevel or reqLevel,
                                    reqLevel       = reqLevel,
                                    reqRaces       = reqRaces,
                                    reqClasses     = reqClasses,
                                    faction        = faction, -- "Alliance" | "Horde" | "Both"
                                    zoneId         = zoneId,
                                    zoneName       = zMeta.name,
                                    zoneTerritory  = ZONE_TERRITORY[zoneId],
                                    catId          = zMeta.catId,
                                    catName        = zMeta.catName,
                                    tagId          = tagId,
                                    tagName        = tagName,
                                    isPvP          = isPvP,
                                    isRaid         = isRaid,
                                    isDungeon      = isDungeon,
                                    isDungeonDrop  = isDungeonDrop,
                                    dungeonZoneId  = dungeonZoneId,
                                    dungeonTarget  = dungeonTarget,
                                    isCraftingWrit = isWrit,
                                    isRepeatable   = false,
                                    isEvent        = isHoliday,
                                    centaurClan    = centaurClan, -- "Gelkis" | "Magram" | nil
                                    isBloodsail    = isBloodsail,
                                    repReward      = (type(repReward) == "table" and #repReward > 0) and repReward or nil,
                                    startedBy      = startedBy,
                                    starterNpcId   = starterNpcId,
                                    starterObjId   = starterObjId,
                                    starterItemId  = starterItemIds and starterItemIds[1] or nil,
                                    finishedObjId  = finishedObjId,
                                    exclusiveTo    = exclusiveTo,
                                    breadcrumbFor  = (breadcrumb and breadcrumb > 0) and breadcrumb or nil,
                                    parentQuest    = (parentQuest and parentQuest > 0) and parentQuest or nil,
                                    nextInChain    = (nextInChain and nextInChain > 0) and nextInChain or nil,
                                    preSingle      = preSingle,
                                    preGroup       = preGroup,
                                }

                                ns.quests[qid] = qRec
                                ns.questList[#ns.questList + 1] = qRec

                                local function linkItemToQuest(iid, qidNum)
                                    if not iid or iid <= 0 then return end
                                    local lst = ns.itemToQuests[iid]
                                    if not lst then
                                        ns.itemToQuests[iid] = { qidNum }
                                    else
                                        for k = 1, #lst do
                                            if lst[k] == qidNum then return end
                                        end
                                        lst[#lst + 1] = qidNum
                                    end
                                end

                                local sourceItemId = QueryQuest(qid, "sourceItemId")
                                if sourceItemId and sourceItemId > 0 then
                                    linkItemToQuest(sourceItemId, qid)
                                end

                                local reqSrcItems = QueryQuest(qid, "requiredSourceItems")
                                if type(reqSrcItems) == "table" then
                                    for rIdx = 1, #reqSrcItems do
                                        linkItemToQuest(reqSrcItems[rIdx], qid)
                                    end
                                end

                                if starterItemIds then
                                    for sIdx = 1, #starterItemIds do
                                        local iid = starterItemIds[sIdx]
                                        linkItemToQuest(iid, qid)
                                        local dKey = "S:" .. iid .. ":" .. qid
                                        if not seenDropKey[dKey] then
                                            seenDropKey[dKey] = true
                                            local dRec = buildDropRecord(iid, qRec, "starter")
                                            if dRec then ns.drops[#ns.drops + 1] = dRec end
                                        end
                                    end
                                end

                                if type(objectives) == "table" and type(objectives[3]) == "table" then
                                    for oIdx = 1, #objectives[3] do
                                        local itemObj = objectives[3][oIdx]
                                        local iid = type(itemObj) == "table" and itemObj[1] or nil
                                        if iid and iid > 0 then
                                            linkItemToQuest(iid, qid)
                                            local dKey = "O:" .. iid .. ":" .. qid
                                            if not seenDropKey[dKey] then
                                                seenDropKey[dKey] = true
                                                local dRec = buildDropRecord(iid, qRec, "objective")
                                                if dRec then ns.drops[#ns.drops + 1] = dRec end
                                            end
                                        end
                                    end
                                end
                                else
                                    -- 4. Klassen- & Berufsquests separat für das eigene "Klasse & Berufe"-Fenster sammeln
                                    local reqSkill    = QueryQuest(qid, "requiredSkill")
                                    local reqSpec     = QueryQuest(qid, "requiredSpecialization")
                                    local reqRanks    = QueryQuest(qid, "requiredRanks")
                                    local isClassQ    = CLASS_SORT_IDS[zoneOrSort] or (tagId == 21) or (reqClasses > 0 and reqClasses ~= 1503 and reqClasses ~= 2047 and reqClasses ~= 1247)
                                    local charKind    = isClassQ and "class" or "profession"
                                    local effClsMask  = (reqClasses > 0 and reqClasses ~= 1503 and reqClasses ~= 2047 and reqClasses ~= 1247) and reqClasses or (CLASS_SORT_TO_MASK[zoneOrSort] or 0)

                                    local profSkillId = (type(reqSkill) == "table" and reqSkill[1] and reqSkill[1] > 0) and reqSkill[1]
                                        or (type(reqRanks) == "table" and type(reqRanks[1]) == "table" and reqRanks[1][1] and reqRanks[1][1] > 0 and reqRanks[1][1])
                                        or PROF_SORT_TO_SKILL_ID[zoneOrSort]
                                        or PROF_SORT_TO_SKILL_ID[zoneId]
                                        or ((zoneOrSort == -666 and (ns.norm(name):find("cooking", 1, true) or ns.norm(name):find("kochkunst", 1, true))) and 185 or nil)
                                    local profName    = (profSkillId and PROF_SKILL_NAMES_DE[profSkillId]) or (zoneOrSort == -666 and "Camping" or nil)

                                    local dispZoneId  = (zoneId and zoneId > 0) and zoneId or resolveQuestZoneId(qid, 0, startedBy, finishedBy)
                                    local reqLevel    = QueryQuest(qid, "requiredLevel") or 0
                                    local qLevel      = QueryQuest(qid, "questLevel") or reqLevel or 0
                                    local reqRaces    = QueryQuest(qid, "requiredRaces") or 0
                                    local exclusiveTo = QueryQuest(qid, "exclusiveTo")
                                    local nextInChain = QueryQuest(qid, "nextQuestInChain")
                                    local preSingle   = QueryQuest(qid, "preQuestSingle")
                                    local preGroup    = QueryQuest(qid, "preQuestGroup")
                                    local repReward   = QueryQuest(qid, "reputationReward")
                                    local objText     = QueryQuest(qid, "objectivesText")
                                    local faction     = classifyQuestFaction(reqRaces, startedBy, finishedBy, dispZoneId)
                                    local zMeta       = resolveZoneMeta(dispZoneId)
                                    local starterNpcId   = (type(startedBy) == "table" and type(startedBy[1]) == "table" and startedBy[1][1]) or nil
                                    local starterObjId   = (type(startedBy) == "table" and type(startedBy[2]) == "table" and startedBy[2][1]) or nil
                                    local starterItemIds = (type(startedBy) == "table" and type(startedBy[3]) == "table" and #startedBy[3] > 0) and startedBy[3] or nil

                                    local cRec = {
                                        id             = qid,
                                        name           = name,
                                        normName       = ns.norm(name),
                                        level          = qLevel > 0 and qLevel or reqLevel,
                                        reqLevel       = reqLevel,
                                        reqRaces       = reqRaces,
                                        reqClasses     = effClsMask,
                                        faction        = faction,
                                        zoneId         = dispZoneId,
                                        zoneName       = zMeta.name,
                                        normZone       = ns.norm(zMeta.name),
                                        catId          = zMeta.catId,
                                        catName        = zMeta.catName,
                                        charKind       = charKind,
                                        profSkillId    = profSkillId,
                                        profName       = profName,
                                        reqSkill       = reqSkill,
                                        reqSpec        = reqSpec,
                                        reqRanks       = reqRanks,
                                        repReward      = (type(repReward) == "table" and #repReward > 0) and repReward or nil,
                                        objectivesText = (type(objText) == "table" and objText[1]) or nil,
                                        startedBy      = startedBy,
                                        finishedBy     = finishedBy,
                                        starterNpcId   = starterNpcId,
                                        starterObjId   = starterObjId,
                                        starterItemId  = starterItemIds and starterItemIds[1] or nil,
                                        exclusiveTo    = exclusiveTo,
                                        nextInChain    = (nextInChain and nextInChain > 0) and nextInChain or nil,
                                        preSingle      = preSingle,
                                        preGroup       = preGroup,
                                    }
                                    ns.charQuests[#ns.charQuests + 1] = cRec
                                    ns.charQuestsById[qid] = cRec
                                end
                            end
                        end
                    end
                end
            end
        end

        ns.scanProgress = stopIdx
        cursor = stopIdx + 1

        if cursor > #idList then
            ticker:Cancel()
            ns.FinalizeScan()
        elseif ns.IsUIShown and ns.IsUIShown() and ns.RefreshUI then
            ns.RefreshUI()
        end
    end)
end

function ns.FinalizeScan()
    -- Folge-Referenzen sammeln (damit Vorquests, die ausschließlich in eine reine Allianz-/Horde-Folgequest münden, korrekt getrennt werden)
    local childQuestsByPre = {}
    for _, q in ipairs(ns.questList) do
        local preList = q.preSingle or q.preGroup
        if type(preList) == "table" then
            for i = 1, #preList do
                local pid = math.abs(preList[i])
                if not childQuestsByPre[pid] then childQuestsByPre[pid] = {} end
                childQuestsByPre[pid][#childQuestsByPre[pid] + 1] = q
            end
        end
    end

    -- Folgequests & Vorquests von reinen Fraktions-/Rassen-/Klassenketten erben deren Voraussetzung
    for pass = 1, 4 do
        local changed = false
        for _, q in ipairs(ns.questList) do
            local preList = q.preSingle or q.preGroup
            if type(preList) == "table" and #preList == 1 then
                local pq = ns.quests[math.abs(preList[1])]
                if pq then
                    if q.reqRaces == 0 and pq.reqRaces and pq.reqRaces > 0 then
                        q.reqRaces = pq.reqRaces
                        changed = true
                    end
                    if q.reqClasses == 0 and pq.reqClasses and pq.reqClasses > 0 then
                        q.reqClasses = pq.reqClasses
                        changed = true
                    end
                    if not q.centaurClan and pq.centaurClan then
                        q.centaurClan = pq.centaurClan
                        changed = true
                    end
                    if not q.isBloodsail and pq.isBloodsail then
                        q.isBloodsail = true
                        changed = true
                    end
                end
            end
            if q.faction == "Both" and q.reqRaces == 0 then
                if type(preList) == "table" and #preList > 0 then
                    local allA, allH, foundAny = true, true, false
                    for i = 1, #preList do
                        local pq = ns.quests[math.abs(preList[i])]
                        if pq then
                            foundAny = true
                            if pq.faction ~= "Alliance" then allA = false end
                            if pq.faction ~= "Horde" then allH = false end
                        end
                    end
                    if foundAny then
                        if allA and not allH then
                            q.faction = "Alliance"
                            changed = true
                        elseif allH and not allA then
                            q.faction = "Horde"
                            changed = true
                        end
                    end
                end
                -- Wenn eine Quest per nextInChain / breadcrumbFor direkt in eine reine Fraktionsquest führt (ohne Gegenstück für die andere Fraktion)
                if q.faction == "Both" then
                    local targetId = q.breadcrumbFor or q.nextInChain
                    local nq = targetId and ns.quests[targetId]
                    if nq and (nq.faction == "Alliance" or nq.faction == "Horde") then
                        local children = childQuestsByPre[q.id]
                        local hasOtherFactionChild = false
                        if children then
                            for i = 1, #children do
                                if children[i].faction ~= nq.faction then
                                    hasOtherFactionChild = true
                                    break
                                end
                            end
                        end
                        if not hasOtherFactionChild then
                            q.faction = nq.faction
                            changed = true
                        end
                    end
                end
            end
        end
        if not changed then break end
    end

    -- Folgequests, die zwingend eine Dungeon- oder Raid-Vorquest voraussetzen, ebenfalls aus der Welt-Wertung in den Dungeon/Raid verschieben
    for _ = 1, 8 do
        local changedChain = false
        for _, q in ipairs(ns.questList) do
            if not q.isDungeon and not q.isRaid and not q.isPvP then
                if type(q.preGroup) == "table" and #q.preGroup > 0 then
                    for i = 1, #q.preGroup do
                        local pq = ns.quests[math.abs(q.preGroup[i])]
                        if pq and pq.isRaid then
                            q.isRaid = true
                            changedChain = true
                            break
                        elseif pq and pq.isDungeon then
                            q.isDungeon = true
                            q.dungeonZoneId = q.dungeonZoneId or pq.dungeonZoneId or ((pq.catId == 9) and pq.zoneId or nil)
                            q.dungeonTarget = q.dungeonTarget or ("Vorquest im Dungeon: " .. tostring(pq.name or ""))
                            changedChain = true
                            break
                        end
                    end
                elseif type(q.preSingle) == "table" and #q.preSingle > 0 then
                    local allInst, anyDung, allRaid, inheritDung, firstPqName = true, false, true, nil, nil
                    for i = 1, #q.preSingle do
                        local pq = ns.quests[math.abs(q.preSingle[i])]
                        if not pq or (not pq.isDungeon and not pq.isRaid) then
                            allInst = false
                            break
                        end
                        if pq.isDungeon then
                            anyDung = true
                            allRaid = false
                            inheritDung = inheritDung or pq.dungeonZoneId or ((pq.catId == 9) and pq.zoneId or nil)
                            firstPqName = firstPqName or pq.name
                        end
                    end
                    if allInst then
                        if allRaid then
                            q.isRaid = true
                            changedChain = true
                        elseif anyDung then
                            q.isDungeon = true
                            q.dungeonZoneId = q.dungeonZoneId or inheritDung
                            q.dungeonTarget = q.dungeonTarget or ("Vorquest im Dungeon: " .. tostring(firstPqName or ""))
                            changedChain = true
                        end
                    end
                end
            end
        end
        if not changedChain then break end
    end

    table.sort(ns.questList, function(a, b)
        if a.level ~= b.level then return a.level < b.level end
        if a.name ~= b.name then return a.name < b.name end
        return a.id < b.id
    end)

    local catMap = {}
    for _, q in ipairs(ns.questList) do
        if not q.isDungeon then
            local zRec = ns.zones[q.zoneId]
            if not zRec then
                zRec = {
                    id        = q.zoneId,
                    name      = q.zoneName,
                    normName  = ns.norm(q.zoneName),
                    territory = ZONE_TERRITORY[q.zoneId],
                    catId     = q.catId,
                    catName   = q.catName,
                    minLevel  = 999,
                    maxLevel  = 0,
                    sumLevel  = 0,
                    quests    = {},
                }
                ns.zones[q.zoneId] = zRec

                local cRec = catMap[q.catId]
                if not cRec then
                    cRec = { id = q.catId, name = q.catName, zones = {} }
                    catMap[q.catId] = cRec
                end
                cRec.zones[#cRec.zones + 1] = zRec
            end
            local ql = q.level or 0
            if ql > 0 then
                if ql < zRec.minLevel then zRec.minLevel = ql end
                if ql > zRec.maxLevel then zRec.maxLevel = ql end
                zRec.sumLevel = zRec.sumLevel + ql
            end
            zRec.quests[#zRec.quests + 1] = q
        end
    end
    for _, zRec in pairs(ns.zones) do
        if zRec.minLevel == 999 then zRec.minLevel = 1 end
        zRec.avgLevel = (#zRec.quests > 0 and zRec.sumLevel > 0) and (zRec.sumLevel / #zRec.quests) or zRec.minLevel
    end

    for _, catId in ipairs(CATEGORY_ORDER) do
        local cRec = catMap[catId]
        if cRec and #cRec.zones > 0 then
            table.sort(cRec.zones, function(a, b) return a.name < b.name end)
            ns.categories[#ns.categories + 1] = cRec
            catMap[catId] = nil
        end
    end
    for _, cRec in pairs(catMap) do
        if #cRec.zones > 0 then
            table.sort(cRec.zones, function(a, b) return a.name < b.name end)
            ns.categories[#ns.categories + 1] = cRec
        end
    end

    table.sort(ns.drops, function(a, b)
        if a.kind ~= b.kind then return a.kind == "starter" end
        if a.quest.zoneName ~= b.quest.zoneName then return a.quest.zoneName < b.quest.zoneName end
        if a.quest.level ~= b.quest.level then return a.quest.level < b.quest.level end
        return a.itemName < b.itemName
    end)

    -- Nach Stufe geordnete Dungeon-Liste für das eigene Dungeon-Quests-Fenster aufbauen
    local dungMap = {}
    for _, q in ipairs(ns.questList) do
        if q.isDungeon and not q.isRaid then
            local dId = (q.catId == 9) and q.zoneId or q.dungeonZoneId or 99999
            local dName = (dId ~= 99999) and resolveZoneMeta(dId).name or "Weitere Dungeon-Quests"
            q.dungeonName = dName
            local dRec = dungMap[dId]
            if not dRec then
                dRec = {
                    id       = dId,
                    name     = dName,
                    normName = ns.norm(dName),
                    minLevel = 999,
                    maxLevel = 0,
                    sumLevel = 0,
                    quests   = {},
                }
                dungMap[dId] = dRec
                ns.dungeons[#ns.dungeons + 1] = dRec
            end
            local lvl = q.level or 0
            if lvl > 0 then
                if lvl < dRec.minLevel then dRec.minLevel = lvl end
                if lvl > dRec.maxLevel then dRec.maxLevel = lvl end
                dRec.sumLevel = dRec.sumLevel + lvl
            end
            dRec.quests[#dRec.quests + 1] = q
        end
    end
    for _, dRec in ipairs(ns.dungeons) do
        if dRec.minLevel == 999 then dRec.minLevel = 1 end
        dRec.avgLevel = (#dRec.quests > 0) and (dRec.sumLevel / #dRec.quests) or dRec.minLevel
    end
    table.sort(ns.dungeons, function(a, b)
        if a.id == 99999 or b.id == 99999 then return a.id < b.id end
        if a.minLevel ~= b.minLevel then return a.minLevel < b.minLevel end
        if a.avgLevel ~= b.avgLevel then return a.avgLevel < b.avgLevel end
        return a.name < b.name
    end)

    table.sort(ns.repeatables, function(a, b)
        if a.zoneName ~= b.zoneName then return a.zoneName < b.zoneName end
        if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) < (b.level or 0) end
        return a.name < b.name
    end)

    table.sort(ns.books, function(a, b)
        local am = a.starterObjId and 1 or 0
        local bm = b.starterObjId and 1 or 0
        if am ~= bm then return am < bm end
        if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) < (b.level or 0) end
        return a.name < b.name
    end)

    table.sort(ns.charQuests, function(a, b)
        if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) < (b.level or 0) end
        if a.name ~= b.name then return a.name < b.name end
        return a.id < b.id
    end)

    ns.scannerReady = true
    ns.SyncCompletedQuests()
    if ns.VerifyAllOpenQuestsDirect then ns.VerifyAllOpenQuestsDirect(true) end
    ns.InvalidateStats()
    if ns.SyncAllManualHiddenToQuestie then ns.SyncAllManualHiddenToQuestie() end
    if ns.RefreshUI then ns.RefreshUI() end
    if ns.UpdateMinimapTooltip then ns.UpdateMinimapTooltip() end
end

-- ------------------------------------------------------------------ Filter- & Fortschritts-Logik
local statsCache = {}

function ns.InvalidateStats()
    wipe(statsCache)
end

function ns.IsQuestIncludedForFaction(q, faction)
    if not q then return false end
    if q.faction ~= "Both" and q.faction ~= faction then
        return false
    end

    -- Rasse & Klasse des Spielers automatisch berücksichtigen:
    -- Quests im Startgebiet / in Gebieten, die nur für eine andere Rasse (z. B. Untoten-Startquest für Orcs,
    -- Tauren-Totemwasser für Trolle, Gnom-Startquest für Nachtelfen) oder eine andere Klasse gedacht sind,
    -- werden nur gezählt, wenn sie zu deiner gespielten Rasse & Klasse passen!
    -- Ausnahme: Die Insel Zephras (16593) wird für alle Rassen der jeweiligen Fraktion angezeigt.
    local raceMask, classMask = ns.GetActiveRaceClassForFaction(faction)
    if q.zoneId ~= 16593 and q.reqRaces and q.reqRaces > 0 and raceMask > 0 then
        if not ns.HasBit(q.reqRaces, raceMask) then
            return false
        end
    end
    if q.reqClasses and q.reqClasses > 0 and classMask > 0 then
        if not ns.HasBit(q.reqClasses, classMask) then
            return false
        end
    end

    local s = DinoQuestfortschrittDB and DinoQuestfortschrittDB.settings
    if not s then return true end

    if s.hidePvP and q.isPvP then return false end
    if s.hideRaids and q.isRaid then return false end
    if s.hideCraftingWrits and q.isCraftingWrit then return false end
    if s.hideBloodsail and q.isBloodsail then return false end
    if s.hideWeekly and q.isWeekly then return false end
    if s.hideRepeatable and q.isRepeatable then return false end
    if s.hideEvents and q.isEvent then return false end
    if s.hideEnemyZones and q.zoneId then
        if faction == "Horde" and (
            q.zoneId == 1 or q.zoneId == 10 or q.zoneId == 11 or q.zoneId == 12
            or q.zoneId == 38 or q.zoneId == 40 or q.zoneId == 44 or q.zoneId == 141
            or q.zoneId == 148 or q.zoneId == 1519 or q.zoneId == 1537 or q.zoneId == 1657
            or q.zoneId == 3524 or q.zoneId == 3525 or q.zoneId == 3557
        ) then
            return false
        elseif faction == "Alliance" and (
            q.zoneId == 14 or q.zoneId == 17 or q.zoneId == 85 or q.zoneId == 130
            or q.zoneId == 215 or q.zoneId == 1497 or q.zoneId == 1637 or q.zoneId == 1638
            or q.zoneId == 3430 or q.zoneId == 3433 or q.zoneId == 3487
        ) then
            return false
        end
    end

    -- Desolace: Erkennt automatisch deinen Ruf (Gelkisklan 92 vs. Magramklan 93) und zeigt nur die passende Questreihe
    if q.centaurClan then
        local activeClan = ns.GetActiveCentaurClan and ns.GetActiveCentaurClan(faction) or "Gelkis"
        if q.centaurClan ~= activeClan then
            return false
        end
    end

    return true
end

-- Prüft für Quest-Drops zusätzlich zur Quest-Fraktion, ob die Drop-/Händler-Quellen überhaupt für die gewählte Fraktion erreichbar sind
function ns.IsDropIncludedForFaction(dRec, faction)
    if not dRec or not dRec.quest then return false end
    faction = faction or ns.GetViewFaction()
    if not ns.IsQuestIncludedForFaction(dRec.quest, faction) then
        return false
    end
    local enemyCapitals = (faction == "Horde") and ALLIANCE_CAPITAL_ZONES
        or ((faction == "Alliance") and HORDE_CAPITAL_ZONES or nil)
    if not enemyCapitals then return true end

    -- Falls der Gegenstand ausschließlich von NPCs in feindlichen Hauptstädten stammt (und weder Objekt- noch Container-Drop hat)
    if not dRec.objectDrops and not dRec.itemDrops then
        local srcList = dRec.npcDrops or dRec.vendors
        if type(srcList) == "table" and #srcList > 0 then
            local anyReachable = false
            for i = 1, math.min(#srcList, 25) do
                local nz = getNpcZoneCached(srcList[i])
                if not nz or nz == 0 or not enemyCapitals[nz] then
                    anyReachable = true
                    break
                end
            end
            if not anyReachable then
                return false
            end
        end
    end
    return true
end

-- Bekannte Alternativ-/Weg-A-vs-Weg-B-Quests, deren Ausschluss in QuestieDB fehlt:
-- Ist eine der gelisteten Quests bereits erledigt, ist diese Quest im Spiel nicht mehr machbar und zählt als Alternativpfad erledigt!
local EXTRA_EXCLUSIVE_LOCKS = {
    [535] = { 533, 503, 511, 514, 525, 537 }, -- Valik (Weg A) <-> Infiltration / Gol'dir (Weg B Drop)
    [635] = { 642, 651, 652, 653, 656, 688 }, -- Kristall in den Bergen (Anhänger von Myzrael) <-> Prinzessin Myzrael-Reihe
}

function ns.GetExtraExclusiveLocks(qid)
    return EXTRA_EXCLUSIVE_LOCKS[qid]
end

-- Prüft inkl. Folgeketten, ob eine Quest durch eine bereits abgeschlossene Alternativ-Entscheidung,
-- einen übersprungenen Breadcrumb (nextQuestInChain / breadcrumbFor) oder eine abgeschlossene Hauptquest (parentQuest) gesperrt ist
local function isLockedByExclusiveChoice(q, compTable, depth)
    if not q or (depth or 0) > 4 then return false end
    local extraLocks = EXTRA_EXCLUSIVE_LOCKS[q.id]
    if extraLocks then
        for i = 1, #extraLocks do
            local lid = extraLocks[i]
            if compTable[lid] or (ns.IsBlizzardQuestCompleted and ns.IsBlizzardQuestCompleted(lid) == true) then
                return true
            end
        end
    end
    if q.breadcrumbFor and (compTable[q.breadcrumbFor] or (ns.IsBlizzardQuestCompleted and ns.IsBlizzardQuestCompleted(q.breadcrumbFor) == true)) then
        return true
    end
    if q.parentQuest and (compTable[q.parentQuest] or (ns.IsBlizzardQuestCompleted and ns.IsBlizzardQuestCompleted(q.parentQuest) == true)) then
        return true
    end
    -- Genau wie Questie selbst (NEXTQUESTINCHAIN_ACTIVE_OR_COMPLETED):
    -- Ist die Folgequest (oder eine spätere Quest der Reihe) bereits erledigt, ist diese übersprungene Vor-/Alternativquest im Spiel gesperrt!
    if q.nextInChain then
        if compTable[q.nextInChain] or (ns.IsBlizzardQuestCompleted and ns.IsBlizzardQuestCompleted(q.nextInChain) == true) then
            return true
        end
        local nq = ns.quests[q.nextInChain]
        if nq and isLockedByExclusiveChoice(nq, compTable, (depth or 0) + 1) then
            return true
        end
    end
    if type(q.exclusiveTo) == "table" then
        for i = 1, #q.exclusiveTo do
            local exId = q.exclusiveTo[i]
            if compTable[exId] or (ns.IsBlizzardQuestCompleted and ns.IsBlizzardQuestCompleted(exId) == true) then
                return true
            end
        end
    end
    -- Objekt-Ketten-Prüfung (wie z. B. "Kristall in den Bergen" #635 -> Abgabe am Objekt "Splitter von Myzrael", das auch "[50+] Beschwören der Prinzessin" beendet):
    -- Ist eine Item-Startquest ohne Folgequest an einem Objekt abzugeben, dessen höherrangige Kettenquest bereits abgeschlossen ist, zählt sie als erledigt!
    if q.starterItemId and q.finishedObjId and not q.nextInChain and QuestieDB and QuestieDB.QueryObjectSingle then
        local objEnds = QuestieDB.QueryObjectSingle(q.finishedObjId, "questEnds")
        if type(objEnds) == "table" then
            for i = 1, #objEnds do
                local otherId = objEnds[i]
                if otherId ~= q.id then
                    local oq = ns.quests[otherId]
                    if oq and (oq.level or 0) >= ((q.level or 0) + 5) then
                        if compTable[otherId] or (ns.IsBlizzardQuestCompleted and ns.IsBlizzardQuestCompleted(otherId) == true) then
                            return true
                        end
                    end
                end
            end
        end
    end
    -- Wenn alle möglichen Vorquests dieser Folgequest durch eine andere Pfad-Wahl gesperrt sind, ist auch diese Folgequest erledigt/gesperrt
    if type(q.preGroup) == "table" and #q.preGroup > 0 then
        for i = 1, #q.preGroup do
            local pq = ns.quests[math.abs(q.preGroup[i])]
            if pq and not compTable[pq.id] and isLockedByExclusiveChoice(pq, compTable, (depth or 0) + 1) then
                return true
            end
        end
    elseif type(q.preSingle) == "table" and #q.preSingle > 0 then
        local allLocked = true
        for i = 1, #q.preSingle do
            local pq = ns.quests[math.abs(q.preSingle[i])]
            if not pq or compTable[pq.id] or not isLockedByExclusiveChoice(pq, compTable, (depth or 0) + 1) then
                allLocked = false
                break
            end
        end
        if allLocked then return true end
    end
    return false
end

function ns.GetQuestStatus(q, faction, compTable)
    compTable = compTable or ns.GetCompletionTable(faction)
    if compTable[q.id] then
        return "completed"
    end
    if ns.IsManualQuestDone and ns.IsManualQuestDone(q.id, faction) then
        return "manual_completed"
    end

    local s = DinoQuestfortschrittDB and DinoQuestfortschrittDB.settings
    if s and s.countExclusiveAsDone and isLockedByExclusiveChoice(q, compTable, 0) then
        return "alt_completed"
    end

    if faction == ns.playerFaction and ns.activeQuestLog[q.id] then
        return "active"
    end
    return "missing"
end

function ns.IsStatusDone(status)
    return status == "completed" or status == "manual_completed" or status == "alt_completed"
end

function ns.GetFactionSummary(faction)
    faction = faction or ns.GetViewFaction()
    if statsCache[faction] then
        return statsCache[faction]
    end

    local comp = ns.GetCompletionTable(faction)
    local total, done, active, pvpHidden = 0, 0, 0, 0
    local byZone = {}
    local byCat  = {}

    local s = DinoQuestfortschrittDB and DinoQuestfortschrittDB.settings
    for i = 1, #ns.questList do
        local q = ns.questList[i]
        if not q.isDungeon then
            if (q.faction == "Both" or q.faction == faction) and s and s.hidePvP and q.isPvP then
                pvpHidden = pvpHidden + 1
            end
            if ns.IsQuestIncludedForFaction(q, faction) then
                local st = ns.GetQuestStatus(q, faction, comp)
                local isDone = ns.IsStatusDone(st)
                local isAct  = (st == "active")

                total = total + 1
                if isDone then done = done + 1 end
                if isAct then active = active + 1 end

                local zs = byZone[q.zoneId]
                if not zs then
                    zs = { done = 0, total = 0, active = 0, missing = 0 }
                    byZone[q.zoneId] = zs
                end
                zs.total = zs.total + 1
                if isDone then
                    zs.done = zs.done + 1
                else
                    zs.missing = zs.missing + 1
                    if isAct then zs.active = zs.active + 1 end
                end

                local cs = byCat[q.catId]
                if not cs then
                    cs = { done = 0, total = 0, zonesComplete = 0, zonesTotal = 0 }
                    byCat[q.catId] = cs
                end
                cs.total = cs.total + 1
                if isDone then cs.done = cs.done + 1 end
            end
        end
    end

    local zonesComplete, zonesTotal = 0, 0
    for _, cRec in ipairs(ns.categories) do
        local cs = byCat[cRec.id]
        for _, zRec in ipairs(cRec.zones) do
            local zs = byZone[zRec.id]
            if zs and zs.total > 0 then
                zonesTotal = zonesTotal + 1
                if cs then cs.zonesTotal = cs.zonesTotal + 1 end
                if zs.done >= zs.total then
                    zonesComplete = zonesComplete + 1
                    if cs then cs.zonesComplete = cs.zonesComplete + 1 end
                end
            end
        end
    end

    local result = {
        faction       = faction,
        done          = done,
        total         = total,
        missing       = math.max(0, total - done),
        active        = active,
        pvpHidden     = pvpHidden,
        zonesComplete = zonesComplete,
        zonesTotal    = zonesTotal,
        byZone        = byZone,
        byCat         = byCat,
    }
    statsCache[faction] = result
    return result
end

function ns.GetQuestStarterText(q)
    if not q then return "" end
    if q.starterItemId then
        local iName = QuestieDB and QuestieDB.QueryItemSingle and QuestieDB.QueryItemSingle(q.starterItemId, "name")
        return "|cffffd100Drop:|r " .. (iName or ("Item #" .. q.starterItemId))
    elseif q.starterNpcId then
        local nName = ns.GetNpcName(q.starterNpcId)
        local _, x, y = ns.GetNpcPrimarySpawn(q.starterNpcId)
        if nName and x and y and x >= 0 and y >= 0 then
            return string.format("%s (%.1f, %.1f)", nName, x, y)
        end
        return nName or ("NPC #" .. q.starterNpcId)
    elseif q.starterObjId then
        local oName = ns.GetObjectName(q.starterObjId)
        local _, x, y = ns.GetObjectPrimarySpawn(q.starterObjId)
        if oName and x and y and x >= 0 and y >= 0 then
            return string.format("Objekt: %s (%.1f, %.1f)", oName, x, y)
        end
        return "Objekt: " .. (oName or ("#" .. q.starterObjId))
    end
    return ""
end

function ns.GetQuestObjectivesText(questId)
    if not QuestieDB or not QuestieDB.QueryQuestSingle then return nil end
    local lines = QuestieDB.QueryQuestSingle(questId, "objectivesText")
    if type(lines) == "table" and #lines > 0 then
        return lines
    end
    return nil
end

function ns.GetDetailedItemDrops(dropRec)
    if not dropRec then return {} end
    local out = {}
    if type(dropRec.npcDrops) == "table" then
        for i = 1, #dropRec.npcDrops do
            local nid = dropRec.npcDrops[i]
            local nName = ns.GetNpcName(nid) or ("NPC #" .. nid)
            local zId, x, y = ns.GetNpcPrimarySpawn(nid)
            local zName = zId and resolveZoneMeta(zId).name or nil
            local rate
            if QuestieDB and QuestieDB.GetItemDroprate then
                local dr = QuestieDB.GetItemDroprate(dropRec.itemId, nid)
                rate = type(dr) == "table" and dr[1] or nil
            end
            out[#out + 1] = { kind = "npc", id = nid, name = nName, zone = zName, x = x, y = y, rate = rate }
        end
    end
    if type(dropRec.objectDrops) == "table" then
        for i = 1, #dropRec.objectDrops do
            local oid = dropRec.objectDrops[i]
            local oName = ns.GetObjectName(oid) or ("Objekt #" .. oid)
            local zId, x, y = ns.GetObjectPrimarySpawn(oid)
            local zName = zId and resolveZoneMeta(zId).name or nil
            out[#out + 1] = { kind = "object", id = oid, name = oName, zone = zName, x = x, y = y, rate = nil }
        end
    end
    table.sort(out, function(a, b)
        local ra, rb = a.rate or -1, b.rate or -1
        if ra ~= rb then return ra > rb end
        return a.name < b.name
    end)
    return out
end

-- ------------------------------------------------------------------ Karten-Startpunkt & Vorquest-Ermittlung (rein lesend aus QuestieDB / ZoneDB)
local startMapCache = {}

local function isNpcFriendly(npcId, faction)
    if not QuestieDB or not QuestieDB.QueryNPCSingle then return true end
    local f = QuestieDB.QueryNPCSingle(npcId, "friendlyToFaction")
    if type(f) ~= "string" or f == "" then return true end
    if faction == "Alliance" then
        return f:find("A", 1, true) ~= nil
    elseif faction == "Horde" then
        return f:find("H", 1, true) ~= nil
    end
    return true
end

local function resolveOutdoorCoords(areaId, x, y, fallbackDungeonId)
    if areaId and areaId > 0 and ZoneDB then
        local pArea = ZoneDB.GetParentZoneId and ZoneDB:GetParentZoneId(areaId)
        local effArea = (pArea and pArea > 0) and pArea or areaId
        local isDung = ZoneDB.IsDungeonZone and ZoneDB.IsDungeonZone(effArea)
        if not isDung and ZoneDB.GetUiMapIdByAreaId and x and y and x >= 0 and y >= 0 then
            local ok, uiMapId = pcall(ZoneDB.GetUiMapIdByAreaId, ZoneDB, effArea)
            if ok and uiMapId and uiMapId > 0 then
                return uiMapId, effArea, resolveZoneMeta(effArea).name, x, y, false
            end
        end
        -- Liegt der Punkt in einer Instanz -> Eingangs-Koordinaten in der offenen Welt ermitteln
        if ZoneDB.GetDungeonLocation then
            local okL, locs = pcall(ZoneDB.GetDungeonLocation, ZoneDB, effArea)
            if (not okL or not locs) and fallbackDungeonId then
                okL, locs = pcall(ZoneDB.GetDungeonLocation, ZoneDB, fallbackDungeonId)
            end
            if okL and type(locs) == "table" and type(locs[1]) == "table" then
                local outArea, ex, ey = locs[1][1], locs[1][2], locs[1][3]
                if outArea and ex and ey and ZoneDB.GetUiMapIdByAreaId then
                    local okM, uiMapId = pcall(ZoneDB.GetUiMapIdByAreaId, ZoneDB, outArea)
                    if okM and uiMapId and uiMapId > 0 then
                        return uiMapId, outArea, resolveZoneMeta(outArea).name, ex, ey, true
                    end
                end
            end
        end
    end
    if fallbackDungeonId and ZoneDB and ZoneDB.GetDungeonLocation and ZoneDB.GetUiMapIdByAreaId then
        local okL, locs = pcall(ZoneDB.GetDungeonLocation, ZoneDB, fallbackDungeonId)
        if okL and type(locs) == "table" and type(locs[1]) == "table" then
            local outArea, ex, ey = locs[1][1], locs[1][2], locs[1][3]
            if outArea and ex and ey then
                local okM, uiMapId = pcall(ZoneDB.GetUiMapIdByAreaId, ZoneDB, outArea)
                if okM and uiMapId and uiMapId > 0 then
                    return uiMapId, outArea, resolveZoneMeta(outArea).name, ex, ey, true
                end
            end
        end
    end
    return nil
end

function ns.GetBookLocationText(q, faction)
    if not q then return "" end
    if q.starterObjId then
        local zId, x, y = ns.GetObjectPrimarySpawn(q.starterObjId)
        local zName = (zId and zId > 0) and resolveZoneMeta(zId).name or (q.zoneName or "")
        if x and y and x >= 0 and y >= 0 then
            return string.format("%s (%.1f, %.1f)", zName ~= "" and zName or "Welt", x, y)
        end
        local oName = ns.GetObjectName(q.starterObjId)
        return oName or (zName ~= "" and zName or "Welt")
    end
    local vf = faction or (ns.GetViewFaction and ns.GetViewFaction()) or "Alliance"
    return "Bücherei (" .. (vf == "Horde" and "Unterstadt" or "Sturmwind") .. ")"
end

-- Liefert den fraktionspassenden Abgabe-NPC der Bücherei (Unterstadt / Sturmwind) inkl. Kartenkoordinaten
function ns.GetBookTurnInMapInfo(q, faction)
    local vf = faction or (ns.GetViewFaction and ns.GetViewFaction()) or "Alliance"
    local isHorde = (vf == "Horde")

    local useMageQuarterNpc = false
    if q then
        if q.id and q.id >= 84394 and q.id <= 84402 then
            useMageQuarterNpc = true
        elseif type(q.finishedBy) == "table" and type(q.finishedBy[1]) == "table" then
            for i = 1, #q.finishedBy[1] do
                local nid = q.finishedBy[1][i]
                if nid == 7825 or nid == 5497 then
                    useMageQuarterNpc = true
                    break
                end
            end
        end
    end

    local targetNpcId = useMageQuarterNpc and (isHorde and 7825 or 5497) or (isHorde and 211022 or 211033)
    local fallbackArea = isHorde and 1497 or 1519
    local fallbackX = useMageQuarterNpc and (isHorde and 73.4 or 38.6) or (isHorde and 73.4 or 37.8)
    local fallbackY = useMageQuarterNpc and (isHorde and 32.8 or 79.4) or (isHorde and 33.0 or 80.2)
    local fallbackName = useMageQuarterNpc
        and (isHorde and "Oran Snakewrithe" or "Jennea Cannon")
        or (isHorde and "Owen Thadd" or "Garion Wendell")

    local nName = ns.GetNpcName(targetNpcId) or fallbackName
    local spawns = QuestieDB and QuestieDB.QueryNPCSingle and QuestieDB.QueryNPCSingle(targetNpcId, "spawns")
    if type(spawns) == "table" then
        -- Bevorzugt die Hauptstadt der aktuellen Fraktion (Unterstadt = 1497 / Sturmwind = 1519)
        local capCoords = spawns[fallbackArea]
        if type(capCoords) == "table" and capCoords[1] then
            local uiMapId, areaId, zName, x, y, inDung = resolveOutdoorCoords(fallbackArea, capCoords[1][1], capCoords[1][2], nil)
            if uiMapId then
                return {
                    uiMapId   = uiMapId,
                    areaId    = areaId,
                    zoneName  = zName,
                    x         = x,
                    y         = y,
                    inDungeon = inDung,
                    giverName = "Abgabe: " .. nName,
                    npcId     = targetNpcId,
                    kind      = "npc",
                }
            end
        end
        for sz, coords in pairs(spawns) do
            if type(coords) == "table" and coords[1] then
                local uiMapId, areaId, zName, x, y, inDung = resolveOutdoorCoords(sz, coords[1][1], coords[1][2], nil)
                if uiMapId then
                    return {
                        uiMapId   = uiMapId,
                        areaId    = areaId,
                        zoneName  = zName,
                        x         = x,
                        y         = y,
                        inDungeon = inDung,
                        giverName = "Abgabe: " .. nName,
                        npcId     = targetNpcId,
                        kind      = "npc",
                    }
                end
            end
        end
    end

    local uiMapId, areaId, zName, x, y, inDung = resolveOutdoorCoords(fallbackArea, fallbackX, fallbackY, nil)
    if not uiMapId then return nil end
    return {
        uiMapId   = uiMapId,
        areaId    = areaId,
        zoneName  = zName,
        x         = x,
        y         = y,
        inDungeon = inDung,
        giverName = "Abgabe: " .. nName,
        npcId     = targetNpcId,
        kind      = "npc",
    }
end

-- ------------------------------------------------------------------ Charakter-Berufe & Klassen-/Berufsquest-Filter
local profsCache = nil

function ns.InvalidateProfessionCache()
    profsCache = nil
end

function ns.GetClassNamesForMask(mask)
    if not mask or mask <= 0 then return nil end
    local out = {}
    for i = 1, #CLASS_MASK_NAMES_DE do
        local entry = CLASS_MASK_NAMES_DE[i]
        if ns.HasBit(mask, entry[1]) then
            out[#out + 1] = entry[2]
        end
    end
    if #out == 0 then return nil end
    return table.concat(out, ", ")
end

function ns.GetPlayerProfessionsMap()
    if profsCache then return profsCache end
    local map = {}
    local qp = QuestieProfessions or safeImport("QuestieProfessions")
    if qp and type(qp.GetPlayerProfessions) == "function" then
        local ok, tbl = pcall(qp.GetPlayerProfessions, qp)
        if (not ok or type(tbl) ~= "table" or next(tbl) == nil) and type(qp.Update) == "function" then
            pcall(qp.Update, qp)
            ok, tbl = pcall(qp.GetPlayerProfessions, qp)
        end
        if ok and type(tbl) == "table" then
            for pid, info in pairs(tbl) do
                if type(pid) == "number" and type(info) == "table" then
                    map[pid] = info
                end
            end
        end
    end
    profsCache = map
    return map
end

function ns.GetPlayerLearnedProfessionsText()
    local profsMap = ns.GetPlayerProfessionsMap()
    local names = {}
    for pid, info in pairs(profsMap) do
        local n = PROF_SKILL_NAMES_DE[pid] or (type(info) == "table" and info[1]) or nil
        if n and n ~= "" then
            names[#names + 1] = n
        end
    end
    table.sort(names)
    if #names == 0 then
        return "Keine Berufe erkannt"
    end
    return table.concat(names, ", ")
end

function ns.IsCharQuestAvailableForPlayer(q, profsMap)
    if not q then return false end
    local pf = ns.playerFaction
    if q.faction ~= "Both" and q.faction ~= pf then
        return false
    end
    if q.reqRaces and q.reqRaces > 0 and (ns.playerRaceMask or 0) > 0 then
        if not ns.HasBit(q.reqRaces, ns.playerRaceMask) then
            return false
        end
    end
    if q.reqClasses and q.reqClasses > 0 and (ns.playerClassMask or 0) > 0 then
        if not ns.HasBit(q.reqClasses, ns.playerClassMask) then
            return false
        end
    end
    if q.charKind == "profession" then
        profsMap = profsMap or ns.GetPlayerProfessionsMap()
        local needSkill = (type(q.reqSkill) == "table" and q.reqSkill[1]) or q.profSkillId
        if needSkill and needSkill > 0 then
            if not profsMap[needSkill] then
                return false
            end
        end
        local qp = QuestieProfessions or safeImport("QuestieProfessions")
        if q.reqSpec and qp and type(qp.HasSpecialization) == "function" then
            local ok, hasSpec = pcall(qp.HasSpecialization, q.reqSpec)
            if ok and hasSpec == false then
                return false
            end
        end
        if q.reqRanks and qp and type(qp.HasProfessionAndRankLevel) == "function" then
            local ok, hasProf = pcall(qp.HasProfessionAndRankLevel, qp, q.reqRanks)
            if ok and hasProf == false then
                return false
            end
        end
    end
    return true
end

-- Liefert { uiMapId, areaId, zoneName, x, y, inDungeon, giverName, kind, summaryText } für den Queststart
function ns.GetQuestStartMapInfo(q, faction)
    if not q then return nil end
    faction = faction or ns.GetViewFaction()
    local cKey = q.id .. ":" .. faction
    if startMapCache[cKey] ~= nil then
        return startMapCache[cKey] or nil
    end

    local sb = q.startedBy
    local fallbackDung = (q.catId == 9) and q.zoneId or q.dungeonZoneId or nil
    local best = nil

    -- Bei Bücherei-Quests zuerst direkt das Buch-Objekt in der Welt markieren!
    if q.isLibraryBook and type(sb) == "table" and type(sb[2]) == "table" and #sb[2] > 0 then
        for i = 1, #sb[2] do
            local oid = sb[2][i]
            local oName = ns.GetObjectName(oid) or ("Buch #" .. oid)
            local oz, ox, oy = ns.GetObjectPrimarySpawn(oid)
            local uiMapId, areaId, zName, x, y, inDung = resolveOutdoorCoords(oz, ox, oy, fallbackDung)
            if uiMapId then
                best = { uiMapId = uiMapId, areaId = areaId, zoneName = zName, x = x, y = y, inDungeon = inDung, giverName = "Buch: " .. oName, kind = "object" }
                if not inDung then break end
            end
        end
    end

    -- 1. NPC-Questgeber (bevorzugt passend zur Fraktion & in der offenen Welt)
    if not best and type(sb) == "table" and type(sb[1]) == "table" then
        for pass = 1, 2 do
            for i = 1, #sb[1] do
                local nid = sb[1][i]
                local nz = getNpcZoneCached(nid)
                local inEnemyCap = (faction == "Horde" and nz and ALLIANCE_CAPITAL_ZONES[nz])
                    or (faction == "Alliance" and nz and HORDE_CAPITAL_ZONES[nz])
                if (not inEnemyCap) and (pass == 2 or isNpcFriendly(nid, faction)) then
                    local nName = ns.GetNpcName(nid) or ("NPC #" .. nid)
                    local spawns = QuestieDB and QuestieDB.QueryNPCSingle and QuestieDB.QueryNPCSingle(nid, "spawns")
                    if type(spawns) == "table" then
                        for sz, coords in pairs(spawns) do
                            if type(coords) == "table" and coords[1] then
                                local uiMapId, areaId, zName, x, y, inDung = resolveOutdoorCoords(sz, coords[1][1], coords[1][2], fallbackDung)
                                if uiMapId then
                                    local cand = {
                                        uiMapId   = uiMapId,
                                        areaId    = areaId,
                                        zoneName  = zName,
                                        x         = x,
                                        y         = y,
                                        inDungeon = inDung,
                                        giverName = nName,
                                        kind      = "npc",
                                    }
                                    if not inDung then
                                        best = cand
                                        break
                                    elseif not best then
                                        best = cand
                                    end
                                end
                            end
                        end
                    end
                    if not best then
                        local uiMapId, areaId, zName, x, y, inDung = resolveOutdoorCoords(nil, nil, nil, fallbackDung)
                        if uiMapId then
                            best = { uiMapId = uiMapId, areaId = areaId, zoneName = zName, x = x, y = y, inDungeon = true, giverName = nName, kind = "npc" }
                        end
                    end
                    if best and not best.inDungeon then break end
                end
            end
            if best then break end
        end
    end

    -- 2. Objekt-Questgeber
    if not best and type(sb) == "table" and type(sb[2]) == "table" then
        for i = 1, #sb[2] do
            local oid = sb[2][i]
            local oName = ns.GetObjectName(oid) or ("Objekt #" .. oid)
            local oz, ox, oy = ns.GetObjectPrimarySpawn(oid)
            local uiMapId, areaId, zName, x, y, inDung = resolveOutdoorCoords(oz, ox, oy, fallbackDung)
            if uiMapId then
                best = { uiMapId = uiMapId, areaId = areaId, zoneName = zName, x = x, y = y, inDungeon = inDung, giverName = "Objekt: " .. oName, kind = "object" }
                if not inDung then break end
            end
        end
    end

    -- 3. Gegenstands-Drop als Queststarter
    if not best and type(sb) == "table" and type(sb[3]) == "table" and #sb[3] > 0 then
        local iid = sb[3][1]
        local iName = (QuestieDB and QuestieDB.QueryItemSingle and QuestieDB.QueryItemSingle(iid, "name")) or ("Item #" .. iid)
        local npcDrops = QuestieDB and QuestieDB.QueryItemSingle and QuestieDB.QueryItemSingle(iid, "npcDrops")
        if type(npcDrops) == "table" then
            for i = 1, math.min(#npcDrops, 15) do
                local nz, nx, ny = ns.GetNpcPrimarySpawn(npcDrops[i])
                local uiMapId, areaId, zName, x, y, inDung = resolveOutdoorCoords(nz, nx, ny, fallbackDung)
                if uiMapId then
                    best = { uiMapId = uiMapId, areaId = areaId, zoneName = zName, x = x, y = y, inDungeon = inDung, giverName = "Drop: " .. iName, kind = "item" }
                    if not inDung then break end
                end
            end
        end
        if not best then
            local uiMapId, areaId, zName, x, y, inDung = resolveOutdoorCoords(nil, nil, nil, fallbackDung)
            if uiMapId then
                best = { uiMapId = uiMapId, areaId = areaId, zoneName = zName, x = x, y = y, inDungeon = true, giverName = "Drop: " .. iName, kind = "item" }
            end
        end
    end

    -- 4. Fallback auf Dungeon-Eingang bzw. Questzone
    if not best then
        local uiMapId, areaId, zName, x, y, inDung = resolveOutdoorCoords(q.zoneId, nil, nil, fallbackDung)
        if uiMapId then
            best = { uiMapId = uiMapId, areaId = areaId, zoneName = zName, x = x, y = y, inDungeon = inDung, giverName = q.zoneName or "", kind = "zone" }
        end
    end

    if best then
        if best.inDungeon then
            best.summaryText = string.format("Im Dungeon · Eingang: %s (%.1f, %.1f)", best.zoneName or "?", best.x or 0, best.y or 0)
        else
            best.summaryText = string.format("%s: %s (%.1f, %.1f)", best.zoneName or "?", best.giverName or "", best.x or 0, best.y or 0)
        end
    end

    startMapCache[cKey] = best or false
    return best
end

-- Ermittelt die erste noch offene Vorquest in einer Questreihe (damit man sieht, wo die Reihe überhaupt beginnt!)
function ns.GetFirstMissingPreQuest(q, faction, compTable)
    if not q then return nil end
    compTable = compTable or ns.GetCompletionTable(faction)
    local visited = { [q.id] = true }
    local cur = q
    local firstMissing = nil

    for _ = 1, 10 do
        local pre = cur.preSingle or cur.preGroup
        if type(pre) ~= "table" or #pre == 0 then break end
        local nextUncompleted = nil
        local anyCompleted = false
        for i = 1, #pre do
            local pid = math.abs(pre[i])
            if compTable[pid] then
                anyCompleted = true
            else
                local cand = ns.quests[pid]
                if cand and ns.IsQuestIncludedForFaction(cand, faction) and not nextUncompleted then
                    nextUncompleted = cand
                end
            end
        end
        if not nextUncompleted then
            for i = 1, #pre do
                local pid = math.abs(pre[i])
                if not compTable[pid] and ns.quests[pid] then
                    nextUncompleted = ns.quests[pid]
                    break
                end
            end
        end
        -- Bei preQuestSingle reicht EINE erfüllte Vorquest; bei preQuestGroup müssen ALLE erfüllt sein
        if cur.preSingle and not cur.preGroup and anyCompleted then
            break
        end
        if not nextUncompleted or visited[nextUncompleted.id] then
            break
        end
        visited[nextUncompleted.id] = true
        firstMissing = nextUncompleted
        cur = nextUncompleted
    end
    return firstMissing
end

-- Sammelt alle passenden Dungeon-Quests (und ggf. die angeklickte Vorquest), die genau an diesem Kartenpunkt / Questgeber starten
function ns.GetQuestsAtMapSpot(info, faction, primaryQuest)
    local result = {}
    local seen = {}
    faction = faction or ns.GetViewFaction()

    if primaryQuest then
        seen[primaryQuest.id] = true
        result[#result + 1] = primaryQuest
    end
    if not info or not info.uiMapId then
        return result
    end

    for _, dRec in ipairs(ns.dungeons) do
        for _, q in ipairs(dRec.quests) do
            if not seen[q.id] and ns.IsQuestIncludedForFaction(q, faction) then
                local qi = ns.GetQuestStartMapInfo(q, faction)
                if qi and qi.uiMapId == info.uiMapId then
                    local sameGiver = (info.giverName and info.giverName ~= "" and qi.giverName == info.giverName)
                    local dx = math.abs((qi.x or -999) - (info.x or 999))
                    local dy = math.abs((qi.y or -999) - (info.y or 999))
                    if sameGiver or (dx <= 1.2 and dy <= 1.2) then
                        seen[q.id] = true
                        result[#result + 1] = q
                    end
                end
            end
        end
    end
    return result
end

-- ------------------------------------------------------------------ Fraktionsnamen für Ruf-Belohnungs-Tooltips
local FACTION_NAME_FALLBACK = {
    [21]   = "Beutebucht",
    [47]   = "Eisenschmiede",
    [54]   = "Gnomeregan",
    [59]   = "Thoriumbruderschaft",
    [68]   = "Unterstadt",
    [69]   = "Darnassus",
    [72]   = "Sturmwind",
    [76]   = "Orgrimmar",
    [81]   = "Donnerfels",
    [87]   = "Blutsegelbukaniere",
    [92]   = "Gelkisklan",
    [93]   = "Magramklan",
    [270]  = "Stamm der Zandalar",
    [349]  = "Ravenholdt",
    [369]  = "Gadgetzan",
    [470]  = "Ratschet",
    [509]  = "Der Bund von Arathor",
    [510]  = "Die Entweihten",
    [529]  = "Argentumdämmerung",
    [530]  = "Dunkelspeertrolle",
    [576]  = "Holzschlundfeste",
    [577]  = "Ewige Warte",
    [589]  = "Wintersäblerausbilder",
    [609]  = "Zirkel des Cenarius",
    [729]  = "Frostwolfklan",
    [730]  = "Sturmlanzengarde",
    [749]  = "Hydraxianer",
    [809]  = "Shen'dralar",
    [889]  = "Vorhut der Kriegshymnen",
    [890]  = "Silberschwingen",
    [909]  = "Dunkelmond-Jahrmarkt",
    [910]  = "Brut Nozdormus",
    [2587] = "Handwerkergilde",
}

local factionNameCache = {}

function ns.GetFactionNameSafe(factionId)
    if not factionId or factionId <= 0 then return nil end
    if factionNameCache[factionId] then return factionNameCache[factionId] end
    local name = nil
    if C_Reputation and type(C_Reputation.GetFactionDataByID) == "function" then
        local ok, data = pcall(C_Reputation.GetFactionDataByID, factionId)
        if ok and type(data) == "table" and type(data.name) == "string" and data.name ~= "" then
            name = data.name
        end
    end
    if not name and type(GetFactionInfoByID) == "function" then
        local ok, fname = pcall(GetFactionInfoByID, factionId)
        if ok and type(fname) == "string" and fname ~= "" then
            name = fname
        end
    end
    name = name or FACTION_NAME_FALLBACK[factionId] or ("Fraktion #" .. tostring(factionId))
    factionNameCache[factionId] = name
    return name
end

-- Findet die nächstgelegene (oder nächste sinnvolle) noch offene Quest in einem Gebiet für "Nächste Quest"-Klick
function ns.GetNearestOpenQuestInZone(zoneId, faction, onlyReachableLevel)
    local zRec = zoneId and ns.zones[zoneId]
    if not zRec then return nil end
    faction = faction or ns.GetViewFaction()
    local comp = ns.GetCompletionTable(faction)
    local playerLvl = (UnitLevel and UnitLevel("player")) or 60

    local playerMapId, px, py = nil, nil, nil
    if C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition then
        playerMapId = C_Map.GetBestMapForUnit("player")
        if playerMapId then
            local pos = C_Map.GetPlayerMapPosition(playerMapId, "player")
            if pos and pos.GetXY then
                local nx, ny = pos:GetXY()
                if nx and ny and (nx > 0 or ny > 0) then
                    px, py = nx * 100, ny * 100
                end
            end
        end
    end

    local bestQ, bestScore = nil, nil
    for _, q in ipairs(zRec.quests) do
        if ns.IsQuestIncludedForFaction(q, faction) then
            local st = ns.GetQuestStatus(q, faction, comp)
            if not ns.IsStatusDone(st) and st ~= "active" then
                if (not onlyReachableLevel) or ((q.reqLevel or 0) <= playerLvl) then
                    local missPre = ns.GetFirstMissingPreQuest and ns.GetFirstMissingPreQuest(q, faction, comp) or nil
                    local info = ns.GetQuestStartMapInfo and ns.GetQuestStartMapInfo(q, faction) or nil
                    -- Quests ohne offene Vorquest deutlich bevorzugen; bei gleicher Karte echte Entfernung werten
                    local score = (missPre and 100000 or 0) + (q.level or 60) * 10
                    if playerMapId and px and py and info and info.uiMapId == playerMapId and info.x and info.y then
                        local dx = info.x - px
                        local dy = info.y - py
                        score = (missPre and 100000 or 0) + math.sqrt(dx * dx + dy * dy)
                    elseif not info then
                        score = score + 50000
                    end
                    if not bestScore or score < bestScore then
                        bestScore = score
                        bestQ = q
                    end
                end
            end
        end
    end
    return bestQ
end

-- ------------------------------------------------------------------ Taschen-Scan: Quest-Items in den Taschen prüfen (erledigt / kann weg vs. wird gebraucht)
-- Wichtige wiederverwendbare Schlüssel, Zugänge & Werkzeuge, die NIEMALS als "Kann weg" markiert werden dürfen
local KEEP_FOREVER_ITEMS = {
    [5396]  = true, -- Schlüssel zur Kammer (Searing Gorge)
    [6893]  = true, -- Werkstattschlüssel (Gnomeregan)
    [7146]  = true, -- Der Scharlachrote Schlüssel
    [9173]  = "Teleporter Beutebucht -> Gnomeregan", -- Goblin-Transponder
    [9240]  = true, -- Schlaghammer von Zul'Farrak
    [10699] = true, -- Yeh'kinyas Dornenzweig
    [11000] = true, -- Schattenfelsschlüssel (BRD)
    [12344] = true, -- Siegel des Aufstiegs (UBRS)
    [12382] = true, -- Schlüssel zur Stadt (Stratholme)
    [13704] = true, -- Skelettschlüssel (Scholomance)
    [16309] = true, -- Drachenfeueramulett (Onyxia)
    [17191] = true, -- Szepter von Celebras (Maraudon)
    [17333] = true, -- Aqualquintessenz (MC)
    [18249] = true, -- Mondsichelschlüssel (Düsterbruch)
    [22754] = true, -- Ewige Quintessenz (MC)
}

-- Zusätzliche Quest-Zuordnungen für Forever-Items (z. B. benötigte Schlüssel aus requiredSourceItems)
local EXTRA_ITEM_TO_QUESTS = {
    [268520] = { 95124 }, -- Lamoras Schlüssel -> Admiral Lamora (WoW Forever)
}

local function getBagNumSlots(bag)
    if C_Container and C_Container.GetContainerNumSlots then
        return C_Container.GetContainerNumSlots(bag) or 0
    elseif GetContainerNumSlots then
        return GetContainerNumSlots(bag) or 0
    end
    return 0
end

local function getBagSlotInfo(bag, slot)
    if C_Container and C_Container.GetContainerItemInfo then
        local info = C_Container.GetContainerItemInfo(bag, slot)
        if info and info.itemID then
            return info.itemID, info.stackCount or 1, info.iconFileID, info.hyperlink
        end
        return nil
    elseif GetContainerItemInfo then
        local tex, count, _, _, _, _, link, _, _, itemId = GetContainerItemInfo(bag, slot)
        if itemId then
            return itemId, count or 1, tex, link
        end
    end
    return nil
end

local function getBagSlotQuestInfo(bag, slot)
    if C_Container and C_Container.GetContainerItemQuestInfo then
        local ok, qi = pcall(C_Container.GetContainerItemQuestInfo, bag, slot)
        if ok and type(qi) == "table" then
            return qi.isQuestItem and true or false, qi.questID, qi.isActive and true or false
        end
    elseif GetContainerItemQuestInfo then
        local ok, isQ, qid, isAct = pcall(GetContainerItemQuestInfo, bag, slot)
        if ok then
            return isQ and true or false, qid, isAct and true or false
        end
    end
    return false, nil, false
end

local function getItemClassIdSafe(itemId)
    if C_Item and C_Item.GetItemInfoInstant then
        local _, _, _, _, _, classID = C_Item.GetItemInfoInstant(itemId)
        return classID
    elseif GetItemInfoInstant then
        local _, _, _, _, _, classID = GetItemInfoInstant(itemId)
        return classID
    end
    return nil
end

-- Schnelle Übersicht aller Gegenstände in den Taschen des Spielers ([itemId] = Gesamtanzahl)
function ns.GetBagItemCountMap()
    local counts = {}
    for bag = 0, 4 do
        local numSlots = getBagNumSlots(bag)
        for slot = 1, numSlots do
            local itemId, count = getBagSlotInfo(bag, slot)
            if itemId and itemId > 0 then
                counts[itemId] = (counts[itemId] or 0) + (count or 1)
            end
        end
    end
    return counts
end

function ns.ScanBagQuestItems()
    ns.ScanActiveQuestLog()
    local fac = ns.playerFaction or ns.GetViewFaction()
    local comp = ns.GetCompletionTable(fac)
    local byItem = {}
    local orderList = {}

    for bag = 0, 4 do
        local numSlots = getBagNumSlots(bag)
        for slot = 1, numSlots do
            local itemId, count, icon, link = getBagSlotInfo(bag, slot)
            if itemId and itemId > 0 then
                local isQFlag, slotQuestId = getBagSlotQuestInfo(bag, slot)
                local classId = getItemClassIdSafe(itemId)
                local isQuestClass = (classId == 12) -- Enum.ItemClass.Questitem

                local startQ = nil
                if QuestieDB and QuestieDB.QueryItemSingle then
                    local okS, sq = pcall(QuestieDB.QueryItemSingle, itemId, "startQuest")
                    if okS and type(sq) == "number" and sq > 0 then
                        startQ = sq
                    end
                end

                -- Nur echte Quest-Items in den Taschen erfassen (keine normalen Handwerksmaterialien wie Stoff/Erz)
                if isQFlag or isQuestClass or (slotQuestId and slotQuestId > 0) or startQ then
                    local rec = byItem[itemId]
                    if not rec then
                        local iName = (QuestieDB and QuestieDB.QueryItemSingle and QuestieDB.QueryItemSingle(itemId, "name"))
                            or (link and link:match("%[(.-)%]"))
                            or (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(itemId))
                            or ("Gegenstand #" .. tostring(itemId))
                        rec = {
                            itemId = itemId,
                            name   = iName,
                            icon   = icon or ns.GetItemIconSafe(itemId),
                            link   = link,
                            count  = 0,
                            bag    = bag,
                            slot   = slot,
                            qids   = {},
                            qidSet = {},
                        }
                        byItem[itemId] = rec
                        orderList[#orderList + 1] = rec
                    end
                    rec.count = rec.count + (count or 1)

                    local function addQ(qid)
                        if type(qid) == "number" and qid > 0 and not rec.qidSet[qid] then
                            rec.qidSet[qid] = true
                            rec.qids[#rec.qids + 1] = qid
                        end
                    end
                    addQ(slotQuestId)
                    addQ(startQ)
                    if ns.itemToQuests and ns.itemToQuests[itemId] then
                        for i = 1, #ns.itemToQuests[itemId] do
                            addQ(ns.itemToQuests[itemId][i])
                        end
                    end
                    if EXTRA_ITEM_TO_QUESTS[itemId] then
                        for i = 1, #EXTRA_ITEM_TO_QUESTS[itemId] do
                            addQ(EXTRA_ITEM_TO_QUESTS[itemId][i])
                        end
                    end
                    if QuestieDB and QuestieDB.QueryItemSingle then
                        local okR, rel = pcall(QuestieDB.QueryItemSingle, itemId, "relatedQuests")
                        if okR and type(rel) == "table" then
                            for i = 1, #rel do
                                addQ(rel[i])
                            end
                        end
                    end
                end
            end
        end
    end

    local results = {}
    local obsoleteCount = 0

    for _, rec in ipairs(orderList) do
        local questDetails = {}
        local relevantTotal, doneCount, activeCount, openCount = 0, 0, 0, 0
        local firstOpenQuest = nil

        for _, qid in ipairs(rec.qids) do
            local q = ns.quests and ns.quests[qid]
            local include = true
            if q and q.faction ~= "Both" and q.faction ~= fac then
                include = false
            end
            if include then
                relevantTotal = relevantTotal + 1
                local blizzDone = ns.IsBlizzardQuestCompleted and ns.IsBlizzardQuestCompleted(qid) == true
                local isOnLog   = ns.IsBlizzardQuestOnLog and ns.IsBlizzardQuestOnLog(qid) == true
                local isDone    = blizzDone or (comp[qid] and true or false) or (ns.IsManualQuestDone and ns.IsManualQuestDone(qid, fac))
                if not isDone and q then
                    local st = ns.GetQuestStatus(q, fac, comp)
                    if ns.IsStatusDone(st) then isDone = true end
                end

                local qStatus
                if isOnLog then
                    qStatus = "active"
                    activeCount = activeCount + 1
                elseif isDone then
                    qStatus = "completed"
                    doneCount = doneCount + 1
                else
                    qStatus = "missing"
                    openCount = openCount + 1
                    if not firstOpenQuest and q then
                        firstOpenQuest = q
                    end
                end

                local qName = (q and q.name)
                    or (QuestieDB and QuestieDB.QueryQuestSingle and QuestieDB.QueryQuestSingle(qid, "name"))
                    or (C_QuestLog and C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(qid))
                    or ("Quest #" .. tostring(qid))
                questDetails[#questDetails + 1] = {
                    id     = qid,
                    name   = qName,
                    level  = q and q.level or 0,
                    zone   = q and q.zoneName or nil,
                    quest  = q,
                    status = qStatus,
                }
            end
        end

        local status, priority
        if KEEP_FOREVER_ITEMS[rec.itemId] then
            status, priority = "keep", 4
            if type(KEEP_FOREVER_ITEMS[rec.itemId]) == "string" then
                rec.keepNote = KEEP_FOREVER_ITEMS[rec.itemId]
            end
        elseif activeCount > 0 then
            status, priority = "active", 3
        elseif relevantTotal > 0 and openCount == 0 and doneCount == relevantTotal then
            status, priority = "obsolete", 1
            obsoleteCount = obsoleteCount + 1
        elseif openCount > 0 then
            status, priority = "needed", 2
        else
            status, priority = "unknown", 5
        end

        rec.status         = status
        rec.priority       = priority
        rec.quests         = questDetails
        rec.firstOpenQuest = firstOpenQuest
        results[#results + 1] = rec
    end

    table.sort(results, function(a, b)
        if a.priority ~= b.priority then return a.priority < b.priority end
        return a.name < b.name
    end)

    return results, obsoleteCount
end
