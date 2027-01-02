--!strict
-- AreaTransition: meminta teleport antar area ke server, menutup layar selama perpindahan, mengganti Lighting sesuai
-- AreaCatalog, dan menampilkan tombol kembali selama pemain berada di luar Hub.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")
local TweenService = game:GetService("TweenService")

local AreaCatalog = require(ReplicatedStorage:WaitForChild("Configs"):WaitForChild("AreaCatalog"))
local Remotes = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("RemotesBootstrap"))
local UI = script.Parent.Parent:WaitForChild("UI")
local Api = require(UI.Api)
local Kit = require(UI.Kit)
local State = require(UI.State)
local Theme = require(UI.Theme)
local Toast = require(UI.Toast)

local FADE = TweenInfo.new(0.3)

local player = Players.LocalPlayer
local cover: Frame? = nil
local isTraveling = false
local hubLighting: { [string]: any } = {} -- nilai asli dari properti yang sedang diganti

local AreaTransition = {}

-- Yield sampai pudarnya selesai.
local function fade(transparency: number)
	local frame = cover
	if not frame then
		return
	end
	frame.Visible = true
	local tween = TweenService:Create(frame, FADE, { BackgroundTransparency = transparency })
	tween:Play()
	tween.Completed:Wait()
	frame.Visible = transparency < 1
end

local function applyLighting(areaId: string)
	local target: any = Lighting
	for property, value in hubLighting do
		target[property] = value
	end
	hubLighting = {}
	local area = AreaCatalog.Areas[areaId]
	for property, value in if area and area.Lighting then area.Lighting else {} do
		hubLighting[property] = target[property]
		target[property] = value
	end
end

-- Jumlah pet diperiksa juga di sini, supaya layar tidak memudar untuk permintaan yang pasti ditolak server.
local function hasEnoughPets(minPets: number): boolean
	local profile = State.Get()
	if not profile then
		return true
	end
	local count = 0
	for _ in profile.Pets do
		count += 1
	end
	return count >= minPets
end

-- Yield. Syarat masuk diperiksa server, dan alasan gagal ditampilkan Api.
function AreaTransition.Travel(areaId: string)
	if isTraveling then
		return
	end
	local minPets = AreaCatalog.Areas[areaId].MinPets
	if not hasEnoughPets(minPets) then
		Toast.Error(`You need at least {minPets} pets to enter.`)
		return
	end
	isTraveling = true
	fade(0)
	local data = Api.Call(Remotes.Functions.TravelToArea, areaId)
	-- Saat pindah place, layar tetap tertutup sampai pemain keluar atau TeleportInitFailed.
	if not data or not data.IsLeaving then
		fade(1)
		isTraveling = false
	end
end

function AreaTransition.Start(hudScreen: ScreenGui, coverScreen: ScreenGui)
	cover = Kit.Create("Frame", {
		Name = "Cover",
		Active = true,
		BackgroundColor3 = Theme.Text,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = coverScreen,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
	})
	local returnButton = Kit.Button("Return to Hub", Theme.Gold, {
		Name = "ReturnToHub",
		AnchorPoint = Vector2.new(0.5, 1),
		Parent = hudScreen,
		Position = UDim2.new(0.5, 0, 1, -16), -- di antara thumbstick dan tombol lompat; toast ada di atas
		Size = UDim2.fromOffset(150, 42),
		Visible = false,
	}, function()
		AreaTransition.Travel(AreaCatalog.HubId)
	end)

	local function onAreaChanged()
		local areaId = player:GetAttribute(AreaCatalog.PlayerAttribute)
		if type(areaId) == "string" then
			applyLighting(areaId)
			returnButton.Instance.Visible = areaId ~= AreaCatalog.HubId
		end
	end
	player:GetAttributeChangedSignal(AreaCatalog.PlayerAttribute):Connect(onAreaChanged)
	onAreaChanged()

	TeleportService.TeleportInitFailed:Connect(function(failedPlayer)
		if failedPlayer == player and isTraveling then
			fade(1)
			isTraveling = false
			Toast.Error("Couldn't travel there. Try again.")
		end
	end)
end

return table.freeze(AreaTransition)
