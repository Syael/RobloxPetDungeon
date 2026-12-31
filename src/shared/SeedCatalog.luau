--!strict
-- ReplicatedStorage/Modules/SeedCatalog.lua

local SeedCatalog = {}

export type CurrencyType = "Coins" | "Shards" | "Free"
export type WeatherType = "Clear" | "Rain" | "Sunburst" | "SporeNight"
export type PetTier = "Common" | "Uncommon" | "Rare" | "Mythic" | "Ancient" | "DemiGod"

export type SeedDef = {
    Id: string,
    DisplayName: string,
    BaseDurationSec: number,
    CurrencyType: CurrencyType,
    Price: number,
    PreferredWeather: WeatherType?,
    WeatherSpeedMult: number,
    TierFloor: PetTier,
    MaxChronoUses: number,
    IsRitual: boolean,
    TierWeights: { [PetTier]: number },
}

SeedCatalog.Seeds = {
    StarterSprout = {
        Id = "StarterSprout",
        DisplayName = "Starter Sprout",
        BaseDurationSec = 15,
        CurrencyType = "Free",
        Price = 0,
        PreferredWeather = nil,
        WeatherSpeedMult = 1.0,
        TierFloor = "Common",
        MaxChronoUses = 0,
        IsRitual = false,
        TierWeights = { Common = 85, Uncommon = 15 },
    },
    CommonSeed = {
        Id = "CommonSeed",
        DisplayName = "Common Seed",
        BaseDurationSec = 360,
        CurrencyType = "Coins",
        Price = 100,
        PreferredWeather = "Rain",
        WeatherSpeedMult = 1.35,
        TierFloor = "Common",
        MaxChronoUses = 1,
        IsRitual = false,
        TierWeights = { Common = 70, Uncommon = 24, Rare = 6 },
    },
    UncommonSeed = {
        Id = "UncommonSeed",
        DisplayName = "Uncommon Seed",
        BaseDurationSec = 1500,
        CurrencyType = "Coins",
        Price = 450,
        PreferredWeather = "Sunburst",
        WeatherSpeedMult = 1.35,
        TierFloor = "Uncommon",
        MaxChronoUses = 2,
        IsRitual = false,
        TierWeights = { Uncommon = 68, Rare = 26, Mythic = 6 },
    },
    RareSeed = {
        Id = "RareSeed",
        DisplayName = "Rare Seed",
        BaseDurationSec = 5400,
        CurrencyType = "Coins",
        Price = 1800,
        PreferredWeather = "Rain",
        WeatherSpeedMult = 1.35,
        TierFloor = "Rare",
        MaxChronoUses = 3,
        IsRitual = false,
        TierWeights = { Rare = 68, Mythic = 26, Ancient = 6 },
    },
    MythicSeed = {
        Id = "MythicSeed",
        DisplayName = "Mythic Seed",
        BaseDurationSec = 18000,
        CurrencyType = "Shards",
        Price = 400,
        PreferredWeather = "SporeNight",
        WeatherSpeedMult = 1.35,
        TierFloor = "Rare",
        MaxChronoUses = 3,
        IsRitual = false,
        TierWeights = { Rare = 25, Mythic = 60, Ancient = 15 },
    },
    AncientSeed = {
        Id = "AncientSeed",
        DisplayName = "Ancient Seed",
        BaseDurationSec = 64800,
        CurrencyType = "Shards",
        Price = 1200,
        PreferredWeather = "SporeNight",
        WeatherSpeedMult = 1.35,
        TierFloor = "Mythic",
        MaxChronoUses = 3,
        IsRitual = false,
        TierWeights = { Mythic = 40, Ancient = 60 },
    },
    DemiGodRitualSeed = {
        Id = "DemiGodRitualSeed",
        DisplayName = "Ritual Seed (Demi-God)",
        BaseDurationSec = 0,
        CurrencyType = "Shards",
        Price = 65000, -- nilai sementara; kira-kira biaya rata-rata satu Demi-God lewat fuse
        PreferredWeather = nil,
        WeatherSpeedMult = 1.0,
        TierFloor = "DemiGod",
        MaxChronoUses = 0,
        IsRitual = true,
        TierWeights = { DemiGod = 100 },
    },
} :: { [string]: SeedDef }

SeedCatalog.SpeedupItems = {
    DewDrop = {
        Id = "DewDrop",
        DisplayName = "Dew Drop",
        CostShards = 40,
        FlatReduceSec = 600,
        PercentRemaining = 0,
        MinReduceSec = 600,
        MaxReduceSec = 600,
    },
    ChronoDew = {
        Id = "ChronoDew",
        DisplayName = "Chrono Dew",
        CostShards = 150,
        FlatReduceSec = 0,
        PercentRemaining = 0.20,
        MinReduceSec = 900,
        MaxReduceSec = 7200,
    },
}

-- Cuaca yang harus dilalui bibit ritual. Gabungan Bit yang sudah selesai disimpan di Plot.RitualSteps,
-- jadi Bit tidak boleh diubah.
SeedCatalog.RitualCheckpoints = {
    { Weather = "Rain", DisplayName = "Rain", Bit = 1 },
    { Weather = "Sunburst", DisplayName = "Sunburst", Bit = 2 },
    { Weather = "SporeNight", DisplayName = "Spore Night", Bit = 4 },
}

-- Jumlah tanaman ritual yang boleh ada di plot satu pemain, termasuk yang siap tetapi belum dipanen.
SeedCatalog.MaxActiveRituals = 1

-- Nilai RitualSteps setelah melewati weather. Tidak berubah jika sudah tercatat atau bukan cuaca ritual.
function SeedCatalog.AddRitualStep(steps: number, weather: string): number
    for _, checkpoint in SeedCatalog.RitualCheckpoints do
        if checkpoint.Weather == weather then
            return bit32.bor(steps, checkpoint.Bit)
        end
    end
    return steps
end

function SeedCatalog.HasRitualStep(steps: number, bit: number): boolean
    return bit32.band(steps, bit) ~= 0
end

function SeedCatalog.CountRitualSteps(steps: number): number
    local count = 0
    for _, checkpoint in SeedCatalog.RitualCheckpoints do
        if SeedCatalog.HasRitualStep(steps, checkpoint.Bit) then
            count += 1
        end
    end
    return count
end

-- true jika semua cuaca sudah dilalui, jadi tanaman ritual siap dipanen.
function SeedCatalog.IsBloomReady(steps: number): boolean
    return SeedCatalog.CountRitualSteps(steps) == #SeedCatalog.RitualCheckpoints
end

function SeedCatalog.GetSeed(seedId: string): SeedDef?
    return SeedCatalog.Seeds[seedId]
end

-- true jika jumlah tanaman ritual di plots sudah mencapai MaxActiveRituals.
function SeedCatalog.IsRitualLimitReached(plots: { { SeedId: string? } }): boolean
    local count = 0
    for _, plot in plots do
        local def = if plot.SeedId then SeedCatalog.Seeds[plot.SeedId] else nil
        if def and def.IsRitual then
            count += 1
        end
    end
    return count >= SeedCatalog.MaxActiveRituals
end

function SeedCatalog.GetEffectiveDuration(
    seedId: string,
    currentWeather: string?,
    hasSwiftGrowPass: boolean,
    usedTonic: boolean
): number
    local def = SeedCatalog.Seeds[seedId]
    if not def or def.IsRitual then
        return 0
    end

    local mult = 1.0
    if hasSwiftGrowPass then
        mult *= 1.40
    end
    if currentWeather and def.PreferredWeather == currentWeather then
        mult *= def.WeatherSpeedMult
    end
    if usedTonic then
        mult *= 1.15
    end

    mult = math.clamp(mult, 1.0, 2.5)
    return math.max(10, math.floor(def.BaseDurationSec / mult))
end

function SeedCatalog.GetSpeedupReductionSec(itemId: string, remainingSec: number): number
    local item = SeedCatalog.SpeedupItems[itemId]
    if not item or remainingSec <= 0 then
        return 0
    end

    if item.PercentRemaining > 0 then
        local cut = math.floor(remainingSec * item.PercentRemaining)
        return math.clamp(cut, item.MinReduceSec, item.MaxReduceSec)
    end

    return math.min(remainingSec, item.FlatReduceSec)
end

function SeedCatalog.RollTier(seedId: string): PetTier
    local def = SeedCatalog.Seeds[seedId]
    if not def then
        return "Common"
    end

    local totalWeight = 0
    for _, weight in pairs(def.TierWeights) do
        totalWeight += weight
    end
    if totalWeight <= 0 then
        return def.TierFloor
    end

    local roll = math.random() * totalWeight
    local acc = 0
    for tier, weight in pairs(def.TierWeights) do
        acc += weight
        if roll <= acc then
            return tier :: PetTier
        end
    end

    return def.TierFloor
end

return SeedCatalog
