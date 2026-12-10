local ADDON, ns = ...

-- The settings window: /ecc, or the button under the game's Options > AddOns.
-- Built from ..\settings-template.lua (ErenorUI's look); the colour swatch is
-- ErenorUI's (UI/Widgets.lua, from BeebMod), the scrolling list is new here.
-- Every control writes into ns.db straight away and calls ns.Changed(), which
-- recounts and repaints the profession window.

local CreateFrame, UIParent = CreateFrame, UIParent
local ipairs, pairs, type, math, pcall, tostring = ipairs, pairs, type, math, pcall, tostring
local table, string = table, string

-- ---------------------------------------------------------------------------
-- Look (ErenorUI's values)
-- ---------------------------------------------------------------------------

local WIDTH, HEIGHT = 420, 490
local TITLE_H = 24
local PAD = 10
local ROW_H = 22
local LIST_ROW_H = 20

local WINDOW_BG = { 0.05, 0.05, 0.05, 0.95 }
local WINDOW_EDGE = { 0.25, 0.25, 0.25, 1 }
local TITLE_BG = { 0.15, 0.15, 0.15, 1 }
local TEXT = { 0.90, 0.90, 0.90 }
local DISABLED = { 0.45, 0.45, 0.45 }
local FACE = { 0.18, 0.18, 0.18, 1 }
local FACE_HOT = { 0.28, 0.28, 0.28, 1 }
local EDGE = { 0.40, 0.40, 0.40, 1 }
local BOX_BG = { 0.08, 0.08, 0.08, 1 }

local FONT_TITLE = "GameFontNormal"
local FONT_TEXT = "GameFontHighlightSmall"

local CHECK = "Interface\\Buttons\\UI-CheckBox-Check"
local QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"

-- globals: this frame name (UISpecialFrames needs one for Escape to close
-- the window), the popup's key and the slash command at the bottom
local FRAME_NAME = ADDON .. "Settings"
local POPUP = "ERENORCRAFTINGCOUNT_FORGET_ALL"

-- ---------------------------------------------------------------------------
-- Controls
-- ---------------------------------------------------------------------------
-- Plain frames rather than Blizzard templates, so nothing depends on a
-- template this client may not have. Each control takes get() and set(value):
-- it shows what get() says, calls set() when changed, and :Refresh() reads
-- get() again.

local W = {}

-- a one-pixel border around a frame
function W.Edge(f, c)
	c = c or EDGE
	for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
		local t = f:CreateTexture(nil, "BORDER")
		t:SetColorTexture(c[1], c[2], c[3], c[4])
		if side == "TOP" or side == "BOTTOM" then
			t:SetPoint(side .. "LEFT")
			t:SetPoint(side .. "RIGHT")
			t:SetHeight(1)
		else
			t:SetPoint("TOP" .. side)
			t:SetPoint("BOTTOM" .. side)
			t:SetWidth(1)
		end
	end
end

function W.Label(parent, text)
	local fs = parent:CreateFontString(nil, "OVERLAY", FONT_TEXT)
	fs:SetJustifyH("LEFT")
	fs:SetText(text or "")
	return fs
end

-- a button with a text, or with an icon when `icon` is a texture path
function W.Button(parent, text, width, height, onClick, icon)
	height = height or ROW_H
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(width, height)
	b.face = b:CreateTexture(nil, "BACKGROUND")
	b.face:SetAllPoints()
	b.face:SetColorTexture(FACE[1], FACE[2], FACE[3], FACE[4])
	W.Edge(b)
	if icon then
		local size = math.min(width, height) - 2
		b.icon = b:CreateTexture(nil, "ARTWORK")
		b.icon:SetPoint("CENTER")
		b.icon:SetSize(size, size)
		b.icon:SetTexture(icon)
	else
		b.text = b:CreateFontString(nil, "OVERLAY", FONT_TEXT)
		b.text:SetPoint("CENTER")
		b.text:SetText(text or "")
	end
	b:SetScript("OnEnter", function(self)
		if self:IsEnabled() then
			self.face:SetColorTexture(FACE_HOT[1], FACE_HOT[2], FACE_HOT[3], FACE_HOT[4])
		end
	end)
	b:SetScript("OnLeave", function(self)
		self.face:SetColorTexture(FACE[1], FACE[2], FACE[3], FACE[4])
	end)
	b:SetScript("OnClick", function(self)
		if onClick then
			onClick(self)
		end
	end)
	-- greyed out while it can do nothing
	b.SetActive = function(self, on)
		self:SetEnabled(on and true or false)
		local c = on and TEXT or DISABLED
		if self.text then
			self.text:SetTextColor(c[1], c[2], c[3])
		end
		if self.icon then
			self.icon:SetDesaturated(not on)
			self.icon:SetAlpha(on and 1 or 0.4)
		end
		if not on then
			self.face:SetColorTexture(FACE[1], FACE[2], FACE[3], FACE[4])
		end
	end
	return b
end

function W.Checkbox(parent, label, get, set)
	local c = CreateFrame("Button", nil, parent)
	c:SetHeight(ROW_H)
	c.box = CreateFrame("Frame", nil, c)
	c.box:SetSize(14, 14)
	c.box:SetPoint("LEFT")
	c.box.face = c.box:CreateTexture(nil, "BACKGROUND")
	c.box.face:SetAllPoints()
	c.box.face:SetColorTexture(BOX_BG[1], BOX_BG[2], BOX_BG[3], BOX_BG[4])
	W.Edge(c.box)
	c.check = c.box:CreateTexture(nil, "ARTWORK")
	c.check:SetPoint("CENTER")
	c.check:SetSize(18, 18)
	c.check:SetTexture(CHECK)
	c.label = W.Label(c, label)
	c.label:SetPoint("LEFT", c.box, "RIGHT", 6, 0)
	-- the whole row (box and label) is clickable
	c:SetWidth(20 + (c.label:GetStringWidth() or 0) + 6)
	c.Refresh = function(self)
		self.check:SetShown(get() and true or false)
	end
	c:SetScript("OnClick", function(self)
		set(not get())
		self:Refresh()
	end)
	-- greyed out, and not clickable, while it means nothing
	c.SetActive = function(self, on)
		self:SetEnabled(on and true or false)
		local t = on and TEXT or DISABLED
		self.label:SetTextColor(t[1], t[2], t[3])
		self.check:SetAlpha(on and 1 or 0.4)
	end
	c:Refresh()
	return c
end

-- The client owns the colour picker, and its API was rewritten between
-- builds - a table of callbacks on one, loose fields on another - so both
-- shapes are tried and neither is allowed to throw. While the mouse is held
-- on the picker's wheel the colour is only noted, and passed on when it is
-- let go: the picker reports every step of a drag. From ErenorUI's
-- UI/Widgets.lua, itself from reference/BeebMod/UI/Settings.lua.
-- preview(r, g, b, a) gets every colour picked; cancel() is called if the
-- picker's own Cancel is pressed. `opacity`: whether the picker offers it.
local watch
local function pickColor(was, opacity, preview, cancel)
	if not ColorPickerFrame then
		return false
	end
	watch = watch or CreateFrame("Frame")
	local function held()
		return type(IsMouseButtonDown) == "function" and IsMouseButtonDown("LeftButton") and true or false
	end
	local function queue(r, g, b, a)
		watch.pending = { r, g, b, a }
		watch:SetScript("OnUpdate", function(self)
			if held() then
				return
			end
			self:SetScript("OnUpdate", nil)
			local p = self.pending
			self.pending = nil
			if p then
				preview(p[1], p[2], p[3], p[4] or was[4] or 1)
			end
		end)
	end
	-- the old picker has no GetColorAlpha: its slider reads the other way up
	local function alpha()
		if not opacity then
			return nil
		end
		if ColorPickerFrame.GetColorAlpha then
			return ColorPickerFrame:GetColorAlpha()
		end
		local slider = _G.OpacitySliderFrame
		if slider and slider.GetValue then
			return 1 - slider:GetValue()
		end
		return nil
	end
	local function changed()
		local r, g, b = ColorPickerFrame:GetColorRGB()
		queue(r, g, b, alpha())
	end
	local info = {
		r = was[1], g = was[2], b = was[3],
		hasOpacity = opacity and true or false, opacity = was[4] or 1,
		swatchFunc = changed,
		opacityFunc = changed,
		cancelFunc = function()
			watch.pending = nil
			watch:SetScript("OnUpdate", nil)
			cancel()
		end,
	}
	if ColorPickerFrame.SetupColorPickerAndShow then
		return pcall(ColorPickerFrame.SetupColorPickerAndShow, ColorPickerFrame, info)
	end
	for k, v in pairs(info) do
		ColorPickerFrame[k] = v
	end
	-- the old picker's opacity is a transparency: 76% opaque opens at 24%
	ColorPickerFrame.opacity = 1 - (was[4] or 1)
	ColorPickerFrame.func = info.swatchFunc
	if ColorPickerFrame.SetColorRGB then
		pcall(ColorPickerFrame.SetColorRGB, ColorPickerFrame, was[1], was[2], was[3])
	end
	return pcall(ColorPickerFrame.Show, ColorPickerFrame)
end

-- get() returns { r, g, b[, a] }; set(color) is called with a new table.
-- `opacity`: true to offer the opacity slider too
function W.Swatch(parent, get, set, opacity)
	local s = CreateFrame("Button", nil, parent)
	s:SetSize(36, 16)
	-- a checkerboard would show the opacity; a dark ground behind is enough
	s.ground = s:CreateTexture(nil, "BACKGROUND")
	s.ground:SetAllPoints()
	s.ground:SetColorTexture(0.5, 0.5, 0.5, 1)
	s.color = s:CreateTexture(nil, "ARTWORK")
	s.color:SetPoint("TOPLEFT", 1, -1)
	s.color:SetPoint("BOTTOMRIGHT", -1, 1)
	W.Edge(s)
	s.Refresh = function(self)
		local c = get()
		self.color:SetColorTexture(c[1], c[2], c[3], c[4] or 1)
	end
	s:SetScript("OnClick", function(self)
		local was = get()
		was = { was[1], was[2], was[3], was[4] or 1 }
		pickColor(was, opacity, function(r, g, b, a)
			set(opacity and { r, g, b, a } or { r, g, b })
			self:Refresh()
		end, function()
			set(opacity and was or { was[1], was[2], was[3] })
			self:Refresh()
		end)
	end)
	s:Refresh()
	return s
end

-- A scrolling list (mouse wheel) of lines with an icon, a text and an X
-- button. :SetItems({ { text = "...", icon = path or id, onRemove = fn }, ... })
-- fills it; `empty` is the text shown when there is nothing.
function W.List(parent, width, height, empty)
	local l = CreateFrame("Frame", nil, parent)
	l:SetSize(width, height)
	l.background = l:CreateTexture(nil, "BACKGROUND")
	l.background:SetAllPoints()
	l.background:SetColorTexture(BOX_BG[1], BOX_BG[2], BOX_BG[3], BOX_BG[4])
	W.Edge(l)

	local scroll = CreateFrame("ScrollFrame", nil, l)
	scroll:SetPoint("TOPLEFT", 1, -1)
	scroll:SetPoint("BOTTOMRIGHT", -1, 1)
	local content = CreateFrame("Frame", nil, scroll)
	content:SetSize(width - 2, 1)
	scroll:SetScrollChild(content)
	local function scrollTo(y)
		local range = math.max(0, content:GetHeight() - scroll:GetHeight())
		scroll:SetVerticalScroll(math.max(0, math.min(range, y)))
	end
	scroll:EnableMouseWheel(true)
	scroll:SetScript("OnMouseWheel", function(self, delta)
		scrollTo(self:GetVerticalScroll() - delta * LIST_ROW_H * 3)
	end)

	l.emptyText = W.Label(l, empty)
	l.emptyText:SetPoint("CENTER")
	l.emptyText:SetTextColor(DISABLED[1], DISABLED[2], DISABLED[3])

	local rows = {}
	local function newRow(i)
		local r = CreateFrame("Frame", nil, content)
		r:SetHeight(LIST_ROW_H)
		r:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -(i - 1) * LIST_ROW_H)
		r:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, -(i - 1) * LIST_ROW_H)
		r.icon = r:CreateTexture(nil, "ARTWORK")
		r.icon:SetSize(LIST_ROW_H - 4, LIST_ROW_H - 4)
		r.icon:SetPoint("LEFT", 4, 0)
		r.remove = W.Button(r, "X", LIST_ROW_H - 2, LIST_ROW_H - 2, function()
			if r.onRemove then
				r.onRemove()
			end
		end)
		r.remove:SetPoint("RIGHT", -4, 0)
		r.text = W.Label(r, "")
		r.text:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
		r.text:SetPoint("RIGHT", r.remove, "LEFT", -6, 0)
		r.text:SetWordWrap(false)
		rows[i] = r
		return r
	end

	l.SetItems = function(self, items)
		for i, item in ipairs(items) do
			local r = rows[i] or newRow(i)
			r.icon:SetTexture(item.icon or QUESTION)
			r.text:SetText(item.text or "")
			r.onRemove = item.onRemove
			r:Show()
		end
		for i = #items + 1, #rows do
			rows[i]:Hide()
			rows[i].onRemove = nil
		end
		content:SetHeight(math.max(1, #items * LIST_ROW_H))
		self.emptyText:SetShown(#items == 0)
		-- a shorter list may leave the old scroll past its end
		scrollTo(scroll:GetVerticalScroll())
	end
	return l
end

-- ---------------------------------------------------------------------------
-- The window
-- ---------------------------------------------------------------------------

local Settings = {}
ns.Settings = Settings

local window

local function get(key)
	return ns.db and ns.db[key]
end

local function set(key, value)
	if not ns.db then
		return
	end
	ns.db[key] = value
	ns.Changed()
end

local function syndicatorStatus()
	if not Syndicator then
		return "Syndicator: |cffff8080not installed|r - no column C, no other characters"
	end
	if not ns.Counts.HasSyndicator() then
		return "Syndicator: |cffffd060installed, its data is not ready yet|r"
	end
	return "Syndicator: |cff80ff80active|r"
end

-- the learned vendor items, by name; a name the client has not loaded yet
-- shows as the item's number until GET_ITEM_INFO_RECEIVED brings it
local function vendorItems()
	local items = {}
	for _, id in ipairs(ns.Vendors.List()) do
		local name = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)
		if not name then
			if C_Item and C_Item.RequestLoadItemDataByID then
				pcall(C_Item.RequestLoadItemDataByID, id)
			end
			name = "item " .. tostring(id)
		end
		local icon = C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)
		items[#items + 1] = {
			text = name,
			icon = icon,
			onRemove = function()
				ns.Vendors.Forget(id)
			end,
		}
	end
	table.sort(items, function(x, y)
		return string.lower(x.text) < string.lower(y.text)
	end)
	return items
end

local function refreshWindow()
	if not window or not window:IsShown() then
		return
	end
	local has = ns.Counts.HasSyndicator()
	window.status:SetText(syndicatorStatus())
	for _, control in ipairs(window.controls) do
		control:Refresh()
	end
	window.showC:SetActive(has)
	window.guildBanks:SetActive(has)
	local items = vendorItems()
	window.vendorCount:SetText("Vendor items learned: " .. #items)
	window.forgetAll:SetActive(#items > 0)
	window.list:SetItems(items)
end

local function buildPage(page)
	local y = 0
	local function row(control, height)
		control:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -y)
		y = y + (height or ROW_H) + 6
		return control
	end
	local controls = {}
	window.controls = controls

	window.status = row(W.Label(page, ""))
	window.status:SetHeight(ROW_H)

	local function checkbox(key, label)
		local c = row(W.Checkbox(page, label, function()
			return get(key)
		end, function(v)
			set(key, v)
		end))
		controls[#controls + 1] = c
		return c
	end
	window.showC = checkbox("showC", "Show column C on the recipes (all your characters)")
	window.guildBanks = checkbox("guildBanks", "Count guild banks (column C and the recipe panel)")
	checkbox("reagentInfo", "Show counts next to the reagents in the recipe panel")

	-- kept in LibDBIcon's own table (MinimapButton.lua)
	local minimap = row(W.Checkbox(page, "Show the minimap button", function()
		return ns.db and not ns.db.minimap.hide
	end, function(v)
		if ns.db then
			ns.db.minimap.hide = not v
			ns.MinimapButton.Refresh()
		end
	end))
	controls[#controls + 1] = minimap

	-- Version.lua
	checkbox("versionNotice", "Tell me when a newer version is available")

	-- colours: "Colours  A [ ]  B [ ]  C [ ]" on one line
	local colorsLabel = row(W.Label(page, "Colours"))
	colorsLabel:SetHeight(ROW_H)
	local anchor, gap = colorsLabel, 60
	for _, key in ipairs({ "a", "b", "c" }) do
		local letter = W.Label(page, string.upper(key))
		letter:SetPoint("LEFT", anchor, "RIGHT", gap, 0)
		local swatch = W.Swatch(page, function()
			return ns.db and ns.db.colors[key] or { 1, 1, 1 }
		end, function(color)
			if ns.db then
				ns.db.colors[key] = color
				ns.Changed()
			end
		end)
		swatch:SetPoint("LEFT", letter, "RIGHT", 6, 0)
		controls[#controls + 1] = swatch
		anchor, gap = swatch, 20
	end

	-- the learned vendor items
	y = y + 6
	window.forgetAll = W.Button(page, "Forget all", 100, ROW_H, function()
		StaticPopup_Show(POPUP)
	end)
	window.forgetAll:SetPoint("TOPRIGHT", page, "TOPRIGHT", 0, -y)
	window.vendorCount = row(W.Label(page, ""))
	window.vendorCount:SetHeight(ROW_H)

	local note = row(W.Label(page, "An item forgotten is learned again at the next vendor that sells it."))
	note:SetTextColor(DISABLED[1], DISABLED[2], DISABLED[3])

	local listHeight = HEIGHT - TITLE_H - PAD * 2 - y
	window.list = W.List(page, WIDTH - PAD * 2, listHeight, "No vendor items learned yet")
	window.list:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -y)
end

local function create()
	local f = CreateFrame("Frame", FRAME_NAME, UIParent)
	window = f
	f:SetSize(WIDTH, HEIGHT)
	f:SetPoint("CENTER")
	f:SetFrameStrata("HIGH")
	f:SetToplevel(true)
	f:SetMovable(true)
	f:SetClampedToScreen(true)
	f:EnableMouse(true)
	f:Hide()

	f.background = f:CreateTexture(nil, "BACKGROUND")
	f.background:SetAllPoints()
	f.background:SetColorTexture(WINDOW_BG[1], WINDOW_BG[2], WINDOW_BG[3], WINDOW_BG[4])
	W.Edge(f, WINDOW_EDGE)

	-- the title bar is the handle: drag it to move the window
	local bar = CreateFrame("Frame", nil, f)
	bar:SetPoint("TOPLEFT")
	bar:SetPoint("TOPRIGHT")
	bar:SetHeight(TITLE_H)
	bar:EnableMouse(true)
	bar:RegisterForDrag("LeftButton")
	bar:SetScript("OnDragStart", function()
		f:StartMoving()
	end)
	bar:SetScript("OnDragStop", function()
		f:StopMovingOrSizing()
	end)
	bar.background = bar:CreateTexture(nil, "BACKGROUND", nil, 1)
	bar.background:SetAllPoints()
	bar.background:SetColorTexture(TITLE_BG[1], TITLE_BG[2], TITLE_BG[3], TITLE_BG[4])

	f.title = bar:CreateFontString(nil, "OVERLAY", FONT_TITLE)
	f.title:SetPoint("CENTER")
	f.title:SetText(ADDON)

	local close = CreateFrame("Button", nil, bar)
	close:SetSize(TITLE_H, TITLE_H)
	close:SetPoint("RIGHT")
	close.text = close:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	close.text:SetPoint("CENTER")
	close.text:SetText("X")
	close:SetScript("OnEnter", function()
		close.text:SetTextColor(1, 0.3, 0.3)
	end)
	close:SetScript("OnLeave", function()
		close.text:SetTextColor(1, 1, 1)
	end)
	close:SetScript("OnClick", function()
		f:Hide()
	end)

	local page = CreateFrame("Frame", nil, f)
	page:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -(TITLE_H + PAD))
	page:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -PAD, PAD)
	buildPage(page)
	f.page = page

	f:SetScript("OnShow", function()
		ns.SafeCall(refreshWindow)
	end)

	tinsert(UISpecialFrames, FRAME_NAME)
	return f
end

function Settings.Toggle()
	if not window then
		create()
	end
	window:SetShown(not window:IsShown())
end

-- "Forget all" asks first
StaticPopupDialogs[POPUP] = {
	text = "Forget every vendor item learned, for all your characters?",
	button1 = YES or "Yes",
	button2 = NO or "No",
	OnAccept = function()
		ns.Vendors.ForgetAll()
	end,
	timeout = 0,
	whileDead = true,
	hideOnEscape = true,
}

-- the window follows every change (a forgotten item, Syndicator getting ready)
ns.OnChanged(refreshWindow)

-- names of items the client had not loaded yet: one refresh per burst
local namesPending = false
ns.RegisterEvent("GET_ITEM_INFO_RECEIVED", function()
	if namesPending or not window or not window:IsShown() then
		return
	end
	namesPending = true
	C_Timer.After(0.3, function()
		namesPending = false
		ns.SafeCall(refreshWindow)
	end)
end)

-- ---------------------------------------------------------------------------
-- Opening it
-- ---------------------------------------------------------------------------

SLASH_ERENORCRAFTINGCOUNT1 = "/ecc"
SlashCmdList.ERENORCRAFTINGCOUNT = function(msg)
	msg = string.lower((msg or ""):match("^%s*(.-)%s*$"))
	if msg == "versionlog" then
		ns.Version.ToggleLog()
		return
	end
	Settings.Toggle()
end

-- An entry under the game's Options > AddOns, with a button that opens the
-- window. Syndicator, BetterBlizzPlates, KaosUI-Forever and NodeSightSparkles
-- (reference\) register there on Forever with these calls. Whether our
-- window shows above that panel has not been checked.
-- `Settings` in this file is our own table; the game's is _G.Settings.
if _G.Settings and _G.Settings.RegisterCanvasLayoutCategory and _G.Settings.RegisterAddOnCategory then
	local panel = CreateFrame("Frame")
	local open = W.Button(panel, "Open " .. ADDON .. " settings", 220, ROW_H, function()
		Settings.Toggle()
	end)
	open:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, -16)
	local ok, category = pcall(_G.Settings.RegisterCanvasLayoutCategory, panel, ADDON)
	if ok and category then
		pcall(_G.Settings.RegisterAddOnCategory, category)
	end
end
