local ADDON, ns = ...

-- A minimap button that opens the settings window. Made with LibDBIcon (in
-- Libs\, as NodeSightSparkles and Ackis carry it on Forever), so it can be
-- dragged around the minimap and minimap button collectors know it (its
-- frame is LibDBIcon10_ErenorCraftingCount). Its position and whether it is
-- shown are kept in ns.db.minimap, which LibDBIcon reads and writes.

local ICON = "Interface\\Icons\\INV_Misc_Book_11"

ns.MinimapButton = {}

local function library()
	return LibStub and LibStub("LibDBIcon-1.0", true), LibStub and LibStub("LibDataBroker-1.1", true)
end

-- shown or hidden as ns.db.minimap.hide says
function ns.MinimapButton.Refresh()
	local icon = library()
	if icon and ns.db and icon:IsRegistered(ADDON) then
		icon:Refresh(ADDON, ns.db.minimap)
	end
end

ns.RegisterEvent("PLAYER_LOGIN", function()
	local icon, broker = library()
	if not icon or not broker or not ns.db or icon:IsRegistered(ADDON) then
		return
	end
	local object = broker:NewDataObject(ADDON, {
		type = "launcher",
		text = ADDON,
		icon = ICON,
		OnClick = function()
			ns.Settings.Toggle()
		end,
		OnTooltipShow = function(tooltip)
			tooltip:AddLine(ADDON)
			tooltip:AddLine("Click: settings \194\183 Drag: move", 1, 1, 1)
		end,
	})
	if object then
		icon:Register(ADDON, object, ns.db.minimap)
	end
end)
