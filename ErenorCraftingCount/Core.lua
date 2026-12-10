local ADDON, ns = ...

local CreateFrame = CreateFrame
local pcall, select, tostring, tonumber, type, pairs = pcall, select, tostring, tonumber, type, pairs

ns.name = ADDON

-- UTF-8 for the infinity sign (works in game)
ns.INFINITY = "\226\136\158"

local DEFAULTS = {
	version = 1,
	-- [itemID] = true for every item a vendor sells for gold with unlimited stock
	vendors = {},
	-- settings (Settings.lua)
	showC = true,
	guildBanks = false,
	reagentInfo = true,
	versionNotice = true,
	-- /ecc versionlog: the version messages in our own chat (Version.lua)
	versionLog = false,
	-- LibDBIcon's own table: hide, and minimapPos once the button is dragged
	minimap = {
		hide = false,
	},
	-- { r, g, b } of the three numbers on the recipe rows
	colors = {
		a = { 1, 1, 1 },
		b = { 0.45, 0.75, 1 },
		c = { 0.8, 0.6, 1 },
	},
}

-- "|cffrrggbb" for a { r, g, b } colour
function ns.ColorCode(color)
	local function byte(v)
		v = tonumber(v) or 1
		return math.floor(math.max(0, math.min(1, v)) * 255 + 0.5)
	end
	return string.format("|cff%02x%02x%02x", byte(color[1]), byte(color[2]), byte(color[3]))
end

-- ---------------------------------------------------------------------------
-- Output
-- ---------------------------------------------------------------------------

function ns.Print(...)
	local parts = {}
	for i = 1, select("#", ...) do
		parts[#parts + 1] = tostring((select(i, ...)))
	end
	print("|cff74c0fcErenorCraftingCount|r: " .. table.concat(parts, " "))
end

-- an error in one handler must not stop the others: report it the way the
-- client reports any Lua error, and carry on
local function report(err)
	local handler = geterrorhandler and geterrorhandler()
	if handler then
		handler(err)
	else
		ns.Print("error: " .. tostring(err))
	end
end

function ns.SafeCall(fn, ...)
	local ok, err = pcall(fn, ...)
	if not ok then
		report(err)
	end
	return ok
end

-- ---------------------------------------------------------------------------
-- Saved variables
-- ---------------------------------------------------------------------------

local function fillDefaults(target, defaults)
	for k, v in pairs(defaults) do
		if type(v) == "table" then
			if type(target[k]) ~= "table" then
				target[k] = {}
			end
			fillDefaults(target[k], v)
		elseif target[k] == nil then
			target[k] = v
		end
	end
	return target
end

-- ---------------------------------------------------------------------------
-- Events
-- ---------------------------------------------------------------------------

local eventFrame = CreateFrame("Frame")
local handlers = {}

-- RegisterEvent is wrapped in pcall because this client refuses some events
-- with ADDON_ACTION_FORBIDDEN raised inside the call itself (BeebMod's Boot.lua)
function ns.RegisterEvent(event, fn)
	local list = handlers[event]
	if not list then
		list = {}
		handlers[event] = list
		local ok = pcall(eventFrame.RegisterEvent, eventFrame, event)
		if not ok then
			ns.Print("could not register " .. event)
		end
	end
	list[#list + 1] = fn
end

eventFrame:SetScript("OnEvent", function(_, event, ...)
	local list = handlers[event]
	if not list then
		return
	end
	for i = 1, #list do
		ns.SafeCall(list[i], event, ...)
	end
end)

-- ---------------------------------------------------------------------------
-- Changes that make the counts stale
-- ---------------------------------------------------------------------------

-- listeners run when bags, vendors or Syndicator's data change
local changeListeners = {}

function ns.OnChanged(fn)
	changeListeners[#changeListeners + 1] = fn
end

local changePending = false

local function runChanged()
	changePending = false
	for i = 1, #changeListeners do
		ns.SafeCall(changeListeners[i])
	end
end

-- bag and Syndicator events come in bursts: one recount for the whole burst
function ns.Changed()
	if changePending then
		return
	end
	changePending = true
	C_Timer.After(0.2, runChanged)
end

ns.RegisterEvent("ADDON_LOADED", function(_, name)
	if name ~= ADDON then
		return
	end
	if type(ErenorCraftingCountDB) ~= "table" then
		ErenorCraftingCountDB = {}
	end
	ns.db = fillDefaults(ErenorCraftingCountDB, DEFAULTS)
end)
