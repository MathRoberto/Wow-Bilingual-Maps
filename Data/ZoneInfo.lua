-- Optional hover info. Keyed by ENGLISH zone name so it works regardless of uiMapIDs or client language.
-- Classic Era standard level ranges; custom servers may differ.
local _, WBM = ...
WBM.ZoneLevels = {
	["Durotar"]={1,10}, ["Mulgore"]={1,10}, ["The Barrens"]={10,25}, ["Teldrassil"]={1,10},
	["Darkshore"]={10,20}, ["Ashenvale"]={18,30}, ["Thousand Needles"]={25,35},
	["Stonetalon Mountains"]={15,27}, ["Desolace"]={30,40}, ["Feralas"]={40,50},
	["Dustwallow Marsh"]={35,45}, ["Tanaris"]={40,50}, ["Azshara"]={45,55}, ["Felwood"]={48,55},
	["Un'Goro Crater"]={48,55}, ["Moonglade"]={55,60}, ["Silithus"]={55,60}, ["Winterspring"]={53,60},
	["Alterac Mountains"]={30,40}, ["Arathi Highlands"]={30,40}, ["Badlands"]={35,45},
	["Blasted Lands"]={45,55}, ["Tirisfal Glades"]={1,10}, ["Silverpine Forest"]={10,20},
	["Western Plaguelands"]={51,58}, ["Eastern Plaguelands"]={53,60}, ["Hillsbrad Foothills"]={20,30},
	["The Hinterlands"]={40,50}, ["Dun Morogh"]={1,10}, ["Searing Gorge"]={43,50},
	["Burning Steppes"]={50,58}, ["Elwynn Forest"]={1,10}, ["Deadwind Pass"]={55,60},
	["Duskwood"]={18,30}, ["Loch Modan"]={10,20}, ["Redridge Mountains"]={15,25},
	["Stranglethorn Vale"]={30,45}, ["Swamp of Sorrows"]={35,45}, ["Westfall"]={10,20}, ["Wetlands"]={20,30},
}
