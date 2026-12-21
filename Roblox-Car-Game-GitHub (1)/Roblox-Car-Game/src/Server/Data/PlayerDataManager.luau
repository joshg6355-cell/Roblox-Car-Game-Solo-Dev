-- Destination in Roblox Studio: ServerScriptService > ModuleScript named "PlayerDataManager"
-- Permanently saves Cash, Owned Vehicles, Paint Colors, Finishes, Wheel Colors, Wheel Styles,
-- Bodykits, and Full Stance (Front/Rear Suspension, Front/Rear Offset, Front/Rear Camber)
-- to Roblox DataStore with retries, UpdateAsync, 60s auto-save, wipe protection, and BindToClose.

local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local DealershipConfig = require(ReplicatedStorage:WaitForChild("DealershipConfig"))

local PlayerDataManager = {}

type StanceData = {
	FrontSusp: number,
	RearSusp: number,
	FrontOffset: number,
	RearOffset: number,
	FrontCamber: number,
	RearCamber: number,
}

type PlateData = {
	Text: string,
	Style: string,
	PosX: number,
	PosY: number,
	PosZ: number,
	Tilt: number,
}

type InteriorData = {
	Color: { number }?,
	Material: string,
	Ambient: string,
}

type PlayerProfile = {
	Cash: number,
	OwnedVehicles: { [string]: boolean },
	VehicleColors: { [string]: { number } },
	VehicleFinishes: { [string]: string },
	VehicleWheelColors: { [string]: { number } },
	VehicleWheelStyles: { [string]: string },
	VehicleBodykits: { [string]: string },
	VehicleStance: { [string]: StanceData },
	VehiclePlates: { [string]: PlateData },
	VehicleInteriors: { [string]: InteriorData },
	ActiveJobId: string?,
	JobMinutes: { [string]: number },
}

local playerProfiles: { [number]: PlayerProfile } = {}
local loadingPlayers: { [number]: boolean } = {}
local loadedPlayers: { [number]: boolean } = {}
local loadFailedPlayers: { [number]: boolean } = {}
local savingPlayers: { [number]: boolean } = {}
local initialized = false

local dataStore: DataStore? = nil

if DealershipConfig.EnableDataStore then
	local ok, store = pcall(function()
		return DataStoreService:GetDataStore(DealershipConfig.DataStoreName)
	end)
	if ok and store then
		dataStore = store
	else
		warn("[Dealership] DataStore unavailable — publish the game & enable Game Settings > Security > Enable Studio Access to API Services.")
	end
end

local MAX_RETRIES = 3
local AUTO_SAVE_INTERVAL = 60

local function countOwned(owned: { [string]: boolean }): number
	local n = 0
	for _, v in pairs(owned) do
		if v == true then
			n += 1
		end
	end
	return n
end

local function createLeaderstats(player: Player, startingCash: number): IntValue
	local leaderstats = player:FindFirstChild("leaderstats")
	if not leaderstats then
		leaderstats = Instance.new("Folder")
		leaderstats.Name = "leaderstats"
		leaderstats.Parent = player
	end

	local cashValue = leaderstats:FindFirstChild("Cash") :: IntValue?
	if not cashValue then
		cashValue = Instance.new("IntValue")
		cashValue.Name = "Cash"
		cashValue.Parent = leaderstats
	end

	cashValue.Value = startingCash

	-- Also keep profile.Cash synced if any external script (jobs, driving pay, admin) updates leaderstats.Cash!
	if not cashValue:GetAttribute("DealershipSynced") then
		cashValue:SetAttribute("DealershipSynced", true)
		cashValue.Changed:Connect(function(newVal)
			local profile = playerProfiles[player.UserId]
			if profile and loadedPlayers[player.UserId] then
				profile.Cash = math.max(0, math.floor(newVal))
			end
		end)
	end

	return cashValue
end

local function serializeProfile(profile: PlayerProfile)
	return {
		Version = 2,
		SavedAt = os.time(),
		Cash = profile.Cash,
		OwnedVehicles = profile.OwnedVehicles,
		VehicleColors = profile.VehicleColors,
		VehicleFinishes = profile.VehicleFinishes,
		VehicleWheelColors = profile.VehicleWheelColors,
		VehicleWheelStyles = profile.VehicleWheelStyles,
		VehicleBodykits = profile.VehicleBodykits,
		VehicleStance = profile.VehicleStance,
		VehiclePlates = profile.VehiclePlates,
		VehicleInteriors = profile.VehicleInteriors,
		JobMinutes = profile.JobMinutes,
	}
end

function PlayerDataManager.WaitForPlayerData(player: Player, timeout: number?): boolean
	local maxWait = timeout or 10
	local elapsed = 0
	while player.Parent and not loadedPlayers[player.UserId] and elapsed < maxWait do
		elapsed += task.wait(0.05)
	end
	return loadedPlayers[player.UserId] == true
end

function PlayerDataManager.LoadPlayer(player: Player)
	local userId = player.UserId
	if loadedPlayers[userId] or loadingPlayers[userId] then
		return
	end
	loadingPlayers[userId] = true

	local profile: PlayerProfile = {
		Cash = DealershipConfig.StartingCash,
		OwnedVehicles = {},
		VehicleColors = {},
		VehicleFinishes = {},
		VehicleWheelColors = {},
		VehicleWheelStyles = {},
		VehicleBodykits = {},
		VehicleStance = {},
		VehiclePlates = {},
		VehicleInteriors = {},
		ActiveJobId = nil,
		JobMinutes = {},
	}

	local key = "Player_" .. tostring(userId)

	if dataStore then
		local ok = false
		local saved: any = nil
		for attempt = 1, MAX_RETRIES do
			ok, saved = pcall(function()
				return (dataStore :: DataStore):GetAsync(key)
			end)
			if ok then
				break
			end
			warn(string.format("[Dealership] Load attempt %d/%d failed for %s: %s", attempt, MAX_RETRIES, player.Name, tostring(saved)))
			if attempt < MAX_RETRIES then
				task.wait(attempt * 1.0)
			end
		end

		if ok and type(saved) == "table" then
			if type(saved.Cash) == "number" then
				profile.Cash = math.max(0, math.floor(saved.Cash))
			end
			if type(saved.OwnedVehicles) == "table" then
				for vehicleId, owned in pairs(saved.OwnedVehicles) do
					if owned == true then
						profile.OwnedVehicles[tostring(vehicleId)] = true
					end
				end
			end
			if type(saved.VehicleColors) == "table" then
				for vehicleId, rgb in pairs(saved.VehicleColors) do
					if type(rgb) == "table" and type(rgb[1]) == "number" and type(rgb[2]) == "number" and type(rgb[3]) == "number" then
						profile.VehicleColors[tostring(vehicleId)] = { rgb[1], rgb[2], rgb[3] }
					end
				end
			end
			if type(saved.VehicleFinishes) == "table" then
				for vehicleId, finish in pairs(saved.VehicleFinishes) do
					if finish == "Gloss" or finish == "Metallic" or finish == "Matte" then
						profile.VehicleFinishes[tostring(vehicleId)] = finish
					end
				end
			end
			if type(saved.VehicleWheelColors) == "table" then
				for vehicleId, rgb in pairs(saved.VehicleWheelColors) do
					if type(rgb) == "table" and type(rgb[1]) == "number" and type(rgb[2]) == "number" and type(rgb[3]) == "number" then
						profile.VehicleWheelColors[tostring(vehicleId)] = { rgb[1], rgb[2], rgb[3] }
					end
				end
			end
			if type(saved.VehicleWheelStyles) == "table" then
				for vehicleId, styleId in pairs(saved.VehicleWheelStyles) do
					if type(styleId) == "string" then
						profile.VehicleWheelStyles[tostring(vehicleId)] = styleId
					end
				end
			end
			if type(saved.VehicleBodykits) == "table" then
				for vehicleId, kitId in pairs(saved.VehicleBodykits) do
					if type(kitId) == "string" then
						profile.VehicleBodykits[tostring(vehicleId)] = kitId
					end
				end
			end
			if type(saved.VehicleStance) == "table" then
				for vehicleId, st in pairs(saved.VehicleStance) do
					if type(st) == "table" then
						profile.VehicleStance[tostring(vehicleId)] = {
							FrontSusp = if type(st.FrontSusp) == "number" then st.FrontSusp else 0,
							RearSusp = if type(st.RearSusp) == "number" then st.RearSusp else 0,
							FrontOffset = if type(st.FrontOffset) == "number" then st.FrontOffset else 0,
							RearOffset = if type(st.RearOffset) == "number" then st.RearOffset else 0,
							FrontCamber = if type(st.FrontCamber) == "number" then st.FrontCamber else 0,
							RearCamber = if type(st.RearCamber) == "number" then st.RearCamber else 0,
						}
					end
				end
			end
			local plateCount = 0
			if type(saved.VehiclePlates) == "table" then
				for vehicleId, pl in pairs(saved.VehiclePlates) do
					if type(pl) == "table" then
						profile.VehiclePlates[tostring(vehicleId)] = {
							Text = DealershipConfig.SanitizePlateText(pl.Text),
							Style = if type(pl.Style) == "string" then pl.Style else "ClassicWhite",
							PosX = if type(pl.PosX) == "number" then pl.PosX else 0,
							PosY = if type(pl.PosY) == "number" then pl.PosY else 0,
							PosZ = if type(pl.PosZ) == "number" then pl.PosZ else 0,
							Tilt = if type(pl.Tilt) == "number" then pl.Tilt else 0,
						}
						plateCount += 1
					end
				end
			end
			if type(saved.VehicleInteriors) == "table" then
				for vehicleId, intr in pairs(saved.VehicleInteriors) do
					if type(intr) == "table" then
						local col: { number }? = nil
						if
							type(intr.Color) == "table"
							and type(intr.Color[1]) == "number"
							and type(intr.Color[2]) == "number"
							and type(intr.Color[3]) == "number"
						then
							col = { intr.Color[1], intr.Color[2], intr.Color[3] }
						end
						profile.VehicleInteriors[tostring(vehicleId)] = {
							Color = col,
							Material = if type(intr.Material) == "string" then intr.Material else "Leather",
							Ambient = if type(intr.Ambient) == "string" then intr.Ambient else "Off",
						}
					end
				end
			end
			if type(saved.JobMinutes) == "table" then
				for jobId, mins in pairs(saved.JobMinutes) do
					if type(mins) == "number" and mins >= 0 then
						profile.JobMinutes[tostring(jobId)] = math.floor(mins)
					end
				end
			end
			print(string.format(
				"[Dealership] Loaded saved data for %s ($%d, %d cars, %d plates)",
				player.Name,
				profile.Cash,
				countOwned(profile.OwnedVehicles),
				plateCount
			))
		elseif ok then
			print(string.format("[Dealership] Created new profile for %s ($%d)", player.Name, profile.Cash))
		else
			-- Protect existing DataStore record from being overwritten with defaults on temporary outage
			loadFailedPlayers[userId] = true
			warn(string.format(
				"[Dealership] Could not load DataStore for %s (saves paused this session to protect your data). In Studio, enable Game Settings > Security > Enable Studio Access to API Services.",
				player.Name
			))
		end
	end

	playerProfiles[userId] = profile
	loadedPlayers[userId] = true
	loadingPlayers[userId] = nil

	if player.Parent then
		createLeaderstats(player, profile.Cash)
	end
end

function PlayerDataManager.SavePlayer(player: Player): boolean
	local userId = player.UserId
	local profile = playerProfiles[userId]
	if not profile or not dataStore or not loadedPlayers[userId] then
		return false
	end
	if loadFailedPlayers[userId] then
		return false
	end

	-- Wait briefly if another save for this player is already running
	local waited = 0
	while savingPlayers[userId] and waited < 5 do
		waited += task.wait(0.1)
	end
	if savingPlayers[userId] then
		return false
	end

	-- Sync latest Cash from leaderstats just in case an external script changed it
	local leaderstats = player:FindFirstChild("leaderstats")
	local cashValue = leaderstats and leaderstats:FindFirstChild("Cash")
	if cashValue and cashValue:IsA("IntValue") then
		profile.Cash = math.max(0, math.floor(cashValue.Value))
	end

	savingPlayers[userId] = true
	local key = "Player_" .. tostring(userId)
	local payload = serializeProfile(profile)

	local ok = false
	local err: any = nil
	for attempt = 1, MAX_RETRIES do
		ok, err = pcall(function()
			(dataStore :: DataStore):UpdateAsync(key, function()
				return payload
			end)
		end)
		if ok then
			break
		end
		warn(string.format("[Dealership] Save attempt %d/%d failed for %s: %s", attempt, MAX_RETRIES, player.Name, tostring(err)))
		if attempt < MAX_RETRIES then
			task.wait(attempt * 1.0)
		end
	end

	savingPlayers[userId] = nil

	if ok then
		print(string.format("[Dealership] Saved data for %s ($%d, %d cars)", player.Name, profile.Cash, countOwned(profile.OwnedVehicles)))
		return true
	end
	return false
end

function PlayerDataManager.RemovePlayer(player: Player)
	local userId = player.UserId
	PlayerDataManager.SavePlayer(player)
	playerProfiles[userId] = nil
	loadedPlayers[userId] = nil
	loadingPlayers[userId] = nil
	loadFailedPlayers[userId] = nil
end

function PlayerDataManager.GetCash(player: Player): number
	local profile = playerProfiles[player.UserId]
	return profile and profile.Cash or 0
end

function PlayerDataManager.AddCash(player: Player, amount: number): number
	local profile = playerProfiles[player.UserId]
	if not profile then
		return 0
	end

	profile.Cash = math.max(0, profile.Cash + math.floor(amount))
	local leaderstats = player:FindFirstChild("leaderstats")
	local cashValue = leaderstats and leaderstats:FindFirstChild("Cash")
	if cashValue and cashValue:IsA("IntValue") then
		cashValue.Value = profile.Cash
	end
	return profile.Cash
end

function PlayerDataManager.OwnsVehicle(player: Player, vehicleId: string): boolean
	local profile = playerProfiles[player.UserId]
	return profile ~= nil and profile.OwnedVehicles[vehicleId] == true
end

function PlayerDataManager.GrantVehicle(player: Player, vehicleId: string)
	local profile = playerProfiles[player.UserId]
	if profile then
		profile.OwnedVehicles[vehicleId] = true
	end
end

function PlayerDataManager.RemoveVehicle(player: Player, vehicleId: string)
	local profile = playerProfiles[player.UserId]
	if profile then
		profile.OwnedVehicles[vehicleId] = nil
		profile.VehicleColors[vehicleId] = nil
		profile.VehicleFinishes[vehicleId] = nil
		profile.VehicleWheelColors[vehicleId] = nil
		profile.VehicleWheelStyles[vehicleId] = nil
		profile.VehicleBodykits[vehicleId] = nil
		profile.VehicleStance[vehicleId] = nil
		profile.VehiclePlates[vehicleId] = nil
		profile.VehicleInteriors[vehicleId] = nil
	end
end

function PlayerDataManager.SetVehicleInterior(
	player: Player,
	vehicleId: string,
	interiorColor: Color3?,
	materialId: string?,
	ambientId: string?
)
	local profile = playerProfiles[player.UserId]
	if profile then
		local col: { number }? = nil
		if typeof(interiorColor) == "Color3" then
			col = {
				math.clamp(math.round(interiorColor.R * 255), 0, 255),
				math.clamp(math.round(interiorColor.G * 255), 0, 255),
				math.clamp(math.round(interiorColor.B * 255), 0, 255),
			}
		end
		profile.VehicleInteriors[vehicleId] = {
			Color = col,
			Material = DealershipConfig.GetInteriorMaterialById(materialId).Id,
			Ambient = DealershipConfig.GetAmbientLightById(ambientId).Id,
		}
	end
end

function PlayerDataManager.GetVehicleInterior(player: Player, vehicleId: string): { Color: Color3?, Material: string, Ambient: string }
	local profile = playerProfiles[player.UserId]
	local intr = profile and profile.VehicleInteriors[vehicleId]
	if intr then
		local c: Color3? = nil
		if type(intr.Color) == "table" and type(intr.Color[1]) == "number" then
			c = Color3.fromRGB(intr.Color[1], intr.Color[2], intr.Color[3])
		end
		return {
			Color = c,
			Material = intr.Material or "Leather",
			Ambient = intr.Ambient or "Off",
		}
	end
	return { Color = nil, Material = "Leather", Ambient = "Off" }
end

function PlayerDataManager.SetVehiclePlate(
	player: Player,
	vehicleId: string,
	plateText: string,
	plateStyle: string,
	posX: number?,
	posY: number?,
	posZ: number?,
	tilt: number?
)
	local profile = playerProfiles[player.UserId]
	if profile then
		profile.VehiclePlates[vehicleId] = {
			Text = DealershipConfig.SanitizePlateText(plateText),
			Style = DealershipConfig.GetLicensePlateStyleById(plateStyle).Id,
			PosX = math.clamp(if type(posX) == "number" then posX else 0, -2.5, 2.5),
			PosY = math.clamp(if type(posY) == "number" then posY else 0, -1.5, 1.5),
			PosZ = math.clamp(if type(posZ) == "number" then posZ else 0, -1.2, 1.2),
			Tilt = math.clamp(if type(tilt) == "number" then tilt else 0, -35, 35),
		}
	end
end

function PlayerDataManager.GetVehiclePlate(player: Player, vehicleId: string): PlateData
	local profile = playerProfiles[player.UserId]
	local pl = profile and profile.VehiclePlates[vehicleId]
	if pl then
		return pl
	end
	return { Text = "", Style = "ClassicWhite", PosX = 0, PosY = 0, PosZ = 0, Tilt = 0 }
end

function PlayerDataManager.SetVehicleStance(
	player: Player,
	vehicleId: string,
	frontSusp: number,
	rearSusp: number,
	frontOffset: number,
	rearOffset: number,
	frontCamber: number,
	rearCamber: number
)
	local profile = playerProfiles[player.UserId]
	if profile then
		local limits = DealershipConfig.StanceLimits
		profile.VehicleStance[vehicleId] = {
			FrontSusp = math.clamp(frontSusp, limits.SuspensionMin, limits.SuspensionMax),
			RearSusp = math.clamp(rearSusp, limits.SuspensionMin, limits.SuspensionMax),
			FrontOffset = math.clamp(frontOffset, limits.OffsetMin, limits.OffsetMax),
			RearOffset = math.clamp(rearOffset, limits.OffsetMin, limits.OffsetMax),
			FrontCamber = math.clamp(frontCamber, limits.CamberMin, limits.CamberMax),
			RearCamber = math.clamp(rearCamber, limits.CamberMin, limits.CamberMax),
		}
	end
end

function PlayerDataManager.GetVehicleStance(player: Player, vehicleId: string): StanceData
	local profile = playerProfiles[player.UserId]
	local st = profile and profile.VehicleStance[vehicleId]
	if st then
		return st
	end
	return { FrontSusp = 0, RearSusp = 0, FrontOffset = 0, RearOffset = 0, FrontCamber = 0, RearCamber = 0 }
end

function PlayerDataManager.SetVehicleWheelColor(player: Player, vehicleId: string, color: Color3)
	local profile = playerProfiles[player.UserId]
	if profile then
		profile.VehicleWheelColors[vehicleId] = {
			math.clamp(math.round(color.R * 255), 0, 255),
			math.clamp(math.round(color.G * 255), 0, 255),
			math.clamp(math.round(color.B * 255), 0, 255),
		}
	end
end

function PlayerDataManager.GetVehicleWheelColor(player: Player, vehicleId: string): Color3?
	local profile = playerProfiles[player.UserId]
	local rgb = profile and profile.VehicleWheelColors[vehicleId]
	if rgb and #rgb == 3 then
		return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
	end
	return nil
end

function PlayerDataManager.SetVehicleWheelStyle(player: Player, vehicleId: string, styleId: string)
	local profile = playerProfiles[player.UserId]
	if profile then
		profile.VehicleWheelStyles[vehicleId] = styleId
	end
end

function PlayerDataManager.GetVehicleWheelStyle(player: Player, vehicleId: string): string?
	local profile = playerProfiles[player.UserId]
	return profile and profile.VehicleWheelStyles[vehicleId] or nil
end

function PlayerDataManager.SetVehicleBodykit(player: Player, vehicleId: string, bodykitId: string)
	local profile = playerProfiles[player.UserId]
	if profile then
		profile.VehicleBodykits[vehicleId] = bodykitId
	end
end

function PlayerDataManager.GetVehicleBodykit(player: Player, vehicleId: string): string?
	local profile = playerProfiles[player.UserId]
	return profile and profile.VehicleBodykits[vehicleId] or nil
end

function PlayerDataManager.SetVehicleFinish(player: Player, vehicleId: string, finish: string)
	local profile = playerProfiles[player.UserId]
	if profile and (finish == "Gloss" or finish == "Metallic" or finish == "Matte") then
		profile.VehicleFinishes[vehicleId] = finish
	end
end

function PlayerDataManager.GetVehicleFinish(player: Player, vehicleId: string): string?
	local profile = playerProfiles[player.UserId]
	return profile and profile.VehicleFinishes[vehicleId] or nil
end

function PlayerDataManager.GetAllVehicleFinishes(player: Player): { [string]: string }
	local profile = playerProfiles[player.UserId]
	local copy = {}
	if not profile then
		return copy
	end
	for vehicleId, finish in pairs(profile.VehicleFinishes) do
		copy[vehicleId] = finish
	end
	return copy
end

function PlayerDataManager.SetVehicleColor(player: Player, vehicleId: string, color: Color3)
	local profile = playerProfiles[player.UserId]
	if profile then
		profile.VehicleColors[vehicleId] = {
			math.clamp(math.round(color.R * 255), 0, 255),
			math.clamp(math.round(color.G * 255), 0, 255),
			math.clamp(math.round(color.B * 255), 0, 255),
		}
	end
end

function PlayerDataManager.GetVehicleColor(player: Player, vehicleId: string): Color3?
	local profile = playerProfiles[player.UserId]
	local rgb = profile and profile.VehicleColors[vehicleId]
	if rgb and #rgb == 3 then
		return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
	end
	return nil
end

function PlayerDataManager.GetAllVehicleColors(player: Player): { [string]: { number } }
	local profile = playerProfiles[player.UserId]
	local copy = {}
	if not profile then
		return copy
	end
	for vehicleId, rgb in pairs(profile.VehicleColors) do
		copy[vehicleId] = { rgb[1], rgb[2], rgb[3] }
	end
	return copy
end

function PlayerDataManager.GetOwnedVehicleList(player: Player): { string }
	local profile = playerProfiles[player.UserId]
	local list = {}
	if not profile then
		return list
	end
	for vehicleId, owned in pairs(profile.OwnedVehicles) do
		if owned then
			table.insert(list, vehicleId)
		end
	end
	return list
end

function PlayerDataManager.GetActiveJob(player: Player): string?
	local profile = playerProfiles[player.UserId]
	return profile and profile.ActiveJobId or nil
end

function PlayerDataManager.SetActiveJob(player: Player, jobId: string?)
	local profile = playerProfiles[player.UserId]
	if profile then
		profile.ActiveJobId = if type(jobId) == "string" and jobId ~= "" then jobId else nil
	end
end

function PlayerDataManager.GetJobMinutes(player: Player, jobId: string): number
	local profile = playerProfiles[player.UserId]
	if not profile then
		return 0
	end
	return profile.JobMinutes[jobId] or 0
end

function PlayerDataManager.GetAllJobMinutes(player: Player): { [string]: number }
	local profile = playerProfiles[player.UserId]
	local copy: { [string]: number } = {}
	if profile then
		for k, v in pairs(profile.JobMinutes) do
			copy[k] = v
		end
	end
	return copy
end

function PlayerDataManager.AddJobMinute(player: Player, jobId: string, amount: number?): number
	local profile = playerProfiles[player.UserId]
	if not profile then
		return 0
	end
	local delta = math.max(1, math.floor(amount or 1))
	local nextVal = (profile.JobMinutes[jobId] or 0) + delta
	profile.JobMinutes[jobId] = nextVal
	return nextVal
end

function PlayerDataManager.Init()
	if initialized then
		return
	end
	initialized = true

	Players.PlayerAdded:Connect(function(player)
		PlayerDataManager.LoadPlayer(player)
	end)

	Players.PlayerRemoving:Connect(function(player)
		PlayerDataManager.RemovePlayer(player)
	end)

	-- Handle players who joined before this script finished initializing
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(PlayerDataManager.LoadPlayer, player)
	end

	-- Periodic background auto-save every 60 seconds so progress is never lost
	task.spawn(function()
		while true do
			task.wait(AUTO_SAVE_INTERVAL)
			for _, player in ipairs(Players:GetPlayers()) do
				if player.Parent and loadedPlayers[player.UserId] then
					task.spawn(PlayerDataManager.SavePlayer, player)
				end
			end
		end
	end)

	-- Save all players safely in parallel before server shutdown or Studio Stop
	game:BindToClose(function()
		local playersList = Players:GetPlayers()
		local remaining = #playersList
		for _, player in ipairs(playersList) do
			task.spawn(function()
				PlayerDataManager.SavePlayer(player)
				remaining -= 1
			end)
		end

		local waited = 0
		while remaining > 0 and waited < 25 do
			waited += task.wait(0.1)
		end

		-- Give Studio a brief moment for any in-flight PlayerRemoving saves to complete
		if RunService:IsStudio() then
			local studioWait = 0
			while next(savingPlayers) ~= nil and studioWait < 5 do
				studioWait += task.wait(0.1)
			end
		end
	end)
end

return PlayerDataManager
