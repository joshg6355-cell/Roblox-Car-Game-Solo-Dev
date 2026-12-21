-- Destination in Roblox Studio: StarterPlayer > StarterPlayerScripts > LocalScript named "JobClient"

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local JobConfig = require(ReplicatedStorage:WaitForChild("JobConfig"))
local remotesFolder = ReplicatedStorage:WaitForChild("JobRemotes")

local getJobDataRemote = remotesFolder:WaitForChild("GetJobData") :: RemoteFunction
local selectJobRemote = remotesFolder:WaitForChild("SelectJob") :: RemoteFunction
local jobPaycheckEvent = remotesFolder:WaitForChild("JobPaycheckEvent") :: RemoteEvent

-- Obsidian & Crisp White Luxury Palette (matches DealershipClient & CustomizationClient)
local WHITE_ACCENT = Color3.fromRGB(232, 235, 244)
local WHITE_BRIGHT = Color3.fromRGB(255, 255, 255)
local OBSIDIAN_TOP = Color3.fromRGB(20, 22, 28)
local OBSIDIAN_BOT = Color3.fromRGB(10, 11, 15)
local CARD_TOP = Color3.fromRGB(26, 28, 36)
local CARD_BOT = Color3.fromRGB(14, 15, 20)
local GREEN_LIVE = Color3.fromRGB(78, 224, 152)

-- Synced client state
local activeJobId: string? = nil
local jobMinutes: { [string]: number } = {}
local payInterval = JobConfig.PayIntervalSeconds or 60
local localNextPayAt = 0
local isBusy = false

local function formatCash(amount: number): string
	local formatted = tostring(math.floor(amount))
	while true do
		local nextStr, count = string.gsub(formatted, "^(-?%d+)(%d%d%d)", "%1,%2")
		formatted = nextStr
		if count == 0 then
			break
		end
	end
	return "$" .. formatted
end

local function addCorner(inst: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = inst
end

local function addStroke(inst: Instance, color: Color3, thickness: number, transparency: number?)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Transparency = transparency or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
end

local function addGradient(inst: Instance, topColor: Color3, botColor: Color3, rotation: number?)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(topColor, botColor)
	g.Rotation = rotation or 90
	g.Parent = inst
end

-- Build ScreenGui
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "JobSelectorGui"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.DisplayOrder = 105
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Global
screenGui.Parent = playerGui

-- Paycheck / Promotion Toast Banner
local toastFrame = Instance.new("Frame")
toastFrame.Name = "JobToast"
toastFrame.Size = UDim2.fromOffset(420, 44)
toastFrame.Position = UDim2.new(0.5, -210, 0, -64)
toastFrame.BackgroundColor3 = Color3.fromRGB(16, 18, 24)
toastFrame.BackgroundTransparency = 0.04
toastFrame.Visible = false
toastFrame.ZIndex = 70
toastFrame.Parent = screenGui
addCorner(toastFrame, 10)
local toastStroke = Instance.new("UIStroke")
toastStroke.Color = GREEN_LIVE
toastStroke.Thickness = 1.4
toastStroke.Transparency = 0.15
toastStroke.Parent = toastFrame

local toastLabel = Instance.new("TextLabel")
toastLabel.Size = UDim2.new(1, -24, 1, 0)
toastLabel.Position = UDim2.fromOffset(12, 0)
toastLabel.BackgroundTransparency = 1
toastLabel.TextColor3 = WHITE_BRIGHT
toastLabel.Font = Enum.Font.GothamBold
toastLabel.TextSize = 13
toastLabel.Text = ""
toastLabel.TextTruncate = Enum.TextTruncate.AtEnd
toastLabel.ZIndex = 71
toastLabel.Parent = toastFrame

local toastVersion = 0
local topBarVisibleRef = false
local function showToast(message: string, accentColor: Color3?)
	toastVersion += 1
	local myVersion = toastVersion
	toastStroke.Color = accentColor or GREEN_LIVE
	toastLabel.Text = message
	toastFrame.Visible = true
	toastFrame.Position = UDim2.new(0.5, -210, 0, -64)
	local targetY = if topBarVisibleRef then 74 else 22
	TweenService:Create(toastFrame, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = UDim2.new(0.5, -210, 0, targetY),
	}):Play()
	task.delay(3.4, function()
		if toastVersion ~= myVersion then
			return
		end
		local hide = TweenService:Create(toastFrame, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Position = UDim2.new(0.5, -210, 0, -64),
		})
		hide:Play()
		hide.Completed:Connect(function()
			if toastVersion == myVersion then
				toastFrame.Visible = false
			end
		end)
	end)
end

-- ============================================================================
-- 1. SIDE "JOB SELECTOR" BUTTON (DIRECTLY BELOW "MY GARAGE")
-- ============================================================================
local jobToggleButton = Instance.new("TextButton")
jobToggleButton.Name = "JobSelectorButton"
jobToggleButton.Size = UDim2.fromOffset(152, 44)
jobToggleButton.Position = UDim2.new(0, 18, 0.5, 32)
jobToggleButton.BackgroundColor3 = Color3.fromRGB(16, 18, 24)
jobToggleButton.BackgroundTransparency = 0.04
jobToggleButton.TextColor3 = WHITE_BRIGHT
jobToggleButton.Font = Enum.Font.GothamBold
jobToggleButton.TextSize = 13
jobToggleButton.Text = "JOB SELECTOR"
jobToggleButton.ZIndex = 15
jobToggleButton.Parent = screenGui
addCorner(jobToggleButton, 10)
addStroke(jobToggleButton, WHITE_ACCENT, 1.4, 0.25)

-- ============================================================================
-- 1B. TOP-OF-SCREEN ACTIVE JOB BAR + CLICKABLE POSITIONS DROPDOWN
-- ============================================================================
local dropdownOpen = false

local topJobButton = Instance.new("TextButton")
topJobButton.Name = "TopActiveJobBar"
topJobButton.Size = UDim2.fromOffset(390, 50)
topJobButton.Position = UDim2.new(0.5, -195, 0, 12)
topJobButton.BackgroundColor3 = WHITE_BRIGHT
topJobButton.BackgroundTransparency = 0.04
topJobButton.Text = ""
topJobButton.AutoButtonColor = false
topJobButton.ClipsDescendants = true
topJobButton.Visible = false
topJobButton.ZIndex = 20
topJobButton.Parent = screenGui
addCorner(topJobButton, 12)
addGradient(topJobButton, OBSIDIAN_TOP, OBSIDIAN_BOT, 135)
addStroke(topJobButton, WHITE_ACCENT, 1.3, 0.30)

local topAccentStrip = Instance.new("Frame")
topAccentStrip.Size = UDim2.new(0, 4, 1, -16)
topAccentStrip.Position = UDim2.fromOffset(8, 8)
topAccentStrip.BackgroundColor3 = GREEN_LIVE
topAccentStrip.BorderSizePixel = 0
topAccentStrip.ZIndex = 21
topAccentStrip.Parent = topJobButton
addCorner(topAccentStrip, 4)

local topLiveDot = Instance.new("Frame")
topLiveDot.Size = UDim2.fromOffset(7, 7)
topLiveDot.Position = UDim2.fromOffset(20, 12)
topLiveDot.BackgroundColor3 = GREEN_LIVE
topLiveDot.BorderSizePixel = 0
topLiveDot.ZIndex = 21
topLiveDot.Parent = topJobButton
addCorner(topLiveDot, 99)

local topJobNameLabel = Instance.new("TextLabel")
topJobNameLabel.Size = UDim2.new(0.55, 0, 0, 14)
topJobNameLabel.Position = UDim2.fromOffset(32, 8)
topJobNameLabel.BackgroundTransparency = 1
topJobNameLabel.TextXAlignment = Enum.TextXAlignment.Left
topJobNameLabel.TextColor3 = Color3.fromRGB(165, 172, 188)
topJobNameLabel.Font = Enum.Font.GothamBold
topJobNameLabel.TextSize = 10
topJobNameLabel.TextTruncate = Enum.TextTruncate.AtEnd
topJobNameLabel.Text = "PIZZA PLACE"
topJobNameLabel.ZIndex = 21
topJobNameLabel.Parent = topJobButton

local topJobTitleLabel = Instance.new("TextLabel")
topJobTitleLabel.Size = UDim2.new(0.55, 0, 0, 20)
topJobTitleLabel.Position = UDim2.fromOffset(20, 22)
topJobTitleLabel.BackgroundTransparency = 1
topJobTitleLabel.TextXAlignment = Enum.TextXAlignment.Left
topJobTitleLabel.TextColor3 = WHITE_BRIGHT
topJobTitleLabel.Font = Enum.Font.GothamBlack
topJobTitleLabel.TextSize = 15
topJobTitleLabel.TextTruncate = Enum.TextTruncate.AtEnd
topJobTitleLabel.Text = "Cashier"
topJobTitleLabel.ZIndex = 21
topJobTitleLabel.Parent = topJobButton

local topPayLabel = Instance.new("TextLabel")
topPayLabel.Size = UDim2.fromOffset(122, 18)
topPayLabel.Position = UDim2.new(1, -154, 0, 7)
topPayLabel.BackgroundTransparency = 1
topPayLabel.TextXAlignment = Enum.TextXAlignment.Right
topPayLabel.TextColor3 = GREEN_LIVE
topPayLabel.Font = Enum.Font.GothamBlack
topPayLabel.TextSize = 14
topPayLabel.Text = "$500 / MIN"
topPayLabel.ZIndex = 21
topPayLabel.Parent = topJobButton

local topTimerLabel = Instance.new("TextLabel")
topTimerLabel.Size = UDim2.fromOffset(122, 14)
topTimerLabel.Position = UDim2.new(1, -154, 0, 26)
topTimerLabel.BackgroundTransparency = 1
topTimerLabel.TextXAlignment = Enum.TextXAlignment.Right
topTimerLabel.TextColor3 = Color3.fromRGB(165, 172, 188)
topTimerLabel.Font = Enum.Font.GothamSemibold
topTimerLabel.TextSize = 10
topTimerLabel.Text = "Next pay: 1:00"
topTimerLabel.ZIndex = 21
topTimerLabel.Parent = topJobButton

local topChevronLabel = Instance.new("TextLabel")
topChevronLabel.Size = UDim2.fromOffset(24, 24)
topChevronLabel.Position = UDim2.new(1, -28, 0.5, -12)
topChevronLabel.BackgroundTransparency = 1
topChevronLabel.TextColor3 = WHITE_ACCENT
topChevronLabel.Font = Enum.Font.GothamBold
topChevronLabel.TextSize = 12
topChevronLabel.Text = "▼"
topChevronLabel.ZIndex = 21
topChevronLabel.Parent = topJobButton

local shiftBarTrack = Instance.new("Frame")
shiftBarTrack.Size = UDim2.new(1, 0, 0, 3)
shiftBarTrack.Position = UDim2.new(0, 0, 1, -3)
shiftBarTrack.BackgroundColor3 = Color3.fromRGB(32, 36, 48)
shiftBarTrack.BorderSizePixel = 0
shiftBarTrack.ZIndex = 22
shiftBarTrack.Parent = topJobButton

local shiftBarFill = Instance.new("Frame")
shiftBarFill.Size = UDim2.fromScale(0, 1)
shiftBarFill.BackgroundColor3 = GREEN_LIVE
shiftBarFill.BorderSizePixel = 0
shiftBarFill.ZIndex = 23
shiftBarFill.Parent = shiftBarTrack

-- Dropdown Container listing all positions in the active job
local topDropdown = Instance.new("Frame")
topDropdown.Name = "TopJobPositionsDropdown"
topDropdown.Size = UDim2.fromOffset(390, 260)
topDropdown.Position = UDim2.new(0.5, -195, 0, 68)
topDropdown.BackgroundColor3 = WHITE_BRIGHT
topDropdown.BackgroundTransparency = 0.03
topDropdown.ClipsDescendants = true
topDropdown.Visible = false
topDropdown.ZIndex = 24
topDropdown.Parent = screenGui
addCorner(topDropdown, 12)
addGradient(topDropdown, OBSIDIAN_TOP, OBSIDIAN_BOT, 135)
addStroke(topDropdown, WHITE_ACCENT, 1.2, 0.32)

local dropdownHeader = Instance.new("TextLabel")
dropdownHeader.Size = UDim2.new(1, -28, 0, 20)
dropdownHeader.Position = UDim2.fromOffset(14, 10)
dropdownHeader.BackgroundTransparency = 1
dropdownHeader.TextXAlignment = Enum.TextXAlignment.Left
dropdownHeader.TextColor3 = Color3.fromRGB(165, 172, 188)
dropdownHeader.Font = Enum.Font.GothamBold
dropdownHeader.TextSize = 10
dropdownHeader.Text = "CAREER POSITIONS  •  RANK UP EVERY MINUTE"
dropdownHeader.ZIndex = 25
dropdownHeader.Parent = topDropdown

local dropdownList = Instance.new("Frame")
dropdownList.Size = UDim2.new(1, -24, 1, -40)
dropdownList.Position = UDim2.fromOffset(12, 32)
dropdownList.BackgroundTransparency = 1
dropdownList.ZIndex = 25
dropdownList.Parent = topDropdown

local dropdownLayout = Instance.new("UIListLayout")
dropdownLayout.Padding = UDim.new(0, 6)
dropdownLayout.SortOrder = Enum.SortOrder.LayoutOrder
dropdownLayout.Parent = dropdownList

-- ============================================================================
-- 2. JOB SELECTOR MODAL (OBSIDIAN & CRISP WHITE)
-- ============================================================================
local modalBackdrop = Instance.new("TextButton")
modalBackdrop.Name = "JobBackdrop"
modalBackdrop.Size = UDim2.fromScale(1, 1)
modalBackdrop.BackgroundColor3 = Color3.fromRGB(4, 5, 8)
modalBackdrop.BackgroundTransparency = 0.42
modalBackdrop.Text = ""
modalBackdrop.AutoButtonColor = false
modalBackdrop.Visible = false
modalBackdrop.ZIndex = 30
modalBackdrop.Parent = screenGui

local modalFrame = Instance.new("Frame")
modalFrame.Name = "JobSelectorWindow"
modalFrame.Size = UDim2.fromOffset(780, 530)
modalFrame.Position = UDim2.new(0.5, -390, 0.5, -265)
modalFrame.BackgroundColor3 = WHITE_BRIGHT
modalFrame.ClipsDescendants = true
modalFrame.Active = true
modalFrame.Visible = false
modalFrame.ZIndex = 32
modalFrame.Parent = screenGui
addCorner(modalFrame, 16)
addGradient(modalFrame, OBSIDIAN_TOP, OBSIDIAN_BOT, 135)
addStroke(modalFrame, WHITE_ACCENT, 1.4, 0.28)

local topAccentLine = Instance.new("Frame")
topAccentLine.Size = UDim2.new(1, 0, 0, 2)
topAccentLine.BackgroundColor3 = WHITE_BRIGHT
topAccentLine.BorderSizePixel = 0
topAccentLine.ZIndex = 34
topAccentLine.Parent = modalFrame
addGradient(topAccentLine, Color3.fromRGB(165, 172, 186), WHITE_BRIGHT, 0)

local header = Instance.new("Frame")
header.Size = UDim2.new(1, 0, 0, 74)
header.BackgroundTransparency = 1
header.ZIndex = 33
header.Parent = modalFrame

local titleLabel = Instance.new("TextLabel")
titleLabel.Size = UDim2.new(0.65, 0, 0, 28)
titleLabel.Position = UDim2.fromOffset(24, 14)
titleLabel.BackgroundTransparency = 1
titleLabel.TextXAlignment = Enum.TextXAlignment.Left
titleLabel.Text = "JOB SELECTOR"
titleLabel.TextColor3 = WHITE_BRIGHT
titleLabel.Font = Enum.Font.GothamBlack
titleLabel.TextSize = 22
titleLabel.ZIndex = 34
titleLabel.Parent = header

local subtitleLabel = Instance.new("TextLabel")
subtitleLabel.Size = UDim2.new(0.75, 0, 0, 16)
subtitleLabel.Position = UDim2.fromOffset(24, 44)
subtitleLabel.BackgroundTransparency = 1
subtitleLabel.TextXAlignment = Enum.TextXAlignment.Left
subtitleLabel.Text = "AFK CAREERS  •  EARN EVERY MINUTE & WORK YOUR WAY UP TO MANAGER"
subtitleLabel.TextColor3 = Color3.fromRGB(162, 168, 182)
subtitleLabel.Font = Enum.Font.GothamBold
subtitleLabel.TextSize = 10
subtitleLabel.ZIndex = 34
subtitleLabel.Parent = header

local closeBtn = Instance.new("TextButton")
closeBtn.Size = UDim2.fromOffset(36, 36)
closeBtn.Position = UDim2.new(1, -54, 0, 18)
closeBtn.BackgroundColor3 = Color3.fromRGB(24, 26, 34)
closeBtn.TextColor3 = WHITE_BRIGHT
closeBtn.Font = Enum.Font.GothamBold
closeBtn.TextSize = 16
closeBtn.Text = "X"
closeBtn.ZIndex = 35
closeBtn.Parent = header
addCorner(closeBtn, 9)
addStroke(closeBtn, WHITE_ACCENT, 1, 0.45)

local headerDivider = Instance.new("Frame")
headerDivider.Size = UDim2.new(1, -48, 0, 1)
headerDivider.Position = UDim2.fromOffset(24, 72)
headerDivider.BackgroundColor3 = Color3.fromRGB(52, 56, 68)
headerDivider.BorderSizePixel = 0
headerDivider.ZIndex = 33
headerDivider.Parent = modalFrame

local jobsScroll = Instance.new("ScrollingFrame")
jobsScroll.Size = UDim2.new(1, -40, 1, -92)
jobsScroll.Position = UDim2.fromOffset(20, 82)
jobsScroll.BackgroundTransparency = 1
jobsScroll.BorderSizePixel = 0
jobsScroll.ScrollBarThickness = 5
jobsScroll.ScrollBarImageColor3 = WHITE_ACCENT
jobsScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
jobsScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
jobsScroll.ZIndex = 33
jobsScroll.Parent = modalFrame

local jobsListLayout = Instance.new("UIListLayout")
jobsListLayout.Padding = UDim.new(0, 12)
jobsListLayout.SortOrder = Enum.SortOrder.LayoutOrder
jobsListLayout.Parent = jobsScroll

local jobsPadding = Instance.new("UIPadding")
jobsPadding.PaddingTop = UDim.new(0, 4)
jobsPadding.PaddingBottom = UDim.new(0, 14)
jobsPadding.PaddingLeft = UDim.new(0, 4)
jobsPadding.PaddingRight = UDim.new(0, 6)
jobsPadding.Parent = jobsScroll

-- Forward declarations
local rebuildJobCards: () -> ()

local function rebuildTopDropdown()
	for _, child in ipairs(dropdownList:GetChildren()) do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end

	if not activeJobId then
		return
	end
	local job = JobConfig.GetJobById(activeJobId)
	if not job then
		return
	end

	local mins = jobMinutes[job.Id] or 0
	local currentRankIndex = JobConfig.GetRankInfo(job.Id, mins)
	dropdownHeader.Text = string.format("%s POSITIONS  •  %d MIN WORKED", string.upper(job.Name), mins)

	local rowHeight = 34
	local rowGap = 6
	local totalHeight = 42 + (#job.Ranks * rowHeight) + (math.max(0, #job.Ranks - 1) * rowGap) + 8
	topDropdown.Size = UDim2.fromOffset(390, totalHeight)

	for rIdx, rank in ipairs(job.Ranks) do
		local isCurrent = rIdx == currentRankIndex
		local isUnlocked = rIdx < currentRankIndex

		local row = Instance.new("Frame")
		row.LayoutOrder = rIdx
		row.Size = UDim2.new(1, 0, 0, rowHeight)
		row.BackgroundColor3 = if isCurrent then Color3.fromRGB(26, 32, 42) else Color3.fromRGB(18, 20, 27)
		row.BorderSizePixel = 0
		row.ZIndex = 26
		row.Parent = dropdownList
		addCorner(row, 8)
		addStroke(
			row,
			if isCurrent then GREEN_LIVE else WHITE_ACCENT,
			if isCurrent then 1.4 else 1,
			if isCurrent then 0.12 else 0.78
		)

		local numBadge = Instance.new("TextLabel")
		numBadge.Size = UDim2.fromOffset(22, 22)
		numBadge.Position = UDim2.fromOffset(8, 6)
		numBadge.BackgroundColor3 = if isCurrent
			then GREEN_LIVE
			elseif isUnlocked then job.AccentColor
			else Color3.fromRGB(36, 40, 52)
		numBadge.TextColor3 = if isCurrent or isUnlocked then Color3.fromRGB(12, 14, 18) else Color3.fromRGB(150, 156, 172)
		numBadge.Font = Enum.Font.GothamBlack
		numBadge.TextSize = 11
		numBadge.Text = tostring(rIdx)
		numBadge.ZIndex = 27
		numBadge.Parent = row
		addCorner(numBadge, 6)

		local posTitle = Instance.new("TextLabel")
		posTitle.Size = UDim2.new(0.46, 0, 1, 0)
		posTitle.Position = UDim2.fromOffset(38, 0)
		posTitle.BackgroundTransparency = 1
		posTitle.TextXAlignment = Enum.TextXAlignment.Left
		posTitle.TextColor3 = if isCurrent or isUnlocked then WHITE_BRIGHT else Color3.fromRGB(145, 150, 166)
		posTitle.Font = if isCurrent then Enum.Font.GothamBlack else Enum.Font.GothamBold
		posTitle.TextSize = 12
		posTitle.TextTruncate = Enum.TextTruncate.AtEnd
		posTitle.Text = rank.Title
		posTitle.ZIndex = 27
		posTitle.Parent = row

		local posPay = Instance.new("TextLabel")
		posPay.Size = UDim2.fromOffset(84, 18)
		posPay.Position = UDim2.new(1, -172, 0.5, -9)
		posPay.BackgroundTransparency = 1
		posPay.TextXAlignment = Enum.TextXAlignment.Right
		posPay.TextColor3 = if isCurrent then GREEN_LIVE else Color3.fromRGB(185, 192, 208)
		posPay.Font = Enum.Font.GothamBold
		posPay.TextSize = 11
		posPay.Text = formatCash(rank.PayPerMinute) .. "/m"
		posPay.ZIndex = 27
		posPay.Parent = row

		local statusBadge = Instance.new("TextLabel")
		statusBadge.Size = UDim2.fromOffset(76, 20)
		statusBadge.Position = UDim2.new(1, -82, 0.5, -10)
		statusBadge.Font = Enum.Font.GothamBold
		statusBadge.TextSize = 9
		statusBadge.ZIndex = 27
		statusBadge.Parent = row
		addCorner(statusBadge, 6)

		if isCurrent then
			statusBadge.BackgroundColor3 = GREEN_LIVE
			statusBadge.BackgroundTransparency = 0.80
			statusBadge.TextColor3 = GREEN_LIVE
			statusBadge.Text = "CURRENT"
		elseif isUnlocked then
			statusBadge.BackgroundColor3 = WHITE_ACCENT
			statusBadge.BackgroundTransparency = 0.86
			statusBadge.TextColor3 = WHITE_BRIGHT
			statusBadge.Text = "UNLOCKED"
		else
			local minsLeft = math.max(1, rank.MinMinutes - mins)
			statusBadge.BackgroundColor3 = Color3.fromRGB(34, 38, 50)
			statusBadge.BackgroundTransparency = 0.15
			statusBadge.TextColor3 = Color3.fromRGB(152, 158, 174)
			statusBadge.Text = string.format("IN %d MIN", minsLeft)
		end
	end
end

local function setDropdownOpen(open: boolean)
	dropdownOpen = open and activeJobId ~= nil
	topDropdown.Visible = dropdownOpen
	topChevronLabel.Text = if dropdownOpen then "▲" else "▼"
	if dropdownOpen then
		rebuildTopDropdown()
	end
end

local function updateShiftPill()
	if not activeJobId then
		topJobButton.Visible = false
		topBarVisibleRef = false
		setDropdownOpen(false)
		return
	end
	local job = JobConfig.GetJobById(activeJobId)
	if not job then
		topJobButton.Visible = false
		topBarVisibleRef = false
		setDropdownOpen(false)
		return
	end
	local mins = jobMinutes[job.Id] or 0
	local _, rank = JobConfig.GetRankInfo(job.Id, mins)
	local pay = rank and rank.PayPerMinute or 500

	topJobButton.Visible = true
	topBarVisibleRef = true
	topAccentStrip.BackgroundColor3 = job.AccentColor
	topJobNameLabel.Text = string.upper(job.Name)
	topJobTitleLabel.Text = rank and rank.Title or "Worker"
	topPayLabel.Text = formatCash(pay) .. " / MIN"
	if dropdownOpen then
		rebuildTopDropdown()
	end
end

local function applyServerState(state: any)
	if type(state) ~= "table" then
		return
	end
	activeJobId = if type(state.ActiveJobId) == "string" and state.ActiveJobId ~= "" then state.ActiveJobId else nil
	if type(state.JobMinutes) == "table" then
		jobMinutes = state.JobMinutes
	end
	if type(state.PayInterval) == "number" and state.PayInterval > 0 then
		payInterval = state.PayInterval
	end
	if activeJobId and type(state.SecondsUntilPay) == "number" then
		localNextPayAt = os.clock() + math.clamp(state.SecondsUntilPay, 0, payInterval)
	else
		localNextPayAt = 0
	end
	updateShiftPill()
	rebuildJobCards()
end

rebuildJobCards = function()
	for _, child in ipairs(jobsScroll:GetChildren()) do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end

	for index, job in ipairs(JobConfig.Jobs) do
		local isActive = activeJobId == job.Id
		local mins = jobMinutes[job.Id] or 0
		local rankIndex, currentRank, nextRank = JobConfig.GetRankInfo(job.Id, mins)
		local totalRanks = #job.Ranks
		local pay = currentRank and currentRank.PayPerMinute or 500

		local card = Instance.new("Frame")
		card.Name = "JobCard_" .. job.Id
		card.LayoutOrder = index
		card.Size = UDim2.new(1, 0, 0, 138)
		card.BackgroundColor3 = WHITE_BRIGHT
		card.ClipsDescendants = true
		card.ZIndex = 34
		card.Parent = jobsScroll
		addCorner(card, 12)
		addGradient(card, CARD_TOP, CARD_BOT, 135)
		addStroke(
			card,
			if isActive then GREEN_LIVE else WHITE_ACCENT,
			if isActive then 1.8 else 1,
			if isActive then 0.08 else 0.65
		)

		-- Left color accent bar
		local accentBar = Instance.new("Frame")
		accentBar.Size = UDim2.new(0, 4, 1, -20)
		accentBar.Position = UDim2.fromOffset(0, 10)
		accentBar.BackgroundColor3 = job.AccentColor
		accentBar.BorderSizePixel = 0
		accentBar.ZIndex = 35
		accentBar.Parent = card
		addCorner(accentBar, 4)

		-- Category Tag pill
		local tagLbl = Instance.new("TextLabel")
		tagLbl.Size = UDim2.fromOffset(62, 18)
		tagLbl.Position = UDim2.fromOffset(18, 12)
		tagLbl.BackgroundColor3 = job.AccentColor
		tagLbl.BackgroundTransparency = 0.82
		tagLbl.TextColor3 = job.AccentColor
		tagLbl.Font = Enum.Font.GothamBold
		tagLbl.TextSize = 9
		tagLbl.Text = job.Tag
		tagLbl.ZIndex = 35
		tagLbl.Parent = card
		addCorner(tagLbl, 5)

		-- Job Title
		local nameLbl = Instance.new("TextLabel")
		nameLbl.Size = UDim2.new(0.48, 0, 0, 22)
		nameLbl.Position = UDim2.fromOffset(88, 10)
		nameLbl.BackgroundTransparency = 1
		nameLbl.TextXAlignment = Enum.TextXAlignment.Left
		nameLbl.TextColor3 = WHITE_BRIGHT
		nameLbl.Font = Enum.Font.GothamBlack
		nameLbl.TextSize = 17
		nameLbl.Text = job.Name
		nameLbl.ZIndex = 35
		nameLbl.Parent = card

		-- Active Badge or Pay Badge
		local payLbl = Instance.new("TextLabel")
		payLbl.Size = UDim2.fromOffset(145, 22)
		payLbl.Position = UDim2.new(1, -162, 0, 10)
		payLbl.BackgroundTransparency = 1
		payLbl.TextXAlignment = Enum.TextXAlignment.Right
		payLbl.TextColor3 = GREEN_LIVE
		payLbl.Font = Enum.Font.GothamBlack
		payLbl.TextSize = 15
		payLbl.Text = formatCash(pay) .. " / MIN"
		payLbl.ZIndex = 35
		payLbl.Parent = card

		-- Description
		local descLbl = Instance.new("TextLabel")
		descLbl.Size = UDim2.new(1, -200, 0, 16)
		descLbl.Position = UDim2.fromOffset(18, 35)
		descLbl.BackgroundTransparency = 1
		descLbl.TextXAlignment = Enum.TextXAlignment.Left
		descLbl.TextColor3 = Color3.fromRGB(162, 168, 184)
		descLbl.Font = Enum.Font.Gotham
		descLbl.TextSize = 11
		descLbl.TextTruncate = Enum.TextTruncate.AtEnd
		descLbl.Text = job.Description
		descLbl.ZIndex = 35
		descLbl.Parent = card

		-- Current Rank + Next Rank Info
		local rankInfoText: string
		local progressFrac = 1
		if nextRank and currentRank then
			local span = math.max(1, nextRank.MinMinutes - currentRank.MinMinutes)
			local done = math.clamp(mins - currentRank.MinMinutes, 0, span)
			progressFrac = done / span
			local minsLeft = math.max(0, nextRank.MinMinutes - mins)
			rankInfoText = string.format(
				"RANK %d/%d: %s   •   %d min until %s (%s/min)",
				rankIndex,
				totalRanks,
				string.upper(currentRank.Title),
				minsLeft,
				nextRank.Title,
				formatCash(nextRank.PayPerMinute)
			)
		else
			rankInfoText = string.format(
				"MAX RANK (%d/%d): %s   •   %d total mins worked",
				rankIndex,
				totalRanks,
				string.upper(currentRank and currentRank.Title or "MANAGER"),
				mins
			)
		end

		local rankLbl = Instance.new("TextLabel")
		rankLbl.Size = UDim2.new(1, -200, 0, 16)
		rankLbl.Position = UDim2.fromOffset(18, 57)
		rankLbl.BackgroundTransparency = 1
		rankLbl.TextXAlignment = Enum.TextXAlignment.Left
		rankLbl.TextColor3 = WHITE_BRIGHT
		rankLbl.Font = Enum.Font.GothamBold
		rankLbl.TextSize = 11
		rankLbl.TextTruncate = Enum.TextTruncate.AtEnd
		rankLbl.Text = rankInfoText
		rankLbl.ZIndex = 35
		rankLbl.Parent = card

		-- Rank Progress Bar
		local progTrack = Instance.new("Frame")
		progTrack.Size = UDim2.new(1, -200, 0, 7)
		progTrack.Position = UDim2.fromOffset(18, 78)
		progTrack.BackgroundColor3 = Color3.fromRGB(34, 38, 50)
		progTrack.BorderSizePixel = 0
		progTrack.ZIndex = 35
		progTrack.Parent = card
		addCorner(progTrack, 99)

		local progFill = Instance.new("Frame")
		progFill.Size = UDim2.fromScale(math.clamp(progressFrac, 0.03, 1), 1)
		progFill.BackgroundColor3 = job.AccentColor
		progFill.BorderSizePixel = 0
		progFill.ZIndex = 36
		progFill.Parent = progTrack
		addCorner(progFill, 99)

		-- Rank Ladder Strip (Cashier -> Cook -> ... -> Manager)
		local ladderParts: { string } = {}
		for rIdx, r in ipairs(job.Ranks) do
			if rIdx == rankIndex then
				table.insert(ladderParts, "[" .. r.Title .. "]")
			else
				table.insert(ladderParts, r.Title)
			end
		end
		local ladderLbl = Instance.new("TextLabel")
		ladderLbl.Size = UDim2.new(1, -36, 0, 24)
		ladderLbl.Position = UDim2.fromOffset(18, 96)
		ladderLbl.BackgroundTransparency = 1
		ladderLbl.TextXAlignment = Enum.TextXAlignment.Left
		ladderLbl.TextWrapped = true
		ladderLbl.TextColor3 = Color3.fromRGB(132, 138, 154)
		ladderLbl.Font = Enum.Font.GothamSemibold
		ladderLbl.TextSize = 10
		ladderLbl.Text = table.concat(ladderParts, "  →  ")
		ladderLbl.ZIndex = 35
		ladderLbl.Parent = card

		-- Clock In / Clock Out Button
		local actionBtn = Instance.new("TextButton")
		actionBtn.Size = UDim2.fromOffset(146, 38)
		actionBtn.Position = UDim2.new(1, -162, 0, 44)
		actionBtn.BackgroundColor3 = if isActive then Color3.fromRGB(34, 38, 48) else Color3.fromRGB(246, 246, 250)
		actionBtn.TextColor3 = if isActive then GREEN_LIVE else Color3.fromRGB(14, 15, 20)
		actionBtn.Font = Enum.Font.GothamBlack
		actionBtn.TextSize = 12
		actionBtn.Text = if isActive then "CLOCK OUT" else "CLOCK IN"
		actionBtn.ZIndex = 36
		actionBtn.Parent = card
		addCorner(actionBtn, 9)
		if isActive then
			addStroke(actionBtn, GREEN_LIVE, 1.3, 0.25)
		end

		actionBtn.Activated:Connect(function()
			if isBusy then
				return
			end
			isBusy = true
			local targetId = if isActive then "" else job.Id
			local ok, result = pcall(function()
				return selectJobRemote:InvokeServer(targetId)
			end)
			if ok and type(result) == "table" and result.Success then
				applyServerState(result)
				if targetId ~= "" then
					modalBackdrop.Visible = false
					modalFrame.Visible = false
				end
				showToast(result.Message or "Job updated!", if targetId == "" then WHITE_ACCENT else job.AccentColor)
			else
				showToast("Could not update job right now.", Color3.fromRGB(240, 100, 100))
			end
			isBusy = false
		end)
	end
end

local function setModalOpen(open: boolean)
	modalBackdrop.Visible = open
	modalFrame.Visible = open
	if open then
		setDropdownOpen(false)
		rebuildJobCards()
	end
end

topJobButton.Activated:Connect(function()
	setDropdownOpen(not dropdownOpen)
end)

jobToggleButton.Activated:Connect(function()
	setModalOpen(not modalFrame.Visible)
end)

closeBtn.Activated:Connect(function()
	setModalOpen(false)
end)

modalBackdrop.Activated:Connect(function()
	setModalOpen(false)
end)

-- Listen for 60-second AFK paychecks & promotions from JobServer
jobPaycheckEvent.OnClientEvent:Connect(function(payload: any)
	if type(payload) ~= "table" then
		return
	end
	if type(payload.JobMinutes) == "table" then
		jobMinutes = payload.JobMinutes
	end
	localNextPayAt = os.clock() + (payload.SecondsUntilPay or payInterval)
	updateShiftPill()
	if modalFrame.Visible then
		rebuildJobCards()
	end

	local job = JobConfig.GetJobById(payload.JobId)
	local accent = if job then job.AccentColor else GREEN_LIVE
	if payload.Promoted then
		showToast(
			string.format(
				"PROMOTED! %s — %s (%s/min)  •  +%s",
				tostring(payload.JobName),
				tostring(payload.RankTitle),
				formatCash(payload.Pay or 500),
				formatCash(payload.Pay or 500)
			),
			accent
		)
	else
		showToast(
			string.format(
				"+%s PAYCHECK  •  %s (%s)",
				formatCash(payload.Pay or 500),
				tostring(payload.JobName),
				tostring(payload.RankTitle)
			),
			GREEN_LIVE
		)
	end
end)

-- Smooth 1-second countdown bar on the Top-of-Screen Job Bar
RunService.Heartbeat:Connect(function()
	if not activeJobId or not topJobButton.Visible then
		return
	end
	local remaining = math.max(0, localNextPayAt - os.clock())
	local elapsed = math.clamp(payInterval - remaining, 0, payInterval)
	local frac = if payInterval > 0 then elapsed / payInterval else 0
	shiftBarFill.Size = UDim2.fromScale(frac, 1)

	local secs = math.ceil(remaining)
	local m = math.floor(secs / 60)
	local s = secs % 60
	topTimerLabel.Text = string.format("Next pay: %d:%02d", m, s)
end)

-- Initial sync on join
task.spawn(function()
	local ok, state = pcall(function()
		return getJobDataRemote:InvokeServer()
	end)
	if ok and type(state) == "table" then
		applyServerState(state)
	end
end)
