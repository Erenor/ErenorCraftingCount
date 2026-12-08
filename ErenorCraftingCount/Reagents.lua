local ADDON, ns = ...

-- In the recipe panel (ProfessionsFrame.CraftingPage.SchematicForm), under
-- each reagent's "6/1 Empty Vial" text, a line of our own:
--   sold by vendors
--   bank/mail: 78 · alts: 46 · guild: 12
-- bank/mail is this character's, alts the other characters', guild the guild
-- banks' (only when that setting is on); all three come from Syndicator.
-- Parts that are 0 are left out; no line when all are. Without Syndicator
-- only "sold by vendors".
-- The text is the client's: every time the client writes it (SetText), our
-- line is added after it. The client gives the text 108 px (seen in game),
-- so the reagent name wraps easily: while our line is on, the text is made
-- WIDTH wide, and given back its own width when the setting is turned off.
-- form.reagentSlots, slot.Name and Init come from Vanguard's Windows.lua;
-- GetReagentSlotSchematic and reagentSlotSchematic
-- were both seen on the slots in game.

local type, ipairs, pairs, pcall, setmetatable, tostring, table = type, ipairs, pairs, pcall, setmetatable, tostring, table
local hooksecurefunc = hooksecurefunc

local GREY = "|cff999999"
local MINE = "|cff8fdf8f"
local GUILD = "|cffffd070"
-- UTF-8 middle dot
local SEPARATOR = GREY .. " \194\183 "
-- the slot ends at x 550 and the panel at 722 (seen in game): 240 still ends inside
local WIDTH = 240

-- [font string] = the client's own text, without our part
local rawText = setmetatable({}, { __mode = "k" })
-- [font string] = its slot
local slotOf = setmetatable({}, { __mode = "k" })
-- [font string] = true once its SetText is hooked
local hooked = setmetatable({}, { __mode = "k" })
-- [font string] = the width the client gave it
local clientWidth = setmetatable({}, { __mode = "k" })
-- set while we write a text ourselves, so our own SetText is not taken for the client's
local writing = false
local form

local function schematicOf(slot)
	if slot.GetReagentSlotSchematic then
		local ok, schematic = pcall(slot.GetReagentSlotSchematic, slot)
		if ok and type(schematic) == "table" then
			return schematic
		end
	end
	if type(slot.reagentSlotSchematic) == "table" then
		return slot.reagentSlotSchematic
	end
end

local function suffixFor(slot)
	if not ns.db or not ns.db.reagentInfo then
		return nil
	end
	local schematic = schematicOf(slot)
	if not schematic or type(schematic.reagents) ~= "table" or not ns.Counts.IsBasicSlot(schematic) then
		return nil
	end
	local mine, others, guild, any = 0, 0, 0, false
	for _, reagent in ipairs(schematic.reagents) do
		local id = type(reagent) == "table" and reagent.itemID
		if type(id) == "number" then
			any = true
			if ns.Vendors.IsVendorItem(id) then
				return "\n" .. ns.ColorCode(ns.db.colors.b) .. "sold by vendors|r"
			end
			local entry = ns.Counts.Item(id)
			if entry.others then
				mine = mine + entry.mine
				others = others + entry.others
				guild = guild + ns.Counts.Guild(entry)
			end
		end
	end
	if not any then
		return nil
	end
	local parts = {}
	if mine > 0 then
		parts[#parts + 1] = GREY .. "bank/mail: " .. MINE .. tostring(mine)
	end
	if others > 0 then
		parts[#parts + 1] = GREY .. "alts: " .. ns.ColorCode(ns.db.colors.c) .. tostring(others)
	end
	if guild > 0 then
		parts[#parts + 1] = GREY .. "guild: " .. GUILD .. tostring(guild)
	end
	if #parts == 0 then
		return nil
	end
	return "\n" .. table.concat(parts, SEPARATOR) .. "|r"
end

local function decorate(fontString)
	local raw, slot = rawText[fontString], slotOf[fontString]
	if raw == nil or not slot then
		return
	end
	local suffix = suffixFor(slot)
	-- wider only while our line can be shown, so the name keeps to one line
	local width = ns.db and ns.db.reagentInfo and WIDTH or clientWidth[fontString]
	if width and fontString.SetWidth then
		fontString:SetWidth(width)
	end
	writing = true
	ns.SafeCall(fontString.SetText, fontString, suffix and (raw .. suffix) or raw)
	writing = false
end

-- the client wrote the text: note it, then add our part
local function clientWrote(fontString)
	if writing then
		return
	end
	rawText[fontString] = fontString:GetText()
	ns.SafeCall(decorate, fontString)
end

local function watch(slot)
	local name = type(slot) == "table" and slot.Name
	if not name or not name.SetText then
		return
	end
	slotOf[name] = slot
	if not hooked[name] then
		hooked[name] = true
		-- first sight: the client wrote it before we were watching
		rawText[name] = name:GetText()
		clientWidth[name] = name:GetWidth()
		hooksecurefunc(name, "SetText", clientWrote)
		if name.SetFormattedText then
			hooksecurefunc(name, "SetFormattedText", clientWrote)
		end
	end
end

local function eachSlot(fn)
	if not form or type(form.reagentSlots) ~= "table" then
		return
	end
	for _, slots in pairs(form.reagentSlots) do
		for _, slot in ipairs(type(slots) == "table" and slots or {}) do
			fn(slot)
		end
	end
end

local function refresh()
	if not form or not form:IsVisible() then
		return
	end
	eachSlot(function(slot)
		if slot.Name then
			ns.SafeCall(decorate, slot.Name)
		end
	end)
end

local function afterInit()
	eachSlot(watch)
	refresh()
end

-- the profession window loads on demand: try on every addon load until it is there
local function hook()
	if form then
		return
	end
	local page = ProfessionsFrame and ProfessionsFrame.CraftingPage
	local schematicForm = page and page.SchematicForm
	if type(schematicForm) ~= "table" or type(schematicForm.Init) ~= "function" then
		return
	end
	form = schematicForm
	hooksecurefunc(form, "Init", function()
		ns.SafeCall(afterInit)
	end)
	afterInit()
end

ns.OnChanged(refresh)
ns.RegisterEvent("ADDON_LOADED", hook)
ns.RegisterEvent("PLAYER_LOGIN", hook)
ns.RegisterEvent("TRADE_SKILL_SHOW", hook)
