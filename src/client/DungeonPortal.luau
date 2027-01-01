--!strict
-- DungeonPortal: satu-satunya jalan masuk ke panel Dungeon, lewat prompt di depan gerbang atau berjalan menembus cahayanya.
-- Cahaya gerbang (PortalGlow) dan prompt-nya dibuat BuildLayout.luau. Server tetap memeriksa syarat masuk.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")

local PORTAL_TAG = "DungeonPortal"
local CHECK_INTERVAL = 0.1
local TRIGGER_DEPTH = 4 -- stud; cukup tebal supaya pemain yang berjalan tidak lolos di antara dua pemeriksaan
local COOLDOWN = 3 -- detik antara dua pemicu saat berjalan menembus cahaya

local player = Players.LocalPlayer

-- Part bisa keluar-masuk lewat streaming, jadi dicari lewat tag setiap kali.
local function isInsidePortal(): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return false
	end
	for _, portal in CollectionService:GetTagged(PORTAL_TAG) do
		if portal:IsA("BasePart") then
			local offset = portal.CFrame:PointToObjectSpace(root.Position)
			local half = portal.Size / 2
			if
				math.abs(offset.X) <= half.X
				and math.abs(offset.Y) <= half.Y
				and math.abs(offset.Z) <= TRIGGER_DEPTH / 2
			then
				return true
			end
		end
	end
	return false
end

local DungeonPortal = {}

function DungeonPortal.Start(openDungeon: () -> ())
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		local portal = prompt:FindFirstAncestorWhichIsA("BasePart")
		if portal and portal:HasTag(PORTAL_TAG) then
			openDungeon()
		end
	end)
	task.spawn(function()
		local wasInside = false
		local readyAt = 0
		while true do
			task.wait(CHECK_INTERVAL)
			-- Hanya saat melangkah masuk, supaya panel tidak terbuka lagi selama pemain diam di dalam cahaya.
			local isInside = isInsidePortal()
			if isInside and not wasInside and os.clock() >= readyAt then
				readyAt = os.clock() + COOLDOWN
				openDungeon()
			end
			wasInside = isInside
		end
	end)
end

return table.freeze(DungeonPortal)
