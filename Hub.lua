-- Dino_Fortschritt · Suite-Kern: Isolierte Namespaces & Modul-Steuerung für alle 3 Dino-Addons
local ADDON, _m = ...

_m.ADDON_NAME = ADDON
_m.VERSION    = "1.0.0"
_m.MEDIA      = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"
_m.DINO_ICON  = _m.MEDIA .. "dino"

-- Getrennte Modul-Namespaces (verhindert jegliche Namenskollisionen zwischen den 3 Modulen)
_m.Quests  = { HubManaged = true, Hub = _m, HubKey = "quests" }
_m.Rezepte = { HubManaged = true, Hub = _m, HubKey = "rezepte" }
_m.Drops   = { HubManaged = true, Hub = _m, HubKey = "drops" }

function _m.Print(msg)
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("|cff00d8ffDino's Fortschritt|r: " .. tostring(msg))
    end
end

function _m.EnsureDefaults()
    if type(DinoFortschrittDB) ~= "table" then DinoFortschrittDB = {} end
    if type(DinoFortschrittDB.modules) ~= "table" then
        DinoFortschrittDB.modules = {
            quests  = true,
            rezepte = true,
            drops   = true,
        }
    else
        if type(DinoFortschrittDB.modules.quests)  ~= "boolean" then DinoFortschrittDB.modules.quests  = true end
        if type(DinoFortschrittDB.modules.rezepte) ~= "boolean" then DinoFortschrittDB.modules.rezepte = true end
        if type(DinoFortschrittDB.modules.drops)   ~= "boolean" then DinoFortschrittDB.modules.drops   = true end
    end
    if type(DinoFortschrittDB.minimap) ~= "table" then
        DinoFortschrittDB.minimap = { angle = 225, hide = false }
    end
end

function _m.IsModuleEnabled(key)
    _m.EnsureDefaults()
    return DinoFortschrittDB.modules[key] == true
end

function _m.SetModuleEnabled(key, enabled)
    _m.EnsureDefaults()
    DinoFortschrittDB.modules[key] = enabled and true or false
    _m.needsReload = true
    -- UI-Buttons sofort aktualisieren
    if _m.ApplyModuleVisibility then _m.ApplyModuleVisibility() end
end

local ev = CreateFrame("Frame")
pcall(ev.RegisterEvent, ev, "ADDON_LOADED")
ev:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" and arg1 == ADDON then
        _m.EnsureDefaults()
    end
end)
