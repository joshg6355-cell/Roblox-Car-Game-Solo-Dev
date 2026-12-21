-- Destination in Roblox Studio: ReplicatedStorage > ModuleScript named "AdminConfig"
--[[
	============================================================================
	JG MOTORSPORTS — ADMIN CONFIG
	============================================================================
	Shared by AdminServer (authority) and AdminClient (panel).

	WHO IS THE OWNER
	----------------
	1. The person who owns/published this place is always the Owner.
	   (game.CreatorType == User, so game.CreatorId is your UserId.)
	2. Anyone listed in OwnerUserIds below is also an Owner.
	3. Anyone listed in OwnerNames is an Owner (name match, case-insensitive).
	4. In Studio, the play-tester gets Owner access when StudioFullAccess is
	   true, so you can test the panel before publishing.

	Everyone else needs an explicit grant. The Owner grants Admin or Mod from
	the ACCESS tab; grants persist in a DataStore across servers.

	To find your UserId: Roblox profile URL is roblox.com/users/<UserId>/profile
	============================================================================
]]

local AdminConfig = {}

-- ============================================================================
-- OWNER IDENTITIES
-- ============================================================================
-- Add your UserId here if you want to be sure (e.g. { 123456789 }).
AdminConfig.OwnerUserIds = {}
-- Optional usernames, handy while testing.
AdminConfig.OwnerNames = {}
-- Studio play-testing should not require a published owner.
AdminConfig.StudioFullAccess = true

-- ============================================================================
-- PANEL
-- ============================================================================
AdminConfig.PanelKey = Enum.KeyCode.F2
AdminConfig.GuiDisplayOrder = 130
AdminConfig.MaxCash = 1_000_000_000
AdminConfig.MoneyPresets = {
	{ Label = "1K", Amount = 1_000 },
	{ Label = "10K", Amount = 10_000 },
	{ Label = "100K", Amount = 100_000 },
	{ Label = "1M", Amount = 1_000_000 },
}

-- ============================================================================
-- RANKS
-- ============================================================================
AdminConfig.RankLevels = {
	Mod = 1,
	Admin = 2,
	Owner = 3,
}
-- Highest first, for lists and chips
AdminConfig.RankOrder = { "Owner", "Admin", "Mod" }

-- Which rank may use which panel tab. The server checks the same table before
-- running any action, so editing this actually removes the ability too.
AdminConfig.Features = {
	Money = { Owner = true, Admin = true, Mod = false },
	Garage = { Owner = true, Admin = true, Mod = false },
	Player = { Owner = true, Admin = true, Mod = true },
	Access = { Owner = true, Admin = false, Mod = false },
	Server = { Owner = true, Admin = true, Mod = false },
}

function AdminConfig.rankLevel(rank: string?): number
	if not rank then
		return 0
	end
	return AdminConfig.RankLevels[rank] or 0
end

function AdminConfig.rankAllows(rank: string?, feature: string): boolean
	local row = AdminConfig.Features[feature]
	if not row or not rank then
		return false
	end
	return row[rank] == true
end

-- Human label used in the panel badge
function AdminConfig.rankLabel(rank: string?): string
	if rank == "Owner" then
		return "OWNER ACCESS"
	elseif rank == "Admin" then
		return "ADMIN ACCESS"
	elseif rank == "Mod" then
		return "MODERATOR ACCESS"
	end
	return "NO ACCESS"
end

return AdminConfig
