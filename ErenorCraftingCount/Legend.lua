local ADDON, ns = ...

-- A small button left of the profession window's skill bar
-- (ProfessionsFrame.CraftingPage.RankBar, the name AnoUI's
-- NativeProfessions.lua uses on this client): hovering it shows what the
-- numbers and colours mean, clicking it opens the settings window.
-- The legend is built at every hover, so it follows the colour settings,
-- the C and guild bank settings, and whether Syndicator is there.

local CreateFrame = CreateFrame

local ICON = "Interface\\Icons\\INV_Misc_QuestionMark"
local SIZE = 18
local GAP = 8
local GREY = "|cff999999"
-- the same as Reagents.lua
local MINE = "|cff8fdf8f"
local GUILD = "|cffffd070"
-- a solid layer under the legend's text, so the game shows less through
-- it; GameTooltip is shared by every tooltip, so the layer is ours only
-- while the legend is on, and hides with the tooltip
local BACKGROUND = { 0.09, 0.09, 0.19, 0.9 }
-- inside the tooltip's border
local INSET = 4

local button
local backgroundLayer

local function showBackground(tooltip)
	if not backgroundLayer then
		backgroundLayer = tooltip:CreateTexture(nil, "BACKGROUND", nil, 1)
		backgroundLayer:SetPoint("TOPLEFT", INSET, -INSET)
		backgroundLayer:SetPoint("BOTTOMRIGHT", -INSET, INSET)
		backgroundLayer:SetColorTexture(BACKGROUND[1], BACKGROUND[2], BACKGROUND[3], BACKGROUND[4])
	end
	backgroundLayer:Show()
end

local function hideBackground()
	if backgroundLayer then
		backgroundLayer:Hide()
	end
end

local function line(tooltip, text)
	tooltip:AddLine(text, 1, 1, 1)
end

local function addLegend(tooltip)
	local db = ns.db
	local a, b, c = ns.ColorCode(db.colors.a), ns.ColorCode(db.colors.b), ns.ColorCode(db.colors.c)
	local hasSyndicator = ns.Counts.HasSyndicator()
	local showC = db.showC and hasSyndicator

	tooltip:AddLine(ADDON)
	line(tooltip, " ")
	if showC then
		line(tooltip, "After each recipe: " .. GREY .. "[" .. a .. "A" .. GREY .. "/" .. b .. "B" .. GREY .. "/" .. c .. "C" .. GREY .. "]")
	else
		line(tooltip, "After each recipe: " .. GREY .. "[" .. a .. "A" .. GREY .. "/" .. b .. "B" .. GREY .. "]")
	end
	line(tooltip, a .. "A|r  craftable")
	line(tooltip, b .. "B|r  craftable by buying what vendors sell")
	if showC then
		local where = db.guildBanks and "bags, banks, mail and guild banks" or "bags, banks and mail"
		line(tooltip, c .. "C|r  craftable with mats from all your characters' " .. where)
	elseif not hasSyndicator then
		line(tooltip, GREY .. "C needs the Syndicator addon")
	end
	line(tooltip, b .. ns.INFINITY .. "|r  every reagent is sold by vendors")

	if db.reagentInfo then
		line(tooltip, " ")
		line(tooltip, "Under each reagent in the recipe panel:")
		line(tooltip, b .. "sold by vendors")
		if hasSyndicator then
			line(tooltip, GREY .. "bank/mail: " .. MINE .. "this character's bank and mail")
			line(tooltip, GREY .. "alts: " .. c .. "your other characters")
			if db.guildBanks then
				line(tooltip, GREY .. "guild: " .. GUILD .. "guild banks")
			end
		end
	end

	line(tooltip, " ")
	line(tooltip, GREY .. "Click: settings")
end

-- the profession window loads on demand: try on every addon load until it is there
local function hook()
	if button then
		return
	end
	local page = ProfessionsFrame and ProfessionsFrame.CraftingPage
	local rankBar = page and page.RankBar
	if not rankBar then
		return
	end
	-- a child of the crafting page, so it goes away with it on the other tabs
	button = CreateFrame("Button", nil, page)
	button:SetSize(SIZE, SIZE)
	button:SetPoint("RIGHT", rankBar, "LEFT", -GAP, 0)
	button:SetNormalTexture(ICON)
	button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	button:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
		ns.SafeCall(addLegend, GameTooltip)
		ns.SafeCall(showBackground, GameTooltip)
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)
	button:SetScript("OnClick", function()
		ns.Settings.Toggle()
	end)
	-- on every hide of the tooltip, not only on our OnLeave, so the game's
	-- tooltips never keep the layer
	GameTooltip:HookScript("OnHide", hideBackground)
end

ns.RegisterEvent("ADDON_LOADED", hook)
ns.RegisterEvent("PLAYER_LOGIN", hook)
ns.RegisterEvent("TRADE_SKILL_SHOW", hook)
