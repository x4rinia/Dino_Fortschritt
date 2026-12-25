-- Dino_DropTracker (Standalone) · Eigenständiger Wrapper ohne Questfortschritt-Modul
local _, _m = ...

_m.Drops = {
    HubManaged = false,
    Hub = _m,
    HubKey = "drops",
}

function _m.IsModuleEnabled()
    return true
end
