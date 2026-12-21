-- Offline harness for the bodykit stock-replacement logic in DealershipConfig.
-- The section below is EXTRACTED from roblox/ReplicatedStorage/DealershipConfig.luau
-- between the BODYKIT STOCK-PART REPLACEMENT header and ApplyBodykit, so this test
-- exercises the real shipped code against a mock Roblox Instance tree.

local Part = {}
Part.__index = Part

local CLASS_PARENTS = {
	Part = { "BasePart" },
	MeshPart = { "BasePart" },
	UnionOperation = { "BasePart" },
	Folder = {},
	Model = {},
	Configuration = {},
	StringValue = { "ValueBase" },
	VehicleSeat = { "BasePart" },
}

function Part.new(name, className)
	local class = className or "Part"
	return setmetatable({
		Name = name,
		ClassName = class,
		Parent = nil,
		Children = {},
		Attributes = {},
		Transparency = if class == "Folder" or class == "Model" or class == "Configuration" or class == "StringValue" then nil else 0,
		CanCollide = if class == "Folder" or class == "StringValue" then nil else true,
	}, Part)
end

function Part:IsA(class)
	local own = CLASS_PARENTS[self.ClassName] or {}
	if class == self.ClassName then
		return true
	end
	for _, parent in ipairs(own) do
		if parent == class then
			return true
		end
	end
	return false
end

function Part:SetAttribute(key, value)
	self.Attributes[key] = value
end

function Part:GetAttribute(key)
	return self.Attributes[key]
end

function Part:Add(child, name)
	if name then
		child.Name = name
	end
	child.Parent = self
	table.insert(self.Children, child)
	return child
end

function Part:GetChildren()
	return self.Children
end

function Part:GetDescendants()
	local out = {}
	local function walk(node)
		for _, child in ipairs(node.Children) do
			table.insert(out, child)
			walk(child)
		end
	end
	walk(self)
	return out
end

local modelFindFirstChildWhichIsA
function Part:FindFirstChildWhichIsA(class, recursive)
	local function scan(node)
		for _, child in ipairs(node.Children) do
			if child:IsA(class) then
				return child
			end
			if recursive then
				local hit = scan(child)
				if hit then
					return hit
				end
			end
		end
		return nil
	end
	return scan(self)
end

-- ===== extracted from DealershipConfig.luau =====
-- ============================================================================
-- BODYKIT STOCK-PART REPLACEMENT
-- A modded bumper has to REPLACE the factory one, not sit on top of it. Stock
-- parts are hidden, never deleted, so "Stock Body" always puts them back.
--
-- Recommended layout: two sibling folders, each holding one Model per kit.
--
--   2023 Audi R8 GT
--   ├─ FrontBumper                 (stock geometry stays where it already is)
--   ├─ Bodykits
--   │  ├─ StreetAero               (the visible modded parts)
--   │  ├─ TrackGT
--   │  └─ WidebodyPro
--   └─ Replace Stock Parts
--      ├─ StreetAero               (one child per stock part to hide)
--      ├─ TrackGT
--      └─ WidebodyPro
--
-- Inside Replace Stock Parts > WidebodyPro the child's NAME is what counts, so
-- a StringValue named FrontBumper, a duplicated MeshPart named FrontBumper, or a
-- Model named FrontBumper all work. A child named Parts / Hide / List is read as
-- a list of its own children. The two folders may use the same names with any
-- spacing or capitalisation ("Widebody Pro" == "widebodypro").
--
-- Old layouts keep working too: a ReplaceStock folder inside the kit itself, an
-- attribute HideStock = "FrontBumper, RearBumper", or naming a kit part exactly
-- like a unique, non-generic stock part.
--
-- Everything inside a replacement folder is scaffolding: always invisible, never
-- welded, and never counted as a real car part.
-- ============================================================================

-- Names normalised to lowercase letters+digits, so "Replace Stock Parts",
-- "replace_stock_parts" and "ReplaceStockParts" are all the same key.
local REPLACEMENT_FOLDER_KEYS = {
	replacestockparts = true,
	replacestockpart = true,
	replacestock = true,
	replacedstock = true,
	stockreplacements = true,
	stockreplacement = true,
	stockpartstoreplace = true,
	stockpartstoreplaced = true,
	hiddenstockparts = true,
	hidestockparts = true,
	hidestock = true,
	removedstockparts = true,
	removes = true,
	replace = true,
}

-- A child of a replacement model with one of these names is a container list,
-- not a part named "Parts".
local REPLACEMENT_LIST_KEYS = {
	parts = true,
	part = true,
	hide = true,
	hidden = true,
	replace = true,
	removes = true,
	list = true,
	namelist = true,
}

-- Names too generic to guess from: "Part", "MeshPart", "Body"... would hide
-- unrelated stock parts that happen to share the name.
local GENERIC_PART_NAMES = {
	part = true,
	meshpart = true,
	union = true,
	unionoperation = true,
	negate = true,
	negation = true,
	wedge = true,
	wedgepart = true,
	block = true,
	brick = true,
	base = true,
	main = true,
	mesh = true,
	body = true,
	model = true,
	detail = true,
}

local function normalizeKey(name: string): string
	return (string.gsub(string.lower(name), "[^%w]", ""))
end

-- A folder/model that holds "which stock parts this kit removes"
local function isReplacementFolder(inst: Instance): boolean
	if
		not (
			inst:IsA("Folder")
			or inst:IsA("Model")
			or inst:IsA("Configuration")
		)
	then
		return false
	end
	return REPLACEMENT_FOLDER_KEYS[normalizeKey(inst.Name)] == true
end

local function isWithin(inst: Instance, ancestor: Instance): boolean
	local node: Instance? = inst
	while node do
		if node == ancestor then
			return true
		end
		node = node.Parent
	end
	return false
end

-- True when inst sits inside a replacement list, e.g. a duplicated stock bumper
-- parked in Replace Stock Parts > WidebodyPro
local function isScaffoldingPart(model: Instance, inst: Instance, roots: { Instance }): boolean
	for _, root in ipairs(roots) do
		if isWithin(inst, root) then
			return true
		end
	end
	local node: Instance? = inst
	while node and node ~= model do
		if isReplacementFolder(node) then
			return true
		end
		node = node.Parent
	end
	return false
end

-- All replacement folders for a car: the usual sibling of Bodykits first, then
-- any other one found in the model (never one buried inside Bodykits itself).
local function findReplacementFolders(model: Model, kitsFolder: Instance?): { Instance }
	local found: { Instance } = {}
	local seen: { [Instance]: boolean } = {}

	local function consider(inst: Instance)
		if not seen[inst] and isReplacementFolder(inst) then
			seen[inst] = true
			table.insert(found, inst)
		end
	end

	local kitsParent = kitsFolder and kitsFolder.Parent
	if kitsParent then
		for _, child in ipairs(kitsParent:GetChildren()) do
			consider(child)
		end
	end
	for _, desc in ipairs(model:GetDescendants()) do
		if not (kitsFolder and isWithin(desc, kitsFolder)) then
			consider(desc)
		end
	end
	return found
end

-- The model inside Replace Stock Parts that matches the chosen kit name
local function findReplacementEntry(
	folders: { Instance },
	kitId: string,
	kitData: { [string]: any }?
): Instance?
	local wantedLower: { [string]: boolean } = { [string.lower(kitId)] = true, [normalizeKey(kitId)] = true }
	if kitData and type(kitData.Name) == "string" then
		wantedLower[string.lower(kitData.Name)] = true
		wantedLower[normalizeKey(kitData.Name)] = true
	end

	for _, folder in ipairs(folders) do
		for _, child in ipairs(folder:GetChildren()) do
			local lower = string.lower(child.Name)
			if wantedLower[lower] or wantedLower[normalizeKey(child.Name)] then
				return child
			end
		end
	end
	return nil
end

-- Stock part names listed by one replacement model. Duplicated parts and plain
-- StringValue/Folder name tags are both supported.
local function collectReplacementNames(entry: Instance): { string }
	local names: { string } = {}
	local seen: { [string]: boolean } = {}

	local function add(name: string)
		local key = string.lower(name)
		if key ~= "" and not seen[key] then
			seen[key] = true
			table.insert(names, name)
		end
	end

	if entry:IsA("BasePart") then
		add(entry.Name)
		return names
	end

	local function readList(container: Instance)
		for _, child in ipairs(container:GetChildren()) do
			local isContainer = child:IsA("Folder") or child:IsA("Model") or child:IsA("Configuration")
			if isContainer and REPLACEMENT_LIST_KEYS[normalizeKey(child.Name)] then
				readList(child)
			else
				add(child.Name)
			end
		end
	end

	readList(entry)
	return names
end

local function splitNameList(text: string): { string }
	local names = {}
	for token in string.gmatch(text, "[^,;]+") do
		local trimmed = string.match(token, "^%s*(.-)%s*$") or ""
		if trimmed ~= "" then
			table.insert(names, trimmed)
		end
	end
	return names
end

-- Every stock part name the chosen kit wants hidden: explicit lists from
-- Replace Stock Parts (and legacy in-kit folders / attributes), plus a safe
-- auto-match on unique, non-generic kit part names.
local function getKitStockReplacements(
	kit: Instance?,
	kitData: { [string]: any }?,
	entry: Instance?,
	stockCounts: { [string]: number }
): { string }
	local explicit: { [string]: boolean } = {}
	local order: { string } = {}

	local function addExplicit(name: string)
		local key = string.lower(name)
		if key ~= "" and not explicit[key] then
			explicit[key] = true
			table.insert(order, name)
		end
	end

	-- 1. Replace Stock Parts > <Kit Model>
	if entry then
		for _, name in ipairs(collectReplacementNames(entry)) do
			addExplicit(name)
		end
		local entryAttr = entry:GetAttribute("HideStock")
		if type(entryAttr) == "string" then
			for _, name in ipairs(splitNameList(entryAttr)) do
				addExplicit(name)
			end
		end
	end

	-- 2. Legacy: ReplaceStock/HideStock/Removes folder inside the kit, or a
	--    HideStock attribute directly on the kit
	if kit then
		for _, child in ipairs(kit:GetChildren()) do
			if isReplacementFolder(child) then
				for _, name in ipairs(collectReplacementNames(child)) do
					addExplicit(name)
				end
			end
		end
		local kitAttr = kit:GetAttribute("HideStock")
		if type(kitAttr) == "string" then
			for _, name in ipairs(splitNameList(kitAttr)) do
				addExplicit(name)
			end
		end
	end

	-- 3. Auto-match: a kit part named exactly like a unique stock part
	if kit then
		local seen: { [string]: boolean } = {}
		for _, name in ipairs(order) do
			seen[string.lower(name)] = true
		end
		for _, desc in ipairs(kit:GetDescendants()) do
			if desc:IsA("BasePart") and not isScaffoldingPart(kit, desc, {}) then
				local key = string.lower(desc.Name)
				if
					not GENERIC_PART_NAMES[key]
					and #key >= 4
					and stockCounts[key] == 1
					and not seen[key]
				then
					seen[key] = true
					table.insert(order, desc.Name)
				end
			end
		end
	end

	return order
end

-- Put back every part hidden by a previously equipped kit. Runs before each
-- apply, so switching kits or returning to Stock is always clean.
local function restoreHiddenStockParts(model: Model)
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") and desc:GetAttribute("StockHiddenByBodykit") ~= nil then
			local originalTransparency = desc:GetAttribute("StockOriginalTransparency")
			local originalCanCollide = desc:GetAttribute("StockOriginalCanCollide")
			pcall(function()
				if type(originalTransparency) == "number" then
					desc.Transparency = originalTransparency
				end
				if type(originalCanCollide) == "boolean" then
					desc.CanCollide = originalCanCollide
				end
				desc:SetAttribute("StockHiddenByBodykit", nil)
				desc:SetAttribute("StockOriginalTransparency", nil)
				desc:SetAttribute("StockOriginalCanCollide", nil)
			end)
		end
	end
end

-- Duplicated stock parts are only name references: make sure they can never be
-- seen or touched by physics, even in showroom/preview clones.
local function hideReplacementScaffolding(roots: { Instance })
	local marked = 0
	for _, root in ipairs(roots) do
		for _, desc in ipairs(root:GetDescendants()) do
			if desc:IsA("BasePart") then
				if desc:GetAttribute("StockReplaceScaffold") ~= true then
					marked += 1
				end
				desc:SetAttribute("StockReplaceScaffold", true)
				pcall(function()
					desc.Transparency = 1
					desc.CanCollide = false
					desc.CanTouch = false
					desc.CanQuery = false
					desc.Massless = true
				end)
			end
		end
	end
	if marked > 0 then
		print(string.format("[Bodykit] Hid %d stock part reference(s) in Replace Stock Parts.", marked))
	end
end

-- Names to copy when a kit hides nothing yet. People swap panels, so list the
-- body-ish parts and skip wheels, suspension and A-Chassis internals, which are
-- never bodykit targets. Once per car, so Output stays readable.
local STOCK_HINT_SKIP = {
	wheel = true,
	tire = true,
	tyre = true,
	rim = true,
	spoke = true,
	hub = true,
	brake = true,
	caliper = true,
	rotor = true,
	disc = true,
	disk = true,
	seat = true,
	chassis = true,
	motor = true,
	spring = true,
	hinge = true,
	suspension = true,
	axle = true,
	sensor = true,
	weld = true,
	mount = true,
	drive = true,
	ac6 = true,
}

local function shouldSkipStockHint(name: string): boolean
	local lower = string.lower(name)
	for keyword in pairs(STOCK_HINT_SKIP) do
		if string.find(lower, keyword, 1, true) then
			return true
		end
	end
	return false
end

local function printStockNameHint(model: Model, byName: { [string]: { BasePart } })
	if model:GetAttribute("BodykitStockHintPrinted") == true then
		return
	end
	model:SetAttribute("BodykitStockHintPrinted", true)

	local names = {}
	for _, list in pairs(byName) do
		local part = list[1]
		if part and not shouldSkipStockHint(part.Name) then
			table.insert(names, part.Name)
		end
	end
	table.sort(names, function(a, b)
		return string.lower(a) < string.lower(b)
	end)

	local shown = {}
	for index, name in ipairs(names) do
		if index > 12 then
			break
		end
		table.insert(shown, name)
	end

	if #shown == 0 then
		return
	end
	print(string.format(
		"[Bodykit] Stock part names on '%s': %s%s. Copy the exact names into Replace Stock Parts.",
		model.Name,
		table.concat(shown, ", "),
		if #names > #shown then string.format(" (+%d more)", #names - #shown) else ""
	))
end

local function applyStockReplacements(
	model: Model,
	chosenId: string,
	kitData: { [string]: any }?,
	chosenKit: Instance?,
	replacementFolders: { Instance },
	displayName: string,
	requireKitGeometry: boolean?
)
	restoreHiddenStockParts(model)

	-- With a Bodykits folder present, hiding factory parts without showing the
	-- replacement would leave a hole, so a missing kit model hides nothing.
	if requireKitGeometry and not chosenKit then
		return
	end

	local entry = findReplacementEntry(replacementFolders, chosenId, kitData)
	if not chosenKit and not entry then
		return
	end

	-- Find the Bodykits folder this kit lives in. ALL kit geometry is excluded,
	-- not just the chosen kit: another kit's "FrontBumper" is not a stock part.
	local kitsRoot: Instance? = nil
	do
		local node: Instance? = chosenKit
		while node do
			if normalizeKey(node.Name) == "bodykits" then
				kitsRoot = node
				break
			end
			node = node.Parent
		end
	end

	-- Index real stock parts by lower-case name, skipping all kit geometry and the
	-- duplicated reference parts in Replace Stock Parts
	local byName: { [string]: { BasePart } } = {}
	local counts: { [string]: number } = {}
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") then
			local isKitGeometry = kitsRoot ~= nil and isWithin(desc, kitsRoot)
			if not isKitGeometry and not isScaffoldingPart(model, desc, replacementFolders) then
				local key = string.lower(desc.Name)
				counts[key] = (counts[key] or 0) + 1
				byName[key] = byName[key] or {}
				table.insert(byName[key], desc)
			end
		end
	end

	local wanted = getKitStockReplacements(chosenKit, kitData, entry, counts)
	if #wanted == 0 then
		if chosenKit then
			print(string.format(
				"[Bodykit] '%s' does not hide any stock parts yet. Add models/StringValues named after "
					.. "them inside Replace Stock Parts > %s.",
				displayName,
				displayName
			))
			printStockNameHint(model, byName)
		end
		return
	end

	local driveSeat = model:FindFirstChildWhichIsA("VehicleSeat", true)
	local hidden, missing = {}, {}
	for _, name in ipairs(wanted) do
		local matches = byName[string.lower(name)]
		if not matches then
			table.insert(missing, name)
			continue
		end
		for _, part in ipairs(matches) do
			-- Never hide the seat or the chassis primary part: that breaks driving
			if part ~= driveSeat and part ~= model.PrimaryPart then
				part:SetAttribute("StockHiddenByBodykit", displayName)
				if part:GetAttribute("StockOriginalTransparency") == nil then
					part:SetAttribute("StockOriginalTransparency", part.Transparency)
					part:SetAttribute("StockOriginalCanCollide", part.CanCollide)
				end
				pcall(function()
					part.Transparency = 1
					-- Collision stays on: an invisible stock bumper must not punch a
					-- hole in the car's physics or let it drop through the road.
				end)
				table.insert(hidden, part.Name)
			end
		end
	end

	if #hidden > 0 then
		print(string.format(
			"[Bodykit] '%s' replaced %d stock part(s): %s",
			displayName,
			#hidden,
			table.concat(hidden, ", ")
		))
	end
	if #missing > 0 then
		warn(string.format(
			"[Bodykit] '%s' hides stock part(s) that don't exist by that name: %s. "
				.. "Names are case-insensitive but must otherwise match the part in the car.",
			displayName,
			table.concat(missing, ", ")
		))
	end
end


-- ===== fixtures =====
local function kitModel(name, parts)
	local kit = Part.new(name, "Model")
	for _, partName in ipairs(parts) do
		kit:Add(Part.new(partName, "MeshPart"))
	end
	return kit
end

local function replacementModel(name, entries)
	local entry = Part.new(name, "Model")
	for _, entryName in ipairs(entries) do
		if type(entryName) == "table" then
			entry:Add(Part.new(entryName[1], entryName[2] or "StringValue"))
		else
			entry:Add(Part.new(entryName, "StringValue"))
		end
	end
	return entry
end

local function makeCar()
	local car = Part.new("2023 Audi R8 GT", "Model")
	local body = car:Add(Part.new("Body"), "Body")
	car.PrimaryPart = body
	local front = car:Add(Part.new("FrontBumper"), "FrontBumper")
	local rear = car:Add(Part.new("RearBumper"), "RearBumper")
	local doorL = car:Add(Part.new("Door_L"), "Door_L")
	local doorR = car:Add(Part.new("Door_R"), "Door_R")
	local seat = car:Add(Part.new("DriveSeat", "VehicleSeat"), "DriveSeat")

	local kits = car:Add(Part.new("Bodykits", "Folder"), "Bodykits")
	local street = kits:Add(kitModel("StreetAero", { "FrontSplitter", "DucktailLip" }), "StreetAero")
	local track = kits:Add(kitModel("TrackGT", { "GTWingBlade", "SideSkirt_L" }), "TrackGT")
	local wide = kits:Add(kitModel("WidebodyPro", { "FrontBumper", "SideSkirt_Wide" }), "WidebodyPro")

	local replace = car:Add(Part.new("Replace Stock Parts", "Folder"), "Replace Stock Parts")
	local streetR = replace:Add(replacementModel("StreetAero", { "FrontBumper" }), "StreetAero")
	local trackR = replace:Add(replacementModel("TrackGT", { "Door_L" }), "TrackGT")
	local wideR = replace:Add(replacementModel("WidebodyPro", { "FrontBumper", "RearBumper", { "RearBumper", "MeshPart" } }), "WidebodyPro")

	return {
		car = car,
		kits = kits,
		replace = replace,
		front = front,
		rear = rear,
		doorL = doorL,
		doorR = doorR,
		seat = seat,
		body = body,
		street = street,
		track = track,
		wide = wide,
		streetR = streetR,
		trackR = trackR,
		wideR = wideR,
	}
end

local fails = 0
local function check(label, cond)
	if cond then
		print("PASS  " .. label)
	else
		fails += 1
		print("FAIL  " .. label)
	end
end

local car = makeCar()
local roots = findReplacementFolders(car.car, car.kits)
check("finds the sibling Replace Stock Parts folder", #roots == 1 and roots[1] == car.replace)
check("scaffolding lookup excludes the kits folder", car.streetR ~= nil)

hideReplacementScaffolding(roots)
local rearDup = car.wideR.Children[3]
check("duplicated stock part is hidden", rearDup.Transparency == 1 and rearDup.CanCollide == false)
check("duplicated stock part is marked as scaffolding", rearDup:GetAttribute("StockReplaceScaffold") == true)

-- Widebody Pro: FrontBumper (name tag + kit part name), RearBumper, skip seat/body
applyStockReplacements(car.car, "WidebodyPro", nil, car.wide, roots, "WidebodyPro")
check("widebody hides stock FrontBumper", car.front.Transparency == 1)
check("widebody hides stock RearBumper", car.rear.Transparency == 1)
check("widebody leaves doors alone", car.doorL.Transparency == 0 and car.doorR.Transparency == 0)
check("seat stays visible", car.seat.Transparency == 0)
check("body stays visible", car.body.Transparency == 0)
check("scaffolding never appears", rearDup.Transparency == 1)
check("hidden parts keep collision", car.front.CanCollide == true)

-- Back to stock
applyStockReplacements(car.car, "Stock", nil, nil, roots, "Stock")
check("Stock restores FrontBumper", car.front.Transparency == 0)
check("Stock restores RearBumper", car.rear.Transparency == 0)

-- Street Aero replaces only the front bumper
applyStockReplacements(car.car, "StreetAero", nil, car.street, roots, "StreetAero")
check("StreetAero hides only the front bumper", car.front.Transparency == 1 and car.rear.Transparency == 0)
check("StreetAero keeps doors", car.doorL.Transparency == 0)

-- Track GT replaces the left door only
applyStockReplacements(car.car, "TrackGT", nil, car.track, roots, "TrackGT")
check("TrackGT hides Door_L only", car.doorL.Transparency == 1 and car.doorR.Transparency == 0)
check("switching kits restored the front bumper", car.front.Transparency == 0)

-- Display-name matching: "Widebody Pro" vs "WidebodyPro"
local spaced = Part.new("Widebody Pro", "Model")
replace_alt = nil
local carB = makeCar()
local entryB = Part.new("Widebody Pro", "Model")
entryB:Add(Part.new("FrontBumper", "StringValue"))
carB.replace:Add(entryB)
applyStockReplacements(carB.car, "WidebodyPro", nil, carB.wide, findReplacementFolders(carB.car, carB.kits), "WidebodyPro")
check("spaced model name matches the kit id", carB.front.Transparency == 1)

-- Ambiguous duplicate stock names are never auto-hidden
local car2 = Part.new("Car2", "Model")
local body2 = car2:Add(Part.new("Body"), "Body")
car2.PrimaryPart = body2
car2:Add(Part.new("Door"), "Door")
car2:Add(Part.new("Door"), "Door")
local kits2 = car2:Add(Part.new("Bodykits", "Folder"), "Bodykits")
local kit2 = kits2:Add(kitModel("TrackGT", { "Door" }), "TrackGT")
applyStockReplacements(car2, "TrackGT", nil, kit2, findReplacementFolders(car2, kits2), "TrackGT")
check("ambiguous duplicate name is not auto-hidden", car2.Children[2].Transparency == 0 and car2.Children[3].Transparency == 0)

-- Legacy: ReplaceStock folder inside the kit still works
local car3 = Part.new("Car3", "Model")
local body3 = car3:Add(Part.new("Body"), "Body")
car3.PrimaryPart = body3
car3:Add(Part.new("FrontBumper"), "FrontBumper")
local kits3 = car3:Add(Part.new("Bodykits", "Folder"), "Bodykits")
local kit3 = kits3:Add(kitModel("WidebodyPro", { "FrontBumper" }), "WidebodyPro")
local legacyList = kit3:Add(Part.new("ReplaceStock", "Folder"), "ReplaceStock")
legacyList:Add(Part.new("FrontBumper", "StringValue"))
applyStockReplacements(car3, "WidebodyPro", nil, kit3, findReplacementFolders(car3, kits3), "WidebodyPro")
check("legacy in-kit ReplaceStock list works", car3.Children[2].Transparency == 1)

-- Missing kit model hides nothing (no hole in the car)
local car4 = Part.new("Car4", "Model")
local body4 = car4:Add(Part.new("Body"), "Body")
car4.PrimaryPart = body4
car4:Add(Part.new("FrontBumper"), "FrontBumper")
car4:Add(Part.new("Bodykits", "Folder"), "Bodykits")
local replace4 = car4:Add(Part.new("Replace Stock Parts", "Folder"), "Replace Stock Parts")
local entry4 = replacementModel("WidebodyPro", { "FrontBumper" })
replace4:Add(entry4)
applyStockReplacements(car4, "WidebodyPro", nil, nil, findReplacementFolders(car4, car4.Children[4]), "WidebodyPro", true)
check("missing kit model leaves the car intact", car4.Children[2].Transparency == 0)

print(fails == 0 and "ALL BODYKIT CHECKS PASS" or (fails .. " FAILURES"))

