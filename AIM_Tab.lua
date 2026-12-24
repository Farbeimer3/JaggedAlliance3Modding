-- Teil 1
local CurrentModPath = CurrentModPath

local function BuildLoadoutOrderData()
	local map = {}
	local groupMap = {}
	local list = rawget(_G, "LoadoutCustomOrderList")
	if type(list) ~= "table" then
		local modDef = Mods and Mods.AIM_Uebersicht_Tab
		local base = CurrentModPath or (modDef and modDef.content_path) or ""
		if base ~= "" and not base:match("[/\\]$") then
			base = base .. "/"
		end
		if dofile and base ~= "" then
			local ok, res = pcall(dofile, base .. "Code/LoadoutOrder.lua")
			if not ok or type(res) ~= "table" then
				ok, res = pcall(dofile, base .. "LoadoutOrder.lua")
			end
			list = rawget(_G, "LoadoutCustomOrderList") or (ok and res)
		end
	end
	if type(list) ~= "table" then
		return map, groupMap
	end

	local curGroup
	local idx = 0
	for _, item in ipairs(list) do
		if type(item) == "table" and item.group then
			curGroup = tostring(item.group):gsub("^%s+", ""):gsub("%s+$", "")
			if curGroup:lower():sub(1, 7) == "aimtab_" then
				curGroup = "aimtab_" .. curGroup:sub(8):lower()
			else
				curGroup = curGroup:lower()
			end
		elseif type(item) == "string" then

			idx = idx + 1
			local key = item:gsub("^%s+", ""):gsub("%s+$", ""):lower()
			if key ~= "" then
				if not map[key] then map[key] = idx end
				if curGroup and not groupMap[key] then groupMap[key] = curGroup end
			end
		end
	end

	return map, groupMap
end


local LoadoutCustomOrder, LoadoutCustomGroup = BuildLoadoutOrderData()

local function GetLoadoutCustomRank(entry)
	if not entry then return 999999 end
	if not next(LoadoutCustomOrder) then
		LoadoutCustomOrder, LoadoutCustomGroup = BuildLoadoutOrderData()
	end
	local idKey = tostring(entry.id or ""):gsub("^%s+", ""):gsub("%s+$", ""):lower()
	local baseName = tostring(entry.baseName or entry.name or ""):gsub("^%s+", ""):gsub("%s+$", ""):lower()
	return LoadoutCustomOrder[idKey] or LoadoutCustomOrder[baseName] or 999999
end

local function GetLoadoutCustomGroup(idStr, baseName)
	if not next(LoadoutCustomOrder) then
		LoadoutCustomOrder, LoadoutCustomGroup = BuildLoadoutOrderData()
	end
	local idKey = tostring(idStr or ""):gsub("^%s+", ""):gsub("%s+$", ""):lower()
	local baseKey = tostring(baseName or ""):gsub("^%s+", ""):gsub("%s+$", ""):lower()
	return LoadoutCustomGroup[idKey] or LoadoutCustomGroup[baseKey]
end






local SessionAIMSheetState = SessionAIMSheetState or {
	sortKey = "name",
	sortAsc = true,
	textSearchQueries = { name = "", perks = "", relations = "" },
	salaryMode = "daily_disc",
	statMode = "current",
	perksLayoutMode = "inline",
	perkGroupFilters = nil,
	statFilters = {},
	perkSearchInTitle = true,
	perkSearchInDesc = false,
	loadoutLayoutMode = "inline",
	loadoutGroupFilters = nil,
	loadoutSearchInTitle = true,
	loadoutSearchInDesc = false,
	activeFilters = nil,
	scrollX = 0,
	scrollY = 0,
	colWidths = {},
}

local function GetSavedAIMSheetState()
	return SessionAIMSheetState
end

local origGetAIMScreenFilters = GetAIMScreenFilters

function GetAIMScreenFilters()
	local filters = origGetAIMScreenFilters()
	if not table.find(filters, "nameString", "excel") then
		local myTeamIdx = table.find(filters, "nameString", "hired") or (#filters + 1)
		table.insert(filters, myTeamIdx, {
			name = T(444444000001, "Spreadsheet"),
			urlName = T(444444000000, "Spreadsheet"),
			nameString = "excel",
			func = function(item) return true end,
			id = #filters + 1,
			icon = "Mod/AIM_Uebersicht_Tab/Images/hf_excel.dds",
		})
		for i, f in ipairs(filters) do
			f.id = i
		end
	end
	return filters
end

local function GetPerkFilterKeyAndGroup(perkObj, isMainTalent)
	if isMainTalent then
		return "talents", 1, 1
	end
	if not perkObj then
		return "tiers", 3, 99
	end
	local g = tostring(perkObj.group or perkObj.Group or "")
	local t = tostring(perkObj.Tier or perkObj.Type or "")
	if g == "Personal" or t == "Personal" or t == "Talent" then
		return "talents", 1, 1
	end
	if g == "Perk-NPC" then
		return "npc", 2, 1
	end
	if t == "Personality" or g == "Personality" then
		return "traits", 2, 2
	end
	if t == "Specialization" or g == "Specialization" then
		return "traits", 2, 3
	end
	if t == "Quirk" or g == "Quirk" then
		return "traits", 2, 4
	end
	if t == "Gold" then
		return "tiers", 3, 1
	end
	if t == "Silver" then
		return "tiers", 3, 2
	end
	if t == "Bronze" then
		return "tiers", 3, 3
	end
	return "tiers", 3, 4
end

local function GetStatMeta(statId, fallbackLabel)
	local preset = Presets and Presets.MercStat and Presets.MercStat.Default and Presets.MercStat.Default[statId]
	local prop = UnitProperties and UnitProperties:GetPropertyMetadata(statId)
	local name = (preset and preset.Name and _InternalTranslate(preset.Name)) or (prop and prop.name and _InternalTranslate(prop.name)) or fallbackLabel
	local help = (preset and preset.Description and _InternalTranslate(preset.Description)) or (prop and prop.help and _InternalTranslate(prop.help)) or ""
	local icon = (preset and preset.Icon) or (prop and prop.icon) or ("UI/Icons/st_" .. string.lower(statId))
	return name, help, icon
end

local function CalcMercSalaryDisplay(preset, mode)
	local base = tonumber(preset.SalaryLv1) or 0
	if base <= 0 then return 0 end
	local med = tonumber(preset.MedicalDeposit) or 0
	if mode == "daily_disc" then
		local d14 = GetMercPrice and GetMercPrice(preset, 14, false)
		if d14 and d14 > 0 then
			if MulDivRound then
				return MulDivRound(d14, 1, 14)
			end
			return math.floor((d14 / 14) + 0.5)
		end
		return math.floor((base * 0.75) + 0.5)
	elseif mode == "7d" then
		local d7 = GetMercPrice and GetMercPrice(preset, 7, true)
		if d7 and d7 > 0 then return d7 end
		return base * 7 + med
	elseif mode == "14d" then
		local d14 = GetMercPrice and GetMercPrice(preset, 14, true)
		if d14 and d14 > 0 then return d14 end
		return math.floor((base * 14 * 0.75) + 0.5) + med
	end
	local d1 = GetMercPrice and GetMercPrice(preset, 1, false)
	if d1 and d1 > 0 then return d1 end
	return base
end

local function GetPerkFlatSortOrder(perkObj, isMainTalent)
	if isMainTalent then return 1 end
	if not perkObj then return 99 end
	local g = tostring(perkObj.group or perkObj.Group or "")
	local t = tostring(perkObj.Tier or perkObj.Type or "")
	if g == "Personal" or g == "Perk-NPC" or t == "Personal" or t == "Talent" then return 1 end
	if t == "Personality" or g == "Personality" then return 2 end
	if t == "Specialization" or g == "Specialization" then return 3 end
	if t == "Quirk" or g == "Quirk" then return 4 end
	if t == "Gold" then return 5 end
	if t == "Silver" then return 6 end
	if t == "Bronze" then return 7 end
	return 8
end

local function CollectAllMercsAndRPCs(useCurrentStats)
	if useCurrentStats == nil then
		useCurrentStats = (GetSavedAIMSheetState().statMode ~= "start")
	end
	local savedSt = GetSavedAIMSheetState()
	local useGroupedPerks = (savedSt.perksLayoutMode == "grouped")
	local pgf = savedSt.perkGroupFilters or {
		talents = true,
		npc = true,
		traits = true,
		tiers = true,
	}
	local useGroupedLoadout = (savedSt.loadoutLayoutMode == "grouped")
	local lgf = savedSt.loadoutGroupFilters or {
		aimtab_weapons = true,
		aimtab_ammo = false,
		aimtab_armor = true,
		aimtab_grenades = true,
		aimtab_combine = true,
		aimtab_tools = true,
		aimtab_medical = true,
		aimtab_skillmags = true,
		aimtab_valuables = true,
		aimtab_sellable_quest = true,
		aimtab_quest = true,
		aimtab_useless = true,
		aimtab_other = true,
	}

	local LoadoutGroupOrder = {
		aimtab_weapons = 1,
		aimtab_ammo = 2,
		aimtab_armor = 3,
		aimtab_grenades = 4,
		aimtab_combine = 5,
		aimtab_tools = 6,
		aimtab_medical = 7,
		aimtab_skillmags = 8,
		aimtab_valuables = 9,
		aimtab_sellable_quest = 10,
		aimtab_quest = 11,
		aimtab_useless = 12,
		aimtab_other = 13,
	}


	local function ClassifyLoadoutItem(itemObj, idHint, baseNameHint)
		if not itemObj then return "aimtab_other", LoadoutGroupOrder.aimtab_other end
		local objCls = tostring(itemObj.object_class or "")
		if IsKindOf(itemObj, "Ammo") or IsKindOf(itemObj, "Ordnance") or objCls == "Ammo" or objCls == "Ordnance" then
			return "aimtab_ammo", LoadoutGroupOrder.aimtab_ammo
		end
		local cls = tostring(itemObj.class or "")
		local idStr = tostring(idHint or itemObj.id or cls)
		local listGroup = GetLoadoutCustomGroup(idStr, baseNameHint)
		if listGroup and listGroup ~= "aimtab_ammo" and LoadoutGroupOrder[listGroup] then
			return listGroup, LoadoutGroupOrder[listGroup]
		end
		local grp = tostring(itemObj.group or itemObj.Group or "")
		local slot = tostring(itemObj.Slot or "")
		if IsKindOf(itemObj, "Grenade") or grp:find("Grenade", 1, true) or cls:find("Grenade", 1, true) then
			return "aimtab_grenades", LoadoutGroupOrder.aimtab_grenades
		end
		if IsKindOf(itemObj, "BaseWeapon") or IsKindOf(itemObj, "Firearm") or IsKindOf(itemObj, "MeleeWeapon") or IsKindOf(itemObj, "HeavyWeapon") or IsKindOf(itemObj, "WeaponComponent") or grp:find("Weapon", 1, true) or grp:find("Firearm", 1, true) or grp:find("Melee", 1, true) or slot == "Handheld A" or slot == "Handheld B" then
			return "aimtab_weapons", LoadoutGroupOrder.aimtab_weapons
		end
		if IsKindOf(itemObj, "Armor") or objCls == "Armor" then
			return "aimtab_armor", LoadoutGroupOrder.aimtab_armor
		end
		if IsKindOf(itemObj, "ToolItem") or IsKindOf(itemObj, "Crowbar") or IsKindOf(itemObj, "Lockpick") or IsKindOf(itemObj, "Wirecutter") or grp:find("Tool", 1, true) then
			return "aimtab_tools", LoadoutGroupOrder.aimtab_tools
		end
		if IsKindOf(itemObj, "Medicine") or IsKindOf(itemObj, "Medkit") or IsKindOf(itemObj, "FirstAidKit") or grp:find("Med", 1, true) then
			return "aimtab_medical", LoadoutGroupOrder.aimtab_medical
		end
		return "aimtab_other", LoadoutGroupOrder.aimtab_other
	end







	local list = {}
	local larryNormal = gv_UnitData and gv_UnitData["Larry"]
	local larryClean = gv_UnitData and gv_UnitData["Larry_Clean"]
	local larryNormalHired = larryNormal and larryNormal.HireStatus == "Hired"
	local larryCleanHired = larryClean and larryClean.HireStatus == "Hired"

	ForEachPreset("UnitDataCompositeDef", function(preset)

		local isImp = preset.group == "IMP" or preset.Affiliation == "IMP" or tostring(preset.id or ""):find("^IMP_")
		local liveUnit = gv_UnitData and gv_UnitData[preset.id]
		local skipInactiveLarry = false
		if useCurrentStats then
			if preset.id == "Larry" and larryCleanHired and not larryNormalHired then
				skipInactiveLarry = true
			elseif preset.id == "Larry_Clean" and larryNormalHired and not larryCleanHired then
				skipInactiveLarry = true
			end
		end
		local pid = tostring(preset.id or "")
		local isDummy = pid:find("Dummy", 1, true) or pid:find("Test", 1, true)
		local hasStatsOrPerks = ((tonumber(preset.Marksmanship) or 0) > 0 or (tonumber(preset.Agility) or 0) > 0 or (tonumber(preset.Strength) or 0) > 0 or (tonumber(preset.Health) or 0) > 0 or (preset.Talent ~= nil and preset.Talent ~= "") or (#(preset.StartingPerks or {}) > 0))
		local isMercPool = (preset.Affiliation == "AIM" or preset.Affiliation == "Secret" or preset.Affiliation == "Other" or preset.is_merc or preset.SalaryLv1 or preset.Tier or (liveUnit and (liveUnit.Affiliation == "AIM" or liveUnit.Affiliation == "Secret" or liveUnit.is_merc or liveUnit.SalaryLv1)))
		local isValidCharacter = (not isDummy) and hasStatsOrPerks and (preset.Name ~= nil and preset.Name ~= "")
		if not skipInactiveLarry and (not isImp or (liveUnit and liveUnit.HireStatus ~= "Dead" and (liveUnit.HireStatus == "Hired" or liveUnit.Affiliation == "AIM"))) and isValidCharacter then



			local src = (useCurrentStats and liveUnit) or (isImp and liveUnit) or preset
			local perksData = {}
			local perkNames = {}
			local rawPerks = {}
			local seen = {}
			local talentId = src.Talent or preset.Talent
			if talentId and talentId ~= "" then
				table.insert(rawPerks, talentId)
				seen[talentId] = true
			end
			if useCurrentStats and liveUnit and liveUnit.StatusEffects and next(liveUnit.StatusEffects) then
				for perkId, val in pairs(liveUnit.StatusEffects) do
					if val and not seen[perkId] and CharacterEffectDefs and CharacterEffectDefs[perkId] then
						local def = CharacterEffectDefs[perkId]
						local g = tostring(def.group or def.Group or "")
						local t = tostring(def.Tier or def.Type or "")
						if g == "Personal" or g == "Perk-NPC" or g == "Personality" or g == "Specialization" or g == "Quirk" or t == "Personal" or t == "Talent" or t == "Personality" or t == "Specialization" or t == "Quirk" or t == "Gold" or t == "Silver" or t == "Bronze" then
							table.insert(rawPerks, perkId)
							seen[perkId] = true
						end
					end
				end
			else
				for _, perkId in ipairs(src.StartingPerks or preset.StartingPerks or {}) do
					if not seen[perkId] then
						table.insert(rawPerks, perkId)
						seen[perkId] = true
					end
				end
			end

			if useGroupedPerks then
				local slot1 = {}
				local slot2 = {}
				local slot3 = {}
				for idx, perkId in ipairs(rawPerks) do
					local perkObj = CharacterEffectDefs and CharacterEffectDefs[perkId]
					local isMain = (talentId ~= nil and talentId ~= "" and perkId == talentId)
					local fKey, grp, rnk = GetPerkFilterKeyAndGroup(perkObj, isMain)
					if pgf[fKey] then
						local entry = {
							id = perkId,
							obj = perkObj,
							rank = rnk,
							idx = idx,
						}
						if grp == 1 then
							table.insert(slot1, entry)
						elseif grp == 2 then
							table.insert(slot2, entry)
						else
							table.insert(slot3, entry)
						end
					end
				end

				local function SortGroup(tbl)
					table.sort(tbl, function(a, b)
						if a.rank == b.rank then
							return tostring(a.id) < tostring(b.id)
						end
						return a.rank < b.rank
					end)
				end
				SortGroup(slot1)
				SortGroup(slot2)
				SortGroup(slot3)






-- Teil 2







				local function ConvertGroup(tbl)
					local out = {}
					for _, item in ipairs(tbl) do
						local perkObj = item.obj
						local dispName = perkObj and perkObj.DisplayName and _InternalTranslate(perkObj.DisplayName) or tostring(item.id)
						local descT = perkObj and perkObj.Description and T{perkObj.Description, perkObj} or Untranslated("")
						local iconPath = perkObj and perkObj.Icon or ""
						local descPlain = ""
						if perkObj and perkObj.Description then
							local rawDesc = _InternalTranslate(descT) or ""
							rawDesc = rawDesc:gsub("<[^>]+>", " ")
							rawDesc = rawDesc:gsub("%s+", " ")
							descPlain = rawDesc
						end
						table.insert(out, {
							id = item.id,
							name = dispName,
							descT = descT,
							descPlain = descPlain,
							icon = iconPath,
						})

						table.insert(perkNames, dispName)

					end
					return out
				end

				local g1 = pgf.talents and ConvertGroup(slot1) or nil
				local g2 = (pgf.npc or pgf.traits) and ConvertGroup(slot2) or nil
				local g3 = pgf.tiers and ConvertGroup(slot3) or nil
				table.insert(perksData, { isGroupedRow = true, g1 = g1, g2 = g2, g3 = g3 })

			else
				local indexed = {}
				for idx, perkId in ipairs(rawPerks) do
					local perkObj = CharacterEffectDefs and CharacterEffectDefs[perkId]
					local isMain = (talentId ~= nil and talentId ~= "" and perkId == talentId)
					local fKey = GetPerkFilterKeyAndGroup(perkObj, isMain)
					if pgf[fKey] then
						table.insert(indexed, {
							id = perkId,
							obj = perkObj,
							order = GetPerkFlatSortOrder(perkObj, isMain),
							idx = idx,
						})
					end
				end

				table.sort(indexed, function(a, b)
					if a.order == b.order then
						return tostring(a.id) < tostring(b.id)
					end
					return a.order < b.order
				end)

				for _, item in ipairs(indexed) do

					local perkObj = item.obj
					local dispName = perkObj and perkObj.DisplayName and _InternalTranslate(perkObj.DisplayName) or tostring(item.id)
					local descT = perkObj and perkObj.Description and T{perkObj.Description, perkObj} or Untranslated("")
					local iconPath = perkObj and perkObj.Icon or ""
					local descPlain = ""
					if perkObj and perkObj.Description then
						local rawDesc = _InternalTranslate(descT) or ""
						rawDesc = rawDesc:gsub("<[^>]+>", " ")
						rawDesc = rawDesc:gsub("%s+", " ")
						descPlain = rawDesc
					end
					table.insert(perksData, {
						id = item.id,
						name = dispName,
						descT = descT,
						descPlain = descPlain,
						icon = iconPath,
					})

					table.insert(perkNames, dispName)

				end
			end

			local likesList = {}
			for _, id in ipairs(src.Likes or preset.Likes or {}) do table.insert(likesList, tostring(id)) end
			for _, id in ipairs(src.Dislikes or preset.Dislikes or {}) do table.insert(likesList, "-" .. tostring(id)) end

			local rawName = src.Nick or src.Name or preset.Nick or preset.Name or preset.id
			local displayName = IsT(rawName) and _InternalTranslate(rawName) or tostring(rawName)

			local isHired = (liveUnit and liveUnit.HireStatus == "Hired") and true or false
			local rawAff = (useCurrentStats and liveUnit and liveUnit.Affiliation) or preset.Affiliation or (liveUnit and liveUnit.Affiliation) or "RPC"
			local pidLow = tostring(preset.id or ""):lower()
			local nameLow = tostring(displayName or ""):lower()
			local grpLow = tostring(preset.group or preset.Group or ""):lower()
			local spcLow = tostring(preset.species or ""):lower()

			local isDirtyHenry = pidLow:find("dirtyhenry", 1, true) or pidLow:find("dirty_henry", 1, true) or nameLow:find("dirty henry", 1, true)
			local isKingChicken = pidLow:find("kingchicken", 1, true) or pidLow:find("king_chicken", 1, true) or nameLow:find("king chicken", 1, true)
			local isGilbert = pidLow:find("gilbert", 1, true) or nameLow:find("gilbert", 1, true)
			local isHandler = pidLow:find("handler", 1, true) or nameLow:find("handler", 1, true)

			local isAnimal = (not isDirtyHenry) and (not isKingChicken) and (not isGilbert) and (not isHandler) and ((spcLow ~= "" and spcLow ~= "human") or grpLow:find("animal", 1, true) or pidLow:find("crocodile", 1, true) or pidLow:find("hyena", 1, true) or pidLow:find("gorilla", 1, true) or pidLow:find("hippo", 1, true) or pidLow:find("hen_", 1, true) or pidLow == "hen" or pidLow:find("chicken", 1, true))
			local isZombie = (rawAff == "Infected" or rawAff == "Monsters") or grpLow:find("infected", 1, true) or pidLow:find("infected", 1, true) or pidLow:find("zombie", 1, true) or nameLow:find("infected", 1, true) or nameLow:find("infiziert", 1, true)
			local isMilitia = (rawAff == "Militia") or grpLow:find("militia", 1, true) or pidLow:find("militia", 1, true) or pidLow == "recruit" or pidLow == "veteran" or pidLow == "elite" or nameLow == "recruit" or nameLow == "veteran" or nameLow == "elite" or nameLow == "rekrut"
			local isSuperSoldier = (rawAff == "SuperSoldiers") or grpLow:find("supersoldier", 1, true) or pidLow:find("supersoldier", 1, true) or pidLow:find("siegfried", 1, true) or nameLow:find("siegfried", 1, true)
			local isRebels = (rawAff == "Rebel" or rawAff == "Rebels") or pidLow:find("bounce", 1, true) or nameLow:find("bounce", 1, true) or pidLow:find("nightclub", 1, true) or pidLow:find("night_club", 1, true) or nameLow:find("night club", 1, true) or nameLow:find("nightclub", 1, true)
			local isMaquis = grpLow:find("maquis", 1, true) or pidLow:find("maquis", 1, true) or pidLow:find("chimurenga", 1, true) or pidLow:find("sebastien", 1, true) or pidLow:find("kalypso", 1, true) or pidLow:find("calypso", 1, true) or pidLow:find("etoile", 1, true) or pidLow:find("mitrailleuse", 1, true) or pidLow:find("pantagruel", 1, true) or grpLow:find("pantagruel", 1, true) or nameLow:find("chimurenga", 1, true) or nameLow:find("sébastien", 1, true) or nameLow:find("sebastien", 1, true) or nameLow:find("kalypso", 1, true) or nameLow:find("calypso", 1, true) or nameLow:find("étoile", 1, true) or nameLow:find("etoile", 1, true) or nameLow:find("mitrailleuse", 1, true) or nameLow:find("maquis", 1, true)
			local isLegion = (rawAff == "Legion") or pidLow:find("marauder", 1, true) or nameLow:find("marauder", 1, true)
			local isGangster = (not isLegion) and ((rawAff == "Thugs") or grpLow:find("thug", 1, true) or pidLow:find("freebooter", 1, true) or nameLow:find("freebooter", 1, true) or pidLow:find("blaubert", 1, true) or nameLow:find("blaubert", 1, true) or pidLow:find("luigi", 1, true) or nameLow:find("luigi", 1, true) or pidLow == "joseph" or nameLow == "joseph" or pidLow:find("cohani", 1, true) or nameLow:find("cohani", 1, true) or pidLow:find("wilma", 1, true) or nameLow:find("wilma", 1, true) or pidLow:find("kayla", 1, true) or nameLow:find("kayla", 1, true) or pidLow:find("trudy", 1, true) or nameLow:find("trudy", 1, true) or pidLow:find("vinnie", 1, true) or nameLow:find("vinnie", 1, true) or pidLow:find("hannah", 1, true) or nameLow:find("hannah", 1, true))
			local isOther = isDirtyHenry or pidLow:find("sanatoriumguard", 1, true) or pidLow:find("sanatorium_guard", 1, true) or nameLow:find("sanatorium guard", 1, true) or pidLow:find("jackhammer", 1, true) or nameLow:find("jackhammer", 1, true) or pidLow:find("graaf", 1, true) or nameLow:find("graaf", 1, true)
			local isCivilian = isGilbert or isKingChicken or pidLow:find("liliane", 1, true) or nameLow:find("liliane", 1, true) or pidLow:find("president", 1, true) or pidLow:find("lafontaine", 1, true) or nameLow:find("president", 1, true) or nameLow:find("präsident", 1, true) or nameLow:find("lafontaine", 1, true)

			local affVal = rawAff
			if isImp then
				affVal = "IMP"
			elseif rawAff == "Secret" then
				affVal = "RPC"
			elseif isAnimal then
				affVal = "Animals"
			elseif isZombie then
				affVal = "Zombies"
			elseif isMilitia then
				affVal = "Militia"
			elseif isSuperSoldier then
				affVal = "SuperSoldiers"
			elseif isRebels then
				affVal = "Rebels"
			elseif isMaquis then
				affVal = "Maquis"
			elseif isLegion or isHandler then
				affVal = "Legion"
			elseif isGangster then
				affVal = "Gangster"
			elseif isOther then
				affVal = "Other"
			elseif isCivilian then
				affVal = "Civilian"
			elseif rawAff == "RPC" and not isMercPool then
				affVal = "Other"
			end





			local tierVal = (useCurrentStats and liveUnit and liveUnit.Tier) or preset.Tier or (liveUnit and liveUnit.Tier) or "-"
			local levelVal = 1
			if useCurrentStats and liveUnit and liveUnit.GetLevel then
				levelVal = tonumber(liveUnit:GetLevel()) or 1
			elseif src and src.GetLevel then
				levelVal = tonumber(src:GetLevel()) or 1
			elseif useCurrentStats and liveUnit and liveUnit.Experience then
				levelVal = CalcLevel and tonumber(CalcLevel(liveUnit.Experience)) or 1
			elseif preset and preset.Experience then
				levelVal = CalcLevel and tonumber(CalcLevel(preset.Experience)) or 1
			end
			local function GetStatVal(propName)
				if useCurrentStats and liveUnit and liveUnit[propName] ~= nil then
					return tonumber(liveUnit[propName]) or 0
				end
				if preset[propName] ~= nil then
					return tonumber(preset[propName]) or 0
				end
				if liveUnit and liveUnit[propName] ~= nil then
					return tonumber(liveUnit[propName]) or 0
				end
				return 0
			end

			local rawItems = {}
			if useCurrentStats and liveUnit and liveUnit.ForEachItem then
				liveUnit:ForEachItem(function(it)
					table.insert(rawItems, it)
				end)
			else
				for _, eq in ipairs(src.Equipment or preset.Equipment or {}) do
					local itemId = type(eq) == "table" and (eq.item or eq[1]) or eq
					local cnt = type(eq) == "table" and (eq.amount or eq.count or eq[2]) or 1
					local def = itemId and InventoryItemDefs and InventoryItemDefs[itemId]
					if def then
						table.insert(rawItems, { _def = def, id = itemId, Amount = cnt })
					end
				end
			end

			local loadoutGroups = {
				aimtab_weapons = {},
				aimtab_ammo = {},
				aimtab_armor = {},
				aimtab_grenades = {},
				aimtab_combine = {},
				aimtab_tools = {},
				aimtab_medical = {},
				aimtab_skillmags = {},
				aimtab_valuables = {},
				aimtab_sellable_quest = {},
				aimtab_quest = {},
				aimtab_useless = {},
				aimtab_other = {},
			}


			local loadoutFlat = {}
			for idx, it in ipairs(rawItems) do
				local def = it._def or (it.class and InventoryItemDefs and InventoryItemDefs[it.class]) or it
				local baseDispName = (it.DisplayName and _InternalTranslate(it.DisplayName)) or (def.DisplayName and _InternalTranslate(def.DisplayName)) or tostring(it.class or it.id or "")
				local itemIdHint = (type(it.class) == "string" and it.class ~= "" and it.class) or it.id or ""
				local catKey, catOrder = ClassifyLoadoutItem(def, itemIdHint, baseDispName)
				if lgf[catKey] then

					local dispName = baseDispName

					local amt = tonumber(it.Amount) or 1
					if amt > 1 then
						dispName = dispName .. " (" .. tostring(amt) .. ")"
					end
					local descCtx = (it._def and def) or it
					local descParts = {}
					local descPlainParts = {}
					local function AppendDescField(field)
						if not field then return end
						local okT, builtT = pcall(function()
							return T{field, descCtx}
						end)
						local okStr, translated = pcall(_InternalTranslate, okT and builtT or field, descCtx)
						if not okStr or type(translated) ~= "string" then
							okStr, translated = pcall(_InternalTranslate, field)
						end
						if okStr and type(translated) == "string" then
							local plain = translated:gsub("<[^>]+>", " "):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
							if plain ~= "" then
								table.insert(descParts, translated)
								table.insert(descPlainParts, plain)
							end
						end
					end

					AppendDescField(it.Description or def.Description)
					AppendDescField(it.AdditionalHint or def.AdditionalHint)
					if #descParts == 0 then
						local rolloverSrc = (not it._def and it) or def
						if rolloverSrc and rolloverSrc.GetRolloverHint then
							local okHint, hintT = pcall(rolloverSrc.GetRolloverHint, rolloverSrc)
							if okHint then
								AppendDescField(hintT)
							end
						end
					end
					if #descParts == 0 then
						local pen = tonumber(it.PenetrationClass or def.PenetrationClass)
						local prot = tonumber(it.DamageReduction or def.DamageReduction)
						local parts = {}
						if pen and pen > 0 then
							table.insert(parts, "Penetration Class: " .. tostring(pen))
						end
						if prot and prot > 0 then
							table.insert(parts, "Damage Reduction: " .. tostring(prot) .. "%")
						end
						if #parts > 0 then
							local fallback = table.concat(parts, "\n")
							table.insert(descParts, fallback)
							table.insert(descPlainParts, fallback:gsub("\n", " "))
						end
					end

					local descRaw = (#descParts > 0) and Untranslated(table.concat(descParts, "\n")) or Untranslated("")
					local descPlain = table.concat(descPlainParts, " ")



					local isLargeItem = (it.LargeItem == true) or (def.LargeItem == true) or (it.IsLargeItem and it:IsLargeItem()) or (def.IsLargeItem and def:IsLargeItem()) or (tonumber(it.InventoryWidth or def.InventoryWidth or it.SlotSize or def.SlotSize) == 2) or IsKindOf(def, "FirearmBase") or IsKindOf(def, "HeavyWeapon") or IsKindOf(def, "AssaultRifle") or IsKindOf(def, "SniperRifle") or IsKindOf(def, "MachineGun") or IsKindOf(def, "Shotgun") or IsKindOf(def, "SubmachineGun")


					local itemSlot = tostring(it.Slot or def.Slot or "")
					local armorSlotOrder = (catKey == "aimtab_armor") and (
						(itemSlot == "Head" and 1)
						or (itemSlot == "Torso" and 2)
						or (itemSlot == "Legs" and 3)
						or 4
					) or 0



					local entry = {
						id = (type(it.class) == "string" and it.class ~= "" and it.class) or it.id or tostring(idx),
						baseName = baseDispName,
						name = dispName,
						descT = descRaw,
						descPlain = descPlain,
						icon = it.Icon or def.Icon or "",
						isLarge = isLargeItem,
						order = catOrder,
						armorSlotOrder = armorSlotOrder,
						idx = idx,
					}




					table.insert(loadoutGroups[catKey], entry)
					table.insert(loadoutFlat, entry)
				end
			end

			local function CompareLoadoutEntries(a, b)
				if a.order ~= b.order then return a.order < b.order end
				if (a.armorSlotOrder or 0) ~= (b.armorSlotOrder or 0) then
					return (a.armorSlotOrder or 0) < (b.armorSlotOrder or 0)
				end
				local ra, rb = GetLoadoutCustomRank(a), GetLoadoutCustomRank(b)
				if ra ~= rb then return ra < rb end
				return a.idx < b.idx
			end

			if useGroupedLoadout and lgf.aimtab_armor then

				local bySlot = { {}, {}, {} }
				local extras = {}
				for _, e in ipairs(loadoutGroups.aimtab_armor or {}) do
					local s = e.armorSlotOrder or 4
					if s >= 1 and s <= 3 then
						table.insert(bySlot[s], e)
					else
						table.insert(extras, e)
					end
				end
				local padded = {}
				for s = 1, 3 do
					table.sort(bySlot[s], CompareLoadoutEntries)
					if #bySlot[s] > 0 then
						for _, e in ipairs(bySlot[s]) do
							table.insert(padded, e)
						end
					else
						table.insert(padded, {
							order = 3,
							armorSlotOrder = s,
							idx = 999900 + s,
							isEmptySlot = true,
						})

					end
				end
				table.sort(extras, CompareLoadoutEntries)
				for _, e in ipairs(extras) do
					table.insert(padded, e)
				end
				loadoutGroups.aimtab_armor = padded
			end


			local loadoutData = {}
			local loadoutSortParts = {}
			local function AppendLoadoutSortItems(tbl)
				for _, e in ipairs(tbl or {}) do
					if not e.isEmptySlot then
						local label = tostring(e.baseName or e.name or ""):gsub("^%s+", ""):gsub("%s+$", ""):lower()
						if label ~= "" then
							table.insert(loadoutSortParts, label)
						end
					end
				end
			end

			local orderedLoadoutKeys = { "aimtab_weapons", "aimtab_ammo", "aimtab_armor", "aimtab_grenades", "aimtab_combine", "aimtab_tools", "aimtab_medical", "aimtab_skillmags", "aimtab_valuables", "aimtab_sellable_quest", "aimtab_quest", "aimtab_useless", "aimtab_other" }
			if useGroupedLoadout then


				for _, grpTbl in pairs(loadoutGroups) do
					table.sort(grpTbl, CompareLoadoutEntries)
				end
				local groupedRow = { isGroupedLoadout = true }
				for _, gk in ipairs(orderedLoadoutKeys) do
					if lgf[gk] then
						AppendLoadoutSortItems(loadoutGroups[gk])
						groupedRow[gk] = loadoutGroups[gk]
					end
				end
				table.insert(loadoutData, groupedRow)
			else

				table.sort(loadoutFlat, CompareLoadoutEntries)
				AppendLoadoutSortItems(loadoutFlat)
				loadoutData = loadoutFlat
			end
			local loadoutSortText = table.concat(loadoutSortParts, "\1")




			local isChimurenga = pidLow:find("chimurenga", 1, true) or nameLow:find("chimurenga", 1, true)
			local isMitrailleuse = pidLow:find("mitrailleuse", 1, true) or nameLow:find("mitrailleuse", 1, true)
			local portraitPath = src.Portrait or preset.Portrait or ""
			if affVal == "Rebels" and not isChimurenga then
				portraitPath = ""
			end

			local nameRollover = ""
			if affVal == "Rebels" and not isMitrailleuse then
				nameRollover = "Randomly changes the name to:\n• José-Stalin\n• Valery-Lenin\n• Charles-Guevara\n• Féfé-Castro\n• Jacob-Tito\n• Charles-Marx\n• Francois-Engels\n• Marcel-Gorbachev\n• Nicolás-Khrushchev\n• Tudor-Zhivkov"
			end


			table.insert(list, {
				id = preset.id,
				preset = src,
				isHired = isHired,
				portrait = portraitPath,
				name = displayName,
				nameRollover = nameRollover,
				type = tostring(affVal),
				tier = tostring(tierVal),
				level = levelVal,
				salary = GetStatVal("SalaryLv1"),
				salary_daily_disc = CalcMercSalaryDisplay(src, "daily_disc"),
				salary_7d = CalcMercSalaryDisplay(src, "7d"),
				salary_14d = CalcMercSalaryDisplay(src, "14d"),
				hlt = GetStatVal("Health"),
				agi = GetStatVal("Agility"),
				dex = GetStatVal("Dexterity"),
				str = GetStatVal("Strength"),
				wis = GetStatVal("Wisdom"),
				ldr = GetStatVal("Leadership"),
				mrk = GetStatVal("Marksmanship"),
				mec = GetStatVal("Mechanical"),
				exp = GetStatVal("Explosives"),
				med = GetStatVal("Medical"),
				perks = table.concat(perkNames, ", "),
				perksData = perksData,
				relations = table.concat(likesList, ", "),
				loadoutData = loadoutData,
				loadoutSortText = loadoutSortText,
				loadoutSortParts = loadoutSortParts,
			})



		end
	end)
	if useGroupedPerks then
		local maxG1 = 0
		local maxG2 = 0
		local maxG3 = 0
		for _, m in ipairs(list) do
			local first = m.perksData and m.perksData[1]
			if first and first.isGroupedRow then
				if pgf.talents and first.g1 and #first.g1 > maxG1 then maxG1 = #first.g1 end
				if (pgf.npc or pgf.traits) and first.g2 and #first.g2 > maxG2 then maxG2 = #first.g2 end
				if pgf.tiers and first.g3 and #first.g3 > maxG3 then maxG3 = #first.g3 end
			end
		end
		for _, m in ipairs(list) do
			local first = m.perksData and m.perksData[1]
			if first and first.isGroupedRow then
				local flat = {}
				if pgf.talents then
					for i = 1, maxG1 do
						table.insert(flat, (first.g1 and first.g1[i]) or { isEmptySlot = true })
					end
				end
				if pgf.npc or pgf.traits then
					for i = 1, maxG2 do
						table.insert(flat, (first.g2 and first.g2[i]) or { isEmptySlot = true })
					end
				end
				if pgf.tiers then
					for i = 1, maxG3 do
						table.insert(flat, (first.g3 and first.g3[i]) or { isEmptySlot = true })
					end
				end
				if #flat == 0 then
					table.insert(flat, { isEmptySlot = true })
				end
				m.perksData = flat
			end
		end
	else
		for _, m in ipairs(list) do
			if not m.perksData or #m.perksData == 0 then
				m.perksData = { { isEmptySlot = true } }
			end
		end
	end

	if useGroupedLoadout then
		local function CountSlots(tbl)
			local s = 0
			for _, it in ipairs(tbl or {}) do
				s = s + (it.isLarge and 2 or 1)
			end
			return s
		end
		local orderedLoadoutKeys = { "aimtab_weapons", "aimtab_ammo", "aimtab_armor", "aimtab_grenades", "aimtab_combine", "aimtab_tools", "aimtab_medical", "aimtab_skillmags", "aimtab_valuables", "aimtab_sellable_quest", "aimtab_quest", "aimtab_useless", "aimtab_other" }
		local maxByKey = {}


		for _, gk in ipairs(orderedLoadoutKeys) do
			maxByKey[gk] = 0
		end
		for _, m in ipairs(list) do
			local first = m.loadoutData and m.loadoutData[1]
			if first and first.isGroupedLoadout then
				for _, gk in ipairs(orderedLoadoutKeys) do
					if lgf[gk] and first[gk] then
						local c = CountSlots(first[gk])
						if c > maxByKey[gk] then maxByKey[gk] = c end
					end
				end
			end
		end
		for _, m in ipairs(list) do
			local first = m.loadoutData and m.loadoutData[1]
			if first and first.isGroupedLoadout then
				local flat = {}
				for _, gk in ipairs(orderedLoadoutKeys) do
					if lgf[gk] then
						local used = 0
						for _, it in ipairs(first[gk] or {}) do
							table.insert(flat, it)
							used = used + (it.isLarge and 2 or 1)
						end
						for _ = used + 1, maxByKey[gk] do
							table.insert(flat, { isEmptySlot = true })
						end
					end
				end
				if #flat == 0 then
					table.insert(flat, { isEmptySlot = true })
				end
				m.loadoutData = flat
			end
		end


	else
		for _, m in ipairs(list) do
			if not m.loadoutData or #m.loadoutData == 0 then
				m.loadoutData = { { isEmptySlot = true } }
			end
		end
	end


	local function CountRealPerks(m)
		local n = 0
		for _, p in ipairs(m.perksData or {}) do
			if p.isGroupedRow then
				n = n + #(p.g1 or {}) + #(p.g2 or {}) + #(p.g3 or {})
			elseif not p.isEmptySlot then
				n = n + 1
			end
		end
		return n
	end

	local function CalcStatsSum(m)
		return (tonumber(m.level) or 0) * 10
			+ (tonumber(m.hlt) or 0)
			+ (tonumber(m.agi) or 0)
			+ (tonumber(m.dex) or 0)
			+ (tonumber(m.str) or 0)
			+ (tonumber(m.wis) or 0)
			+ (tonumber(m.ldr) or 0)
			+ (tonumber(m.mrk) or 0)
			+ (tonumber(m.mec) or 0)
			+ (tonumber(m.exp) or 0)
			+ (tonumber(m.med) or 0)
	end

	local function HasCombatEquip(m)
		for _, it in ipairs(m.loadoutData or {}) do
			if it.isGroupedLoadout then
				if #(it.aimtab_weapons or {}) > 0 then return true end
			elseif not it.isEmptySlot then
				return true
			end
		end
		return false
	end


	local function IsBetterDuplicate(cand, curr)
		local cCombat = (cand.type ~= "Civilian" and cand.type ~= "Other") and 1 or 0
		local oCombat = (curr.type ~= "Civilian" and curr.type ~= "Other") and 1 or 0
		if cCombat ~= oCombat then
			return cCombat > oCombat
		end
		local cArmed = HasCombatEquip(cand) and 1 or 0
		local oArmed = HasCombatEquip(curr) and 1 or 0
		if cArmed ~= oArmed then
			return cArmed > oArmed
		end
		local cPerks = CountRealPerks(cand)
		local oPerks = CountRealPerks(curr)
		if cPerks ~= oPerks then
			return cPerks > oPerks
		end
		return CalcStatsSum(cand) > CalcStatsSum(curr)
	end

	local deduped = {}
	local bestByNameAndPortrait = {}
	for _, entry in ipairs(list) do
		local pid = tostring(entry.id or "")
		local nLow = tostring(entry.name or ""):lower()
		if pid == "Larry" or pid == "Larry_Clean" then
			table.insert(deduped, entry)
		elseif nLow == "larry" or tostring(pid):lower():find("larry", 1, true) then
		elseif entry.type == "AIM" or entry.type == "IMP" then
			table.insert(deduped, entry)
		else

			local key = tostring(entry.name or ""):lower() .. "::" .. tostring(entry.portrait or ""):lower()
			local existing = bestByNameAndPortrait[key]
			if not existing or IsBetterDuplicate(entry, existing) then
				bestByNameAndPortrait[key] = entry
			end
		end
	end
	for _, entry in pairs(bestByNameAndPortrait) do
		table.insert(deduped, entry)
	end


	table.sort(deduped, function(a, b) return tostring(a.name):lower() < tostring(b.name):lower() end)

	return deduped

end



local function CreatePortraitCell(parent, portraitPath, width)
	local boxWin = XWindow:new({
		MinWidth = width,
		MaxWidth = width,
		MinHeight = 36,
		MaxHeight = 36,
		Clip = "self",
		Padding = box(2, 2, 2, 2),
		BorderWidth = 1,
		BorderColor = RGB(60, 65, 58),
		Background = RGBA(0, 0, 0, 0),
	}, parent)

	if portraitPath and portraitPath ~= "" then
		XImage:new({
			Image = portraitPath,
			ImageFit = "smallest",
			HAlign = "center",
			VAlign = "center",
			MinWidth = 30,
			MaxWidth = 30,
			MinHeight = 30,
			MaxHeight = 30,
		}, boxWin)
	end

	return boxWin
end

local function CreatePerksCell(parent, perksData, width)
	local boxWin = XWindow:new({
		LayoutMethod = "HList",
		LayoutHSpacing = 4,
		MinWidth = width,
		MaxWidth = width,
		MinHeight = 36,
		MaxHeight = 36,
		Clip = "self",
		Padding = box(6, 3, 6, 3),
		BorderWidth = 1,
		BorderColor = RGB(60, 65, 58),
		Background = RGBA(0, 0, 0, 0),
	}, parent)

	for _, p in ipairs(perksData or {}) do
		local slotW = p.isLarge and 60 or 28
		if p.isEmptySlot then
			XWindow:new({
				MinWidth = slotW,
				MaxWidth = slotW,
				MinHeight = 28,
				MaxHeight = 28,
				VAlign = "center",
			}, boxWin)
		else
			local iconHolder = XWindow:new({
				MinWidth = slotW,
				MaxWidth = slotW,
				MinHeight = 28,
				MaxHeight = 28,
				VAlign = "center",
				Clip = "parent",
				UseClipBox = true,
				HandleMouse = true,
				RolloverTemplate = "RolloverGeneric",
				RolloverAnchor = "top",
				RolloverText = p.descT or Untranslated(""),
				RolloverTitle = Untranslated(p.name),
			}, boxWin)

			if p.icon and p.icon ~= "" then
				XContextImage:new({
					Image = p.icon,
					ImageFit = "smallest",
					UseClipBox = true,
					HAlign = "center",
					VAlign = "center",
					MinWidth = slotW,
					MaxWidth = slotW,
					MinHeight = 28,
					MaxHeight = 28,
				}, iconHolder)

			else
				local fallback = XText:new({
					Text = p.name:sub(1, 3),
					Translate = false,
					WordWrap = false,
					TextStyle = "PDABrowserText",
					TextColor = RGB(255, 255, 255),
					TextHAlign = "center",
					TextVAlign = "center",
					BorderWidth = 1,
					BorderColor = RGB(90, 110, 80),
				}, iconHolder)
				fallback:SetText(p.name:sub(1, 3))
			end
		end
	end

	return boxWin
end

local function CreateCell(parent, text, width, isNumber, rowBg)
	local strText = tostring(text or "")
	local baseBg = rowBg or RGBA(0, 0, 0, 0)
	local cell = XText:new({
		Text = strText,
		Translate = false,
		WordWrap = false,
		Clip = "parent",
		UseClipBox = true,
		HandleMouse = not isNumber,
		MinWidth = width,
		MaxWidth = width,
		MinHeight = 36,
		MaxHeight = 36,
		Padding = box(6, 4, 6, 4),
		TextStyle = "PDABrowserText",
		TextColor = RGB(255, 255, 255),
		RolloverTextColor = RGB(255, 255, 255),
		TextHAlign = isNumber and "center" or "left",
		TextVAlign = "center",
		BorderWidth = 1,
		BorderColor = RGB(60, 65, 58),
		Background = baseBg,
		_baseW = width,
		_baseBg = baseBg,
		_rawText = strText,
		CalcTextColor = function()
			return RGB(255, 255, 255)
		end,
		OnSetRollover = function(self, rollover)
			XText.OnSetRollover(self, rollover)
			if self.SetTextStyle then
				self:SetTextStyle(rollover and "PDABrowserTextLightBold" or "PDABrowserText")
			end
			self:SetTextColor(RGB(255, 255, 255))
			self:SetRolloverTextColor(RGB(255, 255, 255))
			self.CalcTextColor = function()
				return RGB(255, 255, 255)
			end
		end,






	}, parent)
	cell:SetText(strText)
	return cell
end




-- [AI-HANDOVER-RULES: SPREADSHEET COLUMN & UI STANDARDS]
-- 1. DEFAULT WIDTH FOR NEW TEXT-ONLY COLUMNS (header + data rows):
--    - Always set `autoW = true` in the `columns` definition table below.
--    - NEVER use fixed pixel guesses or `CalcStrPx` multipliers.
--    - Width MUST be calculated dynamically via `RecalcAutoColWidths()` using `MeasureExact(str) + 18` with `math.max(44, ...)`, measuring BOTH the header label AND every visible row's rendered display string (`UIL.MeasureText` with opened `PDABrowserText` font_id) so it scales automatically across all languages and fonts.
--    - Do NOT call `RecalcTextColumnWidths()` inside `PopulateHeaderButtons()` (breaks header filter layout). Only call `RecalcAutoColWidths()` inside `PopulateHeaderButtons()` and once after `container:Open()`.
-- 2. COLOR / STYLE TAGS IN `XText` WITH `Clip = "parent"`:
--    - NEVER embed `<color ...>` or `<style ...>` tags inside a single `XText` cell when `Clip = "parent"`, as JA3 renders post-tag text across the entire parent row width. Use separate child `XText` controls inside an `HList` `XWindow` instead.
-- 3. MODIFICATION WORKFLOW:
--    - Always provide exact numbered search/replace blocks (`Löschen` / `Ersetzen durch`) with unique surrounding context lines.

local function BuildSpreadsheetTable(container)
	local columns = {
		{ key = "portrait", label = "Bild", w = 44, num = false, isImg = true },
		{ key = "name", label = "Name", w = 40, num = false, isTextSearch = true, autoW = true },
		{ key = "type", label = "Type", w = 40, num = false, filterable = true, autoW = true },
		{ key = "tier", label = "Tier", w = 40, num = false, filterable = true, autoW = true },
		{ key = "salary", label = "$ / Tag", w = 40, num = true, isSalary = true, autoW = true },
		{ key = "level", label = _InternalTranslate(T(141041371501, "Level")), w = 40, num = true, isLevel = true, autoW = true },
		{ key = "hlt", statId = "Health", w = 54, num = true },
		{ key = "agi", statId = "Agility", w = 54, num = true },
		{ key = "dex", statId = "Dexterity", w = 54, num = true },
		{ key = "str", statId = "Strength", w = 54, num = true },
		{ key = "wis", statId = "Wisdom", w = 54, num = true },
		{ key = "ldr", statId = "Leadership", w = 54, num = true },
		{ key = "mrk", statId = "Marksmanship", w = 54, num = true },
		{ key = "mec", statId = "Mechanical", w = 54, num = true },
		{ key = "exp", statId = "Explosives", w = 54, num = true },
		{ key = "med", statId = "Medical", w = 54, num = true },
		{ key = "perks", label = "Talent, Fähigkeiten, Vorteile", w = 44, num = false, isPerks = true, isTextSearch = true },
		{ key = "relations", label = "Mag / Hasst (-)", w = 220, num = false, isTextSearch = true, isRelations = true },
		{ key = "loadout", label = _InternalTranslate(T(872907861571, "Loadout")), w = 44, num = false, isLoadout = true, isTextSearch = true },
	}


	local sheetState = GetSavedAIMSheetState()
	local sortKey = sheetState.sortKey
	local sortAsc = sheetState.sortAsc
	local textSearchQueries = sheetState.textSearchQueries
	local salaryMode = sheetState.salaryMode
	local statMode = sheetState.statMode or "current"
	sheetState.statMode = statMode
	local perksLayoutMode = sheetState.perksLayoutMode or "inline"
	sheetState.perksLayoutMode = perksLayoutMode
	if not sheetState.perkGroupFilters then
		sheetState.perkGroupFilters = {
			talents = true,
			npc = true,
			traits = true,
			tiers = true,
		}
	end
	local perkGroupFilters = sheetState.perkGroupFilters
	local statFilters = sheetState.statFilters
	local headerButtons = {}
	local headerArrowTexts = {}
	local mercs = CollectAllMercsAndRPCs(statMode ~= "start")

	local function RecalcPerksColumnWidth()
		local hCols = sheetState.hiddenCols or {}
		local maxCount = 1
		for _, m in ipairs(mercs) do
			if #(m.perksData or {}) > maxCount then
				maxCount = #m.perksData
			end
		end
		local newW = math.max(44, maxCount * 32 + 10)
		for _, col in ipairs(columns) do
			if col.isPerks then
				col.w = newW
				sheetState.colWidths[col.key] = newW
			end
		end
		local hBtn = headerButtons["perks"]
		if hBtn and not hCols.perks then
			hBtn:SetMinWidth(newW)
			hBtn:SetMaxWidth(newW)
		end
	end

	local tierLabelMap = {
		Rookie = _InternalTranslate(T(822216125256, "Recruit")),
		Veteran = _InternalTranslate(T(724771876342, "Veteran")),
		Elite = _InternalTranslate(T(661394870443, "Elite")),
		Legendary = _InternalTranslate(T(310111088596, "Legendary")),
	}
	local function CalcLoadoutSlots(list)
		local slots = 0
		for _, it in ipairs(list or {}) do
			slots = slots + (it.isLarge and 2 or 1)
		end
		return slots
	end

	sheetState.colWidths = {}
	local activeFilters = sheetState.activeFilters or { type = {}, tier = {} }
	sheetState.activeFilters = activeFilters
	local showNpcNames = (activeFilters.type and activeFilters.type["NPC"] == true)


	local measureFontId = UIL and UIL.GetFontID and UIL.GetFontID("PDABrowserText")
	local measureCache = {}
	local function MeasureTextDyn(str, factor)
		local s = tostring(str or "")
		if s == "" then return 0 end
		local cached = measureCache[s]
		if cached then return cached end
		if measureFontId and UIL and UIL.MeasureText then
			local w = UIL.MeasureText(s, measureFontId)
			if type(w) == "table" and w.x then w = w:x() end
			w = tonumber(w) or 0
			if w > 0 then
				measureCache[s] = w
				return w
			end
		end
		local len = (utf8 and utf8.len and utf8.len(s)) or #s
		local est = math.ceil(len * (factor or 9.0))
		measureCache[s] = est
		return est
	end


	local maxPerksCount = 1
	local maxLoadoutCount = 1
	for _, m in ipairs(mercs) do
		if #(m.perksData or {}) > maxPerksCount then
			maxPerksCount = #m.perksData
		end
		local lSlots = CalcLoadoutSlots(m.loadoutData)
		if lSlots > maxLoadoutCount then
			maxLoadoutCount = lSlots
		end
	end
	for _, col in ipairs(columns) do
		if col.isPerks then
			col.w = math.max(44, maxPerksCount * 32 + 10)
		elseif col.isLoadout then
			col.w = math.max(44, maxLoadoutCount * 32 + 10)
		end
		sheetState.colWidths[col.key] = col.w
	end

	local function CalcStrPx(str, factor)
		local s = tostring(str or "")
		if s == "" then return 0 end
		local len = (utf8 and utf8.len and utf8.len(s)) or #s
		return math.ceil(len * factor)
	end

	local function RecalcAutoColWidths()
		local fontId = nil
		local boldFontId = nil
		local p1 = XText:new({ TextStyle = "PDABrowserText", Translate = false }, container.desktop or container)
		if p1 then
			if p1.Open then p1:Open() end
			fontId = p1.font_id or (p1.GetFontId and p1:GetFontId())
			p1:delete()
		end
		local p2 = XText:new({ TextStyle = "PDABrowserTextHighlight", Translate = false }, container.desktop or container)
		if p2 then
			if p2.Open then p2:Open() end
			boldFontId = p2.font_id or (p2.GetFontId and p2:GetFontId())
			p2:delete()
		end
		boldFontId = boldFontId or fontId
		local function MeasureExact(str, fId)
			local s = tostring(str or "")
			if s == "" then return 0 end
			local useFont = fId or fontId
			if useFont and UIL and UIL.MeasureText then
				local w = UIL.MeasureText(s, useFont)
				if w and w > 0 then
					return w
				end
			end
			return CalcStrPx(s, 11.5)
		end

		local starExtraW = MeasureExact(" *", boldFontId)


		local incExtra = false
		if activeFilters.type then
			for k, on in pairs(activeFilters.type) do
				if on and k ~= "IMP" and k ~= "RPC" and k ~= "AIM" then
					incExtra = true
					break
				end
			end
		end
		for _, col in ipairs(columns) do
			if col.autoW or col.isRelations then
				local hdrLabel = col.isSalary and (GetSalaryHeaderLabel and GetSalaryHeaderLabel() or "$ / 14T") or col.label
				col.w = math.max(44, MeasureExact(hdrLabel) + 18)
			end
		end
		for _, m in ipairs(mercs) do
			local isBase = (m.type == "IMP" or m.type == "RPC" or m.type == "AIM")
			if isBase or incExtra then
				for _, col in ipairs(columns) do
					if col.autoW or col.isRelations then
						local txt
						local extra = 0
						if col.key == "tier" then
							local rawVal = tostring(m.tier or "")
							txt = tierLabelMap[rawVal] or rawVal
						elseif col.isSalary then
							txt = FormatMoneyValue and FormatMoneyValue(GetSalaryValue(m)) or ("$" .. tostring((tonumber(m.salary) or 0) * 14) .. ".")
						elseif col.key == "name" then
							txt = tostring(m.name or "")
							if m.nameRollover and m.nameRollover ~= "" then
								extra = starExtraW
							end
						elseif col.key == "type" and GetFilterOptionLabel then
							txt = GetFilterOptionLabel("type", m.type)
						else
							txt = tostring(m[col.key] or "")
						end
						col.w = math.max(col.w, MeasureExact(txt) + extra + 18)
					end
				end
			end
		end

		for _, col in ipairs(columns) do
			if col.autoW or col.isRelations then
				sheetState.colWidths[col.key] = col.w
			end
		end
	end




	RecalcAutoColWidths()


	local tierDisplayNames = {
		Rookie = function() return _InternalTranslate(T(822216125256, "Recruit")) end,
		Veteran = function() return _InternalTranslate(T(724771876342, "Veteran")) end,
		Elite = function() return _InternalTranslate(T(661394870443, "Elite")) end,
		Legendary = function() return _InternalTranslate(T(310111088596, "Legendary")) end,
	}
	local function GetFilterOptionLabel(fk, val)
		if fk == "tier" and tierDisplayNames[val] then
			return tierDisplayNames[val]()
		end
		return tostring(val)
	end

	local filterValues = { type = {}, tier = {} }
	local seenVals = { type = {}, tier = {} }
	for _, m in ipairs(mercs) do
		for _, fk in ipairs({ "type", "tier" }) do
			local v = m[fk]
			if not seenVals[fk][v] then
				seenVals[fk][v] = true
				table.insert(filterValues[fk], v)
				if activeFilters[fk][v] == nil then
					activeFilters[fk][v] = (fk ~= "type") or (v == "IMP" or v == "RPC" or v == "AIM")
				end
			end
		end
	end

	local function SortFilterValues(fk, tbl)
		if fk == "type" then
			local order = { IMP = 1, RPC = 2, AIM = 3, Militia = 4, Other = 5, Civilian = 6, Maquis = 7, Rebels = 8, Gangster = 9, Legion = 10, Army = 11, Adonis = 12, SuperSoldiers = 13, Beast = 14, Animals = 15, Zombies = 16 }

			table.sort(tbl, function(a, b)
				local oa, ob = order[a] or 99, order[b] or 99
				if oa ~= ob then return oa < ob end
				return tostring(a) < tostring(b)
			end)

		elseif fk == "tier" then
			local order = { ["-"] = 1, Rookie = 2, Veteran = 3, Elite = 4, Legendary = 5 }
			table.sort(tbl, function(a, b)
				local oa, ob = order[a] or 99, order[b] or 99
				if oa ~= ob then return oa < ob end
				return tostring(a) < tostring(b)
			end)
		else
			table.sort(tbl)
		end
	end
	SortFilterValues("type", filterValues.type)
	SortFilterValues("tier", filterValues.tier)

	local function GetSalaryValue(m)
		if salaryMode == "daily_disc" then return m.salary_daily_disc end
		if salaryMode == "7d" then return m.salary_7d end
		if salaryMode == "14d" then return m.salary_14d end
		return m.salary
	end

	local loadoutLayoutMode = sheetState.loadoutLayoutMode or "inline"
	sheetState.loadoutLayoutMode = loadoutLayoutMode
	if not sheetState.loadoutGroupFilters then
		sheetState.loadoutGroupFilters = {
			aimtab_weapons = true,
			aimtab_ammo = false,
			aimtab_armor = true,
			aimtab_grenades = true,
			aimtab_combine = true,
			aimtab_tools = true,
			aimtab_medical = true,
			aimtab_skillmags = true,
			aimtab_valuables = true,
			aimtab_sellable_quest = true,
			aimtab_quest = true,
			aimtab_useless = true,
			aimtab_other = true,
		}
	end



	local loadoutGroupFilters = sheetState.loadoutGroupFilters
	textSearchQueries.loadout = textSearchQueries.loadout or ""

	local function RecalcLoadoutColumnWidth()
		local hCols = sheetState.hiddenCols or {}
		local maxCount = 1
		for _, m in ipairs(mercs) do
			local slots = CalcLoadoutSlots(m.loadoutData)
			if slots > maxCount then
				maxCount = slots
			end
		end
		local newW = math.max(44, maxCount * 32 + 10)
		for _, col in ipairs(columns) do
			if col.isLoadout then
				col.w = newW
				sheetState.colWidths[col.key] = newW
			end
		end
		local hBtn = headerButtons["loadout"]
		if hBtn and not hCols.loadout then
			hBtn:SetMinWidth(newW)
			hBtn:SetMaxWidth(newW)
		end
	end




	local function AreAllPerkGroupsSelected()
		return perkGroupFilters.talents and perkGroupFilters.npc and perkGroupFilters.traits and perkGroupFilters.tiers
	end

	local loadoutGroupKeys = { "aimtab_weapons", "aimtab_ammo", "aimtab_armor", "aimtab_grenades", "aimtab_combine", "aimtab_tools", "aimtab_medical", "aimtab_skillmags", "aimtab_valuables", "aimtab_sellable_quest", "aimtab_quest", "aimtab_useless", "aimtab_other" }

	local function IsDefaultLoadoutGroupsSelected()
		return loadoutGroupFilters.aimtab_weapons
			and not loadoutGroupFilters.aimtab_ammo
			and loadoutGroupFilters.aimtab_armor
			and loadoutGroupFilters.aimtab_grenades
			and loadoutGroupFilters.aimtab_combine
			and loadoutGroupFilters.aimtab_tools
			and loadoutGroupFilters.aimtab_medical
			and loadoutGroupFilters.aimtab_skillmags
			and loadoutGroupFilters.aimtab_valuables
			and loadoutGroupFilters.aimtab_sellable_quest
			and loadoutGroupFilters.aimtab_quest
			and loadoutGroupFilters.aimtab_useless
			and loadoutGroupFilters.aimtab_other
	end

	local function AreAllLoadoutGroupsSelected()
		for _, k in ipairs(loadoutGroupKeys) do
			if not loadoutGroupFilters[k] then
				return false
			end
		end
		return true
	end

	local function ResetLoadoutGroupsToDefault()
		loadoutGroupFilters.aimtab_weapons = true
		loadoutGroupFilters.aimtab_ammo = false
		loadoutGroupFilters.aimtab_armor = true
		loadoutGroupFilters.aimtab_grenades = true
		loadoutGroupFilters.aimtab_combine = true
		loadoutGroupFilters.aimtab_tools = true
		loadoutGroupFilters.aimtab_medical = true
		loadoutGroupFilters.aimtab_skillmags = true
		loadoutGroupFilters.aimtab_valuables = true
		loadoutGroupFilters.aimtab_sellable_quest = true
		loadoutGroupFilters.aimtab_quest = true
		loadoutGroupFilters.aimtab_useless = true
		loadoutGroupFilters.aimtab_other = true
	end



	local function IsFilterActive(colKey)
		if colKey == "perks" then
			return (textSearchQueries.perks or "") ~= "" or perksLayoutMode ~= "inline" or not AreAllPerkGroupsSelected()
		end
		if colKey == "loadout" then
			return (textSearchQueries.loadout or "") ~= "" or loadoutLayoutMode ~= "inline" or not IsDefaultLoadoutGroupsSelected()
		end



		if textSearchQueries[colKey] ~= nil then
			return textSearchQueries[colKey] ~= ""
		end
		if colKey == "salary" then
			return salaryMode ~= "daily_disc"
		end

		local sf = statFilters[colKey]
		if sf and (sf.min or sf.max) then
			return true
		end
		local vals = filterValues[colKey]
		if not vals then return false end
		for _, v in ipairs(vals) do
			local defaultVal = (colKey ~= "type") or (v == "IMP" or v == "RPC" or v == "AIM")
			if (activeFilters[colKey][v] and true or false) ~= defaultVal then
				return true
			end
		end

		return false

	end

	local function GetSalaryHeaderLabel()
		if salaryMode == "7d" then return "$ / 7T" end
		if salaryMode == "14d" then return "$ / 14T" end
		return "$ / Tag"
	end






-- Teil 4





	sheetState.hiddenCols = sheetState.hiddenCols or {}
	local hiddenCols = sheetState.hiddenCols
	local colImg, colName = table.unpack(columns, 1, 2)
	local imgColW = colImg.w
	local nameColW = hiddenCols.name and 0 or colName.w
	local fixedLeftW = imgColW + nameColW

	local scrollArea
	local vScrollBar

	local rightScrollCol = XWindow:new({
		Id = "idDbRightScrollCol",
		Dock = "right",
		FoldWhenHidden = true,
		MinWidth = 18,
		MaxWidth = 18,
		Margins = box(0, 0, 0, 0),
	}, container)

	vScrollBar = XSleekScroll:new({
		Id = "idDbVScroll",
		Dock = "box",
		Target = "idDbScroll",
		MinWidth = 18,
		MaxWidth = 18,
		Margins = box(0, 0, 0, 0),
		MinThumbSize = 40,
		AutoHide = false,
		HandleMouse = true,
		MouseCursor = "UI/Cursors/Hand.tga",
		Background = RGB(30, 35, 30),
		ThumbBackground = RGB(124, 130, 114),
		ThumbRolloverBackground = RGB(165, 175, 150),
		OnMouseButtonDown = function(self, pt, button)
			if button == "L" then
				self.desktop:SetMouseCapture(self)
				self.dragging = true
				self:ScrollToMouse(pt)
				return "break"
			end
		end,
		OnMousePos = function(self, pt)
			if self.dragging then
				self:ScrollToMouse(pt)
				return "break"
			end
		end,
		OnMouseButtonUp = function(self, pt, button)
			if button == "L" and self.dragging then
				self.dragging = false
				self.desktop:SetMouseCapture(false)
				return "break"
			end
		end,
		ScrollToMouse = function(self, pt)
			if not scrollArea then return end
			local b = self.box
			local h = b:sizey()
			if h <= 0 then return end
			local ratio = Clamp((pt:y() - b:miny()) * 1000 / h, 0, 1000)
			local maxY = math.max(0, scrollArea.scroll_range_y - scrollArea.content_box:sizey())
			scrollArea:ScrollTo(scrollArea.OffsetX, ratio * maxY / 1000)
		end,
	}, rightScrollCol)

	local startH = 0

	local hScrollBar
	local bottomScrollRow = XWindow:new({
		Id = "idDbBottomScrollRow",
		Dock = "bottom",
		FoldWhenHidden = true,
		MinHeight = startH,
		MaxHeight = startH,
		Margins = box(fixedLeftW, 0, 0, 0),
	}, container)

	hScrollBar = XSleekScroll:new({
		Id = "idDbHScroll",
		Dock = "box",
		Target = "idDbScroll",
		Horizontal = true,
		MinHeight = startH,
		MaxHeight = startH,
		MinThumbSize = 40,
		AutoHide = false,
		HandleMouse = true,
		MouseCursor = "UI/Cursors/Hand.tga",
		Background = RGB(30, 35, 30),
		ThumbBackground = RGB(124, 130, 114),
		ThumbRolloverBackground = RGB(165, 175, 150),
		OnMouseButtonDown = function(self, pt, button)
			if button == "L" then
				self.desktop:SetMouseCapture(self)
				self.dragging = true
				self:ScrollToMouse(pt)
				return "break"
			end
		end,

		OnMousePos = function(self, pt)
			if self.dragging then
				self:ScrollToMouse(pt)
				return "break"
			end
		end,
		OnMouseButtonUp = function(self, pt, button)
			if button == "L" and self.dragging then
				self.dragging = false
				self.desktop:SetMouseCapture(false)
				return "break"
			end
		end,
		ScrollToMouse = function(self, pt)
			if not scrollArea then return end
			local b = self.box
			local w = b:sizex()
			if w <= 0 then return end
			local ratio = Clamp((pt:x() - b:minx()) * 1000 / w, 0, 1000)
			local maxX = math.max(0, scrollArea.scroll_range_x - scrollArea.content_box:sizex())
			scrollArea:ScrollTo(ratio * maxX / 1000, scrollArea.OffsetY)
		end,
	}, bottomScrollRow)

	local bodyWrap = XWindow:new({
		Id = "idDbBodyWrap",
		Dock = "box",
		Margins = box(0, 0, 0, 0),
		Clip = "self",
	}, container)

	local scrollClip = XWindow:new({
		Id = "idDbScrollClip",
		Dock = "box",
		Clip = "self",
		DrawWindow = function(self, clip_box)
			UIL.PushClipRect(self.box)
			XWindow.DrawWindow(self, self.box)
			UIL.PopClipRect()
		end,
	}, bodyWrap)

	local headerRow
	local function PinStickyHeaders(ox, oy)
		if not scrollArea or not scrollClip then return end
		local desktop = container.desktop or container
		local openPop = desktop and desktop:ResolveId("idDbFilterPopup")

		local baseX = scrollClip.box:minx()
		local baseY = scrollClip.box:miny()
		local visContentW = 0
		for idx = 3, #columns do
			local col = select(idx, table.unpack(columns))
			if not hiddenCols[col.key] then
				visContentW = visContentW + col.w
			end
		end
		local availW = scrollClip.box:sizex() - fixedLeftW
		local maxX = math.max(0, visContentW - availW)
		local curOx = Clamp(scrollArea.OffsetX or 0, 0, maxX)
		if (scrollArea.OffsetX or 0) ~= curOx then
			scrollArea.OffsetX = curOx
		end


		local viewTop = baseY - 80
		local viewBot = scrollClip.box:maxy() + 80
		for idx, row in ipairs(scrollArea) do
			if row and #row >= 2 then
				local isHeader = (row == headerRow or idx == 1)
				local ry = row.box and row.box:miny() or baseY
				local rh = row.box and row.box:sizey() or 36
				if isHeader or (ry + rh >= viewTop and ry <= viewBot) then
					local targetY = isHeader and baseY or ry
					if isHeader and row.box then
						local totalRowW = math.max(scrollClip.box:sizex(), fixedLeftW + totalW)
						row:SetBox(baseX - curOx, targetY, totalRowW, rh, true)
					end

					local c1, c2 = table.unpack(row, 1, 2)
					if c1 and c1.box then
						local b1 = c1.box
						c1:SetBox(baseX, targetY, b1:sizex(), b1:sizey(), true)
					end
					local x2 = baseX + imgColW - 1
					local rightOfNameX = x2
					if c2 and c2.box then
						local b2 = c2.box
						local w2 = hiddenCols.name and 0 or (b2:sizex() > 0 and b2:sizex() or colName.w)
						c2:SetBox(x2, targetY, w2, b2:sizey(), true)
						rightOfNameX = c2.box:maxx()
					end

					local cx = rightOfNameX - curOx
					for ci = 3, #row do
						local col = columns[ci]
						local cell = row[ci]
						if cell and cell.box then
							local isHidden = col and hiddenCols[col.key]
							local cw = isHidden and 0 or (cell.box:sizex() > 0 and cell.box:sizex() or col.w)
							cell:SetBox(cx, targetY, cw, cell.box:sizey(), true)
							cx = cx + cw
						end
					end
				end
			end
		end


		if openPop and openPop.anchor_btn and openPop.anchor_btn.box and openPop.box then
			local ab = openPop.anchor_btn.box
			local pw = openPop.box:sizex()
			local ph = openPop.box:sizey()
			local px = ab:minx()
			local maxR = (scrollClip and scrollClip.box and scrollClip.box:maxx()) or (container and container.box and container.box:maxx()) or (px + pw)
			if px + pw > maxR then
				px = math.max(0, maxR - pw)
			end
			openPop.Anchor = box(px, ab:miny(), px + ab:sizex(), ab:maxy())
			if openPop.AnchorType == "overlap" then
				openPop:SetBox(px, ab:miny(), pw, ph, true)
			else
				openPop:SetBox(px, ab:maxy(), pw, ph, true)
			end
		end



	end

	scrollArea = XScrollArea:new({
		Id = "idDbScroll",
		Dock = "box",
		LayoutMethod = "VList",
		Clip = "self",
		VScroll = "idDbVScroll",
		HScroll = "idDbHScroll",
		ScrollTo = function(self, x, y)
			local visContentW = 0
			for idx = 3, #columns do
				local col = select(idx, table.unpack(columns))
				if not hiddenCols[col.key] then visContentW = visContentW + col.w end
			end
			local visW = (scrollClip and scrollClip.box:sizex() or 0) - fixedLeftW
			local maxX = math.max(0, visContentW - visW)
			x = Clamp(x or 0, 0, maxX)
			return XScrollArea.ScrollTo(self, x, y)
		end,
		DoScroll = function(self, x, y)
			local visContentW = 0
			for idx = 3, #columns do
				local col = select(idx, table.unpack(columns))
				if not hiddenCols[col.key] then visContentW = visContentW + col.w end
			end
			local availW = (scrollClip and scrollClip.box:sizex() or 0) - fixedLeftW
			local maxX = math.max(0, visContentW - availW)
			x = Clamp(x or 0, 0, maxX)
			XScrollArea.DoScroll(self, x, y)
			PinStickyHeaders(self.OffsetX or 0, self.OffsetY or 0)
		end,
		OnMouseWheelForward = function(self, pt)
			if terminal and terminal.IsKeyPressed and (terminal.IsKeyPressed(const.vkShift) or terminal.IsKeyPressed(const.vkLShift) or terminal.IsKeyPressed(const.vkRShift)) then
				local visContentW = 0
				for idx = 3, #columns do
					local col = select(idx, table.unpack(columns))
					if not hiddenCols[col.key] then visContentW = visContentW + col.w end
				end
				local availW = (scrollClip and scrollClip.box:sizex() or 0) - fixedLeftW
				if visContentW <= availW then return "break" end
			end
			return XScrollArea.OnMouseWheelForward(self, pt)
		end,
		OnMouseWheelBack = function(self, pt)
			if terminal and terminal.IsKeyPressed and (terminal.IsKeyPressed(const.vkShift) or terminal.IsKeyPressed(const.vkLShift) or terminal.IsKeyPressed(const.vkRShift)) then
				local visContentW = 0
				for idx = 3, #columns do
					local col = select(idx, table.unpack(columns))
					if not hiddenCols[col.key] then visContentW = visContentW + col.w end
				end
				local availW = (scrollClip and scrollClip.box:sizex() or 0) - fixedLeftW
				if visContentW <= availW then return "break" end
			end
			return XScrollArea.OnMouseWheelBack(self, pt)
		end,






		OnLayoutComplete = function(self)
			XScrollArea.OnLayoutComplete(self)
			PinStickyHeaders(self.OffsetX or 0, self.OffsetY or 0)
		end,
	}, scrollClip)

	local RenderRows
	local UpdateHeaderStyles

	local function CloseFilterPopup()
		local desktop = container.desktop or container
		if desktop and desktop.modal_window then
			desktop:SetModalWindow(false)
		end
		local old = desktop:ResolveId("idDbFilterPopup")
		if old then old:delete() end
	end




	local function ResetSingleColumnFilter(colKey)
		if colKey == "perks" then
			textSearchQueries.perks = ""
			sheetState.perkSearchInTitle = true
			sheetState.perkSearchInDesc = false
			local changed = (perksLayoutMode ~= "inline") or not AreAllPerkGroupsSelected()
			perksLayoutMode = "inline"

			sheetState.perksLayoutMode = perksLayoutMode
			perkGroupFilters.talents = true
			perkGroupFilters.npc = true
			perkGroupFilters.traits = true
			perkGroupFilters.tiers = true
			if changed then
				mercs = CollectAllMercsAndRPCs(statMode ~= "start")
				RecalcPerksColumnWidth()
			end
		elseif colKey == "loadout" then
			textSearchQueries.loadout = ""
			sheetState.loadoutSearchInTitle = true
			sheetState.loadoutSearchInDesc = false
			local changed = (loadoutLayoutMode ~= "inline") or not IsDefaultLoadoutGroupsSelected()
			loadoutLayoutMode = "inline"
			sheetState.loadoutLayoutMode = loadoutLayoutMode
			ResetLoadoutGroupsToDefault()
			if changed then
				mercs = CollectAllMercsAndRPCs(statMode ~= "start")
				RecalcLoadoutColumnWidth()
			end

		elseif textSearchQueries[colKey] ~= nil then


			textSearchQueries[colKey] = ""
		elseif colKey == "salary" then

			salaryMode = "daily_disc"
			sheetState.salaryMode = salaryMode

		elseif activeFilters[colKey] then
			for _, v in ipairs(filterValues[colKey] or {}) do
				activeFilters[colKey][v] = true
			end
		elseif statFilters[colKey] then
			statFilters[colKey] = nil
		end

		CloseFilterPopup()
		UpdateHeaderStyles()
		RenderRows()
	end

	local function FormatCheckLabel(active, label)
		return (active and "■  " or "□  ") .. tostring(label or "")
	end

	local _styleFontIdCache = {}
	local function GetStyleMeasureFontId(styleName)
		if _styleFontIdCache[styleName] ~= nil then
			return _styleFontIdCache[styleName] or nil
		end
		local desktop = container.desktop or container
		local probe = XText:new({ TextStyle = styleName, Translate = false }, desktop)
		local fid = nil
		if probe then
			if probe.Open then pcall(probe.Open, probe) end
			fid = probe.font_id or (probe.GetFontId and probe:GetFontId())
			probe:delete()
		end
		_styleFontIdCache[styleName] = fid or false
		return fid
	end

	local function MeasureTextInStyle(ctrl, styleName)
		if not ctrl then return 0 end
		local txt = (ctrl.GetText and ctrl:GetText()) or ctrl.Text or ""
		if IsT(txt) then
			txt = _InternalTranslate(txt)
		end
		txt = tostring(txt or "")
		if txt == "" then return 0 end
		local fid = GetStyleMeasureFontId(styleName)
		if fid and UIL and UIL.MeasureText then
			local ok, w = pcall(UIL.MeasureText, txt, fid)
			if ok and type(w) == "number" and w > 0 then
				return w
			end
		end
		local len = (utf8 and utf8.len and utf8.len(txt)) or #txt
		return math.ceil(len * ((styleName == "PDABrowserTextLightBold") and 11.0 or 9.5))
	end

	local function MeasureControlInStyle(ctrl, styleName)
		if not ctrl then return 0, 0 end
		local prevStyle = ctrl.TextStyle
		if ctrl.SetTextStyle then
			ctrl:SetTextStyle(styleName)
		end
		ctrl:InvalidateMeasure()
		ctrl:UpdateMeasure(10000, 10000)
		local w = ctrl.measure_width or 0
		local h = ctrl.measure_height or 0
		if w <= 0 then
			w = MeasureTextInStyle(ctrl, styleName)
		end
		if prevStyle and ctrl.SetTextStyle then
			ctrl:SetTextStyle(prevStyle)
			ctrl:InvalidateMeasure()
		end
		return w, h
	end

	local function GetLabelSizePair(lbl)
		if not lbl then return 0, 0, 0 end
		local nw, _ = MeasureControlInStyle(lbl, "PDABrowserText")
		local bw, bh = MeasureControlInStyle(lbl, "PDABrowserTextLightBold")
		if bw < nw then bw = nw end
		return nw, bw, bh
	end

	local function LockWhiteStaticLabel(lbl)
		if not lbl then return end
		if lbl.SetHandleMouse then
			lbl:SetHandleMouse(true)
		end
		if lbl.SetTextStyle then
			lbl:SetTextStyle("PDABrowserText")
		end
		if lbl.SetTextColor then
			lbl:SetTextColor(RGB(255, 255, 255))
		end
		if lbl.SetRolloverTextColor then
			lbl:SetRolloverTextColor(RGB(255, 255, 255))
		end
		lbl.CalcTextColor = function()
			return RGB(255, 255, 255)
		end
		lbl.OnSetRollover = function(self, rollover)
			XText.OnSetRollover(self, rollover)
			if self.SetTextStyle then
				self:SetTextStyle(rollover and "PDABrowserTextLightBold" or "PDABrowserText")
			end
			if self.SetTextColor then
				self:SetTextColor(RGB(255, 255, 255))
			end
			self:Invalidate()
		end
		local nw, bw = GetLabelSizePair(lbl)
		lbl._normW = nw
		lbl._boldW = bw
		if bw > 0 then
			lbl:SetMinWidth(math.max(lbl.MinWidth or 0, bw + 4))
		end
	end

	local function LockBtnBoldSize(btn)
		if not btn then return 0, 0 end
		local lbl = btn.idLabel or btn
		local nw, bw, bh = GetLabelSizePair(lbl)
		local pad = btn.Padding
		local padW = pad and (pad:minx() + pad:maxx()) or 12
		local padH = pad and (pad:miny() + pad:maxy()) or 6
		local mrg = lbl and lbl.Margins
		local mrgW = mrg and (mrg:minx() + mrg:maxx()) or 0
		local fullNormW = nw + padW + mrgW + 6
		local fullBoldW = bw + padW + mrgW + 6
		local fullBoldH = bh + padH
		btn:SetMinWidth(math.max(btn.MinWidth or 0, fullBoldW))
		if fullBoldH > 0 then
			btn:SetMinHeight(math.max(btn.MinHeight or 0, fullBoldH))
		end
		return fullNormW, fullBoldW
	end

	local function LockPopupWidthToBold(targetWin, singleBtns, rowSpecs, extraPad)
		if not targetWin then return 0 end
		local maxContentW = 0
		for _, b in ipairs(singleBtns or {}) do
			local _, boldW = LockBtnBoldSize(b)
			if boldW > maxContentW then maxContentW = boldW end
		end
		for _, spec in ipairs(rowSpecs or {}) do
			local baseRowW = 0
			local maxDelta = 0
			local spacing = spec.spacing or 6
			local itemCount = 0
			if spec.lbl then
				local lNorm = spec.lbl._normW or select(1, GetLabelSizePair(spec.lbl))
				local lBold = spec.lbl._boldW or select(2, GetLabelSizePair(spec.lbl))
				baseRowW = baseRowW + lNorm + 4
				maxDelta = math.max(maxDelta, lBold - lNorm)
				itemCount = itemCount + 1
			end
			for _, b in ipairs(spec.btns or {}) do
				local bNorm, bBold = LockBtnBoldSize(b)
				if itemCount > 0 then
					baseRowW = baseRowW + spacing
				end
				baseRowW = baseRowW + bNorm
				maxDelta = math.max(maxDelta, bBold - bNorm)
				itemCount = itemCount + 1
			end
			if spec.extraFixedW and spec.extraFixedW > 0 then
				if itemCount > 0 then
					baseRowW = baseRowW + spacing
				end
				baseRowW = baseRowW + spec.extraFixedW
			end
			local rowW = baseRowW + maxDelta
			if rowW > maxContentW then maxContentW = rowW end
		end
		local pad = targetWin.Padding
		local winPadW = pad and (pad:minx() + pad:maxx()) or 16
		local borderW = (targetWin.BorderWidth or 0) * 2
		local finalW = maxContentW + winPadW + borderW + (extraPad or 8)
		if finalW > 0 then
			targetWin:SetMinWidth(finalW)
		end
		return finalW
	end








	local function StyleFilterOptionBtn(btn, isActive)

		local bg = isActive and RGB(115, 85, 30) or RGBA(0, 0, 0, 0)
		local roll = isActive and RGB(145, 108, 40) or RGB(50, 65, 48)
		btn:SetBackground(bg)
		btn:SetFocusedBackground(bg)
		btn:SetRolloverBackground(roll)
		btn:SetPressedBackground(roll)
		local function LockWhiteLabel(b, styleName)
			local lbl = b.idLabel or b
			if styleName and lbl.SetTextStyle then
				lbl:SetTextStyle(styleName)
			end
			if lbl.SetTextColor then
				lbl:SetTextColor(RGB(255, 255, 255))
			end
			if lbl.SetRolloverTextColor then
				lbl:SetRolloverTextColor(RGB(255, 255, 255))
			end
			lbl.CalcTextColor = function()
				return RGB(255, 255, 255)
			end
		end
		LockWhiteLabel(btn, "PDABrowserText")
		btn.OnSetRollover = function(self, rollover)
			XTextButton.OnSetRollover(self, rollover)
			LockWhiteLabel(self, rollover and "PDABrowserTextLightBold" or "PDABrowserText")
			local lbl = self.idLabel or self
			if lbl and lbl.InvalidateMeasure then
				lbl:InvalidateMeasure()
			end
			self:InvalidateMeasure()
			self:Invalidate()
		end







	end





	local function BindClearShortcuts(editCtrl)
		editCtrl.OnShortcut = function(self, shortcut, source, ...)
			if shortcut == "Escape" then
				CloseFilterPopup()
				return "break"
			end
			return XEdit.OnShortcut(self, shortcut, source, ...)
		end
	end




-- Teil 5




		local OpenLoadoutPopup
	local function OpenTextSearchPopup(colKey, anchorBtn)
		local desktop = container.desktop or container
		local existing = desktop:ResolveId("idDbFilterPopup")
		local wasSame = existing and existing.filter_key == colKey
	
		CloseFilterPopup()
		if wasSame then return end

		if colKey == "loadout" and OpenLoadoutPopup then
			return OpenLoadoutPopup(anchorBtn)
		end

		local isPerksCol = (colKey == "perks")
		local bBox = anchorBtn.box

		local rowWrap, dropPanel, searchLbl, modeLbl
		local popup = XPopup:new({
			Id = "idDbFilterPopup",
			LayoutMethod = isPerksCol and "VList" or "None",
			LayoutVSpacing = 0,
			Padding = box(0, 0, 0, 0),
			MinWidth = bBox:sizex(),
			MaxWidth = isPerksCol and 1000 or bBox:sizex(),
			MinHeight = bBox:sizey(),
			MaxHeight = isPerksCol and 1000 or bBox:sizey(),
			Background = RGBA(0, 0, 0, 0),
			FocusedBackground = RGBA(0, 0, 0, 0),
			BorderWidth = 0,
			ZOrder = 9999,
			HandleMouse = true,
			Anchor = bBox,
			AnchorType = "overlap",
			UpdateLayout = function(self)
				XPopup.UpdateLayout(self)
				local pw = self.box:sizex()
				local ph = self.box:sizey()
				local px = bBox:minx()
				local maxR = container and container.box and container.box:maxx() or (px + pw)
				if px + pw > maxR then
					px = math.max(0, maxR - pw)
				end
				self:SetBox(px, bBox:miny(), pw, ph)
			end,

			OnMouseButtonDown = function(self, pt, button)
				local inRow = rowWrap and rowWrap:PointInWindow(pt)
				local inDrop = dropPanel and dropPanel:PointInWindow(pt)
				if inRow or inDrop or (not isPerksCol and self:PointInWindow(pt)) then
					return XPopup.OnMouseButtonDown(self, pt, button)
				end
				CloseFilterPopup()
				return "break"
			end,

		}, desktop)

		popup.filter_key = colKey
		popup.anchor_btn = anchorBtn

		rowWrap = XWindow:new({
			Dock = isPerksCol and "top" or "box",
			HAlign = isPerksCol and "stretch" or "left",
			LayoutMethod = "HList",
			LayoutHSpacing = 6,
			MinWidth = bBox:sizex(),
			MaxWidth = isPerksCol and 1000 or bBox:sizex(),
			MinHeight = bBox:sizey(),
			MaxHeight = bBox:sizey(),
			Background = RGB(26, 32, 25),
			BorderWidth = 2,
			BorderColor = RGB(230, 185, 70),
		}, popup)

		local ed
		local clearTxtBtn = XTextButton:new({
			Dock = "right",
			Margins = box(16, 0, 0, 0),
			Text = "X",
			Translate = false,
			WordWrap = false,
			MinWidth = 24,
			MaxWidth = 24,
			TextStyle = "PDABrowserText",
			TextColor = RGB(255, 255, 255),
			RolloverTextColor = RGB(255, 255, 255),
			TextHAlign = "center",
			TextVAlign = "center",
			Background = RGB(150, 35, 35),
			FocusedBackground = RGB(150, 35, 35),
			RolloverBackground = RGB(195, 45, 45),
			PressedBackground = RGB(225, 55, 55),
			OnPress = function()
				ResetSingleColumnFilter(colKey)
			end,
		}, rowWrap)

		ed = XEdit:new({
			Dock = "box",
			TextStyle = "PDABrowserText",
			TextColor = RGB(0, 0, 0),
			FocusedTextColor = RGB(0, 0, 0),
			RolloverTextColor = RGB(0, 0, 0),
			Background = RGB(255, 255, 255),
			FocusedBackground = RGB(255, 255, 255),
			RolloverBackground = RGB(255, 255, 255),
			BorderWidth = 1,
			BorderColor = RGB(120, 150, 100),
			Padding = box(4, 2, 4, 2),
			OnTextChanged = function(self)
				textSearchQueries[colKey] = self:GetText()
				UpdateHeaderStyles()
				RenderRows()
			end,
		}, rowWrap)
		if (textSearchQueries[colKey] or "") ~= "" then
			ed:SetText(textSearchQueries[colKey])
		end
		BindClearShortcuts(ed)

		local modeBtns = {}
		local groupBtns = {}
		local searchScopeBtns = {}
		local allGroupsBtn
		if isPerksCol then
			if sheetState.perkSearchInTitle == nil then sheetState.perkSearchInTitle = true end
			if sheetState.perkSearchInDesc == nil then sheetState.perkSearchInDesc = false end

			dropPanel = XWindow:new({

				Dock = "top",
				HAlign = "left",
				LayoutMethod = "VList",
				LayoutVSpacing = 4,
				Padding = box(8, 8, 8, 8),
				Background = RGB(26, 32, 25),
				BorderWidth = 2,
				BorderColor = RGB(120, 145, 105),
			}, popup)


			local searchScopeRow = XWindow:new({
				LayoutMethod = "HList",
				LayoutHSpacing = 6,
				MinHeight = 28,
				MaxHeight = 28,
			}, dropPanel)

			searchLbl = XText:new({
				Text = "Suche:",
				Translate = false,
				WordWrap = false,
				TextStyle = "PDABrowserText",
				TextColor = RGB(255, 255, 255),
				TextVAlign = "center",
			}, searchScopeRow)
			searchLbl:SetText("Suche:")
			LockWhiteStaticLabel(searchLbl)


			XWindow:new({
				Dock = "box",
			}, searchScopeRow)

			local scopeOpts = {
				{ key = "perkSearchInDesc",  label = "Beschreibung", marginR = 0 },
				{ key = "perkSearchInTitle", label = "Titel",        marginR = 6 },
			}


			local modeOpts = {
				{ id = "grouped", label = "Gerastert", marginR = 0 },
				{ id = "inline",  label = "Zusammen",  marginR = 6 },
			}
			local groupOpts = {
				{ id = "talents", label = "Talente" },
				{ id = "npc",     label = "Perk-NPC" },
				{ id = "traits",  label = "Personality / Specialization / Quirk" },
				{ id = "tiers",   label = "Gold / Silber / Bronze" },
			}

			local function RefreshPerksPopupBtns()
				for _, sOpt in ipairs(scopeOpts) do
					local active = sheetState[sOpt.key] and true or false
					searchScopeBtns[sOpt.key]:SetText(FormatCheckLabel(active, sOpt.label))
					StyleFilterOptionBtn(searchScopeBtns[sOpt.key], active)
					searchScopeBtns[sOpt.key]:SetTextColor(RGB(255, 255, 255))
				end
				for _, o in ipairs(modeOpts) do
					local active = (perksLayoutMode == o.id)
					modeBtns[o.id]:SetText(FormatCheckLabel(active, o.label))
					StyleFilterOptionBtn(modeBtns[o.id], active)
					modeBtns[o.id]:SetTextColor(RGB(255, 255, 255))
				end
				local allSel = AreAllPerkGroupsSelected()
				if allGroupsBtn then
					allGroupsBtn:SetText(FormatCheckLabel(allSel, "Alle"))
					StyleFilterOptionBtn(allGroupsBtn, allSel)
					allGroupsBtn:SetTextColor(RGB(255, 255, 255))
				end

				for _, g in ipairs(groupOpts) do
					local active = perkGroupFilters[g.id] and true or false
					groupBtns[g.id]:SetText(FormatCheckLabel(active, g.label))
					StyleFilterOptionBtn(groupBtns[g.id], active)
					groupBtns[g.id]:SetTextColor(RGB(255, 255, 255))
				end

			end

			for _, sOpt in ipairs(scopeOpts) do
				local sb = XTextButton:new({
					Dock = "right",
					Margins = box(0, 0, sOpt.marginR or 0, 0),
					Text = "",
					Translate = false,
					WordWrap = false,
					Padding = box(6, 3, 6, 3),
					TextStyle = "PDABrowserText",
					TextColor = RGB(255, 255, 255),
					TextHAlign = "left",
					OnPress = function()
						sheetState[sOpt.key] = not sheetState[sOpt.key]
						RefreshPerksPopupBtns()
						UpdateHeaderStyles()
						RenderRows()
					end,
				}, searchScopeRow)
				searchScopeBtns[sOpt.key] = sb
			end

			XWindow:new({
				Margins = box(0, 3, 0, 3),
				MinHeight = 1,
				MaxHeight = 1,
				Background = RGB(120, 140, 105),
			}, dropPanel)

			local modeRow = XWindow:new({
				LayoutMethod = "HList",
				LayoutHSpacing = 6,
				MinHeight = 28,
				MaxHeight = 28,
			}, dropPanel)

			modeLbl = XText:new({
				Text = "Symbole:",
				Translate = false,
				WordWrap = false,
				TextStyle = "PDABrowserText",
				TextColor = RGB(255, 255, 255),
				TextVAlign = "center",
			}, modeRow)
			modeLbl:SetText("Symbole:")
			LockWhiteStaticLabel(modeLbl)


			XWindow:new({
				Dock = "box",
			}, modeRow)

			for _, o in ipairs(modeOpts) do

				local mb = XTextButton:new({
					Dock = "right",
					Margins = box(0, 0, o.marginR or 0, 0),
					Text = "",
					Translate = false,
					WordWrap = false,
					Padding = box(6, 3, 6, 3),
					TextStyle = "PDABrowserText",
					TextColor = RGB(255, 255, 255),
					TextHAlign = "left",
					OnPress = function()
						if perksLayoutMode ~= o.id then
							perksLayoutMode = o.id
							sheetState.perksLayoutMode = perksLayoutMode
							mercs = CollectAllMercsAndRPCs(statMode ~= "start")
							RecalcPerksColumnWidth()
							if ApplyColumnVisibility then ApplyColumnVisibility() end
							RefreshPerksPopupBtns()
							UpdateHeaderStyles()
							RenderRows()
						end
					end,

				}, modeRow)
				modeBtns[o.id] = mb
			end

			XWindow:new({
				Margins = box(0, 3, 0, 3),
				MinHeight = 1,
				MaxHeight = 1,
				Background = RGB(120, 140, 105),
			}, dropPanel)






-- Teil 6






			allGroupsBtn = XTextButton:new({
				Text = "",
				Translate = false,
				WordWrap = false,
				Padding = box(4, 3, 4, 3),
				TextStyle = "PDABrowserText",
				TextColor = RGB(255, 255, 255),
				TextHAlign = "left",
				Background = RGB(45, 62, 42),
				FocusedBackground = RGB(45, 62, 42),
				RolloverBackground = RGB(65, 90, 60),
				PressedBackground = RGB(65, 90, 60),
				OnPress = function()
					local targetState = not AreAllPerkGroupsSelected()
					perkGroupFilters.talents = targetState
					perkGroupFilters.npc = targetState
					perkGroupFilters.traits = targetState
					perkGroupFilters.tiers = targetState
					mercs = CollectAllMercsAndRPCs(statMode ~= "start")
					RecalcPerksColumnWidth()
					if ApplyColumnVisibility then ApplyColumnVisibility() end
					RefreshPerksPopupBtns()
					UpdateHeaderStyles()
					RenderRows()
				end,
			}, dropPanel)

			for _, g in ipairs(groupOpts) do
				local gb = XTextButton:new({
					Text = "",
					Translate = false,
					WordWrap = false,
					Padding = box(6, 4, 6, 4),
					TextStyle = "PDABrowserText",
					TextColor = RGB(255, 255, 255),
					TextHAlign = "left",
					OnPress = function()
						perkGroupFilters[g.id] = not perkGroupFilters[g.id]
						mercs = CollectAllMercsAndRPCs(statMode ~= "start")
						RecalcPerksColumnWidth()
						if ApplyColumnVisibility then ApplyColumnVisibility() end
						RefreshPerksPopupBtns()
						UpdateHeaderStyles()
						RenderRows()
					end,
				}, dropPanel)

				groupBtns[g.id] = gb
			end

			RefreshPerksPopupBtns()
		end
		
		popup.OnShortcut = function(self, shortcut, source, ...)
			if shortcut == "Escape" then
				CloseFilterPopup()
				return "break"
			end
			return XPopup.OnShortcut(self, shortcut, source, ...)
		end
		popup:Open()
		ed:SetTextColor(RGB(0, 0, 0))
		if ed.SetFocusedTextColor then
			ed:SetFocusedTextColor(RGB(0, 0, 0))
		end
		if ed.SetRolloverTextColor then
			ed:SetRolloverTextColor(RGB(0, 0, 0))
		end

		clearTxtBtn:SetTextColor(RGB(255, 255, 255))
		if searchLbl then
			searchLbl:SetTextColor(RGB(255, 255, 255))
		end
		if modeLbl then
			modeLbl:SetTextColor(RGB(255, 255, 255))
		end
		for _, b in pairs(searchScopeBtns) do b:SetTextColor(RGB(255, 255, 255)) end
		for _, b in pairs(modeBtns) do b:SetTextColor(RGB(255, 255, 255)) end
		for _, b in pairs(groupBtns) do b:SetTextColor(RGB(255, 255, 255)) end

		if allGroupsBtn then allGroupsBtn:SetTextColor(RGB(255, 255, 255)) end
		if isPerksCol then
			local singleBtns = { allGroupsBtn }
			for _, b in pairs(groupBtns) do table.insert(singleBtns, b) end
			local scopeList, modeList = {}, {}
			for _, b in pairs(searchScopeBtns) do table.insert(scopeList, b) end
			for _, b in pairs(modeBtns) do table.insert(modeList, b) end
			local targetW = LockPopupWidthToBold(dropPanel, singleBtns, {
				{ lbl = searchLbl, btns = scopeList },
				{ lbl = modeLbl, btns = modeList },
			}, 8)

			if targetW > 0 then
				dropPanel:SetMinWidth(targetW)
				popup:SetMinWidth(targetW)
				rowWrap:SetMinWidth(targetW)
			end
			popup:InvalidateMeasure()
			popup:InvalidateLayout()
			popup:UpdateMeasure(10000, 10000)
			popup:SetBox(bBox:minx(), bBox:miny(), targetW, popup.box:sizey())

		else
			popup:SetBox(bBox:minx(), bBox:miny(), bBox:sizex(), bBox:sizey())
		end




		popup:InvalidateMeasure()
		popup:InvalidateLayout()
		popup:SetModal(true)
		ed:SetFocus(true)

	end

	OpenLoadoutPopup = function(anchorBtn)

		local desktop = container.desktop or container
		local existing = desktop:ResolveId("idDbFilterPopup")
		local wasSame = existing and existing.filter_key == "loadout"
		CloseFilterPopup()
		if wasSame then return end

		if sheetState.loadoutSearchInTitle == nil then sheetState.loadoutSearchInTitle = true end
		if sheetState.loadoutSearchInDesc == nil then sheetState.loadoutSearchInDesc = false end

		local bBox = anchorBtn.box
		local rowWrap, dropPanel, searchLbl, modeLbl

		local popup = XPopup:new({
			Id = "idDbFilterPopup",
			LayoutMethod = "VList",
			LayoutVSpacing = 0,
			Padding = box(0, 0, 0, 0),
			MinWidth = bBox:sizex(),
			MaxWidth = 1000,
			MinHeight = bBox:sizey(),
			MaxHeight = 1000,
			Background = RGBA(0, 0, 0, 0),
			FocusedBackground = RGBA(0, 0, 0, 0),
			BorderWidth = 0,
			ZOrder = 9999,
			HandleMouse = true,
			Anchor = bBox,
			AnchorType = "overlap",
			UpdateLayout = function(self)
				XPopup.UpdateLayout(self)
				local pw = self.box:sizex()
				local ph = self.box:sizey()
				local px = bBox:minx()
				local maxR = (scrollClip and scrollClip.box and scrollClip.box:maxx()) or (container and container.box and container.box:maxx()) or (px + pw)
				if px + pw > maxR then
					px = math.max(0, maxR - pw)
				end
				self:SetBox(px, bBox:miny(), pw, ph)
			end,

			OnMouseButtonDown = function(self, pt, button)
				local rb = rowWrap and rowWrap.box
				local db = dropPanel and dropPanel.box
				local inRow = rb and pt:x() >= rb:minx() and pt:x() <= rb:maxx() and pt:y() >= rb:miny() and pt:y() <= rb:maxy()
				local inDrop = db and pt:x() >= db:minx() and pt:x() <= db:maxx() and pt:y() >= db:miny() and pt:y() <= db:maxy()
				if inRow or inDrop then
					return XPopup.OnMouseButtonDown(self, pt, button)
				end
				CloseFilterPopup()
				return "break"
			end,
		}, desktop)

		popup.filter_key = "loadout"

		popup.anchor_btn = anchorBtn

		rowWrap = XWindow:new({
			Dock = "top",
			HAlign = "stretch",
			LayoutMethod = "HList",
			LayoutHSpacing = 6,
			MinWidth = bBox:sizex(),
			MaxWidth = 1000,
			MinHeight = bBox:sizey(),
			MaxHeight = bBox:sizey(),
			Background = RGB(26, 32, 25),
			BorderWidth = 2,
			BorderColor = RGB(230, 185, 70),
		}, popup)

		local clearTxtBtn = XTextButton:new({
			Dock = "right",
			Margins = box(16, 0, 0, 0),
			Text = "X",
			Translate = false,
			WordWrap = false,
			MinWidth = 24,
			MaxWidth = 24,
			TextStyle = "PDABrowserText",
			TextColor = RGB(255, 255, 255),
			RolloverTextColor = RGB(255, 255, 255),
			TextHAlign = "center",
			TextVAlign = "center",
			Background = RGB(150, 35, 35),
			FocusedBackground = RGB(150, 35, 35),
			RolloverBackground = RGB(195, 45, 45),
			PressedBackground = RGB(225, 55, 55),
			OnPress = function()
				ResetSingleColumnFilter("loadout")
			end,
		}, rowWrap)

		local ed = XEdit:new({
			Dock = "box",
			TextStyle = "PDABrowserText",
			TextColor = RGB(0, 0, 0),
			FocusedTextColor = RGB(0, 0, 0),
			RolloverTextColor = RGB(0, 0, 0),
			Background = RGB(255, 255, 255),
			FocusedBackground = RGB(255, 255, 255),
			RolloverBackground = RGB(255, 255, 255),
			BorderWidth = 1,
			BorderColor = RGB(120, 150, 100),
			Padding = box(4, 2, 4, 2),
			OnTextChanged = function(self)
				textSearchQueries.loadout = self:GetText()
				UpdateHeaderStyles()
				RenderRows()
			end,
		}, rowWrap)
		if (textSearchQueries.loadout or "") ~= "" then
			ed:SetText(textSearchQueries.loadout)
		end
		BindClearShortcuts(ed)

		dropPanel = XWindow:new({
			Dock = "top",
			HAlign = "left",
			LayoutMethod = "VList",
			LayoutVSpacing = 4,
			Padding = box(8, 8, 8, 8),
			Background = RGB(26, 32, 25),
			BorderWidth = 2,
			BorderColor = RGB(120, 145, 105),
		}, popup)


		local searchScopeRow = XWindow:new({
			LayoutMethod = "HList",
			LayoutHSpacing = 6,
			MinHeight = 28,
			MaxHeight = 28,
		}, dropPanel)

		searchLbl = XText:new({
			Text = "Suche:",
			Translate = false,
			WordWrap = false,
			TextStyle = "PDABrowserText",
			TextColor = RGB(255, 255, 255),
			TextVAlign = "center",
		}, searchScopeRow)
		searchLbl:SetText("Suche:")
		LockWhiteStaticLabel(searchLbl)


		XWindow:new({ Dock = "box" }, searchScopeRow)

		local scopeOpts = {
			{ key = "loadoutSearchInDesc",  label = "Beschreibung", marginR = 0 },
			{ key = "loadoutSearchInTitle", label = "Titel",        marginR = 6 },
		}
		local modeOpts = {
			{ id = "grouped", label = "Gerastert", marginR = 0 },
			{ id = "inline",  label = "Zusammen",  marginR = 6 },
		}
		local groupOpts = {
			{ id = "aimtab_weapons",        label = _InternalTranslate(T(246402498032, "Weapons")) },
			{ id = "aimtab_ammo",           label = _InternalTranslate(T(534632134365, "Ammo")) },
			{ id = "aimtab_armor",          label = _InternalTranslate(T(234000690408, "Armor")) },
			{ id = "aimtab_grenades",       label = "Handgrenades & Bombs" },
			{ id = "aimtab_combine",        label = "Combine / Modify / Manufacture" },
			{ id = "aimtab_tools",          label = _InternalTranslate(T(195052139991, "Tools")) },
			{ id = "aimtab_medical",        label = "Medical Items" },
			{ id = "aimtab_skillmags",      label = "Skillmagazines" },
			{ id = "aimtab_valuables",      label = "Valuables" },
			{ id = "aimtab_sellable_quest", label = "Sellable Quest Items" },
			{ id = "aimtab_quest",          label = "Quest Items" },
			{ id = "aimtab_useless",        label = "Useless Items" },
			{ id = "aimtab_other",         label = "Unsupported Mods" },
		}



		local searchScopeBtns, modeBtns, groupBtns = {}, {}, {}
		local allLoadoutBtn

		local function RefreshLoadoutPopupBtns()
			for _, sOpt in ipairs(scopeOpts) do
				local active = sheetState[sOpt.key] and true or false
				searchScopeBtns[sOpt.key]:SetText(FormatCheckLabel(active, sOpt.label))
				StyleFilterOptionBtn(searchScopeBtns[sOpt.key], active)
				searchScopeBtns[sOpt.key]:SetTextColor(RGB(255, 255, 255))
			end
			for _, o in ipairs(modeOpts) do
				local active = (loadoutLayoutMode == o.id)
				modeBtns[o.id]:SetText(FormatCheckLabel(active, o.label))
				StyleFilterOptionBtn(modeBtns[o.id], active)
				modeBtns[o.id]:SetTextColor(RGB(255, 255, 255))
			end
			local allSel = AreAllLoadoutGroupsSelected()
			if allLoadoutBtn then
				allLoadoutBtn:SetText(FormatCheckLabel(allSel, _InternalTranslate(T(470357587467, "All"))))
				StyleFilterOptionBtn(allLoadoutBtn, allSel)
				allLoadoutBtn:SetTextColor(RGB(255, 255, 255))
			end

			for _, g in ipairs(groupOpts) do
				local active = loadoutGroupFilters[g.id] and true or false
				groupBtns[g.id]:SetText(FormatCheckLabel(active, g.label))
				StyleFilterOptionBtn(groupBtns[g.id], active)
				groupBtns[g.id]:SetTextColor(RGB(255, 255, 255))
			end
		end


		for _, sOpt in ipairs(scopeOpts) do
			searchScopeBtns[sOpt.key] = XTextButton:new({
				Dock = "right",
				Margins = box(0, 0, sOpt.marginR or 0, 0),
				Text = "",
				Translate = false,
				WordWrap = false,
				Padding = box(6, 3, 6, 3),
				TextStyle = "PDABrowserText",
				TextColor = RGB(255, 255, 255),
				TextHAlign = "left",
				OnPress = function()
					sheetState[sOpt.key] = not sheetState[sOpt.key]
					RefreshLoadoutPopupBtns()
					UpdateHeaderStyles()
					RenderRows()
				end,
			}, searchScopeRow)
		end

		XWindow:new({ Margins = box(0, 3, 0, 3), MinHeight = 1, MaxHeight = 1, Background = RGB(120, 140, 105) }, dropPanel)

		local modeRow = XWindow:new({ LayoutMethod = "HList", LayoutHSpacing = 6, MinHeight = 28, MaxHeight = 28 }, dropPanel)
		modeLbl = XText:new({ Text = "Symbole:", Translate = false, WordWrap = false, TextStyle = "PDABrowserText", TextColor = RGB(255, 255, 255), TextVAlign = "center" }, modeRow)
		modeLbl:SetText("Symbole:")
		LockWhiteStaticLabel(modeLbl)

		XWindow:new({ Dock = "box" }, modeRow)

		for _, o in ipairs(modeOpts) do
			modeBtns[o.id] = XTextButton:new({
				Dock = "right",
				Margins = box(0, 0, o.marginR or 0, 0),
				Text = "",
				Translate = false,
				WordWrap = false,
				Padding = box(6, 3, 6, 3),
				TextStyle = "PDABrowserText",
				TextColor = RGB(255, 255, 255),
				TextHAlign = "left",
				OnPress = function()
					if loadoutLayoutMode ~= o.id then
						loadoutLayoutMode = o.id
						sheetState.loadoutLayoutMode = loadoutLayoutMode
						mercs = CollectAllMercsAndRPCs(statMode ~= "start")
						RecalcLoadoutColumnWidth()
						if ApplyColumnVisibility then ApplyColumnVisibility() end
						RefreshLoadoutPopupBtns()
						UpdateHeaderStyles()
						RenderRows()
					end
				end,
			}, modeRow)
		end

		XWindow:new({ Margins = box(0, 3, 0, 3), MinHeight = 1, MaxHeight = 1, Background = RGB(120, 140, 105) }, dropPanel)

		allLoadoutBtn = XTextButton:new({
			Text = "",
			Translate = false,
			WordWrap = false,
			Padding = box(4, 3, 4, 3),
			TextStyle = "PDABrowserText",
			TextColor = RGB(255, 255, 255),
			TextHAlign = "left",
			Background = RGB(45, 62, 42),
			FocusedBackground = RGB(45, 62, 42),
			RolloverBackground = RGB(65, 90, 60),
			PressedBackground = RGB(65, 90, 60),
			OnPress = function()
				local targetState = not AreAllLoadoutGroupsSelected()
				for _, g in ipairs(groupOpts) do loadoutGroupFilters[g.id] = targetState end
				mercs = CollectAllMercsAndRPCs(statMode ~= "start")
				RecalcLoadoutColumnWidth()
				if ApplyColumnVisibility then ApplyColumnVisibility() end
				RefreshLoadoutPopupBtns()
				UpdateHeaderStyles()
				RenderRows()
			end,
		}, dropPanel)

		for _, g in ipairs(groupOpts) do
			groupBtns[g.id] = XTextButton:new({
				Text = "",
				Translate = false,
				WordWrap = false,
				Padding = box(6, 4, 6, 4),
				TextStyle = "PDABrowserText",
				TextColor = RGB(255, 255, 255),
				TextHAlign = "left",
				OnPress = function()
					loadoutGroupFilters[g.id] = not loadoutGroupFilters[g.id]
					mercs = CollectAllMercsAndRPCs(statMode ~= "start")
					RecalcLoadoutColumnWidth()
					if ApplyColumnVisibility then ApplyColumnVisibility() end
					RefreshLoadoutPopupBtns()
					UpdateHeaderStyles()
					RenderRows()
				end,
			}, dropPanel)
		end

		RefreshLoadoutPopupBtns()

		popup.OnShortcut = function(self, shortcut, source, ...)
			if shortcut == "Escape" then CloseFilterPopup() return "break" end
			return XPopup.OnShortcut(self, shortcut, source, ...)
		end
		popup:Open()
		ed:SetTextColor(RGB(0, 0, 0))
		if ed.SetFocusedTextColor then ed:SetFocusedTextColor(RGB(0, 0, 0)) end
		if ed.SetRolloverTextColor then ed:SetRolloverTextColor(RGB(0, 0, 0)) end
		clearTxtBtn:SetTextColor(RGB(255, 255, 255))
		searchLbl:SetTextColor(RGB(255, 255, 255))
		modeLbl:SetTextColor(RGB(255, 255, 255))
		allLoadoutBtn:SetTextColor(RGB(255, 255, 255))
		for _, b in pairs(searchScopeBtns) do b:SetTextColor(RGB(255, 255, 255)) end
		for _, b in pairs(modeBtns) do b:SetTextColor(RGB(255, 255, 255)) end
		for _, b in pairs(groupBtns) do b:SetTextColor(RGB(255, 255, 255)) end
		local singleBtns = { allLoadoutBtn }
		for _, b in pairs(groupBtns) do table.insert(singleBtns, b) end
		local scopeList, modeList = {}, {}
		for _, b in pairs(searchScopeBtns) do table.insert(scopeList, b) end
		for _, b in pairs(modeBtns) do table.insert(modeList, b) end
		local targetW = LockPopupWidthToBold(dropPanel, singleBtns, {
			{ lbl = searchLbl, btns = scopeList },
			{ lbl = modeLbl, btns = modeList },
		}, 8)

		if targetW > 0 then
			dropPanel:SetMinWidth(targetW)
			popup:SetMinWidth(targetW)
			rowWrap:SetMinWidth(targetW)
		end
		popup:InvalidateMeasure()
		popup:InvalidateLayout()
		popup:UpdateMeasure(10000, 10000)
		local popW = targetW




		local popH = popup.box:sizey()
		local maxRight = (scrollClip and scrollClip.box and scrollClip.box:maxx()) or (container and container.box and container.box:maxx()) or (bBox:minx() + popW)
		local popX = bBox:minx()
		if popX + popW > maxRight then
			popX = math.max(0, maxRight - popW)
		end
		popup:SetBox(popX, bBox:miny(), popW, popH)
		popup:InvalidateMeasure()
		popup:InvalidateLayout()
		popup:SetModal(true)
		ed:SetFocus(true)

	end

	local function OpenSalaryPopup(anchorBtn)





		local desktop = container.desktop or container
		local existing = desktop:ResolveId("idDbFilterPopup")
		local wasSame = existing and existing.filter_key == "salary"
		CloseFilterPopup()
		if wasSame then return end

		local popup = XPopup:new({
			Id = "idDbFilterPopup",
			LayoutMethod = "VList",
			LayoutVSpacing = 4,
			Padding = box(8, 8, 8, 8),
			Background = RGB(26, 32, 25),
			FocusedBackground = RGB(26, 32, 25),
			BorderWidth = 2,
			BorderColor = RGB(120, 145, 105),
			ZOrder = 9999,
			HandleMouse = true,
			Anchor = anchorBtn.box,
			AnchorType = "drop",
			OnMouseButtonDown = function(self, pt, button)
				if not self:PointInWindow(pt) then
					CloseFilterPopup()
					return "break"
				end
				return XPopup.OnMouseButtonDown(self, pt, button)
			end,
		}, desktop)
		popup.filter_key = "salary"


		popup.anchor_btn = anchorBtn


		local opts = {
			{ id = "daily_disc", label = "Täglich (+14 Tage Rabatt - KV)" },
			{ id = "7d", label = "7 Tage + Krankenversicherung" },
			{ id = "14d", label = "14 Tage + Krankenversicherung" },
		}

		local optBtns = {}
		local function RefreshOptTexts()
			for _, o in ipairs(opts) do
				local active = (salaryMode == o.id)
				optBtns[o.id]:SetText(FormatCheckLabel(active, o.label))
				StyleFilterOptionBtn(optBtns[o.id], active)
			end
		end


		local salClearBtn
		for i, o in ipairs(opts) do
			local rowParent = popup
			if i == 1 then
				rowParent = XWindow:new({
					LayoutMethod = "HList",
					LayoutHSpacing = 8,
				}, popup)
				salClearBtn = XTextButton:new({
					Dock = "right",
					Margins = box(16, 0, 0, 0),
					Text = "X",

					Translate = false,
					WordWrap = false,
					MinWidth = 24,
					MaxWidth = 24,
					MinHeight = 24,
					MaxHeight = 24,
					TextStyle = "PDABrowserText",
					TextColor = RGB(255, 255, 255),
					RolloverTextColor = RGB(255, 255, 255),
					TextHAlign = "center",
					TextVAlign = "center",
					Background = RGB(150, 35, 35),
					FocusedBackground = RGB(150, 35, 35),
					RolloverBackground = RGB(195, 45, 45),
					PressedBackground = RGB(225, 55, 55),
					OnPress = function()
						ResetSingleColumnFilter("salary")
					end,
				}, rowParent)
			end
			local btn = XTextButton:new({
				Dock = (i == 1) and "box" or nil,
				Text = "",
				Translate = false,
				WordWrap = false,
				Padding = box(6, 4, 6, 4),
				TextStyle = "PDABrowserText",
				TextColor = RGB(255, 255, 255),
				TextHAlign = "left",
				OnPress = function()
					if salaryMode ~= o.id then
						salaryMode = o.id
						sheetState.salaryMode = salaryMode
						RefreshOptTexts()
						UpdateHeaderStyles()
						RenderRows()
					end
				end,




			}, rowParent)
			optBtns[o.id] = btn
		end

		RefreshOptTexts()
		popup.OnShortcut = function(self, shortcut, source, ...)
			if shortcut == "Escape" then
				CloseFilterPopup()
				return "break"
			end
			return XPopup.OnShortcut(self, shortcut, source, ...)
		end
		popup:Open()
		if salClearBtn then salClearBtn:SetTextColor(RGB(255, 255, 255)) end
		local salList = {}
		for _, b in pairs(optBtns) do
			b:SetTextColor(RGB(255, 255, 255))
			table.insert(salList, b)
		end
		local salW = LockPopupWidthToBold(popup, salList, {
			{ btns = { salClearBtn }, extraFixedW = 30 },
		}, 8)


		if salW > 0 then
			popup:SetMinWidth(salW)
		end
		popup:InvalidateMeasure()
		popup:InvalidateLayout()
		popup:UpdateMeasure(10000, 10000)
		if popup.box and salW > 0 then
			popup:SetBox(popup.box:minx(), popup.box:miny(), salW, popup.box:sizey())
		end

		popup:SetModal(true)


		popup:SetFocus(true)
	end

	local function OpenStatPopup(colKey, anchorBtn)

		local desktop = container.desktop or container
		local existing = desktop:ResolveId("idDbFilterPopup")
		local wasSame = existing and existing.filter_key == colKey
		CloseFilterPopup()
		if wasSame then return end

		statFilters[colKey] = statFilters[colKey] or {}
		local sf = statFilters[colKey]

		local popup = XPopup:new({
			Id = "idDbFilterPopup",
			LayoutMethod = "VList",
			LayoutVSpacing = 6,
			Padding = box(8, 8, 8, 8),
			MinWidth = 175,
			Background = RGB(26, 32, 25),
			FocusedBackground = RGB(26, 32, 25),
			BorderWidth = 2,
			BorderColor = RGB(120, 145, 105),
			ZOrder = 9999,
			HandleMouse = true,
			Anchor = anchorBtn.box,
			AnchorType = "drop",
			OnMouseButtonDown = function(self, pt, button)
				if not self:PointInWindow(pt) then
					CloseFilterPopup()
					return "break"
				end
				return XPopup.OnMouseButtonDown(self, pt, button)
			end,
		}, desktop)
		popup.filter_key = colKey
		popup.anchor_btn = anchorBtn

		local function MakeRow(lblText, fieldName, withClearBtn)

			local r = XWindow:new({
				LayoutMethod = "HList",
				LayoutHSpacing = 6,
			}, popup)
			if withClearBtn then
				local xb = XTextButton:new({
					Dock = "right",
					Margins = box(16, 0, 0, 0),
					Text = "X",

					Translate = false,
					WordWrap = false,
					MinWidth = 24,
					MaxWidth = 24,
					MinHeight = 24,
					MaxHeight = 24,
					TextStyle = "PDABrowserText",
					TextColor = RGB(255, 255, 255),
					RolloverTextColor = RGB(255, 255, 255),
					TextHAlign = "center",
					TextVAlign = "center",
					Background = RGB(150, 35, 35),
					FocusedBackground = RGB(150, 35, 35),
					RolloverBackground = RGB(195, 45, 45),
					PressedBackground = RGB(225, 55, 55),
					OnPress = function()
						ResetSingleColumnFilter(colKey)
					end,
				}, r)
				xb:SetTextColor(RGB(255, 255, 255))
			end

			local lbl = XText:new({
				Text = lblText,
				Translate = false,
				WordWrap = false,
				MinWidth = 42,
				TextStyle = "PDABrowserText",
				TextColor = RGB(255, 255, 255),
				TextVAlign = "center",
			}, r)
			lbl:SetText(lblText)
			LockWhiteStaticLabel(lbl)
			local function SetStatRowHover(on)
				if lbl.SetTextStyle then
					lbl:SetTextStyle(on and "PDABrowserTextLightBold" or "PDABrowserText")
				end
				if lbl.SetTextColor then
					lbl:SetTextColor(RGB(255, 255, 255))
				end
				lbl:Invalidate()
			end
			if r and r.SetHandleMouse then
				r:SetHandleMouse(true)
				r.OnSetRollover = function(self, rollover)
					XWindow.OnSetRollover(self, rollover)
					SetStatRowHover(rollover)
				end
			end








-- Teil 7






			local ed = XEdit:new({
				MinWidth = 65,
				MaxWidth = 65,
				TextStyle = "PDABrowserText",
				TextColor = RGB(0, 0, 0),
				FocusedTextColor = RGB(0, 0, 0),
				RolloverTextColor = RGB(0, 0, 0),
				Background = RGB(255, 255, 255),
				FocusedBackground = RGB(255, 255, 255),
				RolloverBackground = RGB(255, 255, 255),
				BorderWidth = 1,
				BorderColor = RGB(120, 150, 100),
				Padding = box(4, 2, 4, 2),

				OnTextChanged = function(self)
					local num = tonumber(self:GetText())
					if num then
						local maxLim = (colKey == "level") and 10 or 100
						num = Clamp(math.floor(num), 0, maxLim)
					end
					sf[fieldName] = num
					UpdateHeaderStyles()
					RenderRows()
				end,
			}, r)
			if sf[fieldName] then
				ed:SetText(tostring(sf[fieldName]))
			end
			local origEdRollover = ed.OnSetRollover
			ed.OnSetRollover = function(self, rollover)
				if origEdRollover then
					origEdRollover(self, rollover)
				end
				SetStatRowHover(rollover or (r and r.rollover))
			end
			return ed

		end

		local minEd = MakeRow("Min.", "min", true)
		local maxEd = MakeRow("Max.", "max", false)

		BindClearShortcuts(minEd)
		BindClearShortcuts(maxEd)

		popup:Open()
		minEd:SetTextColor(RGB(0, 0, 0))
		maxEd:SetTextColor(RGB(0, 0, 0))
		if minEd.SetFocusedTextColor then
			minEd:SetFocusedTextColor(RGB(0, 0, 0))
		end
		if maxEd.SetFocusedTextColor then
			maxEd:SetFocusedTextColor(RGB(0, 0, 0))
		end
		if minEd.SetRolloverTextColor then
			minEd:SetRolloverTextColor(RGB(0, 0, 0))
		end
		if maxEd.SetRolloverTextColor then
			maxEd:SetRolloverTextColor(RGB(0, 0, 0))
		end

		popup:SetModal(true)
		minEd:SetFocus(true)

	end

	local function OpenStatModePopup(anchorBtn, forceKeepOpen)
		local desktop = container.desktop or container
		local existing = desktop:ResolveId("idDbFilterPopup")
		local wasSame = existing and existing.filter_key == "stat_mode"
		local savedAnchorBox = existing and existing.Anchor
		CloseFilterPopup()
		if wasSame and not forceKeepOpen then return end

		local useAnchor = (anchorBtn and anchorBtn.box and anchorBtn.box:sizex() > 0) and anchorBtn.box or savedAnchorBox
		local popup = XPopup:new({
			Id = "idDbFilterPopup",
			LayoutMethod = "VList",
			LayoutVSpacing = 4,
			Padding = box(8, 8, 8, 8),
			Background = RGB(26, 32, 25),
			FocusedBackground = RGB(26, 32, 25),
			BorderWidth = 2,
			BorderColor = RGB(120, 145, 105),
			ZOrder = 9999,
			HandleMouse = true,
			Anchor = useAnchor,
			AnchorType = "drop",


			OnMouseButtonDown = function(self, pt, button)
				if not self:PointInWindow(pt) then
					CloseFilterPopup()
					return "break"
				end
				return XPopup.OnMouseButtonDown(self, pt, button)
			end,
		}, desktop)
		popup.filter_key = "stat_mode"
		popup.anchor_btn = anchorBtn


		local dataRow = XWindow:new({
			LayoutMethod = "HList",
			LayoutHSpacing = 6,
			MinHeight = 28,
			MaxHeight = 28,
		}, popup)

		local dataLbl = XText:new({
			Text = "Daten:",
			Translate = false,
			WordWrap = false,
			TextStyle = "PDABrowserText",
			TextColor = RGB(255, 255, 255),
			TextVAlign = "center",
		}, dataRow)
		dataLbl:SetText("Daten:")
		LockWhiteStaticLabel(dataLbl)


		XWindow:new({
			Dock = "box",
		}, dataRow)

		local opts = {
			{ id = "current", label = "Aktuelle",   marginR = 0 },
			{ id = "start",   label = "Spielstart", marginR = 6 },
		}

		local optBtns = {}
		local function RefreshModeBtns()
			for _, o in ipairs(opts) do
				local active = (statMode == o.id)
				optBtns[o.id]:SetText(FormatCheckLabel(active, o.label))
				StyleFilterOptionBtn(optBtns[o.id], active)
				optBtns[o.id]:SetTextColor(RGB(255, 255, 255))
			end
		end


		for _, o in ipairs(opts) do
			local btn = XTextButton:new({
				Dock = "right",
				Margins = box(0, 0, o.marginR or 0, 0),
				Text = "",
				Translate = false,
				WordWrap = false,
				Padding = box(6, 3, 6, 3),
				TextStyle = "PDABrowserText",
				TextColor = RGB(255, 255, 255),
				TextHAlign = "left",
				OnPress = function()
					if statMode ~= o.id then
						statMode = o.id
						sheetState.statMode = statMode
						mercs = CollectAllMercsAndRPCs(statMode ~= "start")
						for _, m in ipairs(mercs) do
							for _, fk in ipairs({ "type", "tier" }) do
								local v = m[fk]
								if not seenVals[fk][v] then
									seenVals[fk][v] = true
									table.insert(filterValues[fk], v)
									activeFilters[fk][v] = not (fk == "type" and v == "NPC")
								end
							end
						end
						SortFilterValues("type", filterValues.type)
						SortFilterValues("tier", filterValues.tier)

						RefreshModeBtns()
						UpdateHeaderStyles()
						RenderRows()
					end
				end,
			}, dataRow)
			optBtns[o.id] = btn
		end

		RefreshModeBtns()

		XWindow:new({
			Margins = box(0, 3, 0, 3),
			MinHeight = 1,
			MaxHeight = 1,
			Background = RGB(120, 140, 105),
		}, popup)

		local teamRow = XWindow:new({
			LayoutMethod = "HList",
			LayoutHSpacing = 6,
			MinHeight = 28,
			MaxHeight = 28,
		}, popup)

		local teamLbl = XText:new({
			Text = "Only my team:",
			Translate = false,
			WordWrap = false,
			TextStyle = "PDABrowserText",
			TextColor = RGB(255, 255, 255),
			TextVAlign = "center",
		}, teamRow)
		teamLbl:SetText("Only my team:")
		LockWhiteStaticLabel(teamLbl)


		XWindow:new({
			Dock = "box",
		}, teamRow)

		local teamOpts = {
			{ val = false, label = "No",  marginR = 0 },
			{ val = true,  label = "Yes", marginR = 6 },
		}

		local teamBtns = {}
		local function RefreshTeamBtns()
			local curHired = sheetState.hiredOnly and true or false
			for _, to in ipairs(teamOpts) do
				local active = (curHired == to.val)
				teamBtns[to.label]:SetText(FormatCheckLabel(active, to.label))
				StyleFilterOptionBtn(teamBtns[to.label], active)
				teamBtns[to.label]:SetTextColor(RGB(255, 255, 255))
			end
		end


		for _, to in ipairs(teamOpts) do
			local tb = XTextButton:new({
				Dock = "right",
				Margins = box(0, 0, to.marginR or 0, 0),
				Text = "",
				Translate = false,
				WordWrap = false,
				Padding = box(6, 3, 6, 3),
				TextStyle = "PDABrowserText",
				TextColor = RGB(255, 255, 255),
				TextHAlign = "left",
				OnPress = function()
					if (sheetState.hiredOnly and true or false) ~= to.val then
						sheetState.hiredOnly = to.val
						RefreshTeamBtns()
						UpdateHeaderStyles()
						RenderRows()
					end
				end,
			}, teamRow)
			teamBtns[to.label] = tb
		end
		RefreshTeamBtns()


		XWindow:new({
			Margins = box(0, 3, 0, 3),
			MinHeight = 1,
			MaxHeight = 1,
			Background = RGB(120, 140, 105),
		}, popup)

		local colLabels = {

			type = "Typ",
			tier = "Tier",
			salary = "$",
			level = _InternalTranslate(T(141041371501, "Level")),
			hlt = _InternalTranslate(T(561192724204, "Health")),
			agi = _InternalTranslate(T(427915460935, "Agility")),
			dex = _InternalTranslate(T(460461870476, "Dexterity")),
			str = _InternalTranslate(T(736846833602, "Strength")),
			wis = _InternalTranslate(T(140562214443, "Wisdom")),
			ldr = _InternalTranslate(T(693671613488, "Leadership")),
			mrk = _InternalTranslate(T(616386794188, "Marksmanship")),
			mec = _InternalTranslate(T(302186486914, "Mechanical")),
			exp = _InternalTranslate(T(205333258567, "Explosives")),
			med = _InternalTranslate(T(295773259174, "Medical")),
			perks = "Talent, Fähigkeiten, Vorteile",
			relations = "Mag / Hasst (-)",
			loadout = _InternalTranslate(T(872907861571, "Loadout")),
		}


		local allColsBtn
		local colBtns = {}
		local function RefreshColBtns()
			local allVisible = true
			for idx = 3, #columns do
				local col = select(idx, table.unpack(columns))
				local k = col.key
				local lbl = colLabels[k] or col.label or k
				local b = colBtns[k]
				local active = not hiddenCols[k]
				if not active then
					allVisible = false
				end
				if b then
					b:SetText(FormatCheckLabel(active, lbl))
					StyleFilterOptionBtn(b, active)
					b:SetTextColor(RGB(255, 255, 255))
				end
			end
			if allColsBtn then
				allColsBtn:SetText(FormatCheckLabel(allVisible, "Alle"))
				StyleFilterOptionBtn(allColsBtn, allVisible)
				allColsBtn:SetTextColor(RGB(255, 255, 255))
			end


		end

		allColsBtn = XTextButton:new({
			Text = "",
			Translate = false,
			WordWrap = false,
			Padding = box(6, 2, 6, 2),
			TextStyle = "PDABrowserText",
			TextColor = RGB(255, 255, 255),
			TextHAlign = "left",
			Background = RGB(45, 62, 42),
			FocusedBackground = RGB(45, 62, 42),
			RolloverBackground = RGB(65, 90, 60),
			PressedBackground = RGB(65, 90, 60),
			OnPress = function()

				local anyHidden = false
				for idx = 3, #columns do
					local col = select(idx, table.unpack(columns))
					if hiddenCols[col.key] then
						anyHidden = true
						break
					end
				end
				for idx = 3, #columns do
					local col = select(idx, table.unpack(columns))
					hiddenCols[col.key] = not anyHidden
				end





-- Teil 8





				RefreshColBtns()
				if ApplyColumnVisibility then ApplyColumnVisibility() end
				UpdateHeaderStyles()
				RenderRows()
				if anyHidden and headerRow and headerRow._rebuildHeaderRow then
					headerRow._rebuildHeaderRow()
				end

			end,
		}, popup)


		for idx = 3, #columns do
			local col = select(idx, table.unpack(columns))
			local k = col.key
			local lbl = colLabels[k] or col.label or k
			local cBtn = XTextButton:new({
				Text = "",
				Translate = false,
				WordWrap = false,
				Padding = box(6, 2, 6, 2),
				TextStyle = "PDABrowserText",
				TextColor = RGB(255, 255, 255),
				TextHAlign = "left",
				OnPress = function()
					local wasHidden = hiddenCols[k] and true or false
					hiddenCols[k] = not wasHidden
					RefreshColBtns()
					if ApplyColumnVisibility then ApplyColumnVisibility() end
					UpdateHeaderStyles()
					RenderRows()
					if wasHidden and headerRow and headerRow._rebuildHeaderRow then
						headerRow._rebuildHeaderRow()
					end
				end,





			}, popup)
			colBtns[k] = cBtn
		end



		RefreshColBtns()

		popup.OnShortcut = function(self, shortcut, source, ...)

			if shortcut == "Escape" then
				CloseFilterPopup()
				return "break"
			end
			return XPopup.OnShortcut(self, shortcut, source, ...)
		end

		popup:Open()
		allColsBtn:SetTextColor(RGB(255, 255, 255))
		if dataLbl then dataLbl:SetTextColor(RGB(255, 255, 255)) end
		if teamLbl then teamLbl:SetTextColor(RGB(255, 255, 255)) end
		for _, b in pairs(optBtns) do b:SetTextColor(RGB(255, 255, 255)) end
		for _, b in pairs(teamBtns) do b:SetTextColor(RGB(255, 255, 255)) end
		for _, b in pairs(colBtns) do b:SetTextColor(RGB(255, 255, 255)) end
		local singleBtns = { allColsBtn }
		for _, b in pairs(colBtns) do table.insert(singleBtns, b) end
		local dataList, teamList = {}, {}
		for _, b in pairs(optBtns) do table.insert(dataList, b) end
		for _, b in pairs(teamBtns) do table.insert(teamList, b) end
		local smW = LockPopupWidthToBold(popup, singleBtns, {
			{ lbl = dataLbl, btns = dataList },
			{ lbl = teamLbl, btns = teamList },
		}, 8)
		if smW > 0 then
			popup:SetMinWidth(smW)
		end
		popup:InvalidateMeasure()
		popup:InvalidateLayout()
		popup:UpdateMeasure(10000, 10000)
		if popup.box and smW > 0 then
			popup:SetBox(popup.box:minx(), popup.box:miny(), smW, popup.box:sizey())
		end

		popup:SetModal(true)


		popup:SetFocus(true)
	end



	local function OpenFilterPopup(colKey, anchorBtn)

		local desktop = container.desktop or container
		local existing = desktop:ResolveId("idDbFilterPopup")
		local wasSame = existing and existing.filter_key == colKey
		CloseFilterPopup()
		if wasSame then return end

		local popup = XPopup:new({
			Id = "idDbFilterPopup",
			LayoutMethod = "VList",
			LayoutVSpacing = 4,
			Padding = box(8, 8, 8, 8),
			MinWidth = 175,
			Background = RGB(26, 32, 25),
			FocusedBackground = RGB(26, 32, 25),
			BorderWidth = 2,
			BorderColor = RGB(120, 145, 105),
			ZOrder = 9999,
			HandleMouse = true,
			Anchor = anchorBtn.box,
			AnchorType = "drop",
			OnMouseButtonDown = function(self, pt, button)
				if not self:PointInWindow(pt) then
					CloseFilterPopup()
					return "break"
				end
				return XPopup.OnMouseButtonDown(self, pt, button)
			end,
		}, desktop)
		popup.filter_key = colKey
		popup.anchor_btn = anchorBtn

		local vals = filterValues[colKey] or {}

		local itemCheckBtns = {}

		local function AreAllChecked()
			for _, v in ipairs(vals) do
				if not activeFilters[colKey][v] then return false end
			end
			return true
		end

		local masterRow = XWindow:new({
			LayoutMethod = "HList",
			LayoutHSpacing = 8,
		}, popup)

		local fltClearBtn = XTextButton:new({
			Dock = "right",
			Margins = box(16, 0, 0, 0),
			Text = "X",
			Translate = false,
			WordWrap = false,
			MinWidth = 24,
			MaxWidth = 24,
			MinHeight = 24,
			MaxHeight = 24,
			TextStyle = "PDABrowserText",
			TextColor = RGB(255, 255, 255),
			RolloverTextColor = RGB(255, 255, 255),
			TextHAlign = "center",
			TextVAlign = "center",
			Background = RGB(150, 35, 35),
			FocusedBackground = RGB(150, 35, 35),
			RolloverBackground = RGB(195, 45, 45),
			PressedBackground = RGB(225, 55, 55),
			OnPress = function()
				ResetSingleColumnFilter(colKey)
			end,
		}, masterRow)


		local masterBtn = XTextButton:new({
			Dock = "box",
			Text = "",
			Translate = false,
			WordWrap = false,
			Padding = box(4, 3, 4, 3),
			TextStyle = "PDABrowserText",
			TextColor = RGB(255, 255, 255),
			TextHAlign = "left",
			Background = RGB(45, 62, 42),
			FocusedBackground = RGB(45, 62, 42),
			RolloverBackground = RGB(65, 90, 60),
			PressedBackground = RGB(65, 90, 60),
		}, masterRow)

		local function RefreshFilterColors()
			for _, v in ipairs(vals) do
				local on = activeFilters[colKey][v]
				local b = itemCheckBtns[v]
				if b then
					b:SetText(FormatCheckLabel(on, GetFilterOptionLabel(colKey, v)))
					StyleFilterOptionBtn(b, on)
				end
			end
			local allTxt = _InternalTranslate(T(470357587467, "All"))
			local allChecked = AreAllChecked()
			masterBtn:SetText(FormatCheckLabel(allChecked, allTxt))
			StyleFilterOptionBtn(masterBtn, allChecked)

		end


		masterBtn.OnPress = function()
			local targetState = not AreAllChecked()
			for _, v in ipairs(vals) do
				activeFilters[colKey][v] = targetState
			end
			if colKey == "type" and headerRow and headerRow._rebuildHeaderRow then
				RefreshFilterColors()
				headerRow._rebuildHeaderRow()
			else
				RefreshFilterColors()
				UpdateHeaderStyles()
				RenderRows()
			end
		end

		for _, v in ipairs(vals) do
			local cb = XTextButton:new({
				Text = "",
				Translate = false,
				WordWrap = false,
				Padding = box(4, 2, 4, 2),
				TextStyle = "PDABrowserText",
				TextColor = RGB(255, 255, 255),
				TextHAlign = "left",
				OnPress = function()
					activeFilters[colKey][v] = not activeFilters[colKey][v]
					if colKey == "type" and headerRow and headerRow._rebuildHeaderRow then
						RefreshFilterColors()
						headerRow._rebuildHeaderRow()
					else
						RefreshFilterColors()
						UpdateHeaderStyles()
						RenderRows()
					end
				end,
			}, popup)
			itemCheckBtns[v] = cb
		end


		RefreshFilterColors()
		popup.OnShortcut = function(self, shortcut, source, ...)
			if shortcut == "Escape" then
				CloseFilterPopup()
				return "break"
			end
			return XPopup.OnShortcut(self, shortcut, source, ...)
		end
		popup:Open()
		fltClearBtn:SetTextColor(RGB(255, 255, 255))
		masterBtn:SetTextColor(RGB(255, 255, 255))
		local fltList = {}
		for _, b in pairs(itemCheckBtns) do
			b:SetTextColor(RGB(255, 255, 255))
			table.insert(fltList, b)
		end
		local fltW = LockPopupWidthToBold(popup, fltList, {
			{ btns = { masterBtn }, extraFixedW = 30 },
		}, 8)
		if fltW > 0 then
			popup:SetMinWidth(fltW)
		end
		popup:InvalidateMeasure()
		popup:InvalidateLayout()
		popup:UpdateMeasure(10000, 10000)
		if popup.box and fltW > 0 then
			popup:SetBox(popup.box:minx(), popup.box:miny(), fltW, popup.box:sizey())
		end


		popup:SetModal(true)

		popup:SetFocus(true)
	end

	local blinkState = true
	local headerTitleTexts = {}

	local ApplyColumnVisibility
	local function ResetAllFilters()
		CloseFilterPopup()
		for k in pairs(textSearchQueries) do
			textSearchQueries[k] = ""
		end
		for k in pairs(statFilters) do
			statFilters[k] = nil
		end
		salaryMode = "daily_disc"
		sheetState.salaryMode = salaryMode
		sheetState.perkSearchInTitle = true
		sheetState.perkSearchInDesc = false
		local needPerksRebuild = (perksLayoutMode ~= "inline") or not AreAllPerkGroupsSelected()
		local needLoadoutRebuild = (loadoutLayoutMode ~= "inline") or not IsDefaultLoadoutGroupsSelected()
		perksLayoutMode = "inline"
		loadoutLayoutMode = "inline"

		sheetState.perksLayoutMode = perksLayoutMode
		sheetState.loadoutLayoutMode = loadoutLayoutMode
		perkGroupFilters.talents = true
		perkGroupFilters.npc = true
		perkGroupFilters.traits = true
		perkGroupFilters.tiers = true
		ResetLoadoutGroupsToDefault()

		if needPerksRebuild or needLoadoutRebuild then
			mercs = CollectAllMercsAndRPCs(statMode ~= "start")
			RecalcPerksColumnWidth()
			RecalcLoadoutColumnWidth()
		end

		for k in pairs(hiddenCols) do
			hiddenCols[k] = nil
		end

		sheetState.hiredOnly = false
		for _, fk in ipairs({ "type", "tier" }) do
			for _, v in ipairs(filterValues[fk] or {}) do
				activeFilters[fk][v] = (fk ~= "type") or (v == "IMP" or v == "RPC" or v == "AIM")
			end
		end

		if headerRow and headerRow._rebuildHeaderRow then
			headerRow._rebuildHeaderRow()
		else
			if ApplyColumnVisibility then ApplyColumnVisibility() end
			UpdateHeaderStyles()
			RenderRows()
		end

	end

	local function ForceWhiteText(win)
		if not win then return end
		if win.Id == "idDbFilterPopup" then return end
		if win.SetTextColor and not table.find(headerArrowTexts, win) then
			win:SetTextColor(RGB(255, 255, 255))
		end
		for _, child in ipairs(win) do
			ForceWhiteText(child)
		end
	end





-- Teil 9





	local function RecalcLoadoutColumnWidth()
		local hCols = sheetState.hiddenCols or {}
		local maxCount = 1
		for _, m in ipairs(mercs) do
			local slots = CalcLoadoutSlots(m.loadoutData)
			if slots > maxCount then
				maxCount = slots
			end
		end
		local newW = math.max(44, maxCount * 32 + 10)
		for _, col in ipairs(columns) do
			if col.isLoadout then
				col.w = newW
				sheetState.colWidths[col.key] = newW
			end
		end
		local hBtn = headerButtons["loadout"]
		if hBtn and not hCols.loadout then
			hBtn:SetMinWidth(newW)
			hBtn:SetMaxWidth(newW)
		end
	end


	local function FormatMoneyValue(val)
		local n = tonumber(val) or 0
		local ok, txt = pcall(_InternalTranslate, T{114756924541, "$<money>", money = n})
		if ok and txt and txt ~= "" and not txt:find("<money>", 1, true) then
			return txt
		end
		local s = tostring(math.floor(n))
		local k
		while true do
			s, k = string.gsub(s, "^(-?%d+)(%d%d%d)", "%1.%2")
			if k == 0 then break end
		end
		return s .. " $"
	end


	local function RecalcTextColumnWidths()
		local probeTxt = XText:new({
			TextStyle = "PDABrowserText",
			WordWrap = false,
			Translate = false,
		}, container)
		if probeTxt and container and container.window_state == "open" then
			probeTxt:Open()
		end
		local function MeasureStr(str)
			local s = tostring(str or "")
			if s == "" then return 0 end
			local len = (utf8 and utf8.len and utf8.len(s)) or #s
			local est = len * 11
			if probeTxt and probeTxt.SetText and probeTxt.Measure and probeTxt.window_state == "open" then
				probeTxt:SetText(s)
				local w = probeTxt:Measure(10000, 100)
				if w and w > est then
					return w
				end
			end
			return est
		end



		local targetKeys = {
			name = true,
			type = true,
			tier = true,
			salary = true,
			level = true,
			likes = true,
		}

		for _, col in ipairs(columns) do
			if targetKeys[col.key] then
				local hdrTxt = col.isSalary and GetSalaryHeaderLabel() or col.label
				local maxW = MeasureStr(hdrTxt)
				if scrollArea and #scrollArea >= 2 then
					local ci
					for idx, c in ipairs(columns) do
						if c.key == col.key then ci = idx break end
					end
					if ci then
						for rowIdx = 2, #scrollArea do
							local row = scrollArea[rowIdx]
							local cell = row and row[ci]
							local txtCtrl = cell and cell[1]
							if txtCtrl and txtCtrl.GetText then
								local valStr = tostring(txtCtrl:GetText() or "")
								if valStr ~= "" then
									local w = MeasureStr(valStr)
									if w > maxW then
										maxW = w
									end
								end
							end
						end
					end
				elseif mercs then
					for _, m in ipairs(mercs) do
						local valStr = ""
						if col.key == "name" then
							valStr = tostring(m.name or "") .. ((m.nameRollover and m.nameRollover ~= "") and " *" or "")
						elseif col.key == "type" then

							valStr = GetFilterOptionLabel("type", m.type)
						elseif col.key == "tier" then
							valStr = GetFilterOptionLabel("tier", m.tier)
						elseif col.key == "salary" then
							valStr = FormatMoneyValue(GetSalaryValue(m))
						elseif col.key == "level" then
							valStr = tostring(m.level or "")
						elseif col.key == "likes" then
							valStr = tostring(m.likes or "")
						end
						if valStr ~= "" then
							local w = MeasureStr(valStr)
							if w > maxW then
								maxW = w
							end
						end
					end
				end
				col.w = math.max(44, maxW + 24)



				sheetState.colWidths[col.key] = col.w
				local hBtn = headerButtons[col.key]
				if hBtn and not (sheetState.hiddenCols and sheetState.hiddenCols[col.key]) then
					hBtn:SetMinWidth(col.w)
					hBtn:SetMaxWidth(col.w)
				end
			end
		end



		if probeTxt then
			probeTxt:delete()
		end
	end

	RecalcTextColumnWidths()




	UpdateHeaderStyles = function()
		for _, col in ipairs(columns) do
			local btn = headerButtons[col.key]
			if btn then
				local active = IsFilterActive(col.key)
				local isSorted = (col.key == sortKey)
				local bg = active and RGB(115, 85, 30) or (isSorted and RGB(62, 86, 56) or RGB(45, 62, 42))
				local roll = active and RGB(145, 108, 40) or (isSorted and RGB(78, 108, 70) or RGB(65, 90, 60))
				btn:SetBackground(bg)
				if btn.SetFocusedBackground then btn:SetFocusedBackground(bg) end
				if btn.SetRolloverBackground then btn:SetRolloverBackground(roll) end
				if btn.SetPressedBackground then btn:SetPressedBackground(roll) end
				btn:SetBorderColor(active and RGB(230, 185, 70) or (isSorted and RGB(175, 215, 140) or RGB(110, 130, 95)))
			end
			local titleTxt = headerTitleTexts[col.key]
			if titleTxt then
				titleTxt:SetTextColor(RGB(255, 255, 255))
			end
		end
	end

	RenderRows = function()

		for idx = #scrollArea, 2, -1 do
			scrollArea[idx]:delete()
		end

		local qName = string.lower(textSearchQueries.name or "")
		local qPerks = string.lower(textSearchQueries.perks or "")
		local qRel = string.lower(textSearchQueries.relations or "")
		local qLoadout = string.lower(textSearchQueries.loadout or "")
		local filtered = {}
		for _, m in ipairs(mercs) do
			local matchName = (qName == "") or (string.find(string.lower(m.name), qName, 1, true) ~= nil)
			local matchPerks = (qPerks == "")
			if not matchPerks then
				local inTitle = (sheetState.perkSearchInTitle ~= false)
				local inDesc = (sheetState.perkSearchInDesc == true)
				for _, pItem in ipairs(m.perksData or {}) do
					if not pItem.isEmptySlot then
						if inTitle and pItem.name and string.find(string.lower(pItem.name), qPerks, 1, true) then
							matchPerks = true
							break
						end
						if inDesc and pItem.descPlain and string.find(string.lower(pItem.descPlain), qPerks, 1, true) then
							matchPerks = true
							break
						end
					end
				end
			end







			local matchLoadout = (qLoadout == "")
			if not matchLoadout then
				local inTitle = (sheetState.loadoutSearchInTitle ~= false)
				local inDesc = (sheetState.loadoutSearchInDesc == true)
				for _, lItem in ipairs(m.loadoutData or {}) do
					if not lItem.isEmptySlot then
						if inTitle and lItem.name and string.find(string.lower(lItem.name), qLoadout, 1, true) then
							matchLoadout = true
							break
						end
						if inDesc and lItem.descPlain and string.find(string.lower(lItem.descPlain), qLoadout, 1, true) then
							matchLoadout = true
							break
						end
					end
				end
			end

			local matchRel = (qRel == "") or (string.find(string.lower(m.relations), qRel, 1, true) ~= nil)
			local matchStats = true
			for statKey, sf in pairs(statFilters) do
				local val = m[statKey] or 0
				if sf.min and val < sf.min then matchStats = false break end
				if sf.max and val > sf.max then matchStats = false break end
			end
			local matchHired = (not sheetState.hiredOnly) or (m.isHired == true)
			if matchHired and matchName and matchPerks and matchLoadout and matchRel and matchStats and activeFilters.type[m.type] and activeFilters.tier[m.tier] then
				table.insert(filtered, m)
			end
		end


		table.sort(filtered, function(a, b)
			if sortKey == "loadout" then
				local pa = a.loadoutSortParts or {}
				local pb = b.loadoutSortParts or {}
				local ea = (#pa == 0)
				local eb = (#pb == 0)
				if ea ~= eb then
					return not ea
				end
				local minLen = (#pa < #pb) and #pa or #pb
				for i = 1, minLen do
					if pa[i] ~= pb[i] then
						if sortAsc then
							return pa[i] < pb[i]
						else
							return pa[i] > pb[i]
						end
					end
				end
				if #pa ~= #pb then
					return #pa > #pb
				end
				return tostring(a.name):lower() < tostring(b.name):lower()
			end

			local va = (sortKey == "salary") and GetSalaryValue(a) or a[sortKey]
			local vb = (sortKey == "salary") and GetSalaryValue(b) or b[sortKey]
			if type(va) == "string" or type(vb) == "string" then
				va = tostring(va):lower()
				vb = tostring(vb):lower()
			end
			if va == vb then return tostring(a.name):lower() < tostring(b.name):lower() end
			if sortAsc then return va < vb else return va > vb end
		end)



		for _, col in ipairs(columns) do
			local isHidden = hiddenCols[col.key] and true or false
			local isSorted = (col.key == sortKey)
			local baseLabel = col.isSalary and GetSalaryHeaderLabel() or col.label
			local arrow = (not isHidden and isSorted) and (sortAsc and "▲" or "▼") or ""
			local arrCtrl = headerArrowTexts[col.key]
			if arrCtrl then
				arrCtrl:SetText(arrow)
				arrCtrl:SetTextColor(blinkState and RGB(255, 220, 75) or RGBA(0, 0, 0, 0))
			end
			local titleTxt = headerTitleTexts[col.key]
			if titleTxt then
				titleTxt:SetVisible(not isHidden)
				titleTxt:SetText(baseLabel)
				titleTxt:SetTextColor(RGB(255, 255, 255))
			end
		end
		if headerRow and container and container.window_state == "open" then
			PinStickyHeaders(scrollArea.OffsetX or 0, scrollArea.OffsetY or 0)
		end

		UpdateHeaderStyles()

		for i, m in ipairs(filtered) do
			local rowBg = (i % 2 == 0) and RGB(28, 33, 28) or RGB(20, 24, 20)
			local row = XWindow:new({
				LayoutMethod = "HList",
				MinHeight = 36,
				MaxHeight = 36,
				Background = rowBg,
			}, scrollArea)
			local c1 = CreatePortraitCell(row, m.portrait, imgColW)
			c1:SetBackground(rowBg)
			local hasNameTip = (m.nameRollover ~= nil and m.nameRollover ~= "")
			local c2
			if hasNameTip then
				c2 = XWindow:new({
					LayoutMethod = "HList",
					HandleMouse = true,
					MinWidth = colName.w,
					MaxWidth = colName.w,
					MinHeight = 36,
					MaxHeight = 36,
					Padding = box(6, 4, 6, 4),
					BorderWidth = 1,
					BorderColor = RGB(60, 65, 58),
					Background = rowBg,
					RolloverTemplate = "RolloverGeneric",
					RolloverAnchor = "top",
					RolloverTitle = Untranslated("Name Change"),
					RolloverText = Untranslated(m.nameRollover),
				}, row)
				local nameLbl = XText:new({
					Text = tostring(m.name or ""),
					Translate = false,
					WordWrap = false,
					HandleMouse = false,
					TextStyle = "PDABrowserText",
					TextColor = RGB(255, 255, 255),
					TextVAlign = "center",
				}, c2)
				nameLbl:SetText(tostring(m.name or ""))
				local starLbl = XText:new({
					Text = " *",
					Translate = false,
					WordWrap = false,
					HandleMouse = false,
					TextStyle = "PDABrowserTextHighlight",
					TextColor = RGB(255, 215, 0),
					RolloverTextColor = RGB(255, 215, 0),
					TextVAlign = "center",
				}, c2)
				starLbl:SetText(" *")
			else
				c2 = CreateCell(row, m.name, colName.w, false, rowBg)
			end



			if hiddenCols.name then

				c2:SetFoldWhenHidden(true)
				c2:SetBorderWidth(0)
				c2:SetPadding(box(0, 0, 0, 0))
				c2:SetMinWidth(0)
				c2:SetMaxWidth(0)
				c2:SetVisible(false)
			end
			for idx = 3, #columns do
				local col = select(idx, table.unpack(columns))
				local cell
				if col.isPerks then
					cell = CreatePerksCell(row, m.perksData, col.w)
				elseif col.isLoadout then
					cell = CreatePerksCell(row, m.loadoutData, col.w)
				elseif col.isSalary then
					cell = CreateCell(row, FormatMoneyValue(GetSalaryValue(m)), col.w, true, rowBg)

				elseif col.key == "tier" then
					cell = CreateCell(row, GetFilterOptionLabel("tier", m.tier), col.w, col.num, rowBg)
				else
					cell = CreateCell(row, m[col.key], col.w, col.num, rowBg)
				end


				if cell then
					if hiddenCols[col.key] then
						cell:SetFoldWhenHidden(true)
						cell:SetBorderWidth(0)
						cell:SetPadding(box(0, 0, 0, 0))
						cell:SetMinWidth(0)
						cell:SetMaxWidth(0)
						cell:SetVisible(false)
					else
						cell:SetVisible(true)
					end
				end
			end
		end

		if container.window_state == "open" then
			scrollArea:Open()
			ForceWhiteText(scrollArea)
			for i, m in ipairs(filtered) do
				if m.nameRollover and m.nameRollover ~= "" then
					local rWin = scrollArea[i + 1]
					local nCell = rWin and rWin[2]
					local starCtrl = nCell and nCell[2]
					if starCtrl and starCtrl.SetTextColor then
						starCtrl:SetTextColor(RGB(255, 215, 0))
					end
				end
			end

			scrollArea:InvalidateMeasure()


			scrollArea:InvalidateLayout()
		end
		PinStickyHeaders(scrollArea.OffsetX or 0, scrollArea.OffsetY or 0)


	end



	local function BuildHeaderBtn(col, parentWin)
		local sName, sHelp, sIcon
		if col.statId then
			sName, sHelp, sIcon = GetStatMeta(col.statId, col.label)
		end
		local hasRollover = (col.statId ~= nil) or col.isLevel
		local rTitle = col.isLevel and T(141041371501, "Level") or (sName and Untranslated(sName) or nil)
		local rText = col.isLevel and T(141041371502, "leer") or (sHelp and Untranslated(sHelp) or nil)

		local btn = XButton:new({
			LayoutMethod = "HList",
			LayoutHSpacing = 2,
			MinWidth = col.w,
			MaxWidth = col.w,
			MinHeight = 36,
			MaxHeight = 36,
			Padding = box(6, 2, 6, 2),

			BorderWidth = 1,
			BorderColor = RGB(110, 130, 95),
			Background = RGB(45, 62, 42),
			RolloverBackground = RGB(65, 90, 60),
			PressedBackground = RGB(85, 115, 80),
			RolloverTemplate = hasRollover and "RolloverGeneric" or nil,
			RolloverAnchor = hasRollover and "top" or nil,
			RolloverTitle = rTitle,
			RolloverText = rText,
			OnPress = function()
				CloseFilterPopup()
				if sortKey == col.key then
					sortAsc = not sortAsc
				else
					sortKey = col.key
					sortAsc = not col.num
				end
				sheetState.sortKey = sortKey
				sheetState.sortAsc = sortAsc

				RenderRows()
			end,

			OnMouseButtonDown = function(self, pt, button)
				if button == "R" then
					if col.key == "loadout" or col.isLoadout then
						OpenLoadoutPopup(self)
						return "break"
					elseif col.isSalary then
						OpenSalaryPopup(self)
						return "break"
					elseif col.isTextSearch then
						OpenTextSearchPopup(col.key, self)
						return "break"
					elseif col.filterable then
						OpenFilterPopup(col.key, self)
						return "break"
					elseif col.statId or col.isLevel then
						OpenStatPopup(col.key, self)
						return "break"
					end
				end
				return XButton.OnMouseButtonDown(self, pt, button)
			end,


		}, parentWin)


		btn:SetClip("self")

		if col.statId then
			local iconBox = XWindow:new({
				Dock = "box",
				HandleMouse = false,
			}, btn)

			XImage:new({
				Image = sIcon,
				ImageFit = "smallest",
				ImageColor = RGB(255, 255, 255),
				Desaturation = 0,
				HAlign = "center",
				VAlign = "center",
				MinWidth = 24,
				MaxWidth = 24,
				MinHeight = 24,
				MaxHeight = 24,
			}, iconBox)
		else
			local lblTxt = XText:new({
				Dock = "box",
				Clip = "parent",
				UseClipBox = true,
				Text = col.isSalary and GetSalaryHeaderLabel() or col.label,
				Translate = false,
				WordWrap = false,
				TextStyle = "PDABrowserText",
				TextColor = RGB(255, 255, 255),
				TextHAlign = (col.isLevel or not col.num) and "left" or "center",
				TextVAlign = "center",
				DrawWindow = function(self, clip_box)
					local sb = scrollClip and scrollClip.box
					if sb then
						local inter = IntersectRects(clip_box or sb, sb)
						if inter:sizex() <= 0 or inter:sizey() <= 0 then return end
						UIL.PushClipRect(inter)
						XText.DrawWindow(self, inter)
						UIL.PopClipRect()
					else
						XText.DrawWindow(self, clip_box)
					end
				end,
			}, btn)

			lblTxt:SetText(col.isSalary and GetSalaryHeaderLabel() or col.label)
			headerTitleTexts[col.key] = lblTxt
		end








-- Teil 10






		local arrTxt = XImage:new({
			Dock = "right",
			VAlign = "center",
			HAlign = "center",
			Margins = box(0, 0, 0, 0),
			MinWidth = 28,
			MaxWidth = 28,
			MinHeight = 28,
			MaxHeight = 28,
			ImageFit = "smallest",
			Image = "Mod/AIM_Uebersicht_Tab/Images/sort_arrow.png",
			SetText = function(self, txt)
				if txt == "▲" then
					self:SetVisible(true)
					self:SetAngle(0)
				elseif txt == "▼" then
					self:SetVisible(true)
					self:SetAngle(180 * 60)
				else
					self:SetVisible(false)
				end
			end,
			SetTextColor = function(self, col)
				self:SetImageColor(col == RGBA(0, 0, 0, 0) and RGBA(255, 255, 255, 0) or RGB(255, 255, 255))
			end,
		}, btn)
		arrTxt:SetVisible(false)
		headerArrowTexts[col.key] = arrTxt
		headerButtons[col.key] = btn
	end

	headerRow = XWindow:new({
		Id = "idDbHeaderRow",
		LayoutMethod = "HList",
		MinHeight = 36,
		MaxHeight = 36,
		Background = RGB(45, 62, 42),
		UpdateLayout = function(self)
			XWindow.UpdateLayout(self)
			if PinStickyHeaders and scrollArea then
				PinStickyHeaders(scrollArea.OffsetX or 0, scrollArea.OffsetY or 0)
			end
		end,
	}, scrollArea)





	local resetBtn = XButton:new({
		MinWidth = imgColW,
		MaxWidth = imgColW,
		MinHeight = 36,
		MaxHeight = 36,
		Padding = box(0, 0, 0, 0),
		BorderWidth = 1,
		BorderColor = RGB(110, 130, 95),
		Background = RGB(45, 62, 42),
		FocusedBackground = RGB(45, 62, 42),
		RolloverBackground = RGB(65, 90, 60),
		PressedBackground = RGB(85, 115, 80),
		RolloverTemplate = "RolloverGeneric",
		RolloverAnchor = "top",
		RolloverTitle = T(444444000002, "Reset filters"),
		RolloverText = T(444444000003, "A left-click resets all active filters and search fields to their default values."),
		OnPress = function()
			ResetAllFilters()
		end,
		OnMouseButtonDown = function(self, pt, button)
			if button == "R" then
				OpenStatModePopup(self)
				return "break"
			end
			return XButton.OnMouseButtonDown(self, pt, button)
		end,
		OnMouseButtonUp = function(self, pt, button)
			if button == "R" then
				return "break"
			end
			return XButton.OnMouseButtonUp(self, pt, button)
		end,

	}, headerRow)
	XImage:new({
		Image = "UI/PS5/Circle",
		ImageFit = "smallest",
		ImageColor = RGB(235, 65, 60),
		MinWidth = 22,
		MaxWidth = 22,
		MinHeight = 22,
		MaxHeight = 22,
		HAlign = "center",
		VAlign = "center",
	}, resetBtn)

	local function PopulateHeaderButtons()
		if RecalcAutoColWidths then RecalcAutoColWidths() end
		for idx = #headerRow, 2, -1 do



			headerRow[idx]:delete()
		end
		for k in pairs(headerButtons) do headerButtons[k] = nil end
		for k in pairs(headerTitleTexts) do headerTitleTexts[k] = nil end
		for k in pairs(headerArrowTexts) do headerArrowTexts[k] = nil end

		colName = columns[2]
		nameColW = hiddenCols.name and 0 or colName.w
		fixedLeftW = imgColW + nameColW
		BuildHeaderBtn(colName, headerRow)



		totalW = 0
		for idx = 3, #columns do
			local col = select(idx, table.unpack(columns))
			if not hiddenCols[col.key] then
				totalW = totalW + col.w
			end
			BuildHeaderBtn(col, headerRow)
		end
	end

	PopulateHeaderButtons()

	headerRow._rebuildHeaderRow = function()
		PopulateHeaderButtons()
		if container and container.window_state == "open" then
			headerRow:Open()
		end
		ApplyColumnVisibility()
		UpdateHeaderStyles()
		RenderRows()
		local desktop = container.desktop or container
		local openPop = desktop and desktop:ResolveId("idDbFilterPopup")
		if openPop and openPop.filter_key == "stat_mode" then
			openPop:SetZOrder(9999)
			openPop:SetModal(true)
			openPop:SetFocus(true)
		end
	end


	ApplyColumnVisibility = function()
		nameColW = hiddenCols.name and 0 or colName.w
		fixedLeftW = imgColW + nameColW
		if headerRow then
			totalW = 0
			for idx = 2, #columns do
				local col = select(idx, table.unpack(columns))
				local isHidden = hiddenCols[col.key] and true or false
				local cw = isHidden and 0 or col.w
				if idx >= 3 then
					totalW = totalW + cw
				end

				local hBtn = headerButtons[col.key]
				if hBtn then
					hBtn:SetFoldWhenHidden(true)
					hBtn:SetVisible(not isHidden)
					hBtn:SetMinWidth(cw)
					hBtn:SetMaxWidth(cw)
					hBtn:SetBorderWidth(isHidden and 0 or 1)
					hBtn:SetPadding(isHidden and box(0, 0, 0, 0) or box(6, 2, 6, 2))
					for _, ch in ipairs(hBtn) do
						ch:SetFoldWhenHidden(true)
						if isHidden then
							ch:SetVisible(false)
						elseif ch ~= headerArrowTexts[col.key] then
							ch:SetVisible(true)
							for _, sub in ipairs(ch) do
								sub:SetVisible(true)
							end
						else
							ch:SetVisible(col.key == sortKey)
						end
					end
				end






			end
			local hx = headerRow.box:minx()
			local hy = headerRow.box:miny()
			local hh = math.max(36, headerRow.box:sizey())
			local cx = hx
			if headerRow[1] then
				headerRow[1]:SetBox(cx, hy, imgColW, hh, true)
				cx = cx + imgColW
			end

			for idx = 2, #columns do
				local col = select(idx, table.unpack(columns))
				local hBtn = headerButtons[col.key]
				local isHidden = hiddenCols[col.key] and true or false
				local cw = isHidden and 0 or col.w
				if hBtn then
					hBtn:SetBox(cx, hy, cw, hh, true)
					if not isHidden then
						hBtn:Measure(cw, hh)
						hBtn:Layout(cx, hy, cw, hh)
					end
					cx = cx + cw
				end
			end
			headerRow:SetBox(hx, hy, cx - hx, hh, true)
			if container and container.window_state == "open" then
				headerRow:Measure(100000, 100000)
				headerRow:Layout(hx, hy, cx - hx, hh)
			end

			headerRow:InvalidateMeasure()
			headerRow:InvalidateLayout()
			PinStickyHeaders(scrollArea.OffsetX or 0, scrollArea.OffsetY or 0)




		end

		if bottomScrollRow then
			bottomScrollRow:SetMargins(box(fixedLeftW, 0, 0, 0))
		end
		if scrollArea then
			scrollArea:InvalidateMeasure()
			scrollArea:InvalidateLayout()
		end

	end

	container.OnLayoutComplete = function(self)
		PinStickyHeaders(scrollArea.OffsetX or 0, scrollArea.OffsetY or 0)
	end

	UpdateHeaderStyles()
	RenderRows()

	CreateRealTimeThread(function()
		while container and container.window_state == "open" do
			Sleep(450)
			if not container or container.window_state ~= "open" then break end
			if container:IsVisible() then
				blinkState = not blinkState
				local arrCtrl = headerArrowTexts[sortKey]
				if arrCtrl then
					arrCtrl:SetTextColor(blinkState and RGB(255, 220, 75) or RGBA(0, 0, 0, 0))
					arrCtrl:Invalidate()
				end
			end
		end
	end)

	local function KeyNameToVK(k)
		if type(k) == "number" then return k end
		if type(k) ~= "string" or not const then return nil end
		local clean = k:gsub("^[%+%-]", "")
		return const["vk" .. clean] or const["vk" .. clean:upper()]
	end

	local function IsActionPressed(actionId, fallbackKeys)
		local keys = GetShortcutAction and GetShortcutAction(actionId)
		if type(keys) == "table" and terminal and terminal.IsKeyPressed then
			for _, k in ipairs(keys) do
				local vk = KeyNameToVK(k)
				if vk and terminal.IsKeyPressed(vk) then
					return true
				end
			end
		end
		if fallbackKeys and terminal and terminal.IsKeyPressed then
			for _, vk in ipairs(fallbackKeys) do
				if vk and terminal.IsKeyPressed(vk) then
					return true
				end
			end
		end
		return false
	end

	local dlgCamBlock = GetDialog and GetDialog(container)
	if dlgCamBlock and dlgCamBlock.actionPanDown then
		dlgCamBlock.actionPanDown = nil
	end


	local function IsUniversalPanPressed(actionId, fallbackVk1, fallbackVk2)
		if not terminal or not terminal.IsKeyPressed then return false end
		if fallbackVk1 and fallbackVk1 ~= 0 and terminal.IsKeyPressed(fallbackVk1) then return true end
		if fallbackVk2 and fallbackVk2 ~= 0 and terminal.IsKeyPressed(fallbackVk2) then return true end
		if GetShortcuts and VKStrNameseverse then
			local list = GetShortcuts(actionId)
			if type(list) == "table" then
				local k1, k2 = list[1], list[2]
				local vk1 = k1 and VKStrNameseverse[k1] or 0
				local vk2 = k2 and VKStrNameseverse[k2] or 0
				if (vk1 ~= 0 and terminal.IsKeyPressed(vk1)) or (vk2 ~= 0 and terminal.IsKeyPressed(vk2)) then
					return true
				end
			end
		end
		return false
	end

	local lastPanStepTick = 0
	local function DoCameraKeyStep()
		if not container or container.window_state ~= "open" or not container:IsVisible() then
			lastPanStepTick = 0
			return false
		end
		local desktop = container.desktop
		local focus = desktop and desktop.keyboard_focus
		if focus and IsKindOf(focus, "XEdit") then
			lastPanStepTick = 0
			return false
		end
		local up = IsUniversalPanPressed("actionPanUp", const and const.vkW, const and const.vkUp)
		local down = IsUniversalPanPressed("actionPanDown", const and const.vkS, const and const.vkDown)
		local left = IsUniversalPanPressed("actionPanLeft", const and const.vkA, const and const.vkLeft)
		local right = IsUniversalPanPressed("actionPanRight", const and const.vkD, const and const.vkRight)
		if not (up or down or left or right) then
			lastPanStepTick = 0
			return false
		end
		local now = GetPreciseTicks and GetPreciseTicks() or 0
		if now > 0 and lastPanStepTick > 0 and (now - lastPanStepTick) < 22 then
			return true
		end
		local dt = (now > 0 and lastPanStepTick > 0 and (now - lastPanStepTick) < 250) and (now - lastPanStepTick) or 25
		if now > 0 then lastPanStepTick = now end
		local step = math.max(24, math.floor(32 * (dt / 25)))
		local maxY = math.max(0, scrollArea.scroll_range_y - scrollArea.content_box:sizey())
		local dx, dy = 0, 0
		if up then dy = dy - step end
		if down then dy = dy + step end
		if left then dx = dx - step end
		if right then dx = dx + step end


		if dx ~= 0 or dy ~= 0 then
			local visContentW = 0
			for idx = 3, #columns do
				local col = select(idx, table.unpack(columns))
				if not hiddenCols[col.key] then visContentW = visContentW + col.w end
			end
			local availW = (scrollClip and scrollClip.box:sizex() or 0) - fixedLeftW
			local maxX = math.max(0, visContentW - availW)
			if maxX <= 0 then dx = 0 end
			local nx = Clamp((scrollArea.OffsetX or 0) + dx, 0, maxX)
			local ny = Clamp((scrollArea.OffsetY or 0) + dy, 0, maxY)
			if nx ~= (scrollArea.OffsetX or 0) or ny ~= (scrollArea.OffsetY or 0) then
				scrollArea:ScrollTo(nx, ny)
				return true
			end
		end

		return true
	end


	local origScrollAreaShortcut = scrollArea.OnShortcut
	scrollArea.OnShortcut = function(self, shortcut, source, ...)
		if DoCameraKeyStep() then
			return "break"
		end
		if origScrollAreaShortcut then
			return origScrollAreaShortcut(self, shortcut, source, ...)
		end
	end

	local origContainerShortcut = container.OnShortcut
	container.OnShortcut = function(self, shortcut, source, ...)
		if DoCameraKeyStep() then
			return "break"
		end
		if origContainerShortcut then
			return origContainerShortcut(self, shortcut, source, ...)
		end
	end

	CreateRealTimeThread(function()
		while container and container.window_state ~= "destroying" and container.window_state ~= "closed" do
			Sleep(16)
			if not container or container.window_state == "destroying" or container.window_state == "closed" then break end
			if container.window_state == "open" then
				DoCameraKeyStep()
			end
		end
	end)




	local function HookTextClip(win, getClipBox, forceDrawClip)
		if not win then return end
		if (IsKindOf(win, "XText") or IsKindOf(win, "XImage") or IsKindOf(win, "XContextImage") or win.text ~= nil) and not win._clipHooked then
			win._clipHooked = true
			win.Clip = "parent"
			win.UseClipBox = true
			if forceDrawClip or IsKindOf(win, "XImage") or IsKindOf(win, "XContextImage") then
				local baseDraw = win.DrawWindow
				win.DrawWindow = function(self, clip_box)
					local cb = getClipBox()
					if cb and cb:sizex() > 0 and cb:sizey() > 0 then
						local inter = IntersectRects(clip_box or cb, cb)
						if inter:sizex() > 0 and inter:sizey() > 0 then
							UIL.PushClipRect(inter)
							baseDraw(self, inter)
							UIL.PopClipRect()
						end
					end
				end
			end
		end

		for _, ch in ipairs(win) do
			HookTextClip(ch, getClipBox, forceDrawClip)
		end
	end


	local origScrollDrawChildren = scrollArea.DrawChildren
	scrollArea.DrawChildren = function(self, clip_box)
		local sTop = clip_box and clip_box:miny() or 0
		local sBot = clip_box and clip_box:maxy() or 99999
		for rowIdx = 2, #self do
			local row = self[rowIdx]
			if row and row.visible then
				local rb = row.box
				if not rb or (rb:maxy() >= sTop and rb:miny() <= sBot) then
					row:DrawWindow(clip_box)
				end
			end
		end
		if headerRow and headerRow.visible then
			headerRow:DrawWindow(clip_box)
		end
	end


	local origScrollGetMouseTarget = scrollArea.GetMouseTarget
	scrollArea.GetMouseTarget = function(self, pt)
		if headerRow and headerRow.visible and headerRow:PointInWindow(pt) then
			for idx = 1, math.min(2, #headerRow) do
				local hChild = headerRow[idx]
				if hChild and hChild.visible and hChild:PointInWindow(pt) then
					local target, cursor = hChild:GetMouseTarget(pt)
					return target or hChild, cursor or hChild.MouseCursor
				end
			end
			for idx = 3, #headerRow do
				local hChild = headerRow[idx]
				if hChild and hChild.visible and hChild:PointInWindow(pt) then
					local target, cursor = hChild:GetMouseTarget(pt)
					return target or hChild, cursor or hChild.MouseCursor
				end
			end
		end
		for rowIdx = 2, #self do
			local row = self[rowIdx]
			if row and row.visible and row:PointInWindow(pt) then
				for idx = 1, math.min(2, #row) do
					local cell = row[idx]
					if cell and cell.visible and cell:PointInWindow(pt) then
						local target, cursor = cell:GetMouseTarget(pt)
						return target or cell, cursor or cell.MouseCursor
					end
				end
				for idx = 3, #row do
					local cell = row[idx]
					if cell and cell.visible and cell:PointInWindow(pt) then
						local target, cursor = cell:GetMouseTarget(pt)
						return target or cell, cursor or cell.MouseCursor
					end
				end
			end
		end
		return origScrollGetMouseTarget(self, pt)
	end






	local hoveredTextCell = nil
	local function ClearHoveredTextCell()
		if hoveredTextCell then
			hoveredTextCell._isHoveredExpand = false
			hoveredTextCell:Invalidate()
			hoveredTextCell = nil
		end
	end

	local function MeasureCellTextW(cell)
		if not cell or not cell._rawText or cell._rawText == "" then return 0 end
		local fontId = cell.font_id or cell:GetFontId()
		if fontId and UIL and UIL.MeasureText then
			local w = UIL.MeasureText(cell._rawText, fontId)
			if w and w > 0 then
				return w
			end
		end
		local len = (utf8 and utf8.len and utf8.len(cell._rawText)) or #cell._rawText
		return len * 9
	end

	local function UpdateHoveredTextCell(pt)
		if not scrollArea or not scrollClip or not pt then
			ClearHoveredTextCell()
			return
		end
		local sBox = scrollClip.box
		if pt:x() < sBox:minx() or pt:x() > sBox:maxx() or pt:y() < sBox:miny() + 36 or pt:y() > sBox:maxy() then
			ClearHoveredTextCell()
			return
		end
		local found = nil
		for rowIdx = 2, #scrollArea do
			local row = scrollArea[rowIdx]
			if row and row.visible and row.box and pt:y() >= row.box:miny() and pt:y() <= row.box:maxy() then
				for ci = 2, #row do
					local col = columns[ci]
					local cell = row[ci]
					if cell and cell.visible and cell._baseW and col and not hiddenCols[col.key] then
						local b = cell.box
						if b and pt:x() >= b:minx() and pt:x() <= b:maxx() then
							local tw = MeasureCellTextW(cell)
							local pad = cell.Padding or box(8, 4, 8, 4)
							local actualW = b:sizex()
							local innerAvailW = actualW - pad:minx() - pad:maxx()
							if tw > innerAvailW + 1 then
								found = cell
								found._expandW = tw + pad:minx() + pad:maxx() + 4
							end

							break
						end
					end
				end
				break
			end
		end
		if found ~= hoveredTextCell then
			ClearHoveredTextCell()
			if found then
				hoveredTextCell = found
				hoveredTextCell._isHoveredExpand = true
				hoveredTextCell:Invalidate()
			end
		end
	end


	CreateRealTimeThread(function()
		while container and container.window_state == "open" do
			Sleep(16)
			if not container or container.window_state ~= "open" then break end
			if container:IsVisible() and terminal and terminal.GetMousePos then
				UpdateHoveredTextCell(terminal.GetMousePos())
			else
				ClearHoveredTextCell()
			end
		end
	end)

	local function HookRowsClipAndOverlay()
		local getLeftTopClip = function()
			return scrollClip.box
		end
		local function GetSplitX()
			local hName = headerButtons and headerButtons["name"]
			if not hiddenCols.name and hName and hName.box and hName.box:maxx() > 0 then
				return hName.box:maxx()
			end
			if headerRow and headerRow and headerRow.box and headerRow.box:maxx() > 0 then
				return headerRow.box:maxx()
			end
			return scrollClip.box:minx() + fixedLeftW
		end
		local getRightTopClip = function()
			local b = scrollClip.box
			return box(GetSplitX(), b:miny(), b:maxx(), b:maxy())
		end
		local getLeftBodyClip = function()
			local b = scrollClip.box
			return box(b:minx(), b:miny() + 36, b:maxx(), b:maxy())
		end
		local getRightBodyClip = function()
			local b = scrollClip.box
			return box(GetSplitX(), b:miny() + 36, b:maxx(), b:maxy())
		end

		for rowIdx, row in ipairs(scrollArea) do
			local isHeader = (row == headerRow or rowIdx == 1)
			if not row._overlayHooked then
				row._overlayHooked = true
				row.DrawChildren = function(self, clip_box)
					local hoveredIdx = nil
					for idx = 3, #self do
						local ch = self[idx]
						if ch and ch.visible then
							if ch._isHoveredExpand then
								hoveredIdx = idx
							else
								ch:DrawWindow(clip_box)
							end
						end
					end
					if hoveredIdx then
						self[hoveredIdx]:DrawWindow(clip_box)
					end
					for idx = 1, math.min(2, #self) do
						local ch = self[idx]
						if ch and ch.visible then
							if not (idx == 2 and ch._isHoveredExpand) then
								ch:DrawWindow(clip_box)
							end
						end
					end
					if self[2] and self[2].visible and self[2]._isHoveredExpand then
						self[2]:DrawWindow(clip_box)
					end
				end
			end
			HookTextClip(row[1], isHeader and getLeftTopClip or getLeftBodyClip, false)
			HookTextClip(row[2], isHeader and getLeftTopClip or getLeftBodyClip, false)
			for idx = 3, #row do
				HookTextClip(row[idx], isHeader and getRightTopClip or getRightBodyClip, false)
			end



			if not isHeader then
				for ci = 2, #row do
					local cell = row[ci]
					if cell and cell._baseW and not cell._hoverDrawHooked then
						cell._hoverDrawHooked = true
						local baseDraw = cell.DrawWindow
						local cellClipFn = (ci == 2) and getLeftBodyClip or getRightBodyClip
						cell.DrawWindow = function(self, clip_box)
							if self._isHoveredExpand and self.box then
								local expW = self._expandW or self._baseW
								local origBox = self.box
								local origTextBox = self.text_box
								local origClip = self.Clip
								local origUseClip = self.UseClipBox
								local expBox = box(origBox:minx(), origBox:miny(), origBox:minx() + expW, origBox:maxy())
								local pad = self.Padding or box(8, 4, 8, 4)
								self.box = expBox
								self.Clip = false
								self.UseClipBox = false
								if origTextBox then
									self.text_box = box(expBox:minx() + pad:minx(), origTextBox:miny(), expBox:maxx() - pad:maxx(), origTextBox:maxy())
								end
								local cb = cellClipFn()
								if ci == 2 then
									cb = box(scrollClip.box:minx(), cb:miny(), cb:maxx(), cb:maxy())
								end
								local inter = IntersectRects(clip_box or cb, cb)
								UIL.PushClipRect(inter)
								UIL.DrawSolidRect(expBox, self._baseBg)
								UIL.DrawBorderRect(expBox, 1, self.BorderColor or RGB(60, 65, 58), RGBA(0, 0, 0, 0))


								local oldBorder = self.BorderWidth
								self.BorderWidth = 0
								baseDraw(self, inter)
								self.BorderWidth = oldBorder
								self.Clip = origClip
								self.UseClipBox = origUseClip
								self.box = origBox
								self.text_box = origTextBox
								UIL.PopClipRect()
							else


								baseDraw(self, clip_box)
							end
						end
					end
				end
			end
		end
	end






-- Teil 12






	HookRowsClipAndOverlay()

	local function UpdateBottomScrollBar()
		if not scrollClip then return end
		if bottomScrollRow and hScrollBar then
			local availW = scrollClip.box:sizex() - fixedLeftW
			if availW > 0 then
				local contentW = 0
				for idx = 3, #columns do
					local col = select(idx, table.unpack(columns))
					if not hiddenCols[col.key] then
						contentW = contentW + col.w
					end
				end
				local scrollMaxX = scrollArea and math.max(0, (scrollArea.scroll_range_x or 0) - (scrollArea.content_box and scrollArea.content_box:sizex() or 0)) or 0
				local needH = (contentW > availW + 4) and (scrollMaxX > 2)

				local h = needH and 18 or 0
				bottomScrollRow:SetMinHeight(h)
				bottomScrollRow:SetMaxHeight(h)
				hScrollBar:SetMinHeight(h)
				hScrollBar:SetMaxHeight(h)
				if not needH and scrollArea and (scrollArea.OffsetX or 0) > 0 then
					scrollArea:ScrollTo(0, scrollArea.OffsetY or 0)
				end
			end
		end

		if rightScrollCol and vScrollBar and scrollArea then
			local availH = scrollClip.box:sizey()
			if availH > 0 then
				local contentH = (#scrollArea) * 36
				local needV = (contentH > availH)
				local w = needV and 18 or 0
				rightScrollCol:SetMinWidth(w)
				rightScrollCol:SetMaxWidth(w)
				vScrollBar:SetMinWidth(w)
				vScrollBar:SetMaxWidth(w)
				if not needV and (scrollArea.OffsetY or 0) > 0 then
					scrollArea:ScrollTo(scrollArea.OffsetX or 0, 0)
				end
			end
		end
		container:InvalidateMeasure()
		container:InvalidateLayout()
		UIL.Invalidate()
	end

	local origRenderRows = RenderRows
	RenderRows = function(...)
		origRenderRows(...)
		HookRowsClipAndOverlay()
		if container and container.OnLayoutComplete then
			container:OnLayoutComplete()
		end
		UpdateBottomScrollBar()
	end

	container:Open()
	local host = GetActionsHost and GetActionsHost(container, true)
	if host and host.actions then
		for _, act in ipairs(host.actions) do
			if (act.ActionId == "idHideBio" or act.ActionId == "idSeeBio") and not act._excelOrigActionState then
				act._excelOrigActionState = act.ActionState
				act._excelOrigOnAction = act.OnAction
				act.ActionState = function(self, h, ...)
					local pg = h and h:ResolveId("idCustomSpreadsheetPage")
					if pg and pg:IsVisible() then
						return "hidden"
					end
					if self._excelOrigActionState then
						return self._excelOrigActionState(self, h, ...)
					end
				end
				act.OnAction = function(self, h, ...)
					local pg = h and h:ResolveId("idCustomSpreadsheetPage")
					if pg and pg:IsVisible() then
						return
					end
					if self._excelOrigOnAction then
						return self._excelOrigOnAction(self, h, ...)
					end
				end
			end
		end
		if host.UpdateActionViews then
			host:UpdateActionViews(host)
		end
	end


	local dlgAfterOpen = GetDialog and GetDialog(container)
	if dlgAfterOpen and not dlgAfterOpen._camScrollHooked then
		dlgAfterOpen._camScrollHooked = true
		local origDlgShortcut = dlgAfterOpen.OnShortcut
		dlgAfterOpen.OnShortcut = function(self, shortcut, source, ...)
			local pg = self:ResolveId("idCustomSpreadsheetPage")
			if pg and pg:IsVisible() and DoCameraKeyStep() then
				return "break"
			end
			if origDlgShortcut then
				return origDlgShortcut(self, shortcut, source, ...)
			end
		end
	end





	RecalcAutoColWidths()

	ApplyColumnVisibility()
	RenderRows()
	ForceWhiteText(scrollArea)
	UpdateBottomScrollBar()
	CreateRealTimeThread(function()
		for i = 1, 10 do
			Sleep(10)
			if not container or container.window_state ~= "open" then break end
			UpdateBottomScrollBar()
		end
	end)

	for _, lbl in pairs(headerTitleTexts) do

		lbl:SetTextColor(RGB(255, 255, 255))
	end
	if (sheetState.scrollX or 0) > 0 or (sheetState.scrollY or 0) > 0 then
		container:CreateThread("RestoreSheetScroll", function()
			Sleep(1)
			if scrollArea and scrollArea.window_state == "open" then
				scrollArea:ScrollTo(sheetState.scrollX or 0, sheetState.scrollY or 0)
			end
		end)
	end
end

local origSetFilter = PDAAIMBrowser.SetFilter

function PDAAIMBrowser:SetFilter(id, auto_select)
	origSetFilter(self, id, auto_select)

	local filterBar = self:ResolveId("idFilters") or self:ResolveId("idFilterBar")
	if filterBar then
		for _, child in ipairs(filterBar) do
			if child.context and child.context.nameString == "excel" then
				local iconWin = child:ResolveId("idIcon") or child:ResolveId("idImage")
				if iconWin and iconWin.SetImage then
					iconWin:SetImage("Mod/AIM_Uebersicht_Tab/Images/hf_excel.dds")
				end
			end
		end
	end

	local filters = GetAIMScreenFilters()
	local f = filters and filters[id]
	local isExcelTab = f and f.nameString == "excel"

	local left = self:ResolveId("idLeft")
	local right = self:ResolveId("idRight")

	if left then
		left:SetFoldWhenHidden(true)
		left:SetVisible(not isExcelTab)
	end
	if right then
		right:SetFoldWhenHidden(true)
		right:SetVisible(not isExcelTab)
	end

	local parentBox = (left and left.parent) or self
	local sheetPage = parentBox:ResolveId("idCustomSpreadsheetPage")

	if isExcelTab then
		if not sheetPage then
			sheetPage = XWindow:new({
				Id = "idCustomSpreadsheetPage",
				Dock = "box",
				Margins = box(0, 0, 0, 4),
				Clip = "self",
				Background = RGB(18, 22, 18),
				BorderWidth = 2,
				BorderColor = RGB(90, 110, 80),
			}, parentBox)

			BuildSpreadsheetTable(sheetPage)
		else
			sheetPage:delete()
			sheetPage = XWindow:new({
				Id = "idCustomSpreadsheetPage",
				Dock = "box",
				Margins = box(0, 0, 0, 4),
				Clip = "self",
				Background = RGB(18, 22, 18),
				BorderWidth = 2,
				BorderColor = RGB(90, 110, 80),
			}, parentBox)

			BuildSpreadsheetTable(sheetPage)
		end

		parentBox:InvalidateMeasure()
		parentBox:InvalidateLayout()
	elseif sheetPage then
		sheetPage:SetFoldWhenHidden(true)
		sheetPage:SetVisible(false)
	end
end





-- Teil 13





local origXTextSetText = XText.SetText
function XText:SetText(text, ...)
	if text then
		local s = IsT(text) and _InternalTranslate(text, self.context) or tostring(text)
		local tabUrl = _InternalTranslate(T(444444000000, "Spreadsheet"))
		if tabUrl ~= "" and s:find(tabUrl .. "/", 1, true) then
			local pos = s:find(tabUrl .. "/", 1, true)
			text = Untranslated(s:sub(1, pos + #tabUrl - 1))
		end
	end
	return origXTextSetText(self, text, ...)
end
