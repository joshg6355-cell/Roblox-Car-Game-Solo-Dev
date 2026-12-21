-- Destination in Roblox Studio: ReplicatedStorage > ModuleScript named "JobConfig"

local JobConfig = {}

JobConfig.PayIntervalSeconds = 60

export type JobRank = {
	Title: string,
	PayPerMinute: number,
	MinMinutes: number,
}

export type JobDefinition = {
	Id: string,
	Name: string,
	Tag: string,
	Description: string,
	AccentColor: Color3,
	TeleportPartName: string,
	Ranks: { JobRank },
}

JobConfig.Jobs = {
	{
		Id = "PizzaPlace",
		Name = "Pizza Place",
		Tag = "FOOD",
		Description = "Start at the register and work your way up to running the entire pizzeria.",
		AccentColor = Color3.fromRGB(238, 118, 72),
		TeleportPartName = "JobSpawn_PizzaPlace",
		Ranks = {
			{ Title = "Cashier", PayPerMinute = 500, MinMinutes = 0 },
			{ Title = "Cook", PayPerMinute = 725, MinMinutes = 3 },
			{ Title = "Pizza Boxer", PayPerMinute = 1000, MinMinutes = 8 },
			{ Title = "Delivery Driver", PayPerMinute = 1350, MinMinutes = 15 },
			{ Title = "Shift Supervisor", PayPerMinute = 1750, MinMinutes = 25 },
			{ Title = "Manager", PayPerMinute = 2300, MinMinutes = 40 },
		},
	},
	{
		Id = "AutoMechanic",
		Name = "Auto Mechanic",
		Tag = "GARAGE",
		Description = "Wrench on street builds and supercars until you run the performance shop.",
		AccentColor = Color3.fromRGB(96, 178, 255),
		TeleportPartName = "JobSpawn_AutoMechanic",
		Ranks = {
			{ Title = "Shop Apprentice", PayPerMinute = 700, MinMinutes = 0 },
			{ Title = "Tire & Lube Tech", PayPerMinute = 1000, MinMinutes = 3 },
			{ Title = "Diagnostic Tech", PayPerMinute = 1400, MinMinutes = 8 },
			{ Title = "Master Mechanic", PayPerMinute = 1850, MinMinutes = 15 },
			{ Title = "Performance Tuner", PayPerMinute = 2400, MinMinutes = 25 },
			{ Title = "Shop Director", PayPerMinute = 3100, MinMinutes = 40 },
		},
	},
	{
		Id = "CoffeeBarista",
		Name = "Coffee House",
		Tag = "CAFE",
		Description = "Brew espresso for the city and climb from dishwasher to cafe owner.",
		AccentColor = Color3.fromRGB(214, 162, 108),
		TeleportPartName = "JobSpawn_CoffeeBarista",
		Ranks = {
			{ Title = "Dishwasher", PayPerMinute = 350, MinMinutes = 0 },
			{ Title = "Counter Clerk", PayPerMinute = 500, MinMinutes = 3 },
			{ Title = "Barista", PayPerMinute = 700, MinMinutes = 8 },
			{ Title = "Lead Roaster", PayPerMinute = 950, MinMinutes = 15 },
			{ Title = "Cafe Supervisor", PayPerMinute = 1250, MinMinutes = 25 },
			{ Title = "Cafe Owner", PayPerMinute = 1650, MinMinutes = 40 },
		},
	},
	{
		Id = "LuxuryValet",
		Name = "Luxury Valet",
		Tag = "VIP",
		Description = "Park exotic supercars at the grand hotel and lead the entire VIP fleet.",
		AccentColor = Color3.fromRGB(196, 168, 255),
		TeleportPartName = "JobSpawn_LuxuryValet",
		Ranks = {
			{ Title = "Lot Attendant", PayPerMinute = 600, MinMinutes = 0 },
			{ Title = "Valet Runner", PayPerMinute = 875, MinMinutes = 3 },
			{ Title = "VIP Valet", PayPerMinute = 1200, MinMinutes = 8 },
			{ Title = "Concierge", PayPerMinute = 1600, MinMinutes = 15 },
			{ Title = "Head Valet", PayPerMinute = 2100, MinMinutes = 25 },
			{ Title = "Fleet Manager", PayPerMinute = 2750, MinMinutes = 40 },
		},
	},
	{
		Id = "PoliceDept",
		Name = "Police Department",
		Tag = "CITY",
		Description = "Serve on highway patrol and earn promotions all the way to Chief of Police.",
		AccentColor = Color3.fromRGB(82, 212, 152),
		TeleportPartName = "JobSpawn_PoliceDept",
		Ranks = {
			{ Title = "Cadet", PayPerMinute = 850, MinMinutes = 0 },
			{ Title = "Patrol Officer", PayPerMinute = 1200, MinMinutes = 3 },
			{ Title = "Detective", PayPerMinute = 1650, MinMinutes = 8 },
			{ Title = "Sergeant", PayPerMinute = 2150, MinMinutes = 15 },
			{ Title = "Lieutenant", PayPerMinute = 2750, MinMinutes = 25 },
			{ Title = "Chief of Police", PayPerMinute = 3600, MinMinutes = 40 },
		},
	},
}

function JobConfig.GetJobById(jobId: string?): JobDefinition?
	if type(jobId) ~= "string" then
		return nil
	end
	for _, job in ipairs(JobConfig.Jobs) do
		if job.Id == jobId then
			return job
		end
	end
	return nil
end

function JobConfig.GetRankInfo(jobId: string, totalMinutes: number): (number, JobRank?, JobRank?)
	local job = JobConfig.GetJobById(jobId)
	if not job or #job.Ranks == 0 then
		return 1, nil, nil
	end

	local mins = math.max(0, math.floor(totalMinutes or 0))
	local currentIndex = 1
	for i, rank in ipairs(job.Ranks) do
		if mins >= rank.MinMinutes then
			currentIndex = i
		else
			break
		end
	end

	local currentRank = job.Ranks[currentIndex]
	local nextRank = job.Ranks[currentIndex + 1]
	return currentIndex, currentRank, nextRank
end

return JobConfig
