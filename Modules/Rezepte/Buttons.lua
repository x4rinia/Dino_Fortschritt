-- Dino_Rezeptfortschritt · Minimap-Button, Berufsfenster-Button, AddonCompartment & Slash-Befehle (/drf)
local _, _m = ...
local ns = _m.Rezepte

local minimapBtn
local tradeSkillBtn
local profBookBtn

local function updateMinimapPosition()
    if not minimapBtn or not DinoRezeptfortschrittDB then return end
    local angle = math.rad(DinoRezeptfortschrittDB.minimap and DinoRezeptfortschrittDB.minimap.angle or 250)
    local radius = 80
    if Minimap and Minimap.GetWidth then
        radius = (Minimap:GetWidth() / 2) + 10
    end
    minimapBtn:ClearAllPoints()
    minimapBtn:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

local function showMinimapTooltip(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine("|cff00d8ffDino's Rezeptfortschritt|r", 1, 1, 1)

    if ns.scannerReady then
        local sum = ns.GetRecipeSummary(true)
        GameTooltip:AddDoubleLine("Meine Berufe:", string.format("%d / %d (%s)",
            sum.done, sum.total, ns.FormatPercent(sum.done, sum.total)),
            0.78, 0.78, 0.78, 0.35, 1, 0.45)
        for i = 1, #ns.PROFESSIONS do
            local p = ns.PROFESSIONS[i]
            local ps = sum.byProf[p.id]
            if ps and ps.hasProf and ps.total > 0 then
                GameTooltip:AddDoubleLine("  " .. p.name .. " (" .. (ps.rank or 0) .. "):",
                    string.format("%d / %d (%s)", ps.done, ps.total, ns.FormatPercent(ps.done, ps.total)),
                    0.85, 0.85, 0.85, 1, 0.82, 0.25)
            end
        end
    else
        GameTooltip:AddLine("Datenbank wird geladen...", 0.7, 0.7, 0.7)
    end

    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Linksklick: Meine Berufe öffnen", 0.35, 0.85, 1)
    GameTooltip:AddLine("Rechtsklick: Alle Berufe durchsuchen", 1, 0.82, 0.35)
    GameTooltip:AddLine("Shift-Klick: Offenes Berufsfenster scannen", 0.4, 1, 0.6)
    GameTooltip:AddLine("Ziehen: Button um Minimap verschieben", 0.65, 0.65, 0.65)
    GameTooltip:Show()
end

function ns.UpdateMinimapTooltip()
    if minimapBtn and GameTooltip:IsOwned(minimapBtn) then
        showMinimapTooltip(minimapBtn)
    end
end

function ns.UpdateMinimapButton()
    if not minimapBtn or not DinoRezeptfortschrittDB then return end
    if DinoRezeptfortschrittDB.minimap and DinoRezeptfortschrittDB.minimap.hide then
        minimapBtn:Hide()
    else
        minimapBtn:Show()
        updateMinimapPosition()
    end
end

function ns.SetupMinimapButton()
    if ns.HubManaged then return end
    if minimapBtn or not Minimap then return end

    local b = CreateFrame("Button", "DinoRezeptfortschrittMinimapButton", Minimap)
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
    icon:SetVertexColor(1.0, 0.88, 0.55) -- Leicht goldener Schimmer zur schnellen Unterscheidung vom Quest-Dino

    local scrollBadge = b:CreateTexture(nil, "OVERLAY")
    scrollBadge:SetSize(12, 12)
    scrollBadge:SetPoint("BOTTOMRIGHT", -2, 2)
    scrollBadge:SetTexture("Interface\\Icons\\INV_Scroll_03")
    scrollBadge:SetTexCoord(0.08, 0.92, 0.08, 0.92)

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
            DinoRezeptfortschrittDB.minimap.angle = deg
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
            local cnt = ns.ScanPlayerTradeSkill and ns.ScanPlayerTradeSkill() or 0
            ns.Print(string.format("%d Rezepte aus offenem Berufsfenster geprüft.", cnt))
            return
        end
        if btn == "RightButton" then
            ns.ShowUI(false) -- Alle Berufe
        else
            ns.ToggleUI()
        end
    end)

    b:SetScript("OnEnter", showMinimapTooltip)
    b:SetScript("OnLeave", GameTooltip_Hide)

    minimapBtn = b
    ns.UpdateMinimapButton()
end

-- ------------------------------------------------------------------ Button direkt im Blizzard-Berufsfenster (nur Haupt-Tab, oben in der Titelleiste)
local function anchorTradeSkillButton(host, btn)
    local parent = host.CraftingPage or host
    if btn:GetParent() ~= parent then
        btn:SetParent(parent)
    end
    local topLevel = (host.GetFrameLevel and host:GetFrameLevel()) or 10
    for _, f in ipairs({
        host, parent, host.NineSlice, host.TitleContainer,
        host.BorderFrame, host.CloseButton,
    }) do
        if f and type(f.GetFrameLevel) == "function" then
            local ok, lvl = pcall(f.GetFrameLevel, f)
            if ok and type(lvl) == "number" and lvl > topLevel then
                topLevel = lvl
            end
        end
    end
    btn:SetFrameStrata((host.GetFrameStrata and host:GetFrameStrata()) or "HIGH")
    btn:SetFrameLevel(math.min(9900, topLevel + 35))
    btn:ClearAllPoints()
    btn:SetPoint("TOPRIGHT", host, "TOPRIGHT", -30, -3)
    btn:Show()
end

function ns.SetupTradeSkillButton()
    if ns.Hub and ns.Hub.IsModuleEnabled and not ns.Hub.IsModuleEnabled("rezepte") then return end
    local host = ProfessionsFrame or TradeSkillFrame
    if not host then return end
    if tradeSkillBtn then
        anchorTradeSkillButton(host, tradeSkillBtn)
        return
    end

    local parent = host.CraftingPage or host
    local btn = CreateFrame("Button", "DinoRezeptfortschrittTradeSkillBtn", parent, "UIPanelButtonTemplate")
    btn:SetSize(98, 19)
    btn:SetText(ns.ICON_RECIPE .. " Rezepte")
    anchorTradeSkillButton(host, btn)
    if host.CraftingPage and host.CraftingPage.HookScript and not host.CraftingPage._dinoHooked then
        host.CraftingPage._dinoHooked = true
        host.CraftingPage:HookScript("OnShow", function()
            anchorTradeSkillButton(host, btn)
        end)
    end

    btn:SetScript("OnClick", function()
        local pid = nil
        if C_TradeSkillUI and C_TradeSkillUI.GetBaseProfessionInfo then
            local ok, bInfo = pcall(C_TradeSkillUI.GetBaseProfessionInfo)
            if ok and type(bInfo) == "table" then
                pid = (bInfo.professionID and ns.PROF_BY_ID[bInfo.professionID] and bInfo.professionID)
                    or ns.ResolveProfessionIdByName(bInfo.professionName)
            end
        elseif type(GetTradeSkillLine) == "function" then
            pid = ns.ResolveProfessionIdByName(GetTradeSkillLine())
        end
        if ns.ScanPlayerTradeSkill then ns.ScanPlayerTradeSkill() end
        if pid and ns.JumpToProfession then
            ns.JumpToProfession(pid)
        elseif ns.ShowUI then
            ns.ShowUI(true)
        end
    end)
    btn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Dino's Rezeptfortschritt öffnen", 1, 0.82, 0)
        GameTooltip:AddLine("Zeigt alle fehlenden & gelernten Rezepte dieses Berufs mit Händler-, Drop-, Quest- und Lehrer-Fundorten.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", GameTooltip_Hide)

    tradeSkillBtn = btn
end

-- ------------------------------------------------------------------ Button oben rechts im Blizzard-"Berufe"-Fenster
local function findProfBookTarget()
    if ProfessionsBookFrame then return ProfessionsBookFrame, ProfessionsBookFrame end
    if SpellBookProfessionFrame then return SpellBookProfessionFrame, (SpellBookFrame or SpellBookProfessionFrame) end
    if PlayerSpellsFrame and PlayerSpellsFrame.ProfessionsBookFrame then
        return PlayerSpellsFrame.ProfessionsBookFrame, PlayerSpellsFrame
    end
    -- Fallback: UIParent-Kinder nach einem sichtbaren "Berufe"/"Professions"-Fenster durchsuchen
    if UIParent and UIParent.GetChildren then
        local children = { UIParent:GetChildren() }
        for i = 1, #children do
            local ch = children[i]
            if ch and ch.IsShown and ch:IsShown() then
                local cName = (ch.GetName and ch:GetName()) or ""
                if cName ~= "DinoRezeptfortschrittFrame" and cName ~= "DinoQuestfortschrittFrame" then
                    local titleObj = (ch.TitleContainer and ch.TitleContainer.TitleText)
                        or ch.TitleText
                        or (cName ~= "" and _G[cName .. "TitleText"])
                    local titleTxt = titleObj and titleObj.GetText and titleObj:GetText()
                    if type(titleTxt) == "string" and (titleTxt == "Berufe" or titleTxt == "Professions" or cName:find("ProfessionsBook", 1, true)) then
                        return ch, ch
                    end
                end
            end
        end
    end
    return nil, nil
end

local function anchorProfBookButton(profBook, topWin)
    if not profBookBtn or not topWin then return end
    if profBookBtn:GetParent() ~= profBook then
        profBookBtn:SetParent(profBook)
    end
    local topLevel = (topWin.GetFrameLevel and topWin:GetFrameLevel()) or 10
    for _, f in ipairs({
        profBook, topWin, topWin.NineSlice, topWin.TitleContainer,
        topWin.BorderFrame, topWin.CloseButton,
    }) do
        if f and type(f.GetFrameLevel) == "function" then
            local ok, lvl = pcall(f.GetFrameLevel, f)
            if ok and type(lvl) == "number" and lvl > topLevel then
                topLevel = lvl
            end
        end
    end

    profBookBtn:SetFrameStrata("HIGH")
    profBookBtn:SetFrameLevel(math.min(9900, topLevel + 35))
    profBookBtn:ClearAllPoints()
    profBookBtn:SetPoint("TOPRIGHT", topWin, "TOPRIGHT", -32, -3)
    profBookBtn:Show()
end

function ns.SetupProfBookButton()
    if ns.Hub and ns.Hub.IsModuleEnabled and not ns.Hub.IsModuleEnabled("rezepte") then return end
    local profBook, topWin = findProfBookTarget()
    if not profBook then return end
    topWin = topWin or profBook

    if profBookBtn then
        anchorProfBookButton(profBook, topWin)
        return
    end

    local b = CreateFrame("Button", "DinoRezeptfortschrittProfBookBtn", profBook, "UIPanelButtonTemplate")
    profBookBtn = b
    b:SetSize(98, 19)

    local ico = b:CreateTexture(nil, "ARTWORK")
    ico:SetSize(13, 13)
    ico:SetPoint("LEFT", 5, 0)
    ico:SetTexture(ns.DINO_ICON)
    ico:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b:SetText("   Rezepte")

    b:SetScript("OnClick", function()
        if ns.ShowUI then
            ns.ShowUI(true)
        elseif ns.ToggleUI then
            ns.ToggleUI()
        end
    end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
        GameTooltip:SetText("Dino's Rezeptfortschritt", 0, 0.85, 1)
        if ns.scannerReady and ns.GetRecipeSummary then
            local sum = ns.GetRecipeSummary(true)
            GameTooltip:AddLine(string.format("Meine Berufe: %d / %d Rezepte (%s)",
                sum.done, sum.total, ns.FormatPercent(sum.done, sum.total)), 1, 0.82, 0)
        end
        GameTooltip:AddLine("Klicken, um alle gelernten & fehlenden Rezepte anzuzeigen.", 1, 1, 1)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", GameTooltip_Hide)

    anchorProfBookButton(profBook, topWin)
    if not profBook._dinoHooked then
        profBook._dinoHooked = true
        profBook:HookScript("OnShow", function()
            anchorProfBookButton(profBook, topWin)
        end)
    end
    if topWin ~= profBook and topWin.HookScript and not topWin._dinoHooked then
        topWin._dinoHooked = true
        topWin:HookScript("OnShow", function()
            anchorProfBookButton(profBook, topWin)
        end)
    end
end

-- ------------------------------------------------------------------ AddonCompartment
local function _unused_Rezeptfortschritt_OnCompartmentClick(_, btn)
    if btn == "RightButton" then
        ns.ShowUI(false)
    else
        ns.ToggleUI()
    end
end

local function _unused_Rezeptfortschritt_OnCompartmentEnter(_, frame)
    if frame then showMinimapTooltip(frame) end
end

-- ------------------------------------------------------------------ Slash-Befehle (/drf)
SLASH_DINOREZEPTFORTSCHRITT1 = "/drf"
SLASH_DINOREZEPTFORTSCHRITT2 = "/dinorezepte"
SlashCmdList["DINOREZEPTFORTSCHRITT"] = function(msg)
    local raw = tostring(msg or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local cmd = ns.norm(raw)
    if cmd == "alle" or cmd == "all" then
        ns.ShowUI(false)
    elseif cmd == "meine" or cmd == "mine" or cmd == "berufe" then
        ns.ShowUI(true)
    elseif cmd == "scan" then
        ns.UpdatePlayerInfo()
        local cnt = ns.ScanPlayerTradeSkill and ns.ScanPlayerTradeSkill() or 0
        ns.InvalidateStats()
        ns.RefreshUI()
        ns.Print(string.format("%d Rezepte aus dem offenen Berufsfenster synchronisiert.", cnt))
    elseif cmd == "hilfe" or cmd == "help" then
        ns.Print("Befehle: /drf (öffnen) · /drf meine · /drf alle · /drf scan · /drf <Beruf> (z. B. /drf alchemie)")
    elseif cmd ~= "" then
        local pid = ns.ResolveProfessionIdByName(cmd)
        if pid and ns.JumpToProfession then
            ns.JumpToProfession(pid)
        else
            ns.ToggleUI()
        end
    else
        ns.ToggleUI()
    end
end
