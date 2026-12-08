local ADDON, ns = ...

-- Every item a merchant sells for gold, with unlimited stock, is remembered
-- account-wide. No "crafting reagent" filter: that flag is not verified on
-- this client, water or milk may not carry it, and a list of IDs costs little.

local type, tonumber, pairs, wipe = type, tonumber, pairs, wipe

ns.Vendors = {}

local function isSecret(value)
	return issecretvalue ~= nil and issecretvalue(value)
end

-- the modern table when the client has it, else the old call's returns
-- (the same fallback as AnoUI's QoLRestocker)
local function merchantInfo(index)
	if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
		local info = C_MerchantFrame.GetItemInfo(index)
		if type(info) == "table" then
			return info.numAvailable, info.hasExtendedCost, info.currencyID
		end
		return nil
	end
	if GetMerchantItemInfo then
		local _, _, _, _, stock, _, _, extended = GetMerchantItemInfo(index)
		return stock, extended, nil
	end
end

local function merchantItemID(index)
	local id = GetMerchantItemID and GetMerchantItemID(index)
	if type(id) == "number" and not isSecret(id) then
		return id
	end
	local link = GetMerchantItemLink and GetMerchantItemLink(index)
	if type(link) == "string" and not isSecret(link) then
		return tonumber(link:match("item:(%d+)"))
	end
end

function ns.Vendors.IsVendorItem(itemID)
	return ns.db ~= nil and ns.db.vendors[itemID] == true
end

-- the item IDs learned so far, in no particular order
function ns.Vendors.List()
	local ids = {}
	if ns.db then
		for id in pairs(ns.db.vendors) do
			ids[#ids + 1] = id
		end
	end
	return ids
end

-- a forgotten item is learned again at the next merchant that sells it
function ns.Vendors.Forget(itemID)
	if ns.db and ns.db.vendors[itemID] then
		ns.db.vendors[itemID] = nil
		ns.Changed()
	end
end

function ns.Vendors.ForgetAll()
	if ns.db then
		wipe(ns.db.vendors)
		ns.Changed()
	end
end

local function record()
	if not ns.db or not GetMerchantNumItems then
		return
	end
	local count = GetMerchantNumItems()
	if type(count) ~= "number" or isSecret(count) then
		return
	end
	local learned = false
	for i = 1, count do
		local id = merchantItemID(i)
		local stock, extended, currencyID = merchantInfo(i)
		-- -1 is unlimited stock; a token or honor price is not "just buy it"
		local buyable = type(stock) == "number" and not isSecret(stock) and stock < 0
			and not extended and not currencyID
		if id and buyable and not ns.db.vendors[id] then
			ns.db.vendors[id] = true
			learned = true
		end
	end
	if learned then
		ns.Changed()
	end
end

-- merchant items can arrive after the window opens: MERCHANT_UPDATE catches them
ns.RegisterEvent("MERCHANT_SHOW", record)
ns.RegisterEvent("MERCHANT_UPDATE", record)
