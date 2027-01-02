--!strict
-- HomeModels: memeriksa prefab rumah dan menukar Model di kavling pemain. Satu server = satu pemain, jadi hanya ada satu
-- rumah. Rumah pengganti dipasang di pivot rumah tier 1, jadi kavling, titik teleport, dan NPC tidak ikut berubah.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local HomeCatalog = require(ReplicatedStorage.Configs.HomeCatalog)
local Proximity = require(ServerScriptService.Modules.Proximity)

local SOCKETS = { "AuraOrigin", "HeadSocket", "BackSocket", "WeaponSocket" }
local OCCUPIED_MARGIN = 2 -- stud di luar MaxHalfWidth dan MaxHalfDepth
local TOLERANCE = 0.1

local plots = workspace:FindFirstChild("PlayerPlots")
local baseModel = plots and plots:FindFirstChild(HomeCatalog.Homes[1].PrefabName) :: Model?
local basePivot = if baseModel then baseModel:GetPivot() else CFrame.identity

local shownTier = 1
local shownModel: Model? = baseModel

local HomeModels = {}

-- nil jika Model memenuhi standar aset dan muat di kavling, atau masalah pertama yang ditemukan.
function HomeModels.GetProblem(model: Model): string?
	local root, hit = model:FindFirstChild("RootAnchor"), model:FindFirstChild("HitFrame")
	if not root or not root:IsA("BasePart") or model.PrimaryPart ~= root then
		return "PrimaryPart harus RootAnchor"
	elseif not hit or not hit:IsA("BasePart") or hit.CanCollide or not hit.Massless then
		return "HitFrame harus ada, CanCollide = false, Massless = true"
	elseif math.abs(model:GetScale() - 1) > 0.001 then
		return "Skala harus 1"
	end
	local sockets: { [string]: number } = {}
	local hasWeld = false
	local partCount = 0
	local pivot = model:GetPivot()
	for _, item in model:GetDescendants() do
		if item:IsA("LuaSourceContainer") then
			return `Ada skrip di prefab: {item.Name}`
		elseif item:IsA("Attachment") then
			sockets[item.Name] = (sockets[item.Name] or 0) + 1
		elseif item:IsA("WeldConstraint") then
			local a, b = item.Part0, item.Part1
			hasWeld = hasWeld or (a == root and b == hit) or (a == hit and b == root)
		elseif item:IsA("BasePart") then
			partCount += 1
			if not item.Anchored then
				return `{item.Name} harus Anchored`
			elseif item:IsA("MeshPart") and item.CanCollide then
				return `Mesh {item.Name} tidak boleh solid; pakai Part Collision*`
			end
			-- Setengah ukuran kotak pembatas part di ruang pivot
			local cf = pivot:ToObjectSpace(item.CFrame)
			local x, y, z = cf.XVector * item.Size.X, cf.YVector * item.Size.Y, cf.ZVector * item.Size.Z
			local half = (x:Abs() + y:Abs() + z:Abs()) / 2
			local far = cf.Position:Abs() + half
			if
				far.X > HomeCatalog.MaxHalfWidth + TOLERANCE
				or far.Z > HomeCatalog.MaxHalfDepth + TOLERANCE
				or cf.Y + half.Y > HomeCatalog.MaxHeight + TOLERANCE
			then
				return `{item.Name} keluar dari ruang rumah`
			end
		end
	end
	for _, name in SOCKETS do
		if sockets[name] ~= 1 then
			return `Socket {name} harus tepat satu`
		end
	end
	if not hasWeld then
		return "HitFrame belum disambung ke RootAnchor"
	elseif partCount > HomeCatalog.MaxParts then
		return `Terlalu banyak part: {partCount}`
	end
	return nil
end

-- Prefab yang lolos pemeriksaan, per tier. Diperiksa sekali saat server mulai. Blockout (atribut Placeholder) hanya dipakai
-- di Studio, supaya rumah yang belum jadi tidak pernah terjual.
local prefabs: { [number]: Model } = {}
if baseModel then
	local assets = ServerStorage:FindFirstChild("MapAssets")
	local folder = assets and assets:FindFirstChild("Homes")
	for tier = 2, #HomeCatalog.Homes do
		local name = HomeCatalog.Homes[tier].PrefabName
		local prefab = folder and folder:FindFirstChild(name)
		if prefab and prefab:IsA("Model") then
			local problem = HomeModels.GetProblem(prefab)
			if problem then
				warn(`[HomeModels] {name} ditolak: {problem}`)
			elseif not prefab:GetAttribute("Placeholder") or RunService:IsStudio() then
				prefabs[tier] = prefab
			end
		end
	end
end

function HomeModels.IsAvailable(tier: number): boolean
	return tier == 1 or prefabs[tier] ~= nil
end

function HomeModels.GetShownTier(): number
	return shownTier
end

-- Titik di ruang pivot rumah menjadi posisi dunia.
function HomeModels.ToWorld(offset: CFrame): CFrame
	return basePivot * offset
end

-- true jika ada pemain di dalam atau menempel pada rumah; menukar rumah saat itu bisa menjepitnya di dinding.
function HomeModels.IsOccupied(): boolean
	for _, player in Players:GetPlayers() do
		local root = Proximity.GetRoot(player)
		if root then
			local offset = basePivot:PointToObjectSpace(root.Position):Abs()
			if
				offset.X < HomeCatalog.MaxHalfWidth + OCCUPIED_MARGIN
				and offset.Z < HomeCatalog.MaxHalfDepth + OCCUPIED_MARGIN
				and offset.Y < HomeCatalog.MaxHeight + OCCUPIED_MARGIN
			then
				return true
			end
		end
	end
	return false
end

-- Tidak yield. false jika prefab-nya tidak ada; rumah lama tetap berdiri.
function HomeModels.Show(tier: number): boolean
	if tier == shownTier then
		return true
	elseif not baseModel or not HomeModels.IsAvailable(tier) then
		return false
	end
	local old = shownModel :: Model
	if tier == 1 then
		shownModel = baseModel
	else
		local new = prefabs[tier]:Clone()
		new:PivotTo(basePivot)
		shownModel = new
	end
	(shownModel :: Model).Parent = plots
	if shownTier == 1 then
		old.Parent = ServerStorage -- hanya selama server berjalan; rumah asli dipakai lagi jika pemain memilih tier 1
	else
		old:Destroy()
	end
	shownTier = tier
	return true
end

return table.freeze(HomeModels)
