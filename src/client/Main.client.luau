--!strict
-- Main: titik masuk client. Memasang UI, mengambil profil awal, dan meneruskan pembaruan dari server.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage:WaitForChild("RemotesBootstrap"))
local UI = script.Parent:WaitForChild("UI")
local Api = require(UI.Api)
local Dialog = require(UI.Dialog)
local GachaPanel = require(UI.GachaPanel)
local GardenPanel = require(UI.GardenPanel)
local Hud = require(UI.Hud)
local InventoryPanel = require(UI.InventoryPanel)
local Kit = require(UI.Kit)
local State = require(UI.State)
local Theme = require(UI.Theme)
local Toast = require(UI.Toast)

local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

local function createScreen(name: string, displayOrder: number): ScreenGui
	return Kit.Create("ScreenGui", {
		Name = name,
		DisplayOrder = displayOrder,
		Parent = playerGui,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
end

local hudScreen = createScreen("Hud", 1)
local panelScreen = createScreen("Panels", 2)
Dialog.Mount(createScreen("Dialogs", 3))
Toast.Mount(createScreen("Toasts", 4))

local garden = GardenPanel.Create(panelScreen)
local gacha = GachaPanel.Create(panelScreen)
local inventory = InventoryPanel.Create(panelScreen)
Hud.Create(hudScreen, {
	{ Text = "Garden", Color = Theme.Sage, OnClick = garden.Toggle },
	{ Text = "Gacha", Color = Theme.Gold, OnClick = gacha.Toggle },
	{ Text = "Pets", Color = Theme.Panel, OnClick = inventory.Toggle },
})

Remotes.Events.ProfileUpdated.OnClientEvent:Connect(State.Set)

local profile = Api.Call(Remotes.Functions.GetProfile)
if profile then
	State.Set(profile)
end
