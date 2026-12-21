-- Destination in Roblox Studio: ServerScriptService > Script named "CustomizationServer"

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local TextService = game:GetService("TextService")
local Workspace = game:GetService("Workspace")

local DealershipConfig = require(ReplicatedStorage:WaitForChild("DealershipConfig"))
local PlayerDataManager = require(ServerScriptService:WaitForChild("PlayerDataManager"))

-- Create CustomizationRemotes folder
local remotesFolder = ReplicatedStorage:FindFirstChild("CustomizationRemotes")
if not remotesFolder then
	remotesFolder = Instance.new("Folder")
	remotesFolder.Name = "CustomizationRemotes"
	remotesFolder.Parent = ReplicatedStorage
end

local function ensureRemote(className: string, name: string)
	local existing = remotesFolder:FindFirstChild(name)
	if existing and existing.ClassName == className then
		return existing
	end
	if existing then
		existing:Destroy()
	end
	local remote = Instance.new(className)
	remote.Name = name
	remote.Parent = remotesFolder
	return remote
end

local enterWorkshopEvent = ensureRemote("RemoteEvent", "EnterWorkshop") :: RemoteEvent
local exitWorkshopEvent = ensureRemote("RemoteEvent", "ExitWorkshop") :: RemoteEvent
-- Drives the bottom-of-screen "ENTER CUSTOMIZATION" prompt (server decides when
-- the car is parked well enough to offer it)
local workshopPromptEvent = ensureRemote("RemoteEvent", "WorkshopPrompt") :: RemoteEvent
local enterWorkshopRequestEvent = ensureRemote("RemoteEvent", "EnterWorkshopRequest") :: RemoteEvent
local applyCustomizationRemote = ensureRemote("RemoteFunction", "ApplyCustomization") :: RemoteFunction

-- Locate or create the drive-in CustomizationShop pad in Workspace
-- Tip: Rename any Part or Model inside your own custom garage building to "CustomizationShop"
local function setupCustomizationShopPad(): BasePart
	local existing = Workspace:FindFirstChild("CustomizationShop", true)
	if existing then
		if existing:IsA("BasePart") then
			return existing
		elseif existing:IsA("Model") then
			local found = existing.PrimaryPart or existing:FindFirstChildWhichIsA("BasePart", true)
			if found then
				return found
			end
		end
	end

	-- Default sleek drive-in workshop pad so you can test immediately
	local pad = Instance.new("Part")
	pad.Name = "CustomizationShop"
	pad.Size = Vector3.new(20, 0.5, 24)
	pad.Position = Vector3.new(34, 0.25, -18)
	pad.Anchored = true
	pad.CanCollide = true
	pad.Color = Color3.fromRGB(22, 24, 32)
	pad.Material = Enum.Material.SmoothPlastic
	pad.Parent = Workspace

	local outline = Instance.new("SelectionBox")
	outline.Adornee = pad
	outline.Color3 = Color3.fromRGB(255, 255, 255)
	outline.LineThickness = 0.08
	outline.SurfaceTransparency = 1
	outline.Parent = pad

	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(290, 64)
	billboard.StudsOffset = Vector3.new(0, 7, 0)
	billboard.AlwaysOnTop = true
	billboard.Parent = pad

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, 0, 0.58, 0)
	title.BackgroundTransparency = 1
	title.Text = "CUSTOMIZATION WORKSHOP"
	title.TextColor3 = Color3.fromRGB(255, 255, 255)
	title.TextStrokeTransparency = 0.2
	title.Font = Enum.Font.GothamBold
	title.TextScaled = true
	title.Parent = billboard

	local sub = Instance.new("TextLabel")
	sub.Size = UDim2.new(1, 0, 0.42, 0)
	sub.Position = UDim2.fromScale(0, 0.58)
	sub.BackgroundTransparency = 1
	sub.Text = "Drive your car in to customize"
	sub.TextColor3 = Color3.fromRGB(205, 210, 224)
	sub.TextStrokeTransparency = 0.25
	sub.Font = Enum.Font.GothamMedium
	sub.TextScaled = true
	sub.Parent = billboard

	return pad
end

local shopPad = setupCustomizationShopPad()

-- Track players currently inside the workshop & re-entry cooldown so they can drive out cleanly
local activeSessions: { [number]: { VehicleId: string, VehicleModel: Model, SeatPart: VehicleSeat? } } = {}
local reentryCooldown: { [number]: number } = {}

-- Cars sitting on the pad, waiting for the player to accept the prompt
local pendingPrompts: {
	[number]: { VehicleId: string, VehicleModel: Model, SeatPart: VehicleSeat, Requested: boolean? }
} = {}
local promptVisible: { [number]: boolean } = {}

local function hideWorkshopPrompt(player: Player)
	if promptVisible[player.UserId] then
		promptVisible[player.UserId] = nil
		workshopPromptEvent:FireClient(player, { Visible = false })
	end
end

local function clearPendingPrompt(player: Player)
	pendingPrompts[player.UserId] = nil
	hideWorkshopPrompt(player)
end

local function lockVehicleInPlace(carModel: Model, seatPart: VehicleSeat)
	pcall(function()
		seatPart.Throttle = 0
		seatPart.Steer = 0
		seatPart.ThrottleFloat = 0
		seatPart.SteerFloat = 0
	end)
	for _, desc in ipairs(carModel:GetDescendants()) do
		if desc:IsA("BasePart") then
			pcall(function()
				desc.AssemblyLinearVelocity = Vector3.zero
				desc.AssemblyAngularVelocity = Vector3.zero
			end)
		end
	end
	pcall(function()
		seatPart.Anchored = true
	end)
end

local function unlockVehicle(session: { VehicleId: string, VehicleModel: Model, SeatPart: VehicleSeat? }?)
	if not session then
		return
	end
	local carModel = session.VehicleModel
	local seatPart = session.SeatPart
	if carModel and carModel.Parent then
		for _, desc in ipairs(carModel:GetDescendants()) do
			if desc:IsA("BasePart") then
				pcall(function()
					desc.AssemblyLinearVelocity = Vector3.zero
					desc.AssemblyAngularVelocity = Vector3.zero
				end)
			end
		end
	end
	if seatPart and seatPart.Parent then
		pcall(function()
			seatPart.Throttle = 0
			seatPart.Steer = 0
			seatPart.Anchored = false
		end)
	end
end

local function findOwnedVehicleModelFromSeat(player: Player, seat: VehicleSeat): (Model?, string?)
	local current: Instance? = seat
	while current and current ~= Workspace do
		if current:IsA("Model") then
			local vId = current:GetAttribute("VehicleId")
			local ownerId = current:GetAttribute("OwnerUserId")
			if type(vId) == "string" and ownerId == player.UserId then
				return current, vId
			end
		end
		current = current.Parent
	end
	return nil, nil
end

local function colorToTable(c: Color3): { number }
	return {
		math.clamp(math.round(c.R * 255), 0, 255),
		math.clamp(math.round(c.G * 255), 0, 255),
		math.clamp(math.round(c.B * 255), 0, 255),
	}
end

local function colorsNearlyEqual(a: Color3?, b: Color3?): boolean
	if not a or not b then
		return a == b
	end
	return math.abs(a.R - b.R) < 0.02 and math.abs(a.G - b.G) < 0.02 and math.abs(a.B - b.B) < 0.02
end

local function isPositionInsideInstance(inst: Instance, pos: Vector3): boolean
	if inst:IsA("BasePart") then
		local localPos = inst.CFrame:PointToObjectSpace(pos)
		local halfX = math.max(inst.Size.X * 0.5, 8)
		local halfZ = math.max(inst.Size.Z * 0.5, 8)
		return math.abs(localPos.X) <= halfX
			and math.abs(localPos.Z) <= halfZ
			and localPos.Y >= -6
			and localPos.Y <= 20
	elseif inst:IsA("Model") then
		local ok, cf, size = pcall(function()
			return inst:GetBoundingBox()
		end)
		if ok and cf and size then
			local localPos = cf:PointToObjectSpace(pos)
			local halfX = math.max(size.X * 0.5, 8)
			local halfZ = math.max(size.Z * 0.5, 8)
			return math.abs(localPos.X) <= halfX
				and math.abs(localPos.Z) <= halfZ
				and localPos.Y >= -(size.Y * 0.5 + 6)
				and localPos.Y <= (size.Y * 0.5 + 16)
		end
	end
	return false
end

local function isPositionInsideShopPad(pos: Vector3): boolean
	if not shopPad or not shopPad.Parent then
		shopPad = setupCustomizationShopPad()
	end
	if shopPad and shopPad.Parent and isPositionInsideInstance(shopPad, pos) then
		return true
	end
	-- Also check any other CustomizationShop BasePart or Model in Workspace
	for _, desc in ipairs(Workspace:GetDescendants()) do
		if desc.Name == "CustomizationShop" and desc ~= shopPad then
			if isPositionInsideInstance(desc, pos) then
				return true
			end
		end
	end
	return false
end

print("[CustomizationServer] Ready — listening on CustomizationShop pad(s)")

-- Drive-in detection loop (reliable with A-Chassis & custom car models)
task.spawn(function()
	while true do
		task.wait(0.25)
		local now = os.clock()

		for _, player in ipairs(Players:GetPlayers()) do
			if activeSessions[player.UserId] then
				continue
			end
			if reentryCooldown[player.UserId] and now < reentryCooldown[player.UserId] then
				-- Don't offer the prompt while the workshop is still closing
				clearPendingPrompt(player)
				continue
			end

			local char = player.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local seatPart = hum and hum.SeatPart
			local insidePad = seatPart
				and seatPart:IsA("VehicleSeat")
				and isPositionInsideShopPad(seatPart.Position)

			if not insidePad or not seatPart then
				-- Drove out (or got out): drop the prompt and the pending request
				clearPendingPrompt(player)
				continue
			end

			do
				if seatPart and seatPart:IsA("VehicleSeat") then
					local carModel, vehicleId = findOwnedVehicleModelFromSeat(player, seatPart)
					if carModel and vehicleId and PlayerDataManager.OwnsVehicle(player, vehicleId) then
						local vehicleData = DealershipConfig.GetVehicleById(vehicleId)
						if vehicleData then
							-- WAIT FOR "E": show a bottom-of-screen prompt instead of
							-- yanking the player into the workshop the moment they roll in.
							local padAutoOpens = shopPad ~= nil and shopPad:GetAttribute("AutoOpen") == true
							if not padAutoOpens then
								local pending = pendingPrompts[player.UserId]
								local accepted = pending
									and pending.Requested == true
									and pending.VehicleModel == carModel
									and pending.VehicleId == vehicleId

								if not accepted then
									if not pending or pending.VehicleId ~= vehicleId or pending.VehicleModel ~= carModel then
										pendingPrompts[player.UserId] = {
											VehicleId = vehicleId,
											VehicleModel = carModel,
											SeatPart = seatPart,
										}
										promptVisible[player.UserId] = true
										workshopPromptEvent:FireClient(player, {
											Visible = true,
											VehicleId = vehicleId,
											VehicleName = vehicleData.Name,
											Brand = vehicleData.Brand,
										})
									end
									continue
								end

								-- Accepted: clear the prompt and fall through to open
								pendingPrompts[player.UserId] = nil
								hideWorkshopPrompt(player)
							else
								pendingPrompts[player.UserId] = nil
								hideWorkshopPrompt(player)
							end
							-- Lock the car cleanly in place so it can never roll or drive off while customizing!
							lockVehicleInPlace(carModel, seatPart)

							activeSessions[player.UserId] = {
								VehicleId = vehicleId,
								VehicleModel = carModel,
								SeatPart = seatPart,
							}

							local savedPaint = PlayerDataManager.GetVehicleColor(player, vehicleId) or vehicleData.Color
							local savedFinish = PlayerDataManager.GetVehicleFinish(player, vehicleId) or "Gloss"
							local savedWheelColor = PlayerDataManager.GetVehicleWheelColor(player, vehicleId)
							local savedWheelStyle = PlayerDataManager.GetVehicleWheelStyle(player, vehicleId) or "Stock"
							local savedBodykit = PlayerDataManager.GetVehicleBodykit(player, vehicleId) or "Stock"
							local savedStance = PlayerDataManager.GetVehicleStance(player, vehicleId)
							local savedPlate = PlayerDataManager.GetVehiclePlate(player, vehicleId)
							local savedInterior = PlayerDataManager.GetVehicleInterior(player, vehicleId)

							-- Measure exact live vertical distance from DriveSeat to Front & Rear wheel centers
							-- so the 3D Workshop preview matches the car's real road ride height 1:1 (no preload error!)
							local carCF = seatPart.CFrame
							local frontYDiffSum, frontYCount = 0, 0
							local rearYDiffSum, rearYCount = 0, 0
							local wheelsFolder = carModel:FindFirstChild("Wheels")
							if wheelsFolder then
								for _, w in ipairs(wheelsFolder:GetChildren()) do
									local pos: Vector3? = nil
									if w:IsA("BasePart") then
										pos = w.Position
									elseif w:IsA("Model") then
										local cf = w:GetBoundingBox()
										pos = cf.Position
									end
									if pos then
										local lp = carCF:PointToObjectSpace(pos)
										local upper = string.upper(w.Name)
										local isFront = if upper == "FL" or upper == "FR"
											then true
											elseif upper == "RL" or upper == "RR" then false
											else lp.Z <= 0
										-- Vertical height of DriveSeat above this wheel center (in car's local up axis)
										local seatAboveWheel = -lp.Y
										if isFront then
											frontYDiffSum += seatAboveWheel
											frontYCount += 1
										else
											rearYDiffSum += seatAboveWheel
											rearYCount += 1
										end
									end
								end
							end
							local liveFrontClearance = if frontYCount > 0 then frontYDiffSum / frontYCount else nil
							local liveRearClearance = if rearYCount > 0 then rearYDiffSum / rearYCount else nil

							print("[CustomizationServer] Opening workshop for", player.Name, "vehicle:", vehicleId)
							enterWorkshopEvent:FireClient(player, {
								VehicleId = vehicleId,
								Cash = PlayerDataManager.GetCash(player),
								PaintColor = colorToTable(savedPaint),
								PaintFinish = savedFinish,
								WheelColor = if savedWheelColor then colorToTable(savedWheelColor) else nil,
								WheelStyle = savedWheelStyle,
								Bodykit = savedBodykit,
								FrontSusp = savedStance.FrontSusp,
								RearSusp = savedStance.RearSusp,
								FrontOffset = savedStance.FrontOffset,
								RearOffset = savedStance.RearOffset,
								FrontCamber = savedStance.FrontCamber,
								RearCamber = savedStance.RearCamber,
								PlateText = savedPlate.Text,
								PlateStyle = savedPlate.Style,
								PlatePosX = savedPlate.PosX,
								PlatePosY = savedPlate.PosY,
								PlatePosZ = savedPlate.PosZ,
								PlateTilt = savedPlate.Tilt,
								InteriorColor = if savedInterior.Color then colorToTable(savedInterior.Color) else nil,
								InteriorMaterial = savedInterior.Material,
								InteriorAmbient = savedInterior.Ambient,
								LiveFrontClearance = liveFrontClearance,
								LiveRearClearance = liveRearClearance,
							})
						end
					end
				end
			end
		end
	end
end)

-- Player pressed E / tapped the bottom prompt. We only mark consent here; the
-- detection loop does the locking and opening on its next tick so the car is
-- re-validated (still on the pad, still seated, still yours) right before entry.
enterWorkshopRequestEvent.OnServerEvent:Connect(function(player: Player)
	if activeSessions[player.UserId] then
		return
	end
	local pending = pendingPrompts[player.UserId]
	if not pending then
		return
	end

	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	if not seat or seat ~= pending.SeatPart or not seat.Parent then
		clearPendingPrompt(player)
		return
	end
	if not isPositionInsideShopPad(seat.Position) then
		clearPendingPrompt(player)
		return
	end
	if not pending.VehicleModel or not pending.VehicleModel.Parent then
		clearPendingPrompt(player)
		return
	end

	pending.Requested = true
end)

exitWorkshopEvent.OnServerEvent:Connect(function(player: Player)
	unlockVehicle(activeSessions[player.UserId])
	activeSessions[player.UserId] = nil
	pendingPrompts[player.UserId] = nil
	hideWorkshopPrompt(player)
	reentryCooldown[player.UserId] = os.clock() + 5
end)

applyCustomizationRemote.OnServerInvoke = function(player: Player, choices: any)
	local session = activeSessions[player.UserId]
	if not session or type(choices) ~= "table" then
		return { Success = false, Message = "You are not in the workshop." }
	end

	local vehicleId = session.VehicleId
	local vehicleData = DealershipConfig.GetVehicleById(vehicleId)
	if not vehicleData or not PlayerDataManager.OwnsVehicle(player, vehicleId) then
		return { Success = false, Message = "Vehicle not owned." }
	end

	local currentPaint = PlayerDataManager.GetVehicleColor(player, vehicleId) or vehicleData.Color
	local currentFinish = PlayerDataManager.GetVehicleFinish(player, vehicleId) or "Gloss"
	local currentWheelColor = PlayerDataManager.GetVehicleWheelColor(player, vehicleId)
	local currentWheelStyle = PlayerDataManager.GetVehicleWheelStyle(player, vehicleId) or "Stock"
	local currentBodykit = PlayerDataManager.GetVehicleBodykit(player, vehicleId) or "Stock"
	local currentStance = PlayerDataManager.GetVehicleStance(player, vehicleId)
	local currentPlate = PlayerDataManager.GetVehiclePlate(player, vehicleId)
	local currentInterior = PlayerDataManager.GetVehicleInterior(player, vehicleId)

	local limits = DealershipConfig.StanceLimits
	local newPaint: Color3 = if typeof(choices.PaintColor) == "Color3" then choices.PaintColor else currentPaint
	local newFinish: string = if choices.PaintFinish == "Gloss"
			or choices.PaintFinish == "Metallic"
			or choices.PaintFinish == "Matte"
		then choices.PaintFinish
		else currentFinish
	local newWheelColor: Color3? = if typeof(choices.WheelColor) == "Color3" then choices.WheelColor else currentWheelColor
	local newWheelStyle: string = if type(choices.WheelStyle) == "string"
		then DealershipConfig.GetWheelStyleById(choices.WheelStyle).Id
		else currentWheelStyle
	local newBodykit: string = if type(choices.Bodykit) == "string"
		then DealershipConfig.GetBodykitById(choices.Bodykit).Id
		else currentBodykit
	local newFrontSusp: number = if type(choices.FrontSusp) == "number"
		then math.clamp(choices.FrontSusp, limits.SuspensionMin, limits.SuspensionMax)
		else currentStance.FrontSusp
	local newRearSusp: number = if type(choices.RearSusp) == "number"
		then math.clamp(choices.RearSusp, limits.SuspensionMin, limits.SuspensionMax)
		else currentStance.RearSusp
	local newFrontOffset: number = if type(choices.FrontOffset) == "number"
		then math.clamp(choices.FrontOffset, limits.OffsetMin, limits.OffsetMax)
		else currentStance.FrontOffset
	local newRearOffset: number = if type(choices.RearOffset) == "number"
		then math.clamp(choices.RearOffset, limits.OffsetMin, limits.OffsetMax)
		else currentStance.RearOffset
	local newFrontCamber: number = if type(choices.FrontCamber) == "number"
		then math.clamp(choices.FrontCamber, limits.CamberMin, limits.CamberMax)
		else currentStance.FrontCamber
	local newRearCamber: number = if type(choices.RearCamber) == "number"
		then math.clamp(choices.RearCamber, limits.CamberMin, limits.CamberMax)
		else currentStance.RearCamber
	local rawPlateText: string = if type(choices.PlateText) == "string"
		then DealershipConfig.SanitizePlateText(choices.PlateText)
		else currentPlate.Text
	local newPlateText = rawPlateText
	if rawPlateText ~= "" and rawPlateText ~= currentPlate.Text then
		local okFilter, filtered = pcall(function()
			local res = TextService:FilterStringAsync(rawPlateText, player.UserId)
			return res:GetNonChatStringForBroadcastAsync()
		end)
		if okFilter and type(filtered) == "string" and filtered ~= "" then
			local upperFiltered = string.upper(filtered)
			local cleanedFiltered = string.gsub(upperFiltered, "[^A-Z0-9 %-#]", "")
			if #cleanedFiltered > 8 then
				cleanedFiltered = string.sub(cleanedFiltered, 1, 8)
			end
			newPlateText = cleanedFiltered
		end
	end
	local newPlateStyle: string = if type(choices.PlateStyle) == "string"
		then DealershipConfig.GetLicensePlateStyleById(choices.PlateStyle).Id
		else currentPlate.Style
	local newPlatePosX: number = if type(choices.PlatePosX) == "number"
		then math.clamp(choices.PlatePosX, -2.5, 2.5)
		else currentPlate.PosX
	local newPlatePosY: number = if type(choices.PlatePosY) == "number"
		then math.clamp(choices.PlatePosY, -1.5, 1.5)
		else currentPlate.PosY
	local newPlatePosZ: number = if type(choices.PlatePosZ) == "number"
		then math.clamp(choices.PlatePosZ, -1.2, 1.2)
		else currentPlate.PosZ
	local newPlateTilt: number = if type(choices.PlateTilt) == "number"
		then math.clamp(choices.PlateTilt, -35, 35)
		else currentPlate.Tilt
	local newInteriorColor: Color3? = if typeof(choices.InteriorColor) == "Color3"
		then choices.InteriorColor
		elseif choices.InteriorColor == false then nil
		else currentInterior.Color
	local newInteriorMaterial: string = if type(choices.InteriorMaterial) == "string"
		then DealershipConfig.GetInteriorMaterialById(choices.InteriorMaterial).Id
		else currentInterior.Material
	local newInteriorAmbient: string = if type(choices.InteriorAmbient) == "string"
		then DealershipConfig.GetAmbientLightById(choices.InteriorAmbient).Id
		else currentInterior.Ambient

	-- Calculate total server-side cost (only charge for items that changed)
	local totalCost = 0
	if not colorsNearlyEqual(newPaint, currentPaint) then
		totalCost += DealershipConfig.CustomizationPrices.PaintColor
	end
	if newFinish ~= currentFinish then
		totalCost += DealershipConfig.CustomizationPrices.PaintFinish
	end
	if newWheelColor and not colorsNearlyEqual(newWheelColor, currentWheelColor) then
		totalCost += DealershipConfig.CustomizationPrices.WheelColor
	end
	if newWheelStyle ~= currentWheelStyle then
		totalCost += DealershipConfig.GetWheelStyleById(newWheelStyle).Price
	end
	if newBodykit ~= currentBodykit then
		totalCost += DealershipConfig.GetBodykitById(newBodykit).Price
	end
	if math.abs(newFrontSusp - currentStance.FrontSusp) > 0.01 or math.abs(newRearSusp - currentStance.RearSusp) > 0.01 then
		totalCost += DealershipConfig.CustomizationPrices.SuspensionHeight
	end
	if math.abs(newFrontOffset - currentStance.FrontOffset) > 0.01 or math.abs(newRearOffset - currentStance.RearOffset) > 0.01 then
		totalCost += DealershipConfig.CustomizationPrices.WheelOffset
	end
	if math.abs(newFrontCamber - currentStance.FrontCamber) > 0.05 or math.abs(newRearCamber - currentStance.RearCamber) > 0.05 then
		totalCost += DealershipConfig.CustomizationPrices.Camber
	end
	if newPlateText ~= currentPlate.Text then
		totalCost += DealershipConfig.CustomizationPrices.LicensePlateText
	end
	if newPlateStyle ~= currentPlate.Style then
		totalCost += DealershipConfig.GetLicensePlateStyleById(newPlateStyle).Price
	end
	if newInteriorColor and not colorsNearlyEqual(newInteriorColor, currentInterior.Color) then
		totalCost += DealershipConfig.CustomizationPrices.InteriorColor
	end

	local cash = PlayerDataManager.GetCash(player)
	if cash < totalCost then
		return {
			Success = false,
			Message = string.format("Not enough cash! You need $%d more.", totalCost - cash),
		}
	end

	if totalCost > 0 then
		PlayerDataManager.AddCash(player, -totalCost)
	end

	-- Save all choices permanently
	PlayerDataManager.SetVehicleColor(player, vehicleId, newPaint)
	PlayerDataManager.SetVehicleFinish(player, vehicleId, newFinish)
	if newWheelColor then
		PlayerDataManager.SetVehicleWheelColor(player, vehicleId, newWheelColor)
	end
	PlayerDataManager.SetVehicleWheelStyle(player, vehicleId, newWheelStyle)
	PlayerDataManager.SetVehicleBodykit(player, vehicleId, newBodykit)
	PlayerDataManager.SetVehicleStance(
		player,
		vehicleId,
		newFrontSusp,
		newRearSusp,
		newFrontOffset,
		newRearOffset,
		newFrontCamber,
		newRearCamber
	)
	PlayerDataManager.SetVehiclePlate(
		player,
		vehicleId,
		newPlateText,
		newPlateStyle,
		newPlatePosX,
		newPlatePosY,
		newPlatePosZ,
		newPlateTilt
	)
	PlayerDataManager.SetVehicleInterior(
		player,
		vehicleId,
		newInteriorColor,
		newInteriorMaterial,
		newInteriorAmbient
	)
	local savedOk = PlayerDataManager.SavePlayer(player)
	print(string.format(
		"[Dealership] Plate saved=%s for %s (%s): '%s' (%s, pos=%.2f,%.2f,%.2f tilt=%.0f)",
		tostring(savedOk),
		player.Name,
		vehicleId,
		newPlateText,
		newPlateStyle,
		newPlatePosX,
		newPlatePosY,
		newPlatePosZ,
		newPlateTilt
	))

	-- Apply live to the player's spawned car in Workspace
	local carModel = session.VehicleModel
	if carModel and carModel.Parent then
		carModel:SetAttribute("TargetFrontWheelOffset", newFrontOffset)
		carModel:SetAttribute("TargetRearWheelOffset", newRearOffset)
		carModel:SetAttribute("TargetFrontCamber", newFrontCamber)
		carModel:SetAttribute("TargetRearCamber", newRearCamber)
		DealershipConfig.ApplyPaintToModel(carModel, newPaint, newFinish)
		DealershipConfig.ApplyWheelCustomization(carModel, newWheelColor, newWheelStyle, false)
		DealershipConfig.ApplyBodykit(carModel, newBodykit, false)
		DealershipConfig.ApplyInteriorCustomization(
			carModel,
			newInteriorColor,
			newInteriorMaterial,
			newInteriorAmbient
		)
		DealershipConfig.ApplyStanceCustomization(
			carModel,
			newFrontSusp,
			newRearSusp,
			newFrontOffset,
			newRearOffset,
			newFrontCamber,
			newRearCamber,
			false
		)
		if
			newPlateText ~= ""
			or newPlateStyle ~= "ClassicWhite"
			or newPlatePosX ~= 0
			or newPlatePosY ~= 0
			or newPlatePosZ ~= 0
			or newPlateTilt ~= 0
		then
			DealershipConfig.ApplyLicensePlate(
				carModel,
				newPlateText,
				newPlateStyle,
				false,
				newPlatePosX,
				newPlatePosY,
				newPlatePosZ,
				newPlateTilt
			)
		end
	end

	return {
		Success = true,
		Cash = PlayerDataManager.GetCash(player),
		Message = if totalCost > 0
			then string.format("Upgrades installed for $%d!", totalCost)
			else "Customization saved!",
	}
end

Players.PlayerRemoving:Connect(function(player)
	unlockVehicle(activeSessions[player.UserId])
	activeSessions[player.UserId] = nil
	reentryCooldown[player.UserId] = nil
	pendingPrompts[player.UserId] = nil
	promptVisible[player.UserId] = nil
end)
