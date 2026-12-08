local ADDON, ns = ...

-- Shows "[A/B/C]" (or "[A/B]" without Syndicator or with C turned off) after
-- the recipe name on the recipe rows of ProfessionsFrame.CraftingPage.RecipeList
-- (names from /fstack), in place of the client's own " [A]" (row.Count, seen
-- in game).
-- The rows are the client's: we add a frame of our own to each, kept in a
-- local table, and only fade the client's count to alpha 0 (it may be shown
-- again by the client at any refresh; alpha stays). The row callback is the
-- one AnoUI uses on this client (NativeProfessions.lua).
-- When a long name leaves no room, the numbers go to the row's right end, on
-- a dark patch over the end of the name: past the row they would be cut off
-- by the list (seen in game). The name itself is not touched.

local CreateFrame = CreateFrame
local type, tostring, math, setmetatable = type, tostring, math, setmetatable
local HUGE = math.huge

local GREY = "|cff999999"
-- room kept free at the row's right end, and the width of the patch's fade
local MARGIN = 2
local FADE = 16
local PATCH = { 0, 0, 0, 0.85 }

-- [row] = our frame; weak keys so the client's row pool owns the rows
local holders = setmetatable({}, { __mode = "k" })
local scrollBox

local function format(n)
	if n == HUGE then
		return ns.INFINITY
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
	if not ns.db.showC then
		c = nil
	end
	-- nothing to show when none can be made in any way
	local best = c and math.max(b, c) or b
	if best <= 0 then
		return nil
	end
	local colors = ns.db.colors
	local line = GREY .. "[" .. ns.ColorCode(colors.a) .. format(a)
		.. GREY .. "/" .. ns.ColorCode(colors.b) .. format(b)
	if c then
		line = line .. GREY .. "/" .. ns.ColorCode(colors.c) .. format(c)
	end
	return line .. GREY .. "]|r"
end

-- the client's own " [A]": faded while ours is shown, back when it is not
local function setClientCount(row, alpha)
	if row.Count and row.Count.SetAlpha then
		row.Count:SetAlpha(alpha)
	end
end

-- a frame above the row's own regions (the name included), taking no mouse
-- so clicks and hovering still reach the row
local function holderFor(row)
	local holder = holders[row]
	if holder then
		return holder
	end
	holder = CreateFrame("Frame", nil, row)
	holder:SetAllPoints(row)
	holder:SetFrameLevel(row:GetFrameLevel() + 3)

	local text = holder:CreateFontString(nil, "OVERLAY")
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
	holder.text = text

	-- the patch under the numbers, and its fade towards the name
	local patch = holder:CreateTexture(nil, "BACKGROUND")
	patch:SetPoint("TOPRIGHT")
	patch:SetPoint("BOTTOMRIGHT")
	patch:SetColorTexture(PATCH[1], PATCH[2], PATCH[3], PATCH[4])
	holder.patch = patch
	local fade = holder:CreateTexture(nil, "BACKGROUND")
	fade:SetPoint("TOPRIGHT", patch, "TOPLEFT")
	fade:SetPoint("BOTTOMRIGHT", patch, "BOTTOMLEFT")
	fade:SetWidth(FADE)
	fade:SetColorTexture(1, 1, 1, 1)
	if fade.SetGradient and CreateColor then
		-- the same call as AnoUI's Theme.lua
		fade:SetGradient("HORIZONTAL", CreateColor(PATCH[1], PATCH[2], PATCH[3], 0),
			CreateColor(PATCH[1], PATCH[2], PATCH[3], PATCH[4]))
	else
		fade:SetColorTexture(PATCH[1], PATCH[2], PATCH[3], PATCH[4] / 2)
	end
	holder.fade = fade

	holders[row] = holder
	return holder
end

local function setPatch(holder, shown)
	holder.patch:SetShown(shown)
	holder.fade:SetShown(shown)
end

-- right after the recipe name, where the client's count would be; at the
-- row's right end, on the patch, when that would run past the row
local function place(holder, row)
	local text, label = holder.text, row.Label
	local width = text:GetStringWidth()
	local after = label:GetStringWidth() + 4
	-- where the name starts in the row; unknown before the row is laid out
	local offset = 0
	local rowLeft, labelLeft = row:GetLeft(), label:GetLeft()
	if rowLeft and labelLeft then
		offset = labelLeft - rowLeft
	end
	text:ClearAllPoints()
	if offset + after + width <= row:GetWidth() - MARGIN then
		text:SetPoint("LEFT", label, "LEFT", after, 0)
		setPatch(holder, false)
		return
	end
	text:SetPoint("RIGHT", holder, "RIGHT", -MARGIN, 0)
	holder.patch:SetWidth(width + MARGIN + 3)
	setPatch(holder, true)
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
		if holders[row] then
			holders[row]:Hide()
		end
		setClientCount(row, 1)
		return
	end
	local holder = holderFor(row)
	holder.text:SetText(line)
	place(holder, row)
	holder:Show()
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
