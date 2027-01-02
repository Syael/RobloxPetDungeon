--!strict
-- Proximity: memeriksa dari server apakah pemain berada di dekat NPC atau Part tertentu.
-- Hasilnya false jika karakter mati atau benda yang dicari tidak ada.

local CollectionService = game:GetService("CollectionService")

local NPC_FOLDER = "NPCs"

local Proximity = {}

-- HumanoidRootPart pemain yang masih hidup.
function Proximity.GetRoot(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return nil
	end
	return humanoid.RootPart
end

-- npcName: nama Model di Workspace.NPCs.
function Proximity.IsNearNpc(player: Player, npcName: string, range: number): boolean
	local root = Proximity.GetRoot(player)
	local folder = workspace:FindFirstChild(NPC_FOLDER)
	local npc = folder and folder:FindFirstChild(npcName)
	if not root or not npc or not npc:IsA("Model") then
		return false
	end
	return (npc:GetPivot().Position - root.Position).Magnitude <= range
end

-- Jarak dihitung ke titik terdekat pada Part, bukan ke pusatnya. filter (opsional) memilih Part mana yang dihitung.
function Proximity.IsNearTagged(player: Player, tag: string, range: number, filter: ((part: BasePart) -> boolean)?): boolean
	local root = Proximity.GetRoot(player)
	if not root then
		return false
	end
	for _, part in CollectionService:GetTagged(tag) do
		if part:IsA("BasePart") and part:IsDescendantOf(workspace) and (not filter or filter(part)) then
			local offset = part.CFrame:PointToObjectSpace(root.Position)
			local half = part.Size / 2
			local nearest = offset:Min(half):Max(-half)
			if (offset - nearest).Magnitude <= range then
				return true
			end
		end
	end
	return false
end

return table.freeze(Proximity)
