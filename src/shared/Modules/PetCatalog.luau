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

-- Skill tambahan. Efeknya dijalankan DungeonService dari angka di sini; field yang kosong = tanpa efek itu.
-- Desc harus sama dengan angkanya. Efek tim tidak menumpuk: dipakai yang terbesar dari pet yang masih hidup.
export type SecondSkill = {
	Name: string,
	Desc: string,
	Kind: "Passive" | "Active",
	MomentumPerHit: number?, -- tambahan damage pet ini per serangan sebelumnya di lantai ini; 0.02 = 2%
	MomentumMax: number?,
	TeamDamageReduction: number?, -- 0.12 = tim menerima damage 12% lebih kecil
	TeamHealPercent: number?, -- bagian HP maksimal yang pulih untuk setiap pet hidup
	TeamHealInterval: number?, -- detik
	RebirthHPPercent: number?, -- sekali per lantai, bangkit dengan HP ini saat seharusnya kalah
	RebirthStrike: number?, -- pengali ATK serangan balasan saat bangkit
}

export type CombatStat = {
	BaseHP: number,
	BaseATK: number,
	AttackSpeed: number, -- hit per detik
	SkillMultiplier: number,
	Archetype: PetArchetype,
	SkillName: string,
	SkillDesc: string,
	Skill2: SecondSkill?,
}

export type ResolvedCombatStat = {
	HP: number,
	ATK: number,
	AttackSpeed: number,
	SkillMultiplier: number,
	AttackCooldown: number, -- 1 / AttackSpeed (untuk validasi server di PetAttackTick)
	Archetype: PetArchetype,
	SkillName: string,
	SkillDesc: string,
	Skill2: SecondSkill?,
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
		BaseHP = 120, BaseATK = 18, AttackSpeed = 1.00, SkillMultiplier = 1.8, Archetype = "Balanced",
		SkillName = "Shard Sniff", SkillDesc = "+12% Shards",
	},
	BerryHedgehog = {
		BaseHP = 150, BaseATK = 17, AttackSpeed = 0.90, SkillMultiplier = 1.8, Archetype = "Tank",
		SkillName = "Nut Stash", SkillDesc = "+8% / +16% Shards", -- Padanan AcornSquirrel
	},
	SproutBunny = {
		BaseHP = 125, BaseATK = 21, AttackSpeed = 1.20, SkillMultiplier = 1.8, Archetype = "Striker",
		SkillName = "Dew Hop", SkillDesc = "+6% Dew Drop", -- Padanan LeafBunny
	},
	ClayWorm = {
		BaseHP = 170, BaseATK = 20, AttackSpeed = 0.85, SkillMultiplier = 1.9, Archetype = "Tank",
		SkillName = "Sprout Peck", SkillDesc = "+8% DMG on Floors 1-3", -- Padanan SeedChick
	},
	PebbleFrog = {
		BaseHP = 165, BaseATK = 25, AttackSpeed = 1.05, SkillMultiplier = 1.9, Archetype = "Balanced",
		SkillName = "Coin Leap", SkillDesc = "+15% Coins",
	},

	-- UNCOMMON (5)
	CloverCat = {
		BaseHP = 220, BaseATK = 36, AttackSpeed = 1.25, SkillMultiplier = 2.0, Archetype = "Striker",
		SkillName = "Lucky Purr", SkillDesc = "+6% Crit, +5% Coins",
	},
	DewSnail = {
		BaseHP = 290, BaseATK = 32, AttackSpeed = 0.85, SkillMultiplier = 2.0, Archetype = "Tank",
		SkillName = "Dew Trail", SkillDesc = "+8% party SPD",
	},
	PollenBee = {
		BaseHP = 210, BaseATK = 42, AttackSpeed = 1.40, SkillMultiplier = 2.1, Archetype = "Assassin",
		SkillName = "Honey Rush", SkillDesc = "+12% SPD at floor start", -- Padanan AmberBee
	},
	SunChick = {
		BaseHP = 250, BaseATK = 41, AttackSpeed = 1.15, SkillMultiplier = 2.1, Archetype = "Balanced",
		SkillName = "Calm Wing", SkillDesc = "-10% burst cooldown", -- Padanan MistMoth
	},
	LeafGecko = {
		BaseHP = 275, BaseATK = 43, AttackSpeed = 1.10, SkillMultiplier = 2.1, Archetype = "Bruiser",
		SkillName = "Shell Guard", SkillDesc = "-10% damage taken", -- Padanan BarkBeetle
	},

	-- RARE (5)
	FernFox = {
		BaseHP = 420, BaseATK = 68, AttackSpeed = 1.25, SkillMultiplier = 2.3, Archetype = "Striker",
		SkillName = "Razor Leaf", SkillDesc = "+14% Crit Chance",
	},
	MistAxolotl = {
		BaseHP = 510, BaseATK = 64, AttackSpeed = 1.05, SkillMultiplier = 2.4, Archetype = "Support/Tank",
		SkillName = "Chill Bite", SkillDesc = "+12% DMG vs mini-bosses", -- Padanan FrostPip
	},
	GlowShroom = {
		BaseHP = 540, BaseATK = 66, AttackSpeed = 0.95, SkillMultiplier = 2.4, Archetype = "Tank",
		SkillName = "Spore Rot", SkillDesc = "3s poison every 6s",
	},
	AmberBeetle = {
		BaseHP = 560, BaseATK = 72, AttackSpeed = 0.90, SkillMultiplier = 2.4, Archetype = "Bruiser",
		SkillName = "Crusher Claw", SkillDesc = "+10% damage taken", -- Padanan CoralCrab
	},
	CinderMantis = {
		BaseHP = 440, BaseATK = 88, AttackSpeed = 1.35, SkillMultiplier = 2.5, Archetype = "Assassin",
		SkillName = "Solar Glint", SkillDesc = "+15% Crit DMG on normal floors", -- Padanan SunGecko
	},

	-- MYTHIC (5)
	LotusKoi = {
		BaseHP = 920, BaseATK = 125, AttackSpeed = 1.05, SkillMultiplier = 2.7, Archetype = "Support/Tank",
		SkillName = "Tidal Surge", SkillDesc = "+20% DMG in Rain",
	},
	BrambleWolf = {
		BaseHP = 900, BaseATK = 145, AttackSpeed = 1.25, SkillMultiplier = 2.7, Archetype = "Bruiser",
		SkillName = "Solar Fang", SkillDesc = "+20% DMG in Sunburst", -- Padanan FlareHound
	},
	SporeMoth = {
		BaseHP = 820, BaseATK = 150, AttackSpeed = 1.30, SkillMultiplier = 2.8, Archetype = "Striker",
		SkillName = "Spore Crown", SkillDesc = "+22% DMG in SporeNight", -- Padanan MycelStag
	},
	ThornGriffin = {
		BaseHP = 980, BaseATK = 155, AttackSpeed = 1.15, SkillMultiplier = 2.8, Archetype = "Bruiser",
		SkillName = "Gale Talon", SkillDesc = "Every 5th attack hits twice", -- Padanan StormOwl
	},
	AuroraJelly = {
		BaseHP = 950, BaseATK = 162, AttackSpeed = 1.20, SkillMultiplier = 2.9, Archetype = "Mage/AoE",
		SkillName = "Prism Rend", SkillDesc = "Ignores 20% armor", -- Padanan CrystalLynx
	},

	-- ANCIENT (4)
	JadeTurtle = {
		BaseHP = 2050, BaseATK = 210, AttackSpeed = 0.85, SkillMultiplier = 3.0, Archetype = "Heavy Tank",
		SkillName = "Bastion Roar", SkillDesc = "+25% Boss DMG, buffs last +2s",
	},
	SolarStag = {
		BaseHP = 1620, BaseATK = 265, AttackSpeed = 1.20, SkillMultiplier = 3.1, Archetype = "Striker",
		SkillName = "Crown Strike", SkillDesc = "+30% Boss DMG, +10% Boss Shards", -- Padanan GildedGriffin
	},
	MyceliumOwl = {
		BaseHP = 1580, BaseATK = 280, AttackSpeed = 1.25, SkillMultiplier = 3.2, Archetype = "Mage/AoE",
		SkillName = "Rift Howl", SkillDesc = "+25% party Crit DMG for 4s", -- Padanan AetherWolf
	},
	ObsidianBoar = {
		BaseHP = 2150, BaseATK = 275, AttackSpeed = 0.95, SkillMultiplier = 3.1, Archetype = "Bruiser",
		SkillName = "Titanic Charge", SkillDesc = "+4% DMG per floor, up to +20%",
	},

	-- DEMIGOD (3)
	SolsticeFox = {
		BaseHP = 3150, BaseATK = 530, AttackSpeed = 1.45, SkillMultiplier = 3.4, Archetype = "Burst/Assassin",
		SkillName = "Solar Flare", SkillDesc = "260% DPS and 4s burn (Apex Strike every 10s)",
		Skill2 = {
			Name = "Solstice Momentum", Kind = "Passive", Desc = "+2% DMG per hit, up to +20%. Resets each floor",
			MomentumPerHit = 0.02, MomentumMax = 0.20,
		},
	},
	VerdantDragon = {
		BaseHP = 3850, BaseATK = 520, AttackSpeed = 1.15, SkillMultiplier = 3.5, Archetype = "Apex Bruiser",
		SkillName = "Verdant Roar", SkillDesc = "240% DPS, +10% SPD and regen for 5s (Apex Strike every 10s)",
		Skill2 = {
			Name = "Verdant Canopy", Kind = "Passive", Desc = "Team takes 12% less DMG and heals 4% HP every 10s",
			TeamDamageReduction = 0.12, TeamHealPercent = 0.04, TeamHealInterval = 10,
		},
	},
	EclipsePhoenix = {
		BaseHP = 3400, BaseATK = 580, AttackSpeed = 1.30, SkillMultiplier = 3.5, Archetype = "Apex Nuker",
		SkillName = "Eclipse Execute", SkillDesc = "280% DPS, +40% DMG to bosses at 30% HP or less (Apex Strike every 10s)",
		Skill2 = {
			Name = "Eclipse Rebirth", Kind = "Passive", Desc = "Once per floor, revives with 30% HP and strikes for 300% ATK",
			RebirthHPPercent = 0.30, RebirthStrike = 3.0,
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
	local finalASPD = math.max(0.25, base.AttackSpeed * sizeMult.ASPD)

	return {
		HP = finalHP,
		ATK = finalATK,
		AttackSpeed = finalASPD,
		SkillMultiplier = base.SkillMultiplier,
		AttackCooldown = 1 / finalASPD,
		Archetype = base.Archetype,
		SkillName = base.SkillName,
		SkillDesc = base.SkillDesc,
		Skill2 = base.Skill2,
	}
end

return PetCatalog