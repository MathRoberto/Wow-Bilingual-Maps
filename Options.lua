-- WoW Bilingual Maps - standalone options window + Esc > Options > AddOns integration.
-- Built lazily on first show and wrapped in pcall by Core, so a UI problem here can never break the tooltip.
local _, WBM = ...
local L = WBM.L

local panel, category, standaloneFrame
local refreshers = {}

local function DB() return WBM.db end

local function LocaleLabel(loc)
	return (WBM.LocaleLabels and WBM.LocaleLabels[loc] or loc) .. "  [" .. loc .. "]"
end

local PREFERRED_ORDER = { "enUS", "ptBR", "esES", "esMX", "frFR", "deDE", "ruRU", "koKR", "zhCN", "zhTW" }
local function PackList()
	local list, added = {}, {}
	for _, loc in ipairs(PREFERRED_ORDER) do
		if WBM.Data[loc] then list[#list + 1] = loc; added[loc] = true end
	end
	for loc in pairs(WBM.Data) do
		if not added[loc] then list[#list + 1] = loc end
	end
	return list
end

local MODES = { "always", "alt", "shift", "ctrl" }
local MODE_LABEL = { always = "hover", alt = "hold Alt", shift = "hold Shift", ctrl = "hold Ctrl" }
WBM.MODES, WBM.LocaleLabel, WBM.PackList = MODES, LocaleLabel, PackList   -- shared with the minimap menu

local function Apply() if WBM.Refresh then WBM.Refresh() end end

local function AddCheck(parent, prefix, name, key, label, x, y)
	local fullName = prefix .. name
	local cb = CreateFrame("CheckButton", fullName, parent, "UICheckButtonTemplate")
	cb:SetPoint("TOPLEFT", x, y)
	local fs = _G[fullName .. "Text"]
	if fs then fs:SetText(label) end
	cb:SetScript("OnClick", function(self)
		DB()[key] = self:GetChecked() and true or false
		Apply()
		for _, ref in ipairs(refreshers) do pcall(ref) end
	end)
	refreshers[#refreshers + 1] = function() cb:SetChecked(DB()[key] and true or false) end
	return cb
end

local function Build(parent, prefix, showTitle)
	local topOffset = -16
	if showTitle then
		local title = parent:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
		title:SetPoint("TOPLEFT", 16, topOffset)
		title:SetText("WoW Bilingual Maps  |cff9d9d9dv" .. WBM.version .. "|r")
		topOffset = topOffset - 28
	end

	-- language the game is running in (primary name: always taken from the game itself)
	local detected = parent:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	detected:SetPoint("TOPLEFT", 16, topOffset)
	detected:SetText(L["Your game language: "] .. LocaleLabel(GetLocale()))

	-- extra languages: multi-select checkboxes in a 2-column grid
	local langHeader = parent:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	langHeader:SetPoint("TOPLEFT", detected, "BOTTOMLEFT", 0, -14)
	langHeader:SetText(L["Extra languages:"])

	local warn = parent:CreateFontString(nil, "ARTWORK", "GameFontRedSmall")
	warn:SetPoint("LEFT", langHeader, "RIGHT", 12, 0)

	local packs = PackList()
	local gridTopY = topOffset - 44
	local rowH = 24
	local colW = 265
	for i, loc in ipairs(packs) do
		local col = (i - 1) % 2
		local r = math.floor((i - 1) / 2)
		local cbName = prefix .. "Lang_" .. loc
		local cb = CreateFrame("CheckButton", cbName, parent, "UICheckButtonTemplate")
		cb:SetSize(24, 24)
		cb:SetPoint("TOPLEFT", 16 + col * colW, gridTopY - r * rowH)
		local fs = _G[cbName .. "Text"]
		if fs then
			fs:SetFontObject("GameFontHighlightSmall")
			local label = LocaleLabel(loc)
			if loc == GetLocale() then label = label .. " |cff888888(client)|r" end
			fs:SetText(label)
		end
		cb:SetScript("OnClick", function()
			WBM.ToggleLang(loc)
			Apply()
			for _, ref in ipairs(refreshers) do pcall(ref) end
		end)
		refreshers[#refreshers + 1] = function()
			cb:SetChecked(WBM.IsLangEnabled(loc))
		end
	end

	local numRows = math.ceil(#packs / 2)
	local afterGridY = gridTopY - (numRows * rowH) - 10

	refreshers[#refreshers + 1] = function()
		local active = WBM.GetActiveLangs()
		if #active == 0 then
			warn:SetText(L["No extra languages selected"])
		elseif #active == 1 and active[1] == GetLocale() then
			warn:SetText(L["Same as your game language: nothing to show"])
		else
			warn:SetText("")
		end
	end

	-- when to show
	local modeLabel = parent:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	modeLabel:SetPoint("TOPLEFT", 16, afterGridY)
	modeLabel:SetText(L["Show when: "])
	local modeBtn = CreateFrame("Button", prefix .. "Mode", parent, "UIPanelButtonTemplate")
	modeBtn:SetSize(200, 22)
	modeBtn:SetPoint("LEFT", modeLabel, "RIGHT", 10, 0)
	modeBtn:SetScript("OnClick", function()
		local d = DB()
		local idx = 1
		for i, m in ipairs(MODES) do if m == d.mode then idx = i end end
		d.mode = MODES[(idx % #MODES) + 1]
		Apply()
		for _, r in ipairs(refreshers) do pcall(r) end
	end)
	refreshers[#refreshers + 1] = function()
		local m = DB().mode
		modeBtn:SetText(m == "off" and L["off"] or L[MODE_LABEL[m] or m])
	end

	-- switches (2 columns to keep the panel compact)
	local y = afterGridY - 32
	AddCheck(parent, prefix, "Tags",  "showLangTags",      L["Show language tags ([EN], [ES]...)"], 16, y)
	AddCheck(parent, prefix, "Mini",  "showMinimapButton", L["Show minimap button"], 285, y)
	y = y - 26
	AddCheck(parent, prefix, "Sub",   "showSubzones",      L["Show subzones"], 16, y)
	AddCheck(parent, prefix, "Coord", "showCoords",        L["Show cursor coordinates"], 285, y)
	y = y - 26
	AddCheck(parent, prefix, "Lvl",   "showLevels",        L["Show zone level range"], 16, y)
	AddCheck(parent, prefix, "Cont",  "showContinent",     L["Show continent"], 285, y)
	y = y - 26
	AddCheck(parent, prefix, "Swap",  "swap",              L["Second language on top"], 16, y)
	AddCheck(parent, prefix, "Same",  "hideIfSame",        L["Hide repeated names"], 285, y)

	-- scale
	local sliderName = prefix .. "Scale"
	local slider = CreateFrame("Slider", sliderName, parent, "OptionsSliderTemplate")
	slider:SetPoint("TOPLEFT", 24, y - 38)
	slider:SetWidth(220)
	slider:SetMinMaxValues(0.6, 2.0)
	slider:SetValueStep(0.1)
	if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end
	local low, high, text = _G[sliderName .. "Low"], _G[sliderName .. "High"], _G[sliderName .. "Text"]
	if low then low:SetText("0.6") end
	if high then high:SetText("2.0") end
	slider:SetScript("OnValueChanged", function(self, value)
		value = math.floor(value * 10 + 0.5) / 10
		if text then text:SetText(L["Tooltip scale"] .. ": " .. value) end
		if DB() and DB().scale ~= value then DB().scale = value; Apply() end
	end)
	refreshers[#refreshers + 1] = function() slider:SetValue(DB().scale or 1) end
end

local built = false
local function OnShow()
	if not built then
		built = true
		local ok, err = pcall(Build, panel, "WBMOpt", true)
		if not ok then
			local fs = panel:CreateFontString(nil, "ARTWORK", "GameFontRed")
			fs:SetPoint("TOPLEFT", 16, -16)
			fs:SetText("Options failed to build: " .. tostring(err) .. "\nUse /wbm for the slash commands.")
		end
	end
	for _, r in ipairs(refreshers) do pcall(r) end
end

local function EnsureStandaloneWindow()
	if standaloneFrame then return standaloneFrame end

	local f = CreateFrame("Frame", "WBMStandaloneOptionsFrame", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	f:SetSize(565, 430)
	f:SetPoint("CENTER")
	f:SetFrameStrata("DIALOG")
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
	if f.SetBackdrop then
		f:SetBackdrop({
			bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
			edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
			tile = true, tileSize = 32, edgeSize = 32,
			insets = { left = 11, right = 12, top = 12, bottom = 11 },
		})
	end
	if UISpecialFrames then table.insert(UISpecialFrames, "WBMStandaloneOptionsFrame") end

	local title = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
	title:SetPoint("TOP", 0, -16)
	title:SetText("WoW Bilingual Maps  |cff9d9d9dv" .. WBM.version .. "|r")

	local closeBtn = CreateFrame("Button", nil, f, "UIPanelCloseButton")
	closeBtn:SetPoint("TOPRIGHT", -6, -6)

	local content = CreateFrame("Frame", nil, f)
	content:SetPoint("TOPLEFT", 12, -32)
	content:SetPoint("BOTTOMRIGHT", -12, 12)

	local ok, err = pcall(Build, content, "WBMWin", false)
	if not ok then
		local fs = content:CreateFontString(nil, "ARTWORK", "GameFontRed")
		fs:SetPoint("TOPLEFT", 16, -16)
		fs:SetText("Options failed to build: " .. tostring(err))
	end

	f:SetScript("OnShow", function()
		for _, r in ipairs(refreshers) do pcall(r) end
	end)

	standaloneFrame = f
	return f
end

function WBM.InitOptions()
	panel = CreateFrame("Frame", "WBMOptionsPanel")
	panel.name = "WoW Bilingual Maps"
	panel:SetScript("OnShow", OnShow)
	if Settings and Settings.RegisterCanvasLayoutCategory then
		category = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
		Settings.RegisterAddOnCategory(category)
	elseif InterfaceOptions_AddCategory then
		InterfaceOptions_AddCategory(panel)
	end
end

function WBM.OpenOptions()
	local win = EnsureStandaloneWindow()
	if win:IsShown() then
		win:Hide()
	else
		win:Show()
	end
end

function WBM.RefreshOptions()
	if (standaloneFrame and standaloneFrame:IsShown()) or (panel and panel:IsShown()) then
		for _, r in ipairs(refreshers) do pcall(r) end
	end
end
