--!strict
-- GachaOdds: bobot tier gacha setelah pity dan luck. Dipakai GachaTable di server untuk mengundi dan GachaPanel
-- untuk menampilkan peluang, jadi angka di layar selalu sama dengan peluang sebenarnya.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage:WaitForChild("Configs"):WaitForChild("Constants"))

local orderByTier: { [string]: number } = {}
for _, tier in Constants.PetTiers do
	orderByTier[tier.Id] = tier.Order
end

local pityOrder = orderByTier[Constants.GachaPityTierId]
local luckOrder = orderByTier[Constants.GachaLuckTierId]

local GachaOdds = {}

-- Atribut Player "Luck" dipasang server; perubahan dari client tidak sampai ke server.
function GachaOdds.GetLuck(player: Player): number
	local luck = player:GetAttribute("Luck")
	return if type(luck) == "number" and luck == luck then luck else 1
end

-- Bobot tiap tier (urutan sama dengan PetTiers) dan totalnya untuk undian berikutnya.
function GachaOdds.GetWeights(pity: number, luck: number): ({ number }, number)
	assert(luck == luck, "luck tidak boleh NaN")
	local multiplier = math.clamp(luck, 1, Constants.GachaMaxLuck)
	local guaranteed = pity + 1 >= Constants.GachaPityLimit
	local softSteps = math.max(0, pity - Constants.GachaSoftPityStart + 1)
	local softPity = 1 + softSteps * Constants.GachaSoftPityStep
	local weights: { number } = {}
	local total = 0
	for index, tier in Constants.PetTiers do
		local weight = tier.GachaWeight
		if tier.Order >= luckOrder then
			weight *= multiplier
		end
		if tier.Order >= pityOrder then
			weight *= softPity
		elseif guaranteed then
			weight = 0
		end
		weights[index] = weight
		total += weight
	end
	return weights, total
end

return table.freeze(GachaOdds)
