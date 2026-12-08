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

-- counts change with bags, vendors and settings: both cleared on every change
local countCache = {}
-- [itemID] = { bags = n, mineBags = n, mine = n, others = n, guild = n }
-- (only bags without Syndicator)
local itemCache = {}

-- a reagent every craft needs, not an optional or finishing one
function ns.Counts.IsBasicSlot(slot)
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
		if type(slot) == "table" and ns.Counts.IsBasicSlot(slot) and type(slot.reagents) == "table" then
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

function ns.Counts.HasSyndicator()
	return Syndicator ~= nil and Syndicator.API ~= nil
		and Syndicator.API.GetInventoryInfoByItemID ~= nil
		and Syndicator.API.IsReady ~= nil and Syndicator.API.IsReady() == true
end

-- this character as Syndicator names it, to tell its entry from the others'
local function currentCharacter()
	local api = Syndicator.API
	local key = api.GetCurrentCharacter and api.GetCurrentCharacter()
	local data = key and api.GetCharacter and api.GetCharacter(key)
	local details = type(data) == "table" and data.details
	if type(details) == "table" then
		return details.character, details.realmNormalized
	end
end

-- Syndicator's numbers for an item, on the connected realms and this faction
-- (reference/Syndicator/Tracking/ItemSummaries.lua, GetTooltipInfo); auctions
-- and equipped items cannot go into a craft. Should this character not be
-- found in its list, its bank and mail end up in "others".
local function syndicatorCounts(itemID, entry)
	entry.mineBags, entry.mine, entry.others, entry.guild = 0, 0, 0, 0
	local info = Syndicator.API.GetInventoryInfoByItemID(itemID, true, true)
	if type(info) ~= "table" then
		return
	end
	local name, realm = currentCharacter()
	for _, char in ipairs(info.characters or {}) do
		local bags, stored = char.bags or 0, (char.bank or 0) + (char.mail or 0)
		if name and char.character == name and char.realmNormalized == realm then
			entry.mineBags = entry.mineBags + bags
			entry.mine = entry.mine + stored
		else
			entry.others = entry.others + bags + stored
		end
	end
	for _, guild in ipairs(info.guilds or {}) do
		entry.guild = entry.guild + (guild.bank or 0)
	end
end

-- the counts of one item, read once per change; see itemCache for the fields
function ns.Counts.Item(itemID)
	local entry = itemCache[itemID]
	if entry then
		return entry
	end
	entry = { bags = bagCount(itemID) }
	if ns.Counts.HasSyndicator() then
		syndicatorCounts(itemID, entry)
	end
	itemCache[itemID] = entry
	return entry
end

-- what guild banks hold, when the setting counts them (0 when it does not)
function ns.Counts.Guild(entry)
	if not entry.guild or not (ns.db and ns.db.guildBanks) then
		return 0
	end
	return entry.guild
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
			local entry = ns.Counts.Item(id)
			have = have + entry.bags
			if useSyndicator and entry.others then
				owned = owned + entry.mineBags + entry.mine + entry.others + ns.Counts.Guild(entry)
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
	wipe(itemCache)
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
