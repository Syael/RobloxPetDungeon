--!strict
-- Catalog: pencarian tier dan spesies dari Constants, serta format teks untuk UI.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage:WaitForChild("Constants"))
local PetCatalog = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("PetCatalog"))
local State = require(script.Parent.State)

local Catalog = {}

Catalog.Tiers = {} :: { [string]: Constants.PetTier }
for _, tier in Constants.PetTiers do
	Catalog.Tiers[tier.Id] = tier
end

Catalog.Species = {} :: { [string]: Constants.PetSpecies }
for _, species in Constants.PetSpecies do
	Catalog.Species[species.Id] = species
end

-- Nama spesies beserta ukuran dan mutasinya, misalnya "Giant Golden Moss Pup".
function Catalog.PetName(pet: State.Pet): string
	return PetCatalog.GetDisplayName(pet.SpeciesId, pet.MutationId, pet.SizeId)
end

function Catalog.TierName(tierId: string): string
	local tier = Catalog.Tiers[tierId]
	return if tier then tier.DisplayName else tierId
end

-- 1234567 -> "1,234,567"
function Catalog.Number(value: number): string
	local digits = string.format("%d", value)
	local grouped = string.gsub(string.reverse(digits), "(%d%d%d)", "%1,")
	local text = string.gsub(string.reverse(grouped), "^,", "")
	return text
end

function Catalog.Duration(seconds: number): string
	local total = math.max(0, math.ceil(seconds))
	local hours, minutes, rest = total // 3600, total % 3600 // 60, total % 60
	if hours > 0 then
		return if minutes > 0 then `{hours}h {minutes}m` else `{hours}h`
	elseif minutes > 0 then
		return if rest > 0 then `{minutes}m {rest}s` else `{minutes}m`
	end
	return `{rest}s`
end

-- Untuk waktu yang bisa berhari-hari: "3d 4h".
function Catalog.LongDuration(seconds: number): string
	local days = math.floor(math.max(0, seconds) / 86400)
	if days == 0 then
		return Catalog.Duration(seconds)
	end
	return `{days}d {math.floor(seconds % 86400 / 3600)}h`
end

-- Coins dan Shards gratis yang sudah didapat hari ini (UTC), dan detik sampai jatahnya dibuka lagi.
function Catalog.DailyEarned(profile: State.Profile): (number, number, number)
	local now = workspace:GetServerTimeNow()
	local resetIn = 86400 - now % 86400
	if now // 86400 > profile.DailyCoinDay then
		return 0, 0, resetIn
	end
	return profile.DailyCoinsEarned, profile.DailyShardsEarned, resetIn
end

-- Bobot per tier menjadi "Common 70% · Rare 30%", urut dari tier terendah.
function Catalog.Odds(weights: { [string]: number }): string
	local total = 0
	for _, weight in weights do
		total += weight
	end
	local parts: { string } = {}
	for _, tier in Constants.PetTiers do
		local weight = weights[tier.Id]
		if weight and weight > 0 then
			table.insert(parts, string.format("%s %.4g%%", tier.DisplayName, weight / total * 100))
		end
	end
	return table.concat(parts, " · ")
end

-- "Golden 2% · Crystal 1%", tanpa entri yang namanya dilewati.
function Catalog.WeightedOdds(entries: { Constants.WeightedId }, skipId: string): string
	local total = 0
	for _, entry in entries do
		total += entry.Weight
	end
	local parts: { string } = {}
	for _, entry in entries do
		if entry.Id ~= skipId and entry.Weight > 0 then
			table.insert(parts, string.format("%s %.4g%%", entry.Id, entry.Weight / total * 100))
		end
	end
	return table.concat(parts, " · ")
end

return table.freeze(Catalog)
