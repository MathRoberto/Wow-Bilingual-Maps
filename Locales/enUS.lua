-- English names by uiMapID (the "second language" pack) + the addon's own UI strings.
-- To add a language pack: copy this file to Locales/<locale>.lua, change the pack key and translate the values.
-- The name in the player's own client language ALWAYS comes from the game (C_Map.GetMapInfo), never from here.
local _, WBM = ...
WBM.L = WBM.L or setmetatable({}, { __index = function(_, k) return k end })
WBM.Data = WBM.Data or {}
WBM.NameMap = WBM.NameMap or {}   -- NameMap[clientLocale][clientName] = English name (safety net if uiMapIDs differ)
WBM.PackLabels = WBM.PackLabels or {}
WBM.PackLabels.enUS = "English"
WBM.LocaleLabels = {
	enUS = "English (US)", enGB = "English (UK)", ptBR = "Portugu\195\170s (Brasil)", ptPT = "Portugu\195\170s (Portugal)",
	esES = "Espa\195\177ol (Espa\195\177a)", esMX = "Espa\195\177ol (Latinoam\195\169rica)", deDE = "Deutsch", frFR = "Fran\195\167ais",
	itIT = "Italiano", ruRU = "\208\160\209\131\209\129\209\129\208\186\208\184\208\185", koKR = "\237\149\156\234\181\173\236\150\180",
	zhCN = "\231\174\128\228\189\147\228\184\173\230\150\135", zhTW = "\231\185\129\233\171\148\228\184\173\230\150\135",
}

WBM.Data.enUS = {
	[947]  = "Azeroth",
	[1414] = "Kalimdor",
	[1415] = "Eastern Kingdoms",

	-- Kalimdor
	[1411] = "Durotar", [1412] = "Mulgore", [1413] = "The Barrens", [1438] = "Teldrassil",
	[1439] = "Darkshore", [1440] = "Ashenvale", [1441] = "Thousand Needles",
	[1442] = "Stonetalon Mountains", [1443] = "Desolace", [1444] = "Feralas",
	[1445] = "Dustwallow Marsh", [1446] = "Tanaris", [1447] = "Azshara", [1448] = "Felwood",
	[1449] = "Un'Goro Crater", [1450] = "Moonglade", [1451] = "Silithus", [1452] = "Winterspring",

	-- Eastern Kingdoms
	[1416] = "Alterac Mountains", [1417] = "Arathi Highlands", [1418] = "Badlands",
	[1419] = "Blasted Lands", [1420] = "Tirisfal Glades", [1421] = "Silverpine Forest",
	[1422] = "Western Plaguelands", [1423] = "Eastern Plaguelands", [1424] = "Hillsbrad Foothills",
	[1425] = "The Hinterlands", [1426] = "Dun Morogh", [1427] = "Searing Gorge",
	[1428] = "Burning Steppes", [1429] = "Elwynn Forest", [1430] = "Deadwind Pass",
	[1431] = "Duskwood", [1432] = "Loch Modan", [1433] = "Redridge Mountains",
	[1434] = "Stranglethorn Vale", [1435] = "Swamp of Sorrows", [1436] = "Westfall", [1437] = "Wetlands",

	-- Cities
	[1453] = "Stormwind City", [1454] = "Orgrimmar", [1455] = "Ironforge",
	[1456] = "Thunder Bluff", [1457] = "Darnassus", [1458] = "Undercity",

	-- WoW Forever additions (IDs confirmed against the Forever map list)
	[2482] = "Mount Hyjal",     -- Kalimdor
	[2652] = "Shen'dralas",     -- Kalimdor
	[2548] = "Riverglades",     -- Eastern Kingdoms
	[2524] = "Darkspear Islands",
	[2521] = "Zephras Isle",

	-- Battlegrounds
	[1459] = "Alterac Valley", [1460] = "Warsong Gulch", [1461] = "Arathi Basin",
}
