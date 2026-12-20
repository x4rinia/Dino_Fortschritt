-- Dino_DropTracker · Minimap-Button, AddonCompartment & Slash-Befehle (/ddt, /dinodrops)
local _, _m = ...
local ns = _m.Drops

local minimapBtn

local function updateMinimapPosition()
    if not minimapBtn or not DinoDropTrackerDB then return end
    local angle = math.rad(DinoDropTrackerDB.minimap and DinoDropTrackerDB.minimap.angle or 285)
    local radius = 80
    if Minimap and Minimap.GetWidth then
        radius = (Minimap:GetWidth() / 2) + 10
    end
    minimapBtn:ClearAllPoints()
    minimapBtn:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

local function showMinimapTooltip(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine("|cff33ff66Dino's Drop-Tracker|r", 1, 1, 1)

    if ns.scannerReady then
        local tracked = (DinoDropTrackerCharDB and DinoDropTrackerCharDB.tracked) or {}
        local list = {}
        for _, entry in pairs(tracked) do list[#list + 1] = entry end
        table.sort(list, function(a, b) return (a.name or "") < (b.name or "") end)

        if #list > 0 then
            GameTooltip:AddLine("Getrackte Items:", 0.35, 1, 0.55)
            for i = 1, math.min(#list, 8) do
                local e = list[i]
                local bag = ns.GetBagCount(e.itemId)
                local tgt = e.target or 10
                local r, g, b = 1, 0.85, 0.25
                if bag >= tgt then r, g, b = 0.25, 1, 0.45 end
                GameTooltip:AddDoubleLine("  " .. (ns.GetItemNameSafe(e.itemId) or e.name or ("Item #" .. e.itemId)),
                    bag .. " / " .. tgt, 0.9, 0.9, 0.9, r, g, b)
            end
        else
            GameTooltip:AddLine(string.format("%d Items indexiert · Keine aktiven Tracks", #ns.itemList), 0.78, 0.78, 0.78)
        end
    else
        GameTooltip:AddLine("QuestieDB wird indexiert...", 0.7, 0.7, 0.7)
    end

    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Linksklick: Drop-Suche öffnen", 0.35, 1, 0.55)
    GameTooltip:AddLine("Rechtsklick: Tracking-Liste öffnen", 1, 0.82, 0.35)
    GameTooltip:AddLine("Shift-Klick: Aktuelles Ziel prüfen", 0.35, 0.85, 1)
    GameTooltip:AddLine("Ziehen: Button um Minimap verschieben", 0.65, 0.65, 0.65)
    GameTooltip:Show()
end

function ns.UpdateMinimapTooltip()
    if minimapBtn and GameTooltip:IsOwned(minimapBtn) then
        showMinimapTooltip(minimapBtn)
    end
end

function ns.SetupMinimapButton()
    if ns.HubManaged then return end
    if minimapBtn or not Minimap then return end

    local b = CreateFrame("Button", "DinoDropTrackerMinimapButton", Minimap)
    b:SetSize(31, 31)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(8)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")

    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetSize(25, 25)
    bg:SetPoint("CENTER")
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")

    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetSize(20, 20)
    icon:SetPoint("CENTER")
    icon:SetTexture(ns.DINO_ICON)
    icon:SetVertexColor(0.55, 1.0, 0.68) -- Smaragdgrüner Schimmer (unterscheidbar von Quest- & Rezept-Dino)

    local badge = b:CreateTexture(nil, "OVERLAY")
    badge:SetSize(12, 12)
    badge:SetPoint("BOTTOMRIGHT", -2, 2)
    badge:SetTexture("Interface\\Icons\\INV_Misc_Spyglass_03")
    badge:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    local border = b:CreateTexture(nil, "OVERLAY")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT", 0, 0)
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetSize(24, 24)
    hl:SetPoint("CENTER")
    hl:SetTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    hl:SetBlendMode("ADD")

    b:SetScript("OnDragStart", function(self)
        self.dragging = true
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local px, py = GetCursorPosition()
            local scale  = Minimap:GetEffectiveScale()
            px, py = px / scale, py / scale
            local deg = math.deg(math.atan2(py - my, px - mx))
            DinoDropTrackerDB.minimap.angle = deg
            updateMinimapPosition()
        end)
    end)

    b:SetScript("OnDragStop", function(self)
        self.dragging = false
        self:SetScript("OnUpdate", nil)
    end)

    b:SetScript("OnClick", function(self, btn)
        if self.dragging then return end
        if IsShiftKeyDown() then
            ns.InspectTargetMob()
        elseif btn == "RightButton" then
            ns.ShowUI("track")
        else
            ns.ToggleUI()
        end
    end)

    b:SetScript("OnEnter", showMinimapTooltip)
    b:SetScript("OnLeave", GameTooltip_Hide)

    minimapBtn = b
    if DinoDropTrackerDB and DinoDropTrackerDB.minimap and DinoDropTrackerDB.minimap.hide then
        b:Hide()
    else
        b:Show()
        updateMinimapPosition()
    end
end

-- ------------------------------------------------------------------ Button direkt oben links in der Titelleiste der Weltkarte (neben dem Portrait, links von Cursor:)
local mapBtn

local function anchorWorldMapButton(btn)
    local host = WorldMapFrame
    if not host or not btn then return end
    local anchorParent = host.TitleContainer or host.BorderFrame or host
    local topLevel = (host.GetFrameLevel and host:GetFrameLevel()) or 10
    for _, f in ipairs({
        host,
        host.BorderFrame,
        host.TitleContainer,
        host.NineSlice,
        host.ScrollContainer,
        host.NavBar,
    }) do
        if f and type(f.GetFrameLevel) == "function" then
            local ok, lvl = pcall(f.GetFrameLevel, f)
            if ok and type(lvl) == "number" and lvl > topLevel then
                topLevel = lvl
            end
        end
    end
    btn:SetParent(anchorParent)
    btn:SetFrameStrata("FULLSCREEN_DIALOG")
    btn:SetFrameLevel(topLevel + 100)
    btn:ClearAllPoints()
    btn:SetPoint("TOPLEFT", host, "TOPLEFT", 66, -2)
    btn:Show()
end

function ns.SetupWorldMapButton()
    if ns.Hub and ns.Hub.IsModuleEnabled and not ns.Hub.IsModuleEnabled("drops") then return end
    if not WorldMapFrame then return end
    if ns.EnsureDropMapHook then ns.EnsureDropMapHook() end
    if mapBtn then
        anchorWorldMapButton(mapBtn)
        return
    end

    local b = CreateFrame("Button", "DinoDropTrackerMapButton", WorldMapFrame, "UIPanelButtonTemplate")
    b:SetSize(102, 20)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetText(ns.GREEN .. "Drop-Tracker|r")
    local fs = b:GetFontString()
    if fs then fs:SetFont(STANDARD_TEXT_FONT, 10, "") end

    local ic = b:CreateTexture(nil, "OVERLAY")
    ic:SetSize(13, 13)
    ic:SetPoint("LEFT", 4, 0)
    ic:SetTexture("Interface\\Icons\\INV_Misc_Spyglass_03")
    ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    if fs then
        fs:ClearAllPoints()
        fs:SetPoint("LEFT", ic, "RIGHT", 3, 0)
        fs:SetPoint("RIGHT", b, "RIGHT", -4, 0)
        fs:SetJustifyH("CENTER")
    end

    b:SetScript("OnClick", function(_, btn)
        if btn == "RightButton" then
            if ns.AutoScanOpenMap then ns.AutoScanOpenMap(true) end
        else
            ns.ToggleUI()
        end
    end)

    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(ns.GREEN .. "Dino's Drop-Tracker|r (" .. ns.GetTrackedCount() .. "/" .. (ns.MAX_TRACKED or 2) .. " getrackt)", 1, 1, 1)
        GameTooltip:AddLine("Linksklick: Drop-Tracker öffnen/schließen", 0.35, 1, 0.55)
        GameTooltip:AddLine("Rechtsklick: Dieses Gebiet sofort scannen", 1, 0.82, 0.35)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", GameTooltip_Hide)

    WorldMapFrame:HookScript("OnShow", function()
        anchorWorldMapButton(b)
        ns.After(0.05, function() anchorWorldMapButton(b) end)
    end)
    if hooksecurefunc and WorldMapFrame.SynchronizeDisplayState then
        pcall(hooksecurefunc, WorldMapFrame, "SynchronizeDisplayState", function()
            anchorWorldMapButton(b)
        end)
    end

    mapBtn = b
    anchorWorldMapButton(b)
end

-- ------------------------------------------------------------------ AddonCompartment
local function _unused_DropTracker_OnCompartmentClick(_, btn)
    if btn == "RightButton" then
        ns.ShowUI("track")
    else
        ns.ToggleUI()
    end
end

local function _unused_DropTracker_OnCompartmentEnter(_, button)
    showMinimapTooltip(button)
end

-- ------------------------------------------------------------------ Slash-Befehle
SLASH_DINODROPTRACKER1 = "/ddt"
SLASH_DINODROPTRACKER2 = "/dinodrops"
SlashCmdList["DINODROPTRACKER"] = function(msg)
    msg = (msg or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local low = msg:lower()

    if low == "" then
        ns.ToggleUI()
    elseif low == "target" or low == "ziel" then
        ns.InspectTargetMob()
    elseif low == "track" or low == "tracking" then
        ns.ShowUI("track")
    elseif low == "mini" then
        DinoDropTrackerDB.showMiniTracker = not DinoDropTrackerDB.showMiniTracker
        ns.UpdateMiniTracker()
        ns.Print("Mini-Liste: " .. (DinoDropTrackerDB.showMiniTracker and (ns.GREEN .. "an|r") or (ns.GREY .. "aus|r")))
    elseif low == "clear" or low == "pins" then
        ns.ClearMapPins()
        ns.Print("Karten-Pins entfernt.")
    else
        ns.ShowUI("items", msg)
    end
end
