local ADDON, ns = ...

-- Adds "B/C" (or "B" without Syndicator) after the client's own "[A]" on the
-- recipe rows of ProfessionsFrame.CraftingPage.RecipeList (names from /fstack).
-- The rows are the client's: we only add a font string of our own to each,
-- kept in a local table, and never change the client's text. The row
-- callback is the one AnoUI uses on this client (NativeProfessions.lua).

local type, tostring, math, setmetatable = type, tostring, math, setmetatable
local HUGE = math.huge

-- UTF-8 for the infinity sign; the game font may not have it (to test)
local INFINITY = "\226\136\158"
local COLOR = { 0.45, 0.75, 1 }

-- [row] = our font string; weak keys so the client's row pool owns the rows
local texts = setmetatable({}, { __mode = "k" })
local scrollBox

local function format(n)
	if n == HUGE then
		return INFINITY
	end
	return tostring(n)
end

-- someone else's profession (a link, a guild list): our bags say nothing about it
local function isOtherProfession()
	local api = C_TradeSkillUI
	return (api.IsTradeSkillLinked and api.IsTradeSkillLinked())
		or (api.IsTradeSkillGuild and api.IsTradeSkillGuild())
end

-- on Retail the row's element is a tree node whose data holds recipeInfo;
-- not verified on this client, hence the checks
local function recipeIDOf(elementData)
	if type(elementData) ~= "table" then
		return nil
	end
	local data = elementData.GetData and elementData:GetData() or elementData
	local info = type(data) == "table" and data.recipeInfo
	if type(info) == "table" and type(info.recipeID) == "number" then
		return info.recipeID
	end
end

local function lineFor(recipeID)
	local a, b, c = ns.Counts.Get(recipeID)
	if not a then
		return nil
	end
	-- nothing to add when vendor mats and other characters change nothing
	local best = c and math.max(b, c) or b
	if best <= a then
		return nil
	end
	if c then
		return format(b) .. "/" .. format(c)
	end
	return format(b)
end

local function textFor(row)
	local text = texts[row]
	if text then
		return text
	end
	text = row:CreateFontString(nil, "OVERLAY")
	local font, size, flags
	if row.Label and row.Label.GetFont then
		font, size, flags = row.Label:GetFont()
	end
	if font then
		text:SetFont(font, size, flags)
	else
		text:SetFontObject(GameFontHighlightSmall)
	end
	text:SetTextColor(COLOR[1], COLOR[2], COLOR[3])
	texts[row] = text
	return text
end

-- right after the client's count when it is a font string of its own,
-- else right after the label's text
local function place(text, row)
	local anchor = row.Label
	local count = row.Count
	if count and count.IsShown and count:IsShown() and (count:GetText() or "") ~= "" then
		anchor = count
	end
	text:ClearAllPoints()
	text:SetPoint("LEFT", anchor, "LEFT", anchor:GetStringWidth() + 4, 0)
end

local function paint(row, elementData)
	local recipeID
	if row.Label and not isOtherProfession() then
		if elementData == nil and row.GetElementData then
			elementData = row:GetElementData()
		end
		recipeID = recipeIDOf(elementData)
	end
	local line = recipeID and lineFor(recipeID)
	if not line then
		if texts[row] then
			texts[row]:Hide()
		end
		return
	end
	local text = textFor(row)
	text:SetText(line)
	place(text, row)
	text:Show()
end

local function repaint()
	if not scrollBox or not scrollBox:IsVisible() then
		return
	end
	scrollBox:ForEachFrame(function(row, elementData)
		ns.SafeCall(paint, row, elementData)
	end)
end

-- the profession window loads on demand: try on every addon load until it is there
local function hook()
	if scrollBox then
		return
	end
	local page = ProfessionsFrame and ProfessionsFrame.CraftingPage
	local scroll = page and page.RecipeList and page.RecipeList.ScrollBox
	if not scroll or not ScrollUtil or not ScrollUtil.AddInitializedFrameCallback then
		return
	end
	scrollBox = scroll
	-- rows already drawn are painted by repaint(), not by the callback's own
	-- "existing frames" pass, whose arguments may differ from the event's
	ScrollUtil.AddInitializedFrameCallback(scroll, function(_, row, elementData)
		ns.SafeCall(paint, row, elementData)
	end, ns, false)
	repaint()
end

ns.OnChanged(repaint)
ns.RegisterEvent("ADDON_LOADED", hook)
ns.RegisterEvent("PLAYER_LOGIN", hook)
ns.RegisterEvent("TRADE_SKILL_SHOW", function()
	hook()
	-- bags or other characters may have changed while the window was closed
	ns.Changed()
end)
