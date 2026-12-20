-- Dino_Rezeptfortschritt · UI: Erfolgsfenster für Rezepte deiner Berufe & aller Berufe + Kartenpin
local _, _m = ...
local ns = _m.Rezepte

local CFG = {
    W = 700, H = 470,
    BACKDROP = BackdropTemplateMixin and "BackdropTemplate" or nil,
    FONT_SIZES = { [1] = 10, [2] = 11, [3] = 13 },
    NAV_ROW_H = 20, NAV_NUM_ROWS = 16,
    SUM_ROW_H = 30, SUM_NUM_ROWS = 9,
    REC_ROW_H = 20, REC_NUM_ROWS = 12,
    GLOB_ROW_H = 20, GLOB_NUM_ROWS = 13,
}

local MAIN = {
    fontBtns = {},
    modeBtns = {},
    expandedCats = { [1] = true, [2] = true, [3] = true },
    navItems = {},
    navRowsUI = {},
    navSortBtns = {},
    rightPanels = {},
}

local SUM = {
    rowsData = {},
    rowsUI   = {},
    globalSearch = "",
    globalData   = {},
    globalRowsUI = {},
}

local PROF = {
    rowsData = {},
    rowsUI   = {},
    search   = "",
    fltBtns  = {},
    srcBtns  = {},
}

local MAP = {}
local POP = {}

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

local function addBarSheen(bar)
    local sheen = bar:CreateTexture(nil, "OVERLAY")
    sheen:SetPoint("TOPLEFT", 0, 0)
    sheen:SetPoint("TOPRIGHT", 0, 0)
    sheen:SetHeight(math.max(4, (bar:GetHeight() or 16) * 0.48))
    sheen:SetColorTexture(1, 1, 1, 0.14)
    return sheen
end

local function makeBtn(parent, text, w, h)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(w or 86, h or 21)
    b:SetText(text or "")
    return b
end

local function makeSearchBox(parent, globalName, width, placeholder, onChanged)
    local sb = CreateFrame("EditBox", globalName, parent, "InputBoxTemplate")
    sb:SetSize(width or 200, 20)
    sb:SetAutoFocus(false)
    sb:SetFontObject(GameFontHighlightSmall)

    local ph = sb:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    ph:SetPoint("LEFT", 5, 0)
    ph:SetText(placeholder or "Suchen...")
    sb:HookScript("OnTextChanged", function(self)
        ph:SetShown((self:GetText() or "") == "")
        onChanged(self:GetText() or "")
    end)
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

local function getCDB()
    return DinoRezeptfortschrittCharDB
end

local function applyFontSize()
    local cdb = getCDB()
    local idx = (cdb and cdb.settings and cdb.settings.fontSize) or 2
    local sz = CFG.FONT_SIZES[idx] or 12
    local face, _, flags = GameFontHighlightSmall:GetFont()
    if not face then return end

    for _, r in ipairs(MAIN.navRowsUI) do
        if r.left then r.left:SetFont(face, sz, flags) end
        if r.right then r.right:SetFont(face, math.max(9, sz - 1), flags) end
    end
    for _, sb in ipairs(SUM.rowsUI) do
        if sb.title then sb.title:SetFont(face, sz, flags) end
        if sb.barText then sb.barText:SetFont(face, math.max(9, sz - 1), flags) end
    end
    for _, r in ipairs(SUM.globalRowsUI) do
        if r.left then r.left:SetFont(face, sz, flags) end
        if r.right then r.right:SetFont(face, math.max(9, sz - 1), flags) end
    end
    for _, r in ipairs(PROF.rowsUI) do
        if r.left then r.left:SetFont(face, sz, flags) end
        if r.right then r.right:SetFont(face, math.max(9, sz - 1), flags) end
    end
    for k, btn in pairs(MAIN.fontBtns) do
        if k == idx then btn:LockHighlight() else btn:UnlockHighlight() end
    end
end

local function statusIcon(st)
    if st == "learned" then return ns.CHECK
    elseif st == "learnable" then return ns.LEARN_ICON
    end
    return ns.CROSS
end

local SOURCE_LABELS = {
    vendor  = { text = "Händler", color = "|cff66ccff" },
    drop    = { text = "Drop",    color = "|cffffaa44" },
    quest   = { text = "Quest",   color = "|cffb89cff" },
    trainer = { text = "Lehrer",  color = "|cff88ff88" },
    unknown = { text = "Spezial", color = "|cffbbbbbb" },
}

local function sourceTag(kind, rec)
    local info = SOURCE_LABELS[kind or "unknown"] or SOURCE_LABELS.unknown
    local extra = ""
    if rec and rec.category == "Camping" then
        extra = " |cffff8833[Lagerfeuer]|r"
    elseif rec and rec.isForever then
        extra = " |cff00d8ff[Forever]|r"
    end
    return extra .. " " .. info.color .. "[" .. info.text .. "]|r"
end

-- ------------------------------------------------------------------ Wowhead Forever Popup & Chat-Link
local function showWowheadPopup(rec)
    if not rec then return end
    local url
    if rec.itemId and rec.itemId > 0 then
        url = string.format("https://www.wowhead.com/forever/item=%d", rec.itemId)
    elseif rec.spellId and rec.spellId > 0 then
        url = string.format("https://www.wowhead.com/forever/spell=%d", rec.spellId)
    else
        ns.Print("Für dieses Rezept liegt keine Wowhead-ID vor.")
        return
    end

    if not POP.frame then
        local uf = CreateFrame("Frame", "DinoRezeptfortschrittUrlPopup", UIParent, CFG.BACKDROP)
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
        tinsert(UISpecialFrames, "DinoRezeptfortschrittUrlPopup")
        POP.frame = uf

        local cBtn = CreateFrame("Button", nil, uf, "UIPanelCloseButton")
        cBtn:SetPoint("TOPRIGHT", -4, -4)

        POP.title = uf:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        POP.title:SetPoint("TOPLEFT", 16, -14)
        POP.title:SetPoint("RIGHT", -32, 0)
        POP.title:SetJustifyH("LEFT")

        POP.hint = uf:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        POP.hint:SetPoint("TOPLEFT", 16, -32)
        POP.hint:SetPoint("RIGHT", -16, 0)
        POP.hint:SetJustifyH("LEFT")

        local ue = CreateFrame("EditBox", "DinoRFUrlPopupEdit", uf, "InputBoxTemplate")
        ue:SetSize(382, 22)
        ue:SetPoint("TOPLEFT", 20, -52)
        ue:SetAutoFocus(true)
        ue:SetScript("OnEscapePressed", function() uf:Hide() end)
        ue:SetScript("OnEnterPressed", function() uf:Hide() end)
        ue:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
        ue:SetScript("OnKeyUp", function(_, key)
            if (key == "C" or key == "c") and IsControlKeyDown() then
                POP.hint:SetText("|cff4cff66Kopiert! Jetzt einfach im Browser (Strg + V) einfügen.|r")
            end
        end)
        POP.edit = ue

        local bCopy = makeBtn(uf, "Kopieren (Strg+C)", 132, 21)
        bCopy:SetPoint("BOTTOMLEFT", 16, 12)
        bCopy:SetScript("OnClick", function()
            ue:SetFocus()
            ue:HighlightText()
            POP.hint:SetText("|cffffd200Markiert! Drücke jetzt Strg + C zum Kopieren.|r")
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

    local prof = ns.PROF_BY_ID[rec.profId]
    POP.title:SetText(string.format("|cffb89cffWowhead-Link:|r %s (%s)", rec.name or "Rezept", prof and prof.name or ""))
    POP.hint:SetText("Drücke Strg + C zum Kopieren (oder verlinke die URL direkt im Chat):")
    POP.edit:SetText(url)
    POP.frame:Show()
    POP.edit:SetFocus()
    POP.edit:HighlightText()
end

local function tryInsertRecipeLink(rec)
    if not rec then return false end
    local eb = ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow()
    if not eb then return false end

    local link = nil
    if rec.itemId and rec.itemId > 0 then
        if C_Item and C_Item.GetItemInfo then
            local _, l = C_Item.GetItemInfo(rec.itemId)
            link = l
        elseif GetItemInfo then
            local _, l = GetItemInfo(rec.itemId)
            link = l
        end
    end
    if (not link) and rec.spellId and rec.spellId > 0 and GetSpellLink then
        link = GetSpellLink(rec.spellId)
    end
    if link and ChatEdit_InsertLink then
        ChatEdit_InsertLink(link)
        return true
    end
    if ChatEdit_InsertLink then
        ChatEdit_InsertLink(string.format("[%s]", tostring(rec.name or "Rezept")))
        return true
    end
    return false
end

-- ------------------------------------------------------------------ Weltkarten-Pin für Rezepte
local function ensureMapPin()
    if MAP.pin then return MAP.pin end
    if not WorldMapFrame then return nil end
    local canvas = (type(WorldMapFrame.GetCanvas) == "function" and WorldMapFrame:GetCanvas())
        or (WorldMapFrame.ScrollContainer and WorldMapFrame.ScrollContainer.Child)
    if not canvas then return nil end

    MAP.anchor = CreateFrame("Frame", nil, canvas)
    MAP.anchor:SetSize(1, 1)

    local host = WorldMapFrame.ScrollContainer or WorldMapFrame
    local pin = CreateFrame("Button", "DinoRezeptfortschrittMapPin", host)
    pin:SetSize(32, 32)
    pin:EnableMouse(true)
    pin:RegisterForClicks("LeftButtonUp", "RightButtonUp")

    local glow = pin:CreateTexture(nil, "BACKGROUND")
    glow:SetSize(50, 50)
    glow:SetPoint("CENTER")
    glow:SetTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    glow:SetBlendMode("ADD")
    glow:SetVertexColor(0.0, 0.85, 1.0, 0.95)

    local outer = pin:CreateTexture(nil, "BORDER")
    outer:SetSize(30, 30)
    outer:SetPoint("CENTER")
    outer:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    outer:SetVertexColor(0.15, 0.85, 1.0, 1.0)

    local inner = pin:CreateTexture(nil, "ARTWORK")
    inner:SetSize(24, 24)
    inner:SetPoint("CENTER")
    inner:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    inner:SetVertexColor(0.05, 0.25, 0.42, 0.98)

    local txt = pin:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    local face = txt:GetFont()
    if face then txt:SetFont(face, 16, "THICKOUTLINE") end
    txt:SetPoint("CENTER", 0, 0)
    txt:SetText("|cff80f0ffR|r")

    pin:SetScript("OnEnter", function(self)
        if not self.info or not self.rec then return end
        local inf = self.info
        local r   = self.rec
        local prof = ns.PROF_BY_ID[r.profId]
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddDoubleLine(
            "|cff00d8ffRezept-Fundort [R]|r",
            string.format("|cff33ff66%s (%.1f, %.1f)|r", tostring(inf.zoneName or ""), inf.x or 50, inf.y or 50)
        )
        GameTooltip:AddDoubleLine("Rezept:", "|cffffd100" .. tostring(r.name or "") .. "|r", 0.8, 0.8, 0.8)
        if prof then
            GameTooltip:AddDoubleLine("Beruf:", prof.name, 0.8, 0.8, 0.8, 1, 1, 1)
        end
        GameTooltip:AddDoubleLine(
            inf.inDungeon and "Im Dungeon:" or "Quelle:",
            tostring(inf.targetName or "-"),
            0.8, 0.8, 0.8, 0.45, 0.95, 1
        )
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Rechtsklick: Markierung ausblenden", 0.75, 0.85, 1)
        GameTooltip:Show()
    end)
    pin:SetScript("OnLeave", GameTooltip_Hide)
    pin:SetScript("OnClick", function(self, btn)
        if btn == "RightButton" then
            self.active = false
            self:Hide()
        end
    end)

    MAP.pin = pin

    local function syncPin()
        if not MAP.pin or not MAP.pin.active or not MAP.pin.info or not WorldMapFrame or not WorldMapFrame:IsShown() then
            if MAP.pin then MAP.pin:Hide() end
            return
        end
        local curMap = WorldMapFrame.GetMapID and WorldMapFrame:GetMapID()
        if curMap ~= MAP.pin.info.uiMapId then
            MAP.pin:Hide()
            return
        end
        local c = (type(WorldMapFrame.GetCanvas) == "function" and WorldMapFrame:GetCanvas())
            or (WorldMapFrame.ScrollContainer and WorldMapFrame.ScrollContainer.Child)
        if not c then return end
        local cw, ch = c:GetWidth() or 0, c:GetHeight() or 0
        if cw <= 0 or ch <= 0 then return end
        local px = (MAP.pin.info.x or 50) / 100
        local py = (MAP.pin.info.y or 50) / 100
        MAP.anchor:SetParent(c)
        MAP.anchor:ClearAllPoints()
        MAP.anchor:SetPoint("CENTER", c, "TOPLEFT", cw * px, -ch * py)
        MAP.pin:SetParent(WorldMapFrame.ScrollContainer or WorldMapFrame)
        MAP.pin:ClearAllPoints()
        MAP.pin:SetPoint("CENTER", MAP.anchor, "CENTER", 0, 0)
        MAP.pin:SetFrameStrata("FULLSCREEN_DIALOG")
        MAP.pin:SetFrameLevel(999)
        MAP.pin:Show()
    end

    WorldMapFrame:HookScript("OnShow", syncPin)
    if hooksecurefunc and WorldMapFrame.SetMapID then
        hooksecurefunc(WorldMapFrame, "SetMapID", syncPin)
    end
    MAP.sync = syncPin
    return pin
end

function ns.ShowRecipeOnMap(rec)
    if not rec then return end
    local info = ns.GetRecipeMapInfo(rec)
    if not info or not info.uiMapId then
        showWowheadPopup(rec)
        return
    end

    if MAIN.frame and MAIN.frame:IsShown() then
        MAIN.frame:Hide()
    end

    if C_Map and C_Map.OpenWorldMap then
        if InCombatLockdown and InCombatLockdown() then
            ns.Print("Die Weltkarte kann im Kampf nicht automatisch geöffnet werden.")
            return
        end
        C_Map.OpenWorldMap(info.uiMapId)
    elseif WorldMapFrame then
        if not WorldMapFrame:IsShown() then
            if ShowUIPanel then ShowUIPanel(WorldMapFrame) else WorldMapFrame:Show() end
        end
        if WorldMapFrame.SetMapID then WorldMapFrame:SetMapID(info.uiMapId) end
    end

    local pin = ensureMapPin()
    if pin then
        pin.rec    = rec
        pin.info   = info
        pin.active = true
        if MAP.sync then MAP.sync() end
    end
    ns.Print(string.format("|cff00d8ff%s|r → %s: %s (%.1f, %.1f)",
        tostring(rec.name or "Rezept"), tostring(info.zoneName or "?"),
        tostring(info.targetName or ""), info.x or 50, info.y or 50))
end

-- ------------------------------------------------------------------ Tooltips
local function showRecipeTooltip(owner, rec)
    if not rec then return end
    local st = ns.GetRecipeStatus(rec)
    local prof = ns.PROF_BY_ID[rec.profId]
    local pInfo = ns.playerProfs and ns.playerProfs[rec.profId]

    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    local idTxt = rec.itemId and ("Item #" .. rec.itemId) or (rec.spellId and ("Zauber #" .. rec.spellId) or "")
    GameTooltip:AddDoubleLine(
        string.format("|T%s:16:16:0:0|t %s", tostring(rec.icon or ns.GetItemIconSafe(rec.itemId)), rec.name or "Rezept"),
        idTxt,
        1, 0.82, 0, 0.65, 0.65, 0.65
    )

    local stTxt, r, g, b = "Fehlt noch", 1, 0.35, 0.35
    if st == "learned" then stTxt, r, g, b = "Bereits gelernt", 0.25, 1, 0.45
    elseif st == "learnable" then stTxt, r, g, b = "Jetzt lernbar (Skill reicht!)", 1, 0.82, 0.15
    end
    GameTooltip:AddDoubleLine("Status:", stTxt, 0.78, 0.78, 0.78, r, g, b)

    if prof then
        local myRank = pInfo and string.format(" (Dein Skill: %d)", pInfo.rank or 0) or " (Nicht gelernt)"
        GameTooltip:AddDoubleLine("Beruf:", prof.name .. myRank, 0.78, 0.78, 0.78, 1, 1, 1)
    end
    if (rec.reqSkill or 0) > 0 then
        local okSkill = pInfo and (pInfo.rank or 0) >= rec.reqSkill
        GameTooltip:AddDoubleLine("Benötigter Skill:", tostring(rec.reqSkill), 0.78, 0.78, 0.78,
            okSkill and 0.35 or 1, okSkill and 1 or 0.45, okSkill and 0.45 or 0.35)
    end

    -- Quellen auflisten
    GameTooltip:AddLine(" ")
    local hasListed = false
    if type(rec.vendors) == "table" and #rec.vendors > 0 then
        hasListed = true
        GameTooltip:AddLine("Händler:", 0.40, 0.82, 1.0)
        for i = 1, math.min(#rec.vendors, 5) do
            local nName = ns.GetNpcName and ns.GetNpcName(rec.vendors[i]) or ("NPC #" .. rec.vendors[i])
            GameTooltip:AddLine("  • " .. nName, 0.9, 0.9, 0.9)
        end
        if #rec.vendors > 5 then
            GameTooltip:AddLine(string.format("  ... +%d weitere Händler", #rec.vendors - 5), 0.65, 0.65, 0.65)
        end
    end
    if type(rec.questRewards) == "table" and #rec.questRewards > 0 and QuestieDB and QuestieDB.QueryQuestSingle then
        hasListed = true
        GameTooltip:AddLine("Quest-Belohnung:", 0.75, 0.60, 1.0)
        for i = 1, math.min(#rec.questRewards, 4) do
            local qid = rec.questRewards[i]
            local qn = QuestieDB.QueryQuestSingle(qid, "name") or ("Quest #" .. qid)
            GameTooltip:AddLine(string.format("  • %s (#%d)", qn, qid), 0.9, 0.9, 0.9)
        end
    end
    if type(rec.npcDrops) == "table" and #rec.npcDrops > 0 then
        hasListed = true
        local dr = rec.bestDropRate and string.format(" (max %.1f%%)", rec.bestDropRate) or ""
        GameTooltip:AddLine("Drop von Gegnern" .. dr .. ":", 1.0, 0.70, 0.30)
        for i = 1, math.min(#rec.npcDrops, 5) do
            local nName = ns.GetNpcName and ns.GetNpcName(rec.npcDrops[i]) or ("NPC #" .. rec.npcDrops[i])
            GameTooltip:AddLine("  • " .. nName, 0.9, 0.9, 0.9)
        end
        if #rec.npcDrops > 5 then
            GameTooltip:AddLine(string.format("  ... +%d weitere Gegner", #rec.npcDrops - 5), 0.65, 0.65, 0.65)
        end
    end
    if type(rec.objectDrops) == "table" and #rec.objectDrops > 0 then
        hasListed = true
        GameTooltip:AddLine("Aus Objekt / Kiste:", 1.0, 0.70, 0.30)
        for i = 1, math.min(#rec.objectDrops, 4) do
            local oName = ns.GetObjectName and ns.GetObjectName(rec.objectDrops[i]) or ("Objekt #" .. rec.objectDrops[i])
            GameTooltip:AddLine("  • " .. oName, 0.9, 0.9, 0.9)
        end
    end
    if rec.trainerInfo then
        hasListed = true
        local t = rec.trainerInfo
        local costStr = (t.cost and t.cost > 0 and ns.FormatMoney(t.cost)) or nil
        GameTooltip:AddDoubleLine("Berufslehrer:", string.format("%s (%s)", t.trainerName or "Lehrer", t.zoneName or "?"),
            0.45, 1.0, 0.55, 0.9, 0.9, 0.9)
        if costStr then
            GameTooltip:AddDoubleLine("Kosten:", costStr, 0.78, 0.78, 0.78, 1, 1, 1)
        end
    elseif rec.sourceText and rec.sourceText ~= "" then
        hasListed = true
        GameTooltip:AddLine("Quelle (Client):", 0.45, 1.0, 0.55)
        GameTooltip:AddLine("  " .. rec.sourceText, 0.9, 0.9, 0.9, true)
    end
    if not hasListed then
        GameTooltip:AddLine("Quelle: Berufslehrer / Spezial", 0.75, 0.75, 0.75)
    end

    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Linksklick: Fundort auf der Weltkarte zeigen", 0.35, 0.85, 1)
    GameTooltip:AddLine("Rechtsklick: Manuell als gelernt abhaken", 0.4, 1, 0.6)
    GameTooltip:AddLine("Strg+Linksklick: Wowhead-Link (Forever) öffnen", 0.75, 0.65, 1)
    GameTooltip:AddLine("Shift-Klick: Rezept in den Chat verlinken", 0.65, 0.75, 0.95)
    GameTooltip:Show()
end

-- ------------------------------------------------------------------ Navigation & Listen-Updates
local function buildNavItems(summary)
    wipe(MAIN.navItems)
    MAIN.navItems[#MAIN.navItems + 1] = { kind = "page", id = "summary", label = "Gesamtübersicht" }

    local cdb = getCDB()
    local sortMode = (cdb and cdb.ui and cdb.ui.navSort) or "order"

    for _, catInfo in ipairs({
        { id = 1, name = "Hauptberufe" },
        { id = 2, name = "Nebenberufe" },
        { id = 3, name = "Sammelberufe" },
    }) do
        local profs = {}
        local catDone, catTotal = 0, 0
        for i = 1, #ns.PROFESSIONS do
            local p = ns.PROFESSIONS[i]
            local ps = summary.byProf[p.id]
            if p.cat == catInfo.id and ps and (ps.total > 0 or ps.hasProf or p.isGathering or p.cat == 2) then
                profs[#profs + 1] = { prof = p, stat = ps }
                if ps.total > 0 then
                    catTotal = catTotal + 1
                    if ps.done >= ps.total then catDone = catDone + 1 end
                end
            end
        end

        if #profs > 0 then
            table.sort(profs, function(a, b)
                if sortMode == "pct" then
                    local pa = a.stat.done / math.max(1, a.stat.total)
                    local pb = b.stat.done / math.max(1, b.stat.total)
                    local fa = (a.stat.done >= a.stat.total) and 1 or 0
                    local fb = (b.stat.done >= b.stat.total) and 1 or 0
                    if fa ~= fb then return fa < fb end
                    if pa ~= pb then return pa > pb end
                    return a.prof.name < b.prof.name
                elseif sortMode == "name" then
                    return a.prof.name < b.prof.name
                end
                return a.prof.order < b.prof.order
            end)

            local isExp = MAIN.expandedCats[catInfo.id]
            MAIN.navItems[#MAIN.navItems + 1] = {
                kind = "cat", catId = catInfo.id, label = catInfo.name,
                expanded = isExp, doneCount = catDone, totalCount = catTotal,
            }
            if isExp then
                for _, entry in ipairs(profs) do
                    MAIN.navItems[#MAIN.navItems + 1] = {
                        kind = "prof", prof = entry.prof, stat = entry.stat,
                    }
                end
            end
        end
    end
end

local function updateNavList()
    if not MAIN.navScroll then return end
    FauxScrollFrame_Update(MAIN.navScroll, #MAIN.navItems, CFG.NAV_NUM_ROWS, CFG.NAV_ROW_H)
    local offset = FauxScrollFrame_GetOffset(MAIN.navScroll)
    local cdb = getCDB()
    local page = (cdb and cdb.ui and cdb.ui.page) or "summary"
    local selProf = cdb and cdb.ui and cdb.ui.selectedProf
    local sortMode = (cdb and cdb.ui and cdb.ui.navSort) or "order"

    for k, b in pairs(MAIN.navSortBtns) do
        if k == sortMode then b:LockHighlight() else b:UnlockHighlight() end
    end

    for i = 1, CFG.NAV_NUM_ROWS do
        local r = MAIN.navRowsUI[i]
        local d = MAIN.navItems[i + offset]
        if not d then
            r:Hide()
        else
            r.data = d
            r:Show()
            r.catBg:Hide()
            r.selBg:Hide()

            if d.kind == "page" then
                if page == "summary" then r.selBg:Show() end
                r.left:SetText("|cffffd100" .. d.label .. "|r")
                r.right:SetText("")
            elseif d.kind == "cat" then
                r.catBg:Show()
                local arrow = d.expanded and "[-]" or "[+]"
                r.left:SetText(string.format("|cffffd100%s %s|r", arrow, d.label))
                r.right:SetText(string.format("|cff999999%d/%d|r", d.doneCount, d.totalCount))
            elseif d.kind == "prof" then
                local p, st = d.prof, d.stat
                if page == "prof" and selProf == p.id then r.selBg:Show() end
                local ico = "|T" .. p.icon .. ":13:13:0:0:64:64:5:59:5:59|t "
                local col = (st.done >= st.total and st.total > 0) and "|cff33ff66"
                    or (st.hasProf and "|cffffffff" or "|cff9d9d9d")
                local rankTxt = st.hasProf and string.format(" |cff66ccff(%d)|r", st.rank or 0) or ""
                r.left:SetText(ico .. col .. p.name .. "|r" .. rankTxt)
                if st.total > 0 then
                    r.right:SetText(ns.FormatPercent(st.done, st.total))
                elseif st.hasProf then
                    r.right:SetText(string.format("|cff66ccff%d/%d|r", st.rank or 0, st.maxRank or 300))
                else
                    r.right:SetText("|cff666666–|r")
                end
            end
        end
    end
end

local function updateGlobalRows()
    if not SUM.globalScroll then return end
    FauxScrollFrame_Update(SUM.globalScroll, #SUM.globalData, CFG.GLOB_NUM_ROWS, CFG.GLOB_ROW_H)
    local offset = FauxScrollFrame_GetOffset(SUM.globalScroll)
    for i = 1, CFG.GLOB_NUM_ROWS do
        local r = SUM.globalRowsUI[i]
        local d = SUM.globalData[i + offset]
        if not d then
            r:Hide()
        else
            r.data = d
            r:Show()
            local rec = d.rec
            local prof = ns.PROF_BY_ID[rec.profId]
            local col = (d.status == "learned" and "|cff80e88f")
                or (d.status == "learnable" and "|cffffe066")
                or "|cffffffff"
            local skTxt = (rec.reqSkill and rec.reqSkill > 0) and ("|cff999999[" .. rec.reqSkill .. "]|r ") or ""
            r.left:SetText(string.format("%s %s%s%s|r%s", statusIcon(d.status), skTxt, col, rec.name, sourceTag(rec.sourceKind, rec)))
            r.right:SetText("|cffbbbbbb" .. (prof and prof.name or "") .. "|r")
        end
    end
end

local function updateSummaryBars()
    if not SUM.scroll then return end
    FauxScrollFrame_Update(SUM.scroll, #SUM.rowsData, CFG.SUM_NUM_ROWS, CFG.SUM_ROW_H)
    local offset = FauxScrollFrame_GetOffset(SUM.scroll)
    for i = 1, CFG.SUM_NUM_ROWS do
        local sb = SUM.rowsUI[i]
        local d  = SUM.rowsData[i + offset]
        if not d then
            sb:Hide()
        else
            sb.data = d
            sb:Show()
            local p, ps = d.prof, d.stat
            sb.icon:SetTexture(p.icon)
            local rankLbl = ps.hasProf and string.format(" |cff66ccff(Skill %d/%d)|r", ps.rank or 0, ps.maxRank or 300) or " |cff888888(Nicht gelernt)|r"
            sb.title:SetText(p.name .. rankLbl)
            if ps.total > 0 then
                sb.bar:SetMinMaxValues(0, math.max(1, ps.total))
                sb.bar:SetValue(ps.done)
                if ps.done >= ps.total then
                    setBoxBackdrop(sb, 0.13, 0.12, 0.05, 0.85, 0.85, 0.70, 0.22)
                    sb.bar:SetStatusBarColor(0.18, 0.76, 0.30)
                elseif ps.hasProf then
                    setBoxBackdrop(sb, 0.07, 0.08, 0.10, 0.82, 0.38, 0.48, 0.58)
                    sb.bar:SetStatusBarColor(0.18, 0.62, 0.88)
                else
                    setBoxBackdrop(sb, 0.06, 0.06, 0.08, 0.78, 0.38, 0.38, 0.40)
                    sb.bar:SetStatusBarColor(0.45, 0.48, 0.55)
                end
                sb.barText:SetText(string.format("%d / %d (%s) · Lernbar: %d",
                    ps.done, ps.total, ns.FormatPercent(ps.done, ps.total), ps.learnable))
            else
                local mR = math.max(1, ps.maxRank or 300)
                sb.bar:SetMinMaxValues(0, mR)
                sb.bar:SetValue(ps.hasProf and (ps.rank or 0) or 0)
                if ps.hasProf then
                    setBoxBackdrop(sb, 0.07, 0.10, 0.08, 0.82, 0.35, 0.62, 0.42)
                    sb.bar:SetStatusBarColor(0.28, 0.72, 0.38)
                    sb.barText:SetText(string.format("%s · Skill %d / %d",
                        p.isGathering and "Sammelberuf" or "Nebenberuf", ps.rank or 0, ps.maxRank or 300))
                else
                    setBoxBackdrop(sb, 0.06, 0.06, 0.08, 0.78, 0.38, 0.38, 0.40)
                    sb.bar:SetStatusBarColor(0.40, 0.42, 0.46)
                    sb.barText:SetText(p.isGathering and "Sammelberuf (nicht gelernt)" or "Keine Rezepte erfasst")
                end
            end
        end
    end
end

local function refreshSummaryPage(summary)
    local cdb = getCDB()
    local onlyMine = (cdb and cdb.settings and cdb.settings.onlyLearnedProfs ~= false)

    SUM.heroIcon:SetTexture(ns.TROPHY_ICON)
    if summary.done >= summary.total and summary.total > 0 then
        SUM.heroIcon:SetDesaturated(false)
        SUM.heroTitle:SetText(ns.GOLD .. "Meister der Rezepte (" .. (onlyMine and "Meine Berufe" or "Alle Berufe") .. ") - 100%!|r")
    else
        SUM.heroIcon:SetDesaturated(true)
        SUM.heroTitle:SetText("Rezept-Erfolge (" .. (onlyMine and "|cff33ff66Meine Berufe|r" or "|cff66ccffAlle Berufe|r") .. ")")
    end
    SUM.heroSub:SetText(string.format(
        "|cffffffff%d / %d|r Rezepte gelernt (%s)  ·  |cff33ff66%d / %d|r Berufe auf 100%%  ·  Noch |cffffaa44%d|r offen",
        summary.done, summary.total, ns.FormatPercent(summary.done, summary.total),
        summary.profsComplete, summary.profsTotal, summary.missing
    ))

    local gNorm = ns.norm(SUM.globalSearch)
    local isSearching = (#gNorm >= 2) or (tonumber(gNorm) ~= nil)

    if isSearching and SUM.globalBox then
        if SUM.box then SUM.box:Hide() end
        SUM.globalBox:Show()
        wipe(SUM.globalData)
        for i = 1, #ns.recipes do
            local rec = ns.recipes[i]
            if (not onlyMine) or (ns.playerProfs and ns.playerProfs[rec.profId]) then
                local loc = ns.GetRecipeLocationShort(rec)
                local hit = (rec.normName and rec.normName:find(gNorm, 1, true))
                    or (ns.norm(loc):find(gNorm, 1, true))
                    or (rec.itemId and tostring(rec.itemId) == gNorm)
                    or (rec.spellId and tostring(rec.spellId) == gNorm)
                if hit then
                    SUM.globalData[#SUM.globalData + 1] = {
                        rec    = rec,
                        status = ns.GetRecipeStatus(rec),
                    }
                    if #SUM.globalData >= 200 then break end
                end
            end
        end
        updateGlobalRows()
        return
    elseif SUM.globalBox then
        SUM.globalBox:Hide()
        if SUM.box then SUM.box:Show() end
    end

    wipe(SUM.rowsData)
    for i = 1, #ns.PROFESSIONS do
        local p = ns.PROFESSIONS[i]
        local ps = summary.byProf[p.id]
        if ps and (ps.total > 0 or ps.hasProf or p.isGathering or p.cat == 2) then
            SUM.rowsData[#SUM.rowsData + 1] = { prof = p, stat = ps }
        end
    end
    updateSummaryBars()
end

local function updateRecipeRows()
    if not PROF.scroll then return end
    FauxScrollFrame_Update(PROF.scroll, #PROF.rowsData, CFG.REC_NUM_ROWS, CFG.REC_ROW_H)
    local offset = FauxScrollFrame_GetOffset(PROF.scroll)
    for i = 1, CFG.REC_NUM_ROWS do
        local r = PROF.rowsUI[i]
        local d = PROF.rowsData[i + offset]
        if not d then
            r:Hide()
        else
            r.data = d
            r:Show()
            local rec = d.rec
            local col = (d.status == "learned" and "|cff80e88f")
                or (d.status == "learnable" and "|cffffe066")
                or "|cffffffff"
            local skTxt = (rec.reqSkill and rec.reqSkill > 0) and string.format("|cff999999[%d]|r ", rec.reqSkill) or ""
            r.left:SetText(string.format("%s %s%s%s|r%s", statusIcon(d.status), skTxt, col, rec.name, sourceTag(rec.sourceKind, rec)))
            r.right:SetText("|cffbbbbbb" .. (d.locText or "") .. "|r")
        end
    end
end

local function refreshProfPage(summary)
    local cdb = getCDB()
    local pid = cdb and cdb.ui and cdb.ui.selectedProf
    local p = pid and ns.PROF_BY_ID[pid]
    if not p then
        for i = 1, #ns.PROFESSIONS do
            local cand = ns.PROFESSIONS[i]
            if summary.byProf[cand.id] then
                pid = cand.id
                p = cand
                if cdb and cdb.ui then cdb.ui.selectedProf = pid end
                break
            end
        end
    end
    if not p then
        wipe(PROF.rowsData)
        updateRecipeRows()
        return
    end

    local ps = summary.byProf[pid] or { done = 0, total = 0, missing = 0, learnable = 0, hasProf = false, rank = 0, maxRank = 300 }
    PROF.achIcon:SetTexture(p.icon)
    PROF.achTitle:SetText(p.name .. (ps.hasProf and string.format("  |cff66ccff(Skill %d/%d)|r", ps.rank or 0, ps.maxRank or 300) or "  |cff888888(Nicht gelernt)|r"))
    if ps.total == 0 then
        PROF.achIcon:SetDesaturated(not ps.hasProf)
        PROF.achPct:SetText(ps.hasProf and string.format("%d/%d", ps.rank or 0, ps.maxRank or 300) or "–")
        PROF.achPct:SetTextColor(0.35, 0.90, 0.55)
        PROF.achSub:SetText(p.isGathering
            and (ps.hasProf and "Sammelberuf aktiv – besuche einen Lehrer oder öffne das Fenster für neue Stufen/Rezepte." or "Sammelberuf (noch nicht gelernt).")
            or (ps.hasProf and "Noch keine Rezept-Items gefunden – öffne das Berufsfenster oder einen Lehrer zum Einlesen." or "Noch nicht gelernt."))
        setBoxBackdrop(PROF.achFrame, 0.07, 0.10, 0.08, 0.85, 0.38, 0.55, 0.42)
    elseif ps.done >= ps.total then
        PROF.achPct:SetText(ns.FormatPercent(ps.done, ps.total))
        PROF.achIcon:SetDesaturated(false)
        PROF.achPct:SetTextColor(0.25, 1, 0.45)
        PROF.achSub:SetText(string.format("|cff33ff66100%% abgeschlossen! Alle %d Rezepte gelernt.|r", ps.total))
        setBoxBackdrop(PROF.achFrame, 0.14, 0.12, 0.05, 0.90, 0.90, 0.72, 0.25)
    else
        local isScanned = cdb and cdb.scannedProfs and cdb.scannedProfs[pid]
        PROF.achPct:SetText(ns.FormatPercent(ps.done, ps.total))
        PROF.achIcon:SetDesaturated(not ps.hasProf)
        PROF.achPct:SetTextColor(1, 0.82, 0)
        if ps.hasProf and ps.done == 0 and (not p.isGathering) and p.id ~= 356 and (not isScanned) then
            PROF.achSub:SetText(string.format("|cffffd100Hinweis:|r Kurz |cffffffff%s|r öffnen für Live-Scan (%d / %d erkannt)",
                p.name, ps.done, ps.total))
        else
            PROF.achSub:SetText(string.format("|cffffffff%d / %d|r gelernt (%s) · Offen: |cffffaa44%d|r · Lernbar: |cffffd100%d|r",
                ps.done, ps.total, ns.playerName or "Charakter", ps.missing, ps.learnable))
        end
        setBoxBackdrop(PROF.achFrame, 0.07, 0.09, 0.12, 0.85, 0.48, 0.50, 0.55)
    end

    local flt = (cdb.ui and cdb.ui.recipeFilter) or "missing"
    local src = (cdb.ui and cdb.ui.sourceFilter) or "all"
    local onlyReach = cdb.settings and cdb.settings.onlyReachable
    local qNorm = ns.norm(PROF.search)

    for k, b in pairs(PROF.fltBtns) do
        if k == flt then b:LockHighlight() else b:UnlockHighlight() end
    end
    for k, b in pairs(PROF.srcBtns) do
        if k == src then b:LockHighlight() else b:UnlockHighlight() end
    end
    if PROF.reachBtn then
        if onlyReach then PROF.reachBtn:LockHighlight() else PROF.reachBtn:UnlockHighlight() end
    end

    wipe(PROF.rowsData)
    local list = ns.recipesByProf[pid] or {}
    local pInfo = ns.playerProfs and ns.playerProfs[pid]
    local myRank = pInfo and pInfo.rank or 0

    for i = 1, #list do
        local rec = list[i]
        local st = ns.GetRecipeStatus(rec)
        local isDone = (st == "learned")

        local passFlt = (flt == "all") or (flt == "missing" and not isDone) or (flt == "learned" and isDone)
        local passSrc = (src == "all") or (src == "camping" and rec.category == "Camping") or (rec.sourceKind == src)
        local passReach = (not onlyReach) or (pInfo and (rec.reqSkill or 0) <= myRank)

        if passFlt and passSrc and passReach then
            local loc = ns.GetRecipeLocationShort(rec)
            local match = (qNorm == "")
                or (rec.normName and rec.normName:find(qNorm, 1, true))
                or (ns.norm(loc):find(qNorm, 1, true))
                or (rec.itemId and tostring(rec.itemId) == qNorm)
                or (rec.spellId and tostring(rec.spellId) == qNorm)
            if match then
                PROF.rowsData[#PROF.rowsData + 1] = {
                    rec     = rec,
                    status  = st,
                    locText = loc,
                }
            end
        end
    end
    updateRecipeRows()
end

-- ------------------------------------------------------------------ Haupt-Refresh
function ns.RefreshUI()
    local cdb = getCDB()
    if not cdb or not MAIN.frame or not MAIN.frame:IsShown() then return end

    local onlyMine = (cdb.settings.onlyLearnedProfs ~= false)
    for k, b in pairs(MAIN.modeBtns) do
        local active = (k == "mine" and onlyMine) or (k == "all" and not onlyMine)
        if active then b:LockHighlight() else b:UnlockHighlight() end
    end

    if not ns.scannerReady then
        MAIN.topBar:SetMinMaxValues(0, math.max(1, ns.scanTotal))
        MAIN.topBar:SetValue(ns.scanProgress)
        MAIN.topBar:SetStatusBarColor(0.20, 0.65, 0.85)
        MAIN.topBarText:SetText(string.format("Questie-Datenbank für Rezepte wird geladen... (%d / %d)", ns.scanProgress, ns.scanTotal))
        if MAIN.topSubText then MAIN.topSubText:SetText("WoW Forever · Rezepte werden eingelesen...") end
        if MAIN.rightPanels.summary then MAIN.rightPanels.summary:Show() end
        if MAIN.rightPanels.prof then MAIN.rightPanels.prof:Hide() end
        if SUM.heroIcon then SUM.heroIcon:SetTexture(ns.TROPHY_ICON) end
        if SUM.heroTitle then SUM.heroTitle:SetText("Rezept-Datenbank wird geladen...") end
        if SUM.heroSub then SUM.heroSub:SetText(string.format("Scanne QuestieDB (%d / %d) – einen kleinen Moment...", ns.scanProgress, ns.scanTotal)) end
        return
    end

    local summary = ns.GetRecipeSummary(onlyMine)
    MAIN.topBar:SetMinMaxValues(0, math.max(1, summary.total))
    MAIN.topBar:SetValue(summary.done)
    if summary.done >= summary.total and summary.total > 0 then
        MAIN.topBar:SetStatusBarColor(0.18, 0.78, 0.30)
    elseif onlyMine then
        MAIN.topBar:SetStatusBarColor(0.18, 0.62, 0.88)
    else
        MAIN.topBar:SetStatusBarColor(0.75, 0.56, 0.18)
    end

    local pName = ns.playerName ~= "" and ns.playerName or (UnitName("player") or "Charakter")
    MAIN.topBarText:SetText(string.format(
        "%s (%s):  %d / %d gelernt  (%s)  ·  %d / %d Berufe 100%%",
        pName,
        onlyMine and "Meine Berufe" or "Alle Berufe",
        summary.done, summary.total, ns.FormatPercent(summary.done, summary.total),
        summary.profsComplete, summary.profsTotal
    ))
    MAIN.topSubText:SetText(string.format("WoW Forever · %d Rezepte erfasst · /drf", #ns.recipes))

    local page = (cdb.ui.page == "prof") and "prof" or "summary"
    if MAIN.gesamtBtn then
        if page == "summary" then MAIN.gesamtBtn:LockHighlight() else MAIN.gesamtBtn:UnlockHighlight() end
    end

    buildNavItems(summary)
    updateNavList()

    MAIN.rightPanels.summary:SetShown(page == "summary")
    MAIN.rightPanels.prof:SetShown(page == "prof")

    if page == "summary" then
        refreshSummaryPage(summary)
    else
        refreshProfPage(summary)
    end
end

-- ------------------------------------------------------------------ Fenster bauen
local function buildSummaryPanel(parent)
    local p = CreateFrame("Frame", nil, parent)
    p:SetAllPoints()

    local hero = CreateFrame("Frame", nil, p, CFG.BACKDROP)
    hero:SetPoint("TOPLEFT", 0, 0)
    hero:SetPoint("TOPRIGHT", 0, 0)
    hero:SetHeight(56)
    setBoxBackdrop(hero, 0.12, 0.11, 0.08, 0.88, 0.85, 0.70, 0.25)

    SUM.heroIcon = hero:CreateTexture(nil, "ARTWORK")
    SUM.heroIcon:SetSize(38, 38)
    SUM.heroIcon:SetPoint("LEFT", 10, 0)
    SUM.heroIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

    SUM.heroTitle = hero:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    SUM.heroTitle:SetPoint("TOPLEFT", SUM.heroIcon, "TOPRIGHT", 10, -3)
    SUM.heroTitle:SetJustifyH("LEFT")

    SUM.heroSub = hero:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    SUM.heroSub:SetPoint("TOPLEFT", SUM.heroTitle, "BOTTOMLEFT", 0, -4)
    SUM.heroSub:SetJustifyH("LEFT")

    local gsb = makeSearchBox(p, "DinoRFGlobalSearch", 260, "Alle Berufe durchsuchen (Rezept, Händler, Mob, Zone, #ID)...", function(txt)
        SUM.globalSearch = txt
        resetScroll(SUM.globalScroll)
        ns.RefreshUI()
    end)
    gsb:SetPoint("TOPLEFT", 4, -62)
    gsb:SetPoint("TOPRIGHT", -2, -62)

    local gBox = CreateFrame("Frame", nil, p, CFG.BACKDROP)
    gBox:SetPoint("TOPLEFT", 0, -86)
    gBox:SetPoint("BOTTOMRIGHT", 0, 0)
    setBoxBackdrop(gBox, 0.05, 0.05, 0.07, 0.80, 0.45, 0.45, 0.45)
    SUM.globalBox = gBox

    SUM.globalScroll = CreateFrame("ScrollFrame", "DinoRFGlobalScroll", gBox, "FauxScrollFrameTemplate")
    SUM.globalScroll:SetPoint("TOPLEFT", 4, -5)
    SUM.globalScroll:SetPoint("BOTTOMRIGHT", -26, 5)
    SUM.globalScroll:SetScript("OnVerticalScroll", function(self, offset)
        FauxScrollFrame_OnVerticalScroll(self, offset, CFG.GLOB_ROW_H, updateGlobalRows)
    end)

    for i = 1, CFG.GLOB_NUM_ROWS do
        local r = CreateFrame("Button", nil, gBox)
        r:SetHeight(CFG.GLOB_ROW_H)
        r:SetPoint("TOPLEFT", 8, -6 - (i - 1) * CFG.GLOB_ROW_H)
        r:SetPoint("RIGHT", -28, 0)
        r:RegisterForClicks("LeftButtonUp", "RightButtonUp")

        if i % 2 == 0 then
            local alt = r:CreateTexture(nil, "BACKGROUND")
            alt:SetAllPoints()
            alt:SetColorTexture(1, 1, 1, 0.03)
        end
        local hl = r:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
        hl:SetBlendMode("ADD")
        hl:SetAlpha(0.45)

        r.right = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        r.right:SetPoint("RIGHT", -4, 0)
        r.right:SetWidth(135)
        r.right:SetJustifyH("RIGHT")
        if r.right.SetWordWrap then r.right:SetWordWrap(false) end

        r.left = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.left:SetPoint("LEFT", 2, 0)
        r.left:SetPoint("RIGHT", r.right, "LEFT", -6, 0)
        r.left:SetJustifyH("LEFT")
        if r.left.SetWordWrap then r.left:SetWordWrap(false) end

        r:SetScript("OnClick", function(self, btn)
            if not self.data or not self.data.rec then return end
            local rec = self.data.rec
            if IsModifiedClick("CHATLINK") then
                tryInsertRecipeLink(rec)
            elseif IsControlKeyDown() then
                showWowheadPopup(rec)
            elseif btn == "RightButton" then
                ns.ToggleManualRecipe(rec)
            else
                ns.ShowRecipeOnMap(rec)
            end
        end)
        r:SetScript("OnEnter", function(self)
            if self.data and self.data.rec then showRecipeTooltip(self, self.data.rec) end
        end)
        r:SetScript("OnLeave", GameTooltip_Hide)
        SUM.globalRowsUI[i] = r
    end
    gBox:Hide()

    local sBox = CreateFrame("Frame", nil, p)
    sBox:SetPoint("TOPLEFT", 0, -86)
    sBox:SetPoint("BOTTOMRIGHT", 0, 0)
    SUM.box = sBox

    SUM.scroll = CreateFrame("ScrollFrame", "DinoRFSumScroll", sBox, "FauxScrollFrameTemplate")
    SUM.scroll:SetPoint("TOPLEFT", 0, 0)
    SUM.scroll:SetPoint("BOTTOMRIGHT", -22, 0)
    SUM.scroll:SetScript("OnVerticalScroll", function(self, offset)
        FauxScrollFrame_OnVerticalScroll(self, offset, CFG.SUM_ROW_H, updateSummaryBars)
    end)

    for i = 1, CFG.SUM_NUM_ROWS do
        local card = CreateFrame("Button", nil, sBox, CFG.BACKDROP)
        card:SetHeight(CFG.SUM_ROW_H - 3)
        card:SetPoint("TOPLEFT", 0, -(i - 1) * CFG.SUM_ROW_H)
        card:SetPoint("TOPRIGHT", -24, -(i - 1) * CFG.SUM_ROW_H)
        setBoxBackdrop(card, 0.07, 0.08, 0.10, 0.80, 0.42, 0.42, 0.42)
        card:RegisterForClicks("LeftButtonUp")

        local hl = card:CreateTexture(nil, "HIGHLIGHT")
        hl:SetPoint("TOPLEFT", 3, -3)
        hl:SetPoint("BOTTOMRIGHT", -3, 3)
        hl:SetColorTexture(1, 0.85, 0.40, 0.08)

        card.icon = card:CreateTexture(nil, "ARTWORK")
        card.icon:SetSize(26, 26)
        card.icon:SetPoint("LEFT", 7, 0)
        card.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

        card.title = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        card.title:SetPoint("TOPLEFT", card.icon, "TOPRIGHT", 8, 1)
        card.title:SetJustifyH("LEFT")

        local barBg = CreateFrame("Frame", nil, card, CFG.BACKDROP)
        barBg:SetPoint("TOPLEFT", card.icon, "TOPRIGHT", 6, -12)
        barBg:SetPoint("BOTTOMRIGHT", -6, 3)
        setBoxBackdrop(barBg, 0.02, 0.02, 0.03, 0.88, 0.30, 0.30, 0.30)

        local bar = CreateFrame("StatusBar", nil, barBg)
        bar:SetPoint("TOPLEFT", 2, -2)
        bar:SetPoint("BOTTOMRIGHT", -2, 2)
        bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
        addBarSheen(bar)

        local bt = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        bt:SetPoint("CENTER")

        card.bar     = bar
        card.barText = bt
        card:SetScript("OnClick", function(self)
            if self.data and self.data.prof then
                ns.JumpToProfession(self.data.prof.id)
            end
        end)
        SUM.rowsUI[i] = card
    end

    return p
end

local function buildProfPanel(parent)
    local p = CreateFrame("Frame", nil, parent)
    p:SetAllPoints()

    local ach = CreateFrame("Frame", nil, p, CFG.BACKDROP)
    ach:SetPoint("TOPLEFT", 0, 0)
    ach:SetPoint("TOPRIGHT", 0, 0)
    ach:SetHeight(56)
    setBoxBackdrop(ach, 0.08, 0.09, 0.12, 0.86, 0.50, 0.50, 0.55)
    PROF.achFrame = ach

    PROF.achIcon = ach:CreateTexture(nil, "ARTWORK")
    PROF.achIcon:SetSize(38, 38)
    PROF.achIcon:SetPoint("LEFT", 10, 0)
    PROF.achIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

    PROF.achPct = ach:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    PROF.achPct:SetPoint("RIGHT", -12, 0)

    PROF.achTitle = ach:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    PROF.achTitle:SetPoint("TOPLEFT", PROF.achIcon, "TOPRIGHT", 10, -3)
    PROF.achTitle:SetPoint("RIGHT", PROF.achPct, "LEFT", -8, 0)
    PROF.achTitle:SetJustifyH("LEFT")

    PROF.achSub = ach:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    PROF.achSub:SetPoint("TOPLEFT", PROF.achTitle, "BOTTOMLEFT", 0, -4)
    PROF.achSub:SetPoint("RIGHT", PROF.achPct, "LEFT", -8, 0)
    PROF.achSub:SetJustifyH("LEFT")

    local function setFlt(f)
        getCDB().ui.recipeFilter = f
        resetScroll(PROF.scroll)
        ns.RefreshUI()
    end
    local bMiss = makeBtn(p, "Fehlt", 50, 20)
    bMiss:SetPoint("TOPLEFT", 0, -62)
    bMiss:SetScript("OnClick", function() setFlt("missing") end)

    local bAll = makeBtn(p, "Alle", 42, 20)
    bAll:SetPoint("LEFT", bMiss, "RIGHT", 3, 0)
    bAll:SetScript("OnClick", function() setFlt("all") end)

    local bDone = makeBtn(p, "Gelernt", 58, 20)
    bDone:SetPoint("LEFT", bAll, "RIGHT", 3, 0)
    bDone:SetScript("OnClick", function() setFlt("learned") end)
    PROF.fltBtns = { missing = bMiss, all = bAll, learned = bDone }

    local bReach = makeBtn(p, "Skill reicht", 78, 20)
    bReach:SetPoint("LEFT", bDone, "RIGHT", 4, 0)
    bReach:SetScript("OnClick", function()
        local cdb = getCDB()
        cdb.settings.onlyReachable = not cdb.settings.onlyReachable
        resetScroll(PROF.scroll)
        ns.RefreshUI()
    end)
    PROF.reachBtn = bReach

    local sb = makeSearchBox(p, "DinoRFRecipeSearch", 195, "Rezept, Ort, #ID...", function(txt)
        PROF.search = txt
        resetScroll(PROF.scroll)
        ns.RefreshUI()
    end)
    sb:SetPoint("TOPRIGHT", -2, -62)

    local function setSrc(s)
        getCDB().ui.sourceFilter = s
        resetScroll(PROF.scroll)
        ns.RefreshUI()
    end
    local srcDefs = {
        { "all",     "Alle",       38 },
        { "camping", "Lagerfeuer", 72 },
        { "vendor",  "Händler",    54 },
        { "drop",    "Drop",       42 },
        { "quest",   "Quest",      44 },
        { "trainer", "Lehrer",     46 },
    }
    local prevSrc
    for _, sd in ipairs(srcDefs) do
        local b = makeBtn(p, sd[2], sd[3], 19)
        if not prevSrc then
            b:SetPoint("TOPLEFT", 0, -86)
        else
            b:SetPoint("LEFT", prevSrc, "RIGHT", 3, 0)
        end
        b:SetScript("OnClick", function() setSrc(sd[1]) end)
        PROF.srcBtns[sd[1]] = b
        prevSrc = b
    end

    local hint = p:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    hint:SetPoint("TOPRIGHT", -4, -89)
    hint:SetText("Klick: Karte · Rechts: Haken")

    local listBox = CreateFrame("Frame", nil, p, CFG.BACKDROP)
    listBox:SetPoint("TOPLEFT", 0, -110)
    listBox:SetPoint("BOTTOMRIGHT", 0, 0)
    setBoxBackdrop(listBox, 0.04, 0.04, 0.06, 0.85, 0.42, 0.42, 0.42)

    PROF.scroll = CreateFrame("ScrollFrame", "DinoRFRecipeScroll", listBox, "FauxScrollFrameTemplate")
    PROF.scroll:SetPoint("TOPLEFT", 4, -5)
    PROF.scroll:SetPoint("BOTTOMRIGHT", -24, 5)
    PROF.scroll:SetScript("OnVerticalScroll", function(self, offset)
        FauxScrollFrame_OnVerticalScroll(self, offset, CFG.REC_ROW_H, updateRecipeRows)
    end)

    for i = 1, CFG.REC_NUM_ROWS do
        local r = CreateFrame("Button", nil, listBox)
        r:SetHeight(CFG.REC_ROW_H)
        r:SetPoint("TOPLEFT", 6, -6 - (i - 1) * CFG.REC_ROW_H)
        r:SetPoint("TOPRIGHT", -26, -6 - (i - 1) * CFG.REC_ROW_H)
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
        r.right:SetWidth(210)
        r.right:SetJustifyH("RIGHT")
        if r.right.SetWordWrap then r.right:SetWordWrap(false) end

        r.left = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.left:SetPoint("LEFT", 4, 0)
        r.left:SetPoint("RIGHT", r.right, "LEFT", -8, 0)
        r.left:SetJustifyH("LEFT")
        if r.left.SetWordWrap then r.left:SetWordWrap(false) end

        r:SetScript("OnClick", function(self, btn)
            if not self.data or not self.data.rec then return end
            local rec = self.data.rec
            if IsModifiedClick("CHATLINK") then
                tryInsertRecipeLink(rec)
            elseif IsControlKeyDown() then
                showWowheadPopup(rec)
            elseif btn == "RightButton" then
                ns.ToggleManualRecipe(rec)
            else
                ns.ShowRecipeOnMap(rec)
            end
        end)
        r:SetScript("OnEnter", function(self)
            if self.data and self.data.rec then showRecipeTooltip(self, self.data.rec) end
        end)
        r:SetScript("OnLeave", GameTooltip_Hide)
        PROF.rowsUI[i] = r
    end

    return p
end

local function safeCall(tag, fn, ...)
    if type(fn) ~= "function" then return false end
    local ok, err = pcall(fn, ...)
    if not ok and ns and ns.Print then
        ns.Print("|cffff5555Fehler (" .. tostring(tag) .. "): " .. tostring(err) .. "|r")
    end
    return ok, err
end

local function buildMainWindow()
    if MAIN.frame then return end

    local f = CreateFrame("Frame", "DinoRezeptfortschrittFrame", UIParent, CFG.BACKDROP)
    f:Hide()
    f:SetSize(CFG.W, CFG.H)
    f:SetPoint("CENTER")
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetFrameLevel(100)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetScript("OnShow", function()
        safeCall("OnShow.Update", ns.UpdatePlayerInfo)
        if ns.ScanPlayerTradeSkill then safeCall("OnShow.Scan", ns.ScanPlayerTradeSkill) end
        safeCall("OnShow.Stats", ns.InvalidateStats)
        safeCall("OnShow.Refresh", ns.RefreshUI)
    end)
    setDialogBackdrop(f)
    if type(UISpecialFrames) == "table" then
        table.insert(UISpecialFrames, "DinoRezeptfortschrittFrame")
    end
    MAIN.frame = f

    local closeBtn = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    closeBtn:SetPoint("TOPRIGHT", -5, -5)

    local badge = CreateFrame("Frame", nil, f, CFG.BACKDROP)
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

    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", badge, "TOPRIGHT", 12, -2)
    title:SetText("Dino's Rezeptfortschritt")

    MAIN.topSubText = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    MAIN.topSubText:SetPoint("LEFT", title, "RIGHT", 8, 0)
    MAIN.topSubText:SetJustifyH("LEFT")
    MAIN.topSubText:SetText("WoW Forever · Rezepte")

    local prevFontBtn
    for _, info in ipairs({ { 3, "A+", "Groß" }, { 2, "A", "Normal" }, { 1, "A-", "Klein" } }) do
        local fb = makeBtn(f, info[2], 26, 20)
        if not prevFontBtn then
            fb:SetPoint("TOPRIGHT", -38, -16)
        else
            fb:SetPoint("RIGHT", prevFontBtn, "LEFT", -2, 0)
        end
        fb:SetScript("OnClick", function()
            getCDB().settings.fontSize = info[1]
            applyFontSize()
            ns.RefreshUI()
        end)
        MAIN.fontBtns[info[1]] = fb
        prevFontBtn = fb
    end

    local bGes = makeBtn(f, ns.ICON_TROPHY .. " Gesamt", 74, 20)
    bGes:SetPoint("RIGHT", prevFontBtn, "LEFT", -6, 0)
    bGes:SetScript("OnClick", function()
        getCDB().ui.page = "summary"
        ns.RefreshUI()
    end)
    MAIN.gesamtBtn = bGes

    local bAll = makeBtn(f, "Alle", 52, 20)
    bAll:SetPoint("RIGHT", bGes, "LEFT", -4, 0)
    bAll:SetScript("OnClick", function()
        getCDB().settings.onlyLearnedProfs = false
        ns.InvalidateStats()
        ns.RefreshUI()
    end)

    local bMine = makeBtn(f, "Meine", 60, 20)
    bMine:SetPoint("RIGHT", bAll, "LEFT", -4, 0)
    bMine:SetScript("OnClick", function()
        getCDB().settings.onlyLearnedProfs = true
        ns.InvalidateStats()
        ns.RefreshUI()
    end)
    MAIN.modeBtns = { mine = bMine, all = bAll }
    MAIN.topSubText:SetPoint("RIGHT", bMine, "LEFT", -8, 0)

    local barBox = CreateFrame("Frame", nil, f, CFG.BACKDROP)
    barBox:SetPoint("TOPLEFT", badge, "TOPRIGHT", 10, -24)
    barBox:SetPoint("TOPRIGHT", -18, -39)
    barBox:SetHeight(26)
    setBoxBackdrop(barBox, 0.02, 0.02, 0.03, 0.85, 0.65, 0.55, 0.25)

    MAIN.topBar = CreateFrame("StatusBar", nil, barBox)
    MAIN.topBar:SetPoint("TOPLEFT", 3, -3)
    MAIN.topBar:SetPoint("BOTTOMRIGHT", -3, 3)
    MAIN.topBar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    addBarSheen(MAIN.topBar)

    MAIN.topBarText = MAIN.topBar:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    MAIN.topBarText:SetPoint("CENTER")

    local headerDiv = f:CreateTexture(nil, "ARTWORK")
    headerDiv:SetPoint("TOPLEFT", 18, -73)
    headerDiv:SetPoint("TOPRIGHT", -18, -73)
    headerDiv:SetHeight(1)
    headerDiv:SetColorTexture(0.85, 0.72, 0.30, 0.38)

    local navBox = CreateFrame("Frame", nil, f, CFG.BACKDROP)
    navBox:SetPoint("TOPLEFT", 16, -78)
    navBox:SetPoint("BOTTOMLEFT", 16, 42)
    navBox:SetWidth(196)
    setBoxBackdrop(navBox, 0.05, 0.05, 0.07, 0.84, 0.48, 0.46, 0.42)

    local sortBar = CreateFrame("Frame", nil, navBox)
    sortBar:SetPoint("TOPLEFT", 5, -5)
    sortBar:SetPoint("TOPRIGHT", -5, -5)
    sortBar:SetHeight(20)

    local sortLbl = sortBar:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    sortLbl:SetPoint("LEFT", 2, 0)
    sortLbl:SetText("Sort:")

    local function setNavSort(mode)
        getCDB().ui.navSort = mode
        resetScroll(MAIN.navScroll)
        ns.RefreshUI()
    end
    local sbOrd = makeBtn(sortBar, "Beruf", 44, 18)
    sbOrd:SetPoint("LEFT", sortLbl, "RIGHT", 3, 0)
    sbOrd:SetScript("OnClick", function() setNavSort("order") end)

    local sbAZ = makeBtn(sortBar, "A-Z", 36, 18)
    sbAZ:SetPoint("LEFT", sbOrd, "RIGHT", 2, 0)
    sbAZ:SetScript("OnClick", function() setNavSort("name") end)

    local sbPct = makeBtn(sortBar, "%", 32, 18)
    sbPct:SetPoint("LEFT", sbAZ, "RIGHT", 2, 0)
    sbPct:SetScript("OnClick", function() setNavSort("pct") end)
    MAIN.navSortBtns = { order = sbOrd, name = sbAZ, pct = sbPct }

    local sortDiv = navBox:CreateTexture(nil, "ARTWORK")
    sortDiv:SetPoint("TOPLEFT", 5, -26)
    sortDiv:SetPoint("TOPRIGHT", -5, -26)
    sortDiv:SetHeight(1)
    sortDiv:SetColorTexture(1, 0.82, 0, 0.18)

    MAIN.navScroll = CreateFrame("ScrollFrame", "DinoRFNavScroll", navBox, "FauxScrollFrameTemplate")
    MAIN.navScroll:SetPoint("TOPLEFT", 4, -28)
    MAIN.navScroll:SetPoint("BOTTOMRIGHT", -26, 5)
    MAIN.navScroll:SetScript("OnVerticalScroll", function(self, offset)
        FauxScrollFrame_OnVerticalScroll(self, offset, CFG.NAV_ROW_H, updateNavList)
    end)

    for i = 1, CFG.NAV_NUM_ROWS do
        local r = CreateFrame("Button", nil, navBox)
        r:SetHeight(CFG.NAV_ROW_H)
        r:SetPoint("TOPLEFT", 5, -29 - (i - 1) * CFG.NAV_ROW_H)
        r:SetPoint("RIGHT", -27, 0)
        r:RegisterForClicks("LeftButtonUp")

        r.catBg = r:CreateTexture(nil, "BACKGROUND")
        r.catBg:SetAllPoints()
        r.catBg:SetColorTexture(1, 0.82, 0, 0.07)

        r.selBg = r:CreateTexture(nil, "BORDER")
        r.selBg:SetAllPoints()
        r.selBg:SetColorTexture(0.0, 0.75, 1.0, 0.20)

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
                getCDB().ui.page = "summary"
                ns.RefreshUI()
            elseif d.kind == "cat" then
                MAIN.expandedCats[d.catId] = not MAIN.expandedCats[d.catId] or nil
                ns.RefreshUI()
            elseif d.kind == "prof" and d.prof then
                ns.JumpToProfession(d.prof.id)
            end
        end)
        MAIN.navRowsUI[i] = r
    end

    local rightHost = CreateFrame("Frame", nil, f)
    rightHost:SetPoint("TOPLEFT", navBox, "TOPRIGHT", 10, 0)
    rightHost:SetPoint("BOTTOMRIGHT", -16, 42)

    local okSum, sumPanel = pcall(buildSummaryPanel, rightHost)
    if okSum then
        MAIN.rightPanels.summary = sumPanel
    else
        ns.Print("|cffff5555Fehler SummaryPanel: " .. tostring(sumPanel) .. "|r")
    end
    local okProf, profPanel = pcall(buildProfPanel, rightHost)
    if okProf then
        MAIN.rightPanels.prof = profPanel
    else
        ns.Print("|cffff5555Fehler ProfPanel: " .. tostring(profPanel) .. "|r")
    end

    local footHint = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    footHint:SetPoint("BOTTOMLEFT", 18, 18)
    footHint:SetText("Tipp: Berufsfenster oder Lehrer öffnen liest alle Forever-Rezepte ein.")

    local bScanNow = makeBtn(f, ns.ICON_RECIPE .. " Beruf scannen", 132, 22)
    bScanNow:SetPoint("BOTTOMRIGHT", -16, 14)
    bScanNow:SetScript("OnClick", function()
        ns.UpdatePlayerInfo()
        local cnt = ns.ScanPlayerTradeSkill and ns.ScanPlayerTradeSkill() or 0
        ns.InvalidateStats()
        ns.RefreshUI()
        if cnt > 0 then
            ns.Print(string.format("%d Rezepte aus dem offenen Berufsfenster synchronisiert.", cnt))
        else
            ns.Print("Berufsdaten aktualisiert. (Für Lehrer-/Client-Rezepte bitte kurz ein Berufsfenster öffnen.)")
        end
    end)

    applyFontSize()
    f:Hide()
end

-- ------------------------------------------------------------------ Öffentliche UI-Funktionen
function ns.IsUIShown()
    return MAIN.frame and MAIN.frame:IsShown() or false
end

function ns.JumpToProfession(profId)
    local cdb = getCDB()
    if not cdb or not profId then return end
    cdb.ui.selectedProf = profId
    cdb.ui.page = "prof"
    local p = ns.PROF_BY_ID[profId]
    if p then MAIN.expandedCats[p.cat] = true end
    resetScroll(PROF.scroll)
    if not MAIN.frame then safeCall("BuildMain", buildMainWindow) end
    if ns.StartScanner and not ns.scannerStarted and not ns.scannerReady then
        safeCall("StartScanner", ns.StartScanner)
    end
    if MAIN.frame then
        MAIN.frame:Show()
        MAIN.frame:Raise()
    end
    safeCall("RefreshUI", ns.RefreshUI)
end

function ns.ToggleUI(onlyMineOverride)
    local cdb = getCDB()
    if not cdb then
        if ns.Print then ns.Print("Charakter-Datenbank noch nicht bereit – bitte kurz warten.") end
        return
    end
    if onlyMineOverride ~= nil then
        cdb.settings.onlyLearnedProfs = onlyMineOverride and true or false
        ns.InvalidateStats()
    end
    if not MAIN.frame then safeCall("BuildMain", buildMainWindow) end
    if not MAIN.frame then return end
    if MAIN.frame:IsShown() and onlyMineOverride == nil then
        MAIN.frame:Hide()
    else
        if ns.StartScanner and not ns.scannerStarted and not ns.scannerReady then
            safeCall("StartScanner", ns.StartScanner)
        end
        MAIN.frame:Show()
        MAIN.frame:Raise()
        safeCall("RefreshUI", ns.RefreshUI)
    end
end

function ns.ShowUI(onlyMineOverride)
    local cdb = getCDB()
    if not cdb then
        if ns.Print then ns.Print("Charakter-Datenbank noch nicht bereit – bitte kurz warten.") end
        return
    end
    if onlyMineOverride ~= nil then
        cdb.settings.onlyLearnedProfs = onlyMineOverride and true or false
        ns.InvalidateStats()
    end
    if not MAIN.frame then safeCall("BuildMain", buildMainWindow) end
    if not MAIN.frame then return end
    if ns.StartScanner and not ns.scannerStarted and not ns.scannerReady then
        safeCall("StartScanner", ns.StartScanner)
    end
    MAIN.frame:Show()
    MAIN.frame:Raise()
    safeCall("RefreshUI", ns.RefreshUI)
end
