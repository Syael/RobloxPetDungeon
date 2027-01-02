--!strict
-- WorldMapUI: peta dunia. Dibuka lewat tombol "Map [M]" atau tombol M; klik lokasi untuk teleport.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local AreaCatalog = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("AreaCatalog"))
local UI = script.Parent:WaitForChild("UI")
local Kit = require(UI.Kit)
local Theme = require(UI.Theme)
local Toast = require(UI.Toast)
local Window = require(UI.Window)

type Location = {
	Name: string,
	X: number, -- pusat zona di peta
	Z: number,
	Landing: Vector2, -- titik teleport (X, Z); harus bebas dari tembok dan benda
	Face: Vector2?, -- titik (X, Z) yang dihadapi setelah teleport
	Size: Vector2, -- studs, sumbu X dan Z
	Round: boolean,
	Color: Color3,
}

-- Ganti ID_GAMBAR_MU dengan angka Asset ID. Selama belum berupa angka, latar polos yang dipakai.
local MAP_IMAGE = "rbxassetid://ID_GAMBAR_MU"

-- Rentang dunia yang digambar. Gambar peta sebaiknya berasio sama, 420 x 520 (misalnya 840 x 1040 piksel).
local MIN_X, MAX_X = -210, 210
local MIN_Z, MAX_Z = -315, 205

-- Koordinat mengikuti BuildLayout.luau; sesuaikan jika area di sana dipindah.
local LOCATIONS: { Location } = {
	{
		Name = "Town Plaza",
		X = 0,
		Z = 0,
		Landing = Vector2.new(0, 50),
		Size = Vector2.new(125, 125),
		Round = true,
		Color = Theme.Gold,
	},
	{
		Name = "Garden & Marrow [Seed Store]",
		X = -130,
		Z = 2,
		Landing = Vector2.new(-125, -21.5), -- di antara meja Seed Store dan pagar kebun
		Size = Vector2.new(96, 108),
		Round = false,
		Color = Theme.Sage,
	},
	{
		Name = "Home",
		X = -92,
		Z = 116,
		Landing = Vector2.new(-92, 96),
		Size = Vector2.new(40, 40),
		Round = false,
		Color = Theme.Card,
	},
	{
		Name = "Pipo [Egg & Gacha Keeper]",
		X = 118,
		Z = -54,
		Landing = Vector2.new(115, -38.6), -- di teras Egg Shop, tepat di depan pintu
		Face = Vector2.new(115, -43), -- Pipo
		Size = Vector2.new(82, 60),
		Round = false,
		Color = Theme.Clay,
	},
	{
		Name = "Alchemy Shop",
		X = 45,
		Z = 116,
		Landing = Vector2.new(52, 116), -- di teras Alchemy Shop, tepat di depan pintu
		Face = Vector2.new(62, 116), -- Vespera
		Size = Vector2.new(74, 40),
		Round = false,
		Color = Color3.fromRGB(184, 170, 226),
	},
	{
		Name = "Adventurer Board",
		X = -30,
		Z = 116,
		Landing = Vector2.new(-16, 116),
		Face = Vector2.new(-24, 116), -- Toma
		Size = Vector2.new(68, 40),
		Round = false,
		Color = Color3.fromRGB(226, 178, 128),
	},
	{
		Name = "Dungeon Gate",
		X = 0,
		Z = 176,
		Landing = Vector2.new(0, 164.6),
		Face = Vector2.new(0, 176),
		Size = Vector2.new(50, 36),
		Round = false,
		Color = Color3.fromRGB(140, 200, 226),
	},
	{
		Name = "Arena",
		X = 0,
		Z = -230,
		Landing = Vector2.new(0, -206), -- di depan panggung, bukan di atasnya
		Size = Vector2.new(150, 150),
		Round = true,
		Color = Color3.fromRGB(176, 172, 196),
	},
}

local WINDOW_SIZE = Vector2.new(720, 540)
local GAP = 12
local MIN_LIST_WIDTH = 150 -- piksel; di bawah ini daftar tombol disembunyikan
local MIN_LABEL_HEIGHT = 380 -- piksel; peta yang lebih pendek hanya menampilkan bentuk, tanpa teks
local BUTTON_SIZE = Vector2.new(96, 36)
local TOPBAR_MIN_WIDTH = 640 -- piksel; cukup untuk saldo di tengah dan tombol peta di kanan

-- Tanah dicari dari ketinggian rendah, supaya pemain tidak mendarat di atap atau gapura.
local GROUND_RAY_TOP = 10
local GROUND_RAY_LENGTH = 60

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- Posisi dunia menjadi skala 0-1 di peta. Atas peta adalah -Z.
local function toMapPosition(x: number, z: number): UDim2
	return UDim2.fromScale(
		math.clamp((x - MIN_X) / (MAX_X - MIN_X), 0, 1),
		math.clamp((z - MIN_Z) / (MAX_Z - MIN_Z), 0, 1)
	)
end

-- Memindahkan kamera bersama karakter. Di ponsel, kamera bawaan (mode Follow) membandingkan posisi karakter dengan
-- posisi kamera di frame sebelumnya, jadi teleport jauh memutarnya sampai sekitar 60 derajat. Scriptable sesaat
-- menghapus posisi lama itu.
local function moveCamera(camera: Camera, target: CFrame)
	local isCustom = camera.CameraType == Enum.CameraType.Custom
	if isCustom then
		camera.CameraType = Enum.CameraType.Scriptable
	end
	camera.CFrame = target
	if isCustom then
		task.spawn(function()
			-- Dua frame, supaya skrip kamera sempat menerima perubahan CameraType.
			RunService.PreRender:Wait()
			RunService.PreRender:Wait()
			camera.CFrame = target
			camera.CameraType = Enum.CameraType.Custom
		end)
	end
end

local function teleportTo(location: Location): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = humanoid and humanoid.RootPart
	if not character or not humanoid or not root or humanoid.Health <= 0 then
		return false
	end
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { character }
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	local origin = Vector3.new(location.Landing.X, GROUND_RAY_TOP, location.Landing.Y)
	local hit = workspace:Raycast(origin, Vector3.new(0, -GROUND_RAY_LENGTH, 0), params)
	local groundY = if hit then hit.Position.Y else 0
	local height = humanoid.HipHeight + root.Size.Y / 2 + 0.5
	local position = Vector3.new(location.Landing.X, groundY + height, location.Landing.Y)
	local _, yaw = root.CFrame:ToOrientation()
	local target = CFrame.new(position) * CFrame.Angles(0, yaw, 0)
	local face = location.Face
	if face then
		target = CFrame.lookAt(position, Vector3.new(face.X, position.Y, face.Y))
	end

	local displacement = position - root.Position
	humanoid.Sit = false
	root.AssemblyLinearVelocity = Vector3.zero
	character:PivotTo(target)
	local camera = workspace.CurrentCamera
	if camera then
		-- Tanpa Face, arah pandang pemain dipertahankan.
		moveCamera(
			camera,
			if face
				then CFrame.lookAt((target * CFrame.new(0, 6, 14)).Position, position)
				else camera.CFrame + displacement
		)
	end
	return true
end

local function createScreen(name: string, displayOrder: number, insets: Enum.ScreenInsets): ScreenGui
	return Kit.Create("ScreenGui", {
		Name = name,
		DisplayOrder = displayOrder,
		Parent = playerGui,
		ResetOnSpawn = false,
		ScreenInsets = insets,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
end

local screen = createScreen("WorldMap", 2, Enum.ScreenInsets.CoreUISafeInsets)
local buttonScreen = createScreen("WorldMapButton", 1, Enum.ScreenInsets.CoreUISafeInsets)
local topbarScreen = createScreen("WorldMapTopbar", 1, Enum.ScreenInsets.TopbarSafeInsets)

local canvas: Frame = Kit.Create("Frame", {
	Name = "Canvas",
	BackgroundColor3 = Color3.fromRGB(206, 226, 188),
	BorderSizePixel = 0,
}, { Kit.Corner(10), Kit.Stroke(Theme.WoodDark, 1.5) })

if string.match(MAP_IMAGE, "^rbxassetid://%d+$") then
	Kit.Create("ImageLabel", {
		Name = "MapImage",
		BackgroundTransparency = 1,
		Image = MAP_IMAGE,
		Parent = canvas,
		ScaleType = Enum.ScaleType.Stretch,
		Size = UDim2.fromScale(1, 1),
	}, { Kit.Corner(10) })
end

local playerDot: Frame = Kit.Create("Frame", {
	Name = "PlayerDot",
	AnchorPoint = Vector2.new(0.5, 0.5),
	BackgroundColor3 = Color3.fromRGB(230, 50, 50),
	BorderSizePixel = 0,
	Parent = canvas,
	Size = UDim2.fromOffset(12, 12),
	Visible = false,
	ZIndex = 4,
}, { Kit.Corner(6), Kit.Stroke(Color3.new(1, 1, 1), 2) })

local function updatePlayerDot()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		playerDot.Position = toMapPosition(root.Position.X, root.Position.Z)
		playerDot.Visible = true
	else
		playerDot.Visible = false
	end
end

local renderConnection: RBXScriptConnection? = nil

local function stopTracking()
	if renderConnection then
		renderConnection:Disconnect()
		renderConnection = nil
	end
end

local window: Window.Window
window = Window.Create(screen, "World Map", function()
	stopTracking()
	updatePlayerDot()
	renderConnection = RunService.RenderStepped:Connect(function()
		-- Panel juga bisa ditutup oleh tombol X atau panel lain, jadi pelacakan berhenti sendiri di sini.
		if window.IsOpen() then
			updatePlayerDot()
		else
			stopTracking()
		end
	end)
end)

local panel = window.Body.Parent :: Frame
local sizeLimit = panel:FindFirstChildOfClass("UISizeConstraint")
if sizeLimit then
	sizeLimit.MaxSize = WINDOW_SIZE
end
canvas.Parent = window.Body

local list: Frame = Kit.Create("Frame", {
	Name = "Locations",
	BackgroundTransparency = 1,
	Parent = window.Body,
}, { Kit.List(6) })

local function travel(location: Location)
	-- Peta hanya berisi Hub. Dari area lain, pemain kembali lewat server (AreaTransition).
	local areaId = player:GetAttribute(AreaCatalog.PlayerAttribute)
	if areaId ~= nil and areaId ~= AreaCatalog.HubId then
		Toast.Error("Return to the Hub first.")
		return
	end
	if teleportTo(location) then
		window.Close()
	end
end

local labels: { TextButton } = {}
for index, location in LOCATIONS do
	local position = toMapPosition(location.X, location.Z)
	local function onActivated()
		travel(location)
	end

	local zone: TextButton = Kit.Create("TextButton", {
		Name = location.Name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = location.Color,
		BackgroundTransparency = 0.25,
		BorderSizePixel = 0,
		Parent = canvas,
		Position = position,
		Size = UDim2.fromScale(location.Size.X / (MAX_X - MIN_X), location.Size.Y / (MAX_Z - MIN_Z)),
		Text = "",
		ZIndex = 2,
	}, {
		Kit.Create("UICorner", { CornerRadius = if location.Round then UDim.new(0.5, 0) else UDim.new(0, 6) }),
		Kit.Stroke(Theme.WoodDark, 1),
	})
	zone.Activated:Connect(onActivated)

	local label: TextButton = Kit.Create("TextButton", {
		Name = `{location.Name} Label`,
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		FontFace = Theme.Bold,
		Parent = canvas,
		Position = position,
		Selectable = false, -- gamepad cukup memilih zonanya
		Size = UDim2.fromOffset(62, 44),
		Text = location.Name,
		TextColor3 = Theme.Text,
		TextSize = 12,
		TextStrokeColor3 = Theme.Card,
		TextStrokeTransparency = 0.3,
		TextWrapped = true,
		ZIndex = 3,
	})
	label.Activated:Connect(onActivated)
	labels[index] = label

	Kit.Button(location.Name, location.Color, {
		LayoutOrder = index,
		Parent = list,
		Size = UDim2.new(1, 0, 1 / #LOCATIONS, -6),
		TextSize = 15,
	}, onActivated)
end

-- Peta menjaga rasio dunia. Sisa lebar dipakai daftar tombol, atau peta di tengah jika tidak cukup.
local function layoutBody()
	local size = window.Body.AbsoluteSize
	local ratio = (MAX_X - MIN_X) / (MAX_Z - MIN_Z)
	local height = math.max(math.min(size.Y, size.X / ratio), 0)
	local width = height * ratio
	local listWidth = size.X - width - GAP
	local showList = listWidth >= MIN_LIST_WIDTH

	canvas.Size = UDim2.fromOffset(width, height)
	canvas.Position = UDim2.fromOffset(if showList then 0 else (size.X - width) / 2, (size.Y - height) / 2)
	list.Position = UDim2.fromOffset(width + GAP, 0)
	list.Size = UDim2.new(0, math.max(listWidth, 0), 1, 0)
	list.Visible = showList
	for _, label in labels do
		label.Visible = not showList or height >= MIN_LABEL_HEIGHT
	end
end
window.Body:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutBody)
layoutBody()

local toggleButton = Kit.Button("Map [M]", Theme.Panel, {
	Name = "MapToggle",
	AnchorPoint = Vector2.new(1, 0),
	Size = UDim2.fromOffset(BUTTON_SIZE.X, BUTTON_SIZE.Y),
}, window.Toggle)

-- Di layar lebar tombol berada di bar atas, karena daftar pemain bawaan menutupi pojok kanan di bawahnya.
local function layoutButton()
	if topbarScreen.AbsoluteSize.X >= TOPBAR_MIN_WIDTH then
		toggleButton.Instance.Position = UDim2.new(1, -8, 0.5, -BUTTON_SIZE.Y / 2)
		toggleButton.Instance.Parent = topbarScreen
	else
		toggleButton.Instance.Position = UDim2.new(1, -10, 0, 8)
		toggleButton.Instance.Parent = buttonScreen
	end
end
topbarScreen:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutButton)
layoutButton()

local toggleAction: InputAction = Kit.Create("InputAction", {
	Name = "ToggleMap",
	Type = Enum.InputActionType.Bool,
}, { Kit.Create("InputBinding", { Name = "Keyboard", KeyCode = Enum.KeyCode.M }) })
Kit.Create("InputContext", { Name = "WorldMapContext", Parent = script }, { toggleAction })

toggleAction.Pressed:Connect(function()
	if not UserInputService:GetFocusedTextBox() then
		window.Toggle()
	end
end)
