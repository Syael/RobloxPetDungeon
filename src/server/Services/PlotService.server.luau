--!strict
-- PlotService: membagikan satu nomor plot per pemain (maksimal Constants.MaxPlots).
-- Nomor plot dipasang sebagai atribut "PlotId" di Player, jadi client bisa membacanya.
-- Juga memproses tanam bibit pet, siram, speedup, dan panen di plot tanam pemain (profil Plots, indeks 1 sampai UnlockedPlots).
-- Bibit ritual Demi-God siap dipanen setelah waktu tumbuhnya penuh dan melewati semua cuaca di
-- SeedCatalog.RitualCheckpoints selama pemiliknya ada di server. Waktunya tidak bisa dipercepat. Progresnya disimpan di Plot.RitualSteps.
-- Pemilik Royal Keeper Pass menanam ulang bibit yang sama saat panen (kecuali ritual), dengan harga dan aturan biasa.
-- Jumlah petak yang terbuka dihitung dari Game Pass di Constants.PlotExpansions, tidak dari data tersimpan.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Constants = require(ReplicatedStorage.Configs.Constants)
local GachaTable = require(ServerScriptService.Modules.GachaTable)
local PassOwnership = require(ServerScriptService.Modules.PassOwnership)
local PotionCatalog = require(ReplicatedStorage.Configs.PotionCatalog)
local ProfileStore = require(ServerScriptService.Modules.ProfileStore)
local Proximity = require(ServerScriptService.Modules.Proximity)
local RemoteGuard = require(ServerScriptService.Modules.RemoteGuard)
local WeatherService = require(ServerScriptService.Modules.WeatherService)
local Remotes = require(ReplicatedStorage.Modules.RemotesBootstrap)
local SeedCatalog = require(ReplicatedStorage.Configs.SeedCatalog)

local speedupItems: { [string]: { CostShards: number } } = SeedCatalog.SpeedupItems :: any
local random = Random.new()

local PROFILE_WAIT = 90 -- detik; lebih lama dari batas tunggu session lock di ProfileStore

local plotOwners: { [number]: Player } = {}

local function assignPlot(player: Player)
	if player:GetAttribute("PlotId") ~= nil then
		return
	end
	for plotId = 1, Constants.MaxPlots do
		if plotOwners[plotId] == nil then
			plotOwners[plotId] = player
			player:SetAttribute("PlotId", plotId)
			-- TODO: siapkan model plot di Workspace.
			return
		end
	end
	warn(`[PlotService] Tidak ada plot kosong untuk {player.Name}`)
end

local function releasePlot(player: Player)
	for plotId = 1, Constants.MaxPlots do
		if plotOwners[plotId] == player then
			plotOwners[plotId] = nil
			-- TODO: bersihkan isi plot.
		end
	end
end

local function isNumber(value: any): boolean
	return type(value) == "number"
end

local function isString(value: any): boolean
	return type(value) == "string"
end

local function fail(reason: string): Remotes.Result
	return { Ok = false, Error = reason }
end

local function isUnlockedPlot(profile: ProfileStore.Profile, plotIndex: number): boolean
	return plotIndex % 1 == 0 and plotIndex >= 1 and plotIndex <= profile.UnlockedPlots
end

-- Hanya petak yang diminta yang dihitung, bukan petak terdekat.
local function isNearPlot(player: Player, plotIndex: number): boolean
	return Proximity.IsNearTagged(player, Constants.PlotTag, Constants.PlotRange, function(part)
		return part:GetAttribute("PlotIndex") == plotIndex
	end)
end

local function plantCrop(player: Player, plotIndex: number, seedId: string): Remotes.Result
	local profile = ProfileStore.Get(player)
	if not profile then
		return fail("ProfileNotLoaded")
	end
	if profile.InDungeon == true then
		return fail("InDungeon")
	end
	if not isUnlockedPlot(profile, plotIndex) then
		return fail("InvalidPlot")
	end
	if not isNearPlot(player, plotIndex) then
		return fail("TooFarFromPlot")
	end
	local seed = SeedCatalog.GetSeed(seedId)
	if not seed then
		return fail("UnknownSeed")
	end
	if profile.Plots[plotIndex].SeedId ~= nil then
		return fail("PlotOccupied")
	end
	if seed.IsRitual and SeedCatalog.IsRitualLimitReached(profile.Plots :: any) then
		return fail("RitualActive")
	end
	if SeedCatalog.IsCodexLocked(seed, profile.Codex, profile.Pets, profile.Plots :: any) then
		return fail("SeedLocked")
	end
	if not SeedCatalog.IsFloorReached(seed, profile.HighestFloor) then
		return fail("SeedFloorLocked")
	end
	if
		seed.WeeklyLimit
		and not profile.Seeds[seedId]
		and SeedCatalog.GetWeeklyBought(seedId, profile, os.time()) >= seed.WeeklyLimit
	then
		return fail("WeeklySeedLimit")
	end

	-- Mulai dari sini jangan ada kode yang yield: transaksi harus selesai utuh.
	-- Bibit gratis dari quest dipakai lebih dulu.
	local usedOwnedSeed = ProfileStore.SpendSeed(player, seedId)
	if usedOwnedSeed then
		-- Tidak ada biaya.
	elseif seed.CurrencyType == "Coins" then
		if not ProfileStore.SpendCoins(player, seed.Price) then
			return fail("InsufficientCoins")
		end
	elseif seed.CurrencyType == "Shards" then
		if not ProfileStore.SpendShards(player, seed.Price) then
			return fail("InsufficientShards")
		end
	elseif seed.CurrencyType == "Essence" then
		local isPaid = if seed.WeeklyLimit
			then ProfileStore.BuyLimitedSeed(player, seedId, seed.Price, seed.WeeklyLimit)
			else ProfileStore.SpendEssence(player, seed.Price)
		if not isPaid then
			return fail("InsufficientEssence")
		end
	elseif seed.CurrencyType ~= "Free" then
		return fail("UnsupportedCurrency")
	end
	-- Waktu tumbuh dikunci dari cuaca saat menanam; pergantian cuaca sesudahnya tidak mengubah ReadyAt.
	local currentWeather = WeatherService.GetCurrentWeather()
	local hasSwiftGrowPass = PassOwnership.Has(player, "SwiftGrowPass")
	local now = os.time()
	local usedTonic = PotionCatalog.GetRemaining(profile.Buffs, "GrowthTonic", now) > 0
	local plot: ProfileStore.Plot = {
		SeedId = seedId,
		PlantedAt = now,
		ReadyAt = now + SeedCatalog.GetEffectiveDuration(seedId, currentWeather, hasSwiftGrowPass, usedTonic),
		UsedTonic = usedTonic,
		RitualSteps = if seed.IsRitual then SeedCatalog.AddRitualStep(0, currentWeather) else 0,
		ChronoUses = 0,
	}
	assert(ProfileStore.SetPlot(player, plotIndex, plot), "Plot gagal ditanami")
	ProfileStore.ReportQuestEvent(player, "Plant")
	return { Ok = true, Data = { PlotIndex = plotIndex, Plot = plot, UsedOwnedSeed = usedOwnedSeed } }
end

local function useSpeedup(player: Player, plotIndex: number, itemId: string): Remotes.Result
	local profile = ProfileStore.Get(player)
	if not profile then
		return fail("ProfileNotLoaded")
	end
	if profile.InDungeon == true then
		return fail("InDungeon")
	end
	if not isUnlockedPlot(profile, plotIndex) then
		return fail("InvalidPlot")
	end
	if not isNearPlot(player, plotIndex) then
		return fail("TooFarFromPlot")
	end
	local plotData = profile.Plots[plotIndex] -- salinan; disimpan lewat SetPlot
	if not plotData.SeedId then
		return fail("PlotEmpty")
	end
	local seed = SeedCatalog.GetSeed(plotData.SeedId)
	if not seed then
		return fail("UnknownSeed")
	end
	if seed.IsRitual then
		return fail("RitualSeed")
	end
	local item = speedupItems[itemId]
	if not item then
		return fail("UnknownItem")
	end
	-- MaxChronoUses hanya membatasi ChronoDew, dihitung per tanaman.
	local chronoUses = plotData.ChronoUses or 0
	if itemId == "ChronoDew" and chronoUses >= seed.MaxChronoUses then
		return fail("ChronoLimitReached")
	end

	local now = os.time()
	local readyAt = plotData.ReadyAt or now
	local remaining = math.max(0, readyAt - now)
	local cut = SeedCatalog.GetSpeedupReductionSec(itemId, remaining)
	if cut <= 0 then
		return fail("AlreadyReady") -- jangan memotong Shards jika tidak ada waktu yang dipotong
	end
	plotData.ReadyAt = math.max(now, readyAt - cut)
	if itemId == "ChronoDew" then
		plotData.ChronoUses = chronoUses + 1
	end

	-- Mulai dari sini jangan ada kode yang yield: transaksi harus selesai utuh.
	if not ProfileStore.SpendShards(player, item.CostShards) then
		return fail("InsufficientShards")
	end
	assert(ProfileStore.SetPlot(player, plotIndex, plotData), "Speedup gagal disimpan")
	return { Ok = true, Data = { PlotIndex = plotIndex, Plot = plotData } }
end

-- Petak yang masih basah ditolak, jadi satu petak tidak bisa disiram berulang. Statusnya ikut tersimpan di profil.
local function waterCrop(player: Player, plotIndex: number): Remotes.Result
	local profile = ProfileStore.Get(player)
	if not profile then
		return fail("ProfileNotLoaded")
	end
	if profile.InDungeon == true then
		return fail("InDungeon")
	end
	if not isUnlockedPlot(profile, plotIndex) then
		return fail("InvalidPlot")
	end
	if not isNearPlot(player, plotIndex) then
		return fail("TooFarFromPlot")
	end
	local plotData = profile.Plots[plotIndex] -- salinan; disimpan lewat SetPlot
	if not plotData.SeedId then
		return fail("PlotEmpty")
	end
	local seed = SeedCatalog.GetSeed(plotData.SeedId)
	if not seed then
		return fail("UnknownSeed")
	end
	if seed.IsRitual then
		return fail("RitualSeed")
	end
	local now = os.time()
	local readyAt = plotData.ReadyAt or now
	if readyAt <= now then
		return fail("AlreadyReady")
	end
	if SeedCatalog.IsWet(plotData, now) then
		return fail("AlreadyWet")
	end
	local cut = SeedCatalog.GetWaterReductionSec(readyAt - now)
	plotData.ReadyAt = readyAt - cut
	plotData.WateredUntil = now + SeedCatalog.Watering.WetDurationSec
	assert(ProfileStore.SetPlot(player, plotIndex, plotData), "Siraman gagal disimpan")
	return { Ok = true, Data = { PlotIndex = plotIndex, Plot = plotData, SavedSec = cut } }
end

local function harvestCrop(player: Player, plotIndex: number): Remotes.Result
	local profile = ProfileStore.Get(player)
	if not profile then
		return fail("ProfileNotLoaded")
	end
	if profile.InDungeon == true then
		return fail("InDungeon")
	end
	if not isUnlockedPlot(profile, plotIndex) then
		return fail("InvalidPlot")
	end
	if not isNearPlot(player, plotIndex) then
		return fail("TooFarFromPlot")
	end
	local plotData = profile.Plots[plotIndex]
	local seedId = plotData.SeedId
	if not seedId then
		return fail("PlotEmpty")
	end
	local seed = SeedCatalog.GetSeed(seedId)
	if not seed then
		return fail("UnknownSeed")
	end
	if os.time() < (plotData.ReadyAt or math.huge) then
		return fail("NotReady")
	end
	if seed.IsRitual and not SeedCatalog.IsBloomReady(plotData.RitualSteps or 0) then
		return fail("RitualNotReady")
	end
	if ProfileStore.IsInventoryFull(player) then
		return fail("InventoryFull")
	end

	-- Mulai dari sini jangan ada kode yang yield: transaksi harus selesai utuh.
	-- Hasil diundi sebelum plot dikosongkan, supaya error saat mengundi tidak menghilangkan tanaman.
	local tierId = SeedCatalog.RollTier(seedId)
	local speciesId = GachaTable.PickSpecies(random:NextNumber(), tierId)
	-- Mutasi dari cuaca didahulukan; jika tidak dapat, pakai peluang biasa.
	local mutationId = WeatherService.RollWeatherMutation() or GachaTable.PickMutation(random:NextNumber())
	local sizeId = GachaTable.PickSize(random:NextNumber())
	assert(ProfileStore.SetPlot(player, plotIndex, nil), "Plot gagal dikosongkan")
	local pet, isNew = ProfileStore.AddPet(player, speciesId, mutationId, sizeId, seed.IsUntradable)
	if seed.IsRitual then
		task.defer(ProfileStore.Save, player) -- tidak menunggu autosave, supaya hasilnya tidak hilang jika server mati
	end
	ProfileStore.ReportQuestEvent(player, "Harvest")
	-- Lewat plantCrop, jadi harga, cuaca, dan syarat bibit sama dengan menanam sendiri.
	local replant: Remotes.Result? = nil
	if profile.AutoReplant and not seed.IsRitual and PassOwnership.Has(player, "RoyalKeeperPass") then
		replant = plantCrop(player, plotIndex, seedId)
	end
	return {
		Ok = true,
		Data = {
			PlotIndex = plotIndex,
			SeedId = seedId,
			Pet = pet,
			IsNew = isNew,
			Replanted = replant ~= nil and replant.Ok,
			ReplantUsedOwnedSeed = replant ~= nil and replant.Ok and (replant.Data :: any).UsedOwnedSeed,
			ReplantError = if replant then replant.Error else nil,
		},
	}
end

-- Mencatat cuaca sekarang pada semua tanaman ritual milik pemain. Tidak yield.
local function recordRitualWeather(player: Player)
	local profile = ProfileStore.Get(player)
	if not profile then
		return
	end
	local weather = WeatherService.GetCurrentWeather()
	for plotIndex, plot in profile.Plots do
		local seed = if plot.SeedId then SeedCatalog.GetSeed(plot.SeedId) else nil
		if seed and seed.IsRitual then
			local steps = plot.RitualSteps or 0
			local newSteps = SeedCatalog.AddRitualStep(steps, weather)
			if newSteps ~= steps then
				plot.RitualSteps = newSteps
				ProfileStore.SetPlot(player, plotIndex, plot)
			end
		end
	end
end

-- Cuaca ikut dicatat, karena petak dari Game Pass bisa baru terbuka setelah pemain masuk.
local function refreshUnlockedPlots(player: Player)
	local count = Constants.BaseUnlockedPlots
	for _, expansion in Constants.PlotExpansions do
		if PassOwnership.Has(player, expansion.PassKey :: PassOwnership.PassKey) then
			count += expansion.AddedPlots
		end
	end
	ProfileStore.SetUnlockedPlots(player, count)
	recordRitualWeather(player)
end

-- Pemain yang baru masuk langsung mendapat cuaca yang sedang berjalan. Yield sampai profil dimuat.
local function onPlayerAdded(player: Player)
	assignPlot(player)
	if ProfileStore.WaitFor(player, PROFILE_WAIT) then
		refreshUnlockedPlots(player)
	end
end

local function getPlotState(player: Player): Remotes.Result
	local profile = ProfileStore.Get(player) -- sudah berupa salinan
	if not profile then
		return fail("ProfileNotLoaded")
	end
	return { Ok = true, Data = { UnlockedPlots = profile.UnlockedPlots, Plots = profile.Plots } }
end

Remotes.Functions.PlantCrop.OnServerInvoke = RemoteGuard.Wrap({ Cooldown = 0.3, Args = { isNumber, isString } }, plantCrop)
Remotes.Functions.UseSpeedup.OnServerInvoke = RemoteGuard.Wrap({ Cooldown = 0.3, Args = { isNumber, isString } }, useSpeedup)
Remotes.Functions.WaterCrop.OnServerInvoke = RemoteGuard.Wrap({ Cooldown = 0.15, Args = { isNumber } }, waterCrop)
Remotes.Functions.HarvestCrop.OnServerInvoke = RemoteGuard.Wrap({ Cooldown = 0.3, Args = { isNumber } }, harvestCrop)
Remotes.Functions.GetPlotState.OnServerInvoke = RemoteGuard.Wrap({ Cooldown = 0.5, Args = {} }, getPlotState)

-- Studio tidak melaporkan MaxPlayers yang sebenarnya, jadi hanya dicek di server asli.
if not RunService:IsStudio() and Players.MaxPlayers > Constants.MaxPlots then
	warn(`[PlotService] MaxPlayers ({Players.MaxPlayers}) melebihi jumlah plot ({Constants.MaxPlots})`)
end

-- Atribut ini diisi WeatherService setiap kali cuaca berganti.
ReplicatedStorage:GetAttributeChangedSignal("ActiveWeather"):Connect(function()
	for _, player in Players:GetPlayers() do
		recordRitualWeather(player)
	end
end)

PassOwnership.OnChanged(refreshUnlockedPlots)
Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(releasePlot)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end
