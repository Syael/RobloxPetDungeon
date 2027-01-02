--!strict
-- ReplicatedStorage/Modules/SeedCatalog.lua

local SeedCatalog = {}

export type CurrencyType = "Coins" | "Shards" | "Essence" | "Free"
export type WeatherType = "Clear" | "Rain" | "Sunburst" | "SporeNight"
export type PetTier = "Common" | "Uncommon" | "Rare" | "Mythic" | "Ancient" | "DemiGod"

export type SeedDef = {
    Id: string,
    DisplayName: string,
    TierTag: PetTier, -- label tier di UI; tidak memengaruhi hasil panen
    Description: string?,
    MaxCodexSpecies: number?, -- terkunci setelah Codex pemain berisi sebanyak ini
    IsUntradable: boolean?, -- pet hasil panennya tidak bisa ditukar
    MaxRescuePlants: number?, -- setelah terkunci, tetap boleh ditanam sebanyak ini selama pemain tidak punya pet
    MinFloor: number?, -- lantai dungeon yang harus pernah dicapai (Profile.HighestFloor)
    WeeklyLimit: number?, -- pembelian per siklus mingguan; bibit gratis tidak dihitung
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
        TierTag = "Common",
        Description = "A free start for new players. Locks once your Codex has 3 species. If you run out of pets, you can plant up to 3 again. Its pets can't be traded.",
        IsUntradable = true,
        MaxCodexSpecies = 3,
        MaxRescuePlants = 3, -- jangan melebihi Constants.MinPetsAfterSell, supaya hasilnya tidak bisa dijual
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
        DisplayName = "Meadow Sprout",
        TierTag = "Common",
        BaseDurationSec = 360,
        CurrencyType = "Coins",
        Price = 50,
        PreferredWeather = "Rain",
        WeatherSpeedMult = 1.35,
        TierFloor = "Common",
        MaxChronoUses = 1,
        IsRitual = false,
        TierWeights = { Common = 70, Uncommon = 24, Rare = 6 },
    },
    UncommonSeed = {
        Id = "UncommonSeed",
        DisplayName = "Breeze Clover",
        TierTag = "Uncommon",
        BaseDurationSec = 1500,
        CurrencyType = "Coins",
        Price = 200,
        PreferredWeather = "Sunburst",
        WeatherSpeedMult = 1.35,
        TierFloor = "Uncommon",
        MaxChronoUses = 2,
        IsRitual = false,
        TierWeights = { Uncommon = 68, Rare = 26, Mythic = 6 },
    },
    RareSeed = {
        Id = "RareSeed",
        DisplayName = "Azure Bud",
        TierTag = "Rare",
        BaseDurationSec = 5400,
        CurrencyType = "Coins",
        Price = 900,
        PreferredWeather = "Rain",
        WeatherSpeedMult = 1.35,
        TierFloor = "Rare",
        MaxChronoUses = 3,
        IsRitual = false,
        TierWeights = { Rare = 68, Mythic = 26, Ancient = 6 },
    },
    MythicSeed = {
        Id = "MythicSeed",
        DisplayName = "Spore Lotus",
        TierTag = "Mythic",
        BaseDurationSec = 18000,
        CurrencyType = "Essence",
        Price = 4,
        PreferredWeather = "SporeNight",
        WeatherSpeedMult = 1.35,
        TierFloor = "Rare",
        MaxChronoUses = 3,
        IsRitual = false,
        TierWeights = { Rare = 25, Mythic = 60, Ancient = 15 },
    },
    AncientSeed = {
        Id = "AncientSeed",
        DisplayName = "Sunrelic Seed",
        TierTag = "Ancient",
        BaseDurationSec = 43200,
        CurrencyType = "Essence",
        Price = 8,
        PreferredWeather = "SporeNight",
        WeatherSpeedMult = 1.35,
        TierFloor = "Mythic",
        MaxChronoUses = 3,
        IsRitual = false,
        TierWeights = { Mythic = 40, Ancient = 60 },
    },
    DemiGodRitualSeed = {
        Id = "DemiGodRitualSeed",
        DisplayName = "Astral Crown",
        TierTag = "DemiGod",
        Description = "Requires Dungeon Floor 15. Must grow a full 24h and pass Rain, Sunburst and Spore Night. Can't be sped up. Max 1 active.",
        MinFloor = 15, -- jangan 20: tanpa Demi-God, tim 3 Ancient berhenti di sekitar lantai 18
        WeeklyLimit = 2, -- 2 x Price = Constants.WeeklyEssenceCap
        BaseDurationSec = 86400,
        CurrencyType = "Essence",
        Price = 12, -- dua ritual per minggu dari Constants.WeeklyEssenceCap
        PreferredWeather = nil,
        WeatherSpeedMult = 1.0,
        TierFloor = "Ancient",
        MaxChronoUses = 0,
        IsRitual = true,
        TierWeights = { Ancient = 85, DemiGod = 15 }, -- peluang murni, tanpa pity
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

-- Penyiraman: tanaman tumbuh GrowthBonus lebih cepat selama tanahnya basah. Gratis, tidak berlaku untuk ritual.
SeedCatalog.Watering = {
    WetDurationSec = 1200,
    GrowthBonus = 0.20,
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

-- true jika semua cuaca sudah dilalui. Tanaman ritual juga harus menunggu ReadyAt sebelum dipanen.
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

-- false jika lantai yang disyaratkan bibit belum pernah dicapai.
function SeedCatalog.IsFloorReached(seed: SeedDef, highestFloor: number): boolean
    return highestFloor >= (seed.MinFloor or 0)
end

-- Jumlah bibit ini yang sudah dibeli pada siklus mingguan sekarang. now = waktu server.
function SeedCatalog.GetWeeklyBought(
    seedId: string,
    profile: { WeeklySeedsBought: { [string]: number }, WeeklyResetAt: number },
    now: number
): number
    return if now >= profile.WeeklyResetAt then 0 else profile.WeeklySeedsBought[seedId] or 0
end

-- true jika bibit khusus pemain baru sudah terkunci. codex, pets, dan plots diambil dari profil.
function SeedCatalog.IsCodexLocked(
    seed: SeedDef,
    codex: { [string]: number },
    pets: { [string]: any },
    plots: { { SeedId: string? } }
): boolean
    if not seed.MaxCodexSpecies then
        return false
    end
    local count = 0
    for _ in codex do
        count += 1
    end
    if count < seed.MaxCodexSpecies then
        return false
    end
    if next(pets) ~= nil then
        return true
    end
    local planted = 0
    for _, plot in plots do
        if plot.SeedId == seed.Id then
            planted += 1
        end
    end
    return planted >= (seed.MaxRescuePlants or 0)
end

function SeedCatalog.GetEffectiveDuration(
    seedId: string,
    currentWeather: string?,
    hasSwiftGrowPass: boolean,
    usedTonic: boolean
): number
    local def = SeedCatalog.Seeds[seedId]
    if not def then
        return 0
    end
    -- Waktu ritual selalu penuh: tidak dipercepat cuaca, pass, atau tonic.
    if def.IsRitual then
        return def.BaseDurationSec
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

-- now = waktu server. Plot kosong selalu kering.
function SeedCatalog.IsWet(plot: { WateredUntil: number? }, now: number): boolean
    return (plot.WateredUntil or 0) > now
end

-- true jika tanaman masih tumbuh, tanahnya kering, dan bukan ritual.
function SeedCatalog.NeedsWater(plot: { SeedId: string?, ReadyAt: number?, WateredUntil: number? }, now: number): boolean
    local def = if plot.SeedId then SeedCatalog.Seeds[plot.SeedId] else nil
    return def ~= nil and not def.IsRitual and (plot.ReadyAt or 0) > now and not SeedCatalog.IsWet(plot, now)
end

-- Waktu yang dihemat satu siraman. Langsung dipotong dari ReadyAt, jadi hasilnya sama walaupun pemain keluar.
function SeedCatalog.GetWaterReductionSec(remainingSec: number): number
    local config = SeedCatalog.Watering
    local wholeGrowth = remainingSec * (1 - 1 / (1 + config.GrowthBonus)) -- matang sebelum tanah kering
    return math.floor(math.clamp(wholeGrowth, 0, config.WetDurationSec * config.GrowthBonus))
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
