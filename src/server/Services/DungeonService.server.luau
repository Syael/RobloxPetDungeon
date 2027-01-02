--!strict
-- DungeonService: mengatur masuk dungeon, penyelesaian lantai F1 sampai F25, dan hadiahnya.
-- Lantai, modifier, waktu, dan hadiah selalu ditentukan server. Selama InDungeon, gacha, fuse, konversi,
-- dan plot terkunci. Lantai baru bisa diselesaikan setelah semua wave dikalahkan lewat PetAttackTick.
-- Musuh membalas sesuai jadwal server. Jika semua pet kalah, run berakhir; hadiah lantai yang sudah selesai tetap ada.
-- Sesi aktif hanya ada di memori server; progres dan hadiah ada di ProfileStore.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Constants = require(ReplicatedStorage.Configs.Constants)
local PetCatalog = require(ReplicatedStorage.Configs.PetCatalog)
local ProfileStore = require(ServerScriptService.Modules.ProfileStore)
local Proximity = require(ServerScriptService.Modules.Proximity)
local RemoteGuard = require(ServerScriptService.Modules.RemoteGuard)
local WeatherService = require(ServerScriptService.Modules.WeatherService)
local Remotes = require(ReplicatedStorage.Modules.RemotesBootstrap)

local START_FLOOR = 1 -- setiap run selalu mulai dari sini
local GATE_TAG = "DungeonPortal" -- cahaya gerbang di map, dipasang BuildLayout.luau

-- Kelonggaran untuk jeda jaringan yang naik turun. Rata-rata serangan tetap tidak bisa melebihi AttackCooldown.
local ATTACK_TOLERANCE_SEC = 0.15

-- Selama masih hidup, pet ini diserang lebih dulu.
local TANK_ARCHETYPES: { [PetCatalog.PetArchetype]: boolean } = {
	Tank = true,
	["Heavy Tank"] = true,
	["Support/Tank"] = true,
}

type Fighter = {
	Slot: number, -- urutan tim dan giliran diserang, mulai dari 1
	HP: number, -- 0 = kalah sampai run selesai; HP maksimal ada di Stats.HP
	SpeciesId: string,
	Stats: PetCatalog.ResolvedCombatStat,
	NextAttackAt: number, -- os.clock()
	Hits: number, -- untuk SkillEveryHits
	FloorHits: number, -- serangan di lantai ini, untuk MomentumPerHit
	HasRebirthed: boolean, -- RebirthHPPercent sudah dipakai di lantai ini
}

-- Dikirim ke client apa adanya.
export type Battle = {
	Floor: number,
	Wave: number,
	WaveCount: number,
	EnemyHP: number,
	EnemyMaxHP: number,
	IsBoss: boolean,
	IsCleared: boolean, -- semua wave sudah kalah
	ClearableAt: number, -- os.time() paling awal ClearFloor diterima
	Revision: number, -- naik setiap HP musuh berubah, supaya client bisa mengabaikan keadaan yang lebih lama
}

type Session = {
	RunId: string?, -- nil = tidak ada run aktif
	FloorStartedAt: number,
	ActiveModifier: string?,
	InFlightLock: boolean, -- true selama satu permintaan sedang diproses
	Fighters: { [string]: Fighter }, -- tim run ini; kunci: PetId, stat dihitung sekali saat run dimulai
	Battle: Battle?, -- nil = tidak ada run aktif
	LastTargetSlot: number, -- Slot yang terakhir diserang musuh
	LastExitAt: number?, -- untuk ReentryCooldownSec
}

local sessions: { [number]: Session } = {} -- kunci: UserId

local function getSession(player: Player): Session
	local existing = sessions[player.UserId]
	if existing then
		return existing
	end
	local session: Session = { FloorStartedAt = 0, InFlightLock = false, Fighters = {}, LastTargetSlot = 0 }
	sessions[player.UserId] = session
	return session
end

local function endRun(session: Session)
	session.RunId = nil
	session.FloorStartedAt = 0
	session.Fighters = {}
	session.Battle = nil
	session.LastTargetSlot = 0
	session.ActiveModifier = nil
end

-- nil jika spesiesnya tidak ada di PetCatalog, jadi tidak bisa bertarung.
local function createFighter(pet: ProfileStore.Pet): Fighter?
	local stats = PetCatalog.GetCombatStats(pet.SpeciesId, pet.MutationId, pet.SizeId)
	if not stats then
		return nil
	end
	return {
		Slot = 0, -- diisi createFighters
		HP = stats.HP,
		SpeciesId = pet.SpeciesId,
		Stats = stats,
		NextAttackAt = 0,
		Hits = 0,
		FloorHits = 0,
		HasRebirthed = false,
	}
end

-- Rata-rata kerusakan per detik.
local function getPower(fighter: Fighter): number
	local stats = fighter.Stats
	local strike = stats.Effects.StrikeMultiplier or 1
	local averageHit = stats.ATK * (Constants.SkillEveryHits - 1 + strike) / Constants.SkillEveryHits
	return averageHit * stats.AttackSpeed
end

-- Tim pilihan pemain (PartyIds). Jika tidak ada satu pun yang bisa bertarung, pet dengan kerusakan tertinggi.
-- Pet tidak bisa bertambah atau berkurang selama run, jadi stat cukup dihitung sekali.
local function createFighters(profile: ProfileStore.Profile): { [string]: Fighter }
	type Candidate = { PetId: string, Fighter: Fighter }
	local candidates: { Candidate } = {}
	for _, petId in profile.PartyIds do
		local pet = profile.Pets[petId]
		local fighter = if pet then createFighter(pet) else nil
		if fighter then
			table.insert(candidates, { PetId = petId, Fighter = fighter })
		end
	end
	if #candidates == 0 then
		for petId, pet in profile.Pets do
			local fighter = createFighter(pet)
			if fighter then
				table.insert(candidates, { PetId = petId, Fighter = fighter })
			end
		end
		table.sort(candidates, function(a: Candidate, b: Candidate): boolean
			local powerA, powerB = getPower(a.Fighter), getPower(b.Fighter)
			if powerA ~= powerB then
				return powerA > powerB
			end
			return a.PetId < b.PetId
		end)
	end
	local fighters: { [string]: Fighter } = {}
	for index = 1, math.min(#candidates, Constants.DungeonTeamSize) do
		local candidate = candidates[index]
		candidate.Fighter.Slot = index
		fighters[candidate.PetId] = candidate.Fighter
	end
	-- Berlaku sepanjang run, supaya jadwal serangan client dan server selalu sama.
	local speedBonus = 0
	for _, fighter in fighters do
		speedBonus = math.max(speedBonus, fighter.Stats.Effects.TeamSpeedBonus or 0)
	end
	for _, fighter in fighters do
		fighter.Stats.AttackSpeed *= 1 + speedBonus
		fighter.Stats.AttackCooldown = 1 / fighter.Stats.AttackSpeed
	end
	return fighters
end

local function startWave(battle: Battle, wave: number)
	local isBoss = wave == battle.WaveCount and battle.Floor % Constants.BossFloorInterval == 0
	local floorHP = Constants.EnemyBaseHP * Constants.EnemyHPGrowth ^ (battle.Floor - 1)
	local multiplier = if isBoss then Constants.BossHPMultiplier else 1
	battle.Wave = wave
	battle.IsBoss = isBoss
	battle.EnemyMaxHP = math.round(floorHP * Constants.WaveHPShares[wave] * multiplier)
	battle.EnemyHP = battle.EnemyMaxHP
end

-- Lantai yang sama selalu mendapat modifier yang sama.
local function getModifierId(floor: number): string
	return Constants.ModifierPool[(floor - 1) % #Constants.ModifierPool + 1]
end

local function getModifier(battle: Battle): Constants.FloorModifier
	return Constants.FloorModifiers[getModifierId(battle.Floor)]
end

-- Kerusakan ke musuh setelah pengurangan dari modifier lantai.
local function reduceDamage(battle: Battle, damage: number): number
	return math.round(damage * (1 - (getModifier(battle).EnemyDamageReduction or 0)))
end

-- Kerusakan berlebih tidak terbawa ke wave berikutnya.
local function damageEnemy(battle: Battle, damage: number)
	battle.Revision += 1
	battle.EnemyHP = math.max(0, battle.EnemyHP - damage)
	if battle.EnemyHP > 0 then
		return
	end
	if battle.Wave < battle.WaveCount then
		startWave(battle, battle.Wave + 1)
	else
		battle.IsCleared = true
	end
end

-- Nilai terbesar satu efek tim dari pet yang masih hidup, atau 0. Efek yang sama tidak menumpuk.
local function getTeamEffect(session: Session, getValue: (effects: PetCatalog.SkillEffects) -> number?): number
	local best = 0
	for _, fighter in session.Fighters do
		if fighter.HP > 0 then
			best = math.max(best, getValue(fighter.Stats.Effects) or 0)
		end
	end
	return best
end

local function getTeamDamageBonus(effects: PetCatalog.SkillEffects): number?
	return effects.TeamDamageBonus
end

local function getTeamDamageReduction(effects: PetCatalog.SkillEffects): number?
	return effects.TeamDamageReduction
end

local function getCoinBonus(effects: PetCatalog.SkillEffects): number?
	return effects.CoinBonus
end

local function getShardBonus(effects: PetCatalog.SkillEffects): number?
	return effects.ShardBonus
end

-- Jumlah semua bonus damage untuk serangan fighter berikutnya; 0.10 = +10%.
local function getDamageBonus(session: Session, battle: Battle, fighter: Fighter): number
	local effects = fighter.Stats.Effects
	local bonus = getTeamEffect(session, getTeamDamageBonus)
	if effects.DamageBonus and battle.Floor <= (effects.DamageMaxFloor or math.huge) then
		bonus += effects.DamageBonus
	end
	bonus += math.min(battle.Floor * (effects.DamagePerFloor or 0), effects.DamagePerFloorMax or 0)
	bonus += math.min(fighter.FloorHits * (effects.MomentumPerHit or 0), effects.MomentumMax or 0)
	if battle.IsBoss then
		bonus += effects.BossDamageBonus or 0
	end
	if effects.Weather == WeatherService.GetCurrentWeather() then
		bonus += effects.WeatherDamageBonus or 0
	end
	return bonus
end

-- Pertarungan dan tim untuk client, atau nil di luar run.
local function getBattleData(session: Session): any
	if not session.Battle then
		return nil
	end
	local team = {}
	for petId, fighter in session.Fighters do
		team[fighter.Slot] = {
			PetId = petId,
			AttackCooldown = fighter.Stats.AttackCooldown,
			HP = fighter.HP,
			MaxHP = fighter.Stats.HP,
		}
	end
	return {
		State = table.clone(session.Battle),
		Team = team,
		CoinBonus = getTeamEffect(session, getCoinBonus),
		ShardBonus = getTeamEffect(session, getShardBonus),
	}
end

-- Pet hidup dengan Slot berikutnya setelah LastTargetSlot, lalu kembali ke awal. Tank didahulukan.
-- nil jika semua pet sudah kalah.
local function pickTarget(session: Session): Fighter?
	local hasTank = false
	for _, fighter in session.Fighters do
		if fighter.HP > 0 and TANK_ARCHETYPES[fighter.Stats.Archetype] then
			hasTank = true
		end
	end
	local target: Fighter? = nil
	local bestDistance = math.huge
	for _, fighter in session.Fighters do
		if fighter.HP > 0 and (not hasTank or TANK_ARCHETYPES[fighter.Stats.Archetype]) then
			local distance = (fighter.Slot - session.LastTargetSlot - 1) % Constants.DungeonTeamSize
			if distance < bestDistance then
				target, bestDistance = fighter, distance
			end
		end
	end
	return target
end

-- Dipanggil saat HP fighter habis. Jika skill-nya membangkitkan, fighter pulih, membalas serangan, dan
-- nama skill itu dikembalikan. Tidak yield.
local function tryRebirth(fighter: Fighter, battle: Battle): string?
	if fighter.HasRebirthed then
		return nil
	end
	for _, skill in fighter.Stats.Skills do
		local hpPercent = skill.Effects.RebirthHPPercent
		if hpPercent then
			fighter.HasRebirthed = true
			fighter.HP = math.round(fighter.Stats.HP * hpPercent)
			damageEnemy(battle, reduceDamage(battle, fighter.Stats.ATK * (skill.Effects.RebirthStrike or 0)))
			return skill.Name
		end
	end
	return nil
end

-- Mengurangi HP satu pet, memberi tahu client, dan mengakhiri run jika semua pet kalah. Tidak yield.
local function damageFighter(player: Player, session: Session, battle: Battle, target: Fighter, damage: number)
	target.HP = math.max(0, target.HP - damage)
	local skillName = if target.HP <= 0 then tryRebirth(target, battle) else nil
	local rebornPetId: string? = nil
	if skillName then
		for petId, fighter in session.Fighters do
			if fighter == target then
				rebornPetId = petId
			end
		end
	end
	if pickTarget(session) then
		Remotes.Events.DungeonStateChanged:FireClient(player, {
			Battle = getBattleData(session),
			RebornPetId = rebornPetId,
			SkillName = skillName,
		})
		return
	end
	-- Semua pet kalah. Hadiah lantai yang sudah selesai sudah ada di profil sejak CompleteFloor.
	ProfileStore.SetInDungeon(player, false, 0)
	session.LastExitAt = os.time()
	endRun(session)
	Remotes.Events.DungeonStateChanged:FireClient(player, { DefeatedOnFloor = battle.Floor })
end

-- Satu serangan musuh. Tidak yield.
local function enemyAttack(player: Player, session: Session, battle: Battle)
	local target = pickTarget(session)
	if not target then
		return
	end
	local multiplier = if battle.IsBoss then Constants.BossATKMultiplier else 1
	multiplier *= (1 + (getModifier(battle).EnemyDamageBonus or 0))
		* (1 - target.Stats.TankReduction)
		* (1 - (target.Stats.Effects.DamageReduction or 0))
		* (1 - getTeamEffect(session, getTeamDamageReduction))
	local damage = math.round(Constants.EnemyBaseATK * Constants.EnemyATKGrowth ^ (battle.Floor - 1) * multiplier)
	session.LastTargetSlot = target.Slot
	damageFighter(player, session, battle, target, damage)
end

-- Berhenti sendiri saat lantai selesai, atau saat battle ini sudah diganti atau dihapus.
local function runEnemyAttacks(player: Player, session: Session, battle: Battle)
	local interval = Constants.EnemyAttackInterval / (1 + (getModifier(battle).EnemySpeedBonus or 0))
	while true do
		task.wait(interval)
		if session.Battle ~= battle or battle.IsCleared then
			return
		end
		enemyAttack(player, session, battle)
	end
end

-- Pemulihan HP musuh dari modifier lantai. Berhenti seperti runEnemyAttacks.
local function runEnemyRegen(player: Player, session: Session, battle: Battle, percent: number, interval: number)
	while true do
		task.wait(interval)
		if session.Battle ~= battle or battle.IsCleared then
			return
		end
		battle.EnemyHP = math.min(battle.EnemyMaxHP, battle.EnemyHP + math.round(battle.EnemyMaxHP * percent))
		battle.Revision += 1
		Remotes.Events.DungeonStateChanged:FireClient(player, { Battle = getBattleData(session) })
	end
end

-- Penyembuhan tim dari skill setiap interval detik. Berhenti seperti runEnemyAttacks.
local function runTeamHeals(player: Player, session: Session, battle: Battle, interval: number)
	while true do
		task.wait(interval)
		if session.Battle ~= battle or battle.IsCleared then
			return
		end
		-- Hanya penyembuh yang masih hidup dan jadwalnya sama.
		local percent = getTeamEffect(session, function(effects): number?
			return if effects.TeamHealInterval == interval then effects.TeamHealPercent else nil
		end)
		if percent > 0 then
			for _, fighter in session.Fighters do
				if fighter.HP > 0 then
					fighter.HP = math.min(fighter.Stats.HP, fighter.HP + math.round(fighter.Stats.HP * percent))
				end
			end
			Remotes.Events.DungeonStateChanged:FireClient(player, { Battle = getBattleData(session) })
		end
	end
end

local function startFloor(player: Player, session: Session, floor: number)
	session.FloorStartedAt = os.time()
	for _, fighter in session.Fighters do
		fighter.FloorHits = 0
		fighter.HasRebirthed = false
	end
	session.ActiveModifier = getModifierId(floor)
	local battle: Battle = {
		Floor = floor,
		Wave = 1,
		WaveCount = #Constants.WaveHPShares,
		EnemyHP = 0,
		EnemyMaxHP = 0,
		IsBoss = false,
		IsCleared = false,
		ClearableAt = session.FloorStartedAt + Constants.MinFloorClearSeconds,
		Revision = 0,
	}
	startWave(battle, 1)
	session.Battle = battle
	task.spawn(runEnemyAttacks, player, session, battle)
	local modifier = getModifier(battle)
	if modifier.RegenPercent and modifier.RegenInterval then
		task.spawn(runEnemyRegen, player, session, battle, modifier.RegenPercent, modifier.RegenInterval)
	end
	local healIntervals: { [number]: boolean } = {}
	for _, fighter in session.Fighters do
		local interval = fighter.Stats.Effects.TeamHealInterval
		if interval and not healIntervals[interval] then
			healIntervals[interval] = true
			task.spawn(runTeamHeals, player, session, battle, interval)
		end
	end
end

local function isOptionalNumber(value: any): boolean
	return value == nil or type(value) == "number"
end

local function fail(reason: string): Remotes.Result
	return { Ok = false, Error = reason }
end

local function isValidFloor(floor: number): boolean
	return floor % 1 == 0 and floor >= 1 and floor <= Constants.MaxFloors
end

-- Menjalankan action sambil memegang InFlightLock. Lock selalu dilepas, juga saat action error.
local function withLock(session: Session, action: () -> Remotes.Result): Remotes.Result
	if session.InFlightLock then
		return fail("Busy")
	end
	session.InFlightLock = true
	local ok, result = pcall(action)
	session.InFlightLock = false
	if not ok then
		error(result, 0) -- dicatat dan dibalas "InternalError" oleh RemoteGuard
	end
	return result
end

local function enterDungeon(player: Player, requestedFloor: number?): Remotes.Result
	local session = getSession(player)
	return withLock(session, function(): Remotes.Result
		local profile = ProfileStore.Get(player)
		if not profile then
			return fail("ProfileNotLoaded")
		end
		if profile.InDungeon == true then
			return fail("InDungeon")
		end
		-- Hanya untuk memulai run. Jangkauan prompt gerbang 10 stud, jadi InteractRange sudah memberi kelonggaran.
		if not Proximity.IsNearTagged(player, GATE_TAG, Constants.InteractRange) then
			return fail("TooFarFromGate")
		end
		if session.LastExitAt and os.time() - session.LastExitAt < Constants.ReentryCooldownSec then
			return fail("ReentryCooldown")
		end
		-- Client tidak boleh memilih lantai: lantai tinggi hanya bisa dicapai dengan menyelesaikan lantai sebelumnya.
		if requestedFloor ~= nil and requestedFloor ~= START_FLOOR then
			return fail("InvalidFloor")
		end
		local floor = START_FLOOR
		local fighters = createFighters(profile)
		if next(fighters) == nil then
			return fail("NoFighters")
		end

		-- Mulai dari sini jangan ada kode yang yield: transaksi harus selesai utuh.
		assert(ProfileStore.SetInDungeon(player, true, floor), "Gagal masuk dungeon")
		session.RunId = HttpService:GenerateGUID(false)
		session.Fighters = fighters
		startFloor(player, session, floor)
		return {
			Ok = true,
			Data = {
				InDungeon = true,
				CurrentFloor = floor,
				ActiveModifier = session.ActiveModifier,
				Battle = getBattleData(session),
			},
		}
	end)
end

local function clearFloor(player: Player): Remotes.Result
	local session = getSession(player)
	return withLock(session, function(): Remotes.Result
		local profile = ProfileStore.Get(player)
		if not profile then
			return fail("ProfileNotLoaded")
		end
		if profile.InDungeon == false then
			return fail("NotInDungeon")
		end
		if not session.RunId then
			return fail("InvalidRun")
		end
		-- Lantai diambil dari profil, bukan dari client, jadi progresnya selalu berurutan.
		if not isValidFloor(profile.CurrentFloor) then
			return fail("InvalidFloor")
		end
		if not session.Battle or not session.Battle.IsCleared then
			return fail("EnemiesRemaining")
		end
		if os.time() - session.FloorStartedAt < Constants.MinFloorClearSeconds then
			return fail("TooFast")
		end

		-- Mulai dari sini jangan ada kode yang yield: transaksi harus selesai utuh.
		local reward = assert(
			ProfileStore.CompleteFloor(
				player,
				getTeamEffect(session, getCoinBonus),
				getTeamEffect(session, getShardBonus)
			),
			"Hadiah lantai gagal diberikan"
		)
		if reward.Completed then
			endRun(session)
		else
			-- Hanya pet yang masih hidup yang pulih.
			for _, fighter in session.Fighters do
				if fighter.HP > 0 then
					fighter.HP = fighter.Stats.HP
				end
			end
			startFloor(player, session, reward.CurrentFloor)
		end
		return {
			Ok = true,
			Data = {
				Floor = reward.Floor,
				Coins = reward.Coins,
				Shards = reward.Shards,
				Essence = reward.Essence,
				MilestoneEssence = reward.MilestoneEssence,
				Completed = reward.Completed,
				CurrentFloor = reward.CurrentFloor,
				ActiveModifier = session.ActiveModifier,
				Battle = getBattleData(session),
			},
		}
	end)
end

local function leaveDungeon(player: Player): Remotes.Result
	local session = getSession(player)
	return withLock(session, function(): Remotes.Result
		-- Jangan ada kode yang yield di antara cleanup profil dan sesi.
		if not ProfileStore.SetInDungeon(player, false, 0) then
			return fail("ProfileNotLoaded")
		end
		if session.RunId then
			session.LastExitAt = os.time()
		end
		endRun(session)
		return { Ok = true, Data = { InDungeon = false, CurrentFloor = 0 } }
	end)
end

local function getDungeonState(player: Player): Remotes.Result
	ProfileStore.RefreshWeeklyEssence(player)
	local profile = ProfileStore.Get(player) -- sudah berupa salinan
	if not profile then
		return fail("ProfileNotLoaded")
	end
	return {
		Ok = true,
		Data = {
			InDungeon = profile.InDungeon,
			CurrentFloor = profile.CurrentFloor,
			ActiveModifier = getSession(player).ActiveModifier,
			Battle = getBattleData(getSession(player)),
			WeeklyEssenceEarned = profile.WeeklyEssenceEarned,
			WeeklyEssenceCap = Constants.WeeklyEssenceCap,
			WeeklyResetAt = profile.WeeklyResetAt,
			ClaimedMilestoneFloors = profile.ClaimedMilestoneFloors,
		},
	}
end

-- petIds menggantikan seluruh tim. Daftar kosong mengembalikan pilihan otomatis.
local function setParty(player: Player, petIds: { string }): Remotes.Result
	local profile = ProfileStore.Get(player)
	if not profile then
		return fail("ProfileNotLoaded")
	end
	if profile.InDungeon == true then
		return fail("InDungeon")
	end
	local seen: { [string]: boolean } = {}
	for _, petId in petIds do
		local pet = profile.Pets[petId]
		if seen[petId] then
			return fail("DuplicatePet")
		elseif not pet then
			return fail("PetNotOwned")
		elseif not createFighter(pet) then
			return fail("PetCannotFight")
		end
		seen[petId] = true
	end
	assert(ProfileStore.SetParty(player, petIds), "Tim gagal disimpan")
	return { Ok = true, Data = { PartyIds = petIds } }
end

-- Satu serangan satu pet. Batas frekuensinya per pet sesuai AttackCooldown, jadi tidak memakai Cooldown.
-- Kerusakan selalu dihitung server, dari efek skill di PetCatalog.
local function petAttackTick(player: Player, petId: string): Remotes.Result
	local session = getSession(player)
	local battle = session.Battle
	if not session.RunId or not battle then
		return fail("NotInDungeon")
	end
	if battle.IsCleared then
		return fail("FloorCleared")
	end
	local fighter = session.Fighters[petId]
	if not fighter then
		return fail("PetNotInRun")
	end
	if fighter.HP <= 0 then
		return fail("PetDefeated")
	end
	local now = os.clock()
	if now < fighter.NextAttackAt - ATTACK_TOLERANCE_SEC then
		return fail("AttackTooFast")
	end
	local stats = fighter.Stats
	-- Dihitung dari jadwal, bukan dari waktu tiba, supaya tick yang datang sedikit lebih awal tidak menambah jatah.
	fighter.NextAttackAt = math.max(now, fighter.NextAttackAt) + stats.AttackCooldown
	fighter.Hits += 1
	local damageBonus = getDamageBonus(session, battle, fighter)
	fighter.FloorHits += 1
	local isSkill = fighter.Hits % Constants.SkillEveryHits == 0
	local strike = if isSkill then stats.Effects.StrikeMultiplier or 1 else 1
	local damage = reduceDamage(battle, stats.ATK * strike * (1 + damageBonus))
	damageEnemy(battle, damage)
	-- Serangan yang menyelesaikan lantai tidak dipantulkan, supaya tim tidak kalah di lantai yang sudah menang.
	local reflected = math.round(damage * (getModifier(battle).ReflectPercent or 0))
	if reflected > 0 and not battle.IsCleared then
		damageFighter(player, session, battle, fighter, reflected)
	end
	return {
		Ok = true,
		Data = {
			PetId = petId,
			SpeciesId = fighter.SpeciesId,
			Damage = damage,
			IsSkill = isSkill,
			State = table.clone(battle),
			SkillName = stats.Skills[1].Name,
		},
	}
end

local function isString(value: any): boolean
	return type(value) == "string"
end

-- Hanya array berisi string, tanpa kunci lain, paling banyak DungeonTeamSize.
local function isPetIdList(value: any): boolean
	if type(value) ~= "table" then
		return false
	end
	local count = 0
	for _, petId in value do
		count += 1
		if count > Constants.DungeonTeamSize or type(petId) ~= "string" then
			return false
		end
	end
	return count == #value
end

-- InDungeon dan CurrentFloor di profil dibersihkan oleh ProfileStore.Release.
local function onPlayerRemoving(player: Player)
	local userId = player.UserId
	local session = sessions[userId]
	if not session then
		return
	end
	if session.RunId then
		session.LastExitAt = os.time()
	end
	endRun(session)
	-- Sesi disimpan selama cooldown, supaya masuk ulang ke server ini tidak melewatinya.
	task.delay(Constants.ReentryCooldownSec, function()
		if sessions[userId] == session and not Players:GetPlayerByUserId(userId) then
			sessions[userId] = nil
		end
	end)
end

local guardedEnterDungeon = RemoteGuard.Wrap({ Cooldown = 0.5, Args = { isOptionalNumber } }, enterDungeon)
Remotes.Functions.EnterDungeon.OnServerInvoke = function(player: Player, requestedFloor: any): Remotes.Result
	-- Selalu meneruskan satu argumen, supaya InvokeServer() tanpa requestedFloor tetap lolos hitungan argumen.
	return guardedEnterDungeon(player, requestedFloor)
end
Remotes.Functions.ClearFloor.OnServerInvoke = RemoteGuard.Wrap({ Cooldown = 0.5, Args = {} }, clearFloor)
Remotes.Functions.LeaveDungeon.OnServerInvoke = RemoteGuard.Wrap({ Cooldown = 0.5, Args = {} }, leaveDungeon)
Remotes.Functions.GetDungeonState.OnServerInvoke = RemoteGuard.Wrap({ Cooldown = 0.5, Args = {} }, getDungeonState)
Remotes.Functions.PetAttackTick.OnServerInvoke = RemoteGuard.Wrap({ Args = { isString } }, petAttackTick)
Remotes.Functions.SetParty.OnServerInvoke = RemoteGuard.Wrap({ Cooldown = 0.3, Args = { isPetIdList } }, setParty)

Players.PlayerRemoving:Connect(onPlayerRemoving)
