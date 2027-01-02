-- Kamera sinematik untuk merekam shot di Roblox Studio. Hanya berjalan di client saat Play, dan tidak mengubah isi place:
-- tidak ada Part yang dipindah atau disimpan. UI, prompt, dan karakter disembunyikan selama shot, lalu dikembalikan.
--
-- Cara pakai: tekan Play, tempel seluruh isi file ini di Command Bar (sisi Client), lalu Enter.
--   K = putar atau hentikan    J / L = shot sebelumnya / berikutnya
-- Tempel dan jalankan sekali lagi untuk mencabutnya. Jangan simpan file ini di src/, karena akan ikut terkirim ke pemain.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")

assert(RunService:IsStudio() and RunService:IsRunning() and Players.LocalPlayer, "Jalankan saat Play, di sisi Client")
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- Menjalankan ulang skrip = mencabut yang lama
local CONTROL_NAME = "CinematicCamera"
local running = playerGui:FindFirstChild(CONTROL_NAME)
if running then
	running:Fire()
	print("[Cinematic] Dicabut")
	return
end

local HOLD = 1 -- detik diam di awal dan akhir, supaya mudah dipotong
local FIELD_OF_VIEW = 60

-- Path = titik kamera, Look = titik yang dilihat; keduanya dilalui dengan lengkung halus. Lamanya sama dengan shot list
-- di CINEMATIC.md. Objek utama selalu di tengah, supaya potongan 9:16 tetap aman.
local SHOTS = {
	{
		Name = "opening",
		Time = 5,
		Still = true, -- harus sama persis dengan frame Before
		Path = { Vector3.new(-170, 135, 60) },
		Look = { Vector3.new(130, -5, 34) },
	},
	{
		Name = "yggdrasil",
		Time = 2.5,
		Path = { Vector3.new(-34, 9, 92), Vector3.new(0, 13, 104), Vector3.new(32, 20, 104) },
		Look = { Vector3.new(0, 26, 0), Vector3.new(0, 36, 0), Vector3.new(0, 46, 0) },
	},
	{
		Name = "eggshop",
		Time = 2.5,
		Path = { Vector3.new(94, 11, -2), Vector3.new(108, 10, -3), Vector3.new(122, 12, -2) },
		Look = { Vector3.new(115, 21, -50), Vector3.new(115, 21, -50), Vector3.new(115, 22, -50) },
	},
	{
		Name = "garden",
		Time = 2.5,
		Path = { Vector3.new(50, 30, 10), Vector3.new(62, 25, 16), Vector3.new(74, 21, 22) },
		Look = { Vector3.new(130, 0, 42), Vector3.new(160, 0, 52), Vector3.new(190, 0, 62) },
	},
	{
		Name = "seedstore",
		Time = 2.5,
		Path = { Vector3.new(-118, 13, -12), Vector3.new(-118, 10, -34), Vector3.new(-118, 8, -54) },
		Look = { Vector3.new(-118, 9, -86), Vector3.new(-118, 9, -86), Vector3.new(-118, 9, -86) },
	},
	{
		Name = "arena",
		Time = 8,
		Path = { Vector3.new(0, 12, -98), Vector3.new(0, 10, -140), Vector3.new(0, 9, -170), Vector3.new(0, 9, -193) },
		Look = { Vector3.new(0, 20, -230), Vector3.new(0, 14, -230), Vector3.new(0, 12, -230), Vector3.new(0, 12, -230) },
	},
	{
		Name = "horizon",
		Time = 7,
		Path = { Vector3.new(60, 75, -120), Vector3.new(80, 105, -20), Vector3.new(105, 140, 100), Vector3.new(115, 160, 150) },
		Look = { Vector3.new(0, 20, -230), Vector3.new(0, 30, -260), Vector3.new(-5, 50, -330), Vector3.new(-10, 60, -360) },
	},
}

-- Catmull-Rom: melewati setiap titik tanpa patah
local function along(points, alpha)
	local last = #points
	if last == 1 then
		return points[1]
	end
	local scaled = math.clamp(alpha, 0, 1) * (last - 1)
	local i = math.min(math.floor(scaled) + 1, last - 1)
	local t = scaled - (i - 1)
	local p1, p2 = points[i], points[i + 1]
	local p0 = points[i - 1] or p1 * 2 - p2
	local p3 = points[i + 2] or p2 * 2 - p1
	return 0.5 * (p1 * 2 + (p2 - p0) * t + (p0 * 2 - p1 * 5 + p2 * 4 - p3) * t ^ 2 + (p1 * 3 - p0 - p2 * 3 + p3) * t ^ 3)
end

local function frameAt(shot, elapsed)
	local alpha = math.clamp(elapsed / shot.Time, 0, 1)
	alpha = TweenService:GetValue(alpha, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	return CFrame.lookAt(along(shot.Path, alpha), along(shot.Look, alpha))
end

local restore = nil -- fungsi pengembali selama shot berjalan
local CORE_GUIS = { Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Chat, Enum.CoreGuiType.Backpack, Enum.CoreGuiType.EmotesMenu }

local function setTopbar(visible)
	pcall(StarterGui.SetCore, StarterGui, "TopbarEnabled", visible)
end

local function hideCharacter(transparency)
	local character = player.Character
	for _, d in if character then character:GetDescendants() else {} do
		if d:IsA("BasePart") or d:IsA("Decal") then
			d.LocalTransparencyModifier = transparency
		end
	end
end

local function prepare()
	local camera = workspace.CurrentCamera
	local cameraType, fieldOfView = camera.CameraType, camera.FieldOfView
	local prompts = ProximityPromptService.Enabled
	local changed = {} -- {instance, properti}
	local function off(instance, property)
		if instance[property] then
			instance[property] = false
			table.insert(changed, { instance, property })
		end
	end
	for _, gui in playerGui:GetChildren() do
		if gui:IsA("LayerCollector") then
			off(gui, "Enabled")
		end
	end
	for _, d in if player.Character then player.Character:GetDescendants() else {} do
		if d:IsA("BillboardGui") then
			off(d, "Enabled") -- title di atas kepala
		elseif d:IsA("ForceField") then
			off(d, "Visible")
		end
	end
	local core = {}
	for _, kind in CORE_GUIS do
		core[kind] = StarterGui:GetCoreGuiEnabled(kind)
		StarterGui:SetCoreGuiEnabled(kind, false)
	end
	setTopbar(false)
	ProximityPromptService.Enabled = false
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = FIELD_OF_VIEW
	return function()
		camera.CameraType = cameraType
		camera.FieldOfView = fieldOfView
		ProximityPromptService.Enabled = prompts
		for kind, enabled in core do
			StarterGui:SetCoreGuiEnabled(kind, enabled)
		end
		setTopbar(true)
		for _, item in changed do
			if item[1].Parent then
				item[1][item[2]] = true
			end
		end
		hideCharacter(0)
	end
end

local STEP_NAME = "CinematicCameraStep"
local function stop()
	if restore then
		RunService:UnbindFromRenderStep(STEP_NAME)
		local undo = restore
		restore = nil
		undo()
	end
end

local function play(shot)
	stop()
	restore = prepare()
	local started = os.clock()
	RunService:BindToRenderStep(STEP_NAME, Enum.RenderPriority.Last.Value, function()
		local elapsed = os.clock() - started - HOLD
		local camera = workspace.CurrentCamera
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = frameAt(shot, elapsed)
		camera.Focus = CFrame.new(along(shot.Look, 0))
		hideCharacter(1)
		if elapsed > shot.Time + HOLD then
			stop()
			print("[Cinematic] Selesai: " .. shot.Name)
		end
	end)
end

local control = Instance.new("BindableEvent") -- dipakai untuk mencabut skrip
control.Name = CONTROL_NAME
control.Parent = playerGui

local selected = 1
local function announce()
	local shot = SHOTS[selected]
	print(string.format("[Cinematic] Shot %d/%d: %s (%g detik). K = putar", selected, #SHOTS, shot.Name, shot.Time))
end

local context = Instance.new("InputContext")
context.Name = "CinematicInput"
context.Parent = control
local function bind(name, key, callback)
	local action = Instance.new("InputAction")
	action.Name = name
	action.Type = Enum.InputActionType.Bool
	local binding = Instance.new("InputBinding")
	binding.KeyCode = key
	binding.Parent = action
	action.Parent = context
	action.Pressed:Connect(callback)
end
bind("Toggle", Enum.KeyCode.K, function()
	if restore then
		stop()
		print("[Cinematic] Dihentikan")
	else
		play(SHOTS[selected])
	end
end)
bind("Previous", Enum.KeyCode.J, function()
	selected = (selected - 2) % #SHOTS + 1
	announce()
end)
bind("Next", Enum.KeyCode.L, function()
	selected = selected % #SHOTS + 1
	announce()
end)

control.Event:Once(function()
	stop()
	control:Destroy()
end)
announce()
