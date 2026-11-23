-- Start-up: load saved data, and the ways to open the window (/honeycomb and WoW's
-- addon menu).
local addonName, ns = ...

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent", function(self, event, name)
    if event == "ADDON_LOADED" and name == addonName then
        ns.Profile.load()
        ns.Stats.load()
        self:UnregisterEvent("ADDON_LOADED")
    end
end)

SLASH_HONEYCOMB1 = "/honeycomb"
SlashCmdList.HONEYCOMB = function() ns.UI.toggle() end

-- Named in the TOC's AddonCompartmentFunc: WoW's addon menu button calls it.
function Honeycomb_OnAddonCompartmentClick()
    ns.UI.toggle()
end
