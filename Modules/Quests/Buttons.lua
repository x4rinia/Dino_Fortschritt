-- Dino_Questfortschritt · Minimap-Button (Türkis-Dino), Questlog-Button & Slash-Befehle
local _, _m = ...
local ns = _m.Quests

local miniBtn, questLogBtn, mapPctBadge

local function minimapShape()
    if GetMinimapShape then
        local ok, s = pcall(GetMinimapShape)
        if ok and s then return s end
    end
    return "ROUND"
end

local function placeMinimapButton()
    if not miniBtn or not Minimap then return end
    local deg = (DinoQuestfortschrittDB and DinoQuestfortschrittDB.minimap and DinoQuestfortschrittDB.minimap.angle) or 222
    local angle = math.rad(deg)
    local x, y = math.cos(angle), math.sin(angle)
    local w = (Minimap:GetWidth() or 140) / 2 + 8
    local h = (Minimap:GetHeight() or 140) / 2 + 8
    if minimapShape() == "SQUARE" then
        local m = math.max(math.abs(x), math.abs(y))
        x, y = (x / m) * (w - 2), (y / m) * (h - 2)
    else
        x, y = x * w, y * h
    end
    miniBtn:ClearAllPoints()
    miniBtn:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

local function showMinimapTooltip(owner)
    GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
    GameTooltip:SetText("Dino's Questfortschritt", 0, 0.85, 1)
    GameTooltip:AddLine("WoW Forever · by X4rinia und Dino", 1, 0.82, 0)

    if not ns.scannerReady then
        GameTooltip:AddLine(string.format("Questie-Datenbank lädt (%d/%d)...", ns.scanProgress or 0, ns.scanTotal or 0), 0.8, 0.8, 0.8)
    else
        local vf = ns.GetViewFaction()
        local isH = (vf == "Horde")
        local s = ns.GetFactionSummary(vf)
        GameTooltip:AddLine(" ")
        GameTooltip:AddDoubleLine(
            (isH and (ns.ICON_HORDE .. " " .. ns.HORDE_HEX .. "Horde:|r") or (ns.ICON_ALLIANCE .. " " .. ns.ALLIANCE_HEX .. "Allianz:|r")),
            string.format("%d / %d (%s)", s.done, s.total, ns.FormatPercent(s.done, s.total)),
            1, 1, 1, 1, 1, 1
        )
        GameTooltip:AddDoubleLine(
            "Gebiete auf 100%:",
            string.format("%d / %d", s.zonesComplete, s.zonesTotal),
            0.8, 0.8, 0.8, 0.4, 1, 0.5
        )

        local cz = ns.GetPlayerZoneId()
        local zRec = cz and ns.zones[cz]
        local zs = cz and s.byZone[cz]
        if zRec and zs and zs.total > 0 then
            local col = (zs.done >= zs.total) and ns.GREEN or "|cffffd100"
            GameTooltip:AddDoubleLine(
                zRec.name .. ":",
                string.format("%s%d / %d (%s)|r", col, zs.done, zs.total, ns.FormatPercent(zs.done, zs.total)),
                0.8, 0.8, 0.8, 1, 1, 1
            )
        end
    end

    GameTooltip:AddLine(" ")
    GameTooltip:AddDoubleLine("Linksklick", "Erfolgsfenster öffnen / schließen", 1, 0.82, 0, 1, 1, 1)
    GameTooltip:AddDoubleLine("Rechtsklick", "Aktuelles Gebiet prüfen", 1, 0.82, 0, 1, 1, 1)
    GameTooltip:AddDoubleLine("Strg + Klick", "Dungeon-Quests öffnen", 1, 0.82, 0, 1, 1, 1)
    GameTooltip:AddDoubleLine("Shift + Klick", "Quest-ID prüfen öffnen", 1, 0.82, 0, 1, 1, 1)
    GameTooltip:Show()
end

function ns.UpdateMinimapTooltip()
    if miniBtn and GameTooltip:IsOwned(miniBtn) then
        showMinimapTooltip(miniBtn)
    end
end

function ns.UpdateMinimapButton()
    if not miniBtn then return end
    if DinoQuestfortschrittDB and DinoQuestfortschrittDB.minimap and DinoQuestfortschrittDB.minimap.hide then
        miniBtn:Hide()
    else
        miniBtn:Show()
    end
end

function ns.SetupMinimapButton()
    if ns.HubManaged then return end
    if miniBtn or not Minimap then return end
    local b = CreateFrame("Button", "DinoQuestfortschrittMinimapButton", Minimap)
    miniBtn = b
    b:SetSize(32, 32)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(8)
    b:EnableMouse(true)
    b:SetMovable(true)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton", "RightButton")

    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    bg:SetSize(22, 22)
    bg:SetPoint("CENTER")

    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(ns.DINO_ICON)
    icon:SetSize(20, 20)
    icon:SetPoint("CENTER")
    icon:SetTexCoord(0.06, 0.94, 0.06, 0.94)
    b.icon = icon

    pcall(function()
        local m = b:CreateMaskTexture()
        m:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        m:SetAllPoints(icon)
        icon:AddMaskTexture(m)
    end)

    local border = b:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(54, 54)
    border:SetPoint("TOPLEFT")
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    b:SetScript("OnMouseDown", function(self) self.icon:SetPoint("CENTER", 1, -1) end)
    b:SetScript("OnMouseUp", function(self) self.icon:SetPoint("CENTER", 0, 0) end)
    b:SetScript("OnClick", function(self, button)
        if self.dragging then return end
        if IsControlKeyDown() then
            ns.ShowUI("dungeons")
        elseif IsShiftKeyDown() then
            ns.ShowUI("check")
            ns.ShowUI("drops")
        elseif button == "RightButton" then
            if ns.OpenCurrentZone then ns.OpenCurrentZone() else ns.ShowUI("zone") end
        else
            ns.ToggleUI()
        end
    end)
    b:SetScript("OnDragStart", function(self)
        self.dragging = true
        GameTooltip:Hide()
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local px, py = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            px, py = px / scale, py / scale
            DinoQuestfortschrittDB.minimap.angle = math.deg(math.atan2(py - my, px - mx)) % 360
            placeMinimapButton()
        end)
    end)
    b:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
        ns.After(0.05, function() self.dragging = false end)
    end)
    b:SetScript("OnEnter", function(self)
        if not self.dragging then showMinimapTooltip(self) end
    end)
    b:SetScript("OnLeave", GameTooltip_Hide)

    placeMinimapButton()
    ns.UpdateMinimapButton()
end

local function _unused_Questfortschritt_OnCompartmentClick(_, button)
    if button == "RightButton" then
        if ns.OpenCurrentZone then ns.OpenCurrentZone() else ns.ShowUI("zone") end
    else
        ns.ToggleUI()
    end
end

local function _unused_Questfortschritt_OnCompartmentEnter(_, owner)
    showMinimapTooltip(owner or UIParent)
end

function DinoQuestfortschritt_OnCompartmentLeave()
    GameTooltip:Hide()
end

local function anchorAndRaiseMapButton()
    if not questLogBtn then return end
    local host = WorldMapFrame or QuestLogFrame
    if not host then return end

    local bf  = WorldMapFrame and WorldMapFrame.BorderFrame
    local mbf = WorldMapFrame and WorldMapFrame.MiniBorderFrame
    local activeBorder = (mbf and mbf:IsShown() and mbf) or (bf and bf:IsShown() and bf) or bf or host

    local maxMin = (activeBorder and activeBorder.MaximizeMinimizeFrame)
        or (WorldMapFrame and WorldMapFrame.MaximizeMinimizeFrame)
        or (bf and bf.MaximizeMinimizeFrame)
    local closeBtn = (activeBorder and activeBorder.CloseButton)
        or (WorldMapFrame and WorldMapFrame.CloseButton)
        or WorldMapFrameCloseButton

    -- Höchstes FrameLevel aller Titelleisten-/NineSlice-Ebenen ermitteln, damit der Button garantiert VOR der dunklen Leiste liegt!
    local topLevel = 580
    local strata = "HIGH"
    for _, f in ipairs({
        host, activeBorder, bf, mbf,
        bf and bf.NineSlice, bf and bf.TitleContainer,
        mbf and mbf.NineSlice, mbf and mbf.TitleContainer,
        maxMin, closeBtn,
    }) do
        if f and type(f.GetFrameLevel) == "function" then
            local ok, lvl = pcall(f.GetFrameLevel, f)
            if ok and type(lvl) == "number" and lvl > topLevel then
                topLevel = lvl
            end
        end
    end
    if closeBtn and type(closeBtn.GetFrameStrata) == "function" then
        local ok, st = pcall(closeBtn.GetFrameStrata, closeBtn)
        if ok and st then strata = st end
    elseif maxMin and type(maxMin.GetFrameStrata) == "function" then
        local ok, st = pcall(maxMin.GetFrameStrata, maxMin)
        if ok and st then strata = st end
    end

    questLogBtn:SetParent(activeBorder)
    questLogBtn:SetFrameStrata("FULLSCREEN_DIALOG")
    questLogBtn:SetFrameLevel(math.min(9900, topLevel + 100))
    questLogBtn:ClearAllPoints()
    if maxMin then
        questLogBtn:SetPoint("RIGHT", maxMin, "LEFT", -6, 0)
    elseif closeBtn then
        questLogBtn:SetPoint("RIGHT", closeBtn, "LEFT", -28, 0)
    else
        questLogBtn:SetPoint("TOPRIGHT", activeBorder, "TOPRIGHT", -52, -3)
    end
    questLogBtn:Show()

    if mapPctBadge then
        mapPctBadge:SetParent(activeBorder)
        mapPctBadge:SetFrameStrata("FULLSCREEN_DIALOG")
        mapPctBadge:SetFrameLevel(math.min(9900, topLevel + 100))
        mapPctBadge:ClearAllPoints()
        mapPctBadge:SetPoint("RIGHT", questLogBtn, "LEFT", -5, 0)
    end
end

-- Farb-Schema für die Gebiets-Prozentanzeige direkt auf der Weltkarte (Grün bei 100%, abgestuft für x%)
local function getProgressColors(done, total)
    if not total or total <= 0 then
        return "|cffaaaaaa", 0.45, 0.45, 0.45, 0.06, 0.07, 0.09
    end
    if done >= total then
        return "|cff33ff66", 0.22, 0.92, 0.38, 0.05, 0.18, 0.07
    end
    local pct = (done * 100) / total
    if pct >= 75 then
        return "|cffb8ff4d", 0.65, 0.88, 0.25, 0.10, 0.14, 0.04
    elseif pct >= 40 then
        return "|cffffd100", 0.90, 0.72, 0.20, 0.14, 0.11, 0.03
    elseif pct > 0 then
        return "|cffff944d", 0.90, 0.50, 0.22, 0.15, 0.08, 0.03
    else
        return "|cffff6666", 0.82, 0.30, 0.30, 0.14, 0.05, 0.05
    end
end

function ns.UpdateMapProgressBadge()
    if ns.Hub and ns.Hub.IsModuleEnabled and not ns.Hub.IsModuleEnabled("quests") then
        if mapPctBadge then mapPctBadge:Hide() end
        return
    end
    if not mapPctBadge then return end
    local show = not (DinoQuestfortschrittDB and DinoQuestfortschrittDB.settings and DinoQuestfortschrittDB.settings.showMapButton == false)
    if not show or not WorldMapFrame or not WorldMapFrame:IsShown() then
        mapPctBadge:Hide()
        return
    end
    if not ns.scannerReady then
        mapPctBadge:Hide()
        return
    end

    local vf = ns.GetViewFaction()
    local summary = ns.GetFactionSummary(vf)
    if not summary then
        mapPctBadge:Hide()
        return
    end

    local mapId = (type(WorldMapFrame.GetMapID) == "function") and WorldMapFrame:GetMapID() or nil
    local zId = mapId and ns.GetZoneIdForUiMap and ns.GetZoneIdForUiMap(mapId) or nil
    local zs  = zId and summary.byZone and summary.byZone[zId] or nil

    local done, total, labelText, tipTitle
    if zs and zs.total > 0 then
        done, total = zs.done, zs.total
        local zRec = ns.zones and ns.zones[zId]
        tipTitle = (zRec and zRec.name) or "Aktuelle Karte"
        mapPctBadge.viewedZoneId = zId
        local hex, br, bg, bb, fr, fg, fb = getProgressColors(done, total)
        if done >= total then
            labelText = string.format("%s %s100%%|r |cffaaaaaa(%d/%d)|r", ns.CHECK_SMALL, hex, done, total)
        else
            labelText = string.format("%s%s|r |cffaaaaaa(%d/%d)|r", hex, ns.FormatPercent(done, total), done, total)
        end
        if mapPctBadge.SetBackdropColor then
            mapPctBadge:SetBackdropColor(fr, fg, fb, 0.92)
            mapPctBadge:SetBackdropBorderColor(br, bg, bb, 0.95)
        end
    else
        -- Auf Kontinent-/Weltkarte: Gesamtfortschritt der Fraktion anzeigen
        done, total = summary.done, summary.total
        tipTitle = "Gesamt (" .. (vf == "Horde" and "Horde" or "Allianz") .. ")"
        mapPctBadge.viewedZoneId = nil
        local hex, br, bg, bb, fr, fg, fb = getProgressColors(done, total)
        labelText = string.format("Gesamt: %s%s|r", hex, ns.FormatPercent(done, total))
        if mapPctBadge.SetBackdropColor then
            mapPctBadge:SetBackdropColor(fr, fg, fb, 0.92)
            mapPctBadge:SetBackdropBorderColor(br, bg, bb, 0.95)
        end
    end

    mapPctBadge.tipTitle = tipTitle
    mapPctBadge.tipDone  = done
    mapPctBadge.tipTotal = total
    mapPctBadge.text:SetText(labelText)
    local w = math.max(76, math.min(155, (mapPctBadge.text:GetStringWidth() or 70) + 18))
    mapPctBadge:SetWidth(w)
    mapPctBadge:Show()
end

function ns.UpdateMapButtons()
    if ns.Hub and ns.Hub.IsModuleEnabled and not ns.Hub.IsModuleEnabled("quests") then
        if questLogBtn then questLogBtn:Hide() end
        if mapPctBadge then mapPctBadge:Hide() end
        return
    end
    if not questLogBtn then return end
    local show = not (DinoQuestfortschrittDB and DinoQuestfortschrittDB.settings and DinoQuestfortschrittDB.settings.showMapButton == false)
    questLogBtn:SetShown(show)
    if show then
        anchorAndRaiseMapButton()
        ns.UpdateMapProgressBadge()
    elseif mapPctBadge then
        mapPctBadge:Hide()
    end
end

function ns.SetupMapButtons()
    if ns.Hub and ns.Hub.IsModuleEnabled and not ns.Hub.IsModuleEnabled("quests") then return end
    if questLogBtn then
        anchorAndRaiseMapButton()
        return
    end
    local host = WorldMapFrame or QuestLogFrame
    if not host then return end

    local b = CreateFrame("Button", "DinoQuestfortschrittQuestLogBtn", host, "UIPanelButtonTemplate")
    questLogBtn = b
    b:SetSize(112, 18)

    local ico = b:CreateTexture(nil, "ARTWORK")
    ico:SetSize(13, 13)
    ico:SetPoint("LEFT", 5, 0)
    ico:SetTexture(ns.DINO_ICON)
    ico:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b:SetText("   Fortschritt")

    -- 1 Klick öffnet direkt die Gebietsansicht und markiert + scrollt auf das aktuelle Gebiet des Spielers!
    b:SetScript("OnClick", function()
        if ns.OpenCurrentZone then
            ns.OpenCurrentZone()
        else
            ns.ToggleUI("zone")
        end
    end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
        GameTooltip:SetText("Dino's Questfortschritt", 0, 0.85, 1)
        local cz = ns.GetPlayerZoneId and ns.GetPlayerZoneId()
        local zRec = cz and ns.zones and ns.zones[cz]
        if zRec and ns.scannerReady then
            local s = ns.GetFactionSummary(ns.GetViewFaction())
            local zs = s and s.byZone and s.byZone[cz]
            if zs and zs.total > 0 then
                GameTooltip:AddLine(string.format("%s: %d / %d Quests (%s)", zRec.name, zs.done, zs.total, ns.FormatPercent(zs.done, zs.total)), 1, 0.82, 0)
            end
        end
        GameTooltip:AddLine("Klicken, um direkt dein aktuelles Gebiet zu öffnen.", 1, 1, 1)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", GameTooltip_Hide)

    -- Farbige Gebiets-Prozentanzeige direkt links neben dem Fortschritt-Button (reine Info-Anzeige, kein Button)
    local bdTpl = BackdropTemplateMixin and "BackdropTemplate" or nil
    local pctFrame = CreateFrame("Frame", "DinoQuestfortschrittMapPctBadge", host, bdTpl)
    mapPctBadge = pctFrame
    pctFrame:SetSize(96, 18)
    pctFrame:EnableMouse(true)
    if pctFrame.SetBackdrop then
        pctFrame:SetBackdrop({
            bgFile   = "Interface\\Tooltips\\UI-Tooltip-Background",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = true, tileSize = 12, edgeSize = 10,
            insets = { left = 2, right = 2, top = 2, bottom = 2 },
        })
        pctFrame:SetBackdropColor(0.06, 0.08, 0.10, 0.92)
        pctFrame:SetBackdropBorderColor(0.55, 0.55, 0.55, 0.95)
    end
    local pctTxt = pctFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    pctTxt:SetPoint("CENTER", 0, 0)
    pctFrame.text = pctTxt

    pctFrame:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
        GameTooltip:SetText(tostring(self.tipTitle or "Quest-Fortschritt"), 1, 0.82, 0)
        if self.tipTotal and self.tipTotal > 0 then
            local miss = math.max(0, self.tipTotal - (self.tipDone or 0))
            if miss == 0 then
                GameTooltip:AddLine(string.format("|cff33ff66100%% abgeschlossen! (%d / %d Quests)|r", self.tipDone or 0, self.tipTotal), 1, 1, 1)
            else
                GameTooltip:AddLine(string.format("%d / %d Quests erledigt (%s) · Noch %d offen",
                    self.tipDone or 0, self.tipTotal, ns.FormatPercent(self.tipDone or 0, self.tipTotal), miss), 1, 1, 1)
            end
        end
        GameTooltip:Show()
    end)
    pctFrame:SetScript("OnLeave", GameTooltip_Hide)

    if host.HookScript then
        host:HookScript("OnShow", function()
            anchorAndRaiseMapButton()
            ns.UpdateMapButtons()
        end)
    end
    if WorldMapFrame and hooksecurefunc then
        if type(WorldMapFrame.SynchronizeDisplayState) == "function" then
            pcall(hooksecurefunc, WorldMapFrame, "SynchronizeDisplayState", function()
                anchorAndRaiseMapButton()
                ns.UpdateMapProgressBadge()
            end)
        end
        if type(WorldMapFrame.OnMapChanged) == "function" then
            pcall(hooksecurefunc, WorldMapFrame, "OnMapChanged", function()
                ns.UpdateMapProgressBadge()
            end)
        end
    end

    anchorAndRaiseMapButton()
    ns.UpdateMapButtons()
end

-- ------------------------------------------------------------------ Slash-Befehle
SLASH_DINOQUESTFORTSCHRITT1 = "/dqf"
SLASH_DINOQUESTFORTSCHRITT2 = "/dinoquest"
SLASH_DINOQUESTFORTSCHRITT3 = "/questfortschritt"

SlashCmdList["DINOQUESTFORTSCHRITT"] = function(msg)
    local raw = tostring(msg or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local cmd = ns.norm(raw)
    if cmd == "dungeons" or cmd == "dungeon" or cmd == "ini" or cmd == "inis" then
        ns.ShowUI("dungeons")
    elseif cmd == "repeat" or cmd == "wiederholbar" or cmd == "wiederholbare" or cmd == "daily" or cmd == "dailies" or cmd == "ruf" then
        ns.ShowUI("repeat")
    elseif cmd == "books" or cmd == "buch" or cmd == "buecher" or cmd == "bucher" or cmd == "bibliothek" or cmd == "bucherei" or cmd == "buecherei" then
        ns.ShowUI("books")
    elseif cmd == "berufe" or cmd == "beruf" or cmd == "klasse" or cmd == "klassen" or cmd == "char" or cmd == "prof" then
        ns.ShowUI("charquests")
    elseif cmd == "drops" or cmd == "drop" then
        if DinoQuestfortschrittDB then DinoQuestfortschrittDB.settings.showQuestDrops = true end
        ns.ShowUI("drops")
    elseif cmd == "gebiete" or cmd == "zone" or cmd == "zones" then
        ns.ShowUI("zone")
    elseif cmd == "settings" or cmd == "config" or cmd == "optionen" then
        ns.ShowUI("settings")
    elseif cmd == "allianz" or cmd == "alliance" then
        ns.SetViewFaction("Alliance")
        ns.ShowUI()
    elseif cmd == "horde" then
        ns.SetViewFaction("Horde")
        ns.ShowUI()
    elseif cmd == "pvp" then
        if DinoQuestfortschrittDB then
            DinoQuestfortschrittDB.settings.hidePvP = not DinoQuestfortschrittDB.settings.hidePvP
            ns.InvalidateStats()
            ns.RefreshUI()
            ns.Print("PvP-Quests ausblenden: " .. (DinoQuestfortschrittDB.settings.hidePvP and "AKTIV" or "INAKTIV"))
        end
    elseif cmd == "koord" or cmd == "coords" or cmd == "way" or cmd == "pin" or cmd == "koordinaten" then
        ns.ShowUI("coords")
    elseif cmd:find("^way%s+") or cmd:find("^coords%s+") or cmd:find("^koord%s+") or cmd:find("^pin%s+") then
        local rest = raw:gsub("^%S+%s+", "")
        if ns.ShowCustomCoordsFromText then
            ns.ShowCustomCoordsFromText(rest)
        else
            ns.ShowUI("coords")
        end
    elseif cmd == "checkall" or cmd == "verify" or cmd == "pruefenalle" or cmd == "allepruefen" then
        ns.VerifyAllOpenQuestsDirect()
    elseif cmd:find("^check%s+") or cmd:find("^test%s+") or cmd:find("^id%s+") or cmd:find("^pruefen%s+") or cmd:find("^prufen%s+") or cmd:find("^%d+$") then
        local count = 0
        for idStr in raw:gmatch("%d+") do
            ns.CheckQuestCompletedDirect(tonumber(idStr))
            count = count + 1
        end
        if count == 0 then
            ns.Print("Verwendung: /dqf check <QuestID>  (z. B. /dqf check 1234 oder /dqf 1234)")
        end
    elseif cmd == "check" or cmd == "test" or cmd == "id" or cmd == "pruefen" or cmd == "prufen" then
        ns.ShowUI("check")
    elseif cmd == "sync" then
        local added = ns.SyncCompletedQuests()
        ns.InvalidateStats()
        ns.RefreshUI()
        ns.Print(string.format("Synchronisiert (%d neue Quests erkannt).", added))
    else
        ns.ToggleUI()
    end
end
