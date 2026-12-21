-- Destination in Roblox Studio: StarterPlayer > StarterPlayerScripts > LocalScript named "DealershipClient"

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local DealershipConfig = require(ReplicatedStorage:WaitForChild("DealershipConfig"))
local remotesFolder = ReplicatedStorage:WaitForChild("DealershipRemotes")
local previewsFolder = ReplicatedStorage:WaitForChild("VehiclePreviews", 5)

local getPlayerDataRemote = remotesFolder:WaitForChild("GetPlayerData") :: RemoteFunction
local buyVehicleRemote = remotesFolder:WaitForChild("BuyVehicle") :: RemoteFunction
local sellVehicleRemote = remotesFolder:WaitForChild("SellVehicle") :: RemoteFunction
local spawnVehicleRemote = remotesFolder:WaitForChild("SpawnVehicle") :: RemoteFunction
local despawnVehicleRemote = remotesFolder:WaitForChild("DespawnVehicle") :: RemoteFunction
local openDealershipEvent = remotesFolder:WaitForChild("OpenDealership") :: RemoteEvent

-- Synced player state
local currentCash = 0
local ownedSet: { [string]: boolean } = {}
local vehicleColors: { [string]: Color3 } = {}
local vehicleFinishes: { [string]: string } = {}
local activeVehicleId: string? = nil
local isBusy = false
local activeKioskPart: BasePart? = nil
local MAX_KIOSK_DISTANCE = 10

-- Dealership filter & sort state
local selectedCategory = "All"
local searchQuery = ""
local showOwned = true
local sortMode = 1 -- 1 = Price Low to High, 2 = Price High to Low, 3 = Name A to Z
local SORT_LABELS = { "Price: Low to High", "Price: High to Low", "Name: A to Z" }

local function formatCash(amount: number): string
	local formatted = tostring(math.floor(amount))
	while true do
		local updated, count = string.gsub(formatted, "^(-?%d+)(%d%d%d)", "%1,%2")
		formatted = updated
		if count == 0 then
			break
		end
	end
	return "$" .. formatted
end

local function addCorner(parent: Instance, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

local function addStroke(parent: Instance, color: Color3, thickness: number, transparency: number?)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.Transparency = transparency or 0
	stroke.Parent = parent
	return stroke
end

local function addGradient(parent: Instance, topColor: Color3, bottomColor: Color3, rotation: number?)
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, topColor),
		ColorSequenceKeypoint.new(1, bottomColor),
	})
	grad.Rotation = rotation or 90
	grad.Parent = parent
	return grad
end

-- Creates a lightweight 3D preview model if no custom model exists in ReplicatedStorage > VehiclePreviews
local function createStylizedPreviewCar(color: Color3): Model
	local model = Instance.new("Model")
	local body = Instance.new("Part")
	body.Size = Vector3.new(5.6, 1.5, 11.5)
	body.Color = color
	body.Material = Enum.Material.SmoothPlastic
	body.Anchored = true
	body.CFrame = CFrame.new(0, 1.2, 0)
	body.Parent = model

	local cabin = Instance.new("Part")
	cabin.Size = Vector3.new(4.8, 1.6, 5.2)
	cabin.Color = Color3.fromRGB(22, 26, 34)
	cabin.Material = Enum.Material.Glass
	cabin.Transparency = 0.25
	cabin.Anchored = true
	cabin.CFrame = CFrame.new(0, 2.5, 0.5)
	cabin.Parent = model

	local wheelOffsets = {
		Vector3.new(-2.8, 0.85, -3.5),
		Vector3.new(2.8, 0.85, -3.5),
		Vector3.new(-2.8, 0.85, 3.5),
		Vector3.new(2.8, 0.85, 3.5),
	}
	for _, offset in ipairs(wheelOffsets) do
		local wheel = Instance.new("Part")
		wheel.Shape = Enum.PartType.Cylinder
		wheel.Size = Vector3.new(1.1, 2.2, 2.2)
		wheel.Color = Color3.fromRGB(24, 24, 28)
		wheel.Material = Enum.Material.SmoothPlastic
		wheel.Anchored = true
		wheel.CFrame = CFrame.new(offset) * CFrame.Angles(0, 0, math.rad(90))
		wheel.Parent = model
	end

	model.PrimaryPart = body
	return model
end

-- Populates a ViewportFrame with a 3/4 angled showroom shot of the vehicle
local function populateVehicleViewport(viewport: ViewportFrame, vehicleData, overrideColor: Color3?, overrideFinish: string?)
	viewport:ClearAllChildren()
	viewport.BackgroundTransparency = 1
	viewport.Ambient = Color3.fromRGB(200, 200, 210)
	viewport.LightColor = Color3.fromRGB(255, 255, 255)
	viewport.LightDirection = Vector3.new(-1, -1, -1)

	local worldModel = Instance.new("WorldModel")
	worldModel.Parent = viewport

	local folder = previewsFolder or ReplicatedStorage:FindFirstChild("VehiclePreviews")
	local template = folder and folder:FindFirstChild(vehicleData.ModelName)
	local model: Model
	if template and template:IsA("Model") then
		model = template:Clone()
	else
		model = createStylizedPreviewCar(overrideColor or vehicleData.Color)
	end
	if overrideColor or overrideFinish then
		DealershipConfig.ApplyPaintToModel(model, overrideColor or vehicleData.Color, overrideFinish or "Gloss")
	end
	model.Parent = worldModel

	local bboxCF, bboxSize = model:GetBoundingBox()
	local maxDim = math.max(bboxSize.X, bboxSize.Y, bboxSize.Z, 4)
	local distance = maxDim * 1.15

	-- Detect the car's true forward direction from its geometry + VehicleSeat so every car faces the same way
	local forward = DealershipConfig.GetCarForward(model)
	local right = forward:Cross(Vector3.yAxis).Unit

	local camOffset = right * (distance * 0.72) + Vector3.yAxis * (distance * 0.36) + forward * (distance * 0.82)
	if type(vehicleData.PreviewYaw) == "number" and vehicleData.PreviewYaw ~= 0 then
		camOffset = (CFrame.Angles(0, math.rad(vehicleData.PreviewYaw), 0):VectorToWorldSpace(camOffset))
	end

	local camera = Instance.new("Camera")
	camera.FieldOfView = 38
	camera.CFrame = CFrame.lookAt(bboxCF.Position + camOffset, bboxCF.Position - Vector3.new(0, bboxSize.Y * 0.08, 0))
	camera.Parent = viewport
	viewport.CurrentCamera = camera
end

-- Build ScreenGui
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "DealershipGui"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.DisplayOrder = 100
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Global
screenGui.Parent = playerGui

-- ============================================================================
-- FOCUS MODE: hide every other HUD while browsing the Showroom / Dealership
-- (Cash HUD, MY GARAGE, JOB SELECTOR, job bar, gauge cluster, etc. come back on exit)
-- ============================================================================
local focusHiddenGuis: { ScreenGui } = {}
local focusModeActive = false
local focusGuiAddedConn: RBXScriptConnection? = nil

-- Own-GUI HUD pieces (cash HUD, etc.) that should also hide during Showroom mode
local focusOwnHudParts: { GuiObject } = {}
local focusOwnHudWasVisible: { [GuiObject]: boolean } = {}

local PROTECTED_FOCUS_GUIS = {
	DealershipGui = true,
	JGMainMenuGui = true,
	CustomizationWorkshopUI = true,
	-- JGAdminGui is intentionally NOT protected: the admin panel hides
	-- while the showroom is open and returns when it closes.
}

local function enterFocusMode()
	if focusModeActive then
		return
	end
	focusModeActive = true
	focusHiddenGuis = {}
	focusOwnHudWasVisible = {}

	for _, part in ipairs(focusOwnHudParts) do
		if part and part.Parent then
			focusOwnHudWasVisible[part] = part.Visible
			part.Visible = false
		end
	end

	for _, child in ipairs(playerGui:GetChildren()) do
		if
			child:IsA("ScreenGui")
			and child ~= screenGui
			and not PROTECTED_FOCUS_GUIS[child.Name]
			and child.Enabled
		then
			child.Enabled = false
			table.insert(focusHiddenGuis, child)
		end
	end

	if focusGuiAddedConn then
		focusGuiAddedConn:Disconnect()
	end
	focusGuiAddedConn = playerGui.ChildAdded:Connect(function(child)
		if
			focusModeActive
			and child:IsA("ScreenGui")
			and child ~= screenGui
			and not PROTECTED_FOCUS_GUIS[child.Name]
			and child.Enabled
		then
			child.Enabled = false
			table.insert(focusHiddenGuis, child)
		end
	end)
end

local function exitFocusMode()
	if not focusModeActive then
		return
	end
	focusModeActive = false
	if focusGuiAddedConn then
		focusGuiAddedConn:Disconnect()
		focusGuiAddedConn = nil
	end
	for _, g in ipairs(focusHiddenGuis) do
		if g and g.Parent then
			g.Enabled = true
		end
	end
	table.clear(focusHiddenGuis)

	for part, wasVisible in pairs(focusOwnHudWasVisible) do
		if part and part.Parent then
			part.Visible = wasVisible
		end
	end
	table.clear(focusOwnHudWasVisible)
end

-- Toast Notification Banner
local toastLabel = Instance.new("TextLabel")
toastLabel.Name = "Toast"
toastLabel.Size = UDim2.fromOffset(360, 40)
toastLabel.Position = UDim2.new(0.5, -180, 0, -60)
toastLabel.BackgroundColor3 = Color3.fromRGB(20, 20, 24)
toastLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
toastLabel.Font = Enum.Font.GothamSemibold
toastLabel.TextSize = 14
toastLabel.Text = ""
toastLabel.Visible = false
toastLabel.ZIndex = 50
toastLabel.Parent = screenGui
addCorner(toastLabel, 10)
addStroke(toastLabel, Color3.fromRGB(100, 116, 139), 1)

local toastToken = 0
local function showToast(message: string, isSuccess: boolean)
	toastToken += 1
	local myToken = toastToken
	toastLabel.Text = message
	toastLabel.BackgroundColor3 = if isSuccess
		then Color3.fromRGB(20, 83, 45)
		else Color3.fromRGB(153, 27, 27)
	toastLabel.Visible = true
	toastLabel.Position = UDim2.new(0.5, -180, 0, -60)

	TweenService:Create(
		toastLabel,
		TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Position = UDim2.new(0.5, -180, 0, 18) }
	):Play()

	task.delay(2.5, function()
		if toastToken ~= myToken then
			return
		end
		local hideTween = TweenService:Create(
			toastLabel,
			TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{ Position = UDim2.new(0.5, -180, 0, -60) }
		)
		hideTween:Play()
		hideTween.Completed:Connect(function()
			if toastToken == myToken then
				toastLabel.Visible = false
			end
		end)
	end)
end

-- ============================================================================
-- 1. SIDE "GARAGE" BUTTON & LUXURY GARAGE WINDOW
-- ============================================================================
local selectedGarageCategory = "ALL"
local selectedGarageVehicleId: string? = nil

local GOLD_ACCENT = Color3.fromRGB(232, 235, 244)
local GOLD_BRIGHT = Color3.fromRGB(255, 255, 255)
local OBSIDIAN_TOP = Color3.fromRGB(20, 22, 28)
local OBSIDIAN_BOT = Color3.fromRGB(10, 11, 15)
local CARD_TOP = Color3.fromRGB(26, 28, 36)
local CARD_BOT = Color3.fromRGB(13, 14, 19)

local spawnCarsToggle = Instance.new("TextButton")
spawnCarsToggle.Name = "SpawnCarsButton"
spawnCarsToggle.Size = UDim2.fromOffset(152, 44)
spawnCarsToggle.Position = UDim2.new(0, 18, 0.5, -22)
spawnCarsToggle.BackgroundColor3 = Color3.fromRGB(16, 18, 24)
spawnCarsToggle.BackgroundTransparency = 0.04
spawnCarsToggle.TextColor3 = Color3.fromRGB(255, 255, 255)
spawnCarsToggle.Font = Enum.Font.GothamBold
spawnCarsToggle.TextSize = 13
spawnCarsToggle.Text = "MY GARAGE"
spawnCarsToggle.ZIndex = 15
spawnCarsToggle.Parent = screenGui
addCorner(spawnCarsToggle, 10)
local garageBtnStroke = addStroke(spawnCarsToggle, GOLD_ACCENT, 1.4, 0.25)
garageBtnStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
table.insert(focusOwnHudParts, spawnCarsToggle)

-- Bottom-Right Premium Cash HUD
local hudCashFrame = Instance.new("Frame")
hudCashFrame.Name = "PremiumCashHUD"
hudCashFrame.Size = UDim2.fromOffset(214, 58)
hudCashFrame.Position = UDim2.new(1, -234, 1, -76)
hudCashFrame.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
hudCashFrame.BackgroundTransparency = 0.04
hudCashFrame.ClipsDescendants = true
hudCashFrame.ZIndex = 15
hudCashFrame.Parent = screenGui
addCorner(hudCashFrame, 12)
addGradient(hudCashFrame, OBSIDIAN_TOP, OBSIDIAN_BOT, 135)
addStroke(hudCashFrame, GOLD_ACCENT, 1.2, 0.38)

local hudCashTopAccent = Instance.new("Frame")
hudCashTopAccent.Size = UDim2.new(1, 0, 0, 2)
hudCashTopAccent.Position = UDim2.fromOffset(0, 0)
hudCashTopAccent.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
hudCashTopAccent.BorderSizePixel = 0
hudCashTopAccent.ZIndex = 16
hudCashTopAccent.Parent = hudCashFrame
addGradient(hudCashTopAccent, Color3.fromRGB(165, 172, 186), GOLD_BRIGHT, 0)

local hudCashDot = Instance.new("Frame")
hudCashDot.Size = UDim2.fromOffset(7, 7)
hudCashDot.Position = UDim2.fromOffset(14, 13)
hudCashDot.BackgroundColor3 = Color3.fromRGB(78, 224, 152)
hudCashDot.BorderSizePixel = 0
hudCashDot.ZIndex = 16
hudCashDot.Parent = hudCashFrame
addCorner(hudCashDot, 99)
table.insert(focusOwnHudParts, hudCashFrame)

local hudCashCaption = Instance.new("TextLabel")
hudCashCaption.Size = UDim2.new(1, -36, 0, 14)
hudCashCaption.Position = UDim2.fromOffset(26, 9)
hudCashCaption.BackgroundTransparency = 1
hudCashCaption.TextXAlignment = Enum.TextXAlignment.Left
hudCashCaption.Text = "CASH BALANCE"
hudCashCaption.TextColor3 = Color3.fromRGB(165, 170, 184)
hudCashCaption.Font = Enum.Font.GothamBold
hudCashCaption.TextSize = 9
hudCashCaption.ZIndex = 16
hudCashCaption.Parent = hudCashFrame

local hudCashLabel = Instance.new("TextLabel")
hudCashLabel.Name = "CashValue"
hudCashLabel.Size = UDim2.new(1, -28, 0, 28)
hudCashLabel.Position = UDim2.fromOffset(14, 24)
hudCashLabel.BackgroundTransparency = 1
hudCashLabel.TextXAlignment = Enum.TextXAlignment.Left
hudCashLabel.TextTruncate = Enum.TextTruncate.AtEnd
hudCashLabel.Text = "$0"
hudCashLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
hudCashLabel.Font = Enum.Font.GothamBold
hudCashLabel.TextSize = 21
hudCashLabel.ZIndex = 16
hudCashLabel.Parent = hudCashFrame

local garageFrame = Instance.new("Frame")
garageFrame.Name = "SpawnCarsWindow"
garageFrame.Size = UDim2.fromOffset(856, 520)
garageFrame.Position = UDim2.new(0.5, -428, 0.5, -260)
garageFrame.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
garageFrame.ClipsDescendants = true
garageFrame.Active = true
garageFrame.Visible = false
garageFrame.Parent = screenGui
addCorner(garageFrame, 14)
addGradient(garageFrame, OBSIDIAN_TOP, OBSIDIAN_BOT, 135)
addStroke(garageFrame, GOLD_ACCENT, 1.3, 0.45)

-- Champagne-gold luxury top trim line
local garageTopAccent = Instance.new("Frame")
garageTopAccent.Size = UDim2.new(1, 0, 0, 2)
garageTopAccent.Position = UDim2.fromOffset(0, 0)
garageTopAccent.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
garageTopAccent.BorderSizePixel = 0
garageTopAccent.ZIndex = 12
garageTopAccent.Parent = garageFrame
addGradient(garageTopAccent, Color3.fromRGB(165, 172, 186), GOLD_BRIGHT, 0)

-- Left GARAGE Sidebar
local garageSidebar = Instance.new("Frame")
garageSidebar.Name = "GarageSidebar"
garageSidebar.Size = UDim2.new(0, 186, 1, 0)
garageSidebar.Position = UDim2.fromOffset(0, 0)
garageSidebar.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
garageSidebar.BorderSizePixel = 0
garageSidebar.Parent = garageFrame
addGradient(garageSidebar, Color3.fromRGB(15, 16, 22), Color3.fromRGB(8, 9, 13), 90)

-- Subtle vertical hairline divider between sidebar & grid
local garageDivider = Instance.new("Frame")
garageDivider.Size = UDim2.new(0, 1, 1, -24)
garageDivider.Position = UDim2.fromOffset(186, 12)
garageDivider.BackgroundColor3 = GOLD_ACCENT
garageDivider.BackgroundTransparency = 0.78
garageDivider.BorderSizePixel = 0
garageDivider.ZIndex = 6
garageDivider.Parent = garageFrame

local garageTitle = Instance.new("TextLabel")
garageTitle.Size = UDim2.new(1, -20, 0, 28)
garageTitle.Position = UDim2.fromOffset(10, 16)
garageTitle.BackgroundTransparency = 1
garageTitle.Text = "GARAGE"
garageTitle.TextColor3 = Color3.fromRGB(246, 244, 239)
garageTitle.Font = Enum.Font.GothamBold
garageTitle.TextSize = 20
garageTitle.Parent = garageSidebar

local garageSubtitle = Instance.new("TextLabel")
garageSubtitle.Size = UDim2.new(1, -20, 0, 14)
garageSubtitle.Position = UDim2.fromOffset(10, 42)
garageSubtitle.BackgroundTransparency = 1
garageSubtitle.Text = "PRIVATE COLLECTION"
garageSubtitle.TextColor3 = GOLD_ACCENT
garageSubtitle.Font = Enum.Font.GothamBold
garageSubtitle.TextSize = 9
garageSubtitle.Parent = garageSidebar

local garageCategoryList = Instance.new("ScrollingFrame")
garageCategoryList.Name = "CategoryList"
garageCategoryList.Size = UDim2.new(1, -24, 1, -178)
garageCategoryList.Position = UDim2.fromOffset(12, 68)
garageCategoryList.BackgroundTransparency = 1
garageCategoryList.BorderSizePixel = 0
garageCategoryList.ScrollBarThickness = 3
garageCategoryList.ScrollBarImageColor3 = GOLD_ACCENT
garageCategoryList.AutomaticCanvasSize = Enum.AutomaticSize.Y
garageCategoryList.CanvasSize = UDim2.fromOffset(0, 0)
garageCategoryList.Parent = garageSidebar

local garageCategoryLayout = Instance.new("UIListLayout")
garageCategoryLayout.Padding = UDim.new(0, 7)
garageCategoryLayout.SortOrder = Enum.SortOrder.LayoutOrder
garageCategoryLayout.Parent = garageCategoryList

local despawnButton = Instance.new("TextButton")
despawnButton.Size = UDim2.new(1, -24, 0, 32)
despawnButton.Position = UDim2.new(0, 12, 1, -100)
despawnButton.BackgroundColor3 = Color3.fromRGB(30, 32, 42)
despawnButton.TextColor3 = Color3.fromRGB(235, 235, 240)
despawnButton.Font = Enum.Font.GothamBold
despawnButton.TextSize = 11
despawnButton.Text = "DESPAWN ACTIVE"
despawnButton.Visible = false
despawnButton.Parent = garageSidebar
addCorner(despawnButton, 7)
addStroke(despawnButton, Color3.fromRGB(85, 90, 110), 1, 0.35)

local garageCountCaption = Instance.new("TextLabel")
garageCountCaption.Size = UDim2.new(1, -20, 0, 14)
garageCountCaption.Position = UDim2.new(0, 10, 1, -56)
garageCountCaption.BackgroundTransparency = 1
garageCountCaption.Text = "OWNED VEHICLES"
garageCountCaption.TextColor3 = Color3.fromRGB(140, 144, 158)
garageCountCaption.Font = Enum.Font.GothamBold
garageCountCaption.TextSize = 9
garageCountCaption.Parent = garageSidebar

local garageCountLabel = Instance.new("TextLabel")
garageCountLabel.Name = "OwnedCountLabel"
garageCountLabel.Size = UDim2.new(1, -20, 0, 30)
garageCountLabel.Position = UDim2.new(0, 10, 1, -40)
garageCountLabel.BackgroundTransparency = 1
garageCountLabel.Text = "0/6"
garageCountLabel.TextColor3 = GOLD_BRIGHT
garageCountLabel.Font = Enum.Font.GothamBold
garageCountLabel.TextSize = 22
garageCountLabel.Parent = garageSidebar

-- Top-right Close (X) Button
local garageCloseButton = Instance.new("TextButton")
garageCloseButton.Size = UDim2.fromOffset(32, 32)
garageCloseButton.Position = UDim2.new(1, -44, 0, 12)
garageCloseButton.BackgroundColor3 = Color3.fromRGB(28, 22, 26)
garageCloseButton.TextColor3 = Color3.fromRGB(235, 195, 195)
garageCloseButton.Font = Enum.Font.GothamBold
garageCloseButton.TextSize = 14
garageCloseButton.Text = "X"
garageCloseButton.ZIndex = 10
garageCloseButton.Parent = garageFrame
addCorner(garageCloseButton, 8)
addStroke(garageCloseButton, Color3.fromRGB(165, 52, 62), 1, 0.35)

-- Right Car Grid (3 columns of luxury obsidian car cards)
local garageScroll = Instance.new("ScrollingFrame")
garageScroll.Name = "GarageGrid"
garageScroll.Size = UDim2.new(1, -210, 1, -64)
garageScroll.Position = UDim2.fromOffset(198, 50)
garageScroll.BackgroundTransparency = 1
garageScroll.BorderSizePixel = 0
garageScroll.ScrollBarThickness = 4
garageScroll.ScrollBarImageColor3 = GOLD_ACCENT
garageScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
garageScroll.CanvasSize = UDim2.fromOffset(0, 0)
garageScroll.Parent = garageFrame

local garageLayout = Instance.new("UIGridLayout")
garageLayout.CellSize = UDim2.fromOffset(204, 150)
garageLayout.CellPadding = UDim2.fromOffset(11, 11)
garageLayout.SortOrder = Enum.SortOrder.LayoutOrder
garageLayout.Parent = garageScroll

local emptyGarageLabel = Instance.new("TextLabel")
emptyGarageLabel.Size = UDim2.new(1, -210, 0, 80)
emptyGarageLabel.Position = UDim2.fromOffset(198, 210)
emptyGarageLabel.BackgroundTransparency = 1
emptyGarageLabel.Text = "No vehicles in this category yet.\nPress E at the Dealership kiosk to acquire one."
emptyGarageLabel.TextColor3 = Color3.fromRGB(154, 158, 170)
emptyGarageLabel.Font = Enum.Font.GothamMedium
emptyGarageLabel.TextSize = 14
emptyGarageLabel.TextWrapped = true
emptyGarageLabel.Visible = false
emptyGarageLabel.Parent = garageFrame

-- ============================================================================
-- 2. FULL-SCREEN LUXURY DEALERSHIP UI
-- ============================================================================
local dealershipRoot = Instance.new("Frame")
dealershipRoot.Name = "DealershipRoot"
dealershipRoot.Size = UDim2.fromScale(1, 1)
dealershipRoot.BackgroundColor3 = Color3.fromRGB(5, 6, 9)
dealershipRoot.BackgroundTransparency = 0.28
dealershipRoot.Visible = false
dealershipRoot.Parent = screenGui

-- Floating Top Bar
local topBar = Instance.new("Frame")
topBar.Name = "TopBar"
topBar.Size = UDim2.new(1, -160, 0, 46)
topBar.Position = UDim2.fromOffset(80, 52)
topBar.BackgroundTransparency = 1
topBar.Parent = dealershipRoot

-- Cash Pill (Top-Left)
local dealershipCashLabel = Instance.new("TextLabel")
dealershipCashLabel.Name = "CashPill"
dealershipCashLabel.Size = UDim2.fromOffset(204, 44)
dealershipCashLabel.Position = UDim2.fromOffset(0, 0)
dealershipCashLabel.BackgroundColor3 = Color3.fromRGB(16, 18, 24)
dealershipCashLabel.BackgroundTransparency = 0.04
dealershipCashLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
dealershipCashLabel.Font = Enum.Font.GothamBold
dealershipCashLabel.TextSize = 18
dealershipCashLabel.Text = "$0"
dealershipCashLabel.Parent = topBar
addCorner(dealershipCashLabel, 10)
addStroke(dealershipCashLabel, GOLD_ACCENT, 1.2, 0.45)

-- Search Box (Top-Center)
local searchContainer = Instance.new("Frame")
searchContainer.Size = UDim2.new(0, 360, 0, 44)
searchContainer.Position = UDim2.new(0.5, -180, 0, 0)
searchContainer.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
searchContainer.BackgroundTransparency = 0.04
searchContainer.Parent = topBar
addCorner(searchContainer, 10)
addGradient(searchContainer, OBSIDIAN_TOP, OBSIDIAN_BOT, 90)
addStroke(searchContainer, GOLD_ACCENT, 1.1, 0.55)

local searchBox = Instance.new("TextBox")
searchBox.Size = UDim2.new(1, -28, 1, 0)
searchBox.Position = UDim2.fromOffset(16, 0)
searchBox.BackgroundTransparency = 1
searchBox.PlaceholderText = "Search exclusive collection..."
searchBox.PlaceholderColor3 = Color3.fromRGB(130, 134, 148)
searchBox.Text = ""
searchBox.TextColor3 = Color3.fromRGB(246, 244, 239)
searchBox.TextXAlignment = Enum.TextXAlignment.Left
searchBox.Font = Enum.Font.GothamMedium
searchBox.TextSize = 14
searchBox.ClearTextOnFocus = false
searchBox.Parent = searchContainer

-- Refined Crimson CLOSE Button (Top-Right)
local dealershipCloseButton = Instance.new("TextButton")
dealershipCloseButton.Name = "CloseButton"
dealershipCloseButton.Size = UDim2.fromOffset(122, 44)
dealershipCloseButton.Position = UDim2.new(1, -122, 0, 0)
dealershipCloseButton.BackgroundColor3 = Color3.fromRGB(132, 24, 34)
dealershipCloseButton.TextColor3 = Color3.fromRGB(255, 242, 242)
dealershipCloseButton.Font = Enum.Font.GothamBold
dealershipCloseButton.TextSize = 14
dealershipCloseButton.Text = "CLOSE"
dealershipCloseButton.Parent = topBar
addCorner(dealershipCloseButton, 10)
addStroke(dealershipCloseButton, Color3.fromRGB(220, 88, 98), 1.1, 0.45)

-- Left Vertical Category Sidebar
local sidebar = Instance.new("Frame")
sidebar.Name = "CategorySidebar"
sidebar.Size = UDim2.new(0, 88, 1, -160)
sidebar.Position = UDim2.fromOffset(80, 112)
sidebar.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
sidebar.BackgroundTransparency = 0.04
sidebar.ClipsDescendants = true
sidebar.Parent = dealershipRoot
addCorner(sidebar, 12)
addGradient(sidebar, OBSIDIAN_TOP, OBSIDIAN_BOT, 90)
addStroke(sidebar, GOLD_ACCENT, 1.1, 0.55)

local sidebarLayout = Instance.new("UIListLayout")
sidebarLayout.Padding = UDim.new(0, 7)
sidebarLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
sidebarLayout.SortOrder = Enum.SortOrder.LayoutOrder
sidebarLayout.Parent = sidebar

local sidebarPadding = Instance.new("UIPadding")
sidebarPadding.PaddingTop = UDim.new(0, 12)
sidebarPadding.Parent = sidebar

-- Main Content Panel (Right of Sidebar)
local mainPanel = Instance.new("Frame")
mainPanel.Name = "MainPanel"
mainPanel.Size = UDim2.new(1, -258, 1, -160)
mainPanel.Position = UDim2.fromOffset(178, 112)
mainPanel.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
mainPanel.BackgroundTransparency = 0.04
mainPanel.ClipsDescendants = true
mainPanel.Parent = dealershipRoot
addCorner(mainPanel, 12)
addGradient(mainPanel, OBSIDIAN_TOP, OBSIDIAN_BOT, 135)
addStroke(mainPanel, GOLD_ACCENT, 1.2, 0.48)

-- Champagne-gold top trim line on Dealership Main Panel
local mainTopAccent = Instance.new("Frame")
mainTopAccent.Size = UDim2.new(1, 0, 0, 2)
mainTopAccent.Position = UDim2.fromOffset(0, 0)
mainTopAccent.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
mainTopAccent.BorderSizePixel = 0
mainTopAccent.ZIndex = 10
mainTopAccent.Parent = mainPanel
addGradient(mainTopAccent, Color3.fromRGB(165, 172, 186), GOLD_BRIGHT, 0)

-- Sub-Header inside Main Panel (Brand Subtitle + Category Title + Show owned + Sort)
local subHeader = Instance.new("Frame")
subHeader.Size = UDim2.new(1, -32, 0, 56)
subHeader.Position = UDim2.fromOffset(16, 10)
subHeader.BackgroundTransparency = 1
subHeader.Parent = mainPanel

local dealershipBrandLabel = Instance.new("TextLabel")
dealershipBrandLabel.Size = UDim2.new(0, 260, 0, 14)
dealershipBrandLabel.Position = UDim2.fromOffset(4, 6)
dealershipBrandLabel.BackgroundTransparency = 1
dealershipBrandLabel.TextXAlignment = Enum.TextXAlignment.Left
dealershipBrandLabel.Text = "EXCLUSIVE MOTORING"
dealershipBrandLabel.TextColor3 = GOLD_ACCENT
dealershipBrandLabel.Font = Enum.Font.GothamBold
dealershipBrandLabel.TextSize = 10
dealershipBrandLabel.Parent = subHeader

local categoryHeading = Instance.new("TextLabel")
categoryHeading.Size = UDim2.new(0, 260, 0, 28)
categoryHeading.Position = UDim2.fromOffset(4, 20)
categoryHeading.BackgroundTransparency = 1
categoryHeading.TextXAlignment = Enum.TextXAlignment.Left
categoryHeading.Text = "All"
categoryHeading.TextColor3 = Color3.fromRGB(246, 244, 239)
categoryHeading.Font = Enum.Font.GothamBold
categoryHeading.TextSize = 21
categoryHeading.Parent = subHeader

-- Subtle hairline divider below Sub-Header
local subHeaderDivider = Instance.new("Frame")
subHeaderDivider.Size = UDim2.new(1, 0, 0, 1)
subHeaderDivider.Position = UDim2.new(0, 0, 1, -1)
subHeaderDivider.BackgroundColor3 = GOLD_ACCENT
subHeaderDivider.BackgroundTransparency = 0.8
subHeaderDivider.BorderSizePixel = 0
subHeaderDivider.Parent = subHeader

-- Sort Dropdown Button (Top-Right of Sub-Header)
local sortButton = Instance.new("TextButton")
sortButton.Size = UDim2.fromOffset(178, 36)
sortButton.Position = UDim2.new(1, -178, 0.5, -18)
sortButton.BackgroundColor3 = Color3.fromRGB(26, 28, 36)
sortButton.TextColor3 = Color3.fromRGB(240, 238, 232)
sortButton.Font = Enum.Font.GothamSemibold
sortButton.TextSize = 12
sortButton.Text = SORT_LABELS[sortMode]
sortButton.Parent = subHeader
addCorner(sortButton, 8)
addStroke(sortButton, GOLD_ACCENT, 1, 0.65)

-- "Show owned" Toggle Pill (Left of Sort Button)
local showOwnedButton = Instance.new("TextButton")
showOwnedButton.Size = UDim2.fromOffset(138, 36)
showOwnedButton.Position = UDim2.new(1, -326, 0.5, -18)
showOwnedButton.BackgroundColor3 = Color3.fromRGB(26, 28, 36)
showOwnedButton.Text = ""
showOwnedButton.Parent = subHeader
addCorner(showOwnedButton, 8)
addStroke(showOwnedButton, GOLD_ACCENT, 1, 0.65)

local checkBox = Instance.new("TextLabel")
checkBox.Size = UDim2.fromOffset(20, 20)
checkBox.Position = UDim2.fromOffset(10, 8)
checkBox.BackgroundColor3 = Color3.fromRGB(14, 15, 20)
checkBox.TextColor3 = GOLD_BRIGHT
checkBox.Font = Enum.Font.GothamBold
checkBox.TextSize = 14
checkBox.Text = "✓"
checkBox.Parent = showOwnedButton
addCorner(checkBox, 5)
addStroke(checkBox, GOLD_ACCENT, 1, 0.55)

local showOwnedText = Instance.new("TextLabel")
showOwnedText.Size = UDim2.new(1, -38, 1, 0)
showOwnedText.Position = UDim2.fromOffset(36, 0)
showOwnedText.BackgroundTransparency = 1
showOwnedText.TextXAlignment = Enum.TextXAlignment.Left
showOwnedText.Text = "Show owned"
showOwnedText.TextColor3 = Color3.fromRGB(235, 233, 228)
showOwnedText.Font = Enum.Font.GothamSemibold
showOwnedText.TextSize = 12
showOwnedText.Parent = showOwnedButton

-- Vehicle Grid ScrollingFrame
local gridScroll = Instance.new("ScrollingFrame")
gridScroll.Name = "VehicleGrid"
gridScroll.Size = UDim2.new(1, -32, 1, -84)
gridScroll.Position = UDim2.fromOffset(16, 74)
gridScroll.BackgroundTransparency = 1
gridScroll.BorderSizePixel = 0
gridScroll.ScrollBarThickness = 5
gridScroll.ScrollBarImageColor3 = GOLD_ACCENT
gridScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
gridScroll.CanvasSize = UDim2.fromOffset(0, 0)
gridScroll.Parent = mainPanel

local gridLayout = Instance.new("UIGridLayout")
gridLayout.CellSize = UDim2.fromOffset(224, 178)
gridLayout.CellPadding = UDim2.fromOffset(13, 13)
gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
gridLayout.Parent = gridScroll

-- ============================================================================
-- 3. REAL 3D WORKSPACE SHOWROOM STUDIO (PRO LIGHTING + GLOSS / METALLIC / MATTE)
-- ============================================================================
local SHOWROOM_ORIGIN = Vector3.new(0, 4000, 0)

local showroomRoot = Instance.new("Frame")
showroomRoot.Name = "ShowroomRoot"
showroomRoot.Size = UDim2.fromScale(1, 1)
showroomRoot.BackgroundTransparency = 1
showroomRoot.Visible = false
showroomRoot.ZIndex = 30
showroomRoot.Parent = screenGui

-- Invisible drag layer behind panels so dragging anywhere on the car orbits the real 3D camera
local showroomDragLayer = Instance.new("TextButton")
showroomDragLayer.Name = "ShowroomDragLayer"
showroomDragLayer.Size = UDim2.fromScale(1, 1)
showroomDragLayer.BackgroundTransparency = 1
showroomDragLayer.Text = ""
showroomDragLayer.AutoButtonColor = false
showroomDragLayer.ZIndex = 31
showroomDragLayer.Parent = showroomRoot

-- Top-right "Back to Vehicles" button in Showroom
local showroomBackButton = Instance.new("TextButton")
showroomBackButton.Size = UDim2.fromOffset(168, 42)
showroomBackButton.Position = UDim2.new(1, -190, 0, 52)
showroomBackButton.BackgroundColor3 = Color3.fromRGB(16, 18, 24)
showroomBackButton.BackgroundTransparency = 0.04
showroomBackButton.TextColor3 = Color3.fromRGB(255, 255, 255)
showroomBackButton.Font = Enum.Font.GothamBold
showroomBackButton.TextSize = 13
showroomBackButton.Text = "<  Back to Vehicles"
showroomBackButton.ZIndex = 35
showroomBackButton.Parent = showroomRoot
addCorner(showroomBackButton, 10)
addStroke(showroomBackButton, GOLD_ACCENT, 1.2, 0.42)

-- Left Details, Finish & Paint Panel (matching Dealership Obsidian & White style)
local specsPanel = Instance.new("Frame")
specsPanel.Name = "SpecsPanel"
specsPanel.Size = UDim2.fromOffset(260, 486)
specsPanel.Position = UDim2.new(0, 22, 0.5, -248)
specsPanel.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
specsPanel.BackgroundTransparency = 0.04
specsPanel.ClipsDescendants = true
specsPanel.Active = true
specsPanel.ZIndex = 34
specsPanel.Parent = showroomRoot
addCorner(specsPanel, 12)
addGradient(specsPanel, OBSIDIAN_TOP, OBSIDIAN_BOT, 135)
addStroke(specsPanel, GOLD_ACCENT, 1.2, 0.45)

local specsTopBar = Instance.new("Frame")
specsTopBar.Size = UDim2.new(1, 0, 0, 2)
specsTopBar.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
specsTopBar.BorderSizePixel = 0
specsTopBar.ZIndex = 35
specsTopBar.Parent = specsPanel
addGradient(specsTopBar, Color3.fromRGB(165, 172, 186), GOLD_BRIGHT, 0)

local specsBrandLabel = Instance.new("TextLabel")
specsBrandLabel.Size = UDim2.new(1, -28, 0, 22)
specsBrandLabel.Position = UDim2.fromOffset(14, 14)
specsBrandLabel.BackgroundTransparency = 1
specsBrandLabel.TextXAlignment = Enum.TextXAlignment.Left
specsBrandLabel.TextColor3 = GOLD_BRIGHT
specsBrandLabel.Font = Enum.Font.GothamBold
specsBrandLabel.TextSize = 18
specsBrandLabel.ZIndex = 35
specsBrandLabel.Parent = specsPanel

local specsModelLabel = Instance.new("TextLabel")
specsModelLabel.Size = UDim2.new(1, -28, 0, 20)
specsModelLabel.Position = UDim2.fromOffset(14, 36)
specsModelLabel.BackgroundTransparency = 1
specsModelLabel.TextXAlignment = Enum.TextXAlignment.Left
specsModelLabel.TextTruncate = Enum.TextTruncate.AtEnd
specsModelLabel.TextColor3 = Color3.fromRGB(178, 182, 196)
specsModelLabel.Font = Enum.Font.GothamMedium
specsModelLabel.TextSize = 13
specsModelLabel.ZIndex = 35
specsModelLabel.Parent = specsPanel

local specsDivider = Instance.new("Frame")
specsDivider.Size = UDim2.new(1, -28, 0, 1)
specsDivider.Position = UDim2.fromOffset(14, 64)
specsDivider.BackgroundColor3 = GOLD_ACCENT
specsDivider.BackgroundTransparency = 0.8
specsDivider.BorderSizePixel = 0
specsDivider.ZIndex = 35
specsDivider.Parent = specsPanel

-- Engine Type row
local engineTitleLabel = Instance.new("TextLabel")
engineTitleLabel.Size = UDim2.fromOffset(90, 20)
engineTitleLabel.Position = UDim2.fromOffset(14, 74)
engineTitleLabel.BackgroundTransparency = 1
engineTitleLabel.TextXAlignment = Enum.TextXAlignment.Left
engineTitleLabel.Text = "Engine Type"
engineTitleLabel.TextColor3 = Color3.fromRGB(154, 158, 170)
engineTitleLabel.Font = Enum.Font.GothamMedium
engineTitleLabel.TextSize = 12
engineTitleLabel.ZIndex = 35
engineTitleLabel.Parent = specsPanel

local engineValueLabel = Instance.new("TextLabel")
engineValueLabel.Size = UDim2.new(1, -112, 0, 20)
engineValueLabel.Position = UDim2.fromOffset(98, 74)
engineValueLabel.BackgroundTransparency = 1
engineValueLabel.TextXAlignment = Enum.TextXAlignment.Right
engineValueLabel.TextTruncate = Enum.TextTruncate.AtEnd
engineValueLabel.TextColor3 = Color3.fromRGB(246, 244, 239)
engineValueLabel.Font = Enum.Font.GothamBold
engineValueLabel.TextSize = 12
engineValueLabel.ZIndex = 35
engineValueLabel.Parent = specsPanel

-- Helper to build the 4 sleek stat bars (Speed, Acceleration, Handling, Braking)
local function createStatBar(labelText: string, yPos: number)
	local nameLbl = Instance.new("TextLabel")
	nameLbl.Size = UDim2.fromOffset(105, 18)
	nameLbl.Position = UDim2.fromOffset(14, yPos)
	nameLbl.BackgroundTransparency = 1
	nameLbl.TextXAlignment = Enum.TextXAlignment.Left
	nameLbl.Text = labelText
	nameLbl.TextColor3 = Color3.fromRGB(185, 188, 200)
	nameLbl.Font = Enum.Font.GothamMedium
	nameLbl.TextSize = 12
	nameLbl.ZIndex = 35
	nameLbl.Parent = specsPanel

	local valueLbl = Instance.new("TextLabel")
	valueLbl.Size = UDim2.new(1, -125, 0, 18)
	valueLbl.Position = UDim2.fromOffset(110, yPos)
	valueLbl.BackgroundTransparency = 1
	valueLbl.TextXAlignment = Enum.TextXAlignment.Right
	valueLbl.TextColor3 = Color3.fromRGB(246, 244, 239)
	valueLbl.Font = Enum.Font.GothamBold
	valueLbl.TextSize = 12
	valueLbl.ZIndex = 35
	valueLbl.Parent = specsPanel

	local track = Instance.new("Frame")
	track.Size = UDim2.new(1, -28, 0, 5)
	track.Position = UDim2.fromOffset(14, yPos + 22)
	track.BackgroundColor3 = Color3.fromRGB(36, 38, 48)
	track.BorderSizePixel = 0
	track.ZIndex = 35
	track.Parent = specsPanel
	addCorner(track, 99)

	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0.5, 1)
	fill.BackgroundColor3 = GOLD_BRIGHT
	fill.BorderSizePixel = 0
	fill.ZIndex = 36
	fill.Parent = track
	addCorner(fill, 99)

	return valueLbl, fill
end

local speedValueLbl, speedFill = createStatBar("Speed", 102)
local accelValueLbl, accelFill = createStatBar("Acceleration", 140)
local handlingValueLbl, handlingFill = createStatBar("Handling", 178)
local brakingValueLbl, brakingFill = createStatBar("Braking", 216)

-- Drag-to-rotate hint
local rotateHint = Instance.new("TextLabel")
rotateHint.Size = UDim2.new(1, -28, 0, 22)
rotateHint.Position = UDim2.fromOffset(14, 252)
rotateHint.BackgroundColor3 = Color3.fromRGB(22, 24, 32)
rotateHint.TextColor3 = Color3.fromRGB(178, 182, 196)
rotateHint.Font = Enum.Font.GothamMedium
rotateHint.TextSize = 11
rotateHint.Text = "Drag car to rotate 360°"
rotateHint.ZIndex = 35
rotateHint.Parent = specsPanel
addCorner(rotateHint, 6)
addStroke(rotateHint, GOLD_ACCENT, 1, 0.72)

-- Finish Selector (Gloss / Metallic / Matte)
local finishHeader = Instance.new("TextLabel")
finishHeader.Size = UDim2.fromOffset(80, 18)
finishHeader.Position = UDim2.fromOffset(14, 282)
finishHeader.BackgroundTransparency = 1
finishHeader.TextXAlignment = Enum.TextXAlignment.Left
finishHeader.Text = "FINISH"
finishHeader.TextColor3 = Color3.fromRGB(154, 158, 170)
finishHeader.Font = Enum.Font.GothamBold
finishHeader.TextSize = 10
finishHeader.ZIndex = 35
finishHeader.Parent = specsPanel

local finishRow = Instance.new("Frame")
finishRow.Size = UDim2.new(1, -28, 0, 28)
finishRow.Position = UDim2.fromOffset(14, 302)
finishRow.BackgroundTransparency = 1
finishRow.ZIndex = 35
finishRow.Parent = specsPanel

local finishRowLayout = Instance.new("UIListLayout")
finishRowLayout.FillDirection = Enum.FillDirection.Horizontal
finishRowLayout.Padding = UDim.new(0, 6)
finishRowLayout.SortOrder = Enum.SortOrder.LayoutOrder
finishRowLayout.Parent = finishRow

-- Paint Section Header
local paintHeader = Instance.new("TextLabel")
paintHeader.Size = UDim2.fromOffset(60, 18)
paintHeader.Position = UDim2.fromOffset(14, 338)
paintHeader.BackgroundTransparency = 1
paintHeader.TextXAlignment = Enum.TextXAlignment.Left
paintHeader.Text = "PAINT"
paintHeader.TextColor3 = Color3.fromRGB(154, 158, 170)
paintHeader.Font = Enum.Font.GothamBold
paintHeader.TextSize = 10
paintHeader.ZIndex = 35
paintHeader.Parent = specsPanel

local paintNameLabel = Instance.new("TextLabel")
paintNameLabel.Size = UDim2.new(1, -84, 0, 18)
paintNameLabel.Position = UDim2.fromOffset(70, 338)
paintNameLabel.BackgroundTransparency = 1
paintNameLabel.TextXAlignment = Enum.TextXAlignment.Right
paintNameLabel.Text = "Crimson Red"
paintNameLabel.TextColor3 = GOLD_BRIGHT
paintNameLabel.Font = Enum.Font.GothamBold
paintNameLabel.TextSize = 12
paintNameLabel.ZIndex = 35
paintNameLabel.Parent = specsPanel

-- 3x6 Paint Swatch Grid
local paintGrid = Instance.new("Frame")
paintGrid.Size = UDim2.new(1, -24, 0, 114)
paintGrid.Position = UDim2.fromOffset(14, 362)
paintGrid.BackgroundTransparency = 1
paintGrid.Active = true
paintGrid.ZIndex = 36
paintGrid.Parent = specsPanel

local paintGridLayout = Instance.new("UIGridLayout")
paintGridLayout.CellSize = UDim2.fromOffset(33, 33)
paintGridLayout.CellPadding = UDim2.fromOffset(6, 6)
paintGridLayout.SortOrder = Enum.SortOrder.LayoutOrder
paintGridLayout.Parent = paintGrid

-- Bottom-Center Price + Purchase Bar (matching Dealership Obsidian & White style)
local purchaseBar = Instance.new("Frame")
purchaseBar.Name = "PurchaseBar"
purchaseBar.Size = UDim2.fromOffset(374, 56)
purchaseBar.Position = UDim2.new(0.5, -187, 1, -80)
purchaseBar.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
purchaseBar.BackgroundTransparency = 0.04
purchaseBar.ZIndex = 35
purchaseBar.Parent = showroomRoot
addCorner(purchaseBar, 12)
addGradient(purchaseBar, OBSIDIAN_TOP, OBSIDIAN_BOT, 90)
addStroke(purchaseBar, GOLD_ACCENT, 1.2, 0.42)

local showroomPriceBox = Instance.new("TextLabel")
showroomPriceBox.Size = UDim2.new(0.5, -6, 1, -10)
showroomPriceBox.Position = UDim2.fromOffset(6, 5)
showroomPriceBox.BackgroundTransparency = 1
showroomPriceBox.TextColor3 = GOLD_BRIGHT
showroomPriceBox.Font = Enum.Font.GothamBold
showroomPriceBox.TextSize = 19
showroomPriceBox.Text = "$15,000"
showroomPriceBox.ZIndex = 36
showroomPriceBox.Parent = purchaseBar

local showroomPurchaseButton = Instance.new("TextButton")
showroomPurchaseButton.Size = UDim2.new(0.5, -10, 1, -12)
showroomPurchaseButton.Position = UDim2.new(0.5, 4, 0, 6)
showroomPurchaseButton.BackgroundColor3 = Color3.fromRGB(246, 246, 250)
showroomPurchaseButton.TextColor3 = Color3.fromRGB(14, 15, 20)
showroomPurchaseButton.Font = Enum.Font.GothamBold
showroomPurchaseButton.TextSize = 16
showroomPurchaseButton.Text = "Purchase"
showroomPurchaseButton.ZIndex = 36
showroomPurchaseButton.Parent = purchaseBar
addCorner(showroomPurchaseButton, 8)

-- Showroom 3D Studio State
local selectedVehicleForShowroom = nil
local selectedPaintColor: Color3 = Color3.fromRGB(245, 245, 248)
local selectedPaintFinish: string = "Gloss"
local showroomStudioModel: Model? = nil
local showroomCarModel: Model? = nil
local showroomTargetPos = SHOWROOM_ORIGIN + Vector3.new(0, 2, 0)
local showroomCameraDistance = 16
local showroomOrbitAngle = math.rad(-130)
local showroomPitchHeight = 0.27
local isDraggingShowroom = false
local lastDragX = 0
local lastDragY = 0

-- Saved Lighting & Camera state so exiting the Showroom restores the map cleanly
local savedLightingState: { [string]: any }? = nil
local savedCameraType: Enum.CameraType? = nil
local savedCameraFOV: number? = nil
local showroomBloom: BloomEffect? = nil
local showroomColorCorrection: ColorCorrectionEffect? = nil

local function applyStudioLighting()
	if not savedLightingState then
		savedLightingState = {
			ClockTime = Lighting.ClockTime,
			Brightness = Lighting.Brightness,
			Ambient = Lighting.Ambient,
			OutdoorAmbient = Lighting.OutdoorAmbient,
			EnvironmentSpecularScale = Lighting.EnvironmentSpecularScale,
			EnvironmentDiffuseScale = Lighting.EnvironmentDiffuseScale,
			GlobalShadows = Lighting.GlobalShadows,
			ExposureCompensation = Lighting.ExposureCompensation,
		}
	end

	Lighting.ClockTime = 0
	Lighting.Brightness = 0.12
	Lighting.Ambient = Color3.fromRGB(12, 14, 18)
	Lighting.OutdoorAmbient = Color3.fromRGB(8, 10, 14)
	Lighting.EnvironmentSpecularScale = 0.85
	Lighting.EnvironmentDiffuseScale = 0.45
	Lighting.GlobalShadows = true
	Lighting.ExposureCompensation = -0.15

	if not showroomBloom then
		local bloom = Instance.new("BloomEffect")
		bloom.Name = "DealershipShowroomBloom"
		bloom.Intensity = 0.22
		bloom.Size = 20
		bloom.Threshold = 2.4
		bloom.Parent = Lighting
		showroomBloom = bloom
	end

	if not showroomColorCorrection then
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "DealershipShowroomCC"
		cc.Contrast = 0.12
		cc.Saturation = 0.05
		cc.Brightness = -0.02
		cc.Parent = Lighting
		showroomColorCorrection = cc
	end
end

local function restoreWorldLightingAndCamera()
	if showroomBloom then
		showroomBloom:Destroy()
		showroomBloom = nil
	end
	if showroomColorCorrection then
		showroomColorCorrection:Destroy()
		showroomColorCorrection = nil
	end
	if savedLightingState then
		Lighting.ClockTime = savedLightingState.ClockTime
		Lighting.Brightness = savedLightingState.Brightness
		Lighting.Ambient = savedLightingState.Ambient
		Lighting.OutdoorAmbient = savedLightingState.OutdoorAmbient
		Lighting.EnvironmentSpecularScale = savedLightingState.EnvironmentSpecularScale
		Lighting.EnvironmentDiffuseScale = savedLightingState.EnvironmentDiffuseScale
		Lighting.GlobalShadows = savedLightingState.GlobalShadows
		Lighting.ExposureCompensation = savedLightingState.ExposureCompensation
		savedLightingState = nil
	end

	local cam = Workspace.CurrentCamera
	if cam and savedCameraType then
		cam.CameraType = savedCameraType
		if savedCameraFOV then
			cam.FieldOfView = savedCameraFOV
		end
		savedCameraType = nil
		savedCameraFOV = nil
	end

	if showroomStudioModel then
		showroomStudioModel:Destroy()
		showroomStudioModel = nil
	end
	showroomCarModel = nil
end

-- Builds a glowing circular ring of neon segments (optionally with real inward SurfaceLights)
local function addStudioRing(parent: Instance, origin: Vector3, radius: number, yPos: number, thickness: number, height: number, color: Color3, addSoftboxLights: boolean)
	local segments = 36
	local segLength = (2 * math.pi * radius) / segments + 0.3
	for i = 1, segments do
		local angle = (i / segments) * math.pi * 2
		local x = math.cos(angle) * radius
		local z = math.sin(angle) * radius
		local seg = Instance.new("Part")
		seg.Anchored = true
		seg.CanCollide = false
		seg.CastShadow = false
		seg.Material = Enum.Material.Neon
		seg.Color = color
		seg.Size = Vector3.new(segLength, height, thickness)
		seg.CFrame = CFrame.lookAt(origin + Vector3.new(x, yPos, z), origin + Vector3.new(0, yPos, 0))
		seg.Parent = parent

		if addSoftboxLights and i % 6 == 0 then
			local surfLight = Instance.new("SurfaceLight")
			surfLight.Face = Enum.NormalId.Front
			surfLight.Brightness = 0.32
			surfLight.Range = 34
			surfLight.Angle = 115
			surfLight.Color = Color3.fromRGB(240, 244, 255)
			surfLight.Shadows = false
			surfLight.Parent = seg
		end
	end
end

-- Builds the enclosed dark automotive studio chamber in Workspace (client-side only)
local function buildShowroomStudio(): Model
	if showroomStudioModel then
		showroomStudioModel:Destroy()
	end

	local studio = Instance.new("Model")
	studio.Name = "LocalDealershipShowroom"
	studio.Parent = Workspace

	-- Reflective dark circular turntable floor
	local floor = Instance.new("Part")
	floor.Name = "TurntableFloor"
	floor.Shape = Enum.PartType.Cylinder
	floor.Size = Vector3.new(1, 62, 62)
	floor.CFrame = CFrame.new(SHOWROOM_ORIGIN + Vector3.new(0, -0.5, 0)) * CFrame.Angles(0, 0, math.rad(90))
	floor.Color = Color3.fromRGB(22, 22, 26)
	floor.Material = Enum.Material.SmoothPlastic
	floor.Reflectance = 0.28
	floor.Anchored = true
	floor.Parent = studio

	-- Dark ceiling cap to block outside sky light
	local ceiling = Instance.new("Part")
	ceiling.Name = "StudioCeiling"
	ceiling.Shape = Enum.PartType.Cylinder
	ceiling.Size = Vector3.new(1, 66, 66)
	ceiling.CFrame = CFrame.new(SHOWROOM_ORIGIN + Vector3.new(0, 22, 0)) * CFrame.Angles(0, 0, math.rad(90))
	ceiling.Color = Color3.fromRGB(6, 6, 8)
	ceiling.Material = Enum.Material.SmoothPlastic
	ceiling.Anchored = true
	ceiling.CanCollide = false
	ceiling.Parent = studio

	-- Enclosed matte-black cylindrical studio wall
	local wallSegments = 24
	local wallRadius = 30.5
	local wallWidth = (2 * math.pi * wallRadius) / wallSegments + 0.6
	for i = 1, wallSegments do
		local angle = (i / wallSegments) * math.pi * 2
		local wx = math.cos(angle) * wallRadius
		local wz = math.sin(angle) * wallRadius
		local wall = Instance.new("Part")
		wall.Anchored = true
		wall.CanCollide = false
		wall.Color = Color3.fromRGB(7, 7, 9)
		wall.Material = Enum.Material.SmoothPlastic
		wall.Size = Vector3.new(wallWidth, 24, 1)
		wall.CFrame = CFrame.lookAt(SHOWROOM_ORIGIN + Vector3.new(wx, 11, wz), SHOWROOM_ORIGIN + Vector3.new(0, 11, 0))
		wall.Parent = studio
	end

	-- Glowing white studio rings (floor ring + horizon softbox band + overhead ceiling ring)
	addStudioRing(studio, SHOWROOM_ORIGIN, 12.8, 0.04, 0.18, 0.08, Color3.fromRGB(245, 248, 255), false)
	addStudioRing(studio, SHOWROOM_ORIGIN, 28.8, 7.2, 0.35, 2.5, Color3.fromRGB(255, 255, 255), true)
	addStudioRing(studio, SHOWROOM_ORIGIN, 19.0, 17.8, 0.3, 0.5, Color3.fromRGB(245, 248, 255), false)

	-- 4-Point Automotive Studio Lighting Rig
	-- 1. Overhead Key Softbox (warm-white, casts realistic grounded shadow under the car)
	local overheadRig = Instance.new("Part")
	overheadRig.Anchored = true
	overheadRig.CanCollide = false
	overheadRig.Transparency = 1
	overheadRig.Size = Vector3.new(1, 1, 1)
	overheadRig.CFrame = CFrame.new(SHOWROOM_ORIGIN + Vector3.new(0, 15.5, 0))
	overheadRig.Parent = studio

	local keySpot = Instance.new("SpotLight")
	keySpot.Face = Enum.NormalId.Bottom
	keySpot.Brightness = 1.75
	keySpot.Range = 40
	keySpot.Angle = 76
	keySpot.Color = Color3.fromRGB(255, 252, 246)
	keySpot.Shadows = true
	keySpot.Parent = overheadRig

	-- 2. Front-Right Specular Key Light
	local frontRightLight = Instance.new("Part")
	frontRightLight.Anchored = true
	frontRightLight.CanCollide = false
	frontRightLight.Transparency = 1
	frontRightLight.Size = Vector3.new(1, 1, 1)
	frontRightLight.CFrame = CFrame.new(SHOWROOM_ORIGIN + Vector3.new(11, 7.5, -13))
	frontRightLight.Parent = studio

	local frPoint = Instance.new("PointLight")
	frPoint.Brightness = 0.95
	frPoint.Range = 34
	frPoint.Color = Color3.fromRGB(245, 248, 255)
	frPoint.Shadows = true
	frPoint.Parent = frontRightLight

	-- 3. Front-Left Cool Fill Light
	local frontLeftLight = Instance.new("Part")
	frontLeftLight.Anchored = true
	frontLeftLight.CanCollide = false
	frontLeftLight.Transparency = 1
	frontLeftLight.Size = Vector3.new(1, 1, 1)
	frontLeftLight.CFrame = CFrame.new(SHOWROOM_ORIGIN + Vector3.new(-12, 6.5, -10))
	frontLeftLight.Parent = studio

	local flPoint = Instance.new("PointLight")
	flPoint.Brightness = 0.65
	flPoint.Range = 32
	flPoint.Color = Color3.fromRGB(218, 232, 255)
	flPoint.Shadows = false
	flPoint.Parent = frontLeftLight

	-- 4. Rear Rim Highlight Light (traces sharp reflections along roofline & fenders)
	local rearRimPart = Instance.new("Part")
	rearRimPart.Anchored = true
	rearRimPart.CanCollide = false
	rearRimPart.Transparency = 1
	rearRimPart.Size = Vector3.new(1, 1, 1)
	rearRimPart.CFrame = CFrame.lookAt(SHOWROOM_ORIGIN + Vector3.new(0, 8.5, 15.5), SHOWROOM_ORIGIN + Vector3.new(0, 2, 0))
	rearRimPart.Parent = studio

	local rimSpot = Instance.new("SpotLight")
	rimSpot.Face = Enum.NormalId.Front
	rimSpot.Brightness = 1.35
	rimSpot.Range = 36
	rimSpot.Angle = 66
	rimSpot.Color = Color3.fromRGB(255, 255, 255)
	rimSpot.Shadows = true
	rimSpot.Parent = rearRimPart

	showroomStudioModel = studio
	return studio
end

local function updateShowroomCamera()
	local cam = Workspace.CurrentCamera
	if not cam or not showroomRoot.Visible then
		return
	end
	local x = math.cos(showroomOrbitAngle) * showroomCameraDistance
	local z = math.sin(showroomOrbitAngle) * showroomCameraDistance
	local camPos = showroomTargetPos + Vector3.new(x, showroomCameraDistance * showroomPitchHeight, z)
	cam.CFrame = CFrame.lookAt(camPos, showroomTargetPos)
end

-- Forward declarations
local rebuildAllUIs: () -> ()

local function closeDealership()
	showroomRoot.Visible = false
	dealershipRoot.Visible = false
	spawnCarsToggle.Visible = true
	activeKioskPart = nil
	isDraggingShowroom = false
	exitFocusMode()
	restoreWorldLightingAndCamera()
end

local function updateShowroomPurchaseState(vehicle)
	if ownedSet[vehicle.Id] == true then
		showroomPriceBox.Text = formatCash(vehicle.Price)
		showroomPurchaseButton.Text = "OWNED"
		showroomPurchaseButton.BackgroundColor3 = Color3.fromRGB(22, 163, 74)
		showroomPurchaseButton.TextColor3 = Color3.fromRGB(255, 255, 255)
		showroomPurchaseButton.AutoButtonColor = false
	else
		showroomPriceBox.Text = formatCash(vehicle.Price)
		showroomPurchaseButton.Text = "Purchase"
		showroomPurchaseButton.BackgroundColor3 = Color3.fromRGB(238, 238, 242)
		showroomPurchaseButton.TextColor3 = Color3.fromRGB(20, 20, 24)
		showroomPurchaseButton.AutoButtonColor = true
	end
end

local function rebuildFinishButtons()
	for _, child in ipairs(finishRow:GetChildren()) do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end

	for index, finishName in ipairs(DealershipConfig.PaintFinishes) do
		local isSelected = selectedPaintFinish == finishName
		local btn = Instance.new("TextButton")
		btn.Name = "Finish_" .. finishName
		btn.LayoutOrder = index
		btn.Size = UDim2.new(1 / 3, -4, 1, 0)
		btn.BackgroundColor3 = if isSelected then GOLD_BRIGHT else Color3.fromRGB(22, 24, 32)
		btn.TextColor3 = if isSelected then Color3.fromRGB(14, 15, 20) else Color3.fromRGB(205, 208, 220)
		btn.Font = Enum.Font.GothamBold
		btn.TextSize = 11
		btn.Text = finishName
		btn.ZIndex = 36
		btn.Parent = finishRow
		addCorner(btn, 7)
		addStroke(btn, GOLD_ACCENT, 1, if isSelected then 0 else 0.65)

		btn.Activated:Connect(function()
			selectedPaintFinish = finishName
			if showroomCarModel then
				DealershipConfig.ApplyPaintToModel(showroomCarModel, selectedPaintColor, selectedPaintFinish)
			end
			rebuildFinishButtons()
		end)
	end
end

local function rebuildPaintSwatches()
	for _, child in ipairs(paintGrid:GetChildren()) do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end

	for index, swatch in ipairs(DealershipConfig.PaintPalette) do
		local isSelected = swatch.Color == selectedPaintColor
		local btn = Instance.new("TextButton")
		btn.Name = "Swatch_" .. tostring(index)
		btn.LayoutOrder = index
		btn.BackgroundColor3 = swatch.Color
		btn.Text = ""
		btn.Active = true
		btn.ZIndex = 40
		btn.Parent = paintGrid
		addCorner(btn, 999)
		local stroke = addStroke(
			btn,
			if isSelected then Color3.fromRGB(255, 255, 255) else Color3.fromRGB(48, 48, 54),
			if isSelected then 2.5 else 1
		)

		btn.Activated:Connect(function()
			selectedPaintColor = swatch.Color
			paintNameLabel.Text = swatch.Name
			if showroomCarModel then
				DealershipConfig.ApplyPaintToModel(showroomCarModel, selectedPaintColor, selectedPaintFinish)
			end
			for _, other in ipairs(paintGrid:GetChildren()) do
				if other:IsA("TextButton") then
					local s = other:FindFirstChildOfClass("UIStroke")
					if s then
						s.Color = Color3.fromRGB(48, 48, 54)
						s.Thickness = 1
					end
				end
			end
			stroke.Color = Color3.fromRGB(255, 255, 255)
			stroke.Thickness = 2.5
		end)
	end
end

-- ============================================================================
-- LUXURY SHOWROOM LOADING SCREEN OVERLAY
-- ============================================================================
local showroomLoadOverlay = Instance.new("Frame")
showroomLoadOverlay.Name = "ShowroomLoadingScreen"
showroomLoadOverlay.Size = UDim2.fromScale(1, 1)
showroomLoadOverlay.Position = UDim2.fromScale(0, 0)
showroomLoadOverlay.BackgroundColor3 = Color3.fromRGB(9, 10, 14)
showroomLoadOverlay.BackgroundTransparency = 1
showroomLoadOverlay.BorderSizePixel = 0
showroomLoadOverlay.Visible = false
showroomLoadOverlay.Active = true
showroomLoadOverlay.ZIndex = 200
showroomLoadOverlay.Parent = screenGui

local loadCenterBox = Instance.new("Frame")
loadCenterBox.AnchorPoint = Vector2.new(0.5, 0.5)
loadCenterBox.Size = UDim2.fromOffset(380, 170)
loadCenterBox.Position = UDim2.fromScale(0.5, 0.5)
loadCenterBox.BackgroundTransparency = 1
loadCenterBox.ZIndex = 201
loadCenterBox.Parent = showroomLoadOverlay

local loadBrandLabel = Instance.new("TextLabel")
loadBrandLabel.Size = UDim2.new(1, 0, 0, 22)
loadBrandLabel.Position = UDim2.fromOffset(0, 0)
loadBrandLabel.BackgroundTransparency = 1
loadBrandLabel.Text = "J G   M O T O R S P O R T S"
loadBrandLabel.TextColor3 = Color3.fromRGB(245, 247, 252)
loadBrandLabel.TextTransparency = 1
loadBrandLabel.Font = Enum.Font.GothamBlack
loadBrandLabel.TextSize = 15
loadBrandLabel.ZIndex = 202
loadBrandLabel.Parent = loadCenterBox

local loadDivider = Instance.new("Frame")
loadDivider.AnchorPoint = Vector2.new(0.5, 0)
loadDivider.Size = UDim2.fromOffset(120, 1)
loadDivider.Position = UDim2.new(0.5, 0, 0, 32)
loadDivider.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
loadDivider.BackgroundTransparency = 1
loadDivider.BorderSizePixel = 0
loadDivider.ZIndex = 202
loadDivider.Parent = loadCenterBox

local loadTitleLabel = Instance.new("TextLabel")
loadTitleLabel.Size = UDim2.new(1, 0, 0, 32)
loadTitleLabel.Position = UDim2.fromOffset(0, 44)
loadTitleLabel.BackgroundTransparency = 1
loadTitleLabel.Text = "ENTERING SHOWROOM"
loadTitleLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
loadTitleLabel.TextTransparency = 1
loadTitleLabel.Font = Enum.Font.GothamBlack
loadTitleLabel.TextSize = 22
loadTitleLabel.ZIndex = 202
loadTitleLabel.Parent = loadCenterBox

local loadVehicleLabel = Instance.new("TextLabel")
loadVehicleLabel.Size = UDim2.new(1, 0, 0, 20)
loadVehicleLabel.Position = UDim2.fromOffset(0, 78)
loadVehicleLabel.BackgroundTransparency = 1
loadVehicleLabel.Text = ""
loadVehicleLabel.TextColor3 = Color3.fromRGB(165, 172, 188)
loadVehicleLabel.TextTransparency = 1
loadVehicleLabel.Font = Enum.Font.GothamBold
loadVehicleLabel.TextSize = 13
loadVehicleLabel.ZIndex = 202
loadVehicleLabel.Parent = loadCenterBox

local loadBarTrack = Instance.new("Frame")
loadBarTrack.AnchorPoint = Vector2.new(0.5, 0)
loadBarTrack.Size = UDim2.fromOffset(260, 3)
loadBarTrack.Position = UDim2.new(0.5, 0, 0, 114)
loadBarTrack.BackgroundColor3 = Color3.fromRGB(36, 40, 50)
loadBarTrack.BackgroundTransparency = 1
loadBarTrack.BorderSizePixel = 0
loadBarTrack.ZIndex = 202
loadBarTrack.Parent = loadCenterBox
addCorner(loadBarTrack, 99)

local loadBarFill = Instance.new("Frame")
loadBarFill.Size = UDim2.fromScale(0, 1)
loadBarFill.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
loadBarFill.BackgroundTransparency = 1
loadBarFill.BorderSizePixel = 0
loadBarFill.ZIndex = 203
loadBarFill.Parent = loadBarTrack
addCorner(loadBarFill, 99)

local loadStatusLabel = Instance.new("TextLabel")
loadStatusLabel.Size = UDim2.new(1, 0, 0, 18)
loadStatusLabel.Position = UDim2.fromOffset(0, 128)
loadStatusLabel.BackgroundTransparency = 1
loadStatusLabel.Text = "INITIALIZING STUDIO LIGHTING..."
loadStatusLabel.TextColor3 = Color3.fromRGB(130, 138, 154)
loadStatusLabel.TextTransparency = 1
loadStatusLabel.Font = Enum.Font.GothamMedium
loadStatusLabel.TextSize = 11
loadStatusLabel.ZIndex = 202
loadStatusLabel.Parent = loadCenterBox

local isShowroomTransitioning = false

local function setShowroomLoadProgress(alpha: number, statusText: string, duration: number)
	loadStatusLabel.Text = statusText
	TweenService:Create(
		loadBarFill,
		TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = UDim2.fromScale(math.clamp(alpha, 0, 1), 1) }
	):Play()
end

local function fadeShowroomLoadingScreen(show: boolean, duration: number)
	local ti = TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	if show then
		showroomLoadOverlay.Visible = true
		loadBarFill.Size = UDim2.fromScale(0, 1)
	end
	local bgT = if show then 0 else 1
	local txtT = if show then 0 else 1
	local divT = if show then 0.55 else 1
	TweenService:Create(showroomLoadOverlay, ti, { BackgroundTransparency = bgT }):Play()
	TweenService:Create(loadBrandLabel, ti, { TextTransparency = txtT }):Play()
	TweenService:Create(loadDivider, ti, { BackgroundTransparency = divT }):Play()
	TweenService:Create(loadTitleLabel, ti, { TextTransparency = txtT }):Play()
	TweenService:Create(loadVehicleLabel, ti, { TextTransparency = txtT }):Play()
	TweenService:Create(loadBarTrack, ti, { BackgroundTransparency = bgT }):Play()
	TweenService:Create(loadBarFill, ti, { BackgroundTransparency = bgT }):Play()
	TweenService:Create(loadStatusLabel, ti, { TextTransparency = txtT }):Play()
	task.wait(duration)
	if not show then
		showroomLoadOverlay.Visible = false
	end
end

local function openShowroom(vehicle)
	if isShowroomTransitioning then
		return
	end
	isShowroomTransitioning = true
	selectedVehicleForShowroom = vehicle

	loadTitleLabel.Text = "ENTERING SHOWROOM"
	loadVehicleLabel.Text = string.upper(vehicle.Name or "")
	loadStatusLabel.Text = "INITIALIZING STUDIO LIGHTING..."
	fadeShowroomLoadingScreen(true, 0.2)
	setShowroomLoadProgress(0.35, "INITIALIZING STUDIO LIGHTING...", 0.22)

	local studio = buildShowroomStudio()
	applyStudioLighting()
	task.wait(0.15)
	setShowroomLoadProgress(0.68, "PREPARING VEHICLE TURNTABLE...", 0.25)

	-- Clone car model onto the real 3D turntable
	local folder = previewsFolder or ReplicatedStorage:FindFirstChild("VehiclePreviews")
	local template = folder and folder:FindFirstChild(vehicle.ModelName)
	local carModel: Model
	if template and template:IsA("Model") then
		carModel = template:Clone()
	else
		carModel = createStylizedPreviewCar(vehicle.Color)
	end
	carModel.Parent = studio

	-- Align car cleanly onto the center of the turntable facing -Z (works for any authored rotation)
	local yaw = DealershipConfig.GetCarYawAngle(carModel)
	if type(vehicle.PreviewYaw) == "number" then
		yaw += math.rad(vehicle.PreviewYaw)
	end

	local bboxCF, bboxSize = carModel:GetBoundingBox()
	local centerOffset = carModel:GetPivot().Position - bboxCF.Position
	local groundY = bboxSize.Y * 0.5
	local targetPivot = CFrame.new(SHOWROOM_ORIGIN + Vector3.new(0, groundY, 0)) * CFrame.Angles(0, yaw, 0) * CFrame.new(centerOffset)
	carModel:PivotTo(targetPivot)

	-- Determine starting paint color & finish
	local initialColor = vehicleColors[vehicle.Id] or vehicle.Color
	local initialFinish = vehicleFinishes[vehicle.Id] or "Gloss"
	selectedPaintColor = initialColor
	selectedPaintFinish = initialFinish

	local matchedName = "Factory Paint"
	for _, swatch in ipairs(DealershipConfig.PaintPalette) do
		if swatch.Color == initialColor then
			matchedName = swatch.Name
			break
		end
	end
	paintNameLabel.Text = matchedName
	DealershipConfig.ApplyPaintToModel(carModel, selectedPaintColor, selectedPaintFinish)
	showroomCarModel = carModel

	-- Switch real Workspace camera into the studio
	local finalCF, finalSize = carModel:GetBoundingBox()
	local maxDim = math.max(finalSize.X, finalSize.Y, finalSize.Z, 6)
	showroomTargetPos = finalCF.Position - Vector3.new(0, finalSize.Y * 0.05, 0)
	showroomCameraDistance = maxDim * 1.12
	showroomOrbitAngle = math.rad(-130)
	showroomPitchHeight = 0.27

	local cam = Workspace.CurrentCamera
	if cam then
		if not savedCameraType then
			savedCameraType = cam.CameraType
			savedCameraFOV = cam.FieldOfView
		end
		cam.CameraType = Enum.CameraType.Scriptable
		cam.FieldOfView = 40
	end

	-- Populate left specs panel
	specsBrandLabel.Text = vehicle.Brand or string.upper(vehicle.Category)
	specsModelLabel.Text = vehicle.Name
	engineValueLabel.Text = vehicle.EngineType or "Performance Engine"

	speedValueLbl.Text = tostring(vehicle.TopSpeed) .. " MPH"
	speedFill.Size = UDim2.fromScale(math.clamp(vehicle.TopSpeed / 240, 0.1, 1), 1)

	accelValueLbl.Text = vehicle.AccelerationText or "0-60 in 3.5s"
	accelFill.Size = UDim2.fromScale(math.clamp((vehicle.AccelerationScore or 80) / 100, 0.1, 1), 1)

	handlingValueLbl.Text = tostring(vehicle.Handling or 80) .. "%"
	handlingFill.Size = UDim2.fromScale(math.clamp((vehicle.Handling or 80) / 100, 0.1, 1), 1)

	brakingValueLbl.Text = tostring(vehicle.Braking or 80) .. "%"
	brakingFill.Size = UDim2.fromScale(math.clamp((vehicle.Braking or 80) / 100, 0.1, 1), 1)

	rebuildFinishButtons()
	rebuildPaintSwatches()
	updateShowroomPurchaseState(vehicle)

	dealershipRoot.Visible = false
	showroomRoot.Visible = true
	enterFocusMode()
	updateShowroomCamera()

	setShowroomLoadProgress(1, "SHOWROOM READY", 0.2)
	task.wait(0.24)
	fadeShowroomLoadingScreen(false, 0.3)
	isShowroomTransitioning = false
end

showroomBackButton.MouseButton1Click:Connect(function()
	if isShowroomTransitioning then
		return
	end
	isShowroomTransitioning = true
	loadTitleLabel.Text = "RETURNING TO CATALOG"
	loadVehicleLabel.Text = ""
	loadStatusLabel.Text = "RESTORING WORLD..."
	fadeShowroomLoadingScreen(true, 0.16)
	setShowroomLoadProgress(1, "READY", 0.14)

	showroomRoot.Visible = false
	isDraggingShowroom = false
	restoreWorldLightingAndCamera()
	rebuildAllUIs()
	exitFocusMode()
	dealershipRoot.Visible = true

	task.wait(0.14)
	fadeShowroomLoadingScreen(false, 0.24)
	isShowroomTransitioning = false
end)

showroomPurchaseButton.MouseButton1Click:Connect(function()
	local vehicle = selectedVehicleForShowroom
	if not vehicle or isBusy or ownedSet[vehicle.Id] == true then
		return
	end
	isBusy = true

	local result = buyVehicleRemote:InvokeServer(vehicle.Id, selectedPaintColor, selectedPaintFinish)
	if result and result.Success then
		currentCash = result.Cash or currentCash
		ownedSet = {}
		for _, id in ipairs(result.OwnedVehicles or {}) do
			ownedSet[id] = true
		end
		if type(result.VehicleColors) == "table" then
			vehicleColors = {}
			for id, rgb in pairs(result.VehicleColors) do
				if type(rgb) == "table" and #rgb == 3 then
					vehicleColors[id] = Color3.fromRGB(rgb[1], rgb[2], rgb[3])
				end
			end
		end
		if type(result.VehicleFinishes) == "table" then
			vehicleFinishes = {}
			for id, finish in pairs(result.VehicleFinishes) do
				vehicleFinishes[id] = tostring(finish)
			end
		end
		showToast(result.Message, true)
		updateShowroomPurchaseState(vehicle)
	else
		showToast(result and result.Message or "Purchase failed.", false)
	end

	rebuildAllUIs()
	isBusy = false
end)

-- Mouse / Touch drag to rotate & tilt around the car in the 3D Showroom
showroomDragLayer.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		isDraggingShowroom = true
		lastDragX = input.Position.X
		lastDragY = input.Position.Y
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		isDraggingShowroom = false
	end
end)

UserInputService.InputChanged:Connect(function(input)
	if not isDraggingShowroom or not showroomRoot.Visible then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
		local deltaX = input.Position.X - lastDragX
		local deltaY = input.Position.Y - lastDragY
		lastDragX = input.Position.X
		lastDragY = input.Position.Y
		showroomOrbitAngle += deltaX * 0.011
		showroomPitchHeight = math.clamp(showroomPitchHeight + deltaY * 0.0025, 0.12, 0.55)
		updateShowroomCamera()
	end
end)

-- Gentle auto-spin when not dragging
RunService.RenderStepped:Connect(function(dt)
	if showroomRoot.Visible and not isDraggingShowroom then
		showroomOrbitAngle += dt * 0.2
		updateShowroomCamera()
	end
end)

-- Build left sidebar category tabs dynamically from DealershipConfig (including drag-and-drop cars!)
local function getCategories(): { string }
	local list = { "All", "New" }
	local seen = { All = true, New = true }
	for _, vehicle in ipairs(DealershipConfig.GetVehicleCatalog()) do
		if not seen[vehicle.Category] then
			seen[vehicle.Category] = true
			table.insert(list, vehicle.Category)
		end
	end
	return list
end

local function rebuildSidebar()
	for _, child in ipairs(sidebar:GetChildren()) do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end

	for index, cat in ipairs(getCategories()) do
		local isSelected = selectedCategory == cat
		local tab = Instance.new("TextButton")
		tab.Name = "Tab_" .. cat
		tab.LayoutOrder = index
		tab.Size = UDim2.fromOffset(72, 48)
		tab.BackgroundColor3 = if isSelected then Color3.fromRGB(32, 34, 44) else Color3.fromRGB(16, 17, 22)
		tab.BackgroundTransparency = if isSelected then 0 else 1
		tab.Text = string.upper(cat)
		tab.TextColor3 = if cat == "New"
			then GOLD_BRIGHT
			elseif isSelected then Color3.fromRGB(246, 244, 239)
			else Color3.fromRGB(154, 158, 170)
		tab.Font = Enum.Font.GothamBold
		tab.TextSize = 11
		tab.TextWrapped = true
		tab.Parent = sidebar
		addCorner(tab, 8)
		if isSelected then
			addStroke(tab, GOLD_ACCENT, 1.1, 0.35)
			local indicator = Instance.new("Frame")
			indicator.Size = UDim2.new(0, 3, 0, 24)
			indicator.Position = UDim2.new(0, 2, 0.5, -12)
			indicator.BackgroundColor3 = GOLD_BRIGHT
			indicator.BorderSizePixel = 0
			indicator.Parent = tab
			addCorner(indicator, 2)
		end

		tab.MouseButton1Click:Connect(function()
			selectedCategory = cat
			categoryHeading.Text = cat
			rebuildAllUIs()
		end)
	end
end

local function createBadge(parent: Instance, text: string, bgColor: Color3, textColor: Color3, strokeColor: Color3?)
	local badge = Instance.new("TextLabel")
	badge.AutomaticSize = Enum.AutomaticSize.X
	badge.Size = UDim2.fromOffset(0, 20)
	badge.BackgroundColor3 = bgColor
	badge.TextColor3 = textColor
	badge.Font = Enum.Font.GothamBold
	badge.TextSize = 10
	badge.Text = string.upper(text)
	badge.ZIndex = 5
	badge.Parent = parent
	addCorner(badge, 6)
	if strokeColor then
		addStroke(badge, strokeColor, 1, 0.5)
	end

	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 8)
	pad.Parent = badge
end

local function rebuildDealershipGrid()
	for _, child in ipairs(gridScroll:GetChildren()) do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end

	dealershipCashLabel.Text = formatCash(currentCash)
	categoryHeading.Text = selectedCategory
	checkBox.Text = if showOwned then "✓" else ""
	sortButton.Text = SORT_LABELS[sortMode]

	-- Filter vehicles
	local filtered = {}
	local lowerQuery = string.lower(searchQuery)

	for _, vehicle in ipairs(DealershipConfig.GetVehicleCatalog()) do
		local isOwned = ownedSet[vehicle.Id] == true
		local matchesCategory = selectedCategory == "All"
			or (selectedCategory == "New" and vehicle.IsNew == true)
			or vehicle.Category == selectedCategory
		local matchesOwned = showOwned or not isOwned
		local matchesSearch = lowerQuery == ""
			or string.find(string.lower(vehicle.Name), lowerQuery, 1, true) ~= nil
			or string.find(string.lower(vehicle.Category), lowerQuery, 1, true) ~= nil

		if matchesCategory and matchesOwned and matchesSearch then
			table.insert(filtered, vehicle)
		end
	end

	-- Sort vehicles
	table.sort(filtered, function(a, b)
		if sortMode == 1 then
			return a.Price < b.Price
		elseif sortMode == 2 then
			return a.Price > b.Price
		else
			return string.lower(a.Name) < string.lower(b.Name)
		end
	end)

	-- Render luxury cards
	for index, vehicle in ipairs(filtered) do
		local isOwned = ownedSet[vehicle.Id] == true

		local card = Instance.new("TextButton")
		card.Name = vehicle.Id
		card.LayoutOrder = index
		card.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		card.AutoButtonColor = false
		card.Text = ""
		card.ClipsDescendants = true
		card.Parent = gridScroll
		addCorner(card, 11)
		local cardGrad = addGradient(card, CARD_TOP, CARD_BOT, 155)
		local defaultStrokeColor = if isOwned then Color3.fromRGB(72, 214, 146) else Color3.fromRGB(68, 72, 88)
		local defaultStrokeTrans = if isOwned then 0.25 else 0.55
		local cardStroke = addStroke(
			card,
			defaultStrokeColor,
			if isOwned then 1.4 else 1.1,
			defaultStrokeTrans
		)

		-- Subtle studio floor pedestal line beneath the 3D car preview
		local floorLine = Instance.new("Frame")
		floorLine.Size = UDim2.new(0.7, 0, 0, 1)
		floorLine.Position = UDim2.new(0.15, 0, 0, 118)
		floorLine.BackgroundColor3 = GOLD_ACCENT
		floorLine.BackgroundTransparency = 0.82
		floorLine.BorderSizePixel = 0
		floorLine.ZIndex = 2
		floorLine.Parent = card

		-- Top-left pill badges row (NEW, Category, OWNED)
		local badgeRow = Instance.new("Frame")
		badgeRow.Size = UDim2.new(1, -16, 0, 22)
		badgeRow.Position = UDim2.fromOffset(9, 9)
		badgeRow.BackgroundTransparency = 1
		badgeRow.ZIndex = 5
		badgeRow.Parent = card

		local badgeLayout = Instance.new("UIListLayout")
		badgeLayout.FillDirection = Enum.FillDirection.Horizontal
		badgeLayout.Padding = UDim.new(0, 6)
		badgeLayout.SortOrder = Enum.SortOrder.LayoutOrder
		badgeLayout.Parent = badgeRow

		if vehicle.IsNew then
			createBadge(badgeRow, "NEW", GOLD_ACCENT, Color3.fromRGB(16, 16, 20))
		end
		createBadge(badgeRow, vehicle.Category, Color3.fromRGB(18, 20, 27), Color3.fromRGB(220, 222, 232), Color3.fromRGB(95, 100, 120))
		if isOwned then
			createBadge(badgeRow, "OWNED", Color3.fromRGB(22, 145, 84), Color3.fromRGB(255, 255, 255))
		end

		-- 3D Car Preview ViewportFrame
		local viewport = Instance.new("ViewportFrame")
		viewport.Size = UDim2.new(1, -14, 0, 96)
		viewport.Position = UDim2.fromOffset(7, 24)
		viewport.ZIndex = 3
		viewport.Parent = card
		populateVehicleViewport(viewport, vehicle)

		-- Bottom-left Brand micro-label
		local brandLabel = Instance.new("TextLabel")
		brandLabel.Size = UDim2.new(1, -20, 0, 13)
		brandLabel.Position = UDim2.new(0, 11, 1, -54)
		brandLabel.BackgroundTransparency = 1
		brandLabel.TextXAlignment = Enum.TextXAlignment.Left
		brandLabel.Text = string.upper(vehicle.Brand or vehicle.Category)
		brandLabel.TextColor3 = GOLD_ACCENT
		brandLabel.Font = Enum.Font.GothamBold
		brandLabel.TextSize = 9
		brandLabel.ZIndex = 4
		brandLabel.Parent = card

		-- Bottom-left Vehicle Name
		local nameLabel = Instance.new("TextLabel")
		nameLabel.Size = UDim2.new(1, -22, 0, 19)
		nameLabel.Position = UDim2.new(0, 11, 1, -41)
		nameLabel.BackgroundTransparency = 1
		nameLabel.TextXAlignment = Enum.TextXAlignment.Left
		nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
		nameLabel.Text = vehicle.Name
		nameLabel.TextColor3 = Color3.fromRGB(246, 244, 239)
		nameLabel.Font = Enum.Font.GothamBold
		nameLabel.TextSize = 13
		nameLabel.ZIndex = 4
		nameLabel.Parent = card

		-- Bottom-left Price or OWNED
		local priceLabel = Instance.new("TextLabel")
		priceLabel.Size = UDim2.new(1, -80, 0, 18)
		priceLabel.Position = UDim2.new(0, 11, 1, -22)
		priceLabel.BackgroundTransparency = 1
		priceLabel.TextXAlignment = Enum.TextXAlignment.Left
		priceLabel.Text = if isOwned then "OWNED" else formatCash(vehicle.Price)
		priceLabel.TextColor3 = if isOwned then Color3.fromRGB(78, 224, 152) else GOLD_BRIGHT
		priceLabel.Font = Enum.Font.GothamBold
		priceLabel.TextSize = 13
		priceLabel.ZIndex = 4
		priceLabel.Parent = card

		-- Subtle bottom-right "VIEW →" hint on hover
		local viewHint = Instance.new("TextLabel")
		viewHint.Size = UDim2.fromOffset(64, 18)
		viewHint.Position = UDim2.new(1, -74, 1, -22)
		viewHint.BackgroundTransparency = 1
		viewHint.TextXAlignment = Enum.TextXAlignment.Right
		viewHint.Text = "VIEW →"
		viewHint.TextColor3 = GOLD_ACCENT
		viewHint.Font = Enum.Font.GothamBold
		viewHint.TextSize = 10
		viewHint.Visible = false
		viewHint.ZIndex = 4
		viewHint.Parent = card

		-- Luxury hover highlight
		card.MouseEnter:Connect(function()
			cardGrad.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(38, 40, 52)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(18, 20, 27)),
			})
			cardStroke.Color = GOLD_BRIGHT
			cardStroke.Transparency = 0.05
			viewHint.Visible = true
		end)
		card.MouseLeave:Connect(function()
			cardGrad.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, CARD_TOP),
				ColorSequenceKeypoint.new(1, CARD_BOT),
			})
			cardStroke.Color = defaultStrokeColor
			cardStroke.Transparency = defaultStrokeTrans
			viewHint.Visible = false
		end)

		card.MouseButton1Click:Connect(function()
			openShowroom(vehicle)
		end)
	end
end

-- ============================================================================
-- CAR SPAWN PLACEMENT MODE (GREEN BOX + BOTTOM CANCEL / SELL BAR)
-- ============================================================================
local placementVehicleId: string? = nil
local placementBox: Part? = nil
local placementOutline: SelectionBox? = nil
local placementGroundCF: CFrame? = nil
local placementValid = false
local placementYaw = 0
local placementStartedAt = 0

local placementBar = Instance.new("Frame")
placementBar.Name = "PlacementBottomBar"
placementBar.Size = UDim2.fromOffset(440, 82)
placementBar.Position = UDim2.new(0.5, -220, 1, -104)
placementBar.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
placementBar.Visible = false
placementBar.ZIndex = 30
placementBar.Parent = screenGui
addCorner(placementBar, 12)
addGradient(placementBar, OBSIDIAN_TOP, OBSIDIAN_BOT, 90)
addStroke(placementBar, GOLD_ACCENT, 1.3, 0.35)

local placementTitleLabel = Instance.new("TextLabel")
placementTitleLabel.Size = UDim2.new(1, -24, 0, 22)
placementTitleLabel.Position = UDim2.fromOffset(12, 8)
placementTitleLabel.BackgroundTransparency = 1
placementTitleLabel.Text = "Click green box on ground to spawn  •  R to rotate"
placementTitleLabel.TextColor3 = Color3.fromRGB(246, 244, 239)
placementTitleLabel.Font = Enum.Font.GothamBold
placementTitleLabel.TextSize = 12
placementTitleLabel.ZIndex = 31
placementTitleLabel.Parent = placementBar

local placementCancelBtn = Instance.new("TextButton")
placementCancelBtn.Name = "PlacementCancelButton"
placementCancelBtn.Size = UDim2.fromOffset(196, 36)
placementCancelBtn.Position = UDim2.fromOffset(16, 36)
placementCancelBtn.BackgroundColor3 = Color3.fromRGB(30, 32, 42)
placementCancelBtn.TextColor3 = Color3.fromRGB(246, 244, 239)
placementCancelBtn.Font = Enum.Font.GothamBold
placementCancelBtn.TextSize = 13
placementCancelBtn.Text = "Cancel"
placementCancelBtn.ZIndex = 32
placementCancelBtn.Parent = placementBar
addCorner(placementCancelBtn, 8)
addStroke(placementCancelBtn, GOLD_ACCENT, 1.1, 0.45)

local placementSellBtn = Instance.new("TextButton")
placementSellBtn.Name = "PlacementSellButton"
placementSellBtn.Size = UDim2.fromOffset(196, 36)
placementSellBtn.Position = UDim2.new(1, -212, 0, 36)
placementSellBtn.BackgroundColor3 = Color3.fromRGB(132, 26, 36)
placementSellBtn.TextColor3 = Color3.fromRGB(255, 242, 242)
placementSellBtn.Font = Enum.Font.GothamBold
placementSellBtn.TextSize = 13
placementSellBtn.Text = "Sell $0"
placementSellBtn.ZIndex = 32
placementSellBtn.Parent = placementBar
addCorner(placementSellBtn, 8)
addStroke(placementSellBtn, Color3.fromRGB(220, 88, 98), 1.1, 0.45)

local function cancelCarPlacement()
	placementVehicleId = nil
	placementGroundCF = nil
	placementValid = false
	placementBar.Visible = false
	if placementBox then
		placementBox:Destroy()
		placementBox = nil
	end
	placementOutline = nil
end

local function getVehicleBoxSize(vehicleData): Vector3
	local folder = previewsFolder or ReplicatedStorage:FindFirstChild("VehiclePreviews")
	local template = folder and folder:FindFirstChild(vehicleData.ModelName)
	if template and template:IsA("Model") then
		local bboxCF, bboxSize = template:GetBoundingBox()
		local currentYaw = -DealershipConfig.GetCarYawAngle(template)
		local carFrame = CFrame.new(bboxCF.Position) * CFrame.Angles(0, currentYaw, 0)

		-- Measure true width (X), height (Y), and length (Z) in the car's own forward-aligned frame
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

		return Vector3.new(
			math.clamp(maxX - minX, 4, 16),
			math.clamp(maxY - minY, 3, 10),
			math.clamp(maxZ - minZ, 8, 24)
		)
	end
	return Vector3.new(7.5, 4.5, 16)
end

local function startCarPlacement(vehicleId: string)
	local vehicle = DealershipConfig.GetVehicleById(vehicleId)
	if not vehicle or ownedSet[vehicle.Id] ~= true then
		return
	end

	cancelCarPlacement()
	garageFrame.Visible = false
	dealershipRoot.Visible = false

	placementVehicleId = vehicle.Id
	placementStartedAt = os.clock()

	-- Extra rotation offset controlled by pressing R (0 = aligned with player's facing direction)
	placementYaw = 0

	local boxSize = getVehicleBoxSize(vehicle)
	local box = Instance.new("Part")
	box.Name = "CarPlacementPreviewBox"
	box.Size = boxSize
	box.Anchored = true
	box.CanCollide = false
	box.CanQuery = false
	box.CanTouch = false
	box.CastShadow = false
	box.Material = Enum.Material.SmoothPlastic
	box.Color = Color3.fromRGB(34, 211, 102)
	box.Transparency = 0.58
	box.Parent = Workspace

	local outline = Instance.new("SelectionBox")
	outline.Adornee = box
	outline.Color3 = Color3.fromRGB(74, 222, 128)
	outline.LineThickness = 0.08
	outline.SurfaceTransparency = 1
	outline.Parent = box

	placementBox = box
	placementOutline = outline

	local sellRefund = math.floor(vehicle.Price * 0.8)
	placementTitleLabel.Text = vehicle.Name .. "  •  Click to spawn in front of you (R to rotate)"
	placementSellBtn.Text = "Sell " .. formatCash(sellRefund)
	placementBar.Visible = true
end

placementCancelBtn.Activated:Connect(function()
	cancelCarPlacement()
end)

placementSellBtn.Activated:Connect(function()
	local vehicleId = placementVehicleId
	if not vehicleId or isBusy or ownedSet[vehicleId] ~= true then
		return
	end
	isBusy = true
	cancelCarPlacement()
	local result = sellVehicleRemote:InvokeServer(vehicleId)
	if result and result.Success then
		currentCash = result.Cash or currentCash
		ownedSet = {}
		for _, id in ipairs(result.OwnedVehicles or {}) do
			ownedSet[id] = true
		end
		activeVehicleId = result.ActiveVehicleId
		selectedGarageVehicleId = nil
		showToast(result.Message, true)
	else
		showToast(result and result.Message or "Could not sell vehicle.", false)
	end
	rebuildAllUIs()
	isBusy = false
end)

RunService.RenderStepped:Connect(function()
	if not placementVehicleId or not placementBox then
		return
	end

	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		placementValid = false
		placementGroundCF = nil
		return
	end

	-- Keep the green box locked directly in front of the player as they walk & turn
	local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	if look.Magnitude < 0.001 then
		look = Vector3.new(0, 0, -1)
	else
		look = look.Unit
	end
	local playerYaw = math.atan2(-look.X, -look.Z)
	local finalYaw = playerYaw + placementYaw

	local frontDist = math.max(12, (placementBox.Size.Z * 0.5) + 6)
	local aheadPos = root.Position + look * frontDist

	-- Raycast straight down onto the ground in front of the player so the box hugs roads & hills
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { placementBox, char }

	local hit = Workspace:Raycast(aheadPos + Vector3.new(0, 12, 0), Vector3.new(0, -45, 0), rayParams)
	if hit then
		local isFlat = hit.Normal.Y >= 0.65
		placementValid = isFlat
		placementGroundCF = CFrame.new(hit.Position) * CFrame.Angles(0, finalYaw, 0)
		placementBox.CFrame = CFrame.new(hit.Position + Vector3.new(0, placementBox.Size.Y * 0.5, 0))
			* CFrame.Angles(0, finalYaw, 0)

		if isFlat then
			placementBox.Color = Color3.fromRGB(34, 211, 102)
			if placementOutline then
				placementOutline.Color3 = Color3.fromRGB(74, 222, 128)
			end
		else
			placementBox.Color = Color3.fromRGB(239, 68, 68)
			if placementOutline then
				placementOutline.Color3 = Color3.fromRGB(248, 113, 113)
			end
		end
	else
		local fallbackPos = Vector3.new(aheadPos.X, root.Position.Y - 3, aheadPos.Z)
		placementValid = true
		placementGroundCF = CFrame.new(fallbackPos) * CFrame.Angles(0, finalYaw, 0)
		placementBox.CFrame = CFrame.new(fallbackPos + Vector3.new(0, placementBox.Size.Y * 0.5, 0))
			* CFrame.Angles(0, finalYaw, 0)
		placementBox.Color = Color3.fromRGB(34, 211, 102)
		if placementOutline then
			placementOutline.Color3 = Color3.fromRGB(74, 222, 128)
		end
	end
end)

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if not placementVehicleId then
		return
	end
	if input.KeyCode == Enum.KeyCode.R then
		placementYaw += math.rad(45)
		return
	end
	if input.KeyCode == Enum.KeyCode.Escape then
		cancelCarPlacement()
		return
	end
	if gameProcessed then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		if os.clock() - placementStartedAt < 0.18 then
			return
		end
		if isBusy then
			return
		end
		if not placementValid or not placementGroundCF then
			showToast("Move the green box onto flat ground closer to you!", false)
			return
		end

		local vehicleId = placementVehicleId
		local chosenCF = placementGroundCF
		isBusy = true
		cancelCarPlacement()

		local result = spawnVehicleRemote:InvokeServer(vehicleId, chosenCF)
		if result and result.Success then
			activeVehicleId = result.ActiveVehicleId
			showToast(result.Message, true)
		else
			showToast(result and result.Message or "Could not spawn vehicle.", false)
		end
		rebuildAllUIs()
		isBusy = false
	end
end)

local rebuildGarageCards: () -> ()

local function rebuildGarageSidebar()
	for _, child in ipairs(garageCategoryList:GetChildren()) do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end

	local cats = { "ALL" }
	local seen = { ALL = true }
	for _, vehicle in ipairs(DealershipConfig.GetVehicleCatalog()) do
		local upperCat = string.upper(vehicle.Category)
		if not seen[upperCat] then
			seen[upperCat] = true
			table.insert(cats, upperCat)
		end
	end

	for index, cat in ipairs(cats) do
		local isSelected = selectedGarageCategory == cat
		local btn = Instance.new("TextButton")
		btn.Name = "GarageCat_" .. cat
		btn.LayoutOrder = index
		btn.Size = UDim2.new(1, -2, 0, 32)
		btn.BackgroundColor3 = if isSelected then Color3.fromRGB(32, 34, 44) else Color3.fromRGB(16, 17, 23)
		btn.TextColor3 = if isSelected then GOLD_BRIGHT else Color3.fromRGB(185, 188, 200)
		btn.Font = Enum.Font.GothamBold
		btn.TextSize = 11
		btn.TextXAlignment = Enum.TextXAlignment.Left
		btn.Text = "    " .. cat
		btn.Parent = garageCategoryList
		addCorner(btn, 7)
		if isSelected then
			addStroke(btn, GOLD_ACCENT, 1.2, 0.25)
			local indicator = Instance.new("Frame")
			indicator.Size = UDim2.new(0, 3, 0, 18)
			indicator.Position = UDim2.new(0, 3, 0.5, -9)
			indicator.BackgroundColor3 = GOLD_BRIGHT
			indicator.BorderSizePixel = 0
			indicator.Parent = btn
			addCorner(indicator, 2)
		else
			addStroke(btn, Color3.fromRGB(48, 52, 64), 1, 0.6)
		end

		btn.Activated:Connect(function()
			selectedGarageCategory = cat
			rebuildGarageCards()
		end)
	end
end

rebuildGarageCards = function()
	rebuildGarageSidebar()

	for _, child in ipairs(garageScroll:GetChildren()) do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end

	despawnButton.Visible = activeVehicleId ~= nil

	local allVehicles = DealershipConfig.GetVehicleCatalog()
	local totalOwned = 0
	for _, vehicle in ipairs(allVehicles) do
		if ownedSet[vehicle.Id] == true then
			totalOwned += 1
		end
	end
	garageCountLabel.Text = string.format("%d/%d", totalOwned, #allVehicles)

	local visibleCount = 0
	for index, vehicle in ipairs(allVehicles) do
		local matchesCat = selectedGarageCategory == "ALL"
			or string.upper(vehicle.Category) == selectedGarageCategory

		if ownedSet[vehicle.Id] == true and matchesCat then
			visibleCount += 1
			if not selectedGarageVehicleId or ownedSet[selectedGarageVehicleId] ~= true then
				selectedGarageVehicleId = vehicle.Id
			end

			local isActive = activeVehicleId == vehicle.Id
			local isSelected = selectedGarageVehicleId == vehicle.Id
			local yearText = string.match(vehicle.Name, "%d%d%d%d") or "2024"

			local card = Instance.new("TextButton")
			card.Name = vehicle.Id
			card.LayoutOrder = index
			card.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
			card.AutoButtonColor = false
			card.Text = ""
			card.ClipsDescendants = true
			card.Parent = garageScroll
			addCorner(card, 10)
			local cardGrad = addGradient(card, CARD_TOP, CARD_BOT, 155)
			local defaultStrokeColor = if isSelected
				then GOLD_BRIGHT
				elseif isActive then Color3.fromRGB(78, 224, 152)
				else Color3.fromRGB(62, 66, 80)
			local defaultStrokeTrans = if isSelected or isActive then 0.08 else 0.55
			local cardStroke = addStroke(
				card,
				defaultStrokeColor,
				if isSelected or isActive then 1.6 else 1.1,
				defaultStrokeTrans
			)

			-- Subtle gold studio floor line
			local floorLine = Instance.new("Frame")
			floorLine.Size = UDim2.new(0.7, 0, 0, 1)
			floorLine.Position = UDim2.new(0.15, 0, 0, 104)
			floorLine.BackgroundColor3 = GOLD_ACCENT
			floorLine.BackgroundTransparency = 0.82
			floorLine.BorderSizePixel = 0
			floorLine.ZIndex = 2
			floorLine.Parent = card

			-- Top-right Year label
			local yearLabel = Instance.new("TextLabel")
			yearLabel.Size = UDim2.fromOffset(48, 18)
			yearLabel.Position = UDim2.new(1, -56, 0, 7)
			yearLabel.BackgroundTransparency = 1
			yearLabel.TextXAlignment = Enum.TextXAlignment.Right
			yearLabel.Text = yearText
			yearLabel.TextColor3 = Color3.fromRGB(178, 182, 196)
			yearLabel.Font = Enum.Font.GothamBold
			yearLabel.TextSize = 11
			yearLabel.ZIndex = 4
			yearLabel.Parent = card

			-- Top-left ACTIVE badge when spawned
			if isActive then
				local activeBadge = Instance.new("TextLabel")
				activeBadge.Size = UDim2.fromOffset(58, 18)
				activeBadge.Position = UDim2.fromOffset(8, 7)
				activeBadge.BackgroundColor3 = GOLD_ACCENT
				activeBadge.TextColor3 = Color3.fromRGB(14, 14, 18)
				activeBadge.Font = Enum.Font.GothamBold
				activeBadge.TextSize = 9
				activeBadge.Text = "ACTIVE"
				activeBadge.ZIndex = 5
				activeBadge.Parent = card
				addCorner(activeBadge, 5)
			end

			-- 3D Car Preview
			local thumb = Instance.new("ViewportFrame")
			thumb.Size = UDim2.new(1, -12, 0, 86)
			thumb.Position = UDim2.fromOffset(6, 20)
			thumb.ZIndex = 3
			thumb.Parent = card
			populateVehicleViewport(thumb, vehicle, vehicleColors[vehicle.Id], vehicleFinishes[vehicle.Id])

			-- Bottom-left Brand (gold micro-label) + Model Name (platinum bold)
			local brandLabel = Instance.new("TextLabel")
			brandLabel.Size = UDim2.new(1, -18, 0, 13)
			brandLabel.Position = UDim2.new(0, 10, 1, -35)
			brandLabel.BackgroundTransparency = 1
			brandLabel.TextXAlignment = Enum.TextXAlignment.Left
			brandLabel.Text = string.upper(vehicle.Brand or vehicle.Category)
			brandLabel.TextColor3 = GOLD_ACCENT
			brandLabel.Font = Enum.Font.GothamBold
			brandLabel.TextSize = 9
			brandLabel.ZIndex = 4
			brandLabel.Parent = card

			local nameLabel = Instance.new("TextLabel")
			nameLabel.Size = UDim2.new(1, -18, 0, 18)
			nameLabel.Position = UDim2.new(0, 10, 1, -21)
			nameLabel.BackgroundTransparency = 1
			nameLabel.TextXAlignment = Enum.TextXAlignment.Left
			nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
			nameLabel.Text = vehicle.Name
			nameLabel.TextColor3 = Color3.fromRGB(246, 244, 239)
			nameLabel.Font = Enum.Font.GothamBold
			nameLabel.TextSize = 12
			nameLabel.ZIndex = 4
			nameLabel.Parent = card

			card.MouseEnter:Connect(function()
				cardGrad.Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(38, 40, 52)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(18, 20, 27)),
				})
				cardStroke.Color = GOLD_BRIGHT
				cardStroke.Transparency = 0.05
			end)
			card.MouseLeave:Connect(function()
				cardGrad.Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, CARD_TOP),
					ColorSequenceKeypoint.new(1, CARD_BOT),
				})
				cardStroke.Color = defaultStrokeColor
				cardStroke.Transparency = defaultStrokeTrans
			end)

			card.Activated:Connect(function()
				selectedGarageVehicleId = vehicle.Id
				startCarPlacement(vehicle.Id)
			end)
		end
	end

	emptyGarageLabel.Visible = visibleCount == 0
end

rebuildAllUIs = function()
	hudCashLabel.Text = formatCash(currentCash)
	rebuildSidebar()
	rebuildDealershipGrid()
	rebuildGarageCards()
end

local function syncPlayerData()
	local data = getPlayerDataRemote:InvokeServer()
	if data then
		currentCash = data.Cash or 0
		ownedSet = {}
		for _, id in ipairs(data.OwnedVehicles or {}) do
			ownedSet[id] = true
		end
		vehicleColors = {}
		if type(data.VehicleColors) == "table" then
			for id, rgb in pairs(data.VehicleColors) do
				if type(rgb) == "table" and #rgb == 3 then
					vehicleColors[id] = Color3.fromRGB(rgb[1], rgb[2], rgb[3])
				end
			end
		end
		vehicleFinishes = {}
		if type(data.VehicleFinishes) == "table" then
			for id, finish in pairs(data.VehicleFinishes) do
				vehicleFinishes[id] = tostring(finish)
			end
		end
		activeVehicleId = data.ActiveVehicleId
	end
end

local function findFallbackKioskPart(): BasePart?
	local kiosk = Workspace:FindFirstChild("DealershipKiosk", true)
	if not kiosk then
		return nil
	end
	if kiosk:IsA("BasePart") then
		return kiosk
	end
	if kiosk:IsA("Model") then
		return kiosk.PrimaryPart or kiosk:FindFirstChildWhichIsA("BasePart", true)
	end
	return nil
end

-- Filter / Search / Sort Controls
searchBox:GetPropertyChangedSignal("Text"):Connect(function()
	searchQuery = searchBox.Text
	rebuildDealershipGrid()
end)

showOwnedButton.MouseButton1Click:Connect(function()
	showOwned = not showOwned
	rebuildDealershipGrid()
end)

sortButton.MouseButton1Click:Connect(function()
	sortMode = (sortMode % #SORT_LABELS) + 1
	rebuildDealershipGrid()
end)

-- Open Dealership (E prompt only)
openDealershipEvent.OnClientEvent:Connect(function(kioskPart)
	cancelCarPlacement()
	syncPlayerData()
	activeKioskPart = if kioskPart and kioskPart:IsA("BasePart") then kioskPart else findFallbackKioskPart()
	garageFrame.Visible = false
	spawnCarsToggle.Visible = false
	rebuildAllUIs()
	dealershipRoot.Visible = true
end)

dealershipCloseButton.MouseButton1Click:Connect(function()
	closeDealership()
end)

-- Toggle side "MY GARAGE" window
spawnCarsToggle.MouseButton1Click:Connect(function()
	cancelCarPlacement()
	if garageFrame.Visible then
		garageFrame.Visible = false
	else
		closeDealership()
		syncPlayerData()
		rebuildAllUIs()
		garageFrame.Visible = true
	end
end)

garageCloseButton.MouseButton1Click:Connect(function()
	garageFrame.Visible = false
end)

despawnButton.MouseButton1Click:Connect(function()
	if isBusy then
		return
	end
	isBusy = true
	local result = despawnVehicleRemote:InvokeServer()
	if result and result.Success then
		activeVehicleId = nil
		showToast(result.Message, true)
	else
		showToast(result and result.Message or "Could not despawn.", false)
	end
	rebuildAllUIs()
	isBusy = false
end)

-- Auto-close the dealership & showroom UI if the player moves more than 10 studs away from the kiosk
RunService.Heartbeat:Connect(function()
	if not dealershipRoot.Visible and not showroomRoot.Visible then
		return
	end

	local kiosk = activeKioskPart
	if not kiosk or not kiosk.Parent then
		closeDealership()
		return
	end

	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		closeDealership()
		return
	end

	if (root.Position - kiosk.Position).Magnitude > MAX_KIOSK_DISTANCE then
		closeDealership()
	end
end)

-- Live sync for the Bottom-Right Cash HUD on join & whenever leaderstats.Cash changes
task.spawn(function()
	syncPlayerData()
	hudCashLabel.Text = formatCash(currentCash)

	-- Keep the showroom in sync when new car Models are added/removed while playing (Studio drag-and-drop)
	local previews = previewsFolder or ReplicatedStorage:FindFirstChild("VehiclePreviews")
	if previews then
		local refreshToken = 0
		local function refreshCatalogSoon()
			refreshToken += 1
			local myToken = refreshToken
			task.delay(0.35, function()
				if myToken ~= refreshToken then
					return
				end
				DealershipConfig.RefreshVehicleCatalog()
				rebuildAllUIs()
			end)
		end
		previews.ChildAdded:Connect(refreshCatalogSoon)
		previews.ChildRemoved:Connect(refreshCatalogSoon)
	end

	local leaderstats = player:WaitForChild("leaderstats", 15)
	if leaderstats then
		local cashVal = leaderstats:WaitForChild("Cash", 15)
		if cashVal and cashVal:IsA("IntValue") or (cashVal and cashVal:IsA("NumberValue")) then
			currentCash = cashVal.Value
			hudCashLabel.Text = formatCash(currentCash)
			dealershipCashLabel.Text = formatCash(currentCash)
			cashVal:GetPropertyChangedSignal("Value"):Connect(function()
				currentCash = cashVal.Value
				hudCashLabel.Text = formatCash(currentCash)
				dealershipCashLabel.Text = formatCash(currentCash)
			end)
		end
	end
end)
