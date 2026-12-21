--!strict
--[[
	============================================================================
	JG MOTORSPORTS — MAIN MENU SERVER
	============================================================================
	Destination in Roblox Studio:
	  ServerScriptService > Script named "MainMenuServer"

	Handles the PLAY button cleanly without breaking existing scripts,
	PlayerDataManager, DealershipServer, JobServer, or vehicles.
	============================================================================
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

-- Create RemoteEvent folder cleanly
local remotesFolder = ReplicatedStorage:FindFirstChild("MainMenuRemotes")
if not remotesFolder then
	remotesFolder = Instance.new("Folder")
	remotesFolder.Name = "MainMenuRemotes"
	remotesFolder.Parent = ReplicatedStorage
end

local playGameRemote = remotesFolder:FindFirstChild("PlayGame") :: RemoteEvent?
if not playGameRemote then
	local ev = Instance.new("RemoteEvent")
	ev.Name = "PlayGame"
	ev.Parent = remotesFolder
	playGameRemote = ev
end

-- Find a safe spawn CFrame (prefers SpawnLocation, then near DealershipKiosk, then origin)
local function getSafeSpawnCFrame(): CFrame
	local spawnLoc = Workspace:FindFirstChildWhichIsA("SpawnLocation", true)
	if spawnLoc then
		return spawnLoc.CFrame + Vector3.new(0, 4, 0)
	end

	local kiosk = Workspace:FindFirstChild("DealershipKiosk", true)
	if kiosk and kiosk:IsA("BasePart") then
		return CFrame.new(kiosk.Position + Vector3.new(0, 4, 14), kiosk.Position)
	end

	return CFrame.new(0, 6, 0)
end

-- When the player clicks PLAY on the Main Menu
(playGameRemote :: RemoteEvent).OnServerEvent:Connect(function(player: Player)
	if not player or not player.Parent then
		return
	end

	-- Ensure the player has a live character (works whether CharacterAutoLoads is true or false)
	local character = player.Character
	if not character or not character.Parent then
		player:LoadCharacter()
		character = player.Character or player.CharacterAdded:Wait()
	end

	if not character then
		return
	end

	local hrp = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character:FindFirstChildOfClass("Humanoid")

	if hrp then
		hrp.Anchored = false
		-- Only move the player if they are fallen/stuck far away; otherwise keep their natural spawn
		if hrp.Position.Y < -20 then
			hrp.CFrame = getSafeSpawnCFrame()
		end
	end

	if humanoid then
		humanoid.WalkSpeed = if humanoid.WalkSpeed <= 0 then 16 else humanoid.WalkSpeed
		humanoid.JumpPower = if humanoid.JumpPower <= 0 then 50 else humanoid.JumpPower
	end
end)
