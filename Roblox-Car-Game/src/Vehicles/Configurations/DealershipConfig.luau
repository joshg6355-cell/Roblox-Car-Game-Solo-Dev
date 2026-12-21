-- Destination in Roblox Studio: ReplicatedStorage > ModuleScript named "DealershipConfig"

local DealershipConfig = {}

-- Starting cash for new players so they can test buying right away
DealershipConfig.StartingCash = 15000

-- Set to true if you want Studio testing to save to DataStores (requires Enable Studio Access to API Services)
DealershipConfig.EnableDataStore = true
DealershipConfig.DataStoreName = "DealershipPlayerData_v1"

-- 18 showroom paint swatches (3 rows x 6 columns)
DealershipConfig.PaintPalette = {
	{ Name = "Pearl White", Color = Color3.fromRGB(245, 245, 248) },
	{ Name = "Platinum Grey", Color = Color3.fromRGB(160, 164, 170) },
	{ Name = "Graphite", Color = Color3.fromRGB(92, 96, 104) },
	{ Name = "Sage", Color = Color3.fromRGB(115, 138, 128) },
	{ Name = "Lime Green", Color = Color3.fromRGB(74, 222, 60) },
	{ Name = "Crimson Red", Color = Color3.fromRGB(190, 24, 24) },

	{ Name = "Ice Blue", Color = Color3.fromRGB(147, 232, 245) },
	{ Name = "Racing Yellow", Color = Color3.fromRGB(250, 224, 24) },
	{ Name = "Emerald Green", Color = Color3.fromRGB(34, 150, 74) },
	{ Name = "Royal Purple", Color = Color3.fromRGB(130, 50, 210) },
	{ Name = "Magenta", Color = Color3.fromRGB(196, 38, 178) },
	{ Name = "Cobalt Blue", Color = Color3.fromRGB(36, 76, 235) },

	{ Name = "Midnight Blue", Color = Color3.fromRGB(16, 28, 118) },
	{ Name = "Sunset Orange", Color = Color3.fromRGB(245, 140, 24) },
	{ Name = "Obsidian Black", Color = Color3.fromRGB(18, 18, 22) },
	{ Name = "Bronze", Color = Color3.fromRGB(154, 112, 54) },
	{ Name = "Silver Mist", Color = Color3.fromRGB(198, 202, 210) },
	{ Name = "Solar Gold", Color = Color3.fromRGB(218, 206, 34) },
}

-- Vehicle catalog
-- ModelName should match a Model inside ServerStorage > Vehicles.
--
-- ═══════════════════════════════════════════════════════════════════════════
--  ADDING NEW CARS WORKS JUST LIKE ReplicatedStorage > CustomWheels
-- ═══════════════════════════════════════════════════════════════════════════
--  1. Put your car Model inside  ServerStorage > Vehicles  (create the folder if needed).
--     The Model's exact name becomes the car's name in the showroom.
--  2. That's it — it auto-appears in the Dealership, MY GARAGE and the Workshop.
--     (Studio also hot-reloads previews when you drop a car in while Play is running.)
--
--  Optional Attributes you can add on the car Model in Studio (Properties > Attributes):
--     Price              (number)            e.g. 125000
--     Brand              (string)            e.g. "Ferrari"   (auto-detected from the model name otherwise)
--     Category           (string)            e.g. "Supercar"  (default "Sports")
--     DisplayName        (string)            keeps the Model name short while showing a nicer title
--     TopSpeed           (number)            MPH, used by the spec bars (default 185)
--     Torque             (number)            (default 88)
--     EngineType         (string)            e.g. "710 hp 4.0L V8"
--     AccelerationText   (string)            e.g. "0-60 in 2.9s"
--     AccelerationScore  (number 10-100)
--     Handling           (number 10-100)
--     Braking            (number 10-100)
--     Description        (string)
--     Color              (Color3)            showroom fallback paint
--     IsNew              (boolean)           adds the NEW badge
--     VehicleId          (string)            optional permanent save id (default derived from Model name)
--     YawOffset          (number, degrees)   only if the car still shows sideways/backwards:
--                                            try 90, -90 or 180 until the nose points forward.
-- ═══════════════════════════════════════════════════════════════════════════
DealershipConfig.Vehicles = {
	{
		Id = "porsche_911",
		Brand = "PORSCHE",
		Name = "911",
		Category = "Sport",
		Price = 15000,
		TopSpeed = 145,
		Torque = 70,
		EngineType = "473 hp 3.0L Flat-6",
		AccelerationText = "0-60 in 3.2s",
		AccelerationScore = 84,
		Handling = 88,
		Braking = 90,
		Color = Color3.fromRGB(220, 38, 38),
		ModelName = "911",
		IsNew = true,
		Description = "Iconic rear-engine sports car built for speed and handling.",
	},
	{
		Id = "supra_2024",
		Brand = "TOYOTA",
		Name = "Supra 2024",
		Category = "Sport",
		Price = 55000,
		TopSpeed = 155,
		Torque = 68,
		EngineType = "382 hp 3.0L Turbo I6",
		AccelerationText = "0-60 in 3.9s",
		AccelerationScore = 76,
		Handling = 84,
		Braking = 82,
		Color = Color3.fromRGB(250, 204, 21),
		ModelName = "Toyota Supra GR 2024",
		IsNew = true,
		Description = "Turbocharged inline-six coupe with sharp track balance.",
	},
	{
		Id = "e63_2018",
		Brand = "MERCEDES-AMG",
		Name = "E63 2018",
		Category = "Sedan",
		Price = 68000,
		TopSpeed = 165,
		Torque = 76,
		EngineType = "603 hp 4.0L BiTurbo V8",
		AccelerationText = "0-60 in 3.3s",
		AccelerationScore = 83,
		Handling = 78,
		Braking = 84,
		Color = Color3.fromRGB(148, 163, 184),
		ModelName = "Mercedes AMG E63 2018",
		IsNew = false,
		Description = "Twin-turbo V8 executive performance sedan.",
	},
	{
		Id = "bmw_m3_2022",
		Brand = "BMW",
		Name = "BMW G80 M3 Competition 2022",
		Category = "Sedan",
		Price = 82000,
		TopSpeed = 172,
		Torque = 78,
		EngineType = "503 hp 3.0L Twin-Turbo I6",
		AccelerationText = "0-60 in 3.4s",
		AccelerationScore = 81,
		Handling = 86,
		Braking = 86,
		Color = Color3.fromRGB(22, 163, 74),
		ModelName = "2022 Bmw M3 G80 Competition",
		IsNew = true,
		Description = "Aggressive twin-turbo sport sedan engineered for precision.",
	},
	{
		Id = "mustang_gt500_2013",
		Brand = "FORD",
		Name = "Mustang GT500 2013",
		Category = "Muscle",
		Price = 95000,
		TopSpeed = 180,
		Torque = 88,
		EngineType = "662 hp 5.8L Supercharged V8",
		AccelerationText = "0-60 in 3.5s",
		AccelerationScore = 82,
		Handling = 74,
		Braking = 80,
		Color = Color3.fromRGB(37, 99, 235),
		ModelName = "2013 Ford Mustang Shelby GT500",
		IsNew = false,
		Description = "Supercharged 760-horsepower American muscle powerhouse.",
	},
	{
		Id = "R8_2023",
		Brand = "AUDI",
		Name = "2023 Audi R8 GT",
		Category = "Supercar",
		Price = 240000,
		TopSpeed = 202,
		Torque = 95,
		EngineType = "602 hp 5.2L V10",
		AccelerationText = "0-60 in 3.1s",
		AccelerationScore = 92,
		Handling = 91,
		Braking = 92,
		Color = Color3.fromRGB(249, 115, 22),
		ModelName = "2023 Audi R8 GT",
		IsNew = true,
		Description = "Naturally aspirated V10 German exotic supercar.",
	},
}

local KNOWN_CAR_BRANDS = {
	{ Key = "lamborghini", Label = "LAMBORGHINI" },
	{ Key = "ferrari", Label = "FERRARI" },
	{ Key = "porsche", Label = "PORSCHE" },
	{ Key = "mclaren", Label = "MCLAREN" },
	{ Key = "bugatti", Label = "BUGATTI" },
	{ Key = "koenigsegg", Label = "KOENIGSEGG" },
	{ Key = "pagani", Label = "PAGANI" },
	{ Key = "aston", Label = "ASTON MARTIN" },
	{ Key = "rolls", Label = "ROLLS-ROYCE" },
	{ Key = "bentley", Label = "BENTLEY" },
	{ Key = "mercedes", Label = "MERCEDES-AMG" },
	{ Key = "amg", Label = "MERCEDES-AMG" },
	{ Key = "audi", Label = "AUDI" },
	{ Key = "bmw", Label = "BMW" },
	{ Key = "nissan", Label = "NISSAN" },
	{ Key = "gtr", Label = "NISSAN" },
	{ Key = "toyota", Label = "TOYOTA" },
	{ Key = "supra", Label = "TOYOTA" },
	{ Key = "ford", Label = "FORD" },
	{ Key = "mustang", Label = "FORD" },
	{ Key = "shelby", Label = "FORD" },
	{ Key = "dodge", Label = "DODGE" },
	{ Key = "hellcat", Label = "DODGE" },
	{ Key = "challenger", Label = "DODGE" },
	{ Key = "charger", Label = "DODGE" },
	{ Key = "chevrolet", Label = "CHEVROLET" },
	{ Key = "corvette", Label = "CHEVROLET" },
	{ Key = "camaro", Label = "CHEVROLET" },
	{ Key = "honda", Label = "HONDA" },
	{ Key = "acura", Label = "ACURA" },
	{ Key = "subaru", Label = "SUBARU" },
	{ Key = "mazda", Label = "MAZDA" },
	{ Key = "lexus", Label = "LEXUS" },
	{ Key = "jeep", Label = "JEEP" },
	{ Key = "tesla", Label = "TESLA" },
	{ Key = "cadillac", Label = "CADILLAC" },
	{ Key = "volkswagen", Label = "VOLKSWAGEN" },
	{ Key = "maserati", Label = "MASERATI" },
	{ Key = "alfa", Label = "ALFA ROMEO" },
	{ Key = "lotus", Label = "LOTUS" },
	{ Key = "jaguar", Label = "JAGUAR" },
	{ Key = "land rover", Label = "LAND ROVER" },
	{ Key = "range rover", Label = "RANGE ROVER" },
	{ Key = "gmc", Label = "GMC" },
}

local function inferCarBrand(modelName: string): string
	local lower = string.lower(modelName)
	for _, entry in ipairs(KNOWN_CAR_BRANDS) do
		if string.find(lower, entry.Key, 1, true) then
			return entry.Label
		end
	end
	return "JG CUSTOM"
end

local function makeStableVehicleId(modelName: string): string
	local slug = string.lower(modelName)
	slug = string.gsub(slug, "[^%w]+", "_")
	slug = string.gsub(slug, "^_+", "")
	slug = string.gsub(slug, "_+$", "")
	if slug == "" then
		slug = "vehicle"
	end
	return "auto_" .. slug
end

local function sampleDefaultCarColor(carModel: Instance): Color3
	for _, desc in ipairs(carModel:GetDescendants()) do
		if desc:IsA("BasePart") and desc.Transparency < 0.25 then
			local lower = string.lower(desc.Name)
			if string.find(lower, "body", 1, true) or string.find(lower, "paint", 1, true) or string.find(lower, "hood", 1, true) then
				return desc.Color
			end
		end
	end
	return Color3.fromRGB(232, 236, 244)
end

local function buildAutoVehicleEntry(carModel: Instance)
	local customIdAttr = carModel:GetAttribute("VehicleId")
	local id = if type(customIdAttr) == "string" and customIdAttr ~= ""
		then customIdAttr
		else makeStableVehicleId(carModel.Name)
	local nameAttr = carModel:GetAttribute("DisplayName")
	local displayName = if type(nameAttr) == "string" and nameAttr ~= "" then nameAttr else carModel.Name
	local brandAttr = carModel:GetAttribute("Brand")
	local brand = if type(brandAttr) == "string" and brandAttr ~= "" then string.upper(brandAttr) else inferCarBrand(displayName)
	local catAttr = carModel:GetAttribute("Category")
	local category = if type(catAttr) == "string" and catAttr ~= "" then catAttr else "Sports"
	local priceAttr = carModel:GetAttribute("Price")
	local price = if type(priceAttr) == "number" and priceAttr >= 0 then math.floor(priceAttr) else 75000
	local topSpeedAttr = carModel:GetAttribute("TopSpeed")
	local topSpeed = if type(topSpeedAttr) == "number" and topSpeedAttr > 0 then math.floor(topSpeedAttr) else 185
	local torqueAttr = carModel:GetAttribute("Torque")
	local torque = if type(torqueAttr) == "number" and torqueAttr > 0 then torqueAttr else 88
	local engineAttr = carModel:GetAttribute("EngineType")
	local engineType = if type(engineAttr) == "string" and engineAttr ~= "" then engineAttr else "Performance Engine"
	local accelTextAttr = carModel:GetAttribute("AccelerationText")
	local accelText = if type(accelTextAttr) == "string" and accelTextAttr ~= "" then accelTextAttr else "0-60 in 3.2s"
	local accelScoreAttr = carModel:GetAttribute("AccelerationScore")
	local accelScore = if type(accelScoreAttr) == "number" then math.clamp(math.floor(accelScoreAttr), 10, 100) else 88
	local handlingAttr = carModel:GetAttribute("Handling")
	local handling = if type(handlingAttr) == "number" then math.clamp(math.floor(handlingAttr), 10, 100) else 86
	local brakingAttr = carModel:GetAttribute("Braking")
	local braking = if type(brakingAttr) == "number" then math.clamp(math.floor(brakingAttr), 10, 100) else 86
	local descAttr = carModel:GetAttribute("Description")
	local description = if type(descAttr) == "string" and descAttr ~= ""
		then descAttr
		else "Showroom model ready for street cruising & custom tuning."
	local colorAttr = carModel:GetAttribute("Color")
	local defaultColor = if typeof(colorAttr) == "Color3" then colorAttr else sampleDefaultCarColor(carModel)
	local isNewAttr = carModel:GetAttribute("IsNew")
	local isNew = if type(isNewAttr) == "boolean" then isNewAttr else true

	return {
		Id = id,
		Name = displayName,
		Brand = brand,
		Category = category,
		Price = price,
		TopSpeed = topSpeed,
		Torque = torque,
		EngineType = engineType,
		AccelerationText = accelText,
		AccelerationScore = accelScore,
		Handling = handling,
		Braking = braking,
		Color = defaultColor,
		ModelName = carModel.Name,
		IsNew = isNew,
		Description = description,
	}
end

-- Dynamic Vehicle Catalog:
-- Includes all configured vehicles PLUS automatically discovers ANY new car Model
-- you drop into ServerStorage > Vehicles (published to ReplicatedStorage > VehiclePreviews)!
-- Optional Attributes on any new car Model in Studio:
--   Price (number), Brand (string), Category (string), DisplayName (string),
--   TopSpeed (number), EngineType (string), AccelerationText (string),
--   AccelerationScore (number), Handling (number), Braking (number),
--   Description (string), Color (Color3), IsNew (boolean)
function DealershipConfig.GetVehicleCatalog()
	local now = os.clock()
	if DealershipConfig._catalogCache and (now - (DealershipConfig._catalogCacheTime or 0)) < 2 then
		return DealershipConfig._catalogCache
	end

	local catalog = {}
	local knownModelNames: { [string]: boolean } = {}
	local knownIds: { [string]: boolean } = {}

	for _, vehicle in ipairs(DealershipConfig.Vehicles) do
		table.insert(catalog, vehicle)
		knownModelNames[string.lower(vehicle.ModelName)] = true
		knownIds[vehicle.Id] = true
	end

	-- Collect any newly dropped car models from ReplicatedStorage > VehiclePreviews (client & server)
	-- and ServerStorage > Vehicles (server fallback)
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local RunService = game:GetService("RunService")
	local sourceFolders: { Instance } = {}

	local previewsFolder = ReplicatedStorage:FindFirstChild("VehiclePreviews")
	if previewsFolder then
		table.insert(sourceFolders, previewsFolder)
	end
	if RunService:IsServer() then
		local ServerStorage = game:GetService("ServerStorage")
		local serverVehicles = ServerStorage:FindFirstChild("Vehicles")
		if serverVehicles then
			table.insert(sourceFolders, serverVehicles)
		end
	end

	local autoModels: { Instance } = {}
	for _, folder in ipairs(sourceFolders) do
		for _, child in ipairs(folder:GetChildren()) do
			if child:IsA("Model") then
				local lowerName = string.lower(child.Name)
				if not knownModelNames[lowerName] then
					knownModelNames[lowerName] = true
					table.insert(autoModels, child)
				end
			end
		end
	end

	table.sort(autoModels, function(a, b)
		return string.lower(a.Name) < string.lower(b.Name)
	end)

	for _, carModel in ipairs(autoModels) do
		local entry = buildAutoVehicleEntry(carModel)
		if not knownIds[entry.Id] then
			knownIds[entry.Id] = true
			table.insert(catalog, entry)
		end
	end

	DealershipConfig._catalogCache = catalog
	DealershipConfig._catalogCacheTime = now
	return catalog
end

-- Force a fresh scan (useful if you add/remove car models while the game is running in Studio)
function DealershipConfig.RefreshVehicleCatalog()
	DealershipConfig._catalogCache = nil
	DealershipConfig._catalogCacheTime = 0
	return DealershipConfig.GetVehicleCatalog()
end

-- Optional code-only way to add a car (the drag-and-drop Model method needs no code at all!)
function DealershipConfig.AddVehicle(entry)
	if type(entry) ~= "table" or type(entry.Name) ~= "string" or type(entry.ModelName) ~= "string" then
		warn("[DealershipConfig] AddVehicle needs at least { Name = ..., ModelName = ... }")
		return
	end
	entry.Id = if type(entry.Id) == "string" and entry.Id ~= "" then entry.Id else makeStableVehicleId(entry.ModelName)
	entry.Brand = if type(entry.Brand) == "string" and entry.Brand ~= "" then entry.Brand else inferCarBrand(entry.Name)
	entry.Category = entry.Category or "Sports"
	entry.Price = entry.Price or 75000
	entry.TopSpeed = entry.TopSpeed or 185
	entry.Torque = entry.Torque or 88
	entry.EngineType = entry.EngineType or "Performance Engine"
	entry.AccelerationText = entry.AccelerationText or "0-60 in 3.2s"
	entry.AccelerationScore = entry.AccelerationScore or 88
	entry.Handling = entry.Handling or 86
	entry.Braking = entry.Braking or 86
	entry.Color = entry.Color or Color3.fromRGB(232, 236, 244)
	entry.IsNew = if type(entry.IsNew) == "boolean" then entry.IsNew else true
	entry.Description = entry.Description or "Showroom model ready for street cruising & custom tuning."
	table.insert(DealershipConfig.Vehicles, entry)
	DealershipConfig.RefreshVehicleCatalog()
	return entry
end

-- Quick lookup helper by vehicle Id (supports both configured & drag-and-drop cars!)
function DealershipConfig.GetVehicleById(vehicleId: string)
	for _, vehicle in ipairs(DealershipConfig.GetVehicleCatalog()) do
		if vehicle.Id == vehicleId then
			return vehicle
		end
	end
	return nil
end

-- Smart body-paint helper used by both the Showroom preview and spawned cars
local BODY_KEYWORDS = { "body", "paint", "shell", "hood", "door", "roof", "bumper", "fender", "trunk", "spoiler", "panel" }
local SKIP_KEYWORDS = {
	"wheel", "tire", "tyre", "rim", "glass", "window", "windshield",
	"light", "headlight", "taillight", "brake", "plate", "seat", "interior",
	"mirror", "exhaust", "grille", "grill", "kidney", "vent", "diffuser",
	"splitter", "intake", "trim", "carbon", "lip", "skirt",
	"caliper", "badge", "logo", "emblem", "dash", "steering", "wiper",
	"radiator", "intercooler", "engine", "underbody", "chrome",
	"handle", "antenna", "muffler", "pipe", "nopaint",
}

local function nameMatchesAny(lowerName: string, keywords: { string }): boolean
	for _, kw in ipairs(keywords) do
		if string.find(lowerName, kw, 1, true) then
			return true
		end
	end
	return false
end

local function isInsideFolderNamed(inst: Instance, targetLower: string): boolean
	local current = inst.Parent
	while current and current ~= game do
		if string.lower(current.Name) == targetLower then
			return true
		end
		current = current.Parent
	end
	return false
end

DealershipConfig.PaintFinishes = { "Gloss", "Metallic", "Matte" }

-- Customize the exact Roblox Material, MaterialVariant (from MaterialService), and Reflectance for each finish:
DealershipConfig.FinishSettings = {
	Gloss = {
		Material = Enum.Material.SmoothPlastic,
		MaterialVariant = "", -- optional: put your custom MaterialVariant name here
		Reflectance = 0.28,
	},
	Metallic = {
		Material = Enum.Material.Metal,
		MaterialVariant = "", -- optional: put your custom MaterialVariant name here
		Reflectance = 0.42,
	},
	Matte = {
		Material = Enum.Material.Plastic,
		MaterialVariant = "", -- optional: put your custom MaterialVariant name here
		Reflectance = 0,
	},
}

function DealershipConfig.ApplyPaintToModel(model: Model, color: Color3, finish: string?)
	local folderOrAttrPaintable = {}
	local namedPaintParts = {}
	local explicitBodyParts = {}
	local fallbackParts = {}

	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") and not desc:IsA("VehicleSeat") and not desc:IsA("Seat") then
			if desc:GetAttribute("NoPaint") == true then
				continue
			end

			local lower = string.lower(desc.Name)
			if desc:GetAttribute("Paintable") == true
				or isInsideFolderNamed(desc, "paint")
				or isInsideFolderNamed(desc, "bodypaint")
			then
				table.insert(folderOrAttrPaintable, desc)
				continue
			end

			if lower == "paint" then
				table.insert(namedPaintParts, desc)
				table.insert(explicitBodyParts, desc)
				continue
			end

			if not nameMatchesAny(lower, SKIP_KEYWORDS) then
				if nameMatchesAny(lower, BODY_KEYWORDS) then
					table.insert(explicitBodyParts, desc)
				elseif desc.Transparency < 0.15
					and desc.Material ~= Enum.Material.Glass
					and desc.Material ~= Enum.Material.Neon
					and desc.Material ~= Enum.Material.Rubber
				then
					table.insert(fallbackParts, desc)
				end
			end
		end
	end

	local chosenFinish = finish or "Gloss"
	local targets
	if #folderOrAttrPaintable > 0 then
		targets = folderOrAttrPaintable
		for _, p in ipairs(namedPaintParts) do
			table.insert(targets, p)
		end
	elseif #explicitBodyParts > 0 then
		targets = explicitBodyParts
	else
		targets = fallbackParts
	end

	for _, part in ipairs(targets) do
		if part:IsA("UnionOperation") then
			pcall(function()
				part.UsePartColor = true
			end)
		elseif part:IsA("MeshPart") and part.TextureID ~= "" then
			pcall(function()
				part.TextureID = ""
			end)
		end

		-- Remove any PBR SurfaceAppearance and clear MaterialVariant on painted body parts
		-- so Gloss / Metallic / Matte Material and Reflectance always take effect (e.g. GT500 & Supra).
		for _, child in ipairs(part:GetChildren()) do
			if child:IsA("SurfaceAppearance") then
				pcall(function()
					child:Destroy()
				end)
			elseif child:IsA("SpecialMesh") and child.TextureId ~= "" then
				pcall(function()
					child.VertexColor = Vector3.new(color.R, color.G, color.B)
				end)
			end
		end

		local finishConfig = DealershipConfig.FinishSettings[chosenFinish] or DealershipConfig.FinishSettings.Gloss

		pcall(function()
			part.Color = color
			part.Material = finishConfig.Material
			part.MaterialVariant = finishConfig.MaterialVariant or ""
			part.Reflectance = finishConfig.Reflectance or 0
		end)
	end
end

-- ============================================================================
-- CUSTOMIZATION WORKSHOP CATALOG (WHEELS & BODYKITS)
-- ============================================================================
DealershipConfig.CustomizationPrices = {
	PaintColor = 1500,
	PaintFinish = 2500,
	WheelColor = 2000,
	SuspensionHeight = 2000,
	WheelOffset = 1500,
	Camber = 1500,
	LicensePlateText = 1500,
	InteriorColor = 2000,
	InteriorMaterial = 1500,
	AmbientLight = 1200,
}

DealershipConfig.InteriorColors = {
	{ Name = "Obsidian Black", Color = Color3.fromRGB(22, 23, 28) },
	{ Name = "Cognac Saddle", Color = Color3.fromRGB(168, 92, 46) },
	{ Name = "Crimson Red", Color = Color3.fromRGB(178, 28, 36) },
	{ Name = "Cream Ivory", Color = Color3.fromRGB(234, 224, 206) },
	{ Name = "Espresso Brown", Color = Color3.fromRGB(78, 48, 34) },
	{ Name = "Slate Gray", Color = Color3.fromRGB(92, 98, 112) },
	{ Name = "Navy Alcantara", Color = Color3.fromRGB(28, 44, 84) },
	{ Name = "Emerald Racing", Color = Color3.fromRGB(26, 98, 66) },
	{ Name = "Burnt Orange", Color = Color3.fromRGB(212, 96, 28) },
	{ Name = "Mocha Tan", Color = Color3.fromRGB(182, 146, 108) },
	{ Name = "Pure White", Color = Color3.fromRGB(244, 245, 248) },
	{ Name = "Royal Purple", Color = Color3.fromRGB(96, 44, 148) },
}

DealershipConfig.InteriorMaterials = {
	{ Id = "Leather", Name = "Leather", Material = Enum.Material.SmoothPlastic, Reflectance = 0.04 },
	{ Id = "Alcantara", Name = "Alcantara", Material = Enum.Material.Fabric, Reflectance = 0 },
	{ Id = "Carbon", Name = "Carbon", Material = Enum.Material.DiamondPlate, Reflectance = 0.08 },
}

DealershipConfig.AmbientLightColors = {
	{ Id = "Off", Name = "Off", Color = nil, Swatch = Color3.fromRGB(36, 38, 48) },
	{ Id = "IceWhite", Name = "Ice White", Color = Color3.fromRGB(230, 242, 255), Swatch = Color3.fromRGB(230, 242, 255) },
	{ Id = "Cyan", Name = "Cyan", Color = Color3.fromRGB(0, 224, 255), Swatch = Color3.fromRGB(0, 224, 255) },
	{ Id = "Crimson", Name = "Crimson", Color = Color3.fromRGB(255, 42, 58), Swatch = Color3.fromRGB(255, 42, 58) },
	{ Id = "Amber", Name = "Amber", Color = Color3.fromRGB(255, 178, 42), Swatch = Color3.fromRGB(255, 178, 42) },
	{ Id = "Violet", Name = "Violet", Color = Color3.fromRGB(174, 84, 255), Swatch = Color3.fromRGB(174, 84, 255) },
	{ Id = "Emerald", Name = "Emerald", Color = Color3.fromRGB(48, 232, 138), Swatch = Color3.fromRGB(48, 232, 138) },
	{ Id = "HotPink", Name = "Hot Pink", Color = Color3.fromRGB(255, 64, 178), Swatch = Color3.fromRGB(255, 64, 178) },
}

function DealershipConfig.GetInteriorMaterialById(matId: string?)
	for _, m in ipairs(DealershipConfig.InteriorMaterials) do
		if m.Id == matId then
			return m
		end
	end
	return DealershipConfig.InteriorMaterials[1]
end

function DealershipConfig.GetAmbientLightById(ambId: string?)
	for _, a in ipairs(DealershipConfig.AmbientLightColors) do
		if a.Id == ambId then
			return a
		end
	end
	return DealershipConfig.AmbientLightColors[1]
end

DealershipConfig.LicensePlateStyles = {
	{
		Id = "ClassicWhite",
		Name = "Classic White",
		Price = 0,
		BgColor = Color3.fromRGB(244, 246, 250),
		TextColor = Color3.fromRGB(16, 18, 26),
		AccentColor = Color3.fromRGB(28, 36, 56),
		BorderColor = Color3.fromRGB(190, 196, 208),
		HeaderText = "MOTORSPORT",
	},
	{
		Id = "ObsidianBlack",
		Name = "Obsidian Stealth",
		Price = 1000,
		BgColor = Color3.fromRGB(14, 15, 20),
		TextColor = Color3.fromRGB(248, 248, 252),
		AccentColor = Color3.fromRGB(248, 248, 252),
		BorderColor = Color3.fromRGB(80, 84, 98),
		HeaderText = "OBSIDIAN",
	},
	{
		Id = "SunsetGold",
		Name = "California Sunset",
		Price = 1500,
		BgColor = Color3.fromRGB(245, 232, 196),
		TextColor = Color3.fromRGB(20, 34, 72),
		AccentColor = Color3.fromRGB(192, 42, 42),
		BorderColor = Color3.fromRGB(202, 166, 98),
		HeaderText = "CALIFORNIA",
	},
	{
		Id = "JDMGreen",
		Name = "Tokyo JDM",
		Price = 1500,
		BgColor = Color3.fromRGB(248, 250, 248),
		TextColor = Color3.fromRGB(18, 96, 48),
		AccentColor = Color3.fromRGB(18, 96, 48),
		BorderColor = Color3.fromRGB(185, 204, 190),
		HeaderText = "TOKYO",
	},
	{
		Id = "MidnightGold",
		Name = "Midnight Gold",
		Price = 2500,
		BgColor = Color3.fromRGB(16, 16, 20),
		TextColor = Color3.fromRGB(238, 196, 92),
		AccentColor = Color3.fromRGB(238, 196, 92),
		BorderColor = Color3.fromRGB(196, 156, 66),
		HeaderText = "EXECUTIVE",
	},
	{
		Id = "CarbonRace",
		Name = "Carbon Race",
		Price = 3000,
		BgColor = Color3.fromRGB(26, 28, 36),
		TextColor = Color3.fromRGB(252, 252, 255),
		AccentColor = Color3.fromRGB(220, 38, 46),
		BorderColor = Color3.fromRGB(220, 38, 46),
		HeaderText = "RACING SPEC",
	},
}

function DealershipConfig.GetLicensePlateStyleById(styleId: string)
	for _, st in ipairs(DealershipConfig.LicensePlateStyles) do
		if st.Id == styleId then
			return st
		end
	end
	return DealershipConfig.LicensePlateStyles[1]
end

function DealershipConfig.SanitizePlateText(rawText: any): string
	if type(rawText) ~= "string" then
		return ""
	end
	local upper = string.upper(rawText)
	local cleaned = string.gsub(upper, "[^A-Z0-9 %-#]", "")
	cleaned = string.gsub(cleaned, "^%s+", "")
	cleaned = string.gsub(cleaned, "%s+$", "")
	if #cleaned > 8 then
		cleaned = string.sub(cleaned, 1, 8)
	end
	return cleaned
end

DealershipConfig.StanceLimits = {
	SuspensionMin = -0.65,
	SuspensionMax = 0.85,
	OffsetMin = -0.35,
	OffsetMax = 0.65,
	CamberMin = -18,
	CamberMax = 6,
}

DealershipConfig.WheelPalette = {
	{ Name = "Factory Silver", Color = Color3.fromRGB(205, 210, 218) },
	{ Name = "Gloss Black", Color = Color3.fromRGB(18, 19, 22) },
	{ Name = "Gunmetal", Color = Color3.fromRGB(72, 76, 86) },
	{ Name = "Bronze Gold", Color = Color3.fromRGB(184, 146, 82) },
	{ Name = "Chrome White", Color = Color3.fromRGB(244, 246, 252) },
	{ Name = "Champagne", Color = Color3.fromRGB(218, 194, 148) },
	{ Name = "Satin Copper", Color = Color3.fromRGB(178, 102, 62) },
	{ Name = "Racing Red", Color = Color3.fromRGB(190, 28, 36) },
	{ Name = "Cobalt Blue", Color = Color3.fromRGB(34, 92, 210) },
	{ Name = "Carbon Grey", Color = Color3.fromRGB(42, 44, 50) },
}

-- Stock OEM is always available; all custom wheels are auto-loaded from ReplicatedStorage > CustomWheels!
DealershipConfig.WheelStyles = {
	{ Id = "Stock", Name = "Stock OEM", Price = 0, Material = Enum.Material.Metal, Reflectance = 0.25 },
}

DealershipConfig.Bodykits = {
	{ Id = "Stock", Name = "Stock Body", Price = 0, Description = "Factory OEM aero" },
	{ Id = "StreetAero", Name = "Street Aero", Price = 4500, Description = "Carbon front splitter & rear lip" },
	{ Id = "TrackGT", Name = "Track GT", Price = 8500, Description = "Front splitter, side skirts & GT wing" },
	{ Id = "WidebodyPro", Name = "Widebody Pro", Price = 14000, Description = "Full carbon aero, diffuser & tall GT wing" },
}

function DealershipConfig.GetWheelCatalog()
	local catalog = {}
	local seen: { [string]: boolean } = {}

	-- Always include Stock OEM first so players can revert to factory wheels
	for _, style in ipairs(DealershipConfig.WheelStyles) do
		table.insert(catalog, style)
		seen[string.lower(style.Id)] = true
		seen[string.lower(style.Name)] = true
	end

	-- Auto-discover every wheel model placed inside ReplicatedStorage > CustomWheels
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local customFolder = ReplicatedStorage:FindFirstChild("CustomWheels")
	if customFolder then
		local children = customFolder:GetChildren()
		table.sort(children, function(a, b)
			return string.lower(a.Name) < string.lower(b.Name)
		end)
		for _, child in ipairs(children) do
			if child:IsA("Model") or child:IsA("BasePart") or child:IsA("Folder") then
				local lower = string.lower(child.Name)
				if not seen[lower] then
					seen[lower] = true
					local customPrice = child:GetAttribute("Price")
					table.insert(catalog, {
						Id = child.Name,
						Name = child.Name,
						Price = if type(customPrice) == "number" then customPrice else 4500,
						Material = Enum.Material.Metal,
						Reflectance = 0.35,
					})
				end
			end
		end
	end

	return catalog
end

function DealershipConfig.GetWheelStyleById(id: string)
	local lower = string.lower(id)
	for _, style in ipairs(DealershipConfig.GetWheelCatalog()) do
		if string.lower(style.Id) == lower or string.lower(style.Name) == lower then
			return style
		end
	end
	return DealershipConfig.WheelStyles[1]
end

function DealershipConfig.GetBodykitById(id: string)
	for _, kit in ipairs(DealershipConfig.Bodykits) do
		if kit.Id == id then
			return kit
		end
	end
	return DealershipConfig.Bodykits[1]
end

local RIM_KEYWORDS = { "rim", "spoke", "hub", "alloy", "wheel", "center", "cap" }
local TIRE_KEYWORDS = {
	"tire",
	"tyre",
	"rubber",
	"tread",
	"sidewall",
	"brake",
	"caliper",
	"rotor",
	"disc",
	"disk",
	"pad",
	"brembo",
	"steering",
	"suspension",
	"knuckle",
	"axle",
}

-- ============================================================================
-- CAR FORWARD / ORIENTATION DETECTION
-- Works for ANY car Model, no matter which way it was authored:
--   1. Measures the car's length axis from its own body geometry (not world axes)
--   2. Uses the DriveSeat only to decide which end is the nose
-- Per-model override in Studio: Attribute "YawOffset" (number, degrees)
--   e.g. 90 / -90 / 180 to instantly correct a model that still looks off.
-- ============================================================================
local CAR_WHEELISH_KEYWORDS = {
	"wheel", "tire", "tyre", "rim", "spoke", "caliper", "rotor", "disc", "disk",
	"brake", "axle", "suspension", "knuckle", "hub",
}

local function isWheelLikePart(part: BasePart, model: Model): boolean
	local curr: Instance? = part
	while curr and curr ~= model do
		local lower = string.lower(curr.Name)
		if lower == "wheels" or lower == "rims" then
			return true
		end
		curr = curr.Parent
	end
	return nameMatchesAny(string.lower(part.Name), CAR_WHEELISH_KEYWORDS)
end

function DealershipConfig.GetCarForward(model: Model): Vector3
	local fallback = Vector3.new(0, 0, -1)
	if not model then
		return fallback
	end

	-- The DriveSeat tells us which end is the front (and therefore the nose direction)
	local seatForward: Vector3? = nil
	local driveSeat = model:FindFirstChildWhichIsA("VehicleSeat", true)
	if driveSeat then
		local seatLook = Vector3.new(driveSeat.CFrame.LookVector.X, 0, driveSeat.CFrame.LookVector.Z)
		if seatLook.Magnitude > 0.001 then
			seatForward = seatLook.Unit
		end
	end

	-- Largest body (non-wheel) part defines a level reference frame, so the car's
	-- authored world rotation never matters
	local refPart: BasePart? = nil
	local refVolume = -1
	local anyPart: BasePart? = nil
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") and desc.Transparency < 0.95 then
			if not anyPart then
				anyPart = desc
			end
			if not isWheelLikePart(desc, model) then
				local volume = desc.Size.X * desc.Size.Y * desc.Size.Z
				if volume > refVolume then
					refVolume = volume
					refPart = desc
				end
			end
		end
	end
	refPart = refPart or anyPart
	if not refPart then
		return seatForward or fallback
	end

	local refLook = refPart.CFrame.LookVector
	refLook = Vector3.new(refLook.X, 0, refLook.Z)
	if refLook.Magnitude < 0.001 then
		refLook = Vector3.new(0, 0, -1)
	end
	local refCF = CFrame.lookAt(Vector3.zero, refLook.Unit)
	local invRef = refCF:Inverse()

	-- Measure how far the car spreads along the reference frame's X (width) vs Z (length)
	local minX, maxX = math.huge, -math.huge
	local minZ, maxZ = math.huge, -math.huge
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") and desc.Transparency < 0.95 then
			local localCF = invRef * desc.CFrame
			local hs = desc.Size * 0.5
			for _, sx in ipairs({ -1, 1 }) do
				for _, sy in ipairs({ -1, 1 }) do
					for _, sz in ipairs({ -1, 1 }) do
						local corner = localCF * Vector3.new(hs.X * sx, hs.Y * sy, hs.Z * sz)
						minX = math.min(minX, corner.X)
						maxX = math.max(maxX, corner.X)
						minZ = math.min(minZ, corner.Z)
						maxZ = math.max(maxZ, corner.Z)
					end
				end
			end
		end
	end

	local lengthX = maxX - minX
	local lengthZ = maxZ - minZ

	local axis: Vector3? = nil
	if lengthZ > 0.5 and lengthZ >= lengthX * 1.12 then
		axis = refCF.LookVector
	elseif lengthX > 0.5 and lengthX >= lengthZ * 1.12 then
		axis = refCF.RightVector
	end

	if not axis then
		-- Roughly square footprint (or a single block): trust the seat, else assume -Z
		return seatForward or fallback
	end

	-- The axis is a line, not a direction: the seat decides which way the nose points
	if seatForward and axis:Dot(seatForward) < 0 then
		axis = -axis
	end
	return axis
end

-- Yaw (radians) to apply with CFrame.Angles(0, yaw, 0) so the car's nose faces -Z.
-- Includes the optional "YawOffset" model Attribute (degrees) for manual correction.
function DealershipConfig.GetCarYawAngle(model: Model): number
	local forward = DealershipConfig.GetCarForward(model)
	local yaw = math.atan2(forward.X, -forward.Z)
	if model then
		local offset = model:GetAttribute("YawOffset")
		if typeof(offset) == "number" then
			yaw += math.rad(offset)
		end
	end
	return yaw
end

local function getCarYawFrame(model: Model): CFrame
	local bboxCF = model:GetBoundingBox()
	local forward = DealershipConfig.GetCarForward(model)
	local carYaw = math.atan2(-forward.X, -forward.Z)
	return CFrame.new(bboxCF.Position) * CFrame.Angles(0, carYaw, 0)
end

local EXPLICIT_RIM_KEYWORDS = { "rim", "spoke", "alloy", "hub", "center", "cap" }
local PRIMARY_RIM_KEYWORDS = { "rim", "spoke", "alloy" }

local function hasAncestorMatching(part: Instance, keywords: { string }, stopAt: Instance?): boolean
	local curr: Instance? = part.Parent
	while curr and curr ~= stopAt and curr ~= game do
		local lower = string.lower(curr.Name)
		if lower == "wheels" or lower == "rims" or lower == "fl" or lower == "fr" or lower == "rl" or lower == "rr" then
			break
		end
		if nameMatchesAny(lower, keywords) then
			return true
		end
		curr = curr.Parent
	end
	return false
end

local function isExplicitPrimaryRim(part: BasePart, stopAt: Instance?): boolean
	local lower = string.lower(part.Name)
	return nameMatchesAny(lower, PRIMARY_RIM_KEYWORDS) or hasAncestorMatching(part, PRIMARY_RIM_KEYWORDS, stopAt)
end

local function getOriginalWheelColor(part: BasePart): Color3
	local saved = part:GetAttribute("OrigWheelColor")
	if typeof(saved) == "Color3" then
		return saved
	end
	part:SetAttribute("OrigWheelColor", part.Color)
	return part.Color
end

local function getOriginalWheelTexture(part: BasePart): string?
	if not part:IsA("MeshPart") then
		return nil
	end
	local saved = part:GetAttribute("OrigWheelTexture")
	if type(saved) == "string" then
		return saved
	end
	part:SetAttribute("OrigWheelTexture", part.TextureID)
	return part.TextureID
end

local function isTireOrBrakePart(part: BasePart, stopAt: Instance?): boolean
	if part:GetAttribute("NoPaint") == true then
		return true
	end
	local lower = string.lower(part.Name)
	if nameMatchesAny(lower, TIRE_KEYWORDS) or hasAncestorMatching(part, TIRE_KEYWORDS, stopAt) then
		return true
	end
	if part.Material == Enum.Material.Rubber or part.Material == Enum.Material.Fabric then
		return true
	end
	if part:IsA("Part") and part.Shape == Enum.PartType.Ball then
		return true
	end
	-- Use the saved ORIGINAL color so painting a rim Obsidian Black never tricks us into thinking it's a tire!
	if not isExplicitPrimaryRim(part, stopAt) then
		local c = getOriginalWheelColor(part)
		local luma = 0.299 * c.R + 0.587 * c.G + 0.114 * c.B
		if luma < 0.24 then
			return true
		end
	end
	return false
end

local function paintCustomWheelRims(wheelModel: Model, wheelColor: Color3)
	local visibleParts: { BasePart } = {}
	local hasExplicitRim = false
	local largestPart: BasePart? = nil
	local maxDiam = 0

	for _, p in ipairs(wheelModel:GetDescendants()) do
		if p:IsA("BasePart") and p.Transparency < 0.95 then
			table.insert(visibleParts, p)
			local isBlocked = isTireOrBrakePart(p, wheelModel)
			if not isBlocked then
				if isExplicitPrimaryRim(p, wheelModel) then
					hasExplicitRim = true
				end
			end
			local lower = string.lower(p.Name)
			local isBrakeOnly = string.find(lower, "brake", 1, true) ~= nil
				or string.find(lower, "caliper", 1, true) ~= nil
				or string.find(lower, "rotor", 1, true) ~= nil
				or string.find(lower, "disc", 1, true) ~= nil
				or string.find(lower, "disk", 1, true) ~= nil
				or hasAncestorMatching(p, { "brake", "caliper", "rotor", "disc", "disk" }, wheelModel)
			if not isBrakeOnly then
				local d = math.max(p.Size.X, p.Size.Y, p.Size.Z)
				if d > maxDiam then
					maxDiam = d
					largestPart = p
				end
			end
		end
	end

	for _, p in ipairs(visibleParts) do
		if not isTireOrBrakePart(p, wheelModel) then
			local shouldPaint = if hasExplicitRim
				then isExplicitPrimaryRim(p, wheelModel)
				elseif #visibleParts >= 2 then (p ~= largestPart)
				else true
			if shouldPaint then
				pcall(function()
					if p:IsA("UnionOperation") then
						p.UsePartColor = true
					elseif p:IsA("MeshPart") and p.TextureID ~= "" then
						p.TextureID = ""
					end
					for _, child in ipairs(p:GetChildren()) do
						if child:IsA("SurfaceAppearance") then
							child:Destroy()
						end
					end
					p.Color = wheelColor
				end)
			end
		end
	end
end

DealershipConfig.PaintWheelModelRims = paintCustomWheelRims

local function createWheelPart(
	parent: Instance,
	hubPart: BasePart?,
	cf: CFrame,
	size: Vector3,
	shape: Enum.PartType,
	color: Color3,
	material: Enum.Material,
	reflectance: number,
	isPreview: boolean
): Part
	local p = Instance.new("Part")
	p.Name = "CustomWheelPart"
	p.Shape = shape
	p.Size = size
	p.Color = color
	p.Material = material
	p.Reflectance = reflectance
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.Massless = true
	p.Anchored = isPreview
	p.CFrame = cf
	p.Parent = parent

	if not isPreview and hubPart then
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = hubPart
		weld.Part1 = p
		weld.Parent = p
	end

	return p
end

local function getOriginalWheelTransparency(part: BasePart): number
	local saved = part:GetAttribute("OriginalWheelTransparency")
	if type(saved) == "number" then
		return saved
	end
	part:SetAttribute("OriginalWheelTransparency", part.Transparency)
	return part.Transparency
end

local function collectWheelSlots(model: Model, carFrame: CFrame)
	local slots = {}

	-- Priority 1: Standard A-Chassis / structured "Wheels" folder (FL, FR, RL, RR)
	local wheelsFolder = model:FindFirstChild("Wheels", true)
	if wheelsFolder then
		for _, child in ipairs(wheelsFolder:GetChildren()) do
			local hubPart: BasePart? = nil
			local largestPart: BasePart? = nil
			local largestVol = 0
			local maxRadius = 0
			local minWidth = math.huge
			local visualParts: { BasePart } = {}

			if child:IsA("BasePart") then
				hubPart = child
				local origT = getOriginalWheelTransparency(child)
				if origT < 0.95 then
					table.insert(visualParts, child)
				end
				local dims = { child.Size.X, child.Size.Y, child.Size.Z }
				table.sort(dims)
				minWidth = math.min(minWidth, dims[1])
				maxRadius = math.max(maxRadius, dims[3] * 0.5)
			end

			for _, desc in ipairs(child:GetDescendants()) do
				if desc:IsA("BasePart") and desc.Name ~= "CustomWheelPart" then
					if not hubPart then
						hubPart = desc
					end
					local origT = getOriginalWheelTransparency(desc)
					if origT < 0.95 then
						table.insert(visualParts, desc)
						local lower = string.lower(desc.Name)
						if not string.find(lower, "caliper", 1, true) and not string.find(lower, "brake", 1, true) then
							local vol = desc.Size.X * desc.Size.Y * desc.Size.Z
							if vol > largestVol then
								largestVol = vol
								largestPart = desc
							end
							local dims = { desc.Size.X, desc.Size.Y, desc.Size.Z }
							table.sort(dims)
							minWidth = math.min(minWidth, dims[1])
							maxRadius = math.max(maxRadius, dims[3] * 0.5)
						end
					end
				end
			end

			if hubPart then
				-- In A-Chassis, child (FL/FR/RL/RR) IS the exact axle center!
				-- Otherwise use the largest tire/wheel part's exact center (never skewed by calipers/spokes).
				local center = if child:IsA("BasePart")
					then child.Position
					elseif largestPart then largestPart.Position
					else hubPart.Position
				local localPos = carFrame:PointToObjectSpace(center)
				local side = if localPos.X >= 0 then 1 else -1
				local radius = math.clamp(if maxRadius > 0.3 then maxRadius else 1.5, 0.9, 3.0)
				local width = math.clamp(if minWidth < math.huge and minWidth > 0.2 then minWidth else 1.0, 0.55, 2.0)

				table.insert(slots, {
					Hub = hubPart,
					Container = child,
					Center = center,
					Side = side,
					IsFront = localPos.Z <= 0,
					Radius = radius,
					Width = width,
					VisualParts = visualParts,
				})
			end
		end
	end

	-- Priority 2: Fallback for models without a Wheels folder — detect 4 corner wheels
	if #slots == 0 then
		local quadrants: { [string]: { Parts: { BasePart } } } = {}
		for _, desc in ipairs(model:GetDescendants()) do
			if desc:IsA("BasePart") and desc.Name ~= "CustomWheelPart" then
				local origT = getOriginalWheelTransparency(desc)
				if origT < 0.95 then
					local lower = string.lower(desc.Name)
					if nameMatchesAny(lower, RIM_KEYWORDS) or nameMatchesAny(lower, TIRE_KEYWORDS) then
						if not string.find(lower, "steering", 1, true) then
							local lp = carFrame:PointToObjectSpace(desc.Position)
							local key = (if lp.X >= 0 then "R" else "L") .. (if lp.Z <= 0 then "F" else "R")
							if not quadrants[key] then
								quadrants[key] = { Parts = {} }
							end
							table.insert(quadrants[key].Parts, desc)
						end
					end
				end
			end
		end

		for _, q in pairs(quadrants) do
			local posSum = Vector3.zero
			local maxRadius = 0
			local minWidth = math.huge
			for _, p in ipairs(q.Parts) do
				posSum += p.Position
				local dims = { p.Size.X, p.Size.Y, p.Size.Z }
				table.sort(dims)
				minWidth = math.min(minWidth, dims[1])
				maxRadius = math.max(maxRadius, dims[3] * 0.5)
			end
			local center = posSum / #q.Parts
			local lp = carFrame:PointToObjectSpace(center)
			table.insert(slots, {
				Hub = q.Parts[1],
				Container = nil,
				Center = center,
				Side = if lp.X >= 0 then 1 else -1,
				IsFront = lp.Z <= 0,
				Radius = math.clamp(if maxRadius > 0.3 then maxRadius else 1.5, 0.9, 3.0),
				Width = math.clamp(if minWidth < math.huge and minWidth > 0.2 then minWidth else 1.0, 0.55, 2.0),
				VisualParts = q.Parts,
			})
		end
	end

	return slots
end

local function buildProceduralWheelRim(
	parent: Instance,
	slot: any,
	carFrame: CFrame,
	style: any,
	wheelColor: Color3,
	isPreview: boolean
)
	local rimRadius = slot.Radius * 0.72
	local rimDiameter = rimRadius * 2
	local rimWidth = slot.Width * 0.86
	local outward = slot.Side -- +1 right (+X), -1 left (-X)
	local wheelCF = CFrame.new(slot.Center) * (carFrame - carFrame.Position)

	local mat = style.Material or Enum.Material.Metal
	local refl = style.Reflectance or 0.3
	local darkInner = Color3.fromRGB(22, 24, 30)
	local chromeAccent = Color3.fromRGB(235, 238, 245)

	-- Inner dark brake/barrel backing so wheel never looks hollow
	createWheelPart(
		parent,
		slot.Hub,
		wheelCF * CFrame.new(outward * (rimWidth * 0.08), 0, 0),
		Vector3.new(rimWidth * 0.78, rimDiameter * 0.92, rimDiameter * 0.92),
		Enum.PartType.Cylinder,
		darkInner,
		Enum.Material.Metal,
		0.1,
		isPreview
	)

	-- Outer rim lip ring
	local lipOffset = outward * (rimWidth * 0.34)
	local lipThickness = if style.Id == "DeepDish" then rimWidth * 0.36 else rimWidth * 0.2
	local lipColor = if style.Id == "DeepDish" then chromeAccent else wheelColor
	local lipRefl = if style.Id == "DeepDish" then 0.65 else refl
	createWheelPart(
		parent,
		slot.Hub,
		wheelCF * CFrame.new(lipOffset, 0, 0),
		Vector3.new(lipThickness, rimDiameter, rimDiameter),
		Enum.PartType.Cylinder,
		lipColor,
		mat,
		lipRefl,
		isPreview
	)

	-- Recessed face backing inside the lip
	createWheelPart(
		parent,
		slot.Hub,
		wheelCF * CFrame.new(outward * (rimWidth * 0.38), 0, 0),
		Vector3.new(0.08, rimDiameter * 0.84, rimDiameter * 0.84),
		Enum.PartType.Cylinder,
		darkInner,
		Enum.Material.SmoothPlastic,
		0.05,
		isPreview
	)

	-- Distinct 3D spoke/disc geometry per wheel style
	local faceX = outward * (if style.Id == "DeepDish" then rimWidth * 0.34 else rimWidth * 0.44)
	if style.Id == "ForgedAero" then
		-- Smooth full-face satin aero disc + center lock
		createWheelPart(
			parent,
			slot.Hub,
			wheelCF * CFrame.new(faceX, 0, 0),
			Vector3.new(0.14, rimDiameter * 0.88, rimDiameter * 0.88),
			Enum.PartType.Cylinder,
			wheelColor,
			Enum.Material.SmoothPlastic,
			0.18,
			isPreview
		)
		-- 8 subtle radial turbine vents
		for i = 0, 7 do
			local angle = (i / 8) * math.pi * 2
			local spokeCF = wheelCF * CFrame.new(faceX + outward * 0.05, 0, 0) * CFrame.Angles(angle, 0, 0)
			createWheelPart(
				parent,
				slot.Hub,
				spokeCF * CFrame.new(0, rimRadius * 0.56, 0),
				Vector3.new(0.08, rimRadius * 0.32, 0.14),
				Enum.PartType.Block,
				darkInner,
				Enum.Material.Metal,
				0.1,
				isPreview
			)
		end
	else
		local spokeCount = if style.Id == "Sport5" then 5 elseif style.Id == "DeepDish" then 6 else 10
		local spokeThick = if style.Id == "Sport5" then 0.24 elseif style.Id == "DeepDish" then 0.18 else 0.11
		for i = 0, spokeCount - 1 do
			local angle = (i / spokeCount) * math.pi * 2
			local spokeCF = wheelCF * CFrame.new(faceX, 0, 0) * CFrame.Angles(angle, 0, 0)
			createWheelPart(
				parent,
				slot.Hub,
				spokeCF * CFrame.new(0, rimRadius * 0.44, 0),
				Vector3.new(0.14, rimRadius * 0.86, spokeThick),
				Enum.PartType.Block,
				wheelColor,
				mat,
				refl,
				isPreview
			)
		end
	end

	-- Center hub cap
	createWheelPart(
		parent,
		slot.Hub,
		wheelCF * CFrame.new(faceX + outward * 0.06, 0, 0),
		Vector3.new(0.16, rimDiameter * 0.24, rimDiameter * 0.24),
		Enum.PartType.Cylinder,
		if style.Id == "TrackMulti" then Color3.fromRGB(200, 38, 46) else chromeAccent,
		Enum.Material.Metal,
		0.45,
		isPreview
	)
end

local function findUserWheelTemplate(styleId: string, styleName: string): Instance?
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local userWheelLibrary = ReplicatedStorage:FindFirstChild("CustomWheels")
	if not userWheelLibrary then
		return nil
	end
	local lowerId = string.lower(styleId)
	local lowerName = string.lower(styleName)
	for _, child in ipairs(userWheelLibrary:GetChildren()) do
		local cName = string.lower(child.Name)
		if cName == lowerId or cName == lowerName then
			return child
		end
	end
	return nil
end

local function cloneWheelAsModel(template: Instance): Model
	local wrapper = Instance.new("Model")
	wrapper.Name = "CustomWheelClone"
	local preservedPrimary: BasePart? = nil
	if template:IsA("Model") then
		local cloned = template:Clone()
		preservedPrimary = cloned.PrimaryPart
		for _, child in ipairs(cloned:GetChildren()) do
			child.Parent = wrapper
		end
		cloned:Destroy()
	elseif template:IsA("BasePart") then
		local cloned = template:Clone()
		cloned.Parent = wrapper
	else
		for _, child in ipairs(template:GetChildren()) do
			child:Clone().Parent = wrapper
		end
	end

	-- Respect user-set PrimaryPart if present; otherwise pick largest BasePart (tire/rim)
	-- so GetBoundingBox() measures in the wheel's TRUE local orientation instead of a skewed world AABB!
	if preservedPrimary and preservedPrimary:IsDescendantOf(wrapper) then
		wrapper.PrimaryPart = preservedPrimary
	else
		local biggestPart: BasePart? = nil
		local biggestVol = -1
		for _, desc in ipairs(wrapper:GetDescendants()) do
			if desc:IsA("BasePart") and desc.Transparency < 0.95 then
				local vol = desc.Size.X * desc.Size.Y * desc.Size.Z
				if vol > biggestVol then
					biggestVol = vol
					biggestPart = desc
				end
			end
		end
		if biggestPart then
			wrapper.PrimaryPart = biggestPart
		end
	end

	return wrapper
end

local function buildExactHubSpinFrame(slot: any, carFrame: CFrame): CFrame
	-- Lock onto the physics wheel hub's EXACT spin axis and rotational center
	-- so welded wheels never wobble even when steered or on uneven ground.
	local hub: BasePart? = slot.Hub
	if not hub then
		local yawFlip = if slot.Side < 0 then CFrame.Angles(0, math.pi, 0) else CFrame.identity
		return CFrame.new(slot.Center) * (carFrame - carFrame.Position) * yawFlip
	end

	local hubCF = hub.CFrame
	local carRight = carFrame.RightVector
	local candidates = { hubCF.RightVector, hubCF.UpVector, hubCF.LookVector }
	local spinAxis = candidates[1]
	local bestDot = -1
	for _, axis in ipairs(candidates) do
		local d = math.abs(axis:Dot(carRight))
		if d > bestDot then
			bestDot = d
			spinAxis = axis
		end
	end

	-- Ensure +X of the target frame points outward on this side of the car
	local desiredOutward = carRight * slot.Side
	if spinAxis:Dot(desiredOutward) < 0 then
		spinAxis = -spinAxis
	end
	spinAxis = spinAxis.Unit

	-- Build an exact orthonormal frame around spinAxis at hub.Position
	local approxUp = Vector3.yAxis
	if math.abs(spinAxis:Dot(approxUp)) > 0.95 then
		approxUp = carFrame.LookVector
	end
	local zAxis = spinAxis:Cross(approxUp).Unit
	local yAxis = zAxis:Cross(spinAxis).Unit
	return CFrame.fromMatrix(hub.Position, spinAxis, yAxis, zAxis)
end

local function orientAndPlaceCustomWheel(
	clone: Model,
	template: Instance,
	targetCenterCF: CFrame,
	targetDiameter: number,
	slotSide: number?
)
	-- 1. Scale cleanly to match the car's wheel diameter (with optional SizeScale attribute)
	local refPart = clone.PrimaryPart
	local bboxCF, bboxSize = clone:GetBoundingBox()
	local refSize = if refPart then refPart.Size else bboxSize
	local dims = { refSize.X, refSize.Y, refSize.Z }
	table.sort(dims)
	local tplDiameter = math.max(dims[3], 0.1)
	local extraScale = template:GetAttribute("SizeScale")
	local mult = if type(extraScale) == "number" then extraScale else 1
	local scaleFactor = math.clamp((targetDiameter * mult) / tplDiameter, 0.05, 25)
	pcall(function()
		clone:ScaleTo(scaleFactor)
	end)

	-- 2. Recompute exact center & local axes from PrimaryPart (the circular tire/rim)
	-- so off-center details like lug nuts or badges NEVER cause wheel wobble!
	bboxCF, bboxSize = clone:GetBoundingBox()
	local refCF = if refPart then refPart.CFrame else bboxCF
	refSize = if refPart then refPart.Size else bboxSize

	local axisAlign = CFrame.identity
	if refSize.Z < refSize.X and refSize.Z < refSize.Y then
		-- Local +Z (axle) -> +X
		axisAlign = CFrame.Angles(0, math.rad(90), 0)
	elseif refSize.Y < refSize.X and refSize.Y < refSize.Z then
		-- Local +Y (axle) -> +X
		axisAlign = CFrame.Angles(0, 0, math.rad(-90))
	end

	-- Optional per-wheel attributes in Studio (on the model inside ReplicatedStorage > CustomWheels):
	--   FlipFace (Boolean = true)              -> flips ALL 4 wheels 180° inward/outward
	--   FlipLeft (Boolean = true)              -> flips ONLY Left wheels (FL, RL) 180°
	--   FlipRight (Boolean = true)             -> flips ONLY Right wheels (FR, RR) 180°
	--   RotationOffset (Vector3 in degrees)    -> fine-tune all 4 wheels
	--   LeftRotationOffset / RightRotationOffset (Vector3 in degrees) -> fine-tune one side only
	local extraRot = CFrame.identity
	if template:GetAttribute("FlipFace") == true then
		extraRot = extraRot * CFrame.Angles(0, math.pi, 0)
	end
	if slotSide and slotSide < 0 and template:GetAttribute("FlipLeft") == true then
		extraRot = extraRot * CFrame.Angles(0, math.pi, 0)
	elseif slotSide and slotSide > 0 and template:GetAttribute("FlipRight") == true then
		extraRot = extraRot * CFrame.Angles(0, math.pi, 0)
	end
	local rotAttr = template:GetAttribute("RotationOffset")
	if typeof(rotAttr) == "Vector3" then
		extraRot = extraRot * CFrame.Angles(math.rad(rotAttr.X), math.rad(rotAttr.Y), math.rad(rotAttr.Z))
	end
	local sideRotAttr = if slotSide and slotSide < 0
		then template:GetAttribute("LeftRotationOffset")
		elseif slotSide and slotSide > 0 then template:GetAttribute("RightRotationOffset")
		else nil
	if typeof(sideRotAttr) == "Vector3" then
		extraRot = extraRot * CFrame.Angles(math.rad(sideRotAttr.X), math.rad(sideRotAttr.Y), math.rad(sideRotAttr.Z))
	end

	-- 3. Move the tire/rim's exact rotational center & axis dead-on onto targetCenterCF
	local finalCF = targetCenterCF * extraRot * axisAlign
	local pivotOffset = refCF:ToObjectSpace(clone:GetPivot())
	clone:PivotTo(finalCF * pivotOffset)
end

function DealershipConfig.BuildWheelPreviewModel(styleId: string, wheelColor: Color3?): Model
	local style = DealershipConfig.GetWheelStyleById(styleId)
	local userTemplate = if styleId ~= "Stock" then findUserWheelTemplate(style.Id, style.Name) else nil

	if userTemplate then
		local preview = cloneWheelAsModel(userTemplate)
		orientAndPlaceCustomWheel(preview, userTemplate, CFrame.identity, 3.2)

		for _, p in ipairs(preview:GetDescendants()) do
			if p:IsA("BasePart") then
				p.Anchored = true
				p.CanCollide = false
			end
		end
		if wheelColor then
			paintCustomWheelRims(preview, wheelColor)
		end
		return preview
	end

	-- Built-in 3D wheel preview (dark rubber tire + matching 3D rim style)
	local preview = Instance.new("Model")
	preview.Name = "WheelPreview_" .. style.Id

	local tire = Instance.new("Part")
	tire.Name = "PreviewTire"
	tire.Shape = Enum.PartType.Cylinder
	tire.Size = Vector3.new(1.15, 3.2, 3.2)
	tire.Color = Color3.fromRGB(24, 25, 28)
	tire.Material = Enum.Material.Rubber
	tire.Anchored = true
	tire.CanCollide = false
	tire.CFrame = CFrame.identity
	tire.Parent = preview

	local fakeSlot = {
		Hub = nil,
		Center = Vector3.zero,
		Side = 1,
		Radius = 1.6,
		Width = 1.15,
	}
	local rimColor = wheelColor or Color3.fromRGB(205, 210, 218)
	local previewStyle = if style.Id == "Stock"
		then { Id = "Sport5", Material = Enum.Material.Metal, Reflectance = 0.3 }
		else style
	buildProceduralWheelRim(preview, fakeSlot, CFrame.identity, previewStyle, rimColor, true)
	return preview
end

function DealershipConfig.ApplyWheelCustomization(
	model: Model,
	wheelColor: Color3?,
	wheelStyleId: string?,
	isPreview: boolean?
)
	local chosenStyleId = wheelStyleId or "Stock"
	local style = DealershipConfig.GetWheelStyleById(chosenStyleId)
	local previewMode = isPreview == true
	local proceduralColor = wheelColor or DealershipConfig.WheelPalette[1].Color

	-- Remove any previously built custom wheels
	local oldCustom = model:FindFirstChild("AppliedCustomWheels")
	if oldCustom then
		oldCustom:Destroy()
	end

	-- Collect all 4 wheel slots FIRST (before toggling visibility)
	local carFrame = getCarYawFrame(model)
	local slots = collectWheelSlots(model, carFrame)

	-- Check if user supplied a custom 3D wheel asset in ReplicatedStorage > CustomWheels
	local userWheelTemplate = if chosenStyleId ~= "Stock"
		then findUserWheelTemplate(style.Id, style.Name)
		else nil

	-- 1. Restore or hide ONLY actual wheel parts (NEVER touch body/paint parts or rubber tires!)
	local hasWheelsFolder = model:FindFirstChild("Wheels", true) ~= nil or model:FindFirstChild("Rims", true) ~= nil
	local EXPLICIT_TIRE_NAMES = { "tire", "tyre", "tread" }

	-- Pre-analyze each wheel slot (FL, FR, RL, RR) so we NEVER mistakenly paint the outer rubber tire!
	local function getWheelSlotContainer(part: BasePart): Instance
		local curr: Instance? = part.Parent
		while curr and curr ~= model do
			local parent = curr.Parent
			if parent and (string.lower(parent.Name) == "wheels" or string.lower(parent.Name) == "rims") then
				return curr
			end
			curr = parent
		end
		return part.Parent or model
	end

	local slotStats: { [Instance]: { HasExplicitRim: boolean, MaxDiameter: number, LargestPart: BasePart?, PartCount: number } } = {}
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") and desc.Name ~= "CustomWheelPart" then
			local lower = string.lower(desc.Name)
			local inWheelsFolder = isInsideFolderNamed(desc, "wheels") or isInsideFolderNamed(desc, "rims")
			if (hasWheelsFolder and inWheelsFolder) or (not hasWheelsFolder and nameMatchesAny(lower, RIM_KEYWORDS)) then
				local origT = getOriginalWheelTransparency(desc)
				local container = getWheelSlotContainer(desc)
				local isBrake = string.find(lower, "brake", 1, true) ~= nil
					or string.find(lower, "caliper", 1, true) ~= nil
					or string.find(lower, "rotor", 1, true) ~= nil
					or string.find(lower, "disc", 1, true) ~= nil
					or string.find(lower, "disk", 1, true) ~= nil
					or string.find(lower, "brembo", 1, true) ~= nil
					or hasAncestorMatching(desc, { "brake", "caliper", "rotor", "disc", "disk", "brembo" }, container)
				if origT < 0.95 and not isBrake and not string.find(lower, "steering", 1, true) then
					local st = slotStats[container]
					if not st then
						st = { HasExplicitRim = false, MaxDiameter = 0, LargestPart = nil, PartCount = 0 }
						slotStats[container] = st
					end
					st.PartCount += 1
					local diam = math.max(desc.Size.X, desc.Size.Y, desc.Size.Z)
					if diam > st.MaxDiameter then
						st.MaxDiameter = diam
						st.LargestPart = desc
					end
					if isExplicitPrimaryRim(desc, container) and not nameMatchesAny(lower, TIRE_KEYWORDS) and not hasAncestorMatching(desc, TIRE_KEYWORDS, container) then
						st.HasExplicitRim = true
					end
				end
			end
		end
	end

	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") and desc.Name ~= "CustomWheelPart" then
			local lower = string.lower(desc.Name)
			local inWheelsFolder = isInsideFolderNamed(desc, "wheels") or isInsideFolderNamed(desc, "rims")
			local isRimName = nameMatchesAny(lower, RIM_KEYWORDS)
			local isExplicitTire = nameMatchesAny(lower, EXPLICIT_TIRE_NAMES)
			local isSteering = string.find(lower, "steering", 1, true) ~= nil

			-- If the car has a Wheels/Rims folder, ONLY touch parts inside it so body paint is 100% safe!
			local isWheelPart = if hasWheelsFolder
				then inWheelsFolder
				else (isRimName or isExplicitTire)

			if isWheelPart and not isSteering then
				local container = getWheelSlotContainer(desc)
				local isTire = isTireOrBrakePart(desc, container)
				local origTrans = getOriginalWheelTransparency(desc)
				if origTrans < 0.95 then
					pcall(function()
						if chosenStyleId == "Stock" then
							desc.Transparency = origTrans
							local origColor = getOriginalWheelColor(desc)
							local origTex = getOriginalWheelTexture(desc)

							if not wheelColor then
								-- Restore factory OEM color & texture cleanly when player picks ORIGINAL!
								desc.Color = origColor
								if desc:IsA("MeshPart") and type(origTex) == "string" and desc.TextureID ~= origTex then
									desc.TextureID = origTex
								end
							elseif not isTire then
								local st = slotStats[container]
								local isSafeStockRim = false
								if st and st.HasExplicitRim then
									-- Wheel has named rim/spoke/alloy parts: ONLY paint those!
									isSafeStockRim = isExplicitPrimaryRim(desc, container)
								elseif st and st.PartCount >= 2 then
									-- Unnamed MeshParts: protect the single largest outer tire part AND any dark rubber/brake part!
									isSafeStockRim = (desc ~= st.LargestPart)
								else
									isSafeStockRim = true
								end

								if isSafeStockRim then
									if desc:IsA("UnionOperation") then
										desc.UsePartColor = true
									elseif desc:IsA("MeshPart") and desc.TextureID ~= "" then
										desc.TextureID = ""
									end
									for _, child in ipairs(desc:GetChildren()) do
										if child:IsA("SurfaceAppearance") then
											child:Destroy()
										end
									end
									desc.Color = wheelColor
								end
							end
						elseif userWheelTemplate then
							-- User supplied a full custom wheel model: hide stock wheel visual parts (keep brakes/calipers)
							local isBrakeKeep = string.find(lower, "brake", 1, true) ~= nil
								or string.find(lower, "caliper", 1, true) ~= nil
								or string.find(lower, "rotor", 1, true) ~= nil
								or string.find(lower, "disc", 1, true) ~= nil
								or string.find(lower, "disk", 1, true) ~= nil
								or string.find(lower, "brembo", 1, true) ~= nil
								or hasAncestorMatching(desc, { "brake", "caliper", "rotor", "disc", "disk", "brembo" }, container)
							if not isBrakeKeep then
								desc.Transparency = 1
							end
						else
							-- Built-in procedural 3D rim: hide stock rim mesh, keep rubber tire visible
							if not isTire then
								desc.Transparency = 1
							else
								desc.Transparency = origTrans
							end
						end
					end)
				end
			end
		end
	end

	if chosenStyleId == "Stock" or #slots == 0 then
		return
	end

	-- 2. Attach user-supplied wheel from ReplicatedStorage > CustomWheels OR procedural 3D rims
	local customWheelsFolder = Instance.new("Folder")
	customWheelsFolder.Name = "AppliedCustomWheels"
	customWheelsFolder.Parent = model

	local frontOffsetAttr = model:GetAttribute("TargetFrontWheelOffset")
	local rearOffsetAttr = model:GetAttribute("TargetRearWheelOffset")
	local frontWheelOffset = if type(frontOffsetAttr) == "number" then frontOffsetAttr else 0
	local rearWheelOffset = if type(rearOffsetAttr) == "number" then rearOffsetAttr else 0

	local frontCamberAttr = model:GetAttribute("TargetFrontCamber")
	local rearCamberAttr = model:GetAttribute("TargetRearCamber")
	local frontCamberDeg = if type(frontCamberAttr) == "number" then frontCamberAttr else 0
	local rearCamberDeg = if type(rearCamberAttr) == "number" then rearCamberAttr else 0

	for _, slot in ipairs(slots) do
		local slotOffset = if slot.IsFront then frontWheelOffset else rearWheelOffset
		local slotCamber = if slot.IsFront then frontCamberDeg else rearCamberDeg
		local hubSpinCF = buildExactHubSpinFrame(slot, carFrame)
		-- In preview mode, apply camber visually right away; in live mode, A-Chassis axle attachment tilts the whole hub!
		local camberRot = if previewMode then CFrame.Angles(0, 0, -math.rad(slotCamber)) else CFrame.identity

		if userWheelTemplate then
			local clone = cloneWheelAsModel(userWheelTemplate)
			clone:SetAttribute("IsFrontWheel", slot.IsFront)
			clone:SetAttribute("BaseHubCF", hubSpinCF)
			clone.Parent = customWheelsFolder

			-- Place at neutral hubSpinCF first to record exact zero-drift local part offsets for live slider dragging
			orientAndPlaceCustomWheel(clone, userWheelTemplate, hubSpinCF, slot.Radius * 2.0, slot.Side)

			local finalHubCF = hubSpinCF * CFrame.new(slotOffset, 0, 0) * camberRot
			for _, p in ipairs(clone:GetDescendants()) do
				if p:IsA("BasePart") then
					local localCF = hubSpinCF:ToObjectSpace(p.CFrame)
					p:SetAttribute("LocalWheelCF", localCF)
					p.CFrame = finalHubCF * localCF
					p.CanCollide = false
					p.CanTouch = false
					p.CanQuery = false
					p.Massless = true
					p.Anchored = previewMode
					if not previewMode and slot.Hub then
						local weld = Instance.new("WeldConstraint")
						weld.Part0 = slot.Hub
						weld.Part1 = p
						weld.Parent = p
					end
				end
			end
			-- Preserve custom wheel's original color unless player picked a rim color (never paints tires or brake calipers!)
			if wheelColor then
				paintCustomWheelRims(clone, wheelColor)
			end
		else
			local slotFolder = Instance.new("Folder")
			slotFolder.Name = if slot.IsFront then "FrontRim" else "RearRim"
			slotFolder:SetAttribute("IsFrontWheel", slot.IsFront)
			slotFolder:SetAttribute("BaseHubCF", hubSpinCF)
			slotFolder.Parent = customWheelsFolder

			buildProceduralWheelRim(slotFolder, slot, carFrame, style, proceduralColor, previewMode)

			local finalHubCF = hubSpinCF * CFrame.new(slotOffset, 0, 0) * camberRot
			for _, p in ipairs(slotFolder:GetDescendants()) do
				if p:IsA("BasePart") then
					local localCF = hubSpinCF:ToObjectSpace(p.CFrame)
					p:SetAttribute("LocalWheelCF", localCF)
					p.CFrame = finalHubCF * localCF
				end
			end
		end
	end
end

local function isConstraintFront(constraint: Constraint, carFrame: CFrame): boolean
	-- Check constraint name & ancestor names first (A-Chassis standard: FL / FR vs RL / RR)
	local cur: Instance? = constraint
	while cur do
		local upper = string.upper(cur.Name)
		if upper == "FL" or upper == "FR" or string.find(upper, "FRONT", 1, true) then
			return true
		elseif upper == "RL" or upper == "RR" or string.find(upper, "REAR", 1, true) then
			return false
		end
		cur = cur.Parent
	end
	-- Fallback: check world position of Attachment1 (wheel side) or Attachment0 relative to car center (-Z is forward)
	local att = constraint.Attachment1 or constraint.Attachment0
	if att then
		local lp = carFrame:PointToObjectSpace(att.WorldPosition)
		return lp.Z <= 0
	end
	return true
end

function DealershipConfig.ApplyStanceCustomization(
	model: Model,
	frontSusp: number?,
	rearSusp: number?,
	frontOffset: number?,
	rearOffset: number?,
	frontCamber: number?,
	rearCamber: number?,
	isPreview: boolean?
)
	local previewMode = isPreview == true
	local limits = DealershipConfig.StanceLimits
	local targetFrontSusp = math.clamp(if type(frontSusp) == "number" then frontSusp else 0, limits.SuspensionMin, limits.SuspensionMax)
	local targetRearSusp = math.clamp(if type(rearSusp) == "number" then rearSusp else 0, limits.SuspensionMin, limits.SuspensionMax)
	local targetFrontOffset = math.clamp(if type(frontOffset) == "number" then frontOffset else 0, limits.OffsetMin, limits.OffsetMax)
	local targetRearOffset = math.clamp(if type(rearOffset) == "number" then rearOffset else 0, limits.OffsetMin, limits.OffsetMax)
	local targetFrontCamber = math.clamp(if type(frontCamber) == "number" then frontCamber else 0, limits.CamberMin, limits.CamberMax)
	local targetRearCamber = math.clamp(if type(rearCamber) == "number" then rearCamber else 0, limits.CamberMin, limits.CamberMax)

	model:SetAttribute("TargetFrontWheelOffset", targetFrontOffset)
	model:SetAttribute("TargetRearWheelOffset", targetRearOffset)
	model:SetAttribute("TargetFrontCamber", targetFrontCamber)
	model:SetAttribute("TargetRearCamber", targetRearCamber)

	local carFrame = getCarYawFrame(model)
	local slots = collectWheelSlots(model, carFrame)

	-- 1. FRONT & REAR SUSPENSION HEIGHT
	if previewMode then
		-- Measure wheelbase from front & rear wheel slots so front & rear pitch/height are 100% accurate
		local frontZSum, frontCount = 0, 0
		local rearZSum, rearCount = 0, 0
		for _, slot in ipairs(slots) do
			local lp = carFrame:PointToObjectSpace(slot.Center)
			if slot.IsFront then
				frontZSum += lp.Z
				frontCount += 1
			else
				rearZSum += lp.Z
				rearCount += 1
			end
		end
		local wheelbase = if frontCount > 0 and rearCount > 0
			then math.max(math.abs((rearZSum / rearCount) - (frontZSum / frontCount)), 4)
			else 9

		-- Compute exact body lift + pitch transform relative to car center (zero drift when dragging!)
		-- Subtract live gravity sag measured from the player's car so Workshop height matches the road 1:1
		local frontSagAttr = model:GetAttribute("PreviewFrontSag")
		local rearSagAttr = model:GetAttribute("PreviewRearSag")
		local frontSag = if type(frontSagAttr) == "number" then frontSagAttr else 0
		local rearSag = if type(rearSagAttr) == "number" then rearSagAttr else 0

		local effectiveFront = targetFrontSusp - frontSag
		local effectiveRear = targetRearSusp - rearSag
		local avgSusp = (effectiveFront + effectiveRear) * 0.5
		local pitchAngle = math.atan2(effectiveFront - effectiveRear, wheelbase)

		local baseCarFrame = model:GetAttribute("PreviewBaseCarFrame")
		if typeof(baseCarFrame) ~= "CFrame" then
			baseCarFrame = carFrame
			model:SetAttribute("PreviewBaseCarFrame", carFrame)
		end

		local bodyTransform = (baseCarFrame :: CFrame)
			* CFrame.new(0, avgSusp, 0)
			* CFrame.Angles(pitchAngle, 0, 0)
			* (baseCarFrame :: CFrame):Inverse()

		local customWheels = model:FindFirstChild("AppliedCustomWheels")
		for _, desc in ipairs(model:GetDescendants()) do
			if desc:IsA("BasePart") then
				local isWheel = isInsideFolderNamed(desc, "wheels")
					or isInsideFolderNamed(desc, "rims")
					or (customWheels ~= nil and desc:IsDescendantOf(customWheels))
				if not isWheel then
					local origCF = desc:GetAttribute("PreviewOrigCF")
					if typeof(origCF) ~= "CFrame" then
						origCF = desc.CFrame
						desc:SetAttribute("PreviewOrigCF", origCF)
					end
					desc.CFrame = bodyTransform * (origCF :: CFrame)
				end
			end
		end
	else
		-- Live A-Chassis car: shift the chassis-side Attachment of every SpringConstraint and paired
		-- vertical Prismatic/Cylindrical guide by the exact same vertical offset while keeping all
		-- spring lengths, stiffness, damping, and travel limits 100% STOCK (zero stiffness, zero glitching!).
		local shiftedAttachments: { [Attachment]: boolean } = {}
		local driveSeat = model:FindFirstChild("DriveSeat", true)
		local chassisRoot: BasePart? = if driveSeat and driveSeat:IsA("BasePart")
			then driveSeat.AssemblyRootPart
			else nil

		local function getChassisAttachment(constraint: Constraint): Attachment?
			local a0 = constraint.Attachment0
			local a1 = constraint.Attachment1
			if not a0 or not a1 then
				return nil
			end
			local p0 = a0.Parent
			local p1 = a1.Parent
			-- 1. Most reliable: compare physics AssemblyRootPart against DriveSeat's chassis assembly!
			if chassisRoot and p0 and p0:IsA("BasePart") and p1 and p1:IsA("BasePart") then
				local p0IsChassis = p0.AssemblyRootPart == chassisRoot
				local p1IsChassis = p1.AssemblyRootPart == chassisRoot
				if p0IsChassis and not p1IsChassis then
					return a0
				elseif p1IsChassis and not p0IsChassis then
					return a1
				end
			end
			-- 2. Fallback: check whether one attachment is outside the Wheels folder
			local a0InWheels = isInsideFolderNamed(a0, "wheels")
			local a1InWheels = isInsideFolderNamed(a1, "wheels")
			if not a0InWheels and a1InWheels then
				return a0
			elseif not a1InWheels and a0InWheels then
				return a1
			end
			-- 3. Fallback: upper attachment is the top strut mount on the chassis
			if a0.WorldPosition.Y >= a1.WorldPosition.Y then
				return a0
			end
			return a1
		end

		for _, desc in ipairs(model:GetDescendants()) do
			local isSuspConstraint = false
			if desc:IsA("SpringConstraint") then
				isSuspConstraint = true
			elseif desc:IsA("PrismaticConstraint") or desc:IsA("CylindricalConstraint") then
				local a0 = desc.Attachment0
				if a0 and math.abs(a0.WorldAxis.Y) > 0.7 then
					isSuspConstraint = true
				end
			end

			if isSuspConstraint then
				local chassisAtt = getChassisAttachment(desc :: Constraint)
				if chassisAtt and not shiftedAttachments[chassisAtt] and chassisAtt.Parent and chassisAtt.Parent:IsA("BasePart") then
					shiftedAttachments[chassisAtt] = true

					local origCF = chassisAtt:GetAttribute("OriginalSuspAttCF")
					if typeof(origCF) ~= "CFrame" then
						origCF = chassisAtt.CFrame
						chassisAtt:SetAttribute("OriginalSuspAttCF", origCF)
					end

					local isFront = isConstraintFront(desc :: Constraint, carFrame)
					local suspVal = if isFront then targetFrontSusp else targetRearSusp
					-- Move chassis mount UP (-suspVal) to lower the body, or DOWN (-suspVal) to lift the body
					local parentPart = chassisAtt.Parent :: BasePart
					local localShift = parentPart.CFrame:VectorToObjectSpace(carFrame.UpVector * (-suspVal))
					local baseCF = origCF :: CFrame
					chassisAtt.CFrame = CFrame.new(baseCF.Position + localShift) * (baseCF - baseCF.Position)
				end
			end
		end
	end

	-- 2. FRONT & REAR WHEEL OFFSET + CAMBER
	if previewMode then
		-- 2a. Zero-drift live update for AppliedCustomWheels (offset + camber)
		local customWheels = model:FindFirstChild("AppliedCustomWheels")
		if customWheels then
			for _, child in ipairs(customWheels:GetChildren()) do
				local isFront = child:GetAttribute("IsFrontWheel") == true
				local baseHubCF = child:GetAttribute("BaseHubCF")
				if typeof(baseHubCF) == "CFrame" then
					local desiredOff = if isFront then targetFrontOffset else targetRearOffset
					local desiredCam = if isFront then targetFrontCamber else targetRearCamber
					local targetHubCF = (baseHubCF :: CFrame)
						* CFrame.new(desiredOff, 0, 0)
						* CFrame.Angles(0, 0, -math.rad(desiredCam))
					for _, p in ipairs(child:GetDescendants()) do
						if p:IsA("BasePart") then
							local localCF = p:GetAttribute("LocalWheelCF")
							if typeof(localCF) == "CFrame" then
								p.CFrame = targetHubCF * (localCF :: CFrame)
							end
						end
					end
				end
			end
		end

		-- 2b. Zero-drift live update for Stock wheel visual parts (offset + camber)
		for _, slot in ipairs(slots) do
			local baseHubCF = slot.Hub:GetAttribute("StockBaseHubCF")
			if typeof(baseHubCF) ~= "CFrame" then
				baseHubCF = buildExactHubSpinFrame(slot, carFrame)
				slot.Hub:SetAttribute("StockBaseHubCF", baseHubCF)
			end
			local desiredOff = if slot.IsFront then targetFrontOffset else targetRearOffset
			local desiredCam = if slot.IsFront then targetFrontCamber else targetRearCamber
			local targetHubCF = (baseHubCF :: CFrame)
				* CFrame.new(desiredOff, 0, 0)
				* CFrame.Angles(0, 0, -math.rad(desiredCam))

			for _, p in ipairs(slot.VisualParts) do
				if p ~= slot.Hub and p.Parent then
					local localCF = p:GetAttribute("StockLocalWheelCF")
					if typeof(localCF) ~= "CFrame" then
						localCF = (baseHubCF :: CFrame):ToObjectSpace(p.CFrame)
						p:SetAttribute("StockLocalWheelCF", localCF)
					end
					p.CFrame = targetHubCF * (localCF :: CFrame)
				end
			end
		end
	else
		-- Live A-Chassis car:
		-- 2a. Wobble-free real Camber by tilting the wheel axle HingeConstraint / CylindricalConstraint Attachment0!
		for _, slot in ipairs(slots) do
			local desiredCam = if slot.IsFront then targetFrontCamber else targetRearCamber
			for _, desc in ipairs(model:GetDescendants()) do
				if desc:IsA("HingeConstraint") or desc:IsA("CylindricalConstraint") then
					local a0 = desc.Attachment0
					local a1 = desc.Attachment1
					if a0 and a1 and a0.Parent and a1.Parent then
						-- Match the wheel spin joint connected to this wheel hub (FL/FR/RL/RR)
						local knuckleAtt: Attachment? = nil
						if a1.Parent == slot.Hub and a0.Parent ~= slot.Hub then
							knuckleAtt = a0
						elseif a0.Parent == slot.Hub and a1.Parent ~= slot.Hub then
							knuckleAtt = a1
						end
						if knuckleAtt and knuckleAtt.Parent and knuckleAtt.Parent:IsA("BasePart") then
							local origAttCF = knuckleAtt:GetAttribute("OriginalCamberAttCF")
							if typeof(origAttCF) ~= "CFrame" then
								origAttCF = knuckleAtt.CFrame
								knuckleAtt:SetAttribute("OriginalCamberAttCF", origAttCF)
							end
							-- Rotate the axle attachment around the car's local forward/backward axis
							-- matching preview mode: negative camber tilts the top of the wheel INWARD on both left & right sides!
							local parentPart = knuckleAtt.Parent :: BasePart
							local tiltDir = if slot.Side >= 0 then -1 else 1
							local worldTiltAxis = carFrame.LookVector * tiltDir
							local localTiltAxis = parentPart.CFrame:VectorToObjectSpace(worldTiltAxis).Unit
							local tiltRot = CFrame.fromAxisAngle(localTiltAxis, -math.rad(desiredCam))
							local baseAtt = origAttCF :: CFrame
							knuckleAtt.CFrame = CFrame.new(baseAtt.Position) * tiltRot * (baseAtt - baseAtt.Position)
						end
					end
				end
			end
		end

		-- 2b. Shift stock wheel visual parts independently for Front & Rear offset
		local prevFrontStock = model:GetAttribute("AppliedFrontStockOffset")
		local prevRearStock = model:GetAttribute("AppliedRearStockOffset")
		if type(prevFrontStock) ~= "number" then
			prevFrontStock = 0
		end
		if type(prevRearStock) ~= "number" then
			prevRearStock = 0
		end

		local frontDelta = targetFrontOffset - prevFrontStock
		local rearDelta = targetRearOffset - prevRearStock

		if math.abs(frontDelta) > 0.0005 or math.abs(rearDelta) > 0.0005 then
			for _, slot in ipairs(slots) do
				local delta = if slot.IsFront then frontDelta else rearDelta
				if math.abs(delta) <= 0.0005 then
					continue
				end
				local spinCF = buildExactHubSpinFrame(slot, carFrame)
				local shiftWorld = spinCF.RightVector * delta
				for _, p in ipairs(slot.VisualParts) do
					if p ~= slot.Hub and p.Parent then
						pcall(function()
							local disabled = {}
							for _, w in ipairs(slot.Hub:GetDescendants()) do
								if w:IsA("WeldConstraint") and (w.Part0 == p or w.Part1 == p) and w.Enabled then
									w.Enabled = false
									table.insert(disabled, w)
								end
							end
							for _, w in ipairs(p:GetChildren()) do
								if w:IsA("WeldConstraint") and w.Enabled then
									w.Enabled = false
									table.insert(disabled, w)
								end
							end
							local shiftedWeld = false
							if slot.Container then
								for _, w in ipairs(slot.Container:GetDescendants()) do
									if (w:IsA("Weld") or w:IsA("Motor6D")) and (w.Part0 == p or w.Part1 == p) then
										local localShift = if w.Part0
											then w.Part0.CFrame:VectorToObjectSpace(shiftWorld)
											else Vector3.zero
										if w.Part1 == p then
											w.C0 = w.C0 + localShift
										else
											w.C0 = w.C0 - localShift
										end
										shiftedWeld = true
									end
								end
							end
							if not shiftedWeld then
								p.CFrame = p.CFrame + shiftWorld
							end
							for _, w in ipairs(disabled) do
								w.Enabled = true
							end
						end)
					end
				end
			end
			model:SetAttribute("AppliedFrontStockOffset", targetFrontOffset)
			model:SetAttribute("AppliedRearStockOffset", targetRearOffset)
		end
	end
end

local function createAeroPart(
	parent: Instance,
	anchorPart: BasePart?,
	carFrame: CFrame,
	localOffset: Vector3,
	size: Vector3,
	color: Color3,
	material: Enum.Material,
	isPreview: boolean,
	localAngles: Vector3?
)
	local part = Instance.new("Part")
	part.Name = "BodykitAeroPart"
	part.Size = size
	part.Color = color
	part.Material = material
	part.Reflectance = 0.12
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
	part.Anchored = isPreview

	local rot = if localAngles
		then CFrame.Angles(math.rad(localAngles.X), math.rad(localAngles.Y), math.rad(localAngles.Z))
		else CFrame.identity
	part.CFrame = carFrame * CFrame.new(localOffset) * rot
	part.Parent = parent

	if not isPreview and anchorPart then
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = anchorPart
		weld.Part1 = part
		weld.Parent = part
	end

	return part
end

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

function DealershipConfig.ApplyBodykit(model: Model, bodykitId: string?, isPreview: boolean?)
	local chosenId = bodykitId or "Stock"
	local previewMode = isPreview == true

	-- Remove any previously generated procedural aero folder
	local oldFolder = model:FindFirstChild("AppliedBodykitAero")
	if oldFolder then
		oldFolder:Destroy()
	end

	-- Put back anything a previously equipped kit hid, so every path is clean
	restoreHiddenStockParts(model)

	local customKitsFolder = model:FindFirstChild("Bodykits", true)
	local replacementFolders = findReplacementFolders(model, customKitsFolder)
	-- Duplicated stock parts in Replace Stock Parts are references, never geometry
	hideReplacementScaffolding(replacementFolders)

	-- 1. If the car model has its own custom "Bodykits" folder (anywhere inside the car),
	-- toggle visibility of the matching kit (matches either Id like "WidebodyPro" or Name like "Widebody Pro").
	if customKitsFolder then
		local kitData = DealershipConfig.GetBodykitById(chosenId)
		local driveSeat = model:FindFirstChildWhichIsA("VehicleSeat", true)
		local bodyAnchor: BasePart? = driveSeat or model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)

		for _, kitChild in ipairs(customKitsFolder:GetChildren()) do
			local lowerChild = string.lower(kitChild.Name)
			local show = lowerChild == string.lower(chosenId)
				or (kitData and lowerChild == string.lower(kitData.Name))

			local partsToToggle = {}
			local configParts = {}
			if kitChild:IsA("BasePart") then
				table.insert(partsToToggle, kitChild)
			end
			for _, desc in ipairs(kitChild:GetDescendants()) do
				if desc:IsA("BasePart") then
					-- Duplicates parked in a replacement list are name references, not panels
					if isScaffoldingPart(kitChild, desc, {}) then
						table.insert(configParts, desc)
					else
						table.insert(partsToToggle, desc)
					end
				end
			end

			for _, part in ipairs(configParts) do
				pcall(function()
					part.Transparency = 1
					part.CanCollide = false
					part.Anchored = true
				end)
			end

			for _, part in ipairs(partsToToggle) do
				if part:GetAttribute("OriginalBodykitTransparency") == nil then
					part:SetAttribute("OriginalBodykitTransparency", part.Transparency)
				end
				local origTrans = part:GetAttribute("OriginalBodykitTransparency") :: number
				pcall(function()
					part.Transparency = if show then origTrans else 1
					part.CanCollide = false
					part.Massless = true
					if not previewMode and bodyAnchor and part ~= bodyAnchor and not part:FindFirstChild("BodykitAutoWeld") then
						part.Anchored = false
						local weld = Instance.new("WeldConstraint")
						weld.Name = "BodykitAutoWeld"
						weld.Part0 = bodyAnchor
						weld.Part1 = part
						weld.Parent = part
					end
				end)
			end
		end

		-- Hide the factory parts the equipped kit replaces (Stock hides nothing)
		if chosenId ~= "Stock" then
			local chosenKit: Instance? = nil
			for _, kitChild in ipairs(customKitsFolder:GetChildren()) do
				local lowerChild = string.lower(kitChild.Name)
				if
					lowerChild == string.lower(chosenId)
					or (kitData and lowerChild == string.lower(kitData.Name))
				then
					chosenKit = kitChild
					break
				end
			end
			applyStockReplacements(
				model,
				chosenId,
				kitData,
				chosenKit,
				replacementFolders,
				chosenKit and chosenKit.Name or chosenId,
				true
			)

			-- Helpful once-per-kit diagnostic: a kit folder that is named differently
			-- from the workshop catalog will simply never show up.
			if not chosenKit and customKitsFolder:GetAttribute("LastMissingKitWarn") ~= chosenId then
				customKitsFolder:SetAttribute("LastMissingKitWarn", chosenId)
				local available = {}
				for _, child in ipairs(customKitsFolder:GetChildren()) do
					table.insert(available, string.format("'%s'", child.Name))
				end
				warn(string.format(
					"[Bodykit] This car has a 'Bodykits' folder, but no kit named '%s' inside it. "
						.. "Found: %s. Kit folder names must match the workshop: Stock, StreetAero, TrackGT, WidebodyPro.",
					chosenId,
					if #available > 0 then table.concat(available, ", ") else "<empty>"
				))
			end
		end
		return
	end

	if chosenId ~= "Stock" then
		local kitData = DealershipConfig.GetBodykitById(chosenId)
		applyStockReplacements(model, chosenId, kitData, nil, replacementFolders, kitData.Name)
	end

	if chosenId == "Stock" then
		return
	end

	-- 2. Otherwise attach cleanly proportioned, forward-aligned carbon-fiber aero parts
	local bboxCF, bboxSize = model:GetBoundingBox()
	local driveSeat = model:FindFirstChildWhichIsA("VehicleSeat", true)
	local anchorPart: BasePart? = driveSeat or model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)

	local forward = Vector3.new(0, 0, -1)
	if driveSeat then
		local seatLook = Vector3.new(driveSeat.CFrame.LookVector.X, 0, driveSeat.CFrame.LookVector.Z)
		if seatLook.Magnitude > 0.001 then
			forward = seatLook.Unit
		end
	end
	local carYaw = math.atan2(-forward.X, -forward.Z)
	local carFrame = CFrame.new(bboxCF.Position) * CFrame.Angles(0, carYaw, 0)

	-- Measure car width (X), height (Y), length (Z) in carFrame local space
	local half = bboxSize * 0.5
	local minX, maxX = math.huge, -math.huge
	local minY, maxY = math.huge, -math.huge
	local minZ, maxZ = math.huge, -math.huge
	for _, sx in ipairs({ -1, 1 }) do
		for _, sy in ipairs({ -1, 1 }) do
			for _, sz in ipairs({ -1, 1 }) do
				local worldCorner = bboxCF:PointToWorldSpace(Vector3.new(sx * half.X, sy * half.Y, sz * half.Z))
				local localCorner = carFrame:PointToObjectSpace(worldCorner)
				minX = math.min(minX, localCorner.X)
				maxX = math.max(maxX, localCorner.X)
				minY = math.min(minY, localCorner.Y)
				maxY = math.max(maxY, localCorner.Y)
				minZ = math.min(minZ, localCorner.Z)
				maxZ = math.max(maxZ, localCorner.Z)
			end
		end
	end

	local width = math.clamp(maxX - minX, 5, 12)
	local height = math.clamp(maxY - minY, 3, 8)
	local length = math.clamp(maxZ - minZ, 10, 22)
	local frontZ = minZ -- -Z is forward
	local rearZ = maxZ  -- +Z is rear
	local bottomY = minY + 0.55
	local trunkY = minY + height * 0.64

	local carbonColor = Color3.fromRGB(22, 24, 28)
	local accentColor = Color3.fromRGB(36, 38, 44)
	local aeroFolder = Instance.new("Folder")
	aeroFolder.Name = "AppliedBodykitAero"
	aeroFolder.Parent = model

	-- Front Carbon Splitter (all kits)
	local splitterDepth = if chosenId == "WidebodyPro" then 1.55 elseif chosenId == "TrackGT" then 1.25 else 0.9
	local splitterWidth = width * (if chosenId == "WidebodyPro" then 1.04 else 0.96)
	createAeroPart(
		aeroFolder,
		anchorPart,
		carFrame,
		Vector3.new(0, bottomY, frontZ - splitterDepth * 0.3),
		Vector3.new(splitterWidth, 0.16, splitterDepth),
		carbonColor,
		Enum.Material.SmoothPlastic,
		previewMode
	)

	-- StreetAero: sleek rear ducktail lip spoiler
	if chosenId == "StreetAero" then
		createAeroPart(
			aeroFolder,
			anchorPart,
			carFrame,
			Vector3.new(0, trunkY + 0.15, rearZ - 0.35),
			Vector3.new(width * 0.84, 0.22, 0.65),
			carbonColor,
			Enum.Material.SmoothPlastic,
			previewMode,
			Vector3.new(12, 0, 0)
		)
	end

	-- TrackGT & WidebodyPro: side skirts + GT rear wing
	if chosenId == "TrackGT" or chosenId == "WidebodyPro" then
		local skirtWidth = if chosenId == "WidebodyPro" then 0.52 else 0.34
		for _, side in ipairs({ -1, 1 }) do
			createAeroPart(
				aeroFolder,
				anchorPart,
				carFrame,
				Vector3.new(side * (width * 0.49), bottomY + 0.05, 0),
				Vector3.new(skirtWidth, 0.2, length * 0.56),
				carbonColor,
				Enum.Material.SmoothPlastic,
				previewMode
			)
		end

		local wingHeight = if chosenId == "WidebodyPro" then 1.35 else 0.95
		local wingWidth = width * (if chosenId == "WidebodyPro" then 1.04 else 0.94)
		local wingZ = rearZ - 0.55

		-- Wing uprights
		for _, side in ipairs({ -1, 1 }) do
			createAeroPart(
				aeroFolder,
				anchorPart,
				carFrame,
				Vector3.new(side * (width * 0.26), trunkY + wingHeight * 0.45, wingZ),
				Vector3.new(0.14, wingHeight, 0.65),
				accentColor,
				Enum.Material.Metal,
				previewMode
			)
		end

		-- Wing main blade
		createAeroPart(
			aeroFolder,
			anchorPart,
			carFrame,
			Vector3.new(0, trunkY + wingHeight, wingZ + 0.1),
			Vector3.new(wingWidth, 0.14, 1.05),
			carbonColor,
			Enum.Material.SmoothPlastic,
			previewMode,
			Vector3.new(6, 0, 0)
		)

		-- Wing endplates
		for _, side in ipairs({ -1, 1 }) do
			createAeroPart(
				aeroFolder,
				anchorPart,
				carFrame,
				Vector3.new(side * (wingWidth * 0.5), trunkY + wingHeight, wingZ + 0.12),
				Vector3.new(0.1, 0.62, 1.25),
				carbonColor,
				Enum.Material.SmoothPlastic,
				previewMode
			)
		end
	end

	-- WidebodyPro extra: aggressive rear diffuser fins + front canards
	if chosenId == "WidebodyPro" then
		createAeroPart(
			aeroFolder,
			anchorPart,
			carFrame,
			Vector3.new(0, bottomY + 0.1, rearZ + 0.15),
			Vector3.new(width * 0.86, 0.32, 0.75),
			carbonColor,
			Enum.Material.SmoothPlastic,
			previewMode
		)
		for _, finX in ipairs({ -0.3, -0.1, 0.1, 0.3 }) do
			createAeroPart(
				aeroFolder,
				anchorPart,
				carFrame,
				Vector3.new(finX * width, bottomY + 0.08, rearZ + 0.38),
				Vector3.new(0.1, 0.36, 0.55),
				accentColor,
				Enum.Material.Metal,
				previewMode
			)
		end
	end
end

-- ============================================================================
-- LICENSE PLATE CUSTOMIZATION (EXISTING PLATES + AUTO REAR-BUMPER MOUNT)
-- ============================================================================

local function isLicensePlatePart(part: BasePart): boolean
	if isInsideFolderNamed(part, "wheels") or isInsideFolderNamed(part, "rims") then
		return false
	end
	local lower = string.lower(part.Name)
	if string.find(lower, "brake", 1, true) or string.find(lower, "caliper", 1, true) or string.find(lower, "rotor", 1, true) then
		return false
	end
	if
		lower == "plate"
		or lower == "licenseplate"
		or lower == "license_plate"
		or lower == "numberplate"
		or lower == "rearplate"
		or lower == "frontplate"
		or string.find(lower, "license", 1, true)
		or string.find(lower, "numplate", 1, true)
		or string.find(lower, "numberplate", 1, true)
		or string.find(lower, "regplate", 1, true)
		or (string.find(lower, "plate", 1, true) and math.max(part.Size.X, part.Size.Y, part.Size.Z) <= 3.2)
	then
		return true
	end
	return false
end

local function pickOutwardPlateFace(part: BasePart, carFrame: CFrame): Enum.NormalId
	local localPos = carFrame:PointToObjectSpace(part.Position)
	-- Rear plates face backward (+Z in carFrame), front plates face forward (-Z in carFrame)
	local desiredWorldDir = if localPos.Z >= 0 then -carFrame.LookVector else carFrame.LookVector
	local candidates = {
		{ Face = Enum.NormalId.Front, Dir = part.CFrame.LookVector },
		{ Face = Enum.NormalId.Back, Dir = -part.CFrame.LookVector },
		{ Face = Enum.NormalId.Right, Dir = part.CFrame.RightVector },
		{ Face = Enum.NormalId.Left, Dir = -part.CFrame.RightVector },
		{ Face = Enum.NormalId.Top, Dir = part.CFrame.UpVector },
		{ Face = Enum.NormalId.Bottom, Dir = -part.CFrame.UpVector },
	}
	local bestFace = Enum.NormalId.Back
	local bestDot = -2
	for _, c in ipairs(candidates) do
		local d = c.Dir:Dot(desiredWorldDir)
		if d > bestDot then
			bestDot = d
			bestFace = c.Face
		end
	end
	return bestFace
end

local function renderPlateGui(platePart: BasePart, face: Enum.NormalId, displayText: string, style: any)
	-- Hide any old stock plate decals/textures/SurfaceGuis so our crisp custom plate shows cleanly
	for _, child in ipairs(platePart:GetChildren()) do
		if child:IsA("SurfaceGui") and child.Name ~= "CustomLicensePlateGui" then
			child.Enabled = false
		elseif child:IsA("Decal") or child:IsA("Texture") then
			if child:GetAttribute("OrigPlateTrans") == nil then
				child:SetAttribute("OrigPlateTrans", child.Transparency)
			end
			child.Transparency = 1
		end
	end

	pcall(function()
		if platePart:IsA("UnionOperation") then
			platePart.UsePartColor = true
		end
		platePart.Color = style.BgColor
		platePart.Material = Enum.Material.SmoothPlastic
	end)

	local gui = platePart:FindFirstChild("CustomLicensePlateGui") :: SurfaceGui?
	if not gui then
		gui = Instance.new("SurfaceGui")
		gui.Name = "CustomLicensePlateGui"
		gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		gui.CanvasSize = Vector2.new(400, 180)
		gui.LightInfluence = 0.25
		gui.AlwaysOnTop = false
		gui.Parent = platePart
	end
	gui.Face = face
	gui.Enabled = true
	gui:ClearAllChildren()

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = style.BgColor
	bg.BorderSizePixel = 0
	bg.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 14)
	corner.Parent = bg

	local border = Instance.new("UIStroke")
	border.Color = style.BorderColor
	border.Thickness = 6
	border.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	border.Parent = bg

	local headerBar = Instance.new("Frame")
	headerBar.Size = UDim2.new(1, -24, 0, 32)
	headerBar.Position = UDim2.fromOffset(12, 10)
	headerBar.BackgroundTransparency = 1
	headerBar.Parent = bg

	local headerLbl = Instance.new("TextLabel")
	headerLbl.Size = UDim2.fromScale(1, 1)
	headerLbl.BackgroundTransparency = 1
	headerLbl.Text = style.HeaderText or "MOTORSPORT"
	headerLbl.TextColor3 = style.AccentColor
	headerLbl.Font = Enum.Font.GothamBold
	headerLbl.TextSize = 20
	headerLbl.Parent = headerBar

	local accentLine = Instance.new("Frame")
	accentLine.Size = UDim2.new(0.86, 0, 0, 3)
	accentLine.Position = UDim2.new(0.07, 0, 0, 44)
	accentLine.BackgroundColor3 = style.AccentColor
	accentLine.BackgroundTransparency = 0.35
	accentLine.BorderSizePixel = 0
	accentLine.Parent = bg

	local textLbl = Instance.new("TextLabel")
	textLbl.Size = UDim2.new(1, -24, 1, -54)
	textLbl.Position = UDim2.fromOffset(12, 48)
	textLbl.BackgroundTransparency = 1
	textLbl.Text = displayText
	textLbl.TextColor3 = style.TextColor
	textLbl.Font = Enum.Font.GothamBlack
	textLbl.TextScaled = true
	textLbl.Parent = bg

	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 8)
	pad.PaddingTop = UDim.new(0, 4)
	pad.PaddingBottom = UDim.new(0, 6)
	pad.Parent = textLbl
end

function DealershipConfig.ApplyLicensePlate(
	model: Model,
	plateText: string?,
	plateStyleId: string?,
	isPreview: boolean?,
	posX: number?,
	posY: number?,
	posZ: number?,
	tiltDeg: number?
)
	local previewMode = isPreview == true
	local cleanText = DealershipConfig.SanitizePlateText(plateText)
	if cleanText == "" then
		cleanText = "DEALER"
	end
	local style = DealershipConfig.GetLicensePlateStyleById(plateStyleId or "ClassicWhite")
	local px = math.clamp(if type(posX) == "number" then posX else 0, -2.5, 2.5)
	local py = math.clamp(if type(posY) == "number" then posY else 0, -1.5, 1.5)
	local pz = math.clamp(if type(posZ) == "number" then posZ else 0, -1.2, 1.2)
	local tilt = math.clamp(if type(tiltDeg) == "number" then tiltDeg else 0, -35, 35)
	local carFrame = getCarYawFrame(model)
	local driveSeat = model:FindFirstChild("DriveSeat", true)
	local refPart: BasePart? = if driveSeat and driveSeat:IsA("BasePart")
		then driveSeat
		elseif model.PrimaryPart then model.PrimaryPart
		else nil
	local refCF = if refPart then refPart.CFrame else carFrame

	local function applyPlateTransform(platePart: BasePart)
		local baseLocalCF = platePart:GetAttribute("PlateBaseLocalCF")
		if typeof(baseLocalCF) ~= "CFrame" then
			baseLocalCF = refCF:ToObjectSpace(platePart.CFrame)
			platePart:SetAttribute("PlateBaseLocalCF", baseLocalCF)
		end

		-- Offset in plate's own local frame: +X right, +Y up, +Z outward behind bumper, Pitch around X
		local targetCF = refCF
			* (baseLocalCF :: CFrame)
			* CFrame.new(px, py, pz)
			* CFrame.Angles(math.rad(tilt), 0, 0)

		if previewMode then
			platePart.CFrame = targetCF
			platePart:SetAttribute("PreviewOrigCF", targetCF)
		else
			-- Temporarily disable ALL WeldConstraints touching this plate anywhere in the car model
			local disabled: { WeldConstraint } = {}
			local shiftedWeld = false
			for _, w in ipairs(model:GetDescendants()) do
				if w:IsA("WeldConstraint") and (w.Part0 == platePart or w.Part1 == platePart) and w.Enabled then
					w.Enabled = false
					table.insert(disabled, w)
				elseif (w:IsA("Weld") or w:IsA("Motor6D")) and (w.Part0 == platePart or w.Part1 == platePart) and w.Part0 and w.Part1 then
					if w.Part1 == platePart then
						w.C0 = w.Part0.CFrame:ToObjectSpace(targetCF) * w.C1
						shiftedWeld = true
					elseif w.Part0 == platePart then
						w.C1 = w.Part1.CFrame:ToObjectSpace(targetCF) * w.C0
						shiftedWeld = true
					end
				end
			end
			if not shiftedWeld then
				platePart.CFrame = targetCF
			end
			for _, w in ipairs(disabled) do
				w.Enabled = true
			end
		end
	end

	-- 1. Find any existing license plate parts on the car model
	local foundPlates: { BasePart } = {}
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") and desc.Name ~= "AutoCustomLicensePlate" and isLicensePlatePart(desc) then
			table.insert(foundPlates, desc)
		end
	end

	-- Remove any previous auto-mounted rear plate if the car already has real plate parts
	local existingAuto = model:FindFirstChild("AutoCustomLicensePlate")
	if #foundPlates > 0 then
		if existingAuto then
			existingAuto:Destroy()
		end
		for _, platePart in ipairs(foundPlates) do
			local face = pickOutwardPlateFace(platePart, carFrame)
			applyPlateTransform(platePart)
			renderPlateGui(platePart, face, cleanText, style)
		end
		return
	end

	-- 2. Car has no built-in plate part: raycast onto the exact rear bumper surface and snap flush!
	local autoPlate: Part
	if existingAuto and existingAuto:IsA("Part") then
		autoPlate = existingAuto
	else
		local minX, maxX = math.huge, -math.huge
		local minY, maxY = math.huge, -math.huge
		local minZ, maxZ = math.huge, -math.huge
		local bodyCandidates: { BasePart } = {}
		local restoredCanQuery: { { Part: BasePart, Orig: boolean } } = {}

		for _, desc in ipairs(model:GetDescendants()) do
			if
				desc:IsA("BasePart")
				and desc.Transparency < 0.9
				and not isInsideFolderNamed(desc, "wheels")
				and not isInsideFolderNamed(desc, "rims")
				and not isInsideFolderNamed(desc, "appliedcustomwheels")
			then
				local lower = string.lower(desc.Name)
				local isWing = string.find(lower, "wing", 1, true) or string.find(lower, "spoiler", 1, true)
				if not isWing then
					table.insert(bodyCandidates, desc)
					if not desc.CanQuery then
						table.insert(restoredCanQuery, { Part = desc, Orig = desc.CanQuery })
						desc.CanQuery = true
					end
				end
				local lp = carFrame:PointToObjectSpace(desc.Position)
				local half = desc.Size * 0.5
				minX = math.min(minX, lp.X - half.X)
				maxX = math.max(maxX, lp.X + half.X)
				minY = math.min(minY, lp.Y - half.Y)
				maxY = math.max(maxY, lp.Y + half.Y)
				minZ = math.min(minZ, lp.Z - half.Z)
				maxZ = math.max(maxZ, lp.Z + half.Z)
			end
		end

		if #bodyCandidates == 0 then
			local _, bboxSize = model:GetBoundingBox()
			minX, maxX = -bboxSize.X * 0.5, bboxSize.X * 0.5
			minY, maxY = -bboxSize.Y * 0.5, bboxSize.Y * 0.5
			minZ, maxZ = -bboxSize.Z * 0.5, bboxSize.Z * 0.5
		end

		local centerX = (minX + maxX) * 0.5
		local height = math.max(maxY - minY, 3)
		local plateCF = carFrame * CFrame.new(centerX, minY + height * 0.30, maxZ + 0.04)

		-- Raycast forward from behind the car at typical rear-bumper heights to snap flush to the exact bumper mesh
		if #bodyCandidates > 0 and model:IsDescendantOf(workspace) then
			local rayParams = RaycastParams.new()
			rayParams.FilterType = Enum.RaycastFilterType.Include
			rayParams.FilterDescendantsInstances = bodyCandidates

			local probeRatios = { 0.30, 0.38, 0.24, 0.45, 0.18 }
			local bestResult: RaycastResult? = nil
			for _, ratio in ipairs(probeRatios) do
				local probeY = minY + height * ratio
				local origin = (carFrame * CFrame.new(centerX, probeY, maxZ + 2.5)).Position
				local direction = carFrame.LookVector * 8.0
				local hit = workspace:Raycast(origin, direction, rayParams)
				if hit then
					-- Prefer a mostly rear-facing bumper surface (not a horizontal lip or exhaust pipe)
					local rearDot = hit.Normal:Dot(-carFrame.LookVector)
					if rearDot > 0.45 then
						bestResult = hit
						break
					elseif not bestResult then
						bestResult = hit
					end
				end
			end

			if bestResult then
				-- Keep the plate mostly upright and flush against the rear bumper surface
				local n = bestResult.Normal
				local clampedNormal = Vector3.new(n.X, math.clamp(n.Y, -0.28, 0.28), n.Z)
				if clampedNormal.Magnitude < 0.01 then
					clampedNormal = -carFrame.LookVector
				else
					clampedNormal = clampedNormal.Unit
				end
				-- Ensure normal faces backward
				if clampedNormal:Dot(-carFrame.LookVector) < 0 then
					clampedNormal = -clampedNormal
				end
				local snapPos = bestResult.Position + clampedNormal * 0.04
				plateCF = CFrame.lookAt(snapPos, snapPos - clampedNormal, carFrame.UpVector)
			end
		end

		for _, entry in ipairs(restoredCanQuery) do
			entry.Part.CanQuery = entry.Orig
		end

		autoPlate = Instance.new("Part")
		autoPlate.Name = "AutoCustomLicensePlate"
		autoPlate.Size = Vector3.new(1.50, 0.68, 0.05)
		autoPlate.CFrame = plateCF
		autoPlate.CanCollide = false
		autoPlate.CanTouch = false
		autoPlate.CanQuery = false
		autoPlate.Massless = true
		autoPlate.Anchored = previewMode
		autoPlate.Parent = model

		if not previewMode then
			local anchor = model:FindFirstChild("DriveSeat", true) or model.PrimaryPart
			if anchor and anchor:IsA("BasePart") then
				local weld = Instance.new("WeldConstraint")
				weld.Part0 = anchor
				weld.Part1 = autoPlate
				weld.Parent = autoPlate
			end
		end
	end

	if not previewMode then
		-- Ensure autoPlate stays securely welded to DriveSeat even if A-Chassis Initialize ran
		local hasWeld = false
		for _, w in ipairs(autoPlate:GetChildren()) do
			if w:IsA("WeldConstraint") and (w.Part0 == autoPlate or w.Part1 == autoPlate) then
				hasWeld = true
				break
			end
		end
		if not hasWeld then
			local anchor = model:FindFirstChild("DriveSeat", true) or model.PrimaryPart
			if anchor and anchor:IsA("BasePart") then
				local weld = Instance.new("WeldConstraint")
				weld.Part0 = anchor
				weld.Part1 = autoPlate
				weld.Parent = autoPlate
			end
		end
	end

	applyPlateTransform(autoPlate)
	renderPlateGui(autoPlate, Enum.NormalId.Back, cleanText, style)
end

-- ============================================================================
-- INTERIOR CUSTOMIZATION (CABIN LEATHER / SEATS / MATERIAL / AMBIENT LIGHTING)
-- ============================================================================
local SEAT_KEYWORDS = {
	"seat",
	"bucket",
	"cushion",
	"headrest",
	"bolster",
	"chair",
	"recaro",
	"leather",
	"upholstery",
}

local INTERIOR_SKIP_KEYWORDS = {
	"glass",
	"window",
	"windshield",
	"light",
	"headlight",
	"taillight",
	"brake",
	"blinker",
	"wheel",
	"tire",
	"rim",
	"caliper",
	"plate",
	"exhaust",
	"grille",
	"spoiler",
	"wing",
	"bumper",
	"hood",
	"fender",
	"mirror",
	"belt",
	"seatbelt",
	"paint",
	"steering",
	"dash",
	"speedo",
	"gauge",
	"floor",
	"carpet",
	"roof",
	"chassis",
	"frame",
	"engine",
	"door",
	"trunk",
}

local function isDisqualifiedForSeat(part: BasePart): boolean
	if part.Transparency >= 0.9 or part.Name == "DriveSeat" or part.Name == "AutoCustomLicensePlate" then
		return true
	end
	if part:IsA("VehicleSeat") then
		return true
	end
	if part.Material == Enum.Material.Glass or part.Material == Enum.Material.Neon then
		return true
	end
	if part:GetAttribute("Paintable") == true or part:GetAttribute("NoSeatPaint") == true then
		return true
	end
	if
		isInsideFolderNamed(part, "wheels")
		or isInsideFolderNamed(part, "rims")
		or isInsideFolderNamed(part, "appliedcustomwheels")
		or isInsideFolderNamed(part, "paint")
		or isInsideFolderNamed(part, "bodypaint")
		or isInsideFolderNamed(part, "lights")
		or isInsideFolderNamed(part, "glass")
	then
		return true
	end
	local lowerName = string.lower(part.Name)
	for _, skip in ipairs(INTERIOR_SKIP_KEYWORDS) do
		if string.find(lowerName, skip, 1, true) then
			return true
		end
	end
	return false
end

local function isNamedSeatPart(part: BasePart, model: Model): boolean
	if isDisqualifiedForSeat(part) then
		return false
	end
	if part:GetAttribute("SeatPaint") == true then
		return true
	end

	local lowerName = string.lower(part.Name)
	for _, kw in ipairs(SEAT_KEYWORDS) do
		if string.find(lowerName, kw, 1, true) then
			return true
		end
	end

	local current: Instance? = part.Parent
	while current and current ~= model do
		local ancestorLower = string.lower(current.Name)
		if
			string.find(ancestorLower, "seat", 1, true)
			or string.find(ancestorLower, "bucket", 1, true)
			or string.find(ancestorLower, "chair", 1, true)
		then
			return true
		end
		current = current.Parent
	end

	return false
end

local function paintSingleSeatPart(part: BasePart, interiorColor: Color3)
	pcall(function()
		if part:IsA("UnionOperation") then
			part.UsePartColor = true
		elseif part:IsA("MeshPart") and part.TextureID ~= "" then
			part.TextureID = ""
		end

		for _, child in ipairs(part:GetChildren()) do
			if child:IsA("SurfaceAppearance") then
				child:Destroy()
			elseif child:IsA("SpecialMesh") and child.TextureId ~= "" then
				child.VertexColor = Vector3.new(interiorColor.R, interiorColor.G, interiorColor.B)
			end
		end

		part.Color = interiorColor
		part.MaterialVariant = ""
	end)
end

function DealershipConfig.ApplyInteriorCustomization(
	model: Model,
	interiorColor: Color3?,
	_materialId: string?,
	_ambientId: string?
)
	if not interiorColor then
		return
	end

	-- Tier 1: Explicit seat-named parts or parts inside a Seats folder
	local seatTargets: { BasePart } = {}
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") and isNamedSeatPart(desc, model) then
			table.insert(seatTargets, desc)
		end
	end

	-- Tier 2: Spatial fallback for cars whose seat meshes are unnamed (e.g. "MeshPart")
	-- Finds small interior meshes sitting directly on top of DriveSeat / passenger Seat anchors
	if #seatTargets == 0 then
		local seatAnchors: { BasePart } = {}
		for _, desc in ipairs(model:GetDescendants()) do
			if desc:IsA("VehicleSeat") or desc:IsA("Seat") then
				table.insert(seatAnchors, desc)
			end
		end

		if #seatAnchors > 0 then
			for _, desc in ipairs(model:GetDescendants()) do
				if desc:IsA("BasePart") and not isDisqualifiedForSeat(desc) then
					-- Skip huge chassis/body shell meshes; seat pieces are compact
					if desc.Size.X <= 5.5 and desc.Size.Y <= 4.5 and desc.Size.Z <= 5.5 then
						for _, anchor in ipairs(seatAnchors) do
							local rel = anchor.CFrame:PointToObjectSpace(desc.Position)
							if
								math.abs(rel.X) <= 2.4
								and math.abs(rel.Z) <= 2.4
								and rel.Y >= -0.8
								and rel.Y <= 3.4
							then
								table.insert(seatTargets, desc)
								break
							end
						end
					end
				end
			end
		end
	end

	for _, part in ipairs(seatTargets) do
		paintSingleSeatPart(part, interiorColor)
	end
end

return DealershipConfig
