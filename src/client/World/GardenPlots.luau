--!strict
-- GardenPlots: menampilkan plot tanam pemain di 15 petak kebun pada map, dan memasang interaksinya. Server tetap penentu hasil.
-- Petak dikenali dari tag GardenPlot dan atribut PlotIndex (BuildLayout.luau), karena part bisa keluar-masuk lewat streaming.
-- Part petaknya hanya disembunyikan di client; ukuran, posisi, dan collision-nya tetap. Bentuknya dibuat PlotVisuals.
-- Atribut PlotTier hanya mengubah tampilan: warna kayu, tutup tiang, dan kilau siap panen.

local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Constants = require(ReplicatedStorage:WaitForChild("Configs"):WaitForChild("Constants"))
local SeedCatalog = require(ReplicatedStorage:WaitForChild("Configs"):WaitForChild("SeedCatalog"))
local PlotInteraction = require(script.Parent:WaitForChild("PlotInteraction"))
local PlotVisuals = require(script.Parent:WaitForChild("PlotVisuals"))
local UI = script.Parent.Parent:WaitForChild("UI")
local Catalog = require(UI.Catalog)
local Kit = require(UI.Kit)
local SeedIcon = require(UI.SeedIcon)
local State = require(UI.State)
local Theme = require(UI.Theme)

local PLOT_TAG = Constants.PlotTag
local TICK = 1 -- pertumbuhan hanya bergantung pada waktu, jadi cukup diperiksa berkala
local GROWING_AT = 0.5 -- bagian waktu tumbuh saat Sprout menjadi Growing
local POP_SEC = 0.45
local POP_FROM = 0.55
local ESSENCE_HOLD_SEC = 0.6
local BUBBLE_OFFSET = Vector3.new(0, 10.5, 0)
local BUBBLE_BOB = TweenInfo.new(1.1, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
local GOLD = Color3.fromRGB(255, 208, 84)
local CREAM = Color3.fromRGB(255, 236, 190) -- pengganti abu-abu Common, yang terlihat layu sebagai bunga

export type Controls = PlotInteraction.Controls & {
	-- Bibit terpilih yang sekarang bisa ditanam beserta teks biayanya, atau nil
	GetPlantable: () -> (SeedCatalog.SeedDef?, string),
}

type Status = "Locked" | "Empty" | PlotVisuals.Stage
type Entry = {
	Index: number,
	Pivot: CFrame,
	Bed: PlotVisuals.Bed,
	IsPremium: boolean,
	Interaction: PlotInteraction.Interaction,
	WateredUntil: number?, -- siraman terakhir yang sudah ditampilkan; nil = profil belum pernah dibaca
	Status: Status?, -- nil = profil belum pernah dibaca
	Key: string?, -- tampilan yang sedang terpasang
	Visual: Model?,
}

local localPlayer = Players.LocalPlayer
local controls: Controls
local entries: { [BasePart]: Entry } = {}

-- Aturan siap panen sama dengan GardenPanel dan PlotService.
local function getStatus(plot: State.Plot?): Status
	if not plot then
		return "Locked"
	elseif plot.SeedId == nil then
		return "Empty"
	end
	local readyAt, plantedAt = plot.ReadyAt or 0, plot.PlantedAt or 0
	local remaining = math.max(0, readyAt - workspace:GetServerTimeNow())
	local progress = if readyAt > plantedAt then 1 - remaining / (readyAt - plantedAt) else 1
	local seed = SeedCatalog.GetSeed(plot.SeedId)
	if seed and seed.IsRitual then
		local steps = plot.RitualSteps or 0
		if remaining <= 0 and SeedCatalog.IsBloomReady(steps) then
			return "Ready"
		end
		progress = (progress + SeedCatalog.CountRitualSteps(steps) / #SeedCatalog.RitualCheckpoints) / 2
	elseif remaining <= 0 then
		return "Ready"
	end
	return if progress < GROWING_AT then "Sprout" else "Growing"
end

local folder = Instance.new("Folder")
folder.Name = "GardenPlotVisuals"
folder.Parent = workspace

-- Efek mati jika pemain mematikannya di panel Garden atau memakai setelan Reduced Motion di Roblox.
local function isFxEnabled(): boolean
	return localPlayer:GetAttribute(Constants.GardenFxAttribute) ~= false and not GuiService.ReducedMotionEnabled
end

-- Membesar singkat saat naik tahap. Berputar di pivot, jadi pangkalnya tetap menempel di tanah.
local function pop(model: Model)
	local full = model:GetScale()
	local start = os.clock()
	model:ScaleTo(full * POP_FROM)
	local connection: RBXScriptConnection
	connection = RunService.PreRender:Connect(function()
		local alpha = math.min(1, (os.clock() - start) / POP_SEC)
		if model.Parent == nil then
			connection:Disconnect()
			return
		end
		local eased = TweenService:GetValue(alpha, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		model:ScaleTo(full * (POP_FROM + (1 - POP_FROM) * eased))
		if alpha >= 1 then
			model:ScaleTo(full)
			connection:Disconnect()
		end
	end)
end

-- Penanda siap panen: gambar bibit di atas tanaman.
local function addBubble(model: Model, part: BasePart, seedId: string, hasFx: boolean)
	local bubble = Kit.Create("BillboardGui", {
		Name = "ReadyBubble",
		Adornee = part,
		LightInfluence = 0,
		MaxDistance = 160,
		Parent = model,
		Size = UDim2.fromScale(3.4, 3.4),
		StudsOffsetWorldSpace = BUBBLE_OFFSET,
	}, {
		Kit.Create("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Theme.Card,
			BorderSizePixel = 0,
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.9, 0.9),
		}, {
			Kit.Create("UICorner", { CornerRadius = UDim.new(1, 0) }),
			Kit.Stroke(GOLD, 3),
			SeedIcon.Create(seedId, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(0.72, 0.72),
			}),
		}),
	})
	if hasFx then
		TweenService:Create(bubble, BUBBLE_BOB, { StudsOffsetWorldSpace = BUBBLE_OFFSET + Vector3.new(0, 0.8, 0) }):Play()
	end
end

local function addSparkle(model: Model)
	local bloom = model:FindFirstChildWhichIsA("BasePart", true)
	if not bloom then
		return
	end
	local attachment = Instance.new("Attachment")
	attachment.Parent = bloom
	attachment.WorldPosition = model:GetPivot().Position + Vector3.new(0, 6, 0)
	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Color = ColorSequence.new(GOLD)
	sparkle.Lifetime = NumberRange.new(1, 1.6)
	sparkle.LightEmission = 0.6
	sparkle.Rate = 3
	sparkle.Size = NumberSequence.new(0.5, 0)
	sparkle.Speed = NumberRange.new(1, 2)
	sparkle.SpreadAngle = Vector2.new(180, 180)
	sparkle.Parent = attachment
end

local function getView(status: Status, plot: State.Plot?, seed: SeedCatalog.SeedDef?, needsWater: boolean): PlotInteraction.View
	if status == "Locked" or not plot then
		return { Action = "Locked", Text = "" }
	elseif status == "Empty" then
		local selected, cost = controls.GetPlantable()
		if not selected then
			return { Action = "Choose", Text = "Empty Plot" }
		end
		return {
			Action = "Plant",
			Text = `{selected.DisplayName} · {cost}`,
			HoldSec = if selected.CurrencyType == "Essence" then ESSENCE_HOLD_SEC else 0,
		}
	end
	local name = if seed then seed.DisplayName else ""
	if status == "Ready" then
		return { Action = "Harvest", Text = name }
	end
	local remaining = (plot.ReadyAt or 0) - workspace:GetServerTimeNow()
	local wait = if remaining > 0 then Catalog.Duration(remaining) else "Needs weather"
	return { Action = if needsWater then "Water" else "Details", Text = `{name} · {wait}` }
end

local function refreshEntry(part: BasePart, entry: Entry)
	local profile = State.Get()
	if not profile then
		return
	end
	local plot: State.Plot? = profile.Plots[entry.Index]
	local status = getStatus(plot)
	local seedId = if plot then plot.SeedId else nil
	local seed = if seedId then SeedCatalog.GetSeed(seedId) else nil
	local hasFx = isFxEnabled()

	local now = workspace:GetServerTimeNow()
	local isWet = plot ~= nil and (SeedCatalog.IsWet(plot, now) or (seed ~= nil and seed.IsRitual)) -- ritual selalu basah
	local soil: PlotVisuals.SoilState = if status == "Locked"
		then "Locked"
		elseif isWet then "Wet"
		elseif status == "Empty" then "Dry"
		else "Planted"
	PlotVisuals.SetSoil(entry.Bed, soil)
	entry.Interaction.SetView(getView(status, plot, seed, plot ~= nil and SeedCatalog.NeedsWater(plot, now)))
	-- Dipicu dari profil, jadi siraman lewat panel juga menampilkan cipratan
	local wateredUntil = if plot then plot.WateredUntil or 0 else 0
	if entry.WateredUntil and wateredUntil > entry.WateredUntil and hasFx then
		entry.Interaction.Splash()
	end
	entry.WateredUntil = wateredUntil

	local key = `{status}:{seedId or ""}:{hasFx}`
	if entry.Key == key then
		return
	end
	local hasChanged = entry.Status ~= nil and entry.Status ~= status
	entry.Key = key
	entry.Status = status
	if entry.Visual then
		entry.Visual:Destroy()
		entry.Visual = nil
	end
	local visual: Model
	if status == "Empty" then
		return
	elseif status == "Locked" then
		visual = PlotVisuals.CreateLockSign(entry.Pivot)
	else
		local id = seedId :: string
		local tier = if seed then Catalog.Tiers[seed.TierTag] else nil
		local accent = if seed and seed.TierTag == "Common" or not tier then CREAM else tier.Color
		visual = PlotVisuals.CreateCrop(status :: PlotVisuals.Stage, id, accent, entry.Pivot)
		if status == "Ready" then
			addBubble(visual, part, id, hasFx)
			if entry.IsPremium and hasFx then
				addSparkle(visual)
			end
		end
	end
	visual.Name = `Plot_{entry.Index}_{status}`
	visual.Parent = folder
	entry.Visual = visual
	if hasChanged and hasFx and status ~= "Locked" then
		pop(visual)
	end
end

local function refreshAll()
	for part, entry in entries do
		refreshEntry(part, entry)
	end
end

local function onPlotAdded(instance: Instance)
	local index = instance:GetAttribute("PlotIndex")
	if not instance:IsA("BasePart") or type(index) ~= "number" or entries[instance] then
		return
	end
	local isPremium = instance:GetAttribute(Constants.PlotTierAttribute) == "Premium"
	local pivot = PlotVisuals.GetPivot(instance, index)
	local bed = PlotVisuals.CreateBed(if isPremium then "Premium" else "Standard", pivot, index)
	bed.Model.Name = `Plot_{index}_Bed`
	bed.Model.Parent = folder
	instance.LocalTransparencyModifier = 1
	local entry: Entry = {
		Index = index,
		Pivot = pivot,
		Bed = bed,
		IsPremium = isPremium,
		Interaction = PlotInteraction.Attach(instance, index, controls),
	}
	entries[instance] = entry
	refreshEntry(instance, entry)
end

local function onPlotRemoved(instance: Instance)
	local part = instance :: BasePart
	local entry = entries[part]
	if not entry then
		return
	end
	entries[part] = nil
	part.LocalTransparencyModifier = 0 -- instance yang sama bisa kembali lewat streaming
	entry.Bed.Model:Destroy()
	entry.Interaction.Destroy()
	if entry.Visual then
		entry.Visual:Destroy()
	end
end

local GardenPlots = {}

function GardenPlots.Start(gardenControls: Controls)
	controls = gardenControls
	CollectionService:GetInstanceAddedSignal(PLOT_TAG):Connect(onPlotAdded)
	CollectionService:GetInstanceRemovedSignal(PLOT_TAG):Connect(onPlotRemoved)
	for _, instance in CollectionService:GetTagged(PLOT_TAG) do
		onPlotAdded(instance)
	end
	State.OnChanged(refreshAll)
	localPlayer:GetAttributeChangedSignal(Constants.GardenFxAttribute):Connect(refreshAll)
	localPlayer:GetAttributeChangedSignal(Constants.SelectedSeedAttribute):Connect(refreshAll)
	task.spawn(function()
		while true do
			task.wait(TICK)
			refreshAll()
		end
	end)
end

return table.freeze(GardenPlots)
