local ADDON, ns = ...

-- For a recipe, three counts from its required reagents:
--   a: this character's bags only (to know when there is anything to add)
--   b: this character's bags, vendor items counted as unlimited
--   c: what all characters own through Syndicator, vendor items unlimited
--      (nil without Syndicator)
-- math.huge stands for "no limit": every reagent is sold by a vendor.

local type, ipairs, math, wipe = type, ipairs, math, wipe
local HUGE = math.huge

ns.Counts = {}

-- reagents never change for a recipe: cached for the session.
-- [recipeID] = { { ids = { itemID, ... }, need = n }, ... }, or false
local reagentCache = {}

-- counts change with bags and vendors: cleared on every change
local countCache = {}

local function isBasicSlot(slot)
	if slot.required then
		return true
	end
	-- lineUI_Craft's test: a slot with no type, or the basic type
	if slot.reagentType == nil then
		return true
	end
	return Enum and Enum.CraftingReagentType and slot.reagentType == Enum.CraftingReagentType.Basic
end

local function readReagents(recipeID)
	local cached = reagentCache[recipeID]
	if cached ~= nil then
		return cached or nil
	end
	local schematic = C_TradeSkillUI.GetRecipeSchematic and C_TradeSkillUI.GetRecipeSchematic(recipeID, false)
	if type(schematic) ~= "table" or type(schematic.reagentSlotSchematics) ~= "table" then
		-- not cached: the data may simply not be there yet
		return nil
	end
	local slots = {}
	for _, slot in ipairs(schematic.reagentSlotSchematics) do
		if type(slot) == "table" and isBasicSlot(slot) and type(slot.reagents) == "table" then
			local ids = {}
			for _, reagent in ipairs(slot.reagents) do
				if type(reagent) == "table" and type(reagent.itemID) == "number" then
					ids[#ids + 1] = reagent.itemID
				end
			end
			if #ids > 0 then
				slots[#slots + 1] = { ids = ids, need = math.max(1, slot.quantityRequired or 1) }
			end
		end
	end
	reagentCache[recipeID] = slots
	return slots
end

local function bagCount(itemID)
	if C_Item and C_Item.GetItemCount then
		return C_Item.GetItemCount(itemID) or 0
	end
	return GetItemCount and GetItemCount(itemID) or 0
end

-- bags + bank + mail of every character on this realm and faction, plus
-- guild banks; auctions and equipped items cannot go into a craft
local function syndicatorCount(itemID)
	local info = Syndicator.API.GetInventoryInfoByItemID(itemID, true, true)
	if type(info) ~= "table" then
		return 0
	end
	local total = 0
	for _, char in ipairs(info.characters or {}) do
		total = total + (char.bags or 0) + (char.bank or 0) + (char.mail or 0)
	end
	for _, guild in ipairs(info.guilds or {}) do
		total = total + (guild.bank or 0)
	end
	return total
end

function ns.Counts.HasSyndicator()
	return Syndicator ~= nil and Syndicator.API ~= nil
		and Syndicator.API.GetInventoryInfoByItemID ~= nil
		and Syndicator.API.IsReady ~= nil and Syndicator.API.IsReady() == true
end

-- returns a, b, c (c nil without Syndicator), or nothing when the
-- recipe's reagents cannot be read
function ns.Counts.Get(recipeID)
	local cached = countCache[recipeID]
	if cached then
		return cached.a, cached.b, cached.c
	end
	local slots = readReagents(recipeID)
	if not slots then
		return
	end
	local useSyndicator = ns.Counts.HasSyndicator()
	local a, b = HUGE, HUGE
	local c = useSyndicator and HUGE or nil
	for _, slot in ipairs(slots) do
		local have, owned, vendor = 0, 0, false
		for _, id in ipairs(slot.ids) do
			have = have + bagCount(id)
			if useSyndicator then
				owned = owned + syndicatorCount(id)
			end
			if ns.Vendors.IsVendorItem(id) then
				vendor = true
			end
		end
		local fromBags = math.floor(have / slot.need)
		a = math.min(a, fromBags)
		if not vendor then
			b = math.min(b, fromBags)
			if c then
				c = math.min(c, math.floor(owned / slot.need))
			end
		end
	end
	countCache[recipeID] = { a = a, b = b, c = c }
	return a, b, c
end

ns.OnChanged(function()
	wipe(countCache)
end)

ns.RegisterEvent("BAG_UPDATE_DELAYED", ns.Changed)

-- Syndicator's own events (reference/Syndicator/Core/Initialize.lua): its data
-- for bags, mail and guild banks is refreshed after the client's events
ns.RegisterEvent("PLAYER_LOGIN", function()
	if not (Syndicator and Syndicator.CallbackRegistry and Syndicator.CallbackRegistry.RegisterCallback) then
		return
	end
	for _, event in ipairs({ "Ready", "BagCacheUpdate", "MailCacheUpdate", "GuildCacheUpdate" }) do
		Syndicator.CallbackRegistry:RegisterCallback(event, ns.Changed, ns)
	end
end)
