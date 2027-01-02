--!strict
-- ReplicatedStorage/Modules/PetCatalog.luau

local PetCatalog = {}

export type WeatherType = "Clear" | "Rain" | "Sunburst" | "SporeNight"

export type PetTier = "Common" | "Uncommon" | "Rare" | "Mythic" | "Ancient" | "DemiGod"

export type PetArchetype =
	"Balanced"
	| "Tank"
	| "Heavy Tank"
	| "Striker"
	| "Assassin"
	| "Bruiser"
	| "Support/Tank"
	| "Mage/AoE"
	| "Burst/Assassin"
	| "Apex Bruiser"
	| "Apex Nuker"

export type PetDef = {
	Id: string,
	DisplayName: string,
	Tier: PetTier,
	BasePower: number,
	SilhouetteHint: string,
}

-- Efek skill. Semuanya dijalankan DungeonService, dan teksnya di UI dibuat dari angka yang sama (Catalog.SkillText).
-- Field kosong = tanpa efek itu. 0.10 = 10%. Satu efek hanya boleh ada di satu skill per pet.
-- Efek Team, CoinBonus, dan ShardBonus tidak menumpuk: dipakai yang terbesar di tim.
export type SkillEffects = {
	StrikeMultiplier: number?, -- pengali ATK pada setiap serangan ke-Constants.SkillEveryHits
	-- Bonus damage pet ini; semuanya dijumlahkan
	DamageBonus: number?,
	DamageMaxFloor: number?, -- DamageBonus hanya berlaku sampai lantai ini
	DamagePerFloor: number?, -- per nomor lantai, sampai DamagePerFloorMax
	DamagePerFloorMax: number?,
	BossDamageBonus: number?,
	WeatherDamageBonus: number?, -- hanya saat Weather
	Weather: WeatherType?,
	MomentumPerHit: number?, -- per serangan sebelumnya di lantai ini, sampai MomentumMax
	MomentumMax: number?,
	SpeedBonus: number?, -- kecepatan serang pet ini
	DamageReduction: number?, -- damage yang diterima pet ini berkurang
	RebirthHPPercent: number?, -- sekali per lantai, bangkit dengan HP ini saat seharusnya kalah
	RebirthStrike: number?, -- pengali ATK serangan balasan saat bangkit
	-- Efek tim; berlaku selama pet ini hidup, kecuali TeamSpeedBonus yang berlaku sepanjang run
	TeamDamageBonus: number?,
	TeamSpeedBonus: number?,
	TeamDamageReduction: number?,
	TeamHealPercent: number?, -- bagian HP maksimal yang pulih untuk setiap pet hidup
	TeamHealInterval: number?, -- detik
	CoinBonus: number?, -- hadiah lantai, sebelum batas harian
	ShardBonus: number?,
}

export type PetSkill = {
	Name: string,
	Kind: "Passive" | "Active",
	Effects: SkillEffects,
}

export type CombatStat = {
	BaseHP: number,
	BaseATK: number,
	AttackSpeed: number, -- hit per detik
	Archetype: PetArchetype,
	TankReduction: number?, -- pengurangan damage bawaan kelas Tank, dikalikan dengan efek skill
	Skills: { PetSkill }, -- yang pertama selalu punya StrikeMultiplier
}

export type ResolvedCombatStat = {
	HP: number,
	ATK: number,
	AttackSpeed: number, -- termasuk SpeedBonus
	AttackCooldown: number, -- 1 / AttackSpeed (untuk validasi server di PetAttackTick)
	Archetype: PetArchetype,
	TankReduction: number,
	Skills: { PetSkill },
	Effects: SkillEffects, -- gabungan semua Skills
}

-- =====================
-- 27 SPESIES PET (5 Common, 5 Uncommon, 5 Rare, 5 Mythic, 4 Ancient, 3 DemiGod)
-- =====================
PetCatalog.Pets = {
	-- COMMON (5)
	MossPup = { Id = "MossPup", DisplayName = "Moss Pup", Tier = "Common", BasePower = 10, SilhouetteHint = "Bibit Awal" },
	BerryHedgehog = { Id = "BerryHedgehog", DisplayName = "Berry Hedgehog", Tier = "Common", BasePower = 11, SilhouetteHint = "Plot Normal" },
	SproutBunny = { Id = "SproutBunny", DisplayName = "Sprout Bunny", Tier = "Common", BasePower = 12, SilhouetteHint = "Plot Normal" },
	ClayWorm = { Id = "ClayWorm", DisplayName = "Clay Worm", Tier = "Common", BasePower = 13, SilhouetteHint = "Cuaca Rain" },
	PebbleFrog = { Id = "PebbleFrog", DisplayName = "Pebble Frog", Tier = "Common", BasePower = 14, SilhouetteHint = "Cuaca Rain" },

	-- UNCOMMON (5)
	CloverCat = { Id = "CloverCat", DisplayName = "Clover Cat", Tier = "Uncommon", BasePower = 20, SilhouetteHint = "Plot Normal" },
	DewSnail = { Id = "DewSnail", DisplayName = "Dew Snail", Tier = "Uncommon", BasePower = 21, SilhouetteHint = "Cuaca Rain" },
	PollenBee = { Id = "PollenBee", DisplayName = "Pollen Bee", Tier = "Uncommon", BasePower = 22, SilhouetteHint = "Cuaca Sunburst" },
	SunChick = { Id = "SunChick", DisplayName = "Sun Chick", Tier = "Uncommon", BasePower = 23, SilhouetteHint = "Cuaca Sunburst" },
	LeafGecko = { Id = "LeafGecko", DisplayName = "Leaf Gecko", Tier = "Uncommon", BasePower = 24, SilhouetteHint = "Plot Normal" },

	-- RARE (5)
	FernFox = { Id = "FernFox", DisplayName = "Fern Fox", Tier = "Rare", BasePower = 38, SilhouetteHint = "Plot Normal / Tonic" },
	MistAxolotl = { Id = "MistAxolotl", DisplayName = "Mist Axolotl", Tier = "Rare", BasePower = 40, SilhouetteHint = "Cuaca Rain" },
	GlowShroom = { Id = "GlowShroom", DisplayName = "Glow Shroom", Tier = "Rare", BasePower = 41, SilhouetteHint = "Cuaca SporeNight" },
	AmberBeetle = { Id = "AmberBeetle", DisplayName = "Amber Beetle", Tier = "Rare", BasePower = 42, SilhouetteHint = "Cuaca Sunburst" },
	CinderMantis = { Id = "CinderMantis", DisplayName = "Cinder Mantis", Tier = "Rare", BasePower = 44, SilhouetteHint = "Cuaca Sunburst" },

	-- MYTHIC (5)
	LotusKoi = { Id = "LotusKoi", DisplayName = "Lotus Koi", Tier = "Mythic", BasePower = 75, SilhouetteHint = "Cuaca Rain" },
	BrambleWolf = { Id = "BrambleWolf", DisplayName = "Bramble Wolf", Tier = "Mythic", BasePower = 78, SilhouetteHint = "Plot Normal / Tonic" },
	SporeMoth = { Id = "SporeMoth", DisplayName = "Spore Moth", Tier = "Mythic", BasePower = 80, SilhouetteHint = "Cuaca SporeNight" },
	ThornGriffin = { Id = "ThornGriffin", DisplayName = "Thorn Griffin", Tier = "Mythic", BasePower = 82, SilhouetteHint = "Plot Normal / Tonic" },
	AuroraJelly = { Id = "AuroraJelly", DisplayName = "Aurora Jelly", Tier = "Mythic", BasePower = 86, SilhouetteHint = "Cuaca SporeNight" },

	-- ANCIENT (4)
	JadeTurtle = { Id = "JadeTurtle", DisplayName = "Jade Turtle", Tier = "Ancient", BasePower = 135, SilhouetteHint = "DewTonic / EmberTonic" },
	SolarStag = { Id = "SolarStag", DisplayName = "Solar Stag", Tier = "Ancient", BasePower = 140, SilhouetteHint = "Cuaca Sunburst" },
	MyceliumOwl = { Id = "MyceliumOwl", DisplayName = "Mycelium Owl", Tier = "Ancient", BasePower = 148, SilhouetteHint = "Cuaca SporeNight" },
	ObsidianBoar = { Id = "ObsidianBoar", DisplayName = "Obsidian Boar", Tier = "Ancient", BasePower = 155, SilhouetteHint = "AetherDew Tonic" },

	-- DEMIGOD (3)
	SolsticeFox = { Id = "SolsticeFox", DisplayName = "Solstice Fox", Tier = "DemiGod", BasePower = 280, SilhouetteHint = "Ritual 3 Cuaca" },
	VerdantDragon = { Id = "VerdantDragon", DisplayName = "Verdant Dragon", Tier = "DemiGod", BasePower = 290, SilhouetteHint = "Ritual 3 Cuaca" },
	EclipsePhoenix = { Id = "EclipsePhoenix", DisplayName = "Eclipse Phoenix", Tier = "DemiGod", BasePower = 300, SilhouetteHint = "Ritual 3 Cuaca" },
} :: { [string]: PetDef }

-- =====================
-- TABEL COMBAT STATS + SKILL (27 SPESIES)
-- =====================
PetCatalog.CombatStats = {
	-- COMMON (5)
	MossPup = {
		BaseHP = 120, BaseATK = 18, AttackSpeed = 1.00, Archetype = "Balanced",
		Skills = {
			{ Name = "Shard Sniff", Kind = "Active", Effects = { StrikeMultiplier = 1.8, ShardBonus = 0.12 } },
		},
	},
	BerryHedgehog = {
		BaseHP = 175, BaseATK = 17, AttackSpeed = 0.90, Archetype = "Tank", TankReduction = 0.20,
		Skills = {
			{ Name = "Nut Stash", Kind = "Active", Effects = { StrikeMultiplier = 1.8, ShardBonus = 0.08 } },
		},
	},
	SproutBunny = {
		BaseHP = 125, BaseATK = 21, AttackSpeed = 1.20, Archetype = "Striker",
		Skills = {
			{ Name = "Dew Hop", Kind = "Active", Effects = { StrikeMultiplier = 1.8, SpeedBonus = 0.06 } },
		},
	},
	ClayWorm = {
		BaseHP = 170, BaseATK = 20, AttackSpeed = 0.85, Archetype = "Tank", TankReduction = 0.20,
		Skills = {
			{ Name = "Sprout Peck", Kind = "Active", Effects = { StrikeMultiplier = 1.9, DamageBonus = 0.08, DamageMaxFloor = 3 } },
		},
	},
	PebbleFrog = {
		BaseHP = 165, BaseATK = 25, AttackSpeed = 1.05, Archetype = "Balanced",
		Skills = {
			{ Name = "Coin Leap", Kind = "Active", Effects = { StrikeMultiplier = 1.9, CoinBonus = 0.15 } },
		},
	},

	-- UNCOMMON (5)
	CloverCat = {
		BaseHP = 220, BaseATK = 36, AttackSpeed = 1.25, Archetype = "Striker",
		Skills = {
			{ Name = "Lucky Purr", Kind = "Active", Effects = { StrikeMultiplier = 2.0, DamageBonus = 0.05, CoinBonus = 0.05 } },
		},
	},
	DewSnail = {
		BaseHP = 290, BaseATK = 32, AttackSpeed = 0.85, Archetype = "Tank", TankReduction = 0.20,
		Skills = {
			{ Name = "Dew Trail", Kind = "Active", Effects = { StrikeMultiplier = 2.0, TeamSpeedBonus = 0.08 } },
		},
	},
	PollenBee = {
		BaseHP = 210, BaseATK = 42, AttackSpeed = 1.40, Archetype = "Assassin",
		Skills = {
			{ Name = "Honey Rush", Kind = "Active", Effects = { StrikeMultiplier = 2.1, SpeedBonus = 0.06 } },
		},
	},
	SunChick = {
		BaseHP = 250, BaseATK = 41, AttackSpeed = 1.15, Archetype = "Balanced",
		Skills = {
			{ Name = "Calm Wing", Kind = "Active", Effects = { StrikeMultiplier = 2.1, TeamHealPercent = 0.02, TeamHealInterval = 10 } },
		},
	},
	LeafGecko = {
		BaseHP = 275, BaseATK = 43, AttackSpeed = 1.10, Archetype = "Bruiser",
		Skills = {
			{ Name = "Shell Guard", Kind = "Active", Effects = { StrikeMultiplier = 2.1, DamageReduction = 0.10 } },
		},
	},

	-- RARE (5)
	FernFox = {
		BaseHP = 420, BaseATK = 68, AttackSpeed = 1.25, Archetype = "Striker",
		Skills = {
			{ Name = "Razor Leaf", Kind = "Active", Effects = { StrikeMultiplier = 2.3, DamageBonus = 0.10 } },
		},
	},
	MistAxolotl = {
		BaseHP = 510, BaseATK = 64, AttackSpeed = 1.05, Archetype = "Support/Tank", TankReduction = 0.25,
		Skills = {
			{ Name = "Chill Bite", Kind = "Active", Effects = { StrikeMultiplier = 2.4, TeamHealPercent = 0.03, TeamHealInterval = 10 } },
		},
	},
	GlowShroom = {
		BaseHP = 540, BaseATK = 66, AttackSpeed = 0.95, Archetype = "Tank", TankReduction = 0.20,
		Skills = {
			{ Name = "Spore Rot", Kind = "Active", Effects = { StrikeMultiplier = 2.4, TeamDamageReduction = 0.06 } },
		},
	},
	AmberBeetle = {
		BaseHP = 560, BaseATK = 72, AttackSpeed = 0.90, Archetype = "Bruiser",
		Skills = {
			{ Name = "Crusher Claw", Kind = "Active", Effects = { StrikeMultiplier = 2.4, DamageBonus = 0.12 } },
		},
	},
	CinderMantis = {
		BaseHP = 440, BaseATK = 76, AttackSpeed = 1.35, Archetype = "Assassin",
		Skills = {
			{ Name = "Solar Glint", Kind = "Active", Effects = { StrikeMultiplier = 2.5, BossDamageBonus = 0.10 } },
		},
	},

	-- MYTHIC (5)
	LotusKoi = {
		BaseHP = 920, BaseATK = 125, AttackSpeed = 1.05, Archetype = "Support/Tank", TankReduction = 0.25,
		Skills = {
			{ Name = "Tidal Surge", Kind = "Active", Effects = { StrikeMultiplier = 2.7, TeamDamageBonus = 0.10, WeatherDamageBonus = 0.20, Weather = "Rain" } },
		},
	},
	BrambleWolf = {
		BaseHP = 900, BaseATK = 145, AttackSpeed = 1.25, Archetype = "Bruiser",
		Skills = {
			{ Name = "Solar Fang", Kind = "Active", Effects = { StrikeMultiplier = 2.7, WeatherDamageBonus = 0.20, Weather = "Sunburst" } },
		},
	},
	SporeMoth = {
		BaseHP = 820, BaseATK = 150, AttackSpeed = 1.30, Archetype = "Striker",
		Skills = {
			{ Name = "Spore Crown", Kind = "Active", Effects = { StrikeMultiplier = 2.8, WeatherDamageBonus = 0.22, Weather = "SporeNight" } },
		},
	},
	ThornGriffin = {
		BaseHP = 980, BaseATK = 155, AttackSpeed = 1.15, Archetype = "Bruiser",
		Skills = {
			{ Name = "Gale Talon", Kind = "Active", Effects = { StrikeMultiplier = 2.8, DamageBonus = 0.08 } },
		},
	},
	AuroraJelly = {
		BaseHP = 950, BaseATK = 162, AttackSpeed = 1.20, Archetype = "Mage/AoE",
		Skills = {
			{ Name = "Prism Rend", Kind = "Active", Effects = { StrikeMultiplier = 2.9, BossDamageBonus = 0.15 } },
		},
	},

	-- ANCIENT (4)
	JadeTurtle = {
		BaseHP = 2050, BaseATK = 210, AttackSpeed = 0.85, Archetype = "Heavy Tank", TankReduction = 0.30,
		Skills = {
			{ Name = "Bastion Roar", Kind = "Active", Effects = { StrikeMultiplier = 3.0, TeamDamageReduction = 0.10, BossDamageBonus = 0.25 } },
		},
	},
	SolarStag = {
		BaseHP = 1620, BaseATK = 265, AttackSpeed = 1.20, Archetype = "Striker",
		Skills = {
			{ Name = "Crown Strike", Kind = "Active", Effects = { StrikeMultiplier = 3.1, BossDamageBonus = 0.30, ShardBonus = 0.10 } },
		},
	},
	MyceliumOwl = {
		BaseHP = 1580, BaseATK = 280, AttackSpeed = 1.25, Archetype = "Mage/AoE",
		Skills = {
			{ Name = "Rift Howl", Kind = "Active", Effects = { StrikeMultiplier = 3.2, TeamDamageBonus = 0.05 } },
		},
	},
	ObsidianBoar = {
		BaseHP = 2150, BaseATK = 275, AttackSpeed = 0.95, Archetype = "Bruiser",
		Skills = {
			{ Name = "Titanic Charge", Kind = "Active", Effects = { StrikeMultiplier = 3.1, DamagePerFloor = 0.04, DamagePerFloorMax = 0.20 } },
		},
	},

	-- DEMIGOD (3)
	SolsticeFox = {
		BaseHP = 3150, BaseATK = 530, AttackSpeed = 1.45, Archetype = "Burst/Assassin",
		Skills = {
			{ Name = "Solar Flare", Kind = "Active", Effects = { StrikeMultiplier = 3.4, BossDamageBonus = 0.10 } },
			{ Name = "Solstice Momentum", Kind = "Passive", Effects = { MomentumPerHit = 0.02, MomentumMax = 0.20 } },
		},
	},
	VerdantDragon = {
		BaseHP = 3850, BaseATK = 520, AttackSpeed = 1.15, Archetype = "Apex Bruiser",
		Skills = {
			{ Name = "Verdant Roar", Kind = "Active", Effects = { StrikeMultiplier = 3.5, TeamSpeedBonus = 0.05 } },
			{ Name = "Verdant Canopy", Kind = "Passive", Effects = { TeamDamageReduction = 0.12, TeamHealPercent = 0.03, TeamHealInterval = 10 } },
		},
	},
	EclipsePhoenix = {
		BaseHP = 3400, BaseATK = 580, AttackSpeed = 1.30, Archetype = "Apex Nuker",
		Skills = {
			{ Name = "Eclipse Execute", Kind = "Active", Effects = { StrikeMultiplier = 3.5, BossDamageBonus = 0.20 } },
			{ Name = "Eclipse Rebirth", Kind = "Passive", Effects = { RebirthHPPercent = 0.30, RebirthStrike = 3.0 } },
		},
	},
} :: { [string]: CombatStat }

-- =====================
-- PREFIX MUTASI & UKURAN
-- =====================
PetCatalog.MutationPrefixes = {
	None = "",
	Dewlit = "Dewlit",
	Sunburst = "Sunburst",
	Spore = "Spore",
	Golden = "Golden",
	Crystal = "Crystal",
} :: { [string]: string }

PetCatalog.SizePrefixes = {
	Tiny = "Tiny",
	Normal = "",
	Giant = "Giant",
	Colossal = "Colossal",
} :: { [string]: string }

-- =====================
-- MULTIPLIER MUTASI & UKURAN
-- =====================
PetCatalog.MutationMultipliers = {
	None = 1.00,
	Dewlit = 1.12,
	Sunburst = 1.15,
	Spore = 1.15,
	Golden = 1.25,
	Crystal = 1.35,
} :: { [string]: number }

PetCatalog.SizeMultipliers = {
	Tiny = { HP = 0.90, ATK = 1.00, ASPD = 1.10 },
	Normal = { HP = 1.00, ATK = 1.00, ASPD = 1.00 },
	Giant = { HP = 1.25, ATK = 1.10, ASPD = 0.95 },
	Colossal = { HP = 1.55, ATK = 1.25, ASPD = 0.90 },
} :: { [string]: { HP: number, ATK: number, ASPD: number } }

-- =====================
-- INDEX PER TIER (OTOMATIS DIBANGUN SAAT REQUIRE)
-- =====================
PetCatalog.ByTier = {
	Common = {},
	Uncommon = {},
	Rare = {},
	Mythic = {},
	Ancient = {},
	DemiGod = {},
} :: { [PetTier]: { PetDef } }

for _, def in pairs(PetCatalog.Pets) do
	local bucket = PetCatalog.ByTier[def.Tier]
	if bucket then
		table.insert(bucket, def)
	end
end

-- Urutkan stabil berdasarkan BasePower lalu DisplayName
for _, bucket in pairs(PetCatalog.ByTier) do
	table.sort(bucket, function(a: PetDef, b: PetDef): boolean
		if a.BasePower ~= b.BasePower then
			return a.BasePower < b.BasePower
		end
		return a.DisplayName < b.DisplayName
	end)
end

-- =====================
-- HELPER CODEX, DISPLAY & COMBAT
-- =====================
function PetCatalog.BuildCodexKey(speciesId: string, mutationId: string, sizeId: string): string
	return string.format("%s|%s|%s", speciesId, mutationId, sizeId)
end

function PetCatalog.GetDisplayName(speciesId: string, mutationId: string?, sizeId: string?): string
	local def = PetCatalog.Pets[speciesId]
	local baseName = def and def.DisplayName or speciesId

	local parts: { string } = {}
	local sizePrefix = sizeId and PetCatalog.SizePrefixes[sizeId] or ""
	local mutPrefix = mutationId and PetCatalog.MutationPrefixes[mutationId] or ""

	if sizePrefix ~= "" then
		table.insert(parts, sizePrefix)
	end
	if mutPrefix ~= "" then
		table.insert(parts, mutPrefix)
	end
	table.insert(parts, baseName)

	return table.concat(parts, " ")
end

function PetCatalog.GetSpeciesByTier(tier: PetTier): { PetDef }
	return PetCatalog.ByTier[tier] or {}
end

-- Menggabungkan efek semua skill satu spesies. Error jika satu efek ada di dua skill.
local function mergeEffects(speciesId: string, skills: { PetSkill }): SkillEffects
	local merged: { [string]: any } = {}
	for _, skill in skills do
		for key, value in skill.Effects :: any do
			assert(merged[key] == nil, `Efek {key} ganda di {speciesId}`)
			merged[key] = value
		end
	end
	return merged :: any
end

local effectsBySpecies: { [string]: SkillEffects } = {}
for speciesId, stat in PetCatalog.CombatStats do
	effectsBySpecies[speciesId] = mergeEffects(speciesId, stat.Skills)
end

function PetCatalog.GetCombatStats(
	speciesId: string,
	mutationId: string?,
	sizeId: string?
): ResolvedCombatStat?
	local base = PetCatalog.CombatStats[speciesId]
	if not base then
		return nil
	end

	local mutMult = (mutationId and PetCatalog.MutationMultipliers[mutationId]) or 1.00
	local sizeMult = (sizeId and PetCatalog.SizeMultipliers[sizeId]) or PetCatalog.SizeMultipliers.Normal

	local finalHP = math.round(base.BaseHP * mutMult * sizeMult.HP)
	local finalATK = math.round(base.BaseATK * mutMult * sizeMult.ATK)
	local effects = effectsBySpecies[speciesId]
	local finalASPD = math.max(0.25, base.AttackSpeed * sizeMult.ASPD * (1 + (effects.SpeedBonus or 0)))

	return {
		HP = finalHP,
		ATK = finalATK,
		AttackSpeed = finalASPD,
		AttackCooldown = 1 / finalASPD,
		Archetype = base.Archetype,
		TankReduction = base.TankReduction or 0,
		Skills = base.Skills,
		Effects = effects,
	}
end

return PetCatalog