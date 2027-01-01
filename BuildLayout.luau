--[[
	BuildLayout.luau
	Membangun blockout (layout Part polos) map pulau melayang.

	Cara pakai:
	  - Lewat Claude Code: minta Claude menjalankan isi file ini dengan execute_luau (mode Edit).
	  - Manual: salin semua isi file ke Command Bar Roblox Studio, lalu Enter.

	Aman dijalankan berulang: model "MapBlockout" yang lama dihapus dulu,
	jadi jangan simpan karya final di dalam model itu.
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
	Portal = Vector3.new(0, 0, 176), -- ujung jalan selatan, menghadap lurus ke air mancur di Plaza
	Expansion = Vector3.new(-112, 0, -107),
	FarmStall = Vector3.new(-125, 0, -43),
	Farm = Vector3.new(-130, 0, 20),
	Home = Vector3.new(-92, 0, 116),
	EggShop = Vector3.new(115, 0, -50),
	AlchemyShop = Vector3.new(62, 0, 116), -- sisi timur jalan ke gerbang; Vespera (Workspace.NPCs) berdiri di tengahnya
	MagicCircle = Vector3.new(0, 0, 116), -- FINAL di tengah perempatan, jangan dipindah
	AdventurerBoard = Vector3.new(-30, 0, 116), -- sisi barat jalan ke gerbang, di seberang Alchemy Shop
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
	{ -42, -40, -100, -95.5, 16 }, -- plaza ke kavling cadangan
	{ -58, 9, -84, 10, 16 }, -- plaza ke kebun
	{ -40, 44, -108, 88, 16 }, -- plaza ke tumpukan jerami
	{ 56, -22, 108, -32, 16 }, -- plaza ke toko telur
	{ -118, 54, -103, 81, 14 }, -- pintu selatan kebun ke jalan jerami
	{ -92, 102, -92, 80, 8 }, -- rumah pemain ke jalan jerami
	{ 5, 116, 46, 116, 12 }, -- perempatan ke Alchemy Shop
	{ -5, 116, -22, 116, 12 }, -- perempatan ke papan petualang
}

local COLOR = {
	Grass = Color3.fromRGB(194, 160, 86),
	Rock = Color3.fromRGB(150, 110, 78),
	Water = Color3.fromRGB(92, 176, 216),
	Path = Color3.fromRGB(226, 200, 148),
	Plaza = Color3.fromRGB(204, 189, 158),
	PlazaDark = Color3.fromRGB(190, 178, 156),
	Stone = Color3.fromRGB(112, 110, 112),
	StoneDark = Color3.fromRGB(82, 80, 86),
	Gold = Color3.fromRGB(222, 170, 80),
	Wood = Color3.fromRGB(140, 92, 56),
	Soil = Color3.fromRGB(112, 72, 46),
	Leaf = Color3.fromRGB(140, 66, 34),
	Bush = Color3.fromRGB(158, 79, 40),
	GreenCloth = Color3.fromRGB(112, 160, 74),
	PinkCloth = Color3.fromRGB(226, 122, 116),
	PurpleCloth = Color3.fromRGB(107, 95, 148),
	RoofClay = Color3.fromRGB(196, 112, 72),
	PaperYellow = Color3.fromRGB(250, 222, 130),
	PaperWhite = Color3.fromRGB(250, 246, 236),
	PaperBlue = Color3.fromRGB(176, 214, 238),
	Hay = Color3.fromRGB(230, 190, 96),
	Egg = Color3.fromRGB(246, 232, 206),
	Magic = Color3.fromRGB(96, 214, 240),
	Fire = Color3.fromRGB(255, 150, 50),
	PotionViolet = Color3.fromRGB(184, 140, 255),
	PotionTeal = Color3.fromRGB(90, 225, 210),
}

local LEAF_MATERIAL = Enum.Material.Fabric -- matte tanpa kilap, supaya daun terlihat seperti clay

-- ===== FUNGSI BANTU =====
local old = workspace:FindFirstChild(MAP_NAME)
local recording = ChangeHistoryService:TryBeginRecording("BuildLayout", "Bangun layout map")
if old then
	old:Destroy()
end

local map = Instance.new("Model")
map.Name = MAP_NAME

local function group(name)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = map
	return m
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

-- Balok memanjang antara dua titik di bidang XZ; baseY = tinggi alas
local function strip(parent, name, x1, z1, x2, z2, width, baseY, height, color)
	local a, b = Vector3.new(x1, baseY, z1), Vector3.new(x2, baseY, z2)
	local size = Vector3.new(width, height, (b - a).Magnitude)
	return box(parent, name, size, CFrame.lookAt((a + b) / 2, b), color)
end

local function fence(parent, x1, z1, x2, z2)
	strip(parent, "FenceRail", x1, z1, x2, z2, 0.6, 2.1, 0.7, COLOR.Wood)
	strip(parent, "FenceRail", x1, z1, x2, z2, 0.6, 0.9, 0.7, COLOR.Wood)
	local a, b = Vector3.new(x1, 0, z1), Vector3.new(x2, 0, z2)
	local count = math.max(1, math.round((b - a).Magnitude / 8))
	for i = 0, count do
		box(parent, "FencePost", Vector3.new(1.2, 3.2, 1.2), CFrame.new(a:Lerp(b, i / count)), COLOR.Wood)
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
local island = group("Island")
for i, c in ISLAND do
	-- selisih tinggi sangat kecil supaya permukaan yang bertumpuk tidak berkedip
	local top = -(i - 1) * 0.02
	disc(island, "Grass", c[1], c[2], c[3], top, 4, COLOR.Grass)
	disc(island, "Cliff", c[1], c[2], c[3] - 3, top - 4, 24, COLOR.Rock)
end
disc(island, "Hill", 122, -118, 22, 9, 9, COLOR.Rock)
disc(island, "HillGrass", 122, -118, 23, 11, 2, COLOR.Grass)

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
local paths = group("Paths")
for i, p in PATHS do
	strip(paths, "Path", p[1], p[2], p[3], p[4], p[5], -0.5, 0.65 + i * 0.01, COLOR.Path)
end

-- ===== PLAZA =====
local plaza = group("Plaza")
disc(plaza, "PlazaOuter", 0, 0, 62.5, 0.4, 1, COLOR.Plaza)
disc(plaza, "PlazaRing", 0, 0, 42, 0.5, 1, COLOR.PlazaDark)
disc(plaza, "PlazaInner", 0, 0, 38, 0.6, 1, COLOR.Plaza)
disc(plaza, "FountainBase", 0, 0, 11, 3, 3, COLOR.PlazaDark)
disc(plaza, "FountainWater", 0, 0, 9, 3.1, 1, COLOR.Water)
disc(plaza, "FountainPillar", 0, 0, 2, 8, 6, COLOR.Plaza)
box(plaza, "FountainCrystal", Vector3.new(2, 5, 2), CFrame.new(0, 8, 0), COLOR.Magic, true)
label(plaza, "Plaza", Vector3.new(0, 20, 0))

local spawnPad = Instance.new("SpawnLocation")
spawnPad.Size = Vector3.new(10, 0.4, 10)
spawnPad.CFrame = CFrame.new(0, 0.8, 50)
spawnPad.Neutral = true
finish(spawnPad, plaza, "SpawnLocation", COLOR.Plaza)

-- ===== ARENA =====
local arena = group("Arena")
local A = POS.Arena
disc(arena, "ArenaRock", A.X, A.Z, 75, 0, 28, COLOR.StoneDark)
disc(arena, "ArenaFloor", A.X, A.Z, 68, 0.4, 1, COLOR.Stone)
disc(arena, "ArenaGoldRing", A.X, A.Z, 30, 0.5, 1, COLOR.Gold)
disc(arena, "ArenaCenter", A.X, A.Z, 28, 0.6, 1, COLOR.Stone)
for deg = 0, 345, 15 do
	-- 0 derajat = selatan (pintu jembatan), 180 = utara (celah)
	local isDoor = deg <= 15 or deg >= 345
	if not isDoor and deg ~= 180 then
		local isBack = deg >= 90 and deg <= 270
		local cf = CFrame.new(A) * CFrame.Angles(0, math.rad(deg), 0) * CFrame.new(0, 0, 70)
		box(arena, "ArenaWall", Vector3.new(19, if isBack then 18 else 7, 5), cf, COLOR.StoneDark)
	end
end
for _, deg in { 35, 80, 145, 215, 280, 325 } do
	local cf = CFrame.new(A) * CFrame.Angles(0, math.rad(deg), 0) * CFrame.new(0, 0, 58)
	box(arena, "TorchBase", Vector3.new(5, 7, 5), cf, COLOR.StoneDark)
	box(arena, "TorchFire", Vector3.new(3, 4, 3), cf * CFrame.new(0, 7, 0), COLOR.Fire, true)
end
label(arena, "Arena", A + Vector3.new(0, 30, 0))

-- ===== PANGGUNG ARENA =====
-- Panggung bertingkat di tengah arena. NPC Kael berdiri di tingkat 1, di Workspace.NPCs (di luar MapBlockout)
local dais = group("ArenaDais")
local DAIS_FLOOR = 0.6 -- permukaan ArenaCenter
local DAIS_LOW = DAIS_FLOOR + 0.7
local DAIS_HIGH = DAIS_LOW + 1.2
local statueZ = A.Z - 5
disc(dais, "DaisTier1", A.X, A.Z, 12, DAIS_LOW, 1, COLOR.PlazaDark)
disc(dais, "DaisTier2", A.X, statueZ, 5.5, DAIS_HIGH, 1.5, COLOR.Stone)
-- Anak tangga lebar di sisi jembatan (+Z), setengah tinggi tingkat 1
box(dais, "DaisStep", Vector3.new(10, 0.5, 4), CFrame.new(A.X, DAIS_FLOOR - 0.15, A.Z + 12), COLOR.Plaza)

-- Patung sementara setinggi 12 stud, menghadap jembatan (+Z)
local statue = group("ArenaStatue")
local statueCF = CFrame.new(A.X, DAIS_HIGH, statueZ)
box(statue, "StatueBase", Vector3.new(6.5, 0.8, 5), statueCF, COLOR.StoneDark)
for _, side in { -1, 1 } do
	box(statue, "StatueLeg", Vector3.new(1.6, 2.8, 1.8), statueCF * CFrame.new(side * 1.1, 0.8, 0), COLOR.PlazaDark)
	box(statue, "StatueArm", Vector3.new(1.3, 3, 1.4), statueCF * CFrame.new(side * 2.55, 4, 0), COLOR.PlazaDark)
	box(statue, "StatueShoulder", Vector3.new(1.9, 0.9, 2), statueCF * CFrame.new(side * 2.55, 6.6, 0), COLOR.Gold)
end
box(statue, "StatueTorso", Vector3.new(3.8, 3.6, 2.4), statueCF * CFrame.new(0, 3.6, 0), COLOR.PlazaDark)
ball(statue, "StatueHead", (statueCF * CFrame.new(0, 9, 0)).Position, 4.2, COLOR.PlazaDark)
box(statue, "StatueHelmet", Vector3.new(4, 1, 4), statueCF * CFrame.new(0, 10, 0), COLOR.Gold)
box(statue, "StatueCrest", Vector3.new(0.7, 1.4, 4.2), statueCF * CFrame.new(0, 10.6, 0), COLOR.Gold)
-- Pedang tertancap di depan patung
box(statue, "StatueSword", Vector3.new(0.9, 4.4, 0.3), statueCF * CFrame.new(0, 0.8, 2), COLOR.Plaza)
box(statue, "StatueSwordGuard", Vector3.new(2.4, 0.4, 0.6), statueCF * CFrame.new(0, 5.2, 2), COLOR.Gold)
box(statue, "StatueSwordGrip", Vector3.new(0.4, 1.2, 0.4), statueCF * CFrame.new(0, 5.6, 2), COLOR.Wood)

-- ===== JEMBATAN ARENA =====
local bridge = group("Bridge")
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
for _, side in { -1, 1 } do
	local x = side * 11.25
	box(bridge, "BridgeCurb", Vector3.new(1.5, 1, bridgeLength), CFrame.new(x, BRIDGE_TOP, bridgeZ), COLOR.StoneDark)
	box(bridge, "BridgeRail", Vector3.new(0.8, 0.7, bridgeLength), CFrame.new(x, BRIDGE_TOP + 2.5, bridgeZ), COLOR.Wood)
	local spans = 6
	for i = 0, spans do
		local isEnd = i == 0 or i == spans
		-- Tiang ujung lebih besar: digeser ke luar supaya sisi dalamnya rata dengan pagar dan tidak menahan pemain
		local size = if isEnd then Vector3.new(3, 9, 3) else Vector3.new(1.5, 4.2, 1.5)
		local postX = if isEnd then side * 12 else x
		local postY = if isEnd then BRIDGE_TOP - 1 else BRIDGE_TOP
		local post = CFrame.new(postX, postY, bridgeStart - 1.5 - i * (bridgeLength - 3) / spans)
		box(bridge, "BridgePost", size, post, COLOR.StoneDark)
		if i % 2 == 0 then -- lentera di kedua ujung dan selang satu tiang
			local lantern = post * CFrame.new(0, size.Y, 0)
			box(bridge, "BridgeLantern", Vector3.new(1.2, 1.6, 1.2), lantern, COLOR.Fire, true)
			box(bridge, "BridgeLanternCap", Vector3.new(1.8, 0.5, 1.8), lantern * CFrame.new(0, 1.6, 0), COLOR.Gold)
		end
	end
end

-- ===== PORTAL (menghadap air mancur di plaza) =====
-- Gerbangnya adalah aset 3D di Workspace.Hub["Dungeon Portal"], di luar MapBlockout supaya tidak ikut terhapus.
-- Jika POS.Portal dipindah, pindahkan juga Model itu. Di sini hanya cahaya di dalam lengkungannya.
local portal = group("Portal")
local pcf = CFrame.lookAt(POS.Portal, POS.Plaza)
-- Jalan batu lurus dari tepi plaza (58 stud dari air mancur) sampai ke tengah bukaan gerbang
local roadStart = POS.Plaza + (POS.Portal - POS.Plaza).Unit * 58
strip(portal, "PortalRoad", roadStart.X, roadStart.Z, POS.Portal.X, POS.Portal.Z, 14, -0.5, 0.78, COLOR.PlazaDark)
local WARP_COLOR = Color3.fromRGB(70, 190, 240) -- senada dengan rune di pilar
-- Lebih lebar dari bukaan (10-13 x 21,4) supaya tepinya tertutup batu gerbang
local glow = box(portal, "PortalGlow", Vector3.new(13.4, 21.6, 1), pcf, COLOR.Magic, true)
glow.Color = WARP_COLOR
glow.Transparency = 0.4
glow.CanCollide = false
glow.CastShadow = false
glow:AddTag("DungeonPortal") -- dipakai src/client/DungeonPortal.luau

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
prompt.ObjectText = "Dungeon Portal"
prompt.MaxActivationDistance = 10
prompt.RequiresLineOfSight = false
prompt.Parent = promptPoint
label(portal, "Portal", POS.Portal + Vector3.new(0, 38, 0))

-- ===== KAVLING CADANGAN =====
-- Tanah kosong 36 x 36 untuk bangunan berikutnya: hanya garis tepi tipis dan patok, menghadap jalan ke plaza
local expansion = group("ExpansionPlot")
local LOT = 36
local lotCF = CFrame.lookAt(POS.Expansion, Vector3.new(-42, 0, -40))
for _, side in { -1, 1 } do
	local edge = side * (LOT / 2 - 0.3)
	box(expansion, "LotBorder", Vector3.new(LOT, 0.5, 0.6), lotCF * CFrame.new(0, -0.2, edge), COLOR.Path)
	box(expansion, "LotBorder", Vector3.new(0.6, 0.5, LOT - 1.2), lotCF * CFrame.new(edge, -0.2, 0), COLOR.Path)
	for _, sz in { -1, 1 } do
		box(expansion, "LotStake", Vector3.new(1, 2, 1), lotCF * CFrame.new(edge, 0, sz * (LOT / 2 - 0.3)), COLOR.Wood)
	end
end
label(expansion, "Kavling Cadangan", POS.Expansion + Vector3.new(0, 12, 0))

-- ===== TAMAN SEMENTARA =====
-- Mengisi kavling cadangan. Untuk membangun di sana, hapus seluruh bagian ini (semua objeknya ada di satu Model)
local garden = group("ExpansionPlotGarden")
local function gardenSpot(x, z) -- x ke arah kios Marrow, -z ke arah jalan plaza
	return lotCF * CFrame.new(x, 0, z)
end
-- Batu pijakan dari belakang kios Marrow ke tengah taman
local stoneFrom, stoneTo = Vector3.new(-125, 0, -55), gardenSpot(6.5, 0).Position
for i = 0, 11 do
	local p = stoneFrom:Lerp(stoneTo, i / 11)
	local offset = if i % 2 == 0 then 0.6 else -0.6
	disc(garden, "SteppingStone", p.X + offset, p.Z, 1.6, 0.2, 0.6, COLOR.PlazaDark)
end
disc(garden, "GardenCenter", POS.Expansion.X, POS.Expansion.Z, 5, 0.2, 0.6, COLOR.PlazaDark)
for _, t in { { -12.5, 12.5 }, { 12.5, 12.5 }, { -12.5, -12 } } do
	local p = gardenSpot(t[1], t[2]).Position
	disc(garden, "SmallTreeTrunk", p.X, p.Z, 0.7, 5, 5, COLOR.Wood)
	foliage(garden, "SmallTreeCrown", p + Vector3.new(0, 7.5, 0), 7.5, COLOR.Leaf)
end
for _, b in { { -6, 15 }, { 6, 15 }, { 14.5, -14 }, { -15, 5 } } do
	foliage(garden, "SmallBush", gardenSpot(b[1], b[2]).Position + Vector3.new(0, 0.8, 0), 3.6, COLOR.Bush)
end
for i, f in { { 0, 14.5 }, { 11, -9 }, { -14, -4 } } do
	local p = gardenSpot(f[1], f[2]).Position
	disc(garden, "FlowerBed", p.X, p.Z, 2.2, 0.3, 0.6, COLOR.Soil)
	local petal = ({ COLOR.PinkCloth, COLOR.Gold, COLOR.Egg })[i]
	for deg = 0, 288, 72 do
		local o = CFrame.Angles(0, math.rad(deg), 0) * Vector3.new(0, 0, 1.3)
		local flower = ball(garden, "Flower", p + o + Vector3.new(0, 0.9, 0), 1.1, petal)
		flower.CanCollide = false
		flower.CastShadow = false
	end
end
-- Bangku menghadap ke tengah taman
for _, cf in { gardenSpot(0, 8.5), gardenSpot(-8.5, 0) * CFrame.Angles(0, math.rad(-90), 0) } do
	for _, side in { -1, 1 } do
		box(garden, "BenchLeg", Vector3.new(0.5, 1.4, 1.8), cf * CFrame.new(side * 2.3, 0, 0), COLOR.Wood)
	end
	box(garden, "BenchSeat", Vector3.new(6, 0.4, 2), cf * CFrame.new(0, 1.4, 0), COLOR.Wood)
	box(garden, "BenchBack", Vector3.new(6, 1.6, 0.4), cf * CFrame.new(0, 1.8, 0.8), COLOR.Wood)
end
for _, l in { { 8, 7.5 }, { -8, -7.5 } } do
	local cf = gardenSpot(l[1], l[2])
	box(garden, "LanternPost", Vector3.new(0.6, 5.5, 0.6), cf, COLOR.Wood)
	local lamp = box(garden, "LanternLight", Vector3.new(1.1, 1.4, 1.1), cf * CFrame.new(0, 5.5, 0), COLOR.Fire, true)
	box(garden, "LanternCap", Vector3.new(1.7, 0.4, 1.7), cf * CFrame.new(0, 6.9, 0), COLOR.Gold)
	local light = Instance.new("PointLight")
	light.Color = COLOR.Fire
	light.Brightness = 0.7
	light.Range = 14
	light.Parent = lamp
end

-- ===== KIOS (dipakai kebun dan toko telur) =====
local function stall(parent, cf, width, depth, clothColor)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local post = cf * CFrame.new(sx * (width / 2 - 1), 0, sz * (depth / 2 - 1))
			box(parent, "StallPost", Vector3.new(1.2, 12, 1.2), post, COLOR.Wood)
		end
	end
	box(parent, "StallCounter", Vector3.new(width - 4, 3.2, 4), cf * CFrame.new(0, 0, depth / 2 - 3), COLOR.Wood)
	box(parent, "StallRoof", Vector3.new(width + 3, 1, depth + 3), cf * CFrame.new(0, 12, 0), clothColor)
end

-- ===== KEBUN =====
local farm = group("Farm")
local F = POS.Farm
-- 5 kolom x 3 baris = 15 petak, sama dengan Constants.MaxUnlockedPlots. Nomor urut dari barat laut, baris demi baris
for row = -1, 1 do
	for col = -2, 2 do
		local index = (row + 1) * 5 + col + 3
		local cf = CFrame.new(F.X + col * 18, -0.2, F.Z + row * 20)
		local plot = box(farm, "Plot_" .. index, Vector3.new(16, 1, 16), cf, COLOR.Soil)
		plot:SetAttribute("PlotIndex", index)
		plot:AddTag("GardenPlot") -- isi petak ditampilkan src/client/GardenPlots.luau
	end
end
local w, e, n, s = F.X - 48, F.X + 48, F.Z - 36, F.Z + 36
local gateX = -118 -- pintu selatan, sejajar jalan ke tumpukan jerami
fence(farm, w, n, w, s) -- barat
fence(farm, w, n, e, n) -- utara
fence(farm, e, n, e, F.Z - 20) -- timur, celah untuk jalan
fence(farm, e, F.Z + 2, e, s)
fence(farm, w, s, gateX - 10, s) -- selatan, celah untuk pintu
fence(farm, gateX + 10, s, e, s)
stall(farm, CFrame.new(POS.FarmStall), 28, 14, COLOR.GreenCloth)
for _, h in { { -140, 84 }, { -130, 92 }, { -131, 78 } } do
	box(farm, "HayBale", Vector3.new(8, 5, 5), CFrame.new(h[1], 0, h[2]) * CFrame.Angles(0, math.rad(30), 0), COLOR.Hay)
end
label(farm, "Kebun", F + Vector3.new(0, 18, 0))

-- ===== RUMAH PEMAIN =====
-- Kavling 42 x 32 untuk Workspace.Hub.BLD_SeedkeepersHouse (38 x 27,5), pintu menghadap utara (-Z) ke jalan dan kebun.
-- Modelnya hanya ada di Studio, di (HOUSE_X, 0.4, H.Z). Pusatnya digeser ke barat supaya tangganya segaris jalan di H.X.
local home = group("PlayerHome")
local H = POS.Home
local HOUSE_X = H.X - 2.7
box(home, "HomeLot", Vector3.new(42, 0.8, 32), CFrame.new(HOUSE_X, -0.4, H.Z), COLOR.Plaza)
box(home, "HomeDoorMark", Vector3.new(8, 0.2, 1.4), CFrame.new(H.X, 0.4, H.Z - 14.9), COLOR.Gold)
for _, sx in { -1, 1 } do
	for _, sz in { -1, 1 } do
		box(home, "HomeStake", Vector3.new(1, 3.2, 1), CFrame.new(HOUSE_X + sx * 20.3, 0, H.Z + sz * 15.3), COLOR.Wood)
	end
end
label(home, "Rumah", H + Vector3.new(0, 12, 0))

-- ===== TOKO TELUR =====
local shop = group("EggShop")
local E = POS.EggShop
stall(shop, CFrame.new(E), 30, 20, COLOR.PinkCloth)
for i, o in { { -28, -18 }, { 8, 26 }, { 32, 16 } } do
	disc(shop, "Nest", E.X + o[1], E.Z + o[2], 6, 1.5, 1.5, COLOR.Hay)
	ball(shop, "Egg_" .. i, Vector3.new(E.X + o[1], 4.5, E.Z + o[2]), 7, COLOR.Egg)
end
fence(shop, E.X - 38, E.Z - 10, E.X - 32, E.Z - 30)
fence(shop, E.X - 32, E.Z - 30, E.X - 10, E.Z - 34)
fence(shop, E.X + 30, E.Z - 20, E.X + 44, E.Z)
fence(shop, E.X + 44, E.Z, E.X + 42, E.Z + 26)
label(shop, "Toko Telur", E + Vector3.new(0, 24, 0))

-- ===== ALCHEMY SHOP DAN LINGKARAN SIHIR =====
local alchemy = group("AlchemyShop")
local T = POS.AlchemyShop
local tcf = CFrame.lookAt(T, POS.MagicCircle) -- pintu ke lingkaran sihir
box(alchemy, "ShopFloor", Vector3.new(36, 1, 36), tcf, COLOR.Plaza)
box(alchemy, "ShopBack", Vector3.new(30, 14, 1.5), tcf * CFrame.new(0, 1, 14), COLOR.PurpleCloth)
-- Panel krem di dinding belakang, supaya jubah ungu Vespera menonjol dari arah pintu
box(alchemy, "ShopPanel", Vector3.new(14, 11, 0.4), tcf * CFrame.new(0, 1, 13.05), COLOR.Plaza)
for _, side in { -1, 1 } do
	box(alchemy, "ShopSide", Vector3.new(1.5, 14, 30), tcf * CFrame.new(side * 15, 1, 0), COLOR.PurpleCloth)
	box(alchemy, "ShopFront", Vector3.new(9, 14, 1.5), tcf * CFrame.new(side * 11, 1, -14), COLOR.PurpleCloth)
end
for i = 0, 3 do
	local size = 38 - i * 10
	box(alchemy, "ShopRoof", Vector3.new(size, 4, size), tcf * CFrame.new(0, 15 + i * 4, 0), COLOR.PurpleCloth)
end
-- Lampu dinding: botol ramuan bercahaya, ungu di satu sisi dan biru toska di sisi lain. SpotLight mengarah ke Vespera
-- (ke dalam, menjauhi dinding dan pintu) dengan jangkauan lebih pendek dari lebar ruangan, jadi tidak bocor keluar
for _, side in { -1, 1 } do
	local sconce = tcf * CFrame.new(side * 14.25, 7, -8) -- di permukaan dalam dinding samping
	local glowColor = if side == -1 then COLOR.PotionViolet else COLOR.PotionTeal
	local fixture = {
		box(alchemy, "SconcePlate", Vector3.new(0.4, 2.6, 1.6), sconce * CFrame.new(-side * 0.2, -1.3, 0), COLOR.Gold),
		box(alchemy, "SconceArm", Vector3.new(1.4, 0.3, 0.4), sconce * CFrame.new(-side * 0.9, -0.6, 0), COLOR.Gold),
		box(alchemy, "SconceCup", Vector3.new(1.3, 0.3, 1.3), sconce * CFrame.new(-side * 1.6, -0.3, 0), COLOR.Gold),
		box(alchemy, "PotionNeck", Vector3.new(0.5, 0.7, 0.5), sconce * CFrame.new(-side * 1.6, 1.2, 0), glowColor, true),
		box(alchemy, "PotionCork", Vector3.new(0.6, 0.3, 0.6), sconce * CFrame.new(-side * 1.6, 1.9, 0), COLOR.Wood),
	}
	local bottle = ball(alchemy, "PotionBottle", (sconce * CFrame.new(-side * 1.6, 0.65, 0)).Position, 1.5, glowColor)
	bottle.Material = Enum.Material.Neon
	bottle.CFrame = CFrame.lookAt(bottle.Position, T + Vector3.new(0, 4.5, 0))
	table.insert(fixture, bottle)
	for _, p in fixture do
		p.CanCollide = false
		p.CastShadow = false
	end
	local light = Instance.new("SpotLight")
	light.Color = glowColor
	light.Brightness = 3
	light.Range = 22
	light.Angle = 100
	light.Face = Enum.NormalId.Front
	light.Parent = bottle
end
local M = POS.MagicCircle
disc(alchemy, "MagicFloor", M.X, M.Z, 16, 0.4, 1, COLOR.PlazaDark)
disc(alchemy, "MagicGlow", M.X, M.Z, 11, 0.5, 1, COLOR.Magic, true)
disc(alchemy, "MagicInner", M.X, M.Z, 9.5, 0.6, 1, COLOR.PlazaDark)
label(alchemy, "Alchemy Shop", T + Vector3.new(0, 40, 0))

-- ===== PAPAN PETUALANG =====
-- Pos Daily/Weekly Quest dan Event. Sisi depannya (-Z lokal) menghadap lingkaran sihir
local board = group("AdventurerBoard")
local B = POS.AdventurerBoard
local bcf = CFrame.lookAt(B, POS.MagicCircle)
box(board, "BoardFloor", Vector3.new(18, 0.9, 14), bcf * CFrame.new(0, -0.5, -4), COLOR.Plaza)
-- Tempat berdiri Toma (Workspace.NPCs.NPC_QuestMaster_Toma, di luar MapBlockout), 6 stud di depan papan
local npcSpot = bcf * CFrame.new(0, 0, -6)
disc(board, "QuestNpcSpot", npcSpot.X, npcSpot.Z, 2.5, 0.5, 0.5, COLOR.PlazaDark)
box(board, "BoardPanel", Vector3.new(13, 5.6, 0.6), bcf * CFrame.new(0, 2.8, 0), COLOR.Soil)
for _, y in { 2.3, 8.2 } do
	box(board, "BoardFrame", Vector3.new(13, 0.6, 0.9), bcf * CFrame.new(0, y, 0), COLOR.Wood)
end
for _, side in { -1, 1 } do
	box(board, "BoardPost", Vector3.new(1.5, 9.8, 1.5), bcf * CFrame.new(side * 7.2, 0, 0), COLOR.Wood)
	local roofCF = bcf * CFrame.new(0, 9.2, side * 1.15) * CFrame.Angles(math.rad(side * 30), 0, 0)
	box(board, "BoardRoof", Vector3.new(17, 0.5, 2.9), roofCF, COLOR.RoofClay)
	-- Lentera menggantung di depan tiang
	local hook = bcf * CFrame.new(side * 7.2, 7.6, -1.5)
	box(board, "LanternHook", Vector3.new(0.4, 0.4, 1.8), hook, COLOR.Wood)
	box(board, "LanternCap", Vector3.new(1.3, 0.3, 1.3), hook * CFrame.new(0, -0.3, -0.4), COLOR.Gold)
	local lamp = box(board, "LanternLight", Vector3.new(0.9, 1.2, 0.9), hook * CFrame.new(0, -1.5, -0.4), COLOR.Fire, true)
	local light = Instance.new("PointLight")
	light.Color = COLOR.Fire
	light.Brightness = 0.7
	light.Range = 12
	light.Parent = lamp
end
-- Kertas misi: {x, y alas, lebar, tinggi, miring (derajat), warna}
for _, n in {
	{ -5, 5.6, 1.9, 2.3, 4, COLOR.PaperYellow },
	{ -2.5, 5.8, 1.7, 2.1, -5, COLOR.PaperWhite },
	{ 0.1, 5.5, 2, 2.4, 2, COLOR.PaperBlue },
	{ 2.8, 5.8, 1.8, 2.1, -3, COLOR.PaperYellow },
	{ 5.1, 5.6, 1.7, 2.3, 5, COLOR.PaperWhite },
	{ -4.2, 3.2, 1.8, 2, -4, COLOR.PaperBlue },
	{ 4.2, 3.2, 1.9, 2, 3, COLOR.PaperYellow },
} do
	local cf = bcf * CFrame.new(n[1], n[2], -0.35) * CFrame.Angles(0, 0, math.rad(n[5]))
	local paper = box(board, "QuestPaper", Vector3.new(n[3], n[4], 0.1), cf, n[6])
	paper.CanCollide = false
	paper.CastShadow = false
end
label(board, "Papan Petualang", B + Vector3.new(0, 16, 0))

-- ===== POHON DAN SEMAK =====
local nature = group("Nature")
for _, t in {
	{ -150, -98 }, { -188, -8 }, { 72, -96 }, { 160, -84 },
	{ 183, -8 }, { 90, 16 }, { -62, 150 }, { 62, 150 },
} do
	disc(nature, "TreeTrunk", t[1], t[2], 1.8, 9, 9, COLOR.Wood)
	foliage(nature, "TreeCrown", Vector3.new(t[1], 15, t[2]), 16, COLOR.Leaf)
end
for _, b in {
	{ -26, -68 }, { 26, -68 }, { -26, 76 }, { 26, 76 }, { -70, 32 },
	{ -78, -108 }, { -28, 152 }, { 28, 152 }, { 87, 108 }, { 87, 124 }, { 118, 92 },
} do
	foliage(nature, "Bush", Vector3.new(b[1], 1.5, b[2]), 8, COLOR.Bush)
end

-- ===== SELESAI =====
map.WorldPivot = CFrame.new(0, 0, 0)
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
