-- Offline harness for license-plate persistence.
-- Loads the REAL DealershipConfig and PlayerDataManager modules against a mock
-- Roblox runtime (CFrame maths, Instance tree, WeldConstraint behaviour, an
-- in-memory DataStore) so the shipped save -> load -> re-apply-to-spawned-car
-- path is exercised instead of a copy of it.
--
-- Run: ~/.cache/freecode-deps/luau tools/plate_persistence_test.luau

-- ============================================================================
-- Roblox maths stand-in
-- ============================================================================
local V3 = {}
local V3Methods = {}
local function isV3(v)
	return type(v) == "table" and getmetatable(v) == V3
end
V3.__index = function(v, k)
	if k == "Magnitude" then
		return math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
	end
	if k == "Unit" then
		local m = math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
		if m == 0 then
			return V3.new(0, 0, 0)
		end
		return V3.new(v.X / m, v.Y / m, v.Z / m)
	end
	return V3Methods[k]
end
function V3.new(x, y, z)
	return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V3)
end
V3.__add = function(a, b)
	return V3.new(a.X + b.X, a.Y + b.Y, a.Z + b.Z)
end
V3.__sub = function(a, b)
	return V3.new(a.X - b.X, a.Y - b.Y, a.Z - b.Z)
end
V3.__unm = function(a)
	return V3.new(-a.X, -a.Y, -a.Z)
end
V3.__mul = function(a, b)
	if type(a) == "number" then
		return V3.new(a * b.X, a * b.Y, a * b.Z)
	end
	if type(b) == "number" then
		return V3.new(a.X * b, a.Y * b, a.Z * b)
	end
	return V3.new(a.X * b.X, a.Y * b.Y, a.Z * b.Z)
end
V3.__tostring = function(v)
	return string.format("(%.3f, %.3f, %.3f)", v.X, v.Y, v.Z)
end
function V3Methods:Dot(o)
	return self.X * o.X + self.Y * o.Y + self.Z * o.Z
end
function V3Methods:Cross(o)
	return V3.new(self.Y * o.Z - self.Z * o.Y, self.Z * o.X - self.X * o.Z, self.X * o.Y - self.Y * o.X)
end
V3.zero = V3.new(0, 0, 0)
Vector3 = V3

local CF = {}
local CFMethods = {}
local function isCF(v)
	return type(v) == "table" and getmetatable(v) == CF
end
local function cfnew(p, r, u, l)
	return setmetatable({ p = p, r = r, u = u, l = l }, CF)
end
-- Roblox CFrames: local +Z is the BACK vector (-LookVector).
local function cfrot(b, v)
	return b.r * v.X + b.u * v.Y - b.l * v.Z
end
CF.__index = function(c, k)
	if k == "Position" or k == "p" then
		return c.p
	end
	if k == "RightVector" then
		return c.r
	end
	if k == "UpVector" then
		return c.u
	end
	if k == "LookVector" then
		return c.l
	end
	if k == "X" then
		return c.p.X
	end
	if k == "Y" then
		return c.p.Y
	end
	if k == "Z" then
		return c.p.Z
	end
	return CFMethods[k]
end
function CF.new(x, y, z)
	local p
	if isV3(x) then
		p = x
	else
		p = V3.new(x or 0, y or 0, z or 0)
	end
	return cfnew(p, V3.new(1, 0, 0), V3.new(0, 1, 0), V3.new(0, 0, -1))
end
CF.__mul = function(a, b)
	if isCF(b) then
		return cfnew(a.p + cfrot(a, b.p), cfrot(a, b.r), cfrot(a, b.u), cfrot(a, b.l))
	end
	return a.p + cfrot(a, b)
end
CF.__add = function(a, b)
	return cfnew(a.p + b, a.r, a.u, a.l)
end
CF.__sub = function(a, b)
	return cfnew(a.p - b, a.r, a.u, a.l)
end
local function basisMul(a, b)
	return { r = cfrot(a, b.r), u = cfrot(a, b.u), l = cfrot(a, b.l) }
end
CF.Angles = function(rx, ry, rz)
	local cx, sx = math.cos(rx), math.sin(rx)
	local cy, sy = math.cos(ry), math.sin(ry)
	local cz, sz = math.cos(rz), math.sin(rz)
	local bx = { r = V3.new(1, 0, 0), u = V3.new(0, cx, sx), l = V3.new(0, sx, -cx) }
	local by = { r = V3.new(cy, 0, -sy), u = V3.new(0, 1, 0), l = V3.new(-sy, 0, -cy) }
	local bz = { r = V3.new(cz, sz, 0), u = V3.new(-sz, cz, 0), l = V3.new(0, 0, -1) }
	local m = basisMul(basisMul(bx, by), bz)
	return cfnew(V3.zero, m.r, m.u, m.l)
end
CF.lookAt = function(at, target, up)
	local look = (target - at).Unit
	local upRef = up or V3.new(0, 1, 0)
	local right = look:Cross(upRef)
	if right.Magnitude < 1e-6 then
		right = look:Cross(V3.new(0, 0, 1))
	end
	right = right.Unit
	local up2 = right:Cross(look).Unit
	return cfnew(at, right, up2, look)
end
function CFMethods:Inverse()
	local r, u, l, p = self.r, self.u, self.l, self.p
	local ir = V3.new(r.X, u.X, -l.X)
	local iu = V3.new(r.Y, u.Y, -l.Y)
	local il = V3.new(-r.Z, -u.Z, l.Z)
	local inv = { r = ir, u = iu, l = il }
	return cfnew(-(cfrot(inv, p)), ir, iu, il)
end
function CFMethods:ToObjectSpace(other)
	return self:Inverse() * other
end
function CFMethods:PointToObjectSpace(v)
	return self:Inverse() * v
end
function CFMethods:VectorToWorldSpace(v)
	return cfrot(self, v)
end
CFrame = CF

Color3 = {}
Color3.__index = Color3
function Color3.new(r, g, b)
	return setmetatable({ R = r or 0, G = g or 0, B = b or 0 }, Color3)
end
Color3.fromRGB = function(r, g, b)
	return Color3.new((r or 0) / 255, (g or 0) / 255, (b or 0) / 255)
end
Color3.fromHSV = function()
	return Color3.new(0, 0, 0)
end

Vector2 = {
	new = function(x, y)
		return { X = x or 0, Y = y or 0 }
	end,
}
UDim = {
	new = function(s, o)
		return { Scale = s or 0, Offset = o or 0 }
	end,
}
UDim2 = {
	new = function(xs, xo, ys, yo)
		return { X = UDim.new(xs, xo), Y = UDim.new(ys, yo) }
	end,
	fromOffset = function(x, y)
		return UDim2.new(0, x or 0, 0, y or 0)
	end,
	fromScale = function(x, y)
		return UDim2.new(x or 0, 0, y or 0, 0)
	end,
}

local ROOT_TYPEOF = typeof
typeof = function(v)
	if type(v) == "table" then
		local mt = getmetatable(v)
		if mt == CF then
			return "CFrame"
		elseif mt == V3 then
			return "Vector3"
		elseif mt == Color3 then
			return "Color3"
		end
	end
	if ROOT_TYPEOF then
		return ROOT_TYPEOF(v)
	end
	return type(v)
end

-- Enum: only identity matters to the code under test.
local function enumGroup(names)
	local group = {}
	for _, name in ipairs(names) do
		group[name] = { Name = name, Value = 0 }
	end
	return group
end
Enum = {
	NormalId = enumGroup({ "Front", "Back", "Right", "Left", "Top", "Bottom" }),
	Material = enumGroup({ "SmoothPlastic", "Plastic", "Metal", "Neon", "Glass" }),
	SurfaceGuiSizingMode = enumGroup({ "FixedSize", "PixelsPerStud" }),
	Font = enumGroup({ "GothamBold", "GothamBlack", "GothamMedium", "Gotham", "SourceSansBold" }),
	ApplyStrokeMode = enumGroup({ "Border", "Contextual" }),
	RaycastFilterType = enumGroup({ "Include", "Exclude" }),
	EasingStyle = enumGroup({ "Quad" }),
	EasingDirection = enumGroup({ "Out" }),
	Thickness = enumGroup({ "Thin" }),
}

-- ============================================================================
-- Instance tree
-- ============================================================================
local BASE_OF = {
	Part = "BasePart",
	MeshPart = "BasePart",
	UnionOperation = "BasePart",
	VehicleSeat = "BasePart",
	Model = "PVInstance",
	Workspace = "Model",
	Folder = "Instance",
	WeldConstraint = "Instance",
	Weld = "JointInstance",
	Motor6D = "JointInstance",
	SurfaceGui = "LayerCollector",
	Frame = "GuiObject",
	TextLabel = "GuiObject",
	TextButton = "GuiObject",
	UICorner = "Instance",
	UIStroke = "Instance",
	UIPadding = "Instance",
	UIGradient = "Instance",
	Decal = "Instance",
	Texture = "Instance",
	IntValue = "ValueBase",
	StringValue = "ValueBase",
	NumberValue = "ValueBase",
	ScreenGui = "LayerCollector",
	ModuleScript = "LuaSourceContainer",
}
local IS_BASEPART = { Part = true, MeshPart = true, UnionOperation = true, VehicleSeat = true }

local classCounter = 0
local isInst
local Inst = {}
Inst.__index = function(node, key)
	local method = rawget(Inst, key)
	if method then
		return method
	end
	local prop = rawget(node, "_props")
	if prop and prop[key] ~= nil then
		return prop[key]
	end
	-- computed views
	if key == "Position" then
		local cf = prop and prop.CFrame
		return cf and cf.Position or nil
	end
	return nil
end
Inst.__newindex = function(node, key, value)
	local prop = rawget(node, "_props")
	if key == "Parent" then
		local old = prop.Parent
		if isInst(old) then
			local list = rawget(old, "_children")
			for i, c in ipairs(list) do
				if c == node then
					table.remove(list, i)
					break
				end
			end
		end
		prop.Parent = value
		if isInst(value) then
			table.insert(rawget(value, "_children"), node)
		end
		return
	end
	if IS_BASEPART[prop.ClassName] and key == "CFrame" then
		prop.CFrame = value
		return
	end
	if IS_BASEPART[prop.ClassName] and key == "Position" then
		local cf = prop.CFrame or CF.new(0, 0, 0)
		prop.CFrame = CF.new(value) * (cf - cf.Position)
		return
	end
	prop[key] = value
end

function isInst(v)
	return type(v) == "table" and getmetatable(v) == Inst
end

local function addChild(parent, child)
	child.Parent = parent -- the Parent setter links the child into the tree
	return child
end
Inst.Add = function(self, child, name)
	if name then
		rawset(child._props, "Name", name)
	end
	return addChild(self, child)
end

function Inst:IsA(className)
	local cur = rawget(self._props, "ClassName")
	while cur do
		if cur == className then
			return true
		end
		cur = BASE_OF[cur]
	end
	return false
end
function Inst:GetChildren()
	local out = {}
	for _, c in ipairs(rawget(self, "_children")) do
		table.insert(out, c)
	end
	return out
end
function Inst:GetDescendants()
	local out = {}
	local function walk(node)
		for _, child in ipairs(rawget(node, "_children")) do
			table.insert(out, child)
			walk(child)
		end
	end
	walk(self)
	return out
end
function Inst:FindFirstChild(name, recursive)
	for _, child in ipairs(rawget(self, "_children")) do
		if rawget(child._props, "Name") == name then
			return child
		end
	end
	if recursive then
		for _, child in ipairs(rawget(self, "_children")) do
			local hit = child:FindFirstChild(name, true)
			if hit then
				return hit
			end
		end
	end
	return nil
end
function Inst:FindFirstChildWhichIsA(className, recursive)
	for _, child in ipairs(rawget(self, "_children")) do
		if child:IsA(className) then
			return child
		end
	end
	if recursive then
		for _, child in ipairs(rawget(self, "_children")) do
			local hit = child:FindFirstChildWhichIsA(className, true)
			if hit then
				return hit
			end
		end
	end
	return nil
end
function Inst:Destroy()
	local parent = rawget(self._props, "Parent")
	if parent and isInst(parent) then
		local list = rawget(parent, "_children")
		for i, c in ipairs(list) do
			if c == self then
				table.remove(list, i)
				break
			end
		end
	end
	rawset(self._props, "Parent", nil)
	rawset(self, "_destroyed", true)
end
function Inst:ClearAllChildren()
	for _, c in ipairs(self:GetChildren()) do
		c:Destroy()
	end
end
function Inst:SetAttribute(key, value)
	rawget(self, "_attributes")[key] = value
end
function Inst:GetAttribute(key)
	return rawget(self, "_attributes")[key]
end
function Inst:IsDescendantOf(ancestor)
	local cur = rawget(self._props, "Parent")
	while cur do
		if cur == ancestor then
			return true
		end
		cur = isInst(cur) and rawget(cur._props, "Parent") or nil
	end
	return false
end
function Inst:GetPropertyChangedSignal()
	return { Connect = function()
		return { Disconnect = function() end } end }
end
function Inst:GetBoundingBox()
	local bbox = rawget(self, "_bbox")
	if bbox then
		return bbox.cf, bbox.size
	end
	return CF.new(0, 0, 0), V3.new(4, 1, 2)
end
function Inst:GetPivot()
	return rawget(self, "_pivot") or rawget(self._props, "CFrame") or CF.new(0, 0, 0)
end
function Inst:PivotTo(cf)
	rawset(self, "_pivot", cf)
end

Instance = {
	new = function(className)
		classCounter += 1
		local props = {
			Name = className,
			ClassName = className,
			Parent = nil,
			Enabled = true,
		}
		if IS_BASEPART[className] then
			props.CFrame = CF.new(0, 0, 0)
			props.Size = V3.new(4, 1, 2)
			props.Color = Color3.fromRGB(163, 162, 165)
			props.Anchored = false
			props.CanCollide = true
			props.CanTouch = true
			props.CanQuery = true
			props.Massless = false
			props.Transparency = 0
			props.Material = Enum.Material.Plastic
		end
		if className == "WeldConstraint" or className == "Weld" or className == "Motor6D" then
			props.Enabled = true
			props.Part0 = nil
			props.Part1 = nil
		end
		if className == "SurfaceGui" then
			props.Enabled = false
			props.CanvasSize = Vector2.new(0, 0)
			props.LightInfluence = 1
			props.AlwaysOnTop = false
		end
		local node = setmetatable({
			_props = props,
			_children = {},
			_attributes = {},
			_uid = classCounter,
		}, Inst)
		return node
	end,
}

-- ============================================================================
-- WeldConstraint behaviour (Roblox): the relative offset is captured when the
-- weld is created or when it is re-enabled; while active, writing Part1.CFrame
-- drags the whole assembly instead of re-positioning just Part1.
-- ============================================================================
local function weldCapture(w)
	local props = w._props
	local p0 = props.Part0
	local p1 = props.Part1
	if p0 and p1 then
		rawset(w, "_offset", p0.CFrame:ToObjectSpace(p1.CFrame))
	end
end
local function weldEnforce(w)
	local props = w._props
	if not props.Enabled then
		return
	end
	local p0 = props.Part0
	local p1 = props.Part1
	local offset = rawget(w, "_offset")
	if p0 and p1 and offset and p1.Parent then
		p1.CFrame = p0.CFrame * offset
	end
end
local weldClass = {}
function weldClass:IsA(className)
	return className == "WeldConstraint" or className == "Instance"
end
function weldClass:GetChildren()
	local out = {}
	for _, c in ipairs(rawget(self, "_children")) do
		table.insert(out, c)
	end
	return out
end
function weldClass:GetDescendants()
	return {}
end
function weldClass:Destroy()
	local parent = rawget(self._props, "Parent")
	if parent and isInst(parent) then
		local list = rawget(parent, "_children")
		for i, c in ipairs(list) do
			if c == self then
				table.remove(list, i)
				break
			end
		end
	end
	rawset(self._props, "Parent", nil)
end
weldClass.__index = function(w, k)
	local p = rawget(w, "_props")
	if k == "_props" then
		return p
	end
	if k == "_children" then
		return rawget(w, "_children")
	end
	if k == "Enabled" then
		return p.Enabled
	end
	if k == "Part0" or k == "Part1" then
		return p[k]
	end
	if k == "Parent" then
		return p.Parent
	end
	if k == "Name" then
		return p.Name
	end
	if k == "ClassName" then
		return "WeldConstraint"
	end
	if k == "Parent" then
		return p.Parent
	end
	return rawget(weldClass, k)
end
weldClass.__newindex = function(w, k, v)
	local props = rawget(w, "_props")
	if k == "Enabled" then
		local was = props.Enabled
		props.Enabled = v
		if v and not was then
			weldCapture(w) -- re-enabling re-welds at the CURRENT relative pose
		end
		if v then
			weldEnforce(w)
		end
		return
	end
	if k == "Part0" or k == "Part1" then
		props[k] = v
		if props.Enabled then
			weldCapture(w)
		end
		return
	end
	if k == "Parent" then
		local old = props.Parent
		if old and isInst(old) then
			local list = rawget(old, "_children")
			for i, c in ipairs(list) do
				if c == w then
					table.remove(list, i)
					break
				end
			end
		end
		props.Parent = v
		if v and isInst(v) then
			table.insert(rawget(v, "_children"), w)
		end
		if props.Part0 and props.Part1 and not rawget(w, "_offset") then
			weldCapture(w)
		end
		return
	end
	props[k] = v
end

-- ============================================================================
-- Workspace + raycast stub
-- ============================================================================
local rayHandler = nil -- function(origin, direction) -> { Position, Normal } | nil
Workspace = Instance.new("Workspace")
Workspace.Name = "Workspace"
Workspace.Workspace = Workspace
Workspace.Raycast = function(_, origin, direction)
	if rayHandler then
		return rayHandler(origin, direction)
	end
	return nil
end
function Workspace:GetServerTimeNow()
	return 0
end
RaycastParams = {
	new = function()
		return { FilterType = nil, FilterDescendantsInstances = {}, IgnoreWater = false, RespectCanCollide = false }
	end,
}

-- ============================================================================
-- task / signals / services
-- ============================================================================
local scheduled = {}
task = {
	spawn = function(fn, ...)
		local args = { ... }
		local ok, err = pcall(fn, table.unpack(args))
		if not ok then
			warn("[task.spawn error] " .. tostring(err))
			error(err)
		end
	end,
	defer = function(fn, ...)
		table.insert(scheduled, { fn = fn, args = { ... } })
	end,
	delay = function(delayTime, fn, ...)
		table.insert(scheduled, { fn = fn, args = { ... } })
	end,
	wait = function()
		return 0.03
	end,
}
local function flushDelayed()
	local guard = 0
	while #scheduled > 0 and guard < 50 do
		guard += 1
		local nextBatch = scheduled
		scheduled = {}
		for _, item in ipairs(nextBatch) do
			local ok, err = pcall(item.fn, table.unpack(item.args))
			if not ok then
				warn("[delayed task error] " .. tostring(err))
			end
		end
	end
end

local function Signal()
	local handlers = {}
	return {
		Connect = function(_, fn)
			table.insert(handlers, fn)
			return { Disconnect = function() end }
		end,
		Fire = function(_, ...)
			for _, fn in ipairs(handlers) do
				fn(...)
			end
		end,
	}
end

local store = {}
local dataStoreObj = {}
function dataStoreObj:GetAsync(key)
	local v = store[key]
	return v
end
function dataStoreObj:UpdateAsync(key, transform)
	local newValue = transform(store[key])
	store[key] = newValue
	return newValue
end
function dataStoreObj:SetAsync(key, value)
	store[key] = value
end

local services = {}
local function service(name)
	if services[name] then
		return services[name]
	end
	local svc
	if name == "DataStoreService" then
		svc = {
			GetDataStore = function(_, _name)
				return dataStoreObj
			end,
		}
	elseif name == "Players" then
		svc = {
			PlayerAdded = Signal(),
			PlayerRemoving = Signal(),
			GetPlayers = function()
				return {}
			end,
			GetPlayerByUserId = function()
				return nil
			end,
		}
	elseif name == "RunService" then
		svc = {
			IsStudio = function()
				return false
			end,
		}
	elseif name == "ReplicatedStorage" then
		svc = {
			_children = {},
			FindFirstChild = function(self, childName)
				return self._children[childName]
			end,
			WaitForChild = function(self, childName)
				return self._children[childName]
			end,
		}
	else
		svc = { Name = name }
	end
	svc.Name = name
	services[name] = svc
	return svc
end
game = {
	GetService = function(_, name)
		return service(name)
	end,
	BindToClose = function() end,
}
warn = function(...)
	print("[warn]", ...)
end

-- ============================================================================
-- Load the REAL modules
-- Each Luau CLI script gets its own sandboxed globals, so `require` cannot see
-- the mocks above. tools/run_plate_persistence_test.py therefore injects the
-- shipped source of DealershipConfig + PlayerDataManager at the marker below,
-- wrapped as functions inside THIS chunk.
-- ============================================================================
local realRequire = require
require = function(target)
	if type(target) == "table" then
		return target
	elseif target == "DealershipConfig" or target == "PlayerDataManager" then
		return DealershipConfig
	end
	return realRequire(target)
end
-- @@INJECT_MODULES@@

local fails = 0
local passes = 0
local function check(label, cond, detail)
	if cond then
		passes += 1
		print("PASS  " .. label)
	else
		fails += 1
		print("FAIL  " .. label .. (detail and ("  -- " .. tostring(detail)) or ""))
	end
end
local function near(a, b, tol)
	return math.abs(a - b) <= (tol or 1e-3)
end
local function vnear(a, b, tol)
	return near(a.X, b.X, tol) and near(a.Y, b.Y, tol) and near(a.Z, b.Z, tol)
end
local function cfNear(a, b, tol)
	return vnear(a.Position, b.Position, tol)
		and vnear(a.LookVector, b.LookVector, tol)
		and vnear(a.UpVector, b.UpVector, tol)
end

-- ============================================================================
-- PART 1: plate strings
-- ============================================================================
check("sanitize trims + uppercases", DealershipConfig.SanitizePlateText("  supra ") == "SUPRA")
check("sanitize keeps space/hyphen/#", DealershipConfig.SanitizePlateText("jg-1 #7") == "JG-1 #7")
check("sanitize caps at 8 chars", DealershipConfig.SanitizePlateText("1234567890") == "12345678")
check("sanitize rejects non-strings", DealershipConfig.SanitizePlateText(nil) == "")
check("style lookup falls back to ClassicWhite", DealershipConfig.GetLicensePlateStyleById("nope").Id == "ClassicWhite")
check("style lookup finds MidnightGold", DealershipConfig.GetLicensePlateStyleById("MidnightGold").Id == "MidnightGold")

-- ============================================================================
-- PART 2: ApplyLicensePlate on a freshly spawned car (what DealershipServer does)
-- ============================================================================
local CAR_CENTER = CF.new(0, 5, 0)
local REAR_Z = 7.0 -- rear bumper face (car faces -Z)

-- Rear bumper wall: raycasts coming from behind (z > REAR_Z) hit at z = REAR_Z.
rayHandler = function(origin, direction)
	if origin.Z > REAR_Z and direction.Z < 0 then
		local t = (origin.Z - REAR_Z) / -direction.Z
		return { Position = origin + direction * t, Normal = V3.new(0, 0, 1) }
	end
	return nil
end

local function makeSpawnedCar(withBuiltInPlate: boolean, plateWeldKind: string?)
	local car = Instance.new("Model")
	car.Name = "TestCar"
	rawset(car, "_bbox", { cf = CAR_CENTER, size = V3.new(8, 4, 16) })
	rawset(car, "_pivot", CAR_CENTER)

	local body = car:Add(Instance.new("Part"), "Body")
	body.CFrame = CF.new(0, 5, 0)
	body.Size = V3.new(8, 3.4, 14)
	body.Anchored = true
	car.PrimaryPart = body

	local bumper = car:Add(Instance.new("Part"), "RearBumper")
	bumper.CFrame = CF.new(0, 4.2, 6.8)
	bumper.Size = V3.new(8, 1.0, 0.4)
	bumper.Anchored = true

	local seat = car:Add(Instance.new("VehicleSeat"), "DriveSeat")
	seat.CFrame = CF.new(0, 5.6, 0.5)
	seat.Anchored = true

	local builtInPlate = nil
	if withBuiltInPlate then
		builtInPlate = car:Add(Instance.new("Part"), "Plate")
		builtInPlate.CFrame = CF.new(0, 4.2, 7.02)
		builtInPlate.Size = V3.new(1.6, 0.7, 0.08)
		builtInPlate.Anchored = false
		if plateWeldKind == "Motor6D" then
			local joint = Instance.new("Motor6D")
			joint.Name = "PlateJoint"
			joint.Part0 = bumper
			joint.Part1 = builtInPlate
			joint.C0 = bumper.CFrame:ToObjectSpace(builtInPlate.CFrame)
			joint.C1 = CF.new(0, 0, 0)
			addChild(bumper, joint)
		elseif plateWeldKind == "Weld" then
			local joint = Instance.new("Weld")
			joint.Name = "PlateWeld"
			joint.Part0 = bumper
			joint.Part1 = builtInPlate
			joint.C0 = bumper.CFrame:ToObjectSpace(builtInPlate.CFrame)
			joint.C1 = CF.new(0, 0, 0)
			addChild(bumper, joint)
		else
			local weld = setmetatable({ _props = { Name = "PlateWeld", Parent = bumper, Part0 = bumper, Part1 = builtInPlate, Enabled = true }, _children = {} }, weldClass)
			table.insert(rawget(bumper, "_children"), weld)
			weldCapture(weld)
		end
	end

	car.Parent = Workspace
	return { car = car, body = body, bumper = bumper, seat = seat, plate = builtInPlate }
end

local function getGuiText(platePart)
	local gui = platePart:FindFirstChild("CustomLicensePlateGui")
	if not gui then
		return nil, nil
	end
	local text = nil
	for _, d in ipairs(gui:GetDescendants()) do
		if d:IsA("TextLabel") and d.TextSize ~= 20 then
			text = d.Text
		end
	end
	return gui, text
end

-- Scenario A: car with NO built-in plate, default plate text saved, spawned in.
do
	local fixture = makeSpawnedCar(false)
	local car = fixture.car
	DealershipConfig.ApplyLicensePlate(car, "SUPRA", "MidnightGold", false, 0, 0, 0, 0)

	local auto = car:FindFirstChild("AutoCustomLicensePlate")
	check("A: auto plate mounted on a car with no plate part", auto ~= nil)
	check("A: auto plate parented to the model", auto and auto.Parent == car)
	check("A: auto plate is not anchored", auto and auto.Anchored == false)
	local function weldsOn(part)
		local out = {}
		for _, c in ipairs(part:GetChildren()) do
			if c.ClassName == "WeldConstraint" then
				table.insert(out, c)
			end
		end
		return out
	end
	check(
		"A: auto plate has a WeldConstraint to DriveSeat",
		auto ~= nil and #weldsOn(auto) == 1 and rawget(weldsOn(auto)[1]._props, "Part0") == fixture.seat
	)

	local gui, text = getGuiText(auto)
	check("A: SurfaceGui rendered on the auto plate", gui ~= nil)
	check("A: plate text rendered", text == "SUPRA", text)
	check("A: plate GUI visible on the outward Back face", gui and gui.Enabled == true and gui.Face == Enum.NormalId.Back)
	local style = DealershipConfig.GetLicensePlateStyleById("MidnightGold")
	check("A: plate uses the saved style colour", auto and auto.Color == style.BgColor)
	check("A: auto plate dot is welded at bumper height (within 1 stud of bumper raycast hit)",
		auto ~= nil and vnear(auto.Position, V3.new(0, 4.2, REAR_Z + 0.04), 0.35), auto and tostring(auto.Position))

	-- The 0.85s retry that DealershipServer runs: must update in place, not duplicate.
	DealershipConfig.ApplyLicensePlate(car, "SUPRA", "MidnightGold", false, 0, 0, 0, 0)
	local autos = 0
	for _, d in ipairs(car:GetDescendants()) do
		if d.Name == "AutoCustomLicensePlate" then
			autos += 1
		end
	end
	check("A: retry does not duplicate the auto plate", autos == 1, autos)
	local gui2, text2 = getGuiText(auto)
	check("A: retry keeps the text", text2 == "SUPRA", text2)
	check("A: retry keeps the GUI unique", auto and #auto:GetChildren() == 2, auto and #auto:GetChildren())
	check("A: retry keeps a single weld", auto and #weldsOn(auto) == 1, auto and #weldsOn(auto))

	-- Respawning the same car with a DIFFERENT saved plate must fully replace text + style.
	DealershipConfig.ApplyLicensePlate(car, "RACER1", "CarbonRace", false, 0, 0, 0, 0)
	local _, text3 = getGuiText(auto)
	check("A: re-apply updates the text", text3 == "RACER1", text3)
	check("A: re-apply updates the style colour", auto.Color == DealershipConfig.GetLicensePlateStyleById("CarbonRace").BgColor)
end

-- Scenario B: saved position/tilt offsets must move the plate on the spawned car.
do
	local fixture = makeSpawnedCar(false)
	local car = fixture.car
	DealershipConfig.ApplyLicensePlate(car, "OFFSET", "ClassicWhite", false, 0, 0, 0, 0)
	local auto = car:FindFirstChild("AutoCustomLicensePlate")
	local basePos = auto.Position
	local baseCF = CF.new(basePos) * (auto.CFrame - auto.Position)

	DealershipConfig.ApplyLicensePlate(car, "OFFSET", "ClassicWhite", false, 0.6, 0.3, 0.2, 12)
	local expected = baseCF * CF.new(0.6, 0.3, 0.2) * CF.Angles(math.rad(12), 0, 0)
	check("B: saved X/Y/Z offsets move the spawned auto plate", vnear(auto.Position, expected.Position, 0.02),
		string.format("got %s expected %s (base %s)", tostring(auto.Position), tostring(expected.Position), tostring(basePos)))
	check("B: saved tilt rotates the spawned auto plate", vnear(auto.CFrame.LookVector, expected.LookVector, 0.02),
		string.format("got look %s expected %s", tostring(auto.CFrame.LookVector), tostring(expected.LookVector)))
	-- and the weld must hold the plate at the offset pose, not snap it back to the bumper
	local weld = nil
	for _, c in ipairs(auto:GetChildren()) do
		if c.ClassName == "WeldConstraint" then
			weld = c
		end
	end
	weldEnforce(weld)
	check("B: weld keeps the plate at the offset pose after the move", vnear(auto.Position, expected.Position, 0.02), tostring(auto.Position))

	-- the 0.85s retry must be idempotent (no drift)
	DealershipConfig.ApplyLicensePlate(car, "OFFSET", "ClassicWhite", false, 0.6, 0.3, 0.2, 12)
	check("B: retry is idempotent", vnear(auto.Position, expected.Position, 0.02), tostring(auto.Position))
end

-- Scenario C: car WITH a built-in plate part welded by a WeldConstraint.
do
	local fixture = makeSpawnedCar(true, "WeldConstraint")
	local car = fixture.car
	local plate = fixture.plate
	DealershipConfig.ApplyLicensePlate(car, "BUILTIN", "SunsetGold", false, 0.4, 0, 0.1, 0)
	check("C: no auto plate added when the car has its own plate", car:FindFirstChild("AutoCustomLicensePlate") == nil)
	local gui, text = getGuiText(plate)
	check("C: built-in plate gets the SurfaceGui", gui ~= nil)
	check("C: built-in plate text rendered", text == "BUILTIN", text)
	check("C: built-in plate moved by the X offset", near(plate.Position.X, 0.4, 0.05), tostring(plate.Position))
	local weld = fixture.bumper:FindFirstChild("PlateWeld")
	weldEnforce(weld)
	check("C: weld keeps the built-in plate at the offset pose", near(plate.Position.X, 0.4, 0.05), tostring(plate.Position))
end

-- Scenario D: car WITH a built-in plate part driven by a Motor6D (A-Chassis style joint).
do
	local fixture = makeSpawnedCar(true, "Motor6D")
	local car = fixture.car
	local plate = fixture.plate
	DealershipConfig.ApplyLicensePlate(car, "JOINT", "JDMGreen", false, 0, 0.2, 0, 0)
	check("D: built-in plate moved via Motor6D C0", near(plate.Position.Y, 4.4, 0.05), tostring(plate.Position))
end

-- Scenario E: preview mode (workshop clone) stays anchored and does not weld.
do
	local fixture = makeSpawnedCar(false)
	local car = fixture.car
	for _, d in ipairs(car:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
		end
	end
	DealershipConfig.ApplyLicensePlate(car, "PREVIEW", "ClassicWhite", true, 0, 0, 0, 0)
	local auto = car:FindFirstChild("AutoCustomLicensePlate")
	check("E: preview mounts an anchored auto plate", auto ~= nil and auto.Anchored == true)
	local previewWelds = 0
	for _, c in ipairs(auto:GetChildren()) do
		if c.ClassName == "WeldConstraint" then
			previewWelds += 1
		end
	end
	check("E: preview adds no weld", previewWelds == 0, previewWelds)
	local gui, text = getGuiText(auto)
	check("E: preview renders the text", gui ~= nil and text == "PREVIEW", text)
end

-- ============================================================================
-- PART 3: PlayerDataManager round trip (save -> new session -> read)
-- ============================================================================
local function fakePlayer(userId, name)
	local player = {
		UserId = userId,
		Name = name,
		Parent = services["Players"],
		_children = {},
	}
	function player:FindFirstChild(n)
		for _, c in ipairs(self._children) do
			if rawget(c._props, "Name") == n then
				return c
			end
		end
		return nil
	end
	return player
end

local function makeLeaderstats(player)
	local folder = Instance.new("Folder")
	folder.Name = "leaderstats"
	folder._children = {}
	rawset(folder._props, "Parent", player)
	table.insert(player._children, folder)
	return folder
end

do
	-- Instance.new("Folder"/"IntValue") must behave like instances for createLeaderstats
	local realNew = Instance.new
	Instance.new = function(className)
		local node = realNew(className)
		if className == "IntValue" then
			rawget(node, "_props").Value = 0
			node.Changed = Signal()
		end
		return node
	end

	local p1 = fakePlayer(111, "Tester")
	PlayerDataManager.LoadPlayer(p1)
	check("P: new profile loaded", PlayerDataManager.WaitForPlayerData(p1, 1) == true)
	PlayerDataManager.GrantVehicle(p1, "Toyota Supra GR 2024")
	PlayerDataManager.SetVehiclePlate(p1, "Toyota Supra GR 2024", "SUPRA", "ObsidianBlack", 0.25, -0.1, 0.05, 8)
	local saved = PlayerDataManager.SavePlayer(p1)
	check("P: SavePlayer returns true", saved == true)
	check("P: DataStore payload keeps VehiclePlates", type(store["Player_111"]) == "table" and type(store["Player_111"].VehiclePlates) == "table")
	check("P: payload stores the plate under the vehicle Id", store["Player_111"].VehiclePlates["Toyota Supra GR 2024"] ~= nil)
	PlayerDataManager.RemovePlayer(p1)

	-- New session
	local p2 = fakePlayer(111, "Tester")
	PlayerDataManager.LoadPlayer(p2)
	PlayerDataManager.WaitForPlayerData(p2, 1)
	local loaded = PlayerDataManager.GetVehiclePlate(p2, "Toyota Supra GR 2024")
	check("P: plate text survives a rejoin", loaded.Text == "SUPRA", loaded.Text)
	check("P: plate style survives a rejoin", loaded.Style == "ObsidianBlack", loaded.Style)
	check("P: plate offsets survive a rejoin",
		near(loaded.PosX, 0.25) and near(loaded.PosY, -0.1) and near(loaded.PosZ, 0.05) and near(loaded.Tilt, 8),
		string.format("%.2f %.2f %.2f %.0f", loaded.PosX, loaded.PosY, loaded.PosZ, loaded.Tilt))
	check("P: an un-plated owned car still returns the default plate", PlayerDataManager.GetVehiclePlate(p2, "911").Text == "")
	PlayerDataManager.RemovePlayer(p2)
	Instance.new = realNew
end

print(string.format("\n%d passed, %d failed", passes, fails))
if fails > 0 then
	error(string.format("%d plate persistence check(s) failed", fails))
end
