--!strict
-- GachaTable: aturan peluang gacha, yaitu bobot tier, luck, soft/hard pity, dan pilihan spesies.
-- Tidak mengacak atau menyimpan data sendiri, supaya aturannya bisa dites dengan pasti.
-- Parameter alpha adalah angka acak dari 0 sampai kurang dari 1, misalnya Random:NextNumber().

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage.Constants)

local orderByTier: { [string]: number } = {}
local speciesByTier: { [string]: { string } } = {}
for _, tier in Constants.PetTiers do
	orderByTier[tier.Id] = tier.Order
	speciesByTier[tier.Id] = {}
end
for _, species in Constants.PetSpecies do
	table.insert(speciesByTier[species.TierId], species.Id)
end
for tierId, speciesIds in speciesByTier do
	assert(#speciesIds > 0, `Tier {tierId} belum punya spesies`)
end

-- Hasil fuse (Ancient dan DemiGod) dilarang keluar dari gacha.
for _, recipe in Constants.FuseRecipes do
	local tier = Constants.PetTiers[orderByTier[recipe.ResultTierId]]
	assert(tier.GachaWeight == 0, `Tier {tier.Id} tidak boleh ada di pool gacha`)
end

local pityOrder = orderByTier[Constants.GachaPityTierId]
local luckOrder = orderByTier[Constants.GachaLuckTierId]

local function assertAlpha(alpha: number)
	assert(alpha >= 0 and alpha < 1, "alpha harus dari 0 sampai kurang dari 1")
end

local GachaTable = {}

-- Bobot tiap tier (urutan sama dengan PetTiers) dan totalnya, setelah pity dan luck.
function GachaTable.GetWeights(pity: number, luck: number): ({ number }, number)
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

function GachaTable.PickTier(alpha: number, pity: number, luck: number): string
	assertAlpha(alpha)
	local weights, total = GachaTable.GetWeights(pity, luck)
	local remaining = alpha * total
	local picked = ""
	for index, tier in Constants.PetTiers do
		local weight = weights[index]
		if weight > 0 then
			picked = tier.Id
			if remaining < weight then
				break
			end
			remaining -= weight
		end
	end
	return picked
end

-- Semua spesies dalam satu tier punya peluang yang sama.
function GachaTable.PickSpecies(alpha: number, tierId: string): string
	assertAlpha(alpha)
	local speciesIds = speciesByTier[tierId]
	return speciesIds[math.floor(alpha * #speciesIds) + 1]
end

-- Nilai pity setelah mendapat tierId: kembali ke 0 jika dapat tier pity ke atas.
function GachaTable.NextPity(pity: number, tierId: string): number
	return if orderByTier[tierId] >= pityOrder then 0 else pity + 1
end

return table.freeze(GachaTable)
