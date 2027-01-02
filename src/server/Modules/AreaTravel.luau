--!strict
-- AreaTravel: satu-satunya jalur teleport antar area (Hub, Arena, Dungeon) di server. Tujuannya ada di AreaCatalog.
-- Posisi terakhir di Hub disimpan di profil (HubReturn), jadi tetap ada setelah pindah place.
-- Peta (WorldMapUI) hanya memindahkan pemain di dalam Hub dan tidak lewat modul ini.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local TeleportService = game:GetService("TeleportService")

local AreaCatalog = require(ReplicatedStorage.Configs.AreaCatalog)
local Constants = require(ReplicatedStorage.Configs.Constants)
local ProfileStore = require(ServerScriptService.Modules.ProfileStore)
local Proximity = require(ServerScriptService.Modules.Proximity)

local HUB = AreaCatalog.HubId
local STREAM_TIMEOUT = 5 -- detik menunggu area tujuan dimuat di client
local PROFILE_WAIT = 90
local CHARACTER_WAIT = 30
local PLACEHOLDER_SIZE = 120
local PLACEHOLDER_WALL = 24 -- tinggi dinding, supaya pemain tidak jatuh

local busy: { [Player]: boolean } = {} -- teleport sedang berjalan
local readyAt: { [Player]: number } = {} -- os.clock() saat boleh teleport lagi
local placeholders: { [string]: BasePart } = {}

-- Area yang diwakili place ini. Selain place khusus Arena atau Dungeon, semuanya Hub.
local homeArea = HUB
for areaId, area in AreaCatalog.Areas do
	if area.PlaceId ~= 0 and area.PlaceId == game.PlaceId then
		homeArea = areaId
	end
end

local AreaTravel = {}

function AreaTravel.GetArea(player: Player): string
	return (player:GetAttribute(AreaCatalog.PlayerAttribute) :: string?) or homeArea
end

local function setArea(player: Player, areaId: string)
	player:SetAttribute(AreaCatalog.PlayerAttribute, areaId)
end

local function createPart(parent: Instance, name: string, size: Vector3, position: Vector3, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.Position = position
	part.Size = size
	part.Parent = parent
	return part
end

-- Lantai berdinding sebagai pengganti map area yang belum dibuat. Dibuat sekali, saat pertama kali dipakai.
local function getPlaceholder(areaId: string, center: Vector3): BasePart
	local existing = placeholders[areaId]
	if existing and existing.Parent then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = `{areaId}Placeholder`
	local half = PLACEHOLDER_SIZE / 2
	local stone, wall = Color3.fromRGB(133, 127, 146), Color3.fromRGB(90, 85, 104)
	local floor = createPart(folder, "Floor", Vector3.new(PLACEHOLDER_SIZE, 4, PLACEHOLDER_SIZE), center, stone)
	for _, direction in { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis } do
		local size = if direction.X ~= 0
			then Vector3.new(4, PLACEHOLDER_WALL, PLACEHOLDER_SIZE)
			else Vector3.new(PLACEHOLDER_SIZE, PLACEHOLDER_WALL, 4)
		createPart(folder, "Wall", size, center + direction * half + Vector3.yAxis * PLACEHOLDER_WALL / 2, wall)
	end
	folder.Parent = workspace
	placeholders[areaId] = floor
	return floor
end

-- Titik di permukaan tanah, menghadap arah depan Part.
local function getSurface(part: BasePart): CFrame
	return part.CFrame * CFrame.new(0, part.Size.Y / 2, 0)
end

-- Permukaan tujuan di place ini, atau nil jika areanya belum ada.
local function getLocalSpawn(areaId: string): CFrame?
	for _, part in CollectionService:GetTagged(AreaCatalog.SpawnTag) do
		if
			part:IsA("BasePart")
			and part:IsDescendantOf(workspace)
			and part:GetAttribute(AreaCatalog.SpawnAttribute) == areaId
		then
			return getSurface(part)
		end
	end
	if areaId == HUB then
		local pad = workspace:FindFirstChildWhichIsA("SpawnLocation", true)
		return if pad then getSurface(pad) else nil
	end
	local center = AreaCatalog.Areas[areaId].PlaceholderCenter
	return if center then getSurface(getPlaceholder(areaId, center)) else nil
end

-- Yield. Alasan gagal jika keadaan pemain berubah saat area dimuat, atau nil jika berhasil.
local function moveCharacter(player: Player, target: CFrame): string?
	pcall(player.RequestStreamAroundAsync, player, target.Position, STREAM_TIMEOUT)
	-- Run dungeon bisa dimulai selama menunggu. Mulai dari sini jangan ada kode yang yield.
	local profile = ProfileStore.Get(player)
	if profile and profile.InDungeon then
		return "InDungeon"
	end
	local root = Proximity.GetRoot(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not character or not humanoid then
		return "TravelFailed"
	end
	humanoid.Sit = false
	root.AssemblyLinearVelocity = Vector3.zero
	character:PivotTo(target)
	return nil
end

local function getStandingHeight(player: Player): number
	local root = Proximity.GetRoot(player)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	return if root and humanoid then humanoid.HipHeight + root.Size.Y / 2 + 0.5 else 3
end

-- Titik kembali ke Hub: posisi sebelum pergi, atau titik spawn jika tidak ada.
local function getHubTarget(player: Player, profile: ProfileStore.Profile): CFrame?
	local saved = profile.HubReturn
	if saved then
		return CFrame.new(saved.X, saved.Y + 0.5, saved.Z) * CFrame.Angles(0, saved.Yaw, 0)
	end
	local surface = getLocalSpawn(HUB)
	return if surface then surface * CFrame.new(0, getStandingHeight(player), 0) else nil
end

local function isAtEntry(player: Player, area: AreaCatalog.Area): boolean
	local range = Constants.InteractRange
	return (area.EntryNpc ~= nil and Proximity.IsNearNpc(player, area.EntryNpc, range))
		or (area.EntryTag ~= nil and Proximity.IsNearTagged(player, area.EntryTag, range))
end

-- Syarat berangkat selain jeda. nil = siap.
local function getReadyError(player: Player, profile: ProfileStore.Profile, areaId: string): string?
	local current = AreaTravel.GetArea(player)
	if current == areaId then
		return "AlreadyThere"
	elseif not Proximity.GetRoot(player) then
		return "NotAlive"
	elseif profile.InDungeon then
		return "InDungeon"
	elseif areaId == HUB then
		return nil
	elseif current ~= HUB then
		return "NotInHub"
	end
	local area = AreaCatalog.Areas[areaId]
	if not isAtEntry(player, area) then
		return "TooFarAway"
	end
	local pets = 0
	for _ in profile.Pets do
		pets += 1
	end
	return if pets < area.MinPets then "NeedMorePets" else nil
end

local function saveHubPosition(player: Player)
	local root = Proximity.GetRoot(player)
	if root then
		local _, yaw = root.CFrame:ToOrientation()
		local position = root.Position
		ProfileStore.SetHubReturn(player, { X = position.X, Y = position.Y, Z = position.Z, Yaw = yaw })
	end
end

-- Profil dilepas ProfileRuntime saat pemain keluar, dan place tujuan menunggu session lock-nya.
local function travelToPlace(player: Player, placeId: number): boolean
	local ok, err = pcall(function()
		TeleportService:TeleportAsync(placeId, { player }, Instance.new("TeleportOptions"))
	end)
	if not ok then
		warn(`[AreaTravel] Teleport {player.UserId} ke {placeId} gagal: {err}`)
	end
	return ok
end

local function travel(player: Player, areaId: string): (string?, boolean)
	local profile = ProfileStore.Get(player)
	if not profile then
		return "ProfileNotLoaded", false
	end
	local readyError = getReadyError(player, profile, areaId)
	if readyError then
		return readyError, false
	end
	local area = AreaCatalog.Areas[areaId]
	if area.PlaceId ~= 0 and area.PlaceId ~= game.PlaceId then
		if areaId ~= HUB then
			saveHubPosition(player)
		end
		local isLeaving = travelToPlace(player, area.PlaceId)
		return if isLeaving then nil else "TravelFailed", isLeaving
	end

	if areaId == HUB and homeArea ~= HUB then
		-- PlaceId Hub belum diisi. HubReturn adalah koordinat di place Hub, jadi tidak berlaku di place ini.
		return "AreaUnavailable", false
	end

	local target: CFrame?
	if areaId == HUB then
		target = getHubTarget(player, profile)
	else
		local surface = getLocalSpawn(areaId)
		target = if surface then surface * CFrame.new(0, getStandingHeight(player), 0) else nil
	end
	if not target then
		return "AreaUnavailable", false
	end
	if areaId ~= HUB then
		saveHubPosition(player)
	end
	local moveError = moveCharacter(player, target)
	if moveError then
		return moveError, false
	end
	setArea(player, areaId)
	return nil, false
end

-- Yield. Memindahkan pemain ke area. Nilai pertama adalah alasan gagal, atau nil jika berhasil.
-- Nilai kedua true jika pemain sedang pindah ke place lain.
function AreaTravel.Travel(player: Player, areaId: string): (string?, boolean)
	if not AreaCatalog.Areas[areaId] then
		return "UnknownArea", false
	elseif busy[player] or os.clock() < (readyAt[player] or 0) then
		return "TravelCooldown", false
	end
	busy[player] = true
	local ok, reason, isLeaving = pcall(travel, player, areaId)
	-- Selama pindah place, pemain tetap terkunci sampai keluar atau TeleportInitFailed.
	busy[player] = if ok and isLeaving and player.Parent then true else nil
	if not ok then
		error(reason, 0)
	end
	if reason == nil and player.Parent then
		readyAt[player] = os.clock() + AreaCatalog.CooldownSec
	end
	return reason, isLeaving
end

-- Pemain yang kembali dari place Arena atau Dungeon muncul di tempat ia berangkat.
local function restoreHubPosition(player: Player)
	local sourcePlaceId = player:GetJoinData().SourcePlaceId
	local isReturning = false
	for areaId, area in AreaCatalog.Areas do
		if areaId ~= HUB and area.PlaceId ~= 0 and area.PlaceId == sourcePlaceId then
			isReturning = true
		end
	end
	if homeArea ~= HUB or not isReturning then
		return
	end
	local profile = ProfileStore.WaitFor(player, PROFILE_WAIT)
	local deadline = os.clock() + CHARACTER_WAIT
	while not Proximity.GetRoot(player) and player.Parent and os.clock() < deadline do
		task.wait()
	end
	local target = if profile and profile.HubReturn then getHubTarget(player, profile) else nil
	if target then
		moveCharacter(player, target)
	end
end

local function onPlayerAdded(player: Player)
	setArea(player, homeArea)
	-- Karakter baru selalu muncul di titik spawn place ini.
	player.CharacterAdded:Connect(function()
		setArea(player, homeArea)
	end)
	restoreHubPosition(player)
end

-- Dipanggil sekali oleh TravelService.
function AreaTravel.Start()
	TeleportService.TeleportInitFailed:Connect(function(player, result, message)
		warn(`[AreaTravel] Teleport {player.Name} gagal: {result.Name} {message}`)
		if player:IsA("Player") then
			busy[player] = nil
		end
	end)
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(function(player)
		busy[player] = nil
		readyAt[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
end

return table.freeze(AreaTravel)
