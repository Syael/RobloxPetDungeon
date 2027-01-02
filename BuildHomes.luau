-- BuildHomes: membuat blockout prefab rumah tier 2 sampai 4 di ServerStorage.MapAssets.Homes. Jalankan seluruh isinya di
-- Studio, dalam mode Edit. Terpisah dari BuildLayout.luau dan tidak menyentuh Workspace.
--
-- Kerangka yang harus dipertahankan saat diganti mesh (diperiksa server di src/server/Modules/HomeModels.luau):
--   pivot di tengah alas, depan -Z, pintu dan tangga di X = 2,5, sama dengan PLT_SeedkeepersHouse (tier 1)
--   ruang paling besar 40 x 30, tinggi 36 stud (HomeCatalog); skala 1; paling banyak 120 part
--   RootAnchor, 4 socket, HitFrame; mesh tidak solid, collision memakai Part
-- Untuk memakai mesh: ganti Model bernama sama dan jangan beri atribut Placeholder. Script ini tidak menimpa Model tanpa
-- atribut itu. Prefab dengan Placeholder hanya dipakai di Studio, jadi tidak pernah terjual di game asli.

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local RunService = game:GetService("RunService")
assert(RunService:IsEdit(), "Jalankan dalam mode Edit")
local assets = assert(game:GetService("ServerStorage"):FindFirstChild("MapAssets"), "ServerStorage.MapAssets tidak ada")

local COLOR = {
	Stone = Color3.fromRGB(204, 189, 158),
	Wall = Color3.fromRGB(240, 224, 194),
	Wood = Color3.fromRGB(140, 92, 56),
	Window = Color3.fromRGB(255, 214, 150),
	Lamp = Color3.fromRGB(255, 200, 120),
	Gold = Color3.fromRGB(222, 170, 80),
	Blossom = Color3.fromRGB(222, 128, 72),
}

-- Warna atap senada gradien musim di kavling ini (150 stud dari Yggdrasil): dari russet ke olive, tanpa hijau segar,
-- karena hijau segar hanya milik Yggdrasil.
local HOMES = {
	{ Name = "PLT_HarvestCottage", Roof = Color3.fromRGB(178, 98, 62), Upper = 0, RoofHeight = 10, Benches = {} },
	{
		Name = "PLT_GroveManor",
		Roof = Color3.fromRGB(150, 138, 82),
		Upper = 6,
		RoofHeight = 8.5,
		Porch = true,
		Benches = { -11 },
	},
	{
		Name = "PLT_GoldenBoughLodge",
		Roof = Color3.fromRGB(168, 118, 58),
		Upper = 6.5,
		RoofHeight = 9,
		Porch = true,
		Tower = true,
		Benches = { -11, 13 },
	},
}

local FLOOR = 1.7 -- tinggi teras
local DOOR_X = 2.5
local DOOR_WIDTH = 6.5
local WALL = 10 -- tinggi dinding lantai bawah

local function make(className, model, name, size, position, color)
	local p = Instance.new(className)
	p.Name = name
	p.Size = size
	p.CFrame = CFrame.new(position)
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanTouch = false
	p.Parent = model
	return p
end

-- position = tengah ALAS balok
local function box(model, name, size, position, color)
	return make("Part", model, name, size, position + Vector3.new(0, size.Y / 2, 0), color)
end

local function decor(part)
	part.CanCollide = false
	part.CanQuery = false
	return part
end

local function lamp(model, position, range)
	local p = decor(box(model, "Lamp", Vector3.new(0.9, 1.2, 0.9), position, COLOR.Lamp))
	p.Material = Enum.Material.Neon
	p.CastShadow = false
	if range then
		local light = Instance.new("PointLight")
		light.Color = COLOR.Lamp
		light.Brightness = 0.8
		light.Range = range
		light.Shadows = false
		light.Parent = p
	end
end

-- Atap pelana dengan bubungan sepanjang X
local function gable(model, center, size, color)
	local half = Vector3.new(size.X, size.Y, size.Z / 2)
	local y = size.Y / 2
	decor(make("WedgePart", model, "RoofFront", half, center + Vector3.new(0, y, -size.Z / 4), color))
	local back = decor(make("WedgePart", model, "RoofBack", half, center, color))
	back.CFrame = CFrame.new(center + Vector3.new(0, y, size.Z / 4)) * CFrame.Angles(0, math.pi, 0)
end

local function build(spec)
	local m = Instance.new("Model")
	m.Name = spec.Name
	m:SetAttribute("Placeholder", true)
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- rumah muncul utuh, bukan per part

	box(m, "CollisionTerrace", Vector3.new(36, FLOOR, 25), Vector3.new(0, 0, 0.5), COLOR.Stone)
	box(m, "CollisionStepHigh", Vector3.new(10, 1.15, 1.3), Vector3.new(DOOR_X, 0, -12.65), COLOR.Stone)
	box(m, "CollisionStepLow", Vector3.new(10, 0.6, 1.3), Vector3.new(DOOR_X, 0, -13.95), COLOR.Stone)

	-- Dinding solid dan buram, supaya kamera tidak menembus rumah
	local left, right = DOOR_X - DOOR_WIDTH / 2, DOOR_X + DOOR_WIDTH / 2
	box(m, "CollisionWallBack", Vector3.new(30, WALL, 1), Vector3.new(0, FLOOR, 12), COLOR.Wall)
	box(m, "CollisionWallWest", Vector3.new(1, WALL, 13), Vector3.new(-14.5, FLOOR, 5), COLOR.Wall)
	box(m, "CollisionWallEast", Vector3.new(1, WALL, 13), Vector3.new(14.5, FLOOR, 5), COLOR.Wall)
	box(m, "CollisionWallFrontWest", Vector3.new(left + 15, WALL, 1), Vector3.new((left - 15) / 2, FLOOR, -2), COLOR.Wall)
	box(m, "CollisionWallFrontEast", Vector3.new(15 - right, WALL, 1), Vector3.new((right + 15) / 2, FLOOR, -2), COLOR.Wall)
	box(m, "CollisionDoorLintel", Vector3.new(DOOR_WIDTH, 2, 1), Vector3.new(DOOR_X, FLOOR + WALL - 2, -2), COLOR.Wood)
	box(m, "CollisionCeiling", Vector3.new(31, 0.8, 16), Vector3.new(0, FLOOR + WALL, 5), COLOR.Wood)

	local top = FLOOR + WALL + 0.8
	if spec.Upper > 0 then
		box(m, "CollisionUpperFloor", Vector3.new(27, spec.Upper, 13), Vector3.new(0, top, 5), COLOR.Wall)
		for _, x in { -8, 0, 8 } do
			decor(box(m, "Window", Vector3.new(3, 3, 0.3), Vector3.new(x, top + 1.5, -1.6), COLOR.Window))
		end
		top += spec.Upper
	end
	gable(m, Vector3.new(0, top, 5), Vector3.new(33, spec.RoofHeight, 18), spec.Roof)
	top += spec.RoofHeight
	box(m, "Chimney", Vector3.new(2.6, 6, 2.6), Vector3.new(10, top - 5, 8), COLOR.Stone)
	for _, x in { -11, 10.5 } do
		decor(box(m, "Window", Vector3.new(3, 3.4, 0.3), Vector3.new(x, FLOOR + 3.4, -2.6), COLOR.Window))
	end
	for _, x in { left - 1.2, right + 1.2 } do
		lamp(m, Vector3.new(x, FLOOR + 5.5, -3), 14)
	end

	if spec.Porch then
		for _, x in { -5.5, 10.5 } do
			box(m, "CollisionPorchPost", Vector3.new(0.9, 8.4, 0.9), Vector3.new(x, FLOOR, -11), COLOR.Wood)
		end
		decor(box(m, "PorchRoof", Vector3.new(19, 0.6, 9.5), Vector3.new(DOOR_X, FLOOR + 8.4, -7.2), spec.Roof))
		for _, x in { -14, 16 } do
			box(m, "CollisionFlowerBox", Vector3.new(3, 1, 1.6), Vector3.new(x, FLOOR, -11), COLOR.Wood)
			decor(box(m, "Flowers", Vector3.new(2.7, 0.9, 1.3), Vector3.new(x, FLOOR + 1, -11), COLOR.Blossom)).Material =
				Enum.Material.Fabric
		end
	end
	for _, x in spec.Benches do
		local seat = make("Seat", m, "Bench", Vector3.new(4, 1, 2), Vector3.new(x, FLOOR + 1, -4.5), COLOR.Wood)
		seat.CanTouch = true -- pemain duduk dengan menyentuhnya
		box(m, "BenchBack", Vector3.new(4, 2.4, 0.4), Vector3.new(x, FLOOR + 1.2, -3.3), COLOR.Wood)
	end
	if spec.Tower then
		box(m, "Tower", Vector3.new(6, 4.4, 6), Vector3.new(-6, top - 2.4, 5), COLOR.Wall)
		for _, z in { 1.9, 8.1 } do
			lamp(m, Vector3.new(-6, top + 0.2, z), nil)
		end
		gable(m, Vector3.new(-6, top + 2, 5), Vector3.new(7.6, 3.2, 7.6), COLOR.Gold)
	end

	-- RootAnchor, 4 socket, dan HitFrame sesuai standar aset
	local _, size = m:GetBoundingBox()
	local depth = 28
	local anchor = decor(box(m, "RootAnchor", Vector3.one, Vector3.zero, COLOR.Stone))
	anchor.Transparency = 1
	anchor.PivotOffset = CFrame.new(0, -0.5, 0)
	m.PrimaryPart = anchor
	for name, position in {
		AuraOrigin = Vector3.new(0, 10, 0),
		HeadSocket = Vector3.new(0, size.Y, 0),
		BackSocket = Vector3.new(0, 9, 13),
		WeaponSocket = Vector3.new(12, 8, -5),
	} do
		local socket = Instance.new("Attachment")
		socket.Name = name
		socket.Position = position - anchor.Position
		socket.Parent = anchor
	end
	local hit = box(m, "HitFrame", Vector3.new(36, size.Y, depth), Vector3.new(0, 0, -0.5), COLOR.Stone)
	hit.Transparency = 1
	hit.CanCollide = false
	hit.Massless = true
	hit.CastShadow = false
	local weld = Instance.new("WeldConstraint")
	weld.Name = "RootWeld"
	weld.Part0 = anchor
	weld.Part1 = hit
	weld.Parent = hit
	return m, size
end

local recording = ChangeHistoryService:TryBeginRecording("BuildHomes", "Bangun blockout rumah")
local ok, err = pcall(function()
	local folder = assets:FindFirstChild("Homes")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Homes"
		folder.Parent = assets
	end
	for _, spec in HOMES do
		local old = folder:FindFirstChild(spec.Name)
		if old and not old:GetAttribute("Placeholder") then
			print(("[BuildHomes] %s dilewati, sudah memakai aset jadi"):format(spec.Name))
			continue
		end
		local model, size = build(spec)
		if old then
			old:Destroy()
		end
		model.Parent = folder
		print(("[BuildHomes] %s: tinggi %.1f stud"):format(spec.Name, size.Y))
	end
end)
if recording then
	local operation = if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel
	ChangeHistoryService:FinishRecording(recording, operation)
end
assert(ok, err)
print("[BuildHomes] Selesai")
