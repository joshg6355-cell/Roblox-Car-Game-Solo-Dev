-- Destination in Roblox Studio: StarterPlayer > StarterPlayerScripts > LocalScript named "CustomizationClient"

local ContextActionService = game:GetService("ContextActionService")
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
local remotesFolder = ReplicatedStorage:WaitForChild("CustomizationRemotes")
local previewsFolder = ReplicatedStorage:WaitForChild("VehiclePreviews", 10)

local enterWorkshopEvent = remotesFolder:WaitForChild("EnterWorkshop") :: RemoteEvent
local exitWorkshopEvent = remotesFolder:WaitForChild("ExitWorkshop") :: RemoteEvent
local workshopPromptEvent = remotesFolder:WaitForChild("WorkshopPrompt") :: RemoteEvent
local enterWorkshopRequestEvent = remotesFolder:WaitForChild("EnterWorkshopRequest") :: RemoteEvent
local applyCustomizationRemote = remotesFolder:WaitForChild("ApplyCustomization") :: RemoteFunction

-- Shared Obsidian & Crisp White palette (matches Dealership & Showroom UI)
local WHITE_ACCENT = Color3.fromRGB(232, 235, 244)
local WHITE_BRIGHT = Color3.fromRGB(255, 255, 255)
local OBSIDIAN_TOP = Color3.fromRGB(20, 22, 28)
local OBSIDIAN_BOT = Color3.fromRGB(10, 11, 15)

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

local function colorsNearlyEqual(a: Color3?, b: Color3?): boolean
	if not a or not b then
		return a == b
	end
	return math.abs(a.R - b.R) < 0.02 and math.abs(a.G - b.G) < 0.02 and math.abs(a.B - b.B) < 0.02
end

-- ============================================================================
-- SCREEN GUI & WORKSHOP OVERLAYS
-- ============================================================================
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "CustomizationWorkshopUI"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.DisplayOrder = 110
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Global
screenGui.Parent = playerGui

-- ============================================================================
-- FOCUS MODE: hide every other HUD while inside the Tuning Workshop
-- (Cash HUD, MY GARAGE, JOB SELECTOR, job bar, gauge cluster, etc. come back on exit)
-- ============================================================================
local focusHiddenGuis: { ScreenGui } = {}
local focusModeActive = false
local focusGuiAddedConn: RBXScriptConnection? = nil

local PROTECTED_FOCUS_GUIS = {
	CustomizationWorkshopUI = true,
	JGMainMenuGui = true,
	-- JGAdminGui is intentionally NOT protected: the admin panel hides
	-- while the tuning workshop is open and returns when it closes.
}

local function enterFocusMode()
	if focusModeActive then
		return
	end
	focusModeActive = true
	focusHiddenGuis = {}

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
end

local workshopRoot = Instance.new("Frame")
workshopRoot.Name = "WorkshopRoot"
workshopRoot.Size = UDim2.fromScale(1, 1)
workshopRoot.BackgroundTransparency = 1
workshopRoot.Visible = false
workshopRoot.ZIndex = 30
workshopRoot.Parent = screenGui

-- Full-screen drag layer behind panels for 360-degree camera orbit
local dragLayer = Instance.new("TextButton")
dragLayer.Name = "WorkshopDragLayer"
dragLayer.Size = UDim2.fromScale(1, 1)
dragLayer.BackgroundTransparency = 1
dragLayer.Text = ""
dragLayer.AutoButtonColor = false
dragLayer.ZIndex = 31
dragLayer.Parent = workshopRoot

-- Toast notification
local toastLabel = Instance.new("TextLabel")
toastLabel.Size = UDim2.fromOffset(360, 40)
toastLabel.Position = UDim2.new(0.5, -180, 0, 52)
toastLabel.BackgroundColor3 = Color3.fromRGB(16, 18, 24)
toastLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
toastLabel.Font = Enum.Font.GothamBold
toastLabel.TextSize = 14
toastLabel.Text = ""
toastLabel.Visible = false
toastLabel.ZIndex = 60
toastLabel.Parent = screenGui
addCorner(toastLabel, 10)
local toastStroke = addStroke(toastLabel, WHITE_ACCENT, 1.2, 0.3)

local function showToast(msg: string, isSuccess: boolean)
	toastLabel.Text = msg
	toastStroke.Color = if isSuccess then Color3.fromRGB(78, 224, 152) else Color3.fromRGB(239, 68, 68)
	toastLabel.Visible = true
	task.delay(3, function()
		if toastLabel.Text == msg then
			toastLabel.Visible = false
		end
	end)
end

-- ============================================================================
-- BOTTOM-OF-SCREEN "ENTER CUSTOMIZATION" PROMPT
-- Shown while your own car sits on the CustomizationShop pad. Press E, tap the
-- pill, or press gamepad X to open the workshop. The server decides visibility
-- (it knows the car is really parked there), this just renders it.
-- ============================================================================
-- Declared here so the prompt can guard against mid-transition presses; the
-- workshop flow below assigns this same variable instead of redeclaring it.
local isWorkshopTransitioning = false

local entryPrompt = Instance.new("Frame")
entryPrompt.Name = "WorkshopEntryPrompt"
entryPrompt.AnchorPoint = Vector2.new(0.5, 1)
entryPrompt.Size = UDim2.fromOffset(376, 68)
entryPrompt.Position = UDim2.new(0.5, 0, 1, -96)
entryPrompt.BackgroundColor3 = Color3.fromRGB(10, 11, 15)
entryPrompt.BackgroundTransparency = 0.04
entryPrompt.BorderSizePixel = 0
entryPrompt.Visible = false
entryPrompt.ZIndex = 95
entryPrompt.Parent = screenGui
addCorner(entryPrompt, 14)
local entryPromptStroke = addStroke(entryPrompt, WHITE_ACCENT, 1.2, 0.35)
entryPromptStroke.ZIndex = 96

-- Clickable layer so touch and mouse users can tap the pill
local entryPromptButton = Instance.new("TextButton")
entryPromptButton.Name = "EntryPromptButton"
entryPromptButton.Size = UDim2.fromScale(1, 1)
entryPromptButton.BackgroundTransparency = 1
entryPromptButton.Text = ""
entryPromptButton.AutoButtonColor = false
entryPromptButton.ZIndex = 99
entryPromptButton.Parent = entryPrompt

-- Thin crisp white accent bar on the left edge
local entryPromptAccent = Instance.new("Frame")
entryPromptAccent.Name = "Accent"
entryPromptAccent.Size = UDim2.new(0, 3, 1, -26)
entryPromptAccent.Position = UDim2.new(0, 0, 0.5, -1)
entryPromptAccent.AnchorPoint = Vector2.new(0, 0.5)
entryPromptAccent.BackgroundColor3 = WHITE_BRIGHT
entryPromptAccent.BorderSizePixel = 0
entryPromptAccent.ZIndex = 96
entryPromptAccent.Parent = entryPrompt
addCorner(entryPromptAccent, 2)

-- "E" keycap
local entryPromptKey = Instance.new("Frame")
entryPromptKey.Name = "Keycap"
entryPromptKey.Size = UDim2.fromOffset(36, 36)
entryPromptKey.Position = UDim2.new(0, 18, 0.5, 0)
entryPromptKey.AnchorPoint = Vector2.new(0, 0.5)
entryPromptKey.BackgroundColor3 = Color3.fromRGB(26, 29, 37)
entryPromptKey.BorderSizePixel = 0
entryPromptKey.ZIndex = 96
entryPromptKey.Parent = entryPrompt
addCorner(entryPromptKey, 9)
addStroke(entryPromptKey, WHITE_ACCENT, 1, 0.45)

local entryPromptKeyLabel = Instance.new("TextLabel")
entryPromptKeyLabel.Size = UDim2.fromScale(1, 1)
entryPromptKeyLabel.BackgroundTransparency = 1
entryPromptKeyLabel.Text = "E"
entryPromptKeyLabel.TextColor3 = WHITE_BRIGHT
entryPromptKeyLabel.Font = Enum.Font.GothamBlack
entryPromptKeyLabel.TextSize = 16
entryPromptKeyLabel.ZIndex = 97
entryPromptKeyLabel.Parent = entryPromptKey

local entryPromptTitle = Instance.new("TextLabel")
entryPromptTitle.Name = "Title"
entryPromptTitle.Size = UDim2.new(1, -160, 0, 18)
entryPromptTitle.Position = UDim2.fromOffset(66, 14)
entryPromptTitle.BackgroundTransparency = 1
entryPromptTitle.TextXAlignment = Enum.TextXAlignment.Left
entryPromptTitle.Text = "ENTER CUSTOMIZATION"
entryPromptTitle.TextColor3 = WHITE_BRIGHT
entryPromptTitle.Font = Enum.Font.GothamBold
entryPromptTitle.TextSize = 14
entryPromptTitle.ZIndex = 97
entryPromptTitle.Parent = entryPrompt

local entryPromptSub = Instance.new("TextLabel")
entryPromptSub.Name = "Subtitle"
entryPromptSub.Size = UDim2.new(1, -160, 0, 16)
entryPromptSub.Position = UDim2.fromOffset(66, 34)
entryPromptSub.BackgroundTransparency = 1
entryPromptSub.TextXAlignment = Enum.TextXAlignment.Left
entryPromptSub.TextTruncate = Enum.TextTruncate.AtEnd
entryPromptSub.Text = "TUNING WORKSHOP"
entryPromptSub.TextColor3 = Color3.fromRGB(158, 163, 178)
entryPromptSub.Font = Enum.Font.GothamMedium
entryPromptSub.TextSize = 10
entryPromptSub.ZIndex = 97
entryPromptSub.Parent = entryPrompt

local entryPromptHint = Instance.new("TextLabel")
entryPromptHint.Name = "Hint"
entryPromptHint.Size = UDim2.fromOffset(84, 16)
entryPromptHint.Position = UDim2.new(1, -96, 0.5, 10)
entryPromptHint.BackgroundTransparency = 1
entryPromptHint.TextXAlignment = Enum.TextXAlignment.Right
entryPromptHint.Text = ""
entryPromptHint.TextColor3 = Color3.fromRGB(140, 145, 160)
entryPromptHint.Font = Enum.Font.GothamMedium
entryPromptHint.TextSize = 10
entryPromptHint.ZIndex = 97
entryPromptHint.Parent = entryPrompt

local entryPromptVisible = false
local entryPromptHideToken = 0

local function hideEntryPrompt(instant: boolean?)
	entryPromptVisible = false
	entryPromptKeyLabel.Text = "E"
	entryPromptTitle.Text = "ENTER CUSTOMIZATION"
	entryPromptHint.Text = ""
	entryPromptHideToken += 1
	local token = entryPromptHideToken
	if instant or not entryPrompt.Visible then
		entryPrompt.Visible = false
		entryPrompt.Position = UDim2.new(0.5, 0, 1, -96)
		return
	end
	TweenService:Create(
		entryPrompt,
		TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ Position = UDim2.new(0.5, 0, 1, -60) }
	):Play()
	task.delay(0.2, function()
		if token == entryPromptHideToken then
			entryPrompt.Visible = false
			entryPrompt.Position = UDim2.new(0.5, 0, 1, -96)
		end
	end)
end

local function showEntryPrompt(payload)
	if workshopRoot.Visible or isWorkshopTransitioning then
		return
	end
	entryPromptHideToken += 1
	entryPromptTitle.Text = "ENTER CUSTOMIZATION"
	entryPromptSub.Text = if type(payload.VehicleName) == "string"
		then string.upper(payload.VehicleName)
		else "TUNING WORKSHOP"
	entryPromptKeyLabel.Text = if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
		then "TAP"
		else "E"
	entryPromptKey.Size = if entryPromptKeyLabel.Text == "TAP"
		then UDim2.fromOffset(44, 36)
		else UDim2.fromOffset(36, 36)
	entryPromptHint.Text = if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
		then ""
		else "OPEN STUDIO"
	entryPromptVisible = true
	entryPrompt.Visible = true
	entryPrompt.Position = UDim2.new(0.5, 0, 1, -60)
	TweenService:Create(
		entryPrompt,
		TweenInfo.new(0.26, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Position = UDim2.new(0.5, 0, 1, -96) }
	):Play()
end

local function requestEntry()
	if not entryPromptVisible or workshopRoot.Visible or isWorkshopTransitioning then
		return
	end
	-- Hide immediately so a double press cannot queue two entries
	entryPromptVisible = false
	entryPromptButton.Active = false
	task.delay(1.5, function()
		entryPromptButton.Active = true
	end)
	hideEntryPrompt()
	enterWorkshopRequestEvent:FireServer()
end

entryPromptButton.Activated:Connect(requestEntry)

workshopPromptEvent.OnClientEvent:Connect(function(payload)
	if type(payload) ~= "table" then
		return
	end
	if payload.Visible == true then
		showEntryPrompt(payload)
	else
		hideEntryPrompt()
	end
end)

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then
		return
	end
	if not entryPromptVisible then
		return
	end
	if
		input.KeyCode == Enum.KeyCode.E
		or input.KeyCode == Enum.KeyCode.ButtonX
	then
		requestEntry()
	end
end)

workshopRoot:GetPropertyChangedSignal("Visible"):Connect(function()
	if workshopRoot.Visible then
		hideEntryPrompt(true)
	end
end)

-- Top-right "<  EXIT SHOP" button (no UIGradient on TextButton so text stays pure white)
local exitButton = Instance.new("TextButton")
exitButton.Size = UDim2.fromOffset(172, 42)
exitButton.Position = UDim2.new(1, -196, 0, 52)
exitButton.BackgroundColor3 = Color3.fromRGB(14, 15, 20)
exitButton.BackgroundTransparency = 0.04
exitButton.TextColor3 = Color3.fromRGB(255, 255, 255)
exitButton.Font = Enum.Font.GothamBold
exitButton.TextSize = 12
exitButton.Text = "<   EXIT SHOP"
exitButton.ZIndex = 35
exitButton.Parent = workshopRoot
addCorner(exitButton, 10)
addStroke(exitButton, WHITE_ACCENT, 1.2, 0.35)

-- Left Customization Panel (Ultra-Luxury Obsidian & Crisp White — JG Motorsports)
local leftPanel = Instance.new("Frame")
leftPanel.Name = "WorkshopLeftPanel"
leftPanel.Size = UDim2.fromOffset(348, 562)
leftPanel.Position = UDim2.new(0, 22, 0.5, -281)
leftPanel.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
leftPanel.BackgroundTransparency = 0.03
leftPanel.ClipsDescendants = true
leftPanel.Active = true
leftPanel.ZIndex = 34
leftPanel.Parent = workshopRoot
addCorner(leftPanel, 14)
addGradient(leftPanel, Color3.fromRGB(14, 15, 21), Color3.fromRGB(8, 9, 13), 145)
addStroke(leftPanel, WHITE_ACCENT, 1.2, 0.38)

local topTrim = Instance.new("Frame")
topTrim.Size = UDim2.new(1, 0, 0, 2)
topTrim.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
topTrim.BorderSizePixel = 0
topTrim.ZIndex = 35
topTrim.Parent = leftPanel
addGradient(topTrim, Color3.fromRGB(120, 126, 142), WHITE_BRIGHT, 0)

local workshopCaption = Instance.new("TextLabel")
workshopCaption.Size = UDim2.new(1, -110, 0, 14)
workshopCaption.Position = UDim2.fromOffset(16, 14)
workshopCaption.BackgroundTransparency = 1
workshopCaption.TextXAlignment = Enum.TextXAlignment.Left
workshopCaption.Text = "JG MOTORSPORTS  •  CUSTOMS"
workshopCaption.TextColor3 = Color3.fromRGB(158, 164, 180)
workshopCaption.Font = Enum.Font.GothamBold
workshopCaption.TextSize = 9
workshopCaption.ZIndex = 35
workshopCaption.Parent = leftPanel

local liveBadge = Instance.new("TextLabel")
liveBadge.Size = UDim2.fromOffset(72, 18)
liveBadge.Position = UDim2.new(1, -86, 0, 12)
liveBadge.BackgroundColor3 = Color3.fromRGB(24, 27, 36)
liveBadge.TextColor3 = WHITE_BRIGHT
liveBadge.Font = Enum.Font.GothamBold
liveBadge.TextSize = 9
liveBadge.Text = "LIVE 3D"
liveBadge.ZIndex = 35
liveBadge.Parent = leftPanel
addCorner(liveBadge, 6)
addStroke(liveBadge, WHITE_ACCENT, 1, 0.55)

local carNameLabel = Instance.new("TextLabel")
carNameLabel.Size = UDim2.new(1, -32, 0, 26)
carNameLabel.Position = UDim2.fromOffset(16, 31)
carNameLabel.BackgroundTransparency = 1
carNameLabel.TextXAlignment = Enum.TextXAlignment.Left
carNameLabel.TextTruncate = Enum.TextTruncate.AtEnd
carNameLabel.Text = "Vehicle"
carNameLabel.TextColor3 = WHITE_BRIGHT
carNameLabel.Font = Enum.Font.GothamBlack
carNameLabel.TextSize = 18
carNameLabel.ZIndex = 35
carNameLabel.Parent = leftPanel

local headerDivider = Instance.new("Frame")
headerDivider.Size = UDim2.new(1, -32, 0, 1)
headerDivider.Position = UDim2.fromOffset(16, 62)
headerDivider.BackgroundColor3 = WHITE_ACCENT
headerDivider.BackgroundTransparency = 0.78
headerDivider.BorderSizePixel = 0
headerDivider.ZIndex = 35
headerDivider.Parent = leftPanel

-- 6 Category Tabs in a clean 3x2 grid: PAINT | WHEELS | BODYKITS / STANCE | INTERIOR | PLATE
local tabRow = Instance.new("Frame")
tabRow.Size = UDim2.new(1, -32, 0, 62)
tabRow.Position = UDim2.fromOffset(16, 70)
tabRow.BackgroundTransparency = 1
tabRow.ZIndex = 35
tabRow.Parent = leftPanel

local tabRowLayout = Instance.new("UIGridLayout")
tabRowLayout.CellSize = UDim2.new(1 / 3, -4, 0, 28)
tabRowLayout.CellPadding = UDim2.fromOffset(6, 6)
tabRowLayout.SortOrder = Enum.SortOrder.LayoutOrder
tabRowLayout.Parent = tabRow

-- Scrollable content area for active tab
local tabContent = Instance.new("ScrollingFrame")
tabContent.Name = "TabContent"
tabContent.Size = UDim2.new(1, -24, 1, -206)
tabContent.Position = UDim2.fromOffset(12, 140)
tabContent.BackgroundTransparency = 1
tabContent.BorderSizePixel = 0
tabContent.ScrollBarThickness = 4
tabContent.ScrollBarImageColor3 = WHITE_ACCENT
tabContent.AutomaticCanvasSize = Enum.AutomaticSize.Y
tabContent.CanvasSize = UDim2.fromOffset(0, 0)
tabContent.ZIndex = 35
tabContent.Parent = leftPanel

-- Quick Camera Angle Presets Bar
local camPresetRow = Instance.new("Frame")
camPresetRow.Size = UDim2.new(1, -32, 0, 24)
camPresetRow.Position = UDim2.new(0, 16, 1, -58)
camPresetRow.BackgroundTransparency = 1
camPresetRow.ZIndex = 35
camPresetRow.Parent = leftPanel

local camPresetLayout = Instance.new("UIListLayout")
camPresetLayout.FillDirection = Enum.FillDirection.Horizontal
camPresetLayout.Padding = UDim.new(0, 6)
camPresetLayout.SortOrder = Enum.SortOrder.LayoutOrder
camPresetLayout.Parent = camPresetRow

local dragHint = Instance.new("TextLabel")
dragHint.Size = UDim2.new(1, -32, 0, 22)
dragHint.Position = UDim2.new(0, 16, 1, -28)
dragHint.BackgroundColor3 = Color3.fromRGB(18, 20, 28)
dragHint.TextColor3 = Color3.fromRGB(168, 174, 190)
dragHint.Font = Enum.Font.GothamMedium
dragHint.TextSize = 10
dragHint.Text = "Drag anywhere to orbit 360°  •  Select angle above"
dragHint.ZIndex = 35
dragHint.Parent = leftPanel
addCorner(dragHint, 6)
addStroke(dragHint, WHITE_ACCENT, 1, 0.74)

-- Bottom-Center Elevated Total Cost + Apply & Pay Bar
local checkoutBar = Instance.new("Frame")
checkoutBar.Name = "WorkshopCheckoutBar"
checkoutBar.Size = UDim2.fromOffset(440, 64)
checkoutBar.Position = UDim2.new(0.5, -220, 1, -86)
checkoutBar.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
checkoutBar.BackgroundTransparency = 0.03
checkoutBar.ZIndex = 35
checkoutBar.Parent = workshopRoot
addCorner(checkoutBar, 14)
addGradient(checkoutBar, Color3.fromRGB(15, 17, 23), Color3.fromRGB(9, 10, 14), 90)
addStroke(checkoutBar, WHITE_ACCENT, 1.2, 0.35)

local checkoutCaption = Instance.new("TextLabel")
checkoutCaption.Size = UDim2.new(0.46, -12, 0, 14)
checkoutCaption.Position = UDim2.fromOffset(18, 10)
checkoutCaption.BackgroundTransparency = 1
checkoutCaption.TextXAlignment = Enum.TextXAlignment.Left
checkoutCaption.TextColor3 = Color3.fromRGB(155, 162, 178)
checkoutCaption.Font = Enum.Font.GothamBold
checkoutCaption.TextSize = 9
checkoutCaption.Text = "UPGRADE TOTAL"
checkoutCaption.ZIndex = 36
checkoutCaption.Parent = checkoutBar

local totalCostLabel = Instance.new("TextLabel")
totalCostLabel.Size = UDim2.new(0.46, -12, 0, 28)
totalCostLabel.Position = UDim2.fromOffset(18, 24)
totalCostLabel.BackgroundTransparency = 1
totalCostLabel.TextXAlignment = Enum.TextXAlignment.Left
totalCostLabel.TextColor3 = WHITE_BRIGHT
totalCostLabel.Font = Enum.Font.GothamBlack
totalCostLabel.TextSize = 21
totalCostLabel.Text = "$0"
totalCostLabel.ZIndex = 36
totalCostLabel.Parent = checkoutBar

local applyButton = Instance.new("TextButton")
applyButton.Size = UDim2.new(0.50, -14, 1, -16)
applyButton.Position = UDim2.new(0.50, 4, 0, 8)
applyButton.BackgroundColor3 = Color3.fromRGB(248, 249, 252)
applyButton.TextColor3 = Color3.fromRGB(12, 13, 18)
applyButton.Font = Enum.Font.GothamBlack
applyButton.TextSize = 14
applyButton.Text = "APPLY & PAY"
applyButton.ZIndex = 36
applyButton.Parent = checkoutBar
addCorner(applyButton, 10)

-- ============================================================================
-- 3D WORKSHOP STUDIO BAY & STATE
-- ============================================================================
local WORKSHOP_ORIGIN = Vector3.new(0, 4400, 0)
local activeTab = "PAINT"
local activeVehicleData = nil
local isBusy = false

-- Original (saved) vs currently previewed customization state
local savedPaintColor = Color3.fromRGB(245, 245, 248)
local savedPaintFinish = "Gloss"
local savedWheelColor: Color3? = nil
local savedWheelStyle = "Stock"
local savedBodykit = "Stock"
local savedFrontSusp = 0
local savedRearSusp = 0
local savedFrontOffset = 0
local savedRearOffset = 0
local savedFrontCamber = 0
local savedRearCamber = 0
local savedPlateText = ""
local savedPlateStyle = "ClassicWhite"
local savedPlatePosX = 0
local savedPlatePosY = 0
local savedPlatePosZ = 0
local savedPlateTilt = 0
local savedInteriorColor: Color3? = nil
local savedInteriorMaterial = "Leather"
local savedInteriorAmbient = "Off"

local chosenPaintColor = savedPaintColor
local chosenPaintFinish = savedPaintFinish
local chosenWheelColor: Color3? = nil
local chosenWheelStyle = savedWheelStyle
local chosenBodykit = savedBodykit
local chosenFrontSusp = 0
local chosenRearSusp = 0
local chosenFrontOffset = 0
local chosenRearOffset = 0
local chosenFrontCamber = 0
local chosenRearCamber = 0
local chosenPlateText = ""
local chosenPlateStyle = "ClassicWhite"
local chosenPlatePosX = 0
local chosenPlatePosY = 0
local chosenPlatePosZ = 0
local chosenPlateTilt = 0
local chosenInteriorColor: Color3? = nil
local chosenInteriorMaterial = "Leather"
local chosenInteriorAmbient = "Off"
local workshopLiveFrontClearance: number? = nil
local workshopLiveRearClearance: number? = nil

local workshopStudioModel: Model? = nil
local workshopCarModel: Model? = nil
local workshopTargetPos = WORKSHOP_ORIGIN + Vector3.new(0, 2, 0)
local workshopCameraDistance = 16
local workshopCameraZoom = 1.0
local workshopOrbitAngle = math.rad(-135)
local workshopPitchHeight = 0.26
local isDragging = false
local lastDragX = 0
local lastDragY = 0

-- Wire quick camera angle preset pills (car faces -Z, rear is +Z, driver side is -X)
local CAM_PRESETS = {
	{ Label = "3/4", Angle = math.rad(-135), Pitch = 0.25, Zoom = 1.0 },
	{ Label = "SIDE", Angle = math.rad(180), Pitch = 0.14, Zoom = 0.98 },
	{ Label = "REAR", Angle = math.rad(84), Pitch = 0.18, Zoom = 0.90 },
	{ Label = "CABIN", Angle = math.rad(-148), Pitch = 0.34, Zoom = 0.48 },
}
for index, preset in ipairs(CAM_PRESETS) do
	local pBtn = Instance.new("TextButton")
	pBtn.LayoutOrder = index
	pBtn.Size = UDim2.new(0.25, -4.5, 1, 0)
	pBtn.BackgroundColor3 = Color3.fromRGB(20, 22, 30)
	pBtn.TextColor3 = Color3.fromRGB(208, 212, 226)
	pBtn.Font = Enum.Font.GothamBold
	pBtn.TextSize = 10
	pBtn.Text = preset.Label
	pBtn.ZIndex = 36
	pBtn.Parent = camPresetRow
	addCorner(pBtn, 6)
	addStroke(pBtn, WHITE_ACCENT, 1, 0.65)
	pBtn.Activated:Connect(function()
		workshopOrbitAngle = preset.Angle
		workshopPitchHeight = preset.Pitch
		workshopCameraZoom = preset.Zoom
	end)
end

local savedLightingState: { [string]: any }? = nil
local savedCameraType: Enum.CameraType? = nil
local savedCameraFOV: number? = nil
local workshopBloom: BloomEffect? = nil
local workshopColorCorrection: ColorCorrectionEffect? = nil
local workshopDOF: DepthOfFieldEffect? = nil

local function applyWorkshopLighting()
	if not savedLightingState then
		savedLightingState = {
			ClockTime = Lighting.ClockTime,
			Brightness = Lighting.Brightness,
			Ambient = Lighting.Ambient,
			OutdoorAmbient = Lighting.OutdoorAmbient,
			EnvironmentSpecularScale = Lighting.EnvironmentSpecularScale,
			EnvironmentDiffuseScale = Lighting.EnvironmentDiffuseScale,
			GlobalShadows = Lighting.GlobalShadows,
			ShadowSoftness = Lighting.ShadowSoftness,
			ExposureCompensation = Lighting.ExposureCompensation,
			ColorShift_Top = Lighting.ColorShift_Top,
			ColorShift_Bottom = Lighting.ColorShift_Bottom,
		}
	end

	-- Realistic luxury dark automotive photography studio lighting (moody & controlled, zero glare)
	Lighting.ClockTime = 0
	Lighting.Brightness = 0.12
	Lighting.Ambient = Color3.fromRGB(10, 11, 15)
	Lighting.OutdoorAmbient = Color3.fromRGB(6, 7, 10)
	Lighting.EnvironmentSpecularScale = 0.85
	Lighting.EnvironmentDiffuseScale = 0.35
	Lighting.GlobalShadows = true
	Lighting.ShadowSoftness = 0.35
	Lighting.ExposureCompensation = -0.35
	Lighting.ColorShift_Top = Color3.fromRGB(215, 224, 240)
	Lighting.ColorShift_Bottom = Color3.fromRGB(10, 12, 16)

	if not workshopBloom then
		local bloom = Instance.new("BloomEffect")
		bloom.Name = "WorkshopStudioBloom"
		bloom.Intensity = 0.12
		bloom.Size = 16
		bloom.Threshold = 2.6
		bloom.Parent = Lighting
		workshopBloom = bloom
	end
	if not workshopColorCorrection then
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "WorkshopStudioColorCorrection"
		cc.Brightness = -0.02
		cc.Contrast = 0.16
		cc.Saturation = 0.06
		cc.TintColor = Color3.fromRGB(250, 252, 255)
		cc.Parent = Lighting
		workshopColorCorrection = cc
	end
	if not workshopDOF then
		local dof = Instance.new("DepthOfFieldEffect")
		dof.Name = "WorkshopStudioDOF"
		dof.FocusDistance = 18
		dof.InFocusRadius = 26
		dof.FarIntensity = 0.14
		dof.NearIntensity = 0
		dof.Parent = Lighting
		workshopDOF = dof
	end
end

local function restoreLightingAndCamera()
	if savedLightingState then
		for prop, val in pairs(savedLightingState) do
			pcall(function()
				(Lighting :: any)[prop] = val
			end)
		end
		savedLightingState = nil
	end
	if workshopBloom then
		workshopBloom:Destroy()
		workshopBloom = nil
	end
	if workshopColorCorrection then
		workshopColorCorrection:Destroy()
		workshopColorCorrection = nil
	end
	if workshopDOF then
		workshopDOF:Destroy()
		workshopDOF = nil
	end
	if workshopStudioModel then
		workshopStudioModel:Destroy()
		workshopStudioModel = nil
	end
	workshopCarModel = nil

	local cam = Workspace.CurrentCamera
	if cam then
		cam.CameraType = savedCameraType or Enum.CameraType.Custom
		cam.FieldOfView = savedCameraFOV or 70
	end
	savedCameraType = nil
	savedCameraFOV = nil
end

local function buildWorkshopBay()
	if workshopStudioModel then
		workshopStudioModel:Destroy()
	end

	local studio = Instance.new("Model")
	studio.Name = "LocalCustomizationWorkshopBay"
	studio.Parent = Workspace
	workshopStudioModel = studio

	local function makePart(props: {
		Size: Vector3,
		CFrame: CFrame?,
		Position: Vector3?,
		Color: Color3,
		Material: Enum.Material?,
		Reflectance: number?,
		Transparency: number?,
		Shape: Enum.PartType?,
		CanCollide: boolean?,
	}): Part
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = if props.CanCollide ~= nil then props.CanCollide else false
		p.Size = props.Size
		if props.Shape then
			p.Shape = props.Shape
		end
		if props.CFrame then
			p.CFrame = props.CFrame
		elseif props.Position then
			p.Position = WORKSHOP_ORIGIN + props.Position
		end
		p.Color = props.Color
		p.Material = props.Material or Enum.Material.SmoothPlastic
		p.Reflectance = props.Reflectance or 0
		p.Transparency = props.Transparency or 0
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = studio
		return p
	end

	-- 1. Deep Obsidian-Black Polished Epoxy Showroom Floor
	makePart({
		Size = Vector3.new(96, 1, 96),
		Position = Vector3.new(0, -0.5, 0),
		Color = Color3.fromRGB(9, 10, 13),
		Material = Enum.Material.SmoothPlastic,
		Reflectance = 0.28,
		CanCollide = true,
	})

	-- Subtle dark-graphite architectural border frame around the turntable zone
	makePart({
		Size = Vector3.new(34, 0.04, 34),
		Position = Vector3.new(0, 0.02, 0),
		Color = Color3.fromRGB(16, 18, 23),
		Material = Enum.Material.SmoothPlastic,
		Reflectance = 0.22,
	})

	-- 2. Luxury Raised Piano-Black Circular Turntable Platform under the Car
	-- Outer bevelled brushed dark-titanium trim ring
	makePart({
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.14, 24.4, 24.4),
		CFrame = CFrame.new(WORKSHOP_ORIGIN + Vector3.new(0, 0.07, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(40, 44, 54),
		Material = Enum.Material.Metal,
		Reflectance = 0.35,
	})
	-- Inner glossy piano-black showroom turntable deck
	makePart({
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.18, 22.8, 22.8),
		CFrame = CFrame.new(WORKSHOP_ORIGIN + Vector3.new(0, 0.09, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(12, 13, 17),
		Material = Enum.Material.SmoothPlastic,
		Reflectance = 0.34,
	})

	-- Crisp Recessed White LED Halo Ring encircling the black turntable
	local ringRadius = 11.75
	local segCount = 36
	local segLen = (2 * math.pi * ringRadius) / segCount + 0.08
	for i = 1, segCount do
		local theta = (i / segCount) * math.pi * 2
		local x = math.cos(theta) * ringRadius
		local z = math.sin(theta) * ringRadius
		local pos = WORKSHOP_ORIGIN + Vector3.new(x, 0.15, z)
		local cf = CFrame.lookAt(pos, WORKSHOP_ORIGIN + Vector3.new(0, 0.15, 0))
		makePart({
			Size = Vector3.new(segLen, 0.05, 0.16),
			CFrame = cf,
			Color = Color3.fromRGB(130, 138, 154),
			Material = Enum.Material.Neon,
		})
	end

	-- 3. Matte-Obsidian Enclosure Walls & Ceiling
	local wallDefs = {
		{ Pos = Vector3.new(0, 16, -38), Size = Vector3.new(84, 32, 2) },
		{ Pos = Vector3.new(0, 16, 38), Size = Vector3.new(84, 32, 2) },
		{ Pos = Vector3.new(-38, 16, 0), Size = Vector3.new(2, 32, 84) },
		{ Pos = Vector3.new(38, 16, 0), Size = Vector3.new(2, 32, 84) },
		{ Pos = Vector3.new(0, 31, 0), Size = Vector3.new(84, 2, 84) },
	}
	for _, w in ipairs(wallDefs) do
		makePart({
			Size = w.Size,
			Position = w.Pos,
			Color = Color3.fromRGB(11, 12, 16),
			Material = Enum.Material.SmoothPlastic,
			Reflectance = 0.04,
		})
	end

	-- Brushed silver horizontal wainscot accent rail around all 4 walls
	local railDefs = {
		{ Pos = Vector3.new(0, 4.2, -36.8), Size = Vector3.new(74, 0.16, 0.25) },
		{ Pos = Vector3.new(0, 4.2, 36.8), Size = Vector3.new(74, 0.16, 0.25) },
		{ Pos = Vector3.new(-36.8, 4.2, 0), Size = Vector3.new(0.25, 0.16, 74) },
		{ Pos = Vector3.new(36.8, 4.2, 0), Size = Vector3.new(0.25, 0.16, 74) },
	}
	for _, r in ipairs(railDefs) do
		makePart({
			Size = r.Size,
			Position = r.Pos,
			Color = Color3.fromRGB(140, 146, 160),
			Material = Enum.Material.Metal,
			Reflectance = 0.28,
		})
	end

	-- 4. Architectural Wall Pillars with Subtle Vertical Light Blades
	local pillarOffsets = { -24, -12, 0, 12, 24 }
	for _, offset in ipairs(pillarOffsets) do
		-- Left & Right walls
		for _, sideX in ipairs({ -36.4, 36.4 }) do
			makePart({
				Size = Vector3.new(1.4, 28, 2.2),
				Position = Vector3.new(sideX, 14, offset),
				Color = Color3.fromRGB(18, 20, 26),
				Material = Enum.Material.SmoothPlastic,
				Reflectance = 0.08,
			})
			local bladeX = if sideX < 0 then sideX + 0.72 else sideX - 0.72
			makePart({
				Size = Vector3.new(0.12, 18, 0.18),
				Position = Vector3.new(bladeX, 13, offset),
				Color = Color3.fromRGB(122, 128, 142),
				Material = Enum.Material.Neon,
			})
		end
		-- Front & Back walls (skip center pillar on back wall for JG Motorsports sign)
		for _, sideZ in ipairs({ -36.4, 36.4 }) do
			if not (sideZ == 36.4 and offset == 0) then
				makePart({
					Size = Vector3.new(2.2, 28, 1.4),
					Position = Vector3.new(offset, 14, sideZ),
					Color = Color3.fromRGB(18, 20, 26),
					Material = Enum.Material.SmoothPlastic,
					Reflectance = 0.08,
				})
				local bladeZ = if sideZ < 0 then sideZ + 0.72 else sideZ - 0.72
				makePart({
					Size = Vector3.new(0.18, 18, 0.12),
					Position = Vector3.new(offset, 13, bladeZ),
					Color = Color3.fromRGB(122, 128, 142),
					Material = Enum.Material.Neon,
				})
			end
		end
	end

	-- 5. Back Feature Wall: Obsidian Glass Monolith with Crisp "JG MOTORSPORTS" Sign
	local featureWall = makePart({
		Size = Vector3.new(24, 9, 0.6),
		Position = Vector3.new(0, 11.5, 36.2),
		Color = Color3.fromRGB(14, 16, 22),
		Material = Enum.Material.SmoothPlastic,
		Reflectance = 0.22,
	})
	-- Subtle soft trim above and below the feature monolith
	makePart({
		Size = Vector3.new(24.4, 0.12, 0.18),
		Position = Vector3.new(0, 16.05, 35.85),
		Color = Color3.fromRGB(130, 136, 150),
		Material = Enum.Material.Neon,
	})
	makePart({
		Size = Vector3.new(24.4, 0.12, 0.18),
		Position = Vector3.new(0, 6.95, 35.85),
		Color = Color3.fromRGB(130, 136, 150),
		Material = Enum.Material.Neon,
	})

	local signGui = Instance.new("SurfaceGui")
	signGui.Face = Enum.NormalId.Front
	signGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	signGui.PixelsPerStud = 42
	signGui.LightInfluence = 0
	signGui.Parent = featureWall

	local signTitle = Instance.new("TextLabel")
	signTitle.Size = UDim2.new(0.94, 0, 0.48, 0)
	signTitle.Position = UDim2.fromScale(0.03, 0.18)
	signTitle.BackgroundTransparency = 1
	signTitle.Text = "JG MOTORSPORTS"
	signTitle.TextColor3 = Color3.fromRGB(238, 242, 248)
	signTitle.Font = Enum.Font.GothamBlack
	signTitle.TextScaled = true
	signTitle.Parent = signGui

	local signSub = Instance.new("TextLabel")
	signSub.Size = UDim2.new(0.94, 0, 0.2, 0)
	signSub.Position = UDim2.fromScale(0.03, 0.68)
	signSub.BackgroundTransparency = 1
	signSub.Text = "BESPOKE  PERFORMANCE  &  CUSTOMS"
	signSub.TextColor3 = Color3.fromRGB(158, 166, 184)
	signSub.Font = Enum.Font.GothamBold
	signSub.TextScaled = true
	signSub.Parent = signGui

	-- 6. Architectural Overhead Softbox Light Canopy (Real Shadow-Casting Studio Diffusers)
	makePart({
		Size = Vector3.new(24, 0.6, 30),
		Position = Vector3.new(0, 16.2, 0),
		Color = Color3.fromRGB(14, 15, 20),
		Material = Enum.Material.Metal,
		Reflectance = 0.16,
	})
	-- 3 longitudinal softbox bars with downward SurfaceLights for crisp hood/roof highlights & chassis shadows
	for idx, xOff in ipairs({ -8.5, 0, 8.5 }) do
		local bar = makePart({
			Size = Vector3.new(1.15, 0.16, 26),
			Position = Vector3.new(xOff, 15.82, 0),
			Color = Color3.fromRGB(148, 154, 168),
			Material = Enum.Material.Neon,
		})
		local surf = Instance.new("SurfaceLight")
		surf.Face = Enum.NormalId.Bottom
		surf.Brightness = if idx == 2 then 0.85 else 0.55
		surf.Range = 34
		surf.Angle = 112
		surf.Color = if idx == 2 then Color3.fromRGB(240, 244, 252) else Color3.fromRGB(224, 232, 246)
		surf.Shadows = true
		surf.Parent = bar
	end
	-- 3 crosswise softbox ribs
	for _, zOff in ipairs({ -12.6, 0, 12.6 }) do
		makePart({
			Size = Vector3.new(17.8, 0.16, 0.65),
			Position = Vector3.new(0, 15.82, zOff),
			Color = Color3.fromRGB(134, 140, 154),
			Material = Enum.Material.Neon,
		})
	end

	-- 7. Minimalist Luxury Detailing Consoles along the Side Walls
	for _, sideX in ipairs({ -33.5, 33.5 }) do
		makePart({
			Size = Vector3.new(3.2, 3.2, 14),
			Position = Vector3.new(sideX, 1.6, 0),
			Color = Color3.fromRGB(16, 18, 24),
			Material = Enum.Material.SmoothPlastic,
			Reflectance = 0.14,
		})
		-- Brushed metallic countertop
		makePart({
			Size = Vector3.new(3.4, 0.18, 14.2),
			Position = Vector3.new(sideX, 3.28, 0),
			Color = Color3.fromRGB(175, 182, 196),
			Material = Enum.Material.Metal,
			Reflectance = 0.36,
		})
		-- Subtle under-cabinet LED strip
		local stripX = if sideX < 0 then sideX + 1.65 else sideX - 1.65
		makePart({
			Size = Vector3.new(0.08, 0.08, 13.6),
			Position = Vector3.new(stripX, 0.2, 0),
			Color = Color3.fromRGB(122, 128, 142),
			Material = Enum.Material.Neon,
		})
	end

	-- 8. Realistic Automotive Photography Rig (Directional Shadow-Casting Key/Rim SpotLights + Soft Wheel Fills)
	local carAimTarget = WORKSHOP_ORIGIN + Vector3.new(0, 2.2, 0)
	local spotDefs = {
		-- Warm Front-Left 3/4 Key Light (sculpts body lines & metallic paint)
		{ Pos = Vector3.new(-18, 12.5, -18), Brightness = 1.25, Range = 52, Angle = 70, Color = Color3.fromRGB(252, 242, 228), Shadows = true },
		-- Cool Rear-Right 3/4 Rim/Edge Light (separates dark paint from obsidian studio walls)
		{ Pos = Vector3.new(18, 11.5, 18), Brightness = 0.95, Range = 52, Angle = 72, Color = Color3.fromRGB(206, 226, 252), Shadows = true },
		-- Crisp Front-Right Accent Spot (lights up passenger fender & front wheels)
		{ Pos = Vector3.new(18, 9.5, -17), Brightness = 0.65, Range = 46, Angle = 74, Color = Color3.fromRGB(234, 240, 250), Shadows = true },
		-- Back Feature Wall Wash (illuminates the JG MOTORSPORTS monolith)
		{ Pos = Vector3.new(0, 14, 24), Target = WORKSHOP_ORIGIN + Vector3.new(0, 11, 36), Brightness = 0.55, Range = 30, Angle = 86, Color = Color3.fromRGB(224, 232, 246), Shadows = false },
	}
	for _, s in ipairs(spotDefs) do
		local holder = Instance.new("Part")
		holder.Size = Vector3.new(1, 1, 1)
		holder.CFrame = CFrame.lookAt(WORKSHOP_ORIGIN + s.Pos, s.Target or carAimTarget)
		holder.Anchored = true
		holder.Transparency = 1
		holder.CanCollide = false
		holder.Parent = studio

		local spot = Instance.new("SpotLight")
		spot.Face = Enum.NormalId.Front
		spot.Brightness = s.Brightness
		spot.Range = s.Range
		spot.Angle = s.Angle
		spot.Color = s.Color
		spot.Shadows = s.Shadows
		spot.Parent = holder
	end

	-- Soft low wheel-well / caliper bounce fill lights (gentle so shadows under the car stay deep & grounded)
	local fillLights = {
		{ Pos = Vector3.new(-13, 3.2, -6), Brightness = 0.25, Range = 26, Color = Color3.fromRGB(240, 244, 250) },
		{ Pos = Vector3.new(13, 3.2, 6), Brightness = 0.25, Range = 26, Color = Color3.fromRGB(228, 236, 248) },
		{ Pos = Vector3.new(-13, 3.2, 8), Brightness = 0.22, Range = 26, Color = Color3.fromRGB(232, 238, 248) },
		{ Pos = Vector3.new(13, 3.2, -8), Brightness = 0.22, Range = 26, Color = Color3.fromRGB(240, 244, 250) },
	}
	for _, l in ipairs(fillLights) do
		local holder = Instance.new("Part")
		holder.Size = Vector3.new(1, 1, 1)
		holder.Position = WORKSHOP_ORIGIN + l.Pos
		holder.Anchored = true
		holder.Transparency = 1
		holder.CanCollide = false
		holder.Parent = studio

		local pt = Instance.new("PointLight")
		pt.Brightness = l.Brightness
		pt.Range = l.Range
		pt.Color = l.Color
		pt.Shadows = false
		pt.Parent = holder
	end
end

local function applyStancePreviewOnly()
	if not workshopCarModel then
		return
	end
	DealershipConfig.ApplyStanceCustomization(
		workshopCarModel,
		chosenFrontSusp,
		chosenRearSusp,
		chosenFrontOffset,
		chosenRearOffset,
		chosenFrontCamber,
		chosenRearCamber,
		true
	)
end

local function applyPlatePreviewOnly(forceShow: boolean?)
	if not workshopCarModel then
		return
	end
	if
		forceShow
		or chosenPlateText ~= ""
		or chosenPlateStyle ~= "ClassicWhite"
		or chosenPlatePosX ~= 0
		or chosenPlatePosY ~= 0
		or chosenPlatePosZ ~= 0
		or chosenPlateTilt ~= 0
	then
		DealershipConfig.ApplyLicensePlate(
			workshopCarModel,
			chosenPlateText,
			chosenPlateStyle,
			true,
			chosenPlatePosX,
			chosenPlatePosY,
			chosenPlatePosZ,
			chosenPlateTilt
		)
	end
end

local function applyInteriorPreviewOnly()
	if not workshopCarModel then
		return
	end
	DealershipConfig.ApplyInteriorCustomization(
		workshopCarModel,
		chosenInteriorColor,
		chosenInteriorMaterial,
		chosenInteriorAmbient
	)
end

local function applyAllPreviewsToWorkshopCar()
	if not workshopCarModel then
		return
	end
	workshopCarModel:SetAttribute("TargetFrontWheelOffset", chosenFrontOffset)
	workshopCarModel:SetAttribute("TargetRearWheelOffset", chosenRearOffset)
	workshopCarModel:SetAttribute("TargetFrontCamber", chosenFrontCamber)
	workshopCarModel:SetAttribute("TargetRearCamber", chosenRearCamber)
	DealershipConfig.ApplyPaintToModel(workshopCarModel, chosenPaintColor, chosenPaintFinish)
	DealershipConfig.ApplyWheelCustomization(workshopCarModel, chosenWheelColor, chosenWheelStyle, true)
	DealershipConfig.ApplyBodykit(workshopCarModel, chosenBodykit, true)
	applyInteriorPreviewOnly()
	applyStancePreviewOnly()
	applyPlatePreviewOnly()
end

local function computeTotalUpgradeCost(): number
	local total = 0
	if not colorsNearlyEqual(chosenPaintColor, savedPaintColor) then
		total += DealershipConfig.CustomizationPrices.PaintColor
	end
	if chosenPaintFinish ~= savedPaintFinish then
		total += DealershipConfig.CustomizationPrices.PaintFinish
	end
	if chosenWheelColor and not colorsNearlyEqual(chosenWheelColor, savedWheelColor) then
		total += DealershipConfig.CustomizationPrices.WheelColor
	end
	if chosenWheelStyle ~= savedWheelStyle then
		total += DealershipConfig.GetWheelStyleById(chosenWheelStyle).Price
	end
	if chosenBodykit ~= savedBodykit then
		total += DealershipConfig.GetBodykitById(chosenBodykit).Price
	end
	if math.abs(chosenFrontSusp - savedFrontSusp) > 0.01 or math.abs(chosenRearSusp - savedRearSusp) > 0.01 then
		total += DealershipConfig.CustomizationPrices.SuspensionHeight
	end
	if math.abs(chosenFrontOffset - savedFrontOffset) > 0.01 or math.abs(chosenRearOffset - savedRearOffset) > 0.01 then
		total += DealershipConfig.CustomizationPrices.WheelOffset
	end
	if math.abs(chosenFrontCamber - savedFrontCamber) > 0.05 or math.abs(chosenRearCamber - savedRearCamber) > 0.05 then
		total += DealershipConfig.CustomizationPrices.Camber
	end
	if chosenPlateText ~= savedPlateText then
		total += DealershipConfig.CustomizationPrices.LicensePlateText
	end
	if chosenPlateStyle ~= savedPlateStyle then
		total += DealershipConfig.GetLicensePlateStyleById(chosenPlateStyle).Price
	end
	if chosenInteriorColor and not colorsNearlyEqual(chosenInteriorColor, savedInteriorColor) then
		total += DealershipConfig.CustomizationPrices.InteriorColor
	end
	if chosenInteriorMaterial ~= savedInteriorMaterial then
		total += DealershipConfig.CustomizationPrices.InteriorMaterial
	end
	if chosenInteriorAmbient ~= savedInteriorAmbient then
		total += DealershipConfig.CustomizationPrices.AmbientLight
	end
	return total
end

local function updateCheckoutBar()
	local total = computeTotalUpgradeCost()
	totalCostLabel.Text = formatCash(total)
	applyButton.Text = if total > 0 then "PAY & INSTALL" else "SAVE & EXIT"
end

-- ============================================================================
-- DYNAMIC TAB UI BUILDER (PAINT / WHEELS / BODYKITS)
-- ============================================================================
local rebuildWorkshopUI: () -> ()

local function clearTabContent()
	for _, child in ipairs(tabContent:GetChildren()) do
		child:Destroy()
	end
end

local function buildPaintTab()
	local y = 4

	local finishHdr = Instance.new("TextLabel")
	finishHdr.Size = UDim2.new(1, -8, 0, 18)
	finishHdr.Position = UDim2.fromOffset(4, y)
	finishHdr.BackgroundTransparency = 1
	finishHdr.TextXAlignment = Enum.TextXAlignment.Left
	finishHdr.Text = string.format("FINISH  (%s)", formatCash(DealershipConfig.CustomizationPrices.PaintFinish))
	finishHdr.TextColor3 = Color3.fromRGB(165, 170, 184)
	finishHdr.Font = Enum.Font.GothamBold
	finishHdr.TextSize = 10
	finishHdr.ZIndex = 36
	finishHdr.Parent = tabContent
	y += 22

	local finishRow = Instance.new("Frame")
	finishRow.Size = UDim2.new(1, -8, 0, 32)
	finishRow.Position = UDim2.fromOffset(4, y)
	finishRow.BackgroundTransparency = 1
	finishRow.ZIndex = 36
	finishRow.Parent = tabContent

	local finishLayout = Instance.new("UIListLayout")
	finishLayout.FillDirection = Enum.FillDirection.Horizontal
	finishLayout.Padding = UDim.new(0, 6)
	finishLayout.SortOrder = Enum.SortOrder.LayoutOrder
	finishLayout.Parent = finishRow

	for index, finishName in ipairs(DealershipConfig.PaintFinishes) do
		local isSelected = chosenPaintFinish == finishName
		local btn = Instance.new("TextButton")
		btn.LayoutOrder = index
		btn.Size = UDim2.new(1 / 3, -4, 1, 0)
		btn.BackgroundColor3 = if isSelected then WHITE_BRIGHT else Color3.fromRGB(22, 24, 32)
		btn.TextColor3 = if isSelected then Color3.fromRGB(14, 15, 20) else Color3.fromRGB(205, 208, 220)
		btn.Font = Enum.Font.GothamBold
		btn.TextSize = 11
		btn.Text = finishName
		btn.ZIndex = 37
		btn.Parent = finishRow
		addCorner(btn, 7)
		addStroke(btn, WHITE_ACCENT, 1, if isSelected then 0 else 0.65)

		btn.Activated:Connect(function()
			chosenPaintFinish = finishName
			applyAllPreviewsToWorkshopCar()
			rebuildWorkshopUI()
		end)
	end

	y += 46

	local paintHdr = Instance.new("TextLabel")
	paintHdr.Size = UDim2.new(1, -8, 0, 18)
	paintHdr.Position = UDim2.fromOffset(4, y)
	paintHdr.BackgroundTransparency = 1
	paintHdr.TextXAlignment = Enum.TextXAlignment.Left
	paintHdr.Text = string.format("BODY PAINT  (%s)", formatCash(DealershipConfig.CustomizationPrices.PaintColor))
	paintHdr.TextColor3 = Color3.fromRGB(165, 170, 184)
	paintHdr.Font = Enum.Font.GothamBold
	paintHdr.TextSize = 10
	paintHdr.ZIndex = 36
	paintHdr.Parent = tabContent
	y += 24

	local swatchGrid = Instance.new("Frame")
	swatchGrid.Size = UDim2.new(1, -8, 0, 150)
	swatchGrid.Position = UDim2.fromOffset(4, y)
	swatchGrid.BackgroundTransparency = 1
	swatchGrid.ZIndex = 36
	swatchGrid.Parent = tabContent

	local gridLayout = Instance.new("UIGridLayout")
	gridLayout.CellSize = UDim2.fromOffset(38, 38)
	gridLayout.CellPadding = UDim2.fromOffset(7, 7)
	gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gridLayout.Parent = swatchGrid

	for index, swatch in ipairs(DealershipConfig.PaintPalette) do
		local isSelected = colorsNearlyEqual(chosenPaintColor, swatch.Color)
		local btn = Instance.new("TextButton")
		btn.LayoutOrder = index
		btn.BackgroundColor3 = swatch.Color
		btn.Text = ""
		btn.ZIndex = 38
		btn.Parent = swatchGrid
		addCorner(btn, 999)
		addStroke(
			btn,
			if isSelected then WHITE_BRIGHT else Color3.fromRGB(95, 98, 112),
			if isSelected then 2.5 else 1,
			if isSelected then 0 else 0.45
		)

		btn.Activated:Connect(function()
			chosenPaintColor = swatch.Color
			applyAllPreviewsToWorkshopCar()
			rebuildWorkshopUI()
		end)
	end
end

local function buildCurrentCarStockWheelPreview(wheelColor: Color3?): (Model?, Vector3?)
	if not activeVehicleData then
		return nil, nil
	end
	local folder = previewsFolder or ReplicatedStorage:FindFirstChild("VehiclePreviews")
	local carTemplate = folder and folder:FindFirstChild(activeVehicleData.ModelName)
	if not carTemplate or not carTemplate:IsA("Model") then
		return nil, nil
	end

	local wheelsFolder = carTemplate:FindFirstChild("Wheels", true) or carTemplate:FindFirstChild("Rims", true)
	if not wheelsFolder then
		return nil, nil
	end

	-- Prefer front-right (FR) or front-left (FL) wheel from the actual car model
	local wheelSource: Instance? = wheelsFolder:FindFirstChild("FR")
		or wheelsFolder:FindFirstChild("FL")
		or wheelsFolder:FindFirstChild("RR")
		or wheelsFolder:FindFirstChild("RL")
		or wheelsFolder:GetChildren()[1]
	if not wheelSource then
		return nil, nil
	end

	local wrapper = Instance.new("Model")
	wrapper.Name = "StockOEMWheelPreview"

	local cloned = wheelSource:Clone()
	cloned.Parent = wrapper

	-- Remove invisible A-Chassis collision spheres / physics parts so GetBoundingBox is exact
	local visibleCount = 0
	for _, desc in ipairs(wrapper:GetDescendants()) do
		if desc:IsA("BasePart") then
			local lower = string.lower(desc.Name)
			if
				desc.Transparency >= 0.92
				or desc.Name == "#AV"
				or string.find(lower, "steer", 1, true)
				or string.find(lower, "arm", 1, true)
				or string.find(lower, "anchor", 1, true)
			then
				desc:Destroy()
			else
				desc.Anchored = true
				desc.CanCollide = false
				visibleCount += 1
			end
		elseif desc:IsA("Script") or desc:IsA("LocalScript") or desc:IsA("Constraint") or desc:IsA("WeldConstraint") then
			desc:Destroy()
		end
	end

	if visibleCount == 0 then
		wrapper:Destroy()
		return nil, nil
	end

	-- Apply chosen rim color ONLY to the inner metal rim parts (never tires or brake calipers!)
	if wheelColor and DealershipConfig.PaintWheelModelRims then
		DealershipConfig.PaintWheelModelRims(wrapper, wheelColor)
	end

	-- Center the real OEM wheel cleanly at origin
	local bboxCF, bboxSize = wrapper:GetBoundingBox()
	local pivotOffset = wrapper:GetPivot().Position - bboxCF.Position
	wrapper:PivotTo(CFrame.new(pivotOffset))

	-- Compute the car's outward wheel face direction using DriveSeat so we ALWAYS look at the rim face!
	local driveSeat = carTemplate:FindFirstChildWhichIsA("VehicleSeat", true)
	local rightAxis = if driveSeat then driveSeat.CFrame.RightVector else Vector3.new(1, 0, 0)
	local upAxis = if driveSeat then driveSeat.CFrame.UpVector else Vector3.new(0, 1, 0)
	local fwdAxis = if driveSeat then driveSeat.CFrame.LookVector else Vector3.new(0, 0, -1)

	local isLeftWheel = string.upper(wheelSource.Name) == "FL" or string.upper(wheelSource.Name) == "RL"
	local outward = if isLeftWheel then -rightAxis else rightAxis

	local maxDim = math.max(bboxSize.X, bboxSize.Y, bboxSize.Z, 1.5)
	local camDist = maxDim * 1.48
	local camPos = (outward * 0.88 + fwdAxis * 0.34 + upAxis * 0.22).Unit * camDist
	return wrapper, camPos
end

local function createWheelViewport(parent: Instance, styleId: string, wheelColor: Color3?)
	local vp = Instance.new("ViewportFrame")
	vp.Size = UDim2.new(1, -12, 0, 82)
	vp.Position = UDim2.fromOffset(6, 6)
	vp.BackgroundColor3 = Color3.fromRGB(14, 16, 22)
	vp.Ambient = Color3.fromRGB(215, 220, 232)
	vp.LightColor = Color3.fromRGB(255, 255, 255)
	vp.LightDirection = Vector3.new(-0.8, -1, -0.6)
	vp.ZIndex = 38
	vp.Parent = parent
	addCorner(vp, 7)

	local world = Instance.new("WorldModel")
	world.Parent = vp

	local previewWheel: Model
	local camPos = Vector3.new(4.1, 1.0, 2.1)

	if string.lower(styleId) == "stock" then
		local realStock, realCamPos = buildCurrentCarStockWheelPreview(wheelColor)
		if realStock and realCamPos then
			previewWheel = realStock
			camPos = realCamPos
		else
			previewWheel = DealershipConfig.BuildWheelPreviewModel(styleId, wheelColor)
		end
	else
		previewWheel = DealershipConfig.BuildWheelPreviewModel(styleId, wheelColor)
	end

	previewWheel.Parent = world

	local cam = Instance.new("Camera")
	cam.FieldOfView = 36
	cam.CFrame = CFrame.lookAt(camPos, Vector3.zero)
	cam.Parent = vp
	vp.CurrentCamera = cam
end

local function buildWheelsTab()
	local y = 4

	local colorHdr = Instance.new("TextLabel")
	colorHdr.Size = UDim2.new(1, -84, 0, 18)
	colorHdr.Position = UDim2.fromOffset(4, y)
	colorHdr.BackgroundTransparency = 1
	colorHdr.TextXAlignment = Enum.TextXAlignment.Left
	colorHdr.Text = string.format("RIM COLOR  (%s)", formatCash(DealershipConfig.CustomizationPrices.WheelColor))
	colorHdr.TextColor3 = Color3.fromRGB(165, 170, 184)
	colorHdr.Font = Enum.Font.GothamBold
	colorHdr.TextSize = 10
	colorHdr.ZIndex = 36
	colorHdr.Parent = tabContent

	-- Quick "Original" color button so players can keep a wheel's natural finish
	local origColorBtn = Instance.new("TextButton")
	origColorBtn.Size = UDim2.fromOffset(72, 18)
	origColorBtn.Position = UDim2.new(1, -76, 0, y)
	origColorBtn.BackgroundColor3 = if chosenWheelColor == nil then WHITE_BRIGHT else Color3.fromRGB(24, 26, 34)
	origColorBtn.TextColor3 = if chosenWheelColor == nil then Color3.fromRGB(14, 15, 20) else Color3.fromRGB(195, 200, 214)
	origColorBtn.Font = Enum.Font.GothamBold
	origColorBtn.TextSize = 9
	origColorBtn.Text = "ORIGINAL"
	origColorBtn.ZIndex = 37
	origColorBtn.Parent = tabContent
	addCorner(origColorBtn, 5)
	addStroke(origColorBtn, WHITE_ACCENT, 1, if chosenWheelColor == nil then 0 else 0.65)
	origColorBtn.Activated:Connect(function()
		chosenWheelColor = nil
		applyAllPreviewsToWorkshopCar()
		rebuildWorkshopUI()
	end)
	y += 22

	local wheelGrid = Instance.new("Frame")
	wheelGrid.Size = UDim2.new(1, -8, 0, 80)
	wheelGrid.Position = UDim2.fromOffset(4, y)
	wheelGrid.BackgroundTransparency = 1
	wheelGrid.ZIndex = 36
	wheelGrid.Parent = tabContent

	local wheelGridLayout = Instance.new("UIGridLayout")
	wheelGridLayout.CellSize = UDim2.fromOffset(34, 34)
	wheelGridLayout.CellPadding = UDim2.fromOffset(8, 8)
	wheelGridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	wheelGridLayout.Parent = wheelGrid

	for index, swatch in ipairs(DealershipConfig.WheelPalette) do
		local isSelected = chosenWheelColor ~= nil and colorsNearlyEqual(chosenWheelColor, swatch.Color)
		local btn = Instance.new("TextButton")
		btn.LayoutOrder = index
		btn.BackgroundColor3 = swatch.Color
		btn.Text = ""
		btn.ZIndex = 38
		btn.Parent = wheelGrid
		addCorner(btn, 999)
		addStroke(
			btn,
			if isSelected then WHITE_BRIGHT else Color3.fromRGB(95, 98, 112),
			if isSelected then 2.5 else 1,
			if isSelected then 0 else 0.45
		)

		btn.Activated:Connect(function()
			chosenWheelColor = swatch.Color
			applyAllPreviewsToWorkshopCar()
			rebuildWorkshopUI()
		end)
	end

	y += 90

	local catalog = DealershipConfig.GetWheelCatalog()

	local styleHdr = Instance.new("TextLabel")
	styleHdr.Size = UDim2.new(1, -8, 0, 18)
	styleHdr.Position = UDim2.fromOffset(4, y)
	styleHdr.BackgroundTransparency = 1
	styleHdr.TextXAlignment = Enum.TextXAlignment.Left
	styleHdr.Text = string.format("WHEEL CATALOG  (%d)", #catalog)
	styleHdr.TextColor3 = Color3.fromRGB(165, 170, 184)
	styleHdr.Font = Enum.Font.GothamBold
	styleHdr.TextSize = 10
	styleHdr.ZIndex = 36
	styleHdr.Parent = tabContent
	y += 22

	-- 2-Column 3D Visual Wheel Catalog (shows each wheel BEFORE clicking!)
	local rows = math.ceil(#catalog / 2)
	local catalogGrid = Instance.new("Frame")
	catalogGrid.Size = UDim2.new(1, -8, 0, rows * 144)
	catalogGrid.Position = UDim2.fromOffset(4, y)
	catalogGrid.BackgroundTransparency = 1
	catalogGrid.ZIndex = 36
	catalogGrid.Parent = tabContent

	local catalogLayout = Instance.new("UIGridLayout")
	catalogLayout.CellSize = UDim2.new(0.5, -4, 0, 136)
	catalogLayout.CellPadding = UDim2.fromOffset(8, 8)
	catalogLayout.SortOrder = Enum.SortOrder.LayoutOrder
	catalogLayout.Parent = catalogGrid

	for index, style in ipairs(catalog) do
		local isSelected = string.lower(chosenWheelStyle) == string.lower(style.Id)
		local isEquipped = string.lower(savedWheelStyle) == string.lower(style.Id)

		local card = Instance.new("TextButton")
		card.LayoutOrder = index
		card.BackgroundColor3 = if isSelected then Color3.fromRGB(32, 36, 48) else Color3.fromRGB(18, 20, 27)
		card.Text = ""
		card.ZIndex = 37
		card.Parent = catalogGrid
		addCorner(card, 9)
		addStroke(
			card,
			if isSelected then WHITE_BRIGHT else Color3.fromRGB(68, 72, 86),
			if isSelected then 1.6 else 1,
			if isSelected then 0.05 else 0.55
		)

		-- Live 3D preview of this wheel right inside the catalog card (only tint the selected wheel!)
		createWheelViewport(card, style.Id, if isSelected then chosenWheelColor else nil)

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Size = UDim2.new(1, -12, 0, 18)
		nameLbl.Position = UDim2.fromOffset(6, 92)
		nameLbl.BackgroundTransparency = 1
		nameLbl.TextXAlignment = Enum.TextXAlignment.Left
		nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
		nameLbl.Text = style.Name
		nameLbl.TextColor3 = WHITE_BRIGHT
		nameLbl.Font = Enum.Font.GothamBold
		nameLbl.TextSize = 11
		nameLbl.ZIndex = 38
		nameLbl.Parent = card

		local priceLbl = Instance.new("TextLabel")
		priceLbl.Size = UDim2.new(1, -12, 0, 16)
		priceLbl.Position = UDim2.fromOffset(6, 112)
		priceLbl.BackgroundTransparency = 1
		priceLbl.TextXAlignment = Enum.TextXAlignment.Left
		priceLbl.Text = if isEquipped then "EQUIPPED" elseif style.Price == 0 then "FREE" else formatCash(style.Price)
		priceLbl.TextColor3 = if isEquipped then Color3.fromRGB(78, 224, 152) else Color3.fromRGB(190, 196, 212)
		priceLbl.Font = Enum.Font.GothamBold
		priceLbl.TextSize = 10
		priceLbl.ZIndex = 38
		priceLbl.Parent = card

		card.Activated:Connect(function()
			chosenWheelStyle = style.Id
			applyAllPreviewsToWorkshopCar()
			rebuildWorkshopUI()
		end)
	end
end

local function buildBodykitsTab()
	local y = 4

	local kitHdr = Instance.new("TextLabel")
	kitHdr.Size = UDim2.new(1, -8, 0, 18)
	kitHdr.Position = UDim2.fromOffset(4, y)
	kitHdr.BackgroundTransparency = 1
	kitHdr.TextXAlignment = Enum.TextXAlignment.Left
	kitHdr.Text = "AERO & BODYKIT PACKAGES"
	kitHdr.TextColor3 = Color3.fromRGB(165, 170, 184)
	kitHdr.Font = Enum.Font.GothamBold
	kitHdr.TextSize = 10
	kitHdr.ZIndex = 36
	kitHdr.Parent = tabContent
	y += 24

	for _, kit in ipairs(DealershipConfig.Bodykits) do
		local isSelected = chosenBodykit == kit.Id
		local card = Instance.new("TextButton")
		card.Size = UDim2.new(1, -8, 0, 62)
		card.Position = UDim2.fromOffset(4, y)
		card.BackgroundColor3 = if isSelected then Color3.fromRGB(34, 37, 48) else Color3.fromRGB(18, 20, 27)
		card.Text = ""
		card.ZIndex = 37
		card.Parent = tabContent
		addCorner(card, 9)
		addStroke(card, if isSelected then WHITE_BRIGHT else Color3.fromRGB(65, 68, 82), if isSelected then 1.5 else 1, if isSelected then 0.08 else 0.55)

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Size = UDim2.new(1, -94, 0, 20)
		nameLbl.Position = UDim2.fromOffset(12, 10)
		nameLbl.BackgroundTransparency = 1
		nameLbl.TextXAlignment = Enum.TextXAlignment.Left
		nameLbl.Text = kit.Name
		nameLbl.TextColor3 = WHITE_BRIGHT
		nameLbl.Font = Enum.Font.GothamBold
		nameLbl.TextSize = 13
		nameLbl.ZIndex = 38
		nameLbl.Parent = card

		local descLbl = Instance.new("TextLabel")
		descLbl.Size = UDim2.new(1, -24, 0, 24)
		descLbl.Position = UDim2.fromOffset(12, 31)
		descLbl.BackgroundTransparency = 1
		descLbl.TextXAlignment = Enum.TextXAlignment.Left
		descLbl.TextTruncate = Enum.TextTruncate.AtEnd
		descLbl.Text = kit.Description
		descLbl.TextColor3 = Color3.fromRGB(165, 170, 184)
		descLbl.Font = Enum.Font.GothamMedium
		descLbl.TextSize = 11
		descLbl.ZIndex = 38
		descLbl.Parent = card

		local priceLbl = Instance.new("TextLabel")
		priceLbl.Size = UDim2.fromOffset(82, 20)
		priceLbl.Position = UDim2.new(1, -90, 0, 10)
		priceLbl.BackgroundTransparency = 1
		priceLbl.TextXAlignment = Enum.TextXAlignment.Right
		priceLbl.Text = if kit.Id == savedBodykit then "EQUIPPED" elseif kit.Price == 0 then "FREE" else formatCash(kit.Price)
		priceLbl.TextColor3 = if kit.Id == savedBodykit then Color3.fromRGB(78, 224, 152) else WHITE_BRIGHT
		priceLbl.Font = Enum.Font.GothamBold
		priceLbl.TextSize = 11
		priceLbl.ZIndex = 38
		priceLbl.Parent = card

		card.Activated:Connect(function()
			chosenBodykit = kit.Id
			applyAllPreviewsToWorkshopCar()
			rebuildWorkshopUI()
		end)

		y += 70
	end
end

local function createLiveSliderCard(
	yStart: number,
	title: string,
	subtitle: string,
	minVal: number,
	maxVal: number,
	step: number,
	initialVal: number,
	onValueChanged: (number) -> (),
	valueFormat: string?,
	onLiveApply: (() -> ())?
): number
	local fmt = valueFormat or "%+.2f"
	local card = Instance.new("Frame")
	card.Size = UDim2.new(1, -8, 0, 78)
	card.Position = UDim2.fromOffset(4, yStart)
	card.BackgroundColor3 = Color3.fromRGB(18, 20, 27)
	card.ZIndex = 37
	card.Parent = tabContent
	addCorner(card, 10)
	addStroke(card, Color3.fromRGB(68, 72, 86), 1, 0.45)

	local hdr = Instance.new("TextLabel")
	hdr.Size = UDim2.new(1, -86, 0, 18)
	hdr.Position = UDim2.fromOffset(12, 10)
	hdr.BackgroundTransparency = 1
	hdr.TextXAlignment = Enum.TextXAlignment.Left
	hdr.Text = title
	hdr.TextColor3 = WHITE_BRIGHT
	hdr.Font = Enum.Font.GothamBold
	hdr.TextSize = 11
	hdr.ZIndex = 38
	hdr.Parent = card

	local valLbl = Instance.new("TextLabel")
	valLbl.Size = UDim2.fromOffset(72, 18)
	valLbl.Position = UDim2.new(1, -84, 0, 10)
	valLbl.BackgroundTransparency = 1
	valLbl.TextXAlignment = Enum.TextXAlignment.Right
	valLbl.Text = string.format(fmt, initialVal)
	valLbl.TextColor3 = WHITE_BRIGHT
	valLbl.Font = Enum.Font.GothamBold
	valLbl.TextSize = 12
	valLbl.ZIndex = 38
	valLbl.Parent = card

	-- Full-width interactive draggable slider track
	local trackBtn = Instance.new("TextButton")
	trackBtn.Size = UDim2.new(1, -24, 0, 28)
	trackBtn.Position = UDim2.fromOffset(12, 32)
	trackBtn.BackgroundTransparency = 1
	trackBtn.Text = ""
	trackBtn.AutoButtonColor = false
	trackBtn.ZIndex = 38
	trackBtn.Parent = card

	local trackBg = Instance.new("Frame")
	trackBg.Size = UDim2.new(1, 0, 0, 7)
	trackBg.Position = UDim2.new(0, 0, 0.5, -3.5)
	trackBg.BackgroundColor3 = Color3.fromRGB(38, 42, 54)
	trackBg.BorderSizePixel = 0
	trackBg.ZIndex = 38
	trackBg.Parent = trackBtn
	addCorner(trackBg, 999)

	-- Subtle center tick at 0.00 (Stock)
	local zeroAlpha = math.clamp((0 - minVal) / (maxVal - minVal), 0, 1)
	local zeroTick = Instance.new("Frame")
	zeroTick.Size = UDim2.fromOffset(2, 13)
	zeroTick.Position = UDim2.new(zeroAlpha, -1, 0.5, -6.5)
	zeroTick.BackgroundColor3 = Color3.fromRGB(115, 122, 140)
	zeroTick.BorderSizePixel = 0
	zeroTick.ZIndex = 38
	zeroTick.Parent = trackBg

	local initAlpha = math.clamp((initialVal - minVal) / (maxVal - minVal), 0, 1)

	local trackFill = Instance.new("Frame")
	trackFill.Size = UDim2.new(initAlpha, 0, 1, 0)
	trackFill.BackgroundColor3 = WHITE_BRIGHT
	trackFill.BorderSizePixel = 0
	trackFill.ZIndex = 39
	trackFill.Parent = trackBg
	addCorner(trackFill, 999)

	local knob = Instance.new("Frame")
	knob.Size = UDim2.fromOffset(18, 18)
	knob.Position = UDim2.new(initAlpha, -9, 0.5, -9)
	knob.BackgroundColor3 = WHITE_BRIGHT
	knob.BorderSizePixel = 0
	knob.ZIndex = 40
	knob.Parent = trackBg
	addCorner(knob, 999)
	addStroke(knob, Color3.fromRGB(16, 18, 24), 2, 0)

	local subLbl = Instance.new("TextLabel")
	subLbl.Size = UDim2.new(1, -24, 0, 14)
	subLbl.Position = UDim2.fromOffset(12, 60)
	subLbl.BackgroundTransparency = 1
	subLbl.TextXAlignment = Enum.TextXAlignment.Left
	subLbl.Text = subtitle
	subLbl.TextColor3 = Color3.fromRGB(130, 136, 152)
	subLbl.Font = Enum.Font.GothamMedium
	subLbl.TextSize = 9
	subLbl.ZIndex = 38
	subLbl.Parent = card

	local function setSliderRatio(ratio: number)
		local r = math.clamp(ratio, 0, 1)
		local rawVal = minVal + r * (maxVal - minVal)
		local snapped = math.clamp(math.round(rawVal / step) * step, minVal, maxVal)
		if math.abs(snapped) < 0.001 then
			snapped = 0
		end
		local snappedAlpha = math.clamp((snapped - minVal) / (maxVal - minVal), 0, 1)

		-- Update visuals & 3D car live WITHOUT destroying the slider!
		trackFill.Size = UDim2.new(snappedAlpha, 0, 1, 0)
		knob.Position = UDim2.new(snappedAlpha, -9, 0.5, -9)
		valLbl.Text = string.format(fmt, snapped)
		onValueChanged(snapped)
		if onLiveApply then
			onLiveApply()
		else
			applyStancePreviewOnly()
		end
		updateCheckoutBar()
	end

	local sliding = false
	trackBtn.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			sliding = true
			local relX = (input.Position.X - trackBg.AbsolutePosition.X) / math.max(trackBg.AbsoluteSize.X, 1)
			setSliderRatio(relX)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if not sliding or not trackBg.Parent then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			local relX = (input.Position.X - trackBg.AbsolutePosition.X) / math.max(trackBg.AbsoluteSize.X, 1)
			setSliderRatio(relX)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			sliding = false
		end
	end)

	return yStart + 86
end

local function buildStanceTab()
	local limits = DealershipConfig.StanceLimits
	local y = 4

	local suspHdr = Instance.new("TextLabel")
	suspHdr.Size = UDim2.new(1, -8, 0, 16)
	suspHdr.Position = UDim2.fromOffset(4, y)
	suspHdr.BackgroundTransparency = 1
	suspHdr.TextXAlignment = Enum.TextXAlignment.Left
	suspHdr.Text = string.format("SUSPENSION HEIGHT  (%s)", formatCash(DealershipConfig.CustomizationPrices.SuspensionHeight))
	suspHdr.TextColor3 = Color3.fromRGB(165, 170, 184)
	suspHdr.Font = Enum.Font.GothamBold
	suspHdr.TextSize = 10
	suspHdr.ZIndex = 36
	suspHdr.Parent = tabContent
	y += 20

	y = createLiveSliderCard(
		y,
		"FRONT SUSPENSION",
		"Slammed                                                                 Lifted",
		limits.SuspensionMin,
		limits.SuspensionMax,
		0.02,
		chosenFrontSusp,
		function(v)
			chosenFrontSusp = v
		end
	)

	y = createLiveSliderCard(
		y,
		"REAR SUSPENSION",
		"Slammed                                                                 Lifted",
		limits.SuspensionMin,
		limits.SuspensionMax,
		0.02,
		chosenRearSusp,
		function(v)
			chosenRearSusp = v
		end
	)

	y += 6

	local offHdr = Instance.new("TextLabel")
	offHdr.Size = UDim2.new(1, -8, 0, 16)
	offHdr.Position = UDim2.fromOffset(4, y)
	offHdr.BackgroundTransparency = 1
	offHdr.TextXAlignment = Enum.TextXAlignment.Left
	offHdr.Text = string.format("WHEEL OFFSET  (%s)", formatCash(DealershipConfig.CustomizationPrices.WheelOffset))
	offHdr.TextColor3 = Color3.fromRGB(165, 170, 184)
	offHdr.Font = Enum.Font.GothamBold
	offHdr.TextSize = 10
	offHdr.ZIndex = 36
	offHdr.Parent = tabContent
	y += 20

	y = createLiveSliderCard(
		y,
		"FRONT WHEEL OFFSET",
		"Tucked                                                                    Wide",
		limits.OffsetMin,
		limits.OffsetMax,
		0.02,
		chosenFrontOffset,
		function(v)
			chosenFrontOffset = v
		end
	)

	y = createLiveSliderCard(
		y,
		"REAR WHEEL OFFSET",
		"Tucked                                                                    Wide",
		limits.OffsetMin,
		limits.OffsetMax,
		0.02,
		chosenRearOffset,
		function(v)
			chosenRearOffset = v
		end
	)

	y += 6

	local camHdr = Instance.new("TextLabel")
	camHdr.Size = UDim2.new(1, -8, 0, 16)
	camHdr.Position = UDim2.fromOffset(4, y)
	camHdr.BackgroundTransparency = 1
	camHdr.TextXAlignment = Enum.TextXAlignment.Left
	camHdr.Text = string.format("CAMBER  (%s)", formatCash(DealershipConfig.CustomizationPrices.Camber))
	camHdr.TextColor3 = Color3.fromRGB(165, 170, 184)
	camHdr.Font = Enum.Font.GothamBold
	camHdr.TextSize = 10
	camHdr.ZIndex = 36
	camHdr.Parent = tabContent
	y += 20

	y = createLiveSliderCard(
		y,
		"FRONT CAMBER",
		"Negative (-18°)                                               Positive (+6°)",
		limits.CamberMin,
		limits.CamberMax,
		0.5,
		chosenFrontCamber,
		function(v)
			chosenFrontCamber = v
		end,
		"%+.1f°"
	)

	y = createLiveSliderCard(
		y,
		"REAR CAMBER",
		"Negative (-18°)                                               Positive (+6°)",
		limits.CamberMin,
		limits.CamberMax,
		0.5,
		chosenRearCamber,
		function(v)
			chosenRearCamber = v
		end,
		"%+.1f°"
	)

	-- Reset All Stance to Stock button
	local resetBtn = Instance.new("TextButton")
	resetBtn.Size = UDim2.new(1, -8, 0, 32)
	resetBtn.Position = UDim2.fromOffset(4, y + 4)
	resetBtn.BackgroundColor3 = Color3.fromRGB(24, 26, 34)
	resetBtn.TextColor3 = WHITE_BRIGHT
	resetBtn.Font = Enum.Font.GothamBold
	resetBtn.TextSize = 11
	resetBtn.Text = "Reset Stance to Stock"
	resetBtn.ZIndex = 37
	resetBtn.Parent = tabContent
	addCorner(resetBtn, 8)
	addStroke(resetBtn, WHITE_ACCENT, 1, 0.55)
	resetBtn.Activated:Connect(function()
		chosenFrontSusp = 0
		chosenRearSusp = 0
		chosenFrontOffset = 0
		chosenRearOffset = 0
		chosenFrontCamber = 0
		chosenRearCamber = 0
		applyStancePreviewOnly()
		rebuildWorkshopUI()
	end)
end

local function buildPlateTab()
	local y = 4
	local activeStyle = DealershipConfig.GetLicensePlateStyleById(chosenPlateStyle)

	-- Live Plate Preview Graphic
	local previewCard = Instance.new("Frame")
	previewCard.Size = UDim2.new(1, -8, 0, 96)
	previewCard.Position = UDim2.fromOffset(4, y)
	previewCard.BackgroundColor3 = activeStyle.BgColor
	previewCard.ZIndex = 37
	previewCard.Parent = tabContent
	addCorner(previewCard, 10)
	addStroke(previewCard, activeStyle.BorderColor, 2.5, 0)

	local previewHeader = Instance.new("TextLabel")
	previewHeader.Size = UDim2.new(1, -16, 0, 18)
	previewHeader.Position = UDim2.fromOffset(8, 7)
	previewHeader.BackgroundTransparency = 1
	previewHeader.Text = activeStyle.HeaderText or "MOTORSPORT"
	previewHeader.TextColor3 = activeStyle.AccentColor
	previewHeader.Font = Enum.Font.GothamBold
	previewHeader.TextSize = 11
	previewHeader.ZIndex = 38
	previewHeader.Parent = previewCard

	local previewLine = Instance.new("Frame")
	previewLine.Size = UDim2.new(0.84, 0, 0, 1.5)
	previewLine.Position = UDim2.new(0.08, 0, 0, 27)
	previewLine.BackgroundColor3 = activeStyle.AccentColor
	previewLine.BackgroundTransparency = 0.35
	previewLine.BorderSizePixel = 0
	previewLine.ZIndex = 38
	previewLine.Parent = previewCard

	local previewTextLbl = Instance.new("TextLabel")
	previewTextLbl.Size = UDim2.new(1, -20, 1, -34)
	previewTextLbl.Position = UDim2.fromOffset(10, 30)
	previewTextLbl.BackgroundTransparency = 1
	previewTextLbl.Text = if chosenPlateText ~= "" then chosenPlateText else "DEALER"
	previewTextLbl.TextColor3 = activeStyle.TextColor
	previewTextLbl.Font = Enum.Font.GothamBlack
	previewTextLbl.TextScaled = true
	previewTextLbl.ZIndex = 38
	previewTextLbl.Parent = previewCard

	y += 106

	-- Custom Plate Text Input
	local textHdr = Instance.new("TextLabel")
	textHdr.Size = UDim2.new(1, -8, 0, 18)
	textHdr.Position = UDim2.fromOffset(4, y)
	textHdr.BackgroundTransparency = 1
	textHdr.TextXAlignment = Enum.TextXAlignment.Left
	textHdr.Text = string.format("CUSTOM TEXT  (%s • MAX 8 CHARS)", formatCash(DealershipConfig.CustomizationPrices.LicensePlateText))
	textHdr.TextColor3 = Color3.fromRGB(165, 170, 184)
	textHdr.Font = Enum.Font.GothamBold
	textHdr.TextSize = 10
	textHdr.ZIndex = 36
	textHdr.Parent = tabContent
	y += 22

	local inputBox = Instance.new("TextBox")
	inputBox.Size = UDim2.new(1, -8, 0, 40)
	inputBox.Position = UDim2.fromOffset(4, y)
	inputBox.BackgroundColor3 = Color3.fromRGB(18, 20, 27)
	inputBox.TextColor3 = WHITE_BRIGHT
	inputBox.PlaceholderColor3 = Color3.fromRGB(110, 116, 132)
	inputBox.PlaceholderText = "TYPE PLATE (E.G. SUPRA)"
	inputBox.Text = chosenPlateText
	inputBox.Font = Enum.Font.GothamBlack
	inputBox.TextSize = 16
	inputBox.ClearTextOnFocus = false
	inputBox.ZIndex = 37
	inputBox.Parent = tabContent
	addCorner(inputBox, 8)
	addStroke(inputBox, WHITE_ACCENT, 1.2, 0.45)

	local syncingInput = false
	inputBox:GetPropertyChangedSignal("Text"):Connect(function()
		if syncingInput then
			return
		end
		local upper = string.upper(inputBox.Text)
		local cleaned = string.gsub(upper, "[^A-Z0-9 %-#]", "")
		if #cleaned > 8 then
			cleaned = string.sub(cleaned, 1, 8)
		end
		if cleaned ~= inputBox.Text then
			syncingInput = true
			inputBox.Text = cleaned
			syncingInput = false
		end
		chosenPlateText = DealershipConfig.SanitizePlateText(cleaned)
		previewTextLbl.Text = if chosenPlateText ~= "" then chosenPlateText else "DEALER"
		applyPlatePreviewOnly(true)
		updateCheckoutBar()
	end)

	y += 52

	-- Plate Styles 2-Column Grid
	local styleHdr = Instance.new("TextLabel")
	styleHdr.Size = UDim2.new(1, -8, 0, 18)
	styleHdr.Position = UDim2.fromOffset(4, y)
	styleHdr.BackgroundTransparency = 1
	styleHdr.TextXAlignment = Enum.TextXAlignment.Left
	styleHdr.Text = "PLATE STYLE"
	styleHdr.TextColor3 = Color3.fromRGB(165, 170, 184)
	styleHdr.Font = Enum.Font.GothamBold
	styleHdr.TextSize = 10
	styleHdr.ZIndex = 36
	styleHdr.Parent = tabContent
	y += 22

	local styleGrid = Instance.new("Frame")
	styleGrid.Size = UDim2.new(1, -8, 0, math.ceil(#DealershipConfig.LicensePlateStyles / 2) * 86)
	styleGrid.Position = UDim2.fromOffset(4, y)
	styleGrid.BackgroundTransparency = 1
	styleGrid.ZIndex = 36
	styleGrid.Parent = tabContent

	local gridLayout = Instance.new("UIGridLayout")
	gridLayout.CellSize = UDim2.new(0.5, -5, 0, 78)
	gridLayout.CellPadding = UDim2.fromOffset(8, 8)
	gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gridLayout.Parent = styleGrid

	for index, st in ipairs(DealershipConfig.LicensePlateStyles) do
		local isSelected = chosenPlateStyle == st.Id
		local card = Instance.new("TextButton")
		card.LayoutOrder = index
		card.BackgroundColor3 = if isSelected then Color3.fromRGB(28, 32, 42) else Color3.fromRGB(18, 20, 27)
		card.Text = ""
		card.AutoButtonColor = false
		card.ZIndex = 37
		card.Parent = styleGrid
		addCorner(card, 9)
		addStroke(
			card,
			if isSelected then WHITE_BRIGHT else Color3.fromRGB(70, 74, 88),
			if isSelected then 2 else 1,
			if isSelected then 0 else 0.45
		)

		local mini = Instance.new("Frame")
		mini.Size = UDim2.new(1, -16, 0, 28)
		mini.Position = UDim2.fromOffset(8, 8)
		mini.BackgroundColor3 = st.BgColor
		mini.ZIndex = 38
		mini.Parent = card
		addCorner(mini, 5)
		addStroke(mini, st.BorderColor, 1.2, 0)

		local miniLbl = Instance.new("TextLabel")
		miniLbl.Size = UDim2.fromScale(1, 1)
		miniLbl.BackgroundTransparency = 1
		miniLbl.Text = if chosenPlateText ~= "" then chosenPlateText else "ABC 123"
		miniLbl.TextColor3 = st.TextColor
		miniLbl.Font = Enum.Font.GothamBlack
		miniLbl.TextSize = 11
		miniLbl.ZIndex = 39
		miniLbl.Parent = mini

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Size = UDim2.new(1, -14, 0, 16)
		nameLbl.Position = UDim2.fromOffset(8, 41)
		nameLbl.BackgroundTransparency = 1
		nameLbl.TextXAlignment = Enum.TextXAlignment.Left
		nameLbl.Text = st.Name
		nameLbl.TextColor3 = WHITE_BRIGHT
		nameLbl.Font = Enum.Font.GothamBold
		nameLbl.TextSize = 11
		nameLbl.ZIndex = 38
		nameLbl.Parent = card

		local priceLbl = Instance.new("TextLabel")
		priceLbl.Size = UDim2.new(1, -14, 0, 14)
		priceLbl.Position = UDim2.fromOffset(8, 58)
		priceLbl.BackgroundTransparency = 1
		priceLbl.TextXAlignment = Enum.TextXAlignment.Left
		priceLbl.Text = if st.Price == 0 then "FREE" else formatCash(st.Price)
		priceLbl.TextColor3 = Color3.fromRGB(165, 170, 184)
		priceLbl.Font = Enum.Font.GothamBold
		priceLbl.TextSize = 10
		priceLbl.ZIndex = 38
		priceLbl.Parent = card

		card.Activated:Connect(function()
			chosenPlateStyle = st.Id
			applyPlatePreviewOnly(true)
			rebuildWorkshopUI()
		end)
	end

	y += math.ceil(#DealershipConfig.LicensePlateStyles / 2) * 86 + 6

	-- Live Plate Placement Sliders (Free!)
	local posHdr = Instance.new("TextLabel")
	posHdr.Size = UDim2.new(1, -8, 0, 16)
	posHdr.Position = UDim2.fromOffset(4, y)
	posHdr.BackgroundTransparency = 1
	posHdr.TextXAlignment = Enum.TextXAlignment.Left
	posHdr.Text = "PLATE POSITION  (FREE)"
	posHdr.TextColor3 = Color3.fromRGB(165, 170, 184)
	posHdr.Font = Enum.Font.GothamBold
	posHdr.TextSize = 10
	posHdr.ZIndex = 36
	posHdr.Parent = tabContent
	y += 20

	local function livePlateApply()
		applyPlatePreviewOnly(true)
	end

	y = createLiveSliderCard(
		y,
		"HEIGHT (UP / DOWN)",
		"Lower                                                                   Higher",
		-1.5,
		1.5,
		0.02,
		chosenPlatePosY,
		function(v)
			chosenPlatePosY = v
		end,
		"%+.2f",
		livePlateApply
	)

	y = createLiveSliderCard(
		y,
		"LEFT / RIGHT",
		"Left                                                                     Right",
		-2.5,
		2.5,
		0.02,
		chosenPlatePosX,
		function(v)
			chosenPlatePosX = v
		end,
		"%+.2f",
		livePlateApply
	)

	y = createLiveSliderCard(
		y,
		"DEPTH (IN / OUT)",
		"Flush / In                                                                 Out",
		-1.2,
		1.2,
		0.02,
		chosenPlatePosZ,
		function(v)
			chosenPlatePosZ = v
		end,
		"%+.2f",
		livePlateApply
	)

	y = createLiveSliderCard(
		y,
		"TILT ANGLE",
		"Tilt Down                                                              Tilt Up",
		-35,
		35,
		1,
		chosenPlateTilt,
		function(v)
			chosenPlateTilt = v
		end,
		"%+.0f°",
		livePlateApply
	)

	local resetPlateBtn = Instance.new("TextButton")
	resetPlateBtn.Size = UDim2.new(1, -8, 0, 32)
	resetPlateBtn.Position = UDim2.fromOffset(4, y + 4)
	resetPlateBtn.BackgroundColor3 = Color3.fromRGB(24, 26, 34)
	resetPlateBtn.TextColor3 = WHITE_BRIGHT
	resetPlateBtn.Font = Enum.Font.GothamBold
	resetPlateBtn.TextSize = 11
	resetPlateBtn.Text = "Reset Plate Position"
	resetPlateBtn.ZIndex = 37
	resetPlateBtn.Parent = tabContent
	addCorner(resetPlateBtn, 8)
	addStroke(resetPlateBtn, WHITE_ACCENT, 1, 0.55)
	resetPlateBtn.Activated:Connect(function()
		chosenPlatePosX = 0
		chosenPlatePosY = 0
		chosenPlatePosZ = 0
		chosenPlateTilt = 0
		applyPlatePreviewOnly(true)
		rebuildWorkshopUI()
	end)
end

local function buildInteriorTab()
	local y = 4

	-- Seat Color Swatch Grid Only
	local colHdr = Instance.new("TextLabel")
	colHdr.Size = UDim2.new(1, -8, 0, 18)
	colHdr.Position = UDim2.fromOffset(4, y)
	colHdr.BackgroundTransparency = 1
	colHdr.TextXAlignment = Enum.TextXAlignment.Left
	colHdr.Text = string.format(
		"INTERIOR SEAT COLOR  (%s)",
		formatCash(DealershipConfig.CustomizationPrices.InteriorColor)
	)
	colHdr.TextColor3 = Color3.fromRGB(165, 170, 184)
	colHdr.Font = Enum.Font.GothamBold
	colHdr.TextSize = 10
	colHdr.ZIndex = 36
	colHdr.Parent = tabContent
	y += 24

	local colGrid = Instance.new("Frame")
	colGrid.Size = UDim2.new(1, -8, 0, math.ceil(#DealershipConfig.InteriorColors / 2) * 52)
	colGrid.Position = UDim2.fromOffset(4, y)
	colGrid.BackgroundTransparency = 1
	colGrid.ZIndex = 36
	colGrid.Parent = tabContent

	local colLayout = Instance.new("UIGridLayout")
	colLayout.CellSize = UDim2.new(0.5, -5, 0, 44)
	colLayout.CellPadding = UDim2.fromOffset(8, 8)
	colLayout.SortOrder = Enum.SortOrder.LayoutOrder
	colLayout.Parent = colGrid

	for index, swatch in ipairs(DealershipConfig.InteriorColors) do
		local isSelected = chosenInteriorColor ~= nil and colorsNearlyEqual(chosenInteriorColor, swatch.Color)
		local card = Instance.new("TextButton")
		card.LayoutOrder = index
		card.BackgroundColor3 = if isSelected then Color3.fromRGB(28, 32, 42) else Color3.fromRGB(18, 20, 27)
		card.Text = ""
		card.AutoButtonColor = false
		card.ZIndex = 37
		card.Parent = colGrid
		addCorner(card, 8)
		addStroke(
			card,
			if isSelected then WHITE_BRIGHT else Color3.fromRGB(70, 74, 88),
			if isSelected then 2 else 1,
			if isSelected then 0 else 0.45
		)

		local chip = Instance.new("Frame")
		chip.Size = UDim2.fromOffset(24, 24)
		chip.Position = UDim2.fromOffset(10, 10)
		chip.BackgroundColor3 = swatch.Color
		chip.BorderSizePixel = 0
		chip.ZIndex = 38
		chip.Parent = card
		addCorner(chip, 6)
		addStroke(chip, WHITE_ACCENT, 1, 0.55)

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, -44, 1, 0)
		lbl.Position = UDim2.fromOffset(40, 0)
		lbl.BackgroundTransparency = 1
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Text = swatch.Name
		lbl.TextColor3 = WHITE_BRIGHT
		lbl.Font = Enum.Font.GothamBold
		lbl.TextSize = 11
		lbl.TextTruncate = Enum.TextTruncate.AtEnd
		lbl.ZIndex = 38
		lbl.Parent = card

		card.Activated:Connect(function()
			chosenInteriorColor = swatch.Color
			applyInteriorPreviewOnly()
			rebuildWorkshopUI()
		end)
	end
end

rebuildWorkshopUI = function()
	for _, child in ipairs(tabRow:GetChildren()) do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end

	local tabs = { "PAINT", "WHEELS", "BODYKITS", "STANCE", "INTERIOR", "PLATE" }
	for index, tabName in ipairs(tabs) do
		local isSelected = activeTab == tabName
		local btn = Instance.new("TextButton")
		btn.LayoutOrder = index
		btn.BackgroundColor3 = if isSelected then WHITE_BRIGHT else Color3.fromRGB(22, 24, 32)
		btn.TextColor3 = if isSelected then Color3.fromRGB(14, 15, 20) else Color3.fromRGB(195, 198, 212)
		btn.Font = Enum.Font.GothamBold
		btn.TextSize = 10
		btn.Text = tabName
		btn.ZIndex = 36
		btn.Parent = tabRow
		addCorner(btn, 7)
		addStroke(btn, WHITE_ACCENT, 1, if isSelected then 0 else 0.6)

		btn.Activated:Connect(function()
			activeTab = tabName
			if tabName == "PLATE" then
				workshopOrbitAngle = math.rad(84)
				workshopPitchHeight = 0.18
				workshopCameraZoom = 0.90
				applyPlatePreviewOnly(true)
			elseif tabName == "INTERIOR" then
				workshopOrbitAngle = math.rad(-148)
				workshopPitchHeight = 0.34
				workshopCameraZoom = 0.48
				applyInteriorPreviewOnly()
			else
				workshopCameraZoom = 1.0
			end
			rebuildWorkshopUI()
		end)
	end

	clearTabContent()
	if activeTab == "PAINT" then
		buildPaintTab()
	elseif activeTab == "WHEELS" then
		buildWheelsTab()
	elseif activeTab == "BODYKITS" then
		buildBodykitsTab()
	elseif activeTab == "STANCE" then
		buildStanceTab()
	elseif activeTab == "INTERIOR" then
		buildInteriorTab()
	else
		buildPlateTab()
	end

	updateCheckoutBar()
end

-- ============================================================================
-- LUXURY TUNING STUDIO LOADING SCREEN OVERLAY
-- ============================================================================
local GOLD_ACCENT = Color3.fromRGB(224, 198, 138)

local workshopLoadOverlay = Instance.new("Frame")
workshopLoadOverlay.Name = "WorkshopLoadingScreen"
workshopLoadOverlay.Size = UDim2.fromScale(1, 1)
workshopLoadOverlay.Position = UDim2.fromScale(0, 0)
workshopLoadOverlay.BackgroundColor3 = Color3.fromRGB(9, 10, 14)
workshopLoadOverlay.BackgroundTransparency = 1
workshopLoadOverlay.BorderSizePixel = 0
workshopLoadOverlay.Visible = false
workshopLoadOverlay.Active = true
workshopLoadOverlay.ZIndex = 200
workshopLoadOverlay.Parent = screenGui

local wLoadCenter = Instance.new("Frame")
wLoadCenter.AnchorPoint = Vector2.new(0.5, 0.5)
wLoadCenter.Size = UDim2.fromOffset(400, 170)
wLoadCenter.Position = UDim2.fromScale(0.5, 0.5)
wLoadCenter.BackgroundTransparency = 1
wLoadCenter.ZIndex = 201
wLoadCenter.Parent = workshopLoadOverlay

local wLoadBrand = Instance.new("TextLabel")
wLoadBrand.Size = UDim2.new(1, 0, 0, 22)
wLoadBrand.Position = UDim2.fromOffset(0, 0)
wLoadBrand.BackgroundTransparency = 1
wLoadBrand.Text = "J G   M O T O R S P O R T S   •   T U N I N G"
wLoadBrand.TextColor3 = GOLD_ACCENT
wLoadBrand.TextTransparency = 1
wLoadBrand.Font = Enum.Font.GothamBlack
wLoadBrand.TextSize = 13
wLoadBrand.ZIndex = 202
wLoadBrand.Parent = wLoadCenter

local wLoadDivider = Instance.new("Frame")
wLoadDivider.AnchorPoint = Vector2.new(0.5, 0)
wLoadDivider.Size = UDim2.fromOffset(120, 1)
wLoadDivider.Position = UDim2.new(0.5, 0, 0, 32)
wLoadDivider.BackgroundColor3 = GOLD_ACCENT
wLoadDivider.BackgroundTransparency = 1
wLoadDivider.BorderSizePixel = 0
wLoadDivider.ZIndex = 202
wLoadDivider.Parent = wLoadCenter

local wLoadTitle = Instance.new("TextLabel")
wLoadTitle.Size = UDim2.new(1, 0, 0, 32)
wLoadTitle.Position = UDim2.fromOffset(0, 44)
wLoadTitle.BackgroundTransparency = 1
wLoadTitle.Text = "ENTERING TUNING STUDIO"
wLoadTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
wLoadTitle.TextTransparency = 1
wLoadTitle.Font = Enum.Font.GothamBlack
wLoadTitle.TextSize = 22
wLoadTitle.ZIndex = 202
wLoadTitle.Parent = wLoadCenter

local wLoadVehicle = Instance.new("TextLabel")
wLoadVehicle.Size = UDim2.new(1, 0, 0, 20)
wLoadVehicle.Position = UDim2.fromOffset(0, 78)
wLoadVehicle.BackgroundTransparency = 1
wLoadVehicle.Text = ""
wLoadVehicle.TextColor3 = Color3.fromRGB(165, 172, 188)
wLoadVehicle.TextTransparency = 1
wLoadVehicle.Font = Enum.Font.GothamBold
wLoadVehicle.TextSize = 13
wLoadVehicle.ZIndex = 202
wLoadVehicle.Parent = wLoadCenter

local wLoadTrack = Instance.new("Frame")
wLoadTrack.AnchorPoint = Vector2.new(0.5, 0)
wLoadTrack.Size = UDim2.fromOffset(260, 3)
wLoadTrack.Position = UDim2.new(0.5, 0, 0, 114)
wLoadTrack.BackgroundColor3 = Color3.fromRGB(36, 40, 50)
wLoadTrack.BackgroundTransparency = 1
wLoadTrack.BorderSizePixel = 0
wLoadTrack.ZIndex = 202
wLoadTrack.Parent = wLoadCenter
addCorner(wLoadTrack, 99)

local wLoadFill = Instance.new("Frame")
wLoadFill.Size = UDim2.fromScale(0, 1)
wLoadFill.BackgroundColor3 = GOLD_ACCENT
wLoadFill.BackgroundTransparency = 1
wLoadFill.BorderSizePixel = 0
wLoadFill.ZIndex = 203
wLoadFill.Parent = wLoadTrack
addCorner(wLoadFill, 99)

local wLoadStatus = Instance.new("TextLabel")
wLoadStatus.Size = UDim2.new(1, 0, 0, 18)
wLoadStatus.Position = UDim2.fromOffset(0, 128)
wLoadStatus.BackgroundTransparency = 1
wLoadStatus.Text = "LOCKING VEHICLE..."
wLoadStatus.TextColor3 = Color3.fromRGB(130, 138, 154)
wLoadStatus.TextTransparency = 1
wLoadStatus.Font = Enum.Font.GothamMedium
wLoadStatus.TextSize = 11
wLoadStatus.ZIndex = 202
wLoadStatus.Parent = wLoadCenter

-- isWorkshopTransitioning is declared with the entry prompt near the top

local function setWorkshopLoadProgress(alpha: number, statusText: string, duration: number)
	wLoadStatus.Text = statusText
	TweenService:Create(
		wLoadFill,
		TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = UDim2.fromScale(math.clamp(alpha, 0, 1), 1) }
	):Play()
end

local function fadeWorkshopLoadingScreen(show: boolean, duration: number)
	local ti = TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	if show then
		workshopLoadOverlay.Visible = true
		wLoadFill.Size = UDim2.fromScale(0, 1)
	end
	local bgT = if show then 0 else 1
	local txtT = if show then 0 else 1
	local divT = if show then 0.45 else 1
	TweenService:Create(workshopLoadOverlay, ti, { BackgroundTransparency = bgT }):Play()
	TweenService:Create(wLoadBrand, ti, { TextTransparency = txtT }):Play()
	TweenService:Create(wLoadDivider, ti, { BackgroundTransparency = divT }):Play()
	TweenService:Create(wLoadTitle, ti, { TextTransparency = txtT }):Play()
	TweenService:Create(wLoadVehicle, ti, { TextTransparency = txtT }):Play()
	TweenService:Create(wLoadTrack, ti, { BackgroundTransparency = bgT }):Play()
	TweenService:Create(wLoadFill, ti, { BackgroundTransparency = bgT }):Play()
	TweenService:Create(wLoadStatus, ti, { TextTransparency = txtT }):Play()
	task.wait(duration)
	if not show then
		workshopLoadOverlay.Visible = false
	end
end

-- ============================================================================
-- ENTER / EXIT WORKSHOP & CAMERA ORBIT
-- ============================================================================
local function closeWorkshop()
	if isWorkshopTransitioning then
		return
	end
	isWorkshopTransitioning = true
	wLoadTitle.Text = "EXITING TUNING STUDIO"
	wLoadVehicle.Text = if activeVehicleData then string.upper(activeVehicleData.Name) else ""
	wLoadStatus.Text = "RETURNING TO STREET..."
	fadeWorkshopLoadingScreen(true, 0.16)
	setWorkshopLoadProgress(1, "READY", 0.14)

	ContextActionService:UnbindAction("BlockWorkshopCarDriving")
	workshopRoot.Visible = false
	isDragging = false
	activeVehicleData = nil
	exitFocusMode()
	restoreLightingAndCamera()
	exitWorkshopEvent:FireServer()

	task.wait(0.14)
	fadeWorkshopLoadingScreen(false, 0.26)
	isWorkshopTransitioning = false
end

local function spawnWorkshopPreviewCar(vehicleData)
	buildWorkshopBay()

	local folder = previewsFolder or ReplicatedStorage:FindFirstChild("VehiclePreviews")
	local template = folder and folder:FindFirstChild(vehicleData.ModelName)
	local model: Model
	if template and template:IsA("Model") then
		model = template:Clone()
	else
		model = Instance.new("Model")
		local p = Instance.new("Part")
		p.Size = Vector3.new(6, 2, 13)
		p.Anchored = true
		p.Color = chosenPaintColor
		p.Parent = model
		model.PrimaryPart = p
	end

	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") then
			desc.Anchored = true
			desc.CanCollide = false
		end
	end
	model.Parent = workshopStudioModel

	-- Auto-align car forward axis using its geometry + VehicleSeat (works for any authored rotation)
	local bboxCF, bboxSize = model:GetBoundingBox()
	local currentYaw = -DealershipConfig.GetCarYawAngle(model)
	local currentCenterCF = CFrame.new(bboxCF.Position) * CFrame.Angles(0, currentYaw, 0)
	local pivotOffset = currentCenterCF:ToObjectSpace(model:GetPivot())

	local targetCenterCF = CFrame.new(WORKSHOP_ORIGIN + Vector3.new(0, bboxSize.Y * 0.5 + 0.18, 0))
	model:PivotTo(targetCenterCF * pivotOffset)

	workshopCarModel = model

	-- Compute exact sag by comparing live DriveSeat-to-wheel clearance vs. template DriveSeat-to-wheel clearance
	local previewFrontSag = 0
	local previewRearSag = 0
	local previewSeat = model:FindFirstChild("DriveSeat", true)
	local previewWheels = model:FindFirstChild("Wheels")
	if previewSeat and previewSeat:IsA("BasePart") and previewWheels then
		local seatCF = previewSeat.CFrame
		local fSum, fCnt = 0, 0
		local rSum, rCnt = 0, 0
		for _, w in ipairs(previewWheels:GetChildren()) do
			local pos: Vector3? = nil
			if w:IsA("BasePart") then
				pos = w.Position
			elseif w:IsA("Model") then
				local cf = w:GetBoundingBox()
				pos = cf.Position
			end
			if pos then
				local lp = seatCF:PointToObjectSpace(pos)
				local upper = string.upper(w.Name)
				local isFront = if upper == "FL" or upper == "FR"
					then true
					elseif upper == "RL" or upper == "RR" then false
					else lp.Z <= 0
				local seatAboveWheel = -lp.Y
				if isFront then
					fSum += seatAboveWheel
					fCnt += 1
				else
					rSum += seatAboveWheel
					rCnt += 1
				end
			end
		end
		if fCnt > 0 and workshopLiveFrontClearance ~= nil then
			local templateFront = fSum / fCnt
			previewFrontSag = math.clamp(templateFront - (workshopLiveFrontClearance - savedFrontSusp), -0.8, 0.8)
		end
		if rCnt > 0 and workshopLiveRearClearance ~= nil then
			local templateRear = rSum / rCnt
			previewRearSag = math.clamp(templateRear - (workshopLiveRearClearance - savedRearSusp), -0.8, 0.8)
		end
	end
	workshopCarModel:SetAttribute("PreviewFrontSag", previewFrontSag)
	workshopCarModel:SetAttribute("PreviewRearSag", previewRearSag)
	local maxDim = math.max(bboxSize.X, bboxSize.Y, bboxSize.Z, 8)
	workshopCameraDistance = maxDim * 1.18
	workshopCameraZoom = 1.0
	workshopTargetPos = WORKSHOP_ORIGIN + Vector3.new(0, bboxSize.Y * 0.42, 0)
	workshopOrbitAngle = math.rad(-135)
	workshopPitchHeight = 0.26

	applyAllPreviewsToWorkshopCar()
end

enterWorkshopEvent.OnClientEvent:Connect(function(payload)
	print("[CustomizationClient] EnterWorkshop received:", type(payload) == "table" and payload.VehicleId or payload)
	if type(payload) ~= "table" or type(payload.VehicleId) ~= "string" then
		return
	end
	local vehicleData = DealershipConfig.GetVehicleById(payload.VehicleId)
	if not vehicleData then
		return
	end
	if isWorkshopTransitioning then
		return
	end
	isWorkshopTransitioning = true
	screenGui.Enabled = true

	wLoadTitle.Text = "ENTERING TUNING STUDIO"
	wLoadVehicle.Text = string.upper(vehicleData.Name or "")
	wLoadStatus.Text = "LOCKING VEHICLE..."
	fadeWorkshopLoadingScreen(true, 0.2)
	setWorkshopLoadProgress(0.32, "LOCKING VEHICLE...", 0.22)

	activeVehicleData = vehicleData
	activeTab = "PAINT"

	local pRGB = payload.PaintColor
	savedPaintColor = if type(pRGB) == "table" and #pRGB == 3
		then Color3.fromRGB(pRGB[1], pRGB[2], pRGB[3])
		else vehicleData.Color
	savedPaintFinish = payload.PaintFinish or "Gloss"

	local wRGB = payload.WheelColor
	savedWheelColor = if type(wRGB) == "table" and #wRGB == 3
		then Color3.fromRGB(wRGB[1], wRGB[2], wRGB[3])
		else nil
	savedWheelStyle = payload.WheelStyle or "Stock"
	savedBodykit = payload.Bodykit or "Stock"
	savedFrontSusp = if type(payload.FrontSusp) == "number" then payload.FrontSusp else 0
	savedRearSusp = if type(payload.RearSusp) == "number" then payload.RearSusp else 0
	savedFrontOffset = if type(payload.FrontOffset) == "number" then payload.FrontOffset else 0
	savedRearOffset = if type(payload.RearOffset) == "number" then payload.RearOffset else 0
	savedFrontCamber = if type(payload.FrontCamber) == "number" then payload.FrontCamber else 0
	savedRearCamber = if type(payload.RearCamber) == "number" then payload.RearCamber else 0
	savedPlateText = DealershipConfig.SanitizePlateText(payload.PlateText)
	savedPlateStyle = if type(payload.PlateStyle) == "string" then payload.PlateStyle else "ClassicWhite"
	savedPlatePosX = if type(payload.PlatePosX) == "number" then payload.PlatePosX else 0
	savedPlatePosY = if type(payload.PlatePosY) == "number" then payload.PlatePosY else 0
	savedPlatePosZ = if type(payload.PlatePosZ) == "number" then payload.PlatePosZ else 0
	savedPlateTilt = if type(payload.PlateTilt) == "number" then payload.PlateTilt else 0
	local iRGB = payload.InteriorColor
	savedInteriorColor = if type(iRGB) == "table" and #iRGB == 3
		then Color3.fromRGB(iRGB[1], iRGB[2], iRGB[3])
		else nil
	savedInteriorMaterial = if type(payload.InteriorMaterial) == "string" then payload.InteriorMaterial else "Leather"
	savedInteriorAmbient = if type(payload.InteriorAmbient) == "string" then payload.InteriorAmbient else "Off"

	chosenPaintColor = savedPaintColor
	chosenPaintFinish = savedPaintFinish
	chosenWheelColor = savedWheelColor
	chosenWheelStyle = savedWheelStyle
	chosenBodykit = savedBodykit
	chosenFrontSusp = savedFrontSusp
	chosenRearSusp = savedRearSusp
	chosenFrontOffset = savedFrontOffset
	chosenRearOffset = savedRearOffset
	chosenFrontCamber = savedFrontCamber
	chosenRearCamber = savedRearCamber
	chosenPlateText = savedPlateText
	chosenPlateStyle = savedPlateStyle
	chosenPlatePosX = savedPlatePosX
	chosenPlatePosY = savedPlatePosY
	chosenPlatePosZ = savedPlatePosZ
	chosenPlateTilt = savedPlateTilt
	chosenInteriorColor = savedInteriorColor
	chosenInteriorMaterial = savedInteriorMaterial
	chosenInteriorAmbient = savedInteriorAmbient
	workshopLiveFrontClearance = if type(payload.LiveFrontClearance) == "number" then payload.LiveFrontClearance else nil
	workshopLiveRearClearance = if type(payload.LiveRearClearance) == "number" then payload.LiveRearClearance else nil

	carNameLabel.Text = vehicleData.Name

	local cam = Workspace.CurrentCamera
	if cam then
		if not savedCameraType then
			savedCameraType = cam.CameraType
			savedCameraFOV = cam.FieldOfView
		end
		cam.CameraType = Enum.CameraType.Scriptable
		cam.FieldOfView = 42
	end

	setWorkshopLoadProgress(0.66, "BUILDING STUDIO BAY...", 0.22)
	local okLight, errLight = pcall(applyWorkshopLighting)
	if not okLight then
		warn("[CustomizationClient] Lighting error:", errLight)
	end
	local okSpawn, errSpawn = pcall(spawnWorkshopPreviewCar, vehicleData)
	if not okSpawn then
		warn("[CustomizationClient] Preview spawn error:", errSpawn)
	end
	setWorkshopLoadProgress(0.9, "CALIBRATING CAMERAS...", 0.2)
	local okUI, errUI = pcall(rebuildWorkshopUI)
	if not okUI then
		warn("[CustomizationClient] UI rebuild error:", errUI)
	end
	enterFocusMode()
	screenGui.Enabled = true
	workshopRoot.Visible = true

	-- Block driving & jump keys while inside the Workshop (still allows typing in the Plate TextBox!)
	ContextActionService:BindActionAtPriority(
		"BlockWorkshopCarDriving",
		function()
			if UserInputService:GetFocusedTextBox() then
				return Enum.ContextActionResult.Pass
			end
			return Enum.ContextActionResult.Sink
		end,
		false,
		Enum.ContextActionPriority.High.Value + 500,
		Enum.KeyCode.W,
		Enum.KeyCode.A,
		Enum.KeyCode.S,
		Enum.KeyCode.D,
		Enum.KeyCode.Up,
		Enum.KeyCode.Down,
		Enum.KeyCode.Left,
		Enum.KeyCode.Right,
		Enum.KeyCode.Space,
		Enum.KeyCode.LeftShift,
		Enum.KeyCode.RightShift,
		Enum.KeyCode.E,
		Enum.KeyCode.Q
	)

	setWorkshopLoadProgress(1, "STUDIO READY", 0.18)
	task.wait(0.24)
	fadeWorkshopLoadingScreen(false, 0.3)
	isWorkshopTransitioning = false
end)

exitButton.Activated:Connect(function()
	closeWorkshop()
end)

applyButton.Activated:Connect(function()
	if isBusy or not activeVehicleData then
		return
	end
	isBusy = true
	local result = applyCustomizationRemote:InvokeServer({
		PaintColor = chosenPaintColor,
		PaintFinish = chosenPaintFinish,
		WheelColor = chosenWheelColor,
		WheelStyle = chosenWheelStyle,
		Bodykit = chosenBodykit,
		FrontSusp = chosenFrontSusp,
		RearSusp = chosenRearSusp,
		FrontOffset = chosenFrontOffset,
		RearOffset = chosenRearOffset,
		FrontCamber = chosenFrontCamber,
		RearCamber = chosenRearCamber,
		PlateText = chosenPlateText,
		PlateStyle = chosenPlateStyle,
		PlatePosX = chosenPlatePosX,
		PlatePosY = chosenPlatePosY,
		PlatePosZ = chosenPlatePosZ,
		PlateTilt = chosenPlateTilt,
		InteriorColor = chosenInteriorColor,
		InteriorMaterial = chosenInteriorMaterial,
		InteriorAmbient = chosenInteriorAmbient,
	})
	if result and result.Success then
		showToast(result.Message or "Upgrades installed!", true)
		closeWorkshop()
	else
		showToast(result and result.Message or "Could not apply customization.", false)
	end
	isBusy = false
end)

-- 360-degree camera orbit input
dragLayer.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		isDragging = true
		lastDragX = input.Position.X
		lastDragY = input.Position.Y
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		isDragging = false
	end
end)

UserInputService.InputChanged:Connect(function(input)
	if not isDragging or not workshopRoot.Visible then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
		local dx = input.Position.X - lastDragX
		local dy = input.Position.Y - lastDragY
		lastDragX = input.Position.X
		lastDragY = input.Position.Y

		workshopOrbitAngle -= dx * 0.0085
		workshopPitchHeight = math.clamp(workshopPitchHeight + dy * 0.004, 0.1, 0.6)
	end
end)

RunService.RenderStepped:Connect(function()
	if not workshopRoot.Visible then
		return
	end
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local dist = workshopCameraDistance * workshopCameraZoom
	local offset = Vector3.new(
		math.cos(workshopOrbitAngle) * dist,
		dist * workshopPitchHeight,
		math.sin(workshopOrbitAngle) * dist
	)
	cam.CFrame = CFrame.lookAt(workshopTargetPos + offset, workshopTargetPos)
end)

print("[CustomizationClient] Ready")
