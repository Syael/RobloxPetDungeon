--!strict
-- DungeonService: mengatur masuk dungeon, penyelesaian lantai F1 sampai F25, dan hadiahnya.
-- Lantai, modifier, waktu, dan hadiah selalu ditentukan server. Selama InDungeon, gacha, fuse, konversi,
-- dan plot terkunci. Sesi aktif hanya ada di memori server; progres dan hadiah ada di ProfileStore.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Constants = require(ReplicatedStorage.Constants)
local PetCatalog = require(ReplicatedStorage.Modules.PetCatalog)
local ProfileStore = require(ServerScriptService.Modules.ProfileStore)
local RemoteGuard = require(ServerScriptService.Modules.RemoteGuard)
local Remotes = require(ReplicatedStorage.RemotesBootstrap)

local START_FLOOR = 1 -- setiap run selalu mulai dari sini

-- Kelonggaran untuk jeda jaringan yang naik turun. Rata-rata serangan tetap tidak bisa melebihi AttackCooldown.
local ATTACK_TOLERANCE_SEC = 0.15

type Fighter = {
	SpeciesId: string,
	Stats: PetCatalog.ResolvedCombatStat,
	NextAttackAt: number, -- os.clock()
}

type Session = {
	RunId: string?, -- nil = tidak ada run aktif
	FloorStartedAt: number,
	ActiveModifier: string?,
	InFlightLock: boolean, -- true selama satu permintaan sedang diproses
	Fighters: { [string]: Fighter }, -- kunci: PetId; stat pet dihitung sekali saat run dimulai
	LastExitAt: number?, -- untuk ReentryCooldownSec
}

local sessions: { [number]: Session } = {} -- kunci: UserId

local function getSession(player: Player): Session
	local existing = sessions[player.UserId]
	if existing then
		return existing
	end
	local session: Session = { FloorStartedAt = 0, InFlightLock = false, Fighters = {} }
	sessions[player.UserId] = session
	return session
end

local function endRun(session: Session)
	session.RunId = nil
	session.FloorStartedAt = 0
	session.Fighters = {}
	session.ActiveModifier = nil
end

-- Pet tidak bisa bertambah atau berkurang selama run, jadi stat cukup dihitung sekali.
-- Pet yang spesiesnya tidak ada di PetCatalog tidak bisa menyerang.
local function createFighters(profile: ProfileStore.Profile): { [string]: Fighter }
	local fighters: { [string]: Fighter } = {}
	for petId, pet in profile.Pets do
		-- Profil belum menyimpan mutasi dan ukuran, jadi keduanya memakai nilai dasar.
		local stats = PetCatalog.GetCombatStats(pet.SpeciesId, nil, nil)
		if stats then
			fighters[petId] = { SpeciesId = pet.SpeciesId, Stats = stats, NextAttackAt = 0 }
		end
	end
	return fighters
end

local function startFloorTimer(session: Session, floor: number)
	session.FloorStartedAt = os.time()
	-- Deterministik: lantai yang sama selalu mendapat modifier yang sama.
	session.ActiveModifier = Constants.ModifierPool[(floor - 1) % #Constants.ModifierPool + 1]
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

local function enterDungeon(player: Player, startFloor: number?): Remotes.Result
	if not RemoteGuard.Allow(player, "EnterDungeon", 0.5) then
		return fail("RateLimited")
	end
	local session = getSession(player)
	return withLock(session, function(): Remotes.Result
		local profile = ProfileStore.Get(player)
		if not profile then
			return fail("ProfileNotLoaded")
		end
		if profile.InDungeon == true then
			return fail("InDungeon")
		end
		if session.LastExitAt and os.time() - session.LastExitAt < Constants.ReentryCooldownSec then
			return fail("ReentryCooldown")
		end
		-- Client tidak boleh memilih lantai: lantai tinggi hanya bisa dicapai dengan menyelesaikan lantai sebelumnya.
		if startFloor ~= nil and startFloor ~= START_FLOOR then
			return fail("InvalidFloor")
		end
		local floor = START_FLOOR

		-- Mulai dari sini jangan ada kode yang yield: transaksi harus selesai utuh.
		assert(ProfileStore.SetInDungeon(player, true, floor), "Gagal masuk dungeon")
		session.RunId = HttpService:GenerateGUID(false)
		session.Fighters = createFighters(profile)
		startFloorTimer(session, floor)
		return {
			Ok = true,
			Data = { InDungeon = true, CurrentFloor = floor, ActiveModifier = session.ActiveModifier },
		}
	end)
end

local function clearFloor(player: Player): Remotes.Result
	if not RemoteGuard.Allow(player, "ClearFloor", 0.5) then
		return fail("RateLimited")
	end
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
		if os.time() - session.FloorStartedAt < Constants.MinFloorClearSeconds then
			return fail("TooFast")
		end

		-- Mulai dari sini jangan ada kode yang yield: transaksi harus selesai utuh.
		local reward = assert(ProfileStore.CompleteFloor(player), "Hadiah lantai gagal diberikan")
		if reward.Completed then
			endRun(session)
		else
			startFloorTimer(session, reward.CurrentFloor)
		end
		return {
			Ok = true,
			Data = {
				Floor = reward.Floor,
				Shards = reward.Shards,
				Essence = reward.Essence,
				MilestoneEssence = reward.MilestoneEssence,
				Completed = reward.Completed,
				CurrentFloor = reward.CurrentFloor,
				ActiveModifier = session.ActiveModifier,
			},
		}
	end)
end

local function leaveDungeon(player: Player): Remotes.Result
	if not RemoteGuard.Allow(player, "LeaveDungeon", 0.5) then
		return fail("RateLimited")
	end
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
	if not RemoteGuard.Allow(player, "GetDungeonState", 0.5) then
		return fail("RateLimited")
	end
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
			WeeklyEssenceEarned = profile.WeeklyEssenceEarned,
			WeeklyEssenceCap = Constants.WeeklyEssenceCap,
			WeeklyResetAt = profile.WeeklyResetAt,
			ClaimedMilestoneFloors = profile.ClaimedMilestoneFloors,
		},
	}
end

-- Satu serangan satu pet. Batas frekuensinya per pet sesuai AttackCooldown, jadi tidak memakai RemoteGuard.Allow.
-- Belum ada musuh: Damage hanya dilaporkan, belum menentukan ClearFloor atau hadiah.
local function petAttackTick(player: Player, petId: string): Remotes.Result
	local session = getSession(player)
	if not session.RunId then
		return fail("NotInDungeon")
	end
	local fighter = session.Fighters[petId]
	if not fighter then
		return fail("PetNotInRun")
	end
	local now = os.clock()
	if now < fighter.NextAttackAt - ATTACK_TOLERANCE_SEC then
		return fail("AttackTooFast")
	end
	local stats = fighter.Stats
	-- Dihitung dari jadwal, bukan dari waktu tiba, supaya tick yang datang sedikit lebih awal tidak menambah jatah.
	fighter.NextAttackAt = math.max(now, fighter.NextAttackAt) + stats.AttackCooldown
	return {
		Ok = true,
		Data = {
			PetId = petId,
			SpeciesId = fighter.SpeciesId,
			Damage = stats.ATK,
			AttackCooldown = stats.AttackCooldown,
			SkillName = stats.SkillName,
			SkillDesc = stats.SkillDesc,
		},
	}
end

local function isString(value: any): boolean
	return type(value) == "string"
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

local guardedEnterDungeon = RemoteGuard.Wrap({ Args = { isOptionalNumber } }, enterDungeon)
Remotes.Functions.EnterDungeon.OnServerInvoke = function(player: Player, startFloor: any): Remotes.Result
	-- Selalu meneruskan satu argumen, supaya InvokeServer() tanpa startFloor tetap lolos hitungan argumen.
	return guardedEnterDungeon(player, startFloor)
end
Remotes.Functions.ClearFloor.OnServerInvoke = RemoteGuard.Wrap({ Args = {} }, clearFloor)
Remotes.Functions.LeaveDungeon.OnServerInvoke = RemoteGuard.Wrap({ Args = {} }, leaveDungeon)
Remotes.Functions.GetDungeonState.OnServerInvoke = RemoteGuard.Wrap({ Args = {} }, getDungeonState)
Remotes.Functions.PetAttackTick.OnServerInvoke = RemoteGuard.Wrap({ Args = { isString } }, petAttackTick)

Players.PlayerRemoving:Connect(onPlayerRemoving)
