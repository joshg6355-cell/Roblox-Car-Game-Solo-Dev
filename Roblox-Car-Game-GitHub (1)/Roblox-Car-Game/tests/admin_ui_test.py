#!/usr/bin/env python3
"""Runs the real AdminClient UI against a mocked Roblox API.

The panel is pure UI construction, so a wrong property type (UDim where UDim2
is required, a number where a Player object is expected) only shows up at
runtime in Studio. This harness stubs Instance/UDim2/Color3/Enum/TweenService
with *type-checked* properties, loads the actual AdminConfig + AdminClient
source, opens the panel and clicks every control on every tab.

Run: python3 tools/admin_ui_test.py
"""

import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SCRIPTS = ROOT / "roblox/StarterPlayer/StarterPlayerScripts"
CONFIG = ROOT / "roblox/ReplicatedStorage/AdminConfig.luau"
CLIENT = SCRIPTS / "AdminClient.client.luau"
SERVER = ROOT / "roblox/ServerScriptService/AdminServer.server.luau"

PRELUDE = r"""
-- ============================================================================
-- MOCK ROBLOX (type-checked properties, like the real engine)
-- ============================================================================
local failures = 0
local function check(label, condition, detail)
	if condition then
		print("PASS  " .. label)
	else
		failures += 1
		print("FAIL  " .. label)
		if detail ~= nil then
			print("      " .. tostring(detail))
		end
	end
end

local function tag(value)
	if type(value) == "table" and value.__tag then
		return value.__tag
	end
	return type(value)
end

local UDim = {}
function UDim.new(scale, offset)
	return { __tag = "UDim", Scale = scale or 0, Offset = offset or 0 }
end

local UDim2 = {}
function UDim2.new(xScale, xOffset, yScale, yOffset)
	return {
		__tag = "UDim2",
		X = { Scale = xScale or 0, Offset = xOffset or 0 },
		Y = { Scale = yScale or 0, Offset = yOffset or 0 },
	}
end
function UDim2.fromScale(x, y) return UDim2.new(x, 0, y, 0) end
function UDim2.fromOffset(x, y) return UDim2.new(0, x, 0, y) end

local Vector2 = {}
function Vector2.new(x, y) return { __tag = "Vector2", X = x or 0, Y = y or 0 } end

local Color3 = {}
function Color3.new(r, g, b) return { __tag = "Color3", R = r, G = g, B = b } end
function Color3.fromRGB(r, g, b) return Color3.new(r, g, b) end

local ColorSequence = {}
function ColorSequence.new(a, b)
	return { __tag = "ColorSequence" }
end
local ColorSequenceKeypoint = { new = function() return { __tag = "ColorSequenceKeypoint" } end }

local TweenInfo = { new = function() return { __tag = "TweenInfo" } end }

-- Enum.X.Y builds itself on demand
local Enum = setmetatable({}, {
	__index = function(store, groupName)
		local group = setmetatable({}, {
			__index = function(items, itemName)
				local item = { __tag = "EnumItem", Name = itemName, EnumType = groupName }
				rawset(items, itemName, item)
				return item
			end,
		})
		rawset(store, groupName, group)
		return group
	end,
})

local RULES = {
	Size = "UDim2", Position = "UDim2", CanvasSize = "UDim2", CellSize = "UDim2", CellPadding = "UDim2",
	AnchorPoint = "Vector2", MinSize = "Vector2", MaxSize = "Vector2",
	CornerRadius = "UDim", Padding = "UDim", PaddingLeft = "UDim", PaddingRight = "UDim",
	PaddingTop = "UDim", PaddingBottom = "UDim",
	BackgroundColor3 = "Color3", TextColor3 = "Color3", Color = "Color3",
	PlaceholderColor3 = "Color3", ScrollBarImageColor3 = "Color3", TextStrokeColor3 = "Color3",
	ImageColor3 = "Color3",
	Text = "string", PlaceholderText = "string", Name = "string", Image = "string",
	BackgroundTransparency = "number", TextTransparency = "number", Transparency = "number",
	Thickness = "number", TextSize = "number", ZIndex = "number", LayoutOrder = "number",
	Rotation = "number", ScrollBarThickness = "number", ScrollBarImageTransparency = "number",
	BorderSizePixel = "number", DisplayOrder = "number", ImageTransparency = "number",
	Visible = "boolean", Active = "boolean", AutoButtonColor = "boolean",
	ClipsDescendants = "boolean", ClearTextOnFocus = "boolean", RichText = "boolean",
	Enabled = "boolean", TextScaled = "boolean", TextWrapped = "boolean", Selectable = "boolean",
	Font = "EnumItem", TextXAlignment = "EnumItem", TextYAlignment = "EnumItem",
	TextTruncate = "EnumItem", TextWrap = "EnumItem", ScrollingDirection = "EnumItem",
	AutomaticCanvasSize = "EnumItem", FillDirection = "EnumItem", SortOrder = "EnumItem",
	VerticalAlignment = "EnumItem", HorizontalAlignment = "EnumItem",
	ApplyStrokeMode = "EnumItem", ScaleType = "EnumItem", SizeConstraint = "EnumItem",
}

local function validate(className, key, value)
	if value == nil then
		return
	end
	local expected = RULES[key]
	if not expected then
		return
	end
	if key == "Color" and className == "UIGradient" then
		expected = "ColorSequence"
	end
	local actual = tag(value)
	if actual ~= expected then
		error(string.format("Unable to assign property %s. %s expected, got %s", key, expected, actual), 3)
	end
end

local function newSignal()
	local signal = { handlers = {} }
	function signal:Connect(fn)
		table.insert(self.handlers, fn)
		return { Disconnect = function() end, Connected = true }
	end
	function signal:Once(fn)
		local connection
		connection = self:Connect(function(...)
			connection:Disconnect()
			fn(...)
		end)
		return connection
	end
	function signal:Fire(...)
		for _, fn in ipairs(self.handlers) do
			fn(...)
		end
	end
	return signal
end

local GUI_CLASSES = {
	Frame = true, TextButton = true, TextLabel = true, TextBox = true,
	ScrollingFrame = true, ImageLabel = true, ImageButton = true,
}

local instanceCount = 0

local function newInstance(className)
	instanceCount += 1
	local props = { Name = className }
	local children = {}
	local events = {}
	local attributes = {}
	local methods = {}

	local proxy = {}

	function methods.GetChildren()
		local copy = {}
		for index, child in ipairs(children) do
			copy[index] = child
		end
		return copy
	end

	function methods.GetDescendants()
		local all = {}
		for _, child in ipairs(children) do
			table.insert(all, child)
			for _, deeper in ipairs(child:GetDescendants()) do
				table.insert(all, deeper)
			end
		end
		return all
	end

	function methods.FindFirstChild(self, name)
		for _, child in ipairs(children) do
			if child.Name == name then
				return child
			end
		end
		return nil
	end

	function methods.FindFirstChildOfClass(self, class)
		for _, child in ipairs(children) do
			if child.ClassName == class then
				return child
			end
		end
		return nil
	end

	function methods.WaitForChild(self, name)
		return methods.FindFirstChild(self, name)
	end

	function methods.IsA(self, class)
		if class == className or class == "Instance" then
			return true
		end
		if GUI_CLASSES[className] and (class == "GuiObject" or class == "GuiBase2d") then
			return true
		end
		if className == "ScreenGui" and class == "LayerCollector" then
			return true
		end
		return false
	end

	function methods.Destroy(self)
		local parent = props.Parent
		if parent then
			local siblings = parent._children
			for index = #siblings, 1, -1 do
				if siblings[index] == proxy then
					table.remove(siblings, index)
				end
			end
		end
		props.Parent = nil
	end

	function methods.GetPropertyChangedSignal(self, name)
		local key = "prop:" .. name
		if not events[key] then
			events[key] = newSignal()
		end
		return events[key]
	end

	function methods.GetAttributeChangedSignal(self, name)
		local key = "attr:" .. name
		if not events[key] then
			events[key] = newSignal()
		end
		return events[key]
	end

	function methods.GetAttribute(self, name)
		return attributes[name]
	end

	function methods.SetAttribute(self, name, value)
		attributes[name] = value
	end

	local EVENT_NAMES = {
		Activated = true, MouseEnter = true, MouseLeave = true, InputBegan = true,
		InputEnded = true, ChildAdded = true, ChildRemoved = true,
		DescendantAdded = true, DescendantRemoving = true, Changed = true,
		OnClientEvent = true, OnServerEvent = true,
	}

	local meta = {}
	meta.__index = function(_, key)
		if key == "__isInstance" then
			return true
		end
		if key == "ClassName" then
			return className
		end
		if key == "_children" then
			return children
		end
		if key == "Parent" then
			return props.Parent
		end
		if methods[key] then
			return methods[key]
		end
		if props[key] ~= nil then
			return props[key]
		end
		if EVENT_NAMES[key] then
			if not events[key] then
				events[key] = newSignal()
			end
			return events[key]
		end
		return nil
	end
	meta.__newindex = function(_, key, value)
		if key == "Parent" then
			local old = props.Parent
			if old and old ~= value then
				local siblings = old._children
				for index = #siblings, 1, -1 do
					if siblings[index] == proxy then
						table.remove(siblings, index)
					end
				end
			end
			props.Parent = value
			if value and value.__isInstance then
				table.insert(value._children, proxy)
			end
			return
		end
		validate(className, key, value)
		props[key] = value
		-- Like the engine: changing a property fires its Changed signal
		local signal = events["prop:" .. key]
		if signal then
			signal:Fire()
		end
	end

	setmetatable(proxy, meta)
	return proxy
end

local Instance = { new = function(class) return newInstance(class) end }

-- ============================================================================
-- TASK SCHEDULER
-- ============================================================================
local pending = {}
local delayed = {}
local clock = { t = 0 }

local task = {}
function task.spawn(fn, ...)
	local co = coroutine.create(fn)
	local ok, err = coroutine.resume(co, ...)
	if not ok then
		error(err, 0)
	end
	if coroutine.status(co) ~= "dead" then
		table.insert(pending, co)
	end
end
task.defer = task.spawn
function task.wait(seconds)
	coroutine.yield(seconds or 0)
	return seconds or 0
end
function task.delay(seconds, fn, ...)
	table.insert(delayed, { at = clock.t + (seconds or 0), fn = fn, args = { ... } })
end

local function step(dt)
	clock.t += dt or 0.25
	local active = pending
	pending = {}
	for _, co in ipairs(active) do
		if coroutine.status(co) ~= "dead" then
			local ok, err = coroutine.resume(co)
			if not ok then
				error("coroutine error: " .. tostring(err), 0)
			end
			if coroutine.status(co) ~= "dead" then
				table.insert(pending, co)
			end
		end
	end
	local due, keep = {}, {}
	for _, entry in ipairs(delayed) do
		if entry.at <= clock.t then
			table.insert(due, entry)
		else
			table.insert(keep, entry)
		end
	end
	delayed = keep
	for _, entry in ipairs(due) do
		task.spawn(entry.fn, table.unpack(entry.args))
	end
end

-- ============================================================================
-- SERVICES
-- ============================================================================
local services = {}
local game = {}
function game:GetService(name)
	if services[name] then
		return services[name]
	end
	error("service not mocked: " .. name)
end

local tweenService = {}
function tweenService:Create(target, info, properties)
	for key, value in pairs(properties) do
		validate(target.ClassName, key, value)
	end
	local tween = { Completed = newSignal() }
	function tween:Play() return true end
	function tween:Cancel() return true end
	return tween
end
services.TweenService = tweenService

local userInputService = { InputBegan = newSignal(), InputEnded = newSignal(), InputChanged = newSignal() }
services.UserInputService = userInputService

-- ============================================================================
-- MOCK PLAYER / GUI / REMOTES
-- ============================================================================
local mockPlayer = newInstance("Player")
mockPlayer.Name = "Owner"
mockPlayer.DisplayName = "Owner"
mockPlayer.UserId = 1

local mockPlayerGui = newInstance("PlayerGui")
mockPlayerGui.Name = "PlayerGui"
mockPlayerGui.Parent = mockPlayer

local playersService = { LocalPlayer = mockPlayer }
services.Players = playersService

local replicatedStorage = newInstance("ReplicatedStorage")
replicatedStorage.Name = "ReplicatedStorage"
services.ReplicatedStorage = replicatedStorage

local CALLS = {}
local callsByAction = {}

local function makeState()
	local state = {
		Players = {
			{ UserId = 1, Name = "Owner", Rank = "Owner", Cash = 1200, Owned = {} },
			{ UserId = 2, Name = "TestBuddy", Rank = "", Cash = 5000, Owned = { "porsche_911" } },
		},
		Catalog = {
			{ Id = "porsche_911", Name = "911", Brand = "PORSCHE", Price = 15000 },
			{ Id = "supra", Name = "Supra", Brand = "TOYOTA", Price = 60000 },
			{ Id = "m3", Name = "M3", Brand = "BMW", Price = 80000 },
		},
		Access = { { UserId = 3, Name = "Helper", Rank = "Mod" } },
		AccessSaved = true,
	}
	return state
end

local remotesFolder = newInstance("Folder")
remotesFolder.Name = "AdminRemotes"
remotesFolder.Parent = replicatedStorage

local function makeRemote(class, name)
	local remote = newInstance(class)
	remote.Name = name
	remote.Parent = remotesFolder
	return remote
end

local checkRemote = makeRemote("RemoteFunction", "AdminCheck")
function checkRemote.InvokeServer()
	return {
		Rank = "Owner",
		RankLabel = "OWNER ACCESS",
		CanUse = { Money = true, Garage = true, Player = true, Access = true, Server = true },
	}
end

local actionRemote = makeRemote("RemoteFunction", "AdminAction")
function actionRemote.InvokeServer(_, action, payload)
	table.insert(CALLS, { action = action, payload = payload })
	callsByAction[action] = (callsByAction[action] or 0) + 1
	if action == "GetState" then
		return { Ok = true, Message = "", State = makeState() }
	end
	return { Ok = true, Message = tostring(action) .. " ok", State = makeState() }
end

local adminEvent = makeRemote("RemoteEvent", "AdminEvent")
local announceRemote = makeRemote("RemoteEvent", "AdminAnnounce")
"""

DRIVER = r"""
-- ============================================================================
-- DRIVE THE PANEL
-- ============================================================================
local function settle(iterations)
	for _ = 1, iterations or 20 do
		step()
	end
end

local function contentButtons()
	local found = {}
	for _, child in ipairs(contentFrame:GetChildren()) do
		if child:IsA("TextButton") then
			table.insert(found, child)
		end
		for _, grandchild in ipairs(child:GetChildren()) do
			if grandchild:IsA("TextButton") then
				table.insert(found, grandchild)
			end
		end
	end
	return found
end

local function lastCall(action)
	for index = #CALLS, 1, -1 do
		if CALLS[index].action == action then
			return CALLS[index]
		end
	end
	return nil
end

local function findContentButton(text)
	for _, button in ipairs(contentButtons()) do
		if button.Text == text then
			return button
		end
	end
	return nil
end

settle(40)

check("owner sees the ADMIN launcher", launcher.Visible == true)
check("panel starts closed", overlay.Visible == false)

userInputService.InputBegan:Fire(
	{ KeyCode = Enum.KeyCode.F2, UserInputType = Enum.UserInputType.Keyboard },
	false
)
settle(4)
check("F2 opens the panel", overlay.Visible == true)
check("rank badge shows Owner access", rankBadgeLabel.Text == "OWNER ACCESS")
check("money tab renders controls", #contentButtons() > 4, "buttons: " .. #contentButtons())

for _, key in ipairs({ "Money", "Garage", "Player", "Access", "Server" }) do
	local button = sidebarButtons[key]
	check("sidebar offers " .. key, button ~= nil)
	if button then
		local ok, err = pcall(function() button.Activated:Fire() end)
		check(key .. " tab opens without error", ok, err)
		settle(2)
		check(key .. " tab renders controls", #contentButtons() > 0)
	end
end

-- Click every control on every tab; each click must not error
local clicked = 0
for _, key in ipairs({ "Money", "Garage", "Player", "Access", "Server" }) do
	local tabButton = sidebarButtons[key]
	if tabButton then
		tabButton.Activated:Fire()
		settle(2)
		local seen = {}
		for _ = 1, 20 do
			local nextButton = nil
			for _, candidate in ipairs(contentButtons()) do
				if not seen[candidate] then
					nextButton = candidate
					break
				end
			end
			if not nextButton then
				break
			end
			seen[nextButton] = true
			local ok, err = pcall(function() nextButton.Activated:Fire() end)
			check(key .. " control '" .. tostring(nextButton.Text) .. "' works", ok, err)
			clicked += 1
			settle(1)
		end
	end
end
check("every tab produced clickable controls", clicked >= 20, "clicks: " .. clicked)

-- ---------------------------------------------------------------------------
-- Targeted flows
-- ---------------------------------------------------------------------------
-- Switch target to TestBuddy, then give money
local switched = false
for _, button in ipairs(contentButtons()) do
	if button.Text == "TESTBUDDY" then
		button.Activated:Fire()
		switched = true
		break
	end
end
-- The target bar is outside contentFrame, so search the whole card
if not switched then
	for _, descendant in ipairs(card:GetDescendants()) do
		if descendant:IsA("TextButton") and descendant.Text == "TESTBUDDY" then
			descendant.Activated:Fire()
			switched = true
			break
		end
	end
end
check("can switch the target to another player", switched)

sidebarButtons.Money.Activated:Fire()
settle(2)
check("balance follows the selected target", balanceLabel.Text == "$5,000", balanceLabel.Text)

local beforeCalls = #CALLS
local preset = findContentButton("GIVE 1K")
check("money preset exists", preset ~= nil)
if preset then
	preset.Activated:Fire()
	settle(2)
	local last = lastCall("GiveCash")
	check("preset targets the selected player", last ~= nil and last.payload.Target == 2,
		last and tostring(last.payload.Target))
	check("preset gives 1000", last ~= nil and last.payload.Amount == 1000,
		last and tostring(last.payload.Amount))
	check("a call was recorded", #CALLS > beforeCalls)
end

-- Garage: grant a car the target does not own
sidebarButtons.Garage.Activated:Fire()
settle(2)
local grantCar = nil
for _, button in ipairs(contentButtons()) do
	if button.Text == "GRANT" then
		grantCar = button
		break
	end
end
check("garage offers a GRANT button", grantCar ~= nil)
if grantCar then
	local ok, err = pcall(function() grantCar.Activated:Fire() end)
	check("granting a car works", ok, err)
	local last = lastCall("GrantVehicle")
	check("grant names a catalog car", last ~= nil and type(last.payload.VehicleId) == "string",
		last and tostring(last.payload.VehicleId))
	check("grant targets the selected player", last ~= nil and last.payload.Target == 2,
		last and tostring(last.payload.Target))
end

sidebarButtons.Garage.Activated:Fire()
settle(2)
local removeCar = nil
for _, button in ipairs(contentButtons()) do
	if button.Text == "REMOVE" then
		removeCar = button
		break
	end
end
check("garage offers REMOVE for an owned car", removeCar ~= nil)
if removeCar then
	removeCar.Activated:Fire()
	settle(2)
	local last = lastCall("RemoveVehicle")
	check("removing a car works", last ~= nil)
end

-- Access tab: grant by username
sidebarButtons.Access.Activated:Fire()
settle(2)
local nameBox = nil
for _, child in ipairs(contentFrame:GetChildren()) do
	if child.ClassName == "TextBox" then
		nameBox = child
		break
	end
end
check("access tab has a username box", nameBox ~= nil)
if nameBox then
	nameBox.Text = "NewHelper"
	local grant = nil
	for _, button in ipairs(contentButtons()) do
		if string.match(button.Text, "^GRANT %u+ ACCESS$") then
			grant = button
			break
		end
	end
	check("grant button exists", grant ~= nil)
	if grant then
		local ok, err = pcall(function() grant.Activated:Fire() end)
		check("grant access works", ok, err)
		local last = lastCall("GrantAccess")
		check("grant sends the typed username", last ~= nil and last.payload.Name == "NewHelper",
			last and tostring(last.payload.Name))
		check("grant sends a valid rank", last ~= nil and (last.payload.Rank == "Mod" or last.payload.Rank == "Admin"),
			last and tostring(last.payload.Rank))
		check("username box clears after granting", nameBox.Text == "", nameBox.Text)
	end
end

-- Server tab: broadcast
sidebarButtons.Server.Activated:Fire()
settle(2)
local messageBox = nil
for _, child in ipairs(contentFrame:GetChildren()) do
	if child.ClassName == "TextBox" then
		messageBox = child
		break
	end
end
check("server tab has a message box", messageBox ~= nil)
if messageBox then
	messageBox.Text = "Server restarting in 5 minutes"
	local broadcast = findContentButton("BROADCAST TO SERVER")
	check("broadcast button exists", broadcast ~= nil)
	if broadcast then
		broadcast.Activated:Fire()
		settle(2)
		local last = lastCall("Announce")
		check("broadcast sends the message",
			last ~= nil and last.payload.Message == "Server restarting in 5 minutes",
			last and tostring(last.payload.Message))
	end
end

-- Revoking access must reach the server with the right user id
sidebarButtons.Access.Activated:Fire()
settle(2)
local revoke = nil
for _, descendant in ipairs(contentFrame:GetDescendants()) do
	if descendant:IsA("TextButton") and descendant.Text == "✕" then
		revoke = descendant
		break
	end
end
check("access rows have a revoke button", revoke ~= nil)
if revoke then
	revoke.Activated:Fire()
	settle(2)
	local last = lastCall("RevokeAccess")
	check("revoke sends the stored user id",
		last ~= nil and last.payload.UserId == 3,
		last and tostring(last.payload.UserId))
end

-- ---------------------------------------------------------------------------
-- Focus modes (showroom / workshop) hide the admin ScreenGui. The panel must
-- close itself, refuse to open while hidden, and return closed afterwards.
-- ---------------------------------------------------------------------------
check("panel is open before entering a focus mode", isOpen == true)
screenGui.Enabled = false
settle(2)
check("hiding the admin GUI closes the panel", isOpen == false)
check("overlay hides with the admin GUI", overlay.Visible == false)

-- F2 while hidden must be ignored (otherwise it pops open on exit)
userInputService.InputBegan:Fire(
	{ KeyCode = Enum.KeyCode.F2, UserInputType = Enum.UserInputType.Keyboard },
	false
)
settle(2)
check("F2 does nothing while the showroom/workshop is open", isOpen == false)

screenGui.Enabled = true
settle(2)
check("admin GUI comes back after leaving the focus mode", launcher.Visible == true)
check("panel does not pop open by itself on exit", isOpen == false and overlay.Visible == false)

launcher.Activated:Fire()
settle(2)
check("panel opens again after leaving the focus mode", isOpen == true and overlay.Visible == true)

userInputService.InputBegan:Fire(
	{ KeyCode = Enum.KeyCode.F2, UserInputType = Enum.UserInputType.Keyboard },
	false
)
settle(2)
check("F2 closes the panel", isOpen == false)

-- Closing and reopening must not leak or error
local okClose, closeErr = pcall(function() closeButton.Activated:Fire() end)
check("panel closes", okClose, closeErr)
settle(4)
check("overlay hides after closing", overlay.Visible == false)
launcher.Activated:Fire()
settle(3)
check("panel reopens from the ADMIN button", overlay.Visible == true)

-- Announcement banner for everyone (no admin rank needed)
announceRemote.OnClientEvent:Fire("Double cash weekend!")
settle(2)
check("announcement banner shows text", bannerText.Text == "Double cash weekend!", bannerText.Text)
check("announcement banner is visible", banner.Visible == true)

-- ---------------------------------------------------------------------------
-- Payload sanity: the server expects UserIds and real vehicle ids
-- ---------------------------------------------------------------------------
local moneyCalls, garageCalls, accessCalls, announceCalls = 0, 0, 0, 0
local badPayloads = {}
for _, call in ipairs(CALLS) do
	if call.action == "GiveCash" or call.action == "SetCash" then
		moneyCalls += 1
		if type(call.payload.Target) ~= "number" then
			table.insert(badPayloads, call.action .. " target is " .. type(call.payload.Target))
		end
		if type(call.payload.Amount) ~= "number" or call.payload.Amount <= 0 then
			table.insert(badPayloads, call.action .. " amount is " .. tostring(call.payload.Amount))
		end
	elseif call.action == "GrantVehicle" or call.action == "RemoveVehicle" then
		garageCalls += 1
		if type(call.payload.VehicleId) ~= "string" then
			table.insert(badPayloads, call.action .. " vehicle id is " .. type(call.payload.VehicleId))
		end
		if type(call.payload.Target) ~= "number" then
			table.insert(badPayloads, call.action .. " target is " .. type(call.payload.Target))
		end
	elseif call.action == "GrantAccess" then
		accessCalls += 1
		if call.payload.Rank ~= "Admin" and call.payload.Rank ~= "Mod" then
			table.insert(badPayloads, "GrantAccess rank is " .. tostring(call.payload.Rank))
		end
	elseif call.action == "Announce" then
		announceCalls += 1
	end
end

check("money actions were exercised", moneyCalls > 0, "calls: " .. moneyCalls)
check("garage actions were exercised", garageCalls > 0, "calls: " .. garageCalls)
check("no malformed action payloads", #badPayloads == 0, table.concat(badPayloads, "; "))


local actionNames = {}
for name in pairs(callsByAction) do
	table.insert(actionNames, name)
end
table.sort(actionNames)
print("ACTIONS " .. table.concat(actionNames, ","))
print("FAILCOUNT " .. failures)
print(failures == 0 and "ALL ADMIN UI CHECKS PASS" or (failures .. " FAILURES"))
"""


def main() -> int:
    config_src = CONFIG.read_text()
    client_src = CLIENT.read_text()

    # AdminConfig ends with `return AdminConfig`; turn it into a local handoff
    config_src, config_subs = re.subn(
        r"\nreturn AdminConfig\s*$", "\nAdminConfigModule = AdminConfig\n", config_src
    )
    assert config_subs == 1, "could not isolate the AdminConfig return"

    client_src, client_subs = re.subn(
        r"local AdminConfig = require\(ReplicatedStorage:WaitForChild\(\"AdminConfig\"\)\)",
        "local AdminConfig = AdminConfigModule",
        client_src,
    )
    assert client_subs == 1, "could not replace the AdminConfig require"

    harness = (
        PRELUDE
        + "\nlocal AdminConfigModule\n\n-- ===== real AdminConfig =====\n"
        + config_src
        + "\n-- ===== real AdminClient =====\n"
        + client_src
        + "\n"
        + DRIVER
    )

    target = Path("/tmp/admin_ui_test.luau")
    target.write_text(harness)

    luau = Path.home() / ".cache/freecode-deps/luau"
    result = subprocess.run([str(luau), str(target)], capture_output=True, text=True)
    print(result.stdout)
    if result.stderr.strip():
        print("STDERR:", result.stderr.strip()[:4000])

    if result.returncode != 0:
        print(f"HARNESS CRASHED (exit {result.returncode})")
        return 1

    if "ALL ADMIN UI CHECKS PASS" not in result.stdout:
        print("UI CHECKS FAILED")
        return 1

    # Cross-check every action the panel actually sends against the server
    server_handlers = set(re.findall(r"handlers\.(\w+) = function", SERVER.read_text()))
    server_handlers.update(re.findall(r"function handlers\.(\w+)\(", SERVER.read_text()))
    match = re.search(r"ACTIONS (.*)", result.stdout)
    sent = [a for a in (match.group(1).split(",") if match else []) if a]
    missing = [a for a in sent if a not in server_handlers]
    if missing:
        print(f"FAIL  panel sends actions the server does not handle: {missing}")
        return 1
    print(f"PASS  all {len(sent)} exercised actions exist on the server")
    print("ALL ADMIN UI CHECKS PASS")
    return 0


if __name__ == "__main__":
    sys.exit(main())
