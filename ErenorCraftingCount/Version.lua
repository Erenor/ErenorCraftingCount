local ADDON, ns = ...

-- Tells the player when someone in the guild or group has a newer version.
-- Addon messages are hidden: the client hands them to addons (CHAT_MSG_ADDON)
-- and never shows them in a chat window. GUILD and PARTY were tested in game
-- (result 0, and our own messages come back to us); RAID / INSTANCE_CHAT work
-- for Questie and AnoUI's DungeonMapShare (reference\).
-- With /ecc versionlog every step is printed in our own chat.

local C_Timer, GetTime = C_Timer, GetTime
local pcall, tonumber, tostring, type = pcall, tonumber, tostring, type

local PREFIX = "ErenorCC"
-- at login IsInGuild() may not be ready yet (not checked on Forever)
local LOGIN_DELAY = 10
-- right after joining, the group channel may not be ready yet (not checked)
local GROUP_DELAY = 2
-- a reply waits a random time, so that only the first one goes out
local REPLY_MIN, REPLY_MAX = 1, 5
local REPLY_COOLDOWN = 60
local CHANNELS = { GUILD = true, PARTY = true, RAID = true, INSTANCE_CHAT = true }

local Version = {}
ns.Version = Version

local own, ownText
local registered = false
local inGroup = false
-- the send LOGIN_DELAY after login is still to come: it covers the group too
local loginSendPending = false
local noticeShown = false
local noticePending = false
-- [channel] = token of the reply waiting to go out
local pending = {}
-- [channel] = GetTime() of the last reply sent
local lastReply = {}

local function log(...)
	if ns.db and ns.db.versionLog then
		ns.Print("[version]", ...)
	end
end

local function isSecret(value)
	return issecretvalue and issecretvalue(value) or false
end

-- "1.2.3" -> { 1, 2, 3 }; nil for anything else
local function parse(text)
	if type(text) ~= "string" then
		return nil
	end
	local a, b, c = text:match("^(%d+)%.(%d+)%.(%d+)$")
	if not a then
		return nil
	end
	return { tonumber(a), tonumber(b), tonumber(c) }
end

-- -1 when x is older than y, 0 when the same, 1 when newer
local function compare(x, y)
	for i = 1, 3 do
		if x[i] ~= y[i] then
			return x[i] < y[i] and -1 or 1
		end
	end
	return 0
end

local function groupChannel()
	if IsInGroup and LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then
		return "INSTANCE_CHAT"
	end
	if IsInRaid and IsInRaid() then
		return "RAID"
	end
	if IsInGroup and IsInGroup() then
		return "PARTY"
	end
end

-- on Forever a player's second name is a surname, not a realm (AnoUI's
-- Profiles.lua): addon message senders are the full name, "Mira Nordassil"
local function isSelf(sender)
	local me, surname = UnitFullName("player")
	if not me or isSecret(me) then
		return false
	end
	if surname == nil or isSecret(surname) or surname == "" then
		return sender == me
	end
	local full = NameUtil and NameUtil.GetFullNameWithoutRealm and NameUtil.GetFullNameWithoutRealm(me, surname)
		or me .. " " .. surname
	return sender == full
end

-- a message's text goes into our chat line: "|" would start an escape code
local function plain(text)
	return (text:sub(1, 40):gsub("|", "||"))
end

local function send(channel)
	if not registered then
		return
	end
	local text = "V:" .. ownText
	local ok, result = pcall(C_ChatInfo.SendAddonMessage, PREFIX, text, channel)
	if ok then
		log("sent " .. text .. " to " .. channel .. " (result " .. tostring(result) .. ")")
	else
		log("could not send to " .. channel .. ": " .. tostring(result))
	end
end

local function sendAll()
	if IsInGuild and IsInGuild() then
		send("GUILD")
	end
	local channel = groupChannel()
	if channel then
		send(channel)
	end
end

-- ---------------------------------------------------------------------------
-- The notice
-- ---------------------------------------------------------------------------

local function showNotice()
	if noticeShown or not ns.db or not ns.db.versionNotice then
		return
	end
	local newest = parse(ns.db.newestVersion)
	if not newest or compare(newest, own) <= 0 then
		return
	end
	if InCombatLockdown() then
		noticePending = true
		return
	end
	noticeShown = true
	ns.Print("version " .. ns.db.newestVersion .. " is available (you have " .. ownText
		.. "). This notice can be turned off in /ecc.")
end

ns.RegisterEvent("PLAYER_REGEN_ENABLED", function()
	if noticePending then
		noticePending = false
		showNotice()
	end
end)

-- ---------------------------------------------------------------------------
-- Replies to an older version
-- ---------------------------------------------------------------------------

local function scheduleReply(channel)
	if pending[channel] then
		return
	end
	local last = lastReply[channel]
	if last and GetTime() - last < REPLY_COOLDOWN then
		log("no reply on " .. channel .. ": one was sent less than " .. REPLY_COOLDOWN .. " s ago")
		return
	end
	local delay = REPLY_MIN + math.random() * (REPLY_MAX - REPLY_MIN)
	local token = {}
	pending[channel] = token
	log(string.format("reply on %s in %.1f s", channel, delay))
	C_Timer.After(delay, function()
		if pending[channel] ~= token then
			return
		end
		pending[channel] = nil
		if channel ~= "GUILD" and groupChannel() ~= channel then
			log("no reply on " .. channel .. ": no longer in that group")
			return
		end
		lastReply[channel] = GetTime()
		send(channel)
	end)
end

-- ---------------------------------------------------------------------------
-- Events
-- ---------------------------------------------------------------------------

ns.RegisterEvent("CHAT_MSG_ADDON", function(_, prefix, message, channel, sender)
	-- a secret value cannot be compared: check before looking at it
	if isSecret(prefix) or prefix ~= PREFIX or not registered then
		return
	end
	if isSecret(message) or isSecret(channel) or isSecret(sender) then
		return
	end
	if type(message) ~= "string" or type(channel) ~= "string" or type(sender) ~= "string" then
		return
	end
	if isSelf(sender) then
		return
	end
	if not CHANNELS[channel] then
		log("ignored a message from " .. plain(sender) .. " on " .. plain(channel))
		return
	end
	local text = #message <= 32 and message:match("^V:(.+)$")
	local version = text and parse(text)
	if not version then
		log('ignored "' .. plain(message) .. '" from ' .. plain(sender) .. " on " .. channel .. ": not a version")
		return
	end

	local diff = compare(version, own)
	local line = "received V:" .. text .. " from " .. plain(sender) .. " on " .. channel
	if diff < 0 then
		log(line .. ": older than ours")
		scheduleReply(channel)
		return
	end

	line = line .. (diff == 0 and ": same as ours" or ": newer than ours")
	if pending[channel] then
		pending[channel] = nil
		line = line .. ", reply on " .. channel .. " cancelled"
	end
	if diff > 0 then
		local saved = parse(ns.db.newestVersion)
		if not saved or compare(version, saved) > 0 then
			ns.db.newestVersion = text
			line = line .. ", saved"
		end
	end
	log(line)
	showNotice()
end)

ns.RegisterEvent("GROUP_ROSTER_UPDATE", function()
	if not registered then
		return
	end
	local now = groupChannel() ~= nil
	-- only when joining: whoever joins later sends their own version.
	-- Seen in game: after a login or /reload in a group, the group shows up
	-- only after PLAYER_LOGIN, and looked like joining (two PARTY sends)
	if now and not inGroup and not loginSendPending then
		C_Timer.After(GROUP_DELAY, function()
			local channel = groupChannel()
			if channel then
				send(channel)
			end
		end)
	end
	inGroup = now
end)

ns.RegisterEvent("PLAYER_LOGIN", function()
	ownText = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON, "Version")
	own = parse(ownText)
	if not own then
		log("could not read our own version: " .. tostring(ownText))
		return
	end

	-- a version saved in an earlier session that is not newer any more (updated)
	if ns.db.newestVersion ~= nil then
		local saved = parse(ns.db.newestVersion)
		if not saved or compare(saved, own) <= 0 then
			ns.db.newestVersion = nil
		end
	end

	loginSendPending = true
	C_Timer.After(LOGIN_DELAY, function()
		loginSendPending = false
		-- a newer version heard in an earlier session
		showNotice()
		sendAll()
	end)

	if not (C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix and C_ChatInfo.SendAddonMessage) then
		log("addon messages are not available")
		return
	end
	local ok, result = pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX)
	local codes = Enum and Enum.RegisterAddonMessagePrefixResult
	local success = ok and (result == true or not codes or result == codes.Success or result == codes.DuplicatePrefix)
	if not success then
		log("prefix " .. PREFIX .. " not registered (" .. tostring(result) .. ")")
		return
	end
	registered = true
	inGroup = groupChannel() ~= nil
	log("prefix " .. PREFIX .. " registered (result " .. tostring(result) .. "), our version " .. ownText)
end)

function Version.ToggleLog()
	if not ns.db then
		return
	end
	ns.db.versionLog = not ns.db.versionLog
	ns.Print("version log " .. (ns.db.versionLog and "on" or "off"))
end
