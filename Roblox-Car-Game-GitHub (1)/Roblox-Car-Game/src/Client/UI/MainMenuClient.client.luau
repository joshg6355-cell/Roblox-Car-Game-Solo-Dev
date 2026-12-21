--!strict
--[[
	============================================================================
	JG MOTORSPORTS — TWO-STAGE LOADING SCREEN & CINEMATIC MAIN MENU
	(Southwest Florida Inspired)
	============================================================================
	Destination in Roblox Studio:
	  StarterPlayer > StarterPlayerScripts > LocalScript named "MainMenuClient"

	STAGE 1: Full-screen Florida-inspired Loading Screen
	  • Layered coastal sunset backdrop (+ optional custom image ID)
	  • Dark transparent readability overlay
	  • Top game logo, animated bottom progress bar, percentage & live status
	  • Messages: Loading map... / Loading vehicles... / Loading player data... / Preparing the world...

	STAGE 2: Cinematic Main Menu
	  • Live Scriptable camera above the real Roblox city map with slow smooth motion
	  • Dark transparent left-to-right gradient overlay
	  • Prominent logo + PLAY & SETTINGS buttons with smooth hover animations
	  • Working Settings panel: Graphics Quality, Music Volume, Sound Volume, Camera FOV & Motion
	  • PLAY fades out cleanly, restores normal camera & HUDs, spawns player, destroys menu
	============================================================================
]]

local ContentProvider = game:GetService("ContentProvider")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- ============================================================================
-- CONFIGURATION (Easy to customize!)
-- ============================================================================
local GAME_NAME = "JG MOTORSPORTS"
local GAME_SUBTITLE = "OPEN WORLD DRIVING EXPERIENCE"
local FLORIDA_BG_ASSET_ID = "" -- Optional: paste "rbxassetid://YOUR_IMAGE_ID" to layer a custom Florida photo
local MENU_MUSIC_ASSET_ID = "" -- Optional: paste "rbxassetid://YOUR_AUDIO_ID" for ambient menu music

-- Southwest Florida–inspired palette (Modern Dark Slate, Crisp White, Subtle Blue)
local WHITE_PURE = Color3.fromRGB(255, 255, 255)
local WHITE_SOFT = Color3.fromRGB(214, 222, 236)
local TEXT_MUTED = Color3.fromRGB(148, 160, 180)
local BLUE_ACCENT = Color3.fromRGB(64, 156, 255)
local BLUE_ACCENT_LIGHT = Color3.fromRGB(122, 194, 255)
local PANEL_DARK = Color3.fromRGB(12, 16, 24)
local BUTTON_BG = Color3.fromRGB(18, 24, 36)
local BUTTON_HOVER_BG = Color3.fromRGB(26, 36, 54)
local BORDER_SUBTLE = Color3.fromRGB(68, 86, 116)

-- RemoteEvent for spawning on PLAY (fetched asynchronously so it never blocks the UI!)
local playGameRemote: RemoteEvent? = nil
task.spawn(function()
	local folder = ReplicatedStorage:WaitForChild("MainMenuRemotes", 15)
	if folder then
		playGameRemote = folder:WaitForChild("PlayGame", 10) :: RemoteEvent?
	end
end)

-- ============================================================================
-- UI HELPERS
-- ============================================================================
local function addCorner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function addStroke(parent: Instance, color: Color3, thickness: number, transparency: number?)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Transparency = transparency or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

-- Subtle optional menu music (respects Music Volume setting)
local menuMusic: Sound? = nil
if MENU_MUSIC_ASSET_ID ~= "" then
	local s = Instance.new("Sound")
	s.Name = "MainMenuAmbientMusic"
	s.SoundId = MENU_MUSIC_ASSET_ID
	s.Looped = true
	s.Volume = 0.35
	s.Parent = SoundService
	s:Play()
	menuMusic = s
end

-- ============================================================================
-- TEMPORARILY HIDE EXISTING HUD GUIs & COREGUI WHILE IN MENU
-- ============================================================================
local hiddenGuis: { ScreenGui } = {}
local menuActive = true

local function hideOtherGuis()
	for _, child in ipairs(playerGui:GetChildren()) do
		if child:IsA("ScreenGui") and child.Name ~= "JGMainMenuGui" and child.Enabled then
			child.Enabled = false
			table.insert(hiddenGuis, child)
		end
	end
end

local guiAddedConn = playerGui.ChildAdded:Connect(function(child)
	if menuActive and child:IsA("ScreenGui") and child.Name ~= "JGMainMenuGui" and child.Enabled then
		child.Enabled = false
		table.insert(hiddenGuis, child)
	end
end)

local function restoreOtherGuis()
	menuActive = false
	if guiAddedConn then
		guiAddedConn:Disconnect()
	end
	for _, g in ipairs(hiddenGuis) do
		if g and g.Parent then
			g.Enabled = true
		end
	end
	table.clear(hiddenGuis)
end

local function setCoreGuiVisible(visible: boolean)
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, visible)
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, visible)
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, visible)
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, visible)
	end)
end

hideOtherGuis()
setCoreGuiVisible(false)

-- Keep character safely still while in the menu (restored on PLAY)
local function freezeCharacterForMenu(freeze: boolean)
	local char = player.Character
	if not char then
		return
	end
	local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hrp then
		hrp.Anchored = freeze
	end
end

freezeCharacterForMenu(true)
local charAddedConn = player.CharacterAdded:Connect(function(char)
	if menuActive then
		local hrp = char:WaitForChild("HumanoidRootPart", 5) :: BasePart?
		if hrp and menuActive then
			hrp.Anchored = true
		end
	end
end)

-- ============================================================================
-- ROOT SCREENGUI (Responsive scaling across Phone -> 4K)
-- ============================================================================
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "JGMainMenuGui"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.DisplayOrder = 500
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = playerGui

-- ============================================================================
-- STAGE 2 CONTAINER: CINEMATIC MAIN MENU (Built underneath Stage 1 so fade is seamless)
-- ============================================================================
local menuRoot = Instance.new("Frame")
menuRoot.Name = "MainMenuStage"
menuRoot.Size = UDim2.fromScale(1, 1)
menuRoot.BackgroundTransparency = 1
menuRoot.Visible = false
menuRoot.ZIndex = 10
menuRoot.Parent = screenGui

-- Subtle dark transparent top & bottom vignette (keeps the entire live 3D map unobstructed!)
local menuGradientOverlay = Instance.new("Frame")
menuGradientOverlay.Name = "CinematicGradientOverlay"
menuGradientOverlay.Size = UDim2.fromScale(1, 1)
menuGradientOverlay.BackgroundColor3 = Color3.fromRGB(5, 7, 12)
menuGradientOverlay.BackgroundTransparency = 0
menuGradientOverlay.BorderSizePixel = 0
menuGradientOverlay.ZIndex = 11
menuGradientOverlay.Parent = menuRoot

local menuBgGrad = Instance.new("UIGradient")
menuBgGrad.Rotation = 90
menuBgGrad.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0.0, 0.55),
	NumberSequenceKeypoint.new(0.22, 0.92),
	NumberSequenceKeypoint.new(0.76, 0.92),
	NumberSequenceKeypoint.new(1.0, 0.35),
})
menuBgGrad.Parent = menuGradientOverlay

-- TOP-RIGHT LOGO LOCKUP (Matches "SOUTH / WEST  FL" stacked italic + giant initials!)
local logoLockup = Instance.new("Frame")
logoLockup.Name = "TopRightLogoLockup"
logoLockup.AnchorPoint = Vector2.new(1, 0)
logoLockup.Size = UDim2.fromOffset(390, 96)
logoLockup.Position = UDim2.new(1, -34, 0, 22)
logoLockup.BackgroundTransparency = 1
logoLockup.ZIndex = 15
logoLockup.Parent = menuRoot

local italicHeavyFont = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Heavy, Enum.FontStyle.Italic)

-- Stacked left words: MOTOR / SPORTS
local logoTopWord = Instance.new("TextLabel")
logoTopWord.Size = UDim2.fromOffset(185, 36)
logoTopWord.Position = UDim2.fromOffset(0, 10)
logoTopWord.BackgroundTransparency = 1
logoTopWord.Text = "MOTOR"
logoTopWord.TextColor3 = WHITE_PURE
logoTopWord.FontFace = italicHeavyFont
logoTopWord.TextSize = 34
logoTopWord.TextXAlignment = Enum.TextXAlignment.Right
logoTopWord.ZIndex = 16
logoTopWord.Parent = logoLockup

local logoBottomWord = Instance.new("TextLabel")
logoBottomWord.Size = UDim2.fromOffset(185, 36)
logoBottomWord.Position = UDim2.fromOffset(0, 44)
logoBottomWord.BackgroundTransparency = 1
logoBottomWord.Text = "SPORTS"
logoBottomWord.TextColor3 = WHITE_PURE
logoBottomWord.FontFace = italicHeavyFont
logoBottomWord.TextSize = 34
logoBottomWord.TextXAlignment = Enum.TextXAlignment.Right
logoBottomWord.ZIndex = 16
logoBottomWord.Parent = logoLockup

-- Giant bold italic monogram on the right: JG
local logoMonogram = Instance.new("TextLabel")
logoMonogram.Size = UDim2.fromOffset(192, 92)
logoMonogram.Position = UDim2.fromOffset(194, 0)
logoMonogram.BackgroundTransparency = 1
logoMonogram.Text = "JG"
logoMonogram.TextColor3 = WHITE_PURE
logoMonogram.FontFace = italicHeavyFont
logoMonogram.TextSize = 94
logoMonogram.TextXAlignment = Enum.TextXAlignment.Left
logoMonogram.ZIndex = 16
logoMonogram.Parent = logoLockup

-- BOTTOM-LEFT PERSONALIZED WELCOME GREETING ("WELCOME, USERNAME")
local welcomeLabel = Instance.new("TextLabel")
welcomeLabel.Name = "WelcomeLabel"
welcomeLabel.AnchorPoint = Vector2.new(0, 1)
welcomeLabel.Size = UDim2.new(0.45, 0, 0, 28)
welcomeLabel.Position = UDim2.new(0, 32, 1, -24)
welcomeLabel.BackgroundTransparency = 1
welcomeLabel.RichText = true
welcomeLabel.Text = string.format("<b>WELCOME,</b>  <font color=\"#D0D6E2\">%s</font>", string.upper(player.Name))
welcomeLabel.TextColor3 = WHITE_PURE
welcomeLabel.Font = Enum.Font.GothamMedium
welcomeLabel.TextSize = 18
welcomeLabel.TextXAlignment = Enum.TextXAlignment.Left
welcomeLabel.ZIndex = 16
welcomeLabel.Parent = menuRoot

-- BOTTOM-RIGHT HORIZONTAL BUTTON BAR (Side-by-side "PLAY" and "SETTINGS")
local buttonRow = Instance.new("Frame")
buttonRow.Name = "BottomRightButtons"
buttonRow.AnchorPoint = Vector2.new(1, 1)
buttonRow.Size = UDim2.fromOffset(396, 40)
buttonRow.Position = UDim2.new(1, -32, 1, -22)
buttonRow.BackgroundTransparency = 1
buttonRow.ZIndex = 16
buttonRow.Parent = menuRoot

local rowLayout = Instance.new("UIListLayout")
rowLayout.FillDirection = Enum.FillDirection.Horizontal
rowLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
rowLayout.Padding = UDim.new(0, 16)
rowLayout.SortOrder = Enum.SortOrder.LayoutOrder
rowLayout.Parent = buttonRow

local function createMenuButton(titleText: string, layoutOrder: number): TextButton
	local btn = Instance.new("TextButton")
	btn.Name = titleText .. "Button"
	btn.Size = UDim2.fromOffset(190, 38)
	btn.BackgroundColor3 = Color3.fromRGB(58, 62, 68)
	btn.BackgroundTransparency = 0.14
	btn.AutoButtonColor = false
	btn.Text = titleText
	btn.TextColor3 = WHITE_PURE
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 15
	btn.LayoutOrder = layoutOrder
	btn.ZIndex = 17
	btn.Parent = buttonRow
	addCorner(btn, 3)

	local stroke = addStroke(btn, Color3.fromRGB(130, 136, 146), 1, 0.45)

	-- Subtle dark metallic vertical sheen (matches Southwest FL PLAY / CHANGELOGS buttons)
	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, Color3.fromRGB(255, 255, 255)),
		ColorSequenceKeypoint.new(0.55, Color3.fromRGB(205, 210, 218)),
		ColorSequenceKeypoint.new(1.0, Color3.fromRGB(155, 160, 168)),
	})
	grad.Parent = btn

	local hoverTI = TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	btn.MouseEnter:Connect(function()
		TweenService:Create(btn, hoverTI, {
			BackgroundColor3 = Color3.fromRGB(82, 92, 108),
			BackgroundTransparency = 0.04,
		}):Play()
		TweenService:Create(stroke, hoverTI, {
			Color = BLUE_ACCENT_LIGHT,
			Transparency = 0.12,
		}):Play()
	end)

	btn.MouseLeave:Connect(function()
		TweenService:Create(btn, hoverTI, {
			BackgroundColor3 = Color3.fromRGB(58, 62, 68),
			BackgroundTransparency = 0.14,
		}):Play()
		TweenService:Create(stroke, hoverTI, {
			Color = Color3.fromRGB(130, 136, 146),
			Transparency = 0.45,
		}):Play()
	end)

	return btn
end

local playButton = createMenuButton("PLAY", 1)
local settingsButton = createMenuButton("SETTINGS", 2)

-- ============================================================================
-- SETTINGS PANEL — premium Obsidian & Crisp White treatment
-- (Graphics Quality, Music Volume, Sound Volume, Camera FOV & Motion)
-- ============================================================================
local GOLD_ACCENT = Color3.fromRGB(212, 187, 140)
local OBSIDIAN_CARD_TOP = Color3.fromRGB(22, 23, 29)
local OBSIDIAN_CARD_BOT = Color3.fromRGB(8, 9, 12)
local HAIRLINE = Color3.fromRGB(255, 255, 255)

local function addGradientOn(inst: Instance, topColor: Color3, botColor: Color3, rotation: number?)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(topColor, botColor)
	g.Rotation = rotation or 90
	g.Parent = inst
	return g
end

-- Roblox has no letter-spacing, so eyebrows are written with spaces between
-- characters. Manual loop: string.split with an empty separator is unreliable.
local function spaced(text: string): string
	local upper = string.upper(text)
	local out = table.create(#upper * 2)
	for i = 1, #upper do
		local ch = string.sub(upper, i, i)
		if ch ~= " " then
			if #out > 0 then
				table.insert(out, " ")
			end
			table.insert(out, ch)
		end
	end
	return table.concat(out)
end

-- Soft dim backdrop that also swallows clicks behind the card
local settingsBackdrop = Instance.new("Frame")
settingsBackdrop.Name = "SettingsPanelOverlay"
settingsBackdrop.Size = UDim2.fromScale(1, 1)
settingsBackdrop.BackgroundColor3 = Color3.fromRGB(3, 4, 7)
settingsBackdrop.BackgroundTransparency = 0.4
settingsBackdrop.Visible = false
settingsBackdrop.Active = true
settingsBackdrop.ZIndex = 30
settingsBackdrop.Parent = menuRoot

local settingsCard = Instance.new("Frame")
settingsCard.Name = "SettingsCard"
settingsCard.AnchorPoint = Vector2.new(0.5, 0.5)
settingsCard.Size = UDim2.new(0.5, 0, 0.72, 0)
settingsCard.Position = UDim2.fromScale(0.5, 0.5)
settingsCard.BackgroundColor3 = OBSIDIAN_CARD_TOP
settingsCard.BackgroundTransparency = 0
settingsCard.BorderSizePixel = 0
settingsCard.ClipsDescendants = true
settingsCard.ZIndex = 31
settingsCard.Parent = settingsBackdrop
addCorner(settingsCard, 20)
addGradientOn(settingsCard, OBSIDIAN_CARD_TOP, OBSIDIAN_CARD_BOT, 115)
-- Crisp white hairline border + a brighter top edge, the same language as the HUDs
addStroke(settingsCard, HAIRLINE, 1.2, 0.84)

local cardSizeConstraint = Instance.new("UISizeConstraint")
cardSizeConstraint.MinSize = Vector2.new(340, 430)
cardSizeConstraint.MaxSize = Vector2.new(560, 610)
cardSizeConstraint.Parent = settingsCard

-- Top hairline highlight (sits just inside the rounded card)
local cardTopGlow = Instance.new("Frame")
cardTopGlow.Name = "TopHairline"
cardTopGlow.Size = UDim2.new(1, -56, 0, 1)
cardTopGlow.Position = UDim2.fromOffset(28, 0)
cardTopGlow.BackgroundColor3 = HAIRLINE
cardTopGlow.BackgroundTransparency = 0.55
cardTopGlow.BorderSizePixel = 0
cardTopGlow.ZIndex = 33
cardTopGlow.Parent = settingsCard

-- ===== HEADER =====
local settingsHeader = Instance.new("Frame")
settingsHeader.Size = UDim2.new(1, 0, 0, 96)
settingsHeader.BackgroundTransparency = 1
settingsHeader.ZIndex = 33
settingsHeader.Parent = settingsCard

local settingsEyebrow = Instance.new("TextLabel")
settingsEyebrow.Size = UDim2.new(1, -120, 0, 14)
settingsEyebrow.Position = UDim2.fromOffset(30, 22)
settingsEyebrow.BackgroundTransparency = 1
settingsEyebrow.Text = spaced("JG Motorsports")
settingsEyebrow.TextColor3 = GOLD_ACCENT
settingsEyebrow.Font = Enum.Font.GothamBold
settingsEyebrow.TextSize = 10
settingsEyebrow.TextXAlignment = Enum.TextXAlignment.Left
settingsEyebrow.ZIndex = 34
settingsEyebrow.Parent = settingsHeader

local settingsTitle = Instance.new("TextLabel")
settingsTitle.Size = UDim2.new(1, -120, 0, 30)
settingsTitle.Position = UDim2.fromOffset(28, 38)
settingsTitle.BackgroundTransparency = 1
settingsTitle.Text = "SETTINGS"
settingsTitle.TextColor3 = WHITE_PURE
settingsTitle.Font = Enum.Font.GothamBlack
settingsTitle.TextSize = 26
settingsTitle.TextXAlignment = Enum.TextXAlignment.Left
settingsTitle.ZIndex = 34
settingsTitle.Parent = settingsHeader

local settingsSubtitle = Instance.new("TextLabel")
settingsSubtitle.Size = UDim2.new(1, -120, 0, 16)
settingsSubtitle.Position = UDim2.fromOffset(30, 70)
settingsSubtitle.BackgroundTransparency = 1
settingsSubtitle.Text = spaced("Preferences and display")
settingsSubtitle.TextColor3 = Color3.fromRGB(138, 146, 162)
settingsSubtitle.Font = Enum.Font.GothamMedium
settingsSubtitle.TextSize = 9
settingsSubtitle.TextXAlignment = Enum.TextXAlignment.Left
settingsSubtitle.ZIndex = 34
settingsSubtitle.Parent = settingsHeader

-- Circular hairline close button
local settingsCloseX = Instance.new("TextButton")
settingsCloseX.Name = "CloseSettings"
settingsCloseX.AnchorPoint = Vector2.new(1, 0)
settingsCloseX.Size = UDim2.fromOffset(36, 36)
settingsCloseX.Position = UDim2.new(1, -26, 0, 24)
settingsCloseX.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
settingsCloseX.BackgroundTransparency = 1
settingsCloseX.Text = "✕"
settingsCloseX.TextColor3 = WHITE_SOFT
settingsCloseX.Font = Enum.Font.GothamBold
settingsCloseX.TextSize = 15
settingsCloseX.AutoButtonColor = false
settingsCloseX.ZIndex = 35
settingsCloseX.Parent = settingsHeader
addCorner(settingsCloseX, 99)
addStroke(settingsCloseX, HAIRLINE, 1, 0.35)
settingsCloseX.MouseEnter:Connect(function()
	settingsCloseX.BackgroundTransparency = 0.9
	settingsCloseX.TextColor3 = WHITE_PURE
end)
settingsCloseX.MouseLeave:Connect(function()
	settingsCloseX.BackgroundTransparency = 1
	settingsCloseX.TextColor3 = WHITE_SOFT
end)

local headerRule = Instance.new("Frame")
headerRule.Size = UDim2.new(1, -56, 0, 1)
headerRule.Position = UDim2.fromOffset(28, 96)
headerRule.BackgroundColor3 = HAIRLINE
headerRule.BackgroundTransparency = 0.86
headerRule.BorderSizePixel = 0
headerRule.ZIndex = 34
headerRule.Parent = settingsCard

-- ===== SCROLLABLE BODY =====
local settingsBody = Instance.new("ScrollingFrame")
settingsBody.Size = UDim2.new(1, -56, 1, -188)
settingsBody.Position = UDim2.fromOffset(28, 112)
settingsBody.BackgroundTransparency = 1
settingsBody.BorderSizePixel = 0
settingsBody.ScrollBarThickness = 2
settingsBody.ScrollBarImageColor3 = Color3.fromRGB(255, 255, 255)
settingsBody.ScrollBarImageTransparency = 0.72
settingsBody.CanvasSize = UDim2.new(0, 0, 0, 420)
settingsBody.AutomaticCanvasSize = Enum.AutomaticSize.Y
settingsBody.ScrollingDirection = Enum.ScrollingDirection.Y
settingsBody.ZIndex = 33
settingsBody.Parent = settingsCard

local bodyLayout = Instance.new("UIListLayout")
bodyLayout.Padding = UDim.new(0, 14)
bodyLayout.SortOrder = Enum.SortOrder.LayoutOrder
bodyLayout.Parent = settingsBody

-- Settings state, mirrored onto LocalPlayer attributes so any script can read it
local currentGraphics = "HIGH"
local currentMusicVol = 0.35
local currentSoundVol = 0.80
local currentCameraFov = 70
local currentCameraMotion = "SMOOTH"

player:SetAttribute("MenuGraphicsQuality", currentGraphics)
player:SetAttribute("MenuMusicVolume", currentMusicVol)
player:SetAttribute("MenuSoundVolume", currentSoundVol)
player:SetAttribute("MenuCameraFOV", currentCameraFov)
player:SetAttribute("MenuCameraMotion", currentCameraMotion)

local function applyGraphicsSetting(level: string)
	currentGraphics = level
	player:SetAttribute("MenuGraphicsQuality", level)
	if level == "LOW" then
		Lighting.GlobalShadows = false
		Lighting.ShadowSoftness = 0.1
	elseif level == "MEDIUM" then
		Lighting.GlobalShadows = true
		Lighting.ShadowSoftness = 0.25
	elseif level == "HIGH" then
		Lighting.GlobalShadows = true
		Lighting.ShadowSoftness = 0.45
	else -- ULTRA
		Lighting.GlobalShadows = true
		Lighting.ShadowSoftness = 0.65
	end
	for _, eff in ipairs(Lighting:GetChildren()) do
		if eff:IsA("BloomEffect") or eff:IsA("SunRaysEffect") then
			eff.Enabled = (level ~= "LOW")
		end
	end
end

-- Section heading: hairline tick + spaced caps + rule
local function addSectionLabel(titleText: string, order: number)
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, 22)
	row.BackgroundTransparency = 1
	row.LayoutOrder = order
	row.ZIndex = 33
	row.Parent = settingsBody

	local tick = Instance.new("Frame")
	tick.Size = UDim2.fromOffset(14, 2)
	tick.Position = UDim2.new(0, 0, 0.5, 0)
	tick.AnchorPoint = Vector2.new(0, 0.5)
	tick.BackgroundColor3 = GOLD_ACCENT
	tick.BorderSizePixel = 0
	tick.ZIndex = 34
	tick.Parent = row
	addCorner(tick, 2)

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -26, 1, 0)
	lbl.Position = UDim2.fromOffset(24, 0)
	lbl.BackgroundTransparency = 1
	lbl.Text = spaced(titleText)
	lbl.TextColor3 = Color3.fromRGB(150, 158, 175)
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 9
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.ZIndex = 34
	lbl.Parent = row

	local rule = Instance.new("Frame")
	rule.AnchorPoint = Vector2.new(1, 0.5)
	rule.Size = UDim2.new(0, 120, 0, 1)
	rule.Position = UDim2.new(1, 0, 0.5, 0)
	rule.BackgroundColor3 = HAIRLINE
	rule.BackgroundTransparency = 0.9
	rule.BorderSizePixel = 0
	rule.ZIndex = 34
	rule.Parent = row
end

-- Segmented control: white inverted pill for the active option
local function addOptionRow(
	title: string,
	options: { string },
	defaultOption: string,
	order: number,
	onSelect: (string) -> ()
)
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, 62)
	row.BackgroundTransparency = 1
	row.LayoutOrder = order
	row.ZIndex = 33
	row.Parent = settingsBody

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -120, 0, 16)
	lbl.BackgroundTransparency = 1
	lbl.Text = title
	lbl.TextColor3 = WHITE_SOFT
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 11
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.ZIndex = 34
	lbl.Parent = row

	-- Right-aligned current value, the premium "readout" detail
	local readout = Instance.new("TextLabel")
	readout.Size = UDim2.new(0, 116, 0, 16)
	readout.Position = UDim2.new(1, -116, 0, 0)
	readout.BackgroundTransparency = 1
	readout.Text = defaultOption
	readout.TextColor3 = GOLD_ACCENT
	readout.Font = Enum.Font.GothamBold
	readout.TextSize = 11
	readout.TextXAlignment = Enum.TextXAlignment.Right
	readout.ZIndex = 34
	readout.Parent = row

	local track = Instance.new("Frame")
	track.Size = UDim2.new(1, 0, 0, 36)
	track.Position = UDim2.fromOffset(0, 24)
	track.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	track.BackgroundTransparency = 0.955
	track.BorderSizePixel = 0
	track.ZIndex = 33
	track.Parent = row
	addCorner(track, 10)
	addStroke(track, HAIRLINE, 1, 0.88)

	local trackInset = Instance.new("Frame")
	trackInset.Size = UDim2.new(1, -6, 1, -6)
	trackInset.Position = UDim2.fromOffset(3, 3)
	trackInset.BackgroundTransparency = 1
	trackInset.ZIndex = 34
	trackInset.Parent = track

	local grid = Instance.new("UIListLayout")
	grid.FillDirection = Enum.FillDirection.Horizontal
	grid.Padding = UDim.new(0, 4)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = trackInset

	local buttons: { { Btn: TextButton, Stroke: UIStroke, Val: string } } = {}
	local count = #options

	local function refresh(selected: string)
		readout.Text = selected
		for _, item in ipairs(buttons) do
			local active = (item.Val == selected)
			TweenService:Create(
				item.Btn,
				TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ BackgroundTransparency = if active then 0 else 1 }
			):Play()
			item.Btn.TextColor3 = if active then Color3.fromRGB(10, 11, 15) else TEXT_MUTED
			item.Stroke.Transparency = if active then 1 else 0.9
		end
	end

	for i, opt in ipairs(options) do
		local b = Instance.new("TextButton")
		b.Size = UDim2.new(1 / count, -((count - 1) * 4) / count, 1, 0)
		b.BackgroundColor3 = WHITE_PURE
		b.BackgroundTransparency = 1
		b.Text = opt
		b.TextColor3 = TEXT_MUTED
		b.Font = Enum.Font.GothamBold
		b.TextSize = 11
		b.AutoButtonColor = false
		b.LayoutOrder = i
		b.ZIndex = 35
		b.Parent = trackInset
		addCorner(b, 7)
		local st = addStroke(b, HAIRLINE, 1, 0.9)

		table.insert(buttons, { Btn = b, Stroke = st, Val = opt })
		b.Activated:Connect(function()
			refresh(opt)
			onSelect(opt)
		end)
		b.MouseEnter:Connect(function()
			if b.BackgroundTransparency > 0.5 then
				b.TextColor3 = WHITE_PURE
			end
		end)
		b.MouseLeave:Connect(function()
			if b.BackgroundTransparency > 0.5 then
				b.TextColor3 = TEXT_MUTED
			end
		end)
	end

	refresh(defaultOption)
end

-- Slider: hairline track, crisp white fill, white knob with obsidian ring
local function addSliderRow(
	title: string,
	initialAlpha: number,
	order: number,
	onChange: (number) -> ()
)
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, 52)
	row.BackgroundTransparency = 1
	row.LayoutOrder = order
	row.ZIndex = 33
	row.Parent = settingsBody

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(0.7, 0, 0, 16)
	lbl.BackgroundTransparency = 1
	lbl.Text = title
	lbl.TextColor3 = WHITE_SOFT
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 11
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.ZIndex = 34
	lbl.Parent = row

	local valLbl = Instance.new("TextLabel")
	valLbl.Size = UDim2.new(0.3, 0, 0, 16)
	valLbl.Position = UDim2.fromScale(0.7, 0)
	valLbl.BackgroundTransparency = 1
	valLbl.Text = string.format("%d%%", math.floor(initialAlpha * 100 + 0.5))
	valLbl.TextColor3 = GOLD_ACCENT
	valLbl.Font = Enum.Font.GothamBold
	valLbl.TextSize = 11
	valLbl.TextXAlignment = Enum.TextXAlignment.Right
	valLbl.ZIndex = 34
	valLbl.Parent = row

	local hitArea = Instance.new("TextButton")
	hitArea.Size = UDim2.new(1, 0, 0, 24)
	hitArea.Position = UDim2.fromOffset(0, 24)
	hitArea.BackgroundTransparency = 1
	hitArea.Text = ""
	hitArea.AutoButtonColor = false
	hitArea.ZIndex = 35
	hitArea.Parent = row

	local track = Instance.new("Frame")
	track.AnchorPoint = Vector2.new(0, 0.5)
	track.Size = UDim2.new(1, 0, 0, 3)
	track.Position = UDim2.fromScale(0, 0.5)
	track.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	track.BackgroundTransparency = 0.86
	track.BorderSizePixel = 0
	track.ZIndex = 34
	track.Parent = hitArea
	addCorner(track, 99)

	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(initialAlpha, 1)
	fill.BackgroundColor3 = WHITE_PURE
	fill.BorderSizePixel = 0
	fill.ZIndex = 35
	fill.Parent = track
	addCorner(fill, 99)

	local knob = Instance.new("Frame")
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.Size = UDim2.fromOffset(13, 13)
	knob.Position = UDim2.fromScale(initialAlpha, 0.5)
	knob.BackgroundColor3 = WHITE_PURE
	knob.BorderSizePixel = 0
	knob.ZIndex = 36
	knob.Parent = track
	addCorner(knob, 99)
	local knobRing = Instance.new("UIStroke")
	knobRing.Color = Color3.fromRGB(6, 7, 10)
	knobRing.Thickness = 2
	knobRing.Transparency = 0.35
	knobRing.Parent = knob

	local dragging = false
	local function updateFromX(absX: number)
		local rel = math.clamp((absX - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
		fill.Size = UDim2.fromScale(rel, 1)
		knob.Position = UDim2.fromScale(rel, 0.5)
		valLbl.Text = string.format("%d%%", math.floor(rel * 100 + 0.5))
		onChange(rel)
	end

	hitArea.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			knob.Size = UDim2.fromOffset(15, 15)
			updateFromX(input.Position.X)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			updateFromX(input.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
			knob.Size = UDim2.fromOffset(13, 13)
		end
	end)
end

-- ===== POPULATE =====
-- Rebuilt whenever values change from outside (Reset), so the chips always
-- reflect the live settings.
local function buildSettingsControls()
	for _, child in ipairs(settingsBody:GetChildren()) do
		if child:IsA("Frame") or child:IsA("TextButton") then
			child:Destroy()
		end
	end

	addSectionLabel("Display", 1)
	addOptionRow("GRAPHICS QUALITY", { "LOW", "MEDIUM", "HIGH", "ULTRA" }, currentGraphics, 2, function(val)
		applyGraphicsSetting(val)
	end)

	addSectionLabel("Audio", 3)
	addSliderRow("MUSIC VOLUME", currentMusicVol, 4, function(alpha)
		currentMusicVol = alpha
		player:SetAttribute("MenuMusicVolume", alpha)
		if menuMusic then
			menuMusic.Volume = alpha * 0.6
		end
	end)

	addSliderRow("SOUND VOLUME", currentSoundVol, 5, function(alpha)
		currentSoundVol = alpha
		player:SetAttribute("MenuSoundVolume", alpha)
		-- Tells the in-game panel this level is a real choice, not the default
		player:SetAttribute("SettingsSoundAdjusted", true)
	end)

	addSectionLabel("Camera", 6)
	addOptionRow("FIELD OF VIEW", { "60°", "70°", "80°", "90°" }, string.format("%d°", currentCameraFov), 7, function(val)
		local num = tonumber(string.match(val, "%d+")) or 70
		currentCameraFov = num
		player:SetAttribute("MenuCameraFOV", num)
	end)

	addOptionRow("MOTION STYLE", { "SMOOTH", "DYNAMIC" }, currentCameraMotion, 8, function(val)
		currentCameraMotion = val
		player:SetAttribute("MenuCameraMotion", val)
	end)
end

local rebuildSettingsControls = buildSettingsControls
buildSettingsControls()

-- ===== FOOTER =====
local footerRule = Instance.new("Frame")
footerRule.AnchorPoint = Vector2.new(0.5, 1)
footerRule.Size = UDim2.new(1, -56, 0, 1)
footerRule.Position = UDim2.new(0.5, 0, 1, -74)
footerRule.BackgroundColor3 = HAIRLINE
footerRule.BackgroundTransparency = 0.86
footerRule.BorderSizePixel = 0
footerRule.ZIndex = 34
footerRule.Parent = settingsCard

local settingsResetBtn = Instance.new("TextButton")
settingsResetBtn.Name = "ResetSettings"
settingsResetBtn.AnchorPoint = Vector2.new(0, 1)
settingsResetBtn.Size = UDim2.new(0.45, 0, 0, 44)
settingsResetBtn.Position = UDim2.new(0, 28, 1, -16)
settingsResetBtn.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
settingsResetBtn.BackgroundTransparency = 1
settingsResetBtn.Text = "RESET TO DEFAULTS"
settingsResetBtn.TextColor3 = Color3.fromRGB(150, 158, 175)
settingsResetBtn.Font = Enum.Font.GothamBold
settingsResetBtn.TextSize = 10
settingsResetBtn.AutoButtonColor = false
settingsResetBtn.ZIndex = 34
settingsResetBtn.Parent = settingsCard
addCorner(settingsResetBtn, 10)
local resetStroke = addStroke(settingsResetBtn, HAIRLINE, 1, 0.72)

local settingsCloseBtn = Instance.new("TextButton")
settingsCloseBtn.Name = "CloseSettingsButton"
settingsCloseBtn.AnchorPoint = Vector2.new(1, 1)
settingsCloseBtn.Size = UDim2.new(0.45, 0, 0, 44)
settingsCloseBtn.Position = UDim2.new(1, -28, 1, -16)
settingsCloseBtn.BackgroundColor3 = WHITE_PURE
settingsCloseBtn.Text = "SAVE & CLOSE"
settingsCloseBtn.TextColor3 = Color3.fromRGB(10, 11, 15)
settingsCloseBtn.Font = Enum.Font.GothamBlack
settingsCloseBtn.TextSize = 11
settingsCloseBtn.AutoButtonColor = false
settingsCloseBtn.ZIndex = 34
settingsCloseBtn.Parent = settingsCard
addCorner(settingsCloseBtn, 10)

settingsCloseBtn.MouseEnter:Connect(function()
	TweenService:Create(settingsCloseBtn, TweenInfo.new(0.14), { BackgroundTransparency = 0.08 }):Play()
end)
settingsCloseBtn.MouseLeave:Connect(function()
	TweenService:Create(settingsCloseBtn, TweenInfo.new(0.14), { BackgroundTransparency = 0 }):Play()
end)
settingsResetBtn.MouseEnter:Connect(function()
	resetStroke.Transparency = 0.3
	settingsResetBtn.TextColor3 = WHITE_PURE
end)
settingsResetBtn.MouseLeave:Connect(function()
	resetStroke.Transparency = 0.72
	settingsResetBtn.TextColor3 = Color3.fromRGB(150, 158, 175)
end)

local function openSettings()
	settingsBackdrop.Visible = true
	settingsBackdrop.BackgroundTransparency = 1
	settingsCard.Position = UDim2.fromScale(0.5, 0.545)
	settingsCard.Size = UDim2.new(0.5, 0, 0.7, 0)
	local ti = TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(settingsBackdrop, ti, { BackgroundTransparency = 0.4 }):Play()
	TweenService:Create(settingsCard, ti, {
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(0.5, 0, 0.72, 0),
	}):Play()
end

local function closeSettings()
	local ti = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	TweenService:Create(settingsBackdrop, ti, { BackgroundTransparency = 1 }):Play()
	TweenService:Create(settingsCard, ti, { Position = UDim2.fromScale(0.5, 0.545) }):Play()
	task.delay(0.19, function()
		settingsBackdrop.Visible = false
	end)
end

settingsButton.Activated:Connect(openSettings)
settingsCloseX.Activated:Connect(closeSettings)
settingsCloseBtn.Activated:Connect(closeSettings)

-- Reset restores the shipped defaults without closing the panel
local function resetSettingsToDefaults()
	currentGraphics = "HIGH"
	currentMusicVol = 0.35
	currentSoundVol = 0.80
	currentCameraFov = 70
	currentCameraMotion = "SMOOTH"
	applyGraphicsSetting("HIGH")
	player:SetAttribute("MenuMusicVolume", currentMusicVol)
	player:SetAttribute("MenuSoundVolume", currentSoundVol)
	player:SetAttribute("SettingsSoundAdjusted", false)
	player:SetAttribute("MenuCameraFOV", currentCameraFov)
	player:SetAttribute("MenuCameraMotion", currentCameraMotion)
	if menuMusic then
		menuMusic.Volume = currentMusicVol * 0.6
	end
	rebuildSettingsControls()
end

settingsResetBtn.Activated:Connect(resetSettingsToDefaults)

-- ============================================================================
-- STAGE 1 CONTAINER: SOUTHWEST FLORIDA-STYLE MINIMALIST DARK LOADING SCREEN
-- ============================================================================
local loadingRoot = Instance.new("Frame")
loadingRoot.Name = "LoadingScreenStage"
loadingRoot.Size = UDim2.fromScale(1, 1)
loadingRoot.BackgroundColor3 = Color3.fromRGB(10, 10, 12)
loadingRoot.BorderSizePixel = 0
loadingRoot.Visible = true
loadingRoot.Active = true
loadingRoot.ZIndex = 50
loadingRoot.Parent = screenGui

-- Center Content Stack (Title + Fading Divider + Rotating Spinner + Cascading Status Log)
local loadCenterStack = Instance.new("Frame")
loadCenterStack.AnchorPoint = Vector2.new(0.5, 0.5)
loadCenterStack.Size = UDim2.new(0.86, 0, 0, 290)
loadCenterStack.Position = UDim2.fromScale(0.5, 0.5)
loadCenterStack.BackgroundTransparency = 1
loadCenterStack.ZIndex = 52
loadCenterStack.Parent = loadingRoot

-- Centered Bold Wide Title ("JG MOTORSPORTS")
local loadLogoTitle = Instance.new("TextLabel")
loadLogoTitle.Name = "Title"
loadLogoTitle.Size = UDim2.new(1, 0, 0, 52)
loadLogoTitle.Position = UDim2.fromOffset(0, 0)
loadLogoTitle.BackgroundTransparency = 1
loadLogoTitle.Text = GAME_NAME
loadLogoTitle.TextColor3 = WHITE_PURE
loadLogoTitle.Font = Enum.Font.GothamBlack
loadLogoTitle.TextScaled = true
loadLogoTitle.ZIndex = 53
loadLogoTitle.Parent = loadCenterStack

local loadTitleMax = Instance.new("UITextSizeConstraint")
loadTitleMax.MaxTextSize = 44
loadTitleMax.MinTextSize = 22
loadTitleMax.Parent = loadLogoTitle

-- Thin Horizontal Hairline Divider (fades smoothly to transparent on both edges)
local loadDividerLine = Instance.new("Frame")
loadDividerLine.AnchorPoint = Vector2.new(0.5, 0)
loadDividerLine.Size = UDim2.new(0.68, 0, 0, 1)
loadDividerLine.Position = UDim2.new(0.5, 0, 0, 66)
loadDividerLine.BackgroundColor3 = Color3.fromRGB(220, 224, 232)
loadDividerLine.BackgroundTransparency = 0.25
loadDividerLine.BorderSizePixel = 0
loadDividerLine.ZIndex = 53
loadDividerLine.Parent = loadCenterStack

local divSizeMax = Instance.new("UISizeConstraint")
divSizeMax.MaxSize = Vector2.new(620, 1)
divSizeMax.Parent = loadDividerLine

local divGrad = Instance.new("UIGradient")
divGrad.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0.0, 1.0),
	NumberSequenceKeypoint.new(0.2, 0.35),
	NumberSequenceKeypoint.new(0.5, 0.0),
	NumberSequenceKeypoint.new(0.8, 0.35),
	NumberSequenceKeypoint.new(1.0, 1.0),
})
divGrad.Parent = loadDividerLine

-- Crisp Rotating Circular Loading Spinner (pure UIStroke + UIGradient sweep)
local spinnerRing = Instance.new("Frame")
spinnerRing.Name = "LoadingSpinner"
spinnerRing.AnchorPoint = Vector2.new(0.5, 0)
spinnerRing.Size = UDim2.fromOffset(24, 24)
spinnerRing.Position = UDim2.new(0.5, 0, 0, 92)
spinnerRing.BackgroundTransparency = 1
spinnerRing.ZIndex = 53
spinnerRing.Parent = loadCenterStack
addCorner(spinnerRing, 999)

local spinnerStroke = Instance.new("UIStroke")
spinnerStroke.Color = WHITE_PURE
spinnerStroke.Thickness = 2.6
spinnerStroke.Transparency = 0
spinnerStroke.Parent = spinnerRing

local spinnerGrad = Instance.new("UIGradient")
spinnerGrad.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0.0, 0.0),
	NumberSequenceKeypoint.new(0.45, 0.35),
	NumberSequenceKeypoint.new(0.75, 0.92),
	NumberSequenceKeypoint.new(1.0, 1.0),
})
spinnerGrad.Parent = spinnerStroke

-- Cascading 5-Line Status Log (newest bright white bold on top, older lines fade progressively dimmer)
local logContainer = Instance.new("Frame")
logContainer.Name = "StatusLogContainer"
logContainer.AnchorPoint = Vector2.new(0.5, 0)
logContainer.Size = UDim2.new(1, 0, 0, 130)
logContainer.Position = UDim2.new(0.5, 0, 0, 136)
logContainer.BackgroundTransparency = 1
logContainer.ZIndex = 53
logContainer.Parent = loadCenterStack

local LOG_STYLES = {
	{ Color = Color3.fromRGB(255, 255, 255), Transparency = 0.0, Font = Enum.Font.GothamBold, Size = 15 },
	{ Color = Color3.fromRGB(200, 204, 212), Transparency = 0.18, Font = Enum.Font.GothamMedium, Size = 14 },
	{ Color = Color3.fromRGB(160, 164, 174), Transparency = 0.38, Font = Enum.Font.GothamMedium, Size = 14 },
	{ Color = Color3.fromRGB(125, 130, 140), Transparency = 0.58, Font = Enum.Font.GothamMedium, Size = 13 },
	{ Color = Color3.fromRGB(95, 100, 110), Transparency = 0.76, Font = Enum.Font.GothamMedium, Size = 13 },
}

local logLabels: { TextLabel } = {}
for i = 1, 5 do
	local st = LOG_STYLES[i]
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, 0, 0, 22)
	lbl.Position = UDim2.fromOffset(0, (i - 1) * 24)
	lbl.BackgroundTransparency = 1
	lbl.Text = ""
	lbl.TextColor3 = st.Color
	lbl.TextTransparency = st.Transparency
	lbl.Font = st.Font
	lbl.TextSize = st.Size
	lbl.ZIndex = 54
	lbl.Parent = logContainer
	table.insert(logLabels, lbl)
end

-- Bottom Centered Photosensitivity Disclaimer (matches reference layout)
local disclaimerLabel = Instance.new("TextLabel")
disclaimerLabel.Name = "Disclaimer"
disclaimerLabel.AnchorPoint = Vector2.new(0.5, 1)
disclaimerLabel.Size = UDim2.new(0.92, 0, 0, 32)
disclaimerLabel.Position = UDim2.new(0.5, 0, 1, -22)
disclaimerLabel.BackgroundTransparency = 1
disclaimerLabel.Text = "This game contains flashing lights that may make it unsuitable for people with photosensitive epilepsy or other photosensitive conditions. Player discretion is advised."
disclaimerLabel.TextColor3 = Color3.fromRGB(218, 220, 226)
disclaimerLabel.Font = Enum.Font.GothamMedium
disclaimerLabel.TextSize = 12
disclaimerLabel.TextWrapped = true
disclaimerLabel.ZIndex = 53
disclaimerLabel.Parent = loadingRoot

-- ============================================================================
-- CINEMATIC LIVE-MAP CAMERA CONTROLLER (Multi-Angle City Tour!)
-- Smoothly hovers around Customization, Dealership, and all 5 Job locations,
-- cutting to a fresh angle every 6–9 seconds with a subtle background fade.
-- ============================================================================
local cameraConn: RBXScriptConnection? = nil
local cameraTourActive = false
local savedCameraType: Enum.CameraType? = nil
local savedCameraFOV: number? = nil

-- Subtle background-only fade curtain between camera angles (stays behind logo & buttons!)
local camCutCurtain = Instance.new("Frame")
camCutCurtain.Name = "CameraCutCurtain"
camCutCurtain.Size = UDim2.fromScale(1, 1)
camCutCurtain.BackgroundColor3 = Color3.fromRGB(6, 8, 12)
camCutCurtain.BackgroundTransparency = 1
camCutCurtain.BorderSizePixel = 0
camCutCurtain.ZIndex = 13
camCutCurtain.Parent = menuRoot

type CameraShot = {
	Center: Vector3,
	Radius: number,
	Height: number,
	StartAngle: number,
	AngularSpeed: number,
	LookOffsetY: number,
	-- Opening shot authored by hand with a Part named "Camera" in Workspace.
	-- When set, the camera sits on that part instead of orbiting an orbit centre.
	FixedCFrame: CFrame?,
	LookAt: Vector3?,
	HoldSeconds: number?,
	Fov: number?,
	Drift: number?,
}

-- A hand-placed Part named "Camera" (anywhere in Workspace) becomes the FIRST
-- shot of the menu tour: the camera sits exactly on that part and looks the way
-- the part faces (-Z), or at a target if you give it one.
--   • Point the part where the shot should look (its LookVector).
--   • Optional: a child BasePart named LookAt / Target aimed at the subject.
--   • Optional attributes on the part: Hold = seconds, Drift = studs, FOV = number.
local CAMERA_PART_NAME = "camera"

local function findCameraPart(): BasePart?
	for _, desc in ipairs(Workspace:GetDescendants()) do
		if desc:IsA("BasePart") and string.lower(desc.Name) == CAMERA_PART_NAME then
			return desc
		end
	end
	return nil
end

local function resolveCameraLookTarget(part: BasePart): Vector3?
	-- An explicit Vector3 attribute wins
	local attr = part:GetAttribute("LookAt")
	if typeof(attr) == "Vector3" then
		return attr
	end
	for _, child in ipairs(part:GetChildren()) do
		if child:IsA("BasePart") and (string.lower(child.Name) == "lookat" or string.lower(child.Name) == "target") then
			return child.Position
		end
	end
	return nil
end

local function numberAttribute(part: BasePart, name: string): number?
	local value = part:GetAttribute(name)
	if type(value) == "number" then
		return value
	end
	return nil
end

local function buildCameraPartShot(): CameraShot?
	local part = findCameraPart()
	if not part then
		return nil
	end

	local lookAt = resolveCameraLookTarget(part)
	local cf = part.CFrame
	if lookAt then
		cf = CFrame.lookAt(cf.Position, lookAt)
	end

	return {
		Center = part.Position,
		Radius = 0,
		Height = 0,
		StartAngle = 0,
		AngularSpeed = 0,
		LookOffsetY = 0,
		FixedCFrame = cf,
		LookAt = lookAt,
		HoldSeconds = math.clamp(numberAttribute(part, "Hold") or 9, 2, 60),
		Fov = numberAttribute(part, "FOV"),
		Drift = math.clamp(numberAttribute(part, "Drift") or 0, 0, 20),
	}
end

local function collectCinematicShots(): { CameraShot }
	local shots: { CameraShot } = {}

	-- 0. Hand-placed "Camera" part: always the opening shot when it exists
	local opening = buildCameraPartShot()
	if opening then
		table.insert(shots, opening)
	end

	local function tryAddPartShot(
		partName: string,
		radius: number,
		height: number,
		startDeg: number,
		angSpeed: number,
		lookY: number
	)
		local inst = Workspace:FindFirstChild(partName, true)
		if inst and inst:IsA("BasePart") then
			table.insert(shots, {
				Center = inst.Position,
				Radius = radius,
				Height = height,
				StartAngle = math.rad(startDeg),
				AngularSpeed = angSpeed,
				LookOffsetY = lookY,
			})
		end
	end

	-- 1. Customization / Tuning Workshop (starts here!)
	tryAddPartShot("CustomizationShop", 105, 42, -45, 0.085, 8)
	-- 2. Dealership Showroom
	tryAddPartShot("DealershipKiosk", 118, 48, 35, -0.075, 10)
	-- 3. All 5 Career Job Locations
	tryAddPartShot("JobSpawn_luxury_valet", 125, 58, -120, 0.07, 16)
	tryAddPartShot("JobSpawn_police_department", 112, 46, 150, -0.08, 10)
	tryAddPartShot("JobSpawn_auto_mechanic", 98, 40, -15, 0.09, 8)
	tryAddPartShot("JobSpawn_coffee_house", 96, 38, 65, -0.085, 7)
	tryAddPartShot("JobSpawn_pizza_place", 96, 40, -155, 0.08, 8)

	-- Also include any extra JobSpawn_* parts placed in Workspace
	for _, desc in ipairs(Workspace:GetDescendants()) do
		if desc:IsA("BasePart") and string.sub(string.lower(desc.Name), 1, 9) == "jobspawn_" then
			local alreadyAdded = false
			for _, s in ipairs(shots) do
				if (s.Center - desc.Position).Magnitude < 12 then
					alreadyAdded = true
					break
				end
			end
			if not alreadyAdded then
				table.insert(shots, {
					Center = desc.Position,
					Radius = 104,
					Height = 44,
					StartAngle = math.rad(#shots * 55),
					AngularSpeed = if (#shots % 2 == 0) then 0.08 else -0.08,
					LookOffsetY = 8,
				})
			end
		end
	end

	-- Fallback if none of the pads exist yet
	if #shots == 0 then
		local fallbackCenter = Vector3.new(0, 10, 0)
		local customFocus = Workspace:FindFirstChild("MenuCameraFocus", true)
		local city = Workspace:FindFirstChild("JGMotorsportsCity")
		local spawnLoc = Workspace:FindFirstChildWhichIsA("SpawnLocation", true)
		if customFocus and customFocus:IsA("BasePart") then
			fallbackCenter = customFocus.Position
		elseif city and city:IsA("Model") then
			local cf = city:GetBoundingBox()
			fallbackCenter = Vector3.new(cf.Position.X, 10, cf.Position.Z)
		elseif spawnLoc then
			fallbackCenter = spawnLoc.Position + Vector3.new(0, 6, 0)
		end

		table.insert(shots, {
			Center = fallbackCenter,
			Radius = 145,
			Height = 68,
			StartAngle = math.rad(-35),
			AngularSpeed = 0.07,
			LookOffsetY = 8,
		})
		table.insert(shots, {
			Center = fallbackCenter + Vector3.new(90, 0, -60),
			Radius = 120,
			Height = 52,
			StartAngle = math.rad(120),
			AngularSpeed = -0.08,
			LookOffsetY = 6,
		})
	end

	return shots
end

local function startCinematicMenuCamera()
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	savedCameraType = cam.CameraType
	savedCameraFOV = cam.FieldOfView
	cam.CameraType = Enum.CameraType.Scriptable
	-- The tour starts at the player's chosen FIELD OF VIEW (menu setting)
	cam.FieldOfView = currentCameraFov or 50

	local shots = collectCinematicShots()
	local currentShotIndex = 1
	local shotStartTime = os.clock()
	cameraTourActive = true

	if cameraConn then
		cameraConn:Disconnect()
	end

	cameraConn = RunService.RenderStepped:Connect(function()
		local c = Workspace.CurrentCamera
		if not c or not cameraTourActive then
			return
		end
		c.CameraType = Enum.CameraType.Scriptable

		local shot = shots[currentShotIndex]
		local t = os.clock() - shotStartTime
		-- Priority: the Camera part's own FOV attribute, then the player's
		-- FIELD OF VIEW setting, then the shipped menu default.
		c.FieldOfView = shot.Fov or currentCameraFov or 50
		-- DYNAMIC makes the drift read as movement rather than a slow breath
		local motion = if currentCameraMotion == "DYNAMIC" then 1.9 else 1

		-- Hand-placed "Camera" part: hold its exact framing, with an optional
		-- gentle drift so the menu still feels alive.
		local fixed = shot.FixedCFrame
		if fixed then
			local drift = shot.Drift or 0
			local camPos = fixed.Position
			local rotation = fixed - fixed.Position
			if drift > 0 then
				camPos += fixed.RightVector * (math.sin(t * 0.22 * motion) * drift * motion)
				camPos += fixed.UpVector * (math.sin(t * 0.31 * motion) * drift * 0.22 * motion)
				camPos += fixed.LookVector * (math.sin(t * 0.17 * motion) * drift * 0.35 * motion)
			end
			if shot.LookAt then
				c.CFrame = CFrame.lookAt(camPos, shot.LookAt)
			else
				c.CFrame = CFrame.new(camPos) * rotation
			end
			return
		end

		-- Smooth cinematic hover & slow orbital drift around the active landmark
		local angle = shot.StartAngle + t * shot.AngularSpeed * motion
		local radius = shot.Radius + math.sin(t * 0.45 * motion) * 8 * motion
		local height = shot.Height + math.sin(t * 0.6 * motion) * 3.5 * motion

		local camPos = shot.Center + Vector3.new(
			math.cos(angle) * radius,
			height,
			math.sin(angle) * radius
		)
		local lookTarget = shot.Center + Vector3.new(
			math.sin(t * 0.35) * 6,
			shot.LookOffsetY,
			math.cos(t * 0.35) * 6
		)
		c.CFrame = CFrame.lookAt(camPos, lookTarget)
	end)

	-- Cycle smoothly to the next landmark angle every 6–9 seconds
	if #shots > 1 then
		task.spawn(function()
			while cameraTourActive do
				-- The hand-placed opening shot defines its own hold time
				local activeShot = shots[currentShotIndex]
				local holdTime = (activeShot and activeShot.HoldSeconds) or (6 + math.random() * 3)
				local waited = 0
				while waited < holdTime and cameraTourActive do
					task.wait(0.2)
					waited += 0.2
				end
				if not cameraTourActive then
					break
				end

				-- Subtle background fade-dip during camera angle cut (UI stays crisp!)
				local dipIn = TweenService:Create(
					camCutCurtain,
					TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
					{ BackgroundTransparency = 0.25 }
				)
				dipIn:Play()
				dipIn.Completed:Wait()

				if not cameraTourActive then
					break
				end

				currentShotIndex = (currentShotIndex % #shots) + 1
				shotStartTime = os.clock()

				TweenService:Create(
					camCutCurtain,
					TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
					{ BackgroundTransparency = 1 }
				):Play()
			end
		end)
	end
end

local function stopCinematicMenuCamera()
	cameraTourActive = false
	if cameraConn then
		cameraConn:Disconnect()
		cameraConn = nil
	end
	local cam = Workspace.CurrentCamera
	if cam then
		cam.CameraType = savedCameraType or Enum.CameraType.Custom
		cam.FieldOfView = currentCameraFov or savedCameraFOV or 70
		local char = player.Character
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		if hum then
			cam.CameraSubject = hum
		end
	end
end

-- ============================================================================
-- PLAY BUTTON ACTION (Smooth fade out -> restore camera -> spawn -> destroy menu)
-- ============================================================================
local isPlayingTransition = false

playButton.Activated:Connect(function()
	if isPlayingTransition then
		return
	end
	isPlayingTransition = true
	playButton.Active = false
	settingsButton.Active = false
	settingsBackdrop.Visible = false

	-- Smooth black cross-fade curtain
	local fadeCurtain = Instance.new("Frame")
	fadeCurtain.Size = UDim2.fromScale(1, 1)
	fadeCurtain.BackgroundColor3 = Color3.fromRGB(6, 10, 18)
	fadeCurtain.BackgroundTransparency = 1
	fadeCurtain.BorderSizePixel = 0
	fadeCurtain.ZIndex = 100
	fadeCurtain.Parent = screenGui

	-- Fade out menu music if playing
	if menuMusic then
		TweenService:Create(menuMusic, TweenInfo.new(0.55), { Volume = 0 }):Play()
	end

	local fadeIn = TweenService:Create(
		fadeCurtain,
		TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ BackgroundTransparency = 0 }
	)
	fadeIn:Play()
	fadeIn.Completed:Wait()

	-- Hand off to server to spawn/unfreeze player cleanly
	if playGameRemote then
		playGameRemote:FireServer()
	end
	freezeCharacterForMenu(false)
	if charAddedConn then
		charAddedConn:Disconnect()
	end

	-- Hide main menu, restore normal Roblox camera, HUDs, and CoreGui
	menuRoot.Visible = false
	stopCinematicMenuCamera()
	restoreOtherGuis()
	setCoreGuiVisible(true)

	task.wait(0.15)

	-- Reveal the live game world and destroy the menu completely
	local fadeOut = TweenService:Create(
		fadeCurtain,
		TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ BackgroundTransparency = 1 }
	)
	fadeOut:Play()
	fadeOut.Completed:Wait()

	if menuMusic then
		menuMusic:Stop()
		menuMusic:Destroy()
		menuMusic = nil
	end
	screenGui:Destroy()
end)

-- ============================================================================
-- STAGE 1 -> STAGE 2 LOADING SEQUENCE (Non-blocking, never gets stuck!)
-- ============================================================================
local logHistory: { string } = {}

local function pushStatusLog(message: string)
	table.insert(logHistory, 1, message)
	if #logHistory > 5 then
		table.remove(logHistory, 6)
	end
	for i = 1, 5 do
		local lbl = logLabels[i]
		local text = logHistory[i] or ""
		lbl.Text = text
		if i == 1 and text ~= "" then
			-- Subtle slide-in pop for the newest status line
			lbl.Position = UDim2.fromOffset(0, -6)
			lbl.TextTransparency = 0.65
			TweenService:Create(
				lbl,
				TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ Position = UDim2.fromOffset(0, 0), TextTransparency = LOG_STYLES[1].Transparency }
			):Play()
		end
	end
end

-- Spin the circular loading ring smoothly
local spinnerConn: RBXScriptConnection? = RunService.RenderStepped:Connect(function(dt)
	if spinnerRing.Parent then
		spinnerGrad.Rotation = (spinnerGrad.Rotation + dt * 360) % 360
	end
end)

-- Kick off optional background asset preload without ever blocking the loading screen
task.spawn(function()
	pcall(function()
		local city = Workspace:FindFirstChild("JGMotorsportsCity")
		if city then
			ContentProvider:PreloadAsync({ city })
		end
	end)
end)

task.spawn(function()
	pushStatusLog("Server is Loading")
	task.wait(0.55)

	pushStatusLog("Loading map...")
	task.wait(0.6)
	pushStatusLog("Map Loaded")
	task.wait(0.45)

	pushStatusLog("Loading vehicles...")
	task.wait(0.6)

	pushStatusLog("Loading player data...")
	player:WaitForChild("leaderstats", 1.2)
	task.wait(0.5)

	pushStatusLog("Preparing the world...")
	-- Start live cinematic camera & Stage 2 Main Menu behind Stage 1 before fading out!
	startCinematicMenuCamera()
	menuRoot.Visible = true
	task.wait(0.65)

	pushStatusLog("Data Loaded")
	task.wait(0.55)

	-- Smoothly fade out Stage 1 Loading Screen to reveal Stage 2 Cinematic Main Menu
	local fadeTI = TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(loadingRoot, fadeTI, { BackgroundTransparency = 1 }):Play()
	TweenService:Create(loadLogoTitle, fadeTI, { TextTransparency = 1 }):Play()
	TweenService:Create(loadDividerLine, fadeTI, { BackgroundTransparency = 1 }):Play()
	TweenService:Create(spinnerStroke, fadeTI, { Transparency = 1 }):Play()
	TweenService:Create(disclaimerLabel, fadeTI, { TextTransparency = 1 }):Play()
	for _, lbl in ipairs(logLabels) do
		TweenService:Create(lbl, fadeTI, { TextTransparency = 1 }):Play()
	end

	task.wait(0.75)
	if spinnerConn then
		spinnerConn:Disconnect()
		spinnerConn = nil
	end
	loadingRoot.Visible = false
	loadingRoot:Destroy()
end)
