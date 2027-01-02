--!strict
-- CharacterHeightService: menyamakan tinggi semua karakter R15, supaya proporsinya sesuai dengan map dan NPC.
-- Model:ScaleTo mengubah badan, aksesori, sendi, dan HipHeight sekaligus, jadi bentuk avatar tetap sama.

local Players = game:GetService("Players")

local TARGET_HEIGHT = 5.5 -- stud, dari telapak kaki sampai puncak kepala (tanpa rambut dan topi)
local TOLERANCE = 0.01 -- selisih relatif yang dibiarkan
local SETTLE_TIME = 3 -- detik; Roblox masih menyusun dan menskalakan rig sesaat setelah karakter muncul
local CHECK_INTERVAL = 0.1

-- Jarak vertikal antara dua attachment di part yang sama; nil jika rig belum lengkap.
local function getSpan(character: Model, partName: string, lower: string, upper: string): number?
	local part = character:FindFirstChild(partName)
	local a = part and part:FindFirstChild(lower)
	local b = part and part:FindFirstChild(upper)
	if a and b and a:IsA("Attachment") and b:IsA("Attachment") then
		return b.Position.Y - a.Position.Y
	end
	return nil
end

-- Dihitung dari ukuran rig, bukan posisi part, supaya animasi yang sedang berjalan tidak memengaruhi hasilnya.
local function getHeight(character: Model): number?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	local head = character:FindFirstChild("Head")
	if not humanoid or humanoid.RigType ~= Enum.HumanoidRigType.R15 then
		return nil
	elseif not root or not root:IsA("BasePart") or not head or not head:IsA("BasePart") then
		return nil
	end
	local hip = root:FindFirstChild("RootRigAttachment")
	local neck = head:FindFirstChild("NeckRigAttachment")
	local lowerTorso = getSpan(character, "LowerTorso", "RootRigAttachment", "WaistRigAttachment")
	local upperTorso = getSpan(character, "UpperTorso", "WaistRigAttachment", "NeckRigAttachment")
	if not hip or not hip:IsA("Attachment") or not neck or not neck:IsA("Attachment") then
		return nil
	elseif not lowerTorso or not upperTorso then
		return nil
	end
	local feetToHip = humanoid.HipHeight + root.Size.Y / 2 + hip.Position.Y
	return feetToHip + lowerTorso + upperTorso + head.Size.Y / 2 - neck.Position.Y
end

-- ScaleTo juga mengubah kecepatan jalan dan lompatan; nilainya dikembalikan supaya sama untuk semua ukuran avatar
-- dan bonus Royal Keeper Pass tidak hilang.
local function scaleBody(character: Model, scale: number)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	local walkSpeed, jumpHeight, jumpPower = humanoid.WalkSpeed, humanoid.JumpHeight, humanoid.JumpPower
	character:ScaleTo(scale)
	humanoid.WalkSpeed = walkSpeed
	humanoid.JumpHeight = jumpHeight
	humanoid.JumpPower = jumpPower
end

local function fitHeight(character: Model)
	local deadline = os.clock() + SETTLE_TIME
	repeat
		if character:IsDescendantOf(workspace) then
			local height = getHeight(character)
			if height and height > 0 and math.abs(height / TARGET_HEIGHT - 1) > TOLERANCE then
				scaleBody(character, character:GetScale() * TARGET_HEIGHT / height)
			end
		end
		task.wait(CHECK_INTERVAL)
	until os.clock() >= deadline
end

local function onPlayerAdded(player: Player)
	-- CharacterAdded juga berlaku untuk respawn. Avatar yang lambat dimuat diperiksa lagi setelah lengkap.
	player.CharacterAdded:Connect(fitHeight)
	player.CharacterAppearanceLoaded:Connect(fitHeight)
	if player.Character then
		fitHeight(player.Character)
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end
