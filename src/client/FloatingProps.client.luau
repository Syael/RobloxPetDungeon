--!strict
-- FloatingProps: gerak naik-turun halus untuk MeshPart bertag "FloatingProp" (sarang telur di atas Egg Shop). Hanya tampilan
-- di client; waktunya dari server, jadi semua pemain melihat posisi yang sama. Mati jika Reduced Motion aktif di Roblox.

local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")

local TAG = "FloatingProp"
local MAX_DISTANCE = 400 -- stud dari kamera; lebih jauh dari ini gerakannya tidak terlihat

local baseCFrames: { [BasePart]: CFrame } = {}

local function add(instance: Instance)
	if instance:IsA("BasePart") and not baseCFrames[instance] then
		baseCFrames[instance] = instance.CFrame
	end
end

local function remove(instance: Instance)
	local part = instance :: BasePart
	local base = baseCFrames[part]
	if base then
		baseCFrames[part] = nil
		part.CFrame = base -- instance yang sama bisa kembali lewat streaming
	end
end

CollectionService:GetInstanceAddedSignal(TAG):Connect(add)
CollectionService:GetInstanceRemovedSignal(TAG):Connect(remove)
for _, instance in CollectionService:GetTagged(TAG) do
	add(instance)
end

RunService.PreRender:Connect(function()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local now = workspace:GetServerTimeNow()
	for part, base in baseCFrames do
		if (camera.CFrame.Position - base.Position).Magnitude > MAX_DISTANCE then
			continue
		end
		local offset = 0
		if not GuiService.ReducedMotionEnabled then
			local height = part:GetAttribute("FloatHeight") :: number? or 0.5
			local period = part:GetAttribute("FloatPeriod") :: number? or 5
			offset = math.sin(now % period / period * 2 * math.pi) * height
		end
		part.CFrame = base + Vector3.new(0, offset, 0)
	end
end)
