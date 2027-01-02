--!strict
-- PlotVisuals: bentuk bedeng dan tiga tahap tanaman (Sprout, Growing, Ready). Hanya tampilan, dibuat di client.
-- Model di ReplicatedStorage.GardenModels dipakai lebih dulu jika ada: PLT_Bed_<Standard|Premium>, PLT_Crop_<Tahap>, dan
-- PLT_Crop_<Tahap>_<Id bibit> untuk bentuk khusus satu bibit. Pivot-nya di tengah alas. Part tanah bedeng bernama "Soil".
-- Tanpa model itu, bentuk bawaan di bawah yang dipakai. Sprout dan Growing sama untuk semua bibit.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

export type PlotTier = "Standard" | "Premium"
export type Stage = "Sprout" | "Growing" | "Ready"
export type SoilState = "Locked" | "Dry" | "Planted" | "Wet"
export type Bed = { Model: Model, Soil: { BasePart } }

local MODEL_FOLDER = "GardenModels"
local BED_SIZE = 14.6 -- tapak petak 16 stud; sisanya jarak supaya bedeng yang miring tidak saling menyentuh
local RIDGE_COUNT = 3
local CROP_HEIGHT = 0.5 -- puncak gundukan tengah di atas permukaan Part petak; pangkal tanaman di sini. Rendah, supaya kaki karakter tidak terbenam

local LEAF = Color3.fromRGB(92, 168, 72)
local LEAF_LIGHT = Color3.fromRGB(150, 212, 98)
local STEM = Color3.fromRGB(104, 146, 66)
local GRASS = Color3.fromRGB(126, 176, 78)
local PEBBLE = Color3.fromRGB(176, 166, 150)
local POLLEN = Color3.fromRGB(255, 214, 96)
local BRASS = Color3.fromRGB(224, 170, 66)
local WOOD = Color3.fromRGB(168, 116, 72)
local WOOD_DARK = Color3.fromRGB(112, 72, 44)
local CROSS = Color3.fromRGB(214, 84, 72)

local LOG: { [PlotTier]: Color3 } = {
	Standard = Color3.fromRGB(158, 110, 70),
	Premium = Color3.fromRGB(190, 132, 80),
}
local SOIL: { [SoilState]: Color3 } = {
	Locked = Color3.fromRGB(138, 122, 102),
	Dry = Color3.fromRGB(176, 128, 88),
	Planted = Color3.fromRGB(142, 94, 62),
	Wet = Color3.fromRGB(88, 54, 40),
}

local PlotVisuals = {}

local function addPart(model: Model, name: string, size: Vector3, cframe: CFrame, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false -- klik diterima Part petak di bawahnya
	part.CanTouch = false
	part.Parent = model
	return part
end

-- Elipsoid: Part berbentuk bola tidak bisa dipipihkan, jadi memakai SpecialMesh.
local function addBlob(model: Model, name: string, size: Vector3, cframe: CFrame, color: Color3): Part
	local part = addPart(model, name, size, cframe, color)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	return part
end

-- Silinder di sepanjang sumbu X cframe.
local function addLog(model: Model, name: string, length: number, diameter: number, cframe: CFrame, color: Color3): Part
	local part = addPart(model, name, Vector3.new(length, diameter, diameter), cframe, color)
	part.Shape = Enum.PartType.Cylinder
	return part
end

-- Daun melingkar mengelilingi batang, terangkat ke luar.
local function addLeaves(model: Model, base: CFrame, count: number, height: number, size: Vector3, tilt: number, color: Color3)
	for index = 1, count do
		local outward = CFrame.Angles(0, math.rad(index * 360 / count), 0) * CFrame.Angles(0, 0, math.rad(tilt))
		addBlob(model, "Leaf", size, base * CFrame.new(0, height, 0) * outward * CFrame.new(size.X * 0.45, 0, 0), color)
	end
end

local function addSprout(model: Model, base: CFrame, scale: number)
	addLog(model, "Stem", 1.5 * scale, 0.34 * scale, base * CFrame.new(0, 0.7 * scale, 0) * CFrame.Angles(0, 0, math.rad(90)), STEM)
	addLeaves(model, base, 2, 1.35 * scale, Vector3.new(1.7, 0.42, 0.95) * scale, 28, LEAF_LIGHT)
end

local function addStem(model: Model, base: CFrame, height: number, width: number)
	addLog(model, "Stem", height, width, base * CFrame.new(0, height / 2, 0) * CFrame.Angles(0, 0, math.rad(90)), STEM)
end

local function cloneModel(name: string, pivot: CFrame): Model?
	local folder = ReplicatedStorage:FindFirstChild(MODEL_FOLDER)
	local source = folder and folder:FindFirstChild(name)
	if not source or not source:IsA("Model") then
		return nil
	end
	local model = source:Clone()
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
		end
	end
	model:PivotTo(pivot)
	return model
end

-- Kemiringan tetap per nomor petak, supaya barisnya tidak seragam tetapi tidak berubah saat dimuat ulang.
function PlotVisuals.GetPivot(plot: BasePart, index: number): CFrame
	local random = Random.new(index * 97)
	return plot.CFrame * CFrame.new(0, plot.Size.Y / 2, 0) * CFrame.Angles(0, math.rad(random:NextNumber(-3, 3)), 0)
end

function PlotVisuals.CreateBed(tier: PlotTier, pivot: CFrame, index: number): Bed
	local model = cloneModel(`PLT_Bed_{tier}`, pivot)
	local soil: { BasePart } = {}
	if model then
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") and part.Name == "Soil" then
				table.insert(soil, part)
			end
		end
		return { Model = model, Soil = soil }
	end

	local bed = Instance.new("Model")
	local random = Random.new(index * 31)
	local half = BED_SIZE / 2
	table.insert(soil, addPart(bed, "Soil", Vector3.new(BED_SIZE - 1, 0.6, BED_SIZE - 1), pivot * CFrame.new(0, -0.2, 0), SOIL.Dry))
	for ridge = 1, RIDGE_COUNT do
		local z = (ridge - (RIDGE_COUNT + 1) / 2) * (BED_SIZE - 1.4) / RIDGE_COUNT
		local size = Vector3.new(BED_SIZE - 1.2, 1.1 + random:NextNumber(0, 0.25), 4.5)
		local turn = CFrame.Angles(0, math.rad(random:NextNumber(-2, 2)), 0)
		table.insert(soil, addBlob(bed, "Soil", size, pivot * CFrame.new(0, -0.1, z) * turn, SOIL.Dry))
	end
	for side = 0, 3 do
		local diameter = random:NextNumber(1.15, 1.45)
		local turn = CFrame.Angles(0, math.rad(side * 90), 0)
		local cframe = pivot * turn * CFrame.new(0, 0.35, half - 0.5) * CFrame.Angles(0, math.rad(random:NextNumber(-1.5, 1.5)), 0)
		addLog(bed, "Log", BED_SIZE - 0.6, diameter, cframe, LOG[tier]:Lerp(WOOD_DARK, random:NextNumber(0, 0.25)))

		local height = random:NextNumber(1.7, 2.3)
		local corner = pivot * turn * CFrame.new(half - 0.5, 0, half - 0.5)
		addLog(bed, "Post", height, 1.7, corner * CFrame.new(0, height / 2 - 0.5, 0) * CFrame.Angles(0, 0, math.rad(90)), WOOD_DARK)
		local cap = if tier == "Premium" then BRASS else LOG[tier]
		addBlob(bed, "Cap", Vector3.new(1.9, 0.8, 1.9), corner * CFrame.new(0, height - 0.5, 0), cap)
	end
	-- Rumput dan kerikil di kaki bedeng, di sisi yang berbeda untuk tiap petak
	for detail = 1, 3 do
		local turn = CFrame.Angles(0, math.rad(random:NextInteger(0, 3) * 90), 0)
		local spot = pivot * turn * CFrame.new(random:NextNumber(-5, 5), -0.5, half + 0.1)
		if detail == 1 then
			addBlob(bed, "Detail", Vector3.new(1.3, 0.9, 1), spot, PEBBLE)
			continue
		end
		for blade = -1, 1 do
			local lean = CFrame.Angles(0, 0, math.rad(blade * -28)) * CFrame.new(0, 0.7, 0)
			local size = Vector3.new(0.5, if blade == 0 then 2 else 1.6, 0.35)
			addBlob(bed, "Detail", size, spot * CFrame.new(blade * 0.2, 0, 0) * lean, GRASS)
		end
	end
	for _, part in soil do
		part.Material = Enum.Material.Sand -- tidak mengilap
	end
	for _, part in bed:GetChildren() do
		(part :: BasePart).CastShadow = part.Name == "Post"
	end
	return { Model = bed, Soil = soil }
end

function PlotVisuals.SetSoil(bed: Bed, state: SoilState)
	for _, part in bed.Soil do
		part.Color = SOIL[state]
	end
end

-- Papan silang di petak yang belum terbuka.
function PlotVisuals.CreateLockSign(pivot: CFrame): Model
	local model = Instance.new("Model")
	addPart(model, "Post", Vector3.new(0.6, 4, 0.6), pivot * CFrame.new(0, 2, 0), WOOD_DARK)
	local board = pivot * CFrame.new(0, 3.8, 0)
	addPart(model, "Board", Vector3.new(4.4, 3, 0.8), board, WOOD)
	for _, angle in { 45, -45 } do
		-- Lebih tebal dari papan, jadi terlihat dari kedua sisi
		addPart(model, "Cross", Vector3.new(3, 0.5, 1.1), board * CFrame.Angles(0, 0, math.rad(angle)), CROSS)
	end
	return model
end

function PlotVisuals.CreateCrop(stage: Stage, seedId: string, accent: Color3, pivot: CFrame): Model
	local base = pivot * CFrame.new(0, CROP_HEIGHT, 0)
	local custom = cloneModel(`PLT_Crop_{stage}_{seedId}`, base) or cloneModel(`PLT_Crop_{stage}`, base)
	if custom then
		return custom
	end
	local model = Instance.new("Model")
	if stage == "Sprout" then
		addSprout(model, base, 1.5)
		addSprout(model, base * CFrame.new(-4, -0.15, 0.3) * CFrame.Angles(0, math.rad(50), 0), 1.05)
		addSprout(model, base * CFrame.new(4, -0.15, -0.3) * CFrame.Angles(0, math.rad(-35), 0), 1.2)
	elseif stage == "Growing" then
		addStem(model, base, 3, 0.6)
		addLeaves(model, base, 6, 0.5, Vector3.new(3.4, 0.6, 1.7), 24, LEAF)
		addLeaves(model, base * CFrame.Angles(0, math.rad(30), 0), 5, 1.7, Vector3.new(2.6, 0.55, 1.4), 38, LEAF_LIGHT)
		addBlob(model, "Bud", Vector3.new(1.3, 1.7, 1.3), base * CFrame.new(0, 3.5, 0), accent:Lerp(LEAF_LIGHT, 0.45))
	else
		addStem(model, base, 5, 0.75)
		addLeaves(model, base, 7, 0.6, Vector3.new(4.4, 0.7, 2.1), 20, LEAF)
		addLeaves(model, base * CFrame.Angles(0, math.rad(25), 0), 5, 2.2, Vector3.new(3.4, 0.65, 1.8), 36, LEAF_LIGHT)
		addLeaves(model, base, 7, 5, Vector3.new(2.6, 0.7, 1.9), 22, accent)
		addLeaves(model, base * CFrame.Angles(0, math.rad(26), 0), 5, 5.2, Vector3.new(1.7, 0.6, 1.4), 48, accent:Lerp(Color3.new(1, 1, 1), 0.35))
		addBlob(model, "Pollen", Vector3.new(1.6, 1.3, 1.6), base * CFrame.new(0, 5.6, 0), POLLEN)
	end
	model.WorldPivot = base
	return model
end

return table.freeze(PlotVisuals)
