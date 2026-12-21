--!strict
--[[
	============================================================================
	JG MOTORSPORTS — OAKVILLE-STYLE CITY & ROAD LAYOUT BUILDER
	============================================================================
	Destination in Roblox Studio (choose EITHER option):
	  Option A (Auto-build on Play):
	    ServerScriptService > Script named "CityBuilder"
	  Option B (Permanent editable city in Studio):
	    Paste into Roblox Studio's Command Bar (View > Command Bar) and press Enter

	Layout inspired by Oakville, Ontario (angled along Lake Ontario):
	  • Lake Ontario waterfront & harbors along the entire Southeast edge
	  • 5 SW-to-NE Arterials (from Lake inland):
	      1. Lakeshore Rd       (waterfront drive: Bronte West -> Old Oakville -> Eastlake)
	      2. QEW Highway        (6-lane divided supercar expressway with median)
	      3. Upper Middle Rd    (4-lane mid-town arterial: Glen Abbey -> River Oaks -> Iroquois Ridge)
	      4. Dundas St (Hwy 5)  (4-lane northern arterial: Palermo -> Uptown Core -> Winston Park)
	      5. Highway 407 ETR    (outer Rural Oakville top-speed bypass)
	  • 5 SE-to-NW Cross-Streets:
	      Bronte Rd, Third Line, Trafalgar Rd, Eighth Line, Winston Churchill Blvd
	  • Sixteen Mile Creek greenbelt & river valley with smooth drivable bridges
	  • DealershipKiosk, CustomizationShop & all 5 JobSpawn_* pads (preserves existing ones)
	============================================================================
]]

local Workspace = game:GetService("Workspace")

-- Clean rebuild if already exists
local existingCity = Workspace:FindFirstChild("JGMotorsportsCity")
if existingCity then
	existingCity:Destroy()
end

local cityModel = Instance.new("Model")
cityModel.Name = "JGMotorsportsCity"
cityModel.Parent = Workspace

local roadsFolder = Instance.new("Folder")
roadsFolder.Name = "Roads"
roadsFolder.Parent = cityModel

local natureFolder = Instance.new("Folder")
natureFolder.Name = "NatureAndWater"
natureFolder.Parent = cityModel

local buildingsFolder = Instance.new("Folder")
buildingsFolder.Name = "Buildings"
buildingsFolder.Parent = cityModel

local propsFolder = Instance.new("Folder")
propsFolder.Name = "Props"
propsFolder.Parent = cityModel

-- ============================================================================
-- OAKVILLE ANGLED COORDINATE SYSTEM
--   u = SW -> NE along the Lake Ontario shoreline & QEW Highway
--   v = SE -> NW going inland from Lake Ontario toward Rural Oakville
-- ============================================================================
local U_VEC = Vector3.new(0.743, 0, -0.669).Unit -- North-East
local V_VEC = Vector3.new(-0.669, 0, -0.743).Unit -- North-West (inland)
local LAKE_DIR = -V_VEC -- South-East (toward Lake Ontario)

local function mapPos(u: number, v: number, y: number): Vector3
	return U_VEC * u + V_VEC * v + Vector3.new(0, y, 0)
end

local function mapCFrame(u: number, v: number, y: number, extraYawDeg: number?): CFrame
	local base = CFrame.fromMatrix(mapPos(u, v, y), U_VEC, Vector3.yAxis, LAKE_DIR)
	if extraYawDeg and extraYawDeg ~= 0 then
		return base * CFrame.Angles(0, math.rad(extraYawDeg), 0)
	end
	return base
end

-- ============================================================================
-- PART & SIGN HELPERS
-- ============================================================================
local function makePart(props: {
	Name: string?,
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3,
	Material: Enum.Material?,
	Reflectance: number?,
	Transparency: number?,
	CanCollide: boolean?,
	Shape: Enum.PartType?,
	Parent: Instance?,
}): Part
	local p = Instance.new("Part")
	p.Name = props.Name or "Part"
	p.Anchored = true
	p.CanCollide = if props.CanCollide ~= nil then props.CanCollide else true
	p.Size = props.Size
	p.CFrame = props.CFrame
	p.Color = props.Color
	p.Material = props.Material or Enum.Material.SmoothPlastic
	p.Reflectance = props.Reflectance or 0
	p.Transparency = props.Transparency or 0
	if props.Shape then
		p.Shape = props.Shape
	end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = props.Parent or cityModel
	return p
end

local function addSign(part: Part, face: Enum.NormalId, titleText: string, subtitleText: string?, accentColor: Color3?)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 36
	gui.LightInfluence = 0.25
	gui.Parent = part

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(14, 16, 22)
	bg.BorderSizePixel = 0
	bg.Parent = gui

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(0.94, 0, if subtitleText then 0.56 else 0.78, 0)
	title.Position = UDim2.fromScale(0.03, if subtitleText then 0.12 else 0.11)
	title.BackgroundTransparency = 1
	title.Text = titleText
	title.TextColor3 = accentColor or Color3.fromRGB(248, 250, 255)
	title.Font = Enum.Font.GothamBlack
	title.TextScaled = true
	title.Parent = bg

	if subtitleText then
		local sub = Instance.new("TextLabel")
		sub.Size = UDim2.new(0.94, 0, 0.24, 0)
		sub.Position = UDim2.fromScale(0.03, 0.7)
		sub.BackgroundTransparency = 1
		sub.Text = subtitleText
		sub.TextColor3 = Color3.fromRGB(185, 192, 208)
		sub.Font = Enum.Font.GothamBold
		sub.TextScaled = true
		sub.Parent = bg
	end
end

-- ============================================================================
-- 1. LANDMASS, LAKE ONTARIO WATERFRONT & SIXTEEN MILE CREEK GREENBELT
-- ============================================================================
local LAND_GRASS = Color3.fromRGB(94, 146, 98)
local PARK_GREEN = Color3.fromRGB(76, 152, 92)
local LAKE_BLUE = Color3.fromRGB(118, 198, 236)
local CREEK_BLUE = Color3.fromRGB(88, 174, 218)

-- Main Oakville landmass (v from -450 shoreline to +820 Rural Oakville)
makePart({
	Name = "OakvilleLandBase",
	Size = Vector3.new(1720, 2, 1280),
	CFrame = mapCFrame(40, 190, -1),
	Color = LAND_GRASS,
	Material = Enum.Material.Grass,
	Parent = natureFolder,
})

-- Lake Ontario water along the entire SE shoreline (v < -450)
makePart({
	Name = "LakeOntarioWater",
	Size = Vector3.new(1900, 1.6, 560),
	CFrame = mapCFrame(40, -730, -1.2),
	Color = LAKE_BLUE,
	Material = Enum.Material.SmoothPlastic,
	Reflectance = 0.25,
	Parent = natureFolder,
})

-- Concrete waterfront seawall & scenic boardwalk along Lake Ontario
makePart({
	Name = "LakeshoreBoardwalk",
	Size = Vector3.new(1460, 0.5, 18),
	CFrame = mapCFrame(40, -441, 0.25),
	Color = Color3.fromRGB(196, 200, 206),
	Material = Enum.Material.Concrete,
	Parent = natureFolder,
})

-- Scenic Harbor Piers (Bronte Harbour SW & Oakville Harbour Central)
for _, pier in ipairs({
	{ Name = "BronteHarbourPier", U = -390, V = -485, W = 28, L = 80 },
	{ Name = "OakvilleHarbourPier", U = 80, V = -485, W = 32, L = 84 },
}) do
	makePart({
		Name = pier.Name,
		Size = Vector3.new(pier.W, 0.8, pier.L),
		CFrame = mapCFrame(pier.U, pier.V, 0.35),
		Color = Color3.fromRGB(168, 172, 180),
		Material = Enum.Material.Concrete,
		Parent = natureFolder,
	})
end

-- Signature Parkland Greenbelts (Glen Abbey, River Oaks, Iroquois Ridge)
local greenbelts = {
	{ Name = "Park_GlenAbbey", U = -140, V = -30, W = 220, D = 76 },
	{ Name = "Park_RiverOaks", U = -40, V = 145, W = 190, D = 64 },
	{ Name = "Park_IroquoisRidge", U = 310, V = 200, W = 150, D = 78 },
	{ Name = "Park_BronteWaterfront", U = -340, V = -410, W = 180, D = 38 },
}
for _, gb in ipairs(greenbelts) do
	makePart({
		Name = gb.Name,
		Size = Vector3.new(gb.W, 0.22, gb.D),
		CFrame = mapCFrame(gb.U, gb.V, 0.08),
		Color = PARK_GREEN,
		Material = Enum.Material.Grass,
		Parent = natureFolder,
	})
end

-- Sixteen Mile Creek (winding diagonal river valley from Rural Oakville to Oakville Harbour)
local creekSegments = {
	{ U = -80, V = 360, L = 190, Yaw = -18 },
	{ U = -25, V = 200, L = 180, Yaw = -22 },
	{ U = 30, V = 40, L = 190, Yaw = -14 },
	{ U = 62, V = -120, L = 180, Yaw = -8 },
	{ U = 76, V = -290, L = 210, Yaw = -4 },
}
for idx, cs in ipairs(creekSegments) do
	makePart({
		Name = "SixteenMileCreek_" .. tostring(idx),
		Size = Vector3.new(22, 0.25, cs.L),
		CFrame = mapCFrame(cs.U, cs.V, -0.05, cs.Yaw),
		Color = CREEK_BLUE,
		Material = Enum.Material.SmoothPlastic,
		Reflectance = 0.2,
		CanCollide = false,
		Parent = natureFolder,
	})
end

-- ============================================================================
-- 2. OAKVILLE ROAD NETWORK (HIGHWAYS, ARTERIALS & CROSS-STREETS)
-- ============================================================================
local ASPHALT_COLOR = Color3.fromRGB(46, 50, 58)
local HIGHWAY_ASPHALT = Color3.fromRGB(38, 42, 50)
local YELLOW_LINE = Color3.fromRGB(238, 192, 54)
local WHITE_LINE = Color3.fromRGB(242, 244, 248)
local ROAD_Y = 0.14

-- Build a road segment between two (u, v) points cleanly on Y = ROAD_Y
local function buildRoadBetween(
	name: string,
	u1: number,
	v1: number,
	u2: number,
	v2: number,
	width: number,
	isHighway: boolean
)
	local p1 = mapPos(u1, v1, ROAD_Y)
	local p2 = mapPos(u2, v2, ROAD_Y)
	local mid = (p1 + p2) * 0.5
	local dir = p2 - p1
	local length = dir.Magnitude
	if length < 1 then
		return
	end
	local cf = CFrame.lookAt(mid, p2) -- -Z points along the road

	makePart({
		Name = name,
		Size = Vector3.new(width, 0.24, length + width * 0.35),
		CFrame = cf,
		Color = if isHighway then HIGHWAY_ASPHALT else ASPHALT_COLOR,
		Material = Enum.Material.Asphalt,
		Parent = roadsFolder,
	})

	if isHighway then
		-- Raised concrete center median barrier (stops well before cross-street intersections)
		if length > 64 then
			makePart({
				Name = name .. "_Median",
				Size = Vector3.new(2.4, 1.4, length - 58),
				CFrame = cf * CFrame.new(0, 0.72, 0),
				Color = Color3.fromRGB(172, 176, 184),
				Material = Enum.Material.Concrete,
				Parent = roadsFolder,
			})
		end
		-- Solid yellow shoulder stripes along median
		for _, xOff in ipairs({ -2.0, 2.0 }) do
			makePart({
				Name = "HighwayYellowLine",
				Size = Vector3.new(0.45, 0.04, length - 32),
				CFrame = cf * CFrame.new(xOff, 0.13, 0),
				Color = YELLOW_LINE,
				CanCollide = false,
				Parent = roadsFolder,
			})
		end
	else
		-- Double yellow center line (non-collidable)
		for _, xOff in ipairs({ -0.55, 0.55 }) do
			makePart({
				Name = "CenterLine",
				Size = Vector3.new(0.4, 0.04, length - 28),
				CFrame = cf * CFrame.new(xOff, 0.13, 0),
				Color = YELLOW_LINE,
				CanCollide = false,
				Parent = roadsFolder,
			})
		end
	end

	-- White edge lines
	local edgeOffset = width * 0.5 - 1.2
	for _, xOff in ipairs({ -edgeOffset, edgeOffset }) do
		makePart({
			Name = "EdgeLine",
			Size = Vector3.new(0.35, 0.04, length - 20),
			CFrame = cf * CFrame.new(xOff, 0.13, 0),
			Color = WHITE_LINE,
			CanCollide = false,
			Parent = roadsFolder,
		})
	end
end

-- === A. 5 SW-TO-NE PARALLEL ARTERIALS ===
-- 1. Lakeshore Road (scenic waterfront route from Bronte West to Eastlake)
buildRoadBetween("Road_Lakeshore", -640, -385, 680, -385, 32, false)

-- 2. QEW Highway (Queen Elizabeth Way — wide 6-lane divided supercar expressway, split cleanly at cross-streets!)
buildRoadBetween("Highway_QEW_1", -740, -170, -540, -170, 56, true)
buildRoadBetween("Highway_QEW_2", -540, -170, -270, -170, 56, true)
buildRoadBetween("Highway_QEW_3", -270, -170, 160, -170, 56, true)
buildRoadBetween("Highway_QEW_4", 160, -170, 320, -170, 56, true)
-- QEW curves smoothly NE toward Winston Park / Clarkson (just like the real map!)
buildRoadBetween("Highway_QEW_Curve", 320, -170, 520, 40, 56, true)
buildRoadBetween("Highway_QEW_NE", 520, 40, 680, 220, 56, true)

-- 3. Upper Middle Road (Glen Abbey -> College Park -> River Oaks -> Iroquois Ridge -> Clearview)
buildRoadBetween("Road_UpperMiddle", -540, 65, 640, 65, 40, false)

-- 4. Dundas Street / Hwy 5 (Palermo West -> West Oak Trails -> Uptown Core -> Winston Park)
buildRoadBetween("Road_Dundas_Hwy5", -640, 285, 680, 285, 44, false)

-- 5. Highway 407 ETR (sweeping northern Rural Oakville top-speed bypass!)
buildRoadBetween("Highway_407_West", -720, 390, -340, 560, 50, true)
buildRoadBetween("Highway_407_Mid", -340, 560, 220, 560, 50, true)
buildRoadBetween("Highway_407_East", 220, 560, 660, 340, 50, true)

-- === B. 5 SE-TO-NW CROSS-STREETS ===
local crossStreets = {
	{ Name = "Road_BronteRd_Hwy25", U = -540, V1 = -385, V2 = 470, W = 38 },
	{ Name = "Road_ThirdLine", U = -270, V1 = -385, V2 = 560, W = 36 },
	{ Name = "Road_TrafalgarRd", U = 160, V1 = -385, V2 = 560, W = 42 },
	{ Name = "Road_EighthLine_FordDr", U = 420, V1 = -385, V2 = 440, W = 36 },
	{ Name = "Road_WinstonChurchill", U = 640, V1 = -385, V2 = 340, W = 38 },
}

for _, cs in ipairs(crossStreets) do
	buildRoadBetween(cs.Name, cs.U, cs.V1, cs.U, cs.V2, cs.W, false)
end

-- Bonus local connector streets in Old Oakville, Glen Abbey & Uptown Core
buildRoadBetween("Road_SpeersRd", -540, -245, 420, -245, 28, false)
buildRoadBetween("Road_RebeccaSt", -540, -315, 160, -315, 26, false)
buildRoadBetween("Road_SixthLine", 20, -170, 20, 285, 30, false)
buildRoadBetween("Road_NorthServiceRd", -540, -105, 340, -105, 28, false)

-- Smooth asphalt intersection pads at major junctions so there's zero seam bump
local majorUs = { -540, -270, 160, 420, 640 }
local majorVs = { -385, -170, 65, 285 }
for _, iu in ipairs(majorUs) do
	for _, iv in ipairs(majorVs) do
		makePart({
			Name = "RoadIntersection",
			Size = Vector3.new(48, 0.26, 48),
			CFrame = mapCFrame(iu, iv, ROAD_Y + 0.005),
			Color = ASPHALT_COLOR,
			Material = Enum.Material.Asphalt,
			Parent = roadsFolder,
		})
	end
end

-- ============================================================================
-- 3. INTERACTIVE BUILDINGS: DEALERSHIP, TUNING & ALL 5 OAKVILLE JOBS
-- ============================================================================
local function ensureInteractivePad(
	name: string,
	u: number,
	v: number,
	y: number,
	size: Vector3,
	color: Color3
): BasePart?
	if Workspace:FindFirstChild(name, true) then
		return nil -- Keeps any pad you already placed in Workspace!
	end
	return makePart({
		Name = name,
		Size = size,
		CFrame = mapCFrame(u, v, y),
		Color = color,
		Material = Enum.Material.SmoothPlastic,
		Parent = cityModel,
	})
end

local function buildOakvilleBuilding(cfg: {
	Name: string,
	U: number,
	V: number,
	Size: Vector3,
	YawDeg: number?,
	WallColor: Color3,
	TrimColor: Color3,
	AccentColor: Color3,
	SignTitle: string,
	SignSub: string,
	SignFace: Enum.NormalId,
	LotOffsetV: number?,
	LotSize: Vector3?,
})
	local bModel = Instance.new("Model")
	bModel.Name = cfg.Name
	bModel.Parent = buildingsFolder

	local yaw = cfg.YawDeg or 0

	if cfg.LotOffsetV and cfg.LotSize then
		makePart({
			Name = cfg.Name .. "_ParkingLot",
			Size = Vector3.new(cfg.LotSize.X, 0.34, cfg.LotSize.Z),
			CFrame = mapCFrame(cfg.U, cfg.V + cfg.LotOffsetV, 0.17, yaw),
			Color = Color3.fromRGB(54, 58, 66),
			Material = Enum.Material.Asphalt,
			Parent = bModel,
		})
	end

	local bodyCF = mapCFrame(cfg.U, cfg.V, cfg.Size.Y * 0.5 + 0.15, yaw)
	makePart({
		Name = cfg.Name .. "_Body",
		Size = cfg.Size,
		CFrame = bodyCF,
		Color = cfg.WallColor,
		Material = Enum.Material.SmoothPlastic,
		Parent = bModel,
	})

	-- Roof trim
	makePart({
		Name = cfg.Name .. "_RoofTrim",
		Size = Vector3.new(cfg.Size.X + 2, 1.6, cfg.Size.Z + 2),
		CFrame = mapCFrame(cfg.U, cfg.V, cfg.Size.Y + 0.9, yaw),
		Color = cfg.TrimColor,
		Material = Enum.Material.Metal,
		Parent = bModel,
	})

	-- Storefront glass & illuminated rooftop sign
	local isZFace = (cfg.SignFace == Enum.NormalId.Front or cfg.SignFace == Enum.NormalId.Back)
	local zShift = if cfg.SignFace == Enum.NormalId.Back
		then cfg.Size.Z * 0.5 + 0.12
		elseif cfg.SignFace == Enum.NormalId.Front then -(cfg.Size.Z * 0.5 + 0.12)
		else 0
	local xShift = if cfg.SignFace == Enum.NormalId.Right
		then cfg.Size.X * 0.5 + 0.12
		elseif cfg.SignFace == Enum.NormalId.Left then -(cfg.Size.X * 0.5 + 0.12)
		else 0

	makePart({
		Name = cfg.Name .. "_Glass",
		Size = if isZFace
			then Vector3.new(cfg.Size.X * 0.82, cfg.Size.Y * 0.48, 0.3)
			else Vector3.new(0.3, cfg.Size.Y * 0.48, cfg.Size.Z * 0.82),
		CFrame = bodyCF * CFrame.new(xShift, -cfg.Size.Y * 0.15, zShift),
		Color = Color3.fromRGB(160, 200, 232),
		Material = Enum.Material.Glass,
		Transparency = 0.35,
		Reflectance = 0.25,
		Parent = bModel,
	})

	local signBoard = makePart({
		Name = cfg.Name .. "_Sign",
		Size = if isZFace then Vector3.new(cfg.Size.X * 0.74, 5.5, 1) else Vector3.new(1, 5.5, cfg.Size.Z * 0.74),
		CFrame = bodyCF * CFrame.new(xShift, cfg.Size.Y * 0.32, zShift),
		Color = Color3.fromRGB(14, 16, 22),
		Parent = bModel,
	})
	addSign(signBoard, cfg.SignFace, cfg.SignTitle, cfg.SignSub, cfg.AccentColor)
end

-- 3A. JG MOTORSPORTS DEALERSHIP — Old Oakville (on Lakeshore Rd & Trafalgar Rd)
buildOakvilleBuilding({
	Name = "JGMotorsportsDealership",
	U = 250,
	V = -310,
	Size = Vector3.new(88, 24, 48),
	WallColor = Color3.fromRGB(22, 24, 30),
	TrimColor = Color3.fromRGB(240, 242, 248),
	AccentColor = Color3.fromRGB(248, 250, 255),
	SignTitle = "JG MOTORSPORTS",
	SignSub = "OLD OAKVILLE SHOWROOM",
	SignFace = Enum.NormalId.Back, -- Faces SE toward Lakeshore Rd
	LotOffsetV = -44,
	LotSize = Vector3.new(96, 0.34, 40),
})
ensureInteractivePad("DealershipKiosk", 250, -342, 3, Vector3.new(4, 6, 4), Color3.fromRGB(24, 26, 34))

-- 3B. JG TUNING & CUSTOMIZATION SHOP — College Park (right off QEW & Trafalgar Rd!)
buildOakvilleBuilding({
	Name = "JGTuningShop",
	U = 250,
	V = -40,
	Size = Vector3.new(86, 22, 46),
	WallColor = Color3.fromRGB(28, 30, 38),
	TrimColor = Color3.fromRGB(224, 198, 138),
	AccentColor = Color3.fromRGB(224, 198, 138),
	SignTitle = "JG TUNING",
	SignSub = "COLLEGE PARK WORKSHOP",
	SignFace = Enum.NormalId.Back, -- Faces SE toward North Service Rd / QEW
	LotOffsetV = -42,
	LotSize = Vector3.new(94, 0.34, 40),
})
ensureInteractivePad("CustomizationShop", 250, -82, 0.45, Vector3.new(22, 0.4, 26), Color3.fromRGB(22, 24, 32))

-- 3C. POLICE DEPARTMENT — Uptown Core (Dundas St & Trafalgar Rd)
buildOakvilleBuilding({
	Name = "PoliceDepartment",
	U = 85,
	V = 215,
	Size = Vector3.new(78, 28, 46),
	WallColor = Color3.fromRGB(228, 232, 240),
	TrimColor = Color3.fromRGB(32, 58, 112),
	AccentColor = Color3.fromRGB(116, 178, 255),
	SignTitle = "POLICE DEPT",
	SignSub = "UPTOWN CORE HQ",
	SignFace = Enum.NormalId.Front, -- Faces NW toward Dundas St
	LotOffsetV = 42,
	LotSize = Vector3.new(84, 0.34, 36),
})
ensureInteractivePad("JobSpawn_police_department", 85, 252, 0.5, Vector3.new(10, 0.4, 10), Color3.fromRGB(48, 112, 224))

-- 3D. AUTO MECHANIC — Bronte East / Speers Auto Row (between Third Line & QEW)
buildOakvilleBuilding({
	Name = "AutoMechanic",
	U = -165,
	V = -280,
	Size = Vector3.new(76, 20, 44),
	WallColor = Color3.fromRGB(52, 56, 66),
	TrimColor = Color3.fromRGB(232, 136, 42),
	AccentColor = Color3.fromRGB(248, 168, 68),
	SignTitle = "AUTO MECHANIC",
	SignSub = "BRONTE EAST SERVICE",
	SignFace = Enum.NormalId.Front, -- Faces NW toward Speers Rd
	LotOffsetV = 36,
	LotSize = Vector3.new(82, 0.34, 32),
})
ensureInteractivePad("JobSpawn_auto_mechanic", -165, -244, 0.5, Vector3.new(10, 0.4, 10), Color3.fromRGB(232, 136, 42))

-- 3E. LUXURY VALET HOTEL — Eastlake Waterfront (Lakeshore Rd & Eighth Line)
buildOakvilleBuilding({
	Name = "LuxuryValetHotel",
	U = 525,
	V = -310,
	Size = Vector3.new(84, 52, 50),
	WallColor = Color3.fromRGB(24, 26, 32),
	TrimColor = Color3.fromRGB(218, 188, 122),
	AccentColor = Color3.fromRGB(234, 206, 142),
	SignTitle = "EASTLAKE GRAND",
	SignSub = "LUXURY VALET HOTEL",
	SignFace = Enum.NormalId.Back, -- Faces SE toward Lake Ontario & Lakeshore Rd
	LotOffsetV = -44,
	LotSize = Vector3.new(88, 0.34, 38),
})
ensureInteractivePad("JobSpawn_luxury_valet", 525, -346, 0.5, Vector3.new(10, 0.4, 10), Color3.fromRGB(218, 188, 122))

-- 3F. COFFEE HOUSE — Bronte West Harbour (overlooking Lake Ontario!)
buildOakvilleBuilding({
	Name = "CoffeeHouse",
	U = -410,
	V = -335,
	Size = Vector3.new(62, 18, 40),
	WallColor = Color3.fromRGB(92, 66, 48),
	TrimColor = Color3.fromRGB(234, 224, 208),
	AccentColor = Color3.fromRGB(238, 202, 148),
	SignTitle = "COFFEE HOUSE",
	SignSub = "BRONTE HARBOUR LOUNGE",
	SignFace = Enum.NormalId.Back, -- Faces SE toward Lakeshore Rd & Harbour
	LotOffsetV = -32,
	LotSize = Vector3.new(66, 0.34, 28),
})
ensureInteractivePad("JobSpawn_coffee_house", -410, -364, 0.5, Vector3.new(10, 0.4, 10), Color3.fromRGB(168, 116, 72))

-- 3G. PIZZA PLACE — Glen Abbey / West Oak Trails (Upper Middle Rd & Third Line)
buildOakvilleBuilding({
	Name = "PizzaPlace",
	U = -165,
	V = 135,
	Size = Vector3.new(68, 18, 42),
	WallColor = Color3.fromRGB(168, 72, 56),
	TrimColor = Color3.fromRGB(244, 236, 224),
	AccentColor = Color3.fromRGB(255, 106, 82),
	SignTitle = "PIZZA PLACE",
	SignSub = "GLEN ABBEY DELIVERY",
	SignFace = Enum.NormalId.Back, -- Faces SE toward Upper Middle Rd
	LotOffsetV = -40,
	LotSize = Vector3.new(74, 0.34, 34),
})
ensureInteractivePad("JobSpawn_pizza_place", -165, 96, 0.5, Vector3.new(10, 0.4, 10), Color3.fromRGB(224, 72, 58))

-- ============================================================================
-- 4. UPTOWN CORE TOWERS, SUBURBAN HOMES & TREES
-- ============================================================================
-- Modern Uptown Core & Midtown Oakville skyline towers
local towers = {
	{ U = 240, V = 205, S = Vector3.new(54, 125, 50), C = Color3.fromRGB(30, 34, 44) },
	{ U = 315, V = 205, S = Vector3.new(48, 95, 48), C = Color3.fromRGB(44, 50, 62) },
	{ U = 250, V = 360, S = Vector3.new(58, 140, 52), C = Color3.fromRGB(24, 28, 36) },
	{ U = 520, V = 160, S = Vector3.new(52, 84, 48), C = Color3.fromRGB(48, 54, 66) },
	{ U = 540, V = -120, S = Vector3.new(56, 76, 48), C = Color3.fromRGB(38, 44, 56) },
	{ U = -390, V = 160, S = Vector3.new(56, 68, 46), C = Color3.fromRGB(52, 58, 70) }, -- Palermo West condos
}
for idx, tw in ipairs(towers) do
	makePart({
		Name = "OakvilleTower_" .. tostring(idx),
		Size = tw.S,
		CFrame = mapCFrame(tw.U, tw.V, tw.S.Y * 0.5),
		Color = tw.C,
		Material = Enum.Material.Glass,
		Reflectance = 0.25,
		Parent = buildingsFolder,
	})
end

-- Clean neighborhood houses/plazas across Palermo, West Oak Trails, River Oaks, Iroquois Ridge & Eastlake
local blocks = {
	{ U = -420, V = -40, S = Vector3.new(44, 14, 30), C = Color3.fromRGB(196, 190, 182) },
	{ U = -360, V = -40, S = Vector3.new(44, 16, 30), C = Color3.fromRGB(182, 188, 198) },
	{ U = -420, V = 180, S = Vector3.new(46, 16, 32), C = Color3.fromRGB(204, 196, 186) },
	{ U = -90, V = 200, S = Vector3.new(48, 16, 30), C = Color3.fromRGB(188, 194, 204) },
	{ U = 340, V = -40, S = Vector3.new(46, 18, 32), C = Color3.fromRGB(178, 184, 194) },
	{ U = 530, V = -20, S = Vector3.new(48, 16, 32), C = Color3.fromRGB(194, 190, 184) },
	{ U = 360, V = -310, S = Vector3.new(44, 16, 30), C = Color3.fromRGB(214, 208, 198) },
}
for idx, bl in ipairs(blocks) do
	makePart({
		Name = "NeighborhoodBlock_" .. tostring(idx),
		Size = bl.S,
		CFrame = mapCFrame(bl.U, bl.V, bl.S.Y * 0.5),
		Color = bl.C,
		Material = Enum.Material.SmoothPlastic,
		Parent = buildingsFolder,
	})
end

-- Scenic trees along Sixteen Mile Creek, Glen Abbey, Lakeshore & Rural Oakville
local treeCoords = {
	{ -200, -30 }, { -120, -25 }, { -60, 145 }, { 10, 160 },
	{ 310, 210 }, { 350, 180 }, { -340, -415 }, { -260, -415 },
	{ -460, 420 }, { -220, 460 }, { 40, 470 }, { 260, 440 },
}
for idx, tc in ipairs(treeCoords) do
	local u, v = tc[1], tc[2]
	makePart({
		Name = "TreeTrunk_" .. tostring(idx),
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(8, 2.2, 2.2),
		CFrame = mapCFrame(u, v, 4) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(96, 68, 46),
		Material = Enum.Material.Wood,
		Parent = propsFolder,
	})
	makePart({
		Name = "TreeCanopy_" .. tostring(idx),
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(13, 12, 13),
		CFrame = mapCFrame(u, v, 11.5),
		Color = Color3.fromRGB(62, 126, 74),
		Material = Enum.Material.Grass,
		CanCollide = false,
		Parent = propsFolder,
	})
end

print("[CityBuilder] Oakville-inspired JG Motorsports City & Road Network built cleanly!")
