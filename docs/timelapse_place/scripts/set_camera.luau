-- Tempel di Command Bar Roblox Studio (mode Edit), lalu ambil tangkapan layar. Ganti SHOT sesuai nama folder di frames/.
-- Hanya menggerakkan kamera; tidak mengubah isi place.
local SHOT = "aerial"

-- {posisi kamera, titik yang dilihat, FOV (bawaan 70)}
local SHOTS = {
	aerial = { Vector3.new(230, 130, 290), Vector3.new(0, 0, -40) },
	gate = { Vector3.new(0, 12, 172), Vector3.new(0, 26, 0) },
	eggshop = { Vector3.new(100, 14, 8), Vector3.new(118, 18, -50) },
	arena = { Vector3.new(0, 14, -172), Vector3.new(0, 10, -238) },
	garden = { Vector3.new(52, 40, 14), Vector3.new(126, 0, 41) },
	opening = { Vector3.new(-170, 135, 60), Vector3.new(130, -5, 34), 60 }, -- sama dengan cinematic_camera.luau
	farm = { Vector3.new(-175, 16, 130), Vector3.new(-95, 2, 105) },
}

local shot = assert(SHOTS[SHOT], "Shot tidak dikenal: " .. SHOT)
local camera = workspace.CurrentCamera
camera.FieldOfView = shot[3] or 70
camera.CFrame = CFrame.lookAt(shot[1], shot[2])
camera.Focus = CFrame.new(shot[2])
print("[Timelapse] Kamera di " .. SHOT)
