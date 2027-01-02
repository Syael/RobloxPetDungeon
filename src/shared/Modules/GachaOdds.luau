--!strict
-- GachaOdds: bobot tier satu telur gacha setelah pity dan luck. Dipakai GachaTable di server untuk mengundi dan GachaPanel
-- untuk menampilkan peluang, jadi angka di layar selalu sama dengan peluang sebenarnya.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage:WaitForChild("Configs"):WaitForChild("Constants"))

local orderByTier: { [string]: number } = {}
for _, tier in Constants.PetTiers do
	orderByTier[tier.Id] = tier.Order
end

local pityOrder = orderByTier[Constants.GachaPityTierId]
local luckOrder = orderByTier[Constants.GachaLuckTierId]

local eggsById: { [string]: Constants.GachaEgg } = {}
for _, egg in Constants.GachaEggs do
	eggsById[egg.Id] = egg
end

local GachaOdds = {}

function GachaOdds.GetEgg(eggId: string): Constants.GachaEgg?
	return eggsById[eggId]
end

-- Atribut Player "Luck" dipasang server; perubahan dari client tidak sampai ke server.
function GachaOdds.GetLuck(player: Player): number
	local luck = player:GetAttribute("Luck")
	return if type(luck) == "number" and luck == luck then luck else 1
end

-- Bobot tiap tier (urutan sama dengan PetTiers) dan totalnya untuk undian berikutnya.
-- pity diabaikan untuk telur tanpa HasPity.
function GachaOdds.GetWeights(egg: Constants.GachaEgg, pity: number, luck: number): ({ number }, number)
	assert(luck == luck, "luck tidak boleh NaN")
	local multiplier = math.clamp(luck, 1, Constants.GachaMaxLuck)
	local guaranteed = egg.HasPity and pity + 1 >= Constants.GachaPityLimit
	local softSteps = if egg.HasPity then math.max(0, pity - Constants.GachaSoftPityStart + 1) else 0
	local softPity = 1 + softSteps * Constants.GachaSoftPityStep
	local weights: { number } = {}
	local total = 0
	for index, tier in Constants.PetTiers do
		local weight = egg.Weights[tier.Id] or 0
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
