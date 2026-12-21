-- Destination in Roblox Studio: ServerScriptService > Script named "DealershipServer"

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local DealershipConfig = require(ReplicatedStorage:WaitForChild("DealershipConfig"))
local PlayerDataManager = require(script.Parent:WaitForChild("PlayerDataManager"))

PlayerDataManager.Init()

-- Create RemoteEvents & RemoteFunctions folder in ReplicatedStorage
local remotesFolder = ReplicatedStorage:FindFirstChild("DealershipRemotes")
if not remotesFolder then
	remotesFolder = Instance.new("Folder")
	remotesFolder.Name = "DealershipRemotes"
	remotesFolder.Parent = ReplicatedStorage
end

local function ensureRemote(className: string, name: string)
	local existing = remotesFolder:FindFirstChild(name)
	if existing and existing:IsA(className) then
		return existing
	end
	local remote = Instance.new(className)
	remote.Name = name
	remote.Parent = remotesFolder
	return remote
end

local getPlayerDataRemote = ensureRemote("RemoteFunction", "GetPlayerData") :: RemoteFunction
local buyVehicleRemote = ensureRemote("RemoteFunction", "BuyVehicle") :: RemoteFunction
local sellVehicleRemote = ensureRemote("RemoteFunction", "SellVehicle") :: RemoteFunction
local spawnVehicleRemote = ensureRemote("RemoteFunction", "SpawnVehicle") :: RemoteFunction
local despawnVehicleRemote = ensureRemote("RemoteFunction", "DespawnVehicle") :: RemoteFunction
local openDealershipEvent = ensureRemote("RemoteEvent", "OpenDealership") :: RemoteEvent

-- Track each player's currently spawned vehicle so they can only have 1 active car at a time
local activeVehicles: { [number]: Model } = {}

-- Track spawn cooldowns to prevent remote spam
local spawnCooldowns: { [number]: number } = {}
local SPAWN_COOLDOWN_SECONDS = 2

local function despawnPlayerVehicle(player: Player)
	local current = activeVehicles[player.UserId]
	if current and current.Parent then
		current:Destroy()
	end
	activeVehicles[player.UserId] = nil
end

-- Builds a simple drivable fallback car if ServerStorage > Vehicles > [ModelName] doesn't exist yet
local function createFallbackVehicle(vehicleData): Model
	local model = Instance.new("Model")
	model.Name = vehicleData.ModelName

	local body = Instance.new("Part")
	body.Name = "Body"
	body.Size = Vector3.new(6, 1.8, 12)
	body.Color = vehicleData.Color
	body.Material = Enum.Material.SmoothPlastic
	body.TopSurface = Enum.SurfaceType.Smooth
	body.BottomSurface = Enum.SurfaceType.Smooth
	body.Parent = model

	local cabin = Instance.new("Part")
	cabin.Name = "Cabin"
	cabin.Size = Vector3.new(5.2, 2, 5.5)
	cabin.Color = Color3.fromRGB(30, 41, 59)
	cabin.Material = Enum.Material.Glass
	cabin.Transparency = 0.35
	cabin.CFrame = body.CFrame * CFrame.new(0, 1.8, 0.5)
	cabin.Parent = model

	local cabinWeld = Instance.new("WeldConstraint")
	cabinWeld.Part0 = body
	cabinWeld.Part1 = cabin
	cabinWeld.Parent = cabin

	local seat = Instance.new("VehicleSeat")
	seat.Name = "DriveSeat"
	seat.Size = Vector3.new(2, 1, 2)
	seat.Color = Color3.fromRGB(20, 20, 20)
	seat.MaxSpeed = vehicleData.TopSpeed
	seat.Torque = vehicleData.Torque
	seat.TurnSpeed = 1.4
	seat.CFrame = body.CFrame * CFrame.new(0, 1.2, 0.2)
	seat.Parent = model

	local seatWeld = Instance.new("WeldConstraint")
	seatWeld.Part0 = body
	seatWeld.Part1 = seat
	seatWeld.Parent = seat

	-- Create 4 motorized hinge wheels
	local wheelOffsets = {
		{ Name = "FrontLeft", Offset = Vector3.new(-3.4, -0.7, -3.6), IsLeft = true },
		{ Name = "FrontRight", Offset = Vector3.new(3.4, -0.7, -3.6), IsLeft = false },
		{ Name = "RearLeft", Offset = Vector3.new(-3.4, -0.7, 3.6), IsLeft = true },
		{ Name = "RearRight", Offset = Vector3.new(3.4, -0.7, 3.6), IsLeft = false },
	}

	for _, info in ipairs(wheelOffsets) do
		local wheel = Instance.new("Part")
		wheel.Name = info.Name
		wheel.Shape = Enum.PartType.Cylinder
		wheel.Size = Vector3.new(1.2, 2.6, 2.6)
		wheel.Color = Color3.fromRGB(24, 24, 27)
		wheel.Material = Enum.Material.Rubber
		wheel.CustomPhysicalProperties = PhysicalProperties.new(0.8, 1.2, 0.1, 1, 1)
		wheel.CFrame = body.CFrame * CFrame.new(info.Offset) * CFrame.Angles(0, 0, math.rad(90))
		wheel.Parent = model

		local bodyAtt = Instance.new("Attachment")
		bodyAtt.Position = info.Offset
		bodyAtt.Axis = Vector3.new(1, 0, 0)
		bodyAtt.Parent = body

		local wheelAtt = Instance.new("Attachment")
		wheelAtt.Axis = Vector3.new(0, 1, 0)
		wheelAtt.Parent = wheel

		local hinge = Instance.new("HingeConstraint")
		hinge.Attachment0 = bodyAtt
		hinge.Attachment1 = wheelAtt
		hinge.ActuatorType = Enum.ActuatorType.Motor
		hinge.MotorMaxTorque = 15000
		hinge:SetAttribute("IsLeft", info.IsLeft)
		hinge.Parent = wheel
	end

	-- Drive the hinge motors from VehicleSeat.ThrottleFloat and SteerFloat
	local function updateWheelMotors()
		local baseSpeed = -seat.ThrottleFloat * (vehicleData.TopSpeed * 0.85)
		local turnOffset = seat.SteerFloat * 24
		for _, desc in ipairs(model:GetDescendants()) do
			if desc:IsA("HingeConstraint") then
				local isLeft = desc:GetAttribute("IsLeft") == true
				if isLeft then
					desc.AngularVelocity = baseSpeed - turnOffset
				else
					desc.AngularVelocity = baseSpeed + turnOffset
				end
			end
		end
	end

	seat:GetPropertyChangedSignal("ThrottleFloat"):Connect(updateWheelMotors)
	seat:GetPropertyChangedSignal("SteerFloat"):Connect(updateWheelMotors)

	model.PrimaryPart = body
	return model
end

-- ============================================================================
-- SPAWN PLACEMENT
-- A car model's Pivot is NOT its centre (A-Chassis pivots usually sit at the
-- origin). Placing the pivot on the ground buries the car, and an unanchored
-- car then falls straight through a thin road. So we place by BOUNDING BOX and
-- raycast the real ground underneath instead of assuming a height.
-- ============================================================================

local SPAWN_GROUND_CLEARANCE = 0.6
local SPAWN_MAX_DROP = 400
local SPAWN_MIN_LIFT = 3

-- Returns the Y of the first SOLID surface under a position, or nil if there is none.
-- RespectCanCollide = true matters: a decorative, non-collidable underlay lower down
-- would otherwise "catch" the ray and we would park the car inside the real floor.
local function findGroundHeight(position: Vector3, ignore: { Instance }?): number?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.IgnoreWater = true
	params.RespectCanCollide = true
	params.FilterDescendantsInstances = ignore or {}

	local origin = position + Vector3.new(0, SPAWN_MAX_DROP * 0.5, 0)
	local result = Workspace:Raycast(origin, Vector3.new(0, -SPAWN_MAX_DROP, 0), params)
	if result then
		return result.Position.Y
	end
	return nil
end

-- Highest solid ground under the car's whole footprint, not just its centre point.
-- A car half over a curb then lands on the curb instead of sinking into the road.
local function sampleGroundY(model: Model, position: Vector3, ignore: { Instance }): number?
	local pivot = model:GetPivot()
	local _, bboxSize = model:GetBoundingBox()

	local right = Vector3.new(pivot.RightVector.X, 0, pivot.RightVector.Z)
	right = if right.Magnitude < 1e-3 then Vector3.new(1, 0, 0) else right.Unit
	local forward = Vector3.new(pivot.LookVector.X, 0, pivot.LookVector.Z)
	forward = if forward.Magnitude < 1e-3 then Vector3.new(0, 0, -1) else forward.Unit

	local halfX = math.clamp(bboxSize.X * 0.45, 1, 12)
	local halfZ = math.clamp(bboxSize.Z * 0.45, 1, 24)

	local highest: number? = nil
	for _, offset in ipairs({
		Vector3.zero,
		right * halfX,
		-right * halfX,
		forward * halfZ,
		-forward * halfZ,
	}) do
		local y = findGroundHeight(position + offset, ignore)
		if y and (not highest or y > highest) then
			highest = y
		end
	end
	return highest
end

-- Places the model so its LOWEST point sits just above the real ground.
-- Keeps the model's existing yaw, and returns the final CFrame.
local function placeModelOnGround(model: Model, position: Vector3, ignore: { Instance }?): CFrame
	local bboxCF, bboxSize = model:GetBoundingBox()
	local pivot = model:GetPivot()

	-- Where is the bottom of the car, relative to the pivot?
	local pivotToBottom = pivot.Y - (bboxCF.Position.Y - bboxSize.Y * 0.5)

	local filters = ignore or { model }
	local groundY = sampleGroundY(model, position, filters)
	local bottomY = if groundY then groundY + SPAWN_GROUND_CLEARANCE else position.Y + SPAWN_MIN_LIFT

	local targetPivotPosition = Vector3.new(position.X, bottomY + pivotToBottom, position.Z)
	local flatCF = CFrame.new(targetPivotPosition) * (pivot - pivot.Position)
	model:PivotTo(flatCF)
	return flatCF
end

-- One non-collidable car cannot rest on the road at all, so it will always fall.
-- Ensure at least the main chassis can collide (A-Chassis keeps wheels non-solid).
local function ensureCarIsSolid(model: Model)
	local hasCollidable = false
	local largest: BasePart? = nil
	local largestVolume = -1

	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") and desc.Transparency < 0.95 then
			if desc.CanCollide then
				hasCollidable = true
			end
			local volume = desc.Size.X * desc.Size.Y * desc.Size.Z
			if volume > largestVolume then
				largestVolume = volume
				largest = desc
			end
		end
	end

	if hasCollidable or not largest then
		return
	end

	largest.CanCollide = true
	warn(string.format(
		"[Dealership] '%s' had no collidable parts, so it would fall through the world. "
			.. "Enabled collision on its largest part ('%s').",
		model.Name,
		largest.Name
	))
end

local function carBottomY(model: Model): number?
	local bboxCF, bboxSize = model:GetBoundingBox()
	if bboxSize.Y <= 0 then
		return nil
	end
	return bboxCF.Position.Y - bboxSize.Y * 0.5
end

-- Clear leftover speed so a freshly spawned car settles calmly instead of launching
local function stabilizeAssembly(model: Model)
	local primary = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart")
	if not primary then
		return
	end
	pcall(function()
		primary.AssemblyLinearVelocity = Vector3.zero
		primary.AssemblyAngularVelocity = Vector3.zero
	end)
end

-- Watches the first couple of seconds after spawn. Physics can still drop a car that
-- spawned through a seam, a missed ray, or a part with collision off, so if the car
-- ends up under the surface we put it back on top and stop its fall.
local function watchForFalls(player: Player, model: Model, targetPosition: Vector3, ignore: { Instance })
	local fallbackGround = sampleGroundY(model, targetPosition, ignore)

	task.spawn(function()
		for _, delay in ipairs({ 0.5, 1.0, 1.5 }) do
			task.wait(delay)
			if not model.Parent or not model:IsDescendantOf(Workspace) then
				return
			end

			local bottom = carBottomY(model)
			if not bottom then
				return
			end

			local groundY = findGroundHeight(
				Vector3.new(model:GetPivot().Position.X, targetPosition.Y, model:GetPivot().Position.Z),
				ignore
			) or fallbackGround

			if not groundY then
				return
			end

			-- Fell out of the world (no floor at all) or sank under the road surface
			local fellOut = bottom < groundY - 40
			local sunk = bottom < groundY - 0.5
			if not (fellOut or sunk) then
				continue
			end

			local primary = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart")
			if primary then
				pcall(function()
					primary:SetNetworkOwner(nil)
				end)
			end

			local pivot = model:GetPivot()
			local lift = (groundY + SPAWN_GROUND_CLEARANCE) - bottom
			model:PivotTo(pivot + Vector3.new(0, lift, 0))
			stabilizeAssembly(model)

			if primary then
				task.delay(0.15, function()
					pcall(function()
						primary:SetNetworkOwner(player)
					end)
				end)
			end

			warn(string.format(
				"[Dealership] '%s' slipped %.1f studs below the ground — lifted it back on top. "
					.. "Check that the road under it has CanCollide on.",
				model.Name,
				groundY - bottom
			))
		end
	end)
end

-- Clone visual-only copies of custom models from ServerStorage > Vehicles into ReplicatedStorage > VehiclePreviews
-- so the Dealership UI can render real 3D previews in ViewportFrames without exposing server scripts.
local function publishVehiclePreviews()
	local previewsFolder = ReplicatedStorage:FindFirstChild("VehiclePreviews")
	if not previewsFolder then
		previewsFolder = Instance.new("Folder")
		previewsFolder.Name = "VehiclePreviews"
		previewsFolder.Parent = ReplicatedStorage
	end
	-- Only clear previews WE generated. Anything you place in VehiclePreviews yourself
	-- is left untouched (wiping it was silently deleting user-placed cars).
	for _, child in ipairs(previewsFolder:GetChildren()) do
		if child:GetAttribute("GeneratedPreview") == true then
			child:Destroy()
		end
	end

	local vehiclesFolder = ServerStorage:FindFirstChild("Vehicles")
	if not vehiclesFolder then
		return
	end

	for _, template in ipairs(vehiclesFolder:GetChildren()) do
		if template:IsA("Model") then
			-- If you already put your own copy in VehiclePreviews, keep yours
			local existing = previewsFolder:FindFirstChild(template.Name)
			if existing and existing:IsA("Model") and existing:GetAttribute("GeneratedPreview") ~= true then
				continue
			end
			local preview = template:Clone()
			preview.Name = template.Name
			preview:SetAttribute("GeneratedPreview", true)
			-- Strip everything a static preview never needs (scripts, welds, sounds, GUIs, values).
			-- A-Chassis cars carry hundreds of constraints/attachments, so this keeps
			-- ReplicatedStorage light enough that joining never stalls.
			-- Bodykit folders are tiny config: the kit parts plus the Replace Stock Parts
			-- name lists. Keep their StringValues, or the workshop preview cannot know
			-- which factory parts a kit hides.
			local CONFIG_FOLDER_KEYS = {
				bodykits = true,
				replacestockparts = true,
				replacestockpart = true,
				replacestock = true,
				replacedstock = true,
				stockreplacements = true,
				stockreplacement = true,
				stockpartstoreplace = true,
				stockpartstoreplaced = true,
				hiddenstockparts = true,
				hidestockparts = true,
				hidestock = true,
				removedstockparts = true,
				removes = true,
				replace = true,
			}
			local function normalizeConfigKey(name: string): string
				return (string.gsub(string.lower(name), "[^%w]", ""))
			end
			local function insideConfigFolder(inst: Instance): boolean
				local node: Instance? = inst
				while node and node ~= preview do
					if node:IsA("Folder") or node:IsA("Model") or node:IsA("Configuration") then
						if CONFIG_FOLDER_KEYS[normalizeConfigKey(node.Name)] then
							return true
						end
					end
					node = node.Parent
				end
				return false
			end

			for _, desc in ipairs(preview:GetDescendants()) do
				if desc:IsA("BasePart") then
					desc.Anchored = true
					desc.CanCollide = false
				elseif desc:IsA("ValueBase") and insideConfigFolder(desc) then
					continue
				elseif
					desc:IsA("LuaSourceContainer")
					or desc:IsA("Sound")
					or desc:IsA("Constraint")
					or desc:IsA("Attachment")
					or desc:IsA("LayerCollector")
					or desc:IsA("ValueBase")
					or desc:IsA("BodyMover")
					or desc:IsA("Motor6D")
				then
					desc:Destroy()
				end
			end
			pcall(DealershipConfig.ApplyBodykit, preview, "Stock", true)
			preview.Parent = previewsFolder
		end
	end
end

publishVehiclePreviews()

-- Live drag-and-drop support: if you add/remove a car Model in ServerStorage > Vehicles
-- while the game is running in Studio, previews & the dealership catalog refresh automatically.
do
	local vehiclesFolder = ServerStorage:FindFirstChild("Vehicles")
	if vehiclesFolder then
		local lastRefresh = 0
		local function scheduleRefresh()
			local now = os.clock()
			if now - lastRefresh < 0.5 then
				return
			end
			lastRefresh = now
			task.defer(function()
				publishVehiclePreviews()
				DealershipConfig.RefreshVehicleCatalog()
			end)
		end
		vehiclesFolder.ChildAdded:Connect(scheduleRefresh)
		vehiclesFolder.ChildRemoved:Connect(scheduleRefresh)
	end
end

-- ============================================================================
-- CAR LOADING HELPERS
-- A-Chassis cars fail to "load" for a short list of reasons: the model is not
-- where we look for it, its parts were saved Anchored, or one customization step
-- errors before the car is ever parented to Workspace. All three are handled here.
-- ============================================================================

-- Finds the drivable Model for a vehicle, tolerating nested folders and name drift
local function findVehicleTemplate(vehicleData): Model?
	local vehiclesFolder = ServerStorage:FindFirstChild("Vehicles")
	if not vehiclesFolder then
		warn("[Dealership] ServerStorage > Vehicles folder is missing — create it and put your car Models inside.")
		return nil
	end

	local direct = vehiclesFolder:FindFirstChild(vehicleData.ModelName)
	if direct and direct:IsA("Model") then
		return direct
	end

	-- Nested inside a category folder, e.g. Vehicles > Euro > 2023 Audi R8 GT
	for _, child in ipairs(vehiclesFolder:GetChildren()) do
		if child:IsA("Model") then
			local nested = child:FindFirstChild(vehicleData.ModelName, true)
			if nested and nested:IsA("Model") then
				return nested
			end
		end
	end

	-- Last resort: match the display name as well
	for _, desc in ipairs(vehiclesFolder:GetDescendants()) do
		if desc:IsA("Model") and (desc.Name == vehicleData.Name or desc.Name == vehicleData.ModelName) then
			return desc
		end
	end

	-- Fallback: you dropped the real car into ReplicatedStorage > VehiclePreviews instead.
	-- Only accept it if it is still an intact drivable car (seat + a live script).
	local previews = ReplicatedStorage:FindFirstChild("VehiclePreviews")
	local misplaced = previews and previews:FindFirstChild(vehicleData.ModelName)
	if misplaced and misplaced:IsA("Model") then
		local hasSeat = misplaced:FindFirstChildWhichIsA("VehicleSeat", true) ~= nil
		local hasScript = false
		for _, desc in ipairs(misplaced:GetDescendants()) do
			if desc:IsA("BaseScript") and desc.Enabled then
				hasScript = true
				break
			end
		end
		if hasSeat and hasScript then
			warn(string.format(
				"[Dealership] '%s' was found in ReplicatedStorage > VehiclePreviews, not ServerStorage > Vehicles. "
					.. "It will drive, but move it to ServerStorage > Vehicles so it is the real source car.",
				misplaced.Name
			))
			return misplaced
		end
	end

	local found = {}
	for _, child in ipairs(vehiclesFolder:GetChildren()) do
		table.insert(found, string.format("'%s' (%s)", child.Name, child.ClassName))
	end
	warn(string.format(
		"[Dealership] No car Model named '%s' inside ServerStorage > Vehicles. Found: %s",
		tostring(vehicleData.ModelName),
		if #found > 0 then table.concat(found, ", ") else "<empty folder>"
	))
	return nil
end

-- A car saved with Anchored parts can never drive: one anchored part freezes the
-- whole assembly. This is the usual reason a copied A-Chassis car "does not load".
local function normalizeCarAnchoring(model: Model)
	if model:GetAttribute("KeepAnchored") == true then
		return
	end
	if not model:FindFirstChildWhichIsA("VehicleSeat", true) then
		return
	end

	local parts, anchored = 0, 0
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") then
			parts += 1
			if desc.Anchored then
				anchored += 1
			end
		end
	end

	if parts > 0 and anchored > 0 then
		for _, desc in ipairs(model:GetDescendants()) do
			if desc:IsA("BasePart") then
				desc.Anchored = false
			end
		end
		warn(string.format(
			"[Dealership] '%s' had %d/%d Anchored part(s) — unanchored them so A-Chassis can drive. "
				.. "(Add a KeepAnchored = true attribute on the Model to opt out.)",
			model.Name,
			anchored,
			parts
		))
	end
end

-- One Output line that says exactly why a car will not drive
local function reportCarHealth(player: Player, model: Model, vehicleData)
	task.delay(0.4, function()
		if not model or not model.Parent then
			return
		end
		local seat = model:FindFirstChildWhichIsA("VehicleSeat", true)
		local driveScript = model:FindFirstChild("Drive", true)
		local parts, anchored, constraints, scripts, enabledScripts = 0, 0, 0, 0, 0
		local collidable = 0
		for _, desc in ipairs(model:GetDescendants()) do
			if desc:IsA("BasePart") then
				parts += 1
				if desc.Anchored then
					anchored += 1
				end
				if desc.CanCollide then
					collidable += 1
				end
			elseif desc:IsA("Constraint") then
				constraints += 1
			elseif desc:IsA("LuaSourceContainer") then
				scripts += 1
				if desc:IsA("BaseScript") and desc.Enabled then
					enabledScripts += 1
				end
			end
		end
		print(string.format(
			"[Dealership] %s for %s → parts=%d anchored=%d collidable=%d constraints=%d scripts=%d enabled=%d DriveSeat=%s DriveScript=%s",
			vehicleData.Id,
			player.Name,
			parts,
			anchored,
			collidable,
			constraints,
			scripts,
			enabledScripts,
			if seat then seat:GetFullName() else "MISSING",
			if driveScript then (if driveScript:IsA("BaseScript") and driveScript.Enabled then "found" else "found but DISABLED") else "MISSING"
		))
		if collidable == 0 then
			warn(
				"[Dealership] This car has ZERO collidable parts even after the solidity check — "
					.. "it will fall through the world. Select the chassis part in Studio and tick CanCollide."
			)
		end
		if not seat then
			warn("[Dealership] This car has no VehicleSeat, so it can never be entered. It is not a drivable car Model.")
		end
	end)
end

-- Create a default Dealership Kiosk in Workspace if you haven't built one yet
local function setupDealershipKiosk()
	local existing = Workspace:FindFirstChild("DealershipKiosk", true)
	local promptParent: BasePart? = nil

	if existing then
		if existing:IsA("BasePart") then
			promptParent = existing
		elseif existing:IsA("Model") then
			promptParent = existing.PrimaryPart or existing:FindFirstChildWhichIsA("BasePart", true)
		end
	else
		local kiosk = Instance.new("Part")
		kiosk.Name = "DealershipKiosk"
		kiosk.Size = Vector3.new(6, 7, 2)
		kiosk.Anchored = true
		kiosk.Position = Vector3.new(0, 3.5, -18)
		kiosk.Color = Color3.fromRGB(30, 41, 59)
		kiosk.Material = Enum.Material.SmoothPlastic
		kiosk.Parent = Workspace

		local billboard = Instance.new("BillboardGui")
		billboard.Size = UDim2.fromOffset(220, 50)
		billboard.StudsOffset = Vector3.new(0, 5, 0)
		billboard.AlwaysOnTop = true
		billboard.Parent = kiosk

		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Text = "CAR DEALERSHIP"
		label.TextColor3 = Color3.fromRGB(255, 255, 255)
		label.TextStrokeTransparency = 0.2
		label.Font = Enum.Font.GothamBold
		label.TextScaled = true
		label.Parent = billboard

		promptParent = kiosk
	end

	if promptParent then
		local prompt = promptParent:FindFirstChildOfClass("ProximityPrompt")
		if not prompt then
			prompt = Instance.new("ProximityPrompt")
			prompt.ActionText = "Open Dealership"
			prompt.ObjectText = "Vehicle Showroom"
			prompt.HoldDuration = 0
			prompt.MaxActivationDistance = 10
			prompt.Parent = promptParent
		end

		prompt.Triggered:Connect(function(player)
			openDealershipEvent:FireClient(player, promptParent)
		end)
	end
end

setupDealershipKiosk()

-- Remote: Get player's cash, owned vehicles, saved paint colors/finishes, and currently spawned vehicle Id
getPlayerDataRemote.OnServerInvoke = function(player: Player)
	PlayerDataManager.WaitForPlayerData(player)
	local active = activeVehicles[player.UserId]
	local activeId = active and active:GetAttribute("VehicleId") or nil
	return {
		Cash = PlayerDataManager.GetCash(player),
		OwnedVehicles = PlayerDataManager.GetOwnedVehicleList(player),
		VehicleColors = PlayerDataManager.GetAllVehicleColors(player),
		VehicleFinishes = PlayerDataManager.GetAllVehicleFinishes(player),
		ActiveVehicleId = activeId,
	}
end

-- Remote: Purchase a vehicle (optionally with chosen showroom paint Color3 and Finish)
buyVehicleRemote.OnServerInvoke = function(player: Player, vehicleId: any, paintColor: any, paintFinish: any)
	PlayerDataManager.WaitForPlayerData(player)
	if type(vehicleId) ~= "string" then
		return { Success = false, Message = "Invalid vehicle ID." }
	end

	local vehicleData = DealershipConfig.GetVehicleById(vehicleId)
	if not vehicleData then
		return { Success = false, Message = "Vehicle not found." }
	end

	if PlayerDataManager.OwnsVehicle(player, vehicleId) then
		return { Success = false, Message = "You already own this vehicle." }
	end

	local currentCash = PlayerDataManager.GetCash(player)
	if currentCash < vehicleData.Price then
		return {
			Success = false,
			Message = string.format("Not enough cash! You need $%d more.", vehicleData.Price - currentCash),
		}
	end

	PlayerDataManager.AddCash(player, -vehicleData.Price)
	PlayerDataManager.GrantVehicle(player, vehicleId)
	if typeof(paintColor) == "Color3" then
		PlayerDataManager.SetVehicleColor(player, vehicleId, paintColor)
	end
	if type(paintFinish) == "string" then
		PlayerDataManager.SetVehicleFinish(player, vehicleId, paintFinish)
	end
	PlayerDataManager.SavePlayer(player)

	return {
		Success = true,
		Message = "Purchased " .. vehicleData.Name .. "!",
		Cash = PlayerDataManager.GetCash(player),
		OwnedVehicles = PlayerDataManager.GetOwnedVehicleList(player),
		VehicleColors = PlayerDataManager.GetAllVehicleColors(player),
		VehicleFinishes = PlayerDataManager.GetAllVehicleFinishes(player),
	}
end

-- Remote: Sell an owned vehicle for 80% of its price
sellVehicleRemote.OnServerInvoke = function(player: Player, vehicleId: any)
	PlayerDataManager.WaitForPlayerData(player)
	if type(vehicleId) ~= "string" then
		return { Success = false, Message = "Invalid vehicle ID." }
	end

	local vehicleData = DealershipConfig.GetVehicleById(vehicleId)
	if not vehicleData then
		return { Success = false, Message = "Vehicle not found." }
	end

	if not PlayerDataManager.OwnsVehicle(player, vehicleId) then
		return { Success = false, Message = "You do not own this vehicle." }
	end

	-- Despawn the vehicle if it is currently spawned
	local active = activeVehicles[player.UserId]
	if active and active:GetAttribute("VehicleId") == vehicleId then
		despawnPlayerVehicle(player)
	end

	local refundAmount = math.floor(vehicleData.Price * 0.8)
	PlayerDataManager.RemoveVehicle(player, vehicleId)
	PlayerDataManager.AddCash(player, refundAmount)
	PlayerDataManager.SavePlayer(player)

	local remainingActive = activeVehicles[player.UserId]
	local remainingActiveId = remainingActive and remainingActive:GetAttribute("VehicleId") or nil

	return {
		Success = true,
		Message = string.format("Sold %s for $%d!", vehicleData.Name, refundAmount),
		Cash = PlayerDataManager.GetCash(player),
		OwnedVehicles = PlayerDataManager.GetOwnedVehicleList(player),
		ActiveVehicleId = remainingActiveId,
	}
end

-- Remote: Spawn an owned vehicle (optionally at a player-chosen placement CFrame)
spawnVehicleRemote.OnServerInvoke = function(player: Player, vehicleId: any, requestedCFrame: any)
	PlayerDataManager.WaitForPlayerData(player)
	if type(vehicleId) ~= "string" then
		return { Success = false, Message = "Invalid vehicle ID." }
	end

	local now = os.clock()
	if spawnCooldowns[player.UserId] and now - spawnCooldowns[player.UserId] < SPAWN_COOLDOWN_SECONDS then
		return { Success = false, Message = "Please wait a moment before spawning again." }
	end
	spawnCooldowns[player.UserId] = now

	local vehicleData = DealershipConfig.GetVehicleById(vehicleId)
	if not vehicleData then
		return { Success = false, Message = "Vehicle not found." }
	end

	if not PlayerDataManager.OwnsVehicle(player, vehicleId) then
		return { Success = false, Message = "You must buy this vehicle first." }
	end

	despawnPlayerVehicle(player)

	-- Find the drivable Model (tolerates nested folders and slightly different names)
	local template = findVehicleTemplate(vehicleData)
	local spawnedModel: Model

	if template then
		spawnedModel = template:Clone()
	else
		warn(string.format(
			"[Dealership] Could not find the real model for '%s' (expected ServerStorage > Vehicles > %s). "
				.. "Spawned a placeholder box instead — the real car will not appear until that Model exists.",
			vehicleData.Id,
			tostring(vehicleData.ModelName)
		))
		spawnedModel = createFallbackVehicle(vehicleData)
	end

	-- Rotate the model so its nose faces -Z FIRST, so any authored orientation
	-- (sideways / backwards car models) still spawns pointing straight down the road
	do
		local ok, err = pcall(function()
			local pivot = spawnedModel:GetPivot()
			spawnedModel:PivotTo(CFrame.new(pivot.Position) * CFrame.Angles(0, DealershipConfig.GetCarYawAngle(spawnedModel), 0))
		end)
		if not ok then
			warn("[Dealership] Orientation fix skipped for " .. vehicleData.Id .. ": " .. tostring(err))
		end
	end

	-- A car saved Anchored in ServerStorage will spawn frozen (looks like it "did not load")
	normalizeCarAnchoring(spawnedModel)

	-- Apply the player's saved showroom / workshop paint, finish, wheels, and bodykit.
	-- Each step is isolated so one bad model can never stop the car from spawning.
	local savedColor = PlayerDataManager.GetVehicleColor(player, vehicleData.Id)
	local savedFinish = PlayerDataManager.GetVehicleFinish(player, vehicleData.Id)
	if savedColor or savedFinish then
		local ok, err = pcall(
			DealershipConfig.ApplyPaintToModel,
			spawnedModel,
			savedColor or vehicleData.Color,
			savedFinish or "Gloss"
		)
		if not ok then
			warn("[Dealership] Paint step failed for " .. vehicleData.Id .. ": " .. tostring(err))
		end
	end

	local savedStance = PlayerDataManager.GetVehicleStance(player, vehicleData.Id)
	spawnedModel:SetAttribute("TargetFrontWheelOffset", savedStance.FrontOffset)
	spawnedModel:SetAttribute("TargetRearWheelOffset", savedStance.RearOffset)
	spawnedModel:SetAttribute("TargetFrontCamber", savedStance.FrontCamber)
	spawnedModel:SetAttribute("TargetRearCamber", savedStance.RearCamber)

	local savedWheelColor = PlayerDataManager.GetVehicleWheelColor(player, vehicleData.Id)
	local savedWheelStyle = PlayerDataManager.GetVehicleWheelStyle(player, vehicleData.Id)
	if savedWheelColor or savedWheelStyle then
		local ok, err = pcall(
			DealershipConfig.ApplyWheelCustomization,
			spawnedModel,
			savedWheelColor,
			savedWheelStyle,
			false
		)
		if not ok then
			warn("[Dealership] Wheel step failed for " .. vehicleData.Id .. ": " .. tostring(err))
		end
	end

	local savedBodykit = PlayerDataManager.GetVehicleBodykit(player, vehicleData.Id)
	do
		local ok, err = pcall(DealershipConfig.ApplyBodykit, spawnedModel, savedBodykit or "Stock", false)
		if not ok then
			warn("[Dealership] Bodykit step failed for " .. vehicleData.Id .. ": " .. tostring(err))
		end
	end

	local savedInterior = PlayerDataManager.GetVehicleInterior(player, vehicleData.Id)
	if savedInterior.Color or savedInterior.Material ~= "Leather" or savedInterior.Ambient ~= "Off" then
		local ok, err = pcall(
			DealershipConfig.ApplyInteriorCustomization,
			spawnedModel,
			savedInterior.Color,
			savedInterior.Material,
			savedInterior.Ambient
		)
		if not ok then
			warn("[Dealership] Interior step failed for " .. vehicleData.Id .. ": " .. tostring(err))
		end
	end

	local savedPlate = PlayerDataManager.GetVehiclePlate(player, vehicleData.Id)

	if
		savedStance.FrontSusp ~= 0
		or savedStance.RearSusp ~= 0
		or savedStance.FrontOffset ~= 0
		or savedStance.RearOffset ~= 0
		or savedStance.FrontCamber ~= 0
		or savedStance.RearCamber ~= 0
	then
		local ok, err = pcall(
			DealershipConfig.ApplyStanceCustomization,
			spawnedModel,
			savedStance.FrontSusp,
			savedStance.RearSusp,
			savedStance.FrontOffset,
			savedStance.RearOffset,
			savedStance.FrontCamber,
			savedStance.RearCamber,
			false
		)
		if not ok then
			warn("[Dealership] Stance step failed for " .. vehicleData.Id .. ": " .. tostring(err))
		end
		-- Retry shortly after A-Chassis Initialize creates its SpringConstraints and HingeConstraints
		task.delay(0.75, function()
			if spawnedModel and spawnedModel.Parent then
				pcall(
					DealershipConfig.ApplyStanceCustomization,
					spawnedModel,
					savedStance.FrontSusp,
					savedStance.RearSusp,
					savedStance.FrontOffset,
					savedStance.RearOffset,
					savedStance.FrontCamber,
					savedStance.RearCamber,
					false
				)
			end
		end)
	end

	spawnedModel:SetAttribute("VehicleId", vehicleData.Id)
	spawnedModel:SetAttribute("OwnerUserId", player.UserId)
	spawnedModel.Name = player.Name .. "_" .. vehicleData.ModelName

	-- Decide WHERE to spawn (in front of the player, or the spot they clicked)
	local spawnTarget: Vector3? = nil
	local spawnYaw: number? = nil
	do
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if requestedCFrame ~= nil and typeof(requestedCFrame) == "CFrame" and root and root:IsA("BasePart") then
			if (requestedCFrame.Position - root.Position).Magnitude <= 75 then
				local _, requestedYaw, _ = requestedCFrame:ToOrientation()
				spawnTarget = requestedCFrame.Position
				spawnYaw = requestedYaw
			end
		end
		if not spawnTarget and root and root:IsA("BasePart") then
			local flatLook = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
			flatLook = if flatLook.Magnitude < 0.001 then Vector3.new(0, 0, -1) else flatLook.Unit
			spawnTarget = root.Position + flatLook * 14
			spawnYaw = math.atan2(-flatLook.X, -flatLook.Z)
		end
	end

	-- Face the requested direction while keeping the car's own (already corrected) yaw
	if spawnYaw then
		local appliedYaw = -DealershipConfig.GetCarYawAngle(spawnedModel)
		local delta = spawnYaw - appliedYaw
		-- Keep the model's authored rotation and add the yaw on top of it
		-- (a bare CFrame.Angles would discard a pivot that is not already upright/axis-aligned)
		local pivot = spawnedModel:GetPivot()
		spawnedModel:PivotTo(
			CFrame.new(pivot.Position) * CFrame.Angles(0, delta, 0) * (pivot - pivot.Position)
		)
	end

	-- A car with no collision falls through everything; make sure the chassis is solid
	ensureCarIsSolid(spawnedModel)

	-- Position the car BEFORE parenting to Workspace so A-Chassis / vehicle init scripts
	-- run cleanly at the final spawn location and build their own wheels/welds normally.
	-- Placed by bounding box onto the highest real ground under the whole car.
	local fallbackTarget = if spawnTarget then spawnTarget else Vector3.new(0, 0, 0)
	local groundFilters: { Instance } = { spawnedModel }
	do
		local char = player.Character
		if char then
			table.insert(groundFilters, char)
		end
	end
	local spawnCF = placeModelOnGround(spawnedModel, fallbackTarget, groundFilters)
	spawnedModel:PivotTo(spawnCF)
	stabilizeAssembly(spawnedModel)
	do
		local bottom = carBottomY(spawnedModel)
		print(string.format(
			"[Dealership] Placing %s at X=%.1f Z=%.1f — car bottom Y=%.2f (ground found: %s)",
			vehicleData.Id,
			fallbackTarget.X,
			fallbackTarget.Z,
			bottom or -1,
			if sampleGroundY(spawnedModel, fallbackTarget, groundFilters) then "yes" else "NO — nothing solid underneath"
		))
	end
	spawnedModel.Parent = Workspace

	-- Physics can still drop a car that spawned through a seam or a missed ray.
	-- Re-check for a few seconds and put it back on the surface if it sinks.
	watchForFalls(player, spawnedModel, fallbackTarget, groundFilters)

	activeVehicles[player.UserId] = spawnedModel

	-- One Output line confirming the car really loaded, and what A-Chassis found
	reportCarHealth(player, spawnedModel, vehicleData)

	-- Apply saved License Plate shortly after parenting to Workspace so Roblox's raycast broadphase
	-- has indexed the car, AND retry after A-Chassis Initialize finishes welding Body parts!
	if
		savedPlate.Text ~= ""
		or savedPlate.Style ~= "ClassicWhite"
		or savedPlate.PosX ~= 0
		or savedPlate.PosY ~= 0
		or savedPlate.PosZ ~= 0
		or savedPlate.Tilt ~= 0
	then
		local function applySavedPlate()
			if spawnedModel and spawnedModel.Parent then
				DealershipConfig.ApplyLicensePlate(
					spawnedModel,
					savedPlate.Text,
					savedPlate.Style,
					false,
					savedPlate.PosX,
					savedPlate.PosY,
					savedPlate.PosZ,
					savedPlate.Tilt
				)
			end
		end
		task.delay(0.15, function()
			applySavedPlate()
			print(string.format(
				"[Dealership] Restored plate on %s for %s: '%s' (%s, pos=%.2f,%.2f,%.2f tilt=%.0f)",
				vehicleData.Id,
				player.Name,
				savedPlate.Text,
				savedPlate.Style,
				savedPlate.PosX,
				savedPlate.PosY,
				savedPlate.PosZ,
				savedPlate.Tilt
			))
		end)
		task.delay(0.85, applySavedPlate)
	end

	return {
		Success = true,
		Message = "Spawned " .. vehicleData.Name .. "!",
		ActiveVehicleId = vehicleData.Id,
	}
end

-- Remote: Despawn currently active vehicle
despawnVehicleRemote.OnServerInvoke = function(player: Player)
	if not activeVehicles[player.UserId] then
		return { Success = false, Message = "You don't have an active vehicle." }
	end
	despawnPlayerVehicle(player)
	return { Success = true, Message = "Vehicle despawned." }
end

Players.PlayerRemoving:Connect(function(player)
	despawnPlayerVehicle(player)
	spawnCooldowns[player.UserId] = nil
end)
