--!strict
-- GardenPanel: info kebun. Tiga tampilan: daftar plot, pilih bibit, dan detail tanaman.
-- Menanam, menyiram, dan memanen dilakukan di petaknya (World/PlotInteraction). Dari menu, panel ini hanya untuk memeriksa
-- plot dan memilih bibit; tombol aksi di detail tanaman aktif jika pemain berdiri di dekat petaknya.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage:WaitForChild("Configs"):WaitForChild("Constants"))
local PotionCatalog = require(ReplicatedStorage:WaitForChild("Configs"):WaitForChild("PotionCatalog"))
local Remotes = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("RemotesBootstrap"))
local SeedCatalog = require(ReplicatedStorage:WaitForChild("Configs"):WaitForChild("SeedCatalog"))
local Api = require(script.Parent.Api)
local Catalog = require(script.Parent.Catalog)
local CurrencyIcon = require(script.Parent.CurrencyIcon)
local Kit = require(script.Parent.Kit)
local SeedIcon = require(script.Parent.SeedIcon)
local State = require(script.Parent.State)
local Theme = require(script.Parent.Theme)
local Toast = require(script.Parent.Toast)
local Window = require(script.Parent.Window)

local TICK = 0.5
local TOGGLE_HEIGHT = 36
local WATER_COLOR = Color3.fromRGB(140, 200, 226)
local localPlayer = Players.LocalPlayer
local CELL_SIZE = Vector2.new(102, 104)
local SEED_TEXT_LEFT = 66 -- piksel; di kanan ikon bibit

type Cell = {
	Instance: TextButton,
	Status: TextLabel,
	Bar: Kit.Bar,
	Icon: ImageLabel, -- bibit yang ditanam
}

type SpeedupItem = { Id: string, DisplayName: string, CostShards: number }

local speedupItems: { [string]: SpeedupItem } = SeedCatalog.SpeedupItems :: any
local SPEEDUP_ORDER = { "DewDrop", "ChronoDew" }

-- Bibit yang bisa ditanam, dari yang paling cepat tumbuh. Bibit ritual di akhir.
local seeds: { SeedCatalog.SeedDef } = {}
for _, seed in SeedCatalog.Seeds do
	table.insert(seeds, seed)
end
table.sort(seeds, function(a: SeedCatalog.SeedDef, b: SeedCatalog.SeedDef): boolean
	if a.IsRitual ~= b.IsRitual then
		return b.IsRitual
	end
	return a.BaseDurationSec < b.BaseDurationSec
end)

-- ReadyAt memakai jam server, jadi hitung mundur tidak boleh memakai jam perangkat pemain.
local function getRemaining(plot: State.Plot): number
	return math.max(0, (plot.ReadyAt or 0) - workspace:GetServerTimeNow())
end

local function getProgress(plot: State.Plot, remaining: number): number
	local duration = (plot.ReadyAt or 0) - (plot.PlantedAt or 0)
	return if duration > 0 then 1 - remaining / duration else 1
end

local function isRitual(plot: State.Plot): boolean
	local seed = if plot.SeedId then SeedCatalog.GetSeed(plot.SeedId) else nil
	return seed ~= nil and seed.IsRitual
end

local function isReady(plot: State.Plot): boolean
	if isRitual(plot) and not SeedCatalog.IsBloomReady(plot.RitualSteps or 0) then
		return false
	end
	return getRemaining(plot) <= 0
end

-- "1/3 weathers"
local function getRitualStatus(steps: number): string
	return `{SeedCatalog.CountRitualSteps(steps)}/{#SeedCatalog.RitualCheckpoints} weathers`
end

-- Rata-rata dari waktu tumbuh dan cuaca yang sudah dilalui.
local function getRitualProgress(plot: State.Plot, remaining: number): number
	local steps = SeedCatalog.CountRitualSteps(plot.RitualSteps or 0) / #SeedCatalog.RitualCheckpoints
	return (getProgress(plot, remaining) + steps) / 2
end

local function getSeedName(seedId: string): string
	local seed = SeedCatalog.GetSeed(seedId)
	return if seed then seed.DisplayName else seedId
end

-- Mata uang yang masih kurang untuk menanam bibit ini; 0 jika cukup, gratis, atau bibitnya sudah dimiliki.
local function getMissing(profile: State.Profile, seed: SeedCatalog.SeedDef): number
	if profile.Seeds[seed.Id] or seed.CurrencyType == "Free" then
		return 0
	end
	local balance = if seed.CurrencyType == "Coins"
		then profile.Coins
		elseif seed.CurrencyType == "Shards" then profile.Shards
		else profile.Essence
	return math.max(0, seed.Price - balance)
end

-- Kabar saat ritual mencatat cuaca baru. Jalan walaupun panel tertutup.
local ritualSteps: { [number]: number } = {}
State.OnChanged(function(profile)
	for index, plot in profile.Plots do
		local seed = if plot.SeedId then SeedCatalog.GetSeed(plot.SeedId) else nil
		local steps = if seed and seed.IsRitual then plot.RitualSteps or 0 else nil
		local last = ritualSteps[index]
		if seed and steps and last then
			for _, checkpoint in SeedCatalog.RitualCheckpoints do
				if SeedCatalog.HasRitualStep(steps, checkpoint.Bit) and not SeedCatalog.HasRitualStep(last, checkpoint.Bit) then
					Toast.Show(`{seed.DisplayName} absorbed {checkpoint.DisplayName} ({getRitualStatus(steps)})`)
				end
			end
		end
		ritualSteps[index] = steps :: any
	end
end)

-- Perkiraan untuk tombol; server tetap memeriksa jaraknya sendiri. 8 = setengah lebar petak.
local function isNearPlot(index: number): boolean
	local character = localPlayer.Character
	if not character then
		return false
	end
	local position = character:GetPivot().Position
	for _, part in CollectionService:GetTagged(Constants.PlotTag) do
		if part:IsA("BasePart") and part:GetAttribute("PlotIndex") == index then
			return (part.Position - position).Magnitude <= Constants.PlotRange + 8
		end
	end
	return false
end

-- Teks tombol jika bibit belum bisa ditanam, atau nil. Kekurangan uang diperiksa terpisah lewat getMissing.
local function getSeedBlock(profile: State.Profile, seed: SeedCatalog.SeedDef): string?
	if SeedCatalog.IsCodexLocked(seed, profile.Codex, profile.Pets, profile.Plots :: any) then
		return "Locked"
	elseif not SeedCatalog.IsFloorReached(seed, profile.HighestFloor) then
		return `Reach\nFloor {seed.MinFloor}`
	elseif seed.IsRitual and SeedCatalog.IsRitualLimitReached(profile.Plots :: any) then
		return "Already\ngrowing"
	elseif
		seed.WeeklyLimit
		and not profile.Seeds[seed.Id]
		and SeedCatalog.GetWeeklyBought(seed.Id, profile, workspace:GetServerTimeNow()) >= seed.WeeklyLimit
	then
		return "Weekly\nlimit"
	end
	return nil
end

-- "x2 owned", "Free", atau "50 Coins"
local function getCostText(profile: State.Profile, seed: SeedCatalog.SeedDef): string
	local owned = profile.Seeds[seed.Id]
	if owned then
		return `x{owned} owned`
	end
	return if seed.Price == 0 then "Free" else `{Catalog.Number(seed.Price)} {seed.CurrencyType}`
end

export type Controls = {
	OpenSeeds: () -> (), -- daftar bibit untuk memilih, tanpa petak tujuan
	IsBusy: () -> boolean,
	GetPlantable: () -> (SeedCatalog.SeedDef?, string),
	Choose: (index: number) -> (),
	Plant: (index: number) -> (),
	Water: (index: number) -> (),
	Harvest: (index: number) -> (),
	Details: (index: number) -> (),
}

local GardenPanel = {}

-- Hasil kedua dipakai petak di map, Marrow, dan Quick Menu.
function GardenPanel.Create(parent: Instance): (Window.Window, Controls)
	local window: Window.Window
	local view: "Plots" | "Seeds" | "Detail" = "Plots"
	local plotIndex = 1 -- petak di detail tanaman
	local seedTarget: number? = nil -- petak yang akan ditanami dari daftar bibit; nil = hanya memilih bibit
	local refresh: () -> ()

	local function showPlots()
		view = "Plots"
		refresh()
	end

	-- Petak dibuka dari map, jadi panel langsung di tampilannya.
	local function openView(newView: "Seeds" | "Detail", index: number?)
		window.Open()
		if newView == "Detail" then
			plotIndex = index or plotIndex
		else
			seedTarget = index
		end
		view = newView
		refresh()
	end

	local function plantSeed(index: number, seed: SeedCatalog.SeedDef): boolean
		local data = Api.Call(Remotes.Functions.PlantCrop, index, seed.Id)
		if data then
			localPlayer:SetAttribute(Constants.SelectedSeedAttribute, seed.Id)
			Toast.Show(`{seed.DisplayName} planted in Plot {data.PlotIndex}`)
		end
		return data ~= nil
	end

	local function getPlantable(): (SeedCatalog.SeedDef?, string)
		local profile = State.Get()
		local seedId = localPlayer:GetAttribute(Constants.SelectedSeedAttribute)
		local seed = if type(seedId) == "string" then SeedCatalog.GetSeed(seedId) else nil
		if not profile or not seed or getSeedBlock(profile, seed) or getMissing(profile, seed) > 0 then
			return nil, ""
		end
		return seed, getCostText(profile, seed)
	end

	local function harvest(index: number): boolean
		local data = Api.Call(Remotes.Functions.HarvestCrop, index)
		if not data or not data.Pet then
			return false
		end
		local tier = Catalog.Tiers[data.Pet.TierId]
		local seed = SeedCatalog.GetSeed(data.SeedId)
		local verb = if seed and seed.IsRitual then `{seed.DisplayName} bloomed:` else "Harvested"
		local text = `{verb} {Catalog.PetName(data.Pet)} ({Catalog.TierName(data.Pet.TierId)})`
		Toast.Show(if data.IsNew then `{text} - new Codex entry!` else text, if tier then tier.Color else nil)
		if data.Replanted and seed then
			local cost = if seed.Price > 0 and not data.ReplantUsedOwnedSeed then ` (-{Catalog.Number(seed.Price)} {seed.CurrencyType})` else ""
			Toast.Show(`{seed.DisplayName} replanted{cost}`)
		elseif data.ReplantError and seed then
			local isPoor = string.find(data.ReplantError, "Insufficient", 1, true) ~= nil
			Toast.Error(
				if isPoor
					then `Not enough {seed.CurrencyType} to replant {seed.DisplayName}.`
					else `{seed.DisplayName} couldn't be replanted.`
			)
		end
		return true
	end

	window = Window.Create(parent, "Garden", function()
		showPlots()
	end)

	-- Daftar plot
	local cells: { Cell } = {}
	local plotsPage = Kit.Scroll({
		Parent = window.Body,
		Position = UDim2.fromOffset(0, TOGGLE_HEIGHT),
		Size = UDim2.new(1, 0, 1, -TOGGLE_HEIGHT),
	}, {
		Kit.Grid(CELL_SIZE),
		Kit.Padding(4, 4),
	})
	-- Hanya untuk pemilik Royal Keeper Pass, supaya mata uang tidak terpakai tanpa bisa dihentikan.
	local autoReplant = Kit.Button("Auto-Replant", Theme.Card, {
		Parent = window.Body,
		Position = UDim2.fromOffset(4, 0),
		Size = UDim2.fromOffset(170, TOGGLE_HEIGHT - 4),
		TextSize = 14,
		Visible = false,
	}, function()
		local profile = State.Get()
		if profile then
			Api.Call(Remotes.Functions.SetPreference, "AutoReplant", not profile.AutoReplant)
		end
	end)
	-- Cipratan air dan kilau petak Premium di map. Berlaku selama sesi ini.
	local gardenFx = Kit.Button("Garden FX", Theme.Card, {
		AnchorPoint = Vector2.new(1, 0),
		Parent = window.Body,
		Position = UDim2.new(1, -4, 0, 0),
		Size = UDim2.fromOffset(120, TOGGLE_HEIGHT - 4),
		TextSize = 14,
		Visible = false,
	}, function()
		local isOn = localPlayer:GetAttribute(Constants.GardenFxAttribute) ~= false
		localPlayer:SetAttribute(Constants.GardenFxAttribute, not isOn)
		refresh()
	end)
	for index = 1, Constants.MaxUnlockedPlots do
		local status = Kit.Label({
			Position = UDim2.fromOffset(6, 26),
			Size = UDim2.new(1, -12, 0, 54),
			TextSize = 14,
			TextXAlignment = Enum.TextXAlignment.Center,
		})
		local bar = Kit.Bar(Theme.Sage, { Position = UDim2.new(0, 10, 1, -18), Size = UDim2.new(1, -20, 0, 10) })
		local icon = SeedIcon.Create("CommonSeed", {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -5, 0, 5),
			Size = UDim2.fromOffset(20, 20),
			Visible = false,
		})
		local button: TextButton = Kit.Create("TextButton", {
			BackgroundColor3 = Theme.Card,
			BorderSizePixel = 0,
			LayoutOrder = index,
			Parent = plotsPage,
			Text = "",
		}, {
			Kit.Corner(12),
			Kit.Stroke(Theme.Wood, 1.5),
			Kit.Label({
				Position = UDim2.fromOffset(6, 6),
				Size = UDim2.new(1, -12, 0, 18),
				Text = `Plot {index}`,
				TextColor3 = Theme.TextMuted,
				TextSize = 14,
				TextXAlignment = Enum.TextXAlignment.Center,
			}),
			status,
			bar.Instance,
			icon,
		})
		button.Activated:Connect(function()
			local profile = State.Get()
			if not profile then
				return
			end
			local plot = profile.Plots[index]
			if not plot then
				Toast.Error("This plot is locked. Get more plots in the Shop.")
			elseif plot.SeedId == nil then
				seedTarget = nil
				view = "Seeds"
				refresh()
			else
				plotIndex = index
				view = "Detail"
				refresh()
			end
		end)
		cells[index] = { Instance = button, Status = status, Bar = bar, Icon = icon }
	end

	-- Judul dan tombol kembali untuk tampilan bibit dan detail
	local subPage: Frame = Kit.Create("Frame", {
		Name = "Sub",
		BackgroundTransparency = 1,
		Parent = window.Body,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
	})
	Kit.Button("Back", Theme.Card, { Parent = subPage, Size = UDim2.fromOffset(76, 34) }, showPlots)
	local subTitle = Kit.Label({
		FontFace = Theme.Title,
		Parent = subPage,
		Position = UDim2.fromOffset(90, 0),
		Size = UDim2.new(1, -90, 0, 34),
		TextSize = 18,
	})

	local subIcon = SeedIcon.Create("CommonSeed", { -- hanya di detail tanaman
		Parent = subPage,
		Position = UDim2.fromOffset(86, 0),
		Size = UDim2.fromOffset(34, 34),
	})

	-- Pilih bibit
	type SeedRow = {
		Seed: SeedCatalog.SeedDef,
		Button: Kit.Button,
		PriceIcon: GuiObject?, -- nil untuk bibit gratis
		PriceText: TextLabel,
		Missing: TextLabel,
		RefreshGrowTime: () -> (),
	}
	local plantButtons: { SeedRow } = {}
	local hasEssenceNote = false
	local seedsPage = Kit.Scroll({
		Parent = subPage,
		Position = UDim2.fromOffset(0, 42),
		Size = UDim2.new(1, 0, 1, -42),
	}, { Kit.List(8), Kit.Padding(2, 2) })
	for index, seed in seeds do
		local plant = Kit.Button(
			"Plant",
			Theme.Sage,
			{ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 32), Size = UDim2.fromOffset(92, 40), TextSize = 14 },
			function()
				if seedTarget then
					if plantSeed(seedTarget, seed) then
						window.Close() -- supaya tanamannya terlihat
					end
					return
				end
				localPlayer:SetAttribute(Constants.SelectedSeedAttribute, seed.Id)
				window.Close()
				Toast.Show(`{seed.DisplayName} selected. Walk to an empty plot to plant it.`)
			end
		)
		local growTime = Kit.Label({
			Position = UDim2.fromOffset(SEED_TEXT_LEFT, 48),
			Size = UDim2.new(1, -SEED_TEXT_LEFT - 106, 0, 18),
			TextColor3 = Theme.TextMuted,
			TextScaled = true, -- di ponsel tegak tempatnya sempit
		}, { Kit.Create("UITextSizeConstraint", { MaxTextSize = 14, MinTextSize = 9 }) })
		local function refreshGrowTime()
			if seed.IsRitual then
				local current = State.Get()
				local weekly = if seed.WeeklyLimit and current
					then ` · {SeedCatalog.GetWeeklyBought(seed.Id, current, workspace:GetServerTimeNow())}/{seed.WeeklyLimit} this week`
					else ""
				growTime.Text = `Fixed time {Catalog.Duration(seed.BaseDurationSec)}{weekly}`
				return
			end
			local weather: any = ReplicatedStorage:GetAttribute("ActiveWeather")
			local profile = State.Get()
			local hasTonic = profile ~= nil
				and PotionCatalog.GetRemaining(profile.Buffs, "GrowthTonic", workspace:GetServerTimeNow()) > 0
			local duration = SeedCatalog.GetEffectiveDuration(seed.Id, weather, false, hasTonic)
			local hasBonus = duration < SeedCatalog.GetEffectiveDuration(seed.Id, nil, false, false)
			local label = if hasTonic then "Tonic boost:" elseif hasBonus then "Weather boost:" else "Base time"
			growTime.Text = `{label} {Catalog.Duration(duration)}`
		end
		-- Harga di atas tombol, dengan ikon mata uangnya
		local currency: CurrencyIcon.Currency? = if seed.CurrencyType == "Free" then nil else seed.CurrencyType :: any
		local price, priceText = CurrencyIcon.Amount(currency or "Coins", 1)
		price.AnchorPoint = Vector2.new(1, 0)
		price.Position = UDim2.new(1, -10, 0, 8)
		local priceIcon = price:FindFirstChildWhichIsA("ImageLabel")
		if not currency and priceIcon then
			priceIcon:Destroy()
			priceIcon = nil
		end
		local missing = Kit.Label({
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -6, 0, 76),
			Size = UDim2.fromOffset(104, 18),
			TextColor3 = Theme.TextMuted,
			TextScaled = true,
			TextXAlignment = Enum.TextXAlignment.Center,
		}, { Kit.Create("UITextSizeConstraint", { MaxTextSize = 13, MinTextSize = 9 }) })
		table.insert(plantButtons, {
			Seed = seed,
			Button = plant,
			PriceIcon = priceIcon,
			PriceText = priceText,
			Missing = missing,
			RefreshGrowTime = refreshGrowTime,
		})
		if seed.CurrencyType == "Essence" and not hasEssenceNote then
			hasEssenceNote = true
			Kit.Label({
				AutomaticSize = Enum.AutomaticSize.Y,
				LayoutOrder = index * 2 - 1,
				Parent = seedsPage,
				Size = UDim2.new(1, -10, 0, 0),
				Text = "These seeds cost Essence. Earn it by clearing Dungeon floors or converting Mythic pets.",
				TextColor3 = Theme.TextMuted,
				TextSize = 14,
			})
		end
		ReplicatedStorage:GetAttributeChangedSignal("ActiveWeather"):Connect(refreshGrowTime)
		refreshGrowTime()
		local tier = Catalog.Tiers[seed.TierTag]
		local row: Frame = Kit.Create("Frame", {
			Name = seed.Id,
			BackgroundColor3 = Theme.Card,
			BorderSizePixel = 0,
			LayoutOrder = index * 2, -- nomor ganjil untuk keterangan Essence
			Parent = seedsPage,
			Size = UDim2.new(1, -10, 0, if seed.Description then 164 else 106),
		}, {
			Kit.Corner(12),
			Kit.Stroke(Theme.Wood, 1.5),
			SeedIcon.Create(seed.Id, { Position = UDim2.fromOffset(8, 11), Size = UDim2.fromOffset(50, 50) }),
			Kit.Label({
				FontFace = Theme.Bold,
				Position = UDim2.fromOffset(SEED_TEXT_LEFT, 6),
				Size = UDim2.new(1, -SEED_TEXT_LEFT - 106, 0, 20),
				Text = seed.DisplayName,
			}),
			Kit.Label({
				BackgroundColor3 = tier.Color,
				BackgroundTransparency = 0,
				FontFace = Theme.Bold,
				Position = UDim2.fromOffset(SEED_TEXT_LEFT, 28),
				Size = UDim2.fromOffset(80, 18),
				Text = tier.DisplayName,
				TextSize = 12,
				TextXAlignment = Enum.TextXAlignment.Center,
			}, { Kit.Corner(6) }),
			growTime,
			Kit.Label({
				Position = UDim2.fromOffset(12, 66),
				Size = UDim2.new(1, -118, 0, 36),
				Text = Catalog.Odds(seed.TierWeights :: any),
				TextSize = 14,
				TextYAlignment = Enum.TextYAlignment.Top,
			}),
			price,
			plant.Instance,
			missing,
		})
		if seed.Description then
			Kit.Label({
				Parent = row,
				Position = UDim2.fromOffset(12, 102),
				Size = UDim2.new(1, -24, 0, 56),
				Text = seed.Description,
				TextColor3 = Theme.TextMuted,
				TextSize = 14,
				TextYAlignment = Enum.TextYAlignment.Top,
			})
		end
	end

	-- Detail tanaman
	local countdown = Kit.Label({
		FontFace = Theme.Title,
		LayoutOrder = 1,
		Size = UDim2.new(1, -10, 0, 40),
		TextSize = 30,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	local detailBar = Kit.Bar(Theme.Sage, { LayoutOrder = 2, Size = UDim2.new(1, -10, 0, 14) })
	local harvestButton = Kit.Button("Harvest", Theme.Sage, {
		LayoutOrder = 3,
		Size = UDim2.new(1, -10, 0, 48),
		TextSize = 18,
	}, function()
		if harvest(plotIndex) then
			showPlots()
		end
	end)
	local waterButton = Kit.Button("Water", WATER_COLOR, {
		LayoutOrder = 3,
		Size = UDim2.new(1, -10, 0, 48),
		TextSize = 18,
	}, function()
		local data = Api.Call(Remotes.Functions.WaterCrop, plotIndex)
		if data then
			Toast.Show(`Plot {data.PlotIndex} watered`)
		end
	end)
	local detailPage = Kit.Scroll({
		Parent = subPage,
		Position = UDim2.fromOffset(0, 42),
		Size = UDim2.new(1, 0, 1, -42),
	}, { Kit.List(12), Kit.Padding(2, 2), countdown, detailBar.Instance, harvestButton.Instance, waterButton.Instance })
	local ritualText = Kit.Label({
		LayoutOrder = 4,
		Parent = detailPage,
		Size = UDim2.new(1, -10, 0, 150),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Top,
	})
	local speedups: { [string]: { Row: Frame, Text: TextLabel, Button: Kit.Button } } = {}
	for index, itemId in SPEEDUP_ORDER do
		local item = speedupItems[itemId]
		local text = Kit.Label({
			Position = UDim2.fromOffset(12, 28),
			Size = UDim2.new(1, -118, 0, 36),
			TextColor3 = Theme.TextMuted,
			TextSize = 14,
			TextYAlignment = Enum.TextYAlignment.Top,
		})
		local button = Kit.Button(`{item.CostShards}\nShards`, Theme.Gold, {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -10, 0.5, 0),
			Size = UDim2.fromOffset(86, 48),
		}, function()
			if Api.Call(Remotes.Functions.UseSpeedup, plotIndex, itemId) then
				Toast.Show(`{item.DisplayName} used`)
			end
		end)
		speedups[itemId] = {
			Row = Kit.Create("Frame", {
				Name = itemId,
				BackgroundColor3 = Theme.Card,
				BorderSizePixel = 0,
				LayoutOrder = 3 + index,
				Parent = detailPage,
				Size = UDim2.new(1, -10, 0, 70),
			}, {
				Kit.Corner(12),
				Kit.Stroke(Theme.Wood, 1.5),
				Kit.Label({
					FontFace = Theme.Bold,
					Position = UDim2.fromOffset(12, 8),
					Size = UDim2.new(1, -118, 0, 20),
					Text = item.DisplayName,
				}),
				text,
				button.Instance,
			}),
			Text = text,
			Button = button,
		}
	end

	local function refreshPlots(profile: State.Profile)
		for index, cell in cells do
			local plot = profile.Plots[index]
			local color, status, progress = Theme.Card, "", nil :: number?
			if not plot then
				color, status = Theme.Disabled, "Locked"
			elseif plot.SeedId == nil then
				status = "Empty"
			else
				local remaining = getRemaining(plot)
				if isReady(plot) then
					color, status = Theme.Sage, `{getSeedName(plot.SeedId)}\nReady!`
				elseif isRitual(plot) then
					local wait = if remaining > 0 then `{Catalog.Duration(remaining)}\n` else ""
					status = `{getSeedName(plot.SeedId)}\n{wait}{getRitualStatus(plot.RitualSteps or 0)}`
					progress = getRitualProgress(plot, remaining)
				else
					local isDry = SeedCatalog.NeedsWater(plot, workspace:GetServerTimeNow())
					status = `{getSeedName(plot.SeedId)}\n{Catalog.Duration(remaining)}{if isDry then "\nNeeds water" else ""}`
					progress = getProgress(plot, remaining)
				end
			end
			cell.Instance.BackgroundColor3 = color
			cell.Status.Text = status
			local seedId = if plot then plot.SeedId else nil
			cell.Icon.Visible = seedId ~= nil
			if seedId then
				SeedIcon.Set(cell.Icon, seedId)
			end
			cell.Status.TextColor3 = if plot then Theme.Text else Theme.TextMuted
			cell.Bar.Instance.Visible = progress ~= nil
			cell.Bar.Set(progress or 0)
		end
	end

	local function refreshDetail(profile: State.Profile, plot: State.Plot, seedId: string)
		local seed = SeedCatalog.GetSeed(seedId)
		local remaining = getRemaining(plot)
		local ready, ritual = isReady(plot), isRitual(plot)
		SeedIcon.Set(subIcon, seedId)
		subTitle.Text = `Plot {plotIndex}: {getSeedName(seedId)}`
		local isNear = isNearPlot(plotIndex)
		harvestButton.Instance.Visible = ready
		harvestButton.SetEnabled(isNear)
		harvestButton.SetText(if isNear then "Harvest" else `Walk to Plot {plotIndex} to harvest`)
		ritualText.Visible = ritual
		local now = workspace:GetServerTimeNow()
		local needsWater = SeedCatalog.NeedsWater(plot, now)
		waterButton.Instance.Visible = not ready and not ritual
		waterButton.SetEnabled(needsWater and isNear)
		waterButton.SetText(
			if not isNear
				then `Walk to Plot {plotIndex} to care for it`
				elseif needsWater then `Water (-{Catalog.Duration(SeedCatalog.GetWaterReductionSec(remaining))})`
				else `Soil is wet for {Catalog.Duration(math.max(0, (plot.WateredUntil or 0) - now))}`
		)
		if ritual and seed then
			local steps = plot.RitualSteps or 0
			local lines = { Catalog.Odds(seed.TierWeights :: any) }
			for _, checkpoint in SeedCatalog.RitualCheckpoints do
				local done = SeedCatalog.HasRitualStep(steps, checkpoint.Bit)
				table.insert(lines, `{checkpoint.DisplayName}: {if done then "done" else "waiting"}`)
			end
			if not SeedCatalog.IsBloomReady(steps) then
				table.insert(lines, "Stay in the game while the weather changes.")
			end
			ritualText.Text = table.concat(lines, "\n")
			countdown.Text = if ready
				then "Ready!"
				elseif remaining > 0 then Catalog.Duration(remaining)
				else getRitualStatus(steps)
			detailBar.Set(getRitualProgress(plot, remaining))
		else
			countdown.Text = if ready then "Ready!" else Catalog.Duration(remaining)
			detailBar.Set(getProgress(plot, remaining))
		end
		for itemId, row in speedups do
			local cut = math.min(remaining, SeedCatalog.GetSpeedupReductionSec(itemId, remaining))
			local text = `Saves {Catalog.Duration(cut)}`
			local hasUses = true
			if itemId == "ChronoDew" and seed then
				local usesLeft = math.max(0, seed.MaxChronoUses - (plot.ChronoUses or 0))
				hasUses = usesLeft > 0
				text ..= `\n{usesLeft} of {seed.MaxChronoUses} uses left`
			end
			row.Row.Visible = not ready and not ritual
			row.Text.Text = text
			row.Button.SetEnabled(isNear and hasUses and profile.Shards >= speedupItems[itemId].CostShards)
		end
	end

	refresh = function()
		if not window.IsOpen() then
			return
		end
		local profile = State.Get()
		local plot = if profile then profile.Plots[plotIndex] else nil
		local seedId = if plot then plot.SeedId else nil
		-- Kembali ke daftar jika isi plot sudah tidak cocok dengan tampilan yang terbuka.
		local target = if profile and seedTarget then profile.Plots[seedTarget] else nil
		if (view == "Seeds" and target and target.SeedId ~= nil) or (view == "Detail" and seedId == nil) then
			view = "Plots"
		end
		local hasAutoReplant = localPlayer:GetAttribute(Constants.PassAttributes.RoyalKeeperPass) == true
		plotsPage.Visible = view == "Plots"
		autoReplant.Instance.Visible = view == "Plots" and hasAutoReplant
		gardenFx.Instance.Visible = view == "Plots"
		subPage.Visible = view ~= "Plots"
		seedsPage.Visible = view == "Seeds"
		detailPage.Visible = view == "Detail"
		subIcon.Visible = view == "Detail"
		local titleLeft = if view == "Detail" then 126 else 90
		subTitle.Position = UDim2.fromOffset(titleLeft, 0)
		subTitle.Size = UDim2.new(1, -titleLeft, 0, 34)
		if not profile then
			return
		end
		if view == "Plots" then
			autoReplant.SetText(`Auto-Replant: {if profile.AutoReplant then "On" else "Off"}`)
			autoReplant.SetColor(if profile.AutoReplant then Theme.Sage else Theme.Card)
			local isFxOn = localPlayer:GetAttribute(Constants.GardenFxAttribute) ~= false
			gardenFx.SetText(`Garden FX: {if isFxOn then "On" else "Off"}`)
			gardenFx.SetColor(if isFxOn then Theme.Sage else Theme.Card)
			refreshPlots(profile)
		elseif view == "Seeds" then
			subTitle.Text = if seedTarget then `Choose a seed for Plot {seedTarget}` else "Pick a seed to plant"
			local selectedId = localPlayer:GetAttribute(Constants.SelectedSeedAttribute)
			for _, entry in plantButtons do
				local block = getSeedBlock(profile, entry.Seed)
				local owned = profile.Seeds[entry.Seed.Id]
				entry.Button.SetText(
					if block
						then block
						elseif seedTarget then "Plant"
						elseif entry.Seed.Id == selectedId then "Selected"
						else "Select"
				)
				entry.PriceText.Text = getCostText(profile, entry.Seed)
				if entry.PriceIcon then
					entry.PriceIcon.Visible = owned == nil
				end
				local lack = getMissing(profile, entry.Seed)
				entry.Missing.Text = if block == nil and lack > 0 then `Need {Catalog.Number(lack)} more` else ""
				entry.RefreshGrowTime()
				entry.Button.SetEnabled(lack <= 0 and block == nil)
			end
		elseif plot and seedId then
			refreshDetail(profile, plot, seedId)
		end
	end

	local controls: Controls = {
		OpenSeeds = function()
			openView("Seeds")
		end,
		IsBusy = window.IsOpen,
		GetPlantable = getPlantable,
		Choose = function(index)
			openView("Seeds", index)
		end,
		Plant = function(index)
			local seed = getPlantable()
			if seed then
				plantSeed(index, seed)
			else
				openView("Seeds", index)
			end
		end,
		Water = function(index)
			Api.Call(Remotes.Functions.WaterCrop, index)
		end,
		Harvest = function(index)
			harvest(index)
		end,
		Details = function(index)
			openView("Detail", index)
		end,
	}

	State.OnChanged(function()
		refresh()
	end)
	task.spawn(function()
		while true do
			task.wait(TICK)
			if view ~= "Seeds" then
				refresh()
			end
		end
	end)
	return window, controls
end

return table.freeze(GardenPanel)
