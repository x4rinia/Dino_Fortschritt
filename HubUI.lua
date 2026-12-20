-- Dino_Fortschritt · Hub-UI, Modul-Einstellungen & einziges gemeinsames Minimap-Symbol
local ADDON, _m = ...

local hubFrame
local minimapBtn

local BACKDROP_MAIN = {
    bgFile   = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 16,
    insets = { left = 4, right = 4, top = 4, bottom = 4 },
}

local BACKDROP_CARD = {
    bgFile   = "Interface\\Buttons\\WHITE8x8",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 8, edgeSize = 10,
    insets = { left = 2, right = 2, top = 2, bottom = 2 },
}

local function applyBackdrop(f, bg, border, def)
    if not f or not f.SetBackdrop then return end
    f:SetBackdrop(def or BACKDROP_CARD)
    f:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] or 1)
    if border then
        f:SetBackdropBorderColor(border[1], border[2], border[3], border[4] or 1)
    end
end

local function makeButton(parent, label, width, height, onClick)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width or 90, height or 22)
    b:SetText(label or "")
    local fs = b:GetFontString()
    if fs then fs:SetFont(STANDARD_TEXT_FONT, 11, "") end
    if onClick then b:SetScript("OnClick", onClick) end
    return b
end

-- ------------------------------------------------------------------ Live-Status der 3 Module
local function getQuestsSummary()
    local q = _m.Quests
    if not _m.IsModuleEnabled("quests") then return "|cff888888Deaktiviert|r" end
    if not q or not q.scannerReady then return "|cffaaaaaaWird geladen...|r" end
    if q.GetTotalSummary then
        local ok, s = pcall(q.GetTotalSummary)
        if ok and type(s) == "table" and s.total and s.total > 0 then
            local pct = (s.done * 100) / s.total
            return string.format("|cff33ff66%d / %d (%.1f%%)|r", s.done or 0, s.total, pct)
        end
    end
    return "|cff33ff66Aktiv|r"
end

local function getRezepteSummary()
    local r = _m.Rezepte
    if not _m.IsModuleEnabled("rezepte") then return "|cff888888Deaktiviert|r" end
    if not r or not r.scannerReady then return "|cffaaaaaaWird geladen...|r" end
    if r.GetRecipeSummary then
        local ok, s = pcall(r.GetRecipeSummary, true)
        if ok and type(s) == "table" then
            if (s.total or 0) > 0 then
                local pct = (s.done * 100) / s.total
                return string.format("|cffffd100%d / %d (%.1f%%)|r", s.done or 0, s.total, pct)
            end
            return "|cffffd100Bereit|r"
        end
    end
    return "|cffffd100Aktiv|r"
end

local function getDropsSummary()
    local d = _m.Drops
    if not _m.IsModuleEnabled("drops") then return "|cff888888Deaktiviert|r" end
    if not d or not d.scannerReady then return "|cffaaaaaaWird geladen...|r" end
    local cnt = d.GetTrackedCount and d.GetTrackedCount() or 0
    local max = d.MAX_TRACKED or 2
    local total = (type(d.itemList) == "table") and #d.itemList or 0
    return string.format("|cff33ff66%d/%d getrackt|r · %d Items", cnt, max, total)
end

-- ------------------------------------------------------------------ Sichtbarkeit bei Modul-Umschaltung
function _m.ApplyModuleVisibility()
    if _m.Quests and _m.Quests.UpdateMapButtons then
        pcall(_m.Quests.UpdateMapButtons)
    end
    if _m.Drops then
        local b = _G["DinoDropTrackerMapButton"]
        if b then
            if _m.IsModuleEnabled("drops") then b:Show() else b:Hide() end
        end
        if not _m.IsModuleEnabled("drops") and _m.Drops.ClearMapPins then
            pcall(_m.Drops.ClearMapPins)
        end
    end
    if _m.Rezepte then
        local rb = _G["DinoRezeptfortschrittTradeSkillButton"]
        if rb and not _m.IsModuleEnabled("rezepte") then rb:Hide() end
        local pb = _G["DinoRezeptfortschrittProfBookButton"]
        if pb and not _m.IsModuleEnabled("rezepte") then pb:Hide() end
    end
    if _m.UpdateHubUI then _m.UpdateHubUI() end
end

local function openModule(key)
    if not _m.IsModuleEnabled(key) then
        _m.Print("Dieses Modul ist in den Einstellungen deaktiviert. Aktiviere es dort zuerst.")
        return
    end
    if key == "quests" and _m.Quests and _m.Quests.ToggleUI then
        _m.Quests.ToggleUI()
    elseif key == "rezepte" and _m.Rezepte and _m.Rezepte.ToggleUI then
        _m.Rezepte.ToggleUI()
    elseif key == "drops" and _m.Drops and _m.Drops.ToggleUI then
        _m.Drops.ToggleUI()
    end
end

-- ------------------------------------------------------------------ Minimap-Button (NUR 1 gemeinsamer Button)
local function updateMinimapPosition()
    if not minimapBtn or not DinoFortschrittDB then return end
    local angle = math.rad(DinoFortschrittDB.minimap and DinoFortschrittDB.minimap.angle or 225)
    local radius = 80
    if Minimap and Minimap.GetWidth then
        radius = (Minimap:GetWidth() / 2) + 10
    end
    minimapBtn:ClearAllPoints()
    minimapBtn:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

local function showMinimapTooltip(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine("|cff00d8ffDino's Fortschritt|r |cff888888v" .. _m.VERSION .. "|r", 1, 1, 1)
    GameTooltip:AddLine(" ")

    if _m.IsModuleEnabled("quests") then
        GameTooltip:AddDoubleLine("Questfortschritt:", getQuestsSummary(), 0.85, 0.85, 0.85, 1, 1, 1)
    end
    if _m.IsModuleEnabled("rezepte") then
        GameTooltip:AddDoubleLine("Rezeptfortschritt:", getRezepteSummary(), 0.85, 0.85, 0.85, 1, 1, 1)
    end
    if _m.IsModuleEnabled("drops") then
        GameTooltip:AddDoubleLine("Drop-Tracker:", getDropsSummary(), 0.85, 0.85, 0.85, 1, 1, 1)
        if _m.Drops and _m.Drops.GetTrackedList then
            local t = _m.Drops.GetTrackedList()
            for i = 1, #t do
                local e = t[i]
                local bag = _m.Drops.GetBagCount and _m.Drops.GetBagCount(e.itemId) or 0
                local tgt = e.target or 10
                GameTooltip:AddDoubleLine("  • " .. (e.name or ("Item #" .. e.itemId)), bag .. " / " .. tgt, 0.72, 0.72, 0.72, 0.35, 1, 0.55)
            end
        end
    end

    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Linksklick: Übersicht & Einstellungen (/df)", 0.35, 0.85, 1)
    GameTooltip:AddLine("Rechtsklick: Questfortschritt öffnen", 1, 0.82, 0.35)
    GameTooltip:AddLine("Ziehen: Symbol um Minimap verschieben", 0.65, 0.65, 0.65)
    GameTooltip:Show()
end

function _m.UpdateMinimapButton()
    if not minimapBtn or not DinoFortschrittDB then return end
    if DinoFortschrittDB.minimap and DinoFortschrittDB.minimap.hide then
        minimapBtn:Hide()
    else
        minimapBtn:Show()
        updateMinimapPosition()
    end
end

local function setupMinimapButton()
    if minimapBtn or not Minimap then return end
    _m.EnsureDefaults()

    local b = CreateFrame("Button", "DinoFortschrittMinimapButton", Minimap)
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
    icon:SetSize(22, 22)
    icon:SetPoint("CENTER")
    icon:SetTexture(_m.DINO_ICON)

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
            DinoFortschrittDB.minimap.angle = math.deg(math.atan2(py - my, px - mx))
            updateMinimapPosition()
        end)
    end)

    b:SetScript("OnDragStop", function(self)
        self.dragging = false
        self:SetScript("OnUpdate", nil)
    end)

    b:SetScript("OnClick", function(self, btn)
        if self.dragging then return end
        if btn == "RightButton" then
            if _m.IsModuleEnabled("quests") then
                openModule("quests")
            elseif _m.IsModuleEnabled("rezepte") then
                openModule("rezepte")
            elseif _m.IsModuleEnabled("drops") then
                openModule("drops")
            else
                _m.ToggleHubUI()
            end
        else
            _m.ToggleHubUI()
        end
    end)

    b:SetScript("OnEnter", showMinimapTooltip)
    b:SetScript("OnLeave", GameTooltip_Hide)

    minimapBtn = b
    _m.UpdateMinimapButton()
end

-- ------------------------------------------------------------------ Hub- & Einstellungen-Fenster
local function buildHubFrame()
    if hubFrame then return hubFrame end

    local f = CreateFrame("Frame", "DinoFortschrittHubFrame", UIParent, "BackdropTemplate")
    f:SetSize(400, 300)
    f:SetPoint("CENTER")
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    applyBackdrop(f, { 0.05, 0.06, 0.08, 0.96 }, { 0.15, 0.72, 0.92, 0.95 }, BACKDROP_MAIN)
    table.insert(UISpecialFrames, "DinoFortschrittHubFrame")

    local dino = f:CreateTexture(nil, "ARTWORK")
    dino:SetSize(32, 32)
    dino:SetPoint("TOPLEFT", 12, -10)
    dino:SetTexture(_m.DINO_ICON)

    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("LEFT", dino, "RIGHT", 8, 5)
    title:SetText("|cff00d8ffDino's|r Fortschritt")

    local sub = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    sub:SetPoint("LEFT", dino, "RIGHT", 8, -9)
    sub:SetText("|cff9d9d9dSuite v" .. _m.VERSION .. " · Questie vorausgesetzt · /df|r")

    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetSize(26, 26)
    close:SetPoint("TOPRIGHT", -6, -6)

    local hint = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hint:SetPoint("TOPLEFT", 14, -48)
    hint:SetText("|cffccccccWähle aus, welche Module du nutzen möchtest:|r")

    local defs = {
        { key = "quests",  title = "|cff00d8ffQuestfortschritt|r",  desc = "Erledigte & offene Quests, Bücher, Dungeons",  cmd = "/dqf", color = { 0.08, 0.55, 0.78, 0.75 }, sumFn = getQuestsSummary },
        { key = "rezepte", title = "|cffffd100Rezeptfortschritt|r", desc = "Berufe, Lagerfeuer-Rezepte & Quellen",         cmd = "/drf", color = { 0.78, 0.58, 0.14, 0.75 }, sumFn = getRezepteSummary },
        { key = "drops",   title = "|cff33ff66Drop-Tracker|r",      desc = "Item-/Mob-Drops, Live-Tracking & Karten-Pins", cmd = "/ddt", color = { 0.18, 0.72, 0.36, 0.75 }, sumFn = getDropsSummary },
    }

    f.cards = {}
    for i = 1, #defs do
        local d = defs[i]
        local card = CreateFrame("Frame", nil, f, "BackdropTemplate")
        card:SetSize(372, 56)
        card:SetPoint("TOPLEFT", 14, -(68 + (i - 1) * 62))
        applyBackdrop(card, { 0.04, 0.05, 0.07, 0.9 }, d.color, BACKDROP_CARD)

        local chk = CreateFrame("CheckButton", nil, card, "UICheckButtonTemplate")
        chk:SetSize(24, 24)
        chk:SetPoint("LEFT", 6, 0)
        chk:SetScript("OnClick", function(self)
            _m.SetModuleEnabled(d.key, self:GetChecked())
        end)

        local nm = card:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        nm:SetPoint("TOPLEFT", 34, -8)
        nm:SetText(d.title .. " |cff777777(" .. d.cmd .. ")|r")

        local ds = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        ds:SetPoint("TOPLEFT", 34, -24)
        ds:SetText("|cffaaaaaa" .. d.desc .. "|r")

        local st = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        st:SetPoint("TOPLEFT", 34, -38)
        st:SetText("")

        local openBtn = makeButton(card, "Öffnen", 74, 24, function()
            openModule(d.key)
        end)
        openBtn:SetPoint("RIGHT", -10, 0)

        f.cards[i] = { def = d, chk = chk, status = st, openBtn = openBtn }
    end

    local mmChk = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
    mmChk:SetSize(22, 22)
    mmChk:SetPoint("BOTTOMLEFT", 14, 12)
    mmChk:SetScript("OnClick", function(self)
        _m.EnsureDefaults()
        DinoFortschrittDB.minimap.hide = not self:GetChecked()
        _m.UpdateMinimapButton()
    end)
    local mmLbl = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    mmLbl:SetPoint("LEFT", mmChk, "RIGHT", 4, 0)
    mmLbl:SetText("Minimap-Symbol anzeigen")
    f.mmChk = mmChk

    local reloadBtn = makeButton(f, "Neu laden (/reload)", 132, 22, function()
        if ReloadUI then ReloadUI() end
    end)
    reloadBtn:SetPoint("BOTTOMRIGHT", -94, 12)
    f.reloadBtn = reloadBtn

    local closeBtn = makeButton(f, "Schließen", 76, 22, function()
        f:Hide()
    end)
    closeBtn:SetPoint("BOTTOMRIGHT", -12, 12)

    local reloadNote = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    reloadNote:SetPoint("BOTTOMLEFT", 16, 36)
    reloadNote:SetText("")
    f.reloadNote = reloadNote

    f:Hide()
    hubFrame = f
    return f
end

function _m.UpdateHubUI()
    if not hubFrame then return end
    _m.EnsureDefaults()
    hubFrame.mmChk:SetChecked(not DinoFortschrittDB.minimap.hide)
    for i = 1, #hubFrame.cards do
        local c = hubFrame.cards[i]
        local en = _m.IsModuleEnabled(c.def.key)
        c.chk:SetChecked(en)
        c.status:SetText(c.def.sumFn())
        c.openBtn:SetEnabled(en)
    end
    if _m.needsReload then
        hubFrame.reloadNote:SetText("|cffff9933Hinweis: Zum vollständigen Aktivieren/Stoppen bitte /reload ausführen.|r")
        hubFrame.reloadBtn:Show()
    else
        hubFrame.reloadNote:SetText("")
        hubFrame.reloadBtn:Hide()
    end
end

function _m.ShowHubUI()
    local f = buildHubFrame()
    _m.UpdateHubUI()
    f:Show()
end

function _m.ToggleHubUI()
    if hubFrame and hubFrame:IsShown() then
        hubFrame:Hide()
    else
        _m.ShowHubUI()
    end
end

-- ------------------------------------------------------------------ Events, AddonCompartment & Slash
local ev = CreateFrame("Frame")
pcall(ev.RegisterEvent, ev, "PLAYER_LOGIN")
ev:SetScript("OnEvent", function()
    _m.EnsureDefaults()
    setupMinimapButton()
    C_Timer.After(1.0, function()
        _m.ApplyModuleVisibility()
    end)
end)

function DinoFortschritt_OnCompartmentClick(_, btn)
    if btn == "RightButton" then
        openModule("quests")
    else
        _m.ToggleHubUI()
    end
end

function DinoFortschritt_OnCompartmentEnter(_, button)
    showMinimapTooltip(button)
end

SLASH_DINOFORTSCHRITT1 = "/df"
SLASH_DINOFORTSCHRITT2 = "/dinofortschritt"
SlashCmdList["DINOFORTSCHRITT"] = function(msg)
    msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if msg == "quests" or msg == "quest" then
        openModule("quests")
    elseif msg == "rezepte" or msg == "rezept" then
        openModule("rezepte")
    elseif msg == "drops" or msg == "drop" then
        openModule("drops")
    else
        _m.ToggleHubUI()
    end
end
