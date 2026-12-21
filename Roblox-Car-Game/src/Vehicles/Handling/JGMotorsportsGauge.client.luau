--!strict
--[[
	============================================================================
	JG MOTORSPORTS — STADIUM DUAL-RING COCKPIT GAUGE HUD (A-CHASSIS PLUGIN)
	============================================================================
	Destination in Roblox Studio:
	  [Your Car Model] > A-Chassis Tune > Plugins > LocalScript named "JGMotorsportsGauge"

	Layout:
	  • Wide stadium dark-glass cockpit pill at bottom-center
	  • Left Ring:  Thick white Speed arc, "mph" (click to toggle km/h),
	                large speed digits, ^ v - indicators, live trip odometer, "CONTROLS"
	  • Center:     "< • • • >" interactive page switcher (Nav Map / Telemetry / Settings),
	                compass, road name, white "SPEED LIMIT 40" sign, route arrow,
	                green "JG MOTORSPORTS" pill, and bottom dashboard icon strip
	  • Right Ring: Thick warm champagne-gold RPM arc (crimson at redline), "rpm",
	                drivetrain (2WD/AWD), large Gear readout, AT/MT badge,
	                E [||||||] F fuel gauge bar, and live AUTO/MANUAL footer
	============================================================================
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local localPlayer = Players.LocalPlayer

local acInterface = script.Parent
if not acInterface or not acInterface:IsA("ScreenGui") then
	task.wait(0.1)
	acInterface = script.Parent
end
if not acInterface then
	return
end

local carValue = acInterface:WaitForChild("Car", 5) :: ObjectValue?
local valuesFolder = acInterface:WaitForChild("Values", 5)
if not carValue or not valuesFolder then
	warn("[JGMotorsportsGauge] Could not find A-Chassis Car/Values. Place inside A-Chassis Tune > Plugins.")
	return
end

local carModel = carValue.Value
local tuneModule = carModel and carModel:FindFirstChild("A-Chassis Tune")
local tune: { [string]: any } = {}
if tuneModule and tuneModule:IsA("ModuleScript") then
	local ok, loaded = pcall(require, tuneModule)
	if ok and type(loaded) == "table" then
		tune = loaded
	end
end

local REDLINE_RPM = tonumber(tune.Redline) or 8000
local IDLE_RPM = tonumber(tune.IdleRPM) or 800
local MAX_SPEED_DISPLAY = 200
local DRIVETRAIN_TEXT = if tune.Config == "AWD" then "AWD" else "2WD"

-- Live A-Chassis values
local velocityVal = valuesFolder:FindFirstChild("Velocity") :: Vector3Value?
local rpmVal = valuesFolder:FindFirstChild("RPM") :: NumberValue?
local gearVal = valuesFolder:FindFirstChild("Gear") :: NumberValue?
local throttleVal = valuesFolder:FindFirstChild("Throttle") :: NumberValue?
local brakeVal = valuesFolder:FindFirstChild("Brake") :: NumberValue?
local pBrakeVal = valuesFolder:FindFirstChild("PBrake") :: BoolValue?
local transModeVal = valuesFolder:FindFirstChild("TransmissionMode") :: StringValue?
local tcsActiveVal = valuesFolder:FindFirstChild("TCSActive") :: BoolValue?
local absActiveVal = valuesFolder:FindFirstChild("ABSActive") :: BoolValue?

-- ============================================================================
-- HIDE DEFAULT ROBLOX VEHICLE SEAT HUD & STOCK A-CHASSIS GAUGES
-- ============================================================================
local driveSeat: VehicleSeat? = nil
if carModel then
	for _, desc in ipairs(carModel:GetDescendants()) do
		if desc:IsA("VehicleSeat") then
			driveSeat = desc
			pcall(function()
				desc.HeadsUpDisplay = false
			end)
		end
	end
end

local PROTECTED_GUIS = {
	DealershipUI = true,
	CustomizationWorkshopUI = true,
	JobSystemUI = true,
}

local function isMobileControlFrame(gui: GuiObject): boolean
	local lower = string.lower(gui.Name)
	return string.find(lower, "mobile", 1, true) ~= nil
		or string.find(lower, "touch", 1, true) ~= nil
		or string.find(lower, "control", 1, true) ~= nil
end

local function hideOtherGaugeFrame(child: Instance)
	if child:IsA("GuiObject") and child.Name ~= "JGCockpitCluster" and not isMobileControlFrame(child) then
		child.Visible = false
	end
end

local function hideAllStockGauges()
	for _, child in ipairs(acInterface:GetChildren()) do
		hideOtherGaugeFrame(child)
	end
	local playerGui = localPlayer and localPlayer:FindFirstChildOfClass("PlayerGui")
	if playerGui then
		for _, gui in ipairs(playerGui:GetChildren()) do
			if gui:IsA("ScreenGui") and gui ~= acInterface and not PROTECTED_GUIS[gui.Name] then
				local lower = string.lower(gui.Name)
				if
					string.find(lower, "gauge", 1, true)
					or string.find(lower, "speedo", 1, true)
					or string.find(lower, "tach", 1, true)
					or string.find(lower, "ac6", 1, true)
				then
					gui.Enabled = false
				end
			end
		end
	end
end

hideAllStockGauges()
acInterface.ChildAdded:Connect(function(child)
	task.defer(function()
		hideOtherGaugeFrame(child)
	end)
end)
task.delay(0.15, hideAllStockGauges)

-- ============================================================================
-- COLORS & UI HELPERS
-- ============================================================================
local WHITE_PURE = Color3.fromRGB(246, 248, 252)
local WHITE_SOFT = Color3.fromRGB(196, 202, 214)
local GRAY_MUTED = Color3.fromRGB(122, 128, 140)
local TRACK_DARK = Color3.fromRGB(36, 39, 46)
local GOLD_RPM = Color3.fromRGB(224, 198, 138)
local CRIMSON_RED = Color3.fromRGB(232, 56, 68)
local MAP_WATER_BLUE = Color3.fromRGB(78, 120, 166)
local MAP_LAND_GREEN = Color3.fromRGB(78, 148, 108)
local MAP_ROAD_GRAY = Color3.fromRGB(56, 64, 74)
local NAV_PILL_GREEN = Color3.fromRGB(96, 206, 128)

local function addCorner(inst: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = inst
end

local function addStroke(inst: Instance, color: Color3, thickness: number, transparency: number): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Transparency = transparency
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
	return s
end

local function addGradient(inst: Instance, top: Color3, bot: Color3, rot: number)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(top, bot)
	g.Rotation = rot
	g.Parent = inst
end

-- ============================================================================
-- OUTER STADIUM / PILL COCKPIT SHELL (528 x 156)
-- ============================================================================
local useKmh = if localPlayer and localPlayer:GetAttribute("JGGaugeUseKmh") == true then true else false
local activePage = 1 -- 1 = Nav Map, 2 = Telemetry, 3 = Settings

local cluster = Instance.new("Frame")
cluster.Name = "JGCockpitCluster"
cluster.Size = UDim2.fromOffset(528, 156)
cluster.Position = UDim2.new(0.5, -264, 1, -172)
cluster.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
cluster.BackgroundTransparency = 0.08
cluster.BorderSizePixel = 0
cluster.ClipsDescendants = true
cluster.ZIndex = 10
cluster.Parent = acInterface
addCorner(cluster, 78)
addGradient(cluster, Color3.fromRGB(24, 26, 31), Color3.fromRGB(12, 13, 16), 90)
addStroke(cluster, Color3.fromRGB(210, 215, 226), 1.2, 0.72)

-- Smooth curved arc builder (overlapping micro-segments for a seamless thick ring)
local ARC_START_DEG = 132 -- Bottom-left
local ARC_SWEEP_DEG = 178 -- Sweeps up the left edge and across the top to top-right (~310°)
local ARC_SEGMENTS = 56

local function createSmoothArc(parent: Frame, dialSize: number, thickness: number): { Frame }
	local half = dialSize * 0.5
	local radius = half - thickness * 0.5 - 3
	local segs: { Frame } = {}
	for i = 1, ARC_SEGMENTS do
		local pct = (i - 1) / (ARC_SEGMENTS - 1)
		local deg = ARC_START_DEG + pct * ARC_SWEEP_DEG
		local rad = math.rad(deg)
		local x = half + math.cos(rad) * radius
		local y = half + math.sin(rad) * radius

		local seg = Instance.new("Frame")
		seg.AnchorPoint = Vector2.new(0.5, 0.5)
		seg.Size = UDim2.fromOffset(thickness + 1, 6.2)
		seg.Position = UDim2.fromOffset(x, y)
		seg.Rotation = deg
		seg.BackgroundColor3 = TRACK_DARK
		seg.BorderSizePixel = 0
		seg.ZIndex = 13
		seg.Parent = parent
		addCorner(seg, 3)
		segs[i] = seg
	end
	return segs
end

-- ============================================================================
-- LEFT CIRCULAR DIAL (SPEED + WHITE ARC + ODOMETER + CONTROLS)
-- ============================================================================
local DIAL_SIZE = 148
local leftDial = Instance.new("Frame")
leftDial.Name = "LeftSpeedDial"
leftDial.Size = UDim2.fromOffset(DIAL_SIZE, DIAL_SIZE)
leftDial.Position = UDim2.fromOffset(4, 4)
leftDial.BackgroundColor3 = Color3.fromRGB(16, 18, 22)
leftDial.BackgroundTransparency = 0.25
leftDial.BorderSizePixel = 0
leftDial.ZIndex = 11
leftDial.Parent = cluster
addCorner(leftDial, 999)

local speedArcSegs = createSmoothArc(leftDial, DIAL_SIZE, 5)

-- Clickable lowercase "mph" / "km/h" unit at top of left dial
local unitBtn = Instance.new("TextButton")
unitBtn.Size = UDim2.fromOffset(56, 18)
unitBtn.Position = UDim2.new(0.5, -28, 0, 22)
unitBtn.BackgroundTransparency = 1
unitBtn.Text = if useKmh then "km/h" else "mph"
unitBtn.TextColor3 = WHITE_SOFT
unitBtn.Font = Enum.Font.GothamMedium
unitBtn.TextSize = 12
unitBtn.ZIndex = 14
unitBtn.Parent = leftDial

-- Large crisp speed readout
local speedLabel = Instance.new("TextLabel")
speedLabel.Size = UDim2.fromOffset(110, 46)
speedLabel.Position = UDim2.new(0.5, -55, 0, 42)
speedLabel.BackgroundTransparency = 1
speedLabel.Text = "0"
speedLabel.TextColor3 = WHITE_PURE
speedLabel.Font = Enum.Font.GothamBold
speedLabel.TextSize = 42
speedLabel.ZIndex = 14
speedLabel.Parent = leftDial

-- Subtle "^   v   -" indicator row below speed
local indRow = Instance.new("Frame")
indRow.Size = UDim2.fromOffset(78, 16)
indRow.Position = UDim2.new(0.5, -39, 0, 90)
indRow.BackgroundTransparency = 1
indRow.ZIndex = 14
indRow.Parent = leftDial

local upInd = Instance.new("TextLabel")
upInd.Size = UDim2.fromOffset(22, 16)
upInd.Position = UDim2.fromOffset(2, 0)
upInd.BackgroundTransparency = 1
upInd.Text = "˄"
upInd.TextColor3 = WHITE_SOFT
upInd.Font = Enum.Font.GothamBold
upInd.TextSize = 15
upInd.ZIndex = 15
upInd.Parent = indRow

local downInd = Instance.new("TextLabel")
downInd.Size = UDim2.fromOffset(22, 16)
downInd.Position = UDim2.fromOffset(28, 0)
downInd.BackgroundTransparency = 1
downInd.Text = "˅"
downInd.TextColor3 = WHITE_SOFT
downInd.Font = Enum.Font.GothamBold
downInd.TextSize = 15
downInd.ZIndex = 15
downInd.Parent = indRow

local cruiseInd = Instance.new("TextLabel")
cruiseInd.Size = UDim2.fromOffset(22, 16)
cruiseInd.Position = UDim2.fromOffset(54, 0)
cruiseInd.BackgroundTransparency = 1
cruiseInd.Text = "–"
cruiseInd.TextColor3 = GRAY_MUTED
cruiseInd.Font = Enum.Font.GothamBold
cruiseInd.TextSize = 14
cruiseInd.ZIndex = 15
cruiseInd.Parent = indRow

-- Live trip odometer ("0.0 mi")
local odoLabel = Instance.new("TextLabel")
odoLabel.Size = UDim2.fromOffset(80, 14)
odoLabel.Position = UDim2.new(0.5, -40, 0, 108)
odoLabel.BackgroundTransparency = 1
odoLabel.Text = "0.0 mi"
odoLabel.TextColor3 = WHITE_SOFT
odoLabel.Font = Enum.Font.GothamMedium
odoLabel.TextSize = 10
odoLabel.ZIndex = 14
odoLabel.Parent = leftDial

-- Bottom micro-label "CONTROLS"
local controlsFoot = Instance.new("TextLabel")
controlsFoot.Size = UDim2.fromOffset(76, 12)
controlsFoot.Position = UDim2.new(0.5, -38, 0, 126)
controlsFoot.BackgroundTransparency = 1
controlsFoot.Text = "CONTROLS"
controlsFoot.TextColor3 = GRAY_MUTED
controlsFoot.Font = Enum.Font.GothamBold
controlsFoot.TextSize = 7
controlsFoot.ZIndex = 14
controlsFoot.Parent = leftDial

-- ============================================================================
-- RIGHT CIRCULAR DIAL (CHAMPAGNE-GOLD RPM ARC + GEAR + FUEL BAR + AUTO/MANUAL)
-- ============================================================================
local rightDial = Instance.new("Frame")
rightDial.Name = "RightRpmDial"
rightDial.Size = UDim2.fromOffset(DIAL_SIZE, DIAL_SIZE)
rightDial.Position = UDim2.new(1, -(DIAL_SIZE + 4), 0, 4)
rightDial.BackgroundColor3 = Color3.fromRGB(16, 18, 22)
rightDial.BackgroundTransparency = 0.25
rightDial.BorderSizePixel = 0
rightDial.ZIndex = 11
rightDial.Parent = cluster
addCorner(rightDial, 999)

local rpmArcSegs = createSmoothArc(rightDial, DIAL_SIZE, 5)

-- Top lowercase "rpm"
local rpmCap = Instance.new("TextLabel")
rpmCap.Size = UDim2.fromOffset(56, 18)
rpmCap.Position = UDim2.new(0.5, -28, 0, 22)
rpmCap.BackgroundTransparency = 1
rpmCap.Text = "rpm"
rpmCap.TextColor3 = WHITE_SOFT
rpmCap.Font = Enum.Font.GothamMedium
rpmCap.TextSize = 12
rpmCap.ZIndex = 14
rpmCap.Parent = rightDial

-- Left drivetrain label ("2WD" / "AWD")
local driveLabel = Instance.new("TextLabel")
driveLabel.Size = UDim2.fromOffset(34, 16)
driveLabel.Position = UDim2.fromOffset(14, 58)
driveLabel.BackgroundTransparency = 1
driveLabel.Text = DRIVETRAIN_TEXT
driveLabel.TextColor3 = WHITE_SOFT
driveLabel.Font = Enum.Font.GothamBold
driveLabel.TextSize = 9
driveLabel.ZIndex = 14
driveLabel.Parent = rightDial

-- Center huge bold Gear readout ("N", "R", "1"-"10")
local gearLabel = Instance.new("TextLabel")
gearLabel.Size = UDim2.fromOffset(62, 46)
gearLabel.Position = UDim2.new(0.5, -31, 0, 42)
gearLabel.BackgroundTransparency = 1
gearLabel.Text = "N"
gearLabel.TextColor3 = WHITE_PURE
gearLabel.Font = Enum.Font.GothamBold
gearLabel.TextSize = 40
gearLabel.ZIndex = 14
gearLabel.Parent = rightDial

-- Right transmission short badge ("AT" / "MT")
local transShortLabel = Instance.new("TextLabel")
transShortLabel.Size = UDim2.fromOffset(28, 16)
transShortLabel.Position = UDim2.new(1, -40, 0, 58)
transShortLabel.BackgroundTransparency = 1
transShortLabel.Text = "AT"
transShortLabel.TextColor3 = WHITE_SOFT
transShortLabel.Font = Enum.Font.GothamBold
transShortLabel.TextSize = 9
transShortLabel.ZIndex = 14
transShortLabel.Parent = rightDial

-- Fuel Gauge Row: "E"  [ |||||||| ]  "F"
local fuelRow = Instance.new("Frame")
fuelRow.Size = UDim2.fromOffset(92, 26)
fuelRow.Position = UDim2.new(0.5, -46, 0, 95)
fuelRow.BackgroundTransparency = 1
fuelRow.ZIndex = 14
fuelRow.Parent = rightDial

local eLbl = Instance.new("TextLabel")
eLbl.Size = UDim2.fromOffset(14, 12)
eLbl.Position = UDim2.fromOffset(4, 0)
eLbl.BackgroundTransparency = 1
eLbl.Text = "E"
eLbl.TextColor3 = WHITE_SOFT
eLbl.Font = Enum.Font.GothamBold
eLbl.TextSize = 9
eLbl.ZIndex = 15
eLbl.Parent = fuelRow

local fuelIcon = Instance.new("TextLabel")
fuelIcon.Size = UDim2.fromOffset(18, 12)
fuelIcon.Position = UDim2.new(0.5, -9, 0, 0)
fuelIcon.BackgroundTransparency = 1
fuelIcon.Text = "⛽"
fuelIcon.TextColor3 = WHITE_SOFT
fuelIcon.Font = Enum.Font.GothamBold
fuelIcon.TextSize = 9
fuelIcon.ZIndex = 15
fuelIcon.Parent = fuelRow

local fLbl = Instance.new("TextLabel")
fLbl.Size = UDim2.fromOffset(14, 12)
fLbl.Position = UDim2.new(1, -18, 0, 0)
fLbl.BackgroundTransparency = 1
fLbl.Text = "F"
fLbl.TextColor3 = WHITE_SOFT
fLbl.Font = Enum.Font.GothamBold
fLbl.TextSize = 9
fLbl.ZIndex = 15
fLbl.Parent = fuelRow

local fuelBarBox = Instance.new("Frame")
fuelBarBox.Size = UDim2.fromOffset(80, 9)
fuelBarBox.Position = UDim2.fromOffset(6, 14)
fuelBarBox.BackgroundColor3 = Color3.fromRGB(28, 31, 38)
fuelBarBox.BorderSizePixel = 0
fuelBarBox.ZIndex = 15
fuelBarBox.Parent = fuelRow
addCorner(fuelBarBox, 2)
addStroke(fuelBarBox, Color3.fromRGB(80, 86, 98), 1, 0.5)

for i = 1, 8 do
	local fSeg = Instance.new("Frame")
	fSeg.Size = UDim2.new(1 / 8, -2, 1, -2)
	fSeg.Position = UDim2.new((i - 1) / 8, 1, 0, 1)
	fSeg.BackgroundColor3 = if i <= 7 then Color3.fromRGB(152, 160, 174) else Color3.fromRGB(46, 50, 60)
	fSeg.BorderSizePixel = 0
	fSeg.ZIndex = 16
	fSeg.Parent = fuelBarBox
end

-- Bottom micro-label "AUTO" / "MANUAL"
local modeFoot = Instance.new("TextLabel")
modeFoot.Size = UDim2.fromOffset(76, 12)
modeFoot.Position = UDim2.new(0.5, -38, 0, 126)
modeFoot.BackgroundTransparency = 1
modeFoot.Text = "AUTO"
modeFoot.TextColor3 = WHITE_SOFT
modeFoot.Font = Enum.Font.GothamBold
modeFoot.TextSize = 7
modeFoot.ZIndex = 14
modeFoot.Parent = rightDial

-- ============================================================================
-- CENTER PANEL: TOP "< • • • >" CAROUSEL + MAP/TELEMETRY/SETTINGS + ICON BAR
-- ============================================================================
local centerArea = Instance.new("Frame")
centerArea.Name = "CenterDisplayArea"
centerArea.Size = UDim2.fromOffset(212, 144)
centerArea.Position = UDim2.new(0.5, -106, 0, 6)
centerArea.BackgroundTransparency = 1
centerArea.ZIndex = 12
centerArea.Parent = cluster

-- Top Carousel Bar: <   •  •  •   >
local prevPageBtn = Instance.new("TextButton")
prevPageBtn.Size = UDim2.fromOffset(24, 18)
prevPageBtn.Position = UDim2.fromOffset(38, 4)
prevPageBtn.BackgroundTransparency = 1
prevPageBtn.Text = "‹"
prevPageBtn.TextColor3 = WHITE_SOFT
prevPageBtn.Font = Enum.Font.GothamBold
prevPageBtn.TextSize = 18
prevPageBtn.ZIndex = 15
prevPageBtn.Parent = centerArea

local nextPageBtn = Instance.new("TextButton")
nextPageBtn.Size = UDim2.fromOffset(24, 18)
nextPageBtn.Position = UDim2.new(1, -62, 0, 4)
nextPageBtn.BackgroundTransparency = 1
nextPageBtn.Text = "›"
nextPageBtn.TextColor3 = WHITE_SOFT
nextPageBtn.Font = Enum.Font.GothamBold
nextPageBtn.TextSize = 18
nextPageBtn.ZIndex = 15
nextPageBtn.Parent = centerArea

local pageDots: { Frame } = {}
for i = 1, 3 do
	local dot = Instance.new("Frame")
	dot.Size = UDim2.fromOffset(6, 6)
	dot.Position = UDim2.new(0.5, -15 + (i - 1) * 12, 0, 10)
	dot.BackgroundColor3 = if i == 1 then WHITE_PURE else Color3.fromRGB(70, 74, 86)
	dot.BorderSizePixel = 0
	dot.ZIndex = 15
	dot.Parent = centerArea
	addCorner(dot, 99)
	pageDots[i] = dot
end

-- Center Rounded Screen Container (204 x 92)
local screenFrame = Instance.new("Frame")
screenFrame.Name = "CenterScreen"
screenFrame.Size = UDim2.fromOffset(204, 92)
screenFrame.Position = UDim2.fromOffset(4, 24)
screenFrame.BackgroundColor3 = MAP_WATER_BLUE
screenFrame.BorderSizePixel = 0
screenFrame.ClipsDescendants = true
screenFrame.ZIndex = 13
screenFrame.Parent = centerArea
addCorner(screenFrame, 10)
addStroke(screenFrame, Color3.fromRGB(255, 255, 255), 1, 0.82)

-- ---------------- PAGE 1: LIVE WORKING GPS MINIMAP ----------------
local navPage = Instance.new("Frame")
navPage.Size = UDim2.fromScale(1, 1)
navPage.BackgroundColor3 = MAP_WATER_BLUE
navPage.BorderSizePixel = 0
navPage.ClipsDescendants = true
navPage.ZIndex = 14
navPage.Parent = screenFrame

-- Real-time top-down ViewportFrame minimap (heading-up GPS camera)
local minimapViewport = Instance.new("ViewportFrame")
minimapViewport.Name = "LiveMinimapViewport"
minimapViewport.Size = UDim2.fromScale(1, 1)
minimapViewport.BackgroundColor3 = MAP_WATER_BLUE
minimapViewport.BorderSizePixel = 0
minimapViewport.Ambient = Color3.fromRGB(235, 240, 250)
minimapViewport.LightColor = Color3.fromRGB(255, 255, 255)
minimapViewport.LightDirection = Vector3.new(-0.2, -1, -0.2)
minimapViewport.ZIndex = 14
minimapViewport.Parent = navPage

local minimapCamera = Instance.new("Camera")
minimapCamera.FieldOfView = 32
minimapCamera.Parent = minimapViewport
minimapViewport.CurrentCamera = minimapCamera

-- Live 2D GPS Overlay (scrolling world grid + crisp 2D landmark & car blips)
local radarOverlay = Instance.new("Frame")
radarOverlay.Name = "RadarOverlay"
radarOverlay.Size = UDim2.fromScale(1, 1)
radarOverlay.BackgroundTransparency = 1
radarOverlay.ClipsDescendants = true
radarOverlay.ZIndex = 15
radarOverlay.Parent = navPage

-- Scrolling/rotating subtle GPS grid so movement is always visible even on open Baseplate/Terrain
local gridHolder = Instance.new("Frame")
gridHolder.AnchorPoint = Vector2.new(0.5, 0.5)
gridHolder.Size = UDim2.fromOffset(300, 300)
gridHolder.Position = UDim2.fromScale(0.5, 0.5)
gridHolder.BackgroundTransparency = 1
gridHolder.ZIndex = 15
gridHolder.Parent = radarOverlay

local GRID_SPACING = 28
for i = -5, 5 do
	local vLine = Instance.new("Frame")
	vLine.Size = UDim2.fromOffset(1, 300)
	vLine.Position = UDim2.fromOffset(150 + i * GRID_SPACING, 0)
	vLine.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	vLine.BackgroundTransparency = 0.88
	vLine.BorderSizePixel = 0
	vLine.ZIndex = 15
	vLine.Parent = gridHolder

	local hLine = Instance.new("Frame")
	hLine.Size = UDim2.fromOffset(300, 1)
	hLine.Position = UDim2.fromOffset(0, 150 + i * GRID_SPACING)
	hLine.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	hLine.BackgroundTransparency = 0.88
	hLine.BorderSizePixel = 0
	hLine.ZIndex = 15
	hLine.Parent = gridHolder
end

-- Collect landmark positions for live GPS road/zone name & 2D blips
type LandmarkInfo = {
	Name: string,
	ShortTag: string,
	Pos: Vector3,
	Color: Color3,
	Blip: TextLabel,
}
local mapLandmarks: { LandmarkInfo } = {}

local JOB_DISPLAY_NAMES: { [string]: string } = {
	pizza_place = "PIZZA PLACE",
	auto_mechanic = "AUTO MECHANIC",
	coffee_house = "COFFEE HOUSE",
	luxury_valet = "LUXURY VALET",
	police_department = "POLICE DEPT",
}

local function addLandmarkBlip(name: string, labelText: string, pos: Vector3, color: Color3)
	local blip = Instance.new("TextLabel")
	blip.AnchorPoint = Vector2.new(0.5, 0.5)
	blip.AutomaticSize = Enum.AutomaticSize.X
	blip.Size = UDim2.fromOffset(0, 14)
	blip.Position = UDim2.fromScale(0.5, 0.5)
	blip.BackgroundColor3 = Color3.fromRGB(16, 18, 24)
	blip.BackgroundTransparency = 0.12
	blip.TextColor3 = color
	blip.Font = Enum.Font.GothamBlack
	blip.TextSize = 7
	blip.Text = labelText
	blip.Visible = false
	blip.ZIndex = 16
	blip.Parent = radarOverlay
	addCorner(blip, 4)
	addStroke(blip, color, 1, 0.25)

	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 4)
	pad.PaddingRight = UDim.new(0, 4)
	pad.Parent = blip

	table.insert(mapLandmarks, {
		Name = name,
		ShortTag = labelText,
		Pos = pos,
		Color = color,
		Blip = blip,
	})
end

task.spawn(function()
	local function isPlayerOrVehicle(inst: Instance): boolean
		local curr: Instance? = inst
		while curr and curr ~= Workspace do
			if curr == carModel then
				return true
			end
			if curr:IsA("Model") then
				if curr:FindFirstChildOfClass("Humanoid") or curr:FindFirstChildWhichIsA("VehicleSeat", true) then
					return true
				end
				if curr.Name == "LocalCustomizationWorkshopBay" or curr.Name == "DealershipShowroomBay" then
					return true
				end
			end
			curr = curr.Parent
		end
		return false
	end

	local originPos = if driveSeat then driveSeat.Position else Vector3.zero
	local candidates: { { Part: BasePart, Score: number, IsRoad: boolean, IsGrass: boolean } } = {}

	for _, desc in ipairs(Workspace:GetDescendants()) do
		if desc:IsA("BasePart") and desc.Anchored and desc.Transparency < 0.85 then
			local lower = string.lower(desc.Name)
			if lower == "dealershipkiosk" then
				addLandmarkBlip("DEALERSHIP", "DEALERSHIP", desc.Position, WHITE_PURE)
			elseif lower == "customizationshop" then
				addLandmarkBlip("TUNING", "TUNING", desc.Position, GOLD_RPM)
			elseif string.sub(lower, 1, 9) == "jobspawn_" then
				local key = string.sub(lower, 10)
				local pretty = JOB_DISPLAY_NAMES[key]
					or string.upper(string.gsub(string.sub(desc.Name, 10), "_", " "))
				addLandmarkBlip(pretty, pretty, desc.Position, NAV_PILL_GREEN)
			end

			local maxHoriz = math.max(desc.Size.X, desc.Size.Z)
			if maxHoriz >= 3 and desc.Position.Y < 400 and desc.Position.Y > -100 then
				if not isPlayerOrVehicle(desc) then
					local mat = desc.Material
					local isRoad = mat == Enum.Material.Asphalt
						or mat == Enum.Material.Concrete
						or string.find(lower, "road", 1, true) ~= nil
						or string.find(lower, "street", 1, true) ~= nil
						or string.find(lower, "highway", 1, true) ~= nil
						or string.find(lower, "asphalt", 1, true) ~= nil
						or string.find(lower, "lane", 1, true) ~= nil
						or string.find(lower, "parking", 1, true) ~= nil
					local isGrass = mat == Enum.Material.Grass
						or mat == Enum.Material.LeafyGrass
						or mat == Enum.Material.Ground
						or string.find(lower, "grass", 1, true) ~= nil
						or string.find(lower, "baseplate", 1, true) ~= nil

					local dist = (Vector3.new(desc.Position.X, 0, desc.Position.Z) - Vector3.new(originPos.X, 0, originPos.Z)).Magnitude
					-- Prioritize nearby roads & buildings so local streets always appear
					local roadBonus = if isRoad then -250 else 0
					table.insert(candidates, {
						Part = desc,
						Score = dist + roadBonus,
						IsRoad = isRoad,
						IsGrass = isGrass,
					})
				end
			end
		end
	end

	table.sort(candidates, function(a, b)
		return a.Score < b.Score
	end)

	local maxParts = math.min(#candidates, 500)
	for i = 1, maxParts do
		if not minimapViewport.Parent then
			return
		end
		local item = candidates[i]
		local src = item.Part
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.Size = src.Size
		-- Lift roads slightly (+0.45 studs) so they never z-fight underneath a Baseplate or grass
		local yLift = if item.IsRoad then 0.45 elseif item.IsGrass then -0.15 else 0.15
		p.CFrame = src.CFrame + Vector3.new(0, yLift, 0)
		p.Material = Enum.Material.SmoothPlastic

		if item.IsRoad then
			p.Color = MAP_ROAD_GRAY
		elseif item.IsGrass then
			p.Color = MAP_LAND_GREEN
		else
			p.Color = src.Color:Lerp(Color3.fromRGB(115, 132, 154), 0.45)
		end
		p.Parent = minimapViewport
	end
end)

-- Top-left circular white compass ring
local compassRing = Instance.new("Frame")
compassRing.Size = UDim2.fromOffset(22, 22)
compassRing.Position = UDim2.fromOffset(8, 8)
compassRing.BackgroundColor3 = Color3.fromRGB(58, 92, 132)
compassRing.BackgroundTransparency = 0.25
compassRing.ZIndex = 16
compassRing.Parent = navPage
addCorner(compassRing, 99)
addStroke(compassRing, WHITE_PURE, 1.4, 0.1)

local compassArrow = Instance.new("TextLabel")
compassArrow.AnchorPoint = Vector2.new(0.5, 0.5)
compassArrow.Size = UDim2.fromOffset(16, 16)
compassArrow.Position = UDim2.fromScale(0.5, 0.5)
compassArrow.BackgroundTransparency = 1
compassArrow.Text = "▲"
compassArrow.TextColor3 = WHITE_PURE
compassArrow.Font = Enum.Font.GothamBold
compassArrow.TextSize = 9
compassArrow.ZIndex = 17
compassArrow.Parent = compassRing

-- Top-center road / zone title
local roadNameLabel = Instance.new("TextLabel")
roadNameLabel.Size = UDim2.fromOffset(124, 16)
roadNameLabel.Position = UDim2.fromOffset(36, 9)
roadNameLabel.BackgroundTransparency = 1
roadNameLabel.Text = "JG MOTORSPORTS BLVD"
roadNameLabel.TextColor3 = WHITE_PURE
roadNameLabel.Font = Enum.Font.GothamBold
roadNameLabel.TextSize = 8
roadNameLabel.TextTruncate = Enum.TextTruncate.AtEnd
roadNameLabel.ZIndex = 16
roadNameLabel.Parent = navPage

-- Top-right authentic white "SPEED LIMIT 40" road sign
local limitSign = Instance.new("Frame")
limitSign.Size = UDim2.fromOffset(24, 30)
limitSign.Position = UDim2.new(1, -30, 0, 7)
limitSign.BackgroundColor3 = WHITE_PURE
limitSign.BorderSizePixel = 0
limitSign.ZIndex = 16
limitSign.Parent = navPage
addCorner(limitSign, 3)
addStroke(limitSign, Color3.fromRGB(24, 26, 32), 1.2, 0.1)

local limitHdr = Instance.new("TextLabel")
limitHdr.Size = UDim2.new(1, 0, 0, 11)
limitHdr.Position = UDim2.fromOffset(0, 1)
limitHdr.BackgroundTransparency = 1
limitHdr.Text = "SPEED\nLIMIT"
limitHdr.TextColor3 = Color3.fromRGB(20, 22, 28)
limitHdr.Font = Enum.Font.GothamBlack
limitHdr.TextSize = 5
limitHdr.LineHeight = 0.9
limitHdr.ZIndex = 17
limitHdr.Parent = limitSign

local limitNum = Instance.new("TextLabel")
limitNum.Size = UDim2.new(1, 0, 0, 16)
limitNum.Position = UDim2.fromOffset(0, 12)
limitNum.BackgroundTransparency = 1
limitNum.Text = "40"
limitNum.TextColor3 = Color3.fromRGB(16, 18, 22)
limitNum.Font = Enum.Font.GothamBlack
limitNum.TextSize = 13
limitNum.ZIndex = 17
limitNum.Parent = limitSign

-- Center-bottom white navigation arrow
local navCarArrow = Instance.new("TextLabel")
navCarArrow.AnchorPoint = Vector2.new(0.5, 0.5)
navCarArrow.Size = UDim2.fromOffset(22, 22)
navCarArrow.Position = UDim2.new(0.5, 0, 0, 56)
navCarArrow.BackgroundTransparency = 1
navCarArrow.Text = "▲"
navCarArrow.TextColor3 = WHITE_PURE
navCarArrow.Font = Enum.Font.GothamBlack
navCarArrow.TextSize = 16
navCarArrow.ZIndex = 17
navCarArrow.Parent = navPage

-- Live Green GPS Route Line on the minimap (from car arrow to active destination)
local routeLine = Instance.new("Frame")
routeLine.Name = "GPSRouteLine"
routeLine.AnchorPoint = Vector2.new(0.5, 0.5)
routeLine.Size = UDim2.fromOffset(0, 3)
routeLine.Position = UDim2.fromOffset(102, 56)
routeLine.BackgroundColor3 = NAV_PILL_GREEN
routeLine.BorderSizePixel = 0
routeLine.Visible = false
routeLine.ZIndex = 16
routeLine.Parent = radarOverlay
addCorner(routeLine, 2)

-- Bottom-center interactive GPS Directions & Destination Scroller ("‹  ↑ 240ft • DEALERSHIP  ›")
local gpsBar = Instance.new("Frame")
gpsBar.AnchorPoint = Vector2.new(0.5, 0)
gpsBar.Size = UDim2.fromOffset(192, 18)
gpsBar.Position = UDim2.new(0.5, 0, 1, -21)
gpsBar.BackgroundTransparency = 1
gpsBar.ZIndex = 18
gpsBar.Parent = navPage

local gpsPrevBtn = Instance.new("TextButton")
gpsPrevBtn.Size = UDim2.fromOffset(18, 18)
gpsPrevBtn.Position = UDim2.fromOffset(0, 0)
gpsPrevBtn.BackgroundColor3 = Color3.fromRGB(58, 152, 88)
gpsPrevBtn.TextColor3 = WHITE_PURE
gpsPrevBtn.Font = Enum.Font.GothamBlack
gpsPrevBtn.TextSize = 12
gpsPrevBtn.Text = "‹"
gpsPrevBtn.ZIndex = 19
gpsPrevBtn.Parent = gpsBar
addCorner(gpsPrevBtn, 4)

local gpsPillBtn = Instance.new("TextButton")
gpsPillBtn.Size = UDim2.fromOffset(152, 18)
gpsPillBtn.Position = UDim2.fromOffset(20, 0)
gpsPillBtn.BackgroundColor3 = NAV_PILL_GREEN
gpsPillBtn.TextColor3 = Color3.fromRGB(12, 24, 16)
gpsPillBtn.Font = Enum.Font.GothamBlack
gpsPillBtn.TextSize = 8
gpsPillBtn.TextTruncate = Enum.TextTruncate.AtEnd
gpsPillBtn.Text = "DIRECTIONS: OFF  ›"
gpsPillBtn.ZIndex = 19
gpsPillBtn.Parent = gpsBar
addCorner(gpsPillBtn, 4)

local gpsNextBtn = Instance.new("TextButton")
gpsNextBtn.Size = UDim2.fromOffset(18, 18)
gpsNextBtn.Position = UDim2.new(1, -18, 0, 0)
gpsNextBtn.BackgroundColor3 = Color3.fromRGB(58, 152, 88)
gpsNextBtn.TextColor3 = WHITE_PURE
gpsNextBtn.Font = Enum.Font.GothamBlack
gpsNextBtn.TextSize = 12
gpsNextBtn.Text = "›"
gpsNextBtn.ZIndex = 19
gpsNextBtn.Parent = gpsBar
addCorner(gpsNextBtn, 4)

-- ---------------- PAGE 2: PERFORMANCE TELEMETRY ----------------
local telePage = Instance.new("Frame")
telePage.Size = UDim2.fromScale(1, 1)
telePage.BackgroundColor3 = Color3.fromRGB(18, 20, 26)
telePage.BorderSizePixel = 0
telePage.Visible = false
telePage.ZIndex = 14
telePage.Parent = screenFrame

local teleTitle = Instance.new("TextLabel")
teleTitle.Size = UDim2.new(1, -16, 0, 16)
teleTitle.Position = UDim2.fromOffset(8, 6)
teleTitle.BackgroundTransparency = 1
teleTitle.Text = "JG MOTORSPORTS  •  TELEMETRY"
teleTitle.TextColor3 = GOLD_RPM
teleTitle.Font = Enum.Font.GothamBold
teleTitle.TextSize = 8
teleTitle.ZIndex = 15
teleTitle.Parent = telePage

local teleRpmVal = Instance.new("TextLabel")
teleRpmVal.Size = UDim2.new(0.5, -10, 0, 28)
teleRpmVal.Position = UDim2.fromOffset(10, 24)
teleRpmVal.BackgroundTransparency = 1
teleRpmVal.TextXAlignment = Enum.TextXAlignment.Left
teleRpmVal.Text = "800 RPM"
teleRpmVal.TextColor3 = WHITE_PURE
teleRpmVal.Font = Enum.Font.GothamBlack
teleRpmVal.TextSize = 14
teleRpmVal.ZIndex = 15
teleRpmVal.Parent = telePage

local telePeakVal = Instance.new("TextLabel")
telePeakVal.Size = UDim2.new(0.5, -10, 0, 28)
telePeakVal.Position = UDim2.new(0.5, 0, 0, 24)
telePeakVal.BackgroundTransparency = 1
telePeakVal.TextXAlignment = Enum.TextXAlignment.Right
telePeakVal.Text = "TOP 0"
telePeakVal.TextColor3 = WHITE_SOFT
telePeakVal.Font = Enum.Font.GothamBold
telePeakVal.TextSize = 12
telePeakVal.ZIndex = 15
telePeakVal.Parent = telePage

local teleThrTrack = Instance.new("Frame")
teleThrTrack.Size = UDim2.new(1, -20, 0, 7)
teleThrTrack.Position = UDim2.fromOffset(10, 58)
teleThrTrack.BackgroundColor3 = Color3.fromRGB(32, 35, 44)
teleThrTrack.BorderSizePixel = 0
teleThrTrack.ZIndex = 15
teleThrTrack.Parent = telePage
addCorner(teleThrTrack, 4)

local teleThrFill = Instance.new("Frame")
teleThrFill.Size = UDim2.fromScale(0, 1)
teleThrFill.BackgroundColor3 = WHITE_PURE
teleThrFill.BorderSizePixel = 0
teleThrFill.ZIndex = 16
teleThrFill.Parent = teleThrTrack
addCorner(teleThrFill, 4)

local teleBrkTrack = Instance.new("Frame")
teleBrkTrack.Size = UDim2.new(1, -20, 0, 7)
teleBrkTrack.Position = UDim2.fromOffset(10, 72)
teleBrkTrack.BackgroundColor3 = Color3.fromRGB(32, 35, 44)
teleBrkTrack.BorderSizePixel = 0
teleBrkTrack.ZIndex = 15
teleBrkTrack.Parent = telePage
addCorner(teleBrkTrack, 4)

local teleBrkFill = Instance.new("Frame")
teleBrkFill.Size = UDim2.fromScale(0, 1)
teleBrkFill.BackgroundColor3 = CRIMSON_RED
teleBrkFill.BorderSizePixel = 0
teleBrkFill.ZIndex = 16
teleBrkFill.Parent = teleBrkTrack
addCorner(teleBrkFill, 4)

-- ---------------- PAGE 3: SETTINGS (MPH / KM/H + RESET TRIP) ----------------
local setPage = Instance.new("Frame")
setPage.Size = UDim2.fromScale(1, 1)
setPage.BackgroundColor3 = Color3.fromRGB(18, 20, 26)
setPage.BorderSizePixel = 0
setPage.Visible = false
setPage.ZIndex = 14
setPage.Parent = screenFrame

local setTitle = Instance.new("TextLabel")
setTitle.Size = UDim2.new(1, -16, 0, 16)
setTitle.Position = UDim2.fromOffset(8, 6)
setTitle.BackgroundTransparency = 1
setTitle.Text = "CLUSTER SETTINGS"
setTitle.TextColor3 = WHITE_SOFT
setTitle.Font = Enum.Font.GothamBold
setTitle.TextSize = 9
setTitle.ZIndex = 15
setTitle.Parent = setPage

local mphSetBtn = Instance.new("TextButton")
mphSetBtn.Size = UDim2.fromOffset(86, 26)
mphSetBtn.Position = UDim2.fromOffset(12, 26)
mphSetBtn.Font = Enum.Font.GothamBold
mphSetBtn.TextSize = 10
mphSetBtn.Text = "MPH"
mphSetBtn.ZIndex = 15
mphSetBtn.Parent = setPage
addCorner(mphSetBtn, 6)

local kmhSetBtn = Instance.new("TextButton")
kmhSetBtn.Size = UDim2.fromOffset(86, 26)
kmhSetBtn.Position = UDim2.fromOffset(106, 26)
kmhSetBtn.Font = Enum.Font.GothamBold
kmhSetBtn.TextSize = 10
kmhSetBtn.Text = "KM/H"
kmhSetBtn.ZIndex = 15
kmhSetBtn.Parent = setPage
addCorner(kmhSetBtn, 6)

local resetTripBtn = Instance.new("TextButton")
resetTripBtn.Size = UDim2.fromOffset(180, 24)
resetTripBtn.Position = UDim2.fromOffset(12, 60)
resetTripBtn.BackgroundColor3 = Color3.fromRGB(30, 34, 44)
resetTripBtn.TextColor3 = WHITE_SOFT
resetTripBtn.Font = Enum.Font.GothamBold
resetTripBtn.TextSize = 9
resetTripBtn.Text = "RESET TRIP ODOMETER"
resetTripBtn.ZIndex = 15
resetTripBtn.Parent = setPage
addCorner(resetTripBtn, 6)

-- Bottom Dashboard Icon Status Strip (6 subtle icons under the center screen)
local iconStrip = Instance.new("Frame")
iconStrip.Size = UDim2.fromOffset(188, 18)
iconStrip.Position = UDim2.fromOffset(12, 122)
iconStrip.BackgroundTransparency = 1
iconStrip.ZIndex = 14
iconStrip.Parent = centerArea

local iconLayout = Instance.new("UIListLayout")
iconLayout.FillDirection = Enum.FillDirection.Horizontal
iconLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
iconLayout.Padding = UDim.new(0, 10)
iconLayout.SortOrder = Enum.SortOrder.LayoutOrder
iconLayout.Parent = iconStrip

local function makeDashIcon(sym: string, order: number): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.LayoutOrder = order
	lbl.Size = UDim2.fromOffset(22, 18)
	lbl.BackgroundTransparency = 1
	lbl.Text = sym
	lbl.TextColor3 = Color3.fromRGB(68, 73, 84)
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 10
	lbl.ZIndex = 15
	lbl.Parent = iconStrip
	return lbl
end

local icLowBeam = makeDashIcon("☀", 1)
local icHighBeam = makeDashIcon("◎", 2)
local icTcs = makeDashIcon("TCS", 3)
local icAbs = makeDashIcon("ABS", 4)
local icPBrake = makeDashIcon("℗", 5)
local icFuel = makeDashIcon("⛽", 6)

-- ============================================================================
-- PAGE, GPS DESTINATION & UNIT INTERACTIONS
-- ============================================================================
local tripStuds = 0
local peakSpeed = 0
local selectedDestIndex = 0 -- 0 = OFF, 1..#mapLandmarks = active GPS destination
local worldBeacon: Part? = nil

local function clearWorldBeacon()
	if worldBeacon then
		worldBeacon:Destroy()
		worldBeacon = nil
	end
end

local function updateWorldBeacon()
	clearWorldBeacon()
	if selectedDestIndex <= 0 or selectedDestIndex > #mapLandmarks then
		gpsPillBtn.Text = "DIRECTIONS: OFF  ›"
		routeLine.Visible = false
		return
	end
	local dest = mapLandmarks[selectedDestIndex]
	local beam = Instance.new("Part")
	beam.Name = "LocalGPSWaypointBeacon"
	beam.Shape = Enum.PartType.Cylinder
	beam.Anchored = true
	beam.CanCollide = false
	beam.CastShadow = false
	beam.Size = Vector3.new(240, 5, 5)
	beam.CFrame = CFrame.new(dest.Pos + Vector3.new(0, 120, 0)) * CFrame.Angles(0, 0, math.rad(90))
	beam.Color = NAV_PILL_GREEN
	beam.Material = Enum.Material.Neon
	beam.Transparency = 0.65
	beam.Parent = Workspace
	worldBeacon = beam
end

local function cycleDestination(step: number)
	local count = #mapLandmarks
	if count == 0 then
		selectedDestIndex = 0
		gpsPillBtn.Text = "NO DESTINATIONS"
		return
	end
	selectedDestIndex += step
	if selectedDestIndex > count then
		selectedDestIndex = 0
	elseif selectedDestIndex < 0 then
		selectedDestIndex = count
	end
	updateWorldBeacon()
end

gpsPrevBtn.Activated:Connect(function()
	cycleDestination(-1)
end)

gpsNextBtn.Activated:Connect(function()
	cycleDestination(1)
end)

gpsPillBtn.Activated:Connect(function()
	cycleDestination(1)
end)

cluster.AncestryChanged:Connect(function(_, parent)
	if not parent then
		clearWorldBeacon()
	end
end)

local function refreshUnitUI()
	unitBtn.Text = if useKmh then "km/h" else "mph"
	mphSetBtn.BackgroundColor3 = if not useKmh then WHITE_PURE else Color3.fromRGB(30, 34, 44)
	mphSetBtn.TextColor3 = if not useKmh then Color3.fromRGB(16, 18, 22) else WHITE_SOFT
	kmhSetBtn.BackgroundColor3 = if useKmh then WHITE_PURE else Color3.fromRGB(30, 34, 44)
	kmhSetBtn.TextColor3 = if useKmh then Color3.fromRGB(16, 18, 22) else WHITE_SOFT
	if localPlayer then
		localPlayer:SetAttribute("JGGaugeUseKmh", useKmh)
	end
end

local function refreshPages()
	navPage.Visible = (activePage == 1)
	telePage.Visible = (activePage == 2)
	setPage.Visible = (activePage == 3)
	for i, dot in ipairs(pageDots) do
		dot.BackgroundColor3 = if i == activePage then WHITE_PURE else Color3.fromRGB(70, 74, 86)
	end
end

prevPageBtn.Activated:Connect(function()
	activePage = if activePage <= 1 then 3 else activePage - 1
	refreshPages()
end)

nextPageBtn.Activated:Connect(function()
	activePage = if activePage >= 3 then 1 else activePage + 1
	refreshPages()
end)

unitBtn.Activated:Connect(function()
	useKmh = not useKmh
	refreshUnitUI()
end)

mphSetBtn.Activated:Connect(function()
	useKmh = false
	refreshUnitUI()
end)

kmhSetBtn.Activated:Connect(function()
	useKmh = true
	refreshUnitUI()
end)

resetTripBtn.Activated:Connect(function()
	tripStuds = 0
	peakSpeed = 0
end)

refreshUnitUI()
refreshPages()

-- ============================================================================
-- LIVE RENDER LOOP
-- ============================================================================
local smoothedRpm = IDLE_RPM
local smoothedSpeed = 0

local function formatGear(g: number): string
	if g == 0 then
		return "N"
	elseif g < 0 then
		return "R"
	end
	return tostring(math.floor(g))
end

local renderConn: RBXScriptConnection? = nil
renderConn = RunService.RenderStepped:Connect(function(dt)
	if not cluster.Parent then
		clearWorldBeacon()
		if renderConn then
			renderConn:Disconnect()
			renderConn = nil
		end
		return
	end

	-- 1. Speed & Live Trip Odometer
	local rawStudsPerSec = if velocityVal then velocityVal.Value.Magnitude else 0
	tripStuds += rawStudsPerSec * dt

	local targetSpeed = if useKmh then rawStudsPerSec * 1.09728 else rawStudsPerSec * 0.681818
	smoothedSpeed += (targetSpeed - smoothedSpeed) * math.clamp(dt * 14, 0, 1)
	local displaySpeed = math.max(0, math.floor(smoothedSpeed + 0.5))
	if displaySpeed > peakSpeed then
		peakSpeed = displaySpeed
	end

	speedLabel.Text = tostring(displaySpeed)
	if useKmh then
		local km = tripStuds * 0.00028
		odoLabel.Text = string.format("%.1f km", km)
	else
		local mi = tripStuds * 0.000174
		odoLabel.Text = string.format("%.1f mi", mi)
	end

	-- Update Left White Speed Arc
	local speedPct = math.clamp(smoothedSpeed / (if useKmh then 320 else MAX_SPEED_DISPLAY), 0, 1)
	local speedLit = math.floor(speedPct * ARC_SEGMENTS + 0.5)
	for i = 1, ARC_SEGMENTS do
		speedArcSegs[i].BackgroundColor3 = if i <= speedLit then WHITE_PURE else TRACK_DARK
	end

	-- 2. RPM & Right Champagne-Gold Arc
	local rawRpm = if rpmVal then rpmVal.Value else IDLE_RPM
	smoothedRpm += (rawRpm - smoothedRpm) * math.clamp(dt * 18, 0, 1)
	local rpmPct = math.clamp(smoothedRpm / math.max(REDLINE_RPM, 1000), 0, 1)
	local rpmLit = math.floor(rpmPct * ARC_SEGMENTS + 0.5)
	local isRedline = rpmPct >= 0.92

	for i = 1, ARC_SEGMENTS do
		if i <= rpmLit then
			local segRatio = i / ARC_SEGMENTS
			rpmArcSegs[i].BackgroundColor3 = if segRatio >= 0.88 or isRedline then CRIMSON_RED else GOLD_RPM
		else
			rpmArcSegs[i].BackgroundColor3 = TRACK_DARK
		end
	end

	-- 3. Gear & Transmission Mode
	local g = if gearVal then gearVal.Value else 0
	local gStr = formatGear(g)
	gearLabel.Text = gStr
	gearLabel.TextColor3 = if gStr == "R" or isRedline then CRIMSON_RED else WHITE_PURE

	local rawMode = if transModeVal and transModeVal.Value ~= "" then string.upper(transModeVal.Value) else "AUTO"
	if string.find(rawMode, "MAN", 1, true) then
		transShortLabel.Text = "MT"
		modeFoot.Text = "MANUAL"
	elseif string.find(rawMode, "SEM", 1, true) then
		transShortLabel.Text = "SM"
		modeFoot.Text = "SEMI"
	else
		transShortLabel.Text = "AT"
		modeFoot.Text = "AUTO"
	end

	-- 4. Throttle / Brake Indicator Chevrons & Telemetry Bars
	local thr = if throttleVal then math.clamp(throttleVal.Value, 0, 1) else 0
	local brk = if brakeVal then math.clamp(brakeVal.Value, 0, 1) else 0
	upInd.TextColor3 = if thr > 0.08 then WHITE_PURE else GRAY_MUTED
	downInd.TextColor3 = if brk > 0.08 then CRIMSON_RED else GRAY_MUTED

	if activePage == 1 and driveSeat and driveSeat.Parent then
		-- Heading-up live top-down GPS camera directly above the car
		local carPos = driveSeat.Position
		local look = driveSeat.CFrame.LookVector
		local flatLook = Vector3.new(look.X, 0, look.Z)
		if flatLook.Magnitude < 0.001 then
			flatLook = Vector3.new(0, 0, -1)
		else
			flatLook = flatLook.Unit
		end

		-- Rotate compass ring arrow to point North relative to car heading
		local headingDeg = math.deg(math.atan2(flatLook.X, -flatLook.Z))
		compassArrow.Rotation = -headingDeg

		-- Dynamic GPS zoom: zooms out slightly at higher speeds like real car nav
		local camHeight = math.clamp(190 + smoothedSpeed * 1.4, 190, 380)
		local camPos = Vector3.new(carPos.X, carPos.Y + camHeight, carPos.Z)
		minimapCamera.CFrame = CFrame.lookAt(camPos, carPos, flatLook)

		-- Scroll & rotate the subtle 2D GPS grid accurately with car position & heading
		local pixelsPerStud = 92 / (2 * camHeight * math.tan(math.rad(16)))
		local rightVec = Vector3.new(-flatLook.Z, 0, flatLook.X)
		local shiftX = (carPos.X * pixelsPerStud) % GRID_SPACING
		local shiftZ = (carPos.Z * pixelsPerStud) % GRID_SPACING
		gridHolder.Rotation = -headingDeg
		gridHolder.Position = UDim2.new(0.5, -shiftX * 0.35, 0.5, shiftZ * 0.35)

		-- Project 2D landmark pins (DEALERSHIP, TUNING, Jobs) into heading-up screen space
		local nearestName = "JG MOTORSPORTS BLVD"
		local nearestDist = 160
		for idx, lm in ipairs(mapLandmarks) do
			local delta = Vector3.new(lm.Pos.X - carPos.X, 0, lm.Pos.Z - carPos.Z)
			local d = delta.Magnitude
			if d < nearestDist then
				nearestDist = d
				nearestName = lm.Name
			end

			local localRight = delta:Dot(rightVec)
			local localFwd = delta:Dot(flatLook)
			local px = 102 + localRight * pixelsPerStud
			local py = 56 - localFwd * pixelsPerStud

			local isSelected = (idx == selectedDestIndex)
			if isSelected then
				-- Clamp target marker to minimap edges so you always see the direction
				local cx = math.clamp(px, 16, 188)
				local cy = math.clamp(py, 16, 68)
				lm.Blip.Visible = true
				lm.Blip.Position = UDim2.fromOffset(cx, cy)

				-- Draw live green GPS route line from car arrow (102, 56) to target (cx, cy)
				local dx = cx - 102
				local dy = cy - 56
				local lineLen = math.sqrt(dx * dx + dy * dy)
				if lineLen > 6 then
					routeLine.Visible = true
					routeLine.Size = UDim2.fromOffset(lineLen, 3)
					routeLine.Position = UDim2.fromOffset(102 + dx * 0.5, 56 + dy * 0.5)
					routeLine.Rotation = math.deg(math.atan2(dy, dx))
				else
					routeLine.Visible = false
				end

				-- Compute live turn-by-turn arrow & distance
				if d <= 36 then
					gpsPillBtn.Text = string.format("✓ ARRIVED  •  %s", lm.Name)
					routeLine.Visible = false
				else
					local relAngleDeg = math.deg(math.atan2(localRight, localFwd))
					local dirArrow = "↑"
					if relAngleDeg >= 135 or relAngleDeg <= -135 then
						dirArrow = "↶"
					elseif relAngleDeg > 28 then
						dirArrow = "↱"
					elseif relAngleDeg < -28 then
						dirArrow = "↰"
					end
					local distText = if useKmh
						then string.format("%dm", math.floor(d * 0.28 + 0.5))
						else string.format("%dft", math.floor(d * 0.92 + 0.5))
					gpsPillBtn.Text = string.format("%s %s • %s", dirArrow, distText, lm.Name)
				end
			elseif px >= 10 and px <= 194 and py >= 10 and py <= 68 then
				lm.Blip.Visible = true
				lm.Blip.Position = UDim2.fromOffset(px, py)
			else
				lm.Blip.Visible = false
			end
		end

		if selectedDestIndex <= 0 or selectedDestIndex > #mapLandmarks then
			routeLine.Visible = false
			roadNameLabel.Text = nearestName
		else
			roadNameLabel.Text = "TO: " .. mapLandmarks[selectedDestIndex].Name
		end
	elseif activePage == 2 then
		teleRpmVal.Text = string.format("%d RPM", math.floor(smoothedRpm + 0.5))
		telePeakVal.Text = string.format("TOP %d %s", peakSpeed, if useKmh then "KM/H" else "MPH")
		teleThrFill.Size = UDim2.fromScale(thr, 1)
		teleBrkFill.Size = UDim2.fromScale(brk, 1)
	end

	-- 5. Bottom Dashboard Status Icons
	local pOn = if pBrakeVal then pBrakeVal.Value else false
	local tcsOn = if tcsActiveVal then tcsActiveVal.Value else false
	local absOn = if absActiveVal then absActiveVal.Value else false

	icLowBeam.TextColor3 = Color3.fromRGB(96, 206, 128)
	icHighBeam.TextColor3 = Color3.fromRGB(68, 73, 84)
	icTcs.TextColor3 = if tcsOn then GOLD_RPM else Color3.fromRGB(68, 73, 84)
	icAbs.TextColor3 = if absOn then GOLD_RPM else Color3.fromRGB(68, 73, 84)
	icPBrake.TextColor3 = if pOn then CRIMSON_RED else Color3.fromRGB(68, 73, 84)
	icFuel.TextColor3 = Color3.fromRGB(110, 118, 134)
end)
