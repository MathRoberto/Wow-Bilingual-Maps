-- WoW Bilingual Maps
-- Hover a place on the OpenMap world map -> small tooltip: your language + one or more extra languages.
--
-- Design rules (learned from popular map addons such as Leatrix Maps and Mapster):
--   * Nothing is drawn on the map. Information appears on hover only, and everything extra is opt-in.
--   * Never put a mouse-enabled frame over the map: drag / zoom / clicks / other addons' icons stay untouched.
--   * Play nice: step aside when another tooltip (Questie, HandyNotes, TomTom...) is showing.
--   * Every feature can be switched off individually (slash command or the OpenMap menu).
--   * The place under the cursor comes from OpenMap's own API (CursorPosition + MapAt, API v3+).
local ADDON_NAME, WBM = ...
WBM.version = "1.0.4"
local L = WBM.L

local DEFAULTS = {
	mode = "always",          -- "always" (hover) | "alt" | "shift" | "ctrl" | "off"
	secondary = "enUS",       -- legacy single-language key (kept synced with first active language)
	secondaryLangs = { "enUS" }, -- ordered list of extra languages to show
	showLangTags = true,      -- prefix lines with [EN], [ES], etc. when multiple extra languages are active
	swap = false,             -- put first extra language on top
	hideIfSame = false,       -- show extra language line even when identical (Zul'Farrak, Durotar...)
	delay = 0.12,             -- seconds the cursor must rest on a place before the tooltip appears
	scale = 1.0,
	showMinimapButton = true,
	minimapAngle = 215,
	showSubzones = true,      -- subzone under the cursor (needs the client's exploration API, see /wbm probe)
	showContinent = false,    -- opt-in info line parts
	showLevels = false,
	showCoords = false,
	yield = true,             -- hide while another addon's tooltip is showing
	focusCheck = true,        -- hide when the mouse is over a frame outside the map (bags, other windows)
	debugLive = false,
}

WBM.SHORT_TAGS = {
	enUS = "EN", enGB = "EN",
	ptBR = "PT", ptPT = "PT",
	esES = "ES", esMX = "MX",
	deDE = "DE", frFR = "FR",
	itIT = "IT", ruRU = "RU",
	koKR = "KO", zhCN = "CN", zhTW = "TW",
}

local db
local stats = { ticks = 0, hits = 0, lastMapID = nil, lastErr = nil, lastSource = "none" }
local missing = {}

local function Print(msg) DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99WBM|r " .. tostring(msg)) end
local function GetOM() local om = _G.OpenMapAPI; if om and om.major == 1 then return om end end

---------------------------------------------------------------------------
-- Multi-language helpers
---------------------------------------------------------------------------
function WBM.GetActiveLangs()
	if not db then return { "enUS" } end
	if type(db.secondaryLangs) ~= "table" then
		db.secondaryLangs = (db.secondary and db.secondary ~= "") and { db.secondary } or { "enUS" }
	end
	return db.secondaryLangs
end

function WBM.IsLangEnabled(loc)
	for _, v in ipairs(WBM.GetActiveLangs()) do
		if v == loc then return true end
	end
	return false
end

function WBM.ToggleLang(loc)
	if not WBM.Data[loc] then return false end
	local list = WBM.GetActiveLangs()
	for i, v in ipairs(list) do
		if v == loc then
			table.remove(list, i)
			db.secondary = list[1] or ""
			return false
		end
	end
	list[#list + 1] = loc
	db.secondary = list[1] or ""
	return true
end

function WBM.SetSingleLang(loc)
	if not WBM.Data[loc] then return false end
	db.secondaryLangs = { loc }
	db.secondary = loc
	return true
end

local function ShortTag(loc)
	return WBM.SHORT_TAGS[loc] or loc
end

---------------------------------------------------------------------------
-- Names
---------------------------------------------------------------------------
local function ClientName(mapID)
	local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
	return info and info.name, info
end

local function EnglishName(mapID, own)
	local n = WBM.Data.enUS and WBM.Data.enUS[mapID]
	if n then return n end
	local nm = WBM.NameMap[GetLocale()]
	return nm and own and nm[own] or nil
end

-- Names we could not translate are also saved in the SavedVariables file (db.missingLog), so they can be
-- sent to the author / contributed even after a /reload. Only logged while English is enabled.
local function LogMissing(kind, id, name)
	if not db or not WBM.IsLangEnabled("enUS") or not name or name == "" then return end
	db.missingLog = db.missingLog or { maps = {}, areas = {} }
	local t = db.missingLog[kind]
	if t and t[id] ~= name then t[id] = name end
end

local function NameInLang(loc, mapID, own)
	local n
	if loc == "enUS" then n = EnglishName(mapID, own)
	else local pack = WBM.Data[loc]; n = pack and pack[mapID] end
	if not n and loc == "enUS" then missing[mapID] = own or "?"; LogMissing("maps", mapID, own) end
	return n
end

local missingSub = {}

local function SubzoneInLang(loc, areaID)
	local pack = WBM.Subzones and WBM.Subzones[loc]
	local n = pack and pack[areaID]
	if not n and loc == "enUS" then
		local own = C_Map.GetAreaInfo and C_Map.GetAreaInfo(areaID)
		missingSub[areaID] = own or "?"; LogMissing("areas", areaID, own)
	end
	return n
end

-- Reverse name -> AreaTable ID index across all loaded language packs + client names,
-- so hovering a dungeon/raid entrance pin (which gives a localized string) resolves its exact ID in any language.
local nameToAreaID
local PIN_ALIASES = {
	-- The Stockade (717)
	["cárcere de ventobravo"] = 717, ["carcere de ventobravo"] = 717, ["o cárcere"] = 717, ["cárcere"] = 717,
	["stormwind stockade"] = 717, ["the stockade"] = 717, ["stockade"] = 717,
	["mazmorras de ventormenta"] = 717, ["las mazmorras"] = 717,
	["das verlies"] = 717, ["verlies"] = 717,
	["la prison"] = 717, ["prison de hurlevent"] = 717,
	["тюрьма"] = 717, ["тюрьма штормграда"] = 717,
	["스톰윈드 지하감옥"] = 717, ["지하감옥"] = 717,
	["暴风城监狱"] = 717, ["监狱"] = 717, ["暴風城監獄"] = 717, ["監獄"] = 717,
	-- Onyxia's Lair (2159)
	["covil de onyxia"] = 2159, ["covil da onyxia"] = 2159,
	["onyxia's lair"] = 2159, ["onyxias lair"] = 2159,
	["guarida de onyxia"] = 2159, ["onyxias hort"] = 2159, ["repaire d'onyxia"] = 2159, ["логово ониксии"] = 2159,
	-- The Deadmines (1581)
	["as minas mortas"] = 1581, ["minas mortas"] = 1581, ["the deadmines"] = 1581, ["deadmines"] = 1581,
	-- Wailing Caverns (718)
	["caverna ululante"] = 718, ["cavernas ululantes"] = 718, ["wailing caverns"] = 718,
	-- Shadowfang Keep (209)
	["bastilha da presa negra"] = 209, ["shadowfang keep"] = 209,
	-- Blackfathom Deeps (719)
	["profundezas negras"] = 719, ["blackfathom deeps"] = 719,
	-- Razorfen Kraul (491) & Downs (722)
	["urzal dos tuscos"] = 491, ["razorfen kraul"] = 491,
	["urzal dos mortos"] = 722, ["razorfen downs"] = 722,
	-- Scarlet Monastery (796)
	["monastério escarlate"] = 796, ["monasterio escarlate"] = 796, ["scarlet monastery"] = 796,
	-- Sunken Temple / Temple of Atal'Hakkar (1417)
	["templo submerso"] = 1417, ["o templo submerso"] = 1417, ["templo de atal'hakkar"] = 1417, ["o templo de atal'hakkar"] = 1417,
	["sunken temple"] = 1417, ["the sunken temple"] = 1417, ["temple of atal'hakkar"] = 1417, ["the temple of atal'hakkar"] = 1417,
	-- Dire Maul (2557)
	["gládio cruel"] = 2557, ["dire maul"] = 2557,
	-- Ragefire Chasm (2437)
	["cavernas ígneas"] = 2437, ["caverna ígnea"] = 2437, ["ragefire chasm"] = 2437,
	-- Blackrock Depths (1584) & Spire (1583)
	["abismo rocha negra"] = 1584, ["blackrock depths"] = 1584,
	["pico da rocha negra"] = 1583, ["blackrock spire"] = 1583,
	-- Molten Core (2717) & Blackwing Lair (2677)
	["núcleo derretido"] = 2717, ["molten core"] = 2717,
	["covil asa negra"] = 2677, ["blackwing lair"] = 2677,
	-- Temple of Ahn'Qiraj (16076) & Ruins of Ahn'Qiraj (3429)
	["templo de ahn'qiraj"] = 16076, ["temple of ahn'qiraj"] = 16076, ["ahn'qiraj"] = 16076,
	["ruínas de ahn'qiraj"] = 3429, ["ruins of ahn'qiraj"] = 3429,
	-- Scholomance (2057)
	["scolomântia"] = 2057, ["scholomance"] = 2057,
}

local function StripArticles(s)
	return (s:gsub("^(the|el|la|los|las|le|les|der|die|das|os|as|o|a)%s+", ""))
end

local function BuildNameIndex()
	if nameToAreaID then return nameToAreaID end
	nameToAreaID = {}
	local function addKey(k, id)
		if type(k) ~= "string" or k == "" then return end
		k = k:lower():gsub("^%s+", ""):gsub("%s+$", "")
		if k == "" or k:find("unused", 1, true) or k:find("not used", 1, true) or k:find("deprecated", 1, true) then return end
		if not nameToAreaID[k] then nameToAreaID[k] = id end
		local noArt = StripArticles(k)
		if noArt ~= "" and not nameToAreaID[noArt] then nameToAreaID[noArt] = id end
	end
	for alias, id in pairs(PIN_ALIASES) do addKey(alias, id) end
	local function addPack(pack)
		if type(pack) ~= "table" then return end
		for id, n in pairs(pack) do
			addKey(n, id)
		end
	end
	if WBM.Subzones then
		addPack(WBM.Subzones[GetLocale()])
		addPack(WBM.Subzones.enUS)
		for _, pack in pairs(WBM.Subzones) do addPack(pack) end
	end
	if WBM.Data then
		addPack(WBM.Data[GetLocale()])
		addPack(WBM.Data.enUS)
		for _, pack in pairs(WBM.Data) do addPack(pack) end
	end
	return nameToAreaID
end

local function LookupAreaIDByName(rawName)
	if type(rawName) ~= "string" or rawName == "" then return nil end
	local idx = BuildNameIndex()
	local clean = rawName:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("^%s+", ""):gsub("%s+$", "")
	if clean == "" then return nil end
	-- Only check first line if multi-line tooltip text was passed
	clean = clean:gsub("[%c].*", "")
	local low = clean:lower()
	if idx[low] then return idx[low] end
	local noArt = StripArticles(low)
	if idx[noArt] then return idx[noArt] end
	-- Strip level ranges or tags in parentheses/brackets e.g. "The Deadmines (17-21)" or "Cárcere de Ventobravo (Masmorra)"
	local stripped = low:gsub("%s*[%(%[].-[%)%]]%s*$", ""):gsub("^%s+", ""):gsub("%s+$", "")
	if stripped ~= "" then
		if idx[stripped] then return idx[stripped] end
		local strippedNoArt = StripArticles(stripped)
		if idx[strippedNoArt] then return idx[strippedNoArt] end
	end
	-- Strip ": Wing" or " - Wing" suffix as fallback (e.g. "Monastério Escarlate: Cemitério")
	local base = stripped:match("^(.-)%s*[:%-]%s*.+$")
	if base and base ~= "" then
		if idx[base] then return idx[base] end
		local baseNoArt = StripArticles(base)
		if idx[baseNoArt] then return idx[baseNoArt] end
	end
	return nil
end

-- Which subzone is under the cursor? Uses the client's own exploration data (explored areas only),
-- then asks the game for the name in the player's language. Returns areaID, clientName.
local function SubzoneAt(mapID, x, y)
	if not (db.showSubzones and mapID and x and y and x >= 0 and x <= 1 and y >= 0 and y <= 1) then return nil end
	local api = C_MapExplorationInfo and C_MapExplorationInfo.GetExploredAreaIDsAtPosition
	if not (api and C_Map.GetAreaInfo) then return nil end
	local pos = CreateVector2D and CreateVector2D(x, y) or { x = x, y = y, GetXY = function(s) return s.x, s.y end }
	local ok, ids = pcall(api, mapID, pos)
	if not ok then stats.subErr = tostring(ids); return nil end
	if type(ids) ~= "table" then return nil end
	local zoneName = ClientName(mapID)
	for _, areaID in ipairs(ids) do
		local name = C_Map.GetAreaInfo(areaID)
		if name and name ~= "" and name ~= zoneName then return areaID, name end
	end
end

-- Detect if the cursor is over a dungeon/raid entrance pin (or POI with a known dungeon/area name)
-- inside WorldMapFrame (Blizzard pins or OpenMap pins). Returns areaID, pinDisplayName.
local function DungeonPinUnderCursor(focusFrame)
	local candidates = {}
	local function push(s)
		if type(s) == "string" and s ~= "" then
			local clean = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("^%s+", ""):gsub("%s+$", "")
			if clean ~= "" then candidates[#candidates + 1] = clean end
		end
	end
	-- 1. Check GameTooltip lines when GameTooltip is owned by a pin/frame inside WorldMapFrame (or UIParent while over map)
	if GameTooltip and GameTooltip:IsShown() then
		local owner = GameTooltip:GetOwner()
		local inside = false
		if owner and owner ~= WorldMapFrame then
			local f, guard = owner, 0
			while f and guard < 40 do
				if f == WorldMapFrame then inside = true; break end
				f = f.GetParent and f:GetParent(); guard = guard + 1
			end
		end
		if inside or (focusFrame and focusFrame ~= WorldMapFrame and InsideMap(focusFrame)) then
			for i = 1, 4 do
				local fs = _G["GameTooltipTextLeft" .. i]
				if fs then push(fs:GetText()) end
			end
		end
	end
	-- 2. Inspect hovered pin frame properties (DungeonEntrancePinMixin / AreaPOIPinMixin / OpenMap pins)
	if focusFrame and focusFrame ~= WorldMapFrame then
		local f, guard = focusFrame, 0
		while f and f ~= WorldMapFrame and guard < 15 do
			push(f.name)
			if type(f.poiInfo) == "table" then
				push(f.poiInfo.name)
				push(f.poiInfo.description)
			end
			push(f.description)
			f = f.GetParent and f:GetParent(); guard = guard + 1
		end
	end
	for _, cand in ipairs(candidates) do
		local aid = LookupAreaIDByName(cand)
		if aid then return aid, cand end
	end
	return nil
end

local function ContinentName(info)
	local pid, guard = info and info.parentMapID, 0
	while pid and pid > 0 and guard < 5 do
		if pid == 1414 or pid == 1415 then return (ClientName(pid)) end
		local p = C_Map.GetMapInfo(pid); pid = p and p.parentMapID; guard = guard + 1
	end
end

---------------------------------------------------------------------------
-- Tooltip frame (never receives the mouse)
---------------------------------------------------------------------------
local tip = CreateFrame("Frame", "WBMTooltip", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
tip:SetFrameStrata("TOOLTIP"); tip:SetClampedToScreen(true); tip:EnableMouse(false); tip:SetSize(90, 30); tip:Hide()
if tip.SetBackdrop then
	tip:SetBackdrop({
		bgFile = [[Interface\Tooltips\UI-Tooltip-Background]],
		edgeFile = [[Interface\Tooltips\UI-Tooltip-Border]],
		tile = true, tileSize = 16, edgeSize = 16,
		insets = { left = 4, right = 4, top = 4, bottom = 4 },
	})
	tip:SetBackdropColor(0.09, 0.09, 0.09, 0.92)
	tip:SetBackdropBorderColor(1.0, 1.0, 1.0, 1.0)
else
	local bg = tip:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0.09, 0.09, 0.09, 0.92)
end
local topText = tip:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
topText:SetPoint("TOPLEFT", 10, -9); topText:SetJustifyH("LEFT")
local subText = tip:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
subText:SetJustifyH("LEFT"); subText:SetTextColor(0.76, 0.78, 0.84)
local infoText = tip:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
infoText:SetJustifyH("LEFT")

local function Layout(hasSub, hasInfo)
	local w, h, last = topText:GetStringWidth(), topText:GetStringHeight(), topText
	if hasSub then
		subText:ClearAllPoints(); subText:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -3)
		w = math.max(w, subText:GetStringWidth()); h = h + 3 + subText:GetStringHeight(); last = subText
	end
	if hasInfo then
		infoText:ClearAllPoints(); infoText:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -4)
		w = math.max(w, infoText:GetStringWidth()); h = h + 4 + infoText:GetStringHeight()
	end
	tip:SetSize(math.max(w + 20, 90), h + 18)
end

local function MoveTip()
	local x, y = GetCursorPosition()
	local sc = tip:GetScale()
	local s = UIParent:GetEffectiveScale() * sc
	tip:ClearAllPoints()
	if GameTooltip and GameTooltip:IsShown() and GameTooltip:GetBottom() then
		tip:SetPoint("TOPLEFT", GameTooltip, "BOTTOMLEFT", 0, -4)
	else
		tip:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x / s + 18 / sc, y / s + 18 / sc)
	end
end

---------------------------------------------------------------------------
-- Rendering
---------------------------------------------------------------------------
local shownID
local function HideTip() if tip:IsShown() then tip:Hide() end; shownID = nil end

local function Render(mapID, x, y, subID, subName)
	local own, info = ClientName(mapID)
	local activeLangs = WBM.GetActiveLangs()
	local primaryName = subName or own
	local primaryZoneName = own

	local extraEntries = {}
	local seenNames = {}
	if db.hideIfSame and primaryName then seenNames[primaryName] = true end

	for _, loc in ipairs(activeLangs) do
		local tName
		if subName then
			tName = SubzoneInLang(loc, subID)
		else
			tName = NameInLang(loc, mapID, own)
		end
		if tName and tName ~= "" then
			if not (db.hideIfSame and seenNames[tName]) then
				seenNames[tName] = true
				extraEntries[#extraEntries + 1] = { loc = loc, name = tName }
			end
		end
	end

	local top = primaryName
	local subLines = {}
	local useTags = db.showLangTags and (#activeLangs > 1)

	if db.swap and #extraEntries > 0 then
		local first = extraEntries[1]
		top = first.name
		if primaryName and (not db.hideIfSame or primaryName ~= top) then
			local ownTag = ShortTag(GetLocale())
			subLines[#subLines + 1] = useTags and ("|cff888892[" .. ownTag .. "]|r " .. primaryName) or primaryName
		end
		for i = 2, #extraEntries do
			local e = extraEntries[i]
			subLines[#subLines + 1] = useTags and ("|cff888892[" .. ShortTag(e.loc) .. "]|r " .. e.name) or e.name
		end
	else
		for _, e in ipairs(extraEntries) do
			subLines[#subLines + 1] = useTags and ("|cff888892[" .. ShortTag(e.loc) .. "]|r " .. e.name) or e.name
		end
	end

	if not top and #subLines > 0 then
		top = table.remove(subLines, 1)
	end

	local parts = {}
	if subName and primaryZoneName then
		local zParts = { primaryZoneName }
		local zSeen = { [primaryZoneName] = true }
		for _, loc in ipairs(activeLangs) do
			local zn = NameInLang(loc, mapID, primaryZoneName)
			if zn and zn ~= "" and not zSeen[zn] then
				zSeen[zn] = true
				zParts[#zParts + 1] = zn
			end
		end
		parts[#parts + 1] = table.concat(zParts, " / ")
	end
	if db.showLevels then
		local lv = WBM.ZoneLevels[EnglishName(mapID, primaryZoneName) or ""]
		if lv then parts[#parts + 1] = L["Lv %d-%d"]:format(lv[1], lv[2]) end
	end
	if db.showCoords and x and y and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
		parts[#parts + 1] = ("%.1f, %.1f"):format(x * 100, y * 100)
	end
	if db.showContinent and mapID ~= 947 and mapID ~= 1414 and mapID ~= 1415 then
		local c = ContinentName(info); if c then parts[#parts + 1] = c end
	end

	local bottomStr = (#subLines > 0) and table.concat(subLines, "\n") or nil
	topText:SetText(top or ("#" .. mapID))
	subText:SetShown(bottomStr ~= nil)
	if bottomStr then subText:SetText(bottomStr) end
	infoText:SetShown(#parts > 0)
	if #parts > 0 then infoText:SetText(table.concat(parts, "  |  ")) end
	tip:SetScale(db.scale)
	Layout(bottomStr ~= nil, #parts > 0)
	if db.debugLive and mapID ~= shownID then
		Print(("hover mapID=%s top=%s subLines=%d"):format(mapID, tostring(top), #subLines))
	end
end

---------------------------------------------------------------------------
-- Which place is under the cursor?
---------------------------------------------------------------------------
local function MapIDUnderCursor()
	local om = GetOM()
	if om and (om.version or 0) >= 3 and om.IsStitched and om.IsStitched() then
		local u, v = om.CursorPosition()
		if not u then return nil, "OpenMap/off-map" end
		local id = om.MapAt(u, v)
		local x, y
		if id and om.MapFromWorld then x, y = om.MapFromWorld(id, u, v) end
		return id, "OpenMap", x, y
	end
	if WorldMapFrame and WorldMapFrame.GetNormalizedCursorPosition then
		local x, y = WorldMapFrame:GetNormalizedCursorPosition()
		if x and y and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
			local cur = WorldMapFrame:GetMapID()
			local info = cur and C_Map.GetMapInfoAtPosition(cur, x, y)
			if info and info.mapID and info.mapID ~= cur then return info.mapID, "Blizzard" end   -- continent view: zone under cursor
			local cinfo = cur and C_Map.GetMapInfo(cur)
			if cinfo and (cinfo.mapType or 0) >= 3 then return cur, "Blizzard", x, y end          -- zone/city view: zone coordinates
		end
	end
	return nil, "none"
end

local function MouseFocusFrame()
	if GetMouseFoci then local t = GetMouseFoci(); return t and t[1] end
	if GetMouseFocus then return GetMouseFocus() end
end

local function InsideMap(frame)
	local f, guard = frame, 0
	while f and guard < 40 do
		if f == WorldMapFrame then return true end
		f = f.GetParent and f:GetParent(); guard = guard + 1
	end
	return false
end

local function OtherTooltipShowing()
	if not (GameTooltip and GameTooltip:IsShown()) then return false end
	local owner = GameTooltip:GetOwner()
	if not owner then return false end
	local canvas = WorldMapFrame and WorldMapFrame.GetCanvas and WorldMapFrame:GetCanvas()
	-- the map's own surfaces are not "another addon": only yield to pins/icons/other frames
	if owner == WorldMapFrame or owner == canvas or owner == (WorldMapFrame and WorldMapFrame.ScrollContainer) then return false end
	return true
end

local pendingID, pendingSince
local function Tick()
	stats.ticks = stats.ticks + 1
	if db.mode == "off" or not WorldMapFrame or not WorldMapFrame:IsShown() then return HideTip() end
	if db.mode == "alt" and not IsAltKeyDown() then return HideTip() end
	if db.mode == "shift" and not IsShiftKeyDown() then return HideTip() end
	if db.mode == "ctrl" and not IsControlKeyDown() then return HideTip() end
	if IsMouseButtonDown("LeftButton") then return HideTip() end          -- dragging the map
	local focusFrame = MouseFocusFrame()
	if db.focusCheck then
		if focusFrame and not InsideMap(focusFrame) then return HideTip() end
	end

	local pinID, pinName = DungeonPinUnderCursor(focusFrame)
	if not pinID and db.yield and OtherTooltipShowing() then return HideTip() end

	local mapID, src, x, y = MapIDUnderCursor()
	stats.lastSource = pinID and (src .. "+Pin") or src
	if not mapID and not pinID then pendingID = nil; return HideTip() end
	if not mapID then mapID = WorldMapFrame:GetMapID() or 947 end
	stats.hits = stats.hits + 1; stats.lastMapID = mapID

	local subID, subName
	if pinID then
		subID, subName = pinID, pinName
	else
		subID, subName = SubzoneAt(mapID, x, y)
	end
	local key = mapID .. ":" .. (subID or 0)
	stats.lastSub = subID
	if key ~= pendingID then pendingID = key; pendingSince = GetTime() end
	if not tip:IsShown() and (GetTime() - pendingSince) < db.delay then return end

	if key ~= shownID or db.showCoords then Render(mapID, x, y, subID, subName); shownID = key end
	MoveTip()
	if not tip:IsShown() then tip:Show() end
end

local driver, acc = CreateFrame("Frame"), 0
driver:SetScript("OnUpdate", function(_, dt)
	acc = acc + dt
	if acc < 0.04 then return end
	acc = 0
	local ok, err = pcall(Tick)
	if not ok then stats.lastErr = err; HideTip() end
end)

---------------------------------------------------------------------------
-- OpenMap menu switches (API v4)
---------------------------------------------------------------------------
local function RegisterMenu()
	local om = GetOM()
	if not (om and om.RegisterMenuToggle) then return false end
	local function toggle(id, label, key, onChange)
		pcall(om.RegisterMenuToggle, "WoWBilingualMaps", {
			id = id, label = label, tab = "show", section = "WoW Bilingual Maps",
			get = function() return db[key] and db[key] ~= "off" and true or false end,
			set = function(on) onChange(on) end,
		})
	end
	toggle("wbm_tooltip", L["Bilingual names (hover)"], "mode", function(on) db.mode = on and "always" or "off"; HideTip() end)
	toggle("wbm_subzones", L["Subzone names"], "showSubzones", function(on) db.showSubzones = on; shownID = nil end)
	toggle("wbm_coords", L["Cursor coordinates"], "showCoords", function(on) db.showCoords = on; shownID = nil end)
	toggle("wbm_levels", L["Zone level range"], "showLevels", function(on) db.showLevels = on; shownID = nil end)
	return true
end

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------
local ACCENTS = { ["á"]="a",["à"]="a",["â"]="a",["ã"]="a",["é"]="e",["ê"]="e",["í"]="i",["ó"]="o",["ô"]="o",["õ"]="o",["ú"]="u",["ü"]="u",["ç"]="c",["ñ"]="n" }
local function Norm(str)
	str = (str or ""):lower()
	for k, v in pairs(ACCENTS) do str = str:gsub(k, v) end
	return str
end

local function Find(query)
	query = Norm(query)
	if query == "" then return Print(L["usage: /wbm find <name in any language>"]) end
	local seen, found = {}, 0
	local function try(own, en, tag)
		local key = (en or "") .. "|" .. (own or "")
		if not en or seen[key] then return end
		if Norm(own):find(query, 1, true) or Norm(en):find(query, 1, true) then
			seen[key] = true; found = found + 1
			if found <= 12 then
				local prefix = tag and ("[" .. tag .. "] ") or ""
				Print(("%s%s  =  %s"):format(prefix, own, en))
			end
		end
	end
	for id, en in pairs(WBM.Data.enUS) do try(ClientName(id) or en, en) end
	for own, en in pairs(WBM.NameMap[GetLocale()] or {}) do try(own, en) end
	for loc, pack in pairs(WBM.Data) do
		if loc ~= "enUS" then
			for id, name in pairs(pack) do
				local en = WBM.Data.enUS[id]
				if en then try(name, en, ShortTag(loc)) end
			end
		end
	end
	if found == 0 then Print(L["nothing found for '%s'"]:format(query)) end
end

local function Say()
	local id = C_Map.GetBestMapForUnit("player")
	local name = id and EnglishName(id, (ClientName(id)))
	if not name then return Print(L["no English name for your zone yet (/wbm scan)"]) end
	local pos = C_Map.GetPlayerMapPosition(id, "player")
	-- text meant for other players is never translated into the client language
	local text = ("I'm in %s"):format(name)
	if pos and pos.x and pos.x > 0 then text = text .. (" (%d, %d)"):format(pos.x * 100, pos.y * 100) end
	ChatFrame_OpenChat("/s " .. text)
end

local function Scan(all)
	local total, ok, bad, seenIDs = 0, 0, {}, {}
	local checkLoc = WBM.GetActiveLangs()[1] or "enUS"
	for _, cid in ipairs({ 947, 1414, 1415 }) do
		local kids = C_Map.GetMapChildrenInfo(cid, nil, true)
		for _, c in ipairs(kids or {}) do
			if not seenIDs[c.mapID] then
				seenIDs[c.mapID] = true
				total = total + 1
				local tr = NameInLang(checkLoc, c.mapID, c.name)
				if tr then
					ok = ok + 1
					if all then Print(("[%d] %s -> %s"):format(c.mapID, c.name, tr)) end
				else
					bad[#bad + 1] = ("[%d] %s"):format(c.mapID, c.name)
				end
			end
		end
	end
	Print(("scan (%s): %d maps found, %d translated, %d missing"):format(checkLoc, total, ok, #bad))
	for _, b in ipairs(bad) do Print("  missing: " .. b) end
end

local function Probe()
	local function has(v) return v and "yes" or "NO" end
	Print("C_MapExplorationInfo.GetExploredAreaIDsAtPosition: " .. has(C_MapExplorationInfo and C_MapExplorationInfo.GetExploredAreaIDsAtPosition))
	Print("C_Map.GetAreaInfo: " .. has(C_Map and C_Map.GetAreaInfo))
	Print("C_AreaPoiInfo.GetAreaPOIForMap: " .. has(C_AreaPoiInfo and C_AreaPoiInfo.GetAreaPOIForMap))
	local mapID, src, x, y = MapIDUnderCursor()
	if not (mapID and x and y) then
		return Print("Open the world map, keep the mouse over a zone (OpenMap stitched) and run /wbm probe again.")
	end
	Print(("under cursor: mapID=%d (%s) x=%.3f y=%.3f"):format(mapID, tostring(ClientName(mapID)), x, y))
	local api = C_MapExplorationInfo and C_MapExplorationInfo.GetExploredAreaIDsAtPosition
	if api then
		local pos = CreateVector2D and CreateVector2D(x, y) or { x = x, y = y, GetXY = function(s) return s.x, s.y end }
		local ok, ids = pcall(api, mapID, pos)
		if not ok then Print("  call failed: " .. tostring(ids))
		elseif type(ids) ~= "table" or #ids == 0 then Print("  no explored area at this point (try an explored spot)")
		else
			for _, id in ipairs(ids) do
				Print(("  area %d  client=%s  EN=%s"):format(id, tostring(C_Map.GetAreaInfo and C_Map.GetAreaInfo(id)), tostring(WBM.Subzones.enUS[id])))
			end
		end
	end
	if C_AreaPoiInfo and C_AreaPoiInfo.GetAreaPOIForMap then
		local ok, pois = pcall(C_AreaPoiInfo.GetAreaPOIForMap, mapID)
		Print("  area POIs on this map: " .. (ok and type(pois) == "table" and #pois or "error"))
	end
	Print("  last subzone error: " .. tostring(stats.subErr))
end

local function Debug()
	local om = GetOM()
	Print(("v%s  interface=%s  client=%s"):format(WBM.version, tostring((select(4, GetBuildInfo()))), GetLocale()))
	Print("OpenMapAPI: " .. (om and ("major " .. om.major .. ", version " .. tostring(om.version)) or "NOT FOUND"))
	if om then Print("IsStitched: " .. tostring(om.IsStitched and om.IsStitched())) end
	Print("WorldMapFrame shown: " .. tostring(WorldMapFrame and WorldMapFrame:IsShown()))
	local packs = {}
	for loc, pack in pairs(WBM.Data) do local c = 0; for _ in pairs(pack) do c = c + 1 end; packs[#packs + 1] = loc .. "=" .. c end
	table.sort(packs)
	Print(("mode=%s langs=[%s] swap=%s tags=%s"):format(db.mode, table.concat(WBM.GetActiveLangs(), ","), tostring(db.swap), tostring(db.showLangTags)))
	Print("packs: " .. table.concat(packs, ", "))
	Print(("ticks=%d hits=%d source=%s lastMapID=%s"):format(stats.ticks, stats.hits, stats.lastSource, tostring(stats.lastMapID)))
	local f = MouseFocusFrame()
	Print(("mouse focus: %s (inside map: %s)"):format(f and (f:GetName() or f:GetObjectType()) or "nil", tostring(f and InsideMap(f))))
	local gt = GameTooltip and GameTooltip:IsShown()
	local own = gt and GameTooltip:GetOwner()
	Print(("GameTooltip shown: %s owner: %s"):format(tostring(gt), own and (own:GetName() or own:GetObjectType()) or "nil"))
	if om and om.IsStitched and om.IsStitched() and om.CursorPosition then
		local u, v = om.CursorPosition(); Print("cursor u,v = " .. tostring(u) .. ", " .. tostring(v))
	end
	Print(("subzones=%s lastSub=%s subErr=%s optionsErr=%s minimapErr=%s"):format(tostring(db.showSubzones), tostring(stats.lastSub), tostring(stats.subErr), tostring(stats.optErr), tostring(stats.miniErr)))
	Print("last error: " .. tostring(stats.lastErr))
end

local function Export()
	local out = { locale = GetLocale(), build = (select(4, GetBuildInfo())), maps = {}, areas = {} }
	local nm, na, ids = 0, 0, {}
	for id in pairs(WBM.Data.enUS) do
		local n = ClientName(id); if n and n ~= "" then out.maps[id] = n; nm = nm + 1 end
	end
	for id in pairs(WBM.Subzones.enUS) do ids[id] = true end
	for id in pairs((db.missingLog and db.missingLog.areas) or {}) do ids[id] = true end
	for id in pairs(ids) do
		local n = C_Map.GetAreaInfo and C_Map.GetAreaInfo(id); if n and n ~= "" then out.areas[id] = n; na = na + 1 end
	end
	-- areas this client knows that our table does not (e.g. the new WoW Forever zones): scan the ID range
	out.newAreas = {}
	local nn = 0
	if C_Map.GetAreaInfo then
		for id = 1, 20000 do
			if not WBM.Subzones.enUS[id] then
				local ok, n = pcall(C_Map.GetAreaInfo, id)
				if ok and n and n ~= "" then out.newAreas[id] = n; nn = nn + 1 end
			end
		end
	end
	db.exports = db.exports or {}
	db.exports[out.locale] = out      -- one slot per game language: exporting again in another language keeps the others
	db.export = out                   -- latest one (older tools read this)
	Print(("export: %d maps + %d areas (+%d new) in %s saved. Type /reload, then send the file WTF/Account/<ACCOUNT>/SavedVariables/WoWBilingualMaps.lua"):format(nm, na, nn, out.locale))
end

local VALID_MODES = { always = true, alt = true, shift = true, ctrl = true, off = true }
local function Flag(key, label, arg)
	if arg == "on" then db[key] = true elseif arg == "off" then db[key] = false else db[key] = not db[key] end
	shownID = nil; Print(label .. ": " .. tostring(db[key]))
end

SLASH_WBM1 = "/wbm"
SlashCmdList["WBM"] = function(msg)
	local cmd, arg = (msg or ""):match("^(%S*)%s*(.-)$"); cmd = cmd:lower(); local a = arg:lower()
	if cmd == "debug" then
		if a == "live" then db.debugLive = not db.debugLive; Print("debug live: " .. tostring(db.debugLive)) else Debug() end
	elseif cmd == "mode" then
		if VALID_MODES[a] then db.mode = a; HideTip(); Print("mode: " .. a) else Print("/wbm mode always | alt | shift | ctrl | off") end
	elseif cmd == "toggle" then db.mode = (db.mode == "off") and "always" or "off"; HideTip(); Print("mode: " .. db.mode)
	elseif cmd == "lang" then
		if arg == "" then
			local l = {}; for k in pairs(WBM.Data) do l[#l + 1] = k end; table.sort(l)
			Print("active: [" .. table.concat(WBM.GetActiveLangs(), ", ") .. "]  |  available: " .. table.concat(l, ", "))
			Print("usage: /wbm lang <pack> (sets single)  or  /wbm lang +<pack> (toggles extra language)")
		elseif arg:sub(1, 1) == "+" then
			local loc = arg:sub(2)
			if WBM.Data[loc] then
				local on = WBM.ToggleLang(loc); shownID = nil
				Print(loc .. ": " .. (on and "ON" or "OFF") .. " -> [" .. table.concat(WBM.GetActiveLangs(), ", ") .. "]")
			else Print("unknown pack: " .. loc) end
		elseif WBM.Data[arg] then
			WBM.SetSingleLang(arg); shownID = nil; Print("active language: " .. arg)
		else
			local l = {}; for k in pairs(WBM.Data) do l[#l + 1] = k end; table.sort(l)
			Print("packs: " .. table.concat(l, ", "))
		end
	elseif cmd == "tags" then Flag("showLangTags", "language tags", a)
	elseif cmd == "swap" then Flag("swap", "swap", a)
	elseif cmd == "subzones" then Flag("showSubzones", "subzones", a)
	elseif cmd == "probe" then Probe()
	elseif cmd == "export" then Export()
	elseif cmd == "minimap" then Flag("showMinimapButton", "minimap button", a); if WBM.UpdateMinimapButton then WBM.UpdateMinimapButton() end
	elseif cmd == "config" or cmd == "options" then
		if WBM.OpenOptions then WBM.OpenOptions() else Print("options panel not available") end
	elseif cmd == "coords" then Flag("showCoords", "coordinates", a)
	elseif cmd == "levels" then Flag("showLevels", "level range", a)
	elseif cmd == "continent" then Flag("showContinent", "continent", a)
	elseif cmd == "same" then Flag("hideIfSame", "hide identical names", a)
	elseif cmd == "yield" then Flag("yield", "yield to other tooltips", a)
	elseif cmd == "focus" then Flag("focusCheck", "mouse-focus check", a)
	elseif cmd == "scale" then
		local n = tonumber(arg); if n and n >= 0.6 and n <= 2 then db.scale = n; shownID = nil; Print("scale: " .. n) else Print("/wbm scale 0.6-2.0") end
	elseif cmd == "delay" then
		local n = tonumber(arg); if n and n >= 0 and n <= 1 then db.delay = n; Print("delay: " .. n) else Print("/wbm delay 0-1 (seconds)") end
	elseif cmd == "find" then Find(arg)
	elseif cmd == "say" then Say()
	elseif cmd == "scan" then Scan(a == "all")
	elseif cmd == "missing" then
		local any; for id, own in pairs(missing) do any = true; Print(("no translation [%d] = "%s""):format(id, own)) end
		for id, own in pairs(missingSub) do any = true; Print(("no English name for area [%d] = "%s""):format(id, own)) end
		if not any then Print("nothing untranslated seen yet")
		else Print("(also saved in the SavedVariables file; send it to the author or use /wbm export)") end
	elseif cmd == "here" then
		local id = C_Map.GetBestMapForUnit("player"); local pos = id and C_Map.GetPlayerMapPosition(id, "player")
		Print(("mapID=%s x=%.3f y=%.3f subzone=%s"):format(tostring(id), pos and pos.x or 0, pos and pos.y or 0, GetSubZoneText() or ""))
	elseif cmd == "reset" then
		for k, v in pairs(DEFAULTS) do
			if type(v) == "table" then
				db[k] = {}; for ik, iv in pairs(v) do db[k][ik] = iv end
			else
				db[k] = v
			end
		end
		HideTip(); Print("settings reset")
	else
		Print("/wbm mode <always|alt|shift|ctrl|off> | lang [+pack] | tags | swap | coords | levels | continent | same | scale | delay")
		Print("/wbm config | minimap | subzones | find <name> | say | scan [all] | export | probe | debug [live] | missing | here | reset")
	end
end

---------------------------------------------------------------------------
-- Init (OpenMap may load after us: retry the menu registration a few times)
---------------------------------------------------------------------------
local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function()
	WoWBilingualMapsDB = WoWBilingualMapsDB or {}
	db = WoWBilingualMapsDB
	for k, v in pairs(DEFAULTS) do
		if db[k] == nil then
			if type(v) == "table" then
				db[k] = {}; for ik, iv in pairs(v) do db[k][ik] = iv end
			else
				db[k] = v
			end
		end
	end
	-- settings migration: 0.7.1 turned the mouse-focus check on by default
	if (db.dbVersion or 0) < 2 then db.focusCheck = true; db.dbVersion = 2 end
	-- settings migration: 1.0.0 migrated single db.secondary string to db.secondaryLangs list
	if (db.dbVersion or 0) < 3 then
		if db.secondary and db.secondary ~= "" then
			db.secondaryLangs = { db.secondary }
		else
			db.secondaryLangs = { "enUS" }
		end
		db.dbVersion = 3
	end
	-- settings migration: 1.0.2 shows identical names by default (Zul'Farrak, Durotar, etc.)
	if (db.dbVersion or 0) < 4 then
		db.hideIfSame = false
		db.dbVersion = 4
	end
	WBM.db = db
	WBM.Refresh = function() shownID = nil; HideTip(); if WBM.UpdateMinimapButton then WBM.UpdateMinimapButton() end; if WBM.RefreshOptions then WBM.RefreshOptions() end end
	if WBM.InitOptions then local ok, err = pcall(WBM.InitOptions); if not ok then stats.optErr = tostring(err) end end
	if WBM.InitMinimapButton then local ok, err = pcall(WBM.InitMinimapButton); if not ok then stats.miniErr = tostring(err) end end
	local tries = 0
	local function try() tries = tries + 1; if RegisterMenu() or tries >= 10 then return end; C_Timer.After(1, try) end
	try()
	-- delayed: the chat frame may not be ready yet at PLAYER_LOGIN
	if C_Timer and C_Timer.After then C_Timer.After(3, function() Print(L["loaded. /wbm for help"]) end)
	else Print(L["loaded. /wbm for help"]) end
end)
