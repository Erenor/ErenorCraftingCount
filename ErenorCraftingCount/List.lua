local ADDON, ns = ...

-- Shows "[A/B/C]" (or "[A/B]" without Syndicator) after the recipe name on the
-- recipe rows of ProfessionsFrame.CraftingPage.RecipeList (names from /fstack),
-- in place of the client's own " [A]" (row.Count, seen in game).
-- The rows are the client's: we add a font string of our own to each, kept in
-- a local table, and only fade the client's count to alpha 0 (it may be shown
-- again by the client at any refresh; alpha stays). The row callback is the
-- one AnoUI uses on this client (NativeProfessions.lua).

local type, tostring, math, setmetatable = type, tostring, math, setmetatable
local HUGE = math.huge

-- UTF-8 for the infinity sign (works in game)
local INFINITY = "\226\136\158"
local GREY = "|cff999999"
local A_COLOR = "|cffffffff"
local B_COLOR = "|cff73bfff"
local C_COLOR = "|cffcc99ff"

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
	-- nothing to show when none can be made in any way
	local best = c and math.max(b, c) or b
	if best <= 0 then
		return nil
	end
	local line = GREY .. "[" .. A_COLOR .. format(a) .. GREY .. "/" .. B_COLOR .. format(b)
	if c then
		line = line .. GREY .. "/" .. C_COLOR .. format(c)
	end
	return line .. GREY .. "]|r"
end

-- the client's own " [A]": faded while ours is shown, back when it is not
local function setClientCount(row, alpha)
	if row.Count and row.Count.SetAlpha then
		row.Count:SetAlpha(alpha)
	end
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
	-- colours come from the codes in the text
	text:SetTextColor(1, 1, 1)
	texts[row] = text
	return text
end

-- right after the recipe name, where the client's count would be
local function place(text, row)
	local label = row.Label
	text:ClearAllPoints()
	text:SetPoint("LEFT", label, "LEFT", label:GetStringWidth() + 4, 0)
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
		setClientCount(row, 1)
		return
	end
	local text = textFor(row)
	text:SetText(line)
	place(text, row)
	text:Show()
	setClientCount(row, 0)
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
