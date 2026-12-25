-- Dino_DropTracker · UI: Item-Suche, Mob-Suche, Live-Tracking, Mini-Tracker & Multi-Pin Weltkarte
local _, _m = ...
local ns = _m.Drops

local mainFrame
local miniFrame
local wowheadFrame
local mapBanner
local mapPins = {}
local activeMapPins = nil -- { uiMapId, zoneName, title, pins = { ... } }

local currentTab = "items" -- "items" | "mobs" | "track"
local selectedItemId = nil
local selectedNpcId  = nil
local itemResults = {}
local mobResults  = {}

local BACKDROP_MAIN = {
    bgFile   = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 16,
    insets = { left = 4, right = 4, top = 4, bottom = 4 },
}

local BACKDROP_PANEL = {
    bgFile   = "Interface\\Buttons\\WHITE8x8",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 8, edgeSize = 10,
    insets = { left = 2, right = 2, top = 2, bottom = 2 },
}

local function applyBackdrop(frame, bg, border, backdropDef)
    if not frame or not frame.SetBackdrop then return end
    frame:SetBackdrop(backdropDef or BACKDROP_PANEL)
    frame:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] or 1)
    if border then
        frame:SetBackdropBorderColor(border[1], border[2], border[3], border[4] or 1)
    end
end

local function makeButton(parent, label, width, height, onClick)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width or 90, height or 22)
    b:SetText(label or "")
    local fs = b:GetFontString()
    if fs then
        fs:SetFont(STANDARD_TEXT_FONT, 11, "")
    end
    if onClick then b:SetScript("OnClick", onClick) end
    return b
end

local function makeScrollList(parent)
    local sf = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
    local content = CreateFrame("Frame", nil, sf)
    content:SetSize(10, 10)
    sf:SetScrollChild(content)
    sf.content = content
    sf.rows = {}
    return sf
end

local function acquireRow(scrollFrame, index, width, height)
    local row = scrollFrame.rows[index]
    if not row then
        row = CreateFrame("Button", nil, scrollFrame.content)
        row:SetSize(width, height)
        local bg = row:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetTexture("Interface\\Buttons\\WHITE8x8")
        bg:SetVertexColor(1, 1, 1, 0)
        row.bg = bg

        local hl = row:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetTexture("Interface\\Buttons\\WHITE8x8")
        hl:SetVertexColor(0.2, 0.85, 0.45, 0.16)

        scrollFrame.rows[index] = row
    end
    row:SetSize(width, height)
    row:SetPoint("TOPLEFT", scrollFrame.content, "TOPLEFT", 0, -((index - 1) * height))
    row:Show()
    return row
end

local function hideUnusedRows(scrollFrame, usedCount)
    for i = usedCount + 1, #scrollFrame.rows do
        scrollFrame.rows[i]:Hide()
    end
end

-- ------------------------------------------------------------------ Wowhead Forever Link-Popup
local function showWowheadPopup(kind, id, title)
    if not wowheadFrame then
        local f = CreateFrame("Frame", "DinoDropTrackerWowheadFrame", UIParent, "BackdropTemplate")
        f:SetSize(430, 116)
        f:SetPoint("CENTER")
        f:SetFrameStrata("TOOLTIP")
        f:SetMovable(true)
        f:EnableMouse(true)
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", f.StartMoving)
        f:SetScript("OnDragStop", f.StopMovingOrSizing)
        applyBackdrop(f, { 0.06, 0.07, 0.09, 0.96 }, { 0.25, 0.85, 0.45, 0.9 }, BACKDROP_MAIN)
        table.insert(UISpecialFrames, "DinoDropTrackerWowheadFrame")

        local h = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        h:SetPoint("TOPLEFT", 12, -12)
        h:SetPoint("TOPRIGHT", -32, -12)
        h:SetJustifyH("LEFT")
        f.header = h

        local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
        close:SetSize(24, 24)
        close:SetPoint("TOPRIGHT", -4, -4)

        local eb = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
        eb:SetSize(396, 24)
        eb:SetPoint("TOPLEFT", 17, -42)
        eb:SetAutoFocus(true)
        eb:SetScript("OnEscapePressed", function() f:Hide() end)
        f.eb = eb

        local hint = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        hint:SetPoint("TOPLEFT", 14, -76)
        hint:SetText(ns.GREY .. "Strg+C zum Kopieren (WoW Forever Datenbank)|r")

        local okBtn = makeButton(f, "Schließen", 84, 22, function() f:Hide() end)
        okBtn:SetPoint("BOTTOMRIGHT", -12, 10)

        wowheadFrame = f
    end

    local urlKind = (kind == "npc") and "npc" or "item"
    local url = "https://www.wowhead.com/forever/de/" .. urlKind .. "=" .. tostring(id)
    wowheadFrame.header:SetText(ns.GREEN .. "Wowhead Forever:|r " .. tostring(title or (urlKind .. " #" .. id)))
    wowheadFrame.eb:SetText(url)
    wowheadFrame:Show()
    wowheadFrame.eb:SetFocus()
    wowheadFrame.eb:HighlightText()
end

-- ------------------------------------------------------------------ Multi-Pin Weltkarten-Overlay
function ns.ClearMapPins()
    activeMapPins = nil
    for i = 1, #mapPins do
        mapPins[i]:Hide()
    end
    if mapBanner then mapBanner:Hide() end
end

local function ensureMapBanner()
    if mapBanner or not WorldMapFrame then return mapBanner end
    local b = CreateFrame("Frame", "DinoDropTrackerMapBanner", WorldMapFrame, "BackdropTemplate")
    b:SetSize(486, 26)
    b:SetPoint("TOP", WorldMapFrame, "TOP", 0, -58)
    b:SetFrameStrata("FULLSCREEN_DIALOG")
    b:SetFrameLevel((WorldMapFrame:GetFrameLevel() or 5) + 60)
    applyBackdrop(b, { 0.05, 0.11, 0.08, 0.92 }, { 0.25, 0.9, 0.45, 0.95 }, BACKDROP_PANEL)

    local txt = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    txt:SetPoint("LEFT", 10, 0)
    txt:SetPoint("RIGHT", -156, 0)
    txt:SetJustifyH("LEFT")
    b.txt = txt

    local scanBtn = makeButton(b, "Scannen", 66, 18, function()
        if ns.AutoScanOpenMap then ns.AutoScanOpenMap(true) end
    end)
    scanBtn:SetPoint("RIGHT", -78, 0)
    b.scanBtn = scanBtn

    local clr = makeButton(b, "Pins weg", 68, 18, function()
        ns.ClearMapPins()
    end)
    clr:SetPoint("RIGHT", -6, 0)

    b:Hide()
    mapBanner = b
    return b
end

local function renderPinsOnCurrentMap()
    for i = 1, #mapPins do mapPins[i]:Hide() end
    if not activeMapPins or not WorldMapFrame or not WorldMapFrame:IsShown() then
        if mapBanner then mapBanner:Hide() end
        return
    end

    local shownMap = WorldMapFrame.GetMapID and WorldMapFrame:GetMapID() or nil
    if not shownMap or shownMap ~= activeMapPins.uiMapId then
        if mapBanner then mapBanner:Hide() end
        return
    end

    local canvas = (WorldMapFrame.GetCanvas and WorldMapFrame:GetCanvas()) or (WorldMapFrame.ScrollContainer and WorldMapFrame.ScrollContainer.Child)
    if not canvas then return end
    local cw, ch = canvas:GetWidth() or 0, canvas:GetHeight() or 0
    if cw <= 0 or ch <= 0 then return end

    local banner = ensureMapBanner()
    if banner then
        banner.txt:SetText(ns.GREEN .. "Drop-Pins:|r " .. (activeMapPins.title or "")
            .. ns.GREY .. " · " .. tostring(#activeMapPins.pins) .. " Punkte (" .. (activeMapPins.zoneName or "") .. ")|r")
        banner:Show()
    end

    for i = 1, #activeMapPins.pins do
        local p = activeMapPins.pins[i]
        local pin = mapPins[i]
        if not pin then
            pin = CreateFrame("Button", nil, canvas)
            pin:SetSize(16, 16)
            pin:RegisterForClicks("LeftButtonUp", "RightButtonUp")

            local ring = pin:CreateTexture(nil, "BACKGROUND")
            ring:SetSize(18, 18)
            ring:SetPoint("CENTER")
            ring:SetTexture("Interface\\Minimap\\Ping\\ping2")
            ring:SetVertexColor(0.2, 1.0, 0.45, 0.55)
            pin.ring = ring

            local dot = pin:CreateTexture(nil, "ARTWORK")
            dot:SetSize(11, 11)
            dot:SetPoint("CENTER")
            dot:SetTexture("Interface\\Buttons\\WHITE8x8")
            dot:SetVertexColor(0.2, 1.0, 0.45, 1)
            pin.dot = dot

            local border = pin:CreateTexture(nil, "BORDER")
            border:SetSize(13, 13)
            border:SetPoint("CENTER")
            border:SetTexture("Interface\\Buttons\\WHITE8x8")
            border:SetVertexColor(0, 0, 0, 0.9)

            pin:SetScript("OnEnter", function(self)
                local d = self.data
                if not d then return end
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                local titleColor = d.kind == "vendor" and ns.GOLD or (d.kind == "object" and ns.CYAN or ns.GREEN)
                GameTooltip:AddLine(titleColor .. tostring(d.label or "Quelle") .. "|r", 1, 1, 1)
                if d.minLevel and d.minLevel > 0 then
                    local lv = d.maxLevel and d.maxLevel > d.minLevel and (d.minLevel .. "-" .. d.maxLevel) or tostring(d.minLevel)
                    GameTooltip:AddLine("Stufe " .. lv, 0.85, 0.85, 0.85)
                end
                if d.itemName then
                    local drTxt = d.dropRate and (" · " .. ns.FormatDropRate(d.dropRate)) or ""
                    GameTooltip:AddDoubleLine("Drop:", d.itemName .. drTxt, 0.75, 0.75, 0.75, 1, 0.85, 0.25)
                end
                GameTooltip:AddLine(string.format("Koordinaten: %.1f, %.1f", d.x or 0, d.y or 0), 0.7, 0.9, 1)
                GameTooltip:AddLine("Rechtsklick: Alle Drop-Pins entfernen", 0.65, 0.65, 0.65)
                GameTooltip:Show()
            end)
            pin:SetScript("OnLeave", GameTooltip_Hide)
            pin:SetScript("OnClick", function(_, btn)
                if btn == "RightButton" then
                    ns.ClearMapPins()
                end
            end)

            mapPins[i] = pin
        end

        pin:SetParent(canvas)
        pin:SetFrameStrata("HIGH")
        pin:SetFrameLevel((canvas:GetFrameLevel() or 10) + 25)
        pin.data = p

        if p.kind == "vendor" then
            pin.dot:SetVertexColor(1.0, 0.82, 0.2, 1)
            pin.ring:SetVertexColor(1.0, 0.82, 0.2, 0.5)
        elseif p.kind == "object" then
            pin.dot:SetVertexColor(0.2, 0.85, 1.0, 1)
            pin.ring:SetVertexColor(0.2, 0.85, 1.0, 0.5)
        elseif p.slot == 2 then
            pin.dot:SetVertexColor(0.84, 0.42, 1.0, 1)
            pin.ring:SetVertexColor(0.84, 0.42, 1.0, 0.55)
        else
            pin.dot:SetVertexColor(0.22, 1.0, 0.45, 1)
            pin.ring:SetVertexColor(0.22, 1.0, 0.45, 0.5)
        end

        local px = (p.x / 100) * cw
        local py = -(p.y / 100) * ch
        pin:ClearAllPoints()
        pin:SetPoint("CENTER", canvas, "TOPLEFT", px, py)
        pin:Show()
    end
end

function ns.AutoScanOpenMap(force)
    if not WorldMapFrame or not WorldMapFrame:IsShown() then return end
    if not force and not (DinoDropTrackerDB and DinoDropTrackerDB.autoZoneScan) then return end
    if not ns.scannerReady then return end

    local tracked = ns.GetTrackedList and ns.GetTrackedList() or {}
    if #tracked == 0 then
        if activeMapPins and activeMapPins.isAutoScan then
            ns.ClearMapPins()
        end
        return
    end

    local mapId = WorldMapFrame.GetMapID and WorldMapFrame:GetMapID() or nil
    if not mapId or mapId <= 0 then return end

    -- Wenn manuell Pins für genau diese Karte gesetzt wurden, nicht sofort überschreiben (außer force)
    if not force and activeMapPins and not activeMapPins.isAutoScan and activeMapPins.uiMapId == mapId then
        return
    end

    local res = ns.ScanZoneForTrackedItems and ns.ScanZoneForTrackedItems(mapId)
    if not res then return end

    if res.totalPins > 0 then
        local parts = {}
        for i = 1, #res.perItem do
            local it = res.perItem[i]
            local col = (it.slot == 2) and ns.PURPLE or ns.GREEN
            parts[#parts + 1] = col .. it.name .. ": " .. it.count .. "|r"
        end
        activeMapPins = {
            uiMapId    = mapId,
            zoneName   = res.zoneName,
            title      = table.concat(parts, " · "),
            pins       = res.pins,
            isAutoScan = true,
        }
        renderPinsOnCurrentMap()
    else
        for i = 1, #mapPins do mapPins[i]:Hide() end
        activeMapPins = {
            uiMapId    = mapId,
            zoneName   = res.zoneName,
            title      = ns.GREY .. "Keine getrackten Mobs hier|r",
            pins       = {},
            isAutoScan = true,
        }
        local banner = ensureMapBanner()
        if banner then
            banner.txt:SetText(ns.GREEN .. "Drop-Tracker:|r " .. ns.GREY .. "Keine getrackten Mobs in " .. (res.zoneName or "diesem Gebiet") .. "|r")
            banner:Show()
        end
    end
end

local mapHooked = false
local function ensureMapHook()
    if mapHooked or not WorldMapFrame then return end
    mapHooked = true
    WorldMapFrame:HookScript("OnShow", function()
        ns.After(0.08, function()
            if activeMapPins and not activeMapPins.isAutoScan then
                renderPinsOnCurrentMap()
            else
                ns.AutoScanOpenMap(false)
            end
        end)
    end)
    WorldMapFrame:HookScript("OnHide", function()
        for i = 1, #mapPins do mapPins[i]:Hide() end
        if mapBanner then mapBanner:Hide() end
    end)
    if hooksecurefunc and WorldMapFrame.OnMapChanged then
        hooksecurefunc(WorldMapFrame, "OnMapChanged", function()
            ns.After(0.06, function()
                if activeMapPins and not activeMapPins.isAutoScan and WorldMapFrame.GetMapID and WorldMapFrame:GetMapID() == activeMapPins.uiMapId then
                    renderPinsOnCurrentMap()
                else
                    ns.AutoScanOpenMap(false)
                end
            end)
        end)
    end
end
ns.EnsureDropMapHook = ensureMapHook

function ns.ShowPinsOnMap(uiMapId, zoneName, title, pins)
    if not uiMapId or uiMapId <= 0 or not pins or #pins == 0 then
        ns.Print("Für diesen Eintrag sind keine Karten-Koordinaten vorhanden (z. B. Instanz).")
        return
    end
    activeMapPins = {
        uiMapId  = uiMapId,
        zoneName = zoneName or "",
        title    = title or "",
        pins     = pins,
    }
    ensureMapHook()
    if C_Map and C_Map.OpenWorldMap then
        pcall(C_Map.OpenWorldMap, uiMapId)
    elseif ShowUIPanel and WorldMapFrame then
        ShowUIPanel(WorldMapFrame)
    end
    ns.After(0.12, renderPinsOnCurrentMap)
    ns.After(0.35, renderPinsOnCurrentMap)
end

-- ------------------------------------------------------------------ Floating Mini-Tracker (optional beim Farmen)
function ns.UpdateMiniTracker()
    local show = DinoDropTrackerDB and DinoDropTrackerDB.showMiniTracker
    if not show then
        if miniFrame then miniFrame:Hide() end
        return
    end

    if not miniFrame then
        local f = CreateFrame("Frame", "DinoDropTrackerMiniFrame", UIParent, "BackdropTemplate")
        f:SetSize(218, 90)
        f:SetFrameStrata("MEDIUM")
        f:SetMovable(true)
        f:EnableMouse(true)
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", f.StartMoving)
        f:SetScript("OnDragStop", function(self)
            self:StopMovingOrSizing()
            local pt, _, relPt, x, y = self:GetPoint()
            DinoDropTrackerDB.miniPos = { pt = pt, relPt = relPt, x = x, y = y }
        end)
        applyBackdrop(f, { 0.04, 0.05, 0.07, 0.85 }, { 0.22, 0.78, 0.42, 0.8 }, BACKDROP_PANEL)

        local pos = DinoDropTrackerDB.miniPos
        if pos and pos.pt then
            f:SetPoint(pos.pt, UIParent, pos.relPt or pos.pt, pos.x or 0, pos.y or 0)
        else
            f:SetPoint("RIGHT", UIParent, "RIGHT", -36, 40)
        end

        local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        title:SetPoint("TOPLEFT", 8, -6)
        title:SetText(ns.GREEN .. "Drop-Tracker|r")

        local openBtn = CreateFrame("Button", nil, f)
        openBtn:SetSize(44, 14)
        openBtn:SetPoint("TOPRIGHT", -6, -5)
        local ot = openBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        ot:SetAllPoints()
        ot:SetJustifyH("RIGHT")
        ot:SetText(ns.GREY .. "[Öffnen]|r")
        openBtn:SetScript("OnClick", function() ns.ShowUI("track") end)

        f.rows = {}
        miniFrame = f
    end

    local tracked = (DinoDropTrackerCharDB and DinoDropTrackerCharDB.tracked) or {}
    local list = {}
    for _, entry in pairs(tracked) do
        list[#list + 1] = entry
    end
    table.sort(list, function(a, b) return (a.name or "") < (b.name or "") end)

    local rowH = 18
    for i = 1, #list do
        local e = list[i]
        local r = miniFrame.rows[i]
        if not r then
            r = CreateFrame("Button", nil, miniFrame)
            r:SetSize(202, rowH)
            local ic = r:CreateTexture(nil, "ARTWORK")
            ic:SetSize(14, 14)
            ic:SetPoint("LEFT", 0, 0)
            r.icon = ic
            local nm = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            nm:SetPoint("LEFT", ic, "RIGHT", 5, 0)
            nm:SetWidth(134)
            nm:SetJustifyH("LEFT")
            nm:SetWordWrap(false)
            r.name = nm
            local cnt = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            cnt:SetPoint("RIGHT", 0, 0)
            cnt:SetJustifyH("RIGHT")
            r.cnt = cnt
            r:SetScript("OnClick", function(self)
                if not self.itemId then return end
                local data = ns.GetBestMapPinsForItem and ns.GetBestMapPinsForItem(self.itemId)
                if data then
                    ns.ShowPinsOnMap(data.uiMapId, data.zoneName, data.title, data.pins)
                else
                    ns.ShowUI("items", self.itemId)
                end
            end)
            miniFrame.rows[i] = r
        end
        r:SetPoint("TOPLEFT", miniFrame, "TOPLEFT", 8, -(24 + (i - 1) * rowH))
        r.itemId = e.itemId
        local curName = ns.GetItemNameSafe(e.itemId) or e.name or ("Item #" .. e.itemId)
        local bag = ns.GetBagCount(e.itemId)
        local tgt = e.target or 10
        r.icon:SetTexture(ns.GetItemIconSafe(e.itemId))
        r.name:SetText(curName)
        if bag >= tgt then
            r.cnt:SetText(ns.GREEN .. bag .. "/" .. tgt .. "|r")
        else
            r.cnt:SetText(ns.GOLD .. bag .. "|r/" .. tgt)
        end
        r:Show()
    end
    for i = #list + 1, #miniFrame.rows do
        miniFrame.rows[i]:Hide()
    end

    if #list == 0 then
        miniFrame:SetHeight(42)
    else
        miniFrame:SetHeight(30 + #list * rowH)
    end
    miniFrame:Show()
end

-- ------------------------------------------------------------------ Hauptfenster-Rendering
local function refreshTabs()
    if not mainFrame then return end
    local cnt = ns.GetTrackedCount()
    mainFrame.tabTrack:SetText("Tracking (" .. cnt .. "/" .. (ns.MAX_TRACKED or 2) .. ")")

    local function style(btn, active)
        if active then
            btn:LockHighlight()
        else
            btn:UnlockHighlight()
        end
    end
    style(mainFrame.tabItems, currentTab == "items")
    style(mainFrame.tabMobs,  currentTab == "mobs")
    style(mainFrame.tabTrack, currentTab == "track")

    mainFrame.pageItems:SetShown(currentTab == "items")
    mainFrame.pageMobs:SetShown(currentTab == "mobs")
    mainFrame.pageTrack:SetShown(currentTab == "track")
end

-- ------------------------------------------------------------------ Tab 1: Item-Suche
local function refreshItemDetail()
    local p = mainFrame.pageItems
    local sf = p.rightScroll
    if not selectedItemId or not ns.scannerReady then
        p.detIcon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
        p.detName:SetText(ns.GREY .. "Wähle links ein Item aus...|r")
        p.detSub:SetText("")
        p.btnTrack:Hide()
        p.btnMapAll:Hide()
        p.btnWowhead:Hide()
        hideUnusedRows(sf, 0)
        return
    end

    local rec = ns.itemsById[selectedItemId]
    if rec then ns.EnsureItemLocalized(rec) end
    local itemName = (rec and rec.name) or ns.GetItemNameSafe(selectedItemId) or ("Item #" .. selectedItemId)
    local qHex = ns.GetQualityHex(ns.GetItemQualitySafe(selectedItemId))
    local bag  = ns.GetBagCount(selectedItemId)

    p.detIcon:SetTexture(ns.GetItemIconSafe(selectedItemId))
    p.detName:SetText(qHex .. itemName .. "|r " .. ns.GREY .. "#" .. selectedItemId .. "|r")

    local src = ns.GetItemSources(selectedItemId)
    p.detSub:SetText(string.format("%sIm Inventar: %d|r  ·  %d Mobs · %d Objekte · %d Händler",
        bag > 0 and ns.GREEN or ns.GREY, bag, #src.npcs, #src.objects, #src.vendors))

    local tracked = ns.IsItemTracked(selectedItemId)
    p.btnTrack:SetText(tracked and (ns.CHECK .. " Getrackt") or (ns.ICON_STAR .. " Tracken"))
    p.btnTrack:Show()
    p.btnMapAll:Show()
    p.btnWowhead:Show()

    local combined = {}
    for i = 1, #src.npcs do combined[#combined + 1] = src.npcs[i] end
    for i = 1, #src.objects do combined[#combined + 1] = src.objects[i] end
    for i = 1, #src.vendors do combined[#combined + 1] = src.vendors[i] end
    for i = 1, #src.containers do combined[#combined + 1] = src.containers[i] end

    local rowW = 420
    local rowH = 34
    for i = 1, #combined do
        local e = combined[i]
        local row = acquireRow(sf, i, rowW, rowH)
        if not row.built then
            local badge = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            badge:SetPoint("TOPLEFT", 4, -4)
            badge:SetWidth(52)
            badge:SetJustifyH("LEFT")
            row.badge = badge

            local nm = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            nm:SetPoint("TOPLEFT", 56, -4)
            nm:SetWidth(220)
            nm:SetJustifyH("LEFT")
            nm:SetWordWrap(false)
            row.nm = nm

            local sub = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            sub:SetPoint("TOPLEFT", 56, -18)
            sub:SetWidth(285)
            sub:SetJustifyH("LEFT")
            sub:SetWordWrap(false)
            row.sub = sub

            local rate = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            rate:SetPoint("TOPRIGHT", -66, -4)
            rate:SetWidth(56)
            rate:SetJustifyH("RIGHT")
            row.rate = rate

            local mapBtn = makeButton(row, "Karte", 56, 20)
            mapBtn:SetPoint("RIGHT", -4, 0)
            row.mapBtn = mapBtn

            row:SetScript("OnClick", function(self)
                if self.entry and self.entry.kind == "npc" and ns.mobDrops[self.entry.id] then
                    selectedNpcId = self.entry.id
                    ns.ShowUI("mobs")
                end
            end)
            row.built = true
        end

        row.entry = e
        row.bg:SetVertexColor(1, 1, 1, (i % 2 == 0) and 0.04 or 0.01)

        if e.kind == "npc" then
            row.badge:SetText(ns.GREEN .. "[Mob]|r")
            local lv = (e.minLevel and e.minLevel > 0)
                and (e.maxLevel > e.minLevel and (" St." .. e.minLevel .. "-" .. e.maxLevel) or (" St." .. e.minLevel))
                or ""
            row.nm:SetText("|cffffffff" .. e.name .. "|r" .. ns.GREY .. lv .. "|r")
            local drTxt = e.dropRate and (ns.GOLD .. ns.FormatDropRate(e.dropRate) .. "|r") or (ns.GREY .. "?" .. "|r")
            row.rate:SetText(drTxt)
        elseif e.kind == "object" then
            row.badge:SetText(ns.CYAN .. "[Obj.]|r")
            row.nm:SetText(ns.CYAN .. e.name .. "|r")
            row.rate:SetText("")
        elseif e.kind == "vendor" then
            row.badge:SetText(ns.GOLD .. "[Händl.]|r")
            row.nm:SetText(ns.GOLD .. e.name .. "|r")
            row.rate:SetText("")
        else
            row.badge:SetText(ns.PURPLE .. "[Kiste]|r")
            row.nm:SetText(ns.PURPLE .. e.name .. "|r")
            row.rate:SetText("")
        end

        if e.kind == "container" then
            row.sub:SetText(ns.GREY .. "Item-ID #" .. tostring(e.id) .. " (Klick für Details nicht nötig)|r")
            row.mapBtn:Hide()
        else
            local coordTxt = (e.x and e.y) and string.format(" (%.1f, %.1f)", e.x, e.y) or ""
            local extra = (#(e.coords or {}) > 1) and (" · " .. #e.coords .. " Spawns") or ""
            local dng = e.dungeon and (ns.ORANGE .. " [Instanz]|r") or ""
            row.sub:SetText(ns.GREY .. (e.zoneName or "Unbekannt") .. coordTxt .. extra .. "|r" .. dng)

            if e.uiMapId and #(e.coords or {}) > 0 then
                row.mapBtn:Show()
                row.mapBtn:SetScript("OnClick", function()
                    local pins = {}
                    for k = 1, math.min(#e.coords, 60) do
                        local c = e.coords[k]
                        pins[#pins + 1] = {
                            x        = c.x,
                            y        = c.y,
                            label    = e.name,
                            kind     = e.kind,
                            itemId   = selectedItemId,
                            itemName = itemName,
                            dropRate = e.dropRate,
                            minLevel = e.minLevel,
                            maxLevel = e.maxLevel,
                        }
                    end
                    ns.ShowPinsOnMap(e.uiMapId, e.zoneName, itemName .. " · " .. e.name, pins)
                end)
            else
                row.mapBtn:Hide()
            end
        end
    end

    sf.content:SetSize(rowW, math.max(#combined * rowH, 10))
    hideUnusedRows(sf, #combined)
end

local function refreshItemList()
    local p = mainFrame.pageItems
    local sf = p.leftScroll
    if not ns.scannerReady then
        hideUnusedRows(sf, 0)
        return
    end
    local query = p.search:GetText() or ""
    itemResults = ns.SearchItems(query, DinoDropTrackerDB.onlyWithDrops, 60)

    local rowW = 228
    local rowH = 30
    for i = 1, #itemResults do
        local rec = itemResults[i]
        local row = acquireRow(sf, i, rowW, rowH)
        if not row.built then
            local ic = row:CreateTexture(nil, "ARTWORK")
            ic:SetSize(22, 22)
            ic:SetPoint("LEFT", 4, 0)
            row.ic = ic

            local nm = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            nm:SetPoint("TOPLEFT", 30, -3)
            nm:SetWidth(164)
            nm:SetJustifyH("LEFT")
            nm:SetWordWrap(false)
            row.nm = nm

            local sub = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            sub:SetPoint("TOPLEFT", 30, -16)
            sub:SetWidth(164)
            sub:SetJustifyH("LEFT")
            sub:SetWordWrap(false)
            row.sub = sub

            local bagTxt = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            bagTxt:SetPoint("RIGHT", -4, 0)
            bagTxt:SetWidth(30)
            bagTxt:SetJustifyH("RIGHT")
            row.bagTxt = bagTxt

            row:SetScript("OnClick", function(self)
                selectedItemId = self.itemId
                refreshItemList()
                refreshItemDetail()
            end)
            row.built = true
        end

        row.itemId = rec.id
        local sel = (selectedItemId == rec.id)
        row.bg:SetVertexColor(sel and 0.2 or 1, sel and 0.75 or 1, sel and 0.4 or 1, sel and 0.28 or ((i % 2 == 0) and 0.04 or 0.01))
        row.ic:SetTexture(ns.GetItemIconSafe(rec.id))
        local qHex = ns.GetQualityHex(ns.GetItemQualitySafe(rec.id))
        row.nm:SetText(qHex .. (rec.name or ("Item #" .. rec.id)) .. "|r")
        local star = ns.IsItemTracked(rec.id) and (ns.GOLD .. "★ |r") or ""
        row.sub:SetText(star .. ns.GREY .. rec.npcCount .. " Mobs · " .. rec.objCount .. " Obj.|r")
        local bag = ns.GetBagCount(rec.id)
        row.bagTxt:SetText(bag > 0 and (ns.GREEN .. bag .. "|r") or "")
    end

    sf.content:SetSize(rowW, math.max(#itemResults * rowH, 10))
    hideUnusedRows(sf, #itemResults)
end

-- ------------------------------------------------------------------ Tab 2: Mob-Suche
local function refreshMobDetail()
    local p = mainFrame.pageMobs
    local sf = p.rightScroll
    if not selectedNpcId or not ns.scannerReady then
        p.detName:SetText(ns.GREY .. "Suche links einen Mob oder klicke 'Ziel prüfen'... |r")
        p.detSub:SetText("")
        p.btnMap:Hide()
        p.btnWowhead:Hide()
        hideUnusedRows(sf, 0)
        return
    end

    local npcName = ns.GetNpcName(selectedNpcId) or ("NPC #" .. selectedNpcId)
    local loc = ns.GetMobLocation(selectedNpcId)
    local drops = ns.GetMobDrops(selectedNpcId)

    p.detName:SetText(ns.GREEN .. npcName .. "|r " .. ns.GREY .. "#" .. selectedNpcId .. "|r")
    local zTxt = loc and loc.zoneName or "Unbekannt"
    local cTxt = (loc and loc.x and loc.y) and string.format(" (%.1f, %.1f)", loc.x, loc.y) or ""
    p.detSub:SetText(ns.GREY .. zTxt .. cTxt .. "  ·  " .. #drops .. " erfasste Drops|r")

    if loc and loc.uiMapId and #(loc.coords or {}) > 0 then
        p.btnMap:Show()
        p.btnMap:SetScript("OnClick", function()
            local pins = {}
            for k = 1, math.min(#loc.coords, 60) do
                local c = loc.coords[k]
                pins[#pins + 1] = {
                    x = c.x, y = c.y, label = npcName, kind = "npc",
                }
            end
            ns.ShowPinsOnMap(loc.uiMapId, loc.zoneName, npcName, pins)
        end)
    else
        p.btnMap:Hide()
    end
    p.btnWowhead:Show()

    local rowW = 420
    local rowH = 30
    for i = 1, #drops do
        local d = drops[i]
        local row = acquireRow(sf, i, rowW, rowH)
        if not row.built then
            local ic = row:CreateTexture(nil, "ARTWORK")
            ic:SetSize(22, 22)
            ic:SetPoint("LEFT", 4, 0)
            row.ic = ic

            local nm = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            nm:SetPoint("LEFT", 32, 0)
            nm:SetWidth(235)
            nm:SetJustifyH("LEFT")
            nm:SetWordWrap(false)
            row.nm = nm

            local dr = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            dr:SetPoint("RIGHT", -72, 0)
            dr:SetWidth(54)
            dr:SetJustifyH("RIGHT")
            row.dr = dr

            local trk = makeButton(row, "Track", 56, 20)
            trk:SetPoint("RIGHT", -4, 0)
            row.trk = trk

            row:SetScript("OnClick", function(self)
                if self.itemId then
                    selectedItemId = self.itemId
                    ns.ShowUI("items")
                end
            end)
            row.built = true
        end

        row.itemId = d.itemId
        row.bg:SetVertexColor(1, 1, 1, (i % 2 == 0) and 0.04 or 0.01)
        row.ic:SetTexture(d.icon)
        local qHex = ns.GetQualityHex(d.quality)
        local bagStr = (d.bagCount > 0) and (ns.GREEN .. " (" .. d.bagCount .. ")|r") or ""
        row.nm:SetText(qHex .. d.name .. "|r" .. bagStr)
        row.dr:SetText(d.dropRate and (ns.GOLD .. ns.FormatDropRate(d.dropRate) .. "|r") or (ns.GREY .. "?|r"))

        local isTrk = ns.IsItemTracked(d.itemId)
        row.trk:SetText(isTrk and (ns.CHECK .. " OK") or "Track")
        row.trk:SetScript("OnClick", function()
            ns.ToggleTrackItem(d.itemId, d.name, 10)
            refreshMobDetail()
            refreshTabs()
        end)
    end

    sf.content:SetSize(rowW, math.max(#drops * rowH, 10))
    hideUnusedRows(sf, #drops)
end

local function refreshMobList()
    local p = mainFrame.pageMobs
    local sf = p.leftScroll
    if not ns.scannerReady then
        hideUnusedRows(sf, 0)
        return
    end
    local query = p.search:GetText() or ""
    mobResults = ns.SearchMobs(query, 60)

    local rowW = 228
    local rowH = 30
    for i = 1, #mobResults do
        local m = mobResults[i]
        local row = acquireRow(sf, i, rowW, rowH)
        if not row.built then
            local nm = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            nm:SetPoint("TOPLEFT", 6, -3)
            nm:SetWidth(214)
            nm:SetJustifyH("LEFT")
            nm:SetWordWrap(false)
            row.nm = nm

            local sub = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            sub:SetPoint("TOPLEFT", 6, -16)
            sub:SetWidth(214)
            sub:SetJustifyH("LEFT")
            sub:SetWordWrap(false)
            row.sub = sub

            row:SetScript("OnClick", function(self)
                selectedNpcId = self.npcId
                refreshMobList()
                refreshMobDetail()
            end)
            row.built = true
        end

        row.npcId = m.id
        local sel = (selectedNpcId == m.id)
        row.bg:SetVertexColor(sel and 0.2 or 1, sel and 0.75 or 1, sel and 0.4 or 1, sel and 0.28 or ((i % 2 == 0) and 0.04 or 0.01))
        row.nm:SetText("|cffffffff" .. m.name .. "|r")
        local lv = (m.minLevel and m.minLevel > 0) and ("Stufe " .. m.minLevel .. " · ") or ""
        row.sub:SetText(ns.GREY .. lv .. m.dropCount .. " Drops|r")
    end

    sf.content:SetSize(rowW, math.max(#mobResults * rowH, 10))
    hideUnusedRows(sf, #mobResults)
end

-- ------------------------------------------------------------------ Tab 3: Tracking-Watchlist
function ns.RefreshTrackingUI()
    if mainFrame then
        refreshTabs()
        if currentTab == "items" then
            refreshItemList()
            refreshItemDetail()
        elseif currentTab == "mobs" then
            refreshMobDetail()
        end
    end
    ns.UpdateMiniTracker()
    if not mainFrame or not mainFrame.pageTrack then return end

    local p = mainFrame.pageTrack
    local sf = p.scroll
    local tracked = ns.GetTrackedList and ns.GetTrackedList() or {}
    local list = tracked

    p.emptyTxt:SetShown(#list == 0)

    local checkMapId = (WorldMapFrame and WorldMapFrame:IsShown() and WorldMapFrame.GetMapID and WorldMapFrame:GetMapID()) or (ns.GetCurrentPlayerUiMapId and ns.GetCurrentPlayerUiMapId())
    local zoneScan = (checkMapId and ns.scannerReady and ns.ScanZoneForTrackedItems) and ns.ScanZoneForTrackedItems(checkMapId) or nil
    local countByItem = {}
    if zoneScan and zoneScan.perItem then
        for i = 1, #zoneScan.perItem do
            countByItem[zoneScan.perItem[i].itemId] = zoneScan.perItem[i].count
        end
    end

    local rowW = 668
    local rowH = 44
    for i = 1, #list do
        local e = list[i]
        local row = acquireRow(sf, i, rowW, rowH)
        if not row.built then
            local ic = row:CreateTexture(nil, "ARTWORK")
            ic:SetSize(26, 26)
            ic:SetPoint("LEFT", 6, 0)
            row.ic = ic

            local nm = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            nm:SetPoint("TOPLEFT", 38, -7)
            nm:SetWidth(244)
            nm:SetJustifyH("LEFT")
            nm:SetWordWrap(false)
            row.nm = nm

            local zInfo = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            zInfo:SetPoint("TOPLEFT", 38, -23)
            zInfo:SetWidth(244)
            zInfo:SetJustifyH("LEFT")
            zInfo:SetWordWrap(false)
            row.zInfo = zInfo

            local prog = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            prog:SetPoint("LEFT", 288, 0)
            prog:SetWidth(90)
            prog:SetJustifyH("CENTER")
            row.prog = prog

            local minus = makeButton(row, "-1", 32, 20)
            minus:SetPoint("LEFT", 386, 0)
            row.minus = minus

            local plus = makeButton(row, "+1", 32, 20)
            plus:SetPoint("LEFT", 422, 0)
            row.plus = plus

            local plus5 = makeButton(row, "+5", 32, 20)
            plus5:SetPoint("LEFT", 458, 0)
            row.plus5 = plus5

            local mapBtn = makeButton(row, "Karte", 58, 22)
            mapBtn:SetPoint("LEFT", 500, 0)
            row.mapBtn = mapBtn

            local detBtn = makeButton(row, "Quellen", 62, 22)
            detBtn:SetPoint("LEFT", 562, 0)
            row.detBtn = detBtn

            local delBtn = makeButton(row, "X", 28, 22)
            delBtn:SetPoint("LEFT", 628, 0)
            row.delBtn = delBtn

            row.built = true
        end

        row.bg:SetVertexColor(1, 1, 1, (i % 2 == 0) and 0.04 or 0.01)
        local curName = ns.GetItemNameSafe(e.itemId) or e.name or ("Item #" .. e.itemId)
        local qHex = ns.GetQualityHex(ns.GetItemQualitySafe(e.itemId))
        local bag = ns.GetBagCount(e.itemId)
        local tgt = e.target or 10

        row.ic:SetTexture(ns.GetItemIconSafe(e.itemId))
        local slotColor = (e.slot == 2) and ns.PURPLE or ns.GREEN
        local dot = slotColor .. "● |r"
        row.nm:SetText(dot .. qHex .. curName .. "|r")
        local zc = countByItem[e.itemId] or 0
        local zName = (zoneScan and zoneScan.zoneName) or "Gebiet"
        if zc > 0 then
            row.zInfo:SetText(ns.GREEN .. "Hier in " .. zName .. ": " .. zc .. " Spawns|r")
        else
            row.zInfo:SetText(ns.GREY .. "In " .. zName .. ": keine Spawns gefunden|r")
        end
        if bag >= tgt then
            row.prog:SetText(ns.CHECK .. " " .. ns.GREEN .. bag .. " / " .. tgt .. "|r")
        else
            row.prog:SetText(ns.GOLD .. bag .. "|r / " .. tgt)
        end

        row.minus:SetScript("OnClick", function() ns.AdjustTrackTarget(e.itemId, -1) end)
        row.plus:SetScript("OnClick",  function() ns.AdjustTrackTarget(e.itemId, 1) end)
        row.plus5:SetScript("OnClick", function() ns.AdjustTrackTarget(e.itemId, 5) end)
        row.mapBtn:SetScript("OnClick", function()
            local data = ns.GetBestMapPinsForItem(e.itemId)
            if data then
                ns.ShowPinsOnMap(data.uiMapId, data.zoneName, data.title, data.pins)
            else
                ns.Print("Keine Weltkarten-Spawns für " .. curName .. " gefunden.")
            end
        end)
        row.detBtn:SetScript("OnClick", function()
            selectedItemId = e.itemId
            ns.ShowUI("items")
        end)
        row.delBtn:SetScript("OnClick", function()
            ns.ToggleTrackItem(e.itemId, curName)
        end)
    end

    sf.content:SetSize(rowW, math.max(#list * rowH, 10))
    hideUnusedRows(sf, #list)
end

-- ------------------------------------------------------------------ Hauptfenster erstellen
local function buildMainFrame()
    if mainFrame then return mainFrame end

    local f = CreateFrame("Frame", "DinoDropTrackerFrame", UIParent, "BackdropTemplate")
    f:SetSize(730, 495)
    f:SetPoint("CENTER")
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    applyBackdrop(f, { 0.05, 0.06, 0.08, 0.96 }, { 0.25, 0.85, 0.45, 0.92 }, BACKDROP_MAIN)
    table.insert(UISpecialFrames, "DinoDropTrackerFrame")

    -- Header
    local dino = f:CreateTexture(nil, "ARTWORK")
    dino:SetSize(30, 30)
    dino:SetPoint("TOPLEFT", 12, -10)
    dino:SetTexture(ns.DINO_ICON)
    dino:SetVertexColor(0.55, 1.0, 0.68)

    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("LEFT", dino, "RIGHT", 8, 4)
    title:SetText(ns.GREEN .. "Dino's|r Drop-Tracker")

    local status = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    status:SetPoint("LEFT", dino, "RIGHT", 8, -9)
    status:SetText(ns.GREY .. "WoW Forever · QuestieDB (nur lesend) · /ddt|r")
    f.status = status

    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetSize(26, 26)
    close:SetPoint("TOPRIGHT", -6, -6)

    -- Tabs + Stufen-Button
    f.tabItems = makeButton(f, "Item-Suche", 84, 24, function()
        currentTab = "items"
        refreshTabs()
        refreshItemList()
        refreshItemDetail()
    end)
    f.tabItems:SetPoint("TOPRIGHT", -306, -14)

    f.tabMobs = makeButton(f, "Mob-Suche", 84, 24, function()
        currentTab = "mobs"
        refreshTabs()
        refreshMobList()
        refreshMobDetail()
    end)
    f.tabMobs:SetPoint("LEFT", f.tabItems, "RIGHT", 4, 0)

    f.tabTrack = makeButton(f, "Tracking (0)", 94, 24, function()
        currentTab = "track"
        refreshTabs()
        ns.RefreshTrackingUI()
    end)
    f.tabTrack:SetPoint("LEFT", f.tabMobs, "RIGHT", 4, 0)

    local matPopup
    local function toggleMatPopup(anchor)
        if not matPopup then
            local mp = CreateFrame("Frame", "DinoDropTrackerMatTierPopup", f, "BackdropTemplate")
            mp:SetSize(228, 208)
            mp:SetFrameStrata("FULLSCREEN_DIALOG")
            mp:SetFrameLevel(150)
            mp:EnableMouse(true)
            mp:SetClampedToScreen(true)
            applyBackdrop(mp, { 0.05, 0.06, 0.09, 0.97 }, { 0.25, 0.85, 0.45, 0.92 }, BACKDROP_MAIN)

            local mpTitle = mp:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            mpTitle:SetPoint("TOPLEFT", 10, -9)
            mpTitle:SetText("|cff33ff66Tooltip-Anzeigen (1–6)|r")

            local checks = {
                { key = "showMaterialTiers",     label = "Alle Stufen (Hauptschalter)" },
                { key = "showMatMeat",           label = "Fleisch & Eier" },
                { key = "showMatFish",           label = "Fisch" },
                { key = "showMatScales",         label = "Schuppen & Spezialleder" },
                { key = "showSkinningTooltip",   label = "Kürschner-Vorschau (Tiere)" },
                { key = "showDisenchantTooltip", label = "Entzauber-Vorschau (Items)" },
                { key = "showClothTooltip",      label = "Stoff-Vorschau (Humanoide)" },
            }
            mp.cbs = {}
            for i, info in ipairs(checks) do
                local cb = CreateFrame("CheckButton", nil, mp, "UICheckButtonTemplate")
                cb:SetSize(22, 22)
                cb:SetPoint("TOPLEFT", 8, -26 - (i - 1) * 24)
                local lbl = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                lbl:SetPoint("LEFT", cb, "RIGHT", 2, 0)
                lbl:SetText(info.label)
                cb:SetScript("OnClick", function(self)
                    if not DinoDropTrackerCharDB then DinoDropTrackerCharDB = {} end
                    if not DinoDropTrackerCharDB.settings then DinoDropTrackerCharDB.settings = {} end
                    DinoDropTrackerCharDB.settings[info.key] = self:GetChecked() and true or false
                    if f.tabStufen then
                        local on = (DinoDropTrackerCharDB.settings.showMaterialTiers ~= false)
                        f.tabStufen:SetText(on and "Stufen: An" or "Stufen: Aus")
                    end
                end)
                mp.cbs[info.key] = cb
            end
            mp:Hide()
            matPopup = mp
        end
        if matPopup:IsShown() then
            matPopup:Hide()
            return
        end
        local s = (DinoDropTrackerCharDB and DinoDropTrackerCharDB.settings) or {}
        for key, cb in pairs(matPopup.cbs) do
            cb:SetChecked(s[key] ~= false)
        end
        matPopup:ClearAllPoints()
        matPopup:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -4)
        matPopup:Show()
    end

    local stufenOn = not (DinoDropTrackerCharDB and DinoDropTrackerCharDB.settings and DinoDropTrackerCharDB.settings.showMaterialTiers == false)
    f.tabStufen = makeButton(f, stufenOn and "Stufen: An" or "Stufen: Aus", 84, 24, nil)
    f.tabStufen:SetPoint("LEFT", f.tabTrack, "RIGHT", 4, 0)
    f.tabStufen:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    f.tabStufen:SetScript("OnClick", function(self, btn)
        if btn == "RightButton" then
            toggleMatPopup(self)
            return
        end
        if not DinoDropTrackerCharDB then DinoDropTrackerCharDB = {} end
        if not DinoDropTrackerCharDB.settings then DinoDropTrackerCharDB.settings = {} end
        local cur = (DinoDropTrackerCharDB.settings.showMaterialTiers ~= false)
        DinoDropTrackerCharDB.settings.showMaterialTiers = not cur
        self:SetText(DinoDropTrackerCharDB.settings.showMaterialTiers and "Stufen: An" or "Stufen: Aus")
        if matPopup and matPopup:IsShown() and matPopup.cbs and matPopup.cbs.showMaterialTiers then
            matPopup.cbs.showMaterialTiers:SetChecked(DinoDropTrackerCharDB.settings.showMaterialTiers)
        end
    end)
    f.tabStufen:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine("Material-Stufen & Tooltip-Vorschau", 0.2, 1, 0.4)
        GameTooltip:AddLine("Zeigt 6er-Stufen bei Materialien sowie Kürschner-, Stoff- & Entzauber-Vorschau.", 1, 1, 1, true)
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Linksklick: Alle Material-Stufen ein- / ausschalten", 0.35, 1, 0.55)
        GameTooltip:AddLine("Rechtsklick: Fleisch, Fisch, Schuppen, Kürschnern, Entzaubern & Stoff", 0.75, 0.85, 1)
        GameTooltip:Show()
    end)
    f.tabStufen:SetScript("OnLeave", GameTooltip_Hide)

    -- Scan-Fortschrittsbalken
    local pBar = CreateFrame("StatusBar", nil, f)
    pBar:SetSize(706, 10)
    pBar:SetPoint("TOPLEFT", 12, -46)
    pBar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    pBar:SetStatusBarColor(0.22, 0.9, 0.45, 0.9)
    local pBg = pBar:CreateTexture(nil, "BACKGROUND")
    pBg:SetAllPoints()
    pBg:SetTexture("Interface\\Buttons\\WHITE8x8")
    pBg:SetVertexColor(0.12, 0.14, 0.16, 0.9)
    f.pBar = pBar

    local pTxt = pBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    pTxt:SetPoint("CENTER")
    pTxt:SetText("Lade QuestieDB...")
    f.pTxt = pTxt

    -- ---- PAGE 1: ITEM-SUCHE ----
    local pI = CreateFrame("Frame", nil, f)
    pI:SetPoint("TOPLEFT", 12, -62)
    pI:SetPoint("BOTTOMRIGHT", -12, 12)
    f.pageItems = pI

    local sBox = CreateFrame("EditBox", nil, pI, "InputBoxTemplate")
    sBox:SetSize(218, 22)
    sBox:SetPoint("TOPLEFT", 6, -4)
    sBox:SetAutoFocus(false)
    sBox:SetScript("OnTextChanged", function()
        if ns.scannerReady then refreshItemList() end
    end)
    sBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    pI.search = sBox

    local clrBtn = makeButton(pI, "X", 24, 22, function()
        sBox:SetText("")
        sBox:ClearFocus()
    end)
    clrBtn:SetPoint("LEFT", sBox, "RIGHT", 4, 0)

    local chk = CreateFrame("CheckButton", nil, pI, "UICheckButtonTemplate")
    chk:SetSize(22, 22)
    chk:SetPoint("TOPLEFT", 2, -28)
    chk:SetChecked(DinoDropTrackerDB.onlyWithDrops)
    chk:SetScript("OnClick", function(self)
        DinoDropTrackerDB.onlyWithDrops = self:GetChecked() and true or false
        refreshItemList()
    end)
    local chkLbl = pI:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    chkLbl:SetPoint("LEFT", chk, "RIGHT", 2, 0)
    chkLbl:SetText("Nur Items mit Drop-Quellen")

    local iLeftBg = CreateFrame("Frame", nil, pI, "BackdropTemplate")
    iLeftBg:SetSize(256, 366)
    iLeftBg:SetPoint("TOPLEFT", 0, -52)
    applyBackdrop(iLeftBg, { 0.03, 0.04, 0.05, 0.9 }, { 0.25, 0.3, 0.32, 0.85 }, BACKDROP_PANEL)

    pI.leftScroll = makeScrollList(iLeftBg)
    pI.leftScroll:SetPoint("TOPLEFT", 4, -4)
    pI.leftScroll:SetPoint("BOTTOMRIGHT", -24, 4)

    local iDetBg = CreateFrame("Frame", nil, pI, "BackdropTemplate")
    iDetBg:SetSize(444, 70)
    iDetBg:SetPoint("TOPRIGHT", 0, -4)
    applyBackdrop(iDetBg, { 0.04, 0.06, 0.05, 0.92 }, { 0.22, 0.72, 0.4, 0.8 }, BACKDROP_PANEL)

    pI.detIcon = iDetBg:CreateTexture(nil, "ARTWORK")
    pI.detIcon:SetSize(38, 38)
    pI.detIcon:SetPoint("TOPLEFT", 10, -10)

    pI.detName = iDetBg:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    pI.detName:SetPoint("TOPLEFT", 56, -10)
    pI.detName:SetWidth(374)
    pI.detName:SetJustifyH("LEFT")
    pI.detName:SetWordWrap(false)

    pI.detSub = iDetBg:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    pI.detSub:SetPoint("TOPLEFT", 56, -28)
    pI.detSub:SetWidth(374)
    pI.detSub:SetJustifyH("LEFT")

    pI.btnTrack = makeButton(iDetBg, "Tracken", 96, 20, function()
        if selectedItemId then
            local rec = ns.itemsById[selectedItemId]
            ns.ToggleTrackItem(selectedItemId, rec and rec.name, 10)
            refreshItemDetail()
            refreshItemList()
            refreshTabs()
        end
    end)
    pI.btnTrack:SetPoint("BOTTOMLEFT", 56, 6)

    pI.btnMapAll = makeButton(iDetBg, "Alle auf Karte", 102, 20, function()
        if selectedItemId then
            local data = ns.GetBestMapPinsForItem(selectedItemId)
            if data then
                ns.ShowPinsOnMap(data.uiMapId, data.zoneName, data.title, data.pins)
            else
                ns.Print("Keine Weltkarten-Koordinaten für dieses Item gefunden.")
            end
        end
    end)
    pI.btnMapAll:SetPoint("LEFT", pI.btnTrack, "RIGHT", 6, 0)

    pI.btnWowhead = makeButton(iDetBg, "Wowhead", 76, 20, function()
        if selectedItemId then
            local rec = ns.itemsById[selectedItemId]
            showWowheadPopup("item", selectedItemId, rec and rec.name)
        end
    end)
    pI.btnWowhead:SetPoint("LEFT", pI.btnMapAll, "RIGHT", 6, 0)

    local iRightBg = CreateFrame("Frame", nil, pI, "BackdropTemplate")
    iRightBg:SetSize(444, 340)
    iRightBg:SetPoint("BOTTOMRIGHT", 0, 2)
    applyBackdrop(iRightBg, { 0.03, 0.04, 0.05, 0.9 }, { 0.25, 0.3, 0.32, 0.85 }, BACKDROP_PANEL)

    pI.rightScroll = makeScrollList(iRightBg)
    pI.rightScroll:SetPoint("TOPLEFT", 4, -4)
    pI.rightScroll:SetPoint("BOTTOMRIGHT", -24, 4)

    -- ---- PAGE 2: MOB-SUCHE ----
    local pM = CreateFrame("Frame", nil, f)
    pM:SetPoint("TOPLEFT", 12, -62)
    pM:SetPoint("BOTTOMRIGHT", -12, 12)
    f.pageMobs = pM

    local mSearch = CreateFrame("EditBox", nil, pM, "InputBoxTemplate")
    mSearch:SetSize(166, 22)
    mSearch:SetPoint("TOPLEFT", 6, -4)
    mSearch:SetAutoFocus(false)
    mSearch:SetScript("OnTextChanged", function()
        if ns.scannerReady then refreshMobList() end
    end)
    mSearch:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    pM.search = mSearch

    local tgtBtn = makeButton(pM, "Ziel prüfen", 76, 22, function()
        ns.InspectTargetMob()
    end)
    tgtBtn:SetPoint("LEFT", mSearch, "RIGHT", 6, 0)

    local mLeftBg = CreateFrame("Frame", nil, pM, "BackdropTemplate")
    mLeftBg:SetSize(256, 388)
    mLeftBg:SetPoint("TOPLEFT", 0, -30)
    applyBackdrop(mLeftBg, { 0.03, 0.04, 0.05, 0.9 }, { 0.25, 0.3, 0.32, 0.85 }, BACKDROP_PANEL)

    pM.leftScroll = makeScrollList(mLeftBg)
    pM.leftScroll:SetPoint("TOPLEFT", 4, -4)
    pM.leftScroll:SetPoint("BOTTOMRIGHT", -24, 4)

    local mDetBg = CreateFrame("Frame", nil, pM, "BackdropTemplate")
    mDetBg:SetSize(444, 62)
    mDetBg:SetPoint("TOPRIGHT", 0, -4)
    applyBackdrop(mDetBg, { 0.04, 0.06, 0.05, 0.92 }, { 0.22, 0.72, 0.4, 0.8 }, BACKDROP_PANEL)

    pM.detName = mDetBg:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    pM.detName:SetPoint("TOPLEFT", 12, -10)
    pM.detName:SetWidth(418)
    pM.detName:SetJustifyH("LEFT")

    pM.detSub = mDetBg:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    pM.detSub:SetPoint("TOPLEFT", 12, -26)
    pM.detSub:SetWidth(270)
    pM.detSub:SetJustifyH("LEFT")

    pM.btnMap = makeButton(mDetBg, "Auf Karte", 82, 20)
    pM.btnMap:SetPoint("BOTTOMRIGHT", -88, 6)

    pM.btnWowhead = makeButton(mDetBg, "Wowhead", 76, 20, function()
        if selectedNpcId then
            showWowheadPopup("npc", selectedNpcId, ns.GetNpcName(selectedNpcId))
        end
    end)
    pM.btnWowhead:SetPoint("BOTTOMRIGHT", -8, 6)

    local mRightBg = CreateFrame("Frame", nil, pM, "BackdropTemplate")
    mRightBg:SetSize(444, 348)
    mRightBg:SetPoint("BOTTOMRIGHT", 0, 2)
    applyBackdrop(mRightBg, { 0.03, 0.04, 0.05, 0.9 }, { 0.25, 0.3, 0.32, 0.85 }, BACKDROP_PANEL)

    pM.rightScroll = makeScrollList(mRightBg)
    pM.rightScroll:SetPoint("TOPLEFT", 4, -4)
    pM.rightScroll:SetPoint("BOTTOMRIGHT", -24, 4)

    -- ---- PAGE 3: TRACKING ----
    local pT = CreateFrame("Frame", nil, f)
    pT:SetPoint("TOPLEFT", 12, -62)
    pT:SetPoint("BOTTOMRIGHT", -12, 12)
    f.pageTrack = pT

    local tBg = CreateFrame("Frame", nil, pT, "BackdropTemplate")
    tBg:SetPoint("TOPLEFT", 0, -4)
    tBg:SetPoint("BOTTOMRIGHT", 0, 32)
    applyBackdrop(tBg, { 0.03, 0.04, 0.05, 0.9 }, { 0.25, 0.3, 0.32, 0.85 }, BACKDROP_PANEL)

    pT.scroll = makeScrollList(tBg)
    pT.scroll:SetPoint("TOPLEFT", 6, -6)
    pT.scroll:SetPoint("BOTTOMRIGHT", -26, 6)

    local emptyTxt = tBg:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    emptyTxt:SetPoint("CENTER")
    emptyTxt:SetText(ns.GREY .. "Noch keine Items getrackt.\nSuche unter 'Item-Suche' (z. B. Essenz des Lebens) und klicke auf 'Tracken'.|r")
    pT.emptyTxt = emptyTxt

    local miniChk = CreateFrame("CheckButton", nil, pT, "UICheckButtonTemplate")
    miniChk:SetSize(22, 22)
    miniChk:SetPoint("BOTTOMLEFT", 2, 4)
    miniChk:SetChecked(DinoDropTrackerDB.showMiniTracker)
    miniChk:SetScript("OnClick", function(self)
        DinoDropTrackerDB.showMiniTracker = self:GetChecked() and true or false
        ns.UpdateMiniTracker()
    end)
    local miniLbl = pT:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    miniLbl:SetPoint("LEFT", miniChk, "RIGHT", 4, 0)
    miniLbl:SetText("Mini-Liste")

    local autoChk = CreateFrame("CheckButton", nil, pT, "UICheckButtonTemplate")
    autoChk:SetSize(22, 22)
    autoChk:SetPoint("LEFT", miniLbl, "RIGHT", 14, 0)
    autoChk:SetChecked(DinoDropTrackerDB.autoZoneScan)
    autoChk:SetScript("OnClick", function(self)
        DinoDropTrackerDB.autoZoneScan = self:GetChecked() and true or false
        if DinoDropTrackerDB.autoZoneScan then
            ns.AutoScanOpenMap(true)
        end
    end)
    local autoLbl = pT:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    autoLbl:SetPoint("LEFT", autoChk, "RIGHT", 4, 0)
    autoLbl:SetText("Karte auto-scannen (max. 2 Items)")

    local scanNowBtn = makeButton(pT, "Gebiet scannen", 112, 22, function()
        local mapId = (WorldMapFrame and WorldMapFrame:IsShown() and WorldMapFrame.GetMapID and WorldMapFrame:GetMapID()) or (ns.GetCurrentPlayerUiMapId and ns.GetCurrentPlayerUiMapId())
        if not mapId then
            ns.Print("Kein gültiges Gebiet erkannt.")
            return
        end
        if C_Map and C_Map.OpenWorldMap then
            pcall(C_Map.OpenWorldMap, mapId)
        end
        ns.After(0.12, function()
            ns.AutoScanOpenMap(true)
        end)
    end)
    scanNowBtn:SetPoint("BOTTOMRIGHT", -166, 4)

    local clrPinsBtn = makeButton(pT, "Alle Karten-Pins löschen", 160, 22, function()
        ns.ClearMapPins()
        ns.Print("Karten-Pins entfernt.")
    end)
    clrPinsBtn:SetPoint("BOTTOMRIGHT", 0, 4)

    f:Hide()
    mainFrame = f
    return f
end

-- ------------------------------------------------------------------ Öffentliche UI-Funktionen
function ns.OnScanProgress(done, total)
    if not mainFrame or not mainFrame.pBar then return end
    if total and total > 0 then
        mainFrame.pBar:SetMinMaxValues(0, total)
        mainFrame.pBar:SetValue(done)
        mainFrame.pTxt:SetText(string.format("Indexiere QuestieDB: %d / %d Items...", done, total))
    end
end

function ns.OnScannerReady()
    if mainFrame then
        mainFrame.pBar:Hide()
        mainFrame.status:SetText(ns.GREY .. "WoW Forever · " .. #ns.itemList .. " Items indexiert · /ddt|r")
        refreshItemList()
        refreshItemDetail()
        refreshMobList()
        refreshMobDetail()
        ns.RefreshTrackingUI()
    end
    if ns.AutoScanOpenMap then ns.AutoScanOpenMap(false) end
end

function ns.ShowUI(tab, itemIdOrQuery)
    ns.safeCall("ShowUI", function()
        local f = buildMainFrame()
        if tab then currentTab = tab end
        if ns.scannerReady then
            f.pBar:Hide()
            f.status:SetText(ns.GREY .. "WoW Forever · " .. #ns.itemList .. " Items indexiert · /ddt|r")
        elseif not ns.scannerStarted and ns.StartScanner then
            ns.StartScanner()
        end

        if type(itemIdOrQuery) == "number" then
            selectedItemId = itemIdOrQuery
            currentTab = "items"
        elseif type(itemIdOrQuery) == "string" and itemIdOrQuery ~= "" then
            f.pageItems.search:SetText(itemIdOrQuery)
            currentTab = "items"
        end

        f:Show()
        refreshTabs()
        if currentTab == "items" then
            refreshItemList()
            refreshItemDetail()
        elseif currentTab == "mobs" then
            refreshMobList()
            refreshMobDetail()
        else
            ns.RefreshTrackingUI()
        end
    end)
end

function ns.ToggleUI()
    if mainFrame and mainFrame:IsShown() then
        mainFrame:Hide()
    else
        ns.ShowUI()
    end
end

function ns.InspectTargetMob()
    local npcId = ns.GetTargetNpcId()
    if not npcId then
        ns.Print("Kein NPC/Mob im Ziel (wähle zuerst einen Gegner an).")
        return
    end
    selectedNpcId = npcId
    ns.ShowUI("mobs")
end

function ns.OnTargetChanged()
    -- Optional: UI nur aktualisieren, wenn Mob-Tab offen & leere Suche
    if mainFrame and mainFrame:IsShown() and currentTab == "mobs" and (mainFrame.pageMobs.search:GetText() or "") == "" then
        refreshMobList()
    end
end
