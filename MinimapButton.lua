-- WoW Bilingual Maps - minimap button + quick menu (no external libraries).
--   Left-click : quick menu (toggles, extra languages, when to show)
--   Right-click: full settings panel
--   Drag       : move the button around the minimap
-- Also registered as a LibDataBroker launcher when LDB is present (Titan Panel, ChocolateBar, ...).
local _, WBM = ...
local L = WBM.L

local btn, menu, rows
local ICON = "Interface\\Icons\\INV_Misc_Map_01"

local function DB() return WBM.db end

---------------------------------------------------------------------------
-- Button placement (angle around the minimap, round or square minimaps)
---------------------------------------------------------------------------
local function UpdatePosition()
	if not btn or not DB() then return end
	local angle = math.rad(DB().minimapAngle or 215)
	local cx, cy = math.cos(angle), math.sin(angle)
	local w, h = (Minimap:GetWidth() / 2) + 5, (Minimap:GetHeight() / 2) + 5
	local shape = GetMinimapShape and GetMinimapShape() or "ROUND"
	local x, y
	if shape == "SQUARE" then
		x = math.max(-w, math.min(cx * w * 1.4142, w))
		y = math.max(-h, math.min(cy * h * 1.4142, h))
	else
		x, y = cx * w, cy * h
	end
	btn:ClearAllPoints()
	btn:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

local function DragUpdate()
	local mx, my = Minimap:GetCenter()
	local px, py = GetCursorPosition()
	local s = Minimap:GetEffectiveScale()
	px, py = px / s, py / s
	DB().minimapAngle = math.deg(math.atan2(py - my, px - mx)) % 360
	UpdatePosition()
end

---------------------------------------------------------------------------
-- Quick menu
---------------------------------------------------------------------------
local function ModeText(m) return m == "off" and L["off"] or L[(m == "always") and "hover" or ("hold " .. (m:gsub("^%l", string.upper)))] end

local function RefreshMenu()
	if not rows then return end
	for _, r in ipairs(rows) do r.update() end
end

local function CloseMenu() if menu then menu:Hide() end end

local function BuildMenu()
	menu = CreateFrame("Frame", "WBMQuickMenu", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	menu:SetFrameStrata("DIALOG")
	menu:SetClampedToScreen(true)
	menu:SetWidth(300)
	menu:EnableMouse(true)
	menu:Hide()
	if menu.SetBackdrop then
		menu:SetBackdrop({
			bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
			edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			tile = true, tileSize = 16, edgeSize = 14,
			insets = { left = 4, right = 4, top = 4, bottom = 4 },
		})
		menu:SetBackdropColor(0.03, 0.03, 0.05, 0.96)
		menu:SetBackdropBorderColor(0.7, 0.6, 0.35, 1)
	end
	if UISpecialFrames then table.insert(UISpecialFrames, "WBMQuickMenu") end   -- Esc closes it

	local title = menu:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	title:SetPoint("TOPLEFT", 14, -12)
	title:SetText("WoW Bilingual Maps  |cff9d9d9dv" .. WBM.version .. "|r")

	rows = {}
	local y = -34
	local function AddRow(getText, onClick, isChecked, rowH)
		local h = rowH or 21
		local row = CreateFrame("Button", nil, menu)
		row:SetHeight(h)
		row:SetPoint("TOPLEFT", 8, y)
		row:SetPoint("TOPRIGHT", -8, y)
		local hl = row:CreateTexture(nil, "HIGHLIGHT")
		hl:SetAllPoints()
		hl:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
		hl:SetBlendMode("ADD")
		local check = row:CreateTexture(nil, "ARTWORK")
		check:SetSize(15, 15)
		check:SetPoint("LEFT", 2, 0)
		check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
		local fs = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		fs:SetPoint("LEFT", 22, 0)
		fs:SetJustifyH("LEFT")
		row:SetScript("OnClick", function() onClick(); RefreshMenu() end)
		row.update = function()
			fs:SetText(getText())
			if isChecked then check:SetShown(isChecked() and true or false) else check:Hide() end
		end
		rows[#rows + 1] = row
		y = y - h
		return row
	end
	local function Toggle(key, label)
		AddRow(function() return label end,
			function() DB()[key] = not DB()[key]; WBM.Refresh() end,
			function() return DB()[key] end)
	end

	AddRow(function() return L["Show names on hover"] end,
		function() DB().mode = (DB().mode == "off") and "always" or "off"; WBM.Refresh() end,
		function() return DB().mode ~= "off" end)
	Toggle("showSubzones", L["Show subzones"])
	Toggle("showCoords", L["Show cursor coordinates"])
	Toggle("showLevels", L["Show zone level range"])
	y = y - 6

	local langHdr = menu:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	langHdr:SetPoint("TOPLEFT", 14, y)
	langHdr:SetText(L["Extra languages:"])
	y = y - 18

	for _, loc in ipairs(WBM.PackList()) do
		local thisLoc = loc
		AddRow(function() return WBM.LocaleLabel(thisLoc) end,
			function() WBM.ToggleLang(thisLoc); WBM.Refresh() end,
			function() return WBM.IsLangEnabled(thisLoc) end,
			19)
	end

	y = y - 6
	AddRow(function() return L["Show when: "] .. ModeText(DB().mode) end,
		function()
			local d, idx = DB(), 1
			for i, m in ipairs(WBM.MODES) do if m == d.mode then idx = i end end
			d.mode = WBM.MODES[(idx % #WBM.MODES) + 1]; WBM.Refresh()
		end)
	y = y - 4
	AddRow(function() return L["Open full settings..."] end, function() CloseMenu(); if WBM.OpenOptions then WBM.OpenOptions() end end)
	AddRow(function() return L["Hide minimap button"] end,
		function() DB().showMinimapButton = false; CloseMenu(); WBM.Refresh()
			DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99WBM|r " .. L["minimap button hidden: /wbm minimap to bring it back"]) end)

	menu:SetHeight(-y + 12)

	-- click anywhere else closes it
	menu:SetScript("OnUpdate", function(self)
		if menu:IsShown() and IsMouseButtonDown("LeftButton") and not MouseIsOver(menu) and not (btn and MouseIsOver(btn)) then
			menu:Hide()
		end
	end)
end

local function ToggleMenu()
	if not DB() then return end
	if not menu then BuildMenu() end
	if menu:IsShown() then return menu:Hide() end
	RefreshMenu()
	local _, by = btn:GetCenter()
	local topHalf = by and by > (UIParent:GetHeight() / 2)
	menu:ClearAllPoints()
	if topHalf then menu:SetPoint("TOPRIGHT", btn, "BOTTOMRIGHT", 0, -4)
	else menu:SetPoint("BOTTOMRIGHT", btn, "TOPRIGHT", 0, 4) end
	menu:Show()
end

---------------------------------------------------------------------------
-- The button
---------------------------------------------------------------------------
local function BuildButton()
	btn = CreateFrame("Button", "WBMMinimapButton", Minimap)
	btn:SetSize(31, 31)
	btn:SetFrameStrata("MEDIUM")
	btn:SetFrameLevel(8)
	btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
	btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	btn:RegisterForDrag("LeftButton")

	local bg = btn:CreateTexture(nil, "BACKGROUND")
	bg:SetSize(20, 20); bg:SetPoint("TOPLEFT", 7, -5)
	bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
	local icon = btn:CreateTexture(nil, "ARTWORK")
	icon:SetSize(18, 18); icon:SetPoint("TOPLEFT", 7, -6)
	icon:SetTexture(ICON); icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	local border = btn:CreateTexture(nil, "OVERLAY")
	border:SetSize(53, 53); border:SetPoint("TOPLEFT")
	border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

	btn:SetScript("OnClick", function(_, button)
		if button == "RightButton" then
			ToggleMenu()
		else
			CloseMenu()
			if WBM.OpenOptions then WBM.OpenOptions() end
		end
	end)
	btn:SetScript("OnDragStart", function(self) CloseMenu(); self:SetScript("OnUpdate", DragUpdate) end)
	btn:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
	btn:SetScript("OnEnter", function(self)
		if menu and menu:IsShown() then return end
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:AddLine("WoW Bilingual Maps", 1, 0.82, 0)
		GameTooltip:AddLine("Clique Esquerdo: Abrir Configurações", 1, 1, 1)
		GameTooltip:AddLine("Clique Direito: Menu Rápido", 1, 1, 1)
		GameTooltip:AddLine(L["Drag: move button"], 0.6, 0.6, 0.65)
		GameTooltip:Show()
	end)
	btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

function WBM.UpdateMinimapButton()
	if not btn then return end
	if DB() and DB().showMinimapButton ~= false then btn:Show(); UpdatePosition() else btn:Hide(); CloseMenu() end
end

function WBM.InitMinimapButton()
	if not Minimap then return end
	BuildButton()
	WBM.QuickMenu = { button = btn, toggle = ToggleMenu, rows = function() return rows end }
	WBM.UpdateMinimapButton()

	-- LibDataBroker launcher (optional)
	local ok, ldb = pcall(function() return LibStub and LibStub("LibDataBroker-1.1", true) end)
	if ok and ldb then
		pcall(ldb.NewDataObject, ldb, "WoWBilingualMaps", {
			type = "launcher", text = "WoW Bilingual Maps", icon = ICON,
			OnClick = function(self, button)
				if button == "RightButton" then ToggleMenu() else if WBM.OpenOptions then WBM.OpenOptions() end end
			end,
			OnTooltipShow = function(tt)
				tt:AddLine("WoW Bilingual Maps", 1, 0.82, 0)
				tt:AddLine(L["Left-click: quick menu"], 1, 1, 1)
				tt:AddLine(L["Right-click: settings"], 1, 1, 1)
			end,
		})
	end
end
