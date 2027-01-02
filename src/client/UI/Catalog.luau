--!strict
-- Catalog: pencarian tier dan spesies dari Constants, serta format teks untuk UI.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage:WaitForChild("Configs"):WaitForChild("Constants"))
local PetCatalog = require(ReplicatedStorage:WaitForChild("Configs"):WaitForChild("PetCatalog"))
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

-- Nama spesies saja, tanpa ukuran dan mutasi.
function Catalog.SpeciesName(speciesId: string): string
	local species = Catalog.Species[speciesId]
	return if species then species.DisplayName else speciesId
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

local WEATHER_NAMES: { [string]: string } = {
	Rain = "Rain",
	Sunburst = "Sunburst",
	SporeNight = "Spore Night",
}

local function percent(value: number): string
	return `{math.round(value * 100)}%`
end

-- "Dew Hop: 180% ATK every 5th hit, +6% SPD". Dibuat dari angka yang dipakai DungeonService, jadi selalu cocok.
function Catalog.SkillText(skill: PetCatalog.PetSkill): string
	local effects = skill.Effects
	local parts: { string } = {}
	local function add(value: number?, text: string)
		if value then
			-- Lewat fungsi, karena "%" di teks pengganti gsub punya arti khusus.
			local filled = string.gsub(text, "#", function(): string
				return percent(value)
			end)
			table.insert(parts, filled)
		end
	end
	add(effects.StrikeMultiplier, `# ATK every {Constants.SkillEveryHits}th hit`)
	add(
		effects.DamageBonus,
		if effects.DamageMaxFloor then `+# DMG on Floors 1-{effects.DamageMaxFloor}` else "+# DMG"
	)
	add(effects.DamagePerFloor, `+# DMG per floor, up to +{percent(effects.DamagePerFloorMax or 0)}`)
	add(effects.BossDamageBonus, "+# DMG to bosses")
	add(effects.WeatherDamageBonus, `+# DMG in {WEATHER_NAMES[effects.Weather or ""] or "?"}`)
	add(effects.MomentumPerHit, `+# DMG per hit, up to +{percent(effects.MomentumMax or 0)}, resets each floor`)
	add(effects.SpeedBonus, "+# SPD")
	add(effects.DamageReduction, "takes # less DMG")
	add(
		effects.RebirthHPPercent,
		`once per floor, revives with # HP and strikes for {percent(effects.RebirthStrike or 0)} ATK`
	)
	local ownCount = #parts
	add(effects.TeamDamageBonus, "team +# DMG")
	add(effects.TeamSpeedBonus, "team +# SPD")
	add(effects.TeamDamageReduction, "team takes # less DMG")
	add(effects.TeamHealPercent, `team heals # HP every {effects.TeamHealInterval}s`)
	add(effects.CoinBonus, "+# Coins")
	add(effects.ShardBonus, "+# Shards")
	local kind = if skill.Kind == "Passive" then " (Passive)" else ""
	local note = if #parts > ownCount then " (team bonus doesn't stack)" else ""
	return `{skill.Name}{kind}: {table.concat(parts, ", ")}{note}`
end

-- "Enemies deal 12% more DMG". Dibuat dari angka yang dipakai DungeonService, jadi selalu cocok.
function Catalog.ModifierText(modifierId: string): string
	local modifier = Constants.FloorModifiers[modifierId]
	if not modifier then
		return ""
	elseif modifier.EnemyDamageBonus then
		return `Enemies deal {percent(modifier.EnemyDamageBonus)} more DMG`
	elseif modifier.EnemyDamageReduction then
		return `Enemies take {percent(modifier.EnemyDamageReduction)} less DMG`
	elseif modifier.EnemySpeedBonus then
		return `Enemies attack {percent(modifier.EnemySpeedBonus)} faster`
	elseif modifier.ReflectPercent then
		return `{percent(modifier.ReflectPercent)} of your pets' DMG hits them back`
	elseif modifier.RegenPercent then
		return `Enemies heal {percent(modifier.RegenPercent)} max HP every {modifier.RegenInterval}s`
	end
	return ""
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
