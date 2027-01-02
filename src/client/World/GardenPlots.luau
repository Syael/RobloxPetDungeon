--!strict
-- GardenPlots: menampilkan plot tanam pemain di 15 petak kebun pada map. Hanya tampilan; server tetap penentu hasil.
-- Petak dikenali dari tag GardenPlot dan atribut PlotIndex (BuildLayout.luau), karena part bisa keluar-masuk lewat streaming.
-- Atribut PlotTier hanya mengubah tampilan: bingkai, warna tanah, dan kilau siap panen. Part petaknya sendiri tetap sama.

local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage:WaitForChild("Configs"):WaitForChild("Constants"))
local SeedCatalog = require(ReplicatedStorage:WaitForChild("Configs"):WaitForChild("SeedCatalog"))
local PlotWatering = require(script.Parent:WaitForChild("PlotWatering"))
local UI = script.Parent.Parent:WaitForChild("UI")
local Catalog = require(UI.Catalog)
local State = require(UI.State)

local PLOT_TAG = "GardenPlot"
local TICK = 1 -- pertumbuhan hanya bergantung pada waktu, jadi cukup diperiksa berkala

local SOIL_LOCKED = Color3.fromRGB(74, 68, 68)
local LEAF = Color3.fromRGB(104, 176, 74)
local LEAF_LIGHT = Color3.fromRGB(150, 210, 96)
local STEM = Color3.fromRGB(96, 136, 62)
local WOOD = Color3.fromRGB(168, 116, 72)
local WOOD_DARK = Color3.fromRGB(112, 72, 44)
local CROSS = Color3.fromRGB(214, 84, 72)
local GOLD = Color3.fromRGB(255, 208, 84)

type PlotTier = "Standard" | "Premium"
type TierStyle = {
	Trim: Color3,
	TrimWidth: number,
	TrimHeight: number,
	Corner: Color3?, -- kosong = tanpa aksen sudut
	DrySoil: Color3?, -- kosong = warna asli dari map
	WetSoil: Color3, -- setelah disiram; petak ritual selalu basah
	ReadySparkle: boolean,
}

local TIER_STYLES: { [PlotTier]: TierStyle } = {
	Standard = {
		Trim = Color3.fromRGB(150, 102, 64),
		TrimWidth = 0.6,
		TrimHeight = 0.35,
		WetSoil = Color3.fromRGB(74, 46, 34),
		ReadySparkle = false,
	},
	Premium = {
		Trim = Color3.fromRGB(186, 136, 86),
		TrimWidth = 1,
		TrimHeight = 0.5,
		Corner = Color3.fromRGB(206, 146, 46),
		DrySoil = Color3.fromRGB(100, 58, 36),
		WetSoil = Color3.fromRGB(62, 34, 26),
		ReadySparkle = true,
	},
}

type Status = "Locked" | "Empty" | "Sprout" | "Sapling" | "Mature" | "Ready"
type Entry = {
	Index: number,
	SoilColor: Color3, -- warna asli dari map
	Style: TierStyle,
	Trim: Model,
	Watering: PlotWatering.Watering,
	WateredUntil: number?, -- siraman terakhir yang sudah ditampilkan; nil = profil belum pernah dibaca
	Key: string?, -- tampilan yang sedang terpasang
	Visual: Model?,
}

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
	return if progress < 1 / 3 then "Sprout" elseif progress < 2 / 3 then "Sapling" else "Mature"
end

local function addPart(model: Model, name: string, size: Vector3, cframe: CFrame, color: Color3, shape: Enum.PartType?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = shape or Enum.PartType.Block
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Parent = model
	return part
end

local function addBall(model: Model, name: string, top: CFrame, offset: Vector3, diameter: number, color: Color3): Part
	return addPart(model, name, Vector3.one * diameter, top * CFrame.new(offset), color, Enum.PartType.Ball)
end

local function addStem(model: Model, top: CFrame, height: number, width: number)
	addPart(model, "Stem", Vector3.new(width, height, width), top * CFrame.new(0, height / 2, 0), STEM)
end

-- Bingkai di dalam tapak petak, jadi ukuran petak tidak berubah. Premium memakai baji (miring ke dalam) dan sudut emas.
local function buildTrim(plot: BasePart, style: TierStyle): Model
	local model = Instance.new("Model")
	local top = plot.CFrame * CFrame.new(0, plot.Size.Y / 2, 0)
	local width, height, size = style.TrimWidth, style.TrimHeight, plot.Size
	for side = 0, 3 do
		local alongX = side % 2 == 0
		local length, depth = if alongX then size.X else size.Z, if alongX then size.Z else size.X
		-- Sisi timur dan barat dipendekkan supaya permukaannya tidak bertumpuk di sudut
		local trimLength = if alongX then length else length - width * 2
		local cframe = top * CFrame.Angles(0, math.rad(side * 90), 0) * CFrame.new(0, height / 2, depth / 2 - width / 2)
		local shape = if style.Corner then Enum.PartType.Wedge else Enum.PartType.Block
		addPart(model, "Trim", Vector3.new(trimLength, height, width), cframe, style.Trim, shape).CastShadow = false
	end
	if style.Corner then
		local block = Vector3.new(width * 1.5, height * 1.4, width * 1.5)
		for _, x in { -1, 1 } do
			for _, z in { -1, 1 } do
				local offset = Vector3.new(x * (size.X - block.X) / 2, block.Y / 2, z * (size.Z - block.Z) / 2)
				addPart(model, "Corner", block, top * CFrame.new(offset), style.Corner).CastShadow = false
			end
		end
	end
	return model
end

-- top = titik tengah permukaan tanah petak
local function build(status: Status, top: CFrame, accent: Color3, hasSparkle: boolean): Model?
	if status == "Empty" then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = status
	if status == "Locked" then
		addPart(model, "Post", Vector3.new(0.6, 4, 0.6), top * CFrame.new(0, 2, 0), WOOD_DARK)
		local board = top * CFrame.new(0, 3.8, 0.5)
		addPart(model, "Board", Vector3.new(4.4, 3, 0.4), board, WOOD)
		for _, angle in { 45, -45 } do
			local cross = board * CFrame.new(0, 0, 0.25) * CFrame.Angles(0, 0, math.rad(angle))
			addPart(model, "Cross", Vector3.new(3, 0.5, 0.2), cross, CROSS)
		end
	elseif status == "Sprout" then
		addStem(model, top, 1.4, 0.35)
		for _, side in { -1, 1 } do
			local leaf = top * CFrame.new(side * 0.7, 1.6, 0) * CFrame.Angles(0, 0, math.rad(side * 30))
			addPart(model, "Leaf", Vector3.new(1.5, 0.3, 0.9), leaf, LEAF_LIGHT)
		end
	elseif status == "Sapling" then
		addStem(model, top, 2.4, 0.5)
		addBall(model, "Leaf", top, Vector3.new(0, 3.2, 0), 2.8, LEAF_LIGHT)
		addBall(model, "Leaf", top, Vector3.new(1.1, 2.3, 0.3), 1.7, LEAF)
		addBall(model, "Leaf", top, Vector3.new(-1.1, 2.1, -0.2), 1.6, LEAF)
	else
		addStem(model, top, 3.4, 0.8)
		addBall(model, "Leaf", top, Vector3.new(0, 5.2, 0), 4.6, LEAF)
		addBall(model, "Leaf", top, Vector3.new(1.9, 4, 0.5), 3, LEAF)
		addBall(model, "Leaf", top, Vector3.new(-1.9, 3.8, -0.4), 3, LEAF)
		if status == "Ready" then
			for index = 1, 5 do
				local angle = math.rad(index * 72)
				local offset = Vector3.new(math.cos(angle) * 2.4, 4.9 + (index % 2) * 0.9, math.sin(angle) * 2.4)
				addBall(model, "Fruit", top, offset, 1.4, accent)
			end
			local tilt = CFrame.Angles(0, math.rad(45), 0) * CFrame.Angles(math.rad(45), 0, math.rad(35))
			local marker = addPart(model, "ReadyMarker", Vector3.one * 1.4, top * CFrame.new(0, 9.2, 0) * tilt, GOLD)
			marker.Material = Enum.Material.Neon
			marker.CastShadow = false
			if hasSparkle then
				local sparkle = Instance.new("ParticleEmitter")
				sparkle.Color = ColorSequence.new(GOLD)
				sparkle.Lifetime = NumberRange.new(1, 1.6)
				sparkle.LightEmission = 0.6
				sparkle.Rate = 3
				sparkle.Size = NumberSequence.new(0.5, 0)
				sparkle.Speed = NumberRange.new(1, 2)
				sparkle.SpreadAngle = Vector2.new(180, 180)
				sparkle.Parent = marker
			end
		end
	end
	return model
end

local folder = Instance.new("Folder")
folder.Name = "GardenPlotVisuals"
folder.Parent = workspace

-- Efek mati jika pemain mematikannya di panel Garden atau memakai setelan Reduced Motion di Roblox.
local function isFxEnabled(): boolean
	return Players.LocalPlayer:GetAttribute(Constants.GardenFxAttribute) ~= false and not GuiService.ReducedMotionEnabled
end

local function refreshEntry(part: BasePart, entry: Entry)
	local profile = State.Get()
	if not profile then
		return
	end
	local plot: State.Plot? = profile.Plots[entry.Index]
	local status = getStatus(plot)
	local seedId = if plot then plot.SeedId else nil
	local style = entry.Style
	local seed = if seedId then SeedCatalog.GetSeed(seedId) else nil

	local now = workspace:GetServerTimeNow()
	local isWet = plot ~= nil and (SeedCatalog.IsWet(plot, now) or (seed ~= nil and seed.IsRitual))
	part.Color = if status == "Locked"
		then SOIL_LOCKED
		elseif isWet then style.WetSoil
		else style.DrySoil or entry.SoilColor
	local needsWater = plot ~= nil and SeedCatalog.NeedsWater(plot, now)
	entry.Watering.SetNeedsWater(needsWater, if seed then seed.DisplayName else "")
	-- Dipicu dari profil, jadi siraman lewat panel juga menampilkan cipratan
	local wateredUntil = if plot then plot.WateredUntil or 0 else 0
	if entry.WateredUntil and wateredUntil > entry.WateredUntil and isFxEnabled() then
		entry.Watering.Splash()
	end
	entry.WateredUntil = wateredUntil

	local hasSparkle = status == "Ready" and style.ReadySparkle and isFxEnabled()
	local key = `{status}:{seedId or ""}:{hasSparkle}`
	if entry.Key == key then
		return
	end
	entry.Key = key
	if entry.Visual then
		entry.Visual:Destroy()
	end
	local tier = if seed then Catalog.Tiers[seed.TierTag] else nil
	local top = part.CFrame * CFrame.new(0, part.Size.Y / 2, 0)
	local visual = build(status, top, if tier then tier.Color else GOLD, hasSparkle)
	if visual then
		visual.Name = `Plot_{entry.Index}_{status}`
		visual.Parent = folder
	end
	entry.Visual = visual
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
	local style = if isPremium then TIER_STYLES.Premium else TIER_STYLES.Standard
	local trim = buildTrim(instance, style)
	trim.Name = `Plot_{index}_Trim`
	trim.Parent = folder
	local entry: Entry = {
		Index = index,
		SoilColor = instance.Color,
		Style = style,
		Trim = trim,
		Watering = PlotWatering.Attach(instance, index),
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
	part.Color = entry.SoilColor -- instance yang sama bisa kembali lewat streaming
	entry.Trim:Destroy()
	entry.Watering.Destroy()
	if entry.Visual then
		entry.Visual:Destroy()
	end
end

local GardenPlots = {}

function GardenPlots.Start()
	CollectionService:GetInstanceAddedSignal(PLOT_TAG):Connect(onPlotAdded)
	CollectionService:GetInstanceRemovedSignal(PLOT_TAG):Connect(onPlotRemoved)
	for _, instance in CollectionService:GetTagged(PLOT_TAG) do
		onPlotAdded(instance)
	end
	State.OnChanged(refreshAll)
	Players.LocalPlayer:GetAttributeChangedSignal(Constants.GardenFxAttribute):Connect(refreshAll)
	task.spawn(function()
		while true do
			task.wait(TICK)
			refreshAll()
		end
	end)
end

return table.freeze(GardenPlots)
