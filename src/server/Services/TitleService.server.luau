--!strict
-- TitleService: title prestise di atas kepala. Title ditentukan server dari profil dan kepemilikan pass.
-- Pemain mendapat satu title, yaitu yang pertama terpenuhi di TITLES, dan bisa menyembunyikannya (Profile.ShowTitle).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Constants = require(ReplicatedStorage.Configs.Constants)
local PassOwnership = require(ServerScriptService.Modules.PassOwnership)
local ProfileStore = require(ServerScriptService.Modules.ProfileStore)

type Title = {
	Name: string,
	Colors: { Color3 }, -- satu warna, atau gradien dari kiri ke kanan
	StrokeColor: Color3,
	IsEarned: (player: Player, profile: ProfileStore.Profile) -> boolean,
}

local GUI_NAME = "PrestigeTitle"
local HEAD_TIMEOUT = 10
local MAX_DISTANCE = 40

-- Urut dari prioritas tertinggi.
local TITLES: { Title } = {
	{
		Name = "Astral Tamer",
		Colors = { Color3.fromRGB(196, 150, 255), Color3.fromRGB(255, 214, 110) },
		StrokeColor = Color3.fromRGB(58, 32, 96),
		IsEarned = function(_player, profile)
			for _, pet in profile.Pets do
				if pet.TierId == "DemiGod" then
					return true
				end
			end
			return false
		end,
	},
	{
		Name = "Dungeon Sovereign",
		Colors = { Color3.fromRGB(130, 215, 255) },
		StrokeColor = Color3.fromRGB(22, 52, 96),
		IsEarned = function(_player, profile)
			return profile.HighestFloor >= Constants.MaxFloors
		end,
	},
	{
		Name = "Royal Keeper",
		Colors = { Color3.fromRGB(255, 252, 244), Color3.fromRGB(255, 220, 140) },
		StrokeColor = Color3.fromRGB(122, 84, 30),
		IsEarned = function(player)
			return PassOwnership.Has(player, "RoyalKeeperPass")
		end,
	},
	{
		Name = "Grand Gardener",
		Colors = { Color3.fromRGB(255, 200, 84) },
		StrokeColor = Color3.fromRGB(96, 58, 20),
		IsEarned = function(_player, profile)
			return profile.UnlockedPlots >= Constants.MaxUnlockedPlots
		end,
	},
	{
		Name = "Sprout Patron",
		Colors = { Color3.fromRGB(128, 226, 164) },
		StrokeColor = Color3.fromRGB(20, 72, 48),
		IsEarned = function(player)
			return PassOwnership.Has(player, "SwiftGrowPass")
		end,
	},
}

-- Title yang seharusnya tampil sekarang; nil = tidak ada atau disembunyikan.
local shownTitles: { [Player]: Title? } = {}

local function createGui(title: Title): BillboardGui
	local gui = Instance.new("BillboardGui")
	gui.Name = GUI_NAME
	gui.LightInfluence = 0
	gui.MaxDistance = MAX_DISTANCE
	-- Bagian stud membuatnya mengecil saat jauh, bagian piksel menjaganya tetap terbaca di ponsel.
	gui.Size = UDim2.new(3, 60, 0.5, 10)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 2.6, 0) -- di atas nama pemain bawaan Roblox

	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.FontFace = Font.fromEnum(Enum.Font.FredokaOne)
	label.Size = UDim2.fromScale(1, 1)
	label.Text = `[{title.Name}]`
	label.TextColor3 = if #title.Colors == 1 then title.Colors[1] else Color3.new(1, 1, 1)
	label.TextScaled = true
	label.Parent = gui

	local stroke = Instance.new("UIStroke")
	stroke.Color = title.StrokeColor
	stroke.Thickness = 1.5
	stroke.Parent = label

	if #title.Colors > 1 then
		local gradient = Instance.new("UIGradient")
		gradient.Color = ColorSequence.new(title.Colors[1], title.Colors[2])
		gradient.Parent = label
	end
	return gui
end

-- Yield jika kepala karakter belum ada.
local function render(player: Player, character: Model)
	local head = character:WaitForChild("Head", HEAD_TIMEOUT)
	if not head then
		return
	end
	-- Dibaca setelah menunggu, karena title bisa berubah selama itu.
	local title = shownTitles[player]
	local old = head:FindFirstChild(GUI_NAME)
	if old then
		old:Destroy()
	end
	if title then
		createGui(title).Parent = head
	end
end

local function update(player: Player, profile: ProfileStore.Profile)
	local earned: Title? = nil
	for _, title in TITLES do
		if title.IsEarned(player, profile) then
			earned = title
			break
		end
	end
	player:SetAttribute(Constants.TitleAttribute, if earned then earned.Name else nil)
	local shown = if profile.ShowTitle then earned else nil
	if shown == shownTitles[player] then
		return
	end
	shownTitles[player] = shown
	if player.Character then
		render(player, player.Character)
	end
end

local function updateFromStore(player: Player)
	local profile = ProfileStore.Get(player)
	if profile then
		update(player, profile)
	end
end

local function onPlayerAdded(player: Player)
	player.CharacterAdded:Connect(function(character)
		render(player, character)
	end)
	updateFromStore(player)
	if player.Character then
		render(player, player.Character)
	end
end

-- Dipanggil juga saat profil selesai dimuat.
ProfileStore.OnChanged(update)
PassOwnership.OnChanged(updateFromStore)

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(function(player)
	shownTitles[player] = nil
end)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end
