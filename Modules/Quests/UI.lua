-- Dino_Questfortschritt · Erfolgsfenster + eigene Extra-Fenster für Quest-Drops & Einstellungen
-- Oben 1 Fraktionsbalken, 3 Schriftgrößen (A-, A, A+), ausschließlich echte WoW-Textur-Icons (keine Kästchen-Emojis).
local _, _m = ...
local ns = _m.Quests

local W, H = 880, 590
local DROPS_W, DROPS_H   = 620, 470
local DUNG_W, DUNG_H     = 640, 500
local REPEAT_W, REPEAT_H = 690, 500
local CHECK_W, CHECK_H   = 560, 485
local COORDS_W, COORDS_H = 425, 225
local SET_W, SET_H       = 580, 620
local BACKDROP = BackdropTemplateMixin and "BackdropTemplate" or nil
local FONT_SIZES = { [1] = 10, [2] = 12, [3] = 14 }

-- Getrennte Fenster: Hauptfenster (Erfolge), Wiederholbare Quests, Bücher, Klasse & Berufe, Dungeon-Quests, Quest prüfen, Koordinaten, Quest-Drops (optional per /dqf drops), Einstellungen
local frame, repeatFrame, dungeonsFrame, checkFrame, coordsFrame, dropsFrame, settingsFrame
local topBar, topBarText, topSubText, gesamtBtn, feiertageBtn
local sumZoneBox, sumZoneScroll, sumZoneRowsUI, sumZoneData = nil, nil, {}, {}
local SUM_ZONE_ROW_H = 22
local fontButtons = {}

-- Hauptfenster-Elemente
local navScroll, navRowsUI       = nil, {}
local navSortBtns                = {}
local rightPanels                = {} -- .summary, .zone
local navItems                   = {}
local expandedCats               = { [1] = true, [2] = true, [8] = true }
local questRowsData              = {}
local questSearchTxt             = ""
local globalSearchTxt            = ""
local globalRowsData             = {}
local globalBox, globalScroll, globalRowsUI = nil, nil, {}
local sumHeroIcon, sumHeroTitle, sumHeroSub, sumBars = nil, nil, nil, {}
local zoneAchFrame, zoneAchIcon, zoneAchTitle, zoneAchSub, zoneAchPct
local questScroll, questRowsUI   = nil, {}
local questFilterBtns            = {}
local levelFilterBtn             = nil

-- Extra-Fenster: Quest-Drops
local dropScroll, dropRowsUI     = nil, {}
local dropRowsData               = {}
local dropSearchTxt              = ""
local dropModeBtns, dropStatBtns = {}, {}
local dropCountText

-- Extra-Fenster: Dungeon-Quests + Weltkarten-Startpin
local dungScroll, dungRowsUI     = nil, {}
local dungRowsData               = {}
local dungSearchTxt              = ""
local dungFilterBtns             = {}
local dungCollapsed              = {} -- [dungeonId] = true wenn eingeklappt
local dungCountText
local activePinnedQuestId        = nil
local mapPin, mapPinWatcher      = nil, nil
local customXPin, customXAnchor, customXWatcher = nil, nil, nil
local lastCustomCoord            = nil -- { uiMapId, x, y, zoneName, usedBlizzPin }
local coordsInputBox, coordsStatusText = nil, nil

-- Extra-Fenster: Wiederholbare Quests (Ruf & Gold)
local repeatScroll, repeatRowsUI = nil, {}
local repeatRowsData             = {}
local repeatSearchTxt            = ""
local repeatFilterBtns           = {}
local repeatCountText

-- Extra-Fenster: Bücherei-Quests (WoW Forever Bibliothek)
local BK = { W = 680, H = 500, ROW_H = 24, NUM_ROWS = 14, rowsUI = {}, rowsData = {}, searchTxt = "", filterBtns = {} }

-- Extra-Fenster: Klassen- & Berufs-Quests (Mein Charakter)
local CQ = { W = 690, H = 500, ROW_H = 24, NUM_ROWS = 14, rowsUI = {}, rowsData = {}, searchTxt = "", kindBtns = {}, filterBtns = {} }

-- Extra-Fenster: Einstellungen & Quest prüfen (inkl. Taschen-Quest-Items)
local settingsChecks    = {}
local factionChoiceBtns = {}
local profileUi         = {}
local charInfoText
local bagScroll, bagRowsUI = nil, {}
local bagRowsData          = {}
local bagHeaderText        = nil

local NAV_ROW_H, NAV_NUM_ROWS       = 22, 18
local QUEST_ROW_H, QUEST_NUM_ROWS   = 22, 14
local GLOBAL_ROW_H, GLOBAL_NUM_ROWS = 22, 15
local DROP_ROW_H, DROP_NUM_ROWS     = 24, 14
local DUNG_ROW_H, DUNG_NUM_ROWS     = 22, 16
local REPEAT_ROW_H, REPEAT_NUM_ROWS = 24, 15
local BAG_ROW_H, BAG_NUM_ROWS       = 24, 9

-- ------------------------------------------------------------------ Basis-Helfer
local function setDialogBackdrop(f)
    if not f.SetBackdrop then return end
    f:SetBackdrop({
        bgFile   = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 32, edgeSize = 28,
        insets = { left = 8, right = 8, top = 8, bottom = 8 },
    })
    f:SetBackdropColor(0.05, 0.06, 0.09, 0.97)
    if f.SetBackdropBorderColor then
        f:SetBackdropBorderColor(0.82, 0.74, 0.54, 1)
    end
end

local function addBarSheen(bar)
    local sheen = bar:CreateTexture(nil, "OVERLAY")
    sheen:SetPoint("TOPLEFT", 0, 0)
    sheen:SetPoint("TOPRIGHT", 0, 0)
    sheen:SetHeight(math.max(4, (bar:GetHeight() or 16) * 0.48))
    sheen:SetColorTexture(1, 1, 1, 0.14)
    return sheen
end

local function setBoxBackdrop(f, bgR, bgG, bgB, bgA, brR, brG, brB)
    if not f.SetBackdrop then return end
    f:SetBackdrop({
        bgFile   = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 13,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    f:SetBackdropColor(bgR or 0.06, bgG or 0.06, bgB or 0.08, bgA or 0.78)
    f:SetBackdropBorderColor(brR or 0.50, brG or 0.48, brB or 0.42, 1)
end

local function makeBtn(parent, text, w, h)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(w or 86, h or 21)
    b:SetText(text or "")
    return b
end

local function createThinBorder(btn, rCol, gCol, bCol, aCol)
    local t = btn:CreateTexture(nil, "OVERLAY")
    t:SetPoint("TOPLEFT", 0, 0)
    t:SetPoint("TOPRIGHT", 0, 0)
    t:SetHeight(1)
    t:SetColorTexture(rCol, gCol, bCol, aCol)

    local b = btn:CreateTexture(nil, "OVERLAY")
    b:SetPoint("BOTTOMLEFT", 0, 0)
    b:SetPoint("BOTTOMRIGHT", 0, 0)
    b:SetHeight(1)
    b:SetColorTexture(rCol, gCol, bCol, aCol)

    local l = btn:CreateTexture(nil, "OVERLAY")
    l:SetPoint("TOPLEFT", 0, 0)
    l:SetPoint("BOTTOMLEFT", 0, 0)
    l:SetWidth(1)
    l:SetColorTexture(rCol, gCol, bCol, aCol)

    local ri = btn:CreateTexture(nil, "OVERLAY")
    ri:SetPoint("TOPRIGHT", 0, 0)
    ri:SetPoint("BOTTOMRIGHT", 0, 0)
    ri:SetWidth(1)
    ri:SetColorTexture(rCol, gCol, bCol, aCol)

    return { t, b, l, ri }
end

local function setThinBorderShown(edges, shown)
    if not edges then return end
    for i = 1, #edges do
        edges[i]:SetShown(shown and true or false)
    end
end

local function makeSearchBox(parent, globalName, width, placeholder, onChanged)
    local ok, sb = pcall(CreateFrame, "EditBox", globalName, parent, "SearchBoxTemplate")
    if not ok or not sb then
        sb = CreateFrame("EditBox", globalName, parent, "InputBoxTemplate")
        local ph = sb:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        ph:SetPoint("LEFT", 6, 0)
        sb.Instructions = ph
        sb:HookScript("OnTextChanged", function(self)
            ph:SetShown((self:GetText() or "") == "")
        end)
    end
    sb:SetSize(width or 165, 20)
    sb:SetAutoFocus(false)
    if sb.Instructions then sb.Instructions:SetText(placeholder or "Suchen...") end
    sb:HookScript("OnTextChanged", function(self) onChanged(self:GetText() or "") end)
    sb:HookScript("OnEscapePressed", function(self) self:ClearFocus() end)
    sb:HookScript("OnEnterPressed", function(self) self:ClearFocus() end)
    return sb
end

local function resetScroll(sf)
    if sf then
        FauxScrollFrame_SetOffset(sf, 0)
        sf:SetVerticalScroll(0)
    end
end

-- 3 Schriftgrößen (1 = Klein 10, 2 = Normal 12, 3 = Groß 14) auf alle Listen anwenden
local function applyFontSize()
    local idx = (DinoQuestfortschrittDB and DinoQuestfortschrittDB.settings and DinoQuestfortschrittDB.settings.fontSize) or 2
    local sz = FONT_SIZES[idx] or 12
    local face, _, flags = GameFontHighlightSmall:GetFont()
    if not face then return end

    for _, r in ipairs(navRowsUI) do
        if r.left then r.left:SetFont(face, sz, flags) end
        if r.right then r.right:SetFont(face, math.max(9, sz - 1), flags) end
    end
    for _, sb in ipairs(sumBars) do
        if sb.title then sb.title:SetFont(face, sz, flags) end
        if sb.barText then sb.barText:SetFont(face, sz, flags) end
    end
    for _, r in ipairs(questRowsUI) do
        if r.left then r.left:SetFont(face, sz, flags) end
        if r.right then r.right:SetFont(face, math.max(9, sz - 1), flags) end
    end
    for _, r in ipairs(globalRowsUI) do
        if r.left then r.left:SetFont(face, sz, flags) end
        if r.right then r.right:SetFont(face, math.max(9, sz - 1), flags) end
    end
    for _, r in ipairs(dropRowsUI) do
        if r.left then r.left:SetFont(face, sz, flags) end
        if r.right then r.right:SetFont(face, math.max(9, sz - 1), flags) end
    end
    for _, r in ipairs(dungRowsUI) do
        if r.left then r.left:SetFont(face, sz, flags) end
        if r.right then r.right:SetFont(face, math.max(9, sz - 1), flags) end
    end
    for _, r in ipairs(repeatRowsUI) do
        if r.left then r.left:SetFont(face, sz, flags) end
        if r.mid then r.mid:SetFont(face, math.max(9, sz - 1), flags) end
        if r.right then r.right:SetFont(face, math.max(9, sz - 1), flags) end
    end
    for _, r in ipairs(BK.rowsUI) do
        if r.left then r.left:SetFont(face, sz, flags) end
        if r.right then r.right:SetFont(face, math.max(9, sz - 1), flags) end
    end
    for _, r in ipairs(CQ.rowsUI) do
        if r.left then r.left:SetFont(face, sz, flags) end
        if r.right then r.right:SetFont(face, math.max(9, sz - 1), flags) end
    end
    for _, r in ipairs(bagRowsUI) do
        if r.left then r.left:SetFont(face, sz, flags) end
        if r.right then r.right:SetFont(face, math.max(9, sz - 1), flags) end
    end

    if charInfoText then
        charInfoText:SetFont(face, math.max(12, sz), flags)
    end
    if profileUi.statHdr then
        profileUi.statHdr:SetFont(face, math.max(14, sz + 1), flags)
    end

    for k, btn in pairs(fontButtons) do
        if k == idx then btn:LockHighlight() else btn:UnlockHighlight() end
    end
end
ns.ApplyFontSize = applyFontSize

local function statusIcon(st)
    if st == "completed" or st == "manual_completed" then
        return ns.CHECK
    elseif st == "alt_completed" then
        return ns.CHECK_SMALL .. "|cff88ddff*|r"
    elseif st == "active" then
        return ns.ACTIVE_ICON
    end
    return ns.CROSS
end

local function hasNoStarterInfo(q)
    return q and not q.starterNpcId and not q.starterObjId and not q.starterItemId
end

local urlPopup = {}
local function showWowheadCopyPopup(q)
    if not q or not q.id then return end
    local url = string.format("https://www.wowhead.com/forever/quest=%d", q.id)
    if not urlPopup.frame then
        local uf = CreateFrame("Frame", "DinoQuestfortschrittUrlPopup", UIParent, BACKDROP)
        uf:SetSize(420, 122)
        uf:SetPoint("CENTER", 0, 80)
        uf:SetFrameStrata("FULLSCREEN_DIALOG")
        uf:EnableMouse(true)
        uf:SetMovable(true)
        uf:SetClampedToScreen(true)
        uf:RegisterForDrag("LeftButton")
        uf:SetScript("OnDragStart", uf.StartMoving)
        uf:SetScript("OnDragStop", uf.StopMovingOrSizing)
        setDialogBackdrop(uf)
        tinsert(UISpecialFrames, "DinoQuestfortschrittUrlPopup")
        urlPopup.frame = uf

        local cBtn = CreateFrame("Button", nil, uf, "UIPanelCloseButton")
        cBtn:SetPoint("TOPRIGHT", -4, -4)

        urlPopup.title = uf:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        urlPopup.title:SetPoint("TOPLEFT", 16, -14)
        urlPopup.title:SetPoint("RIGHT", -32, 0)
        urlPopup.title:SetJustifyH("LEFT")

        urlPopup.hint = uf:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        urlPopup.hint:SetPoint("TOPLEFT", 16, -32)
        urlPopup.hint:SetPoint("RIGHT", -16, 0)
        urlPopup.hint:SetJustifyH("LEFT")

        local ue = CreateFrame("EditBox", "DinoQFUrlPopupEdit", uf, "InputBoxTemplate")
        ue:SetSize(382, 22)
        ue:SetPoint("TOPLEFT", 20, -52)
        ue:SetAutoFocus(true)
        ue:SetScript("OnEscapePressed", function() uf:Hide() end)
        ue:SetScript("OnEnterPressed", function() uf:Hide() end)
        ue:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
        ue:SetScript("OnKeyUp", function(_, key)
            if (key == "C" or key == "c") and IsControlKeyDown() then
                urlPopup.hint:SetText("|cff4cff66Kopiert! Jetzt einfach im Browser (Strg + V) einfügen.|r")
            end
        end)
        urlPopup.edit = ue

        local bCopy = makeBtn(uf, "Kopieren (Strg+C)", 132, 21)
        bCopy:SetPoint("BOTTOMLEFT", 16, 12)
        bCopy:SetScript("OnClick", function()
            ue:SetFocus()
            ue:HighlightText()
            urlPopup.hint:SetText("|cffffd200Markiert! Drücke jetzt Strg + C zum Kopieren.|r")
        end)

        local bChat = makeBtn(uf, "Im Chat verlinken", 132, 21)
        bChat:SetPoint("LEFT", bCopy, "RIGHT", 6, 0)
        bChat:SetScript("OnClick", function()
            local u = ue:GetText() or ""
            if u ~= "" then
                local eb = ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow()
                if not eb and ChatEdit_ActivateChat and DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.editBox then
                    ChatEdit_ActivateChat(DEFAULT_CHAT_FRAME.editBox)
                    eb = DEFAULT_CHAT_FRAME.editBox
                end
                if ChatEdit_InsertLink and eb then
                    ChatEdit_InsertLink(u)
                else
                    ns.Print("Wowhead: " .. u)
                end
            end
            uf:Hide()
        end)

        local bClose = makeBtn(uf, "Schließen", 88, 21)
        bClose:SetPoint("BOTTOMRIGHT", -16, 12)
        bClose:SetScript("OnClick", function() uf:Hide() end)
    end

    urlPopup.title:SetText(string.format("|cffb89cffWowhead-Link:|r [%d] %s (#%d)", q.level or 0, q.name or "Quest", q.id))
    urlPopup.hint:SetText("Drücke Strg + C zum Kopieren (oder verlinke die URL direkt im Chat):")
    urlPopup.edit:SetText(url)
    urlPopup.frame:Show()
    urlPopup.edit:SetFocus()
    urlPopup.edit:HighlightText()
end

local function insertWowheadLinkToChat(q)
    if not q or not q.id then return end
    local url = string.format("https://www.wowhead.com/forever/quest=%d", q.id)
    local eb = ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow()
    if eb and ChatEdit_InsertLink then
        ChatEdit_InsertLink(url)
    else
        showWowheadCopyPopup(q)
    end
end

local function questTagSuffix(q, faction)
    local t = {}
    local cross = ns.GetCrossTerritoryKind and ns.GetCrossTerritoryKind(q.zoneTerritory, faction) or nil
    if cross == "Alliance" then
        t[#t + 1] = "|cff70b8ff[Allianz-Gebiet]|r"
    elseif cross == "Horde" then
        t[#t + 1] = "|cffff7575[Horde-Gebiet]|r"
    end
    if hasNoStarterInfo(q) then t[#t + 1] = "|cffb89cff[Speziell]|r" end
    if q.isCraftingWrit then t[#t + 1] = "|cffdeb887[Verfügung]|r" end
    if q.starterItemId then t[#t + 1] = "|cffffd100[Drop]|r" end
    if q.centaurClan then t[#t + 1] = "|cffd4b475[" .. q.centaurClan .. "]|r" end
    if q.isBloodsail then t[#t + 1] = "|cffff7755[Blutsegel]|r" end
    if q.isPvP then t[#t + 1] = "|cffff5555[PvP]|r" end
    if q.isRaid or q.tagId == 62 or q.tagId == 88 or q.tagId == 89 then t[#t + 1] = "|cffc77dff[Raid]|r"
    elseif q.isDungeon or q.tagId == 81 then t[#t + 1] = "|cff66bbff[Dungeon]|r"
    elseif q.tagId == 1 then t[#t + 1] = "|cffff9933[Elite]|r" end
    if #t == 0 then return "" end
    return " " .. table.concat(t, " ")
end

-- ------------------------------------------------------------------ Tooltips (ohne Unicode-Sonderzeichen!)
local function addRepRewardToTooltip(q)
    if not q or type(q.repReward) ~= "table" or #q.repReward == 0 then return end
    local lines = {}
    for i = 1, #q.repReward do
        local pair = q.repReward[i]
        if type(pair) == "table" and pair[1] and pair[2] and pair[2] ~= 0 then
            local fName = ns.GetFactionNameSafe and ns.GetFactionNameSafe(pair[1]) or ("Fraktion #" .. tostring(pair[1]))
            local amt = pair[2]
            if amt > 0 then
                lines[#lines + 1] = string.format("  |cff33ff66+%d|r %s", amt, fName)
            else
                lines[#lines + 1] = string.format("  |cffff5555%d|r %s", amt, fName)
            end
        end
    end
    if #lines > 0 then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Ruf-Belohnung:", 1, 0.82, 0)
        for i = 1, math.min(#lines, 6) do
            GameTooltip:AddLine(lines[i], 0.92, 0.92, 0.92)
        end
    end
end

local function showQuestTooltip(owner, q, faction)
    if not q then return end
    local comp = ns.GetCompletionTable(faction)
    local st = ns.GetQuestStatus(q, faction, comp)

    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:AddDoubleLine(
        string.format("|cffffd100[%d] %s|r", q.level or 0, q.name),
        string.format("|cff888888#%d|r", q.id)
    )

    local stTxt = (st == "completed" and (ns.GREEN .. "Erledigt|r"))
        or (st == "manual_completed" and (ns.CYAN .. "Manuell abgehakt|r"))
        or (st == "alt_completed" and (ns.CYAN .. "Als erledigt gewertet (Alternativquest)|r"))
        or (st == "active" and (ns.GOLD .. "Im Questlog|r"))
        or (ns.RED .. "Fehlt noch|r")
    GameTooltip:AddDoubleLine("Status:", stTxt, 0.8, 0.8, 0.8)
    GameTooltip:AddDoubleLine("Gebiet:", tostring(q.zoneName or "-"), 0.8, 0.8, 0.8, 1, 1, 1)
    if q.isDungeon then
        local dName = q.dungeonName or (q.catId == 9 and q.zoneName) or "Dungeon (5er-Instanz)"
        GameTooltip:AddDoubleLine("Dungeon:", "|cff66bbff" .. tostring(dName) .. "|r", 0.8, 0.8, 0.8)
        if q.dungeonTarget and q.dungeonTarget ~= "" then
            GameTooltip:AddDoubleLine("Im Dungeon:", "|cffffd100" .. tostring(q.dungeonTarget) .. "|r", 0.8, 0.8, 0.8)
        end
    elseif q.isRaid then
        GameTooltip:AddDoubleLine("Instanz:", "|cffc77dffSchlachtzug (Raid)|r", 0.8, 0.8, 0.8)
    end

    local cross = ns.GetCrossTerritoryKind and ns.GetCrossTerritoryKind(q.zoneTerritory, faction) or nil
    if cross == "Alliance" then
        GameTooltip:AddDoubleLine("Territorium:", "|cff70b8ffAllianz-Gebiet|r (als Horde machbar)", 0.8, 0.8, 0.8)
    elseif cross == "Horde" then
        GameTooltip:AddDoubleLine("Territorium:", "|cffff7575Horde-Gebiet|r (als Allianz machbar)", 0.8, 0.8, 0.8)
    end
    if q.isCraftingWrit then
        GameTooltip:AddDoubleLine("Kategorie:", "|cffdeb887Handwerksverfügung|r (in Einstellungen abschaltbar)", 0.8, 0.8, 0.8)
    end

    if q.centaurClan then
        GameTooltip:AddDoubleLine("Zentaurenklan:", "|cffd4b475" .. q.centaurClan .. "klan|r", 0.8, 0.8, 0.8)
    end
    if q.isBloodsail then
        GameTooltip:AddDoubleLine("Piraten-Fraktion:", "|cffff7755Blutsegelbukaniere|r (senkt Beutebucht-Ruf)", 0.8, 0.8, 0.8)
    end

    addRepRewardToTooltip(q)

    local starter = ns.GetQuestStarterText(q)
    if starter ~= "" then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Queststart:", 1, 0.82, 0)
        GameTooltip:AddLine("  " .. starter, 1, 1, 1, true)
    else
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("|cffb89cffHinweis (Speziell - kein Questgeber in DB):|r", 1, 0.82, 0)
        GameTooltip:AddLine("  Für diese Quest ist kein genauer Startpunkt in der Datenbank hinterlegt. Am besten bei Wowhead nachschauen:", 0.90, 0.88, 1, true)
        GameTooltip:AddLine(string.format("  |cff66ccffwowhead.com/forever/quest=%d|r", q.id or 0), 0.7, 0.9, 1)
    end

    local objLines = ns.GetQuestObjectivesText(q.id)
    if objLines then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Ziel:", 1, 0.82, 0)
        for i = 1, math.min(#objLines, 3) do
            if objLines[i] and objLines[i] ~= "" then
                GameTooltip:AddLine("  " .. objLines[i], 0.9, 0.9, 0.9, true)
            end
        end
    end

    local missingPre = (not ns.IsStatusDone(st) and ns.GetFirstMissingPreQuest) and ns.GetFirstMissingPreQuest(q, faction, comp) or nil
    if missingPre then
        local pInfo = ns.GetQuestStartMapInfo and ns.GetQuestStartMapInfo(missingPre, faction)
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("|cffff9933Offene Vorquest (Start der Reihe):|r", 1, 0.82, 0)
        GameTooltip:AddLine(string.format("  %s [%d] %s (#%d)",
            ns.CROSS_SMALL, missingPre.level or 0, missingPre.name or "?", missingPre.id), 1, 0.85, 0.65)
        if pInfo and pInfo.summaryText then
            GameTooltip:AddLine("  Startet in: |cff88ddff" .. pInfo.summaryText .. "|r", 0.85, 0.9, 1, true)
        end
    else
        local pre = q.preSingle or q.preGroup
        if type(pre) == "table" and #pre > 0 then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("Benötigte Vorquest:", 1, 0.82, 0)
            for i = 1, math.min(#pre, 4) do
                local pid = math.abs(pre[i])
                local pq = ns.quests[pid]
                local mark = comp[pid] and ns.CHECK_SMALL or ns.CROSS_SMALL
                GameTooltip:AddLine(string.format("  %s %s (#%d)", mark, pq and pq.name or ("Quest #" .. pid), pid), 0.85, 0.85, 0.85)
            end
        end
    end

    GameTooltip:AddLine(" ")
    if hasNoStarterInfo(q) then
        GameTooltip:AddLine("Linksklick: Wowhead-Link zum Kopieren (Strg+C) öffnen", 0.75, 0.65, 1)
    else
        GameTooltip:AddLine("Linksklick: Queststart auf der Karte zeigen", 0.40, 0.95, 1)
    end
    if missingPre then
        GameTooltip:AddLine("Strg + Linksklick: Erste offene Vorquest auf der Karte zeigen", 1, 0.75, 0.35)
    end
    if st ~= "completed" then
        GameTooltip:AddLine(
            st == "manual_completed" and "Rechtsklick: Manuelles Häkchen entfernen" or "Rechtsklick: Quest manuell abhaken",
            0.65, 1, 0.65
        )
    end
    GameTooltip:AddLine(
        hasNoStarterInfo(q) and "Shift-Klick: Wowhead-Link in den Chat einfügen" or "Shift-Klick: Quest in den Chat verlinken",
        0.65, 0.85, 1
    )
    GameTooltip:Show()
end

local function showDropTooltip(owner, dRec, faction)
    if not dRec or not dRec.quest then return end
    local q = dRec.quest
    local comp = ns.GetCompletionTable(faction)
    local st = ns.GetQuestStatus(q, faction, comp)

    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:AddDoubleLine(
        "|T" .. ns.GetItemIconSafe(dRec.itemId) .. ":16:16:0:0|t |cffffd100" .. dRec.itemName .. "|r",
        string.format("|cff888888Item #%d|r", dRec.itemId)
    )
    GameTooltip:AddLine(dRec.kind == "starter"
        and "|cff33ff66Startet beim Aufheben eine Quest|r"
        or "|cff66ccffQuest-Gegenstand (Sammelziel)|r")

    GameTooltip:AddLine(" ")
    local stTxt = ns.IsStatusDone(st) and (ns.GREEN .. "Erledigt|r") or (ns.RED .. "Offen|r")
    GameTooltip:AddDoubleLine(string.format("Quest: [%d] %s", q.level or 0, q.name), stTxt, 1, 0.82, 0)
    GameTooltip:AddDoubleLine("Gebiet:", tostring(q.zoneName or "-"), 0.8, 0.8, 0.8, 1, 1, 1)

    local sources = ns.GetDetailedItemDrops(dRec)
    if #sources > 0 then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Drop-Quellen:", 1, 0.82, 0)
        for i = 1, math.min(#sources, 10) do
            local src = sources[i]
            local loc = src.zone or ""
            if src.x and src.y and src.x >= 0 and src.y >= 0 then
                loc = string.format("%s (%.1f, %.1f)", loc ~= "" and loc or "", src.x, src.y)
            end
            local rStr = (src.rate and src.rate > 0) and string.format("|cff33ff66%.1f%%|r", src.rate)
                or (src.kind == "object" and "|cffffd100Objekt|r" or "|cff9d9d9dDrop|r")
            GameTooltip:AddDoubleLine(
                "  - " .. src.name .. (loc ~= "" and (" |cff9d9d9d(" .. loc .. ")|r") or ""),
                rStr, 1, 1, 1, 1, 1, 1
            )
        end
        if #sources > 10 then
            GameTooltip:AddLine(string.format("  ... +%d weitere Gegner", #sources - 10), 0.65, 0.65, 0.65)
        end
    end

    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Klick: Gebiet im Hauptfenster öffnen · Shift-Klick: Itemlink in Chat", 0.65, 0.85, 1)
    GameTooltip:Show()
end

-- ------------------------------------------------------------------ Linke Erfolgs-Seitenleiste (NUR Übersicht & Gebiete!)
local function buildNavItems(summary)
    wipe(navItems)
    local db = DinoQuestfortschrittDB
    local page = (db.ui.page == "zone") and "zone" or "summary"
    local navSort = db.ui.navSort or "name"

    for k, b in pairs(navSortBtns) do
        if k == navSort then b:LockHighlight() else b:UnlockHighlight() end
    end

    -- 1. Gesamtübersicht mit echtem WoW-Pokal-Icon (kein Unicode-Stern!)
    navItems[#navItems + 1] = {
        kind     = "page",
        page     = "summary",
        label    = ns.ICON_TROPHY .. " Gesamtübersicht",
        right    = ns.FormatPercent(summary.done, summary.total),
        selected = (page == "summary"),
    }

    -- 2. Ausschließlich die WoW-Forever-Kategorien & Gebiete (optional nach A-Z, Fast fertig %, Stufe oder nur Offen)
    local onlyOpen = (navSort == "open")
    for _, cRec in ipairs(ns.categories) do
        local cs = summary.byCat[cRec.id]
        if cs and cs.total > 0 and not (onlyOpen and cs.done >= cs.total) then
            local isOpen = expandedCats[cRec.id] and true or false
            navItems[#navItems + 1] = {
                kind   = "cat",
                catId  = cRec.id,
                label  = (isOpen and "[-] " or "[+] ") .. cRec.name,
                right  = string.format("%d/%d", cs.zonesComplete, cs.zonesTotal),
                isDone = (cs.done >= cs.total),
            }
            if isOpen then
                local zoneEntries = {}
                for _, zRec in ipairs(cRec.zones) do
                    local zs = summary.byZone[zRec.id]
                    if zs and zs.total > 0 then
                        local z100 = (zs.done >= zs.total)
                        if not (onlyOpen and z100) then
                            local pct = (zs.done * 100) / zs.total
                            zoneEntries[#zoneEntries + 1] = {
                                zRec = zRec,
                                zs   = zs,
                                z100 = z100,
                                pct  = pct,
                            }
                        end
                    end
                end
                if navSort == "pct" or navSort == "open" then
                    -- "Fast fertig" zuerst (99%..1%), dann 0%, dann bereits 100%-Gebiete
                    table.sort(zoneEntries, function(a, b)
                        local ga = a.z100 and 2 or (a.zs.done > 0 and 0 or 1)
                        local gb = b.z100 and 2 or (b.zs.done > 0 and 0 or 1)
                        if ga ~= gb then return ga < gb end
                        if a.pct ~= b.pct then return a.pct > b.pct end
                        if a.zs.missing ~= b.zs.missing then return a.zs.missing < b.zs.missing end
                        return a.zRec.name < b.zRec.name
                    end)
                elseif navSort == "level" then
                    table.sort(zoneEntries, function(a, b)
                        local la = a.zRec.minLevel or 99
                        local lb = b.zRec.minLevel or 99
                        if la ~= lb then return la < lb end
                        local aa = a.zRec.avgLevel or 99
                        local ab = b.zRec.avgLevel or 99
                        if aa ~= ab then return aa < ab end
                        return a.zRec.name < b.zRec.name
                    end)
                end
                for _, ze in ipairs(zoneEntries) do
                    local zRec, zs, z100 = ze.zRec, ze.zs, ze.z100
                    navItems[#navItems + 1] = {
                        kind      = "zone",
                        zoneId    = zRec.id,
                        territory = zRec.territory,
                        label     = zRec.name,
                        right     = z100 and (ns.GREEN .. "100%|r") or ns.FormatPercent(zs.done, zs.total),
                        isDone    = z100,
                        selected  = (page == "zone" and db.ui.selectedZone == zRec.id),
                    }
                end
            end
        end
    end
end

local function updateNavList()
    if not navScroll then return end
    FauxScrollFrame_Update(navScroll, #navItems, NAV_NUM_ROWS, NAV_ROW_H)
    local offset = FauxScrollFrame_GetOffset(navScroll)
    local curPlayerZone = ns.GetPlayerZoneId and ns.GetPlayerZoneId() or nil
    local vf = ns.GetViewFaction()

    for i = 1, NAV_NUM_ROWS do
        local row = navRowsUI[i]
        local item = navItems[i + offset]
        if not item then
            row:Hide()
        else
            row.data = item
            row:Show()
            row.selBg:SetShown(item.selected and true or false)
            row.catBg:SetShown(item.kind == "cat" or item.kind == "page")

            local isCurZone = (item.kind == "zone" and curPlayerZone ~= nil and item.zoneId == curPlayerZone)
            setThinBorderShown(row.curBorder, isCurZone)
            if row.curGlow then
                row.curGlow:SetShown(isCurZone and not item.selected)
            end

            local cross = (item.kind == "zone" and ns.GetCrossTerritoryKind) and ns.GetCrossTerritoryKind(item.territory, vf) or nil
            if row.territoryBg then
                if cross == "Alliance" then
                    row.territoryBg:SetColorTexture(0.18, 0.52, 0.96, 0.12)
                    row.territoryBg:Show()
                elseif cross == "Horde" then
                    row.territoryBg:SetColorTexture(0.90, 0.24, 0.22, 0.12)
                    row.territoryBg:Show()
                else
                    row.territoryBg:Hide()
                end
            end

            if item.kind == "zone" then
                row.left:SetPoint("LEFT", 14, 0)
                local mark = item.isDone and (ns.CHECK_SMALL .. " ") or (ns.ICON_DOT .. " ")
                local col = item.selected and "|cffffea70"
                    or (item.isDone and "|cff88ff99")
                    or (cross == "Alliance" and "|cff9ecbff")
                    or (cross == "Horde" and "|cffffb3b3")
                    or "|cffffffff"
                row.left:SetText(mark .. col .. item.label .. "|r")
                row.right:SetText("|cffcccccc" .. (item.right or "") .. "|r")
            elseif item.kind == "cat" then
                row.left:SetPoint("LEFT", 6, 0)
                row.left:SetText("|cffffd100" .. item.label .. "|r")
                row.right:SetText("|cff999999" .. (item.right or "") .. "|r")
            else
                row.left:SetPoint("LEFT", 6, 0)
                local col = item.selected and "|cffffea70" or "|cff00d8ff"
                row.left:SetText(col .. item.label .. "|r")
                row.right:SetText("|cffffffff" .. (item.right or "") .. "|r")
            end
        end
    end
end

-- ------------------------------------------------------------------ Hauptfenster rechts: Übersicht (+ Globale Suche) & Gebiet
local function updateGlobalSearchRows()
    if not globalScroll then return end
    FauxScrollFrame_Update(globalScroll, #globalRowsData, GLOBAL_NUM_ROWS, GLOBAL_ROW_H)
    local offset = FauxScrollFrame_GetOffset(globalScroll)
    local vf = ns.GetViewFaction()

    for i = 1, GLOBAL_NUM_ROWS do
        local r = globalRowsUI[i]
        local d = globalRowsData[i + offset]
        if not d then
            r:Hide()
        else
            r.data = d
            r:Show()
            local q = d.quest
            local isDone = ns.IsStatusDone(d.status)
            local col = isDone and "|cff80e88f" or (d.status == "active" and "|cffffe066" or "|cffffffff")
            r.left:SetText(string.format("%s |cff999999[%d]|r %s%s|r%s",
                statusIcon(d.status), q.level or 0, col, q.name, questTagSuffix(q, vf)))
            r.right:SetText("|cff9ecbff" .. tostring(q.zoneName or "-") .. "|r")
        end
    end
end

local function refreshSummaryPage(summary)
    local isHorde = (summary.faction == "Horde")
    local facName = isHorde and "Horde" or "Allianz"
    local profileTag = ""
    if summary.faction == ns.playerFaction then
        local pName = (ns.GetPlayerDisplayName and ns.GetPlayerDisplayName()) or (UnitName and UnitName("player")) or ""
        if pName ~= "" then
            profileTag = " · " .. pName
        end
    end

    sumHeroIcon:SetTexture(ns.TROPHY_ICON)
    if summary.done >= summary.total and summary.total > 0 then
        sumHeroIcon:SetDesaturated(false)
        sumHeroTitle:SetText(ns.GOLD .. "Meister der Lehren von WoW Forever (" .. facName .. profileTag .. ") - 100%!|r")
    else
        sumHeroIcon:SetDesaturated(true)
        sumHeroTitle:SetText("Quest-Erfolge in WoW Forever (" .. (isHorde and ns.HORDE_HEX or ns.ALLIANCE_HEX) .. facName .. "|r" .. profileTag .. ")")
    end
    sumHeroSub:SetText(string.format(
        "|cffffffff%d / %d|r Quests erledigt (%s)  ·  |cff33ff66%d / %d|r Gebiete auf 100%%  ·  Noch |cffffaa44%d|r offen",
        summary.done, summary.total, ns.FormatPercent(summary.done, summary.total),
        summary.zonesComplete, summary.zonesTotal, summary.missing
    ))

    local gNorm = ns.norm(globalSearchTxt)
    local isSearching = (#gNorm >= 2) or (tonumber(gNorm) ~= nil)

    if isSearching and globalBox then
        for j = 1, #sumBars do sumBars[j]:Hide() end
        if sumZoneBox then sumZoneBox:Hide() end
        globalBox:Show()
        wipe(globalRowsData)
        local comp = ns.GetCompletionTable(summary.faction)
        for i = 1, #ns.questList do
            local q = ns.questList[i]
            if (not q.isDungeon) and ns.IsQuestIncludedForFaction(q, summary.faction) then
                local hit = q.normName:find(gNorm, 1, true)
                    or tostring(q.id) == gNorm
                    or ns.norm(q.zoneName or ""):find(gNorm, 1, true)
                if not hit and q.starterNpcId then
                    local nName = ns.GetNpcName and ns.GetNpcName(q.starterNpcId)
                    if nName and ns.norm(nName):find(gNorm, 1, true) then hit = true end
                end
                if hit then
                    globalRowsData[#globalRowsData + 1] = {
                        quest  = q,
                        status = ns.GetQuestStatus(q, summary.faction, comp),
                    }
                    if #globalRowsData >= 150 then break end
                end
            end
        end
        updateGlobalSearchRows()
        return
    elseif globalBox then
        globalBox:Hide()
    end

    local idx = 0
    for _, cRec in ipairs(ns.categories) do
        local cs = summary.byCat[cRec.id]
        if cs and cs.total > 0 and idx < #sumBars then
            idx = idx + 1
            local sb = sumBars[idx]
            sb.catId = cRec.id
            sb.firstZoneId = cRec.zones[1] and cRec.zones[1].id or nil
            sb:Show()
            sb.title:SetText(string.format("%s  |cff999999(%d/%d Gebiete 100%%)|r", cRec.name, cs.zonesComplete, cs.zonesTotal))
            sb.bar:SetMinMaxValues(0, math.max(1, cs.total))
            sb.bar:SetValue(cs.done)
            if cs.done >= cs.total then
                setBoxBackdrop(sb, 0.13, 0.12, 0.05, 0.85, 0.85, 0.70, 0.22)
                sb.bar:SetStatusBarColor(0.18, 0.76, 0.30)
            elseif isHorde then
                setBoxBackdrop(sb, 0.07, 0.08, 0.10, 0.80, 0.44, 0.40, 0.38)
                sb.bar:SetStatusBarColor(0.82, 0.24, 0.22)
            else
                setBoxBackdrop(sb, 0.07, 0.08, 0.10, 0.80, 0.38, 0.44, 0.52)
                sb.bar:SetStatusBarColor(0.22, 0.54, 0.90)
            end
            sb.barText:SetText(string.format("%d / %d  (%s)", cs.done, cs.total, ns.FormatPercent(cs.done, cs.total)))
        end
    end
    for j = idx + 1, #sumBars do
        sumBars[j]:Hide()
    end

    -- Einzelne Gebiets-Balken untereinander (scrollbare Liste unter den Kontinent-Balken)
    if sumZoneBox and sumZoneScroll then
        local onlyOpen = (DinoQuestfortschrittDB and DinoQuestfortschrittDB.ui and DinoQuestfortschrittDB.ui.navSort == "open")
        wipe(sumZoneData)
        for _, cRec in ipairs(ns.categories) do
            for _, zRec in ipairs(cRec.zones or {}) do
                local zs = summary.byZone[zRec.id]
                if zs and zs.total > 0 and not (onlyOpen and zs.done >= zs.total) then
                    sumZoneData[#sumZoneData + 1] = {
                        id    = zRec.id,
                        name  = zRec.name or ("Gebiet #" .. tostring(zRec.id)),
                        done  = zs.done,
                        total = zs.total,
                        pct   = (zs.done * 100) / math.max(1, zs.total),
                    }
                end
            end
        end
        table.sort(sumZoneData, function(a, b)
            local fa = (a.done >= a.total) and 1 or 0
            local fb = (b.done >= b.total) and 1 or 0
            if fa ~= fb then return fa < fb end
            if a.pct ~= b.pct then return a.pct > b.pct end
            return a.name < b.name
        end)

        sumZoneBox:ClearAllPoints()
        sumZoneBox:SetPoint("TOPLEFT", 0, -88 - (idx * 44) - 2)
        sumZoneBox:SetPoint("BOTTOMRIGHT", 0, 0)
        sumZoneBox:Show()

        local child = sumZoneScroll.content
        local rowW = math.max(200, (sumZoneBox:GetWidth() or 460) - 30)
        child:SetSize(rowW, math.max(#sumZoneData * SUM_ZONE_ROW_H, 10))
        for i = 1, #sumZoneData do
            local d = sumZoneData[i]
            local row = sumZoneRowsUI[i]
            if not row then
                row = CreateFrame("Button", nil, child)
                row:SetHeight(SUM_ZONE_ROW_H - 2)
                row:RegisterForClicks("LeftButtonUp")

                local bg = CreateFrame("Frame", nil, row, BACKDROP)
                bg:SetAllPoints()
                setBoxBackdrop(bg, 0.03, 0.03, 0.05, 0.85, 0.30, 0.30, 0.32)
                row.bg = bg

                local bar = CreateFrame("StatusBar", nil, bg)
                bar:SetPoint("TOPLEFT", 2, -2)
                bar:SetPoint("BOTTOMRIGHT", -2, 2)
                bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
                addBarSheen(bar)
                row.bar = bar

                local left = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                left:SetPoint("LEFT", 6, 0)
                left:SetJustifyH("LEFT")
                row.left = left

                local right = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                right:SetPoint("RIGHT", -6, 0)
                right:SetJustifyH("RIGHT")
                row.right = right

                local hl = row:CreateTexture(nil, "HIGHLIGHT")
                hl:SetAllPoints()
                hl:SetColorTexture(1, 0.85, 0.40, 0.12)

                row:SetScript("OnClick", function(self)
                    if self.zoneId then ns.JumpToZone(self.zoneId, true) end
                end)
                sumZoneRowsUI[i] = row
            end
            row.zoneId = d.id
            row:SetSize(rowW, SUM_ZONE_ROW_H - 2)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -(i - 1) * SUM_ZONE_ROW_H)
            row.bar:SetMinMaxValues(0, math.max(1, d.total))
            row.bar:SetValue(d.done)
            if d.done >= d.total then
                row.bar:SetStatusBarColor(0.18, 0.76, 0.30)
                setBoxBackdrop(row.bg, 0.12, 0.11, 0.05, 0.85, 0.80, 0.65, 0.22)
            elseif isHorde then
                row.bar:SetStatusBarColor(0.78, 0.22, 0.20)
                setBoxBackdrop(row.bg, 0.03, 0.03, 0.05, 0.85, 0.34, 0.30, 0.30)
            else
                row.bar:SetStatusBarColor(0.20, 0.50, 0.86)
                setBoxBackdrop(row.bg, 0.03, 0.03, 0.05, 0.85, 0.30, 0.34, 0.42)
            end
            row.left:SetText(d.name)
            row.right:SetText(string.format("%d / %d (%s)", d.done, d.total, ns.FormatPercent(d.done, d.total)))
            row:Show()
        end
        for j = #sumZoneData + 1, #sumZoneRowsUI do
            sumZoneRowsUI[j]:Hide()
        end
    end
end

local function updateQuestRows()
    if not questScroll then return end
    FauxScrollFrame_Update(questScroll, #questRowsData, QUEST_NUM_ROWS, QUEST_ROW_H)
    local offset = FauxScrollFrame_GetOffset(questScroll)
    local vf = ns.GetViewFaction()

    for i = 1, QUEST_NUM_ROWS do
        local r = questRowsUI[i]
        local d = questRowsData[i + offset]
        if not d then
            r:Hide()
        else
            r.data = d
            r:Show()
            local q = d.quest
            local isDone = ns.IsStatusDone(d.status)
            local cross = ns.GetCrossTerritoryKind and ns.GetCrossTerritoryKind(q.zoneTerritory, vf) or nil

            if r.territoryBg and r.territoryBar then
                if cross == "Alliance" then
                    r.territoryBg:SetColorTexture(0.18, 0.52, 0.96, 0.16)
                    r.territoryBg:Show()
                    r.territoryBar:SetColorTexture(0.35, 0.72, 1.00, 0.85)
                    r.territoryBar:Show()
                elseif cross == "Horde" then
                    r.territoryBg:SetColorTexture(0.90, 0.24, 0.22, 0.16)
                    r.territoryBg:Show()
                    r.territoryBar:SetColorTexture(1.00, 0.38, 0.35, 0.85)
                    r.territoryBar:Show()
                else
                    r.territoryBg:Hide()
                    r.territoryBar:Hide()
                end
            end

            local col = isDone and "|cff80e88f"
                or (d.status == "active" and "|cffffe066")
                or (cross == "Alliance" and "|cff9ecbff")
                or (cross == "Horde" and "|cffffb3b3")
                or "|cffffffff"
            local preTag = (d.missingPre and not isDone) and " |cffff9933[Vorquest]|r" or ""
            r.left:SetText(string.format("%s |cff999999[%d]|r %s%s|r%s%s",
                statusIcon(d.status), q.level or 0, col, q.name, preTag, questTagSuffix(q, vf)))
            if d.starter and d.starter ~= "" then
                r.right:SetText("|cff9d9d9d" .. d.starter .. "|r")
            else
                r.right:SetText("|cff8a829eSpeziell (Wowhead)|r")
            end
        end
    end
end

local function refreshZonePage(summary)
    local db = DinoQuestfortschrittDB
    local selId = db.ui.selectedZone
    if not selId or not summary.byZone[selId] or summary.byZone[selId].total == 0 then
        local cz = ns.GetPlayerZoneId()
        if cz and summary.byZone[cz] and summary.byZone[cz].total > 0 then
            selId = cz
        else
            for _, cRec in ipairs(ns.categories) do
                for _, zRec in ipairs(cRec.zones) do
                    if summary.byZone[zRec.id] and summary.byZone[zRec.id].total > 0 then
                        selId = zRec.id
                        break
                    end
                end
                if selId then break end
            end
        end
        db.ui.selectedZone = selId
    end

    local zRec = selId and ns.zones[selId]
    local zs   = selId and summary.byZone[selId]
    local qFilter   = db.ui.questFilter or "missing"
    local onlyLvl   = db.ui.onlyReachableLevel and true or false
    local playerLvl = (UnitLevel and UnitLevel("player")) or 60
    local qNorm     = ns.norm(questSearchTxt)

    for k, b in pairs(questFilterBtns) do
        if k == qFilter then b:LockHighlight() else b:UnlockHighlight() end
    end
    if levelFilterBtn then
        if onlyLvl then levelFilterBtn:LockHighlight() else levelFilterBtn:UnlockHighlight() end
    end

    wipe(questRowsData)
    if not zRec or not zs then
        zoneAchTitle:SetText("Kein Gebiet ausgewählt")
        zoneAchSub:SetText("")
        zoneAchPct:SetText("0%")
        updateQuestRows()
        return
    end

    local is100 = (zs.done >= zs.total)
    zoneAchTitle:SetText(zRec.name)
    zoneAchPct:SetText(ns.FormatPercent(zs.done, zs.total))

    if is100 then
        setBoxBackdrop(zoneAchFrame, 0.16, 0.14, 0.05, 0.90, 0.95, 0.78, 0.20)
        zoneAchIcon:SetDesaturated(false)
        zoneAchPct:SetTextColor(0.25, 1.0, 0.40)
        zoneAchSub:SetText(string.format("%s100%% abgeschlossen! Alle %d Quests erledigt.|r", ns.GREEN, zs.total))
    else
        setBoxBackdrop(zoneAchFrame, 0.08, 0.09, 0.12, 0.85, 0.48, 0.48, 0.48)
        zoneAchIcon:SetDesaturated(true)
        zoneAchPct:SetTextColor(1, 0.82, 0)
        zoneAchSub:SetText(string.format(
            "|cffffffff%d / %d|r erledigt  ·  Noch |cffffaa44%d|r Quests fehlen bis 100%%",
            zs.done, zs.total, zs.missing
        ))
    end

    local comp = ns.GetCompletionTable(summary.faction)
    for _, q in ipairs(zRec.quests) do
        if ns.IsQuestIncludedForFaction(q, summary.faction) then
            local st = ns.GetQuestStatus(q, summary.faction, comp)
            local isDone = ns.IsStatusDone(st)
            if (qFilter == "all")
                or (qFilter == "missing" and not isDone)
                or (qFilter == "completed" and isDone)
            then
                if (not onlyLvl) or ((q.reqLevel or 0) <= playerLvl) then
                    if qNorm == "" or q.normName:find(qNorm, 1, true) or tostring(q.id) == qNorm then
                        local missPre = (not isDone and ns.GetFirstMissingPreQuest) and ns.GetFirstMissingPreQuest(q, summary.faction, comp) or nil
                        questRowsData[#questRowsData + 1] = {
                            quest      = q,
                            status     = st,
                            starter    = ns.GetQuestStarterText(q),
                            missingPre = missPre,
                        }
                    end
                end
            end
        end
    end

    updateQuestRows()
end

-- ------------------------------------------------------------------ Extra-Fenster 1: Quest-Drops
local function updateDropRows()
    if not dropScroll then return end
    FauxScrollFrame_Update(dropScroll, #dropRowsData, DROP_NUM_ROWS, DROP_ROW_H)
    local offset = FauxScrollFrame_GetOffset(dropScroll)
    local vf = ns.GetViewFaction()

    for i = 1, DROP_NUM_ROWS do
        local r = dropRowsUI[i]
        local d = dropRowsData[i + offset]
        if not d then
            r:Hide()
        else
            r.data = d
            r:Show()
            local dRec = d.drop
            local q = dRec.quest
            local cross = ns.GetCrossTerritoryKind and ns.GetCrossTerritoryKind(q.zoneTerritory, vf) or nil
            if r.territoryBg then
                if cross == "Alliance" then
                    r.territoryBg:SetColorTexture(0.18, 0.52, 0.96, 0.14)
                    r.territoryBg:Show()
                elseif cross == "Horde" then
                    r.territoryBg:SetColorTexture(0.90, 0.24, 0.22, 0.14)
                    r.territoryBg:Show()
                else
                    r.territoryBg:Hide()
                end
            end
            r.icon:SetTexture(ns.GetItemIconSafe(dRec.itemId))
            local tag = (dRec.kind == "starter") and "|cffffd100[Start]|r" or "|cff66ccff[Ziel]|r"
            local col = ns.IsStatusDone(d.status) and "|cff80e88f"
                or (cross == "Alliance" and "|cff9ecbff")
                or (cross == "Horde" and "|cffffb3b3")
                or "|cffffffff"
            r.left:SetText(string.format("%s %s%s|r %s |cff999999- %s (%s)|r",
                statusIcon(d.status), col, dRec.itemName, tag, q.name, q.zoneName or "-"))

            local src = dRec.bestSourceName or ""
            if dRec.bestRate and dRec.bestRate > 0 then
                src = src .. (src ~= "" and " · " or "") .. string.format("|cff33ff66%.1f%%|r", dRec.bestRate)
            end
            r.right:SetText(src)
        end
    end
end

local function refreshDropsWindow()
    if not dropsFrame or not dropsFrame:IsShown() or not DinoQuestfortschrittDB then return end
    if not ns.scannerReady then
        if dropCountText then dropCountText:SetText("Questie-Datenbank lädt...") end
        return
    end

    local db = DinoQuestfortschrittDB
    local vf = ns.GetViewFaction()
    local dMode   = db.ui.dropMode or "starter"
    local dFilter = db.ui.dropFilter or "missing"
    local qNorm   = ns.norm(dropSearchTxt)
    local comp    = ns.GetCompletionTable(vf)

    for k, b in pairs(dropModeBtns) do
        if k == dMode then b:LockHighlight() else b:UnlockHighlight() end
    end
    for k, b in pairs(dropStatBtns) do
        if k == dFilter then b:LockHighlight() else b:UnlockHighlight() end
    end

    wipe(dropRowsData)
    for i = 1, #ns.drops do
        local dRec = ns.drops[i]
        local q = dRec.quest
        local dropAllowed = ns.IsDropIncludedForFaction and ns.IsDropIncludedForFaction(dRec, vf) or ns.IsQuestIncludedForFaction(q, vf)
        if (dMode == "all" or dRec.kind == dMode) and dropAllowed then
            local st = ns.GetQuestStatus(q, vf, comp)
            local isDone = ns.IsStatusDone(st)
            if (dFilter == "all")
                or (dFilter == "missing" and not isDone)
                or (dFilter == "completed" and isDone)
            then
                if qNorm == "" or dRec.normSearch:find(qNorm, 1, true) then
                    dropRowsData[#dropRowsData + 1] = { drop = dRec, status = st }
                end
            end
        end
    end

    if dropCountText then
        dropCountText:SetText(string.format("%s · %d Quest-Drops angezeigt", ns.GetFactionLabel(vf), #dropRowsData))
    end
    updateDropRows()
end

-- ------------------------------------------------------------------ Weltkarten-Startpin: Deutliches LILA "S" über allen Kartenebenen + Multi-Quest-Tooltip
local mapPinAnchor = nil

local function ensureWorldMapPin()
    if mapPin then return mapPin end
    if not WorldMapFrame then return nil end
    local canvas = (type(WorldMapFrame.GetCanvas) == "function" and WorldMapFrame:GetCanvas())
        or (WorldMapFrame.ScrollContainer and WorldMapFrame.ScrollContainer.Child)
    if not canvas then return nil end

    -- 1x1 Anker direkt auf dem Karten-Canvas (wandert exakt beim Zoomen & Verschieben mit)
    mapPinAnchor = CreateFrame("Frame", nil, canvas)
    mapPinAnchor:SetSize(1, 1)

    -- Sichtbares LILA "S"-Symbol auf WorldMapFrame-Ebene (wird niemals von Gebietsnamen wie HIMMELSSCHAUERPLATEAU verdeckt oder verkleinert!)
    local host = WorldMapFrame.ScrollContainer or WorldMapFrame
    local pin = CreateFrame("Button", "DinoQuestfortschrittMapPin", host)
    pin:SetSize(32, 32)
    pin:EnableMouse(true)
    pin:RegisterForClicks("LeftButtonUp", "RightButtonUp")

    -- Leuchtender lila Puls-Schein
    local glow = pin:CreateTexture(nil, "BACKGROUND")
    glow:SetSize(50, 50)
    glow:SetPoint("CENTER")
    glow:SetTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    glow:SetBlendMode("ADD")
    glow:SetVertexColor(0.82, 0.25, 1.00, 0.95)
    pin.glow = glow

    -- Heller lila Außenring
    local outerRing = pin:CreateTexture(nil, "BORDER")
    outerRing:SetSize(30, 30)
    outerRing:SetPoint("CENTER")
    outerRing:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    outerRing:SetVertexColor(0.88, 0.42, 1.00, 1.00)

    -- Kräftiger dunkellila Innenkreis
    local innerDisc = pin:CreateTexture(nil, "ARTWORK")
    innerDisc:SetSize(24, 24)
    innerDisc:SetPoint("CENTER")
    innerDisc:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    innerDisc:SetVertexColor(0.36, 0.06, 0.58, 0.98)

    -- Deutliches weiß-lila "S" mit kräftiger Kontur in der Mitte
    local dText = pin:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    local fFace = dText:GetFont()
    if fFace then
        dText:SetFont(fFace, 16, "THICKOUTLINE")
    end
    dText:SetPoint("CENTER", 0, 0)
    dText:SetText("|cfff7e6ffS|r")
    pin.dText = dText

    pin:SetScript("OnEnter", function(self)
        if not self.info then return end
        local inf = self.info
        local vf  = ns.GetViewFaction()
        local comp = ns.GetCompletionTable(vf)

        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if self.isBookTurnIn then
            GameTooltip:AddDoubleLine(
                "|cff33ff66Bücherei-Abgabe [B]|r",
                inf.x and inf.y and string.format("|cff33ff66%s (%.1f, %.1f)|r", tostring(inf.zoneName or ""), inf.x, inf.y) or tostring(inf.zoneName or "")
            )
            GameTooltip:AddDoubleLine(
                "Abgabe-NPC:",
                "|cffffd100" .. tostring(inf.giverName or "-") .. "|r",
                0.8, 0.8, 0.8
            )
            if self.quest then
                local st = ns.GetQuestStatus(self.quest, vf, comp)
                local stLabel = (st == "completed" and (ns.GREEN .. "Erledigt|r"))
                    or (self.bookInBag and "|cff33ff66Im Inventar - bereit zur Abgabe!|r")
                    or (st == "active" and "|cffffe066Im Log|r")
                    or (ns.RED .. "Offen|r")
                GameTooltip:AddLine(" ")
                GameTooltip:AddDoubleLine(
                    string.format("|cff999999[%d]|r |cffffffff%s|r", self.quest.level or 0, self.quest.name or "Quest"),
                    stLabel
                )
            end
            if type(self.inBagBooks) == "table" and #self.inBagBooks > 0 then
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine(string.format("Bücher in deinen Taschen (%d):", #self.inBagBooks), 0.35, 1, 0.55)
                for i = 1, math.min(#self.inBagBooks, 10) do
                    local bq = self.inBagBooks[i]
                    GameTooltip:AddLine(string.format("  |cff33ff66- [%d] %s|r", bq.level or 0, bq.name or "Buch"))
                end
                if #self.inBagBooks > 10 then
                    GameTooltip:AddLine(string.format("  ... +%d weitere Bücher", #self.inBagBooks - 10), 0.7, 0.7, 0.7)
                end
            end
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("Rechtsklick: Markierung [B] ausblenden", 0.75, 0.85, 1)
            GameTooltip:Show()
            return
        end

        if not self.quest then return end
        GameTooltip:AddDoubleLine(
            "|cffd980ffDungeon-Queststart [S]|r",
            inf.x and inf.y and string.format("|cff33ff66%s (%.1f, %.1f)|r", tostring(inf.zoneName or ""), inf.x, inf.y) or tostring(inf.zoneName or "")
        )
        GameTooltip:AddDoubleLine(
            inf.inDungeon and "Im Dungeon (Eingang hier):" or "Questgeber / Ort:",
            "|cffffd100" .. tostring(inf.giverName or "-") .. "|r",
            0.8, 0.8, 0.8
        )
        if self.isPreQuestFor then
            GameTooltip:AddLine("|cffffaa44Start der Vorquest-Reihe für: " .. self.isPreQuestFor .. "|r")
        end

        local spotQuests = (ns.GetQuestsAtMapSpot and ns.GetQuestsAtMapSpot(inf, vf, self.quest)) or { self.quest }
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(string.format("Quests an diesem Punkt (%d):", #spotQuests), 1, 0.82, 0)
        for i = 1, math.min(#spotQuests, 10) do
            local sq = spotQuests[i]
            local st = ns.GetQuestStatus(sq, vf, comp)
            local stLabel = (st == "completed" and (ns.GREEN .. "Erledigt|r"))
                or (st == "manual_completed" and (ns.CYAN .. "Manuell|r"))
                or (st == "alt_completed" and (ns.CYAN .. "Alternativ|r"))
                or (st == "active" and "|cffffe066Im Log|r")
                or (ns.RED .. "Offen|r")
            local dLabel = (sq.catId == 9 and sq.zoneName) and (" |cff9d9d9d- " .. sq.zoneName .. "|r") or ""
            local isPrimary = (sq.id == self.quest.id)
            local qColor = isPrimary and "|cfff0b3ff" or "|cffffffff"
            GameTooltip:AddDoubleLine(
                string.format("  %s |cff999999[%d]|r %s%s|r%s", statusIcon(st), sq.level or 0, qColor, sq.name or "Quest", dLabel),
                stLabel
            )
        end
        if #spotQuests > 10 then
            GameTooltip:AddLine(string.format("  ... +%d weitere Quests", #spotQuests - 10), 0.7, 0.7, 0.7)
        end

        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Shift-Klick: Quest verlinken · Rechtsklick: Lila S ausblenden", 0.75, 0.85, 1)
        GameTooltip:Show()
    end)
    pin:SetScript("OnLeave", GameTooltip_Hide)
    pin:SetScript("OnClick", function(self, btn)
        if btn == "RightButton" then
            self.active = false
            activePinnedQuestId = nil
            self:Hide()
            if dungeonsFrame and dungeonsFrame:IsShown() then
                ns.RefreshUI()
            end
        elseif IsModifiedClick("CHATLINK") and self.quest then
            ns.TryInsertQuestLink(self.quest.id, self.quest.name, self.quest.level)
        end
    end)

    mapPinWatcher = CreateFrame("Frame", nil, WorldMapFrame)
    mapPinWatcher.elapsed = 0
    mapPinWatcher:SetScript("OnUpdate", function(self, dt)
        if not pin.active or not WorldMapFrame:IsShown() then
            if pin:IsShown() then pin:Hide() end
            return
        end
        local curMap = type(WorldMapFrame.GetMapID) == "function" and WorldMapFrame:GetMapID() or nil
        if curMap ~= pin.uiMapId then
            if pin:IsShown() then pin:Hide() end
            return
        end
        local c = (type(WorldMapFrame.GetCanvas) == "function" and WorldMapFrame:GetCanvas()) or canvas
        local cw, ch = c:GetWidth(), c:GetHeight()
        if not cw or not ch or cw <= 0 or ch <= 0 then return end

        if mapPinAnchor:GetParent() ~= c then mapPinAnchor:SetParent(c) end
        mapPinAnchor:ClearAllPoints()
        mapPinAnchor:SetPoint("CENTER", c, "TOPLEFT", (pin.x / 100) * cw, -(pin.y / 100) * ch)

        -- Prüfen, ob der Punkt im sichtbaren Kartenausschnitt liegt (bei reingezoomter Karte)
        local sc = WorldMapFrame.ScrollContainer
        if sc and sc.GetLeft and mapPinAnchor.GetCenter then
            local ax, ay = mapPinAnchor:GetCenter()
            local aScale = mapPinAnchor:GetEffectiveScale() or 1
            local sScale = sc:GetEffectiveScale() or 1
            if ax and ay and sc:GetLeft() and sc:GetRight() and sc:GetTop() and sc:GetBottom() then
                local px, py = (ax * aScale) / sScale, (ay * aScale) / sScale
                if px < sc:GetLeft() or px > sc:GetRight() or py < sc:GetBottom() or py > sc:GetTop() then
                    if pin:IsShown() then pin:Hide() end
                    return
                end
            end
        end

        -- Über allen Kartentexten (wie HIMMELSSCHAUERPLATEAU), aber unter unserem Dungeon-Quests-Fenster (FULLSCREEN_DIALOG) halten!
        local wmStrata = WorldMapFrame:GetFrameStrata() or "HIGH"
        local pinStrata = (wmStrata == "FULLSCREEN" or wmStrata == "FULLSCREEN_DIALOG") and "FULLSCREEN" or "DIALOG"
        local topLvl = (WorldMapFrame:GetFrameLevel() or 500) + 2800
        if sc and sc.GetFrameLevel then
            topLvl = math.max(topLvl, (sc:GetFrameLevel() or 500) + 2800)
        end
        pin:SetFrameStrata(pinStrata)
        pin:SetFrameLevel(math.min(9900, topLvl))
        pin:ClearAllPoints()
        pin:SetPoint("CENTER", mapPinAnchor, "CENTER", 0, 0)
        if not pin:IsShown() then pin:Show() end

        self.elapsed = (self.elapsed or 0) + (dt or 0.016)
        local pulse = 0.5 + 0.5 * math.sin(self.elapsed * 4.5)
        local gSize = 42 + pulse * 16
        pin.glow:SetSize(gSize, gSize)
        pin.glow:SetAlpha(0.55 + pulse * 0.42)
    end)

    -- Beim Schließen / Wegklicken der Weltkarte verschwindet das lila S automatisch wieder
    if WorldMapFrame and WorldMapFrame.HookScript then
        WorldMapFrame:HookScript("OnHide", function()
            if pin.active then
                pin.active = false
                activePinnedQuestId = nil
                pin:Hide()
                if dungeonsFrame and dungeonsFrame:IsShown() then
                    ns.RefreshUI()
                end
            end
        end)
    end

    pin:Hide()
    mapPin = pin
    return pin
end

function ns.ShowQuestStartOnMap(q, faction, preferMissingPreQuest)
    if not q then return end
    faction = faction or ns.GetViewFaction()
    local targetQ = q
    local isPreFor = nil

    if preferMissingPreQuest and ns.GetFirstMissingPreQuest then
        local preQ = ns.GetFirstMissingPreQuest(q, faction)
        if preQ then
            targetQ = preQ
            isPreFor = q.name
        end
    end

    local info = ns.GetQuestStartMapInfo and ns.GetQuestStartMapInfo(targetQ, faction)
    if not info or not info.uiMapId then
        local url = string.format("https://www.wowhead.com/forever/quest=%d", targetQ.id or 0)
        ns.Print(string.format("Für '%s' (#%d) konnte kein Kartenpunkt gefunden werden - Wowhead: %s",
            tostring(targetQ.name or "Quest"), targetQ.id or 0, url))
        showWowheadCopyPopup(targetQ)
        return
    end

    -- Großes Hauptfenster ausblenden, falls offen, damit die Weltkarte frei sichtbar ist (Dungeon-Fenster bleibt rechts daneben offen!)
    if frame and frame:IsShown() then
        frame:Hide()
    end

    -- Taintfreies Öffnen der Weltkarte (kompatibel mit WoW Forever / 12.x C_Map.OpenWorldMap)
    if C_Map and C_Map.OpenWorldMap then
        if InCombatLockdown and InCombatLockdown() then
            ns.Print("Die Weltkarte kann während des Kampfes nicht automatisch umgeschaltet werden.")
            return
        end
        C_Map.OpenWorldMap(info.uiMapId)
    elseif WorldMapFrame then
        if not WorldMapFrame:IsShown() then
            if ShowUIPanel then ShowUIPanel(WorldMapFrame) else WorldMapFrame:Show() end
        end
        if WorldMapFrame.SetMapID then
            WorldMapFrame:SetMapID(info.uiMapId)
        end
    end

    local pin = ensureWorldMapPin()
    if pin then
        pin.quest          = targetQ
        pin.info           = info
        pin.uiMapId        = info.uiMapId
        pin.x              = info.x or 50
        pin.y              = info.y or 50
        pin.forDungeonName = (q.catId == 9) and q.zoneName or nil
        pin.isPreQuestFor  = isPreFor
        pin.isBookTurnIn   = nil
        pin.bookInBag      = nil
        pin.inBagBooks     = nil
        if pin.dText then pin.dText:SetText("|cfff7e6ffS|r") end
        pin.active         = true
        pin:Show()
    end

    activePinnedQuestId = q.id
    if dungeonsFrame and dungeonsFrame:IsShown() then
        -- Falls das Dungeon-Fenster noch mittig liegen würde, rechts neben der Karte halten (sofern nicht selbst gezogen)
        if not dungeonsFrame.userMoved then
            dungeonsFrame:ClearAllPoints()
            dungeonsFrame:SetPoint("RIGHT", UIParent, "RIGHT", -20, 0)
        end
        ns.RefreshUI()
    end
end

-- Zeigt den Abgabe-NPC der Bücherei (Unterstadt für Horde / Sturmwind für Allianz) als [B]-Punkt auf der Weltkarte
function ns.ShowBookTurnInOnMap(q, faction, inBag)
    faction = faction or ns.GetViewFaction()
    local info = ns.GetBookTurnInMapInfo and ns.GetBookTurnInMapInfo(q, faction)
    if not info or not info.uiMapId then
        ns.Print("Für den Bücherei-Abgabe-NPC konnte kein Kartenpunkt gefunden werden.")
        return
    end

    if frame and frame:IsShown() then
        frame:Hide()
    end
    if BK and BK.frame and BK.frame:IsShown() and not BK.frame.userMoved then
        BK.frame:ClearAllPoints()
        BK.frame:SetPoint("RIGHT", UIParent, "RIGHT", -20, 0)
    end

    if C_Map and C_Map.OpenWorldMap then
        if InCombatLockdown and InCombatLockdown() then
            ns.Print("Die Weltkarte kann während des Kampfes nicht automatisch umgeschaltet werden.")
            return
        end
        C_Map.OpenWorldMap(info.uiMapId)
    elseif WorldMapFrame then
        if not WorldMapFrame:IsShown() then
            if ShowUIPanel then ShowUIPanel(WorldMapFrame) else WorldMapFrame:Show() end
        end
        if WorldMapFrame.SetMapID then
            WorldMapFrame:SetMapID(info.uiMapId)
        end
    end

    local inBagList = nil
    if ns.books and ns.GetBagItemCountMap then
        local bagMap = ns.GetBagItemCountMap()
        local comp = ns.GetCompletionTable and ns.GetCompletionTable(faction)
        inBagList = {}
        for i = 1, #ns.books do
            local bq = ns.books[i]
            if (bq.faction == "Both" or bq.faction == faction) and type(bq.bookItemIds) == "table" then
                local st = ns.GetQuestStatus and ns.GetQuestStatus(bq, faction, comp) or "incomplete"
                if not ns.IsStatusDone(st) then
                    for k = 1, #bq.bookItemIds do
                        if (bagMap[bq.bookItemIds[k]] or 0) > 0 then
                            inBagList[#inBagList + 1] = bq
                            break
                        end
                    end
                end
            end
        end
    end

    local pin = ensureWorldMapPin()
    if pin then
        pin.quest          = q
        pin.info           = info
        pin.uiMapId        = info.uiMapId
        pin.x              = info.x or 50
        pin.y              = info.y or 50
        pin.forDungeonName = nil
        pin.isPreQuestFor  = nil
        pin.isBookTurnIn   = true
        pin.bookInBag      = inBag and true or false
        pin.inBagBooks     = inBagList
        if pin.dText then pin.dText:SetText("|cff33ff66B|r") end
        pin.active         = true
        pin:Show()
    end
    activePinnedQuestId = q and q.id or nil
end

-- ------------------------------------------------------------------ Extra-Fenster 3: Dungeon-Quests (sortiert + Klick zeigt Start auf Karte)
local function showDungeonQuestTooltip(owner, d, faction)
    if not d or not d.quest then return end
    local q = d.quest
    local comp = ns.GetCompletionTable(faction)

    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:AddDoubleLine(
        string.format("|cffffd100[%d] %s|r", q.level or 0, q.name),
        string.format("|cff888888#%d|r", q.id)
    )
    GameTooltip:AddDoubleLine("Dungeon:", "|cff66bbff" .. tostring(d.dungeonName or q.zoneName or "-") .. "|r", 0.8, 0.8, 0.8)

    local stTxt = (d.status == "completed" and (ns.GREEN .. "Erledigt (lt. Questie)|r"))
        or (d.status == "manual_completed" and (ns.CYAN .. "Manuell abgehakt|r"))
        or (d.status == "alt_completed" and (ns.CYAN .. "Als erledigt gewertet (Alternativpfad)|r"))
        or (d.status == "active" and (ns.GOLD .. "Aktuell in deinem Questlog!|r"))
        or (ns.RED .. "Noch offen|r")
    GameTooltip:AddDoubleLine("Questie-Status:", stTxt, 0.8, 0.8, 0.8)

    addRepRewardToTooltip(q)

    if d.startInfo and not hasNoStarterInfo(q) then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Wo beginnt diese Quest?", 1, 0.82, 0)
        if d.startInfo.inDungeon then
            GameTooltip:AddLine("  Startet direkt im Dungeon bei: |cffffffff" .. tostring(d.startInfo.giverName or "-") .. "|r", 0.9, 0.9, 0.9, true)
            GameTooltip:AddLine(string.format("  Dungeon-Eingang: |cff33ff66%s (%.1f, %.1f)|r",
                tostring(d.startInfo.zoneName or "-"), d.startInfo.x or 0, d.startInfo.y or 0), 0.9, 0.9, 0.9)
        else
            GameTooltip:AddLine(string.format("  |cff33ff66%s|r - |cffffffff%s|r |cffcccccc(%.1f, %.1f)|r",
                tostring(d.startInfo.zoneName or "-"), tostring(d.startInfo.giverName or "-"),
                d.startInfo.x or 0, d.startInfo.y or 0), 1, 1, 1, true)
        end
    else
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("|cffb89cffHinweis (Speziell - kein Questgeber in DB):|r", 1, 0.82, 0)
        GameTooltip:AddLine("  Für diese Quest ist kein genauer Startpunkt in der Datenbank hinterlegt. Am besten bei Wowhead nachschauen:", 0.90, 0.88, 1, true)
        GameTooltip:AddLine(string.format("  |cff66ccffwowhead.com/forever/quest=%d|r", q.id or 0), 0.7, 0.9, 1)
    end

    if d.missingPre then
        local pInfo = ns.GetQuestStartMapInfo and ns.GetQuestStartMapInfo(d.missingPre, faction)
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("|cffff9933Offene Vorquest (Start der Reihe):|r", 1, 0.82, 0)
        GameTooltip:AddLine(string.format("  %s [%d] %s (#%d)",
            ns.CROSS_SMALL, d.missingPre.level or 0, d.missingPre.name or "?", d.missingPre.id), 1, 0.85, 0.65)
        if pInfo and pInfo.summaryText then
            GameTooltip:AddLine("  Startet in: |cff88ddff" .. pInfo.summaryText .. "|r", 0.85, 0.9, 1, true)
        end
    else
        local pre = q.preSingle or q.preGroup
        if type(pre) == "table" and #pre > 0 then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("Vorquest:", 1, 0.82, 0)
            for i = 1, math.min(#pre, 3) do
                local pid = math.abs(pre[i])
                local pq = ns.quests[pid]
                local mark = comp[pid] and ns.CHECK_SMALL or ns.CROSS_SMALL
                GameTooltip:AddLine(string.format("  %s %s (#%d)", mark, pq and pq.name or ("Quest #" .. pid), pid), 0.85, 0.85, 0.85)
            end
        end
    end

    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Linksklick: Queststart auf der Weltkarte markieren", 0.40, 0.95, 1)
    if d.missingPre then
        GameTooltip:AddLine("Strg + Klick: Erste offene Vorquest auf der Karte markieren", 1, 0.75, 0.35)
    end
    if d.status ~= "completed" then
        GameTooltip:AddLine(
            d.status == "manual_completed" and "Rechtsklick: Manuelles Häkchen entfernen" or "Rechtsklick: Quest manuell abhaken",
            0.65, 1, 0.65
        )
    end
    GameTooltip:AddLine("Shift + Klick: Quest in den Chat verlinken", 0.65, 0.85, 1)
    GameTooltip:Show()
end

local function updateDungeonRows()
    if not dungScroll then return end
    FauxScrollFrame_Update(dungScroll, #dungRowsData, DUNG_NUM_ROWS, DUNG_ROW_H)
    local offset = FauxScrollFrame_GetOffset(dungScroll)

    for i = 1, DUNG_NUM_ROWS do
        local r = dungRowsUI[i]
        local d = dungRowsData[i + offset]
        if not d then
            r:Hide()
        else
            r.data = d
            r:Show()
            if d.kind == "header" then
                r.hdrBg:Show()
                r.pinBg:Hide()
                r.left:SetPoint("LEFT", 6, 0)
                local sign = d.collapsed and "[+] " or "[-] "
                local lvlTxt = (d.minLevel and d.maxLevel and d.maxLevel > 0)
                    and string.format(" |cffbbbbbb(Stufe %d-%d)|r", d.minLevel, d.maxLevel) or ""
                r.left:SetText("|cffffd100" .. sign .. d.name .. "|r" .. lvlTxt)

                local rCol = (d.done >= d.total and d.total > 0) and ns.GREEN or "|cffdddddd"
                local actTag = (d.activeCount and d.activeCount > 0)
                    and string.format("|cffffe066%d im Log|r · ", d.activeCount) or ""
                r.right:SetText(string.format("%s%s%d / %d (%s)|r",
                    actTag, rCol, d.done, d.total, ns.FormatPercent(d.done, d.total)))
            else
                r.hdrBg:Hide()
                local q = d.quest
                r.pinBg:SetShown(activePinnedQuestId ~= nil and q.id == activePinnedQuestId)
                r.left:SetPoint("LEFT", 14, 0)

                local isDone = ns.IsStatusDone(d.status)
                local col = isDone and "|cff80e88f" or (d.status == "active" and "|cffffe066" or "|cffffffff")
                local tags = {}
                if d.status == "active" then tags[#tags + 1] = "|cffffe066[Im Log]|r" end
                if d.missingPre and not isDone then tags[#tags + 1] = "|cffff9933[Vorquest]|r" end
                if hasNoStarterInfo(q) then tags[#tags + 1] = "|cffb89cff[Speziell]|r" end
                if q.starterItemId then tags[#tags + 1] = "|cffffd100[Drop]|r" end
                local suffix = (#tags > 0) and (" " .. table.concat(tags, " ")) or ""

                r.left:SetText(string.format("%s |cff999999[%d]|r %s%s|r%s",
                    statusIcon(d.status), q.level or 0, col, q.name, suffix))
                if hasNoStarterInfo(q) then
                    r.right:SetText("|cff8a829eSpeziell (Wowhead)|r")
                else
                    r.right:SetText("|cff9ecbff" .. (d.startText or "-") .. "|r")
                end
            end
        end
    end
end

local function refreshDungeonsWindow()
    if not dungeonsFrame or not dungeonsFrame:IsShown() or not DinoQuestfortschrittDB then return end
    if not ns.scannerReady then
        if dungCountText then dungCountText:SetText("Questie-Datenbank lädt...") end
        return
    end

    -- Aktives Questlog frisch abgleichen, damit [Im Log] immer 1:1 mit Questie übereinstimmt
    ns.ScanActiveQuestLog()

    local db = DinoQuestfortschrittDB
    local vf = ns.GetViewFaction()
    local dFilter = db.ui.dungeonFilter or "missing"
    local qNorm   = ns.norm(dungSearchTxt)
    local comp    = ns.GetCompletionTable(vf)

    for k, b in pairs(dungFilterBtns) do
        if k == dFilter then b:LockHighlight() else b:UnlockHighlight() end
    end

    wipe(dungRowsData)
    local totalAll, doneAll, activeAll, shownQuests = 0, 0, 0, 0

    for _, dRec in ipairs(ns.dungeons) do
        local dTotal, dDone, dActive = 0, 0, 0
        local matching = {}

        for _, q in ipairs(dRec.quests) do
            if ns.IsQuestIncludedForFaction(q, vf) then
                local st = ns.GetQuestStatus(q, vf, comp)
                local isDone = ns.IsStatusDone(st)
                local isAct  = (st == "active")
                dTotal = dTotal + 1
                totalAll = totalAll + 1
                if isDone then
                    dDone = dDone + 1
                    doneAll = doneAll + 1
                end
                if isAct then
                    dActive = dActive + 1
                    activeAll = activeAll + 1
                end

                if (dFilter == "all")
                    or (dFilter == "missing" and not isDone)
                    or (dFilter == "active" and isAct)
                    or (dFilter == "completed" and isDone)
                then
                    local sInfo = ns.GetQuestStartMapInfo and ns.GetQuestStartMapInfo(q, vf) or nil
                    local sTxt  = (sInfo and sInfo.summaryText) or ns.GetQuestStarterText(q)
                    local matchSearch = (qNorm == "")
                        or dRec.normName:find(qNorm, 1, true)
                        or q.normName:find(qNorm, 1, true)
                        or tostring(q.id) == qNorm
                        or (sTxt ~= "" and ns.norm(sTxt):find(qNorm, 1, true))

                    if matchSearch then
                        local missPre = (not isDone and ns.GetFirstMissingPreQuest) and ns.GetFirstMissingPreQuest(q, vf, comp) or nil
                        matching[#matching + 1] = {
                            kind        = "quest",
                            quest       = q,
                            dungeonId   = dRec.id,
                            dungeonName = dRec.name,
                            status      = st,
                            startInfo   = sInfo,
                            startText   = sTxt,
                            missingPre  = missPre,
                        }
                    end
                end
            end
        end

        if #matching > 0 then
            local isCollapsed = (qNorm == "") and dungCollapsed[dRec.id] and true or false
            dungRowsData[#dungRowsData + 1] = {
                kind        = "header",
                dungeonId   = dRec.id,
                name        = dRec.name,
                minLevel    = dRec.minLevel,
                maxLevel    = dRec.maxLevel,
                done        = dDone,
                total       = dTotal,
                activeCount = dActive,
                collapsed   = isCollapsed,
            }
            if not isCollapsed then
                for i = 1, #matching do
                    dungRowsData[#dungRowsData + 1] = matching[i]
                    shownQuests = shownQuests + 1
                end
            else
                shownQuests = shownQuests + #matching
            end
        end
    end

    if dungCountText then
        dungCountText:SetText(string.format(
            "%s · %d / %d Dungeon-Quests erledigt (%d im Log) · Klick auf eine Quest zeigt den Start auf der Karte",
            ns.GetFactionLabel(vf), doneAll, totalAll, activeAll
        ))
    end
    updateDungeonRows()
end

local function buildDungeonsWindow()
    if dungeonsFrame then return end

    dungeonsFrame = CreateFrame("Frame", "DinoQuestfortschrittDungeonsFrame", UIParent, BACKDROP)
    dungeonsFrame:SetSize(DUNG_W, DUNG_H)
    dungeonsFrame:SetPoint("RIGHT", UIParent, "RIGHT", -24, 0)
    dungeonsFrame:SetFrameStrata("FULLSCREEN_DIALOG")
    dungeonsFrame:EnableMouse(true)
    dungeonsFrame:SetMovable(true)
    dungeonsFrame:SetClampedToScreen(true)
    dungeonsFrame:RegisterForDrag("LeftButton")
    dungeonsFrame:SetScript("OnDragStart", dungeonsFrame.StartMoving)
    dungeonsFrame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        self.userMoved = true
    end)
    dungeonsFrame:SetScript("OnShow", refreshDungeonsWindow)
    setDialogBackdrop(dungeonsFrame)
    tinsert(UISpecialFrames, "DinoQuestfortschrittDungeonsFrame")

    local closeBtn = CreateFrame("Button", nil, dungeonsFrame, "UIPanelCloseButton")
    closeBtn:SetPoint("TOPRIGHT", -5, -5)

    local hdr = dungeonsFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    hdr:SetPoint("TOPLEFT", 18, -16)
    hdr:SetText(ns.ICON_DUNGEON .. " Dungeon-Quests & Startpunkte (WoW Forever)")

    local function setDgF(mode)
        DinoQuestfortschrittDB.ui.dungeonFilter = mode
        resetScroll(dungScroll)
        refreshDungeonsWindow()
    end

    local bMiss = makeBtn(dungeonsFrame, "Offen " .. ns.CROSS_SMALL, 76, 21)
    bMiss:SetPoint("TOPLEFT", 16, -44)
    bMiss:SetScript("OnClick", function() setDgF("missing") end)

    local bAct = makeBtn(dungeonsFrame, "Im Log " .. ns.ACTIVE_ICON, 80, 21)
    bAct:SetPoint("LEFT", bMiss, "RIGHT", 4, 0)
    bAct:SetScript("OnClick", function() setDgF("active") end)

    local bAll = makeBtn(dungeonsFrame, "Alle", 54, 21)
    bAll:SetPoint("LEFT", bAct, "RIGHT", 4, 0)
    bAll:SetScript("OnClick", function() setDgF("all") end)

    local bDone = makeBtn(dungeonsFrame, "Erledigt " .. ns.CHECK_SMALL, 86, 21)
    bDone:SetPoint("LEFT", bAll, "RIGHT", 4, 0)
    bDone:SetScript("OnClick", function() setDgF("completed") end)

    dungFilterBtns.missing, dungFilterBtns.active, dungFilterBtns.all, dungFilterBtns.completed = bMiss, bAct, bAll, bDone

    local bFold = makeBtn(dungeonsFrame, "[-/+]", 46, 21)
    bFold:SetPoint("LEFT", bDone, "RIGHT", 6, 0)
    bFold:SetScript("OnClick", function()
        local anyOpen = false
        for _, dRec in ipairs(ns.dungeons) do
            if not dungCollapsed[dRec.id] then
                anyOpen = true
                break
            end
        end
        for _, dRec in ipairs(ns.dungeons) do
            dungCollapsed[dRec.id] = anyOpen or nil
        end
        resetScroll(dungScroll)
        refreshDungeonsWindow()
    end)
    bFold:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Alle Dungeons ein- oder ausklappen", 1, 0.82, 0)
        GameTooltip:Show()
    end)
    bFold:SetScript("OnLeave", GameTooltip_Hide)

    local sb = makeSearchBox(dungeonsFrame, "DinoQFDungeonSearch", 175, "Dungeon / Quest / Ort...", function(txt)
        dungSearchTxt = txt
        resetScroll(dungScroll)
        refreshDungeonsWindow()
    end)
    sb:SetPoint("TOPRIGHT", -18, -44)

    local listBox = CreateFrame("Frame", nil, dungeonsFrame, BACKDROP)
    listBox:SetPoint("TOPLEFT", 16, -70)
    listBox:SetPoint("BOTTOMRIGHT", -16, 34)
    setBoxBackdrop(listBox, 0.05, 0.05, 0.07, 0.80, 0.45, 0.45, 0.45)

    dungScroll = CreateFrame("ScrollFrame", "DinoQFDungeonsScroll", listBox, "FauxScrollFrameTemplate")
    dungScroll:SetPoint("TOPLEFT", 4, -5)
    dungScroll:SetPoint("BOTTOMRIGHT", -26, 5)
    dungScroll:SetScript("OnVerticalScroll", function(self, offset)
        FauxScrollFrame_OnVerticalScroll(self, offset, DUNG_ROW_H, updateDungeonRows)
    end)

    for i = 1, DUNG_NUM_ROWS do
        local r = CreateFrame("Button", nil, listBox)
        r:SetHeight(DUNG_ROW_H)
        r:SetPoint("TOPLEFT", 6, -6 - (i - 1) * DUNG_ROW_H)
        r:SetPoint("RIGHT", -28, 0)
        r:RegisterForClicks("LeftButtonUp", "RightButtonUp")

        if i % 2 == 0 then
            local st = r:CreateTexture(nil, "BACKGROUND")
            st:SetAllPoints()
            st:SetColorTexture(1, 1, 1, 0.03)
        end

        r.hdrBg = r:CreateTexture(nil, "BACKGROUND", nil, 1)
        r.hdrBg:SetAllPoints()
        r.hdrBg:SetColorTexture(1, 0.82, 0, 0.09)
        r.hdrBg:Hide()

        r.pinBg = r:CreateTexture(nil, "BORDER")
        r.pinBg:SetAllPoints()
        r.pinBg:SetColorTexture(0.00, 0.78, 1.00, 0.20)
        r.pinBg:Hide()

        local hl = r:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
        hl:SetBlendMode("ADD")
        hl:SetAlpha(0.45)

        r.right = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.right:SetPoint("RIGHT", -4, 0)
        r.right:SetWidth(235)
        r.right:SetJustifyH("RIGHT")
        if r.right.SetWordWrap then r.right:SetWordWrap(false) end

        r.left = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.left:SetPoint("LEFT", 14, 0)
        r.left:SetPoint("RIGHT", r.right, "LEFT", -6, 0)
        r.left:SetJustifyH("LEFT")
        if r.left.SetWordWrap then r.left:SetWordWrap(false) end

        r:SetScript("OnClick", function(self, btn)
            local d = self.data
            if not d then return end
            if d.kind == "header" then
                dungCollapsed[d.dungeonId] = not dungCollapsed[d.dungeonId] or nil
                refreshDungeonsWindow()
            elseif d.kind == "quest" and d.quest then
                if IsModifiedClick("CHATLINK") then
                    if hasNoStarterInfo(d.quest) then
                        insertWowheadLinkToChat(d.quest)
                    else
                        ns.TryInsertQuestLink(d.quest.id, d.quest.name, d.quest.level)
                    end
                elseif btn == "RightButton" then
                    ns.ToggleManualQuestDone(d.quest.id, ns.GetViewFaction(), d.quest.name)
                elseif hasNoStarterInfo(d.quest) then
                    showWowheadCopyPopup(d.quest)
                else
                    ns.ShowQuestStartOnMap(d.quest, ns.GetViewFaction(), IsControlKeyDown())
                end
            end
        end)
        r:SetScript("OnEnter", function(self)
            if self.data and self.data.kind == "quest" then
                showDungeonQuestTooltip(self, self.data, ns.GetViewFaction())
            end
        end)
        r:SetScript("OnLeave", GameTooltip_Hide)

        dungRowsUI[i] = r
    end

    dungCountText = dungeonsFrame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    dungCountText:SetPoint("BOTTOMLEFT", 18, 14)
    dungCountText:SetPoint("RIGHT", -18, 0)
    dungCountText:SetJustifyH("LEFT")

    applyFontSize()
    dungeonsFrame:Hide()
end

-- ------------------------------------------------------------------ Extra-Fenster: Wiederholbare Quests (Ruf & Gold)
local function formatRepeatableRewardShort(q)
    local parts = {}
    local gold = ns.GetKnownQuestGold and ns.GetKnownQuestGold(q.id) or nil
    if gold and gold > 0 then
        parts[#parts + 1] = ns.FormatMoney(gold)
    end
    if type(q.repReward) == "table" and #q.repReward > 0 then
        local pair = q.repReward[1]
        if type(pair) == "table" and pair[1] and pair[2] and pair[2] ~= 0 then
            local fName = ns.GetReputationName and ns.GetReputationName(pair[1]) or ("Fraktion #" .. tostring(pair[1]))
            local sign = pair[2] > 0 and "+" or ""
            local col = pair[2] > 0 and "|cff66e0ff" or "|cffff6666"
            local more = (#q.repReward > 1) and string.format(" (+%d)", #q.repReward - 1) or ""
            parts[#parts + 1] = string.format("%s%s%d %s|r%s", col, sign, pair[2], fName, more)
        end
    end
    if #parts > 0 then
        return table.concat(parts, " · ")
    end
    return "|cff888888Siehe Tooltip / Wowhead|r"
end

local function showRepeatableTooltip(owner, q)
    if not q then return end
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:AddDoubleLine(
        string.format("[%d] %s", q.level or 0, q.name or "Quest"),
        "#" .. tostring(q.id or 0),
        1, 0.82, 0, 0.65, 0.65, 0.65
    )

    local kindTxt = "Wiederholbar"
    if q.isDaily then kindTxt = "Täglich (Daily)"
    elseif q.isWeekly then kindTxt = "Wöchentlich (Weekly)"
    elseif q.isMonthly then kindTxt = "Monatlich"
    elseif q.isCraftingWrit then kindTxt = "Handwerksverfügung"
    end
    GameTooltip:AddDoubleLine("Typ:", kindTxt, 0.78, 0.78, 0.78, 0.45, 0.85, 1)
    local vf = ns.GetViewFaction()
    local comp = ns.GetCompletionTable and ns.GetCompletionTable(vf) or {}
    if comp[q.id] then
        GameTooltip:AddDoubleLine("Status:", "Bereits mind. 1x erledigt (wiederholbar)", 0.78, 0.78, 0.78, 0.25, 1, 0.45)
    end
    GameTooltip:AddDoubleLine("Gebiet:", q.zoneName or "Unbekannt", 0.78, 0.78, 0.78, 1, 1, 1)

    local starter = ns.GetQuestStarterText and ns.GetQuestStarterText(q) or ""
    if starter ~= "" then
        GameTooltip:AddDoubleLine("Questgeber / Ort:", starter, 0.78, 0.78, 0.78, 0.9, 0.9, 0.9)
    else
        GameTooltip:AddDoubleLine("Questgeber / Ort:", "Kein exakter Kartenpunkt in DB", 0.78, 0.78, 0.78, 0.75, 0.65, 1)
    end

    if type(q.repReward) == "table" and #q.repReward > 0 then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Ruf-Belohnung:", 0.45, 0.88, 1)
        for i = 1, #q.repReward do
            local pair = q.repReward[i]
            if type(pair) == "table" and pair[1] and pair[2] and pair[2] ~= 0 then
                local fName = ns.GetReputationName and ns.GetReputationName(pair[1]) or ("Fraktion #" .. tostring(pair[1]))
                local sign = pair[2] > 0 and "+" or ""
                if pair[2] > 0 then
                    GameTooltip:AddLine(string.format("  %s%d %s", sign, pair[2], fName), 0.35, 1, 0.55)
                else
                    GameTooltip:AddLine(string.format("  %s%d %s", sign, pair[2], fName), 1, 0.4, 0.4)
                end
            end
        end
    end

    local gold = ns.GetKnownQuestGold and ns.GetKnownQuestGold(q.id) or nil
    GameTooltip:AddLine(" ")
    if gold and gold > 0 then
        GameTooltip:AddDoubleLine("Gold-Belohnung:", ns.FormatMoney(gold), 1, 0.85, 0.2, 1, 1, 1)
    else
        GameTooltip:AddDoubleLine("Gold-Belohnung:", "Nicht in QuestieDB (s. Wowhead)", 1, 0.85, 0.2, 0.7, 0.7, 0.7)
        GameTooltip:AddLine("  Wird automatisch gespeichert, sobald du die Quest im Spiel ansiehst.", 0.65, 0.65, 0.65, true)
    end

    if q.objectivesText and q.objectivesText ~= "" then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Aufgabe / Abgabe:", 1, 0.82, 0)
        GameTooltip:AddLine("  " .. q.objectivesText, 0.9, 0.9, 0.9, true)
    end

    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Linksklick: Queststart auf der Weltkarte anzeigen", 0.35, 0.85, 1)
    GameTooltip:AddLine("Rechtsklick: Wowhead-Link (Forever) für Gold & Belohnungen öffnen", 0.75, 0.65, 1)
    GameTooltip:AddLine("Shift-Klick: Quest in den Chat verlinken", 0.65, 0.75, 0.95)
    GameTooltip:Show()
end

local function updateRepeatRows()
    if not repeatScroll then return end
    FauxScrollFrame_Update(repeatScroll, #repeatRowsData, REPEAT_NUM_ROWS, REPEAT_ROW_H)
    local offset = FauxScrollFrame_GetOffset(repeatScroll)
    local vf = ns.GetViewFaction()
    local comp = ns.GetCompletionTable and ns.GetCompletionTable(vf) or {}

    for i = 1, REPEAT_NUM_ROWS do
        local r = repeatRowsUI[i]
        local q = repeatRowsData[i + offset]
        if not q then
            r:Hide()
        else
            r.quest = q
            r:Show()

            local doneOnce = comp[q.id] and true or false
            local icon = doneOnce and ns.CHECK or ns.ICON_REPEAT
            local col = doneOnce and "|cff80e88f" or "|cffffffff"

            local tag = ""
            if q.isCraftingWrit then tag = " |cffdeb887[Verfügung]|r"
            elseif q.isDaily then tag = " |cff33ccff[Täglich]|r"
            elseif q.isWeekly then tag = " |cff9966ff[Wöch.]|r"
            elseif q.isMonthly then tag = " |cffcc99ff[Monatl.]|r"
            elseif q.isEvent then tag = " |cffff99cc[Event]|r"
            elseif q.isPvP then tag = " |cffff6666[PvP]|r"
            end

            r.left:SetText(string.format("%s |cff999999[%d]|r %s%s|r%s",
                icon, q.level or 0, col, q.name or "Quest", tag))
            r.mid:SetText("|cffbbbbbb" .. (q.zoneName or "Unbekannt") .. "|r")
            r.right:SetText(formatRepeatableRewardShort(q))
        end
    end
end

local function refreshRepeatWindow()
    if not repeatFrame or not repeatFrame:IsShown() then return end
    if not ns.scannerReady then
        wipe(repeatRowsData)
        if repeatCountText then repeatCountText:SetText("Datenbank wird geladen...") end
        updateRepeatRows()
        return
    end

    local db = DinoQuestfortschrittDB
    local vf = ns.GetViewFaction()
    local flt = (db.ui and db.ui.repeatFilter) or "all"
    local qNorm = ns.norm(repeatSearchTxt)
    local raceMask = ns.GetActiveRaceClassForFaction and select(1, ns.GetActiveRaceClassForFaction(vf)) or 0

    for k, b in pairs(repeatFilterBtns) do
        if k == flt then b:LockHighlight() else b:UnlockHighlight() end
    end

    wipe(repeatRowsData)
    local totalAll, totalRep, totalDaily, totalWrit, totalGold = 0, 0, 0, 0, 0

    for i = 1, #ns.repeatables do
        local q = ns.repeatables[i]
        local facOk = (q.faction == "Both" or q.faction == vf)
        local raceOk = (not q.reqRaces or q.reqRaces == 0 or raceMask == 0 or ns.HasBit(q.reqRaces, raceMask))
        if facOk and raceOk then
            totalAll = totalAll + 1
            local hasRep = (type(q.repReward) == "table" and #q.repReward > 0)
            local hasDaily = (q.isDaily or q.isWeekly or q.isMonthly) and true or false
            local hasWrit = q.isCraftingWrit and true or false
            local hasGold = (ns.GetKnownQuestGold and ns.GetKnownQuestGold(q.id)) and true or false
            if hasRep then totalRep = totalRep + 1 end
            if hasDaily then totalDaily = totalDaily + 1 end
            if hasWrit then totalWrit = totalWrit + 1 end
            if hasGold then totalGold = totalGold + 1 end

            local passFlt = (flt == "all")
                or (flt == "rep" and hasRep)
                or (flt == "daily" and hasDaily)
                or (flt == "writ" and hasWrit)
                or (flt == "gold" and hasGold)

            if passFlt then
                local match = (qNorm == "")
                    or (q.normName and q.normName:find(qNorm, 1, true))
                    or (q.normZone and q.normZone:find(qNorm, 1, true))
                    or tostring(q.id) == qNorm
                if not match and hasRep then
                    for j = 1, #q.repReward do
                        local pair = q.repReward[j]
                        if type(pair) == "table" and pair[1] then
                            local fName = ns.GetReputationName and ns.GetReputationName(pair[1]) or ""
                            if ns.norm(fName):find(qNorm, 1, true) then
                                match = true
                                break
                            end
                        end
                    end
                end
                if match then
                    repeatRowsData[#repeatRowsData + 1] = q
                end
            end
        end
    end

    if repeatCountText then
        repeatCountText:SetText(string.format(
            "%s: |cffffffff%d|r angezeigt (Gesamt: %d · Ruf: |cff66e0ff%d|r · Tägl.: %d · Verfügungen: |cffdeb887%d|r · Gold: |cffffd700%d|r) · Linksklick: Karte",
            ns.GetFactionLabel(vf), #repeatRowsData, totalAll, totalRep, totalDaily, totalWrit, totalGold
        ))
    end
    updateRepeatRows()
end

local function buildRepeatWindow()
    if repeatFrame then return end

    repeatFrame = CreateFrame("Frame", "DinoQuestfortschrittRepeatFrame", UIParent, BACKDROP)
    repeatFrame:SetSize(REPEAT_W, REPEAT_H)
    repeatFrame:SetPoint("CENTER", 45, 0)
    repeatFrame:SetFrameStrata("FULLSCREEN_DIALOG")
    repeatFrame:EnableMouse(true)
    repeatFrame:SetMovable(true)
    repeatFrame:SetClampedToScreen(true)
    repeatFrame:RegisterForDrag("LeftButton")
    repeatFrame:SetScript("OnDragStart", repeatFrame.StartMoving)
    repeatFrame:SetScript("OnDragStop", repeatFrame.StopMovingOrSizing)
    repeatFrame:SetScript("OnShow", refreshRepeatWindow)
    setDialogBackdrop(repeatFrame)
    tinsert(UISpecialFrames, "DinoQuestfortschrittRepeatFrame")

    local closeBtn = CreateFrame("Button", nil, repeatFrame, "UIPanelCloseButton")
    closeBtn:SetPoint("TOPRIGHT", -5, -5)

    local hdr = repeatFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    hdr:SetPoint("TOPLEFT", 18, -14)
    hdr:SetText(ns.ICON_REPEAT .. " Wiederholbare Quests & Verfügungen")

    local sub = repeatFrame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    sub:SetPoint("TOPLEFT", 18, -34)
    sub:SetText("Übersicht aller wiederholbaren Quests, Handwerksverfügungen & Ruf-Abgaben · Grüner Haken = mind. 1x erledigt")

    local function setRF(f)
        DinoQuestfortschrittDB.ui.repeatFilter = f
        resetScroll(repeatScroll)
        refreshRepeatWindow()
    end

    local bAll = makeBtn(repeatFrame, "Alle", 48, 20)
    bAll:SetPoint("TOPLEFT", 18, -54)
    bAll:SetScript("OnClick", function() setRF("all") end)

    local bRep = makeBtn(repeatFrame, "Mit Ruf", 66, 20)
    bRep:SetPoint("LEFT", bAll, "RIGHT", 4, 0)
    bRep:SetScript("OnClick", function() setRF("rep") end)

    local bDaily = makeBtn(repeatFrame, "Täglich/Wöch.", 98, 20)
    bDaily:SetPoint("LEFT", bRep, "RIGHT", 4, 0)
    bDaily:SetScript("OnClick", function() setRF("daily") end)

    local bWrit = makeBtn(repeatFrame, "Verfügungen", 90, 20)
    bWrit:SetPoint("LEFT", bDaily, "RIGHT", 4, 0)
    bWrit:SetScript("OnClick", function() setRF("writ") end)

    local bGold = makeBtn(repeatFrame, "Mit Gold", 66, 20)
    bGold:SetPoint("LEFT", bWrit, "RIGHT", 4, 0)
    bGold:SetScript("OnClick", function() setRF("gold") end)

    repeatFilterBtns = { all = bAll, rep = bRep, daily = bDaily, writ = bWrit, gold = bGold }

    local sb = makeSearchBox(repeatFrame, "DinoQFRepeatSearch", 210, "Quest, Gebiet, Fraktion...", function(txt)
        repeatSearchTxt = txt
        resetScroll(repeatScroll)
        refreshRepeatWindow()
    end)
    sb:SetPoint("TOPRIGHT", -18, -54)

    -- Spaltenüberschriften
    local colL = repeatFrame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    colL:SetPoint("TOPLEFT", 24, -80)
    colL:SetText("Wiederholbare Quest")

    local colM = repeatFrame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    colM:SetPoint("TOPLEFT", 315, -80)
    colM:SetText("Gebiet")

    local colR = repeatFrame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    colR:SetPoint("TOPRIGHT", -38, -80)
    colR:SetText("Ruf / Gold-Belohnung")

    local box = CreateFrame("Frame", nil, repeatFrame, BACKDROP)
    box:SetPoint("TOPLEFT", 16, -94)
    box:SetPoint("BOTTOMRIGHT", -16, 34)
    setBoxBackdrop(box, 0.04, 0.04, 0.06, 0.88, 0.42, 0.42, 0.42)

    repeatScroll = CreateFrame("ScrollFrame", "DinoQFRepeatScroll", box, "FauxScrollFrameTemplate")
    repeatScroll:SetPoint("TOPLEFT", 4, -4)
    repeatScroll:SetPoint("BOTTOMRIGHT", -24, 4)
    repeatScroll:SetScript("OnVerticalScroll", function(self, offset)
        FauxScrollFrame_OnVerticalScroll(self, offset, REPEAT_ROW_H, updateRepeatRows)
    end)

    for i = 1, REPEAT_NUM_ROWS do
        local r = CreateFrame("Button", nil, box)
        r:SetHeight(REPEAT_ROW_H)
        r:SetPoint("TOPLEFT", 6, -4 - (i - 1) * REPEAT_ROW_H)
        r:SetPoint("TOPRIGHT", -26, -4 - (i - 1) * REPEAT_ROW_H)
        r:RegisterForClicks("LeftButtonUp", "RightButtonUp")

        local hl = r:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 0.85, 0.3, 0.14)

        if i % 2 == 0 then
            local alt = r:CreateTexture(nil, "BACKGROUND")
            alt:SetAllPoints()
            alt:SetColorTexture(1, 1, 1, 0.025)
        end

        r.right = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        r.right:SetPoint("RIGHT", -4, 0)
        r.right:SetWidth(205)
        r.right:SetJustifyH("RIGHT")
        if r.right.SetWordWrap then r.right:SetWordWrap(false) end

        r.mid = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        r.mid:SetPoint("RIGHT", r.right, "LEFT", -8, 0)
        r.mid:SetWidth(135)
        r.mid:SetJustifyH("LEFT")
        if r.mid.SetWordWrap then r.mid:SetWordWrap(false) end

        r.left = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.left:SetPoint("LEFT", 4, 0)
        r.left:SetPoint("RIGHT", r.mid, "LEFT", -8, 0)
        r.left:SetJustifyH("LEFT")
        if r.left.SetWordWrap then r.left:SetWordWrap(false) end

        r:SetScript("OnClick", function(self, btn)
            if not self.quest then return end
            local q = self.quest
            if IsModifiedClick("CHATLINK") then
                ns.TryInsertQuestLink(q.id, q.name, q.level)
            elseif btn == "RightButton" then
                showWowheadCopyPopup(q)
            else
                ns.ShowQuestStartOnMap(q, ns.GetViewFaction(), false)
            end
        end)
        r:SetScript("OnEnter", function(self)
            if self.quest then
                showRepeatableTooltip(self, self.quest)
            end
        end)
        r:SetScript("OnLeave", GameTooltip_Hide)

        repeatRowsUI[i] = r
    end

    repeatCountText = repeatFrame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    repeatCountText:SetPoint("BOTTOMLEFT", 18, 12)
    repeatCountText:SetPoint("RIGHT", -18, 0)
    repeatCountText:SetJustifyH("LEFT")

    applyFontSize()
    repeatFrame:Hide()
end

-- ------------------------------------------------------------------ Extra-Fenster: Bücherei-Quests (WoW Forever Bibliothek)
function ns.RefreshBooksWindow()
    if BK and BK.frame and BK.frame:IsShown() then
        BK.refresh()
    end
end

function BK.showTooltip(owner, dOrQ, vf)
    local d = (type(dOrQ) == "table" and dOrQ.quest) and dOrQ or nil
    local q = d and d.quest or dOrQ
    if not q then return end
    local st = (d and d.status) or (ns.GetQuestStatus and ns.GetQuestStatus(q, vf)) or "incomplete"
    local isDone = ns.IsStatusDone(st)
    local inBag = d and d.inBag or false
    local inBagCount = (d and d.inBagCount) or 0
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:AddDoubleLine(
        string.format("[%d] %s", q.level or 0, q.name or "Quest"),
        "#" .. tostring(q.id or 0),
        1, 0.82, 0, 0.65, 0.65, 0.65
    )

    local stTxt, r, g, b = "Fehlt noch", 1, 0.35, 0.35
    if st == "completed" then stTxt, r, g, b = "Erledigt", 0.25, 1, 0.45
    elseif st == "manual_completed" then stTxt, r, g, b = "Manuell abgehakt", 0.25, 1, 0.45
    elseif st == "alt_completed" then stTxt, r, g, b = "Alternativpfad erledigt", 0.25, 1, 0.45
    elseif st == "active" then stTxt, r, g, b = "Aktiv im Questlog", 1, 0.82, 0
    end
    GameTooltip:AddDoubleLine("Status:", stTxt, 0.78, 0.78, 0.78, r, g, b)

    if inBag then
        local cityShort = (vf == "Horde") and "Unterstadt" or "Sturmwind"
        local bagLabel = string.format("Im Inventar (%dx) · Abgabe in %s!", inBagCount > 0 and inBagCount or 1, cityShort)
        GameTooltip:AddDoubleLine("Taschen-Check:", bagLabel, 0.78, 0.78, 0.78, 0.25, 1, 0.45)
    elseif not isDone and type(q.bookItemIds) == "table" and #q.bookItemIds > 0 then
        GameTooltip:AddDoubleLine("Taschen-Check:", "Noch nicht im Inventar", 0.78, 0.78, 0.78, 0.6, 0.6, 0.6)
    end

    local facTxt, fr, fg, fb = "Beide Fraktionen", 1, 0.85, 0.3
    if q.faction == "Horde" then
        facTxt, fr, fg, fb = "Nur Horde", 1, 0.35, 0.35
    elseif q.faction == "Alliance" then
        facTxt, fr, fg, fb = "Nur Allianz", 0.35, 0.68, 1
    end
    GameTooltip:AddDoubleLine("Fraktion:", facTxt, 0.78, 0.78, 0.78, fr, fg, fb)

    local locTxt = ns.GetBookLocationText and ns.GetBookLocationText(q, vf) or ""
    if q.starterObjId then
        GameTooltip:AddDoubleLine("Fundort des Buches:", locTxt ~= "" and locTxt or "Welt", 0.78, 0.78, 0.78, 0.45, 0.90, 1)
    else
        GameTooltip:AddDoubleLine("Typ:", "Bücherei-Meilenstein", 0.78, 0.78, 0.78, 0.75, 0.65, 1)
    end

    local turnIn = ns.GetBookTurnInMapInfo and ns.GetBookTurnInMapInfo(q, vf) or nil
    if turnIn then
        local npcLbl = tostring(turnIn.giverName or ""):gsub("^Abgabe:%s*", "")
        local coordStr = (turnIn.x and turnIn.y) and string.format("%s (%.1f, %.1f)", tostring(turnIn.zoneName or ""), turnIn.x, turnIn.y) or tostring(turnIn.zoneName or "")
        GameTooltip:AddDoubleLine("Abgabe (Bücherei):", string.format("%s · %s", npcLbl, coordStr), 0.78, 0.78, 0.78, 0.35, 1, 0.55)
    else
        local libCity = (vf == "Horde") and "Unterstadt (Bibliothek)" or "Sturmwind (Bibliothek)"
        GameTooltip:AddDoubleLine("Abgabe (Bücherei):", libCity, 0.78, 0.78, 0.78, 0.9, 0.9, 0.9)
    end

    if q.objectivesText and q.objectivesText ~= "" then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Hinweis / Aufgabe:", 1, 0.82, 0)
        GameTooltip:AddLine("  " .. q.objectivesText, 0.9, 0.9, 0.9, true)
    end

    if type(q.repReward) == "table" and #q.repReward > 0 then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Ruf-Belohnung:", 0.45, 0.88, 1)
        for i = 1, #q.repReward do
            local pair = q.repReward[i]
            if type(pair) == "table" and pair[1] and pair[2] and pair[2] ~= 0 then
                local fName = ns.GetReputationName and ns.GetReputationName(pair[1]) or ("Fraktion #" .. tostring(pair[1]))
                local sign = pair[2] > 0 and "+" or ""
                GameTooltip:AddLine(string.format("  %s%d %s", sign, pair[2], fName), 0.35, 1, 0.55)
            end
        end
    end

    local gold = ns.GetKnownQuestGold and ns.GetKnownQuestGold(q.id) or nil
    if gold and gold > 0 then
        GameTooltip:AddDoubleLine("Gold-Belohnung:", ns.FormatMoney(gold), 1, 0.85, 0.2, 1, 1, 1)
    end

    GameTooltip:AddLine(" ")
    if inBag then
        GameTooltip:AddLine("Linksklick: Abgabe-NPC (Bücherei) auf der Karte zeigen", 0.25, 1, 0.45)
        GameTooltip:AddLine("Alt+Linksklick: Buch-Fundort auf der Karte zeigen", 0.35, 0.85, 1)
    else
        GameTooltip:AddLine("Linksklick: Buch-Fundort auf der Karte zeigen", 0.35, 0.85, 1)
        GameTooltip:AddLine("Alt+Linksklick: Abgabe-NPC (Bücherei) auf der Karte zeigen", 0.25, 1, 0.45)
    end
    GameTooltip:AddLine("Rechtsklick: Quest manuell abhaken", 0.4, 1, 0.6)
    GameTooltip:AddLine("Strg+Linksklick: Wowhead-Link (Forever) öffnen", 0.75, 0.65, 1)
    GameTooltip:AddLine("Shift-Klick: Quest in den Chat verlinken", 0.65, 0.75, 0.95)
    GameTooltip:Show()
end

function BK.updateRows()
    if not BK.scroll then return end
    FauxScrollFrame_Update(BK.scroll, #BK.rowsData, BK.NUM_ROWS, BK.ROW_H)
    local offset = FauxScrollFrame_GetOffset(BK.scroll)
    local vf = ns.GetViewFaction()
    local turnInShort = (vf == "Horde") and "UC" or "SW"

    for i = 1, BK.NUM_ROWS do
        local r = BK.rowsUI[i]
        local d = BK.rowsData[i + offset]
        if not d then
            r:Hide()
        else
            r.data = d
            r:Show()
            local q = d.quest
            local isDone = ns.IsStatusDone(d.status)
            local cross = ns.GetCrossTerritoryKind and ns.GetCrossTerritoryKind(q.zoneTerritory, vf) or nil
            local col = isDone and "|cff80e88f"
                or (d.inBag and "|cff4dff88")
                or (d.status == "active" and "|cffffe066")
                or (cross == "Alliance" and "|cff9ecbff")
                or (cross == "Horde" and "|cffffb3b3")
                or "|cffffffff"
            local tag = ""
            if d.inBag and not isDone then
                tag = tag .. string.format(" |cff33ff66[Im Inventar · Abgabe %s]|r", turnInShort)
            elseif d.inBag then
                tag = tag .. " |cff33ff66[Im Inventar]|r"
            end
            if not q.starterObjId then
                tag = tag .. " |cffb89cff[Meilenstein]|r"
            end
            if cross == "Alliance" then
                tag = tag .. " |cff70b8ff[Allianz-Gebiet]|r"
            elseif cross == "Horde" then
                tag = tag .. " |cffff7575[Horde-Gebiet]|r"
            end

            r.left:SetText(string.format("%s |cff999999[%d]|r %s%s|r%s",
                statusIcon(d.status), q.level or 0, col, q.name or "Quest", tag))
            if d.inBag and not isDone then
                r.right:SetText(string.format("|cff33ff66Abgabe: %s|r |cff888888(%s)|r",
                    (vf == "Horde") and "Unterstadt" or "Sturmwind", d.locText or ""))
            else
                r.right:SetText("|cffbbbbbb" .. (d.locText or "") .. "|r")
            end
        end
    end
end

function BK.refresh()
    if not BK.frame or not BK.frame:IsShown() then return end
    if not ns.scannerReady then
        wipe(BK.rowsData)
        if BK.barText then BK.barText:SetText("Datenbank wird geladen...") end
        if BK.countText then BK.countText:SetText("") end
        BK.updateRows()
        return
    end

    local db = DinoQuestfortschrittDB
    local vf = ns.GetViewFaction()
    local isHorde = (vf == "Horde")
    local comp = ns.GetCompletionTable(vf)
    local flt = (db.ui and db.ui.booksFilter) or "missing"
    local qNorm = ns.norm(BK.searchTxt)
    local bagMap = (ns.GetBagItemCountMap and ns.GetBagItemCountMap()) or {}

    if BK.turnInBtn then
        BK.turnInBtn:SetText(isHorde and "Abgabe: Unterstadt" or "Abgabe: Sturmwind")
    end

    for k, b in pairs(BK.filterBtns) do
        if k == flt then b:LockHighlight() else b:UnlockHighlight() end
    end

    wipe(BK.rowsData)
    local totalAll, doneAll, inBagOpenAll = 0, 0, 0

    for i = 1, #ns.books do
        local q = ns.books[i]
        if q.faction == "Both" or q.faction == vf then
            totalAll = totalAll + 1
            local st = ns.GetQuestStatus(q, vf, comp)
            local isDone = ns.IsStatusDone(st)
            if isDone then doneAll = doneAll + 1 end

            local inBagCount = 0
            if type(q.bookItemIds) == "table" then
                for bi = 1, #q.bookItemIds do
                    inBagCount = inBagCount + (bagMap[q.bookItemIds[bi]] or 0)
                end
            end
            local inBag = (inBagCount > 0)
            if inBag and not isDone then
                inBagOpenAll = inBagOpenAll + 1
            end

            if (flt == "all") or (flt == "missing" and not isDone) or (flt == "completed" and isDone) then
                local locTxt = ns.GetBookLocationText and ns.GetBookLocationText(q, vf) or ""
                local match = (qNorm == "")
                    or (q.normName and q.normName:find(qNorm, 1, true))
                    or (ns.norm(locTxt):find(qNorm, 1, true))
                    or (inBag and string.find("im inventar", qNorm, 1, true))
                    or tostring(q.id) == qNorm
                if match then
                    BK.rowsData[#BK.rowsData + 1] = {
                        quest      = q,
                        status     = st,
                        locText    = locTxt,
                        inBag      = inBag,
                        inBagCount = inBagCount,
                    }
                end
            end
        end
    end

    -- Bücher, die gerade im Inventar liegen und noch abzugeben sind, ganz nach oben sortieren
    table.sort(BK.rowsData, function(a, b)
        local aPri = (a.inBag and not ns.IsStatusDone(a.status)) and 0 or (ns.IsStatusDone(a.status) and 2 or 1)
        local bPri = (b.inBag and not ns.IsStatusDone(b.status)) and 0 or (ns.IsStatusDone(b.status) and 2 or 1)
        if aPri ~= bPri then return aPri < bPri end
        if (a.quest.level or 0) ~= (b.quest.level or 0) then
            return (a.quest.level or 0) < (b.quest.level or 0)
        end
        return (a.quest.name or "") < (b.quest.name or "")
    end)

    if BK.bar then
        BK.bar:SetMinMaxValues(0, math.max(1, totalAll))
        BK.bar:SetValue(doneAll)
        if doneAll >= totalAll and totalAll > 0 then
            BK.bar:SetStatusBarColor(0.18, 0.78, 0.30)
        elseif isHorde then
            BK.bar:SetStatusBarColor(0.85, 0.22, 0.20)
        else
            BK.bar:SetStatusBarColor(0.20, 0.52, 0.92)
        end
    end
    if BK.barText then
        if inBagOpenAll > 0 then
            BK.barText:SetText(string.format("%d / %d Bücher erledigt (%s) · |cff33ff66%d abgabebereit im Inventar|r",
                doneAll, totalAll, ns.FormatPercent(doneAll, totalAll), inBagOpenAll))
        else
            BK.barText:SetText(string.format("%d / %d Bücher erledigt (%s)",
                doneAll, totalAll, ns.FormatPercent(doneAll, totalAll)))
        end
    end
    if BK.countText then
        BK.countText:SetText(string.format(
            "%s: |cffffffff%d|r angezeigt (Offen: |cffffaa44%d|r · Im Inventar: |cff33ff66%d|r) · Klick: Fundort/Abgabe · Alt+Klick: Wechsel · Rechtsklick: Abhaken",
            ns.GetFactionLabel(vf), #BK.rowsData, math.max(0, totalAll - doneAll), inBagOpenAll
        ))
    end
    BK.updateRows()
end

function BK.build()
    if BK.frame then return end

    local f = CreateFrame("Frame", "DinoQuestfortschrittBooksFrame", UIParent, BACKDROP)
    f:SetSize(BK.W, BK.H)
    f:SetPoint("CENTER", 20, -10)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:EnableMouse(true)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        self.userMoved = true
    end)
    f:SetScript("OnShow", BK.refresh)
    setDialogBackdrop(f)
    tinsert(UISpecialFrames, "DinoQuestfortschrittBooksFrame")
    BK.frame = f

    local closeBtn = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    closeBtn:SetPoint("TOPRIGHT", -5, -5)

    local hdr = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    hdr:SetPoint("TOPLEFT", 18, -14)
    hdr:SetText(ns.ICON_BOOK .. " Bücherei-Quests (WoW Forever)")

    local sub = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    sub:SetPoint("TOPLEFT", 18, -33)
    sub:SetText("Büchersammlung der Bibliothek (Unterstadt / Sturmwind) · Zählen nicht für 100%-Gebiete")

    local barBg = CreateFrame("Frame", nil, f, BACKDROP)
    barBg:SetPoint("TOPLEFT", 16, -49)
    barBg:SetPoint("TOPRIGHT", -16, -49)
    barBg:SetHeight(20)
    setBoxBackdrop(barBg, 0.04, 0.04, 0.06, 0.90, 0.45, 0.45, 0.45)

    BK.bar = CreateFrame("StatusBar", nil, barBg)
    BK.bar:SetPoint("TOPLEFT", 3, -3)
    BK.bar:SetPoint("BOTTOMRIGHT", -3, 3)
    BK.bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    BK.bar:SetMinMaxValues(0, 1)
    BK.bar:SetValue(0)
    addBarSheen(BK.bar)

    BK.barText = BK.bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    BK.barText:SetPoint("CENTER")

    local function setBF(flt)
        DinoQuestfortschrittDB.ui.booksFilter = flt
        resetScroll(BK.scroll)
        BK.refresh()
    end

    local bMiss = makeBtn(f, "Fehlt", 72, 20)
    bMiss:SetPoint("TOPLEFT", 18, -75)
    bMiss:SetScript("OnClick", function() setBF("missing") end)

    local bAll = makeBtn(f, "Alle", 64, 20)
    bAll:SetPoint("LEFT", bMiss, "RIGHT", 4, 0)
    bAll:SetScript("OnClick", function() setBF("all") end)

    local bDone = makeBtn(f, "Erledigt", 82, 20)
    bDone:SetPoint("LEFT", bAll, "RIGHT", 4, 0)
    bDone:SetScript("OnClick", function() setBF("completed") end)

    BK.filterBtns = { missing = bMiss, all = bAll, completed = bDone }

    BK.turnInBtn = makeBtn(f, "Abgabe: Unterstadt", 142, 20)
    BK.turnInBtn:SetPoint("LEFT", bDone, "RIGHT", 10, 0)
    BK.turnInBtn:SetScript("OnClick", function()
        if ns.ShowBookTurnInOnMap then
            ns.ShowBookTurnInOnMap(nil, ns.GetViewFaction(), false)
        end
    end)
    BK.turnInBtn:SetScript("OnEnter", function(self)
        local vf = ns.GetViewFaction()
        local turnIn = ns.GetBookTurnInMapInfo and ns.GetBookTurnInMapInfo(nil, vf)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
        GameTooltip:SetText("Bücherei-Abgabe auf der Weltkarte zeigen", 0.35, 1, 0.55)
        if turnIn then
            GameTooltip:AddLine(string.format("%s · %s (%.1f, %.1f)",
                tostring(turnIn.giverName or "Bibliothekar"),
                tostring(turnIn.zoneName or ""),
                turnIn.x or 0, turnIn.y or 0), 1, 0.85, 0.25)
        end
        GameTooltip:AddLine("Setzt direkt einen grünen [B]-Punkt in der Hauptstadt.", 1, 1, 1)
        GameTooltip:Show()
    end)
    BK.turnInBtn:SetScript("OnLeave", GameTooltip_Hide)

    local sb = makeSearchBox(f, "DinoQFBooksSearch", 220, "Buch, Gebiet, #ID...", function(txt)
        BK.searchTxt = txt
        resetScroll(BK.scroll)
        BK.refresh()
    end)
    sb:SetPoint("TOPRIGHT", -18, -75)

    local colL = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    colL:SetPoint("TOPLEFT", 24, -101)
    colL:SetText("Buch / Quest")

    local colR = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    colR:SetPoint("TOPRIGHT", -38, -101)
    colR:SetText("Fundort (Buch-Objekt / Bücherei)")

    local box = CreateFrame("Frame", nil, f, BACKDROP)
    box:SetPoint("TOPLEFT", 16, -115)
    box:SetPoint("BOTTOMRIGHT", -16, 34)
    setBoxBackdrop(box, 0.04, 0.04, 0.06, 0.88, 0.42, 0.42, 0.42)

    BK.scroll = CreateFrame("ScrollFrame", "DinoQFBooksScroll", box, "FauxScrollFrameTemplate")
    BK.scroll:SetPoint("TOPLEFT", 4, -4)
    BK.scroll:SetPoint("BOTTOMRIGHT", -24, 4)
    BK.scroll:SetScript("OnVerticalScroll", function(self, offset)
        FauxScrollFrame_OnVerticalScroll(self, offset, BK.ROW_H, BK.updateRows)
    end)

    for i = 1, BK.NUM_ROWS do
        local r = CreateFrame("Button", nil, box)
        r:SetHeight(BK.ROW_H)
        r:SetPoint("TOPLEFT", 6, -4 - (i - 1) * BK.ROW_H)
        r:SetPoint("TOPRIGHT", -26, -4 - (i - 1) * BK.ROW_H)
        r:RegisterForClicks("LeftButtonUp", "RightButtonUp")

        local hl = r:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 0.85, 0.3, 0.14)

        if i % 2 == 0 then
            local alt = r:CreateTexture(nil, "BACKGROUND")
            alt:SetAllPoints()
            alt:SetColorTexture(1, 1, 1, 0.025)
        end

        r.right = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        r.right:SetPoint("RIGHT", -4, 0)
        r.right:SetWidth(215)
        r.right:SetJustifyH("RIGHT")
        if r.right.SetWordWrap then r.right:SetWordWrap(false) end

        r.left = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.left:SetPoint("LEFT", 4, 0)
        r.left:SetPoint("RIGHT", r.right, "LEFT", -8, 0)
        r.left:SetJustifyH("LEFT")
        if r.left.SetWordWrap then r.left:SetWordWrap(false) end

        r:SetScript("OnClick", function(self, btn)
            if not self.data or not self.data.quest then return end
            local q = self.data.quest
            local vf = ns.GetViewFaction()
            if IsModifiedClick("CHATLINK") then
                ns.TryInsertQuestLink(q.id, q.name, q.level)
            elseif IsControlKeyDown() then
                showWowheadCopyPopup(q)
            elseif btn == "RightButton" then
                ns.ToggleManualQuestDone(q.id, vf, q.name)
            else
                local wantTurnIn = (self.data.inBag and not IsAltKeyDown()) or ((not self.data.inBag) and IsAltKeyDown())
                if wantTurnIn and ns.ShowBookTurnInOnMap then
                    ns.ShowBookTurnInOnMap(q, vf, self.data.inBag)
                else
                    ns.ShowQuestStartOnMap(q, vf, false)
                end
            end
        end)
        r:SetScript("OnEnter", function(self)
            if self.data and self.data.quest then
                BK.showTooltip(self, self.data, ns.GetViewFaction())
            end
        end)
        r:SetScript("OnLeave", GameTooltip_Hide)

        BK.rowsUI[i] = r
    end

    BK.countText = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    BK.countText:SetPoint("BOTTOMLEFT", 18, 12)
    BK.countText:SetPoint("RIGHT", -18, 0)
    BK.countText:SetJustifyH("LEFT")

    applyFontSize()
    f:Hide()
end

-- ------------------------------------------------------------------ Extra-Fenster: Klassen- & Berufs-Quests (Mein Charakter)
function CQ.getRightText(q)
    if not q then return "" end
    local zName = q.zoneName or ""
    local starter = ns.GetQuestStarterText and ns.GetQuestStarterText(q) or ""
    if starter ~= "" then
        if zName ~= "" and zName ~= "Spezial" then
            return zName .. ": " .. starter
        end
        return starter
    end
    return zName
end

function CQ.showTooltip(owner, q, profsMap)
    if not q then return end
    local pf = ns.playerFaction
    local st = ns.GetQuestStatus and ns.GetQuestStatus(q, pf) or "missing"
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:AddDoubleLine(
        string.format("[%d] %s", q.level or 0, q.name or "Quest"),
        "#" .. tostring(q.id or 0),
        1, 0.82, 0, 0.65, 0.65, 0.65
    )

    local stTxt, r, g, b = "Fehlt noch", 1, 0.35, 0.35
    if st == "completed" then stTxt, r, g, b = "Erledigt", 0.25, 1, 0.45
    elseif st == "manual_completed" then stTxt, r, g, b = "Manuell abgehakt", 0.25, 1, 0.45
    elseif st == "alt_completed" then stTxt, r, g, b = "Alternativpfad erledigt", 0.25, 1, 0.45
    elseif st == "active" then stTxt, r, g, b = "Aktiv im Questlog", 1, 0.82, 0
    end
    GameTooltip:AddDoubleLine("Status:", stTxt, 0.78, 0.78, 0.78, r, g, b)

    if q.charKind == "class" then
        local clsTxt = (q.reqClasses and q.reqClasses > 0 and ns.GetClassNamesForMask and ns.GetClassNamesForMask(q.reqClasses))
            or ns.playerClassName or "Klasse"
        GameTooltip:AddDoubleLine("Kategorie:", "Klassenquest (" .. clsTxt .. ")", 0.78, 0.78, 0.78, 0.40, 0.82, 1.0)
    else
        local pTxt = q.profName or "Beruf"
        GameTooltip:AddDoubleLine("Kategorie:", "Berufsquest (" .. pTxt .. ")", 0.78, 0.78, 0.78, 0.87, 0.72, 0.53)
        if type(q.reqSkill) == "table" and q.reqSkill[1] and q.reqSkill[2] and q.reqSkill[2] > 0 then
            local pInfo = profsMap and profsMap[q.reqSkill[1]]
            local curRank = (type(pInfo) == "table" and tonumber(pInfo[2])) or 0
            local needRank = tonumber(q.reqSkill[2]) or 1
            if curRank >= needRank then
                GameTooltip:AddDoubleLine("Benötigter Skill:", string.format("%d (Du hast: %d)", needRank, curRank), 0.78, 0.78, 0.78, 0.35, 1, 0.45)
            else
                GameTooltip:AddDoubleLine("Benötigter Skill:", string.format("%d (Du hast: %d)", needRank, curRank), 0.78, 0.78, 0.78, 1, 0.60, 0.25)
            end
        end
    end

    GameTooltip:AddDoubleLine("Gebiet:", q.zoneName or "Unbekannt", 0.78, 0.78, 0.78, 1, 1, 1)
    local starter = ns.GetQuestStarterText and ns.GetQuestStarterText(q) or ""
    if starter ~= "" then
        GameTooltip:AddDoubleLine("Questgeber / Start:", starter, 0.78, 0.78, 0.78, 0.9, 0.9, 0.9)
    end

    if q.objectivesText and q.objectivesText ~= "" then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Aufgabe:", 1, 0.82, 0)
        GameTooltip:AddLine("  " .. q.objectivesText, 0.9, 0.9, 0.9, true)
    end

    if type(q.repReward) == "table" and #q.repReward > 0 then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Ruf-Belohnung:", 0.45, 0.88, 1)
        for i = 1, #q.repReward do
            local pair = q.repReward[i]
            if type(pair) == "table" and pair[1] and pair[2] and pair[2] ~= 0 then
                local fName = ns.GetReputationName and ns.GetReputationName(pair[1]) or ("Fraktion #" .. tostring(pair[1]))
                local sign = pair[2] > 0 and "+" or ""
                GameTooltip:AddLine(string.format("  %s%d %s", sign, pair[2], fName), 0.35, 1, 0.55)
            end
        end
    end

    local gold = ns.GetKnownQuestGold and ns.GetKnownQuestGold(q.id) or nil
    if gold and gold > 0 then
        GameTooltip:AddDoubleLine("Gold-Belohnung:", ns.FormatMoney(gold), 1, 0.85, 0.2, 1, 1, 1)
    end

    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Linksklick: Startpunkt auf der Weltkarte zeigen", 0.35, 0.85, 1)
    GameTooltip:AddLine("Rechtsklick: Quest manuell abhaken", 0.4, 1, 0.6)
    GameTooltip:AddLine("Strg+Linksklick: Wowhead-Link (Forever) öffnen", 0.75, 0.65, 1)
    GameTooltip:AddLine("Shift-Klick: Quest in den Chat verlinken", 0.65, 0.75, 0.95)
    GameTooltip:Show()
end

function CQ.updateRows()
    if not CQ.scroll then return end
    FauxScrollFrame_Update(CQ.scroll, #CQ.rowsData, CQ.NUM_ROWS, CQ.ROW_H)
    local offset = FauxScrollFrame_GetOffset(CQ.scroll)

    for i = 1, CQ.NUM_ROWS do
        local r = CQ.rowsUI[i]
        local d = CQ.rowsData[i + offset]
        if not d then
            r:Hide()
        else
            r.data = d
            r:Show()
            local q = d.quest
            local isDone = ns.IsStatusDone(d.status)
            local col = isDone and "|cff80e88f"
                or (d.status == "active" and "|cffffe066")
                or "|cffffffff"

            local tag = ""
            if q.charKind == "class" then
                local clsLbl = (q.reqClasses and q.reqClasses > 0 and ns.GetClassNamesForMask and ns.GetClassNamesForMask(q.reqClasses))
                    or ns.playerClassName or "Klasse"
                tag = " |cff66ccff[" .. clsLbl .. "]|r"
            elseif q.profName and q.profName ~= "" then
                tag = " |cffdeb887[" .. q.profName .. "]|r"
            else
                tag = " |cffdeb887[Beruf]|r"
            end

            r.left:SetText(string.format("%s |cff999999[%d]|r %s%s|r%s",
                statusIcon(d.status), q.level or 0, col, q.name or "Quest", tag))
            r.right:SetText("|cffbbbbbb" .. (d.rightText or "") .. "|r")
        end
    end
end

function CQ.refresh()
    if not CQ.frame or not CQ.frame:IsShown() then return end
    ns.UpdatePlayerInfo()
    local pf = ns.playerFaction
    local pRace = (ns.playerRaceName and ns.playerRaceName ~= "") and ns.playerRaceName or "?"
    local pClass = (ns.playerClassName and ns.playerClassName ~= "") and ns.playerClassName or "?"
    local profsTxt = ns.GetPlayerLearnedProfessionsText and ns.GetPlayerLearnedProfessionsText() or "?"

    if CQ.subText then
        CQ.subText:SetText(string.format("%s · %s · %s · Berufe: |cffffd100%s|r",
            ns.GetFactionLabel(pf), pRace, pClass, profsTxt))
    end

    if not ns.scannerReady then
        wipe(CQ.rowsData)
        if CQ.barText then CQ.barText:SetText("Datenbank wird geladen...") end
        if CQ.countText then CQ.countText:SetText("") end
        CQ.updateRows()
        return
    end

    local db = DinoQuestfortschrittDB
    local kind = (db.ui and db.ui.charQKind) or "all"
    local flt  = (db.ui and db.ui.charQFilter) or "missing"
    local qNorm = ns.norm(CQ.searchTxt)
    local comp = ns.GetCompletionTable(pf)
    local profsMap = ns.GetPlayerProfessionsMap and ns.GetPlayerProfessionsMap() or {}

    for k, b in pairs(CQ.kindBtns) do
        if k == kind then b:LockHighlight() else b:UnlockHighlight() end
    end
    for k, b in pairs(CQ.filterBtns) do
        if k == flt then b:LockHighlight() else b:UnlockHighlight() end
    end

    wipe(CQ.rowsData)
    local totalAvail, doneAvail, totalClass, totalProf = 0, 0, 0, 0

    for i = 1, #(ns.charQuests or {}) do
        local q = ns.charQuests[i]
        if ns.IsCharQuestAvailableForPlayer and ns.IsCharQuestAvailableForPlayer(q, profsMap) then
            totalAvail = totalAvail + 1
            if q.charKind == "class" then totalClass = totalClass + 1 else totalProf = totalProf + 1 end
            local st = ns.GetQuestStatus(q, pf, comp)
            local isDone = ns.IsStatusDone(st)
            if isDone then doneAvail = doneAvail + 1 end

            local passKind = (kind == "all") or (q.charKind == kind)
            local passFlt = (flt == "all") or (flt == "missing" and not isDone) or (flt == "completed" and isDone)
            if passKind and passFlt then
                local rTxt = CQ.getRightText(q)
                local match = (qNorm == "")
                    or (q.normName and q.normName:find(qNorm, 1, true))
                    or (q.normZone and q.normZone:find(qNorm, 1, true))
                    or (q.profName and ns.norm(q.profName):find(qNorm, 1, true))
                    or ns.norm(rTxt):find(qNorm, 1, true)
                    or tostring(q.id) == qNorm
                if match then
                    CQ.rowsData[#CQ.rowsData + 1] = {
                        quest     = q,
                        status    = st,
                        rightText = rTxt,
                    }
                end
            end
        end
    end

    if CQ.bar then
        CQ.bar:SetMinMaxValues(0, math.max(1, totalAvail))
        CQ.bar:SetValue(doneAvail)
        if doneAvail >= totalAvail and totalAvail > 0 then
            CQ.bar:SetStatusBarColor(0.18, 0.78, 0.30)
        elseif pf == "Horde" then
            CQ.bar:SetStatusBarColor(0.85, 0.22, 0.20)
        else
            CQ.bar:SetStatusBarColor(0.20, 0.52, 0.92)
        end
    end
    if CQ.barText then
        CQ.barText:SetText(string.format("%d / %d Char-Quests erledigt (%s)",
            doneAvail, totalAvail, ns.FormatPercent(doneAvail, totalAvail)))
    end
    if CQ.countText then
        CQ.countText:SetText(string.format(
            "Passend für %s: |cffffffff%d|r angezeigt (Klasse: |cff66ccff%d|r · Berufe: |cffdeb887%d|r · Offen: |cffffaa44%d|r) · Klick: Karte",
            (ns.GetPlayerDisplayName and ns.GetPlayerDisplayName()) or UnitName("player") or "Char", #CQ.rowsData, totalClass, totalProf, math.max(0, totalAvail - doneAvail)
        ))
    end
    CQ.updateRows()
end

function CQ.build()
    if CQ.frame then return end

    local f = CreateFrame("Frame", "DinoQuestfortschrittCharQFrame", UIParent, BACKDROP)
    f:SetSize(CQ.W, CQ.H)
    f:SetPoint("CENTER", 30, -15)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:EnableMouse(true)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        self.userMoved = true
    end)
    f:SetScript("OnShow", CQ.refresh)
    setDialogBackdrop(f)
    tinsert(UISpecialFrames, "DinoQuestfortschrittCharQFrame")
    CQ.frame = f

    local closeBtn = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    closeBtn:SetPoint("TOPRIGHT", -5, -5)

    local hdr = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    hdr:SetPoint("TOPLEFT", 18, -14)
    hdr:SetText(ns.ICON_CHARQ .. " Klassen- & Berufs-Quests (Mein Charakter)")

    CQ.subText = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    CQ.subText:SetPoint("TOPLEFT", 18, -33)
    CQ.subText:SetPoint("RIGHT", -18, 0)
    CQ.subText:SetJustifyH("LEFT")

    local barBg = CreateFrame("Frame", nil, f, BACKDROP)
    barBg:SetPoint("TOPLEFT", 16, -49)
    barBg:SetPoint("TOPRIGHT", -16, -49)
    barBg:SetHeight(20)
    setBoxBackdrop(barBg, 0.04, 0.04, 0.06, 0.90, 0.45, 0.45, 0.45)

    CQ.bar = CreateFrame("StatusBar", nil, barBg)
    CQ.bar:SetPoint("TOPLEFT", 3, -3)
    CQ.bar:SetPoint("BOTTOMRIGHT", -3, 3)
    CQ.bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    CQ.bar:SetMinMaxValues(0, 1)
    CQ.bar:SetValue(0)
    addBarSheen(CQ.bar)

    CQ.barText = CQ.bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    CQ.barText:SetPoint("CENTER")

    local function setCK(k)
        DinoQuestfortschrittDB.ui.charQKind = k
        resetScroll(CQ.scroll)
        CQ.refresh()
    end
    local bkAll = makeBtn(f, "Alle", 48, 20)
    bkAll:SetPoint("TOPLEFT", 18, -75)
    bkAll:SetScript("OnClick", function() setCK("all") end)

    local bkCls = makeBtn(f, "Klasse", 62, 20)
    bkCls:SetPoint("LEFT", bkAll, "RIGHT", 4, 0)
    bkCls:SetScript("OnClick", function() setCK("class") end)

    local bkProf = makeBtn(f, "Berufe", 62, 20)
    bkProf:SetPoint("LEFT", bkCls, "RIGHT", 4, 0)
    bkProf:SetScript("OnClick", function() setCK("profession") end)

    CQ.kindBtns = { all = bkAll, class = bkCls, profession = bkProf }

    local function setCF(flt)
        DinoQuestfortschrittDB.ui.charQFilter = flt
        resetScroll(CQ.scroll)
        CQ.refresh()
    end
    local bfMiss = makeBtn(f, "Fehlt", 56, 20)
    bfMiss:SetPoint("LEFT", bkProf, "RIGHT", 12, 0)
    bfMiss:SetScript("OnClick", function() setCF("missing") end)

    local bfAll = makeBtn(f, "Alle", 48, 20)
    bfAll:SetPoint("LEFT", bfMiss, "RIGHT", 4, 0)
    bfAll:SetScript("OnClick", function() setCF("all") end)

    local bfDone = makeBtn(f, "Erledigt", 68, 20)
    bfDone:SetPoint("LEFT", bfAll, "RIGHT", 4, 0)
    bfDone:SetScript("OnClick", function() setCF("completed") end)

    CQ.filterBtns = { missing = bfMiss, all = bfAll, completed = bfDone }

    local sb = makeSearchBox(f, "DinoQFCharQSearch", 205, "Quest, Beruf, Gebiet...", function(txt)
        CQ.searchTxt = txt
        resetScroll(CQ.scroll)
        CQ.refresh()
    end)
    sb:SetPoint("TOPRIGHT", -18, -75)

    local colL = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    colL:SetPoint("TOPLEFT", 24, -101)
    colL:SetText("Quest (Klasse / Beruf)")

    local colR = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    colR:SetPoint("TOPRIGHT", -38, -101)
    colR:SetText("Gebiet & Questgeber")

    local box = CreateFrame("Frame", nil, f, BACKDROP)
    box:SetPoint("TOPLEFT", 16, -115)
    box:SetPoint("BOTTOMRIGHT", -16, 34)
    setBoxBackdrop(box, 0.04, 0.04, 0.06, 0.88, 0.42, 0.42, 0.42)

    CQ.scroll = CreateFrame("ScrollFrame", "DinoQFCharQScroll", box, "FauxScrollFrameTemplate")
    CQ.scroll:SetPoint("TOPLEFT", 4, -4)
    CQ.scroll:SetPoint("BOTTOMRIGHT", -24, 4)
    CQ.scroll:SetScript("OnVerticalScroll", function(self, offset)
        FauxScrollFrame_OnVerticalScroll(self, offset, CQ.ROW_H, CQ.updateRows)
    end)

    for i = 1, CQ.NUM_ROWS do
        local r = CreateFrame("Button", nil, box)
        r:SetHeight(CQ.ROW_H)
        r:SetPoint("TOPLEFT", 6, -4 - (i - 1) * CQ.ROW_H)
        r:SetPoint("TOPRIGHT", -26, -4 - (i - 1) * CQ.ROW_H)
        r:RegisterForClicks("LeftButtonUp", "RightButtonUp")

        local hl = r:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 0.85, 0.3, 0.14)

        if i % 2 == 0 then
            local alt = r:CreateTexture(nil, "BACKGROUND")
            alt:SetAllPoints()
            alt:SetColorTexture(1, 1, 1, 0.025)
        end

        r.right = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        r.right:SetPoint("RIGHT", -4, 0)
        r.right:SetWidth(215)
        r.right:SetJustifyH("RIGHT")
        if r.right.SetWordWrap then r.right:SetWordWrap(false) end

        r.left = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.left:SetPoint("LEFT", 4, 0)
        r.left:SetPoint("RIGHT", r.right, "LEFT", -8, 0)
        r.left:SetJustifyH("LEFT")
        if r.left.SetWordWrap then r.left:SetWordWrap(false) end

        r:SetScript("OnClick", function(self, btn)
            if not self.data or not self.data.quest then return end
            local q = self.data.quest
            local pf = ns.playerFaction
            if IsModifiedClick("CHATLINK") then
                ns.TryInsertQuestLink(q.id, q.name, q.level)
            elseif IsControlKeyDown() then
                showWowheadCopyPopup(q)
            elseif btn == "RightButton" then
                ns.ToggleManualQuestDone(q.id, pf, q.name)
            else
                ns.ShowQuestStartOnMap(q, pf, false)
            end
        end)
        r:SetScript("OnEnter", function(self)
            if self.data and self.data.quest then
                CQ.showTooltip(self, self.data.quest, ns.GetPlayerProfessionsMap and ns.GetPlayerProfessionsMap() or {})
            end
        end)
        r:SetScript("OnLeave", GameTooltip_Hide)

        CQ.rowsUI[i] = r
    end

    CQ.countText = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    CQ.countText:SetPoint("BOTTOMLEFT", 18, 12)
    CQ.countText:SetPoint("RIGHT", -18, 0)
    CQ.countText:SetJustifyH("LEFT")

    applyFontSize()
    f:Hide()
end

local function buildDropsWindow()
    if dropsFrame then return end

    dropsFrame = CreateFrame("Frame", "DinoQuestfortschrittDropsFrame", UIParent, BACKDROP)
    dropsFrame:SetSize(DROPS_W, DROPS_H)
    dropsFrame:SetPoint("CENTER", 60, -20)
    dropsFrame:SetFrameStrata("FULLSCREEN_DIALOG")
    dropsFrame:EnableMouse(true)
    dropsFrame:SetMovable(true)
    dropsFrame:SetClampedToScreen(true)
    dropsFrame:RegisterForDrag("LeftButton")
    dropsFrame:SetScript("OnDragStart", dropsFrame.StartMoving)
    dropsFrame:SetScript("OnDragStop", dropsFrame.StopMovingOrSizing)
    dropsFrame:SetScript("OnShow", refreshDropsWindow)
    setDialogBackdrop(dropsFrame)
    tinsert(UISpecialFrames, "DinoQuestfortschrittDropsFrame")

    local closeBtn = CreateFrame("Button", nil, dropsFrame, "UIPanelCloseButton")
    closeBtn:SetPoint("TOPRIGHT", -5, -5)

    local hdr = dropsFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    hdr:SetPoint("TOPLEFT", 18, -16)
    hdr:SetText(ns.ICON_DROPS .. " Quest-Drops (WoW Forever)")

    local function setDM(m)
        DinoQuestfortschrittDB.ui.dropMode = m
        resetScroll(dropScroll)
        refreshDropsWindow()
    end
    local bStart = makeBtn(dropsFrame, "Starter-Drops", 104, 21)
    bStart:SetPoint("TOPLEFT", 16, -44)
    bStart:SetScript("OnClick", function() setDM("starter") end)

    local bObj = makeBtn(dropsFrame, "Sammel-Drops", 104, 21)
    bObj:SetPoint("LEFT", bStart, "RIGHT", 4, 0)
    bObj:SetScript("OnClick", function() setDM("objective") end)

    local bAllM = makeBtn(dropsFrame, "Beide", 56, 21)
    bAllM:SetPoint("LEFT", bObj, "RIGHT", 4, 0)
    bAllM:SetScript("OnClick", function() setDM("all") end)
    dropModeBtns.starter, dropModeBtns.objective, dropModeBtns.all = bStart, bObj, bAllM

    local function setDF(f)
        DinoQuestfortschrittDB.ui.dropFilter = f
        resetScroll(dropScroll)
        refreshDropsWindow()
    end
    local bfMiss = makeBtn(dropsFrame, "Offen " .. ns.CROSS_SMALL, 74, 21)
    bfMiss:SetPoint("LEFT", bAllM, "RIGHT", 10, 0)
    bfMiss:SetScript("OnClick", function() setDF("missing") end)

    local bfAll = makeBtn(dropsFrame, "Alle", 52, 21)
    bfAll:SetPoint("LEFT", bfMiss, "RIGHT", 4, 0)
    bfAll:SetScript("OnClick", function() setDF("all") end)
    dropStatBtns.missing, dropStatBtns.all = bfMiss, bfAll

    local sb = makeSearchBox(dropsFrame, "DinoQFDropSearch", 165, "Item / Mob / Gebiet...", function(txt)
        dropSearchTxt = txt
        resetScroll(dropScroll)
        refreshDropsWindow()
    end)
    sb:SetPoint("TOPRIGHT", -18, -44)

    local listBox = CreateFrame("Frame", nil, dropsFrame, BACKDROP)
    listBox:SetPoint("TOPLEFT", 16, -70)
    listBox:SetPoint("BOTTOMRIGHT", -16, 34)
    setBoxBackdrop(listBox, 0.05, 0.05, 0.07, 0.78, 0.45, 0.45, 0.45)

    dropScroll = CreateFrame("ScrollFrame", "DinoQFDropsScroll", listBox, "FauxScrollFrameTemplate")
    dropScroll:SetPoint("TOPLEFT", 4, -5)
    dropScroll:SetPoint("BOTTOMRIGHT", -26, 5)
    dropScroll:SetScript("OnVerticalScroll", function(self, offset)
        FauxScrollFrame_OnVerticalScroll(self, offset, DROP_ROW_H, updateDropRows)
    end)

    for i = 1, DROP_NUM_ROWS do
        local r = CreateFrame("Button", nil, listBox)
        r:SetHeight(DROP_ROW_H)
        r:SetPoint("TOPLEFT", 8, -6 - (i - 1) * DROP_ROW_H)
        r:SetPoint("RIGHT", -28, 0)
        r:RegisterForClicks("LeftButtonUp", "RightButtonUp")

        if i % 2 == 0 then
            local st = r:CreateTexture(nil, "BACKGROUND")
            st:SetAllPoints()
            st:SetColorTexture(1, 1, 1, 0.03)
        end

        r.territoryBg = r:CreateTexture(nil, "BACKGROUND", nil, 2)
        r.territoryBg:SetAllPoints()
        r.territoryBg:Hide()

        local hl = r:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
        hl:SetBlendMode("ADD")
        hl:SetAlpha(0.45)

        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(18, 18)
        r.icon:SetPoint("LEFT", 2, 0)
        r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

        r.right = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.right:SetPoint("RIGHT", -4, 0)
        r.right:SetWidth(175)
        r.right:SetJustifyH("RIGHT")
        if r.right.SetWordWrap then r.right:SetWordWrap(false) end

        r.left = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.left:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
        r.left:SetPoint("RIGHT", r.right, "LEFT", -6, 0)
        r.left:SetJustifyH("LEFT")
        if r.left.SetWordWrap then r.left:SetWordWrap(false) end

        r:SetScript("OnClick", function(self)
            if not self.data or not self.data.drop then return end
            local dRec = self.data.drop
            if IsModifiedClick("CHATLINK") then
                ns.TryInsertItemLink(dRec.itemId, dRec.itemName)
            elseif dRec.quest and dRec.quest.zoneId then
                ns.ShowUI()
                ns.JumpToZone(dRec.quest.zoneId)
            end
        end)
        r:SetScript("OnEnter", function(self)
            if self.data and self.data.drop then
                showDropTooltip(self, self.data.drop, ns.GetViewFaction())
            end
        end)
        r:SetScript("OnLeave", GameTooltip_Hide)

        dropRowsUI[i] = r
    end

    dropCountText = dropsFrame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    dropCountText:SetPoint("BOTTOMLEFT", 18, 14)

    applyFontSize()
    dropsFrame:Hide()
end

-- ------------------------------------------------------------------ Extra-Fenster 2: Einstellungen
local function refreshSettingsWindow()
    if not settingsFrame or not settingsFrame:IsShown() or not DinoQuestfortschrittDB then return end
    local db = DinoQuestfortschrittDB
    local vf = ns.GetViewFaction()

    for fKey, b in pairs(factionChoiceBtns) do
        if fKey == vf then b:LockHighlight() else b:UnlockHighlight() end
    end
    if profileUi.hdr then
        local pName = (ns.GetPlayerDisplayName and ns.GetPlayerDisplayName()) or UnitName("player") or "Char"
        profileUi.hdr:SetText("Profil:")
        if profileUi.val then
            profileUi.val:SetText("|cff33ff66" .. pName .. "|r")
        end
    end
    for k, chk in pairs(settingsChecks) do
        if k == "minimapShow" then
            chk:SetChecked(not db.minimap.hide)
        else
            chk:SetChecked(db.settings[k] and true or false)
        end
    end

    if charInfoText then
        local list = {}
        -- 1. Allgemeine Fraktions- & Quest-Statistik
        if ns.scannerReady then
            local sum = ns.GetFactionSummary(vf)
            local dDone, dTotal = 0, 0
            local comp = ns.GetCompletionTable(vf)
            for _, dRec in ipairs(ns.dungeons or {}) do
                for _, q in ipairs(dRec.quests) do
                    if ns.IsQuestIncludedForFaction(q, vf) then
                        dTotal = dTotal + 1
                        if ns.IsStatusDone(ns.GetQuestStatus(q, vf, comp)) then
                            dDone = dDone + 1
                        end
                    end
                end
            end
            local manualCount = ns.GetActiveManualCount and ns.GetActiveManualCount(vf) or 0
            local activeLogCount = 0
            for _, v in pairs(ns.activeQuestLog or {}) do
                if v then activeLogCount = activeLogCount + 1 end
            end

            local pName = (ns.GetPlayerDisplayName and ns.GetPlayerDisplayName()) or UnitName("player") or "Char"
            local profModeTxt = (vf == ns.playerFaction)
                and string.format("|cff33ff66%s|r", pName)
                or string.format("|cff66ccffFremde Fraktion (%s)|r", vf == "Horde" and "Horde" or "Allianz")
            list[#list + 1] = "|cffffd100Profil:|r " .. profModeTxt
            list[#list + 1] = string.format("|cffffd100Gesamt (%s):|r  |cffffffff%d / %d|r Quests (%s)  ·  |cff33ff66%d / %d|r Gebiete auf 100%%",
                vf == "Horde" and "Horde" or "Allianz",
                sum.done, sum.total, ns.FormatPercent(sum.done, sum.total),
                sum.zonesComplete, sum.zonesTotal)
            list[#list + 1] = string.format("|cffffd100Dungeons:|r |cffffffff%d / %d|r (%s)  ·  |cffffd100Offen:|r %d  ·  |cffffd100Questlog:|r %d  ·  |cffffd100Manuell:|r %d",
                dDone, dTotal, ns.FormatPercent(dDone, dTotal), sum.missing, activeLogCount, manualCount)
        end

        -- 2. Erfasste Charaktere dieser Fraktion
        local charLines = {}
        for cKey, cRec in pairs(db.chars or {}) do
            if cRec.faction == vf then
                local srcComp = (cKey == ns.playerKey and DinoQuestfortschrittCharDB and DinoQuestfortschrittCharDB.completed) or cRec.completed or {}
                local n = 0
                for _, v in pairs(srcComp) do if v then n = n + 1 end end
                local rcLabel = ((cRec.race and cRec.race ~= "") and (cRec.race .. " ") or "") .. (cRec.class or "")
                local isCur = (cKey == ns.playerKey) and " |cff33ff66(aktiv)|r" or ""
                charLines[#charLines + 1] = string.format("- %s%s (Stufe %d %s): |cffffffff%d|r Quests (gesamt)",
                    cRec.name or "?", isCur, cRec.level or 1, rcLabel, n)
            end
        end
        if #charLines > 0 then
            table.sort(charLines)
            list[#list + 1] = " "
            for i = 1, math.min(#charLines, 8) do
                list[#list + 1] = charLines[i]
            end
        end
        charInfoText:SetText(table.concat(list, "\n"))
    end
end

-- ------------------------------------------------------------------ Extra-Fenster 4: Quest-ID prüfen & Taschen-Quest-Items
local function showBagItemTooltip(owner, rec)
    if not rec then return end
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:AddDoubleLine(
        "|T" .. tostring(rec.icon or ns.GetItemIconSafe(rec.itemId)) .. ":16:16:0:0|t |cffffd100" .. tostring(rec.name) .. "|r",
        string.format("|cff888888Item #%d|r", rec.itemId or 0)
    )
    GameTooltip:AddDoubleLine("Tasche / Platz:", string.format("Tasche %d, Platz %d (x%d)", (rec.bag or 0) + 1, rec.slot or 1, rec.count or 1), 0.8, 0.8, 0.8, 1, 1, 1)

    if rec.status == "obsolete" then
        GameTooltip:AddLine("|cffff5555Kann weg! Alle zugehörigen Quests sind bereits abgeschlossen.|r", 1, 0.4, 0.4, true)
    elseif rec.status == "active" then
        GameTooltip:AddLine("|cffffe066Behalten: Zugehörige Quest ist aktuell in deinem Questlog.|r", 1, 0.9, 0.4, true)
    elseif rec.status == "needed" then
        GameTooltip:AddLine("|cff33ff66Wird noch gebraucht: Mindestens eine zugehörige Quest ist noch offen.|r", 0.4, 1, 0.5, true)
    elseif rec.status == "keep" then
        if rec.keepNote then
            GameTooltip:AddLine("|cff66ccffBehalten:|r " .. rec.keepNote, 0.5, 0.85, 1, true)
        else
            GameTooltip:AddLine("|cff66ccffBehalten: Wichtiger Schlüssel / wiederverwendbarer Zugangsgegenstand.|r", 0.5, 0.85, 1, true)
        end
    else
        GameTooltip:AddLine("|cff9d9d9dKeine Quest-Zuordnung in QuestieDB (Sonder-Item / Schlüssel - im Zweifel behalten).|r", 0.75, 0.75, 0.75, true)
    end

    if type(rec.quests) == "table" and #rec.quests > 0 then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Zugehörige Quests (lt. WoW-Server):", 1, 0.82, 0)
        for i = 1, math.min(#rec.quests, 8) do
            local qd = rec.quests[i]
            local stTxt = (qd.status == "completed" and (ns.GREEN .. "Erledigt|r"))
                or (qd.status == "active" and "|cffffe066Im Questlog|r")
                or (ns.RED .. "Noch offen|r")
            local zInfo = qd.zone and (" |cff9d9d9d(" .. qd.zone .. ")|r") or ""
            GameTooltip:AddDoubleLine(
                string.format("  %s [%d] %s (#%d)%s", statusIcon(qd.status), qd.level or 0, qd.name or "?", qd.id or 0, zInfo),
                stTxt
            )
        end
    end

    GameTooltip:AddLine(" ")
    if rec.firstOpenQuest then
        GameTooltip:AddLine("Linksklick: Offene Quest auf der Karte zeigen · Shift-Klick: Itemlink in Chat", 0.65, 0.85, 1)
    else
        GameTooltip:AddLine("Shift-Klick: Itemlink in den Chat einfügen", 0.65, 0.85, 1)
    end
    GameTooltip:Show()
end

local function updateBagRows()
    if not bagScroll then return end
    FauxScrollFrame_Update(bagScroll, #bagRowsData, BAG_NUM_ROWS, BAG_ROW_H)
    local offset = FauxScrollFrame_GetOffset(bagScroll)

    for i = 1, BAG_NUM_ROWS do
        local r = bagRowsUI[i]
        local rec = bagRowsData[i + offset]
        if not rec then
            r:Hide()
        else
            r.data = rec
            r:Show()
            r.icon:SetTexture(rec.icon or ns.GetItemIconSafe(rec.itemId))
            r.obsBg:SetShown(rec.status == "obsolete")

            local cntTxt = (rec.count and rec.count > 1) and (" |cffccccccx" .. rec.count .. "|r") or ""
            local qHint = ""
            if rec.quests and rec.quests[1] then
                qHint = " |cff999999- " .. (rec.quests[1].name or "") .. "|r"
            end
            local nameCol = (rec.status == "obsolete" and "|cffff8080")
                or (rec.status == "needed" and "|cff88ff99")
                or (rec.status == "active" and "|cffffe066")
                or (rec.status == "keep" and "|cff70c4ff")
                or "|cffffffff"
            r.left:SetText(string.format("%s%s|r%s%s", nameCol, rec.name or "?", cntTxt, qHint))

            local badge
            if rec.status == "obsolete" then
                badge = "|cffff5555Kann weg! (erledigt)|r"
            elseif rec.status == "needed" then
                badge = "|cff33ff66Wird gebraucht|r"
            elseif rec.status == "active" then
                badge = "|cffffe066Im Questlog|r"
            elseif rec.status == "keep" then
                if rec.itemId == 9173 then
                    badge = "|cff66ccffBehalten (Teleporter)|r"
                elseif rec.keepNote then
                    badge = "|cff66ccffBehalten (Zugang)|r"
                else
                    badge = "|cff66ccffBehalten (Schlüssel)|r"
                end
            else
                badge = "|cff9d9d9dSonder-Item|r"
            end
            r.right:SetText(badge)
        end
    end
end

local function refreshCheckWindow()
    if not checkFrame or not checkFrame:IsShown() then return end
    if not ns.ScanBagQuestItems then return end

    local list, obsoleteCount = ns.ScanBagQuestItems()
    bagRowsData = list or {}
    if bagHeaderText then
        if #bagRowsData == 0 then
            bagHeaderText:SetText("Quest-Items in deinen Taschen: |cff33ff66Keine gefunden|r")
        elseif obsoleteCount > 0 then
            bagHeaderText:SetText(string.format("Quest-Items in deinen Taschen: |cffffffff%d|r  ·  |cffff5555%d können weg (Quest erledigt)|r", #bagRowsData, obsoleteCount))
        else
            bagHeaderText:SetText(string.format("Quest-Items in deinen Taschen: |cffffffff%d|r  ·  |cff33ff66Alle noch benötigt / aktiv|r", #bagRowsData))
        end
    end
    updateBagRows()
end

ns.RefreshCheckWindow = refreshCheckWindow

local function buildCheckWindow()
    if checkFrame then return end

    checkFrame = CreateFrame("Frame", "DinoQuestfortschrittCheckFrame", UIParent, BACKDROP)
    checkFrame:SetSize(CHECK_W, CHECK_H)
    checkFrame:SetPoint("CENTER", 0, 10)
    checkFrame:SetFrameStrata("FULLSCREEN_DIALOG")
    checkFrame:EnableMouse(true)
    checkFrame:SetMovable(true)
    checkFrame:SetClampedToScreen(true)
    checkFrame:RegisterForDrag("LeftButton")
    checkFrame:SetScript("OnDragStart", checkFrame.StartMoving)
    checkFrame:SetScript("OnDragStop", checkFrame.StopMovingOrSizing)
    checkFrame:SetScript("OnShow", refreshCheckWindow)
    setDialogBackdrop(checkFrame)
    tinsert(UISpecialFrames, "DinoQuestfortschrittCheckFrame")

    local closeBtn = CreateFrame("Button", nil, checkFrame, "UIPanelCloseButton")
    closeBtn:SetPoint("TOPRIGHT", -5, -5)

    local hdr = checkFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    hdr:SetPoint("TOPLEFT", 18, -16)
    hdr:SetText(ns.CHECK_SMALL .. " Quest-ID & Taschen-Items prüfen")

    local sub = checkFrame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    sub:SetPoint("TOPLEFT", 18, -36)
    sub:SetPoint("RIGHT", -18, 0)
    sub:SetJustifyH("LEFT")
    sub:SetText("Direkte Prüfung beim WoW-Server (ohne Questie) + Check deiner Quest-Items in den Taschen.")

    -- Bereich 1: Quest-ID direkt prüfen
    local box = CreateFrame("Frame", nil, checkFrame, BACKDROP)
    box:SetPoint("TOPLEFT", 16, -54)
    box:SetPoint("TOPRIGHT", -16, -54)
    box:SetHeight(124)
    setBoxBackdrop(box, 0.05, 0.05, 0.07, 0.84, 0.48, 0.46, 0.42)

    local idInput = CreateFrame("EditBox", "DinoQFCheckIdInput", box, "InputBoxTemplate")
    idInput:SetSize(220, 22)
    idInput:SetPoint("TOPLEFT", 16, -12)
    idInput:SetAutoFocus(false)
    local idPh = idInput:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    idPh:SetPoint("LEFT", 4, 0)
    idPh:SetText("Quest-ID einfügen (z.B. 1234)")
    idInput:SetScript("OnTextChanged", function(self)
        idPh:SetShown((self:GetText() or "") == "")
    end)

    local resBox = CreateFrame("Frame", nil, box, BACKDROP)
    resBox:SetPoint("TOPLEFT", 10, -40)
    resBox:SetPoint("BOTTOMRIGHT", -10, 10)
    setBoxBackdrop(resBox, 0.03, 0.04, 0.06, 0.85, 0.35, 0.38, 0.45)

    local idResText = resBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    idResText:SetPoint("TOPLEFT", 10, -8)
    idResText:SetPoint("RIGHT", -10, 0)
    idResText:SetJustifyH("LEFT")
    idResText:SetText("|cffccccccKopiere eine Quest-ID (oder WoWHead-Link) hinein und klicke 'Prüfen'.|r")

    local lastCheckedId, lastCheckedName = nil, nil
    local bManual = makeBtn(resBox, "Trotzdem manuell abhaken", 180, 20)
    bManual:SetPoint("BOTTOMRIGHT", -6, 6)
    bManual:Hide()
    bManual:SetScript("OnClick", function()
        if not lastCheckedId then return end
        local nowDone = ns.ToggleManualQuestDone(lastCheckedId, ns.GetViewFaction(), lastCheckedName)
        if nowDone then
            idResText:SetText(string.format("%s '%s' (#%d) wurde %smanuell als erledigt|r abgehakt.",
                ns.CHECK_SMALL, tostring(lastCheckedName or "Quest"), lastCheckedId, ns.CYAN))
            bManual:Hide()
            refreshCheckWindow()
        end
    end)

    local function runDirectIdCheck()
        local txt = idInput:GetText() or ""
        idInput:ClearFocus()
        if txt == "" then
            idResText:SetText("|cffffaa44Bitte erst eine Quest-ID eingeben oder per Strg+V einfügen.|r")
            bManual:Hide()
            return
        end
        local isDone, _, msg, qid, qName = ns.CheckQuestCompletedDirect(txt, false)
        lastCheckedId, lastCheckedName = qid, qName
        idResText:SetText(msg or "")
        if (not isDone) and qid and qid > 0 and not ns.IsManualQuestDone(qid, ns.GetViewFaction()) then
            bManual:Show()
        else
            bManual:Hide()
        end
        refreshCheckWindow()
    end
    idInput:SetScript("OnEnterPressed", runDirectIdCheck)
    idInput:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)

    local bCheckId = makeBtn(box, "Prüfen", 74, 22)
    bCheckId:SetPoint("LEFT", idInput, "RIGHT", 8, 0)
    bCheckId:SetScript("OnClick", runDirectIdCheck)

    local bCheckAll = makeBtn(box, "Alle offenen prüfen", 160, 22)
    bCheckAll:SetPoint("LEFT", bCheckId, "RIGHT", 6, 0)
    bCheckAll:SetScript("OnClick", function()
        bManual:Hide()
        local found = ns.VerifyAllOpenQuestsDirect()
        if found > 0 then
            idResText:SetText(string.format("%s %s%d bisher offene Quests|r direkt vom WoW-Server bestätigt & markiert!", ns.CHECK_SMALL, ns.GREEN, found))
        else
            idResText:SetText(ns.CHECK_SMALL .. " Alle vom WoW-Server bestätigten Quests dieses Charakters sind bereits erfasst.")
        end
        refreshCheckWindow()
    end)
    bCheckAll:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Alle offenen Quests direkt prüfen", 1, 0.82, 0)
        GameTooltip:AddLine("Prüft jede noch offene Quest direkt über die Blizzard-API (IsQuestFlaggedCompleted) und hakt erledigte automatisch ab.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    bCheckAll:SetScript("OnLeave", GameTooltip_Hide)

    -- Bereich 2: Quest-Items in den Taschen prüfen
    bagHeaderText = checkFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    bagHeaderText:SetPoint("TOPLEFT", 18, -188)
    bagHeaderText:SetText("Quest-Items in deinen Taschen:")

    local bRescanBags = makeBtn(checkFrame, "Taschen neu scannen", 142, 20)
    bRescanBags:SetPoint("TOPRIGHT", -16, -184)
    bRescanBags:SetScript("OnClick", function()
        resetScroll(bagScroll)
        refreshCheckWindow()
    end)

    local bagBox = CreateFrame("Frame", nil, checkFrame, BACKDROP)
    bagBox:SetPoint("TOPLEFT", 16, -208)
    bagBox:SetPoint("BOTTOMRIGHT", -16, 36)
    setBoxBackdrop(bagBox, 0.05, 0.05, 0.07, 0.82, 0.45, 0.45, 0.45)

    bagScroll = CreateFrame("ScrollFrame", "DinoQFBagScroll", bagBox, "FauxScrollFrameTemplate")
    bagScroll:SetPoint("TOPLEFT", 4, -5)
    bagScroll:SetPoint("BOTTOMRIGHT", -26, 5)
    bagScroll:SetScript("OnVerticalScroll", function(self, offset)
        FauxScrollFrame_OnVerticalScroll(self, offset, BAG_ROW_H, updateBagRows)
    end)

    for i = 1, BAG_NUM_ROWS do
        local r = CreateFrame("Button", nil, bagBox)
        r:SetHeight(BAG_ROW_H)
        r:SetPoint("TOPLEFT", 8, -6 - (i - 1) * BAG_ROW_H)
        r:SetPoint("RIGHT", -28, 0)
        r:RegisterForClicks("LeftButtonUp")

        if i % 2 == 0 then
            local st = r:CreateTexture(nil, "BACKGROUND")
            st:SetAllPoints()
            st:SetColorTexture(1, 1, 1, 0.03)
        end

        r.obsBg = r:CreateTexture(nil, "BACKGROUND", nil, 2)
        r.obsBg:SetAllPoints()
        r.obsBg:SetColorTexture(0.90, 0.20, 0.20, 0.16)
        r.obsBg:Hide()

        local hl = r:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
        hl:SetBlendMode("ADD")
        hl:SetAlpha(0.45)

        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(18, 18)
        r.icon:SetPoint("LEFT", 2, 0)
        r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

        r.right = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.right:SetPoint("RIGHT", -4, 0)
        r.right:SetWidth(148)
        r.right:SetJustifyH("RIGHT")
        if r.right.SetWordWrap then r.right:SetWordWrap(false) end

        r.left = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.left:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
        r.left:SetPoint("RIGHT", r.right, "LEFT", -6, 0)
        r.left:SetJustifyH("LEFT")
        if r.left.SetWordWrap then r.left:SetWordWrap(false) end

        r:SetScript("OnClick", function(self)
            local rec = self.data
            if not rec then return end
            if IsModifiedClick("CHATLINK") then
                ns.TryInsertItemLink(rec.itemId, rec.name)
            elseif rec.firstOpenQuest then
                ns.ShowQuestStartOnMap(rec.firstOpenQuest, ns.GetViewFaction(), false)
            end
        end)
        r:SetScript("OnEnter", function(self)
            if self.data then showBagItemTooltip(self, self.data) end
        end)
        r:SetScript("OnLeave", GameTooltip_Hide)

        bagRowsUI[i] = r
    end

    local macroHint = checkFrame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    macroHint:SetPoint("BOTTOMLEFT", 18, 14)
    macroHint:SetPoint("RIGHT", -18, 0)
    macroHint:SetJustifyH("LEFT")
    macroHint:SetText("Makro / Chat:  /dqf check <QuestID>   ·   /dqf <QuestID>   ·   /dqf checkall")

    applyFontSize()
    checkFrame:Hide()
end

-- ------------------------------------------------------------------ Extra-Fenster 5: Eigene Koordinaten auf Karte markieren (Blizzard-Pin + X-Fallback + Chat-Teilen)
local function shareCoordInChat(coord)
    if not coord then return end
    local link = nil
    if coord.usedBlizzPin and C_Map and type(C_Map.GetUserWaypointHyperlink) == "function" then
        local ok, hl = pcall(C_Map.GetUserWaypointHyperlink)
        if ok and type(hl) == "string" and hl ~= "" then
            link = hl
        end
    end
    local msg = link or string.format("[%s (%.1f, %.1f)]", tostring(coord.zoneName or "Karte"), coord.x or 0, coord.y or 0)

    local editBox = ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow()
    if not editBox and ChatEdit_ActivateChat and DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.editBox then
        ChatEdit_ActivateChat(DEFAULT_CHAT_FRAME.editBox)
        editBox = DEFAULT_CHAT_FRAME.editBox
    end
    if ChatEdit_InsertLink and editBox then
        ChatEdit_InsertLink(msg)
    else
        ns.Print("Koordinaten: " .. msg)
    end
end

local function resetCoordsWindowFields(statusMsg)
    lastCustomCoord = nil
    if coordsInputBox then
        coordsInputBox:SetText("")
    end
    if coordsStatusText then
        coordsStatusText:SetText(statusMsg or "|cffaaaaaaKartenmarkierung wurde entfernt.|r")
    end
end

local function syncFromBlizzardWaypoint()
    if not C_Map or type(C_Map.HasUserWaypoint) ~= "function" or type(C_Map.GetUserWaypoint) ~= "function" then
        return false
    end
    if not C_Map.HasUserWaypoint() then
        if lastCustomCoord and lastCustomCoord.usedBlizzPin then
            resetCoordsWindowFields("|cffaaaaaaKartenmarkierung wurde entfernt.|r")
        end
        return false
    end

    local ok, pt = pcall(C_Map.GetUserWaypoint)
    if not ok or type(pt) ~= "table" or not pt.uiMapID or not pt.position then
        return false
    end
    local px, py = pt.position.x, pt.position.y
    if type(pt.position.GetXY) == "function" then
        px, py = pt.position:GetXY()
    end
    if type(px) ~= "number" or type(py) ~= "number" then return false end

    local x, y = px * 100, py * 100
    local info = C_Map.GetMapInfo and C_Map.GetMapInfo(pt.uiMapID)
    local zoneName = (info and info.name) or "Karte"

    lastCustomCoord = {
        uiMapId      = pt.uiMapID,
        x            = x,
        y            = y,
        zoneName     = zoneName,
        usedBlizzPin = true,
    }
    if coordsInputBox then
        coordsInputBox:SetText(string.format("%.1f, %.1f", x, y))
    end
    if coordsStatusText then
        coordsStatusText:SetText(string.format("%s Markierung gesetzt: |cffffffff%s|r |cff33ff66(%.1f, %.1f)|r (Blizzard-Pin)",
            ns.CHECK_SMALL, tostring(zoneName), x, y))
    end
    return true
end

local function clearCustomCoordPin()
    if C_Map and type(C_Map.ClearUserWaypoint) == "function" then
        pcall(C_Map.ClearUserWaypoint)
    end
    if customXPin then
        customXPin.active = false
        customXPin:Hide()
    end
    resetCoordsWindowFields("|cffaaaaaaKartenmarkierung wurde entfernt.|r")
end

local function ensureCustomXPin()
    if customXPin then return customXPin end
    if not WorldMapFrame then return nil end
    local canvas = (type(WorldMapFrame.GetCanvas) == "function" and WorldMapFrame:GetCanvas())
        or (WorldMapFrame.ScrollContainer and WorldMapFrame.ScrollContainer.Child)
    if not canvas then return nil end

    customXAnchor = CreateFrame("Frame", nil, canvas)
    customXAnchor:SetSize(1, 1)

    local host = WorldMapFrame.ScrollContainer or WorldMapFrame
    local pin = CreateFrame("Button", "DinoQuestfortschrittCustomXPin", host)
    pin:SetSize(30, 30)
    pin:EnableMouse(true)
    pin:RegisterForClicks("LeftButtonUp", "RightButtonUp")

    local glow = pin:CreateTexture(nil, "BACKGROUND")
    glow:SetSize(44, 44)
    glow:SetPoint("CENTER")
    glow:SetTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    glow:SetBlendMode("ADD")
    glow:SetVertexColor(1.00, 0.25, 0.25, 0.90)
    pin.glow = glow

    local disc = pin:CreateTexture(nil, "ARTWORK")
    disc:SetSize(24, 24)
    disc:SetPoint("CENTER")
    disc:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    disc:SetVertexColor(0.45, 0.05, 0.05, 0.95)

    local xTxt = pin:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    local fFace = xTxt:GetFont()
    if fFace then xTxt:SetFont(fFace, 16, "THICKOUTLINE") end
    xTxt:SetPoint("CENTER", 0, 0)
    xTxt:SetText("|cffff4d4dX|r")

    pin:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddDoubleLine("|cffff5555Markierte Koordinaten [X]|r",
            string.format("|cff33ff66%.1f, %.1f|r", self.x or 0, self.y or 0))
        if self.zoneName and self.zoneName ~= "" then
            GameTooltip:AddDoubleLine("Gebiet:", tostring(self.zoneName), 0.8, 0.8, 0.8, 1, 1, 1)
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Strg + Linksklick / Rechtsklick: Markierung entfernen", 1, 0.75, 0.45)
        GameTooltip:AddLine("Shift + Klick: Koordinaten im Chat teilen", 0.65, 0.85, 1)
        GameTooltip:Show()
    end)
    pin:SetScript("OnLeave", GameTooltip_Hide)
    pin:SetScript("OnClick", function(self, btn)
        if IsModifiedClick("CHATLINK") then
            shareCoordInChat(lastCustomCoord)
        elseif btn == "RightButton" or IsControlKeyDown() then
            clearCustomCoordPin()
        end
    end)

    customXWatcher = CreateFrame("Frame", nil, WorldMapFrame)
    customXWatcher:SetScript("OnUpdate", function()
        if not pin.active or not WorldMapFrame:IsShown() then
            if pin:IsShown() then pin:Hide() end
            return
        end
        local curMap = type(WorldMapFrame.GetMapID) == "function" and WorldMapFrame:GetMapID() or nil
        if curMap ~= pin.uiMapId then
            if pin:IsShown() then pin:Hide() end
            return
        end
        local c = (type(WorldMapFrame.GetCanvas) == "function" and WorldMapFrame:GetCanvas()) or canvas
        local cw, ch = c:GetWidth(), c:GetHeight()
        if not cw or not ch or cw <= 0 or ch <= 0 then return end

        if customXAnchor:GetParent() ~= c then customXAnchor:SetParent(c) end
        customXAnchor:ClearAllPoints()
        customXAnchor:SetPoint("CENTER", c, "TOPLEFT", (pin.x / 100) * cw, -(pin.y / 100) * ch)

        local wmStrata = WorldMapFrame:GetFrameStrata() or "HIGH"
        local pinStrata = (wmStrata == "FULLSCREEN" or wmStrata == "FULLSCREEN_DIALOG") and "FULLSCREEN" or "DIALOG"
        local topLvl = (WorldMapFrame:GetFrameLevel() or 500) + 2810
        pin:SetFrameStrata(pinStrata)
        pin:SetFrameLevel(math.min(9900, topLvl))
        pin:ClearAllPoints()
        pin:SetPoint("CENTER", customXAnchor, "CENTER", 0, 0)
        if not pin:IsShown() then pin:Show() end
    end)

    pin:Hide()
    customXPin = pin
    return pin
end

local function parseCoordsText(raw)
    local s = tostring(raw or ""):gsub("^%s+", ""):gsub("%s+$", "")
    s = s:gsub("^/way%s+", "")
    if s == "" then return nil end

    -- Deutsche Komma-Dezimalzahlen (z. B. "45,2 63,8" oder "45,2 / 63,8") erkennen
    local xStr, yStr, prefix
    prefix, xStr, yStr = s:match("^(.-)(%d+[.,]%d+)%s*[,/;%s]+%s*(%d+[.,]%d+)%s*$")
    if not xStr then
        prefix, xStr, yStr = s:match("^(.-)(%d+)%s*[,/;%s]+%s*(%d+)%s*$")
    end
    if not xStr or not yStr then return nil end

    local x = tonumber((xStr:gsub(",", ".")))
    local y = tonumber((yStr:gsub(",", ".")))
    if not x or not y or x < 0 or x > 100 or y < 0 or y > 100 then
        return nil
    end
    prefix = (prefix or ""):gsub("^%s+", ""):gsub("[%s,:;/-]+$", "")
    return x, y, (prefix ~= "" and prefix or nil)
end

local function resolveTargetMapForCoords(zonePrefix, preferSelectedZone)
    if zonePrefix and ns.FindZoneByNameText and ns.GetUiMapIdForZone then
        local zId = ns.FindZoneByNameText(zonePrefix)
        if zId then
            local mId = ns.GetUiMapIdForZone(zId)
            if mId then
                local zRec = ns.zones and ns.zones[zId]
                return mId, (zRec and zRec.name) or zonePrefix
            end
        end
    end

    local db = DinoQuestfortschrittDB
    if preferSelectedZone and db and db.ui and db.ui.selectedZone and ns.GetUiMapIdForZone then
        local zId = db.ui.selectedZone
        local mId = ns.GetUiMapIdForZone(zId)
        if mId then
            local zRec = ns.zones and ns.zones[zId]
            return mId, (zRec and zRec.name) or "Gewähltes Gebiet"
        end
    end

    if WorldMapFrame and WorldMapFrame:IsShown() and type(WorldMapFrame.GetMapID) == "function" then
        local mId = WorldMapFrame:GetMapID()
        if mId and mId > 0 then
            local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(mId)
            return mId, (info and info.name) or "Geöffnete Karte"
        end
    end

    if C_Map and C_Map.GetBestMapForUnit then
        local mId = C_Map.GetBestMapForUnit("player")
        if mId and mId > 0 then
            local info = C_Map.GetMapInfo and C_Map.GetMapInfo(mId)
            return mId, (info and info.name) or (GetRealZoneText and GetRealZoneText()) or "Aktuelles Gebiet"
        end
    end
    return nil, nil
end

function ns.ShowCustomCoordsFromText(rawText, preferSelectedZone)
    local x, y, zonePrefix = parseCoordsText(rawText)
    if not x or not y then
        local err = "Ungültige Koordinaten. Beispiel: 45.2, 63.8 oder Westfall 56.3 47.5"
        ns.Print(err)
        return false, err
    end

    local uiMapId, zoneName = resolveTargetMapForCoords(zonePrefix, preferSelectedZone)
    if not uiMapId then
        local err = "Konnte keine passende Karte ermitteln."
        ns.Print(err)
        return false, err
    end

    if frame and frame:IsShown() then
        frame:Hide()
    end

    -- Weltkarte taintfrei öffnen
    if C_Map and C_Map.OpenWorldMap then
        if InCombatLockdown and InCombatLockdown() then
            local err = "Die Weltkarte kann im Kampf nicht automatisch geöffnet werden."
            ns.Print(err)
            return false, err
        end
        C_Map.OpenWorldMap(uiMapId)
    elseif WorldMapFrame then
        if not WorldMapFrame:IsShown() then
            if ShowUIPanel then ShowUIPanel(WorldMapFrame) else WorldMapFrame:Show() end
        end
        if WorldMapFrame.SetMapID then WorldMapFrame:SetMapID(uiMapId) end
    end

    -- Bevorzugt die native Blizzard-Kartenmarkierung nutzen (mit 3D-Pfeil, Strg+Klick zum Entfernen & Chat-Link!)
    local usedBlizz = false
    if C_Map and UiMapPoint and type(UiMapPoint.CreateFromCoordinates) == "function"
        and type(C_Map.SetUserWaypoint) == "function"
        and (not C_Map.CanSetUserWaypointOnMap or C_Map.CanSetUserWaypointOnMap(uiMapId))
    then
        local ok = pcall(function()
            local pt = UiMapPoint.CreateFromCoordinates(uiMapId, x / 100, y / 100)
            C_Map.SetUserWaypoint(pt)
            if C_SuperTrack and type(C_SuperTrack.SetSuperTrackedUserWaypoint) == "function" then
                C_SuperTrack.SetSuperTrackedUserWaypoint(true)
            end
        end)
        if ok then
            usedBlizz = true
            if customXPin then
                customXPin.active = false
                customXPin:Hide()
            end
        end
    end

    -- Fallback auf unser eigenes gut sichtbares X auf der Karte, falls Blizzard-Pin auf dieser Karte nicht aktiv ist
    if not usedBlizz then
        local xpin = ensureCustomXPin()
        if xpin then
            xpin.uiMapId  = uiMapId
            xpin.x        = x
            xpin.y        = y
            xpin.zoneName = zoneName
            xpin.active   = true
            xpin:Show()
        end
    end

    lastCustomCoord = {
        uiMapId      = uiMapId,
        x            = x,
        y            = y,
        zoneName     = zoneName,
        usedBlizzPin = usedBlizz,
    }

    local msg = string.format("%s Markierung gesetzt: |cffffffff%s|r |cff33ff66(%.1f, %.1f)|r%s",
        ns.CHECK_SMALL, tostring(zoneName or "Karte"), x, y,
        usedBlizz and " (Blizzard-Pin)" or " (X-Marker)")
    return true, msg
end

local function buildCoordsWindow()
    if coordsFrame then return end

    coordsFrame = CreateFrame("Frame", "DinoQuestfortschrittCoordsFrame", UIParent, BACKDROP)
    coordsFrame:SetSize(COORDS_W, COORDS_H)
    coordsFrame:SetPoint("RIGHT", UIParent, "RIGHT", -24, 40)
    coordsFrame:SetFrameStrata("FULLSCREEN_DIALOG")
    coordsFrame:EnableMouse(true)
    coordsFrame:SetMovable(true)
    coordsFrame:SetClampedToScreen(true)
    coordsFrame:RegisterForDrag("LeftButton")
    coordsFrame:SetScript("OnDragStart", coordsFrame.StartMoving)
    coordsFrame:SetScript("OnDragStop", coordsFrame.StopMovingOrSizing)
    setDialogBackdrop(coordsFrame)
    tinsert(UISpecialFrames, "DinoQuestfortschrittCoordsFrame")

    local closeBtn = CreateFrame("Button", nil, coordsFrame, "UIPanelCloseButton")
    closeBtn:SetPoint("TOPRIGHT", -5, -5)

    local hdr = coordsFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    hdr:SetPoint("TOPLEFT", 18, -16)
    hdr:SetText(ns.ICON_MAP .. " Koordinaten auf der Karte zeigen")

    local sub = coordsFrame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    sub:SetPoint("TOPLEFT", 18, -36)
    sub:SetPoint("RIGHT", -18, 0)
    sub:SetJustifyH("LEFT")
    sub:SetText("Format: 45.2, 63.8  oder  Westfall 56.3 47.5  (mit Strg+Klick wieder entfernbar)")

    local box = CreateFrame("Frame", nil, coordsFrame, BACKDROP)
    box:SetPoint("TOPLEFT", 16, -56)
    box:SetPoint("BOTTOMRIGHT", -16, 40)
    setBoxBackdrop(box, 0.05, 0.05, 0.07, 0.84, 0.48, 0.46, 0.42)

    local targetLbl = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    targetLbl:SetPoint("TOPLEFT", 12, -10)
    targetLbl:SetPoint("RIGHT", -12, 0)
    targetLbl:SetJustifyH("LEFT")

    local useSelectedZone = false
    local function updateTargetLabel()
        local _, zName = resolveTargetMapForCoords(nil, useSelectedZone)
        targetLbl:SetText(string.format("Zielkarte: |cffffd100%s|r  |cff9d9d9d(oder Gebietsnamen vor die Zahlen schreiben)|r",
            tostring(zName or "Aktuelle Karte")))
        syncFromBlizzardWaypoint()
    end
    coordsFrame:SetScript("OnShow", updateTargetLabel)
    pcall(coordsFrame.RegisterEvent, coordsFrame, "USER_WAYPOINT_UPDATED")
    coordsFrame:SetScript("OnEvent", function(_, evName)
        if evName == "USER_WAYPOINT_UPDATED" then
            syncFromBlizzardWaypoint()
        end
    end)

    local cInput = CreateFrame("EditBox", "DinoQFCoordsInput", box, "InputBoxTemplate")
    coordsInputBox = cInput
    cInput:SetSize(230, 22)
    cInput:SetPoint("TOPLEFT", 16, -30)
    cInput:SetAutoFocus(false)
    local cPh = cInput:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    cPh:SetPoint("LEFT", 4, 0)
    cPh:SetText("z. B. 45.2, 63.8 oder Brachland 46 35")
    cInput:SetScript("OnTextChanged", function(self)
        cPh:SetShown((self:GetText() or "") == "")
    end)

    local cStatus = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    coordsStatusText = cStatus
    cStatus:SetPoint("TOPLEFT", 12, -88)
    cStatus:SetPoint("RIGHT", -12, 0)
    cStatus:SetJustifyH("LEFT")
    cStatus:SetText("|cff9d9d9dTipp: Auch per Chat/Makro nutzbar: /dqf way 45.2 63.8|r")

    local function runCoords()
        local txt = cInput:GetText() or ""
        cInput:ClearFocus()
        local _, msg = ns.ShowCustomCoordsFromText(txt, useSelectedZone)
        cStatus:SetText(msg or "")
        updateTargetLabel()
    end
    cInput:SetScript("OnEnterPressed", runCoords)
    cInput:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)

    local bShow = makeBtn(box, "Auf Karte zeigen", 132, 22)
    bShow:SetPoint("LEFT", cInput, "RIGHT", 8, 0)
    bShow:SetScript("OnClick", runCoords)

    local bShare = makeBtn(box, "Im Chat teilen", 118, 22)
    bShare:SetPoint("TOPLEFT", 12, -58)
    bShare:SetScript("OnClick", function()
        if not lastCustomCoord then
            local ok, msg = ns.ShowCustomCoordsFromText(cInput:GetText() or "", useSelectedZone)
            cStatus:SetText(msg or "")
            if not ok then return end
        end
        shareCoordInChat(lastCustomCoord)
    end)

    local bClear = makeBtn(box, "Markierung entfernen", 142, 22)
    bClear:SetPoint("LEFT", bShare, "RIGHT", 6, 0)
    bClear:SetScript("OnClick", function()
        clearCustomCoordPin()
        cStatus:SetText("|cffaaaaaaKartenmarkierung wurde entfernt.|r")
    end)

    local bToggleZone = makeBtn(box, "Karte wechseln", 104, 22)
    bToggleZone:SetPoint("LEFT", bClear, "RIGHT", 6, 0)
    bToggleZone:SetScript("OnClick", function()
        useSelectedZone = not useSelectedZone
        updateTargetLabel()
    end)
    bToggleZone:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Zielkarte umschalten", 1, 0.82, 0)
        GameTooltip:AddLine("Wechselt zwischen deiner aktuellen Karte und dem im Addon ausgewählten Gebiet.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    bToggleZone:SetScript("OnLeave", GameTooltip_Hide)

    local hint = coordsFrame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    hint:SetPoint("BOTTOMLEFT", 18, 14)
    hint:SetPoint("RIGHT", -18, 0)
    hint:SetJustifyH("LEFT")
    hint:SetText("Strg + Linksklick auf den Pin entfernt ihn · Shift + Klick teilt ihn im Chat")

    coordsFrame:Hide()
end

local function buildSettingsWindow()
    if settingsFrame then return end

    settingsFrame = CreateFrame("Frame", "DinoQuestfortschrittSettingsFrame", UIParent, BACKDROP)
    settingsFrame:SetSize(SET_W, SET_H)
    settingsFrame:SetPoint("CENTER", 80, 10)
    settingsFrame:SetFrameStrata("FULLSCREEN_DIALOG")
    settingsFrame:EnableMouse(true)
    settingsFrame:SetMovable(true)
    settingsFrame:SetClampedToScreen(true)
    settingsFrame:RegisterForDrag("LeftButton")
    settingsFrame:SetScript("OnDragStart", settingsFrame.StartMoving)
    settingsFrame:SetScript("OnDragStop", settingsFrame.StopMovingOrSizing)
    settingsFrame:SetScript("OnShow", refreshSettingsWindow)
    setDialogBackdrop(settingsFrame)
    tinsert(UISpecialFrames, "DinoQuestfortschrittSettingsFrame")

    local closeBtn = CreateFrame("Button", nil, settingsFrame, "UIPanelCloseButton")
    closeBtn:SetPoint("TOPRIGHT", -5, -5)

    local hdr = settingsFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    hdr:SetPoint("TOPLEFT", 18, -16)
    hdr:SetText(ns.ICON_GEAR .. " Einstellungen")

    local box = CreateFrame("Frame", nil, settingsFrame, BACKDROP)
    box:SetPoint("TOPLEFT", 16, -42)
    box:SetPoint("BOTTOMRIGHT", -16, 44)
    setBoxBackdrop(box, 0.05, 0.05, 0.07, 0.78, 0.45, 0.45, 0.45)

    local fHdr = box:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    fHdr:SetPoint("TOPLEFT", 12, -10)
    fHdr:SetText("Gewählte Fraktion:")

    local bAlli = makeBtn(box, ns.ICON_ALLIANCE .. " Allianz", 108, 23)
    bAlli:SetPoint("TOPLEFT", 12, -30)
    bAlli:SetScript("OnClick", function() ns.SetViewFaction("Alliance") end)

    local bHord = makeBtn(box, ns.ICON_HORDE .. " Horde", 108, 23)
    bHord:SetPoint("LEFT", bAlli, "RIGHT", 6, 0)
    bHord:SetScript("OnClick", function() ns.SetViewFaction("Horde") end)
    factionChoiceBtns.Alliance, factionChoiceBtns.Horde = bAlli, bHord

    local pHdr = box:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    pHdr:SetPoint("TOPLEFT", 248, -10)
    pHdr:SetPoint("RIGHT", -10, 0)
    pHdr:SetJustifyH("LEFT")
    pHdr:SetText("Profil:")

    local pVal = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    pVal:SetPoint("TOPLEFT", 248, -32)
    pVal:SetPoint("RIGHT", -10, 0)
    pVal:SetJustifyH("LEFT")
    pVal:SetText("")
    profileUi.hdr, profileUi.val = pHdr, pVal

    local opts = {
        {
            key   = "hideRaids",
            label = "Raid- / Schlachtzug-Quests ausblenden",
            desc  = "Blendet alle Schlachtzug-Instanzen (MC, BWL, ZG, AQ, Naxxramas, Onyxia) sowie 10er/20er/40er Raid-Quests aus.",
        },
        {
            key   = "hidePvP",
            label = "PvP- & Schlachtfeld-Quests ausblenden",
            desc  = "Blendet alle PvP-markierten Quests sowie Schlachtfelder aus.",
        },
        {
            key   = "hideBloodsail",
            label = "Blutsegelbukaniere-Quests ausblenden",
            desc  = "Klammert Piraten-Quests der Blutsegelbukaniere aus (da diese feindlichen Ruf bei Beutebucht erfordern).",
        },
        {
            key   = "hideWeekly",
            label = "Wöchentliche Quests (Weekly) ausblenden",
            desc  = "Klammert wöchentliche Quests (z. B. 'Her mit dem Geld' in Beutebucht sowie die WoW-Forever-Weeklies in Tanaris) standardmäßig aus der 100%-Wertung aus. Haken entfernen, um sie wieder mitzuzählen.",
        },
        {
            key   = "hideEnemyZones",
            label = "Gebiete der Gegenfraktion ausblenden",
            desc  = "Blendet Start- und Heimatgebiete der anderen Fraktion aus, die nur wenige Einzelquests enthalten (z. B. Allianz-Gebiete als Horde oder Horde-Gebiete als Allianz).",
        },
        {
            key   = "hideEvents",
            label = "Feiertags- & Weltevent-Quests ausblenden (auch in Gesamtübersicht)",
            desc  = "Blendet zeitlich begrenzte Feiertage und Weltereignisse (Winterhauch, Schlotternächte, Mondfest, Geißelinvasion usw.) komplett aus - auch aus der Gesamtübersicht.",
        },
        {
            key   = "countExclusiveAsDone",
            label = "Entscheidungs- & Breadcrumb-Pfade für 100% mitzählen",
            desc  = "Manche Quests sind dauerhaft gesperrt, sobald man einen anderen Weg gewählt hat:\n- Entscheidungspfade (Weg A oder Weg B, z. B. Valik vs. Drop)\n- Breadcrumb-/Hinführungsquests (z. B. 'Sprich mit XYZ'), wenn die Haupt- oder Folgequest schon erledigt ist.\n\nAktiviert (empfohlen) zählen solche gesperrten Quests automatisch als erledigt, damit 100% erreichbar bleiben.",
        },
        {
            key   = "autoSwitchFaction",
            label = "Beim Einloggen automatisch zur Fraktion des Charakters wechseln",
            desc  = "Aktiviert (empfohlen): Loggst du dich mit einem Allianz-Char ein, schaltet das Addon automatisch auf Allianz um und speichert dessen Allianz-Quests. Bei einem Horde-Char schaltet es automatisch auf Horde um.",
        },
        {
            key   = "minimapShow",
            label = "Minimap-Button anzeigen",
            desc  = "Zeigt oder versteckt den Türkis-Dino an der Minimap.",
        },
    }

    local y = -60
    for _, o in ipairs(opts) do
        local chk = CreateFrame("CheckButton", nil, box, "UICheckButtonTemplate")
        chk:SetSize(23, 23)
        chk:SetPoint("TOPLEFT", 10, y)

        local lbl = chk:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        lbl:SetPoint("LEFT", chk, "RIGHT", 4, 0)
        lbl:SetText(o.label)

        chk:SetScript("OnClick", function(self)
            local v = self:GetChecked() and true or false
            if o.key == "minimapShow" then
                DinoQuestfortschrittDB.minimap.hide = not v
                if ns.UpdateMinimapButton then ns.UpdateMinimapButton() end
            else
                DinoQuestfortschrittDB.settings[o.key] = v
                if o.key == "showQuestDrops" and not v and dropsFrame and dropsFrame:IsShown() then
                    dropsFrame:Hide()
                end
                ns.InvalidateStats()
            end
            ns.RefreshUI()
        end)
        chk:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(o.label, 1, 0.82, 0)
            GameTooltip:AddLine(o.desc, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        chk:SetScript("OnLeave", GameTooltip_Hide)
        settingsChecks[o.key] = chk
        y = y - 24
    end

    local statBox = CreateFrame("Frame", nil, box, BACKDROP)
    statBox:SetPoint("TOPLEFT", 10, y - 6)
    statBox:SetPoint("BOTTOMRIGHT", -10, 10)
    setBoxBackdrop(statBox, 0.03, 0.04, 0.06, 0.88, 0.45, 0.45, 0.45)

    local cHdr = statBox:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    cHdr:SetPoint("TOPLEFT", 12, -10)
    cHdr:SetText("Charakter- & Quest-Statistik:")
    profileUi.statHdr = cHdr

    charInfoText = statBox:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    charInfoText:SetPoint("TOPLEFT", 12, -34)
    charInfoText:SetPoint("BOTTOMRIGHT", -12, 10)
    charInfoText:SetJustifyH("LEFT")
    charInfoText:SetJustifyV("TOP")
    if charInfoText.SetSpacing then charInfoText:SetSpacing(3) end

    if StaticPopupDialogs then
        StaticPopupDialogs["DINOQF_RESET_CHAR_PROFILE"] = {
            text = "Möchtest du das Profil von '%s' zurücksetzen?\n\nManuelle Häkchen & alte Zwischenstände werden gelöscht – was bereits gemacht wurde (lt. Questie & Server), bleibt erhalten!",
            button1 = "Ja, zurücksetzen",
            button2 = "Abbrechen",
            OnAccept = function()
                if ns.ResetCharProfileQuests then
                    ns.ResetCharProfileQuests(false)
                end
            end,
            timeout = 0,
            whileDead = true,
            hideOnEscape = true,
            preferredIndex = 3,
        }
    end

    local bResetChar = makeBtn(settingsFrame, "Profil zurücksetzen", 155, 22)
    bResetChar:SetPoint("BOTTOMLEFT", 16, 14)
    bResetChar:SetScript("OnClick", function()
        local pName = (ns.GetPlayerDisplayName and ns.GetPlayerDisplayName()) or UnitName("player") or "Charakter"
        if StaticPopup_Show then
            StaticPopup_Show("DINOQF_RESET_CHAR_PROFILE", pName)
        elseif ns.ResetCharProfileQuests then
            ns.ResetCharProfileQuests(false)
        end
    end)
    bResetChar:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Profil zurücksetzen & mit Questie abgleichen", 1, 0.82, 0)
        GameTooltip:AddLine("Löscht manuelle Häkchen sowie alte Profil-Daten dieses Charakters und gleicht direkt neu mit Questie & dem Server ab.\n\nWas dieser Charakter bereits gemacht hat, bleibt dabei erhalten (nur ein neuer Charakter ohne abgeschlossene Quests steht auf 0).", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    bResetChar:SetScript("OnLeave", GameTooltip_Hide)

    local bSync = makeBtn(settingsFrame, "Quests jetzt neu abgleichen", 190, 22)
    bSync:SetPoint("BOTTOMRIGHT", -16, 14)
    bSync:SetScript("OnClick", function()
        local added = ns.SyncCompletedQuests()
        if ns.VerifyAllOpenQuestsDirect then
            added = added + (ns.VerifyAllOpenQuestsDirect(true) or 0)
        end
        ns.InvalidateStats()
        ns.RefreshUI()
        ns.Print(string.format("Queststand abgeglichen (%d neue Quests übernommen).", added))
    end)

    applyFontSize()
    settingsFrame:Hide()
end

-- ------------------------------------------------------------------ Haupt-Refresh (alle offenen Fenster)
function ns.RefreshUI()
    if not DinoQuestfortschrittDB then return end
    local db = DinoQuestfortschrittDB
    local viewFac = ns.GetViewFaction()
    local isHorde = (viewFac == "Horde")

    if frame and frame:IsShown() then
        if not ns.scannerReady then
            topBar:SetMinMaxValues(0, math.max(1, ns.scanTotal))
            topBar:SetValue(ns.scanProgress)
            topBar:SetStatusBarColor(0.20, 0.65, 0.85)
            topBarText:SetText(string.format("Questie-Datenbank für WoW Forever lädt... (%d / %d)", ns.scanProgress, ns.scanTotal))
        else
            local summary = ns.GetFactionSummary(viewFac)
            topBar:SetMinMaxValues(0, math.max(1, summary.total))
            topBar:SetValue(summary.done)
            if summary.done >= summary.total and summary.total > 0 then
                topBar:SetStatusBarColor(0.18, 0.78, 0.30)
            elseif isHorde then
                topBar:SetStatusBarColor(0.85, 0.22, 0.20)
            else
                topBar:SetStatusBarColor(0.20, 0.52, 0.92)
            end
            local modeLabel = isHorde and "Horde" or "Allianz"
            if viewFac == ns.playerFaction then
                local pName = (ns.GetPlayerDisplayName and ns.GetPlayerDisplayName()) or (UnitName and UnitName("player")) or ""
                if pName ~= "" then
                    modeLabel = modeLabel .. " · " .. pName
                end
            end
            topBarText:SetText(string.format(
                "Gesamt (%s):  %d / %d Quests  (%s)   ·   %d / %d Gebiete auf 100%%",
                modeLabel,
                summary.done, summary.total, ns.FormatPercent(summary.done, summary.total),
                summary.zonesComplete, summary.zonesTotal
            ))

            local filterTag = db.settings.hidePvP and " · PvP ausgeblendet" or ""
            topSubText:SetText(string.format("WoW Forever · %d Quests erfasst · /dqf%s", #ns.questList, filterTag))

            local page = (db.ui.page == "zone") and "zone" or "summary"
            if gesamtBtn then
                if page == "summary" then gesamtBtn:LockHighlight() else gesamtBtn:UnlockHighlight() end
            end
            if feiertageBtn then
                local showEv = not (DinoQuestfortschrittDB and DinoQuestfortschrittDB.settings and DinoQuestfortschrittDB.settings.hideEvents)
                feiertageBtn:SetText(showEv and "Feiertage: An" or "Feiertage: Aus")
                if showEv then feiertageBtn:LockHighlight() else feiertageBtn:UnlockHighlight() end
            end

            buildNavItems(summary)
            updateNavList()

            rightPanels.summary:SetShown(page == "summary")
            rightPanels.zone:SetShown(page == "zone")

            if page == "summary" then
                refreshSummaryPage(summary)
            else
                refreshZonePage(summary)
            end
        end
    end

    refreshRepeatWindow()
    BK.refresh()
    CQ.refresh()
    refreshDungeonsWindow()
    refreshCheckWindow()
    refreshDropsWindow()
    refreshSettingsWindow()
    if ns.UpdateMapProgressBadge then ns.UpdateMapProgressBadge() end
end

-- ------------------------------------------------------------------ Hauptfenster aufbauen
local function buildSummaryPanel(parent)
    local p = CreateFrame("Frame", nil, parent)
    p:SetAllPoints()

    local hero = CreateFrame("Frame", nil, p, BACKDROP)
    hero:SetPoint("TOPLEFT", 0, 0)
    hero:SetPoint("TOPRIGHT", 0, 0)
    hero:SetHeight(56)
    setBoxBackdrop(hero, 0.12, 0.11, 0.08, 0.88, 0.85, 0.70, 0.25)

    sumHeroIcon = hero:CreateTexture(nil, "ARTWORK")
    sumHeroIcon:SetSize(38, 38)
    sumHeroIcon:SetPoint("LEFT", 10, 0)
    sumHeroIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

    sumHeroTitle = hero:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    sumHeroTitle:SetPoint("TOPLEFT", sumHeroIcon, "TOPRIGHT", 10, -3)
    sumHeroTitle:SetJustifyH("LEFT")

    sumHeroSub = hero:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    sumHeroSub:SetPoint("TOPLEFT", sumHeroTitle, "BOTTOMLEFT", 0, -4)
    sumHeroSub:SetJustifyH("LEFT")

    -- Globale Suche über alle Gebiete hinweg
    local gsb = makeSearchBox(p, "DinoQFGlobalSearch", 260, "Alle Gebiete durchsuchen (Quest, NPC, #ID)...", function(txt)
        globalSearchTxt = txt
        resetScroll(globalScroll)
        ns.RefreshUI()
    end)
    gsb:SetPoint("TOPLEFT", 4, -62)
    gsb:SetPoint("TOPRIGHT", -2, -62)

    -- Globale Suchergebnis-Liste (ersetzt bei aktiver Suche die Kontinent-Balken)
    globalBox = CreateFrame("Frame", nil, p, BACKDROP)
    globalBox:SetPoint("TOPLEFT", 0, -86)
    globalBox:SetPoint("BOTTOMRIGHT", 0, 0)
    setBoxBackdrop(globalBox, 0.05, 0.05, 0.07, 0.78, 0.45, 0.45, 0.45)

    globalScroll = CreateFrame("ScrollFrame", "DinoQFGlobalScroll", globalBox, "FauxScrollFrameTemplate")
    globalScroll:SetPoint("TOPLEFT", 4, -5)
    globalScroll:SetPoint("BOTTOMRIGHT", -26, 5)
    globalScroll:SetScript("OnVerticalScroll", function(self, offset)
        FauxScrollFrame_OnVerticalScroll(self, offset, GLOBAL_ROW_H, updateGlobalSearchRows)
    end)

    for i = 1, GLOBAL_NUM_ROWS do
        local r = CreateFrame("Button", nil, globalBox)
        r:SetHeight(GLOBAL_ROW_H)
        r:SetPoint("TOPLEFT", 8, -6 - (i - 1) * GLOBAL_ROW_H)
        r:SetPoint("RIGHT", -28, 0)
        r:RegisterForClicks("LeftButtonUp", "RightButtonUp")

        if i % 2 == 0 then
            local st = r:CreateTexture(nil, "BACKGROUND")
            st:SetAllPoints()
            st:SetColorTexture(1, 1, 1, 0.03)
        end

        local hl = r:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
        hl:SetBlendMode("ADD")
        hl:SetAlpha(0.45)

        r.right = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.right:SetPoint("RIGHT", -4, 0)
        r.right:SetWidth(145)
        r.right:SetJustifyH("RIGHT")
        if r.right.SetWordWrap then r.right:SetWordWrap(false) end

        r.left = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.left:SetPoint("LEFT", 2, 0)
        r.left:SetPoint("RIGHT", r.right, "LEFT", -6, 0)
        r.left:SetJustifyH("LEFT")
        if r.left.SetWordWrap then r.left:SetWordWrap(false) end

        r:SetScript("OnClick", function(self, btn)
            if not self.data or not self.data.quest then return end
            local q = self.data.quest
            if IsModifiedClick("CHATLINK") then
                if hasNoStarterInfo(q) then
                    insertWowheadLinkToChat(q)
                else
                    ns.TryInsertQuestLink(q.id, q.name, q.level)
                end
            elseif btn == "RightButton" then
                ns.JumpToZone(q.zoneId, true)
            else
                if hasNoStarterInfo(q) then
                    showWowheadCopyPopup(q)
                else
                    ns.ShowQuestStartOnMap(q, ns.GetViewFaction(), IsControlKeyDown())
                end
            end
        end)
        r:SetScript("OnEnter", function(self)
            if self.data and self.data.quest then
                showQuestTooltip(self, self.data.quest, ns.GetViewFaction())
            end
        end)
        r:SetScript("OnLeave", GameTooltip_Hide)

        globalRowsUI[i] = r
    end
    globalBox:Hide()

    for i = 1, 7 do
        local card = CreateFrame("Button", nil, p, BACKDROP)
        card:SetHeight(40)
        card:SetPoint("TOPLEFT", 0, -88 - (i - 1) * 44)
        card:SetPoint("TOPRIGHT", 0, -88 - (i - 1) * 44)
        setBoxBackdrop(card, 0.07, 0.08, 0.10, 0.80, 0.42, 0.42, 0.42)
        card:RegisterForClicks("LeftButtonUp")

        local hl = card:CreateTexture(nil, "HIGHLIGHT")
        hl:SetPoint("TOPLEFT", 3, -3)
        hl:SetPoint("BOTTOMRIGHT", -3, 3)
        hl:SetColorTexture(1, 0.85, 0.40, 0.07)

        card.title = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        card.title:SetPoint("TOPLEFT", 10, -5)
        card.title:SetJustifyH("LEFT")

        local barBg = CreateFrame("Frame", nil, card, BACKDROP)
        barBg:SetPoint("TOPLEFT", 8, -19)
        barBg:SetPoint("BOTTOMRIGHT", -8, 5)
        setBoxBackdrop(barBg, 0.02, 0.02, 0.03, 0.88, 0.30, 0.30, 0.30)

        local bar = CreateFrame("StatusBar", nil, barBg)
        bar:SetPoint("TOPLEFT", 2, -2)
        bar:SetPoint("BOTTOMRIGHT", -2, 2)
        bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
        addBarSheen(bar)
        card.bar = bar

        card.barText = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        card.barText:SetPoint("CENTER")

        card:SetScript("OnClick", function(self)
            if self.catId then expandedCats[self.catId] = true end
            if self.firstZoneId then ns.JumpToZone(self.firstZoneId) end
        end)

        sumBars[i] = card
    end

    -- Scrollbare Liste für alle einzelnen Gebiets-Balken unter den Kontinent-Balken
    sumZoneBox = CreateFrame("Frame", nil, p, BACKDROP)
    sumZoneBox:SetPoint("TOPLEFT", 0, -220)
    sumZoneBox:SetPoint("BOTTOMRIGHT", 0, 0)
    setBoxBackdrop(sumZoneBox, 0.04, 0.05, 0.07, 0.82, 0.42, 0.42, 0.44)

    sumZoneScroll = CreateFrame("ScrollFrame", "DinoQFSumZoneScroll", sumZoneBox, "UIPanelScrollFrameTemplate")
    sumZoneScroll:SetPoint("TOPLEFT", 6, -6)
    sumZoneScroll:SetPoint("BOTTOMRIGHT", -24, 6)
    local szChild = CreateFrame("Frame", nil, sumZoneScroll)
    szChild:SetSize(10, 10)
    sumZoneScroll:SetScrollChild(szChild)
    sumZoneScroll.content = szChild
    sumZoneBox:Hide()

    return p
end

local function buildZonePanel(parent)
    local p = CreateFrame("Frame", nil, parent)
    p:SetAllPoints()

    zoneAchFrame = CreateFrame("Frame", nil, p, BACKDROP)
    zoneAchFrame:SetPoint("TOPLEFT", 0, 0)
    zoneAchFrame:SetPoint("TOPRIGHT", 0, 0)
    zoneAchFrame:SetHeight(54)
    setBoxBackdrop(zoneAchFrame, 0.08, 0.09, 0.12, 0.85, 0.50, 0.50, 0.50)

    zoneAchIcon = zoneAchFrame:CreateTexture(nil, "ARTWORK")
    zoneAchIcon:SetSize(36, 36)
    zoneAchIcon:SetPoint("LEFT", 10, 0)
    zoneAchIcon:SetTexture(ns.TROPHY_ICON)
    zoneAchIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

    zoneAchPct = zoneAchFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    zoneAchPct:SetPoint("RIGHT", -14, 0)
    zoneAchPct:SetJustifyH("RIGHT")

    zoneAchTitle = zoneAchFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    zoneAchTitle:SetPoint("TOPLEFT", zoneAchIcon, "TOPRIGHT", 10, -3)
    zoneAchTitle:SetPoint("RIGHT", zoneAchPct, "LEFT", -10, 0)
    zoneAchTitle:SetJustifyH("LEFT")

    zoneAchSub = zoneAchFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    zoneAchSub:SetPoint("TOPLEFT", zoneAchTitle, "BOTTOMLEFT", 0, -4)
    zoneAchSub:SetJustifyH("LEFT")

    local function setQF(mode)
        DinoQuestfortschrittDB.ui.questFilter = mode
        resetScroll(questScroll)
        ns.RefreshUI()
    end
    local bMiss = makeBtn(p, "Fehlt " .. ns.CROSS_SMALL, 68, 21)
    bMiss:SetPoint("TOPLEFT", 0, -60)
    bMiss:SetScript("OnClick", function() setQF("missing") end)

    local bAll = makeBtn(p, "Alle", 44, 21)
    bAll:SetPoint("LEFT", bMiss, "RIGHT", 3, 0)
    bAll:SetScript("OnClick", function() setQF("all") end)

    local bDone = makeBtn(p, "Erledigt " .. ns.CHECK_SMALL, 78, 21)
    bDone:SetPoint("LEFT", bAll, "RIGHT", 3, 0)
    bDone:SetScript("OnClick", function() setQF("completed") end)
    questFilterBtns.missing, questFilterBtns.all, questFilterBtns.completed = bMiss, bAll, bDone

    levelFilterBtn = makeBtn(p, "Stufe", 50, 21)
    levelFilterBtn:SetPoint("LEFT", bDone, "RIGHT", 4, 0)
    levelFilterBtn:SetScript("OnClick", function()
        DinoQuestfortschrittDB.ui.onlyReachableLevel = not DinoQuestfortschrittDB.ui.onlyReachableLevel
        resetScroll(questScroll)
        ns.RefreshUI()
    end)
    levelFilterBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Aktuell annehmbar (Stufen-Filter)", 1, 0.82, 0)
        GameTooltip:AddLine(string.format("Zeigt nur Quests an, die du mit deiner aktuellen Stufe (%d) bereits annehmen kannst.", (UnitLevel and UnitLevel("player")) or 60), 1, 1, 1, true)
        GameTooltip:Show()
    end)
    levelFilterBtn:SetScript("OnLeave", GameTooltip_Hide)

    local bNext = makeBtn(p, "Nächste", 66, 21)
    bNext:SetPoint("LEFT", levelFilterBtn, "RIGHT", 4, 0)
    bNext:SetScript("OnClick", function()
        local db = DinoQuestfortschrittDB
        local zId = db and db.ui and db.ui.selectedZone
        local vf = ns.GetViewFaction()
        local nq = ns.GetNearestOpenQuestInZone and ns.GetNearestOpenQuestInZone(zId, vf, db and db.ui and db.ui.onlyReachableLevel)
        if nq then
            ns.ShowQuestStartOnMap(nq, vf, false)
        else
            ns.Print("In diesem Gebiet gibt es keine weiteren offenen Quests.")
        end
    end)
    bNext:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Nächste offene Quest auf der Karte zeigen", 1, 0.82, 0)
        GameTooltip:AddLine("Sucht automatisch die nächstgelegene offene Quest in diesem Gebiet und markiert ihren Start mit dem lila S.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    bNext:SetScript("OnLeave", GameTooltip_Hide)

    local sb = makeSearchBox(p, "DinoQFQuestSearch", 150, "Quest suchen...", function(txt)
        questSearchTxt = txt
        resetScroll(questScroll)
        ns.RefreshUI()
    end)
    sb:SetPoint("TOPRIGHT", -2, -60)

    local listBox = CreateFrame("Frame", nil, p, BACKDROP)
    listBox:SetPoint("TOPLEFT", 0, -86)
    listBox:SetPoint("BOTTOMRIGHT", 0, 0)
    setBoxBackdrop(listBox, 0.05, 0.05, 0.07, 0.72, 0.42, 0.42, 0.42)

    questScroll = CreateFrame("ScrollFrame", "DinoQFZoneQuestScroll", listBox, "FauxScrollFrameTemplate")
    questScroll:SetPoint("TOPLEFT", 4, -5)
    questScroll:SetPoint("BOTTOMRIGHT", -26, 5)
    questScroll:SetScript("OnVerticalScroll", function(self, offset)
        FauxScrollFrame_OnVerticalScroll(self, offset, QUEST_ROW_H, updateQuestRows)
    end)

    for i = 1, QUEST_NUM_ROWS do
        local r = CreateFrame("Button", nil, listBox)
        r:SetHeight(QUEST_ROW_H)
        r:SetPoint("TOPLEFT", 8, -6 - (i - 1) * QUEST_ROW_H)
        r:SetPoint("RIGHT", -28, 0)
        r:RegisterForClicks("LeftButtonUp", "RightButtonUp")

        if i % 2 == 0 then
            local st = r:CreateTexture(nil, "BACKGROUND")
            st:SetAllPoints()
            st:SetColorTexture(1, 1, 1, 0.03)
        end

        r.territoryBg = r:CreateTexture(nil, "BACKGROUND", nil, 2)
        r.territoryBg:SetAllPoints()
        r.territoryBg:Hide()

        r.territoryBar = r:CreateTexture(nil, "ARTWORK")
        r.territoryBar:SetPoint("TOPLEFT", 0, -1)
        r.territoryBar:SetPoint("BOTTOMLEFT", 0, 1)
        r.territoryBar:SetWidth(2)
        r.territoryBar:Hide()

        local hl = r:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
        hl:SetBlendMode("ADD")
        hl:SetAlpha(0.45)

        r.right = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.right:SetPoint("RIGHT", -4, 0)
        r.right:SetWidth(155)
        r.right:SetJustifyH("RIGHT")
        if r.right.SetWordWrap then r.right:SetWordWrap(false) end

        r.left = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.left:SetPoint("LEFT", 2, 0)
        r.left:SetPoint("RIGHT", r.right, "LEFT", -6, 0)
        r.left:SetJustifyH("LEFT")
        if r.left.SetWordWrap then r.left:SetWordWrap(false) end

        r:SetScript("OnClick", function(self, btn)
            if not self.data or not self.data.quest then return end
            local q = self.data.quest
            if IsModifiedClick("CHATLINK") then
                if hasNoStarterInfo(q) then
                    insertWowheadLinkToChat(q)
                else
                    ns.TryInsertQuestLink(q.id, q.name, q.level)
                end
            elseif btn == "RightButton" then
                ns.ToggleManualQuestDone(q.id, ns.GetViewFaction(), q.name)
            elseif hasNoStarterInfo(q) then
                showWowheadCopyPopup(q)
            else
                ns.ShowQuestStartOnMap(q, ns.GetViewFaction(), IsControlKeyDown())
            end
        end)
        r:SetScript("OnEnter", function(self)
            if self.data and self.data.quest then
                showQuestTooltip(self, self.data.quest, ns.GetViewFaction())
            end
        end)
        r:SetScript("OnLeave", GameTooltip_Hide)

        questRowsUI[i] = r
    end

    return p
end

local function buildMainWindow()
    if frame then return end

    frame = CreateFrame("Frame", "DinoQuestfortschrittFrame", UIParent, BACKDROP)
    frame:SetSize(W, H)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    frame:SetScript("OnShow", function()
        ns.SyncCompletedQuests()
        ns.InvalidateStats()
        ns.RefreshUI()
    end)
    setDialogBackdrop(frame)
    tinsert(UISpecialFrames, "DinoQuestfortschrittFrame")

    local closeBtn = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    closeBtn:SetPoint("TOPRIGHT", -5, -5)

    -- Türkis-blaues Dino-Logo oben links
    local badge = CreateFrame("Frame", nil, frame, BACKDROP)
    badge:SetSize(54, 54)
    badge:SetPoint("TOPLEFT", 16, -15)
    if badge.SetBackdrop then
        badge:SetBackdrop({
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 14,
            insets = { left = 3, right = 3, top = 3, bottom = 3 },
        })
        badge:SetBackdropBorderColor(0.0, 0.82, 0.95, 1)
    end
    local dinoTex = badge:CreateTexture(nil, "ARTWORK")
    dinoTex:SetPoint("TOPLEFT", 4, -4)
    dinoTex:SetPoint("BOTTOMRIGHT", -4, 4)
    dinoTex:SetTexture(ns.DINO_ICON)

    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", badge, "TOPRIGHT", 12, -2)
    title:SetText("Dino's Questfortschritt")

    topSubText = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    topSubText:SetPoint("LEFT", title, "RIGHT", 8, 0)
    topSubText:SetText("WoW Forever · Ohne Klassenquests")

    -- 3 Schriftgrößen-Buttons (A-, A, A+) + Gesamt-Button oben rechts (Fraktionswechsel nur in Einstellungen!)
    local prevFontBtn
    for _, info in ipairs({ { 3, "A+", "Groß" }, { 2, "A", "Normal" }, { 1, "A-", "Klein" } }) do
        local fb = makeBtn(frame, info[2], 26, 20)
        if not prevFontBtn then
            fb:SetPoint("TOPRIGHT", -38, -16)
        else
            fb:SetPoint("RIGHT", prevFontBtn, "LEFT", -2, 0)
        end
        fb:SetScript("OnClick", function()
            DinoQuestfortschrittDB.settings.fontSize = info[1]
            applyFontSize()
            ns.RefreshUI()
        end)
        fb:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine("Schriftgröße: " .. info[3], 1, 0.82, 0)
            GameTooltip:Show()
        end)
        fb:SetScript("OnLeave", GameTooltip_Hide)
        fontButtons[info[1]] = fb
        prevFontBtn = fb
    end

    gesamtBtn = makeBtn(frame, ns.ICON_TROPHY .. " Gesamt", 92, 20)
    gesamtBtn:SetPoint("RIGHT", prevFontBtn, "LEFT", -6, 0)

    feiertageBtn = makeBtn(frame, "Feiertage: Aus", 102, 20)
    feiertageBtn:SetPoint("RIGHT", gesamtBtn, "LEFT", -4, 0)
    feiertageBtn:SetScript("OnClick", function()
        local s = DinoQuestfortschrittDB and DinoQuestfortschrittDB.settings
        if not s then return end
        s.hideEvents = not s.hideEvents
        if settingsChecks and settingsChecks.hideEvents then
            settingsChecks.hideEvents:SetChecked(s.hideEvents)
        end
        ns.InvalidateStats()
        ns.RefreshUI()
    end)
    feiertageBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Feiertags- & Weltevent-Quests", 1, 0.82, 0)
        GameTooltip:AddLine("Blendet saisonale Feiertagsquests direkt ein oder aus.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    feiertageBtn:SetScript("OnLeave", GameTooltip_Hide)

    topSubText:SetPoint("RIGHT", feiertageBtn, "LEFT", -8, 0)
    topSubText:SetJustifyH("LEFT")
    if topSubText.SetWordWrap then topSubText:SetWordWrap(false) end
    if topSubText.SetMaxLines then topSubText:SetMaxLines(1) end
    gesamtBtn:SetScript("OnClick", function()
        DinoQuestfortschrittDB.ui.page = "summary"
        ns.RefreshUI()
    end)
    gesamtBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Gesamtübersicht anzeigen", 1, 0.82, 0)
        GameTooltip:Show()
    end)
    gesamtBtn:SetScript("OnLeave", GameTooltip_Hide)

    -- GENAU 1 BREITER ERFOLGS-FORTSCHRITTSBALKEN OBEN
    local barBox = CreateFrame("Frame", nil, frame, BACKDROP)
    barBox:SetPoint("TOPLEFT", badge, "TOPRIGHT", 10, -24)
    barBox:SetPoint("TOPRIGHT", -18, -39)
    barBox:SetHeight(26)
    setBoxBackdrop(barBox, 0.02, 0.02, 0.03, 0.85, 0.65, 0.55, 0.25)

    topBar = CreateFrame("StatusBar", nil, barBox)
    topBar:SetPoint("TOPLEFT", 3, -3)
    topBar:SetPoint("BOTTOMRIGHT", -3, 3)
    topBar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    addBarSheen(topBar)

    topBarText = topBar:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    topBarText:SetPoint("CENTER")

    local headerDivider = frame:CreateTexture(nil, "ARTWORK")
    headerDivider:SetPoint("TOPLEFT", 18, -73)
    headerDivider:SetPoint("TOPRIGHT", -18, -73)
    headerDivider:SetHeight(1)
    headerDivider:SetColorTexture(0.85, 0.72, 0.30, 0.38)

    -- Linke Seitenleiste (mit Sortier-Leiste A-Z / % Fast fertig / Stufe)
    local navBox = CreateFrame("Frame", nil, frame, BACKDROP)
    navBox:SetPoint("TOPLEFT", 16, -78)
    navBox:SetPoint("BOTTOMLEFT", 16, 42)
    navBox:SetWidth(236)
    setBoxBackdrop(navBox, 0.05, 0.05, 0.07, 0.84, 0.48, 0.46, 0.42)

    local sortBar = CreateFrame("Frame", nil, navBox)
    sortBar:SetPoint("TOPLEFT", 5, -5)
    sortBar:SetPoint("TOPRIGHT", -5, -5)
    sortBar:SetHeight(20)

    local sortLbl = sortBar:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    sortLbl:SetPoint("LEFT", 2, 0)
    sortLbl:SetText("Sort:")

    local function setNavSort(mode)
        DinoQuestfortschrittDB.ui.navSort = mode
        resetScroll(navScroll)
        ns.RefreshUI()
    end
    local sbAZ = makeBtn(sortBar, "A-Z", 34, 18)
    sbAZ:SetPoint("LEFT", sortLbl, "RIGHT", 3, 0)
    sbAZ:SetScript("OnClick", function() setNavSort("name") end)

    local sbPct = makeBtn(sortBar, "Fast 100%", 62, 18)
    sbPct:SetPoint("LEFT", sbAZ, "RIGHT", 2, 0)
    sbPct:SetScript("OnClick", function() setNavSort("pct") end)
    sbPct:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Sortierung: Fast fertig zuerst", 1, 0.82, 0)
        GameTooltip:AddLine("Zeigt angefangene Gebiete mit dem höchsten Fortschritt ganz oben, damit du schnell auf 100% kommst.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    sbPct:SetScript("OnLeave", GameTooltip_Hide)

    local sbLvl = makeBtn(sortBar, "Stufe", 42, 18)
    sbLvl:SetPoint("LEFT", sbPct, "RIGHT", 2, 0)
    sbLvl:SetScript("OnClick", function() setNavSort("level") end)

    local sbOpen = makeBtn(sortBar, "Offen", 44, 18)
    sbOpen:SetPoint("LEFT", sbLvl, "RIGHT", 2, 0)
    sbOpen:SetScript("OnClick", function() setNavSort("open") end)
    sbOpen:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Nur offene Gebiete (< 100%)", 1, 0.82, 0)
        GameTooltip:AddLine("Blendet alle bereits zu 100% abgeschlossenen Gebiete aus und sortiert die offenen nach Fortschritt.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    sbOpen:SetScript("OnLeave", GameTooltip_Hide)
    navSortBtns.name, navSortBtns.pct, navSortBtns.level, navSortBtns.open = sbAZ, sbPct, sbLvl, sbOpen

    local sortDiv = navBox:CreateTexture(nil, "ARTWORK")
    sortDiv:SetPoint("TOPLEFT", 5, -26)
    sortDiv:SetPoint("TOPRIGHT", -5, -26)
    sortDiv:SetHeight(1)
    sortDiv:SetColorTexture(1, 0.82, 0, 0.18)

    navScroll = CreateFrame("ScrollFrame", "DinoQFNavScroll", navBox, "FauxScrollFrameTemplate")
    navScroll:SetPoint("TOPLEFT", 4, -28)
    navScroll:SetPoint("BOTTOMRIGHT", -26, 5)
    navScroll:SetScript("OnVerticalScroll", function(self, offset)
        FauxScrollFrame_OnVerticalScroll(self, offset, NAV_ROW_H, updateNavList)
    end)

    for i = 1, NAV_NUM_ROWS do
        local r = CreateFrame("Button", nil, navBox)
        r:SetHeight(NAV_ROW_H)
        r:SetPoint("TOPLEFT", 5, -29 - (i - 1) * NAV_ROW_H)
        r:SetPoint("RIGHT", -27, 0)
        r:RegisterForClicks("LeftButtonUp", "RightButtonUp")

        r.catBg = r:CreateTexture(nil, "BACKGROUND")
        r.catBg:SetAllPoints()
        r.catBg:SetColorTexture(1, 0.82, 0, 0.07)

        r.territoryBg = r:CreateTexture(nil, "BACKGROUND", nil, 1)
        r.territoryBg:SetAllPoints()
        r.territoryBg:Hide()

        r.curGlow = r:CreateTexture(nil, "BACKGROUND", nil, 2)
        r.curGlow:SetAllPoints()
        r.curGlow:SetColorTexture(0.20, 0.85, 0.35, 0.08)
        r.curGlow:Hide()

        r.selBg = r:CreateTexture(nil, "BORDER")
        r.selBg:SetAllPoints()
        r.selBg:SetColorTexture(0.0, 0.75, 1.0, 0.20)

        r.curBorder = createThinBorder(r, 0.28, 0.92, 0.44, 0.68)
        setThinBorderShown(r.curBorder, false)

        local hl = r:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
        hl:SetBlendMode("ADD")
        hl:SetAlpha(0.45)

        r.right = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.right:SetPoint("RIGHT", -4, 0)
        r.right:SetJustifyH("RIGHT")

        r.left = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.left:SetPoint("LEFT", 6, 0)
        r.left:SetPoint("RIGHT", r.right, "LEFT", -4, 0)
        r.left:SetJustifyH("LEFT")
        if r.left.SetWordWrap then r.left:SetWordWrap(false) end

        r:SetScript("OnClick", function(self)
            local d = self.data
            if not d then return end
            if d.kind == "page" then
                DinoQuestfortschrittDB.ui.page = "summary"
                ns.RefreshUI()
            elseif d.kind == "cat" then
                expandedCats[d.catId] = not expandedCats[d.catId] or nil
                ns.RefreshUI()
            elseif d.kind == "zone" then
                ns.JumpToZone(d.zoneId)
            end
        end)
        navRowsUI[i] = r
    end

    -- Rechter Inhaltsbereich (Zusammenfassung oder Gebiet)
    local rightHost = CreateFrame("Frame", nil, frame)
    rightHost:SetPoint("TOPLEFT", navBox, "TOPRIGHT", 10, 0)
    rightHost:SetPoint("BOTTOMRIGHT", -16, 42)

    rightPanels.summary = buildSummaryPanel(rightHost)
    rightPanels.zone    = buildZonePanel(rightHost)

    -- Fußleiste unten mit 6 Extra-Fenster-Buttons (Koordinaten, Bücher, Wiederholbare, Dungeon-Quests, Quest prüfen & Einstellungen)
    local openSettingsBtn = makeBtn(frame, ns.ICON_GEAR .. " Einstellungen", 116, 22)
    openSettingsBtn:SetPoint("BOTTOMRIGHT", -16, 14)
    openSettingsBtn:SetScript("OnClick", function() ns.ToggleSettingsWindow() end)

    local openCheckBtn = makeBtn(frame, ns.CHECK_SMALL .. " Quest prüfen", 106, 22)
    openCheckBtn:SetPoint("RIGHT", openSettingsBtn, "LEFT", -5, 0)
    openCheckBtn:SetScript("OnClick", function() ns.ToggleCheckWindow() end)
    openCheckBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Quest-ID & Taschen-Items prüfen", 1, 0.82, 0)
        GameTooltip:AddLine("Prüft Quest-IDs direkt beim WoW-Server und zeigt alle Quest-Items in deinen Taschen – inklusive Hinweis, welche Quests schon erledigt sind und welche Items weg können.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    openCheckBtn:SetScript("OnLeave", GameTooltip_Hide)

    local openDungeonsBtn = makeBtn(frame, ns.ICON_DUNGEON .. " Dungeon-Quests", 126, 22)
    openDungeonsBtn:SetPoint("RIGHT", openCheckBtn, "LEFT", -5, 0)
    openDungeonsBtn:SetScript("OnClick", function() ns.ToggleDungeonsWindow() end)
    openDungeonsBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Dungeon-Quests & Karten-Startpunkte", 1, 0.82, 0)
        GameTooltip:AddLine("Öffnet das eigene Fenster mit allen Dungeon-Quests (nach Stufe geordnet, getrennt vom 100%-Gebietsfortschritt). Per Klick siehst du auf der Weltkarte, wo die Quest beginnt.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    openDungeonsBtn:SetScript("OnLeave", GameTooltip_Hide)

    local openRepeatBtn = makeBtn(frame, ns.ICON_REPEAT .. " Wiederholbare", 122, 22)
    openRepeatBtn:SetPoint("RIGHT", openDungeonsBtn, "LEFT", -5, 0)
    openRepeatBtn:SetScript("OnClick", function() ns.ToggleRepeatWindow() end)
    openRepeatBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Wiederholbare Quests & Verfügungen", 1, 0.82, 0)
        GameTooltip:AddLine("Zeigt alle wiederholbaren Quests, Handwerksverfügungen & Ruf-Abgaben in WoW Forever mit Gebiet, Questgeber, Ruf-Belohnung und Gold-Infos.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    openRepeatBtn:SetScript("OnLeave", GameTooltip_Hide)

    local openBooksBtn = makeBtn(frame, ns.ICON_BOOK .. " Bücher", 80, 22)
    openBooksBtn:SetPoint("RIGHT", openRepeatBtn, "LEFT", -5, 0)
    openBooksBtn:SetScript("OnClick", function() ns.ToggleBooksWindow() end)
    openBooksBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Bücherei-Quests (WoW Forever)", 1, 0.82, 0)
        GameTooltip:AddLine("Öffnet die Büchersammlung der Bibliothek (Unterstadt / Sturmwind) mit genauen Buch-Fundorten und Kartenpins.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    openBooksBtn:SetScript("OnLeave", GameTooltip_Hide)

    local openCoordsBtn = makeBtn(frame, ns.ICON_MAP .. " Koordinaten", 106, 22)
    openCoordsBtn:SetPoint("RIGHT", openBooksBtn, "LEFT", -5, 0)
    openCoordsBtn:SetScript("OnClick", function() ns.ToggleCoordsWindow() end)
    openCoordsBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Koordinaten auf der Karte anzeigen", 1, 0.82, 0)
        GameTooltip:AddLine("Gib beliebige Koordinaten ein (z. B. 45.2, 63.8), um eine Blizzard-Kartenmarkierung bzw. ein X zu setzen und im Chat zu teilen.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    openCoordsBtn:SetScript("OnLeave", GameTooltip_Hide)

    applyFontSize()
    frame:Hide()
end

-- ------------------------------------------------------------------ Öffentliche Fenster-Funktionen
function ns.IsUIShown()
    return (frame and frame:IsShown())
        or (repeatFrame and repeatFrame:IsShown())
        or (BK.frame and BK.frame:IsShown())
        or (CQ.frame and CQ.frame:IsShown())
        or (dungeonsFrame and dungeonsFrame:IsShown())
        or (checkFrame and checkFrame:IsShown())
        or (coordsFrame and coordsFrame:IsShown())
        or (dropsFrame and dropsFrame:IsShown())
        or (settingsFrame and settingsFrame:IsShown())
end

-- Scrollt die linke Gebietsliste automatisch so, dass `zoneId` sichtbar und markiert in der Mitte steht
local function scrollNavToZone(zoneId)
    if not navScroll or not zoneId or #navItems == 0 then return end
    local foundIdx
    for i = 1, #navItems do
        if navItems[i].kind == "zone" and navItems[i].zoneId == zoneId then
            foundIdx = i
            break
        end
    end
    if not foundIdx then return end

    local maxOffset = math.max(0, #navItems - NAV_NUM_ROWS)
    local targetOffset = math.max(0, math.min(maxOffset, foundIdx - math.floor(NAV_NUM_ROWS / 2)))
    FauxScrollFrame_SetOffset(navScroll, targetOffset)
    local sb = _G[navScroll:GetName() .. "ScrollBar"]
    if sb and sb.SetValue then
        sb:SetValue(targetOffset * NAV_ROW_H)
    end
    updateNavList()
end

function ns.JumpToZone(zoneId, autoScrollNav)
    if not zoneId or not DinoQuestfortschrittDB then return end
    DinoQuestfortschrittDB.ui.selectedZone = zoneId
    DinoQuestfortschrittDB.ui.page = "zone"
    local zRec = ns.zones[zoneId]
    if zRec then expandedCats[zRec.catId] = true end
    resetScroll(questScroll)
    ns.RefreshUI()
    if autoScrollNav then
        scrollNavToZone(zoneId)
    end
end

-- Öffnet das Hauptfenster mit 1 Klick direkt im aktuellen Gebiet des Spielers (markiert & gescrollt!)
function ns.OpenCurrentZone()
    if not DinoQuestfortschrittDB then return end
    if not frame then buildMainWindow() end
    local cz = ns.GetPlayerZoneId()
    if cz and ns.zones[cz] then
        DinoQuestfortschrittDB.ui.selectedZone = cz
        DinoQuestfortschrittDB.ui.page = "zone"
        expandedCats[ns.zones[cz].catId] = true
        resetScroll(questScroll)
        frame:Show()
        ns.RefreshUI()
        scrollNavToZone(cz)
    else
        DinoQuestfortschrittDB.ui.page = "zone"
        frame:Show()
        ns.RefreshUI()
    end
end

function ns.ToggleCharQuestsWindow()
    if not DinoQuestfortschrittDB then return end
    if not CQ.frame then CQ.build() end
    if CQ.frame:IsShown() then
        CQ.frame:Hide()
    else
        CQ.frame:Show()
        CQ.refresh()
    end
end

function ns.ShowCharQuestsWindow()
    if not DinoQuestfortschrittDB then return end
    if not CQ.frame then CQ.build() end
    CQ.frame:Show()
    CQ.refresh()
end

function ns.RefreshCharQuestsWindow()
    if CQ.frame and CQ.frame:IsShown() then
        CQ.refresh()
    end
end

function ns.ToggleBooksWindow()
    if not DinoQuestfortschrittDB then return end
    if not BK.frame then BK.build() end
    if BK.frame:IsShown() then
        BK.frame:Hide()
    else
        BK.frame:Show()
        BK.refresh()
    end
end

function ns.ShowBooksWindow()
    if not DinoQuestfortschrittDB then return end
    if not BK.frame then BK.build() end
    BK.frame:Show()
    BK.refresh()
end

function ns.ToggleRepeatWindow()
    if not DinoQuestfortschrittDB then return end
    if not repeatFrame then buildRepeatWindow() end
    if repeatFrame:IsShown() then
        repeatFrame:Hide()
    else
        repeatFrame:Show()
        refreshRepeatWindow()
    end
end

function ns.ShowRepeatWindow()
    if not DinoQuestfortschrittDB then return end
    if not repeatFrame then buildRepeatWindow() end
    repeatFrame:Show()
    refreshRepeatWindow()
end

function ns.ToggleDungeonsWindow()
    if not DinoQuestfortschrittDB then return end
    if not dungeonsFrame then buildDungeonsWindow() end
    if dungeonsFrame:IsShown() then
        dungeonsFrame:Hide()
    else
        dungeonsFrame:Show()
        refreshDungeonsWindow()
    end
end

function ns.ShowDungeonsWindow()
    if not DinoQuestfortschrittDB then return end
    if not dungeonsFrame then buildDungeonsWindow() end
    dungeonsFrame:Show()
    refreshDungeonsWindow()
end

function ns.ToggleCoordsWindow()
    if not DinoQuestfortschrittDB then return end
    if not coordsFrame then buildCoordsWindow() end
    if coordsFrame:IsShown() then
        coordsFrame:Hide()
    else
        coordsFrame:Show()
    end
end

function ns.ShowCoordsWindow()
    if not DinoQuestfortschrittDB then return end
    if not coordsFrame then buildCoordsWindow() end
    coordsFrame:Show()
end

function ns.ToggleCheckWindow()
    if not DinoQuestfortschrittDB then return end
    if not checkFrame then buildCheckWindow() end
    if checkFrame:IsShown() then
        checkFrame:Hide()
    else
        checkFrame:Show()
    end
end

function ns.ShowCheckWindow()
    if not DinoQuestfortschrittDB then return end
    if not checkFrame then buildCheckWindow() end
    checkFrame:Show()
end

function ns.ToggleDropsWindow()
    if not DinoQuestfortschrittDB then return end
    if not dropsFrame then buildDropsWindow() end
    if dropsFrame:IsShown() then
        dropsFrame:Hide()
    else
        dropsFrame:Show()
        refreshDropsWindow()
    end
end

function ns.ShowDropsWindow()
    if not DinoQuestfortschrittDB then return end
    DinoQuestfortschrittDB.settings.showQuestDrops = true
    if not dropsFrame then buildDropsWindow() end
    dropsFrame:Show()
    ns.RefreshUI()
end

function ns.ToggleSettingsWindow()
    if not DinoQuestfortschrittDB then return end
    if not settingsFrame then buildSettingsWindow() end
    if settingsFrame:IsShown() then
        settingsFrame:Hide()
    else
        settingsFrame:Show()
        refreshSettingsWindow()
    end
end

function ns.ShowSettingsWindow()
    if not DinoQuestfortschrittDB then return end
    if not settingsFrame then buildSettingsWindow() end
    settingsFrame:Show()
    refreshSettingsWindow()
end

function ns.ToggleUI(target)
    if not DinoQuestfortschrittDB then return end
    if target == "repeat" then
        ns.ShowRepeatWindow()
        return
    elseif target == "books" then
        ns.ShowBooksWindow()
        return
    elseif target == "charquests" then
        ns.ShowCharQuestsWindow()
        return
    elseif target == "dungeons" then
        ns.ShowDungeonsWindow()
        return
    elseif target == "check" then
        ns.ShowCheckWindow()
        return
    elseif target == "coords" then
        ns.ShowCoordsWindow()
        return
    elseif target == "drops" then
        ns.ShowDropsWindow()
        return
    elseif target == "settings" then
        ns.ShowSettingsWindow()
        return
    end
    if not frame then buildMainWindow() end
    if target == "zone" or target == "summary" then
        DinoQuestfortschrittDB.ui.page = target
    end
    if frame:IsShown() and not target then
        frame:Hide()
    else
        frame:Show()
        ns.RefreshUI()
    end
end

function ns.ShowUI(target)
    if not DinoQuestfortschrittDB then return end
    if target == "repeat" then
        ns.ShowRepeatWindow()
        return
    elseif target == "books" then
        ns.ShowBooksWindow()
        return
    elseif target == "charquests" then
        ns.ShowCharQuestsWindow()
        return
    elseif target == "dungeons" then
        ns.ShowDungeonsWindow()
        return
    elseif target == "check" then
        ns.ShowCheckWindow()
        return
    elseif target == "coords" then
        ns.ShowCoordsWindow()
        return
    elseif target == "drops" then
        ns.ShowDropsWindow()
        return
    elseif target == "settings" then
        ns.ShowSettingsWindow()
        return
    end
    if not frame then buildMainWindow() end
    if target == "zone" or target == "summary" then
        DinoQuestfortschrittDB.ui.page = target
    end
    frame:Show()
    ns.RefreshUI()
end
