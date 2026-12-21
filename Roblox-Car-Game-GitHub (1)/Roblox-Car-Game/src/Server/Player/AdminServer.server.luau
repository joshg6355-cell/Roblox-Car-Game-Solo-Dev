-- Destination in Roblox Studio: ServerScriptService > Script named "AdminServer"
--[[
	============================================================================
	JG MOTORSPORTS — ADMIN SERVER (authority)
	============================================================================
	Owns every permission decision. The client panel only asks; this script
	answers after checking the caller's rank, so a modified client can never grant
	itself cash, cars or access.

	Remotes (ReplicatedStorage > AdminRemotes):
	  AdminCheck    RemoteFunction  () -> { Rank, CanUse = {feature:boolean} }
	  AdminAction   RemoteFunction  (action, payload) -> ok, message, state?
	  AdminEvent    RemoteEvent     server -> admin clients when state changes
	  AdminAnnounce RemoteEvent     server -> everyone, broadcast banner

	Access grants persist to a DataStore key so chosen people keep access after
	you leave the server.
	============================================================================
]]

local DataStoreService = game:GetService("DataStoreService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AdminConfig = require(ReplicatedStorage:WaitForChild("AdminConfig"))
local DealershipConfig = require(ReplicatedStorage:WaitForChild("DealershipConfig"))
local PlayerDataManager = require(script.Parent:WaitForChild("PlayerDataManager"))

-- ============================================================================
-- REMOTES
-- ============================================================================
local remotesFolder = ReplicatedStorage:FindFirstChild("AdminRemotes")
if not remotesFolder then
	remotesFolder = Instance.new("Folder")
	remotesFolder.Name = "AdminRemotes"
	remotesFolder.Parent = ReplicatedStorage
end

local function ensureRemote(className: string, name: string): Instance
	local existing = remotesFolder:FindFirstChild(name)
	if existing and existing:IsA(className) then
		return existing
	end
	local remote = Instance.new(className)
	remote.Name = name
	remote.Parent = remotesFolder
	return remote
end

local checkRemote = ensureRemote("RemoteFunction", "AdminCheck") :: RemoteFunction
local actionRemote = ensureRemote("RemoteFunction", "AdminAction") :: RemoteFunction
local adminEvent = ensureRemote("RemoteEvent", "AdminEvent") :: RemoteEvent
local announceRemote = ensureRemote("RemoteEvent", "AdminAnnounce") :: RemoteEvent

-- ============================================================================
-- ACCESS STORE (grants survive restarts)
-- ============================================================================
type AccessEntry = {
	Rank: string,
	Name: string,
	GrantedAt: number?,
	GrantedBy: string?,
}

local accessStore: DataStore? = nil
if DealershipConfig.EnableDataStore then
	local ok, store = pcall(function()
		return DataStoreService:GetDataStore(DealershipConfig.DataStoreName .. "_AdminAccess_v1")
	end)
	if ok and store then
		accessStore = store
	else
		warn("[Admin] Access DataStore unavailable — grants will only last for this server session.")
	end
end

local accessByUserId: { [number]: AccessEntry } = {}
local accessLoaded = false

local function loadAccess()
	if not accessStore then
		accessLoaded = true
		return
	end
	local ok, saved = pcall(function()
		return (accessStore :: DataStore):GetAsync("Grants")
	end)
	if ok and type(saved) == "table" then
		local count = 0
		for userId, entry in pairs(saved) do
			local id = tonumber(userId)
			if id and type(entry) == "table" and AdminConfig.RankLevels[entry.Rank] then
				-- Owner is determined by identity, never by a stored grant
				if entry.Rank ~= "Owner" then
					accessByUserId[id] = {
						Rank = entry.Rank,
						Name = tostring(entry.Name or ("User" .. id)),
						GrantedAt = tonumber(entry.GrantedAt),
						GrantedBy = entry.GrantedBy and tostring(entry.GrantedBy) or nil,
					}
					count += 1
				end
			end
		end
		print(string.format("[Admin] Loaded %d access grant(s).", count))
	end
	accessLoaded = true
end

local function saveAccess()
	if not accessStore then
		return
	end
	local payload = {}
	for userId, entry in pairs(accessByUserId) do
		payload[tostring(userId)] = entry
	end
	task.spawn(function()
		local ok, err = pcall(function()
			(accessStore :: DataStore):SetAsync("Grants", payload)
		end)
		if not ok then
			warn("[Admin] Could not save access grants: " .. tostring(err))
		end
	end)
end

task.spawn(loadAccess)

-- ============================================================================
-- RANK RESOLUTION
-- ============================================================================
local function isConfiguredOwner(player: Player): boolean
	if table.find(AdminConfig.OwnerUserIds, player.UserId) then
		return true
	end
	local lowerName = string.lower(player.Name)
	for _, name in ipairs(AdminConfig.OwnerNames) do
		if string.lower(name) == lowerName then
			return true
		end
	end
	if game.CreatorType == Enum.CreatorType.User and game.CreatorId == player.UserId then
		return true
	end
	if AdminConfig.StudioFullAccess and RunService:IsStudio() then
		return true
	end
	return false
end

local function rankOf(player: Player): string?
	if isConfiguredOwner(player) then
		return "Owner"
	end
	local entry = accessByUserId[player.UserId]
	if entry and AdminConfig.RankLevels[entry.Rank] then
		return entry.Rank
	end
	return nil
end

local function publishRank(player: Player)
	player:SetAttribute("JGAdminRank", rankOf(player) or "")
end

local function canUse(player: Player, feature: string): boolean
	return AdminConfig.rankAllows(rankOf(player), feature)
end

-- A lower rank may never act on an equal or higher rank
local function canActOn(caller: Player, target: Player): boolean
	local callerLevel = AdminConfig.rankLevel(rankOf(caller))
	local targetRank = rankOf(target)
	if not targetRank then
		return true
	end
	return callerLevel > AdminConfig.rankLevel(targetRank)
end

local function describeCaller(caller: Player): string
	return string.format("%s (%d)", caller.Name, caller.UserId)
end

-- ============================================================================
-- RATE LIMIT (a spammy or broken client cannot hammer the server)
-- ============================================================================
local actionLog: { [number]: { number } } = {}
local ACTION_WINDOW = 10
local ACTION_LIMIT = 40

local function withinRateLimit(player: Player): boolean
	local now = os.clock()
	local log = actionLog[player.UserId]
	if not log then
		log = {}
		actionLog[player.UserId] = log
	end
	local kept = {}
	for _, stamp in ipairs(log) do
		if now - stamp < ACTION_WINDOW then
			table.insert(kept, stamp)
		end
	end
	if #kept >= ACTION_LIMIT then
		actionLog[player.UserId] = kept
		return false
	end
	table.insert(kept, now)
	actionLog[player.UserId] = kept
	return true
end

-- ============================================================================
-- HELPERS
-- ============================================================================
local function catalogList()
	local list = {}
	for _, vehicle in ipairs(DealershipConfig.GetVehicleCatalog()) do
		table.insert(list, {
			Id = vehicle.Id,
			Name = vehicle.Name,
			Brand = vehicle.Brand or "",
			Price = vehicle.Price or 0,
		})
	end
	return list
end

local function catalogIndex(): { [string]: boolean }
	local index = {}
	for _, vehicle in ipairs(DealershipConfig.GetVehicleCatalog()) do
		index[vehicle.Id] = true
	end
	return index
end

-- The client sends a UserId, never a Player object
local function resolveTarget(userId: any): (Player?, string?)
	userId = tonumber(userId)
	if not userId then
		return nil, "Pick a target first."
	end
	local target = Players:GetPlayerByUserId(userId)
	if not target then
		return nil, "That player left the server."
	end
	return target, nil
end

local function humanoidOf(player: Player): Humanoid?
	local character = player.Character
	if not character then
		return nil
	end
	return character:FindFirstChildOfClass("Humanoid")
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	if not character then
		return nil
	end
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local invisibleBackup: { [Model]: { [Instance]: number } } = {}

local function setInvisible(target: Player, state: boolean): (boolean, string)
	local character = target.Character
	if not character then
		return false, target.Name .. " has no character right now."
	end

	if state then
		if invisibleBackup[character] then
			return true, target.Name .. " is already invisible."
		end
		local backup: { [Instance]: number } = {}
		for _, descendant in ipairs(character:GetDescendants()) do
			if descendant:IsA("BasePart") then
				backup[descendant] = descendant.Transparency
				descendant.Transparency = 1
			elseif descendant:IsA("Decal") or descendant:IsA("Texture") then
				backup[descendant] = descendant.Transparency
				descendant.Transparency = 1
			end
		end
		invisibleBackup[character] = backup
		return true, target.Name .. " is now invisible."
	end

	local backup = invisibleBackup[character]
	if not backup then
		return true, target.Name .. " is already visible."
	end
	for instance, transparency in pairs(backup) do
		if instance.Parent then
			pcall(function()
				(instance :: any).Transparency = transparency
			end)
		end
	end
	invisibleBackup[character] = nil
	return true, target.Name .. " is visible again."
end

local function restoreVisibility(character: Model)
	local backup = invisibleBackup[character]
	if not backup then
		return
	end
	for instance, transparency in pairs(backup) do
		if instance.Parent then
			pcall(function()
				(instance :: any).Transparency = transparency
			end)
		end
	end
	invisibleBackup[character] = nil
end

local function teleportPlayer(mover: Player, destination: Player): (boolean, string)
	local moverRoot = rootOf(mover)
	local destinationRoot = rootOf(destination)
	if not moverRoot then
		return false, mover.Name .. " has no character right now."
	end
	if not destinationRoot then
		return false, destination.Name .. " has no character right now."
	end
	moverRoot.CFrame = destinationRoot.CFrame * CFrame.new(0, 0, 4)
	return true, "Teleported " .. mover.Name .. " to " .. destination.Name .. "."
end

-- ============================================================================
-- STATE
-- ============================================================================
local function buildState(): { [string]: any }
	local playerList = {}
	for _, other in ipairs(Players:GetPlayers()) do
		table.insert(playerList, {
			UserId = other.UserId,
			Name = other.Name,
			Rank = rankOf(other) or "",
			Cash = PlayerDataManager.GetCash(other),
			Owned = PlayerDataManager.GetOwnedVehicleList(other),
		})
	end
	table.sort(playerList, function(a, b)
		return string.lower(a.Name) < string.lower(b.Name)
	end)

	local accessList = {}
	for userId, entry in pairs(accessByUserId) do
		table.insert(accessList, {
			UserId = userId,
			Name = entry.Name,
			Rank = entry.Rank,
			GrantedAt = entry.GrantedAt,
		})
	end
	table.sort(accessList, function(a, b)
		return string.lower(a.Name) < string.lower(b.Name)
	end)

	return {
		Players = playerList,
		Catalog = catalogList(),
		Access = accessList,
		AccessSaved = accessStore ~= nil,
	}
end

local function pushState()
	for _, other in ipairs(Players:GetPlayers()) do
		if rankOf(other) then
			adminEvent:FireClient(other, "StateChanged")
		end
	end
end

-- ============================================================================
-- ACTIONS
-- ============================================================================
type ActionResult = { Ok: boolean, Message: string, State: any? }

local function fail(message: string): ActionResult
	return { Ok = false, Message = message }
end

local function pass(message: string, extra: any?): ActionResult
	return { Ok = true, Message = message, State = extra }
end

local handlers: { [string]: (Player, any) -> ActionResult } = {}

function handlers.GetState(caller: Player): ActionResult
	return pass("", buildState())
end

-- ---- MONEY ----------------------------------------------------------------
local function moneyAction(caller: Player, payload: any, mode: string): ActionResult
	local target, err = resolveTarget(payload.Target)
	if not target then
		return fail(err or "Pick a target.")
	end

	local amount = math.floor(tonumber(payload.Amount) or 0)
	if amount < 0 or amount > AdminConfig.MaxCash then
		return fail("Amount must be between 0 and " .. string.format("%d", AdminConfig.MaxCash) .. ".")
	end

	local current = PlayerDataManager.GetCash(target)
	local balance
	if mode == "Set" then
		balance = PlayerDataManager.AddCash(target, amount - current)
	else
		balance = PlayerDataManager.AddCash(target, amount)
	end

	local message = if mode == "Set"
		then string.format("%s's balance set to $%d.", target.Name, balance)
		else string.format("Gave $%d to %s — balance $%d.", amount, target.Name, balance)
	print(string.format("[Admin] %s -> %s cash (now $%d)", describeCaller(caller), target.Name, balance))
	return pass(message)
end

handlers.GiveCash = function(caller, payload)
	return moneyAction(caller, payload, "Add")
end

handlers.SetCash = function(caller, payload)
	return moneyAction(caller, payload, "Set")
end

-- ---- GARAGE ---------------------------------------------------------------
function handlers.GrantVehicle(caller: Player, payload: any): ActionResult
	local target, err = resolveTarget(payload.Target)
	if not target then
		return fail(err or "Pick a target.")
	end
	if not catalogIndex()[payload.VehicleId] then
		return fail("Unknown vehicle.")
	end
	PlayerDataManager.GrantVehicle(target, payload.VehicleId)
	print(string.format("[Admin] %s granted %s to %s", describeCaller(caller), payload.VehicleId, target.Name))
	return pass(string.format("Granted %s to %s.", tostring(payload.VehicleName or payload.VehicleId), target.Name))
end

function handlers.RemoveVehicle(caller: Player, payload: any): ActionResult
	local target, err = resolveTarget(payload.Target)
	if not target then
		return fail(err or "Pick a target.")
	end
	if not catalogIndex()[payload.VehicleId] then
		return fail("Unknown vehicle.")
	end
	if not PlayerDataManager.OwnsVehicle(target, payload.VehicleId) then
		return fail(target.Name .. " does not own that car.")
	end
	PlayerDataManager.RemoveVehicle(target, payload.VehicleId)
	return pass(string.format("Removed %s from %s.", tostring(payload.VehicleName or payload.VehicleId), target.Name))
end

function handlers.GrantAllVehicles(caller: Player, payload: any): ActionResult
	local target, err = resolveTarget(payload.Target)
	if not target then
		return fail(err or "Pick a target.")
	end
	local count = 0
	for _, vehicle in ipairs(DealershipConfig.GetVehicleCatalog()) do
		if not PlayerDataManager.OwnsVehicle(target, vehicle.Id) then
			PlayerDataManager.GrantVehicle(target, vehicle.Id)
			count += 1
		end
	end
	print(string.format("[Admin] %s unlocked %d car(s) for %s", describeCaller(caller), count, target.Name))
	if count == 0 then
		return pass(target.Name .. " already owns the whole catalog.")
	end
	return pass(string.format("Unlocked %d car(s) for %s.", count, target.Name))
end

-- ---- PLAYER TOOLS ---------------------------------------------------------
function handlers.SetWalkSpeed(caller: Player, payload: any): ActionResult
	local target, err = resolveTarget(payload.Target)
	if not target then
		return fail(err or "Pick a target.")
	end
	local humanoid = humanoidOf(target)
	if not humanoid then
		return fail(target.Name .. " has no character right now.")
	end
	local speed = math.clamp(math.floor(tonumber(payload.Speed) or 16), 8, 500)
	humanoid.WalkSpeed = speed
	return pass(string.format("%s walk speed set to %d.", target.Name, speed))
end

function handlers.Heal(caller: Player, payload: any): ActionResult
	local target, err = resolveTarget(payload.Target)
	if not target then
		return fail(err or "Pick a target.")
	end
	local humanoid = humanoidOf(target)
	if not humanoid then
		return fail(target.Name .. " has no character right now.")
	end
	humanoid.Health = humanoid.MaxHealth
	return pass(target.Name .. " healed to full.")
end

function handlers.SetInvisible(caller: Player, payload: any): ActionResult
	local target, err = resolveTarget(payload.Target)
	if not target then
		return fail(err or "Pick a target.")
	end
	local ok, message = setInvisible(target, payload.Value == true)
	return ok and pass(message) or fail(message)
end

function handlers.TeleportTo(caller: Player, payload: any): ActionResult
	local target, err = resolveTarget(payload.Target)
	if not target then
		return fail(err or "Pick a target.")
	end
	if target == caller then
		return fail("You are already where you are.")
	end
	local ok, message = teleportPlayer(caller, target)
	return ok and pass(message) or fail(message)
end

function handlers.BringPlayer(caller: Player, payload: any): ActionResult
	local target, err = resolveTarget(payload.Target)
	if not target then
		return fail(err or "Pick a target.")
	end
	if target == caller then
		return fail("Bringing yourself does nothing.")
	end
	local ok, message = teleportPlayer(target, caller)
	return ok and pass(message) or fail(message)
end

function handlers.Kick(caller: Player, payload: any): ActionResult
	local target, err = resolveTarget(payload.Target)
	if not target then
		return fail(err or "Pick a target.")
	end
	if target == caller then
		return fail("You cannot kick yourself.")
	end
	if not canActOn(caller, target) then
		return fail("You cannot kick someone at your rank or above.")
	end
	local reason = tostring(payload.Reason or "Removed by an administrator.")
	print(string.format("[Admin] %s kicked %s (%s)", describeCaller(caller), target.Name, reason))
	target:Kick(reason)
	return pass(target.Name .. " was removed from the server.")
end

-- ---- ACCESS (Owner only) --------------------------------------------------
function handlers.GrantAccess(caller: Player, payload: any): ActionResult
	if not accessLoaded then
		return fail("Access list is still loading — try again in a second.")
	end
	local rank = tostring(payload.Rank or "")
	if rank ~= "Admin" and rank ~= "Mod" then
		return fail("Choose Admin or Mod.")
	end

	local userId = tonumber(payload.UserId)
	local name = tostring(payload.Name or "")
	if not userId and name ~= "" then
		local online = nil
		for _, other in ipairs(Players:GetPlayers()) do
			if string.lower(other.Name) == string.lower(name) or string.lower(other.DisplayName) == string.lower(name) then
				online = other
				break
			end
		end
		if online then
			userId = online.UserId
		else
			local ok, resolved = pcall(function()
				return Players:GetUserIdFromNameAsync(name)
			end)
			if ok and tonumber(resolved) then
				userId = tonumber(resolved)
			end
		end
	end
	if not userId then
		return fail("Could not find that user. Try their exact username or UserId.")
	end
	if userId == caller.UserId and isConfiguredOwner(caller) then
		return fail("You are already the Owner.")
	end

	local displayName = name
	local player = Players:GetPlayerByUserId(userId)
	if player then
		displayName = player.Name
		if rankOf(player) == "Owner" then
			return fail(player.Name .. " is already an Owner.")
		end
	end
	local existing = accessByUserId[userId]
	if existing then
		displayName = existing.Name
	end
	if displayName == "" then
		local ok, fetched = pcall(function()
			return Players:GetNameFromUserIdAsync(userId)
		end)
		displayName = if ok and fetched then tostring(fetched) else ("User" .. userId)
	end

	accessByUserId[userId] = {
		Rank = rank,
		Name = displayName,
		GrantedAt = os.time(),
		GrantedBy = caller.Name,
	}
	saveAccess()

	if player then
		publishRank(player)
	end
	pushState()
	print(string.format("[Admin] %s granted %s access to %s (%d)", describeCaller(caller), rank, displayName, userId))
	return pass(string.format("%s now has %s access.", displayName, rank))
end

function handlers.RevokeAccess(caller: Player, payload: any): ActionResult
	local userId = tonumber(payload.UserId)
	if not userId or not accessByUserId[userId] then
		return fail("That person has no grant.")
	end
	local name = accessByUserId[userId].Name
	accessByUserId[userId] = nil
	saveAccess()

	local player = Players:GetPlayerByUserId(userId)
	if player then
		publishRank(player)
		-- Close their panel immediately if it is open
		adminEvent:FireClient(player, "AccessRevoked")
	end
	pushState()
	print(string.format("[Admin] %s revoked access for %s", describeCaller(caller), name))
	return pass(name .. "'s access was removed.")
end

-- ---- SERVER ---------------------------------------------------------------
local lastAnnounce = 0

function handlers.Announce(caller: Player, payload: any): ActionResult
	local message = tostring(payload.Message or "")
	message = string.gsub(message, "%s+", " ")
	if #message < 2 then
		return fail("Type a message first.")
	end
	if #message > 140 then
		message = string.sub(message, 1, 140)
	end
	if os.clock() - lastAnnounce < 3 then
		return fail("Give the last announcement a moment.")
	end
	lastAnnounce = os.clock()
	announceRemote:FireAllClients(message, caller.Name)
	print(string.format("[Admin] Announcement from %s: %s", describeCaller(caller), message))
	return pass("Announcement sent.")
end

function handlers.SetClock(caller: Player, payload: any): ActionResult
	local clock = tonumber(payload.ClockTime)
	if not clock then
		return fail("Pick a time of day.")
	end
	clock = math.clamp(clock, 0, 24)
	Lighting.ClockTime = clock
	return pass(string.format("Time of day set to %.1f.", clock))
end

-- ============================================================================
-- GUARDS
-- ============================================================================
local function featureFor(action: string): string
	if action == "GiveCash" or action == "SetCash" then
		return "Money"
	elseif action == "GrantVehicle" or action == "RemoveVehicle" or action == "GrantAllVehicles" then
		return "Garage"
	elseif action == "Kick" then
		return "Player"
	elseif action == "GrantAccess" or action == "RevokeAccess" then
		return "Access"
	elseif action == "Announce" or action == "SetClock" then
		return "Server"
	end
	return "Player"
end

actionRemote.OnServerInvoke = function(caller: Player, action: any, payload: any): ActionResult
	if type(action) ~= "string" or not handlers[action] then
		return fail("Unknown action.")
	end
	-- Reading state is fine for any admin; everything else is a real action
	if action ~= "GetState" then
		local feature = featureFor(action)
		if not canUse(caller, feature) then
			return fail("Your rank cannot use " .. feature .. ".")
		end
		if not withinRateLimit(caller) then
			return fail("Slow down — too many actions.")
		end
	end
	payload = if type(payload) == "table" then payload else {}

	local ok, result = pcall(handlers[action], caller, payload)
	if not ok then
		warn("[Admin] Action " .. action .. " failed: " .. tostring(result))
		return fail("Something went wrong. Check the server Output.")
	end
	return result
end

checkRemote.OnServerInvoke = function(caller: Player)
	local rank = rankOf(caller)
	if not rank then
		return { Rank = "", CanUse = {} }
	end
	if not accessLoaded then
		-- Let the panel wait for grants rather than flashing "no access"
		local waited = 0
		while not accessLoaded and waited < 3 do
			waited += task.wait(0.1)
		end
		rank = rankOf(caller)
		if not rank then
			return { Rank = "", CanUse = {} }
		end
	end
	local canUseTable = {}
	for feature in pairs(AdminConfig.Features) do
		canUseTable[feature] = AdminConfig.rankAllows(rank, feature)
	end
	return { Rank = rank, CanUse = canUseTable, RankLabel = AdminConfig.rankLabel(rank) }
end

-- ============================================================================
-- LIFECYCLE
-- ============================================================================
local function onPlayerAdded(player: Player)
	task.spawn(function()
		local waited = 0
		while not accessLoaded and waited < 5 do
			waited += task.wait(0.1)
		end
		publishRank(player)

		local entry = accessByUserId[player.UserId]
		if entry then
			-- Keep the stored name current when the person renames
			if entry.Name ~= player.Name and rankOf(player) ~= "Owner" then
				entry.Name = player.Name
				saveAccess()
			end
			if rankOf(player) then
				adminEvent:FireClient(player, "StateChanged")
			end
		end
	end)
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(function(player)
	restoreVisibility(player.Character)
	actionLog[player.UserId] = nil
end)

for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, player)
end

print("[Admin] Ready — owner-only panel on " .. tostring(AdminConfig.PanelKey))
