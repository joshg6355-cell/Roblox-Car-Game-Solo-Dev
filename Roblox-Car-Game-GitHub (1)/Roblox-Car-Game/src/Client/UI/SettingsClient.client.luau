-- Destination in Roblox Studio: StarterPlayer > StarterPlayerScripts > LocalScript named "SettingsClient"
--!strict

--[[
	============================================================================
	JG MOTORSPORTS — IN-GAME SETTINGS
	============================================================================
	A "SETTINGS" button sits directly under the JOB SELECTOR button on the left
	HUD. It opens the same Obsidian & Crisp White preference card used on the main
	menu: Display, Audio and Camera sections.

	Values start from the main-menu choices (they are stored on the LocalPlayer as
	MenuGraphicsQuality / MenuMusicVolume / MenuSoundVolume / MenuCameraFOV) and
	are written back to the same attributes, so the two panels always agree.
	============================================================================
]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- Palette (shared with the dealership / job / workshop HUDs)
local WHITE_BRIGHT = Color3.fromRGB(255, 255, 255)
local WHITE_ACCENT = Color3.fromRGB(232, 235, 244)
local GOLD_ACCENT = Color3.fromRGB(212, 187, 140)
local OBSIDIAN_TOP = Color3.fromRGB(22, 23, 29)
local OBSIDIAN_BOT = Color3.fromRGB(8, 9, 12)
local TEXT_MUTED = Color3.fromRGB(148, 156, 172)
local HAIRLINE = Color3.fromRGB(255, 255, 255)

local function addCorner(inst: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = inst
end

local function addStroke(inst: Instance, color: Color3, thickness: number, transparency: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Transparency = transparency or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
	return s
end

local function addGradient(inst: Instance, topColor: Color3, botColor: Color3, rotation: number?)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(topColor, botColor)
	g.Rotation = rotation or 90
	g.Parent = inst
	return g
end

-- Letterspaced caps for section eyebrows ("A U D I O")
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

-- ============================================================================
-- SETTINGS STATE (starts from the main-menu choices when they exist)
-- ============================================================================
local function attributeNumber(name: string, fallback: number): number
	local value = player:GetAttribute(name)
	if type(value) == "number" then
		return value
	end
	return fallback
end

local currentGraphics: string = (function()
	local value = player:GetAttribute("MenuGraphicsQuality")
	return if type(value) == "string" then value else "HIGH"
end)()
local currentMusicVol = attributeNumber("MenuMusicVolume", 0.35)
local currentSoundVol = attributeNumber("MenuSoundVolume", 0.80)
local currentCameraFov = attributeNumber("MenuCameraFOV", 70)
local currentCameraMotion: string = (function()
	local value = player:GetAttribute("MenuCameraMotion")
	return if type(value) == "string" then value else "SMOOTH"
end)()

-- ============================================================================
-- APPLYING SETTINGS
-- ============================================================================
local function applyGraphicsSetting(level: string)
	currentGraphics = level
	player:SetAttribute("MenuGraphicsQuality", level)
	player:SetAttribute("PlayerGraphicsQuality", level)
	Lighting.GlobalShadows = level ~= "LOW"
	Lighting.ShadowSoftness = if level == "LOW"
		then 0.1
		elseif level == "MEDIUM" then 0.25
		elseif level == "HIGH" then 0.45
		else 0.65
	for _, eff in ipairs(Lighting:GetChildren()) do
		if eff:IsA("BloomEffect") or eff:IsA("SunRaysEffect") then
			eff.Enabled = (level ~= "LOW")
		end
	end
end

-- Music-ish sounds follow the music slider, everything else the sound slider.
-- Original volumes are cached so repeated changes never compound.
local MUSIC_KEYWORDS = { "music", "theme", "ambient", "radio", "song", "menu" }

local function isMusicSound(sound: Sound): boolean
	if sound:GetAttribute("IsMusic") == true then
		return true
	end
	local lower = string.lower(sound.Name)
	for _, keyword in ipairs(MUSIC_KEYWORDS) do
		if string.find(lower, keyword, 1, true) then
			return true
		end
	end
	return false
end

-- Music beds are ours, so they always follow the music slider. Gameplay audio
-- (engines, UI clicks) is left exactly as authored until the player actually
-- touches the sound slider — a settings panel should never quietly mute a car.
local function applyAudioSettings()
	local soundAdjusted = player:GetAttribute("SettingsSoundAdjusted") == true
	for _, desc in ipairs(SoundService:GetDescendants()) do
		if desc:IsA("Sound") then
			local original = desc:GetAttribute("SettingsBaseVolume")
			if type(original) ~= "number" then
				original = desc.Volume
				desc:SetAttribute("SettingsBaseVolume", original)
			end
			if isMusicSound(desc) then
				pcall(function()
					desc.Volume = original * currentMusicVol
				end)
			elseif soundAdjusted then
				pcall(function()
					desc.Volume = original * currentSoundVol
				end)
			else
				pcall(function()
					desc.Volume = original
				end)
			end
		end
	end
end

local function applyCameraFov()
	local cam = Workspace.CurrentCamera
	if cam then
		cam.FieldOfView = currentCameraFov
	end
	player:SetAttribute("MenuCameraFOV", currentCameraFov)
	player:SetAttribute("PlayerFOV", currentCameraFov)
end

-- MOTION STYLE in game: a speed-linked FOV widen. SMOOTH is a gentle nudge,
-- DYNAMIC pushes noticeably harder when a car is really moving.
local cameraKick = 0
local runService = game:GetService("RunService")

local function currentSpeed(): number
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local seat = humanoid and humanoid.SeatPart
	if not seat then
		return 0
	end
	local part = seat:IsA("BasePart") and seat or seat.Parent and seat.Parent.PrimaryPart
	if not part then
		return 0
	end
	local velocity = part.AssemblyLinearVelocity
	return Vector3.new(velocity.X, 0, velocity.Z).Magnitude
end

runService.RenderStepped:Connect(function(dt)
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	-- Never touch the camera while a cinematic, menu tour or workshop shot owns it
	local kickable = cam.CameraType == Enum.CameraType.Custom

	local target = 0
	if kickable then
		local speed = currentSpeed()
		local ceiling = if currentCameraMotion == "DYNAMIC" then 16 else 7
		local eased = math.clamp((speed - 12) / 130, 0, 1)
		target = eased * ceiling
	end
	cameraKick += (target - cameraKick) * math.min(dt * 4, 1)

	if kickable then
		cam.FieldOfView = currentCameraFov + cameraKick
	end
end)

-- New sounds (car engines, UI clicks) must respect the saved levels too
SoundService.DescendantAdded:Connect(function(desc)
	if desc:IsA("Sound") then
		task.defer(function()
			if not desc.Parent then
				return
			end
			local original = desc:GetAttribute("SettingsBaseVolume")
			if type(original) ~= "number" then
				desc:SetAttribute("SettingsBaseVolume", desc.Volume)
				original = desc.Volume
			end
			if isMusicSound(desc) then
				pcall(function()
					desc.Volume = original * currentMusicVol
				end)
			elseif player:GetAttribute("SettingsSoundAdjusted") == true then
				pcall(function()
					desc.Volume = original * currentSoundVol
				end)
			end
		end)
	end
end)

-- ============================================================================
-- SCREEN GUI
-- ============================================================================
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "GameSettingsGui"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
-- Above the job HUD (105), below the tuning workshop (110)
screenGui.DisplayOrder = 108
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Global
screenGui.Parent = playerGui

-- ============================================================================
-- 1. SETTINGS BUTTON — directly beneath JOB SELECTOR (which sits at 0.5, 32)
-- ============================================================================
local settingsButton = Instance.new("TextButton")
settingsButton.Name = "SettingsButton"
settingsButton.Size = UDim2.fromOffset(152, 44)
settingsButton.Position = UDim2.new(0, 18, 0.5, 84)
settingsButton.BackgroundColor3 = Color3.fromRGB(16, 18, 24)
settingsButton.BackgroundTransparency = 0.04
settingsButton.Text = ""
settingsButton.AutoButtonColor = false
settingsButton.ZIndex = 15
settingsButton.Parent = screenGui
addCorner(settingsButton, 10)
local settingsButtonStroke = addStroke(settingsButton, WHITE_ACCENT, 1.4, 0.25)

local settingsButtonLabel = Instance.new("TextLabel")
settingsButtonLabel.Size = UDim2.new(1, -46, 1, 0)
settingsButtonLabel.Position = UDim2.fromOffset(40, 0)
settingsButtonLabel.BackgroundTransparency = 1
settingsButtonLabel.Text = "SETTINGS"
settingsButtonLabel.TextColor3 = WHITE_BRIGHT
settingsButtonLabel.Font = Enum.Font.GothamBold
settingsButtonLabel.TextSize = 13
settingsButtonLabel.TextXAlignment = Enum.TextXAlignment.Left
settingsButtonLabel.ZIndex = 16
settingsButtonLabel.Parent = settingsButton

-- Three-line "sliders" glyph drawn from parts, so it never depends on a font
local iconHolder = Instance.new("Frame")
iconHolder.Size = UDim2.fromOffset(16, 14)
iconHolder.Position = UDim2.new(0, 16, 0.5, 0)
iconHolder.AnchorPoint = Vector2.new(0, 0.5)
iconHolder.BackgroundTransparency = 1
iconHolder.ZIndex = 16
iconHolder.Parent = settingsButton

for index = 1, 3 do
	local line = Instance.new("Frame")
	line.Size = UDim2.new(1, 0, 0, 1)
	line.Position = UDim2.new(0, 0, (index - 1) * 0.5, 0)
	line.BackgroundColor3 = WHITE_ACCENT
	line.BackgroundTransparency = 0.15
	line.BorderSizePixel = 0
	line.ZIndex = 16
	line.Parent = iconHolder

	local dot = Instance.new("Frame")
	dot.Size = UDim2.fromOffset(4, 4)
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.new(if index == 1 then 0.75 elseif index == 2 then 0.35 else 0.6, 0, 0.5, 0)
	dot.BackgroundColor3 = WHITE_BRIGHT
	dot.BorderSizePixel = 0
	dot.ZIndex = 17
	dot.Parent = line
	addCorner(dot, 99)
end

settingsButton.MouseEnter:Connect(function()
	TweenService:Create(settingsButton, TweenInfo.new(0.15), { BackgroundTransparency = 0 }):Play()
	settingsButtonStroke.Transparency = 0.12
end)
settingsButton.MouseLeave:Connect(function()
	TweenService:Create(settingsButton, TweenInfo.new(0.15), { BackgroundTransparency = 0.04 }):Play()
	settingsButtonStroke.Transparency = 0.25
end)

-- ============================================================================
-- 2. SETTINGS CARD
-- ============================================================================
local backdrop = Instance.new("Frame")
backdrop.Name = "SettingsOverlay"
backdrop.Size = UDim2.fromScale(1, 1)
backdrop.BackgroundColor3 = Color3.fromRGB(3, 4, 7)
backdrop.BackgroundTransparency = 0.42
backdrop.Visible = false
backdrop.Active = true
backdrop.ZIndex = 40
backdrop.Parent = screenGui

local card = Instance.new("Frame")
card.Name = "SettingsCard"
card.AnchorPoint = Vector2.new(0.5, 0.5)
card.Size = UDim2.new(0.46, 0, 0.76, 0)
card.Position = UDim2.fromScale(0.5, 0.5)
card.BackgroundColor3 = OBSIDIAN_TOP
card.BorderSizePixel = 0
card.ClipsDescendants = true
card.ZIndex = 41
card.Parent = backdrop
addCorner(card, 20)
addGradient(card, OBSIDIAN_TOP, OBSIDIAN_BOT, 115)
addStroke(card, HAIRLINE, 1.2, 0.76)

local cardConstraint = Instance.new("UISizeConstraint")
cardConstraint.MinSize = Vector2.new(340, 440)
cardConstraint.MaxSize = Vector2.new(540, 600)
cardConstraint.Parent = card

local topHairline = Instance.new("Frame")
topHairline.Size = UDim2.new(1, -56, 0, 1)
topHairline.Position = UDim2.fromOffset(28, 0)
topHairline.BackgroundColor3 = HAIRLINE
topHairline.BackgroundTransparency = 0.55
topHairline.BorderSizePixel = 0
topHairline.ZIndex = 42
topHairline.Parent = card

local header = Instance.new("Frame")
header.Size = UDim2.new(1, 0, 0, 96)
header.BackgroundTransparency = 1
header.ZIndex = 42
header.Parent = card

local eyebrow = Instance.new("TextLabel")
eyebrow.Size = UDim2.new(1, -120, 0, 14)
eyebrow.Position = UDim2.fromOffset(30, 22)
eyebrow.BackgroundTransparency = 1
eyebrow.Text = spaced("JG Motorsports")
eyebrow.TextColor3 = GOLD_ACCENT
eyebrow.Font = Enum.Font.GothamBold
eyebrow.TextSize = 10
eyebrow.TextXAlignment = Enum.TextXAlignment.Left
eyebrow.ZIndex = 43
eyebrow.Parent = header

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -120, 0, 30)
title.Position = UDim2.fromOffset(28, 38)
title.BackgroundTransparency = 1
title.Text = "SETTINGS"
title.TextColor3 = WHITE_BRIGHT
title.Font = Enum.Font.GothamBlack
title.TextSize = 26
title.TextXAlignment = Enum.TextXAlignment.Left
title.ZIndex = 43
title.Parent = header

local subtitle = Instance.new("TextLabel")
subtitle.Size = UDim2.new(1, -120, 0, 16)
subtitle.Position = UDim2.fromOffset(30, 70)
subtitle.BackgroundTransparency = 1
subtitle.Text = spaced("Preferences and display")
subtitle.TextColor3 = Color3.fromRGB(138, 146, 162)
subtitle.Font = Enum.Font.GothamMedium
subtitle.TextSize = 9
subtitle.TextXAlignment = Enum.TextXAlignment.Left
subtitle.ZIndex = 43
subtitle.Parent = header

local closeX = Instance.new("TextButton")
closeX.Name = "CloseSettings"
closeX.AnchorPoint = Vector2.new(1, 0)
closeX.Size = UDim2.fromOffset(36, 36)
closeX.Position = UDim2.new(1, -26, 0, 24)
closeX.BackgroundColor3 = WHITE_BRIGHT
closeX.BackgroundTransparency = 1
closeX.Text = "✕"
closeX.TextColor3 = Color3.fromRGB(200, 206, 218)
closeX.Font = Enum.Font.GothamBold
closeX.TextSize = 15
closeX.AutoButtonColor = false
closeX.ZIndex = 44
closeX.Parent = header
addCorner(closeX, 99)
addStroke(closeX, HAIRLINE, 1, 0.35)
closeX.MouseEnter:Connect(function()
	closeX.BackgroundTransparency = 0.9
	closeX.TextColor3 = WHITE_BRIGHT
end)
closeX.MouseLeave:Connect(function()
	closeX.BackgroundTransparency = 1
	closeX.TextColor3 = Color3.fromRGB(200, 206, 218)
end)

local headerRule = Instance.new("Frame")
headerRule.Size = UDim2.new(1, -56, 0, 1)
headerRule.Position = UDim2.fromOffset(28, 96)
headerRule.BackgroundColor3 = HAIRLINE
headerRule.BackgroundTransparency = 0.86
headerRule.BorderSizePixel = 0
headerRule.ZIndex = 42
headerRule.Parent = card

local body = Instance.new("ScrollingFrame")
body.Size = UDim2.new(1, -56, 1, -188)
body.Position = UDim2.fromOffset(28, 112)
body.BackgroundTransparency = 1
body.BorderSizePixel = 0
body.ScrollBarThickness = 2
body.ScrollBarImageColor3 = WHITE_BRIGHT
body.ScrollBarImageTransparency = 0.72
body.CanvasSize = UDim2.new(0, 0, 0, 420)
body.AutomaticCanvasSize = Enum.AutomaticSize.Y
body.ScrollingDirection = Enum.ScrollingDirection.Y
body.ZIndex = 42
body.Parent = card

local bodyLayout = Instance.new("UIListLayout")
bodyLayout.Padding = UDim.new(0, 14)
bodyLayout.SortOrder = Enum.SortOrder.LayoutOrder
bodyLayout.Parent = body

-- ============================================================================
-- 3. ROW BUILDERS (shared look with the main menu card)
-- ============================================================================
local function addSectionLabel(text: string, order: number)
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, 22)
	row.BackgroundTransparency = 1
	row.LayoutOrder = order
	row.ZIndex = 42
	row.Parent = body

	local tick = Instance.new("Frame")
	tick.Size = UDim2.fromOffset(14, 2)
	tick.Position = UDim2.new(0, 0, 0.5, 0)
	tick.AnchorPoint = Vector2.new(0, 0.5)
	tick.BackgroundColor3 = GOLD_ACCENT
	tick.BorderSizePixel = 0
	tick.ZIndex = 43
	tick.Parent = row
	addCorner(tick, 2)

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, -26, 1, 0)
	label.Position = UDim2.fromOffset(24, 0)
	label.BackgroundTransparency = 1
	label.Text = spaced(text)
	label.TextColor3 = Color3.fromRGB(150, 158, 175)
	label.Font = Enum.Font.GothamBold
	label.TextSize = 9
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.ZIndex = 43
	label.Parent = row

	local rule = Instance.new("Frame")
	rule.AnchorPoint = Vector2.new(1, 0.5)
	rule.Size = UDim2.new(0, 120, 0, 1)
	rule.Position = UDim2.new(1, 0, 0.5, 0)
	rule.BackgroundColor3 = HAIRLINE
	rule.BackgroundTransparency = 0.9
	rule.BorderSizePixel = 0
	rule.ZIndex = 43
	rule.Parent = row
end

local function addOptionRow(
	labelText: string,
	options: { string },
	defaultOption: string,
	order: number,
	onSelect: (string) -> ()
)
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, 62)
	row.BackgroundTransparency = 1
	row.LayoutOrder = order
	row.ZIndex = 42
	row.Parent = body

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, -120, 0, 16)
	label.BackgroundTransparency = 1
	label.Text = labelText
	label.TextColor3 = WHITE_ACCENT
	label.Font = Enum.Font.GothamBold
	label.TextSize = 11
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.ZIndex = 43
	label.Parent = row

	local readout = Instance.new("TextLabel")
	readout.Size = UDim2.new(0, 116, 0, 16)
	readout.Position = UDim2.new(1, -116, 0, 0)
	readout.BackgroundTransparency = 1
	readout.Text = defaultOption
	readout.TextColor3 = GOLD_ACCENT
	readout.Font = Enum.Font.GothamBold
	readout.TextSize = 11
	readout.TextXAlignment = Enum.TextXAlignment.Right
	readout.ZIndex = 43
	readout.Parent = row

	local track = Instance.new("Frame")
	track.Size = UDim2.new(1, 0, 0, 36)
	track.Position = UDim2.fromOffset(0, 24)
	track.BackgroundColor3 = WHITE_BRIGHT
	track.BackgroundTransparency = 0.955
	track.BorderSizePixel = 0
	track.ZIndex = 42
	track.Parent = row
	addCorner(track, 10)
	addStroke(track, HAIRLINE, 1, 0.88)

	local inset = Instance.new("Frame")
	inset.Size = UDim2.new(1, -6, 1, -6)
	inset.Position = UDim2.fromOffset(3, 3)
	inset.BackgroundTransparency = 1
	inset.ZIndex = 43
	inset.Parent = track

	local grid = Instance.new("UIListLayout")
	grid.FillDirection = Enum.FillDirection.Horizontal
	grid.Padding = UDim.new(0, 4)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = inset

	type Chip = { Btn: TextButton, Stroke: UIStroke, Val: string }
	local chips: { Chip } = {}

	local function refresh(selected: string)
		readout.Text = selected
		for _, chip in ipairs(chips) do
			local active = chip.Val == selected
			TweenService:Create(
				chip.Btn,
				TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ BackgroundTransparency = if active then 0 else 1 }
			):Play()
			chip.Btn.TextColor3 = if active then Color3.fromRGB(10, 11, 15) else TEXT_MUTED
			chip.Stroke.Transparency = if active then 1 else 0.9
		end
	end

	local count = #options
	for index, option in ipairs(options) do
		local chip = Instance.new("TextButton")
		chip.Size = UDim2.new(1 / count, -((count - 1) * 4) / count, 1, 0)
		chip.BackgroundColor3 = WHITE_BRIGHT
		chip.BackgroundTransparency = 1
		chip.Text = option
		chip.TextColor3 = TEXT_MUTED
		chip.Font = Enum.Font.GothamBold
		chip.TextSize = 11
		chip.AutoButtonColor = false
		chip.LayoutOrder = index
		chip.ZIndex = 44
		chip.Parent = inset
		addCorner(chip, 7)
		local stroke = addStroke(chip, HAIRLINE, 1, 0.9)
		table.insert(chips, { Btn = chip, Stroke = stroke, Val = option })

		chip.Activated:Connect(function()
			refresh(option)
			onSelect(option)
		end)
		chip.MouseEnter:Connect(function()
			if chip.BackgroundTransparency > 0.5 then
				chip.TextColor3 = WHITE_BRIGHT
			end
		end)
		chip.MouseLeave:Connect(function()
			if chip.BackgroundTransparency > 0.5 then
				chip.TextColor3 = TEXT_MUTED
			end
		end)
	end

	refresh(defaultOption)
end

local function addSliderRow(
	labelText: string,
	initialAlpha: number,
	order: number,
	onChange: (number) -> ()
)
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, 52)
	row.BackgroundTransparency = 1
	row.LayoutOrder = order
	row.ZIndex = 42
	row.Parent = body

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(0.7, 0, 0, 16)
	label.BackgroundTransparency = 1
	label.Text = labelText
	label.TextColor3 = WHITE_ACCENT
	label.Font = Enum.Font.GothamBold
	label.TextSize = 11
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.ZIndex = 43
	label.Parent = row

	local valueLabel = Instance.new("TextLabel")
	valueLabel.Size = UDim2.new(0.3, 0, 0, 16)
	valueLabel.Position = UDim2.fromScale(0.7, 0)
	valueLabel.BackgroundTransparency = 1
	valueLabel.Text = string.format("%d%%", math.floor(initialAlpha * 100 + 0.5))
	valueLabel.TextColor3 = GOLD_ACCENT
	valueLabel.Font = Enum.Font.GothamBold
	valueLabel.TextSize = 11
	valueLabel.TextXAlignment = Enum.TextXAlignment.Right
	valueLabel.ZIndex = 43
	valueLabel.Parent = row

	local hitArea = Instance.new("TextButton")
	hitArea.Size = UDim2.new(1, 0, 0, 24)
	hitArea.Position = UDim2.fromOffset(0, 24)
	hitArea.BackgroundTransparency = 1
	hitArea.Text = ""
	hitArea.AutoButtonColor = false
	hitArea.ZIndex = 44
	hitArea.Parent = row

	local track = Instance.new("Frame")
	track.AnchorPoint = Vector2.new(0, 0.5)
	track.Size = UDim2.new(1, 0, 0, 3)
	track.Position = UDim2.fromScale(0, 0.5)
	track.BackgroundColor3 = WHITE_BRIGHT
	track.BackgroundTransparency = 0.86
	track.BorderSizePixel = 0
	track.ZIndex = 43
	track.Parent = hitArea
	addCorner(track, 99)

	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(initialAlpha, 1)
	fill.BackgroundColor3 = WHITE_BRIGHT
	fill.BorderSizePixel = 0
	fill.ZIndex = 44
	fill.Parent = track
	addCorner(fill, 99)

	local knob = Instance.new("Frame")
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.Size = UDim2.fromOffset(13, 13)
	knob.Position = UDim2.fromScale(initialAlpha, 0.5)
	knob.BackgroundColor3 = WHITE_BRIGHT
	knob.BorderSizePixel = 0
	knob.ZIndex = 45
	knob.Parent = track
	addCorner(knob, 99)
	local ring = Instance.new("UIStroke")
	ring.Color = Color3.fromRGB(6, 7, 10)
	ring.Thickness = 2
	ring.Transparency = 0.35
	ring.Parent = knob

	local dragging = false
	local function updateFromX(absX: number)
		local rel = math.clamp((absX - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
		fill.Size = UDim2.fromScale(rel, 1)
		knob.Position = UDim2.fromScale(rel, 0.5)
		valueLabel.Text = string.format("%d%%", math.floor(rel * 100 + 0.5))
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

-- ============================================================================
-- 4. CARD CONTENTS
-- ============================================================================
local buildControls: () -> ()

local function clearControls()
	for _, child in ipairs(body:GetChildren()) do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
end

function buildControls()
	clearControls()

	addSectionLabel("Display", 1)
	addOptionRow("GRAPHICS QUALITY", { "LOW", "MEDIUM", "HIGH", "ULTRA" }, currentGraphics, 2, function(value)
		applyGraphicsSetting(value)
	end)

	addSectionLabel("Audio", 3)
	addSliderRow("MUSIC VOLUME", currentMusicVol, 4, function(alpha)
		currentMusicVol = alpha
		player:SetAttribute("MenuMusicVolume", alpha)
		applyAudioSettings()
	end)
	addSliderRow("SOUND VOLUME", currentSoundVol, 5, function(alpha)
		currentSoundVol = alpha
		player:SetAttribute("MenuSoundVolume", alpha)
		-- Mark it: gameplay audio only follows the slider once it is actually moved
		player:SetAttribute("SettingsSoundAdjusted", true)
		applyAudioSettings()
	end)

	addSectionLabel("Camera", 6)
	addOptionRow("FIELD OF VIEW", { "60°", "70°", "80°", "90°" }, string.format("%d°", currentCameraFov), 7, function(value)
		currentCameraFov = tonumber(string.match(value, "%d+")) or 70
		applyCameraFov()
	end)
	addOptionRow("MOTION STYLE", { "SMOOTH", "DYNAMIC" }, currentCameraMotion, 8, function(value)
		currentCameraMotion = value
		player:SetAttribute("MenuCameraMotion", value)
	end)
end

buildControls()

-- Footer: reset (ghost) + done (white)
local footerRule = Instance.new("Frame")
footerRule.AnchorPoint = Vector2.new(0.5, 1)
footerRule.Size = UDim2.new(1, -56, 0, 1)
footerRule.Position = UDim2.new(0.5, 0, 1, -74)
footerRule.BackgroundColor3 = HAIRLINE
footerRule.BackgroundTransparency = 0.86
footerRule.BorderSizePixel = 0
footerRule.ZIndex = 42
footerRule.Parent = card

local resetButton = Instance.new("TextButton")
resetButton.Name = "ResetSettings"
resetButton.AnchorPoint = Vector2.new(0, 1)
resetButton.Size = UDim2.new(0.45, 0, 0, 44)
resetButton.Position = UDim2.new(0, 28, 1, -16)
resetButton.BackgroundColor3 = WHITE_BRIGHT
resetButton.BackgroundTransparency = 1
resetButton.Text = "RESET TO DEFAULTS"
resetButton.TextColor3 = TEXT_MUTED
resetButton.Font = Enum.Font.GothamBold
resetButton.TextSize = 10
resetButton.AutoButtonColor = false
resetButton.ZIndex = 43
resetButton.Parent = card
addCorner(resetButton, 10)
local resetStroke = addStroke(resetButton, HAIRLINE, 1, 0.72)

local doneButton = Instance.new("TextButton")
doneButton.Name = "DoneButton"
doneButton.AnchorPoint = Vector2.new(1, 1)
doneButton.Size = UDim2.new(0.45, 0, 0, 44)
doneButton.Position = UDim2.new(1, -28, 1, -16)
doneButton.BackgroundColor3 = WHITE_BRIGHT
doneButton.Text = "SAVE & CLOSE"
doneButton.TextColor3 = Color3.fromRGB(10, 11, 15)
doneButton.Font = Enum.Font.GothamBlack
doneButton.TextSize = 11
doneButton.AutoButtonColor = false
doneButton.ZIndex = 43
doneButton.Parent = card
addCorner(doneButton, 10)

doneButton.MouseEnter:Connect(function()
	TweenService:Create(doneButton, TweenInfo.new(0.14), { BackgroundTransparency = 0.08 }):Play()
end)
doneButton.MouseLeave:Connect(function()
	TweenService:Create(doneButton, TweenInfo.new(0.14), { BackgroundTransparency = 0 }):Play()
end)
resetButton.MouseEnter:Connect(function()
	resetStroke.Transparency = 0.3
	resetButton.TextColor3 = WHITE_BRIGHT
end)
resetButton.MouseLeave:Connect(function()
	resetStroke.Transparency = 0.72
	resetButton.TextColor3 = TEXT_MUTED
end)

-- ============================================================================
-- 5. OPEN / CLOSE
-- ============================================================================
local isOpen = false

-- Pull the latest values before showing, so choices made on the main menu
-- (or a Reset) are reflected instead of a stale snapshot.
local function syncStateFromAttributes()
	local graphics = player:GetAttribute("MenuGraphicsQuality")
	if type(graphics) == "string" then
		currentGraphics = graphics
	end
	local motion = player:GetAttribute("MenuCameraMotion")
	if type(motion) == "string" then
		currentCameraMotion = motion
	end
	currentMusicVol = attributeNumber("MenuMusicVolume", currentMusicVol)
	currentSoundVol = attributeNumber("MenuSoundVolume", currentSoundVol)
	currentCameraFov = attributeNumber("MenuCameraFOV", currentCameraFov)
end

local function openSettings()
	if isOpen then
		return
	end
	syncStateFromAttributes()
	buildControls()
	isOpen = true
	backdrop.Visible = true
	backdrop.BackgroundTransparency = 1
	card.Position = UDim2.fromScale(0.5, 0.545)
	card.Size = UDim2.new(0.46, 0, 0.73, 0)
	local info = TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(backdrop, info, { BackgroundTransparency = 0.42 }):Play()
	TweenService:Create(card, info, {
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(0.46, 0, 0.76, 0),
	}):Play()
end

local function closeSettings()
	if not isOpen then
		return
	end
	isOpen = false
	local info = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	TweenService:Create(backdrop, info, { BackgroundTransparency = 1 }):Play()
	TweenService:Create(card, info, { Position = UDim2.fromScale(0.5, 0.545) }):Play()
	task.delay(0.19, function()
		if not isOpen then
			backdrop.Visible = false
		end
	end)
end

settingsButton.Activated:Connect(openSettings)
closeX.Activated:Connect(closeSettings)
doneButton.Activated:Connect(closeSettings)

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then
		return
	end
	if isOpen and (input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB) then
		closeSettings()
	end
end)

resetButton.Activated:Connect(function()
	currentGraphics = "HIGH"
	currentMusicVol = 0.35
	currentSoundVol = 0.80
	currentCameraFov = 70
	currentCameraMotion = "SMOOTH"
	player:SetAttribute("MenuCameraMotion", "SMOOTH")
	applyGraphicsSetting("HIGH")
	player:SetAttribute("MenuMusicVolume", currentMusicVol)
	player:SetAttribute("MenuSoundVolume", currentSoundVol)
	player:SetAttribute("SettingsSoundAdjusted", false)
	applyAudioSettings()
	applyCameraFov()
	buildControls()
end)

-- ============================================================================
-- 6. APPLY SAVED SETTINGS ON JOIN / RESPAWN
-- ============================================================================
applyGraphicsSetting(currentGraphics)
applyCameraFov()
task.defer(applyAudioSettings)

player.CharacterAdded:Connect(function()
	task.wait(0.6)
	applyCameraFov()
	applyAudioSettings()
end)

-- Close the panel if another HUD takes over the screen (workshop, showroom)
screenGui:GetPropertyChangedSignal("Enabled"):Connect(function()
	if not screenGui.Enabled and isOpen then
		isOpen = false
		backdrop.Visible = false
	end
end)

print("[SettingsClient] Ready — SETTINGS button under JOB SELECTOR")
