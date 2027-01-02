--!strict
-- AmbientFx: partikel lingkungan ringan (daun jatuh dan kabut muara) untuk Part bertag "AmbientFx" dari BuildLayout.luau.
-- Hanya tampilan di client. Partikel menyala jika kamera cukup dekat, dan mati saat Reduced Motion aktif di Roblox.

local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")

local TAG = "AmbientFx"
local CHECK_INTERVAL = 0.5 -- detik

local function leaves(): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(Color3.fromRGB(226, 142, 66), Color3.fromRGB(190, 92, 50))
	emitter.EmissionDirection = Enum.NormalId.Bottom
	emitter.Lifetime = NumberRange.new(7, 9)
	emitter.Rate = 3
	emitter.Size = NumberSequence.new(0.5, 0.3)
	emitter.Speed = NumberRange.new(2, 2.6)
	emitter.SpreadAngle = Vector2.new(14, 14)
	return emitter
end

local function mist(): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = "rbxasset://textures/particles/smoke_main.dds"
	emitter.Color = ColorSequence.new(Color3.fromRGB(226, 236, 236))
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.Lifetime = NumberRange.new(8, 11)
	emitter.Rate = 1
	emitter.RotSpeed = NumberRange.new(-6, 6)
	emitter.Size = NumberSequence.new(22, 34)
	emitter.Speed = NumberRange.new(0.5, 1)
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.4, 0.82),
		NumberSequenceKeypoint.new(1, 1),
	})
	return emitter
end

local BUILDERS: { [string]: () -> ParticleEmitter } = { Leaves = leaves, Mist = mist }
local emitters: { [BasePart]: ParticleEmitter } = {}

local function add(instance: Instance)
	local build = BUILDERS[tostring(instance:GetAttribute("AmbientKind"))]
	if not build or not instance:IsA("BasePart") or emitters[instance] then
		return
	end
	local emitter = build()
	emitter.Name = "Ambient"
	emitter.Enabled = false
	emitter.Parent = instance
	emitters[instance] = emitter
end

local function remove(instance: Instance)
	local part = instance :: BasePart
	local emitter = emitters[part]
	if emitter then
		emitters[part] = nil
		emitter:Destroy()
	end
end

CollectionService:GetInstanceAddedSignal(TAG):Connect(add)
CollectionService:GetInstanceRemovedSignal(TAG):Connect(remove)
for _, instance in CollectionService:GetTagged(TAG) do
	add(instance)
end

while true do
	local camera = workspace.CurrentCamera
	if camera then
		for part, emitter in emitters do
			local range = part:GetAttribute("AmbientDistance") :: number? or 120
			local near = (camera.CFrame.Position - part.Position).Magnitude <= range
			emitter.Enabled = near and not GuiService.ReducedMotionEnabled
		end
	end
	task.wait(CHECK_INTERVAL)
end
