-- Offline test for the hand-placed "Camera" menu shot.
-- The camera-resolution block is EXTRACTED from MainMenuClient.client.luau so the
-- test exercises the shipped code. A tiny Vector3/CFrame/Instance mock stands in
-- for Roblox so attribute names, look-target rules and drift maths are verified.

-- ===== tiny Roblox maths stand-in =====
local V = {}
V.__index = V
function V.new(x, y, z)
	return setmetatable({ X = x, Y = y, Z = z }, V)
end
V.zero = V.new(0, 0, 0)
function V.__add(a, b)
	return V.new(a.X + b.X, a.Y + b.Y, a.Z + b.Z)
end
function V.__sub(a, b)
	return V.new(a.X - b.X, a.Y - b.Y, a.Z - b.Z)
end
function V.__mul(a, b)
	if type(a) == "number" then
		return V.new(a * b.X, a * b.Y, a * b.Z)
	end
	return V.new(a.X * b, a.Y * b, a.Z * b)
end
function V:Dot(o)
	return self.X * o.X + self.Y * o.Y + self.Z * o.Z
end
function V:Cross(o)
	return V.new(self.Y * o.Z - self.Z * o.Y, self.Z * o.X - self.X * o.Z, self.X * o.Y - self.Y * o.X)
end
function V:Magnitude()
	return math.sqrt(self:Dot(self))
end
function V.Unit(self)
	local m = self:Magnitude()
	return V.new(self.X / m, self.Y / m, self.Z / m)
end
function V.__tostring(self)
	return string.format("(%.3f, %.3f, %.3f)", self.X, self.Y, self.Z)
end

local CF = {}
CF.__index = CF
function CF.new(pos, rot)
	return setmetatable({
		Position = pos or V.zero,
		RightVector = rot and rot.Right or V.new(1, 0, 0),
		UpVector = rot and rot.Up or V.new(0, 1, 0),
		LookVector = rot and rot.Look or V.new(0, 0, -1),
	}, CF)
end
function CF.lookAt(pos, target)
	local look = V.Unit(target - pos)
	local worldUp = V.new(0, 1, 0)
	if math.abs(look:Dot(worldUp)) > 0.999 then
		worldUp = V.new(0, 0, 1)
	end
	local right = V.Unit(look:Cross(worldUp))
	local up = V.Unit(right:Cross(look))
	return CF.new(pos, { Right = right, Up = up, Look = look })
end
function CF.__sub(a, b)
	return CF.new(V.zero, { Right = a.RightVector, Up = a.UpVector, Look = a.LookVector })
end
function CF.__mul(a, b)
	if getmetatable(b) == CF then
		return CF.new(a.Position + b.Position, { Right = a.RightVector, Up = a.UpVector, Look = a.LookVector })
	end
	return a.Position + a.RightVector * b.X + a.UpVector * b.Y + a.LookVector * b.Z
end

Vector3 = V
CFrame = CF
typeof = function(value)
	if getmetatable(value) == V then
		return "Vector3"
	elseif getmetatable(value) == CF then
		return "CFrame"
	end
	return type(value)
end

local Part = {}
Part.__index = Part
function Part.new(name, cframe)
	return setmetatable({
		Name = name,
		ClassName = "Part",
		Parent = nil,
		CFrame = cframe,
		Position = cframe.Position,
		Children = {},
		Attributes = {},
	}, Part)
end
function Part:IsA(class)
	return class == self.ClassName or (class == "BasePart" and self.ClassName == "Part")
end
function Part:GetAttribute(k)
	return self.Attributes[k]
end
function Part:SetAttribute(k, v)
	self.Attributes[k] = v
end
function Part:GetChildren()
	return self.Children
end
function Part:Add(child)
	child.Parent = self
	table.insert(self.Children, child)
	return child
end

local sceneParts = {}
Workspace = {
	GetDescendants = function()
		return sceneParts
	end,
	FindFirstChild = function(_, name)
		for _, part in ipairs(sceneParts) do
			if part.Name == name then
				return part
			end
		end
		return nil
	end,
}

local function resetScene()
	sceneParts = {}
end

local function addPart(part)
	table.insert(sceneParts, part)
	return part
end

-- ===== extracted from MainMenuClient.client.luau =====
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

-- ===== test body =====
local fails = 0
local function check(label, cond)
	if cond then
		print("PASS  " .. label)
	else
		fails += 1
		print("FAIL  " .. label)
	end
end

local function approx(a, b, eps)
	return math.abs(a - b) <= (eps or 1e-6)
end

-- 1. A part named "Camera" is found no matter its case, anywhere in Workspace
resetScene()
local camPart = Part.new("Camera", CFrame.new(V.new(10, 20, 30)))
addPart(camPart)
local shot = buildCameraPartShot()
check("finds a part named Camera", shot ~= nil)
check("sits exactly on the part", shot and approx(shot.FixedCFrame.Position.X, 10) and approx(shot.FixedCFrame.Position.Y, 20))
check("default hold is 9s", shot and shot.HoldSeconds == 9)
check("default drift is off", shot and shot.Drift == 0)
check("default FOV is untouched", shot and shot.Fov == nil)

-- 2. Lowercase / camel-case names still match, and non-BaseParts are ignored
resetScene()
addPart(Part.new("camera", CFrame.new(V.new(1, 2, 3))))
check("lowercase 'camera' also works", buildCameraPartShot() ~= nil)

-- 3. No Camera part -> no forced opening shot (tour behaviour unchanged)
resetScene()
check("no Camera part means no opening shot", buildCameraPartShot() == nil)

-- 4. Authored rotation is preserved when there is no look target
resetScene()
local rotPart = Part.new("Camera", CFrame.new(V.new(0, 5, 0), {
	Right = V.new(0, 0, 1),
	Up = V.new(0, 1, 0),
	Look = V.new(1, 0, 0),
}))
addPart(rotPart)
local rotShot = buildCameraPartShot()
check("keeps the authored -Z direction", rotShot and approx(rotShot.FixedCFrame.LookVector.X, 1))
check("no LookAt when none configured", rotShot and rotShot.LookAt == nil)

-- 5. A child part named LookAt aims the shot at it
resetScene()
local aimed = Part.new("Camera", CFrame.new(V.new(0, 10, 0)))
local target = aimed:Add(Part.new("LookAt", CFrame.new(V.new(0, 0, -40))))
addPart(aimed)
local aimShot = buildCameraPartShot()
check("child LookAt is used", aimShot and aimShot.LookAt ~= nil and approx(aimShot.LookAt.Z, -40))
check("camera aims down the target line", aimShot
	and approx(aimShot.FixedCFrame.LookVector:Dot(V.Unit(aimShot.LookAt - aimShot.FixedCFrame.Position)), 1, 1e-5))

-- 6. Vector3 attribute LookAt wins, Target child also works
resetScene()
local attrPart = Part.new("Camera", CFrame.new(V.new(0, 10, 0)))
attrPart:SetAttribute("LookAt", V.new(40, 0, 0))
addPart(attrPart)
local attrShot = buildCameraPartShot()
check("LookAt attribute aims right", attrShot
	and attrShot.FixedCFrame.LookVector.X > 0.9
	and attrShot.FixedCFrame.LookVector.Y < 0)

resetScene()
local targetPart = Part.new("Camera", CFrame.new(V.new(0, 10, 0)))
targetPart:Add(Part.new("Target", CFrame.new(V.new(0, 0, 25))))
addPart(targetPart)
check("child named Target also aims", buildCameraPartShot().LookAt ~= nil)

-- 7. Hold / Drift / FOV attributes are read and clamped
resetScene()
local tuned = Part.new("Camera", CFrame.new(V.new(0, 10, 0)))
tuned:SetAttribute("Hold", 400)
tuned:SetAttribute("Drift", 99)
tuned:SetAttribute("FOV", 32)
addPart(tuned)
local tunedShot = buildCameraPartShot()
check("Hold is clamped to 60s", tunedShot.HoldSeconds == 60)
check("Drift is clamped to 20 studs", tunedShot.Drift == 20)
check("FOV attribute is used", tunedShot.Fov == 32)

resetScene()
local tiny = Part.new("Camera", CFrame.new(V.new(0, 10, 0)))
tiny:SetAttribute("Hold", 0.1)
addPart(tiny)
check("Hold is clamped up to 2s", buildCameraPartShot().HoldSeconds == 2)

-- 8. Render maths: drift moves the camera but never breaks the framing
local function renderFixed(shotValue, t)
	local fixed = shotValue.FixedCFrame
	local drift = shotValue.Drift or 0
	local camPos = fixed.Position
	local rotation = fixed - fixed.Position
	if drift > 0 then
		camPos += fixed.RightVector * (math.sin(t * 0.22) * drift)
		camPos += fixed.UpVector * (math.sin(t * 0.31) * drift * 0.22)
		camPos += fixed.LookVector * (math.sin(t * 0.17) * drift * 0.35)
	end
	if shotValue.LookAt then
		return CFrame.lookAt(camPos, shotValue.LookAt)
	end
	return CFrame.new(camPos) * rotation
end

resetScene()
local driftPart = Part.new("Camera", CFrame.new(V.new(100, 50, -20)))
driftPart:SetAttribute("Drift", 4)
addPart(driftPart)
local driftShot = buildCameraPartShot()

local base = renderFixed(driftShot, 0)
check("t=0 keeps the exact authored position", approx(base.Position.X, 100) and approx(base.Position.Y, 50))

local moved, maxOffset = false, 0
for i = 1, 60 do
	local t = i * 0.5
	local cf = renderFixed(driftShot, t)
	local offset = (cf.Position - V.new(100, 50, -20)):Magnitude()
	maxOffset = math.max(maxOffset, offset)
	if offset > 0.01 then
		moved = true
	end
	-- Rotation must stay identical to the authored camera part
	if not approx(cf.LookVector.Z, -1, 1e-6) then
		maxOffset = 999
		break
	end
end
check("drift animates the camera", moved)
check("drift stays within its budget (< 5 studs)", maxOffset < 5)

-- 9. With a look target, drift keeps the subject centred in frame
resetScene()
local centred = Part.new("Camera", CFrame.new(V.new(0, 10, 25)))
centred:Add(Part.new("LookAt", CFrame.new(V.new(0, 2, 0))))
centred:SetAttribute("Drift", 3)
addPart(centred)
local centredShot = buildCameraPartShot()
local alwaysAimed = true
for i = 1, 25 do
	local cf = renderFixed(centredShot, i * 0.4)
	local toTarget = V.Unit(centredShot.LookAt - cf.Position)
	if not approx(toTarget:Dot(cf.LookVector), 1, 1e-5) then
		alwaysAimed = false
		break
	end
end
check("drift never loses the look target", alwaysAimed)

print(fails == 0 and "ALL MENU CAMERA CHECKS PASS" or (fails .. " FAILURES"))
