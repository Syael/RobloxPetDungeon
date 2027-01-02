--[[
	BuildLayout.luau
	Membangun blockout (layout Part polos) map pulau melayang.

	Cara pakai:
	  - Lewat Claude Code: minta Claude menjalankan isi file ini dengan execute_luau (mode Edit).
	  - Manual: salin semua isi file ke Command Bar Roblox Studio, lalu Enter.

	Aman dijalankan berulang: model "MapBlockout" yang lama dihapus dulu,
	jadi jangan simpan karya final di dalam model itu.
	Mesh prop (pagar, pohon, tembok arena, dll.) disalin dari ServerStorage.MapAssets, yang hanya ada di Studio.
	File sumbernya di assets/glb/.
	Koordinat: +X = timur, -Z = utara, Y = 0 adalah permukaan rumput.
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")

-- ===== PENGATURAN =====
local MAP_NAME = "MapBlockout"
local SCALE = 1 -- 0.8 = seluruh map lebih kecil, 1.2 = lebih besar
local SHOW_LABELS = false -- nama area sudah ada di WorldMapUI

local POS = {
	Plaza = Vector3.new(0, 0, 0),
	Arena = Vector3.new(0, 0, -230),
	Portal = Vector3.new(0, 0, 176), -- ujung jalan selatan, menghadap lurus ke Yggdrasil di Plaza
	Garden = Vector3.new(118, 0, 38), -- tengah taman, di antara Egg Shop dan Alchemy Shop; segaris Yggdrasil dan sungai
	FarmStall = Vector3.new(-118, 0, -86), -- di bekas taman; Marrow (Workspace.NPCs) berdiri di belakang mejanya
	Farm = Vector3.new(-130, 0, 20),
	Home = Vector3.new(-92, 0, 116),
	EggShop = Vector3.new(115, 0, -50),
	AlchemyShop = Vector3.new(62, 0, 116), -- sisi timur jalan ke gerbang; Vespera (Workspace.NPCs) berdiri di tengahnya
	MagicCircle = Vector3.new(0, 0, 116), -- FINAL di tengah perempatan, jangan dipindah
	AdventurerBoard = Vector3.new(-30, 0, 116), -- sisi barat jalan ke gerbang, di seberang Alchemy Shop
}

-- Skala landmark terhadap ukuran asli mesh-nya. 1 = ukuran asli
local LANDMARK_SCALE = {
	Yggdrasil = 1.5, -- 89 stud, tertinggi di pulau (Alchemy Shop 84). Pot radius 29; Lumi di Z = 34, jadi jangan lebih besar
	Statue = 1.75, -- 21 stud; tembok arena 13
	Fountain = 1.5, -- mengikuti taman beradius 42
	Tree = 1.3, -- 30 stud, setinggi Egg Shop. Pohon taman tidak ikut
}

-- Pohon di tengah plaza, dalam stud. Angkanya diukur dari assets/glb/PROP_Yggdrasil.glb (55,4 x 59,6 x 43,3; pusat pot di titik asal).
-- Semua angka di skala 1; slot dan mesh-nya dibesarkan bersama di akhir bagian YGGDRASIL (LANDMARK_SCALE).
-- X dan Z di tabel ini relatif terhadap pusat pot, dengan depan pohon menghadap +Z (spawn dan Lumi).
local YGGDRASIL = {
	AssetName = "PROP_Yggdrasil",
	Size = Vector3.new(55.4, 59.6, 43.3),
	CenterZ = -2.2, -- tajuk sedikit ke belakang pot
	Height = 60, -- termasuk kristal mahkota
	CanopyRadius = 24,
	CanopyBottom = 26, -- di atas jarak kamera bawaan, supaya pemain di bawah pohon tetap terlihat
	PlanterRadius = 19.5, -- pot batu
	PlanterTop = 5.4, -- di bawah tanah pot
	Trunk = { X = 1, Z = 1.2, Radius = 2.6, Top = 25 }, -- harus tetap di dalam batang yang melengkung
	Crystal = Vector3.new(0.6, 57.5, 6.5),
	-- Titik gantung di bawah daun: {x, tinggi, z}
	Lanterns = {
		{ 11.3, 33, 11.3 },
		{ 17.4, 29, -4.7 },
		{ 9, 36, -15.6 },
		{ -9, 34, -15.6 },
		{ -17.4, 28, -4.7 },
		{ -11.3, 32, 11.3 },
	},
}

-- Gradien musim menurut jarak ke Yggdrasil: 1 = musim semi, 0 = musim gugur penuh.
-- CenterSpring sampai 93 stud, MidTransition sampai 156 stud (bangunan hub di 125-131), selebihnya OuterAutumn.
local SEASON = {
	SpringRadius = 80, -- sampai sini hijau penuh
	AutumnRadius = 170, -- mulai sini warna asli tekstur musim gugur
	GroundRings = { 160, 146, 132, 118, 104, 92, 80 }, -- radius tiap tingkat warna tanah
	ExcludeAttribute = "KeepEvergreen", -- objek (atau Model induknya) dengan atribut ini tidak pernah diwarnai
	-- Dua sakelar uji; nilai normalnya true dan 0. Hasil ujinya di docs/YGGDRASIL_CHECKLIST.md
	RespectExclusion = true, -- false = atribut di atas diabaikan (atributnya sendiri tetap ada)
	AutumnPass = 0, -- 0 sampai 1: seluruh hub digeser ke musim gugur, termasuk cahaya layar
}

-- Bukit di seberang air, supaya pulau terasa berada di dalam lembah. Hanya latar: tidak solid dan tidak bisa didatangi.
-- Kaki bukit terdekat sekitar 140 stud dari pantai, lebih jauh dari zoom kamera terjauh (128). Di simulator Galaxy A06,
-- objek yang berjarak sekitar 600 stud lebih tidak digambar, jadi baris pertama harus cukup dekat dan tinggi untuk
-- menutup cakrawala sendirian. Jangan jauhkan radiusnya tanpa mengecek pandangan dari gerbang di simulator itu.
local VALLEY = {
	WaterY = -13,
	ArenaBulge = 105, -- cincin melengkung ke utara sejauh ini di belakang arena (z sampai -305)
	-- Dari dalam ke luar: {radius, jumlah, lebar, tinggi, warna}; makin luar makin redup
	Rows = {
		{ 415, 20, 150, 60, Color3.fromRGB(190, 154, 84) },
		{ 525, 20, 210, 105, Color3.fromRGB(178, 126, 78) },
		{ 655, 20, 290, 160, Color3.fromRGB(150, 110, 98) },
	},
	RiverGap = { math.rad(20), math.rad(20) }, -- jarak sudut minimal bukit baris 1 dan 2 dari sungai
	-- Gunung di luar bukit, redup supaya tidak menyaingi bangunan: {radius, jumlah, lebar, tinggi, warna}
	Mountains = {
		{ 840, 15, 520, 235, Color3.fromRGB(140, 118, 118) },
		{ 1000, 13, 720, 320, Color3.fromRGB(152, 138, 142) },
	},
}

-- Aula arena tertutup dari modul berulang. Radius diukur dari pusat arena; semua angka dalam stud.
-- Tiap modul dibuat kode di bagian "AULA ARENA". Untuk memakai mesh, taruh Model bernama sama (ARENA_Wall, dst.) di
-- ServerStorage.MapAssets; titik asal dan ukurannya tertulis di atas tiap modul.
local HALL = {
	Bays = 24, -- jumlah ruas; 3 ruas di selatan dipakai gerbang
	WallRadius = 70,
	GateRadius = 66, -- sama dengan ujung jembatan
	Courses = 3, -- jumlah PROP_ArenaWall bertumpuk. Jangan 4: bayangan cincin atap menutupi Kael dan kaki patung
	CourseHeight = 12.8,
	-- Lengkung atap dari puncak dinding ke dalam: {radius, tinggi dari WALL_TOP}. Tiap ruasnya memakai PROP_ArenaWall yang
	-- sama dengan dinding. Tengahnya terbuka selebar 102 stud, supaya matahari (ClockTime 14,5) mengenai patung dan Kael
	Roof = { { 71.6, -0.8 }, { 70, 4.6 }, { 65.5, 9.2 }, { 59, 12.2 }, { 51, 13.4 } },
	DoorWidth = 22, -- jalur jembatan di antara pagar 20
	DoorSpring = 12, -- tinggi awal lengkungan; puncaknya 12 + 11 = 23
}

-- Pulau = gabungan lingkaran: {x, z, radius}
local ISLAND = {
	{ 0, 0, 95 },
	{ -115, -85, 60 },
	{ 115, -85, 60 },
	{ -125, 20, 75 },
	{ 125, 20, 75 },
	{ -85, 95, 65 },
	{ 85, 95, 65 },
	{ 0, 130, 65 },
}

-- Jalan: {x1, z1, x2, z2, lebar}
local PATHS = {
	{ 0, -58, 0, -90, 18 }, -- plaza ke jembatan arena
	{ -58, 9, -84, 10, 16 }, -- plaza ke kebun
	{ -42, -40, -112, -62, 14 }, -- plaza ke Seed Store
	{ -118, -14, -118, -77, 14 }, -- pintu utara kebun ke Seed Store
	{ -40, 44, -108, 88, 16 }, -- plaza ke tumpukan jerami
	{ 56, -22, 124, -25.5, 16 }, -- plaza ke tangga Egg Shop
	{ -118, 54, -103, 81, 14 }, -- pintu selatan kebun ke jalan jerami
	{ -92, 102, -92, 80, 8 }, -- rumah pemain ke jalan jerami
	{ 5, 116, 46, 116, 12 }, -- perempatan ke Alchemy Shop
	{ -5, 116, -22, 116, 12 }, -- perempatan ke papan petualang
}

local COLOR = {
	Grass = Color3.fromRGB(194, 160, 86),
	GrassSpring = Color3.fromRGB(122, 174, 84), -- rumput di sekitar Yggdrasil; lihat SEASON
	Rock = Color3.fromRGB(150, 110, 78),
	Water = Color3.fromRGB(92, 176, 216),
	Path = Color3.fromRGB(226, 200, 148),
	Plaza = Color3.fromRGB(204, 189, 158),
	PlazaDark = Color3.fromRGB(190, 178, 156),
	Stone = Color3.fromRGB(112, 110, 112),
	StoneDark = Color3.fromRGB(82, 80, 86),
	Gold = Color3.fromRGB(222, 170, 80),
	HallStone = Color3.fromRGB(122, 114, 96), -- senada dengan tekstur PROP_ArenaWall
	GardenStone = Color3.fromRGB(138, 138, 126), -- batu pot Yggdrasil
	GardenMortar = Color3.fromRGB(78, 76, 66),
	HallStoneDark = Color3.fromRGB(108, 98, 92),
	HallGlass = Color3.fromRGB(255, 202, 150),
	HallLight = Color3.fromRGB(255, 232, 204),
	Wood = Color3.fromRGB(140, 92, 56),
	Soil = Color3.fromRGB(112, 72, 46),
	PinkCloth = Color3.fromRGB(226, 122, 116),
	PurpleCloth = Color3.fromRGB(107, 95, 148),
	Hay = Color3.fromRGB(230, 190, 96),
	Egg = Color3.fromRGB(246, 232, 206),
	River = Color3.fromRGB(112, 188, 186), -- di antara hijau tengah pulau dan biru air
	Magic = Color3.fromRGB(96, 214, 240),
	Fire = Color3.fromRGB(255, 150, 50),
	-- Yggdrasil sengaja tetap hijau di tengah tema musim gugur (pohon abadi). Jangan diganti ke palet autumn
	YggdrasilLeaf = Color3.fromRGB(122, 190, 88),
	YggdrasilGrass = Color3.fromRGB(126, 172, 82),
	YggdrasilGlow = Color3.fromRGB(176, 236, 130),
	PotionViolet = Color3.fromRGB(184, 140, 255),
	PotionTeal = Color3.fromRGB(90, 225, 210),
}

local LEAF_MATERIAL = Enum.Material.Fabric -- matte tanpa kilap, supaya daun terlihat seperti clay

-- ===== FUNGSI BANTU =====
-- Diperiksa sebelum map lama dihapus, supaya map tidak hilang jika ada template yang belum diimpor
local assets = game:GetService("ServerStorage"):FindFirstChild("MapAssets")
for _, name in {
	"PROP_Fountain", "PROP_EggNest", "PROP_WoodFence", "ENV_AutumnBush", "ENV_AutumnTree",
	"PROP_ArenaBrazier", "PROP_BridgeRailing", "PROP_ArenaWall", "PROP_ArenaStatue", "BLD_AdventurerBoard",
} do
	assert(assets and assets:FindFirstChild(name, true), "ServerStorage.MapAssets." .. name .. " tidak ada")
end

local old = workspace:FindFirstChild(MAP_NAME)
local recording = ChangeHistoryService:TryBeginRecording("BuildLayout", "Bangun layout map")
local map = Instance.new("Model")
map.Name = MAP_NAME

-- Isi map dikelompokkan dalam Folder menurut peran. Nama Model memakai awalan jenis; lihat docs/NAMING_SHEET.md
local categories = {}
for _, name in { "Environment", "Buildings", "Props", "Arena", "Garden", "PlayerPlots" } do
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = map
	categories[name] = folder
end
local function category(name)
	return assert(categories[name], "Folder map tidak dikenal: " .. name)
end

local function group(folder, name)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = category(folder)
	return m
end

-- Model yang hanya ada di Studio (Workspace.Hub.Buildings dan Workspace.Hub.Props)
local function studioModel(name)
	local hub = workspace:FindFirstChild("Hub")
	return hub and hub:FindFirstChild(name, true)
end

local function finish(p, parent, name, color, neon)
	p.Name = name
	p.Color = color
	p.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- cf = titik tengah ALAS balok
local function box(parent, name, size, cf, color, neon)
	local p = Instance.new("Part")
	p.Size = size
	p.CFrame = cf * CFrame.new(0, size.Y / 2, 0)
	return finish(p, parent, name, color, neon)
end

-- Silinder tegak; topY = tinggi permukaan atas
local function disc(parent, name, x, z, radius, topY, height, color, neon)
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(height, radius * 2, radius * 2)
	p.CFrame = CFrame.new(x, topY - height / 2, z) * CFrame.Angles(0, 0, math.rad(90))
	return finish(p, parent, name, color, neon)
end

local function ball(parent, name, pos, diameter, color)
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Ball
	p.Size = Vector3.new(diameter, diameter, diameter)
	p.CFrame = CFrame.new(pos)
	return finish(p, parent, name, color)
end

local function foliage(parent, name, pos, diameter, color)
	local p = ball(parent, name, pos, diameter, color)
	p.Material = LEAF_MATERIAL
	return p
end

-- Gumpalan membulat (batu, gundukan, bukit). Hanya hiasan: bisa ditembus dan tidak memengaruhi kamera
local function lump(parent, name, cf, size, color)
	local p = Instance.new("Part")
	p.Size = size
	p.CFrame = cf
	local shape = Instance.new("SpecialMesh")
	shape.MeshType = Enum.MeshType.Sphere
	shape.Parent = p
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	finish(p, parent, name, color)
	p.Material = LEAF_MATERIAL -- matte, supaya tidak mengilap seperti plastik
	return p
end

-- Balok memanjang antara dua titik di bidang XZ; baseY = tinggi alas
local function strip(parent, name, x1, z1, x2, z2, width, baseY, height, color)
	local a, b = Vector3.new(x1, baseY, z1), Vector3.new(x2, baseY, z2)
	local size = Vector3.new(width, height, (b - a).Magnitude)
	return box(parent, name, size, CFrame.lookAt((a + b) / 2, b), color)
end

-- Part tak terlihat yang hanya menjadi collision sebuah mesh
local function solid(p)
	p.Transparency = 1
	p.CastShadow = false
	return p
end

local function seasonAt(distance)
	return math.clamp((SEASON.AutumnRadius - distance) / (SEASON.AutumnRadius - SEASON.SpringRadius), 0, 1) * (1 - SEASON.AutumnPass)
end

local function isEvergreen(p)
	if not SEASON.RespectExclusion then
		return false
	end
	local model = p:FindFirstAncestorWhichIsA("Model")
	return p:GetAttribute(SEASON.ExcludeAttribute) == true or (model ~= nil and model:GetAttribute(SEASON.ExcludeAttribute) == true)
end

-- Mewarnai daun menurut jaraknya dari Yggdrasil. Tekstur aslinya oranye, jadi merahnya dikurangi lewat Color dan hijaunya
-- ditambah lewat Emissive; tidak perlu tekstur baru. MeshPart.Color tidak berpengaruh pada mesh bertekstur.
local function applySeason(p, x, z, limit)
	if isEvergreen(p) then
		return
	end
	local t = seasonAt(Vector3.new(x, 0, z).Magnitude)
	p:SetAttribute("SeasonZone", if t >= 0.85 then "CenterSpring" elseif t >= 0.15 then "MidTransition" else "OuterAutumn")
	if t == 0 then
		return
	end
	t = math.min(t, limit or 1)
	local look = Instance.new("SurfaceAppearance")
	look.Name = "SeasonTint"
	look.ColorMap = p.TextureID
	look.Color = Color3.new(1 - 0.6 * t, 1, 1 - 0.5 * t)
	look.EmissiveMaskContent = Content.fromUri(p.TextureID)
	look.EmissiveTint = Color3.fromRGB(90, 200, 40)
	look.EmissiveStrength = t
	look.Parent = p
end

-- Part buram di dalam tebal mesh, supaya kamera tidak menembusnya (kamera mengabaikan Part tak terlihat)
local function blocker(p)
	p.Name = "CameraBlocker"
	p.CastShadow = false
	return p
end

-- Salinan lengkap satu aset (RootAnchor, socket, HitFrame). cf = titik tengah alas, depan ke -Z
local function asset(folder, name, cf)
	local m = assets:FindFirstChild(name, true):Clone()
	m:PivotTo(cf)
	m.Parent = category(folder)
	return m
end

-- Hanya mesh-nya, untuk prop yang dipasang berulang. scale = variasi ukuran (angka atau Vector3); nil = 1
local function prop(parent, name, cf, scale)
	local p = assets:FindFirstChild(name, true).Body:Clone()
	local facing = p.CFrame.Rotation -- template berada di titik asal; mesh hasil impor diputar di sana supaya depannya -Z
	p.Size *= scale or 1
	p.CFrame = cf * CFrame.new(0, p.Size.Y / 2, 0) * facing
	p.Name = name
	p.Parent = parent
	return p
end

-- Collision-nya mengikuti bentuk mesh (batang dan tajuk). TreeCollision menutup lekuk batang, supaya karakter tidak
-- memanjatnya. Tingginya 12 stud: lompatan otomatis di ponsel bisa naik ke permukaan setinggi sekitar 9 stud.
local function tree(parent, x, z, turn, scale)
	applySeason(prop(parent, "ENV_AutumnTree", CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(turn), 0), scale), x, z, 0.6) -- dibatasi, supaya batangnya tidak ikut hijau
	solid(disc(parent, "TreeCollision", x, z, 3.5 * math.max(scale or 1, 1), 12, 12, COLOR.Wood))
end

-- Semak tidak solid: bisa ditembus dan tidak menahan kamera
local function bush(parent, x, z, turn, scale)
	applySeason(prop(parent, "ENV_AutumnBush", CFrame.new(x, -0.1, z) * CFrame.Angles(0, math.rad(turn), 0), scale), x, z)
end

-- Tiap potong punya satu tiang di awal dan dua papan sampai tiang berikutnya, jadi lebarnya disesuaikan dengan jarak tiang
local FENCE_POST = 1.15 -- tebal tiang
local fencePosts = {} -- titik yang sudah bertiang
local function fence(parent, x1, z1, x2, z2)
	local a, b = Vector3.new(x1, 0, z1), Vector3.new(x2, 0, z2)
	local count = math.max(1, math.round((b - a).Magnitude / 8))
	local gap = (b - a).Magnitude / count
	local width = (gap + FENCE_POST / 2) / 8
	-- Sumbu X mesh searah pagar; tiangnya di sisi +X, jadi +X mengarah ke titik awal
	local facing = CFrame.lookAt(a, b) * CFrame.Angles(0, math.rad(-90), 0)
	local function piece(from, direction)
		-- Tiang yang bertumpuk dibuat sedikit lebih kecil supaya permukaannya tidak berkedip
		local key = string.format("%.1f %.1f", from.X, from.Z)
		local thin = if fencePosts[key] then 0.95 else 1
		fencePosts[key] = true
		local cf = facing.Rotation * (if direction < 0 then CFrame.Angles(0, math.pi, 0) else CFrame.identity)
		local center = from + (b - a).Unit * direction * (width * 8 - FENCE_POST) / 2
		prop(parent, "PROP_WoodFence", CFrame.new(center) * cf, Vector3.new(width, thin, thin)).CastShadow = false
	end
	for i = 0, count - 1 do
		piece(a:Lerp(b, i / count), 1)
	end
	if not fencePosts[string.format("%.1f %.1f", b.X, b.Z)] then
		piece(b, -1)
	end
end

local function label(parent, text, pos)
	if not SHOW_LABELS then
		return
	end
	local anchor = box(parent, "LabelAnchor", Vector3.new(1, 1, 1), CFrame.new(pos), COLOR.Plaza)
	anchor.Transparency = 1
	anchor.CanCollide = false
	anchor.CanQuery = false
	local gui = Instance.new("BillboardGui")
	gui.Name = "AreaLabel"
	gui.Size = UDim2.fromOffset(150, 32)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 600
	gui.Parent = anchor
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundColor3 = Color3.fromRGB(30, 30, 36)
	t.BackgroundTransparency = 0.3
	t.TextColor3 = Color3.new(1, 1, 1)
	t.TextScaled = true
	t.Text = text
	t.Parent = gui
end

-- ===== PULAU DAN AIR =====
local island = group("Environment", "ENV_Island")
for i, c in ISLAND do
	-- selisih tinggi sangat kecil supaya permukaan yang bertumpuk tidak berkedip
	local top = -(i - 1) * 0.02
	disc(island, "Grass", c[1], c[2], c[3], top, 4, COLOR.Grass)
	disc(island, "Cliff", c[1], c[2], c[3] - 3, top - 4, 24, COLOR.Rock)
end
disc(island, "Hill", 122, -118, 22, 9, 9, COLOR.Rock)
disc(island, "HillGrass", 122, -118, 23, 11, 2, COLOR.Grass)

-- Warna tanah bertingkat menuju Yggdrasil. Tiap tingkat = lingkaran yang dipotong mengikuti bentuk pulau.
-- Hanya lapisan warna: tidak solid, dan puncaknya (0,14) di bawah jalan (0,16).
do
	local scratch = Instance.new("Folder") -- UnionAsync dan IntersectAsync butuh Part di dalam Workspace
	scratch.Name = "SeasonScratch"
	scratch.Parent = workspace
	local shapes = {}
	for i, c in ISLAND do
		shapes[i] = disc(scratch, "SeasonShape", c[1], c[2], c[3], 1, 4, COLOR.Grass)
	end
	local islandShape = table.remove(shapes, 1):UnionAsync(shapes)
	islandShape.Parent = scratch
	for i, radius in SEASON.GroundRings do
		local ring = disc(scratch, "SeasonRing", 0, 0, radius, i * 0.02, 0.3, COLOR.Grass)
		local color = COLOR.Grass:Lerp(COLOR.GrassSpring, seasonAt(radius - 6))
		local ground = ring:IntersectAsync({ islandShape }, Enum.CollisionFidelity.Box)
		ground.UsePartColor = true
		finish(ground, island, "SeasonGround", color)
		ground.CanCollide = false
		ground.CanTouch = false
		ground.CanQuery = false
		ground.CastShadow = false
	end
	scratch:Destroy()
end

-- Ukuran Part maksimal 2048 stud, jadi air memakai 3x3 ubin. Sambungannya 1024 stud dari pusat, jauh dari pulau
local WATER_TILE = 2048
for col = -1, 1 do
	for row = -1, 1 do
		local cf = CFrame.new(col * WATER_TILE, -14, row * WATER_TILE)
		local water = box(island, "Water", Vector3.new(WATER_TILE, 1, WATER_TILE), cf, COLOR.Water)
		water.Transparency = 0.25
		water.CanCollide = false
	end
end

-- ===== JALAN =====
local paths = group("Environment", "ENV_Paths")
for i, p in PATHS do
	strip(paths, "Path", p[1], p[2], p[3], p[4], p[5], -0.5, 0.65 + i * 0.01, COLOR.Path)
end

-- ===== PLAZA =====
local plaza = group("Environment", "ENV_Plaza")
disc(plaza, "PlazaOuter", 0, 0, 62.5, 0.4, 1, COLOR.Plaza)
disc(plaza, "PlazaRing", 0, 0, 42, 0.5, 1, COLOR.PlazaDark)
disc(plaza, "PlazaInner", 0, 0, 38, 0.6, 1, COLOR.Plaza)
label(plaza, "Town Plaza", Vector3.new(0, YGGDRASIL.Height + 6, 0))

local spawnPad = Instance.new("SpawnLocation")
spawnPad.Size = Vector3.new(10, 0.4, 10)
spawnPad.CFrame = CFrame.new(0, 0.8, 50)
spawnPad.Neutral = true
finish(spawnPad, plaza, "SpawnLocation", COLOR.Plaza)

-- ===== YGGDRASIL =====
-- Slot pohon di tengah plaza. Mesh-nya (Workspace.Hub.Props.PROP_Yggdrasil) hanya ada di Studio, dengan pivot di tengah alas
-- pot dan collision bentuk mesh, supaya kamera tidak masuk ke akar dan tajuk. Penahan pemain, penanda, dan efek dibuat di sini.
local yggdrasil = group("Props", "PROP_YggdrasilBase")
local Y = YGGDRASIL
local PLAZA_TOP = 0.6 -- permukaan PlazaInner
local ycf = CFrame.new(POS.Plaza + Vector3.new(0, PLAZA_TOP, 0))
yggdrasil.WorldPivot = ycf
yggdrasil:SetAttribute("AssetName", Y.AssetName)
yggdrasil:SetAttribute("AssetFile", "assets/glb/" .. Y.AssetName .. ".glb")
yggdrasil:SetAttribute("PlannedSize", Y.Size)

local function subgroup(name)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = yggdrasil
	return m
end

-- Bukan penghalang: pemain, kamera, teleport, dan klik menembusnya
local function ghost(p)
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	return p
end

-- Penahan tambahan. Pot dan batang buram dan tersembunyi di dalam mesh, supaya kamera tidak menembusnya.
-- PlanterWall tak terlihat dan setinggi 27 stud setelah dibesarkan: akar yang menonjol keluar pot menjadi pijakan
-- setinggi 10 stud, dan dari sana lompatan otomatis di ponsel masih bisa naik sekitar 9 stud.
local trunkBase = subgroup("Collision")
local planterTop = PLAZA_TOP + Y.PlanterTop
disc(trunkBase, "CollisionPlanter", ycf.X, ycf.Z, Y.PlanterRadius - 1.1, planterTop, Y.PlanterTop, COLOR.Wood)
solid(disc(trunkBase, "PlanterWall", ycf.X, ycf.Z, Y.PlanterRadius, PLAZA_TOP + 18, 18, COLOR.Plaza))
local T = Y.Trunk
disc(trunkBase, "CollisionTrunk", ycf.X + T.X, ycf.Z + T.Z, T.Radius, PLAZA_TOP + T.Top, T.Top - Y.PlanterTop + 1, COLOR.Wood)

-- Kotak ukuran rencana, hanya untuk mencocokkan mesh. Transparency 0.8 di Studio jika ingin melihatnya
local bounds = ghost(box(yggdrasil, "PlannedBounds", Y.Size, ycf * CFrame.new(0, 0, Y.CenterZ), COLOR.Magic))
bounds.Transparency = 1
bounds.CastShadow = false

-- Tajuk sementara, hilang sendiri setelah mesh aslinya dipasang
if not studioModel(Y.AssetName) then
	local blockout = subgroup("Blockout")
	local crownTop = Y.Height - 4 -- 4 stud sisanya untuk kristal mahkota
	local core = crownTop - Y.CanopyBottom
	ghost(foliage(blockout, "CanopyCore", (ycf * CFrame.new(0, crownTop - core / 2, 0)).Position, core, COLOR.YggdrasilLeaf))
	for deg = 0, 300, 60 do
		local puff = Y.CanopyRadius * 0.8
		local cf = ycf * CFrame.Angles(0, math.rad(deg), 0) * CFrame.new(0, Y.CanopyBottom + puff / 2, Y.CanopyRadius - puff / 2)
		ghost(foliage(blockout, "CanopyPuff", cf.Position, puff, COLOR.YggdrasilLeaf))
	end
end

-- Penanda bahwa hijaunya disengaja: tanah di sekitar pot ikut hijau, dibingkai garis cahaya, dengan papan nama.
-- Yang terluar berhenti di radius 31,5 setelah dibesarkan, jadi tidak menyentuh Lumi (Z = 34) atau titik spawn (Z = 50).
local landmark = subgroup("Landmark")
disc(landmark, "EvergreenGlow", ycf.X, ycf.Z, 21, PLAZA_TOP + 0.04, 0.4, COLOR.YggdrasilGlow, true).CastShadow = false
disc(landmark, "EvergreenGrass", ycf.X, ycf.Z, 20.7, PLAZA_TOP + 0.08, 0.4, COLOR.YggdrasilGrass)
-- Papan kecil di kanan depan pot, menghadap spawn (LookVector ke +Z)
local signCF = CFrame.lookAt(ycf * Vector3.new(11, 0, 18.2), ycf * Vector3.new(11, 0, 18.2) + Vector3.new(0.35, 0, 1))
for _, x in { -3.4, 3.4 } do
	ghost(box(landmark, "SignPost", Vector3.new(0.5, 5, 0.5), signCF * CFrame.new(x, 0, 0.3), COLOR.Wood))
end
local sign = ghost(box(landmark, "Sign", Vector3.new(8.4, 2.8, 0.4), signCF * CFrame.new(0, 2, 0), COLOR.Wood))
local signGui = Instance.new("SurfaceGui")
signGui.Face = Enum.NormalId.Front
signGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
signGui.PixelsPerStud = 50
signGui.MaxDistance = 90
signGui.Parent = sign
for _, line in {
	{ "Yggdrasil", 0.08, 0.52, Color3.fromRGB(255, 244, 214) },
	{ "The Evergreen Source", 0.6, 0.3, COLOR.YggdrasilGlow },
} do
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Position = UDim2.fromScale(0.05, line[2])
	text.Size = UDim2.fromScale(0.9, line[3])
	text.FontFace = Font.fromEnum(Enum.Font.FredokaOne)
	text.Text = line[1]
	text.TextColor3 = line[4]
	text.TextScaled = true
	text.Parent = signGui
end

-- Efek di luar mesh: cahaya kristal mahkota (kristalnya bagian dari mesh), lentera gantung, dan partikel halus
local effects = subgroup("VFX_Yggdrasil")
local crystal = ghost(box(effects, "CrownCrystal", Vector3.new(1, 1, 1), ycf * CFrame.new(Y.Crystal), COLOR.Magic))
crystal.Transparency = 1
crystal.CastShadow = false
local crownGlow = Instance.new("Attachment")
crownGlow.Name = "CrownGlow"
crownGlow.Parent = crystal
local crownLight = Instance.new("PointLight")
crownLight.Color = COLOR.Magic
crownLight.Brightness = 0.4 -- lebih terang dari ini membuat daun tampak toska
crownLight.Range = 20
crownLight.Parent = crownGlow
local crownSparkles = Instance.new("ParticleEmitter")
crownSparkles.Name = "CrownSparkles"
crownSparkles.Color = ColorSequence.new(Color3.fromRGB(210, 250, 255), COLOR.Magic)
crownSparkles.LightEmission = 0.8
crownSparkles.Lifetime = NumberRange.new(2, 3)
crownSparkles.Rate = 3
crownSparkles.Size = NumberSequence.new(0.8, 0)
crownSparkles.Speed = NumberRange.new(1, 2)
crownSparkles.SpreadAngle = Vector2.new(180, 180)
crownSparkles.Parent = crownGlow

for i, point in Y.Lanterns do
	local ropeLength = if i % 2 == 0 then 6 else 4 -- alas lentera tetap jauh di atas kepala pemain
	local cf = ycf * CFrame.new(point[1], point[2] + 1 - ropeLength, point[3]) -- 1 stud tali masuk ke daun
	local lamp = box(effects, "LanternLight", Vector3.new(1.4, 1.8, 1.4), cf * CFrame.new(0, -2.2, 0), COLOR.Fire, true)
	for _, p in {
		box(effects, "LanternRope", Vector3.new(0.2, ropeLength, 0.2), cf, COLOR.Wood),
		box(effects, "LanternCap", Vector3.new(2, 0.4, 2), cf * CFrame.new(0, -0.4, 0), COLOR.Gold),
		lamp,
	} do
		ghost(p).CastShadow = false
	end
	local light = Instance.new("PointLight")
	light.Color = COLOR.Fire
	light.Brightness = 0.35
	light.Range = 16
	light.Parent = lamp
end

-- Cahaya hijau lembut di bawah tajuk
local canopyLight = Instance.new("PointLight")
canopyLight.Color = COLOR.YggdrasilGlow
canopyLight.Brightness = 0.5
canopyLight.Range = 40

-- Titik cahaya kecil yang naik dari akar dan lumut
local motes = Instance.new("ParticleEmitter")
motes.Name = "RootMotes"
motes.Color = ColorSequence.new(COLOR.YggdrasilGlow)
motes.LightEmission = 0.8
motes.Lifetime = NumberRange.new(3, 5)
motes.Rate = 5
motes.Size = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0),
	NumberSequenceKeypoint.new(0.3, 0.45),
	NumberSequenceKeypoint.new(1, 0),
})
motes.Speed = NumberRange.new(0.8, 1.5)
motes.EmissionDirection = Enum.NormalId.Top
local moteSource = ghost(box(effects, "RootMoteSource", Vector3.new(26, 0.5, 26), ycf * CFrame.new(0, 6.5, 0), COLOR.YggdrasilGlow))
moteSource.Transparency = 1
moteSource.CastShadow = false
motes.Parent = moteSource

-- Serbuk daun yang jatuh pelan dari bawah tajuk
local leafSize = Vector3.new(Y.CanopyRadius * 1.5, 0.5, Y.CanopyRadius * 1.5)
local leafSource = ghost(box(effects, "LeafFall", leafSize, ycf * CFrame.new(0, Y.CanopyBottom, 0), COLOR.YggdrasilLeaf))
leafSource.Transparency = 1
leafSource.CastShadow = false
canopyLight.Parent = leafSource
local leaves = Instance.new("ParticleEmitter")
leaves.Name = "LeafDust"
leaves.Color = ColorSequence.new(COLOR.YggdrasilLeaf)
leaves.EmissionDirection = Enum.NormalId.Bottom
leaves.LightEmission = 0.3
leaves.Lifetime = NumberRange.new(7, 9)
leaves.Rate = 4
leaves.Size = NumberSequence.new(0.45, 0.2)
leaves.Speed = NumberRange.new(2, 2.6)
leaves.SpreadAngle = Vector2.new(12, 12)
leaves.Parent = leafSource

-- Dibesarkan dari titik tengah alas pot, bersama Model mesh-nya (RootAnchor, socket, dan HitFrame ikut)
yggdrasil:ScaleTo(LANDMARK_SCALE.Yggdrasil)
local treeModel = studioModel(Y.AssetName)
if treeModel then
	treeModel:ScaleTo(LANDMARK_SCALE.Yggdrasil)
	-- Yggdrasil ikut dalam pewarnaan musim seperti pohon lain, dan dilewati selama KeepEvergreen dihormati
	local body = treeModel:FindFirstChild("Body")
	if body then
		local oldTint = body:FindFirstChild("SeasonTint") -- Model ini tidak dibuat ulang, jadi sisa uji dihapus di sini
		if oldTint then
			oldTint:Destroy()
		end
		if SEASON.AutumnPass > 0 and not isEvergreen(body) then
			local look = Instance.new("SurfaceAppearance")
			look.Name = "SeasonTint"
			look.ColorMap = body.TextureID
			look.Color = Color3.new(1, 1, 1):Lerp(Color3.new(1, 0.6, 0.35), SEASON.AutumnPass)
			look.Parent = body
		else
			applySeason(body, 0, 0, 0.6)
		end
	end
end

-- ===== ARENA =====
local arena = group("Arena", "ARENA_Base")
local A = POS.Arena
disc(arena, "ArenaRock", A.X, A.Z, 75, 0, 28, COLOR.StoneDark)
disc(arena, "ArenaFloor", A.X, A.Z, 68, 0.4, 1, COLOR.Stone)
disc(arena, "ArenaGoldRing", A.X, A.Z, 30, 0.5, 1, COLOR.Gold)
disc(arena, "ArenaCenter", A.X, A.Z, 28, 0.6, 1, COLOR.Stone)
for _, deg in { 35, 80, 145, 215, 280, 325 } do
	local cf = CFrame.new(A) * CFrame.Angles(0, math.rad(deg), 0) * CFrame.new(0, 0.4, 58)
	local brazier = prop(arena, "PROP_ArenaBrazier", cf)
	local coals = Instance.new("Attachment")
	coals.Name = "Coals"
	coals.Position = Vector3.new(0, 3.4, 0) -- permukaan arang
	coals.Parent = brazier
	local fire = Instance.new("Fire")
	fire.Color = COLOR.Fire
	fire.SecondaryColor = COLOR.Gold
	fire.Heat = 7
	fire.Size = 6
	fire.Parent = coals
	local light = Instance.new("PointLight")
	light.Color = COLOR.Fire
	light.Brightness = 1.8
	-- Cahayanya digeser ke arah tengah aula, supaya jangkauannya berhenti di tembok dan tidak bocor ke luar
	local glow = Instance.new("Attachment")
	glow.Name = "Glow"
	glow.Position = brazier.CFrame:VectorToObjectSpace(cf:VectorToWorldSpace(Vector3.new(0, 4, -6)))
	glow.Parent = brazier
	light.Range = 18
	light.Shadows = false
	light.Parent = glow
end
label(arena, "Arena", A + Vector3.new(0, 30, 0))

-- ===== AULA ARENA =====
-- Semua modul: titik asal di alas, depan (-Z) menghadap pusat arena
local hall = group("Arena", "ARENA_Hall")
local HALL_STEP = 2 * math.pi / HALL.Bays
local WALL_TOP = HALL.Courses * HALL.CourseHeight
local WALL_HEIGHT = WALL_TOP + 4.4 -- termasuk bagian yang masuk ke atap

-- RootAnchor, 4 socket, dan HitFrame sesuai standar aset. size dan center = kotak pembatas modul
local function rig(m, size, center)
	local anchor = solid(box(m, "RootAnchor", Vector3.new(1, 1, 1), CFrame.new(), COLOR.Stone))
	ghost(anchor)
	anchor.PivotOffset = CFrame.new(0, -0.5, 0)
	m.PrimaryPart = anchor
	for name, position in {
		AuraOrigin = center,
		HeadSocket = center + Vector3.new(0, size.Y / 2, 0),
		BackSocket = center + Vector3.new(0, 0, size.Z / 2),
		WeaponSocket = center - Vector3.new(0, 0, size.Z / 2),
	} do
		local socket = Instance.new("Attachment")
		socket.Name = name
		socket.Position = position - anchor.Position
		socket.Parent = anchor
	end
	local hit = solid(box(m, "HitFrame", size, CFrame.new(center - Vector3.new(0, size.Y / 2, 0)), COLOR.Stone))
	hit.CanCollide = false
	hit.CanTouch = false
	hit.Massless = true
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = anchor
	weld.Part1 = hit
	weld.Parent = hit
end

local hallTemplates = {}
local function hallModule(name, cf, build)
	local template = hallTemplates[name]
	if not template then
		template = assets:FindFirstChild(name, true) -- mesh pengganti, jika sudah diimpor
		if not template then
			template = Instance.new("Model")
			template.Name = name
			build(template)
		end
		hallTemplates[name] = template
	end
	local m = template:Clone()
	m:PivotTo(cf)
	m.Parent = hall
	return m
end

local function atBay(angle, radius)
	return CFrame.new(A) * CFrame.Angles(0, angle, 0) * CFrame.new(0, 0, radius)
end

-- Tembok PROP_ArenaWall bertumpuk sebanyak HALL.Courses. Inti di dalam tebalnya menjadi collision, penahan kamera, dan penahan cahaya
local function wallStack(m, x, z, width)
	for level = 0, HALL.Courses - 1 do
		local stone = ghost(prop(m, "PROP_ArenaWall", CFrame.new(x, level * HALL.CourseHeight, z), Vector3.new(width / 18.986, 1, 1)))
		stone.Name = "Stone"
	end
	box(m, "Core", Vector3.new(width - 0.4, WALL_HEIGHT, 0.8), CFrame.new(x, 0, z), COLOR.HallStone)
	-- Tak terlihat, rata dengan pelipit batu di sisi dalam, supaya kaki karakter tidak masuk ke dinding
	solid(box(m, "WallGuard", Vector3.new(width - 0.4, 14, 1.6), CFrame.new(x, 0, z - 1.9), COLOR.HallStone))
	ghost(box(m, "Cornice", Vector3.new(width, 2.6, 4), CFrame.new(x, WALL_TOP, z - 0.6), COLOR.HallStone))
end

-- ARENA_Wall, tanpa jendela: 19 x WALL_HEIGHT x 5,4, titik asal di radius 70
local function buildWall(m)
	wallStack(m, 0, 0, 18.986)
	rig(m, Vector3.new(19, WALL_HEIGHT, 5.4), Vector3.new(0, WALL_HEIGHT / 2, 0))
end

-- ARENA_RoofBay: satu ruas atap 15 derajat, titik asal sama dengan dinding. Dinding diteruskan melengkung ke dalam dengan
-- batu yang sama; Panel di dalam tebalnya menahan kamera dan matahari
local function buildRoofBay(m)
	local axis = CFrame.new(0, 0, -HALL.WallRadius)
	for i = 1, #HALL.Roof - 1 do
		local outer, inner = HALL.Roof[i], HALL.Roof[i + 1]
		local from, to = Vector3.new(0, WALL_TOP + outer[2], outer[1]), Vector3.new(0, WALL_TOP + inner[2], inner[1])
		local up = (to - from).Unit
		local length = (to - from).Magnitude + 0.5 -- sedikit bertumpuk di lekukan
		local slope = axis * CFrame.fromMatrix(from, Vector3.xAxis, up, Vector3.xAxis:Cross(up))
		local width = 2 * outer[1] * math.tan(HALL_STEP / 2) -- sampai sudut luar, supaya sambungannya rapat
		ghost(prop(m, "PROP_ArenaWall", slope, Vector3.new(width / 18.986, length / 13.076, 0.5))).Name = "Stone"
		box(m, "Panel", Vector3.new(width, length, 0.8), slope, COLOR.HallStone)
	end
	local edge = HALL.Roof[#HALL.Roof]
	local rimWidth = 2 * (edge[1] + 0.8) * math.tan(HALL_STEP / 2)
	ghost(box(m, "Rim", Vector3.new(rimWidth, 3, 1.6), axis * CFrame.new(0, WALL_TOP + edge[2] - 1.5, edge[1]), COLOR.HallStone))
	rig(m, Vector3.new(19, 17, 23), Vector3.new(0, WALL_TOP + 7, -8.5))
end

-- ARENA_Gate: 55 x (WALL_HEIGHT + 2) x 6,6, titik asal di radius 66 (ujung jembatan). Lengkungannya dipotong dari satu balok
local function buildGate(m)
	local half, spring = HALL.DoorWidth / 2, HALL.DoorSpring
	local outerX = 16
	local FRAME_TOP = 2 * HALL.CourseHeight + 0.4 -- di atasnya baris batu biasa
	local scratch = Instance.new("Folder") -- SubtractAsync butuh Part di dalam Workspace
	scratch.Name = "ArenaScratch"
	scratch.Parent = workspace
	local block = box(scratch, "Block", Vector3.new(outerX * 2, FRAME_TOP, 4), CFrame.new(), COLOR.HallStone)
	local hole = box(scratch, "Hole", Vector3.new(half * 2, spring + 1, 8), CFrame.new(0, -1, 0), COLOR.HallStone)
	local arch = disc(scratch, "Arch", 0, 0, half, 0, 8, COLOR.HallStone)
	arch.CFrame = CFrame.new(0, spring, 0) * CFrame.Angles(0, math.rad(90), 0)
	local frame = block:SubtractAsync({ hole, arch }, Enum.CollisionFidelity.Box)
	frame.UsePartColor = true
	ghost(finish(frame, m, "ArchFrame", COLOR.HallStone))
	scratch:Destroy()
	-- Collision sederhana: dua tiang dan satu ambang, buram di dalam tebal balok
	for _, side in { -1, 1 } do
		box(m, "Jamb", Vector3.new(outerX - half - 0.1, FRAME_TOP - 0.2, 3.6), CFrame.new(side * (half + outerX + 0.1) / 2, 0, 0), COLOR.HallStone)
		wallStack(m, side * (outerX + 5.7), 0, 11.8)
		local lamp = ghost(box(m, "GateLamp", Vector3.new(1.4, 2.4, 7.4), CFrame.new(side * (half + 2.6), 9, 0), COLOR.HallGlass, true))
		lamp.CastShadow = false
		for _, z in { -5, 5 } do
			local spot = Instance.new("Attachment")
			spot.Name = "GateGlow"
			spot.Position = Vector3.new(0, 0, z)
			spot.Parent = lamp
			local light = Instance.new("PointLight")
			light.Color = COLOR.HallLight
			light.Brightness = 0.9
			light.Range = 14
			light.Shadows = false
			light.Parent = spot
		end
	end
	box(m, "Lintel", Vector3.new(half * 2, FRAME_TOP - 23.4, 3.6), CFrame.new(0, 23.2, 0), COLOR.HallStone)
	box(m, "Core", Vector3.new(outerX * 2, WALL_HEIGHT + 2 - FRAME_TOP, 0.8), CFrame.new(0, FRAME_TOP, 0), COLOR.HallStone)
	ghost(box(m, "Cornice", Vector3.new(outerX * 2, 3.4, 5.6), CFrame.new(0, WALL_TOP, 0.8), COLOR.HallStone))
	for level = 2, HALL.Courses - 1 do -- dua baris pertama terpotong lengkungan
		for _, x in { -8, 8 } do
			local cf = CFrame.new(x, level * HALL.CourseHeight, 0)
			ghost(prop(m, "PROP_ArenaWall", cf, Vector3.new(16 / 18.986, 1, 1))).Name = "Stone"
		end
	end
	for i = 0, 8 do
		local turn = math.rad(-80 + i * 20)
		local cf = CFrame.new(0, spring, 0) * CFrame.Angles(0, 0, turn) * CFrame.new(0, half, 0)
		local color = if i == 4 then COLOR.Gold elseif i % 2 == 0 then COLOR.Plaza else COLOR.HallStoneDark
		ghost(box(m, "ArchStone", Vector3.new(4.4, 2.6, if i == 4 then 6.6 else 5.6), cf, color))
	end
	-- Papan nama di kedua sisi, supaya pintu masuk dan keluar terbaca
	for _, info in { { 1, "Arena" }, { -1, "Town Plaza" } } do
		local cf = CFrame.new(0, 27.5, info[1] * 3.3) * CFrame.Angles(0, if info[1] == 1 then math.pi else 0, 0)
		local board = ghost(box(m, "GateSign", Vector3.new(18, 4, 0.8), cf, COLOR.Wood))
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Front
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 30
		gui.MaxDistance = 200
		gui.Parent = board
		local text = Instance.new("TextLabel")
		text.Size = UDim2.fromScale(1, 1)
		text.BackgroundTransparency = 1
		text.Font = Enum.Font.FredokaOne
		text.TextScaled = true
		text.TextColor3 = Color3.fromRGB(255, 244, 214)
		text.Text = info[2]
		text.Parent = gui
	end
	rig(m, Vector3.new(55, WALL_HEIGHT + 2, 7.4), Vector3.new(0, WALL_HEIGHT / 2 + 1, 0))
end

hallModule("ARENA_Gate", atBay(0, HALL.GateRadius), buildGate)
for i = 0, HALL.Bays - 1 do
	if i > 1 and i < HALL.Bays - 1 then
		hallModule("ARENA_Wall", atBay(i * HALL_STEP, HALL.WallRadius), buildWall)
	end
	hallModule("ARENA_RoofBay", atBay(i * HALL_STEP, HALL.WallRadius), buildRoofBay)
end

-- ===== PANGGUNG ARENA =====
-- Panggung bertingkat dengan patung tepat di pusat arena. NPC Kael berdiri di tingkat 1, di Workspace.NPCs (di luar
-- MapBlockout), di (0, 1,3, -219): 5,5 stud di depan patung, ke arah pintu
local dais = group("Arena", "ARENA_Dais")
local DAIS_FLOOR = 0.6 -- permukaan ArenaCenter
local DAIS_LOW = DAIS_FLOOR + 0.7
local DAIS_HIGH = DAIS_LOW + 1.2
disc(dais, "DaisTier1", A.X, A.Z, 14, DAIS_LOW, 1, COLOR.PlazaDark)
disc(dais, "DaisTier2", A.X, A.Z, 8, DAIS_HIGH, 2, COLOR.Stone)
-- Anak tangga lebar di sisi jembatan (+Z), setengah tinggi tingkat 1
box(dais, "DaisStep", Vector3.new(10, 0.5, 4), CFrame.new(A.X, DAIS_FLOOR - 0.15, A.Z + 14), COLOR.Plaza)

-- Patung setinggi 21 stud, menghadap jembatan (+Z)
local statueCF = CFrame.new(A.X, DAIS_HIGH, A.Z) * CFrame.Angles(0, math.pi, 0)
local statue = asset("Arena", "PROP_ArenaStatue", statueCF)
statue:ScaleTo(LANDMARK_SCALE.Statue)
statue:PivotTo(statueCF)
-- Lampu hangat dari arah pintu, karena di bawah matahari warna emasnya memudar
local statueLamp = ghost(solid(box(dais, "VFX_StatueLight", Vector3.new(1, 1, 1), CFrame.lookAt(A + Vector3.new(0, 28, 27), A + Vector3.new(0, 14, 0)), COLOR.Gold)))
local statueGlow = Instance.new("SpotLight")
statueGlow.Color = Color3.fromRGB(255, 196, 112)
statueGlow.Brightness = 3
statueGlow.Range = 48
statueGlow.Angle = 55
statueGlow.Shadows = false
statueGlow.Parent = statueLamp

-- ===== JEMBATAN ARENA =====
local bridge = group("Arena", "ARENA_Bridge")
local BRIDGE_TOP = 0.3 -- di antara jalan (0,16) dan lantai arena (0,4) supaya tidak ada undakan
local bridgeStart = -88 -- masuk 7 stud ke pulau utama
local bridgeEnd = A.Z + 66 -- masuk 2 stud ke lantai arena
local bridgeLength = bridgeStart - bridgeEnd
local bridgeZ = (bridgeStart + bridgeEnd) / 2
box(bridge, "BridgeDeck", Vector3.new(24, 3, bridgeLength), CFrame.new(0, BRIDGE_TOP - 3, bridgeZ), COLOR.Stone)
-- Pilar penyangga sampai ke bawah air
for _, z in { -115, -135 } do
	box(bridge, "BridgePier", Vector3.new(18, 17, 5), CFrame.new(0, -21, z), COLOR.StoneDark)
	box(bridge, "BridgePierCap", Vector3.new(22, 2, 9), CFrame.new(0, BRIDGE_TOP - 5, z), COLOR.StoneDark)
end
-- Pagar batu: 8 potong per sisi, lentera di kedua sisi sejajar
local railCount = 8
local railLength = bridgeLength / railCount
for _, side in { -1, 1 } do
	for i = 0, railCount - 1 do
		local cf = CFrame.new(side * 11, BRIDGE_TOP, bridgeEnd + (i + 0.5) * railLength) * CFrame.Angles(0, math.rad(90), 0)
		prop(bridge, "PROP_BridgeRailing", cf, Vector3.new(railLength / 9.48, 1, 1))
	end
	-- Penahan tak terlihat: di ponsel, lompatan otomatis bisa melewati pagar setinggi 6,7 stud
	solid(box(bridge, "BridgeGuard", Vector3.new(2, 14, bridgeLength), CFrame.new(side * 11, BRIDGE_TOP, bridgeZ), COLOR.Stone))
end

-- ===== PORTAL (menghadap Yggdrasil di plaza) =====
-- Gerbangnya adalah aset 3D di Workspace.Hub.Buildings.BLD_DungeonGate, di luar MapBlockout supaya tidak ikut terhapus.
-- Jika POS.Portal dipindah, pindahkan juga Model itu. Di sini hanya cahaya di dalam lengkungannya.
local portal = group("Buildings", "BLD_DungeonGateLot")
local pcf = CFrame.lookAt(POS.Portal, POS.Plaza)
-- Jalan batu lurus dari tepi plaza (58 stud dari tengah plaza) sampai ke tengah bukaan gerbang
local roadStart = POS.Plaza + (POS.Portal - POS.Plaza).Unit * 58
strip(portal, "PortalRoad", roadStart.X, roadStart.Z, POS.Portal.X, POS.Portal.Z, 14, -0.5, 0.78, COLOR.PlazaDark)
local WARP_COLOR = Color3.fromRGB(70, 190, 240) -- senada dengan rune di pilar
-- Lebih lebar dari bukaan (10-13 x 21,4) supaya tepinya tertutup batu gerbang
local glow = box(portal, "VFX_PortalGlow", Vector3.new(13.4, 21.6, 1), pcf, COLOR.Magic, true)
glow.Color = WARP_COLOR
glow.Transparency = 0.4
glow.CanCollide = false
glow.CastShadow = false
glow:AddTag("DungeonPortal") -- dipakai src/client/World/DungeonPortal.luau

local warpLight = Instance.new("PointLight")
warpLight.Color = WARP_COLOR
warpLight.Brightness = 0.8
warpLight.Range = 20
warpLight.Parent = glow

-- Pusaran: sedikit partikel besar yang berputar pelan di tengah bukaan
local warpCenter = Instance.new("Attachment")
warpCenter.Name = "WarpCenter"
warpCenter.Parent = glow
local swirl = Instance.new("ParticleEmitter")
swirl.Name = "Swirl"
swirl.Texture = "rbxasset://textures/particles/smoke_main.dds"
swirl.Color = ColorSequence.new(Color3.fromRGB(190, 245, 255), WARP_COLOR)
swirl.LightEmission = 0.7
swirl.Lifetime = NumberRange.new(3, 4)
swirl.Rate = 3
swirl.Rotation = NumberRange.new(0, 360)
swirl.RotSpeed = NumberRange.new(50, 80)
swirl.Size = NumberSequence.new(4, 9)
swirl.Speed = NumberRange.new(0.2, 0.5)
swirl.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.3, 0.65),
	NumberSequenceKeypoint.new(1, 1),
})
swirl.Parent = warpCenter

-- Percikan energi yang melayang pelan dari bidang cahaya ke arah plaza
local sparks = Instance.new("ParticleEmitter")
sparks.Name = "Sparks"
sparks.Color = ColorSequence.new(Color3.fromRGB(210, 250, 255), WARP_COLOR)
sparks.EmissionDirection = Enum.NormalId.Front
sparks.LightEmission = 0.8
sparks.Lifetime = NumberRange.new(2, 3)
sparks.Rate = 8
sparks.Size = NumberSequence.new(0.5, 0)
sparks.Speed = NumberRange.new(0.8, 1.6)
sparks.SpreadAngle = Vector2.new(15, 15)
sparks.Parent = glow

-- Titik prompt 6 stud di depan cahaya, setinggi dada karakter
local promptPoint = Instance.new("Attachment")
promptPoint.Name = "PromptPoint"
promptPoint.Position = Vector3.new(0, 3.5 - glow.Size.Y / 2, -6)
promptPoint.Parent = glow
local prompt = Instance.new("ProximityPrompt")
prompt.ActionText = "Enter Dungeon"
prompt.ObjectText = "Dungeon Gate"
prompt.MaxActivationDistance = 10
prompt.RequiresLineOfSight = false
prompt.Parent = promptPoint
label(portal, "Dungeon Gate", POS.Portal + Vector3.new(0, 38, 0))

-- ===== TAMAN MELINGKAR =====
-- Taman terbuka tanpa pagar di antara Egg Shop dan Alchemy Shop, dengan air mancur di tengahnya. Lantainya dua cincin batu potong
-- senada dengan pot Yggdrasil. Semua hiasannya bisa ditembus, kecuali batang pohon, bangku, dan tiang lentera.
local garden = group("Garden", "ENV_GardenCircle")
local G = POS.Garden
local GARDEN_RADIUS = 42 -- tepi lantai batu; 4,5 stud lagi sampai jalan Egg Shop, 12 sampai kavling Alchemy Shop
local gardenCF = CFrame.lookAt(G, POS.Plaza) -- depan ke Yggdrasil
-- Sudut 0 = jalan ke plaza, negatif = searah jarum jam. Hasilnya menghadap ke luar taman
local function gardenAt(degrees, radius)
	return gardenCF * CFrame.Angles(0, math.rad(degrees), 0) * CFrame.new(0, 0, -radius)
end
local toEggPath = gardenCF:PointToObjectSpace(Vector3.new(G.X, 0, G.Z - 60))
local EGG_ANGLE = math.deg(math.atan2(-toEggPath.X, -toEggPath.Z)) -- jalan ke Egg Shop, lurus ke utara

-- Jalan, lalu alas celah batu; tiap lapis sedikit lebih tinggi supaya tidak berkedip
local plazaEdge = gardenAt(0, G.Magnitude - 58).Position
local plazaSide = gardenAt(0, GARDEN_RADIUS - 1).Position
strip(garden, "GardenPath", plazaEdge.X, plazaEdge.Z, plazaSide.X, plazaSide.Z, 12, -0.5, 0.75, COLOR.Path)
strip(garden, "GardenPath", G.X, -20, G.X, G.Z - GARDEN_RADIUS + 2, 12, -0.5, 0.76, COLOR.Path)
disc(garden, "GardenMortar", G.X, G.Z, GARDEN_RADIUS, 0.3, 0.6, COLOR.GardenMortar)
-- Cincin rumput di antara kedua cincin batu, dipotong empat jalan batu
local LAWN_INNER, LAWN_OUTER = 21.5, 32
local WALKS = { 0, 90, 180, 270 }
disc(garden, "GardenLawn", G.X, G.Z, LAWN_OUTER, 0.34, 0.6, COLOR.Grass:Lerp(COLOR.GrassSpring, 0.9))
disc(garden, "GardenMortar", G.X, G.Z, LAWN_INNER, 0.37, 0.6, COLOR.GardenMortar)
for _, degrees in WALKS do
	local from, to = gardenAt(degrees, LAWN_INNER - 1).Position, gardenAt(degrees, LAWN_OUTER + 1).Position
	strip(garden, "GardenMortar", from.X, from.Z, to.X, to.Z, 9, -0.2, 0.56, COLOR.GardenMortar)
	for i = 0, 1 do
		for _, side in { -1, 1 } do
			local cf = gardenAt(degrees, LAWN_INNER + 2.6 + i * 5.2) * CFrame.new(side * 2.2, -0.08, 0)
			local slab = ghost(box(garden, "GardenStone", Vector3.new(4.1, 0.5, 4.9), cf, COLOR.GardenStone))
			slab.CastShadow = false
		end
	end
end

-- Batu lantai: satu potongan trapesium per cincin, lalu disalin berkeliling. {radius dalam, radius luar, jumlah, terang}
do
	local scratch = Instance.new("Folder") -- SubtractAsync butuh Part di dalam Workspace
	scratch.Name = "GardenScratch"
	scratch.Parent = workspace
	local GAP = 0.35
	for ring, info in {
		{ 9, 13.5, 15, 0 }, { 13.5, 18, 20, -0.06 }, { 18, 21.4, 20, 0.12 },
		{ 32.1, 37, 32, 0 }, { 37, 42, 30, 0.12 },
	} do
		local inner, outer, count, tone = info[1], info[2], info[3], info[4]
		local half = math.pi / count
		local depth = outer - inner - GAP
		local block = box(scratch, "Block", Vector3.new(2 * outer * math.tan(half), 0.5, depth), CFrame.new(0, 0, -(inner + outer) / 2), COLOR.GardenStone)
		local sides = {}
		for _, side in { -1, 1 } do
			local cf = CFrame.Angles(0, -side * half, 0) * CFrame.new(side * (10 - GAP / 2), -1, -15)
			table.insert(sides, box(scratch, "Side", Vector3.new(20, 3, 40), cf, COLOR.GardenStone))
		end
		local stone = block:SubtractAsync(sides, Enum.CollisionFidelity.Box)
		stone.UsePartColor = true
		local offset = stone.CFrame
		for i = 1, count do
			local p = stone:Clone()
			-- Terang tiap batu sedikit berbeda, seperti batu pot
			local shade = 1 + tone + ((i * 7 + ring * 3) % 5 - 2) * 0.025
			local c = COLOR.GardenStone
			local color = Color3.new(math.min(c.R * shade, 1), math.min(c.G * shade, 1), math.min(c.B * shade, 1))
			finish(ghost(p), garden, "GardenStone", color)
			p.CastShadow = false
			p.CFrame = CFrame.new(G.X, -0.06, G.Z) * CFrame.Angles(0, 2 * half * (i + ring * 0.5), 0) * offset
		end
	end
	scratch:Destroy()
end

-- Pohon hanya di sisi timur dan selatan, dengan celah di sudut 180: dari plaza, air mancur segaris dengan muara sungai
for i, degrees in { 108, 142, 212, 244 } do
	local p = gardenAt(degrees, GARDEN_RADIUS + 7).Position
	tree(garden, p.X, p.Z, i * 70, 0.5)
end
for i, degrees in { 25, 65, 115, 155, 205, 245, 295, 335 } do
	local p = gardenAt(degrees, 26.8).Position
	bush(garden, p.X, p.Z, i * 50, 0.5)
end
for i, degrees in { 45, 135, 225, 315, 125, 232 } do
	local p = gardenAt(degrees, if i <= 4 then 26.8 else GARDEN_RADIUS + 3).Position
	disc(garden, "FlowerBed", p.X, p.Z, 1.9, 0.5, 0.6, COLOR.Soil)
	local petal = ({ COLOR.PinkCloth, COLOR.Gold, COLOR.Egg })[(i - 1) % 3 + 1]
	for deg = 0, 288, 72 do
		local o = CFrame.Angles(0, math.rad(deg), 0) * Vector3.new(0, 0, 1.1)
		local flower = ball(garden, "Flower", p + o + Vector3.new(0, 0.95, 0), 1, petal)
		flower.CanCollide = false
		flower.CastShadow = false
	end
end
-- Bangku menghadap air mancur
for _, degrees in { 45, 110, 135, 225, 250 } do
	local cf = gardenAt(degrees, GARDEN_RADIUS - 3) * CFrame.Angles(0, math.pi, 0) * CFrame.new(0, 0.3, 0)
	for _, side in { -1, 1 } do
		box(garden, "BenchLeg", Vector3.new(0.5, 1.4, 1.8), cf * CFrame.new(side * 2.3, 0, 0), COLOR.Wood)
	end
	box(garden, "BenchSeat", Vector3.new(6, 0.4, 2), cf * CFrame.new(0, 1.4, 0), COLOR.Wood)
	box(garden, "BenchBack", Vector3.new(6, 1.6, 0.4), cf * CFrame.new(0, 1.8, 0.8), COLOR.Wood)
end
-- Lentera mengapit kedua jalan masuk
for _, degrees in { 11, -11, EGG_ANGLE + 11, EGG_ANGLE - 11 } do
	local cf = gardenAt(degrees, GARDEN_RADIUS + 1.2)
	box(garden, "LanternPost", Vector3.new(0.6, 5.5, 0.6), cf, COLOR.Wood)
	local lamp = box(garden, "LanternLight", Vector3.new(1.1, 1.4, 1.1), cf * CFrame.new(0, 5.5, 0), COLOR.Fire, true)
	box(garden, "LanternCap", Vector3.new(1.7, 0.4, 1.7), cf * CFrame.new(0, 6.9, 0), COLOR.Gold)
	local light = Instance.new("PointLight")
	light.Color = COLOR.Fire
	light.Brightness = 0.7
	light.Range = 14
	light.Shadows = false
	light.Parent = lamp
end
label(garden, "Garden Circle", G + Vector3.new(0, 12, 0))

-- ===== AIR MANCUR =====
-- Di tengah taman. Hanya kolam dan pilarnya yang solid
local W = POS.Garden
local fountain = asset("Garden", "PROP_Fountain", CFrame.new(W))
solid(disc(fountain, "FountainBase", W.X, W.Z, 6.5, 2.6, 2.6, COLOR.PlazaDark))
solid(disc(fountain, "FountainPillar", W.X, W.Z, 1.9, 7.4, 4.8, COLOR.Plaza))
blocker(disc(fountain, "Pillar", W.X, W.Z, 1.25, 6.8, 5, COLOR.Plaza))
fountain:ScaleTo(LANDMARK_SCALE.Fountain)

-- ===== KEBUN =====
local farm = group("PlayerPlots", "PLT_Garden")
local F = POS.Farm
-- 5 kolom x 3 baris = 15 petak, sama dengan Constants.MaxUnlockedPlots. Nomor urut dari barat laut, baris demi baris
for row = -1, 1 do
	for col = -2, 2 do
		local index = (row + 1) * 5 + col + 3
		local cf = CFrame.new(F.X + col * 18, -0.2, F.Z + row * 20)
		local plot = box(farm, string.format("PLT_Plot%02d", index), Vector3.new(16, 1, 16), cf, COLOR.Soil)
		plot:SetAttribute("PlotIndex", index)
		plot:SetAttribute("PlotTier", if index > 9 then "Premium" else "Standard") -- 9 = Constants.BaseUnlockedPlots
		plot:AddTag("GardenPlot") -- isi petak ditampilkan src/client/World/GardenPlots.luau
	end
end
local w, e, n, s = F.X - 48, F.X + 48, F.Z - 36, F.Z + 36
local gateX = -118 -- pintu selatan, sejajar jalan ke tumpukan jerami
fence(farm, w, n, w, s) -- barat
fence(farm, w, n, gateX - 9, n) -- utara, celah untuk jalan ke Seed Store
fence(farm, gateX + 9, n, e, n)
-- Pagar terbuka mengapit jalan ke Seed Store: potongan 12 stud dengan celah 8 stud, sejajar di kedua sisi. Celah kedua di
-- timur dipakai jalan dari plaza. Titik teleport kebun (-125, -21,5) ada di dalam jalur ini
for _, side in { -1, 1 } do
	local x = gateX + side * 11
	fence(farm, x, n - 3, x, n - 15)
	fence(farm, x, n - 23, x, n - 33)
	if side < 0 then
		fence(farm, x, n - 41, x, n - 53)
	end
end
fence(farm, e, n, e, F.Z - 20) -- timur, celah untuk jalan
fence(farm, e, F.Z + 2, e, s)
fence(farm, w, s, gateX - 10, s) -- selatan, celah untuk pintu
fence(farm, gateX + 10, s, e, s)
-- Kavling 24 x 20 untuk Workspace.Hub.Buildings.BLD_SeedStore (19,1 x 16,6, tinggi 22,5), meja menghadap kebun (+Z). Modelnya hanya ada
-- di Studio, di (K.X, 0, K.Z), jadi pindahkan terpisah jika POS.FarmStall berubah. Marrow berdiri di dalam, di belakang meja,
-- di atas pijakan setinggi 1,8 stud supaya wajahnya terlihat dari depan. Permukaan kavling ini 0,05 stud di atas rumput.
-- Pembeli di depan meja harus tetap dalam Constants.GardenRange dari petak, karena bibit dibeli langsung saat menanam.
local K = POS.FarmStall
local seedLot = group("Buildings", "BLD_SeedStoreLot")
box(seedLot, "SeedStoreLot", Vector3.new(24, 0.8, 20), CFrame.new(K.X, -0.75, K.Z), COLOR.Plaza)
box(seedLot, "SeedStoreStep", Vector3.new(5, 1.8, 3), CFrame.new(K.X, 0, K.Z + 1.7), COLOR.Wood)
for _, h in { { -140, 84 }, { -130, 92 }, { -131, 78 } } do
	box(farm, "HayBale", Vector3.new(8, 5, 5), CFrame.new(h[1], 0, h[2]) * CFrame.Angles(0, math.rad(30), 0), COLOR.Hay)
end
label(farm, "Garden", F + Vector3.new(0, 18, 0))

-- ===== RUMAH PEMAIN =====
-- Kavling 42 x 32 untuk Workspace.PlayerPlots.PLT_SeedkeepersHouse (38 x 27,5), pintu menghadap utara (-Z) ke jalan dan kebun.
-- Modelnya hanya ada di Studio, di (HOUSE_X, 0.4, H.Z). Pusatnya digeser ke barat supaya tangganya segaris jalan di H.X.
local home = group("PlayerPlots", "PLT_HomeLot")
local H = POS.Home
local HOUSE_X = H.X - 2.7
box(home, "HomeLot", Vector3.new(42, 0.8, 32), CFrame.new(HOUSE_X, -0.4, H.Z), COLOR.Plaza)
box(home, "HomeDoorMark", Vector3.new(8, 0.2, 1.4), CFrame.new(H.X, 0.4, H.Z - 14.9), COLOR.Gold)
for _, sx in { -1, 1 } do
	for _, sz in { -1, 1 } do
		box(home, "HomeStake", Vector3.new(1, 3.2, 1), CFrame.new(HOUSE_X + sx * 20.3, 0, H.Z + sz * 15.3), COLOR.Wood)
	end
end
label(home, "Seedkeeper's House", H + Vector3.new(0, 12, 0))

-- ===== TOKO TELUR =====
local shop = group("Buildings", "BLD_EggShopLot")
local E = POS.EggShop
-- Kavling 48 x 36 untuk Workspace.Hub.Buildings.BLD_EggShop (44 x 33, tinggi 30), pintu ke jalan (+Z). Modelnya hanya ada di Studio,
-- di (E.X, 0.4, E.Z), jadi pindahkan terpisah jika POS.EggShop berubah. Terasnya 2,6 stud di atas kavling.
box(shop, "EggShopLot", Vector3.new(48, 0.8, 36), CFrame.new(E.X, -0.4, E.Z), COLOR.Plaza)
-- Satu sarang telur melayang di atas atap sebagai papan tanda toko, berpusat di tengah bubungan atapnya. Acuannya
-- kotak pembatas BLD_EggShop, dikurangi teras dan tangga di depan (bubungan Z -66,4 sampai -45, teras sampai -33,6).
-- Skala 1,5 = lebar 18 stud, sama dengan atap pelana tengahnya. Titik terendahnya 2,5 stud di atas bubungan.
-- Putarannya di client (src/client/World/FloatingProps.client.luau), lewat tag; di mode Edit ia diam.
local shopModel = studioModel("BLD_EggShop")
local shopCF, shopSize = CFrame.new(E.X, 15.4, E.Z), Vector3.new(44.2, 30, 32.7)
if shopModel then
	shopCF, shopSize = shopModel:GetBoundingBox()
end
local SHOP_PORCH = 11.4 -- kedalaman teras dan tangga yang tidak beratap
local nestBase = shopCF.Position + Vector3.new(0, shopSize.Y / 2 + 2.5, -SHOP_PORCH / 2)
local nest = prop(category("Props"), "PROP_EggNest", CFrame.new(nestBase) * CFrame.Angles(0, math.pi, 0), 1.5)
ghost(nest)
nest:SetAttribute("SpinPeriod", 12) -- detik per putaran
nest:AddTag("FloatingProp")
fence(shop, E.X - 38, E.Z - 10, E.X - 32, E.Z - 30)
fence(shop, E.X - 32, E.Z - 30, E.X - 10, E.Z - 34)
fence(shop, E.X + 30, E.Z - 20, E.X + 44, E.Z)
fence(shop, E.X + 44, E.Z, E.X + 42, E.Z + 26)
label(shop, "Egg Shop", E + Vector3.new(0, 36, 0))

-- ===== ALCHEMY SHOP DAN LINGKARAN SIHIR =====
local alchemy = group("Buildings", "BLD_AlchemyShopLot")
local T = POS.AlchemyShop
local tcf = CFrame.lookAt(T, POS.MagicCircle) -- pintu ke lingkaran sihir
-- Kavling 56 x 48 untuk Workspace.Hub.Buildings.BLD_AlchemyShop (menara 51 x 43, tinggi 84). Modelnya hanya ada di Studio, di
-- (T.X, 0.4, T.Z), jadi pindahkan terpisah jika POS.AlchemyShop berubah. Lantai dalamnya 3,2 stud di atas kavling.
box(alchemy, "AlchemyShopLot", Vector3.new(56, 0.8, 48), tcf * CFrame.new(0, -0.4, 0), COLOR.Plaza)
-- Lampu dinding luar di kiri dan kanan pintu: botol ramuan ungu dan biru toska. SpotLight mengarah ke teras depan pintu
for _, side in { -1, 1 } do
	local sconce = tcf * CFrame.new(side * 9.15, 12, -7.65) -- muka pilar dinding di kiri dan kanan pintu
	local glowColor = if side == -1 then COLOR.PotionViolet else COLOR.PotionTeal
	local fixture = {
		box(alchemy, "SconcePlate", Vector3.new(1.5, 3.9, 0.9), sconce * CFrame.new(0, -1.95, -0.45), COLOR.Gold),
		box(alchemy, "SconceArm", Vector3.new(0.6, 0.45, 2.4), sconce * CFrame.new(0, -0.9, -1.8), COLOR.Gold),
		box(alchemy, "SconceCup", Vector3.new(1.95, 0.45, 1.95), sconce * CFrame.new(0, -0.45, -3), COLOR.Gold),
		box(alchemy, "PotionNeck", Vector3.new(0.75, 1.05, 0.75), sconce * CFrame.new(0, 1.8, -3), glowColor, true),
		box(alchemy, "PotionCork", Vector3.new(0.9, 0.45, 0.9), sconce * CFrame.new(0, 2.85, -3), COLOR.Wood),
	}
	local bottle = ball(alchemy, "PotionBottle", (sconce * CFrame.new(0, 0.975, -3)).Position, 2.25, glowColor)
	bottle.Material = Enum.Material.Neon
	bottle.CFrame = CFrame.lookAt(bottle.Position, (tcf * CFrame.new(0, 3.6, -12)).Position)
	table.insert(fixture, bottle)
	for _, p in fixture do
		p.CanCollide = false
		p.CastShadow = false
	end
	local light = Instance.new("SpotLight")
	light.Color = glowColor
	light.Brightness = 3
	light.Range = 32
	light.Angle = 100
	light.Face = Enum.NormalId.Front
	light.Parent = bottle
end
local M = POS.MagicCircle
local circle = group("Props", "PROP_MagicCircle")
disc(circle, "MagicFloor", M.X, M.Z, 16, 0.4, 1, COLOR.PlazaDark)
disc(circle, "MagicGlow", M.X, M.Z, 11, 0.5, 1, COLOR.Magic, true)
disc(circle, "MagicInner", M.X, M.Z, 9.5, 0.6, 1, COLOR.PlazaDark)
label(alchemy, "Alchemy Shop", T + Vector3.new(0, 90, 0))

-- ===== PAPAN PETUALANG =====
-- Pos Daily/Weekly Quest dan Event. Sisi depannya (-Z lokal) menghadap lingkaran sihir
local board = group("Buildings", "BLD_AdventurerBoardLot")
local B = POS.AdventurerBoard
local bcf = CFrame.lookAt(B, POS.MagicCircle)
box(board, "BoardFloor", Vector3.new(18, 0.9, 14), bcf * CFrame.new(0, -0.5, -4), COLOR.Plaza)
-- Tempat berdiri Toma (Workspace.NPCs.NPC_QuestMaster_Toma, di luar MapBlockout), 6 stud di depan papan
local npcSpot = bcf * CFrame.new(0, 0, -6)
disc(board, "QuestNpcSpot", npcSpot.X, npcSpot.Z, 2.5, 0.5, 0.5, COLOR.PlazaDark)
local boardModel = asset("Buildings", "BLD_AdventurerBoard", bcf * CFrame.new(0, 0.4, 0))
solid(box(boardModel, "CollisionPanel", Vector3.new(14.6, 12, 1.6), bcf * CFrame.new(0, 0.4, 0), COLOR.Wood))
solid(box(boardModel, "CollisionBase", Vector3.new(15.9, 0.7, 4), bcf * CFrame.new(0, 0.4, 0), COLOR.Plaza))
blocker(box(boardModel, "Panel", Vector3.new(13.4, 7.5, 0.4), bcf * CFrame.new(0, 4.7, -0.05), COLOR.Wood))
for _, side in { -1, 1 } do
	local lamp = Instance.new("Attachment")
	lamp.Name = "LanternLight"
	lamp.Position = Vector3.new(side * 6.2, 1, 2.2) -- lentera di depan tiang; mesh-nya diputar, jadi depannya +Z
	lamp.Parent = boardModel.Body
	local light = Instance.new("PointLight")
	light.Color = COLOR.Fire
	light.Brightness = 0.7
	light.Range = 12
	light.Parent = lamp
end
label(board, "Adventurer Board", B + Vector3.new(0, 16, 0))

-- ===== POHON DAN SEMAK =====
local nature = group("Environment", "ENV_Foliage")
for i, t in {
	{ -150, -98 }, { -188, -8 }, { 72, -96 }, { 160, -84 },
	{ 183, -8 }, { 160, 74 }, { -62, 150 }, { 108, 128 },
} do
	tree(nature, t[1], t[2], i * 77, LANDMARK_SCALE.Tree)
end
for i, b in {
	{ -26, -68 }, { 26, -68 }, { -26, 76 }, { 26, 76 }, { -70, 32 },
	{ -78, -108 }, { -28, 152 }, { 28, 152 }, { 102, 106 }, { 104, 142 }, { 118, 92 },
} do
	bush(nature, b[1], b[2], i * 103, 1)
end

-- Bunga kecil di CenterSpring, di kaki empat semak plaza
for _, b in { { -26, -68 }, { 26, -68 }, { -26, 76 }, { 26, 76 } } do
	for i, petal in { Color3.fromRGB(255, 196, 214), Color3.fromRGB(255, 244, 200), Color3.fromRGB(206, 190, 255) } do
		local offset = CFrame.Angles(0, math.rad(i * 120 + b[1]), 0) * Vector3.new(0, 0.55, 5)
		local flower = ball(nature, "SpringFlower", Vector3.new(b[1], 0, b[2]) + offset, 0.9, petal)
		flower.CanCollide = false
		flower.CastShadow = false
	end
end

-- ===== TEPI PULAU ALAMI =====
-- Batu dan akar menutupi tepi lingkaran pulau yang tegak polos, dan gundukan rumput membulatkan sudut kavling
local edge = group("Environment", "ENV_NaturalEdge")
local edgeRandom = Random.new(7) -- seed tetap, supaya hasilnya sama setiap dijalankan
local function rimRock(x, z, baseY)
	local size = Vector3.new(edgeRandom:NextNumber(13, 21), edgeRandom:NextNumber(8, 13), edgeRandom:NextNumber(10, 15))
	local top = baseY + edgeRandom:NextNumber(-3.5, 0.6)
	local tilt = CFrame.Angles(0, edgeRandom:NextNumber(0, math.pi), 0) * CFrame.Angles(0, 0, edgeRandom:NextNumber(-0.35, 0.35))
	local cf = CFrame.new(x, top - size.Y / 2, z) * tilt
	lump(edge, "EdgeRock", cf, size, COLOR.Rock:Lerp(COLOR.Stone, edgeRandom:NextNumber(0.1, 0.6)))
end
local function root(x, z, out)
	-- Pangkalnya terkubur, lalu melengkung melewati tepi dan turun ke air di depan batu
	local side = Vector3.new(-out.Z, 0, out.X) * edgeRandom:NextNumber(-4, 4)
	local base = Vector3.new(x, 0, z)
	local points = {
		base - out * 7 + Vector3.new(0, -1.6, 0),
		base + out * 2 + Vector3.new(0, 0.2, 0),
		base + out * 7 + side * 0.5 + Vector3.new(0, -5, 0),
		base + out * 9 + side + Vector3.new(0, -15, 0),
	}
	for i = 1, 3 do
		local from, to = points[i], points[i + 1]
		local size = Vector3.new(3.4 - i * 0.5, 3.4 - i * 0.5, (to - from).Magnitude + 4)
		lump(edge, "EdgeRoot", CFrame.lookAt((from + to) / 2, to), size, COLOR.Wood:Lerp(COLOR.Rock, 0.35))
	end
end
for i, c in ISLAND do
	local steps = math.round(2 * math.pi * c[3] / 14)
	for step = 1, steps do
		local angle = step / steps * 2 * math.pi
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local x, z = c[1] + out.X * c[3], c[2] + out.Z * c[3]
		local exposed = not (math.abs(x) < 14 and z < 0) -- mulut jembatan arena dibiarkan terbuka
		for j, other in ISLAND do
			if j ~= i and Vector3.new(x - other[1], 0, z - other[2]).Magnitude < other[3] - 1 then
				exposed = false
			end
		end
		if exposed then
			rimRock(x + out.X, z + out.Z, 0)
			if step % 6 == 0 then
				root(x, z, out)
			end
		end
	end
end
for step = 1, 9 do -- bukit kecil di belakang Egg Shop
	local angle = step / 9 * 2 * math.pi
	rimRock(122 + math.cos(angle) * 22, -118 + math.sin(angle) * 22, 5)
end
for _, lot in map:GetDescendants() do
	if lot.Name == "EggShopLot" or lot.Name == "AlchemyShopLot" or lot.Name == "HomeLot" or lot.Name == "SeedStoreLot" then
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local corner = (lot.CFrame * CFrame.new(sx * lot.Size.X / 2, 0, sz * lot.Size.Z / 2)).Position
				local out = (corner - lot.Position).Unit
				local ground = COLOR.Grass:Lerp(COLOR.GrassSpring, seasonAt((corner * Vector3.new(1, 0, 1)).Magnitude))
				lump(edge, "LotGrass", CFrame.new(corner.X, 0, corner.Z), Vector3.new(9, 1.6, 9), ground)
				local stone = corner + out * 2.5
				lump(edge, "LotStone", CFrame.new(stone.X, 0.5, stone.Z), Vector3.new(2.6, 2, 2.2), COLOR.Stone:Lerp(COLOR.Plaza, 0.4))
			end
		end
	end
end

-- ===== LEMBAH =====
local valley = group("Environment", "ENV_Valley")
valley.ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- tanpa ini cakrawala bisa kosong di ponsel
local hillRandom = Random.new(11)
local RIVER_ANGLE = math.atan2(POS.Garden.Z, POS.Garden.X) -- segaris plaza dan taman
for rowIndex, row in VALLEY.Rows do
	for i = 1, row[2] do
		local angle = (i + rowIndex * 0.5) / row[2] * 2 * math.pi
		-- Kedua baris dalam dibuka untuk sungai: bukit di dekatnya digeser ke samping, yang tepat di jalurnya dilewati
		local gap = VALLEY.RiverGap[rowIndex]
		local aside = angle - RIVER_ANGLE
		if aside > math.pi then
			aside -= 2 * math.pi
		end
		local blocked = gap ~= nil and math.abs(aside) < math.rad(2)
		if gap and math.abs(aside) < gap then
			angle = RIVER_ANGLE + math.sign(aside) * gap
		end
		local width = row[3] * hillRandom:NextNumber(0.85, 1)
		local height = row[4] * hillRandom:NextNumber(0.75, 1.05)
		local x, z = math.cos(angle) * row[1], math.sin(angle) * row[1]
		if z < 0 then
			z -= VALLEY.ArenaBulge * math.max(0, 1 - math.abs(x) / 300)
		end
		if blocked then
			continue
		end
		local center = Vector3.new(x, VALLEY.WaterY, z)
		-- Lebih panjang searah baris, supaya bukitnya menyambung
		local facing = CFrame.lookAt(center, Vector3.new(0, VALLEY.WaterY, 0))
		local size = Vector3.new(width * 1.5, height * 2, width)
		local shade = row[5]:Lerp(VALLEY.Rows[math.min(rowIndex + 1, #VALLEY.Rows)][5], hillRandom:NextNumber(0, 0.4))
		lump(valley, "ValleyHill", facing, size, shade)
		if rowIndex == 1 then
			-- Satu atau dua pohon per bukit, pangkalnya sedikit terbenam di lereng. Tanpa applySeason, jadi tetap autumn
			for _ = 1, 1 + i % 2 do
				local u, v = hillRandom:NextNumber(-0.6, 0.6), hillRandom:NextNumber(-0.5, 0.1)
				local y = math.sqrt(1 - u * u - v * v) * size.Y / 2
				local foot = (facing * CFrame.new(u * size.X / 2, y - 2, v * size.Z / 2)).Position
				local turn = CFrame.Angles(0, hillRandom:NextNumber(0, 2 * math.pi), 0)
				local far = prop(valley, "ENV_AutumnTree", CFrame.new(foot) * turn, hillRandom:NextNumber(1.2, 1.7))
				far.CanCollide = false
				far.CanTouch = false
				far.CanQuery = false
				far.CastShadow = false
			end
		end
	end
end

-- ===== GUNUNG =====
-- Siluet bersudut di belakang bukit. Satu kerucut dipotong tak beraturan, lalu disalin dengan ukuran dan arah berbeda
local mountains = group("Environment", "ENV_Mountains")
mountains.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
-- Hiasan jauh: tidak solid, tidak memengaruhi kamera, dan tanpa bayangan
local function scenery(p)
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	return p
end
do
	local scratch = Instance.new("Folder") -- SubtractAsync butuh Part di dalam Workspace
	scratch.Name = "MountainScratch"
	scratch.Parent = workspace
	local rock = box(scratch, "Rock", Vector3.new(130, 100, 130), CFrame.new(), COLOR.Rock)
	local cuts = {}
	for i, reach in { 50, 42, 53, 45, 50, 40, 48 } do -- jarak kaki tiap sisi dari sumbu
		local lean = math.atan((reach - 7 - i % 3 * 3) / 100)
		local cf = CFrame.Angles(0, i / 7 * 2 * math.pi, 0) * CFrame.new(0, 0, -reach) * CFrame.Angles(lean, 0, 0) * CFrame.new(0, -100, -60)
		table.insert(cuts, box(scratch, "Cut", Vector3.new(300, 400, 120), cf, COLOR.Rock))
	end
	local peak = rock:SubtractAsync(cuts, Enum.CollisionFidelity.Box)
	peak.UsePartColor = true
	local random = Random.new(23)
	for rowIndex, row in VALLEY.Mountains do
		for i = 1, row[2] do
			local angle = (i + rowIndex * 0.4) / row[2] * 2 * math.pi
			local width, height = row[3] * random:NextNumber(0.85, 1.15), row[4] * random:NextNumber(0.75, 1.1)
			local p = peak:Clone()
			p.Size = Vector3.new(width, height, width * 0.8)
			p.CFrame = CFrame.new(math.cos(angle) * row[1], VALLEY.WaterY - 5 + height / 2, math.sin(angle) * row[1])
				* CFrame.Angles(0, random:NextNumber(0, 2 * math.pi), 0)
			finish(scenery(p), mountains, "Mountain", row[5]:Lerp(Color3.fromRGB(166, 154, 156), random:NextNumber(0, 0.35)))
		end
	end
	scratch:Destroy()
end

-- ===== SUNGAI DAN MUARA =====
-- Turun dari celah bukit di timur, lalu melebar ke air di sekitar pulau. Seluruhnya di luar pulau, jadi tidak memotong jalan
local river = group("Environment", "ENV_River")
river.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
local RIVER_STEPS = 12
local riverCF = CFrame.lookAt(Vector3.zero, Vector3.new(math.cos(RIVER_ANGLE), 0, math.sin(RIVER_ANGLE)))
-- t = 0 di hulu, 1 di muara. Hasilnya titik permukaan air dan lebarnya
local function riverAt(t)
	local y = -12.6 + 56 * (1 - t) ^ 1.5
	return (riverCF * CFrame.new(math.sin(t * 5.4) * 24 * (1 - t * 0.6), y, -(590 - 265 * t))).Position, 26 + 50 * t ^ 2
end
local riverRandom = Random.new(31)
for i = 1, RIVER_STEPS do
	local from, width = riverAt((i - 1) / RIVER_STEPS)
	local to, widthTo = riverAt(i / RIVER_STEPS)
	local t = i / RIVER_STEPS
	width = (width + widthTo) / 2
	local flow = CFrame.lookAt((from + to) / 2, to)
	local length = (to - from).Magnitude + 6
	scenery(box(river, "RiverWater", Vector3.new(width, 1, length), flow * CFrame.new(0, -1, 0), COLOR.River:Lerp(COLOR.Water, t * 0.5))).Reflectance = 0.06
	local soil = VALLEY.Rows[1][5]:Lerp(COLOR.GrassSpring, 0.25 * t)
	if i < RIVER_STEPS then -- dasar lembah; di muara tepinya hanya batu
		scenery(box(river, "RiverBed", Vector3.new(width + 70, 40, length + 8), flow * CFrame.new(0, -41.4, 0), soil))
	end
	for _, side in { -1, 1 } do
		if i < RIVER_STEPS then
			local size = Vector3.new(80, 26 + 10 * (1 - t), length * 2)
			lump(river, "RiverBank", flow * CFrame.new(side * (width / 2 + 42), -3, 0), size, soil)
		end
		for j = 0, 1 do
			local stone = flow * CFrame.new(side * (width / 2 + riverRandom:NextNumber(0, 4)), 0, (j - 0.5) * length / 2)
			local size = Vector3.new(riverRandom:NextNumber(8, 13), riverRandom:NextNumber(6, 10), riverRandom:NextNumber(10, 15)) * (1 + 0.25 * t)
			local color = COLOR.GardenStone:Lerp(COLOR.GardenMortar, riverRandom:NextNumber(0, 0.45))
			lump(river, "RiverStone", stone * CFrame.Angles(0, riverRandom:NextNumber(-0.5, 0.5), 0), size, color)
		end
	end
end
-- Muara: warna sungai memudar ke warna air dalam dua lapis tembus pandang
local mouth = riverAt(1)
for i, layer in { { 78, 0.72 }, { 54, 0.5 } } do
	local water = scenery(disc(river, "EstuaryWater", mouth.X, mouth.Z, layer[1], -13 + i * 0.25, 0.2, COLOR.River))
	water.Transparency = layer[2]
end

-- ===== PARTIKEL LINGKUNGAN =====
-- Hanya penanda lokasi. Partikelnya dibuat dan dibatasi jaraknya di client (src/client/World/AmbientFx.client.luau)
local function ambient(parent, kind, size, cf, distance)
	local p = solid(scenery(box(parent, "VFX_Ambient" .. kind, size, cf, COLOR.Plaza)))
	p:SetAttribute("AmbientKind", kind)
	p:SetAttribute("AmbientDistance", distance)
	p:AddTag("AmbientFx")
end
ambient(garden, "Leaves", Vector3.new(70, 1, 60), CFrame.new(G.X + 8, 20, G.Z), 130)
ambient(farm, "Leaves", Vector3.new(50, 1, 50), CFrame.new(K.X, 20, K.Z + 14), 130)
ambient(river, "Mist", Vector3.new(90, 1, 50), CFrame.new(mouth.X, -11, mouth.Z) * riverCF.Rotation, 260)

-- ===== KETAJAMAN VISUAL =====
-- Kabut tipis dan kontras ringan, supaya tepi bangunan terbaca tanpa menggeser gradien musim. Efek yang tidak ada dilewati.
-- LightingStyle (Soft) dan PrioritizeLightingQuality (true) sengaja tidak diubah; Lighting.Technology sudah usang.
local Lighting = game:GetService("Lighting")
for className, settings in {
	-- Haze dan Glare dijaga kecil: cukup untuk memudarkan gunung, tanpa mengaburkan arena (sekitar 250 stud dari plaza)
	Atmosphere = {
		Density = 0.24,
		Offset = 0.2,
		Haze = 0.6,
		Glare = 0.1,
		Color = Color3.fromRGB(222, 224, 226),
		Decay = Color3.fromRGB(126, 118, 132),
	},
	ColorCorrectionEffect = {
		Contrast = 0.08,
		Saturation = 0.03,
		TintColor = Color3.new(1, 0.972549, 0.933333):Lerp(Color3.new(1, 0.86, 0.7), SEASON.AutumnPass),
	},
	DepthOfFieldEffect = { Enabled = false },
} do
	local effect = Lighting:FindFirstChildOfClass(className)
	if effect then
		for property, value in settings do
			effect[property] = value
		end
	end
end

-- ===== SELESAI =====
map.WorldPivot = CFrame.new(0, 0, 0)
-- Dikunci supaya seluruh map tidak ikut terseret saat diklik di viewport. Tetap bisa dipilih lewat Explorer.
for _, d in map:GetDescendants() do
	if d:IsA("BasePart") then
		d.Locked = true
	end
end
if old then
	old:Destroy() -- baru dihapus di sini, supaya map lama tetap ada jika script gagal di tengah jalan
end
map.Parent = workspace
if SCALE ~= 1 then
	map:ScaleTo(SCALE)
end
if recording then
	ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end

local count = 0
for _, d in map:GetDescendants() do
	if d:IsA("BasePart") then
		count += 1
	end
end
if workspace:FindFirstChild("Baseplate") then
	warn("Hapus Baseplate bawaan supaya air dan tebing pulau terlihat.")
end
print(("[BuildLayout] Selesai: %d part, skala %s"):format(count, tostring(SCALE)))
