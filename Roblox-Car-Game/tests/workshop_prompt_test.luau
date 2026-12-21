-- Mirrors the workshop prompt gate in CustomizationServer.server.luau.
-- Proves the prompt appears once, only opens on request, and clears correctly.

local hideCount, showCount, openCount = 0, 0, 0
local promptVisible = {}
local pending = {}
local active = {}
local cooldown = {}
local now = 0

local function hidePrompt(uid)
	if promptVisible[uid] then
		promptVisible[uid] = nil
		hideCount += 1
	end
end

local function clearPending(uid)
	pending[uid] = nil
	hidePrompt(uid)
end

-- one tick of the detection loop for one player
local function tick(uid, state)
	if active[uid] then
		return "session"
	end
	if cooldown[uid] and now < cooldown[uid] then
		clearPending(uid)
		return "cooldown"
	end
	if not state.insidePad then
		clearPending(uid)
		return "outside"
	end
	if not (state.owned and state.carModel and state.vehicleId) then
		clearPending(uid)
		return "not-owned"
	end

	local padAutoOpens = state.autoOpen == true
	if not padAutoOpens then
		local p = pending[uid]
		local accepted = p
			and p.Requested == true
			and p.VehicleModel == state.carModel
			and p.VehicleId == state.vehicleId
		if not accepted then
			if not p or p.VehicleId ~= state.vehicleId or p.VehicleModel ~= state.carModel then
				pending[uid] = { VehicleId = state.vehicleId, VehicleModel = state.carModel, SeatPart = state.seat }
				promptVisible[uid] = true
				showCount += 1
			end
			return "prompt"
		end
		pending[uid] = nil
		hidePrompt(uid)
	else
		pending[uid] = nil
		hidePrompt(uid)
	end

	active[uid] = { VehicleId = state.vehicleId, Model = state.carModel }
	openCount += 1
	return "opened"
end

local function onRequest(uid, state)
	if active[uid] then
		return
	end
	local p = pending[uid]
	if not p then
		return
	end
	if not state.seatedSameSeat or not state.insidePad or not state.carModel then
		clearPending(uid)
		return
	end
	p.Requested = true
end

local function onExit(uid)
	active[uid] = nil
	pending[uid] = nil
	hidePrompt(uid)
	cooldown[uid] = now + 5
end

local fails = 0
local function check(label, cond)
	if cond then
		print("PASS  " .. label)
	else
		fails += 1
		print("FAIL  " .. label)
	end
end

local uid = 42
local seated = { insidePad = true, owned = true, carModel = "R8", vehicleId = "audi_r8", seat = "Seat", seatedSameSeat = true }

-- 1. Drive in: prompt shows once and does not spam every tick
check("first tick offers the prompt", tick(uid, seated) == "prompt" and showCount == 1)
check("second tick does not re-offer", tick(uid, seated) == "prompt" and showCount == 1)
check("still no workshop without a press", openCount == 0)

-- 2. Press E: opens on the next tick, exactly once
onRequest(uid, seated)
local hidesBefore = hideCount
check("request opens the workshop", tick(uid, seated) == "opened" and openCount == 1)
check("prompt hidden when the workshop opens", promptVisible[uid] == nil and hideCount > hidesBefore)

-- 3. While a session is active nothing re-triggers
check("active session blocks re-entry", tick(uid, seated) == "session")

-- 4. Exit: cooldown suppresses the prompt
onExit(uid)
check("exit clears prompt", promptVisible[uid] == nil)
check("cooldown blocks the prompt", tick(uid, seated) == "cooldown")
now = now + 5.5
check("prompt returns after cooldown", tick(uid, seated) == "prompt")

-- 5. Driving out with the prompt up clears it
check("leaving the pad clears the prompt", tick(uid, { insidePad = false }) == "outside")
check("prompt gone after leaving", promptVisible[uid] == nil and pending[uid] == nil)

-- 6. A stale press cannot open after leaving
onRequest(uid, { insidePad = false, seatedSameSeat = true })
check("press outside the pad opens nothing", tick(uid, { insidePad = false }) == "outside" and openCount == 1)

-- 7. Press with no pending prompt does nothing
local uid2 = 7
onRequest(uid2, seated)
check("press without prompt opens nothing", tick(uid2, seated) ~= "opened" and openCount == 1)

-- 8. Not-owned car never prompts
local uid3 = 8
check("unowned car never prompts", tick(uid3, { insidePad = true, owned = false, carModel = "X", vehicleId = "x" }) == "not-owned" and promptVisible[uid3] == nil)

-- 9. AutoOpen attribute restores instant opening
local uid4 = 9
local autoState = { insidePad = true, owned = true, carModel = "R8", vehicleId = "audi_r8", seat = "Seat", autoOpen = true }
check("AutoOpen = true still opens instantly", tick(uid4, autoState) == "opened")

print(fails == 0 and "ALL WORKSHOP PROMPT CHECKS PASS" or (fails .. " FAILURES"))
