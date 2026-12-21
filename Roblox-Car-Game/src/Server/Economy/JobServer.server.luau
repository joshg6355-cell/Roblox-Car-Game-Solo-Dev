-- Destination in Roblox Studio: ServerScriptService > Script named "JobServer"

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local JobConfig = require(ReplicatedStorage:WaitForChild("JobConfig"))
local PlayerDataManager = require(ServerScriptService:WaitForChild("PlayerDataManager"))

PlayerDataManager.Init()

-- Create JobRemotes folder in ReplicatedStorage
local remotesFolder = ReplicatedStorage:FindFirstChild("JobRemotes")
if not remotesFolder then
	remotesFolder = Instance.new("Folder")
	remotesFolder.Name = "JobRemotes"
	remotesFolder.Parent = ReplicatedStorage
end

local function ensureRemote(className: string, name: string): Instance
	local existing = remotesFolder:FindFirstChild(name)
	if existing and existing.ClassName == className then
		return existing
	end
	if existing then
		existing:Destroy()
	end
	local r = Instance.new(className)
	r.Name = name
	r.Parent = remotesFolder
	return r
end

local getJobDataRemote = ensureRemote("RemoteFunction", "GetJobData") :: RemoteFunction
local selectJobRemote = ensureRemote("RemoteFunction", "SelectJob") :: RemoteFunction
local jobPaycheckEvent = ensureRemote("RemoteEvent", "JobPaycheckEvent") :: RemoteEvent

local PAY_INTERVAL = JobConfig.PayIntervalSeconds or 60
local nextPayAt: { [number]: number } = {}

local function findJobTeleportPart(partName: string): BasePart?
	if type(partName) ~= "string" or partName == "" then
		return nil
	end
	local found = Workspace:FindFirstChild(partName, true)
	if not found then
		return nil
	end
	if found:IsA("BasePart") then
		return found
	elseif found:IsA("Model") then
		return found.PrimaryPart or found:FindFirstChildWhichIsA("BasePart", true)
	end
	return nil
end

local function teleportPlayerToJob(player: Player, job: any): boolean
	local partName = job and job.TeleportPartName
	local targetPart = findJobTeleportPart(partName)
	if not targetPart then
		print(string.format("[Jobs] Tip: Add a Part named '%s' in Workspace to teleport players there.", tostring(partName)))
		return false
	end

	local character = player.Character
	if not character then
		return false
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	local hum = character:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") then
		return false
	end

	-- Stand the player up cleanly if they are sitting in a car or chair
	if hum and hum.SeatPart then
		hum.Sit = false
		task.wait(0.08)
	end

	local liftY = (targetPart.Size.Y * 0.5) + 3.2
	local destCF = targetPart.CFrame + Vector3.new(0, liftY, 0)
	character:PivotTo(destCF)
	pcall(function()
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
	end)
	return true
end

local function buildStateForPlayer(player: Player)
	local activeJobId = PlayerDataManager.GetActiveJob(player)
	if activeJobId and not JobConfig.GetJobById(activeJobId) then
		activeJobId = nil
		PlayerDataManager.SetActiveJob(player, nil)
	end

	local remaining = 0
	if activeJobId then
		if not nextPayAt[player.UserId] then
			nextPayAt[player.UserId] = os.clock() + PAY_INTERVAL
		end
		remaining = math.max(0, math.ceil(nextPayAt[player.UserId] - os.clock()))
	end

	return {
		ActiveJobId = activeJobId,
		JobMinutes = PlayerDataManager.GetAllJobMinutes(player),
		SecondsUntilPay = remaining,
		PayInterval = PAY_INTERVAL,
	}
end

getJobDataRemote.OnServerInvoke = function(player: Player)
	PlayerDataManager.WaitForPlayerData(player, 10)
	return buildStateForPlayer(player)
end

selectJobRemote.OnServerInvoke = function(player: Player, jobId: any)
	PlayerDataManager.WaitForPlayerData(player, 10)

	if jobId == nil or jobId == "" then
		PlayerDataManager.SetActiveJob(player, nil)
		nextPayAt[player.UserId] = nil
		task.spawn(function()
			PlayerDataManager.SavePlayer(player)
		end)
		local state = buildStateForPlayer(player)
		state.Success = true
		state.Message = "Clocked out of your job."
		return state
	end

	if type(jobId) ~= "string" then
		return { Success = false, Message = "Invalid job selection." }
	end

	local job = JobConfig.GetJobById(jobId)
	if not job then
		return { Success = false, Message = "Job not found." }
	end

	local currentActive = PlayerDataManager.GetActiveJob(player)
	if currentActive ~= job.Id then
		PlayerDataManager.SetActiveJob(player, job.Id)
		nextPayAt[player.UserId] = os.clock() + PAY_INTERVAL
		task.spawn(function()
			PlayerDataManager.SavePlayer(player)
		end)
	elseif not nextPayAt[player.UserId] then
		nextPayAt[player.UserId] = os.clock() + PAY_INTERVAL
	end

	-- Teleport the player to this job's Spawn Part in Workspace (if placed)
	teleportPlayerToJob(player, job)

	local mins = PlayerDataManager.GetJobMinutes(player, job.Id)
	local _, rank = JobConfig.GetRankInfo(job.Id, mins)
	local state = buildStateForPlayer(player)
	state.Success = true
	state.Message = string.format(
		"Clocked in: %s — %s ($%d/min)",
		job.Name,
		rank and rank.Title or "Worker",
		rank and rank.PayPerMinute or 500
	)
	return state
end

Players.PlayerRemoving:Connect(function(player: Player)
	PlayerDataManager.SetActiveJob(player, nil)
	nextPayAt[player.UserId] = nil
end)

-- AFK Paycheck & Rank Progression Loop (pays every 60 seconds)
task.spawn(function()
	while true do
		task.wait(1)
		local now = os.clock()

		for _, player in ipairs(Players:GetPlayers()) do
			local userId = player.UserId
			local activeJobId = PlayerDataManager.GetActiveJob(player)
			if not activeJobId then
				nextPayAt[userId] = nil
				continue
			end

			local job = JobConfig.GetJobById(activeJobId)
			if not job then
				nextPayAt[userId] = nil
				continue
			end

			local dueAt = nextPayAt[userId]
			if not dueAt then
				nextPayAt[userId] = now + PAY_INTERVAL
				continue
			end

			if now >= dueAt then
				nextPayAt[userId] = now + PAY_INTERVAL

				local prevMinutes = PlayerDataManager.GetJobMinutes(player, job.Id)
				local prevRankIndex, prevRank = JobConfig.GetRankInfo(job.Id, prevMinutes)

				local newMinutes = PlayerDataManager.AddJobMinute(player, job.Id, 1)
				local newRankIndex, newRank = JobConfig.GetRankInfo(job.Id, newMinutes)

				local payAmount = if newRank then newRank.PayPerMinute elseif prevRank then prevRank.PayPerMinute else 500
				local promoted = newRankIndex > prevRankIndex

				PlayerDataManager.AddCash(player, payAmount)

				-- Save progress in the background every paycheck so rank & cash persist
				task.spawn(function()
					PlayerDataManager.SavePlayer(player)
				end)

				jobPaycheckEvent:FireClient(player, {
					JobId = job.Id,
					JobName = job.Name,
					Pay = payAmount,
					RankIndex = newRankIndex,
					RankTitle = newRank and newRank.Title or "Worker",
					Promoted = promoted,
					NewMinutes = newMinutes,
					JobMinutes = PlayerDataManager.GetAllJobMinutes(player),
					SecondsUntilPay = PAY_INTERVAL,
				})
			end
		end
	end
end)
