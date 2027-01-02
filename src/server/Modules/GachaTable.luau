--!strict
-- GachaTable: undian gacha, yaitu tier, spesies, mutasi, ukuran, dan pity berikutnya. Bobot tier ada di GachaOdds.
-- Tidak mengacak atau menyimpan data sendiri, supaya aturannya bisa dites dengan pasti.
-- Parameter alpha adalah angka acak dari 0 sampai kurang dari 1, misalnya Random:NextNumber().

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage.Configs.Constants)
local GachaOdds = require(ReplicatedStorage.Modules.GachaOdds)
local PetCatalog = require(ReplicatedStorage.Configs.PetCatalog)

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

for _, entry in Constants.MutationWeights do
	assert(PetCatalog.MutationMultipliers[entry.Id], `Mutasi tidak dikenal: {entry.Id}`)
end
for _, entry in Constants.SizeWeights do
	assert(PetCatalog.SizeMultipliers[entry.Id], `Ukuran tidak dikenal: {entry.Id}`)
end

for _, egg in Constants.GachaEggs do
	assert(next(egg.Weights), `Telur {egg.Id} belum punya bobot`)
	for tierId in egg.Weights do
		assert(orderByTier[tierId], `Tier tidak dikenal di telur {egg.Id}: {tierId}`)
	end
end

local pityOrder = orderByTier[Constants.GachaPityTierId]

local function assertAlpha(alpha: number)
	assert(alpha >= 0 and alpha < 1, "alpha harus dari 0 sampai kurang dari 1")
end

local function pickWeighted(alpha: number, entries: { Constants.WeightedId }): string
	assertAlpha(alpha)
	local total = 0
	for _, entry in entries do
		total += entry.Weight
	end
	local remaining = alpha * total
	local picked = ""
	for _, entry in entries do
		if entry.Weight > 0 then
			picked = entry.Id
			if remaining < entry.Weight then
				break
			end
			remaining -= entry.Weight
		end
	end
	return picked
end

local GachaTable = {}

function GachaTable.PickTier(alpha: number, egg: Constants.GachaEgg, pity: number, luck: number): string
	assertAlpha(alpha)
	local weights, total = GachaOdds.GetWeights(egg, pity, luck)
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

function GachaTable.PickMutation(alpha: number): string
	return pickWeighted(alpha, Constants.MutationWeights)
end

function GachaTable.PickSize(alpha: number): string
	return pickWeighted(alpha, Constants.SizeWeights)
end

-- Nilai pity setelah mendapat tierId: kembali ke 0 jika dapat tier pity ke atas.
function GachaTable.NextPity(pity: number, tierId: string): number
	return if orderByTier[tierId] >= pityOrder then 0 else pity + 1
end

return table.freeze(GachaTable)
