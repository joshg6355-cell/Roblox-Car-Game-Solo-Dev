-- Destination in Roblox Studio: StarterPlayer > StarterPlayerScripts > LocalScript named "AdminClient"
--[[
	============================================================================
	JG MOTORSPORTS — ADMIN PANEL (client)
	============================================================================
	The panel is built for everyone but stays hidden until the server confirms a
	rank (RemoteFunction AdminCheck). The server re-checks every action, so a
	modified client gains nothing.

	Tabs: MONEY · GARAGE · PLAYER · ACCESS · SERVER
	Open with the ADMIN button under SETTINGS, or the F2 key.
	============================================================================
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local AdminConfig = require(ReplicatedStorage:WaitForChild("AdminConfig"))
local remotes = ReplicatedStorage:WaitForChild("AdminRemotes")
local checkRemote = remotes:WaitForChild("AdminCheck") :: RemoteFunction
local actionRemote = remotes:WaitForChild("AdminAction") :: RemoteFunction
local adminEvent = remotes:WaitForChild("AdminEvent") :: RemoteEvent
local announceRemote = remotes:WaitForChild("AdminAnnounce") :: RemoteEvent

-- ============================================================================
-- PALETTE (matches the dealership / job / workshop HUDs)
-- ============================================================================
local WHITE_BRIGHT = Color3.fromRGB(255, 255, 255)
local WHITE_SOFT = Color3.fromRGB(226, 230, 240)
local TEXT_MUTED = Color3.fromRGB(148, 156, 172)
local GOLD_ACCENT = Color3.fromRGB(212, 187, 140)
local OBSIDIAN_TOP = Color3.fromRGB(22, 23, 29)
local OBSIDIAN_BOT = Color3.fromRGB(8, 9, 12)
local HAIRLINE = Color3.fromRGB(255, 255, 255)
local DANGER = Color3.fromRGB(232, 122, 122)

-- ============================================================================
-- HELPERS
-- ============================================================================
local function addCorner(instance: Instance, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = instance
end

local function addStroke(instance: Instance, color: Color3, thickness: number, transparency: number?): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.Transparency = transparency or 0
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = instance
	return stroke
end

local function addGradient(instance: Instance, topColor: Color3, bottomColor: Color3, rotation: number?)
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(topColor, bottomColor)
	gradient.Rotation = rotation or 90
	gradient.Parent = instance
	return gradient
end

-- Roblox has no letter-spacing, so eyebrows are written with spaces
local function spaced(text: string): string
	local upper = string.upper(text)
	local out = table.create(#upper * 2)
	for index = 1, #upper do
		local character = string.sub(upper, index, index)
		if character ~= " " then
			if #out > 0 then
				table.insert(out, " ")
			end
			table.insert(out, character)
		end
	end
	return table.concat(out)
end

local function formatCash(amount: number): string
	local text = tostring(math.floor(amount))
	local sign = ""
	if string.sub(text, 1, 1) == "-" then
		sign = "-"
		text = string.sub(text, 2)
	end
	local reversed = string.reverse(text)
	local parts = {}
	for index = 1, #reversed, 3 do
		table.insert(parts, string.sub(reversed, index, index + 2))
	end
	return sign .. "$" .. string.reverse(table.concat(parts, ","))
end

-- ============================================================================
-- SCREEN GUI
-- ============================================================================
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "JGAdminGui"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.DisplayOrder = AdminConfig.GuiDisplayOrder
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Global
screenGui.Enabled = true
screenGui.Parent = playerGui

-- ============================================================================
-- LAUNCHER BUTTON (under SETTINGS, left edge)
-- ============================================================================
local launcher = Instance.new("TextButton")
launcher.Name = "AdminButton"
launcher.Size = UDim2.fromOffset(152, 40)
launcher.Position = UDim2.new(0, 18, 0.5, 138)
launcher.BackgroundColor3 = Color3.fromRGB(16, 18, 24)
launcher.BackgroundTransparency = 0.04
launcher.Text = ""
launcher.AutoButtonColor = false
launcher.Visible = false
launcher.ZIndex = 16
launcher.Parent = screenGui
addCorner(launcher, 10)
local launcherStroke = addStroke(launcher, GOLD_ACCENT, 1.2, 0.45)

local launcherLabel = Instance.new("TextLabel")
launcherLabel.Size = UDim2.new(1, -44, 1, 0)
launcherLabel.Position = UDim2.fromOffset(38, 0)
launcherLabel.BackgroundTransparency = 1
launcherLabel.Text = "ADMIN"
launcherLabel.TextColor3 = WHITE_BRIGHT
launcherLabel.Font = Enum.Font.GothamBold
launcherLabel.TextSize = 13
launcherLabel.TextXAlignment = Enum.TextXAlignment.Left
launcherLabel.ZIndex = 17
launcherLabel.Parent = launcher

-- Small gold shield/diamond mark
local launcherMark = Instance.new("Frame")
launcherMark.Name = "Mark"
launcherMark.AnchorPoint = Vector2.new(0.5, 0.5)
launcherMark.Size = UDim2.fromOffset(11, 11)
launcherMark.Position = UDim2.new(0, 19, 0.5, 0)
launcherMark.BackgroundColor3 = GOLD_ACCENT
launcherMark.BorderSizePixel = 0
launcherMark.ZIndex = 17
launcherMark.Parent = launcher
addCorner(launcherMark, 2)
local launcherMarkInner = Instance.new("Frame")
launcherMarkInner.AnchorPoint = Vector2.new(0.5, 0.5)
launcherMarkInner.Size = UDim2.fromOffset(5, 5)
launcherMarkInner.Position = UDim2.fromScale(0.5, 0.5)
launcherMarkInner.BackgroundColor3 = Color3.fromRGB(12, 13, 18)
launcherMarkInner.BorderSizePixel = 0
launcherMarkInner.ZIndex = 18
launcherMarkInner.Parent = launcherMark
addCorner(launcherMarkInner, 1)

launcher.MouseEnter:Connect(function()
	TweenService:Create(launcher, TweenInfo.new(0.15), { BackgroundTransparency = 0 }):Play()
	launcherStroke.Transparency = 0.2
end)
launcher.MouseLeave:Connect(function()
	TweenService:Create(launcher, TweenInfo.new(0.15), { BackgroundTransparency = 0.04 }):Play()
	launcherStroke.Transparency = 0.45
end)

-- ============================================================================
-- OVERLAY + CARD
-- ============================================================================
local overlay = Instance.new("Frame")
overlay.Name = "AdminOverlay"
overlay.Size = UDim2.fromScale(1, 1)
overlay.BackgroundColor3 = Color3.fromRGB(3, 4, 7)
overlay.BackgroundTransparency = 0.42
overlay.Visible = false
overlay.Active = true
overlay.ZIndex = 40
overlay.Parent = screenGui

local card = Instance.new("Frame")
card.Name = "AdminCard"
card.AnchorPoint = Vector2.new(0.5, 0.5)
card.Size = UDim2.new(0.72, 0, 0.8, 0)
card.Position = UDim2.fromScale(0.5, 0.5)
card.BackgroundColor3 = OBSIDIAN_TOP
card.BorderSizePixel = 0
card.ClipsDescendants = true
card.ZIndex = 41
card.Parent = overlay
addCorner(card, 18)
addGradient(card, OBSIDIAN_TOP, OBSIDIAN_BOT, 115)
addStroke(card, HAIRLINE, 1.2, 0.84)

local cardConstraint = Instance.new("UISizeConstraint")
cardConstraint.MinSize = Vector2.new(360, 440)
cardConstraint.MaxSize = Vector2.new(880, 620)
cardConstraint.Parent = card

local topHairline = Instance.new("Frame")
topHairline.Size = UDim2.new(1, -56, 0, 1)
topHairline.Position = UDim2.fromOffset(28, 0)
topHairline.BackgroundColor3 = HAIRLINE
topHairline.BackgroundTransparency = 0.55
topHairline.BorderSizePixel = 0
topHairline.ZIndex = 42
topHairline.Parent = card

-- ---- header ---------------------------------------------------------------
local header = Instance.new("Frame")
header.Size = UDim2.new(1, 0, 0, 86)
header.BackgroundTransparency = 1
header.ZIndex = 42
header.Parent = card

local eyebrow = Instance.new("TextLabel")
eyebrow.Size = UDim2.new(1, -220, 0, 14)
eyebrow.Position = UDim2.fromOffset(30, 20)
eyebrow.BackgroundTransparency = 1
eyebrow.Text = spaced("JG Motorsports") .. "   ·   " .. spaced("Control")
eyebrow.TextColor3 = GOLD_ACCENT
eyebrow.Font = Enum.Font.GothamBold
eyebrow.TextSize = 10
eyebrow.TextXAlignment = Enum.TextXAlignment.Left
eyebrow.ZIndex = 43
eyebrow.Parent = header

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -220, 0, 30)
title.Position = UDim2.fromOffset(28, 34)
title.BackgroundTransparency = 1
title.Text = "ADMIN PANEL"
title.TextColor3 = WHITE_BRIGHT
title.Font = Enum.Font.GothamBlack
title.TextSize = 25
title.TextXAlignment = Enum.TextXAlignment.Left
title.ZIndex = 43
title.Parent = header

local rankBadge = Instance.new("Frame")
rankBadge.Name = "RankBadge"
rankBadge.AnchorPoint = Vector2.new(1, 0)
rankBadge.Size = UDim2.fromOffset(190, 26)
rankBadge.Position = UDim2.new(1, -70, 0, 24)
rankBadge.BackgroundColor3 = WHITE_BRIGHT
rankBadge.BackgroundTransparency = 0.94
rankBadge.ZIndex = 43
rankBadge.Parent = header
addCorner(rankBadge, 13)
local rankBadgeStroke = addStroke(rankBadge, GOLD_ACCENT, 1, 0.55)

local rankBadgeLabel = Instance.new("TextLabel")
rankBadgeLabel.Size = UDim2.new(1, -12, 1, 0)
rankBadgeLabel.Position = UDim2.fromOffset(6, 0)
rankBadgeLabel.BackgroundTransparency = 1
rankBadgeLabel.Text = "NO ACCESS"
rankBadgeLabel.TextColor3 = GOLD_ACCENT
rankBadgeLabel.Font = Enum.Font.GothamBold
rankBadgeLabel.TextSize = 10
rankBadgeLabel.ZIndex = 44
rankBadgeLabel.Parent = rankBadge

local closeButton = Instance.new("TextButton")
closeButton.Name = "CloseAdmin"
closeButton.AnchorPoint = Vector2.new(1, 0)
closeButton.Size = UDim2.fromOffset(34, 34)
closeButton.Position = UDim2.new(1, -24, 0, 20)
closeButton.BackgroundColor3 = WHITE_BRIGHT
closeButton.BackgroundTransparency = 1
closeButton.Text = "✕"
closeButton.TextColor3 = WHITE_SOFT
closeButton.Font = Enum.Font.GothamBold
closeButton.TextSize = 15
closeButton.AutoButtonColor = false
closeButton.ZIndex = 44
closeButton.Parent = header
addCorner(closeButton, 99)
addStroke(closeButton, HAIRLINE, 1, 0.35)
closeButton.MouseEnter:Connect(function()
	closeButton.BackgroundTransparency = 0.9
	closeButton.TextColor3 = WHITE_BRIGHT
end)
closeButton.MouseLeave:Connect(function()
	closeButton.BackgroundTransparency = 1
	closeButton.TextColor3 = WHITE_SOFT
end)

local headerRule = Instance.new("Frame")
headerRule.Size = UDim2.new(1, -56, 0, 1)
headerRule.Position = UDim2.fromOffset(28, 86)
headerRule.BackgroundColor3 = HAIRLINE
headerRule.BackgroundTransparency = 0.86
headerRule.BorderSizePixel = 0
headerRule.ZIndex = 42
headerRule.Parent = card

-- ---- sidebar --------------------------------------------------------------
local sidebar = Instance.new("Frame")
sidebar.Size = UDim2.new(0, 154, 1, -170)
sidebar.Position = UDim2.fromOffset(24, 104)
sidebar.BackgroundTransparency = 1
sidebar.ZIndex = 42
sidebar.Parent = card

local sidebarLayout = Instance.new("UIListLayout")
sidebarLayout.Padding = UDim.new(0, 4)
sidebarLayout.SortOrder = Enum.SortOrder.LayoutOrder
sidebarLayout.Parent = sidebar

local sidebarRule = Instance.new("Frame")
sidebarRule.AnchorPoint = Vector2.new(1, 0)
sidebarRule.Size = UDim2.new(0, 1, 1, -170)
sidebarRule.Position = UDim2.new(0, 178, 0, 104)
sidebarRule.BackgroundColor3 = HAIRLINE
sidebarRule.BackgroundTransparency = 0.9
sidebarRule.BorderSizePixel = 0
sidebarRule.ZIndex = 42
sidebarRule.Parent = card

-- ---- content column -------------------------------------------------------
local contentColumn = Instance.new("Frame")
contentColumn.Size = UDim2.new(1, -228, 1, -170)
contentColumn.Position = UDim2.fromOffset(202, 104)
contentColumn.BackgroundTransparency = 1
contentColumn.ZIndex = 42
contentColumn.Parent = card

-- target bar
local targetLabel = Instance.new("TextLabel")
targetLabel.Size = UDim2.new(0, 60, 0, 12)
targetLabel.Position = UDim2.fromOffset(0, 2)
targetLabel.BackgroundTransparency = 1
targetLabel.Text = spaced("Target")
targetLabel.TextColor3 = TEXT_MUTED
targetLabel.Font = Enum.Font.GothamBold
targetLabel.TextSize = 9
targetLabel.TextXAlignment = Enum.TextXAlignment.Left
targetLabel.ZIndex = 43
targetLabel.Parent = contentColumn

local balanceLabel = Instance.new("TextLabel")
balanceLabel.AnchorPoint = Vector2.new(1, 0)
balanceLabel.Size = UDim2.new(0, 220, 0, 14)
balanceLabel.Position = UDim2.new(1, 0, 0, 0)
balanceLabel.BackgroundTransparency = 1
balanceLabel.Text = "$0"
balanceLabel.TextColor3 = WHITE_BRIGHT
balanceLabel.Font = Enum.Font.GothamBlack
balanceLabel.TextSize = 15
balanceLabel.TextXAlignment = Enum.TextXAlignment.Right
balanceLabel.ZIndex = 43
balanceLabel.Parent = contentColumn

local targetScroll = Instance.new("ScrollingFrame")
targetScroll.Name = "TargetBar"
targetScroll.Size = UDim2.new(1, 0, 0, 30)
targetScroll.Position = UDim2.fromOffset(0, 18)
targetScroll.BackgroundTransparency = 1
targetScroll.BorderSizePixel = 0
targetScroll.ScrollBarThickness = 0
targetScroll.ScrollingDirection = Enum.ScrollingDirection.X
targetScroll.CanvasSize = UDim2.new(0, 0, 0, 30)
targetScroll.AutomaticCanvasSize = Enum.AutomaticSize.X
targetScroll.ZIndex = 43
targetScroll.Parent = contentColumn

local targetLayout = Instance.new("UIListLayout")
targetLayout.FillDirection = Enum.FillDirection.Horizontal
targetLayout.Padding = UDim.new(0, 6)
targetLayout.SortOrder = Enum.SortOrder.LayoutOrder
targetLayout.VerticalAlignment = Enum.VerticalAlignment.Center
targetLayout.Parent = targetScroll

local contentRule = Instance.new("Frame")
contentRule.Size = UDim2.new(1, 0, 0, 1)
contentRule.Position = UDim2.fromOffset(0, 56)
contentRule.BackgroundColor3 = HAIRLINE
contentRule.BackgroundTransparency = 0.9
contentRule.BorderSizePixel = 0
contentRule.ZIndex = 43
contentRule.Parent = contentColumn

local contentFrame = Instance.new("ScrollingFrame")
contentFrame.Name = "Content"
contentFrame.Size = UDim2.new(1, 0, 1, -70)
contentFrame.Position = UDim2.fromOffset(0, 68)
contentFrame.BackgroundTransparency = 1
contentFrame.BorderSizePixel = 0
contentFrame.ScrollBarThickness = 2
contentFrame.ScrollBarImageColor3 = WHITE_BRIGHT
contentFrame.ScrollBarImageTransparency = 0.72
contentFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
contentFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
contentFrame.ScrollingDirection = Enum.ScrollingDirection.Y
contentFrame.ZIndex = 43
contentFrame.Parent = contentColumn

local contentLayout = Instance.new("UIListLayout")
contentLayout.Padding = UDim.new(0, 10)
contentLayout.SortOrder = Enum.SortOrder.LayoutOrder
contentLayout.Parent = contentFrame

-- ---- toast ----------------------------------------------------------------
local toast = Instance.new("Frame")
toast.Name = "AdminToast"
toast.AnchorPoint = Vector2.new(0.5, 1)
toast.Size = UDim2.new(0, 380, 0, 30)
toast.Position = UDim2.new(0.5, 0, 1, -14)
toast.BackgroundColor3 = WHITE_BRIGHT
toast.BackgroundTransparency = 0.94
toast.ZIndex = 45
toast.Visible = false
toast.Parent = card
addCorner(toast, 8)
addStroke(toast, HAIRLINE, 1, 0.8)

local toastLabel = Instance.new("TextLabel")
toastLabel.Size = UDim2.new(1, -20, 1, 0)
toastLabel.Position = UDim2.fromOffset(10, 0)
toastLabel.BackgroundTransparency = 1
toastLabel.Text = ""
toastLabel.TextColor3 = WHITE_SOFT
toastLabel.Font = Enum.Font.GothamMedium
toastLabel.TextSize = 11
toastLabel.TextTruncate = Enum.TextTruncate.AtEnd
toastLabel.ZIndex = 46
toastLabel.Parent = toast

local toastToken = 0
local function showToast(message: string, good: boolean?)
	toastToken += 1
	local token = toastToken
	toastLabel.Text = message
	toastLabel.TextColor3 = if good == false then DANGER else WHITE_SOFT
	toast.Visible = true
	toast.BackgroundTransparency = 1
	TweenService:Create(toast, TweenInfo.new(0.16), { BackgroundTransparency = 0.94 }):Play()
	task.delay(3.2, function()
		if token ~= toastToken then
			return
		end
		local tween = TweenService:Create(toast, TweenInfo.new(0.2), { BackgroundTransparency = 1 })
		tween:Play()
		tween.Completed:Once(function()
			if token == toastToken then
				toast.Visible = false
			end
		end)
	end)
end

-- ============================================================================
-- STATE
-- ============================================================================
type PanelState = {
	Players: { any },
	Catalog: { any },
	Access: { any },
	AccessSaved: boolean?,
}

local myRank = ""
local features: { [string]: boolean } = {}
local panelState: PanelState = { Players = {}, Catalog = {}, Access = {} }
local targetUserId = player.UserId
local activeTab = "Money"
local isOpen = false
local busy = false

local refreshState: (boolean?) -> ()
local renderTab: () -> ()
local rebuildTargetBar: () -> ()

local TABS = {
	{ Key = "Money", Label = "MONEY", Feature = "Money" },
	{ Key = "Garage", Label = "GARAGE", Feature = "Garage" },
	{ Key = "Player", Label = "PLAYER", Feature = "Player" },
	{ Key = "Access", Label = "ACCESS", Feature = "Access" },
	{ Key = "Server", Label = "SERVER", Feature = "Server" },
}

local function findTarget(): any?
	for _, entry in ipairs(panelState.Players) do
		if entry.UserId == targetUserId then
			return entry
		end
	end
	return nil
end

local function targetName(): string
	local entry = findTarget()
	if entry then
		return entry.Name
	end
	return "player"
end

local function updateBalance()
	local entry = findTarget()
	if entry then
		balanceLabel.Text = formatCash(entry.Cash or 0)
	else
		balanceLabel.Text = "—"
	end
end

-- ============================================================================
-- SMALL CONTROLS
-- ============================================================================
local function makeChip(parent: Instance, text: string, width: number, order: number, active: boolean, onClick: () -> ()): TextButton
	local chip = Instance.new("TextButton")
	-- Fixed width, stretched to the parent row's height
	chip.Size = UDim2.new(0, width, 1, 0)
	chip.BackgroundColor3 = WHITE_BRIGHT
	chip.BackgroundTransparency = if active then 0 else 1
	chip.Text = text
	chip.TextColor3 = if active then Color3.fromRGB(10, 11, 15) else TEXT_MUTED
	chip.Font = Enum.Font.GothamBold
	chip.TextSize = 10
	chip.AutoButtonColor = false
	chip.LayoutOrder = order
	chip.ZIndex = 44
	chip.Parent = parent
	addCorner(chip, 8)
	local stroke = addStroke(chip, HAIRLINE, 1, if active then 1 else 0.86)

	chip.Activated:Connect(onClick)
	chip.MouseEnter:Connect(function()
		if chip.BackgroundTransparency > 0.5 then
			chip.TextColor3 = WHITE_BRIGHT
			stroke.Transparency = 0.4
		end
	end)
	chip.MouseLeave:Connect(function()
		if chip.BackgroundTransparency > 0.5 then
			chip.TextColor3 = TEXT_MUTED
			stroke.Transparency = 0.86
		end
	end)
	return chip
end

local function makeButton(parent: Instance, text: string, size: UDim2, order: number, variant: string, onClick: (() -> ())?): TextButton
	local button = Instance.new("TextButton")
	button.Size = size
	button.BackgroundColor3 = WHITE_BRIGHT
	button.Text = text
	button.Font = Enum.Font.GothamBold
	button.TextSize = 10
	button.AutoButtonColor = false
	button.LayoutOrder = order
	button.ZIndex = 44
	button.Parent = parent
	addCorner(button, 9)

	local stroke
	if variant == "primary" then
		button.BackgroundTransparency = 0
		button.TextColor3 = Color3.fromRGB(10, 11, 15)
	elseif variant == "danger" then
		button.BackgroundTransparency = 1
		button.TextColor3 = DANGER
		stroke = addStroke(button, DANGER, 1, 0.55)
	else
		button.BackgroundTransparency = 1
		button.TextColor3 = WHITE_SOFT
		stroke = addStroke(button, HAIRLINE, 1, 0.7)
	end

	if variant == "primary" then
		button.MouseEnter:Connect(function()
			TweenService:Create(button, TweenInfo.new(0.13), { BackgroundTransparency = 0.08 }):Play()
		end)
		button.MouseLeave:Connect(function()
			TweenService:Create(button, TweenInfo.new(0.13), { BackgroundTransparency = 0 }):Play()
		end)
	else
		button.MouseEnter:Connect(function()
			button.BackgroundTransparency = 0.92
			button.TextColor3 = if variant == "danger" then Color3.fromRGB(255, 160, 160) else WHITE_BRIGHT
			if stroke then
				stroke.Transparency = 0.3
			end
		end)
		button.MouseLeave:Connect(function()
			button.BackgroundTransparency = 1
			button.TextColor3 = if variant == "danger" then DANGER else WHITE_SOFT
			if stroke then
				stroke.Transparency = if variant == "danger" then 0.55 else 0.7
			end
		end)
	end

	if onClick then
		button.Activated:Connect(onClick)
	end
	return button
end

local function makeCaption(parent: Instance, text: string, order: number): TextLabel
	local caption = Instance.new("TextLabel")
	caption.Size = UDim2.new(1, 0, 0, 14)
	caption.BackgroundTransparency = 1
	caption.Text = text
	caption.TextColor3 = TEXT_MUTED
	caption.Font = Enum.Font.GothamMedium
	caption.TextSize = 10
	caption.TextXAlignment = Enum.TextXAlignment.Left
	caption.LayoutOrder = order
	caption.ZIndex = 44
	caption.Parent = parent
	return caption
end

local function makeSection(parent: Instance, text: string, order: number): Frame
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, 18)
	row.BackgroundTransparency = 1
	row.LayoutOrder = order
	row.ZIndex = 44
	row.Parent = parent

	local tick = Instance.new("Frame")
	tick.Size = UDim2.fromOffset(12, 2)
	tick.Position = UDim2.new(0, 0, 0.5, 0)
	tick.AnchorPoint = Vector2.new(0, 0.5)
	tick.BackgroundColor3 = GOLD_ACCENT
	tick.BorderSizePixel = 0
	tick.ZIndex = 45
	tick.Parent = row
	addCorner(tick, 2)

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, -20, 1, 0)
	label.Position = UDim2.fromOffset(20, 0)
	label.BackgroundTransparency = 1
	label.Text = spaced(text)
	label.TextColor3 = TEXT_MUTED
	label.Font = Enum.Font.GothamBold
	label.TextSize = 9
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.ZIndex = 45
	label.Parent = row
	return row
end

local function makeTextBox(parent: Instance, placeholder: string, order: number): TextBox
	local box = Instance.new("TextBox")
	box.Size = UDim2.new(1, 0, 0, 34)
	box.BackgroundColor3 = WHITE_BRIGHT
	box.BackgroundTransparency = 0.955
	box.BorderSizePixel = 0
	box.Text = ""
	box.PlaceholderText = placeholder
	box.PlaceholderColor3 = Color3.fromRGB(110, 118, 134)
	box.TextColor3 = WHITE_BRIGHT
	box.Font = Enum.Font.GothamMedium
	box.TextSize = 11
	box.TextXAlignment = Enum.TextXAlignment.Left
	box.ClearTextOnFocus = false
	box.LayoutOrder = order
	box.ZIndex = 44
	box.Parent = parent
	addCorner(box, 9)
	addStroke(box, HAIRLINE, 1, 0.88)

	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 12)
	padding.PaddingRight = UDim.new(0, 12)
	padding.Parent = box
	return box
end

local function clearContent()
	for _, child in ipairs(contentFrame:GetChildren()) do
		if not child:IsA("UIListLayout") and not child:IsA("UIPadding") then
			child:Destroy()
		end
	end
end

-- ============================================================================
-- SERVER CALLS
-- ============================================================================
local function runAction(action: string, payload: any?, quiet: boolean?): boolean
	if busy then
		return false
	end
	busy = true
	local ok, result = pcall(function()
		return actionRemote:InvokeServer(action, payload or {})
	end)
	busy = false
	if not ok then
		showToast("Server did not answer. Check Output.", false)
		return false
	end
	if type(result) ~= "table" then
		return false
	end
	if result.Message and result.Message ~= "" then
		showToast(result.Message, result.Ok == true)
	end
	if result.Ok then
		if result.State then
			panelState = result.State
			rebuildTargetBar()
			updateBalance()
			renderTab()
		else
			refreshState()
		end
	end
	return result.Ok == true
end

function refreshState(silent: boolean?)
	local ok, result = pcall(function()
		return actionRemote:InvokeServer("GetState", {})
	end)
	if ok and type(result) == "table" and result.Ok and type(result.State) == "table" then
		panelState = result.State
		if not findTarget() then
			targetUserId = player.UserId
		end
		rebuildTargetBar()
		updateBalance()
		-- A silent refresh keeps whatever the player is typing alive
		if isOpen and not silent then
			renderTab()
		end
	end
end

-- ============================================================================
-- TARGET BAR
-- ============================================================================
function rebuildTargetBar()
	for _, child in ipairs(targetScroll:GetChildren()) do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end

	local ordered = table.clone(panelState.Players)
	table.sort(ordered, function(a, b)
		if a.UserId == player.UserId then
			return true
		end
		if b.UserId == player.UserId then
			return false
		end
		return string.lower(a.Name) < string.lower(b.Name)
	end)

	for index, entry in ipairs(ordered) do
		local isYou = entry.UserId == player.UserId
		local labelText = if isYou then "YOU" else string.upper(entry.Name)
		if entry.Rank == "Owner" then
			labelText ..= " ★"
		elseif entry.Rank == "Admin" then
			labelText ..= " ◆"
		elseif entry.Rank == "Mod" then
			labelText ..= " ●"
		end
		local active = entry.UserId == targetUserId
		local chip = makeChip(
			targetScroll,
			labelText,
			math.max(52, #labelText * 7 + 22),
			index,
			active,
			function()
				targetUserId = entry.UserId
				rebuildTargetBar()
				updateBalance()
				renderTab()
			end
		)
		chip.ZIndex = 44
	end
end

-- ============================================================================
-- TAB: MONEY
-- ============================================================================
local moneyMode = "Give"

function renderMoneyTab()
	clearContent()
	makeCaption(contentFrame, "Balance is saved to the target's data immediately.", 1)

	local modeRow = Instance.new("Frame")
	modeRow.Size = UDim2.new(1, 0, 0, 32)
	modeRow.BackgroundTransparency = 1
	modeRow.LayoutOrder = 2
	modeRow.ZIndex = 44
	modeRow.Parent = contentFrame
	local modeLayout = Instance.new("UIListLayout")
	modeLayout.FillDirection = Enum.FillDirection.Horizontal
	modeLayout.Padding = UDim.new(0, 6)
	modeLayout.SortOrder = Enum.SortOrder.LayoutOrder
	modeLayout.Parent = modeRow

	for index, mode in ipairs({ "Give", "Set" }) do
		makeChip(modeRow, string.upper(mode), 88, index, moneyMode == mode, function()
			moneyMode = mode
			renderMoneyTab()
		end)
	end

	makeSection(contentFrame, "Quick Amounts", 3)

	local presetRow = Instance.new("Frame")
	presetRow.Size = UDim2.new(1, 0, 0, 44)
	presetRow.BackgroundTransparency = 1
	presetRow.LayoutOrder = 4
	presetRow.ZIndex = 44
	presetRow.Parent = contentFrame
	local presetLayout = Instance.new("UIListLayout")
	presetLayout.FillDirection = Enum.FillDirection.Horizontal
	presetLayout.Padding = UDim.new(0, 8)
	presetLayout.SortOrder = Enum.SortOrder.LayoutOrder
	presetLayout.Parent = presetRow

	local presets = AdminConfig.MoneyPresets
	local presetWidth = UDim2.new(1 / #presets, -((#presets - 1) * 8) / #presets, 1, 0)
	for index, preset in ipairs(presets) do
		makeButton(presetRow, string.upper(moneyMode) .. " " .. preset.Label, presetWidth, index, "ghost", function()
			runAction(if moneyMode == "Set" then "SetCash" else "GiveCash", {
				Target = targetUserId,
				Amount = preset.Amount,
			})
		end)
	end

	makeSection(contentFrame, "Custom Amount", 5)
	local customBox = makeTextBox(contentFrame, "Amount, e.g. 250000", 6)
	local applyButton = makeButton(contentFrame, "APPLY TO " .. string.upper(targetName()), UDim2.new(1, 0, 0, 38), 7, "primary", function()
		local amount = tonumber((string.gsub(customBox.Text, "[^%d%.]", "")))
		if not amount or amount <= 0 then
			showToast("Type a number first.", false)
			return
		end
		if runAction(if moneyMode == "Set" then "SetCash" else "GiveCash", {
			Target = targetUserId,
			Amount = amount,
		}) then
			customBox.Text = ""
		end
	end)
	applyButton.TextSize = 10

	makeCaption(contentFrame, "Owner-only actions log to the server Output with your name.", 8)
end

-- ============================================================================
-- TAB: GARAGE
-- ============================================================================
function renderGarageTab()
	clearContent()
	local entry = findTarget()
	local owned: { [string]: boolean } = {}
	if entry and type(entry.Owned) == "table" then
		for _, vehicleId in ipairs(entry.Owned) do
			owned[vehicleId] = true
		end
	end

	local ownedCount = 0
	for _ in pairs(owned) do
		ownedCount += 1
	end
	makeCaption(contentFrame, string.format("%s owns %d of %d cars. Grants save instantly.", targetName(), ownedCount, #panelState.Catalog), 1)

	makeButton(contentFrame, "UNLOCK EVERY CAR FOR " .. string.upper(targetName()), UDim2.new(1, 0, 0, 38), 2, "primary", function()
		runAction("GrantAllVehicles", { Target = targetUserId })
	end)

	makeSection(contentFrame, "Catalog", 3)

	for index, vehicle in ipairs(panelState.Catalog) do
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, 0, 0, 46)
		row.BackgroundColor3 = WHITE_BRIGHT
		row.BackgroundTransparency = 0.965
		row.BorderSizePixel = 0
		row.LayoutOrder = 3 + index
		row.ZIndex = 44
		row.Parent = contentFrame
		addCorner(row, 9)
		addStroke(row, HAIRLINE, 1, 0.9)

		local brand = Instance.new("TextLabel")
		brand.Size = UDim2.new(0.42, 0, 0, 12)
		brand.Position = UDim2.fromOffset(12, 8)
		brand.BackgroundTransparency = 1
		brand.Text = string.upper(vehicle.Brand or "")
		brand.TextColor3 = TEXT_MUTED
		brand.Font = Enum.Font.GothamBold
		brand.TextSize = 8
		brand.TextXAlignment = Enum.TextXAlignment.Left
		brand.ZIndex = 45
		brand.Parent = row

		local name = Instance.new("TextLabel")
		name.Size = UDim2.new(0.5, 0, 0, 16)
		name.Position = UDim2.fromOffset(12, 20)
		name.BackgroundTransparency = 1
		name.Text = vehicle.Name
		name.TextColor3 = WHITE_SOFT
		name.Font = Enum.Font.GothamBold
		name.TextSize = 12
		name.TextXAlignment = Enum.TextXAlignment.Left
		name.TextTruncate = Enum.TextTruncate.AtEnd
		name.ZIndex = 45
		name.Parent = row

		local isOwned = owned[vehicle.Id] == true
		if isOwned then
			local tag = Instance.new("TextLabel")
			tag.AnchorPoint = Vector2.new(1, 0)
			tag.Size = UDim2.fromOffset(54, 16)
			tag.Position = UDim2.new(1, -176, 0, 10)
			tag.BackgroundTransparency = 1
			tag.Text = "OWNED"
			tag.TextColor3 = GOLD_ACCENT
			tag.Font = Enum.Font.GothamBold
			tag.TextSize = 8
			tag.TextXAlignment = Enum.TextXAlignment.Right
			tag.ZIndex = 45
			tag.Parent = row
		end

		makeButton(row, if isOwned then "REMOVE" else "GRANT", UDim2.fromOffset(76, 26), 1, if isOwned then "danger" else "ghost", function()
			runAction(if isOwned then "RemoveVehicle" else "GrantVehicle", {
				Target = targetUserId,
				VehicleId = vehicle.Id,
				VehicleName = vehicle.Name,
			})
		end).Position = UDim2.new(1, -86, 0.5, -13)
	end
end

-- ============================================================================
-- TAB: PLAYER
-- ============================================================================
function renderPlayerTab()
	clearContent()
	makeCaption(contentFrame, "Tools act on the selected target. Teleport moves you to them; Bring moves them to you.", 1)

	makeSection(contentFrame, "Character", 2)

	local grid = Instance.new("Frame")
	grid.Size = UDim2.new(1, 0, 0, 80)
	grid.BackgroundTransparency = 1
	grid.LayoutOrder = 3
	grid.ZIndex = 44
	grid.Parent = contentFrame
	local gridLayout = Instance.new("UIGridLayout")
	gridLayout.CellSize = UDim2.new(0.5, -5, 0, 34)
	gridLayout.CellPadding = UDim2.new(0, 10, 0, 10)
	gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gridLayout.Parent = grid

	makeButton(grid, "HEAL TO FULL", UDim2.new(), 1, "ghost", function()
		runAction("Heal", { Target = targetUserId })
	end)
	makeButton(grid, "INVISIBLE", UDim2.new(), 2, "ghost", function()
		runAction("SetInvisible", { Target = targetUserId, Value = true })
	end)
	makeButton(grid, "MAKE VISIBLE", UDim2.new(), 3, "ghost", function()
		runAction("SetInvisible", { Target = targetUserId, Value = false })
	end)
	makeButton(grid, "TELEPORT TO", UDim2.new(), 4, "ghost", function()
		runAction("TeleportTo", { Target = targetUserId })
	end)

	makeButton(contentFrame, "BRING " .. string.upper(targetName()) .. " TO ME", UDim2.new(1, 0, 0, 34), 4, "ghost", function()
		runAction("BringPlayer", { Target = targetUserId })
	end)

	makeSection(contentFrame, "Walk Speed", 5)
	local speedRow = Instance.new("Frame")
	speedRow.Size = UDim2.new(1, 0, 0, 32)
	speedRow.BackgroundTransparency = 1
	speedRow.LayoutOrder = 6
	speedRow.ZIndex = 44
	speedRow.Parent = contentFrame
	local speedLayout = Instance.new("UIListLayout")
	speedLayout.FillDirection = Enum.FillDirection.Horizontal
	speedLayout.Padding = UDim.new(0, 6)
	speedLayout.SortOrder = Enum.SortOrder.LayoutOrder
	speedLayout.Parent = speedRow

	for index, speed in ipairs({ 16, 32, 64, 120, 220 }) do
		makeChip(speedRow, tostring(speed), 50, index, speed == 16, function()
			runAction("SetWalkSpeed", { Target = targetUserId, Speed = speed })
		end)
	end

	makeSection(contentFrame, "Moderation", 7)
	makeButton(contentFrame, "KICK " .. string.upper(targetName()), UDim2.new(1, 0, 0, 34), 8, "danger", function()
		runAction("Kick", { Target = targetUserId, Reason = "Removed by an administrator." })
	end)
	makeCaption(contentFrame, "You cannot act on someone at your rank or above.", 9)
end

-- ============================================================================
-- TAB: ACCESS
-- ============================================================================
local pendingRank = "Mod"

function renderAccessTab()
	clearContent()
	makeCaption(contentFrame, "Granted people keep access across servers. Only the Owner can change this list.", 1)

	if panelState.AccessSaved == false then
		local warning = makeCaption(contentFrame, "DataStore is off in this place — grants last only for this server session.", 2)
		warning.TextColor3 = DANGER
	end

	makeSection(contentFrame, "Add Someone", 3)
	local nameBox = makeTextBox(contentFrame, "Exact username or UserId", 4)

	local rankRow = Instance.new("Frame")
	rankRow.Size = UDim2.new(1, 0, 0, 32)
	rankRow.BackgroundTransparency = 1
	rankRow.LayoutOrder = 5
	rankRow.ZIndex = 44
	rankRow.Parent = contentFrame
	local rankLayout = Instance.new("UIListLayout")
	rankLayout.FillDirection = Enum.FillDirection.Horizontal
	rankLayout.Padding = UDim.new(0, 6)
	rankLayout.SortOrder = Enum.SortOrder.LayoutOrder
	rankLayout.Parent = rankRow

	for index, rank in ipairs({ "Admin", "Mod" }) do
		makeChip(rankRow, string.upper(rank), 84, index, pendingRank == rank, function()
			pendingRank = rank
			renderAccessTab()
		end)
	end

	makeButton(contentFrame, "GRANT " .. string.upper(pendingRank) .. " ACCESS", UDim2.new(1, 0, 0, 36), 6, "primary", function()
		local text = string.gsub(nameBox.Text, "^%s*(.-)%s*$", "%1")
		if text == "" then
			showToast("Type a username or UserId.", false)
			return
		end
		local asId = tonumber(text)
		if runAction("GrantAccess", {
			UserId = asId,
			Name = if asId then "" else text,
			Rank = pendingRank,
		}) then
			nameBox.Text = ""
		end
	end)

	makeSection(contentFrame, "Current Grants", 7)

	if #panelState.Access == 0 then
		makeCaption(contentFrame, "Nobody else has access yet.", 8)
		return
	end

	for index, entry in ipairs(panelState.Access) do
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, 0, 0, 42)
		row.BackgroundColor3 = WHITE_BRIGHT
		row.BackgroundTransparency = 0.965
		row.BorderSizePixel = 0
		row.LayoutOrder = 7 + index
		row.ZIndex = 44
		row.Parent = contentFrame
		addCorner(row, 9)
		addStroke(row, HAIRLINE, 1, 0.9)

		local name = Instance.new("TextLabel")
		name.Size = UDim2.new(0.55, 0, 1, 0)
		name.Position = UDim2.fromOffset(12, 0)
		name.BackgroundTransparency = 1
		name.Text = entry.Name
		name.TextColor3 = WHITE_SOFT
		name.Font = Enum.Font.GothamBold
		name.TextSize = 11
		name.TextXAlignment = Enum.TextXAlignment.Left
		name.TextTruncate = Enum.TextTruncate.AtEnd
		name.ZIndex = 45
		name.Parent = row

		local rank = Instance.new("TextLabel")
		rank.AnchorPoint = Vector2.new(1, 0.5)
		rank.Size = UDim2.fromOffset(64, 14)
		rank.Position = UDim2.new(1, -48, 0.5, 0)
		rank.BackgroundTransparency = 1
		rank.Text = string.upper(entry.Rank)
		rank.TextColor3 = GOLD_ACCENT
		rank.Font = Enum.Font.GothamBold
		rank.TextSize = 9
		rank.TextXAlignment = Enum.TextXAlignment.Right
		rank.ZIndex = 45
		rank.Parent = row

		local revoke = Instance.new("TextButton")
		revoke.AnchorPoint = Vector2.new(1, 0.5)
		revoke.Size = UDim2.fromOffset(26, 26)
		revoke.Position = UDim2.new(1, -10, 0.5, 0)
		revoke.BackgroundColor3 = WHITE_BRIGHT
		revoke.BackgroundTransparency = 1
		revoke.Text = "✕"
		revoke.TextColor3 = DANGER
		revoke.Font = Enum.Font.GothamBold
		revoke.TextSize = 12
		revoke.AutoButtonColor = false
		revoke.ZIndex = 45
		revoke.Parent = row
		addCorner(revoke, 99)
		addStroke(revoke, DANGER, 1, 0.6)
		revoke.Activated:Connect(function()
			runAction("RevokeAccess", { UserId = entry.UserId })
		end)
	end
end

-- ============================================================================
-- TAB: SERVER
-- ============================================================================
function renderServerTab()
	clearContent()
	makeCaption(contentFrame, "Broadcast a banner to everyone. Also useful for judging paint changes at different times of day.", 1)

	makeSection(contentFrame, "Announcement", 2)
	local announceBox = makeTextBox(contentFrame, "Short message for the whole server", 3)
	makeButton(contentFrame, "BROADCAST TO SERVER", UDim2.new(1, 0, 0, 36), 4, "primary", function()
		if runAction("Announce", { Message = announceBox.Text }) then
			announceBox.Text = ""
		end
	end)

	makeSection(contentFrame, "Time Of Day", 5)
	local timeRow = Instance.new("Frame")
	timeRow.Size = UDim2.new(1, 0, 0, 32)
	timeRow.BackgroundTransparency = 1
	timeRow.LayoutOrder = 6
	timeRow.ZIndex = 44
	timeRow.Parent = contentFrame
	local timeLayout = Instance.new("UIListLayout")
	timeLayout.FillDirection = Enum.FillDirection.Horizontal
	timeLayout.Padding = UDim.new(0, 6)
	timeLayout.SortOrder = Enum.SortOrder.LayoutOrder
	timeLayout.Parent = timeRow

	for index, preset in ipairs({ { Label = "NIGHT", Clock = 0 }, { Label = "DAWN", Clock = 6.5 }, { Label = "DAY", Clock = 14 }, { Label = "SUNSET", Clock = 18.3 } }) do
		makeChip(timeRow, preset.Label, 78, index, false, function()
			runAction("SetClock", { ClockTime = preset.Clock })
		end)
	end
end

-- ============================================================================
-- SIDEBAR + RENDER
-- ============================================================================
local sidebarButtons: { [string]: TextButton } = {}

function renderTab()
	if activeTab == "Money" then
		renderMoneyTab()
	elseif activeTab == "Garage" then
		renderGarageTab()
	elseif activeTab == "Player" then
		renderPlayerTab()
	elseif activeTab == "Access" then
		renderAccessTab()
	elseif activeTab == "Server" then
		renderServerTab()
	end
end

local function selectTab(key: string)
	activeTab = key
	for tabKey, button in pairs(sidebarButtons) do
		local active = tabKey == key
		button.BackgroundTransparency = if active then 0 else 1
		button.TextColor3 = if active then Color3.fromRGB(10, 11, 15) else TEXT_MUTED
		if button:FindFirstChildOfClass("UIStroke") then
			(button:FindFirstChildOfClass("UIStroke") :: UIStroke).Transparency = if active then 1 else 0.86
		end
	end
	renderTab()
end

function rebuildSidebar()
	for _, child in ipairs(sidebar:GetChildren()) do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end
	sidebarButtons = {}

	local order = 0
	for _, tab in ipairs(TABS) do
		if features[tab.Feature] == true then
			order += 1
			local active = tab.Key == activeTab
			local button = Instance.new("TextButton")
			button.Size = UDim2.new(1, 0, 0, 36)
			button.BackgroundColor3 = WHITE_BRIGHT
			button.BackgroundTransparency = if active then 0 else 1
			button.Text = "  " .. tab.Label
			button.TextColor3 = if active then Color3.fromRGB(10, 11, 15) else TEXT_MUTED
			button.Font = Enum.Font.GothamBold
			button.TextSize = 10
			button.TextXAlignment = Enum.TextXAlignment.Left
			button.AutoButtonColor = false
			button.LayoutOrder = order
			button.ZIndex = 43
			button.Parent = sidebar
			addCorner(button, 8)
			local stroke = addStroke(button, HAIRLINE, 1, if active then 1 else 0.86)

			button.MouseEnter:Connect(function()
				if button.BackgroundTransparency > 0.5 then
					button.TextColor3 = WHITE_BRIGHT
					stroke.Transparency = 0.4
				end
			end)
			button.MouseLeave:Connect(function()
				if button.BackgroundTransparency > 0.5 then
					button.TextColor3 = TEXT_MUTED
					stroke.Transparency = 0.86
				end
			end)
			button.Activated:Connect(function()
				selectTab(tab.Key)
			end)

			sidebarButtons[tab.Key] = button
		end
	end

	-- Fall back to the first tab the rank may use
	if not sidebarButtons[activeTab] then
		for _, tab in ipairs(TABS) do
			if sidebarButtons[tab.Key] then
				activeTab = tab.Key
				break
			end
		end
	end
end

-- ============================================================================
-- OPEN / CLOSE
-- ============================================================================
local function setOpen(open: boolean)
	if open == isOpen then
		return
	end
	if open and myRank == "" then
		return
	end
	-- The showroom / workshop focus modes disable this ScreenGui, so the panel
	-- must not open (or remember itself as open) while it is hidden
	if open and not screenGui.Enabled then
		return
	end
	isOpen = open
	if open then
		overlay.Visible = true
		overlay.BackgroundTransparency = 1
		card.Position = UDim2.fromScale(0.5, 0.535)
		card.Size = UDim2.new(0.72, 0, 0.775, 0)
		local info = TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(overlay, info, { BackgroundTransparency = 0.42 }):Play()
		TweenService:Create(card, info, {
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(0.72, 0, 0.8, 0),
		}):Play()
		rebuildSidebar()
		selectTab(activeTab)
		refreshState()
	else
		local info = TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		TweenService:Create(overlay, info, { BackgroundTransparency = 1 }):Play()
		TweenService:Create(card, info, { Position = UDim2.fromScale(0.5, 0.535) }):Play()
		task.delay(0.17, function()
			if not isOpen then
				overlay.Visible = false
			end
		end)
	end
end

-- Hide and forget the panel while another HUD hides this ScreenGui (showroom,
-- workshop or main menu). It comes back closed when the HUD returns.
screenGui:GetPropertyChangedSignal("Enabled"):Connect(function()
	if not screenGui.Enabled and isOpen then
		isOpen = false
		overlay.Visible = false
	end
end)

launcher.Activated:Connect(function()
	setOpen(not isOpen)
end)
closeButton.Activated:Connect(function()
	setOpen(false)
end)

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then
		return
	end
	if input.KeyCode == AdminConfig.PanelKey then
		setOpen(not isOpen)
	elseif input.KeyCode == Enum.KeyCode.Escape and isOpen then
		setOpen(false)
	end
end)

-- ============================================================================
-- ANNOUNCEMENT BANNER (everyone sees this)
-- ============================================================================
local banner = Instance.new("Frame")
banner.Name = "AdminAnnouncement"
banner.AnchorPoint = Vector2.new(0.5, 0)
banner.Size = UDim2.new(0, 460, 0, 54)
banner.Position = UDim2.new(0.5, 0, 0, -80)
banner.BackgroundColor3 = OBSIDIAN_TOP
banner.BackgroundTransparency = 0.04
banner.Visible = false
banner.ZIndex = 140
banner.Parent = screenGui
addCorner(banner, 10)
addGradient(banner, OBSIDIAN_TOP, OBSIDIAN_BOT, 115)
addStroke(banner, GOLD_ACCENT, 1.2, 0.35)

local bannerTier = Instance.new("Frame")
bannerTier.Size = UDim2.new(0, 3, 1, -16)
bannerTier.Position = UDim2.fromOffset(0, 8)
bannerTier.BackgroundColor3 = GOLD_ACCENT
bannerTier.BorderSizePixel = 0
bannerTier.ZIndex = 141
bannerTier.Parent = banner
addCorner(bannerTier, 2)

local bannerTitle = Instance.new("TextLabel")
bannerTitle.Size = UDim2.new(1, -32, 0, 12)
bannerTitle.Position = UDim2.fromOffset(16, 8)
bannerTitle.BackgroundTransparency = 1
bannerTitle.Text = spaced("Server Announcement")
bannerTitle.TextColor3 = GOLD_ACCENT
bannerTitle.Font = Enum.Font.GothamBold
bannerTitle.TextSize = 8
bannerTitle.TextXAlignment = Enum.TextXAlignment.Left
bannerTitle.ZIndex = 142
bannerTitle.Parent = banner

local bannerText = Instance.new("TextLabel")
bannerText.Size = UDim2.new(1, -32, 0, 26)
bannerText.Position = UDim2.fromOffset(16, 20)
bannerText.BackgroundTransparency = 1
bannerText.Text = ""
bannerText.TextColor3 = WHITE_BRIGHT
bannerText.Font = Enum.Font.GothamBold
bannerText.TextSize = 13
bannerText.TextXAlignment = Enum.TextXAlignment.Left
bannerText.TextTruncate = Enum.TextTruncate.AtEnd
bannerText.ZIndex = 142
bannerText.Parent = banner

local bannerTimer = 0
local function showAnnouncement(message: string)
	bannerTimer += 1
	local token = bannerTimer
	bannerText.Text = message
	banner.Visible = true
	banner.Position = UDim2.new(0.5, 0, 0, -80)
	TweenService:Create(banner, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = UDim2.new(0.5, 0, 0, 18),
	}):Play()
	task.delay(5, function()
		if token ~= bannerTimer then
			return
		end
		local tween = TweenService:Create(banner, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Position = UDim2.new(0.5, 0, 0, -80),
		})
		tween:Play()
		tween.Completed:Once(function()
			if token == bannerTimer then
				banner.Visible = false
			end
		end)
	end)
end

announceRemote.OnClientEvent:Connect(function(message: any)
	if type(message) == "string" and message ~= "" then
		showAnnouncement(message)
	end
end)

-- ============================================================================
-- ACCESS CHECK
-- ============================================================================
local function applyAccess(rank: string, canUse: { [string]: boolean })
	myRank = rank
	features = canUse
	local allowed = rank ~= ""
	launcher.Visible = allowed

	if allowed then
		rankBadgeLabel.Text = AdminConfig.rankLabel(rank)
		rebuildSidebar()
		if sidebarButtons[activeTab] then
			selectTab(activeTab)
		end
	else
		-- Lost access: close immediately and forget the panel contents
		if isOpen then
			isOpen = false
			overlay.Visible = false
		end
		panelState = { Players = {}, Catalog = {}, Access = {} }
		clearContent()
	end
end

local function refreshAccess()
	local ok, result = pcall(function()
		return checkRemote:InvokeServer()
	end)
	if ok and type(result) == "table" then
		applyAccess(result.Rank or "", result.CanUse or {})
	else
		applyAccess("", {})
	end
end

task.spawn(function()
	-- Let the server finish loading stored grants before the first check
	task.wait(0.6)
	refreshAccess()
end)

player:GetAttributeChangedSignal("JGAdminRank"):Connect(function()
	refreshAccess()
end)

adminEvent.OnClientEvent:Connect(function(kind: any)
	if kind == "AccessRevoked" then
		refreshAccess()
	elseif kind == "StateChanged" then
		refreshAccess()
		if isOpen then
			refreshState(true)
		end
	end
end)

task.spawn(function()
	while true do
		task.wait(6)
		if isOpen then
			refreshState(true)
		end
	end
end)
