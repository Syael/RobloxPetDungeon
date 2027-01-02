--!strict
-- Main: titik masuk client. Memasang UI, mengambil profil awal, dan meneruskan pembaruan dari server.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AreaCatalog = require(ReplicatedStorage:WaitForChild("Configs"):WaitForChild("AreaCatalog"))
local HomeCatalog = require(ReplicatedStorage:WaitForChild("Configs"):WaitForChild("HomeCatalog"))
local Remotes = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("RemotesBootstrap"))
local AreaTransition = require(script.Parent:WaitForChild("World"):WaitForChild("AreaTransition"))
local DungeonPortal = require(script.Parent:WaitForChild("World"):WaitForChild("DungeonPortal"))
local GardenPlots = require(script.Parent:WaitForChild("World"):WaitForChild("GardenPlots"))
local UI = script.Parent:WaitForChild("UI")
local AlchemyPanel = require(UI.AlchemyPanel)
local Api = require(UI.Api)
local Dialog = require(UI.Dialog)
local DungeonPanel = require(UI.DungeonPanel)
local GachaPanel = require(UI.GachaPanel)
local GardenPanel = require(UI.GardenPanel)
local HomePanel = require(UI.HomePanel)
local Hud = require(UI.Hud)
local InventoryPanel = require(UI.InventoryPanel)
local Kit = require(UI.Kit)
local LumiPanel = require(UI.LumiPanel)
local QuestPanel = require(UI.QuestPanel)
local ShopPanel = require(UI.ShopPanel)
local State = require(UI.State)
local Theme = require(UI.Theme)
local Toast = require(UI.Toast)
local TradePanel = require(UI.TradePanel)

-- Trade ditunda ke pasca-rilis, karena butuh 2 pemain di server yang sama. true = tombol dan panelnya aktif lagi.
local TRADE_ENABLED: boolean = false

local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

local function createScreen(name: string, displayOrder: number, insets: Enum.ScreenInsets?): ScreenGui
	return Kit.Create("ScreenGui", {
		Name = name,
		DisplayOrder = displayOrder,
		Parent = playerGui,
		ResetOnSpawn = false,
		ScreenInsets = insets or Enum.ScreenInsets.CoreUISafeInsets,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
end

local hudScreen = createScreen("Hud", 1)
-- Bagian kosong di bar atas Roblox. Daftar pemain bawaan selalu berada di bawah bar ini.
local topbarScreen = createScreen("Balances", 1, Enum.ScreenInsets.TopbarSafeInsets)
local panelScreen = createScreen("Panels", 2)
Dialog.Mount(createScreen("Dialogs", 3))
Toast.Mount(createScreen("Toasts", 5))
AreaTransition.Start(hudScreen, createScreen("AreaCover", 4, Enum.ScreenInsets.None))

local garden, gardenControls = GardenPanel.Create(panelScreen)
local openSeeds = gardenControls.OpenSeeds
local gacha = GachaPanel.Create(panelScreen)
local inventory, openPetTab = InventoryPanel.Create(panelScreen)
local function openFuse()
	openPetTab("Fuse")
end
local dungeon = DungeonPanel.Create(panelScreen)
local shop = ShopPanel.Create(panelScreen)
local quests = QuestPanel.Create(panelScreen)
local lumi = LumiPanel.Create(panelScreen)
local alchemy = AlchemyPanel.Create(panelScreen, openFuse)
local home = if HomeCatalog.IsEnabled() then HomePanel.Create(panelScreen) else nil
local menu: { Hud.MenuItem } = {
	{ Text = "Garden", Color = Theme.Sage, OnClick = garden.Toggle },
	{ Text = "Gacha", Color = Theme.Gold, OnClick = gacha.Toggle },
	{ Text = "Pets", Color = Theme.Panel, OnClick = inventory.Toggle },
	{ Text = "Shop", Color = Theme.Gold, OnClick = shop.Toggle },
}
-- Masuk dungeon hanya lewat gerbang. Tombol ini tampil selama run berjalan, untuk membuka lagi panel yang tertutup.
table.insert(menu, { Text = "Dungeon", Color = Theme.Panel, OnClick = dungeon.Toggle })
local dungeonButtonIndex = #menu
local tradeButton: Kit.Button? = nil
if TRADE_ENABLED then
	local trade = TradePanel.Create(panelScreen, function(requestCount)
		if tradeButton then
			tradeButton.SetText(if requestCount > 0 then `Trade ({requestCount})` else "Trade")
			tradeButton.SetColor(if requestCount > 0 then Theme.Gold else Theme.Panel)
		end
	end)
	table.insert(menu, { Text = "Trade", Color = Theme.Panel, OnClick = trade.Toggle })
end
local menuButtons = Hud.Create(hudScreen, topbarScreen, menu, {
	{ Text = "Seeds", Color = Theme.Sage, OnClick = openSeeds },
	{ Text = "Fuse", Color = Theme.Panel, OnClick = openFuse },
	{ Text = "Gacha", Color = Theme.Gold, OnClick = gacha.Open },
})
if TRADE_ENABLED then
	tradeButton = menuButtons[#menu]
end
local dungeonButton = menuButtons[dungeonButtonIndex].Instance
dungeonButton.Visible = false
State.OnChanged(function(newProfile)
	dungeonButton.Visible = newProfile.InDungeon
end)

-- Prompt NPC. Kunci = nama Model di Workspace.NPCs.
local npcActions: { [string]: () -> () } = {
	NPC_Seeds_Marrow = openSeeds,
	NPC_Alchemist_Vespera = alchemy.Open,
	NPC_QuestMaster_Toma = quests.Open,
	NPC_Guide_Lumi = lumi.Open,
	NPC_Pets_Pipo = function()
		local wantsGacha = Dialog.Ask({
			Title = "Pipo",
			Text = "Want to hatch a new pet, or visit the ones you have?",
			ConfirmText = "Gacha",
			ConfirmColor = Theme.Gold,
			CancelText = "My Pets",
		})
		if wantsGacha then
			gacha.Open()
		else
			openPetTab("Pets")
		end
	end,
	-- Duelnya sendiri belum ada; untuk sekarang pemain hanya bisa berkunjung.
	NPC_Gladiator_Kael = function()
		local wantsToEnter = Dialog.Ask({
			Title = "Kael",
			Text = `So you seek glory, Keeper? Bring at least {AreaCatalog.Areas.Arena.MinPets} pets and I'll take you to the Arena. Duels are coming in a future update!`,
			ConfirmText = "Enter Arena",
			ConfirmColor = Theme.Gold,
			CancelText = "Not yet",
		})
		if wantsToEnter then
			AreaTransition.Travel("Arena")
		end
	end,
}

local npcBusy = false -- dialog NPC masih terbuka; prompt lain diabaikan
ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if home and not npcBusy and prompt.Parent and CollectionService:HasTag(prompt.Parent, HomeCatalog.PromptTag) then
		home.Open()
		return
	end
	local npcs = workspace:FindFirstChild("NPCs")
	local model = prompt:FindFirstAncestorOfClass("Model")
	while model and model.Parent ~= npcs do
		model = model:FindFirstAncestorOfClass("Model")
	end
	local action = if model then npcActions[model.Name] else nil
	if not action or npcBusy then
		return
	end
	npcBusy = true
	local ok, err = pcall(action) -- supaya error satu NPC tidak mengunci prompt lain dan gerbang
	npcBusy = false
	if not ok then
		warn(`[Main] Prompt {model and model.Name} gagal: {err}`)
	end
end)

GardenPlots.Start(gardenControls)
DungeonPortal.Start(function()
	-- Gerbang pindah place setelah place Dungeon ada. Di dalam area Dungeon, atau selama place itu belum ada, run dimainkan
	-- di panel.
	local isInDungeonArea = Players.LocalPlayer:GetAttribute(AreaCatalog.PlayerAttribute) == "Dungeon"
	if AreaCatalog.Areas.Dungeon.PlaceId ~= 0 and not isInDungeonArea then
		AreaTransition.Travel("Dungeon")
	elseif not npcBusy and not dungeon.IsOpen() then
		dungeon.Open()
	end
end)
Remotes.Events.ProfileUpdated.OnClientEvent:Connect(State.Set)

local profile = Api.Call(Remotes.Functions.GetProfile)
if profile then
	State.Set(profile)
end
