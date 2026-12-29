-- Dino_DropTracker · Material-Stufen (1–6), Kürschner-, Stoff- & Entzauber-Vorschau im Tooltip
-- Einheitliche 6er-Skala für alle Berufe (Verzauberkunst, Leder, Schuppen, Stoff, Erz, Kräuter, Edelsteine, Elementare, Fleisch, Fisch).
local _, _m = ...
local ns = _m.Drops

local MAX_TIER = 6

-- Einheitliche 6-Stufen-Einteilung:
--   1 = Sehr niedrig  (Anfang, ~Skill 1–50)
--   2 = Niedrig       (Früh,   ~Skill 50–125)
--   3 = Mittel        (Mitte,  ~Skill 125–200)
--   4 = Hoch          (Fortg., ~Skill 200–260)
--   5 = Sehr hoch     (Profi,  ~Skill 260–300)
--   6 = Endgame       (Raid / Spezial)
local TIER_META = {
    [1] = { label = "Sehr niedrig", r = 0.72, g = 0.72, b = 0.72 }, -- Grau
    [2] = { label = "Niedrig",      r = 0.35, g = 0.92, b = 0.42 }, -- Grün
    [3] = { label = "Mittel",       r = 1.00, g = 0.82, b = 0.15 }, -- Gelb
    [4] = { label = "Hoch",         r = 1.00, g = 0.55, b = 0.15 }, -- Orange
    [5] = { label = "Sehr hoch",    r = 0.78, g = 0.48, b = 1.00 }, -- Lila
    [6] = { label = "Endgame",      r = 1.00, g = 0.38, b = 0.78 }, -- Magenta
}

-- Format: [itemId] = { cat = "Kategorie", tier = 1..6, group = nil | "meat" | "fish" | "scales" }
-- Nutzt Item-IDs, damit die Erkennung auf Deutsch & Englisch zuverlässig funktioniert.
local MATERIAL_TIERS = {
    -- ================================================================ Verzauberkunst · Staub
    [10940] = { cat = "Verzaubern · Staub", tier = 1 }, -- Seltsamer Staub / Strange Dust
    [11083] = { cat = "Verzaubern · Staub", tier = 2 }, -- Seelenstaub / Soul Dust
    [11137] = { cat = "Verzaubern · Staub", tier = 3 }, -- Visionsstaub / Vision Dust
    [11176] = { cat = "Verzaubern · Staub", tier = 4 }, -- Traumstaub / Dream Dust
    [16204] = { cat = "Verzaubern · Staub", tier = 5 }, -- Illusionsstaub / Illusion Dust

    -- ================================================================ Verzauberkunst · Essenzen
    [10938] = { cat = "Verzaubern · Essenz (klein)", tier = 1 }, -- Geringe Magieessenz
    [10939] = { cat = "Verzaubern · Essenz (groß)",  tier = 1 }, -- Große Magieessenz
    [10998] = { cat = "Verzaubern · Essenz (klein)", tier = 2 }, -- Geringe Astralessenz
    [11082] = { cat = "Verzaubern · Essenz (groß)",  tier = 2 }, -- Große Astralessenz
    [11134] = { cat = "Verzaubern · Essenz (klein)", tier = 3 }, -- Geringe Mystikessenz
    [11135] = { cat = "Verzaubern · Essenz (groß)",  tier = 3 }, -- Große Mystikessenz
    [11174] = { cat = "Verzaubern · Essenz (klein)", tier = 4 }, -- Geringe Netheressenz
    [11175] = { cat = "Verzaubern · Essenz (groß)",  tier = 4 }, -- Große Netheressenz
    [16202] = { cat = "Verzaubern · Essenz (klein)", tier = 5 }, -- Geringe ewige Essenz
    [16203] = { cat = "Verzaubern · Essenz (groß)",  tier = 5 }, -- Große ewige Essenz

    -- ================================================================ Verzauberkunst · Splitter & Kristall
    [10978] = { cat = "Verzaubern · Splitter (klein)", tier = 1 }, -- Kleiner gleißender Splitter
    [11084] = { cat = "Verzaubern · Splitter (groß)",  tier = 1 }, -- Großer gleißender Splitter
    [11138] = { cat = "Verzaubern · Splitter (klein)", tier = 3 }, -- Kleiner leuchtender Splitter
    [11139] = { cat = "Verzaubern · Splitter (groß)",  tier = 3 }, -- Großer leuchtender Splitter
    [11177] = { cat = "Verzaubern · Splitter (klein)", tier = 4 }, -- Kleiner strahlender Splitter
    [11178] = { cat = "Verzaubern · Splitter (groß)",  tier = 4 }, -- Großer strahlender Splitter
    [14343] = { cat = "Verzaubern · Splitter (klein)", tier = 5 }, -- Kleiner glänzender Splitter
    [14344] = { cat = "Verzaubern · Splitter (groß)",  tier = 5 }, -- Großer glänzender Splitter
    [20725] = { cat = "Verzaubern · Kristall",         tier = 6 }, -- Nexuskristall

    -- ================================================================ Leder & Bälge
    [2934]  = { cat = "Leder · Reste",  tier = 1 }, -- Verdorbene Lederflicken
    [2318]  = { cat = "Leder",          tier = 1 }, -- Leichtes Leder
    [783]   = { cat = "Balg",           tier = 1 }, -- Leichter Balg
    [4231]  = { cat = "Balg (gegerbt)", tier = 1 }, -- Geschmeidiger leichter Balg
    [2319]  = { cat = "Leder",          tier = 2 }, -- Mittleres Leder
    [4232]  = { cat = "Balg",           tier = 2 }, -- Mittlerer Balg
    [4233]  = { cat = "Balg (gegerbt)", tier = 2 }, -- Geschmeidiger mittlerer Balg
    [4234]  = { cat = "Leder",          tier = 3 }, -- Schweres Leder
    [4235]  = { cat = "Balg",           tier = 3 }, -- Schwerer Balg
    [4236]  = { cat = "Balg (gegerbt)", tier = 3 }, -- Geschmeidiger schwerer Balg
    [4304]  = { cat = "Leder",          tier = 4 }, -- Dickes Leder
    [8169]  = { cat = "Balg",           tier = 4 }, -- Dicker Balg
    [8172]  = { cat = "Balg (gegerbt)", tier = 4 }, -- Geschmeidiger dicker Balg
    [8170]  = { cat = "Leder",          tier = 5 }, -- Unverwüstliches Leder
    [8171]  = { cat = "Balg",           tier = 5 }, -- Unverwüstlicher Balg
    [15407] = { cat = "Balg (gegerbt)", tier = 6 }, -- Geschmeidiger unverwüstlicher Balg

    -- ================================================================ Schuppen & Spezialleder (separat schaltbar)
    [5784]  = { cat = "Schuppe",        tier = 1, group = "scales" }, -- Schleimige Murlocschuppe
    [5785]  = { cat = "Schuppe",        tier = 2, group = "scales" }, -- Dicke Murlocschuppe
    [6470]  = { cat = "Schuppe",        tier = 2, group = "scales" }, -- Deviatschuppe
    [6471]  = { cat = "Schuppe",        tier = 2, group = "scales" }, -- Perfekte Deviatschuppe
    [7286]  = { cat = "Schuppe",        tier = 3, group = "scales" }, -- Schwarze Welpenschuppe
    [7287]  = { cat = "Schuppe",        tier = 3, group = "scales" }, -- Rote Welpenschuppe
    [7392]  = { cat = "Schuppe",        tier = 3, group = "scales" }, -- Grüne Welpenschuppe
    [8167]  = { cat = "Schuppe",        tier = 3, group = "scales" }, -- Schildkrötenschuppe
    [8154]  = { cat = "Schuppe",        tier = 4, group = "scales" }, -- Skorpidenschuppe
    [8165]  = { cat = "Schuppe",        tier = 4, group = "scales" }, -- Abgetragene Drachenschuppe
    [15408] = { cat = "Schuppe",        tier = 5, group = "scales" }, -- Schwere Skorpidenschuppe
    [15412] = { cat = "Schuppe",        tier = 5, group = "scales" }, -- Grüne Drachenschuppe
    [15414] = { cat = "Schuppe",        tier = 5, group = "scales" }, -- Rote Drachenschuppe
    [15415] = { cat = "Schuppe",        tier = 5, group = "scales" }, -- Blaue Drachenschuppe
    [15416] = { cat = "Schuppe",        tier = 5, group = "scales" }, -- Schwarze Drachenschuppe
    [15417] = { cat = "Spezialleder",   tier = 5, group = "scales" }, -- Teufelssaurierleder
    [15419] = { cat = "Spezialleder",   tier = 5, group = "scales" }, -- Kriegsbärenleder
    [15422] = { cat = "Spezialleder",   tier = 5, group = "scales" }, -- Frostsäblerleder
    [15423] = { cat = "Spezialleder",   tier = 5, group = "scales" }, -- Schimärenleder
    [12810] = { cat = "Spezialleder",   tier = 5, group = "scales" }, -- Verzaubertes Leder
    [8973]  = { cat = "Spezialleder",   tier = 3, group = "scales" }, -- Dicke Yetihaut
    [18969] = { cat = "Spezialleder",   tier = 5, group = "scales" }, -- Unversehrte Yetihaut
    [5083]  = { cat = "Spezialleder",   tier = 1, group = "scales" }, -- Dünnes Kodohaut
    [15410] = { cat = "Schuppe",        tier = 6, group = "scales" }, -- Schuppe von Onyxia
    [17012] = { cat = "Spezialleder",   tier = 6, group = "scales" }, -- Kernleder

    -- ================================================================ Stoff
    [2589]  = { cat = "Stoff",           tier = 1 }, -- Leinenstoff
    [2996]  = { cat = "Stoffballen",     tier = 1 }, -- Leinenstoffballen
    [2592]  = { cat = "Stoff",           tier = 2 }, -- Wollstoff
    [2997]  = { cat = "Stoffballen",     tier = 2 }, -- Wollstoffballen
    [4306]  = { cat = "Stoff",           tier = 3 }, -- Seidenstoff
    [4305]  = { cat = "Stoffballen",     tier = 3 }, -- Seidenstoffballen
    [4338]  = { cat = "Stoff",           tier = 4 }, -- Magiestoff
    [4339]  = { cat = "Stoffballen",     tier = 4 }, -- Magiestoffballen
    [14047] = { cat = "Stoff",           tier = 5 }, -- Runenstoff
    [14048] = { cat = "Stoffballen",     tier = 5 }, -- Runenstoffballen
    [14256] = { cat = "Stoff · Spezial", tier = 6 }, -- Teufelsstoff
    [14342] = { cat = "Stoff · Spezial", tier = 6 }, -- Mondstoff

    -- ================================================================ Bergbau · Erz & Barren
    [2770]  = { cat = "Bergbau · Erz",    tier = 1 }, -- Kupfererz
    [2840]  = { cat = "Bergbau · Barren", tier = 1 }, -- Kupferbarren
    [2771]  = { cat = "Bergbau · Erz",    tier = 2 }, -- Zinnerz
    [3576]  = { cat = "Bergbau · Barren", tier = 2 }, -- Zinnbarren
    [2841]  = { cat = "Bergbau · Barren", tier = 2 }, -- Bronzebarren
    [2775]  = { cat = "Bergbau · Erz",    tier = 2 }, -- Silbererz
    [2842]  = { cat = "Bergbau · Barren", tier = 2 }, -- Silberbarren
    [2772]  = { cat = "Bergbau · Erz",    tier = 3 }, -- Eisenerz
    [3575]  = { cat = "Bergbau · Barren", tier = 3 }, -- Eisenbarren
    [3859]  = { cat = "Bergbau · Barren", tier = 3 }, -- Stahlbarren
    [2776]  = { cat = "Bergbau · Erz",    tier = 3 }, -- Golderz
    [3577]  = { cat = "Bergbau · Barren", tier = 3 }, -- Goldbarren
    [3858]  = { cat = "Bergbau · Erz",    tier = 4 }, -- Mithrilerz
    [3860]  = { cat = "Bergbau · Barren", tier = 4 }, -- Mithrilbarren
    [7911]  = { cat = "Bergbau · Erz",    tier = 4 }, -- Echtsilbererz
    [6037]  = { cat = "Bergbau · Barren", tier = 4 }, -- Echtsilberbarren
    [10620] = { cat = "Bergbau · Erz",    tier = 5 }, -- Thoriumerz
    [12359] = { cat = "Bergbau · Barren", tier = 5 }, -- Thoriumbarren
    [11370] = { cat = "Bergbau · Erz",    tier = 6 }, -- Dunkeleisenerz
    [11371] = { cat = "Bergbau · Barren", tier = 6 }, -- Dunkeleisenbarren
    [12360] = { cat = "Bergbau · Barren", tier = 6 }, -- Arkanitbarren

    -- ================================================================ Steine
    [2835]  = { cat = "Bergbau · Stein", tier = 1 }, -- Rauer Stein
    [2836]  = { cat = "Bergbau · Stein", tier = 2 }, -- Grober Stein
    [2838]  = { cat = "Bergbau · Stein", tier = 3 }, -- Schwerer Stein
    [7912]  = { cat = "Bergbau · Stein", tier = 4 }, -- Robuster Stein
    [12365] = { cat = "Bergbau · Stein", tier = 5 }, -- Verdichteter Stein

    -- ================================================================ Kräuter
    [2447]  = { cat = "Kraut", tier = 1 }, -- Friedensblume
    [765]   = { cat = "Kraut", tier = 1 }, -- Silberblatt
    [2449]  = { cat = "Kraut", tier = 1 }, -- Erdwurzel
    [785]   = { cat = "Kraut", tier = 1 }, -- Maguskönigskraut
    [2450]  = { cat = "Kraut", tier = 1 }, -- Wilddornrose
    [2452]  = { cat = "Kraut", tier = 2 }, -- Flitzdistel
    [2453]  = { cat = "Kraut", tier = 2 }, -- Beulengras
    [3820]  = { cat = "Kraut", tier = 2 }, -- Würgetang
    [3355]  = { cat = "Kraut", tier = 2 }, -- Wildstahlblume
    [3369]  = { cat = "Kraut", tier = 2 }, -- Grabmoos
    [3356]  = { cat = "Kraut", tier = 2 }, -- Königsblut
    [3357]  = { cat = "Kraut", tier = 3 }, -- Lebenswurz
    [3818]  = { cat = "Kraut", tier = 3 }, -- Blassblatt
    [3821]  = { cat = "Kraut", tier = 3 }, -- Golddorn
    [3358]  = { cat = "Kraut", tier = 3 }, -- Khadgars Schnurrbart
    [3819]  = { cat = "Kraut", tier = 3 }, -- Winterbiss
    [4625]  = { cat = "Kraut", tier = 3 }, -- Feuerblüte
    [8831]  = { cat = "Kraut", tier = 3 }, -- Lila Lotus
    [8836]  = { cat = "Kraut", tier = 4 }, -- Arthas' Tränen
    [8838]  = { cat = "Kraut", tier = 4 }, -- Sonnengras
    [8839]  = { cat = "Kraut", tier = 4 }, -- Blindkraut
    [8845]  = { cat = "Kraut", tier = 4 }, -- Geisterpilz
    [8846]  = { cat = "Kraut", tier = 4 }, -- Gromsblut
    [13464] = { cat = "Kraut", tier = 5 }, -- Goldener Sansam
    [13463] = { cat = "Kraut", tier = 5 }, -- Traumblatt
    [13465] = { cat = "Kraut", tier = 5 }, -- Bergsilberweisling
    [13466] = { cat = "Kraut", tier = 5 }, -- Pestblüte
    [13467] = { cat = "Kraut", tier = 5 }, -- Eiskappe
    [13468] = { cat = "Kraut", tier = 6 }, -- Schwarzer Lotus

    -- ================================================================ Edelsteine
    [774]   = { cat = "Edelstein", tier = 1 }, -- Malachit
    [818]   = { cat = "Edelstein", tier = 1 }, -- Tigerauge
    [1210]  = { cat = "Edelstein", tier = 1 }, -- Schattenstein
    [1206]  = { cat = "Edelstein", tier = 2 }, -- Moosachat
    [1705]  = { cat = "Edelstein", tier = 2 }, -- Geringer Mondstein
    [1529]  = { cat = "Edelstein", tier = 2 }, -- Jade
    [3864]  = { cat = "Edelstein", tier = 3 }, -- Citrin
    [7909]  = { cat = "Edelstein", tier = 3 }, -- Aquamarin
    [7910]  = { cat = "Edelstein", tier = 4 }, -- Sternrubin
    [12361] = { cat = "Edelstein", tier = 5 }, -- Blauer Saphir
    [12364] = { cat = "Edelstein", tier = 5 }, -- Riesiger Smaragd
    [12799] = { cat = "Edelstein", tier = 5 }, -- Großer Opal
    [12800] = { cat = "Edelstein", tier = 6 }, -- Azerothianischer Diamant
    [12363] = { cat = "Edelstein", tier = 6 }, -- Arkankristall

    -- ================================================================ Elementare
    [7067]  = { cat = "Elementar · Erde",   tier = 2 }, -- Elementarerde
    [7068]  = { cat = "Elementar · Feuer",  tier = 2 }, -- Elementarfeuer
    [7069]  = { cat = "Elementar · Luft",   tier = 2 }, -- Elementarluft
    [7070]  = { cat = "Elementar · Wasser", tier = 2 }, -- Elementarwasser
    [7075]  = { cat = "Elementar · Erde",   tier = 4 }, -- Kern der Erde
    [7077]  = { cat = "Elementar · Feuer",  tier = 4 }, -- Herz des Feuers
    [7081]  = { cat = "Elementar · Luft",   tier = 4 }, -- Hauch des Windes
    [7079]  = { cat = "Elementar · Wasser", tier = 4 }, -- Kugel des Wassers
    [10286] = { cat = "Elementar · Natur",  tier = 4 }, -- Herz der Wildnis
    [7972]  = { cat = "Elementar · Untot",  tier = 4 }, -- Sekret des Untodes
    [7076]  = { cat = "Elementar · Erde",   tier = 6 }, -- Essenz der Erde
    [7078]  = { cat = "Elementar · Feuer",  tier = 6 }, -- Essenz des Feuers
    [7082]  = { cat = "Elementar · Luft",   tier = 6 }, -- Essenz der Luft
    [7080]  = { cat = "Elementar · Wasser", tier = 6 }, -- Essenz des Wassers
    [12803] = { cat = "Elementar · Leben",  tier = 6 }, -- Lebende Essenz
    [12808] = { cat = "Elementar · Untot",  tier = 6 }, -- Essenz des Untodes

    -- ================================================================ Fleisch (separat schaltbar)
    [729]   = { cat = "Fleisch", tier = 1, group = "meat" }, -- Zähes Geierfleisch
    [769]   = { cat = "Fleisch", tier = 1, group = "meat" }, -- Brocken Eberfleisch
    [1015]  = { cat = "Fleisch", tier = 1, group = "meat" }, -- Mageres Wolffleisch
    [2672]  = { cat = "Fleisch", tier = 1, group = "meat" }, -- Zähes Wolffleisch
    [2673]  = { cat = "Fleisch", tier = 1, group = "meat" }, -- Kojotenfleisch
    [2677]  = { cat = "Fleisch", tier = 1, group = "meat" }, -- Eberrippchen
    [2886]  = { cat = "Fleisch", tier = 1, group = "meat" }, -- Klippeneberrippchen
    [2924]  = { cat = "Fleisch", tier = 1, group = "meat" }, -- Krokiliskenfleisch
    [5465]  = { cat = "Fleisch", tier = 1, group = "meat" }, -- Kleines Spinnenbein
    [6889]  = { cat = "Ei",      tier = 1, group = "meat" }, -- Kleines Ei
    [1081]  = { cat = "Fleisch", tier = 2, group = "meat" }, -- Knuspriges Spinnenfleisch
    [2251]  = { cat = "Fleisch", tier = 2, group = "meat" }, -- Klebriges Spinnenbein
    [3173]  = { cat = "Fleisch", tier = 2, group = "meat" }, -- Bärenfleisch
    [3667]  = { cat = "Fleisch", tier = 2, group = "meat" }, -- Zartes Krokiliskenfleisch
    [3685]  = { cat = "Ei",      tier = 2, group = "meat" }, -- Raptorei
    [3712]  = { cat = "Fleisch", tier = 2, group = "meat" }, -- Schildkrötenfleisch
    [5469]  = { cat = "Fleisch", tier = 2, group = "meat" }, -- Schreiterfleisch
    [5471]  = { cat = "Fleisch", tier = 2, group = "meat" }, -- Hirschfleisch / Stag Meat
    [12202] = { cat = "Fleisch", tier = 2, group = "meat" }, -- Tigerfleisch
    [3730]  = { cat = "Fleisch", tier = 3, group = "meat" }, -- Großes Bärenfleisch
    [3731]  = { cat = "Fleisch", tier = 3, group = "meat" }, -- Löwenfleisch
    [12037] = { cat = "Fleisch", tier = 3, group = "meat" }, -- Seltsames Fleisch
    [12184] = { cat = "Fleisch", tier = 3, group = "meat" }, -- Raptorenfleisch
    [12203] = { cat = "Fleisch", tier = 3, group = "meat" }, -- Rotes Wolffleisch
    [12204] = { cat = "Fleisch", tier = 3, group = "meat" }, -- Schweres Kodofleisch
    [12205] = { cat = "Fleisch", tier = 3, group = "meat" }, -- Weißes Spinnenfleisch
    [12206] = { cat = "Fleisch", tier = 4, group = "meat" }, -- Zartes Wolffleisch
    [12208] = { cat = "Fleisch", tier = 4, group = "meat" }, -- Zartes Krebsfleisch
    [12223] = { cat = "Fleisch", tier = 4, group = "meat" }, -- Fleischiger Fledermausflügel
    [12207] = { cat = "Ei",      tier = 5, group = "meat" }, -- Riesenei
    [20424] = { cat = "Fleisch", tier = 5, group = "meat" }, -- Sandwurmfleisch

    -- ================================================================ Fisch (separat schaltbar)
    [6289]  = { cat = "Fisch", tier = 1, group = "fish" }, -- Roher Langschnauzen-Schlammschnapper
    [6291]  = { cat = "Fisch", tier = 1, group = "fish" }, -- Roher glänzender Kleinfisch
    [6303]  = { cat = "Fisch", tier = 1, group = "fish" }, -- Rohe Glattschuppen-Makrele
    [6308]  = { cat = "Fisch", tier = 1, group = "fish" }, -- Roher Borstenbart-Wels
    [6317]  = { cat = "Fisch", tier = 1, group = "fish" }, -- Roher Lochfrenzy
    [6361]  = { cat = "Fisch", tier = 1, group = "fish" }, -- Roher Regenbogenflossen-Thunfisch
    [6358]  = { cat = "Fisch", tier = 2, group = "fish" }, -- Öliges Schwarzmaul
    [6359]  = { cat = "Fisch", tier = 2, group = "fish" }, -- Feuerflossen-Schnapper
    [6362]  = { cat = "Fisch", tier = 2, group = "fish" }, -- Roher Steinschuppenkabeljau
    [6522]  = { cat = "Fisch", tier = 2, group = "fish" }, -- Deviatfisch
    [8365]  = { cat = "Fisch", tier = 3, group = "fish" }, -- Rohe Mithrilkopfforelle
    [13754] = { cat = "Fisch", tier = 3, group = "fish" }, -- Roher glänzender Machtfisch
    [13756] = { cat = "Fisch", tier = 3, group = "fish" }, -- Roher Sommerbarsch
    [13758] = { cat = "Fisch", tier = 3, group = "fish" }, -- Roher Rotkiemenfisch
    [13755] = { cat = "Fisch", tier = 4, group = "fish" }, -- Winterkalmar
    [13759] = { cat = "Fisch", tier = 4, group = "fish" }, -- Roher Nachtflossenschnapper
    [13760] = { cat = "Fisch", tier = 4, group = "fish" }, -- Roher Sonnenschuppenlachs
    [13888] = { cat = "Fisch", tier = 4, group = "fish" }, -- Dunkelklauenhummer
    [13889] = { cat = "Fisch", tier = 4, group = "fish" }, -- Roher Weißschuppenlachs
    [13422] = { cat = "Fisch", tier = 5, group = "fish" }, -- Steinschuppenaal
    [13890] = { cat = "Fisch", tier = 5, group = "fish" }, -- Gepanzerter Fisch
    [13893] = { cat = "Fisch", tier = 5, group = "fish" }, -- Großer roher Machtfisch
}

ns.MATERIAL_TIERS = MATERIAL_TIERS
ns.MATERIAL_MAX_TIER = MAX_TIER

function ns.IsMaterialTiersEnabled(group)
    if ns.Hub and ns.Hub.IsModuleEnabled and not ns.Hub.IsModuleEnabled("drops") then
        return false
    end
    local cdb = DinoDropTrackerCharDB
    local s = cdb and cdb.settings
    if s and s.showMaterialTiers == false then
        return false
    end
    if s and group == "meat" and s.showMatMeat == false then
        return false
    end
    if s and group == "fish" and s.showMatFish == false then
        return false
    end
    if s and group == "scales" and s.showMatScales == false then
        return false
    end
    return true
end

function ns.GetMaterialTierInfo(itemId)
    if type(itemId) ~= "number" or itemId <= 0 then return nil end
    return MATERIAL_TIERS[itemId]
end

local function isSecret(val)
    return issecretvalue and issecretvalue(val)
end

local function extractItemId(tooltip, data)
    if type(data) == "table" and not isSecret(data.id) and type(data.id) == "number" and data.id > 0 then
        return data.id
    end
    if tooltip and type(tooltip.GetItem) == "function" then
        local ok, _, link = pcall(tooltip.GetItem, tooltip)
        if ok and not isSecret(link) and type(link) == "string" then
            local id = link:match("item:(%d+)")
            if id then return tonumber(id) end
        end
    end
    return nil
end

local function addMaterialTierLine(tooltip, data)
    if not tooltip or not tooltip.AddDoubleLine then return end

    local itemId = extractItemId(tooltip, data)
    if not itemId then return end

    local info = MATERIAL_TIERS[itemId]
    if not info then return end

    if not ns.IsMaterialTiersEnabled(info.group) then return end

    -- Duplikate pro Tooltip-Anzeige verhindern
    if tooltip._dinoMatTierItemId == itemId then return end
    tooltip._dinoMatTierItemId = itemId

    local meta = TIER_META[info.tier] or TIER_META[1]
    local leftText  = string.format("|cff00d8ff%s|r", info.cat)
    local rightText = string.format("Stufe %d/%d · %s", info.tier, MAX_TIER, meta.label)
    pcall(tooltip.AddDoubleLine, tooltip, leftText, rightText, 0.8, 0.9, 1.0, meta.r, meta.g, meta.b)
end

-- ------------------------------------------------------------------ Entzauber-Vorschau (Items)
local function isDisenchantEnabled()
    if ns.Hub and ns.Hub.IsModuleEnabled and not ns.Hub.IsModuleEnabled("drops") then
        return false
    end
    local cdb = DinoDropTrackerCharDB
    if cdb and cdb.settings and cdb.settings.showDisenchantTooltip == false then
        return false
    end
    return true
end

local function addPreviewLines(tooltip, header, entries)
    if not entries or #entries == 0 then return end
    for i = 1, #entries do
        local e = entries[i]
        local meta = TIER_META[e.tier] or TIER_META[1]
        local left  = (i == 1) and header or " "
        local right = string.format("%s ~%d%% (%d/%d)", e.name, e.pct, e.tier, MAX_TIER)
        pcall(tooltip.AddDoubleLine, tooltip, left, right, 0.85, 0.9, 1.0, meta.r, meta.g, meta.b)
    end
end

local function getDisenchantPreview(quality, iLvl)
    if quality == 2 then -- Uncommon (Grün: ~75% Staub, ~20% Essenz, ~5% Splitter)
        if iLvl <= 20 then
            return { { name = "Seltsamer Staub", pct = 75, tier = 1 }, { name = "Magieessenz", pct = 20, tier = 1 } }
        elseif iLvl <= 25 then
            return { { name = "Seltsamer Staub", pct = 75, tier = 1 }, { name = "Astralessenz", pct = 20, tier = 2 } }
        elseif iLvl <= 30 then
            return { { name = "Seelenstaub", pct = 75, tier = 2 }, { name = "Astralessenz", pct = 20, tier = 2 } }
        elseif iLvl <= 35 then
            return { { name = "Seelenstaub", pct = 75, tier = 2 }, { name = "Mystikessenz", pct = 20, tier = 3 } }
        elseif iLvl <= 40 then
            return { { name = "Visionsstaub", pct = 75, tier = 3 }, { name = "Mystikessenz", pct = 20, tier = 3 } }
        elseif iLvl <= 45 then
            return { { name = "Visionsstaub", pct = 75, tier = 3 }, { name = "Netheressenz", pct = 20, tier = 4 } }
        elseif iLvl <= 50 then
            return { { name = "Traumstaub", pct = 75, tier = 4 }, { name = "Netheressenz", pct = 20, tier = 4 } }
        elseif iLvl <= 55 then
            return { { name = "Traumstaub", pct = 75, tier = 4 }, { name = "Ewige Essenz", pct = 20, tier = 5 } }
        else
            return { { name = "Illusionsstaub", pct = 75, tier = 5 }, { name = "Ewige Essenz", pct = 20, tier = 5 } }
        end
    elseif quality == 3 then -- Rare (Blau: ~100% Splitter)
        if iLvl <= 25 then     return { { name = "Kl. gleißender Splitter", pct = 100, tier = 1 } }
        elseif iLvl <= 30 then return { { name = "Gr. gleißender Splitter", pct = 100, tier = 1 } }
        elseif iLvl <= 35 then return { { name = "Kl. leuchtender Splitter", pct = 100, tier = 3 } }
        elseif iLvl <= 40 then return { { name = "Gr. leuchtender Splitter", pct = 100, tier = 3 } }
        elseif iLvl <= 45 then return { { name = "Kl. strahlender Splitter", pct = 100, tier = 4 } }
        elseif iLvl <= 50 then return { { name = "Gr. strahlender Splitter", pct = 100, tier = 4 } }
        elseif iLvl <= 55 then return { { name = "Kl. glänzender Splitter", pct = 100, tier = 5 } }
        else                   return { { name = "Gr. glänzender Splitter", pct = 100, tier = 5 } }
        end
    elseif quality == 4 then -- Epic (Lila)
        if iLvl <= 55 then return { { name = "Gr. glänzender Splitter", pct = 100, tier = 5 } }
        else               return { { name = "Nexuskristall", pct = 100, tier = 6 } }
        end
    end
    return nil
end

local function extractItemLink(tooltip, itemId)
    if tooltip and type(tooltip.GetItem) == "function" then
        local ok, _, link = pcall(tooltip.GetItem, tooltip)
        if ok and not isSecret(link) and type(link) == "string" and link ~= "" then
            return link
        end
    end
    return itemId
end

local function addDisenchantLine(tooltip, data)
    if not isDisenchantEnabled() then return end
    if not tooltip or not tooltip.AddDoubleLine then return end

    local itemId = extractItemId(tooltip, data)
    if not itemId then return end
    if tooltip._dinoDeItemId == itemId then return end

    local itemRef = extractItemLink(tooltip, itemId)
    local quality, baseILvl, equipLoc, classID
    if C_Item and C_Item.GetItemInfo then
        local ok, _, _, q, lv, _, _, _, _, eqLoc, _, _, cID = pcall(C_Item.GetItemInfo, itemRef)
        if ok then quality, baseILvl, equipLoc, classID = q, lv, eqLoc, cID end
    elseif GetItemInfo then
        local ok, _, _, q, lv, _, _, _, _, eqLoc, _, _, cID = pcall(GetItemInfo, itemRef)
        if ok then quality, baseILvl, equipLoc, classID = q, lv, eqLoc, cID end
    end

    if isSecret(quality) or isSecret(classID) or isSecret(equipLoc) then return end
    if quality ~= 2 and quality ~= 3 and quality ~= 4 then return end
    if classID ~= 2 and classID ~= 4 then return end -- Nur Waffen (2) & Rüstung (4)
    if equipLoc == "" or equipLoc == "INVTYPE_NON_EQUIP" or equipLoc == "INVTYPE_BODY" or equipLoc == "INVTYPE_TABARD" then
        return
    end

    local iLvl = baseILvl
    if C_Item and C_Item.GetDetailedItemLevelInfo and type(itemRef) == "string" then
        local okL, dlv = pcall(C_Item.GetDetailedItemLevelInfo, itemRef)
        if okL and not isSecret(dlv) and type(dlv) == "number" and dlv > 0 then iLvl = dlv end
    elseif GetDetailedItemLevelInfo and type(itemRef) == "string" then
        local okL, dlv = pcall(GetDetailedItemLevelInfo, itemRef)
        if okL and not isSecret(dlv) and type(dlv) == "number" and dlv > 0 then iLvl = dlv end
    end
    if isSecret(iLvl) or type(iLvl) ~= "number" or iLvl <= 0 then return end

    local entries = getDisenchantPreview(quality, iLvl)
    if not entries then return end

    tooltip._dinoDeItemId = itemId
    addPreviewLines(tooltip, "|cffc77affEntzaubern|r", entries)
end

-- ------------------------------------------------------------------ Kürschner-Vorschau (Tiere / Drachkin)
local function isSkinningTooltipEnabled()
    if ns.Hub and ns.Hub.IsModuleEnabled and not ns.Hub.IsModuleEnabled("drops") then
        return false
    end
    local cdb = DinoDropTrackerCharDB
    if cdb and cdb.settings and cdb.settings.showSkinningTooltip == false then
        return false
    end
    return true
end

-- Nicht kürschnerbare Wildtier-Familien (UnitCreatureFamily DE & EN, normalisiert)
local NON_SKINNABLE_FAMILIES = {
    ["spinne"] = true, ["spider"] = true,
    ["krebs"] = true, ["krabbe"] = true, ["crab"] = true,
    ["aasvogel"] = true, ["carrion bird"] = true,
    ["eule"] = true, ["owl"] = true,
    ["raubvogel"] = true, ["bird of prey"] = true,
    ["weitschreiter"] = true, ["tallstrider"] = true,
    ["wurm"] = true, ["worm"] = true,
    ["silithid"] = true,
    ["kafer"] = true, ["beetle"] = true,
    ["wespe"] = true, ["wasp"] = true,
    ["motte"] = true, ["moth"] = true,
    ["sporenschwinge"] = true, ["sporebat"] = true,
    ["netherrochen"] = true, ["nether ray"] = true,
}

-- Nicht kürschnerbare Wildtier-/Drachkin-Namensteile (Würmer, Silithiden, Spinnen, Krebse, Vögel, Feendrachen usw.)
local NON_SKINNABLE_NAMES = {
    -- Würmer / Maden / Larven (z. B. Baggerschläger, Baggerbrecher / Dredge Striker, Dredge Crusher)
    "bagger", "baggerschlager", "dredge", "wurm", "worm", "grabwurm", "larve", "larva", "made", "grub",
    "tunnelgraber", "tunneler", "bohrer", "borer", "steinbohrer", "felsbohrer",
    -- Silithiden / Käfer / Wespen / Insekten
    "silithid", "centipaar", "gorishi", "qiraji", "skarabaus", "scarab", "kafer", "beetle", "wespe", "wasp",
    "hornisse", "hornet", "schwarmer", "swarmer", "hive'", "kakerlake", "roach",
    "heuschrecke", "locust", "ameise",
    -- Spinnen (z. B. Sandhuscher / Sand Skitterer)
    "spinne", "spider", "sandhuscher", "skitterer", "tarantel", "tarantula",
    "netzweber", "webweaver", "witwe", "widow", "krabbler", "creeper",
    -- Krebse / Krabben / Hummer
    "krebs", "krabbe", "crab", "hummer", "lobster", "makrura", "strandkriecher", "kustenkriecher",
    -- Vögel & Weitschreiter (Federn -> in Classic/Forever nicht kürschnerbar)
    "geier", "vulture", "bussard", "buzzard", "kondor", "condor", "adler", "eagle",
    "falke", "hawk", "falcon", "eule", "owl", "mowe", "seagull", "papagei", "parrot",
    "rabe", "raven", "krahe", "crow", "weitschreiter", "ebenenschreiter", "schreiter", "strider",
    "hippogryph", "hyppogryph", "greif", "gryphon", "windreiter", "wyvern",
    -- Fische / Haie / Dreschadons & Feendrachen
    "hai", "shark", "threshadon", "dreschadon", "feendrache", "faerie dragon", "flimmerflugel", "sprite darter",
}

-- Nicht-Wildtiere (z. B. Humanoide / Dämonen), die in Classic & WoW Forever kürschnerbar sind!
local EXTRA_SKINNABLE_NAMES = {
    "yeti", "wendigo",
    "worgen", "wolfsmensch", "sohn von arugal", "son of arugal",
    "mondzorn", "moonrage", "schattenfang", "shadowfang",
    "blutreisser", "bloodfang", "bleichmahne", "rotthide", "moderfell", "nachtrufer", "fenrus",
    "kernhund", "core hound", "magmadar",
}

local function tooltipHasSkinnableTag(tooltip)
    if not tooltip or type(tooltip.GetName) ~= "function" then return false end
    local tName = tooltip:GetName()
    if type(tName) ~= "string" or tName == "" then return false end
    local maxL = math.min(8, (tooltip.NumLines and tooltip:NumLines()) or 8)
    for i = 2, maxL do
        local fs = _G[tName .. "TextLeft" .. i]
        if fs and fs.GetText then
            local ok, txt = pcall(fs.GetText, fs)
            if ok and not isSecret(txt) and type(txt) == "string" and txt ~= "" then
                local low = ns.norm and ns.norm(txt) or txt:lower()
                if low == "hautbar" or low == "skinnable" then
                    return true
                end
            end
        end
    end
    return false
end

local function isKnownNonSkinnable(nLow, fLow)
    if fLow ~= "" and NON_SKINNABLE_FAMILIES[fLow] then
        return true
    end
    if nLow ~= "" then
        for i = 1, #NON_SKINNABLE_NAMES do
            if nLow:find(NON_SKINNABLE_NAMES[i], 1, true) then
                return true
            end
        end
    end
    return false
end

local function isExtraSkinnableMob(nLow)
    if nLow == "" then return false end
    if DinoDropTrackerDB and DinoDropTrackerDB.skinnableMobs and DinoDropTrackerDB.skinnableMobs[nLow] then
        return true
    end
    for i = 1, #EXTRA_SKINNABLE_NAMES do
        if nLow:find(EXTRA_SKINNABLE_NAMES[i], 1, true) then
            return true
        end
    end
    return false
end

local function getSkinningPreview(level, cType, mobName, cFamily, confirmedSkinnable)
    local tLow = ns.norm and ns.norm(cType) or (cType or ""):lower()
    local nLow = ns.norm and ns.norm(mobName) or (mobName or ""):lower()
    local fLow = ns.norm and ns.norm(cFamily) or (cFamily or ""):lower()

    if confirmedSkinnable and nLow ~= "" and DinoDropTrackerDB then
        DinoDropTrackerDB.skinnableMobs = DinoDropTrackerDB.skinnableMobs or {}
        DinoDropTrackerDB.skinnableMobs[nLow] = true
    end

    if not confirmedSkinnable and isKnownNonSkinnable(nLow, fLow) then
        return nil
    end

    local isDragon = (tLow == "drachkin" or tLow == "dragonkin")
    local isBeast  = (tLow == "wildtier" or tLow == "beast")
    local isYeti   = (nLow:find("yeti", 1, true) ~= nil) or (nLow:find("wendigo", 1, true) ~= nil)
    local isCore   = (nLow:find("kernhund", 1, true) ~= nil) or (nLow:find("core hound", 1, true) ~= nil) or (nLow:find("magmadar", 1, true) ~= nil)
    local isExtra  = confirmedSkinnable or isYeti or isCore or isExtraSkinnableMob(nLow)

    if not isBeast and not isDragon and not isExtra then return nil end

    -- Spezielle Schuppen / Leder nach Mob-Art
    if isCore then
        return { { name = "Kernleder", pct = 100, tier = 6 } }
    elseif nLow:find("teufelssaurier", 1, true) or nLow:find("devilsaur", 1, true) then
        return { { name = "Teufelssaurierleder", pct = 90, tier = 5 }, { name = "Unverw. Leder", pct = 10, tier = 5 } }
    elseif nLow:find("frostsabler", 1, true) or nLow:find("frostsaber", 1, true) then
        return { { name = "Unverw. Leder", pct = 70, tier = 5 }, { name = "Frostsäblerleder", pct = 30, tier = 5 } }
    elseif nLow:find("schimare", 1, true) or nLow:find("chimera", 1, true) or nLow:find("chimaera", 1, true) then
        return { { name = "Unverw. Leder", pct = 70, tier = 5 }, { name = "Schimärenleder", pct = 30, tier = 5 } }
    elseif isYeti then
        if level == -1 or level >= 50 then
            return { { name = "Unverw. Leder", pct = 75, tier = 5 }, { name = "Unvers. Yetihaut", pct = 25, tier = 5 } }
        elseif level >= 30 then
            return { { name = "Schweres Leder", pct = 70, tier = 3 }, { name = "Dicke Yetihaut", pct = 30, tier = 3 } }
        end
    end

    if isDragon then
        if level == -1 or level >= 50 then
            return { { name = "Unverw. Leder", pct = 65, tier = 5 }, { name = "Drachenschuppen", pct = 35, tier = 5 } }
        elseif level >= 31 then
            return { { name = "Dickes Leder", pct = 65, tier = 4 }, { name = "Drachenschuppen", pct = 35, tier = 4 } }
        else
            return { { name = "Leichtes/Mittl. Leder", pct = 65, tier = 2 }, { name = "Welpenschuppen", pct = 35, tier = 3 } }
        end
    end

    -- Spezielle Bonus-Mobs (Schildkröten, Skorpide, Kriegsbären)
    if (nLow:find("shardtooth", 1, true) or nLow:find("splitterzahn", 1, true)) and (level >= 53 or level == -1) then
        return { { name = "Unverw. Leder", pct = 70, tier = 5 }, { name = "Kriegsbärenleder", pct = 30, tier = 5 } }
    elseif (fLow:find("schildkrot", 1, true) or fLow:find("turtle", 1, true) or nLow:find("schildkrot", 1, true) or nLow:find("turtle", 1, true)) and (level >= 28 or level == -1) then
        local base = (level >= 40) and { name = "Dickes Leder", pct = 65, tier = 4 } or { name = "Schweres Leder", pct = 65, tier = 3 }
        return { base, { name = "Schildkrötenschuppe", pct = 35, tier = 3 } }
    elseif (fLow:find("skorpid", 1, true) or fLow:find("scorpid", 1, true) or nLow:find("skorpid", 1, true) or nLow:find("scorpid", 1, true)) and (level >= 40 or level == -1) then
        local scale = (level >= 50 or level == -1) and { name = "Schw. Skorpidenschuppe", pct = 35, tier = 5 } or { name = "Skorpidenschuppe", pct = 35, tier = 4 }
        local base  = (level >= 50 or level == -1) and { name = "Unverw. Leder", pct = 65, tier = 5 } or { name = "Dickes Leder", pct = 65, tier = 4 }
        return { base, scale }
    end

    -- Standard-Leder nach Level (alle Wildtiere 1–60+)
    if level == -1 or level >= 53 then
        return { { name = "Unverw. Leder", pct = 85, tier = 5 }, { name = "Unverw. Balg", pct = 15, tier = 5 } }
    elseif level >= 46 then
        return { { name = "Dickes Leder", pct = 65, tier = 4 }, { name = "Unverw. Leder", pct = 35, tier = 5 } }
    elseif level >= 36 then
        return { { name = "Schweres Leder", pct = 65, tier = 3 }, { name = "Dickes Leder", pct = 35, tier = 4 } }
    elseif level >= 26 then
        return { { name = "Mittleres Leder", pct = 65, tier = 2 }, { name = "Schweres Leder", pct = 35, tier = 3 } }
    elseif level >= 16 then
        return { { name = "Leichtes Leder", pct = 65, tier = 1 }, { name = "Mittleres Leder", pct = 35, tier = 2 } }
    else
        return { { name = "Leichtes Leder", pct = 70, tier = 1 }, { name = "Lederflicken", pct = 30, tier = 1 } }
    end
end

local NPC_SUBTITLE_SKIP = {
    "begleiter von", "diener von", "wachter von", "schutzling von",
    "pet of", "companion of", "minion of", "guardian of", "ward of",
    "gastwirt", "innkeeper", "flugmeister", "windreitermeister", "greifenmeister",
    "hippogryphenmeister", "fledermausfuhrer", "stallmeister", "stable master",
    "auktionator", "auctioneer", "bankier", "banker",
}

local function hasSkippedTooltipSubtitle(tooltip)
    if not tooltip or type(tooltip.GetName) ~= "function" then return false end
    local tName = tooltip:GetName()
    if type(tName) ~= "string" or tName == "" then return false end
    local maxL = math.min(4, (tooltip.NumLines and tooltip:NumLines()) or 4)
    for i = 2, maxL do
        local fs = _G[tName .. "TextLeft" .. i]
        if fs and fs.GetText then
            local ok, txt = pcall(fs.GetText, fs)
            if ok and not isSecret(txt) and type(txt) == "string" and txt ~= "" then
                local low = ns.norm and ns.norm(txt) or txt:lower()
                if low == "pvp" then return true end
                for k = 1, #NPC_SUBTITLE_SKIP do
                    if low:find(NPC_SUBTITLE_SKIP[k], 1, true) then
                        return true
                    end
                end
            end
        end
    end
    return false
end

local function isValidEnemyMob(unit, tooltip)
    if not UnitExists or not UnitExists(unit) then return false end
    if UnitIsPlayer and UnitIsPlayer(unit) then return false end
    if UnitPlayerControlled and UnitPlayerControlled(unit) then return false end
    if UnitIsOtherPlayersPet and UnitIsOtherPlayersPet(unit) then return false end
    if UnitIsFriend and UnitIsFriend("player", unit) then return false end
    if UnitIsCivilian and UnitIsCivilian(unit) then return false end
    if UnitIsPVP and UnitIsPVP(unit) then return false end
    if UnitFactionGroup then
        local okF, fg = pcall(UnitFactionGroup, unit)
        if okF and not isSecret(fg) and (fg == "Alliance" or fg == "Horde") then
            return false
        end
    end
    local canAttack = UnitCanAttack and UnitCanAttack("player", unit)
    local isDead = UnitIsDead and UnitIsDead(unit)
    if not canAttack and not isDead then return false end
    if hasSkippedTooltipSubtitle(tooltip) then return false end
    return true
end

local function getUnitKey(unit)
    if UnitGUID then
        local ok, g = pcall(UnitGUID, unit)
        if ok and not isSecret(g) and type(g) == "string" and g ~= "" then
            return g
        end
    end
    return unit
end

local function addSkinningLine(tooltip)
    if not isSkinningTooltipEnabled() then return end
    if not tooltip or not tooltip.AddDoubleLine then return end

    local unit = "mouseover"
    if tooltip.GetUnit then
        local okU, _, u = pcall(tooltip.GetUnit, tooltip)
        if okU and not isSecret(u) and type(u) == "string" and u ~= "" then
            unit = u
        end
    end
    if not isValidEnemyMob(unit, tooltip) then return end

    local uKey = getUnitKey(unit)
    if tooltip._dinoSkinKey == uKey then return end

    local cType = UnitCreatureType and UnitCreatureType(unit)
    if isSecret(cType) or type(cType) ~= "string" then cType = "" end

    local mobName = UnitName and UnitName(unit)
    if isSecret(mobName) or type(mobName) ~= "string" then mobName = "" end

    local cFamily = UnitCreatureFamily and UnitCreatureFamily(unit)
    if isSecret(cFamily) or type(cFamily) ~= "string" then cFamily = "" end

    local level = UnitLevel and UnitLevel(unit)
    if isSecret(level) or type(level) ~= "number" then return end

    local confirmed = tooltipHasSkinnableTag(tooltip)
    local entries = getSkinningPreview(level, cType, mobName, cFamily, confirmed)
    if not entries then return end

    tooltip._dinoSkinKey = uKey
    addPreviewLines(tooltip, "|cffd4a373Kürschnern|r", entries)
end

-- ------------------------------------------------------------------ Stoff-Vorschau (Humanoide)
local function isClothTooltipEnabled()
    if ns.Hub and ns.Hub.IsModuleEnabled and not ns.Hub.IsModuleEnabled("drops") then
        return false
    end
    local cdb = DinoDropTrackerCharDB
    if cdb and cdb.settings and cdb.settings.showClothTooltip == false then
        return false
    end
    return true
end

local function getClothPreview(level, cType)
    if cType ~= "Humanoid" then return nil end

    if level == -1 or level >= 55 then
        return { { name = "Runenstoff", pct = 100, tier = 5 } }
    elseif level >= 50 then
        return { { name = "Magiestoff", pct = 65, tier = 4 }, { name = "Runenstoff", pct = 35, tier = 5 } }
    elseif level >= 44 then
        return { { name = "Magiestoff", pct = 100, tier = 4 } }
    elseif level >= 39 then
        return { { name = "Seidenstoff", pct = 65, tier = 3 }, { name = "Magiestoff", pct = 35, tier = 4 } }
    elseif level >= 31 then
        return { { name = "Seidenstoff", pct = 100, tier = 3 } }
    elseif level >= 26 then
        return { { name = "Wollstoff", pct = 65, tier = 2 }, { name = "Seidenstoff", pct = 35, tier = 3 } }
    elseif level >= 19 then
        return { { name = "Wollstoff", pct = 100, tier = 2 } }
    elseif level >= 13 then
        return { { name = "Leinenstoff", pct = 65, tier = 1 }, { name = "Wollstoff", pct = 35, tier = 2 } }
    else
        return { { name = "Leinenstoff", pct = 100, tier = 1 } }
    end
end

local function addClothLine(tooltip)
    if not isClothTooltipEnabled() then return end
    if not tooltip or not tooltip.AddDoubleLine then return end

    local unit = "mouseover"
    if tooltip.GetUnit then
        local okU, _, u = pcall(tooltip.GetUnit, tooltip)
        if okU and not isSecret(u) and type(u) == "string" and u ~= "" then
            unit = u
        end
    end
    if not isValidEnemyMob(unit, tooltip) then return end

    local uKey = getUnitKey(unit)
    if tooltip._dinoClothKey == uKey then return end

    local cType = UnitCreatureType and UnitCreatureType(unit)
    if isSecret(cType) or type(cType) ~= "string" then return end

    local level = UnitLevel and UnitLevel(unit)
    if isSecret(level) or type(level) ~= "number" then return end

    local entries = getClothPreview(level, cType)
    if not entries then return end

    tooltip._dinoClothKey = uKey
    addPreviewLines(tooltip, "|cff66ccffStoff-Drop|r", entries)
end

local function hookClear(tooltip)
    if not tooltip or tooltip._dinoMatTierClearHooked or not tooltip.HookScript then return end
    tooltip._dinoMatTierClearHooked = true
    pcall(tooltip.HookScript, tooltip, "OnTooltipCleared", function(self)
        self._dinoMatTierItemId = nil
        self._dinoDeItemId = nil
        self._dinoSkinKey = nil
        self._dinoClothKey = nil
    end)
end

local hooked = false
local function installTooltipHooks()
    if hooked then return end
    hooked = true

    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
        if Enum.TooltipDataType.Item then
            TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
                if tooltip == GameTooltip or tooltip == ItemRefTooltip then
                    hookClear(tooltip)
                    addMaterialTierLine(tooltip, data)
                    addDisenchantLine(tooltip, data)
                end
            end)
        end
        if Enum.TooltipDataType.Unit then
            TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tooltip)
                if tooltip == GameTooltip then
                    hookClear(tooltip)
                    addSkinningLine(tooltip)
                    addClothLine(tooltip)
                end
            end)
        end
    else
        for _, tt in ipairs({ GameTooltip, ItemRefTooltip }) do
            if tt and tt.HookScript then
                hookClear(tt)
                pcall(tt.HookScript, tt, "OnTooltipSetItem", function(self)
                    addMaterialTierLine(self, nil)
                    addDisenchantLine(self, nil)
                end)
            end
        end
        if GameTooltip and GameTooltip.HookScript then
            hookClear(GameTooltip)
            pcall(GameTooltip.HookScript, GameTooltip, "OnTooltipSetUnit", function(self)
                addSkinningLine(self)
                addClothLine(self)
            end)
        end
    end
end

installTooltipHooks()
